// [Alien pure view (go) | 229 fns, 0 structs | 121 effectful]
// effects: sys-exec=64, spawn=1
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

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
func alVecSum(v any) any {
	switch xs := v.(type) {
	case []float64:
		var s float64
		for _, x := range xs {
			s += x
		}
		return s
	case []float32:
		var s float64
		for _, x := range xs {
			s += float64(x)
		}
		return s
	case []int64:
		var s int64
		for _, x := range xs {
			s += x
		}
		return s
	case []int32:
		var s int64
		for _, x := range xs {
			s += int64(x)
		}
		return s
	case []uint8:
		var s int64
		for _, x := range xs {
			s += int64(x)
		}
		return s
	case []any:
		var sf float64
		var si int64
		isF := false
		for _, e := range xs {
			switch n := e.(type) {
			case float64:
				if !isF {
					sf = float64(si)
					isF = true
				}
				sf += n
			case int64:
				if isF {
					sf += float64(n)
				} else {
					si += n
				}
			case int:
				if isF {
					sf += float64(n)
				} else {
					si += int64(n)
				}
			}
		}
		if isF {
			return sf
		}
		return si
	default:
		return int64(0)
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
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }
func alInf(sign float64) float64 { var z float64; return sign / z }
func alCatchReturn(fn func() any) (res any) {
	defer func() {
		if r := recover(); r != nil {
			res = r
		}
	}()
	return fn()
}
func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Assert that none of `needles` appear in pre-bound haystack `h`.
// macro
func xarStMHasNoneIn(h any, needles ...any) any {
	if (needles == nil) {
		return alQuasiquote(alList(alSym("not"), nil))
	} else if (alTail(needles) == nil) {
		return alQuasiquote(alList(alSym("not"), alList(alSym("xar-str-contains-p"), alUnquote(h), alUnquote(alHead(needles)))))
	} else {
		return alQuasiquote(alList(alSym("and"), alList(alSym("not"), alList(alSym("xar-str-contains-p"), alUnquote(h), alUnquote(alHead(needles)))), alList(alSym("xar-st-m-has-none-in"), alUnquote(h), alUnquoteSplice(alTail(needles)))))
	}
}

// Evaluate `hay` once and assert that none of the listed substrings appear in it.
// macro
func xarStMHasNone(hay any, needles ...any) any {
	if (needles == nil) {
		return alQuasiquote(alList(alSym("progn"), alUnquote(hay), alList(alSym("not"), nil)))
	} else {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("h#"), alUnquote(hay))), alList(alSym("xar-st-m-has-none-in"), alSym("h#"), alUnquoteSplice(needles))))
	}
}

// Evaluate `hay` once and check `(:has s1 ...)` and `(:no s1 ...)` substring assertions.
// macro
func xarStMChk(hay any, clauses ...any) any {
	go_ := func(self any, h any, cls any, acc any) any {
		if (cls == nil) {
			return reverse(acc)
		} else {
			cl := alHead(cls)
			chk := func() any { if alEq(alHead(cl), alSym(":no")) { return alQuasiquote(alList(alSym("xar-st-m-has-none-in"), alUnquote(h), alUnquoteSplice(alTail(cl)))) }; return alQuasiquote(alList(alSym("xar-has-all-in"), alUnquote(h), alUnquoteSplice(alTail(cl)))) }()
			return self(self, h, alTail(cls), alCons(chk, acc))
		}
	}
	if (clauses == nil) {
		return alQuasiquote(alList(alSym("progn"), alUnquote(hay), alList(alSym("not"), nil)))
	} else {
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("h#"), alUnquote(hay))), alList(alSym("and"), alUnquoteSplice(go_(go_, alQuasiquote(alSym("h#")), clauses, nil)))))
	}
}

// Render `forms` to one or more targets `(var lang [ann])`, binding each output string in a flat `let`.
// macro
func xarStMRender(forms any, specs any, body ...any) any {
	bforms := func() any { if (body == nil) { return []any{nil} }; return body }()
	go_ := func(self any, f any, sp any, acc any) any {
		if (sp == nil) {
			return reverse(acc)
		} else {
			it := alHead(sp)
			v := alHead(it)
			lg := alHead(alTail(it))
			an := func() any { if (alTail(alTail(it)) == nil) { return nil }; return alHead(alTail(alTail(it))) }()
			return self(self, f, alTail(sp), alCons(alQuasiquote(alList(alUnquote(v), alList(alSym("xar-st-m-r"), alUnquote(f), alUnquote(lg), alUnquote(an)))), acc))
		}
	}
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("fs#"), alUnquote(forms))), alList(alSym("let"), alUnquote(go_(go_, alQuasiquote(alSym("fs#")), specs, nil)), alUnquoteSplice(bforms))))
}

// Render `forms` with original `src` to one or more targets, binding each output string in a flat `let`.
// macro
func xarStMRenderSrc(src any, forms any, specs any, body ...any) any {
	bforms := func() any { if (body == nil) { return []any{nil} }; return body }()
	go_ := func(self any, s any, f any, sp any, acc any) any {
		if (sp == nil) {
			return reverse(acc)
		} else {
			it := alHead(sp)
			v := alHead(it)
			lg := alHead(alTail(it))
			an := func() any { if (alTail(alTail(it)) == nil) { return nil }; return alHead(alTail(alTail(it))) }()
			rhs := func() any {
				if alEq(lg, alSym(":go")) {
					return alQuasiquote(alList(alSym("xar-st-m-rgo"), alUnquote(s), alUnquote(f), alUnquote(an)))
				} else if alEq(lg, alSym(":cmp-src")) {
					return alQuasiquote(alList(alSym("xar-st-m-rcmp-src"), alUnquote(s), alUnquote(f), alUnquote(func() any { if (an == nil) { return []any{alSym("map")} }; return an }())))
				} else if alEq(lg, alSym(":cmp")) {
					return alQuasiquote(alList(alSym("xar-st-m-rcmp"), alUnquote(f), alUnquote(func() any { if (an == nil) { return "" }; return an }()), alList(alSym("map"))))
				} else {
					return alQuasiquote(alList(alSym("xar-st-m-rs"), alUnquote(s), alUnquote(f), alUnquote(lg), alUnquote(an)))
				}
			}()
			return self(self, s, f, alTail(sp), alCons(alQuasiquote(alList(alUnquote(v), alUnquote(rhs))), acc))
		}
	}
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("src#"), alUnquote(src)), alList(alSym("fs#"), alUnquote(forms))), alList(alSym("let"), alUnquote(go_(go_, alQuasiquote(alSym("src#")), alQuasiquote(alSym("fs#")), specs, nil)), alUnquoteSplice(bforms))))
}

// Validate one or more `(ok-var err-var fname content kind)` specs in `td` with automatic unlink.
// macro
func xarStMWithVal(td any, specs any, body ...any) any {
	bforms := func() any { if (body == nil) { return []any{nil} }; return body }()
	go_ := func(self any, tdv any, sp any) any {
		if (sp == nil) {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(bforms)))
		} else {
			it := alHead(sp)
			okv := alHead(it)
			errv := alHead(alTail(it))
			fn := alHead(alTail(alTail(it)))
			cnt := alHead(alTail(alTail(alTail(it))))
			knd := alHead(alTail(alTail(alTail(alTail(it)))))
			return alQuasiquote(alList(alSym("bind"), alList(alUnquote(okv), alUnquote(errv)), alList(alSym("xar-st-m-val"), alUnquote(tdv), alUnquote(fn), alUnquote(cnt), alUnquote(knd)), alUnquote(self(self, tdv, alTail(sp)))))
		}
	}
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("td#"), alUnquote(td))), alUnquote(go_(go_, alQuasiquote(alSym("td#")), specs))))
}

// Format boolean diagnostic flags `((label expr) ...)` into `" k1=<t|nil> k2=<t|nil>..."`.
// macro
func xarStMFlags(pairs ...any) any {
	go_ := func(self any, ps any, acc any) any {
		if (ps == nil) {
			return reverse(acc)
		} else {
			p := alHead(ps)
			return self(self, alTail(ps), alCons(alQuasiquote(alList(alSym("xar-st-m-tf"), alUnquote(alHead(alTail(p))))), alCons(alCat(" ", alHead(p), "="), acc)))
		}
	}
	return alQuasiquote(alList(alSym("cat"), alUnquoteSplice(go_(go_, pairs, nil))))
}

// Format validator result triples `((label ok err) ...)` using `xar-okstr`.
// macro
func xarStMOkstrs(triples ...any) any {
	go_ := func(self any, ts any, first any, acc any) any {
		if (ts == nil) {
			return reverse(acc)
		} else {
			it := alHead(ts)
			lbl := func() any { if alTruthy(first) { return alCat(alHead(it), "=") }; return alCat(" ", alHead(it), "=") }()
			return self(self, alTail(ts), nil, alCons(alQuasiquote(alList(alSym("xar-okstr"), alUnquote(alHead(alTail(it))), alUnquote(alHead(alTail(alTail(it)))))), alCons(lbl, acc)))
		}
	}
	return alQuasiquote(alList(alSym("cat"), alUnquoteSplice(go_(go_, triples, true, nil))))
}

// Return `"t"` for truthy and `"nil"` for nil in self-test diagnostic strings.
// local
func xarStMTf(b any) any {
	if alTruthy(b) {
		return "t"
	} else {
		return "nil"
	}
}

// Render `forms` to `lang` and return only the rendered output string.
// local
func xarStMR(forms any, lang any, ann any) any {
	out, _d, _s, _i, _l := xarRenderProgram(forms, lang, ann)
	return out
}

// Render `forms` with original `src` to `lang` and return only the rendered output string.
// local
func xarStMRs(src any, forms any, lang any, ann any) any {
	out, _d, _s, _i, _l := xarRenderProgramSrc(src, forms, lang, ann)
	return out
}

// Render `forms` with original `src` to Go and return only the rendered output string.
// local
func xarStMRgo(src any, forms any, ann any) any {
	out, _d, _s, _i, _l := xarRenderGoProgramSrc(src, forms, ann)
	return out
}

// Render `forms` with original `src` to Compact Alien and return only the rendered output string.
// local
func xarStMRcmpSrc(src any, forms any, docmap any) any {
	out, _d, _s, _i, _l := xarRenderCompactSrc(src, forms, docmap)
	return out
}

// Render `forms` from AST to Compact Alien and return only the rendered output string.
// local
func xarStMRcmp(forms any, pfx any, docmap any) any {
	out, _d, _s, _i, _l := xarRenderCompact(forms, pfx, docmap)
	return out
}

// Write `content` to `td/fname`, validate with `kind`, unlink temp files, and return `(values ok err)`.
// local
// !caps: (!io !fs !exec)
func xarStMVal(td any, fname any, content any, kind any) (any, any) {
	p := xarPathJoin(td, fname)
	writeFile(p, content)
	ok, err := func() any {
	if alEqual(kind, "py") {
		return xarValidatePy(p)
	} else if alEqual(kind, "js") {
		return xarValidateJs(p)
	} else if alEqual(kind, "ts") {
		return xarValidateTs(p)
	} else if alEqual(kind, "rust") {
		return xarValidateRust(p, td)
	} else if alEqual(kind, "go") {
		return xarValidateGo(p)
	} else if alEqual(kind, "erl") {
		return xarValidateErl(p, td)
	} else {
		return xarValidateCpp(p)
	}
}()
	xarSafeUnlink(p)
	if (alEqual(kind, "erl") && (alLen(fname) > 4)) {
		xarSafeUnlink(xarPathJoin(td, alCat(alSub(fname, 0, alWrap((alLen(fname) - 4))), ".beam")))
	}
	return ok, err
}

// Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
// outcome.
// !caps: !io
func xarStReport(name any, ok any, detail any) any {
	print(alCat(func() any { if alTruthy(ok) { return "[PASS] " }; return "[FAIL] " }(), name, func() any { if (alLen(detail) == 0) { return "" }; return alCat(" -- ", detail) }()))
	return ok
}

// ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
// sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
// exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
// $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
// !caps: !fs-ro
func xarExecFileP(p any) any {
	st := sysStat(p)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
// (if group-writable) is owned by root or current user's group.
// !caps: !exec
func xarTrustedSysPathP(p any) any {
	shCmd := "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\""
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", p}, "")
	return (alHead(ex) == 0)
}

// Probe a list of standard binary directories for an executable regular file matching the requested
// tool name.
// !caps: !fs-ro
func xarWhichLoop(name any, dirs any) any {
	if (dirs == nil) {
		return ""
	} else {
		p := alCat(alHead(dirs), "/", name)
		if alTruthy(xarExecFileP(p)) {
			return p
		} else {
			return xarWhichLoop(name, alTail(dirs))
		}
	}
}

// Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
// and non-world-writable checks.
// !caps: !exec
func xarWhichLocal(name any) any {
	shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
	if (alHead(ex) == 0) {
		return alHead(alTail(ex))
	} else {
		return ""
	}
}

// Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code.
// !caps: !exec
func xarPy310OkP(p any) any {
	ex := sysExec([]any{p, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"}, "")
	return (alHead(ex) == 0)
}

// Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback.
// !caps: (!fs-ro !exec)
func xarWhichPyLoop(cands any, firstAny any, checkTrust any) (any, any) {
	if (cands == nil) {
		return nil, firstAny
	} else {
		p := alHead(cands)
		if ((alLen(p) > 0) &&
			alTruthy(xarExecFileP(p)) &&
			((!alTruthy(checkTrust)) ||
				(!(alTruthy(stringEqAt(p, 0, "/usr/local/")))) ||
				alTruthy(xarTrustedSysPathP(p)))) {
			if alTruthy(xarPy310OkP(p)) {
				return true, p
			} else {
				return xarWhichPyLoop(
					alTail(cands),
					func() any { if alEqual(firstAny, "") { return p }; return firstAny }(),
					checkTrust,
				)
			}
		} else {
			return xarWhichPyLoop(alTail(cands), firstAny, checkTrust)
		}
	}
}

// Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates.
// !caps: (!fs-ro !exec)
func xarWhichPy() any {
	ok0, p0 := xarWhichPyLoop([]any{"/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"}, "", true)
	if alTruthy(ok0) {
		return p0
	} else {
		locCands := []any{
			xarWhichLocal("python3"),
			xarWhichLocal("python3.12"),
			xarWhichLocal("python3.11"),
			xarWhichLocal("python3.10"),
		}
		_ok1, p1 := xarWhichPyLoop(locCands, p0, nil)
		return p1
	}
}

// Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
// validated `$HOME/.local/bin`.
// !caps: (!fs-ro !exec)
func xarWhich(name any) any {
	if alEqual(name, "python3") {
		return xarWhichPy()
	} else {
		p := xarWhichLoop(name, []any{"/usr/bin", "/bin", "/usr/local/bin"})
		if alEqual(p, "") {
			return xarWhichLocal(name)
		} else {
			return p
		}
	}
}

// Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable.
// !caps: (!fs-ro !exec)
func xarTrustedCachedToolP(name any, p any) any {
	if alEqual(p, "") {
		return true
	} else if (alEqual(p, alCat("/usr/bin/", name)) || alEqual(p, alCat("/bin/", name))) {
		return xarExecFileP(p)
	} else if alEqual(p, alCat("/usr/local/bin/", name)) {
		return alAnd(xarExecFileP(p), func() any { return xarTrustedSysPathP(p) })
	} else if alEqual(name, "python3") {
		return (alEqual(p, xarWhichLocal("python3")) ||
			alEqual(p, xarWhichLocal("python3.12")) ||
			alEqual(p, xarWhichLocal("python3.11")) ||
			alEqual(p, xarWhichLocal("python3.10")))
	} else {
		return alEqual(p, xarWhichLocal(name))
	}
}

// Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it.
// !caps: !exec
func xarCacheDirSafeP(td any) any {
	shCmd := "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", td}, "")
	return (alHead(ex) == 0)
}

// Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery.
// !caps: !exec
func xarWriteToolCache(td any, name any, p any) any {
	shCmd := "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }"
	return sysExec([]any{"/bin/sh", "-c", shCmd, "_", td, name, p}, "")
}

// Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
// spawning workers). Strictly validates both td ownership/mode and the cached executable against
// the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
// !caps: (!fs !exec)
func xarWhichCached(name any, refPath any) any {
	td := xarTdOf(refPath)
	cf := func() any { if alEqual(td, "") { return "" }; return alCat(td, "/tool_", name, ".path") }()
	if ((alLen(cf) > 0) && (!(sysStat(cf) == nil)) && alTruthy(xarCacheDirSafeP(td))) {
		p := readFile(cf)
		if alTruthy(xarTrustedCachedToolP(name, p)) {
			return p
		} else {
			return xarWhich(name)
		}
	} else {
		return xarWhich(name)
	}
}

// Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
// logging.
func xarTdOf(path any) any {
	pos := stringFind(path, "xa_render_st_", 0)
	if (pos < 0) {
		return ""
	} else {
		sl := stringFind(path, "/", pos)
		if (sl < 0) {
			return path
		} else {
			return alSub(path, 0, sl)
		}
	}
}

// Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`.
func xarSkipTdOf(path any) any {
	pos := stringFind(path, "xa_render_st_", 0)
	if (pos < 0) {
		return ""
	} else {
		sl := stringFind(path, "/", pos)
		if (sl < 0) {
			return path
		} else {
			nxt := alWrap((sl + 1))
			if alTruthy(stringEqAt(path, nxt, "c_")) {
				sl2 := stringFind(path, "/", nxt)
				if (sl2 < 0) {
					return path
				} else {
					return alSub(path, 0, sl2)
				}
			} else {
				return alSub(path, 0, sl)
			}
		}
	}
}

// Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
// `skips.log`.
// !caps: (!io !fs)
func xarSkip(tool any, label any, refPath any) any {
	td := xarSkipTdOf(refPath)
	print(alCat("[SKIP] ", label, ": ", tool, " not found"))
	if alEqual(td, "") {
		_ = nil
	} else {
		lp := alCat(td, "/skips.log")
		old := func() any { if (sysStat(lp) == nil) { return "" }; return readFile(lp) }()
		writeFile(lp, alCat(old, tool, "|", label, "\n"))
	}
	return nil
}

// Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`).
func xarCountNl(s any, idx any, acc any) any {
	if (idx >= alLen(s)) {
		return acc
	} else {
		return xarCountNl(
			s,
			alWrap((idx + 1)),
			func() any { if (alAt(s, idx) == 10) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Read `skips.log` from the self-test temp directory and return the total number of skipped
// optional-tool checks.
// !caps: !fs
func xarSkipCount(td any) any {
	lp := alCat(td, "/skips.log")
	if (sysStat(lp) == nil) {
		return 0
	} else {
		return xarCountNl(readFile(lp), 0, 0)
	}
}

// "t" / "nil" / "skip" for report details
func xarOkstr(ok any, err any) any {
	if alEqual(err, "SKIPPED") {
		return "skip"
	} else if alTruthy(ok) {
		return "t"
	} else {
		return "nil"
	}
}

// Run dependency preflight for optional `python3`/`node`/`gofmt`/`erlc`/`rustc`/`g++`/`go` tools, print availability, and cache resolved paths in `td` for parallel workers.
// !caps: (!io !fs !exec)
func xarPreflightTd(td any) any {
	print("--- dependency preflight (python3/node/gofmt/erlc/rustc/g++/go are optional; checks needing them [SKIP] when missing) ---")
	{
		py := xarWhich("python3")
		nd := xarWhich("node")
		gf := xarWhich("gofmt")
		el := xarWhich("erlc")
		rs := xarWhich("rustc")
		gp := xarWhich("g++")
		go_ := xarWhich("go")
		xarWriteToolCache(td, "go", go_)
		xarWriteToolCache(td, "python3", py)
		xarWriteToolCache(td, "node", nd)
		xarWriteToolCache(td, "gofmt", gf)
		xarWriteToolCache(td, "erlc", el)
		xarWriteToolCache(td, "rustc", rs)
		xarWriteToolCache(td, "g++", gp)
		print(alCat("  python3: ", func() any { if alEqual(py, "") { return "MISSING" }; return py }()))
		print(alCat("  node: ", func() any { if alEqual(nd, "") { return "MISSING" }; return nd }()))
		print(alCat("  gofmt: ", func() any { if alEqual(gf, "") { return "MISSING" }; return gf }()))
		print(alCat("  erlc: ", func() any { if alEqual(el, "") { return "MISSING" }; return el }()))
		print(alCat("  rustc: ", func() any { if alEqual(rs, "") { return "MISSING" }; return rs }()))
		print(alCat("  g++: ", func() any { if alEqual(gp, "") { return "MISSING" }; return gp }()))
		print(alCat("  go: ", func() any { if alEqual(go_, "") { return "MISSING" }; return go_ }()))
	}
	return print("--- end preflight ---")
}

// Print the startup dependency preflight banner reporting whether optional host validator tools
// were found.
// !caps: (!io !fs-ro !exec)
func xarPreflight() any {
	print("--- dependency preflight (python3/node/gofmt/erlc/g++ are optional; checks needing them [SKIP] when missing) ---")
	{
		py := xarWhich("python3")
		nd := xarWhich("node")
		gf := xarWhich("gofmt")
		el := xarWhich("erlc")
		gp := xarWhich("g++")
		print(alCat("  python3: ", func() any { if alEqual(py, "") { return "MISSING" }; return py }()))
		print(alCat("  node: ", func() any { if alEqual(nd, "") { return "MISSING" }; return nd }()))
		print(alCat("  gofmt: ", func() any { if alEqual(gf, "") { return "MISSING" }; return gf }()))
		print(alCat("  erlc: ", func() any { if alEqual(el, "") { return "MISSING" }; return el }()))
		print(alCat("  g++: ", func() any { if alEqual(gp, "") { return "MISSING" }; return gp }()))
	}
	return print("--- end preflight ---")
}

// Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
// "SKIPPED")` if `python3` is absent.
// !caps: (!io !fs !exec)
func xarValidatePy(path any) (any, any) {
	py := xarWhichCached("python3", path)
	if alEqual(py, "") {
		xarSkip("python3", alCat("python syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", path}, "")
		return (alHead(res) == 0), nth(2, res)
	}
}

// Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
// absent.
// !caps: (!io !fs !exec)
func xarValidateJs(path any) (any, any) {
	node := xarWhichCached("node", path)
	if alEqual(node, "") {
		xarSkip("node", alCat("javascript syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{node, "--check", path}, "")
		return (alHead(res) == 0), nth(2, res)
	}
}

// Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
// `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
// !caps: (!io !fs !exec)
func xarValidateTs(path any) (any, any) {
	node := xarWhichCached("node", path)
	if alEqual(node, "") {
		xarSkip("node", alCat("typescript syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		jsCmd := alCat("const fs=require('fs'), m=require('module'), cp=require('child_process');", "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}", "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});", "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});", "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}")
		res := sysExec([]any{node, "-e", jsCmd, path}, "")
		if ((alHead(res) == 0) && alEqual(nth(1, res), "NO_STRIP_TS")) {
			xarSkip("node(stripTypeScriptTypes)", alCat("typescript syntax check ", path), path)
			return true, "SKIPPED"
		} else {
			return (alHead(res) == 0), nth(2, res)
		}
	}
}

// Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
// returning `(values t "SKIPPED")` if `rustc` is absent.
// !caps: (!io !fs !exec)
func xarValidateRust(path any, td any) (any, any) {
	rs := xarWhichCached("rustc", path)
	if alEqual(rs, "") {
		xarSkip("rustc", alCat("rust syntax check ", path), path)
		return true, "SKIPPED"
	} else {
		rmeta := xarPathJoin(td, "check.rmeta")
		res := sysExec(
			[]any{rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", rmeta, path},
			"",
		)
		xarSafeUnlink(rmeta)
		return (alHead(res) == 0), nth(2, res)
	}
}

// Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent.
// !caps: (!io !fs !exec)
func xarValidateGo(path any) (any, any) {
	gf := xarWhichCached("gofmt", path)
	if alEqual(gf, "") {
		xarSkip("gofmt", "go syntax check", path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{gf, "-e", path}, "")
		return (alHead(res) == 0), nth(2, res)
	}
}

// Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent.
// !caps: (!io !fs !exec)
func xarValidateErl(path any, td any) (any, any) {
	erlc := xarWhichCached("erlc", path)
	if alEqual(erlc, "") {
		xarSkip("erlc", "erlang erlc check", path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{erlc, "-o", td, path}, "")
		return (alHead(res) == 0), alCat(nth(1, res), nth(2, res))
	}
}

// Validate rendered C++20 output via `g++ -std=c++20 -Wall -Wextra -Werror -fsyntax-only`, reporting an explicit `[SKIP]` when `g++` is absent.
// !caps: (!io !fs !exec)
func xarValidateCpp(path any) (any, any) {
	gpp := xarWhichCached("g++", path)
	if alEqual(gpp, "") {
		xarSkip("g++", "c++20 syntax check", path)
		return true, "SKIPPED"
	} else {
		res := sysExec([]any{gpp, "-std=c++20", "-Wall", "-Wextra", "-Werror", "-fsyntax-only", path}, "")
		return (alHead(res) == 0), nth(2, res)
	}
}

// Compile a rendered C++20 program with `tool` (`g++` or `clang++`) under `-std=c++20 -Wall -Wextra -Werror` and execute it, expecting exit 0 and `want-out`.
// !caps: (!io !fs !exec)
func xarCompileRunCpp(tool any, path any, td any, wantOut any) (any, any) {
	bin := xarWhichCached(tool, path)
	if alEqual(bin, "") {
		xarSkip(tool, alCat("c++20 compile+run (", tool, ")"), path)
		return true, "SKIPPED"
	} else {
		exe := xarPathJoin(td, alCat("run_", tool))
		cres := sysExec([]any{bin, "-std=c++20", "-Wall", "-Wextra", "-Werror", path, "-o", exe}, "")
		if (!(alHead(cres) == 0)) {
			xarSafeUnlink(exe)
			return nil, alCat(tool, " compile: ", nth(2, cres))
		} else {
			rres := sysExec([]any{exe}, "")
			xarSafeUnlink(exe)
			if ((alHead(rres) == 0) && alEqual(nth(1, rres), wantOut)) {
				return true, ""
			} else {
				return nil, alCat(tool, " run rc=", alStr(alHead(rres)), " out=", nth(1, rres), " err=", nth(2, rres))
			}
		}
	}
}

// Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
// `match`, f64, vectors, and quotes.
func xarStSyntheticSrc() any {
	return alCat("(export calc-pt)\n", "(defstruct pt x y)\n", "(defstruct box tag inner)\n", "(defun-local helper-inc (x)\n", "  (let* ((x (fx+ x 1))\n", "         (y (fx* x 2))\n", "         (x (fx+ y 3)))\n", "    x))\n", "(defun match-stmt-demo (bx)\n", "  (match bx\n", "    ((box 'ok (pt px py)) (fx+ px py))\n", "    (_ 0)))\n", "(defun calc-pt (a b s m v)\n", "  (let ((pt1 (make-pt a b))\n", "        (a (fx+ a 10)))\n", "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n", "      (let* ((fn (lambda (k) (fx+ k q)))\n", "             (sub (slice s 0 2))\n", "             (ch (char-code-at sub 0))\n", "             (mv1 (map-put (make-map) 'k r))\n", "             (has (map-has mv1 'k))\n", "             (got (map-get mv1 'k))\n", "             (v0 (vec-ref v 0))\n", "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n", "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n", "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n", "             (m1 (match (make-box 'ok pt1)\n", "                   ((box 'ok (pt px py)) (fx+ px py))\n", "                   (_ (error \"bad box\")))))\n", "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n", "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n")
}

// Strip trailing ASCII whitespace and newlines from a string.
func xarTrimWsEnd(s any, i any) any {
	if (i <= 0) {
		return ""
	} else {
		cc := alAt(s, alWrap((i - 1)))
		if ((cc == 10) || (cc == 13) || (cc == 32) || (cc == 9)) {
			return xarTrimWsEnd(s, alWrap((i - 1)))
		} else {
			return alSub(s, 0, i)
		}
	}
}

// Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout).
func xarTrim(s any) any {
	return xarTrimWsEnd(s, alLen(s))
}

// Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
// execution checks.
// !caps: !exec
func xarMakeTempDir() any {
	res := sysExec([]any{"mktemp", "-d", "/tmp/xa_render_st_XXXXXX"}, "")
	if (alHead(res) == 0) {
		raw := nth(1, res)
		td := xarTrimWsEnd(raw, alLen(raw))
		if (alLen(td) > 0) {
			return td
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Remove `skips.log` and the self-test temporary directory once all checks complete.
// !caps: (!fs-rw !exec)
func xarRmTempDir(td any) any {
	if (!(td == nil)) {
		return sysExec([]any{"/bin/rm", "-rf", "--", td}, "")
	} else {
		return nil
	}
}

// Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
// syntax and idioms.
// !caps: (!io !fs !exec)
func xarStSynthetic(td any) any {
	return xarWithParsed(
		"synthetic-all-features",
		forms,
		xarStSyntheticSrc(),
		xarStMRender(
			forms,
			(pyOut("py", true))(jsOut("js", true), tsOut("ts"), rsOut("rust")),
			xarWithPyJsCheck(
				td,
				"syn",
				pyOut,
				jsOut,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					hasPure := alAnd(
						xarHasAll(pyOut, "pure view (python)", "0 effectful"),
						func() any {
							return xarHasAll(jsOut, "pure view (js)", "0 effectful")
						},
					)
					hasIdioms := alAnd(
						xarHasAll(pyOut, "@dataclass(frozen=True)", "match "),
						func() any {
							return alAnd(
								xarStrContainsP(jsOut, "function "),
								func() any {
									return alAnd(
										xarStrContainsP(tsOut, "export interface "),
										func() any {
											return xarStrContainsP(rsOut, "pub struct ")
										},
									)
								},
							)
						},
					)
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(jsOk, func() any { return alAnd(hasPure, func() any { return hasIdioms }) })
						},
					)
					return xarStReport(
						"synthetic-all-features",
						ok,
						func() any { if alTruthy(ok) { return "py ast.parse=0, js node--check=0, ts/rust idioms ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags("pure"(hasPure), "idioms"(hasIdioms)), " py_err=", pyErr, " js_err=", jsErr) }(),
					)
				}(),
			),
		),
	)
}

// Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
// `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
// !caps: (!io !fs !exec)
func xarStEffectsPureByDefault(td any) any {
	src := alCat("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n", "(def log-msg ((s str)) -> i64 !io (print s) 0)\n", "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n", "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n", "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n")
	return xarWithParsed(
		"effects-pure-by-default",
		forms,
		src,
		func() any {
			pyOut, _d1, _s1, ef1, _l1 := xarRenderProgram(forms, "py", nil)
			return xarStMRender(
				forms,
				jsOut("js")(tsOut("ts"), rsOut("rust")),
				func() any {
					cmpOut, _d5, _s5, ef5, _l5 := xarRenderProgram(forms, "compact", nil)
					return xarWithPyJsCheck(
						td,
						"eff",
						pyOut,
						jsOut,
						pyOk,
						pyErr,
						jsOk,
						jsErr,
						func() any {
							reCmp := xarParseLisp(cmpOut)
							noLegacy := ((!(alTruthy(xarStrContainsP(pyOut, "!IMPURE")))) &&
								(!(alTruthy(xarStrContainsP(jsOut, "!IMPURE")))) &&
								(!(alTruthy(xarStrContainsP(pyOut, "!pure")))) &&
								(!(alTruthy(xarStrContainsP(jsOut, "@pure")))))
							hasBanner := alAnd(
								(ef1 == 4),
								func() any {
									return alAnd(
										(ef5 == 4),
										func() any {
											return alAnd(
												xarHasAll(
													pyOut,
													"[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]",
													"effects: sys-exec=1",
												),
												func() any {
													return xarStrContainsP(jsOut, "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]")
												},
											)
										},
									)
								},
							)
							hasCaps := alAnd(
								xarHasAll(
									pyOut,
									"# !caps: !io\n",
									"# !caps: (!io !fs-ro)\n",
									"# !caps: !dyn\n",
									"# !caps: !exec\n",
								),
								func() any {
									return alAnd(
										xarHasAll(jsOut, "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn"),
										func() any {
											return alAnd(
												xarStrContainsP(tsOut, "@caps !dyn"),
												func() any {
													return alAnd(
														xarHasAll(rsOut, "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n"),
														func() any {
															return alAnd(
																(!(alHead(reCmp) == nil)),
																func() any {
																	return xarHasAll(cmpOut, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn")
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							ok := alAnd(
								pyOk,
								func() any {
									return alAnd(
										jsOk,
										func() any {
											return alAnd(noLegacy, func() any { return alAnd(hasBanner, func() any { return hasCaps }) })
										},
									)
								},
							)
							return xarStReport(
								"effects-pure-by-default",
								ok,
								func() any { if alTruthy(ok) { return "py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags("leg"(noLegacy), "bnr"(hasBanner), "caps"(hasCaps)), " py_err=", pyErr, " js_err=", jsErr) }(),
							)
						}(),
					)
				}(),
			)
		}(),
	)
}

// Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
// syntax-checking both.
// !caps: (!io !fs !exec)
func xarStMiniAlien(td any) any {
	if (!alTruthy(xarRegularFileP("bench/mini_alien.aln"))) {
		return xarStReport("stress-mini-alien", true, "skipped (bench/mini_alien.aln not in cwd)")
	} else {
		t0 := sysTimeNs()
		return xarWithParsed(
			"stress-mini-alien",
			forms,
			readFile("bench/mini_alien.aln"),
			func() any {
				pyOut, df, _st, _imp, pyl := xarRenderProgram(forms, "py", nil)
				jsOut, _df2, _st2, _imp2, jsl := xarRenderProgram(forms, "js", nil)
				dtMs := xarFormatMs((sysTimeNs() - t0))
				return xarWithPyJsCheck(
					td,
					"mini",
					pyOut,
					jsOut,
					pyOk,
					pyErr,
					jsOk,
					jsErr,
					func() any {
						ok := alAnd(pyOk, func() any { return jsOk })
						return xarStReport(
							"stress-mini-alien",
							ok,
							func() any { if alTruthy(ok) { return alCat("defuns=", alStr(df), " py_lines=", alStr(pyl), " js_lines=", alStr(jsl), " render_ms=", dtMs) }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), " py_err=", pyErr, " js_err=", jsErr) }(),
						)
					}(),
				)
			}(),
		)
	}
}

// Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
// and short alias ops across all 4 target languages.
// !caps: (!io !fs !exec)
func xarStTypedHints(td any) any {
	src := alCat("(defstruct point (x i64) (y i64))\n", "(defstruct box (val f64))\n", "(defstruct legacy-pt (x y))\n", "(defstruct node (tag sym) val (next any))\n", "(struct pair-box (a i64) (b str))\n", "(defun add-pts ((a point) (b point)) -> point\n", "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n", "        ((y i64) (fx+ (point-y a) (point-y b))))\n", "    (make-point x y)))\n", "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n", "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n", "         (v (f64-vec-ref fv 0)))\n", "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n", "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n", "  (bind (k c) (values (len xs) (byte s 0))\n", "    (let* ((m0 (map))\n", "           (m1 (map \"a\" k \"b\" c))\n", "           (m2 (put m1 \"c\" (int v)))\n", "           (m3 (del m2 \"b\"))\n", "           (ok (has m3 \"a\"))\n", "           (g (get m3 \"a\"))\n", "           (s1 (cat (sub s 0 1) (str g)))\n", "           (x0 (at xs 0))\n", "           (sy (sym s1)))\n", "      (values (if ok (+ x0 g) 0) (str sy)))))\n", "(def- local-inc ((x i64)) -> i64 (+ x 1))\n")
	return xarWithParsed(
		"typed-hints-all-langs",
		forms,
		src,
		xarStMRender(
			forms,
			pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")),
			xarWithPyJsCheck(
				td,
				"ty",
				pyOut,
				jsOut,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					pyChk := xarHasAll(
						pyOut,
						"def add_pts(a: Point, b: Point) -> Point:",
						"x: int",
						"val: float",
						"list[int]",
						"dict[str, int]",
						"list[float]",
						"tuple[int, str]",
						"y: object",
						"class PairBox:",
						"def short_ops(s: str, xs: list[int], v: float) -> tuple[int, str]:",
						"al_at(s, 0)",
						"al_int(v)",
						"map_del(m2, \"b\")",
						"def local_inc(x: int) -> int:",
					)
					jsChk := xarHasAll(
						jsOut,
						"@param {Point}",
						"@returns {Point}",
						"new Map([[\"a\", k], [\"b\", c]])",
						"al_at(s, 0n)",
						"al_int(v)",
					)
					tsChk := xarHasAll(
						tsOut,
						"export function addPts(a: Point, b: Point): Point",
						"readonly x: bigint;",
						"readonly val: number;",
						"ReadonlyMap<string, bigint>",
						"Float64Array",
						"export interface PairBox",
						"export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]",
						"new Map()",
						"al_len(xs)",
					)
					rsChk := xarHasAll(
						rsOut,
						"pub fn add_pts(a: Point, b: Point) -> Point",
						"pub x: i64,",
						"pub val: f64,",
						"HashMap<String, i64>",
						"Vec<f64>",
						"pub struct PairBox",
						"pub fn short_ops(s: String, xs: Vec<i64>, v: f64) -> (i64, String)",
						"HashMap::new()",
						"HashMap::from([(\"a\", k), (\"b\", c)])",
						"al_at(s, 0)",
						"(v as i64)",
						"g.to_string()",
					)
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(
								jsOk,
								func() any {
									return alAnd(
										pyChk,
										func() any {
											return alAnd(jsChk, func() any { return alAnd(tsChk, func() any { return rsChk }) })
										},
									)
								},
							)
						},
					)
					return xarStReport(
						"typed-hints-all-langs",
						ok,
						func() any { if alTruthy(ok) { return "py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk)), " py_err=", pyErr, " js_err=", jsErr) }(),
					)
				}(),
			),
		),
	)
}

// Self-test verifying source-preserving compact rewriting: canonical renames, preserved
// comments/quotes, shadowing safety, size shrink, and re-parse parity.
// !caps: !io
func xarStCompact() any {
	src := alCat("; keep-this-comment!\n", "(defstruct pt (x i64) (y i64))\n", "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n", "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n", "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n", "    (let* ((m0 (make-map))\n", "           (m1 (map-put m0 \"k\" (number-to-string a)))\n", "           (g (map-get m1 \"k\"))\n", "           (c (char-code-at s i))\n", "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n", "           (q '(defun string-append map-get))\n", "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n", "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n", "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n", "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n", "                  (fx+ (string-length sub) (len msg)))))\n", "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n")
	return xarWithParsed(
		"compact-rerender-roundtrip",
		forms,
		src,
		func() any {
			cmpOut := xarStMRcmpSrc(src, forms, map[any]any{})
			hasRenames := xarHasAll(
				cmpOut,
				"(def ",
				"(def- ",
				"(struct ",
				"(bind ",
				"(map)",
				"(cat ",
				"(get ",
				"(number-to-string a)",
				"(vec-ref v 0)",
				"(char-code-at s i)",
			)
			hasComment := xarStrContainsP(cmpOut, "; keep-this-comment!")
			hasQuote := xarStrContainsP(cmpOut, "'(defun string-append map-get)")
			hasF64vec := xarHasAll(cmpOut, "(f64-vec-len fv)", "(f64-vec-ref fv 0)")
			hasShadow := xarHasAll(cmpOut, "(number-to-string 5)", "(sub 1)", "(string-length sub)")
			hasTypes := xarStrContainsP(cmpOut, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64")
			shrankOk := ((alLen(cmpOut) < alLen(src)) && (xarCountLines(cmpOut) == xarCountLines(src)))
			reparsedStd := xaStdParseLisp(cmpOut)
			reparsedFast := xarParseLisp(cmpOut)
			parseOk := ((!(alHead(reparsedFast) == nil)) &&
				(xarProperListLen(reparsedStd) == 3) &&
				(xarProperListLen(alTail(reparsedFast)) == 3))
			ok := alAnd(
				hasRenames,
				func() any {
					return alAnd(
						hasComment,
						func() any {
							return alAnd(
								hasQuote,
								func() any {
									return alAnd(
										hasF64vec,
										func() any {
											return alAnd(
												hasShadow,
												func() any {
													return alAnd(hasTypes, func() any { return alAnd(shrankOk, func() any { return parseOk }) })
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
			return xarStReport(
				"compact-rerender-roundtrip",
				ok,
				func() any {
					if alTruthy(ok) {
						return "renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok"
					} else {
						return alCat("renames=", xarStMTf(hasRenames), xarStMFlags(
							"comment"(hasComment),
							"quote"(hasQuote),
							"f64vec"(hasF64vec),
							"shadow"(hasShadow),
							"types"(hasTypes),
							"shrink"(shrankOk),
							"parse"(parseOk),
						))
					}
				}(),
			)
		}(),
	)
}

// Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
// and `xa-jit-sandbox` rendering across all 5 targets.
// !caps: (!io !fs !exec)
func xarStContracts(td any) any {
	src := alCat("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n", "  (requires (<= lo hi))\n", "  (ensures (and (>= result lo) (<= result hi)))\n", "  (if (< x lo) lo (if (> x hi) hi x)))\n", "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n", "  (requires (> (vec-len xs) 0))\n", "  (ensures (>= result 0))\n", "  (let* ((v1 (i64-vec-make 3 1))\n", "         (v2 (i64-vec-from-list '(1 2 3)))\n", "         (v3 (i64-vec-set v1 0 9))\n", "         (s1 (i64-vec-sum v3))\n", "         (fv2 (f64-vec-set fv 0 (f64 1)))\n", "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n", "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n", "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n")
	return xarWithParsed(
		"contracts-and-wave1",
		forms,
		src,
		xarStMRender(
			forms,
			pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")),
			func() any {
				cmpOut := xarStMRcmpSrc(src, forms, map[any]any{})
				return xarWithPyJsCheck(
					td,
					"ctr",
					pyOut,
					jsOut,
					pyOk,
					pyErr,
					jsOk,
					jsErr,
					func() any {
						pyChk := xarHasAll(
							pyOut,
							"assert (lo <= hi), \"requires\"",
							"assert ((result >= lo) and (result <= hi)), \"ensures\"",
							"return result",
							"xs: list[int]",
							"f64_vec_set(",
							"isinstance(fv, list)",
							"sum(",
						)
						jsChk := xarHasAll(
							jsOut,
							"@requires (lo <= hi)",
							"@ensures ((result >= lo) && (result <= hi))",
							"f64VecSet(",
							"(fv instanceof Float64Array)",
							"@param {bigint[]} xs",
						)
						tsChk := xarHasAll(
							tsOut,
							"@requires (lo <= hi)",
							"@ensures ((result >= lo) && (result <= hi))",
							"f64VecSet(",
							"xs: bigint[]",
						)
						rsChk := xarHasAll(
							rsOut,
							"debug_assert!((lo <= hi));",
							"debug_assert!(((result >= lo) && (result <= hi)));",
							"xs: Vec<i64>",
							"f64_vec_set(",
							"let result =",
						)
						cmpChk := xarHasAll(
							cmpOut,
							"(requires (<= lo hi))",
							"(requires (> (vec-len xs) 0))",
							"(f64-vec-set ",
							"(f64-vecp fv)",
							"(ensures (>= result 0))",
						)
						ok := alAnd(
							pyOk,
							func() any {
								return alAnd(
									jsOk,
									func() any {
										return alAnd(
											pyChk,
											func() any {
												return alAnd(
													jsChk,
													func() any {
														return alAnd(tsChk, func() any { return alAnd(rsChk, func() any { return cmpChk }) })
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"contracts-and-wave1",
							ok,
							func() any {
								if alTruthy(ok) {
									return "py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok"
								} else {
									return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags(
										"py_chk"(pyChk),
										"js_chk"(jsChk),
										"ts_chk"(tsChk),
										"rs_chk"(rsChk),
										"cmp_chk"(cmpChk),
									), " py_err=", pyErr, " js_err=", jsErr)
								}
							}(),
						)
					}(),
				)
			}(),
		),
	)
}

// Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
// `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
// !caps: (!io !fs !exec)
func xarStAdtAndDecreases(td any) any {
	src := alCat("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit n) n)\n", "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n", "(def sample-expr () -> Expr\n", "  (Add (Lit 2) (Lit 3)))\n", "(def is-lit ((e Expr)) -> i64\n", "  (match e\n", "    ((Lit _) 1)\n", "    (t 0)))\n", "(def is-lit-expr ((e Expr)) -> i64\n", "  (+ 0 (match e\n", "         ((Lit _) 1)\n", "         (t 0))))\n", "(def is-add ((e Expr)) -> i64\n", "  (match e\n", "    ((Add _ _) 1)\n", "    (else 0)))\n", "(def bool-t ((b bool)) -> i64\n", "  (match b\n", "    (t 1)\n", "    (else 0)))\n", "(def sum-to ((n i64)) -> i64\n", "  (requires (>= n 0))\n", "  (decreases n)\n", "  (ensures (>= result 0))\n", "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n", "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n", "  (let* ((raw (mmap-file p))\n", "         (ax (f64-vec-axpy a x y))\n", "         (st (xa-jit-sandbox-stats))\n", "         (srv (unix-listen \"/tmp/s\"))\n", "         (cli (unix-connect \"/tmp/s\"))\n", "         (acc (unix-accept srv))\n", "         (ln (unix-read-line acc))\n", "         (wr (unix-write cli \"ok\")))\n", "    (unix-close acc)\n", "    (unix-close cli)\n", "    (unix-close srv)\n", "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n")
	return xarWithParsed(
		"adt-and-decreases",
		forms,
		src,
		xarStMRender(
			forms,
			pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")),
			func() any {
				cmpOut := xarStMRcmpSrc(src, forms, map[any]any{})
				return xarWithPyJsCheck(
					td,
					"adt",
					pyOut,
					jsOut,
					pyOk,
					pyErr,
					jsOk,
					jsErr,
					func() any {
						pyChk := xarHasAll(
							pyOut,
							"@dataclass(frozen=True)",
							"class Lit:",
							"class Add:",
							"Expr = Lit | Add",
							"case _:",
							"case True:",
							"(1 if isinstance(",
							"# decreases: n",
							"assert (n >= 0), \"requires\"",
							"assert (result >= 0), \"ensures\"",
							"mmap_file(",
							"f64_vec_axpy(",
							"xa_jit_sandbox_stats(",
							"unix_listen(",
							"effects: xa-jit-call=1, io=9",
						)
						jsChk := xarHasAll(
							jsOut,
							"@typedef",
							"function Lit(n)",
							"function Add(a, b)",
							"} else {",
							"(__xar_m === true)",
							"// decreases: n",
							"mmapFile(",
							"f64VecAxpy(",
						)
						tsChk := xarHasAll(
							tsOut,
							"export type Expr = ",
							"export function Lit(",
							"export function Add(",
							"} else {",
							"(__xar_m === true)",
							"// decreases: n",
						)
						rsChk := xarHasAll(
							rsOut,
							"#[derive(Debug, Clone, PartialEq)]",
							"pub enum Expr",
							"Lit(i64),",
							"Add(Box<Expr>, Box<Expr>),",
							"Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))",
							"_ => {",
							"true => {",
							"// decreases: n",
						)
						cmpFast := xarParseLisp(cmpOut)
						cmpChk := alAnd(
							(!(alHead(cmpFast) == nil)),
							func() any {
								return xarHasAll(cmpOut, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)")
							},
						)
						ok := alAnd(
							pyOk,
							func() any {
								return alAnd(
									jsOk,
									func() any {
										return alAnd(
											pyChk,
											func() any {
												return alAnd(
													jsChk,
													func() any {
														return alAnd(tsChk, func() any { return alAnd(rsChk, func() any { return cmpChk }) })
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"adt-and-decreases",
							ok,
							func() any {
								if alTruthy(ok) {
									return "py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok"
								} else {
									return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags(
										"py_chk"(pyChk),
										"js_chk"(jsChk),
										"ts_chk"(tsChk),
										"rs_chk"(rsChk),
										"cmp_chk"(cmpChk),
									), " py_err=", pyErr, " js_err=", jsErr)
								}
							}(),
						)
					}(),
				)
			}(),
		),
	)
}

// Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
// JS/TS `_tag`, comment `*/`/newline sanitization, and `_xa_m0` hygiene.
// !caps: (!io !fs !exec)
func xarStSecurityFixes(td any) any {
	src := alCat("(data Opt (None) (Some (val i64)))\n", "(data TagNode (Leaf (tag sym)) (EmptyVal))\n", "(def opt-or ((o Opt) (d i64)) -> i64\n", "  (match o (None d) ((Some v) v)))\n", "(def mk-none () -> Opt None)\n", "(def mk-empty-tag () -> TagNode EmptyVal)\n", "(def match-tag ((n TagNode)) -> sym\n", "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n", "(def cmt-safe ((s str) (n i64)) -> i64\n", "  (requires (equal s \"*/ alert(1) /*\"))\n", "  (decreases \"a\\nb\")\n", "  n)\n", "(def py-sym-match ((_g0 i64) (x any)) -> i64\n", "  (match x ('ok _g0) (_ 0)))\n")
	return xarWithParsed(
		"security-fixes",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")),
			xarWithPyJsCheck(
				td,
				"sec",
				pyOut,
				jsOut,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					sanNl := alEqual(xarSanitizeComment("a\nb*/c", true), "a b* /c")
					pyChk := alAnd(
						sanNl,
						func() any {
							return xarHasAll(
								pyOut,
								"return None_()",
								"case None_():",
								"class EmptyVal:",
								"TagNode = Leaf | EmptyVal",
								"return EmptyVal()",
								"case EmptyVal():",
								"_xa_m0",
								"# decreases: \"a\\nb\"",
							)
						},
					)
					jsChk := xarStMChk(
						jsOut,
						_has(
							"return None();",
							"=== \"None\"",
							"_tag: \"Leaf\", tag",
							"return EmptyVal();",
							"_tag === \"EmptyVal\"",
							"// decreases: \"a\\nb\"",
							"* / alert(1)",
						),
						_no("*/ alert(1)"),
					)
					tsChk := xarStMChk(
						tsOut,
						_has(
							"return None();",
							"export type TagNode =",
							"return EmptyVal();",
							"{ _tag: \"Leaf\"; tag:",
							"_tag === \"EmptyVal\"",
							"// decreases: \"a\\nb\"",
							"* / alert(1)",
						),
						_no("*/ alert(1)"),
					)
					rsChk := xarHasAll(
						rsOut,
						"Opt::None",
						"pub enum TagNode",
						"TagNode::EmptyVal =>",
						"// decreases: \"a\\nb\"",
					)
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(
								jsOk,
								func() any {
									return alAnd(
										pyChk,
										func() any {
											return alAnd(jsChk, func() any { return alAnd(tsChk, func() any { return rsChk }) })
										},
									)
								},
							)
						},
					)
					return xarStReport(
						"security-fixes",
						ok,
						func() any { if alTruthy(ok) { return "0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk)), " py_err=", pyErr, " js_err=", jsErr) }(),
					)
				}(),
			),
		),
	)
}

// Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
// `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
// !caps: (!io !fs !exec)
func xarStSprint234(td any) any {
	src := alCat("(data (Option a) (None) (Some (val a)))\n", "(data (Result a e) (Ok (val a)) (Err (err e)))\n", "(struct (Box a) (val a))\n", "(data Msg (Ping (n i64)))\n", "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n", "  (Some x))\n", "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n", "  (match o\n", "    ((Some v) :when (> v 0) v)\n", "    ((Some v) 0)\n", "    (None 0)))\n", "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n", "  (funcall f x))\n", "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n", "  (with-arena\n", "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n", "      (let ((d (f32-vec-dot a tmp))\n", "            (s1 (i32-vec-sum b))\n", "            (idx (u8-vec-find c 65 0)))\n", "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n", "(def check-res ((r (Result i64 str))) -> i64\n", "  (match r\n", "    ((Ok v) :when (> v 10) v)\n", "    ((Ok v) (unwrap-pos (Some v)))\n", "    ((Err _) -1)))\n", "(def guard-fall ((x i64)) -> i64\n", "  (match x\n", "    (n :when (> n 5) n)\n", "    (_ 0)))\n", "(def wait-msg () -> i64\n", "  (recv-match\n", "    ((Ping v) :when (> v 0) v)\n", "    ((:after 50) 0)))\n", "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n", "  (par-let (((a i64) (force (future 10)))\n", "            (b (if (futurep (future 1)) 1 0)))\n", "    (let ((ys (pmap-vec f xs)))\n", "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n", "(module Geo\n", "  (export norm2)\n", "  (import Extra :only (helper) :as ex)\n", "  (def norm2 ((x i64)) -> i64\n", "    (+ (ex/helper x) 1)))\n")
	return xarWithParsed(
		"sprint234",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust"), cmpSrc(_cmpSrc, nil)),
			func() any {
				cmpAst := xarStMR(forms, "compact", nil)
				return xarWithPyJsCheck(
					td,
					"sp234",
					pyOut,
					jsOut,
					pyOk,
					pyErr,
					jsOk,
					jsErr,
					func() any {
						reSrc := xarParseLisp(cmpSrc)
						reAst := xarParseLisp(cmpAst)
						pyChk := xarStMChk(
							pyOut,
							_has(
								"Generic[A]",
								"Option[int]",
								"Result[int, str]",
								"f32_vec_dot",
								"if (v > 0):",
								"if (n > 5):",
								"# with-arena",
								"# par-let",
								"pmap_vec",
								"pfold",
								"futurep",
								"force(future(10))",
								"# recv-match",
								"pure view (python)",
								"2 effectful",
								"# !caps: (!io !fs-ro)",
								"# !caps: !dyn",
								"ex.helper",
								"!unique",
							),
							_no("!pure"),
						)
						jsChk := xarStMChk(
							jsOut,
							_has(
								"f32VecDot",
								"@caps (!io !fs-ro)",
								"@caps !dyn",
								"with-arena",
								"// par-let",
								"pmapVec",
								"pfold",
								"recv-match",
								"ex.helper",
								"&&",
							),
							_no("@pure"),
						)
						tsChk := xarHasAll(
							tsOut,
							"type Option<A> =",
							"type Result<A, E> =",
							"interface Box<A>",
							"Option<bigint>",
							"Result<bigint, string>",
							"@caps !dyn",
							"namespace geo",
							"ex.helper",
							"// par-let",
							"pmapVec",
							"Float32Array",
						)
						rsChk := xarHasAll(
							rsOut,
							"pub enum Option<A>",
							"pub struct Box<A>",
							"Option<i64>",
							"Result<i64, String>",
							"// !caps: !dyn",
							"if (v > 0) =>",
							"pub mod geo",
							"ex::helper",
							"// par-let",
							"pmap_vec",
							"Vec<f32>",
						)
						cmpChk := alAnd(
							(!(alHead(reSrc) == nil)),
							func() any {
								return alAnd(
									(!(alHead(reAst) == nil)),
									func() any {
										return alAnd(
											xarHasAll(
												cmpSrc,
												"(Option a)",
												"!f32-vec",
												"(!io !fs-ro)",
												"-> i64 !dyn",
												"(x i64 (> x 0))",
												"-> (i64 (>= result 0))",
												":when",
												"(with-arena",
												"(par-let",
												"(recv-match",
												"(module Geo",
											),
											func() any {
												return xarHasAll(
													cmpAst,
													"!f32-vec",
													"(!io !fs-ro)",
													"-> i64 !dyn",
													":when",
													"(with-arena",
													"(par-let",
													"(pmap-vec",
													"(pfold",
													"(recv-match",
													"(module geo",
												)
											},
										)
									},
								)
							},
						)
						ok := alAnd(
							pyOk,
							func() any {
								return alAnd(
									jsOk,
									func() any {
										return alAnd(
											pyChk,
											func() any {
												return alAnd(
													jsChk,
													func() any {
														return alAnd(tsChk, func() any { return alAnd(rsChk, func() any { return cmpChk }) })
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"sprint234",
							ok,
							func() any {
								if alTruthy(ok) {
									return "py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok"
								} else {
									return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags(
										"py_chk"(pyChk),
										"js_chk"(jsChk),
										"ts_chk"(tsChk),
										"rs_chk"(rsChk),
										"cmp_chk"(cmpChk),
									), " py_err=", pyErr, " js_err=", jsErr)
								}
							}(),
						)
					}(),
				)
			}(),
		),
	)
}

// Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
// truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
func xarStFidSrc() any {
	return alCat("(def foo-bar (x) (+ x 1))\n", "(def foo_bar (x) (+ x 1000))\n", "(def a? (x) x)\n", "(def a-p (x) x)\n", "(def class (x) x)\n", "(def class_ (x) x)\n", "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n", "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n", "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n", "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n", "(def truthy (x) (if x 'yes 'no))\n", "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n", "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n", "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n", "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n", "(def big () 100000000000000000000)\n")
}

// Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
// parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
// !caps: (!io !fs !exec)
func xarStFidelity(td any) any {
	return xarWithParsed(
		"render-fidelity",
		forms,
		xarStFidSrc(),
		xarStMRender(
			forms,
			py("py")(js("js"), ts("ts"), rs("rust")),
			xarWithPyJsCheck(
				td,
				"fid",
				py,
				js,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					mPy := xarHasAll(
						py,
						"def foo_bar(x)",
						"def foo_bar_2(x)",
						"foo_bar_2(1)",
						"def a_p_2(x)",
						"def class__2(x)",
					)
					mJs := xarHasAll(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)")
					mRs := xarHasAll(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x")
					dPy := xarHasAll(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))")
					dJs := xarStMChk(
						js,
						_has("al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)"),
						_no("(a / b)", "(a % b)"),
					)
					dTs := xarHasAll(ts, "al_div(a, b)", "function al_mod(a: any, b: any)")
					dRs := xarStMChk(
						rs,
						_has(
							"al_div(a, b)",
							"al_mod(a, b)",
							"fn al_div(a: i64, b: i64)",
							"(if (a == 1) { 42 } else { None })",
						),
						_no("(a / b)"),
					)
					lRs := xarHasAll(rs, "let x_2 = y;", "let y_2 = x;")
					lPy := xarHasAll(py, "x_2 = y", "y_2 = x", "x_2 = 2")
					tPy := xarStMChk(
						py,
						_has(
							"if al_truthy(x):",
							"def al_truthy(x)",
							"al_truthy(a)",
							"al_or(",
							"((a < 1) and al_truthy(g(b)))",
						),
						_no("if x:"),
					)
					tJs := xarStMChk(js, _has("if (al_truthy(x))", "const al_truthy ="), _no("if (x)"))
					tTs := xarStrContainsP(ts, "al_truthy(x)")
					eJs := xarHasAll(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)")
					ePy := xarHasAll(py, "al_eq(a, b)", "def al_eq(a, b)")
					iAll := alAnd(
						xarStrContainsP(py, "al_at(v, -1)"),
						func() any {
							return alAnd(
								xarStrContainsP(js, "al_at(v, -1n)"),
								func() any {
									return alAnd(
										xarStrContainsP(rs, "al_vec_ref(v, -2)"),
										func() any {
											return alAnd(
												xarStrContainsP(js, "al_vec_ref(v, 1n)"),
												func() any {
													return xarStrContainsP(py, "v[1]")
												},
											)
										},
									)
								},
							)
						},
					)
					wAll := alAnd(
						xarHasAll(py, "al_wrap((a + 1))", "def al_wrap(x)"),
						func() any {
							return alAnd(
								xarStrContainsP(js, "al_wrap((a * a))"),
								func() any {
									return alAnd(
										xarStrContainsP(rs, "al_wrap((a << 3))"),
										func() any {
											return xarStrContainsP(ts, "al_wrap((-a))")
										},
									)
								},
							)
						},
					)
					bAll := alAnd(
						xarStrContainsP(js, "100000000000000000000n"),
						func() any {
							return alAnd(
								xarStrContainsP(py, "return 100000000000000000000"),
								func() any {
									return xarStrContainsP(rs, "100000000000000000000i128")
								},
							)
						},
					)
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(
								jsOk,
								func() any {
									return alAnd(
										mPy,
										func() any {
											return alAnd(
												mJs,
												func() any {
													return alAnd(
														mRs,
														func() any {
															return alAnd(
																dPy,
																func() any {
																	return alAnd(
																		dJs,
																		func() any {
																			return alAnd(
																				dTs,
																				func() any {
																					return alAnd(
																						dRs,
																						func() any {
																							return alAnd(
																								lRs,
																								func() any {
																									return alAnd(
																										lPy,
																										func() any {
																											return alAnd(
																												tPy,
																												func() any {
																													return alAnd(
																														tJs,
																														func() any {
																															return alAnd(
																																tTs,
																																func() any {
																																	return alAnd(
																																		eJs,
																																		func() any {
																																			return alAnd(
																																				ePy,
																																				func() any {
																																					return alAnd(iAll, func() any { return alAnd(wAll, func() any { return bAll }) })
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
					return xarStReport(
						"render-fidelity",
						ok,
						func() any { if alTruthy(ok) { return "injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), " mangle=", xarStMTf(mPy), xarStMTf(mJs), xarStMTf(mRs), " div=", xarStMTf(dPy), xarStMTf(dJs), xarStMTf(dTs), xarStMTf(dRs), " let=", xarStMTf(lRs), xarStMTf(lPy), " truthy=", xarStMTf(tPy), xarStMTf(tJs), xarStMTf(tTs), " eq=", xarStMTf(eJs), xarStMTf(ePy), xarStMFlags("at"(iAll), "wrap"(wAll), "big"(bAll)), " py_err=", pyErr, " js_err=", jsErr) }(),
					)
				}(),
			),
		),
	)
}

// Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
// rewritten to non-equivalent polymorphic aliases.
func xarStCfKept(o any) any {
	return xarHasAll(
		o,
		"(number-to-string a)",
		"(symbol-to-string a)",
		"(string-length s)",
		"(vec-ref a 0)",
		"(char-code-at s 0)",
		"(map-put a b 1)",
		"(vec-set a 0 1)",
		"(string-to-number s)",
		"(f64->str a)",
		"(f64->int a)",
		"(string-to-symbol s)",
		"(map-len a)",
		"(vec-len a)",
	)
}

// Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
// `map-get`/`has`/`del`) still canonicalize.
func xarStCfSafe(o any) any {
	return xarHasAll(o, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)")
}

// Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
// exact aliases, and respect pattern-bound shadowing.
// !caps: !io
func xarStCompactFidelity() any {
	src := alCat("(def f (a b s)\n", "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n", "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n", "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n", "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n", "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n")
	return xarWithParsed(
		"compact-fidelity",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			out(_cmpSrc)(out2(_cmp)),
			func() any {
				ok := alAnd(
					xarStCfKept(out),
					func() any {
						return alAnd(
							xarStCfKept(out2),
							func() any {
								return alAnd(
									xarStCfSafe(out),
									func() any {
										return alAnd(
											xarStCfSafe(out2),
											func() any {
												return alAnd(
													xarStrContainsP(out, "(substring \"ab\" 0 1)"),
													func() any {
														return xarStrContainsP(out2, "(substring \"ab\" 0 1)")
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				return xarStReport(
					"compact-fidelity",
					ok,
					func() any { if alTruthy(ok) { return "typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize" }; return alCat("src-rewriter=", out, " ast-rewriter=", out2) }(),
				)
			}(),
		),
	)
}

// Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
// generic-arity vs refinement return-type disambiguation.
// !caps: (!io !fs !exec)
func xarStModScopeAndRefinements(td any) any {
	src := alCat("(struct Point (x i64) (y i64))\n", "(struct (Box a) (val a))\n", "(data (Option a) (None) (Some (val a)))\n", "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n", "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n", "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n", "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n", "(module Alpha\n", "  (export helper Tag MakeTag EmptyTag)\n", "  (struct Tag (v i64))\n", "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n", "  (def helper ((x i64)) -> i64 (+ x 1))\n", "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n", "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n", "(module Beta\n", "  (export helper Tag MakeTag EmptyTag)\n", "  (struct Tag (v i64))\n", "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n", "  (def helper ((x i64)) -> i64 (+ x 10))\n", "  (def use-beta ((x i64)) -> i64 (helper x)))\n", "(module foo-bar (export k) (def k () -> i64 1))\n", "(module foo_bar (export k) (def k () -> i64 2))\n", "(import Alpha :as al)\n", "(import Beta :only (helper))\n", "(import ExtMod :only (extfn))\n", "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n")
	return xarWithParsed(
		"mod-scope-and-refinements",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")),
			func() any {
				cmpAst := xarStMR(forms, "compact", nil)
				return xarWithPyJsCheck(
					td,
					"r3m2h1",
					pyOut,
					jsOut,
					pyOk,
					pyErr,
					jsOk,
					jsErr,
					func() any {
						pyChk := xarStMChk(
							pyOut,
							_has(
								"def use_box_opt(x: int) -> Box[Option[int]]:",
								"def use_box_ref(x: int) -> Box[int]:",
								"def use_point_ref(x: int) -> Point:",
								"assert (point_x(result) > 0), \"ensures\"",
								"assert (not (result is None)), \"ensures\"",
								"assert (box_val(result) > 0), \"ensures\"",
								"def alpha__helper(",
								"def beta__helper(",
								"class Alpha__Tag:",
								"class Beta__Tag:",
								"class Alpha__MakeTag:",
								"class Beta__MakeTag:",
								"alpha__helper(5)",
								"beta__helper(5)",
								"return beta__helper(x)",
								"from extmod import extfn",
							),
							_no("import alpha", "from beta import"),
						)
						jsChk := xarStMChk(
							jsOut,
							_has(
								"@returns {Box<Option<bigint>>}",
								"@ensures (pointX(result) > 0n)",
								"@ensures (!(result === null))",
								"function alpha__helper(",
								"function beta__helper(",
								"class Alpha__Tag",
								"class Beta__Tag",
								"alpha__helper(5n)",
								"beta__helper(5n)",
								"// import extmod (extfn)",
							),
							_no("// import alpha", "// import beta"),
						)
						tsRsCmpChk := alAnd(
							xarHasAll(tsOut, "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;"),
							func() any {
								return alAnd(
									xarHasAll(
										rsOut,
										"Box<Option<i64>>",
										"pub mod foo_bar",
										"pub mod foo_bar_2",
										"use crate::alpha as al;",
										"debug_assert!((point_x(result) > 0));",
									),
									func() any {
										return xarHasAll(
											cmpAst,
											"-> (box (option i64))",
											"-> (point (> (point-x result) 0))",
											"-> (list (not (null result)))",
										)
									},
								)
							},
						)
						ok := alAnd(
							pyOk,
							func() any {
								return alAnd(
									jsOk,
									func() any {
										return alAnd(pyChk, func() any { return alAnd(jsChk, func() any { return tsRsCmpChk }) })
									},
								)
							},
						)
						return xarStReport(
							"mod-scope-and-refinements",
							ok,
							func() any { if alTruthy(ok) { return "inline module scoping (py/js) & generic-arity refinements ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "trc"(tsRsCmpChk)), " py_err=", pyErr, " js_err=", jsErr) }(),
						)
					}(),
				)
			}(),
		),
	)
}

// Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
// Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
// match patterns, and non-literal symbol tokens.
func xarStFloatSrc() any {
	return alCat("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n", "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n", "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n", "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n", "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n")
}

// f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
// literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
// !caps: (!io !fs !exec)
func xarStFloatLiterals(td any) any {
	return xarWithParsed(
		"float-literals",
		forms,
		xarStFloatSrc(),
		xarStMRender(
			forms,
			py("py")(js("js"), ts("ts"), rs("rust")),
			xarStFloatCheck(td, py, js, ts, rs),
		),
	)
}

// Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
// literal rendering and non-literal symbol preservation.
// !caps: (!io !fs !exec)
func xarStFloatCheck(td any, py any, js any, ts any, rs any) any {
	pyp := xarPathJoin(td, "fl.py")
	jsp := xarPathJoin(td, "fl.js")
	writeFile(pyp, py)
	writeFile(jsp, js)
	pyOk, pyErr := xarValidatePy(pyp)
	jsOk, jsErr := xarValidateJs(jsp)
	pyb := xarWhichCached("python3", td)
	nodeb := xarWhichCached("node", td)
	pr := func() any {
		if alEqual(pyb, "") {
			xarSkip("python3", "float-literals python execution", pyp)
			return []any{0, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""}
		} else {
			return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(plain())\n"))
		}
	}()
	jr := func() any {
		if alEqual(nodeb, "") {
			xarSkip("node", "float-literals node execution", jsp)
			return []any{0, "1.5,1e+22,5e-324,0.1,100000,0.25", ""}
		} else {
			return sysExec([]any{nodeb, "-"}, alCat(js, "\nconsole.log(plain().join(\",\"));\n"))
		}
	}()
	txtOk := alAnd(
		xarHasAll(
			py,
			"(3.14159 * (r * r))",
			"[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]",
			"al_equal(__xar_m, 1.5)",
			"sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")",
		),
		func() any {
			return alAnd(
				xarHasAll(
					js,
					"(3.14159 * (r * r))",
					"[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,",
					"(__xar_m === 1.5)",
				),
				func() any {
					return alAnd(
						xarHasAll(ts, "(3.14159 * (r * r))", "-0.0"),
						func() any {
							return xarHasAll(
								rs,
								"(3.14159 * (r * r))",
								"vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,",
								"1.5 =>",
							)
						},
					)
				},
			)
		},
	)
	runOk := ((alHead(pr) == 0) &&
		alEqual(xarTrim(alHead(alTail(pr))), "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") &&
		(alHead(jr) == 0) &&
		alEqual(xarTrim(alHead(alTail(jr))), "1.5,1e+22,5e-324,0.1,100000,0.25"))
	ok := alAnd(
		pyOk,
		func() any {
			return alAnd(jsOk, func() any { return alAnd(txtOk, func() any { return runOk }) })
		},
	)
	xarSafeUnlink(pyp)
	xarSafeUnlink(jsp)
	return xarStReport(
		"float-literals",
		ok,
		func() any { if alTruthy(ok) { return "f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols" }; return alCat("txt=", xarStMTf(txtOk), " run=", xarStMTf(runOk), " py_err=", pyErr, " js_err=", jsErr, " py=", xarTrim(alHead(alTail(pr))), " js=", xarTrim(alHead(alTail(jr))), "\n", py) }(),
	)
}

// JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
// and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
// !caps: (!io !fs !exec)
func xarStJsInts(td any) any {
	src := alCat("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n", "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)", " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)", " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)", " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))", " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")", " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n", "(def bad () (+ 1 1.5))\n", "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("js-integers", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRender(
			forms,
			js("js")(ts("ts")),
			func() any {
				nodeb := xarWhichCached("node", td)
				want := "15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30"
				jr := func() any {
					if alEqual(nodeb, "") {
						xarSkip("node", "js-integers execution", alCat(td, "/x"))
						return []any{0, want, ""}
					} else {
						return sysExec(
							[]any{nodeb, "-"},
							alCat(js, "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n", "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n"),
						)
					}
				}()
				ok := alAnd(
					(alHead(jr) == 0),
					func() any {
						return alAnd(
							alEqual(xarTrim(alHead(alTail(jr))), want),
							func() any {
								return alAnd(
									xarHasAll(js, "9007199254740993n", "integer model: every Alien integer is a BigInt"),
									func() any {
										return xarStrContainsP(ts, "bigint")
									},
								)
							},
						)
					},
				)
				return xarStReport(
					"js-integers",
					ok,
					func() any { if alTruthy(ok) { return "js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws" }; return alCat("js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr))) }(),
				)
			}(),
		)
	}
}

// Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
// confirming a `nil` `case` key never matches.
// !caps: (!io !fs !exec)
func xarStBytesCase(td any) any {
	src := alCat("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n", "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n", "(def cm (x) (case x (nil 0) (else 3)))\n")
	return xarWithParsed(
		"bytes-and-nil-case",
		forms,
		src,
		xarStMRender(
			forms,
			py("py")(js("js"), rs("rust")),
			func() any {
				pyb := xarWhichCached("python3", td)
				nodeb := xarWhichCached("node", td)
				pr := func() any {
					if alEqual(pyb, "") {
						xarSkip("python3", "bytes-and-nil-case python execution", alCat(td, "/x"))
						return []any{0, "[6, 195, 195, 3] 9 3 1 1 9", ""}
					} else {
						return sysExec(
							[]any{pyb, "-"},
							alCat(py, "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n"),
						)
					}
				}()
				jr := func() any {
					if alEqual(nodeb, "") {
						xarSkip("node", "bytes-and-nil-case javascript execution", alCat(td, "/x"))
						return []any{0, "6,195,195,3 9 3 1 1 9", ""}
					} else {
						return sysExec(
							[]any{nodeb, "-"},
							alCat(js, "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n"),
						)
					}
				}()
				ok := alAnd(
					(alHead(pr) == 0),
					func() any {
						return alAnd(
							alEqual(xarTrim(alHead(alTail(pr))), "[6, 195, 195, 3] 9 3 1 1 9"),
							func() any {
								return alAnd(
									(alHead(jr) == 0),
									func() any {
										return alAnd(
											alEqual(xarTrim(alHead(alTail(jr))), "6,195,195,3 9 3 1 1 9"),
											func() any {
												return alAnd(
													(!(alTruthy(xarStrContainsP(py, "case None")))),
													func() any {
														return alAnd(
															(!(alTruthy(xarStrContainsP(js, "case null")))),
															func() any {
																return xarStMChk(rs, _has("approximate: byte-string sub"), _no("None =>"))
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				return xarStReport(
					"bytes-and-nil-case",
					ok,
					func() any { if alTruthy(ok) { return "py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches" }; return alCat("py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr))) }(),
				)
			}(),
		),
	)
}

// Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
// defs and deduplicate across all 4 targets.
// !caps: (!io !fs !exec)
func xarStShadowing(td any) any {
	src := alCat("(def g () 10)\n", "(def- h () 5)\n", "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n", "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n", "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n", "(def f3 (g) (+ g 1))\n", "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n", "(module ShMod\n", "  (export mg mf)\n", "  (def mg () 10)\n", "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n", "(import ShMod)\n", "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n")
	return xarWithParsed(
		"shadowing-dedup",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")),
			xarWithPyJsCheck(
				td,
				"shad",
				pyOut,
				jsOut,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					pyChk := xarStMChk(
						pyOut,
						_has(
							"g_2 = 20",
							"y = (g() + 1)",
							"return (g_2 + y)",
							"h_2 = 20",
							"x_2 = 20",
							"def f3(g):",
							"def mf_imp():",
							"mg_2 = 20",
						),
						_no("par_let(x("),
					)
					jsChk := xarStMChk(
						jsOut,
						_has(
							"const g_2 = 20n;",
							"const y = (g() + 1n);",
							"return (g_2 + y);",
							"const h_2 = 20n;",
							"const x_2 = 20n;",
							"function f3(g)",
							"const mg_2 = 20n;",
						),
						_no("parLet(x("),
					)
					tsChk := xarStMChk(
						tsOut,
						_has(
							"const g_2 = 20n;",
							"const y = (g() + 1n);",
							"const h_2 = 20n;",
							"const x_2 = 20n;",
							"function f3(g: unknown)",
							"const mg_2 = 20n;",
						),
						_no("parLet(x(", "const mg = 20n;"),
					)
					rsChk := xarStMChk(
						rsOut,
						_has(
							"let g_2 = 20;",
							"let y = (g() + 1);",
							"(g_2 + y)",
							"let h_2 = 20;",
							"let x_2 = 20;",
							"let y = (x + 1);",
							"pub fn f3(g: Val)",
							"let mg_2 = 20;",
						),
						_no("par_let(x(", "let mg = 20;"),
					)
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(
								jsOk,
								func() any {
									return alAnd(
										pyChk,
										func() any {
											return alAnd(jsChk, func() any { return alAnd(tsChk, func() any { return rsChk }) })
										},
									)
								},
							)
						},
					)
					return xarStReport(
						"shadowing-dedup",
						ok,
						func() any { if alTruthy(ok) { return "top-level/module def shadowing & Rust let dedup ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk)), " py_err=", pyErr, " js_err=", jsErr) }(),
					)
				}(),
			),
		),
	)
}

// Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
// in JS/Rust, compact preservation, and bad-step rejection.
// !caps: (!io !fs !exec)
func xarStThreadLast(td any) any {
	src := alCat("(def inc (x) (+ x 1))\n", "(def g (a b) (+ a b))\n", "(def h (a b) (- a b))\n", "(def demo () (->> 5 inc (- 20) inc))\n", "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n", "(print (demo))\n", "(print (ord))\n")
	return xarWithParsed(
		"thread-last-render",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			pyOut("py")(jsOut("js"), rsOut("rust")),
			func() any {
				cmpOut := xarCompactSrcRewrite(src, forms)
				pyP := xarPathJoin(td, "th.py")
				_w := writeFile(pyP, pyOut)
				pyb := xarWhichCached("python3", td)
				pr := func() any {
					if alEqual(pyb, "") {
						xarSkip("python3", "thread-last-render python execution", alCat(td, "/x"))
						return []any{0, "15\n1\n2\n3\n85", ""}
					} else {
						return sysExec([]any{pyb, pyP}, "")
					}
				}()
				_u := xarSafeUnlink(pyP)
				pyOk := ((alHead(pr) == 0) && alEqual(xarTrim(nth(1, pr)), "15\n1\n2\n3\n85"))
				jsChk := xarHasAll(jsOut, "__th_1", "inc(")
				rsChk := xarHasAll(rsOut, "__th_1", "inc(")
				cmpChk := xarStrContainsP(cmpOut, "(->> 5 inc (- 20) inc)")
				badChk := ((!alTruthy(xarThreadStepOkP(42))) &&
					(!alTruthy(xarThreadStepOkP(true))) &&
					(!(alTruthy(xarThreadStepOkP([]any{true, 1})))) &&
					(!(alTruthy(xarThreadStepOkP([]any{nil, 2})))) &&
					(!(alTruthy(xarThreadStepOkP([]any{42, 2})))) &&
					(!(alTruthy(xarThreadStepOkP([]any{alSym("let"), []any{[]any{alSym("x"), 1}}, alSym("x")})))))
				ok := alAnd(
					pyOk,
					func() any {
						return alAnd(
							jsChk,
							func() any {
								return alAnd(rsChk, func() any { return alAnd(cmpChk, func() any { return badChk }) })
							},
						)
					},
				)
				return xarStReport(
					"thread-last-render",
					ok,
					func() any { if alTruthy(ok) { return "py=15,1,2,3,85 js/rs/compact/bad-step ok" }; return alCat("py=", xarTrim(nth(1, pr)), xarStMFlags("js"(jsChk), "rs"(rsChk), "cmp"(cmpChk), "bad"(badChk))) }(),
				)
			}(),
		),
	)
}

// ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
// renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
// with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
// Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
// comments, and malformed inputs) for reader-parity testing.
func xarRcSnippets() any {
	return []any{
		"(def f (x) (+ x 1) '|;| (+ x 1000))",
		"(def zz () '|nil)|) (def y () 1)",
		"(a |b c| d) |;| |\"| |)| |(| 1.5 -0.0 1e5 a.b 1. .5",
		"(a . b) (a |.| b) '|x| #(|y| 1.5) ''q",
		"\"str \\\" ; | (\" (x) ; comment | \" ( \n (y)",
		"(a",
		"\"abc",
		"(a |b)",
		")",
		"#(a . b)",
		"'",
		"(a '(",
		"|",
	}
}

// Check that two parsed ASTs are structurally equal and format identically via `format-program`.
func xarRcSame(a any, b any) any {
	return (alEqual(a, b) && alEqual(formatProgram(a), formatProgram(b)))
}

// Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
// yields the exact adapted AST.
// !caps: !try
func xarRcCheck(txt any) any {
	b := xaTry(
		func() any {
			return parseLisp(txt)
		},
	)
	m := xarParseLisp(txt)
	if alEq(alAt(b, 0), alSym("ok")) {
		if (alHead(m) == nil) {
			return "tool rejects input the compiler accepts"
		} else if alTruthy(xarRcSame(xarVl(alAt(b, 1)), alTail(m))) {
			return nil
		} else {
			return "AST differs from the compiler's reader"
		}
	} else if alTruthy(alHead(m)) {
		return "tool accepts input the compiler rejects"
	} else {
		return nil
	}
}

// Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
// mismatch or nil.
// !caps: !try
func xarRcCheckAll(items any, i any) any {
	if (items == nil) {
		return nil
	} else {
		e := xarRcCheck(alHead(items))
		if (e == nil) {
			return xarRcCheckAll(alTail(items), alWrap((i + 1)))
		} else {
			return alCat("snippet ", alStr(i), ": ", e)
		}
	}
}

// Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory.
// !caps: !fs-ro
func xarRcCorpusPath() any {
	if (!(sysStat("tests/reader_corpus.aln") == nil)) {
		return "tests/reader_corpus.aln"
	} else if (!(sysStat("../tests/reader_corpus.aln") == nil)) {
		return "../tests/reader_corpus.aln"
	} else {
		return nil
	}
}

// names defined by "def NAME(" lines of a python rendering
func xarRcPyDefNames(py string, i int64, n int64, acc XarStrlist) XarStrlist {
	p := stringFind(py, "\ndef ", i)
	if (p < 0) {
		return reverse(acc)
	} else {
		q := stringFind(py, "(", alWrap((p + 5)))
		if (q < 0) {
			return reverse(acc)
		} else {
			return xarRcPyDefNames(py, q, n, alCons(alSub(py, alWrap((p + 5)), q), acc))
		}
	}
}

// Return true when all rendered Python `def` names in a list are pairwise distinct.
func xarRcDistinctP(names XarStrlist, seen XarStrset) bool {
	if (names == nil) {
		return true
	} else if alHas(seen, alHead(names)) {
		return nil
	} else {
		return xarRcDistinctP(alTail(names), alPut(seen, alHead(names), true))
	}
}

// Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
// `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
// !caps: (!io !fs !exec !try)
func xarStReaderParity(td any) any {
	e1 := xarRcCheckAll(xarRcSnippets(), 0)
	cp := xarRcCorpusPath()
	src := func() any { if (cp == nil) { return nil }; return readFile(cp) }()
	e2 := func() any { if (src == nil) { return nil }; return xarRcCheck(src) }()
	pres := func() any { if (src == nil) { return alCons(true, nil) }; return xarParseLisp(src) }()
	forms := alTail(pres)
	clashSrc := "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n"
	cres := xarParseLisp(clashSrc)
	if (cp == nil) {
		print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
	} else {
		print(alCat(func() any { if (e2 == nil) { return "[PASS] " }; return "[FAIL] " }(), "reader-corpus ", cp, func() any { if (e2 == nil) { return "" }; return alCat(": ", e2) }()))
	}
	ok1 := (e1 == nil)
	ok2 := (e2 == nil)
	print(alCat(func() any { if alTruthy(ok1) { return "[PASS] " }; return "[FAIL] " }(), "reader-snippets", func() any { if alTruthy(ok1) { return "" }; return alCat(": ", e1) }()))
	cpy := xarStMR(alTail(cres), "py", nil)
	names := xarRcPyDefNames(alCat("\n", cpy), 0, alLen(cpy), nil)
	ok3 := alAnd((alLen(names) == 5), func() any { return xarRcDistinctP(names, map[any]any{}) })
	print(alCat(func() any { if alTruthy(ok3) { return "[PASS] " }; return "[FAIL] " }(), "mangled-names-distinct (|a b| a_b |a-b| |a;b|): ", formatSexp(names)))
	if (src == nil) {
		return alAnd(ok1, func() any { return ok3 })
	} else {
		return xarStMRender(
			forms,
			py("py")(js("js"), ts("ts"), rs("rust")),
			func() any {
				cmp := xarCompactSrcRewrite(src, forms)
				cmpAst := xarParseLisp(cmp)
				ok4 := alAnd(alHead(cmpAst), func() any { return xarRcSame(alTail(cmpAst), forms) })
				pyp := xarPathJoin(td, "rc.py")
				jsp := xarPathJoin(td, "rc.js")
				writeFile(pyp, py)
				writeFile(jsp, js)
				pyOk, pyErr := xarValidatePy(pyp)
				jsOk, jsErr := xarValidateJs(jsp)
				all := alAnd(
					ok1,
					func() any {
						return alAnd(
							ok2,
							func() any {
								return alAnd(
									ok3,
									func() any {
										return alAnd(
											ok4,
											func() any {
												return alAnd(
													pyOk,
													func() any {
														return alAnd(
															jsOk,
															func() any {
																return alAnd(
																	xarHasAll(py, "sym(\";\")", "sym(\"a b\")", "(x + 1000)"),
																	func() any {
																		return alAnd(
																			xarStrContainsP(js, "(x + 1000n)"),
																			func() any {
																				return alAnd(
																					xarStrContainsP(rs, "(x + 1000)"),
																					func() any {
																						return xarStrContainsP(ts, "(x + 1000n)")
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				xarSafeUnlink(pyp)
				xarSafeUnlink(jsp)
				return xarStReport(
					"reader-render-corpus",
					all,
					func() any { if alTruthy(all) { return "corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept" }; return alCat("compact=", xarStMTf(ok4), " py_err=", pyErr, " js_err=", jsErr, "\n", py) }(),
				)
			}(),
		)
	}
}

// Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
// Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
// !caps: !io
func xarStRenderPy(src string) any {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return alCons(nil, alTail(pres))
	} else {
		return xarStMRender(alTail(pres), py("py")(js("js"), rs("rust")), alCons(true, []any{py, js, rs}))
	}
}

// Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
// compare stdout against expected output.
// !caps: (!io !fs !exec)
func xarStRunPy(td any, label any, py any, tail any, want any) any {
	pyb := xarWhichCached("python3", td)
	if alEqual(pyb, "") {
		xarSkip("python3", label, alCat(td, "/x"))
		return true
	} else {
		r := sysExec([]any{pyb, "-"}, alCat(py, "\n", tail, "\n"))
		return ((alHead(r) == 0) && alEqual(xarTrim(alHead(alTail(r))), want))
	}
}

// Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
// literals, and non-UTF-8 byte escaping across Py/JS/Rust.
// !caps: (!io !fs !exec)
func xarStFix3(td any) any {
	r1 := xarStRenderPy(alCat("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n", "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n"))
	r2 := xarStRenderPy(alCat("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n", "(def q () 'a)\n", "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n"))
	r3 := xarStRenderPy("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n")
	r4 := xarStRenderPy(alCat("(def main () (len \"a", bytesByte(255), "b", bytesByte(128), "\"))\n(def u () \"caf", bytesByte(195), bytesByte(169), "\")\n"))
	ok1 := alAnd(
		alHead(r1),
		func() any {
			return alAnd(
				(!(alTruthy(xarStrContainsP(alHead(alTail(r1)), "a.b")))),
				func() any {
					return alAnd(
						(!(alTruthy(xarStrContainsP(alHead(alTail(r1)), "c.d")))),
						func() any {
							return alAnd(
								(!(alTruthy(xarStrContainsP(nth(2, r1), "a.b")))),
								func() any {
									return alAnd(
										(!(alTruthy(xarStrContainsP(nth(3, r1), "a::b")))),
										func() any {
											return xarStRunPy(
												td,
												"slash-binders python execution",
												alHead(alTail(r1)),
												"print(main())",
												"[6, 3, 100]",
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	ok2 := alAnd(
		alHead(r2),
		func() any {
			return alAnd(
				xarStrContainsP(alHead(alTail(r2)), "sym_2(1)"),
				func() any {
					return alAnd(
						(!(alTruthy(xarStrContainsP(alHead(alTail(r2)), "string_to_symbol")))),
						func() any {
							return alAnd(
								xarStrContainsP(alHead(alTail(r2)), "return sym(\"a\")"),
								func() any {
									return alAnd(
										xarStrContainsP(nth(2, r2), "len_2(2n)"),
										func() any {
											return alAnd(
												xarStrContainsP(nth(3, r2), "len_2(2)"),
												func() any {
													return alAnd(
														(!(alTruthy(xarStrContainsP(alHead(alTail(r2)), "al_len")))),
														func() any {
															return xarStRunPy(
																td,
																"shadowed-builtins python execution",
																alHead(alTail(r2)),
																"sym = lambda s: s\nprint(main())",
																"73",
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	ok3 := alAnd(
		alHead(r3),
		func() any {
			return alAnd(
				xarStrContainsP(alHead(alTail(r3)), "float('inf')"),
				func() any {
					return alAnd(
						xarStrContainsP(nth(2, r3), "Infinity"),
						func() any {
							return alAnd(
								xarStrContainsP(nth(3, r3), "f64::INFINITY"),
								func() any {
									return alAnd(
										xarStrContainsP(nth(3, r3), "f64::NEG_INFINITY"),
										func() any {
											return alAnd(
												(!(alTruthy(xarStrContainsP(alHead(alTail(r3)), "case inf:")))),
												func() any {
													return alAnd(
														(!(alTruthy(xarStrContainsP(nth(3, r3), "inf =>")))),
														func() any {
															return xarStRunPy(
																td,
																"inf-literals python execution",
																alHead(alTail(r3)),
																"print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])",
																"[inf, -inf, [inf, 2.5]] [1, -1, 0]",
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	ok4 := alAnd(
		alHead(r4),
		func() any {
			return alAnd(
				xarStrContainsP(alHead(alTail(r4)), "\\udcff"),
				func() any {
					return alAnd(
						xarStrContainsP(alHead(alTail(r4)), "\\udc80"),
						func() any {
							return alAnd(
								xarStrContainsP(alHead(alTail(r4)), alCat("caf", bytesByte(195), bytesByte(169))),
								func() any {
									return alAnd(
										xarStrContainsP(nth(2, r4), "\\udcff"),
										func() any {
											return alAnd(
												xarStrContainsP(nth(3, r4), "\\u{FFFD}"),
												func() any {
													return xarStRunPy(td, "non-utf8-bytes python execution", alHead(alTail(r4)), "print(main())", "4")
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	ok := alAnd(
		ok1,
		func() any {
			return alAnd(ok2, func() any { return alAnd(ok3, func() any { return ok4 }) })
		},
	)
	return xarStReport(
		"fix3-slash-shadow-inf-bytes",
		ok,
		func() any { if alTruthy(ok) { return "slash binders, builtin shadowing, inf literals, non-UTF-8 bytes" }; return alCat("slash=", xarStMTf(ok1), xarStMFlags("shadow"(ok2), "inf"(ok3), "bytes"(ok4))) }(),
	)
}

// Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
// The rendered code is executed under python3 / node and compared with what Alien itself returns.
// !caps: (!io !fs !exec)
func xarStSymCase(td any) any {
	src := alCat("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n", "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n", "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n", "(def cs (x) (case x (a 1) (b 2) (else 3)))\n", "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n", "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n", "(def ints () (list (int \"", bytesByte(11), "12\") (int \"", bytesByte(12), "12\") (int \"", bytesByte(0), "12\") ", "(int \"12", bytesByte(0), "5\") (int \" ", bytesByte(11), "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n")
	want := "all,all,all,one,dflt,2,3,1,2,4,3,1,1"
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("symbol-case-keys", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRender(
			forms,
			py("py")(js("js"), ts("ts"), rs("rust")),
			func() any {
				pyb := xarWhichCached("python3", td)
				nodeb := xarWhichCached("node", td)
				pr := func() any {
					if alEqual(pyb, "") {
						xarSkip("python3", "symbol-case-keys python execution", alCat(td, "/x"))
						return []any{0, want, ""}
					} else {
						return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(\",\".join(map(str, main())))\n"))
					}
				}()
				jr := func() any {
					if alEqual(nodeb, "") {
						xarSkip("node", "symbol-case-keys javascript execution", alCat(td, "/x"))
						return []any{0, alCat(want, " 0,0,0,12,0,-7,5,0"), ""}
					} else {
						return sysExec(
							[]any{nodeb, "-"},
							alCat(js, "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n"),
						)
					}
				}()
				ok := alAnd(
					(alHead(pr) == 0),
					func() any {
						return alAnd(
							alEqual(xarTrim(alHead(alTail(pr))), want),
							func() any {
								return alAnd(
									(alHead(jr) == 0),
									func() any {
										return alAnd(
											alEqual(xarTrim(alHead(alTail(jr))), alCat(want, " 0,0,0,12,0,-7,5,0")),
											func() any {
												return alAnd(
													xarHasAll(ts, "const sym = (s: string): symbol => Symbol.for(s)", "case sym(\"a\"):"),
													func() any {
														return xarStMChk(rs, _has("== sym(\"a\")"), _no("const sym"))
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				return xarStReport(
					"symbol-case-keys",
					ok,
					func() any { if alTruthy(ok) { return "symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)" }; return alCat("py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr))) }(),
				)
			}(),
		)
	}
}

// Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust.
// !caps: (!io !fs !exec)
func xarStDocblocks(td any) any {
	src := alCat(";;; FILE-HEADER-MUST-NOT-ATTACH\n", ";;; Second file header line\n", "\n", ";;; ========\n", ";; --------\n", ";; Core math module.\r\n", "(module doc.math\n", "  (export Box make-box Val ok-p add-safe)\n", "  ;; Tagged value ADT.\n", "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n", "  (struct Box (x i64))\n", "\n", "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n", "  ;;\n", "  ;;   - preserves extra leading space\n", "  (def add-safe ((x i64) (y i64)) -> i64\n", "    (+ x y)))\n", "\n", "(import doc.math :as dm)\n", "\n", ";; Private helper after elided inline import.\n", "(def- helper-double ((n i64)) -> i64\n", "  (dm/add-safe n n))\n", "\n", ";;; ========\n", ";;; SECTION-BANNER-MUST-NOT-ATTACH\n", ";;; ========\n", "(def no-doc-after-divider ((n i64)) -> i64 n)\n", "\n", ";; Pipe-escaped function docblock.\n", "(def |pipe-fn| ((x i64)) -> i64 x)\n", "\n", ";; Macro docblock.\n", "(defmacro id-mac (x) x)\n")
	return xarWithParsed(
		"docblocks",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			pyOut("py")(
				jsOut("js"),
				tsOut("ts"),
				rsOut("rust"),
				goOut("go"),
				erlOut("erl"),
				pyAnn("py", true),
				jsAnn("js", true),
				rsAnn("rust", true),
			),
			xarWithPyJsCheck(
				td,
				"doc",
				pyOut,
				jsOut,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				xarWithPyJsCheck(
					td,
					"docann",
					pyAnn,
					jsAnn,
					pyaOk,
					pyaErr,
					jsaOk,
					jsaErr,
					func() any {
						pyChk := alAnd(
							xarHasAll(
								pyOut,
								"# Core math module.\n# module doc.math",
								"# Tagged value ADT.\n",
								"# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n",
								"# Private helper after elided inline import.\n# local\ndef helper_double",
								"# Pipe-escaped function docblock.\n",
								"# Macro docblock.\n",
							),
							func() any {
								return alAnd(
									xarHasAll(pyAnn, "# Alien: ", "# Private helper after elided inline import."),
									func() any {
										return xarStMHasNone(
											pyOut,
											"FILE-HEADER-MUST-NOT-ATTACH",
											"SECTION-BANNER-MUST-NOT-ATTACH",
											"TRAILING-MUST-NOT-ATTACH",
											"========",
											"--------",
											"\r",
										)
									},
								)
							},
						)
						jsChk := alAnd(
							xarHasAll(
								jsOut,
								"/** Core math module. */\n// module doc.math",
								"/** Tagged value ADT. */\n",
								"/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n",
								"/** Private helper after elided inline import. */\n// local\n",
								"/** Macro docblock. */\n",
							),
							func() any {
								return alAnd(
									xarHasAll(jsAnn, "// Alien: ", "/** Private helper after elided inline import. */"),
									func() any {
										return xarStMHasNone(
											jsOut,
											"*/ alert(1)",
											"FILE-HEADER-MUST-NOT-ATTACH",
											"SECTION-BANNER-MUST-NOT-ATTACH",
											"TRAILING-MUST-NOT-ATTACH",
											"========",
										)
									},
								)
							},
						)
						tsChk := xarStMChk(
							tsOut,
							_has(
								"/** Core math module. */\nexport namespace doc.math",
								"  /** Tagged value ADT. */\n",
								"  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n",
								"/** Private helper after elided inline import. */\n",
							),
							_no(
								"*/ alert(1)",
								"FILE-HEADER-MUST-NOT-ATTACH",
								"SECTION-BANNER-MUST-NOT-ATTACH",
								"TRAILING-MUST-NOT-ATTACH",
							),
						)
						rsChk := alAnd(
							xarHasAll(
								rsOut,
								"/// Core math module.\npub mod doc {",
								"        /// Tagged value ADT.\n",
								"        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe",
								"/// Private helper after elided inline import.\n// local\nfn helper_double",
								"/// Macro docblock.\n",
							),
							func() any {
								return alAnd(
									xarHasAll(rsAnn, "// Alien: ", "/// Private helper after elided inline import."),
									func() any {
										return xarStMHasNone(
											rsOut,
											"FILE-HEADER-MUST-NOT-ATTACH",
											"SECTION-BANNER-MUST-NOT-ATTACH",
											"TRAILING-MUST-NOT-ATTACH",
											"========",
										)
									},
								)
							},
						)
						goChk := xarStMChk(
							goOut,
							_has(
								"// Core math module.\n// module doc.math",
								"// Pipe-escaped function docblock.\nfunc pipeFn",
								"// Private helper after elided inline import.\n// local\nfunc helperDouble",
							),
							_no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH"),
						)
						erlChk := xarStMChk(
							erlOut,
							_has(
								"%% Core math module.\n% module doc.math",
								"%% Pipe-escaped function docblock.\n% -spec pipe_fn(",
								"%% Private helper after elided inline import.\n% local\n",
							),
							_no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH"),
						)
						ok := alAnd(
							pyOk,
							func() any {
								return alAnd(
									jsOk,
									func() any {
										return alAnd(
											pyaOk,
											func() any {
												return alAnd(
													jsaOk,
													func() any {
														return alAnd(
															pyChk,
															func() any {
																return alAnd(
																	jsChk,
																	func() any {
																		return alAnd(
																			tsChk,
																			func() any {
																				return alAnd(rsChk, func() any { return alAnd(goChk, func() any { return erlChk }) })
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"docblocks",
							ok,
							func() any {
								if alTruthy(ok) {
									return "docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)"
								} else {
									return alCat(xarStMOkstrs(
										"py_ok"(pyOk, pyErr),
										"js_ok"(jsOk, jsErr),
										"pya_ok"(pyaOk, pyaErr),
										"jsa_ok"(jsaOk, jsaErr),
									), xarStMFlags(
										"py_chk"(pyChk),
										"js_chk"(jsChk),
										"ts_chk"(tsChk),
										"rs_chk"(rsChk),
										"go_chk"(goChk),
										"erl_chk"(erlChk),
									), " py_err=", pyErr, " js_err=", jsErr)
								}
							}(),
						)
					}(),
				),
			),
		),
	)
}

// Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it.
// !caps: (!io !fs !exec)
func xarStGoCheckOne(td any, stem any, srcGo any) any {
	return xarStMWithVal(td, (ok(err, alCat(stem, ".go"), srcGo, "go"))(), alValues(ok, err))
}

// Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`.
// !caps: (!io !fs !exec)
func xarStGo(td any) any {
	normOk := (alEqual(xarNormLang("go"), "go") &&
		alEqual(xarNormLang("golang"), "go") &&
		alEqual(xarNormLang("GoLang"), "go"))
	richSrc := alCat(";;; ============================================================================\n", ";;; Section 1: Should NOT attach as docblock\n", ";;; ============================================================================\n", "(def no-banner-doc ((x i64)) -> i64 x)\n\n", ";; Detached comment before blank line.\n\n", "(def detached-doc ((x i64)) -> i64 x)\n\n", ";; Core ADT module.\n", "(module adt.core\n", "  ;; Generic option sum type.\n", "  (data (Option a) (None) (Some (val a)))\n", "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n", "  ;; Boxed value struct.\n", "  (struct (Box a) (val a))\n", "  ;; Unwraps positive option values.\n", "  ;; Falls back when None or non-positive.\n", "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n", "    (decreases fb)\n", "    (match opt\n", "      (None fb)\n", "      ((Some v) :when (> v 0) v)\n", "      ((Some _) fb)))\n", "  ;; Pure macro inside module.\n", "  (defmacro when-ok (c &rest body)\n", "    `(if ,c (progn ,@body) nil)))\n\n", "(import adt.core :as adt)\n\n", ";; Injective mangling + Go keywords + literals + actors.\n", "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n", "  (+ type func range select))\n", "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n", "  (let* ((big 1000000000000000000000000000000)\n", "         (inf 1e999)\n", "         (ninf -1e999)\n", "         (nan (f64/ (f64 0) (f64 0)))\n", "         (raw \"a\\nb\\t\\\"", bytesByte(255), bytesByte(128), "caf", bytesByte(195), bytesByte(169), "\")\n", "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n", "         (res (adt/unwrap-pos opt 0))\n", "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n", "         (rm (recv-match\n", "               ((or 'ping 'pong) 1)\n", "               ((:after 100) 0))))\n", "    (with-arena\n", "      (catch-return\n", "        (if (> res 0)\n", "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n", "          (foo-bar 1 2 3 4))))))\n", "(def punct-arg (|-|) (+ |-| 1))\n")
	pres1 := xarParseLisp(xarStSyntheticSrc())
	pres2 := xarParseLisp(richSrc)
	if ((alHead(pres1) == nil) || (alHead(pres2) == nil)) {
		return xarStReport("go-renderer", nil, "failed to parse go self-test sources")
	} else {
		goSyn := xarStMR(alTail(pres1), "go", true)
		return xarStMRenderSrc(
			richSrc,
			alTail(pres2),
			goRich("go")(goRichAnn("go", true)),
			func() any {
				ok1, err1 := xarStGoCheckOne(td, "go_syn", goSyn)
				ok2, err2 := xarStGoCheckOne(td, "go_rich", goRich)
				ok3, err3 := xarStGoCheckOne(td, "go_rich_ann", goRichAnn)
				synChk := xarHasAll(
					goSyn,
					"// [Alien pure view (go)",
					"package alien",
					"// Alien: ",
					"type Pt struct",
					"func makePt(",
					"switch ",
					"alSym(",
					"alWrap(",
				)
				richChk := xarStMChk(
					goRich,
					_has(
						"type AdtCore__Option[A any] interface",
						"type AdtCore__None[A any] struct{}",
						"type AdtCore__Some[A any] struct",
						"type AdtCore__Result[Ok any, Err any] interface",
						"\tVal Ok\n",
						"\tMsg Err\n",
						"type AdtCore__Box[A any] struct",
						"func adt_core__whenOk(c any, body ...any)",
						"func fooBar(",
						"func foo_bar(",
						"type_ int64",
						"func_ int64",
						"range_ int64",
						"select_ int64",
						"alBigInt(\"1000000000000000000000000000000\")",
						"alInf(1)",
						"alInf(-1)",
						"\\xff\\x80",
						"alAssert(",
						"// decreases: ",
						"// !caps: !actors",
						"alFuture(",
						"alRecvTimeout(",
						"alCatchReturn(",
						"alQuasiquote(",
						"_, ok := __xar_m.(AdtCore__None[int64])",
						"_, ok := __xar_m.(AdtCore__Some[int64])",
						"if r := recover(); r != nil",
					),
					_no("alIsStruct", "func punctArg(_ ", "import \""),
				)
				docChk := alAnd(
					xarStMChk(
						goRich,
						_has(
							"// Core ADT module.\n// module adt.core\n",
							"// Generic option sum type.\ntype AdtCore__Option",
							"// Boxed value struct.\ntype AdtCore__Box",
							"// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos",
							"// Pure macro inside module.\n// macro\nfunc adt_core__whenOk",
							"// Injective mangling + Go keywords + literals + actors.\nfunc fooBar",
						),
						_no("Should NOT attach", "Detached comment"),
					),
					func() any {
						return xarHasAll(
							goRichAnn,
							"// Alien: ",
							"// Injective mangling + Go keywords + literals + actors.\nfunc fooBar",
						)
					},
				)
				ok := alAnd(
					normOk,
					func() any {
						return alAnd(
							ok1,
							func() any {
								return alAnd(
									ok2,
									func() any {
										return alAnd(
											ok3,
											func() any {
												return alAnd(synChk, func() any { return alAnd(richChk, func() any { return docChk }) })
											},
										)
									},
								)
							},
						)
					},
				)
				return xarStReport(
					"go-renderer",
					ok,
					func() any { if alTruthy(ok) { return alCat("gofmt=", xarOkstr(ok1, err1), "/", xarOkstr(ok2, err2), "/", xarOkstr(ok3, err3), ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok") }; return alCat("norm=", xarStMTf(normOk), " ok1=", xarOkstr(ok1, err1), " ok2=", xarOkstr(ok2, err2), " ok3=", xarOkstr(ok3, err3), xarStMFlags("syn"(synChk), "rich"(richChk), "doc"(docChk)), " e1=", err1, " e2=", err2, " e3=", err3) }(),
				)
			}(),
		)
	}
}

// Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`.
// !caps: (!io !fs !exec)
func xarStErl(td any) any {
	src := alCat(";;; ============================================================================\n", ";;; Section 1: Erlang self-test\n", ";;; ============================================================================\n", "\n", ";; Detached comment followed by blank line must NOT attach.\n", "\n", ";; Option ADT for testing tagged tuples.\n", "(data (Option a) (None) (Some (val a)))\n", ";; Point record.\n", "(defstruct pt x y)\n", ";; Helper with shadowed let* bindings.\n", "(def- helper-inc ((x i64))\n", "  (let* ((x (fx+ x 1))\n", "         (y (fx* x 2))\n", "         (x (fx+ y 3)))\n", "    x))\n", ";; Actor demo with spawn, send, recv-match, and timeout.\n", "(def actor-demo ((opt (Option i64))) !actors\n", "  (let* ((me (self))\n", "         (_p (spawn helper-inc (list 5)))\n", "         (_s (send me (Some 42)))\n", "         (v (match opt\n", "              (None 0)\n", "              ((Some n) :when (> n 0) n)\n", "              ((Some _) 0)))\n", "         (r (recv-match\n", "              ((Some m) :when (> m 0) m)\n", "              ((:after 100) nil))))\n", "    (if (and r (> v 0))\n", "      (+ r v 1000000000000000000000000000000)\n", "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n", "(def foo-bar (x) x)\n", "(def foo_bar (x) (+ x 1))\n", "(def case (after) (if after 1 2))\n", "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n", "(def under-arg (__) (+ __ 1))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("erlang-renderer", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		out, df, st, ef, _lines := xarRenderProgramSrc(src, forms, "erl", nil)
		outAnn := xarStMRs(src, forms, "erl", true)
		outNodoc := xarStMR(forms, "erl", nil)
		ep := xarPathJoin(td, "alien_mod.erl")
		writeFile(ep, out)
		erlcOk, erlcErr := xarValidateErl(ep, td)
		xarSafeUnlink(ep)
		xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
		okHdr := xarHasAll(
			out,
			"% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]",
			"-module(alien_mod).",
			"-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1]).",
		)
		okNoPriv := (!(alTruthy(xarStrContainsP(out, "helper_inc/1"))))
		okStructs := xarHasAll(
			out,
			"-record(pt, {x, y}).",
			"%% -type option(A) :: {none} | {some, A}.",
			"make_pt(X, Y) -> #pt{x = X, y = Y}.",
		)
		okShadow := xarHasAll(out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))")
		okActors := xarHasAll(
			out,
			"self()",
			"spawn(fun() -> helper_inc(5) end)",
			"(Me ! {some, 42})",
			"receive",
			"{some, M} when (M > 0) -> M",
			"after 100 ->",
		)
		okExprs := xarStMChk(
			out,
			_has(
				"case ",
				"true -> ",
				"false -> ",
				"1000000000000000000000000000000",
				"al_vec([1, 2])",
				"#{k => 1}",
				"al_wrap(",
				"al_truthy(",
				"case_(After) ->",
				"when ((X =/= nil) andalso (X =/= false)) -> 1",
				"when (((X_1 =/= nil) andalso (X_1 =/= false)) andalso (X_1 > 0)) -> 2",
				"under_arg(_V) ->",
			),
			_no("when al_truthy(", "when (al_truthy(", "under_arg(_)"),
		)
		okNoUnusedHelpers := (!(alTruthy(xarStrContainsP(out, "al_div("))))
		okDocs := alAnd(
			xarStMChk(
				out,
				_has(
					"%% Option ADT for testing tagged tuples.\n%% -type option(A)",
					"%% Point record.\n-record(pt, {x, y}).",
					"%% Helper with shadowed let* bindings.\n% local\n",
					"%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors",
				),
				_no("Detached comment", "Section 1: Erlang self-test"),
			),
			func() any {
				return alAnd(
					xarHasAll(outAnn, "% Alien: (def actor-demo", "%% Actor demo with spawn"),
					func() any {
						return xarStMChk(outNodoc, _has("-module(alien_mod)."), _no("%% Actor demo with spawn"))
					},
				)
			},
		)
		okCounts := ((df == 7) && (st == 2) && (ef == 1))
		ok := alAnd(
			erlcOk,
			func() any {
				return alAnd(
					okHdr,
					func() any {
						return alAnd(
							okNoPriv,
							func() any {
								return alAnd(
									okStructs,
									func() any {
										return alAnd(
											okShadow,
											func() any {
												return alAnd(
													okActors,
													func() any {
														return alAnd(
															okExprs,
															func() any {
																return alAnd(okNoUnusedHelpers, func() any { return alAnd(okDocs, func() any { return okCounts }) })
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		return xarStReport(
			"erlang-renderer",
			ok,
			func() any { if alTruthy(ok) { return alCat("erlc=", xarOkstr(erlcOk, erlcErr), " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok") }; return alCat("erlc=", xarOkstr(erlcOk, erlcErr), " err=", xarTrim(erlcErr), " hdr=", alStr(okHdr), " nopriv=", alStr(okNoPriv), " structs=", alStr(okStructs), " shadow=", alStr(okShadow), " actors=", alStr(okActors), " exprs=", alStr(okExprs), " unused=", alStr(okNoUnusedHelpers), " docs=", alStr(okDocs), " counts=", alStr(okCounts)) }(),
		)
	}
}

// Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed.
func xarStCompactShadowKeptP(src string) bool {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return nil
	} else {
		forms := alTail(pres)
		cmp, _a, _b, _c, _d := xarRenderCompact(forms, "", nil)
		cs := xarStMRcmpSrc(src, forms, nil)
		return (alTruthy(xarStrContainsP(cmp, "(map-get-or m")) &&
			alTruthy(xarStrContainsP(cs, "(map-get-or m")))
	}
}

// Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
// container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
// and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
// !caps: (!io !fs !exec)
func xarStContainersAndHelpers(td any) any {
	src := alCat("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n", "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n", "  (let* (((u (!vec i64)) v)\n", "         (a (map-get-or m \"a\" 99))\n", "         (b (get-or m \"nilk\" 99))\n", "         (c (map-get-or m \"missing\" 7))\n", "         (d (vec-get-or u -1 -1))\n", "         (e (vec-get-or u 9 -5))\n", "         (f (pvec-get-or p 0 -2))\n", "         (g (pvec-get-or p -9 -3))\n", "         (h (list-head-or xs 11))\n", "         (k (list-head-or nil 13)))\n", "    (list a b c d e f g h k)))\n", "(def parse-demo ((s str)) (try-parse-lisp s))\n", "(def run-demo ()\n", "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("containers-and-helpers", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRender(
			forms,
			py("py")(js("js"), ts("ts"), rs("rust"), goOut("go"), erlOut("erl")),
			func() any {
				cmp, _a7, _b7, _c7, _d7 := xarRenderCompact(forms, "", nil)
				return xarStMWithVal(
					td,
					(goFmtOk(goFmtErr, "ct_helpers.go", goOut, "go"))(erlcOk(erlcErr, "alien_mod.erl", erlOut, "erl")),
					func() any {
						pyb := xarWhichCached("python3", td)
						nodeb := xarWhichCached("node", td)
						pyWant := "1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok"
						jsWant := "1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok"
						pyDrv := alCat(py, "\ndef _chk(fn):\n", "    try:\n", "        fn()\n", "        return 'bad'\n", "    except TypeError:\n", "        return 'ok'\n", "print(\",\".join(map(str, run_demo()))", " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))", " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))", " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))", " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))", " + '|' + _chk(lambda: al_list_head_or('abc', -1))", " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n")
						jsDrv := alCat(js, "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n", "console.log(runDemo().map(String).join(',')", " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))", " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))", " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))", " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))", " + '|' + _chk(() => al_list_head_or('abc', -1n))", " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n")
						pr := func() any {
							if alEqual(pyb, "") {
								xarSkip("python3", "containers-and-helpers python", alCat(td, "/x"))
								return []any{0, pyWant, ""}
							} else {
								return sysExec([]any{pyb, "-"}, pyDrv)
							}
						}()
						jr := func() any {
							if alEqual(nodeb, "") {
								xarSkip("node", "containers-and-helpers node", alCat(td, "/x"))
								return []any{0, jsWant, ""}
							} else {
								return sysExec([]any{nodeb, "-"}, jsDrv)
							}
						}()
						pyOk := alAnd(
							(alHead(pr) == 0),
							func() any {
								return alAnd(
									alEqual(xarTrim(alHead(alTail(pr))), pyWant),
									func() any {
										return xarHasAll(
											py,
											"pv: list[int]",
											"uv: list[str]",
											"um: dict[str, int]",
											"pr: tuple[str, int]",
											"u: list[int] = v  # !unique",
											"try_parse_lisp(s)",
										)
									},
								)
							},
						)
						jsOk := alAnd(
							(alHead(jr) == 0),
							func() any {
								return alAnd(
									alEqual(xarTrim(alHead(alTail(jr))), jsWant),
									func() any {
										return xarStrContainsP(js, "tryParseLisp(s)")
									},
								)
							},
						)
						tsOk := xarHasAll(
							ts,
							"pv: readonly bigint[]",
							"uv: readonly string[]",
							"um: ReadonlyMap<string, bigint>",
							"pr: [string, bigint]",
							"nested: readonly (readonly bigint[])[]",
							"const u: readonly bigint[] = v; // !unique",
							"al_map_get_or",
							"al_vec_get_or",
							"al_list_head_or",
						)
						rsOk := xarHasAll(
							rs,
							"pv: Vec<i64>",
							"uv: Vec<String>",
							"um: HashMap<String, i64>",
							"pr: (String, i64)",
							"let u: Vec<i64> = v; // !unique",
							"try_parse_lisp(s)",
						)
						goOk := alAnd(
							goFmtOk,
							func() any {
								return xarHasAll(
									goOut,
									"Pv []int64",
									"Uv []string",
									"Um map[string]int64",
									"Nested [][]int64",
									"alMapGetOr(",
									"alVecGetOr(",
									"alListHeadOr(",
									"tryParseLisp(s)",
								)
							},
						)
						erlOk := alAnd(
							erlcOk,
							func() any {
								return xarHasAll(
									erlOut,
									"list(integer())",
									"#{string() => integer()}",
									"al_map_get_or(",
									"al_vec_get_or(",
									"al_list_head_or(",
									"al_try_parse_lisp(S)",
								)
							},
						)
						cmpRe := xarParseLisp(cmp)
						shOk := alAnd(
							xarStCompactShadowKeptP("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n"),
							func() any {
								return alAnd(
									xarStCompactShadowKeptP("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n"),
									func() any {
										return alAnd(
											xarStCompactShadowKeptP("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n"),
											func() any {
												return xarStCompactShadowKeptP("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n")
											},
										)
									},
								)
							},
						)
						cmpOk := alAnd(
							(!(alHead(cmpRe) == nil)),
							func() any {
								return alAnd(
									xarHasAll(
										cmp,
										"(pvec i64)",
										"(!vec i64)",
										"(!map str i64)",
										"(get-or m",
										"(vec-get-or u",
										"(pvec-get-or p",
										"(list-head-or xs",
										"(try-parse-lisp s)",
									),
									func() any {
										return shOk
									},
								)
							},
						)
						ok := alAnd(
							pyOk,
							func() any {
								return alAnd(
									jsOk,
									func() any {
										return alAnd(
											tsOk,
											func() any {
												return alAnd(
													rsOk,
													func() any {
														return alAnd(goOk, func() any { return alAnd(erlOk, func() any { return cmpOk }) })
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"containers-and-helpers",
							ok,
							func() any { if alTruthy(ok) { return "pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok" }; return alCat("py=", alStr(pyOk), ":", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", alStr(jsOk), ":", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " ts=", alStr(tsOk), " rs=", alStr(rsOk), " go=", alStr(goOk), ":", goFmtErr, " erl=", alStr(erlOk), ":", erlcErr, " cmp=", alStr(cmpOk), " sh=", alStr(shOk)) }(),
						)
					}(),
				)
			}(),
		)
	}
}

// R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback.
// !caps: (!io !fs !exec)
func xarStR410Match(td any) any {
	src := alCat("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n", "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n", "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n", "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n", "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n", "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("r4-10-match-or-cons-rust", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRender(
			forms,
			py("py")(js("js"), ts("ts"), rs("rust")),
			xarWithPyJsCheck(
				td,
				"r410",
				py,
				js,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					pyb := xarWhichCached("python3", td)
					nodeb := xarWhichCached("node", td)
					pyWant := "7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope"
					pr := func() any {
						if alEqual(pyb, "") {
							xarSkip("python3", "r4-10 python execution", alCat(td, "/x"))
							return []any{0, pyWant, ""}
						} else {
							return sysExec(
								[]any{pyb, "-"},
								alCat(py, "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), ", "fexpr(A(10, 3)), fexpr(B(3, 10)), ", "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n"),
							)
						}
					}()
					jsWant := "7,7,7,0,8,8"
					jr := func() any {
						if alEqual(nodeb, "") {
							xarSkip("node", "r4-10 node execution", alCat(td, "/x"))
							return []any{0, jsWant, ""}
						} else {
							return sysExec(
								[]any{nodeb, "-"},
								alCat(js, "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), ", "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n"),
							)
						}
					}()
					pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
					jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
					rsOk := xarStMChk(
						rs,
						_has("E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()"),
						_no("y_2", "x_2", "===", "null"),
					)
					tsOk := xarHasAll(ts, "const x = __xar_m.x;", "const y = __xar_m.y;")
					pyTxt := xarStMChk(py, _has("case A(x, y) | B(y, x):", "case [a, b, *rest]:"), _no("*["))
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(
								jsOk,
								func() any {
									return alAnd(
										pyRun,
										func() any {
											return alAnd(
												jsRun,
												func() any {
													return alAnd(rsOk, func() any { return alAnd(tsOk, func() any { return pyTxt }) })
												},
											)
										},
									)
								},
							)
						},
					)
					return xarStReport(
						"r4-10-match-or-cons-rust",
						ok,
						func() any { if alTruthy(ok) { return "or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), " py_run=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js_run=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), xarStMFlags("rs"(rsOk), "ts"(tsOk), "py_txt"(pyTxt))) }(),
					)
				}(),
			),
		)
	}
}

// Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output.
// !caps: !try
func xarStRenderRaisesP(forms any, lang any) any {
	r := xaTry(
		func() any {
			out := xarStMR(forms, lang, nil)
			return out
		},
	)
	return (!(alEq(alAt(r, 0), alSym("ok"))))
}

// Tests whether rendering fails closed for every language in a list.
// !caps: !try
func xarStRenderRaisesAllP(forms any, langs any) any {
	if (langs == nil) {
		return true
	} else if alTruthy(xarStRenderRaisesP(forms, alHead(langs))) {
		return xarStRenderRaisesAllP(forms, alTail(langs))
	} else {
		return nil
	}
}

// Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
// compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
// !caps: (!io !fs !exec !try)
func xarStElseOrPatterns(td any) any {
	src := alCat("(data Wrapper (WrapElse (item any)))\n", "(data Pair2 (P2 (a any) (b any)))\n", "(def f ()\n", "  (let ((else 1))\n", "    (list (match (WrapElse 99) ((WrapElse else) else))\n", "          (match (P2 3 4) ((P2 _ else) else))\n", "          (match 7 (else else))\n", "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n", "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n", "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n")
	nogoSrc := alCat("(data Wrapper (WrapElse (item any)))\n", "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n")
	asymSrc := "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n"
	pres := xarParseLisp(src)
	gres := xarParseLisp(nogoSrc)
	ares := xarParseLisp(asymSrc)
	if ((alHead(pres) == nil) || (alHead(gres) == nil) || (alHead(ares) == nil)) {
		return xarStReport("else-or-pattern-semantics", nil, "self-test source parse error")
	} else {
		forms := alTail(pres)
		gforms := alTail(gres)
		aforms := alTail(ares)
		return xarStMRender(
			forms,
			py("py")(js("js")),
			xarStMRender(
				gforms,
				rs("rust")(er("erl"), go_("go")),
				xarWithPyJsCheck(
					td,
					"elsepat",
					py,
					js,
					pyOk,
					pyErr,
					jsOk,
					jsErr,
					func() any {
						pyb := xarWhichCached("python3", td)
						nodeb := xarWhichCached("node", td)
						pyWant := "[99, 4, 1, 5, 8] 0 3 0"
						pr := func() any {
							if alEqual(pyb, "") {
								xarSkip("python3", "else-pattern python execution", alCat(td, "/x"))
								return []any{0, pyWant, ""}
							} else {
								return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n"))
							}
						}()
						jsWant := "99,4,1,5,8 0 3 0"
						jr := func() any {
							if alEqual(nodeb, "") {
								xarSkip("node", "else-pattern node execution", alCat(td, "/x"))
								return []any{0, jsWant, ""}
							} else {
								return sysExec(
									[]any{nodeb, "-"},
									alCat(js, "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n"),
								)
							}
						}()
						pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
						jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
						rsOk := (!(alTruthy(xarStrContainsP(rs, "WrapElse(_)"))))
						erOk := (!(alTruthy(xarStrContainsP(er, "{wrapelse, _} -> Else"))))
						goOk := xarHasAll(go_, "if __xar_v, ok := __xar_m.(", "else__2 := __xar_v.Item", "return else__2")
						rejAsym := xarStRenderRaisesAllP(aforms, []any{"py", "js", "ts", "rust", "go", "erl"})
						rejGuard := xarStRenderRaisesAllP(forms, []any{"rust", "erl"})
						ok := alAnd(
							pyOk,
							func() any {
								return alAnd(
									jsOk,
									func() any {
										return alAnd(
											pyRun,
											func() any {
												return alAnd(
													jsRun,
													func() any {
														return alAnd(
															rsOk,
															func() any {
																return alAnd(
																	erOk,
																	func() any {
																		return alAnd(goOk, func() any { return alAnd(rejAsym, func() any { return rejGuard }) })
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"else-or-pattern-semantics",
							ok,
							func() any { if alTruthy(ok) { return "nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded rust/erl binding ors fail closed" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), " py_run=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js_run=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), xarStMFlags("rs"(rsOk), "erl"(erOk), "go"(goOk), "rej_asym"(rejAsym), "rej_guard"(rejGuard))) }(),
						)
					}(),
				),
			),
		)
	}
}

// R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63.
// !caps: (!io !fs !exec)
func xarStR411Sem(td any) any {
	src := alCat("(def f ()\n", "  (list (eq t 1) (equal 1 1.0)\n", "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n", "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n", "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n", "        (+ (+) 1) (* (*) 5)\n", "        (not t) (not nil)\n", "        (int \"12abc\") (int \"abc\") (int -3.7)\n", "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n", "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n", "        (case (= 1 1) (1 10) (else 20))\n", "        (case 1.0 (1 10) (else 30))))\n", "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("r4-11-sem-parity", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRender(
			forms,
			py("py")(js("js"), ts("ts")),
			xarWithPyJsCheck(
				td,
				"r411",
				py,
				js,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					pyb := xarWhichCached("python3", td)
					nodeb := xarWhichCached("node", td)
					pyWant := "[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]"
					pr := func() any {
						if alEqual(pyb, "") {
							xarSkip("python3", "r4-11 python execution", alCat(td, "/x"))
							return []any{0, pyWant, ""}
						} else {
							return sysExec(
								[]any{pyb, "-"},
								alCat(py, "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n"),
							)
						}
					}()
					jsWant := "null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9"
					jr := func() any {
						if alEqual(nodeb, "") {
							xarSkip("node", "r4-11 node execution", alCat(td, "/x"))
							return []any{0, jsWant, ""}
						} else {
							return sysExec(
								[]any{nodeb, "-"},
								alCat(js, "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n"),
							)
						}
					}()
					pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
					jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
					tsOk := xarHasAll(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n")
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(
								jsOk,
								func() any {
									return alAnd(pyRun, func() any { return alAnd(jsRun, func() any { return tsOk }) })
								},
							)
						},
					)
					return xarStReport(
						"r4-11-sem-parity",
						ok,
						func() any { if alTruthy(ok) { return "py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), " py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " ts=", xarStMTf(tsOk)) }(),
					)
				}(),
			),
		)
	}
}

// Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
// dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
// !caps: (!io !fs !exec)
func xarStRevParity(td any) any {
	src := alCat("(data E (A (x any) (y any)) (B (y any) (x any)))\n", "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n", "(def mcons (xs)\n", "  (match xs\n", "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n", "    ((cons a (cons b rest)) (list a b rest))\n", "    (nil 'empty)\n", "    (_ 'other)))\n", "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n", "(def mguard-shadow (e)\n", "  (+ 10 (match e\n", "          ((or (A not _) (B _ not)) :when (not 1) 5)\n", "          (_ 0))))\n", "(def sem-extra ()\n", "  (list\n", "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n", "    (equal (map 1 10) (map t 10))\n", "    (equal (map 1 10) (map 1.0 10))\n", "    (equal (map 1 10) (map 1 10))\n", "    (mguard-shadow (A (lambda (z) 0) 99))\n", "    (mguard-shadow (B 99 (lambda (z) 0)))\n", "    (mguard-shadow (A (lambda (z) nil) 99))\n", "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n", "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n", "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("rev-h5-m1-m3-m4-l1-l2", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRender(
			forms,
			py("py")(js("js")),
			xarWithPyJsCheck(
				td,
				"revp",
				py,
				js,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					pyb := xarWhichCached("python3", td)
					nodeb := xarWhichCached("node", td)
					pyWant := "[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]"
					pr := func() any {
						if alEqual(pyb, "") {
							xarSkip("python3", "rev-parity python execution", alCat(td, "/x"))
							return []any{0, pyWant, ""}
						} else {
							return sysExec(
								[]any{pyb, "-"},
								alCat(py, "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n"),
							)
						}
					}()
					jsWant := "Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null"
					jr := func() any {
						if alEqual(nodeb, "") {
							xarSkip("node", "rev-parity node execution", alCat(td, "/x"))
							return []any{0, jsWant, ""}
						} else {
							return sysExec([]any{nodeb, "-"}, alCat(js, "\nconsole.log(semExtra().map(String).join(\",\"));\n"))
						}
					}()
					pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
					jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
					pyTxt := xarStMChk(py, _has("al_num_eq(", "rest = rest or None"), _no("case 1:"))
					ok := alAnd(
						pyOk,
						func() any {
							return alAnd(
								jsOk,
								func() any {
									return alAnd(pyRun, func() any { return alAnd(jsRun, func() any { return pyTxt }) })
								},
							)
						},
					)
					return xarStReport(
						"rev-h5-m1-m3-m4-l1-l2",
						ok,
						func() any { if alTruthy(ok) { return "H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok" }; return alCat(xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)), " py=", xarTrim(alHead(alTail(pr))), " ", xarTrim(nth(2, pr)), " js=", xarTrim(alHead(alTail(jr))), " ", xarTrim(nth(2, jr)), " txt=", xarStMTf(pyTxt)) }(),
					)
				}(),
			),
		)
	}
}

// Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|.
// !caps: !io
func xarStSol5Compact() any {
	src := alCat("(def q () `(defun foo () (string-append \"a\" \"b\")))\n", "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n", "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n", "(def s (|cat|) (string-append \"a\" \"b\"))\n", "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n", "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n", "(def ok-act () (string-append \"a\" \"b\"))\n")
	return xarWithParsed(
		"sol-5-compact-qq-bar",
		forms,
		src,
		xarStMRenderSrc(
			src,
			forms,
			outSrc(_cmpSrc)(outAst(_cmp)),
			func() any {
				srcOk := xarStMChk(
					outSrc,
					_has(
						"`(defun foo () (string-append \"a\" \"b\"))",
						",(cat x \"b\")",
						"`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))",
						"(quasiquote (defun bar () (string-append \"x\" \"y\")))",
						"(def s (|cat|) (string-append \"a\" \"b\"))",
						"(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
						"(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
						"(def ok-act () (cat \"a\" \"b\"))",
					),
					_no("`(def foo"),
				)
				astOk := xarStMChk(
					outAst,
					_has(
						"(quasiquote (defun foo nil (string-append \"a\" \"b\")))",
						"(unquote (cat x \"b\"))",
						"(unquote (string-append \"c\" \"d\"))",
						"(unquote (cat x \"e\"))",
						"(def s (cat) (string-append \"a\" \"b\"))",
						"(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))",
						"(def ok-act ()\n  (cat \"a\" \"b\"))",
					),
					_no("(quasiquote (def foo"),
				)
				ok := alAnd(srcOk, func() any { return astOk })
				return xarStReport(
					"sol-5-compact-qq-bar",
					ok,
					func() any { if alTruthy(ok) { return "compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders" }; return alCat("src_ok=", xarStMTf(srcOk), " ast_ok=", xarStMTf(astOk), "\nSRC:\n", outSrc, "\nAST:\n", outAst) }(),
				)
			}(),
		),
	)
}

// Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
// colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
// !caps: (!io !fs !exec)
func xarStWave2EdgeChecks(td any) (any, any) {
	src := alCat("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n", "(type (ColAlias a-b a_b) (pair a-b a_b))\n", "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n", "(def (take-uniq a) ((x !a)) -> !a x)\n", "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n", "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n", "(module Outer (module Inner (type DeepAlias i64)))\n", "(type (UnderTp _) i64)\n", "(type (UnderUse _) _)\n", "(type (ExtraList a b) (list a b))\n", "(type (ExtraPair a b c) (pair a b c))\n", "(type (ExtraStruct a b) (struct a b))\n", "(type (BadHead a) ((i64 a) i64))\n", "(type (ImpFn a b) (fn (a . b) i64))\n", "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n", "(import ValOnly)\n", "(type foo i64)\n", "(type bar foo)\n", "(type node i64)\n", "(type (list a) a)\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return nil, alTail(pres)
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cmpAst(_cmp)),
			func() any {
				pyp := xarPathJoin(td, "w2_edge.py")
				jsp := xarPathJoin(td, "w2_edge.js")
				gp := xarPathJoin(td, "w2_edge.go")
				ep := xarPathJoin(td, "alien_mod.erl")
				writeFile(pyp, py)
				writeFile(jsp, js)
				writeFile(gp, goOut)
				writeFile(ep, erlOut)
				jsOk, jsErr := xarValidateJs(jsp)
				goOk, goErr := xarValidateGo(gp)
				erlcOk, erlcErr := xarValidateErl(ep, td)
				pyb := xarWhichCached("python3", td)
				pycRes := func() any {
					if alEqual(pyb, "") {
						xarSkip("python3", "wave2-edge python compile", alCat(td, "/x"))
						return []any{0, "", ""}
					} else {
						return sysExec(
							[]any{pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", pyp},
							"",
						)
					}
				}()
				pyOk := (alHead(pycRes) == 0)
				pyErr := nth(2, pycRes)
				xarSafeUnlink(pyp)
				xarSafeUnlink(jsp)
				xarSafeUnlink(gp)
				xarSafeUnlink(ep)
				xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
				h2Ok := alAnd(
					xarHasAll(
						py,
						"AB = TypeVar(\"AB\")",
						"AB2 = TypeVar(\"AB2\")",
						"class ColBox(Generic[AB, AB2]):",
						"type ColAlias[AB, AB2] = tuple[AB, AB2]",
						"def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:",
					),
					func() any {
						return alAnd(
							xarHasAll(
								ts,
								"export type ColAlias<AB, AB2> = [AB, AB2];",
								"export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]",
							),
							func() any {
								return alAnd(
									xarHasAll(
										rs,
										"pub type ColAlias<AB, AB2> = (AB, AB2);",
										"pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)",
									),
									func() any {
										return xarHasAll(
											goOut,
											"type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }",
											"func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }",
										)
									},
								)
							},
						)
					},
				)
				m4Ok := alAnd(
					xarStrContainsP(py, "def take_uniq[A](x: A) -> A:"),
					func() any {
						return alAnd(
							xarStrContainsP(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}"),
							func() any {
								return alAnd(
									xarStrContainsP(ts, "export function takeUniq<A>(x: A): A"),
									func() any {
										return alAnd(
											xarStrContainsP(rs, "pub fn take_uniq<A>(x: A) -> A"),
											func() any {
												return alAnd(
													xarStrContainsP(goOut, "func takeUniq[A any](x A) A"),
													func() any {
														return xarStrContainsP(erlOut, "-spec take_uniq(A) -> A.")
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				m6Ok := xarStMChk(cmpAst, _has("(fn ()"), _no("(fn nil"))
				m8Ok := xarStrContainsP(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64")
				erlOk := alAnd(
					erlcOk,
					func() any {
						return alAnd(
							(!(alTruthy(xarStrContainsP(erlcErr, "local redefinition of built-in type")))),
							func() any {
								return xarStMChk(
									erlOut,
									_has(
										"inner__deepalias/0",
										"-type inner__deepalias() :: integer().",
										"-type undertp(_V) :: integer().",
										"-type underuse(_V) :: _V.",
										"-type extralist(A, _B) :: list(A).",
										"-type extrapair(A, B, _C) :: {A, B}.",
										"-type extrastruct(_A, _B) :: any().",
										"-type badhead(_A) :: any().",
										"-type impfn(_A, _B) :: fun(() -> integer()).",
										"-type foo() :: integer().",
										"-type bar() :: foo().",
										"%% -type node() :: integer().",
										"%% -type list(A) :: A.",
									),
									_no("valonly__foo()", "node/0", "list/1"),
								)
							},
						)
					},
				)
				ok := alAnd(
					pyOk,
					func() any {
						return alAnd(
							jsOk,
							func() any {
								return alAnd(
									goOk,
									func() any {
										return alAnd(
											erlOk,
											func() any {
												return alAnd(
													h2Ok,
													func() any {
														return alAnd(m4Ok, func() any { return alAnd(m6Ok, func() any { return m8Ok }) })
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				return alValues(ok, func() any { if alTruthy(ok) { return "" }; return alCat("edge[py=", xarOkstr(pyOk, pyErr), " js=", xarOkstr(jsOk, jsErr), " go=", xarOkstr(goOk, goErr), " erlc=", xarOkstr(erlcOk, erlcErr), xarStMFlags("h2"(h2Ok), "m4"(m4Ok), "m6"(m6Ok), "m8"(m8Ok), "erl"(erlOk)), "]") }())
			}(),
		)
	}
}

// Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
// and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
// !caps: (!io !fs !exec)
func xarStWave2Typing(td any) any {
	src := alCat(";; Integer score alias.\n", "(type Score i64)\n", ";; String-to-i64 environment map.\n", "(type Env (map str i64))\n", "(type (Table v) (map str v))\n", "(type Thunk (fn () i64))\n", "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n", "(type (Phantom v) i64)\n", ";; Swap the two elements of a pair.\n", "(def (swap a b) ((p (pair a b))) -> (pair b a)\n", "  (cons (cdr p) (car p)))\n", "(def- (id t) ((x t)) -> t\n", "  (let (((y t) x)) y))\n", "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n", "  (f x))\n", "(defun-local (const-fn a b) ((x a) (y b)) -> a\n", "  x)\n", "(def run-thunk ((f (fn () i64))) -> Score\n", "  (f))\n", "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n", "  (f n s))\n", "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n", "  (list (f (car xs))))\n", "(def lookup-score ((e Env) (k str)) -> Score\n", "  (map-get-or e k 0))\n", "(def pvec-erl-ops ((p (pvec i64))) -> i64\n", "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n", "(module PolyMod\n", "  (export mswap mid BoxTable)\n", "  (type (BoxTable v) (map str v))\n", "  ;; Module-scoped generic swap.\n", "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n", "    (cons (cdr p) (car p)))\n", "  (def (mid a) ((x a)) -> a x))\n", "(def use-mod ()\n", "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n", "        (const-fn 7 \"ok\")\n", "        (run-thunk (lambda () 99))\n", "        (id 5)\n", "        (PolyMod/mid 20)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("wave2-typing-all-langs", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(
				js("js"),
				ts("ts"),
				rs("rust"),
				goOut(_go),
				erlOut("erl"),
				cmpSrc(_cmpSrc),
				cmpAst(_cmp),
			),
			xarWithPyJsCheck(
				td,
				"w2ty",
				py,
				js,
				pySynOk,
				pySynErr,
				jsSynOk,
				jsSynErr,
				xarStMWithVal(
					td,
					(goFmtOk(goFmtErr, "w2_typing.go", goOut, "go"))(erlcOk(erlcErr, "alien_mod.erl", erlOut, "erl")),
					func() any {
						pyb := xarWhichCached("python3", td)
						nodeb := xarWhichCached("node", td)
						pyWant := "[42, 7, 99, 5, 20]"
						jsWant := "42,7,99,5,20"
						pr := func() any {
							if alEqual(pyb, "") {
								xarSkip("python3", "wave2-typing python", alCat(td, "/x"))
								return []any{0, pyWant, ""}
							} else {
								return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(use_mod())\n"))
							}
						}()
						jr := func() any {
							if alEqual(nodeb, "") {
								xarSkip("node", "wave2-typing node", alCat(td, "/x"))
								return []any{0, jsWant, ""}
							} else {
								return sysExec([]any{nodeb, "-"}, alCat(js, "\nconsole.log(useMod().map(String).join(','));\n"))
							}
						}()
						pyRun := ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
						jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
						pyChk := xarHasAll(
							py,
							"# Integer score alias.\ntype Score = int",
							"# String-to-i64 environment map.\ntype Env = dict[str, int]",
							"type Table[V] = dict[str, V]",
							"type Thunk = Callable[[], int]",
							"type Mapper[A, B] = Callable[[list[A], Callable[[A], B]], list[B]]",
							"# Swap the two elements of a pair.\ndef swap[A, B](p: tuple[A, B]) -> tuple[B, A]:",
							"def id[T](x: T) -> T:",
							"y: T = x",
							"def apply_fn[A, B](f: Callable[[A], B], x: A) -> B:",
							"def run_thunk(f: Callable[[], int]) -> Score:",
							"def combine2(f: Callable[[int, str], bool], n: int, s: str) -> bool:",
							"type Polymod__BoxTable[V] = dict[str, V]",
							"def polymod__mswap[A, B](p: tuple[A, B]) -> tuple[B, A]:",
							"polymod__mid(",
						)
						jsChk := xarHasAll(
							js,
							"/** @typedef {bigint} Score */",
							"/** @typedef {ReadonlyMap<string, bigint>} Env */",
							"/** @template V @typedef {ReadonlyMap<string, V>} Table */",
							"/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)",
							"/** @template T @param {T} x @returns {T} */\nfunction id(x)",
							"/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */",
							"/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)",
						)
						tsChk := xarHasAll(
							ts,
							"export type Score = bigint;",
							"export type Env = ReadonlyMap<string, bigint>;",
							"export type Table<V> = ReadonlyMap<string, V>;",
							"export type Thunk = (() => bigint);",
							"export type Mapper<A, B> = ((a0: readonly A[], a1: ((a0: A) => B)) => readonly B[]);",
							"export function swap<A, B>(p: [A, B]): [B, A]",
							"function id<T>(x: T): T",
							"const y: T = x;",
							"export function runThunk(f: (() => bigint)): Score",
							"export function combine2(f: ((a0: bigint, a1: string) => boolean), n: bigint, s: string): boolean",
							"export namespace polymod",
							"export type BoxTable<V> = ReadonlyMap<string, V>;",
							"export function mswap<A, B>(p: [A, B]): [B, A]",
						)
						rsChk := xarHasAll(
							rs,
							"pub type Score = i64;",
							"pub type Env = HashMap<String, i64>;",
							"pub type Table<V> = HashMap<String, V>;",
							"pub type Thunk = Box<dyn Fn() -> i64>;",
							"pub type Mapper<A, B> = Box<dyn Fn(Vec<A>, Box<dyn Fn(A) -> B>) -> Vec<B>>;",
							"pub fn swap<A, B>(p: (A, B)) -> (B, A)",
							"fn id<T>(x: T) -> T",
							"let y: T = x;",
							"pub fn run_thunk(f: impl Fn() -> i64) -> Score",
							"pub fn combine2(f: impl Fn(i64, String) -> bool, n: i64, s: String) -> bool",
							"pub mod polymod",
							"pub type BoxTable<V> = HashMap<String, V>;",
							"pub fn mswap<A, B>(p: (A, B)) -> (B, A)",
						)
						goChk := xarHasAll(
							goOut,
							"type Score = int64",
							"type Env = map[string]int64",
							"type Table[V any] = map[string]V",
							"type Thunk = func() int64",
							"type Mapper[A any, B any] = func([]A, func(A) B) []B",
							"func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }",
							"func id[T any](x T) T",
							"func runThunk(f func() int64) Score",
							"func combine2(f func(int64, string) bool, n int64, s string) bool",
							"type Polymod__BoxTable[V any] = map[string]V",
							"func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }",
						)
						erlChk := xarHasAll(
							erlOut,
							"-export_type([score/0, env/0, table/1, thunk/0, mapper/2, phantom/1, polymod__boxtable/1]).",
							"-type score() :: integer().",
							"-type env() :: #{string() => integer()}.",
							"-type table(V) :: #{string() => V}.",
							"-type thunk() :: fun(() -> integer()).",
							"-type mapper(A, B) :: fun((list(A), fun((A) -> B)) -> list(B)).",
							"-type phantom(_V) :: integer().",
							"-type polymod__boxtable(V) :: #{string() => V}.",
							"-spec swap({A, B}) -> {B, A}.",
							"-spec id(T) -> T.",
							"-spec run_thunk(fun(() -> integer())) -> score().",
							"-spec combine2(fun((integer(), string()) -> boolean()), integer(), string()) -> boolean().",
							"polymod__mswap/1",
							"-spec polymod__mswap({A, B}) -> {B, A}.",
							"al_vecp(P)",
							"al_len(P)",
							"al_at(P, 0)",
						)
						cmpSrcOk := alAnd(
							(!(alHead(xarParseLisp(cmpSrc)) == nil)),
							func() any {
								return xarStMChk(
									cmpSrc,
									_has(
										"(type Score i64)",
										"(type Env (map str i64))",
										"(type (Table v) (map str v))",
										"(type Thunk (fn () i64))",
										"(def (swap a b) ((p (pair a b))) -> (pair b a)",
										"(def- (id t) ((x t)) -> t",
										"(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b",
										"(def- (const-fn a b) ((x a) (y b)) -> a",
									),
									_no("(defun ", "(defun-local "),
								)
							},
						)
						cmpAstOk := alAnd(
							(!(alHead(xarParseLisp(cmpAst)) == nil)),
							func() any {
								return xarStMChk(
									cmpAst,
									_has(
										"(type score i64)",
										"(type env (map str i64))",
										"(type (table v) (map str v))",
										"(type thunk (fn () i64))",
										"(def (swap a b)",
										"(def- (id t)",
										"(def (apply-fn a b)",
										"(def- (const-fn a b)",
									),
									_no("(fn nil ", "(defun ", "(defun-local "),
								)
							},
						)
						ok := alAnd(
							pySynOk,
							func() any {
								return alAnd(
									jsSynOk,
									func() any {
										return alAnd(
											goFmtOk,
											func() any {
												return alAnd(
													erlcOk,
													func() any {
														return alAnd(
															pyRun,
															func() any {
																return alAnd(
																	jsRun,
																	func() any {
																		return alAnd(
																			pyChk,
																			func() any {
																				return alAnd(
																					jsChk,
																					func() any {
																						return alAnd(
																							tsChk,
																							func() any {
																								return alAnd(
																									rsChk,
																									func() any {
																										return alAnd(
																											goChk,
																											func() any {
																												return alAnd(erlChk, func() any { return alAnd(cmpSrcOk, func() any { return cmpAstOk }) })
																											},
																										)
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						edgeOk, edgeErr := xarStWave2EdgeChecks(td)
						allOk := alAnd(ok, func() any { return edgeOk })
						return xarStReport(
							"wave2-typing-all-langs",
							allOk,
							func() any {
								if alTruthy(allOk) {
									return "fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok"
								} else {
									return alCat(xarStMOkstrs(
										"py_syn"(pySynOk, pySynErr),
										"js_syn"(jsSynOk, jsSynErr),
										"gofmt"(goFmtOk, goFmtErr),
										"erlc"(erlcOk, erlcErr),
									), " py_run=", func() any { if alTruthy(pyRun) { return "t" }; return alCat("nil:", xarTrim(alHead(alTail(pr))), "|", xarTrim(nth(2, pr))) }(), " js_run=", func() any { if alTruthy(jsRun) { return "t" }; return alCat("nil:", xarTrim(alHead(alTail(jr))), "|", xarTrim(nth(2, jr))) }(), xarStMFlags(
										"py"(pyChk),
										"js"(jsChk),
										"ts"(tsChk),
										"rs"(rsChk),
										"go"(goChk),
										"erl"(erlChk),
										"cmp_src"(cmpSrcOk),
										"cmp_ast"(cmpAstOk),
									), " ", edgeErr)
								}
							}(),
						)
					}(),
				),
			),
		)
	}
}

// Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair.
// !caps: (!io !fs !exec !try)
func xarStSol1ShebangEof(td any) any {
	selfR := xaTry(
		func() any {
			return sysReadlink("/proc/self/exe")
		},
	)
	selfExe := func() any { if (alEq(alAt(selfR, 0), alSym("ok")) && stringp(alAt(selfR, 1)) && (alLen(alAt(selfR, 1)) > 0)) { return alAt(selfR, 1) }; return alHead(sysArgv()) }()
	fSb := xarPathJoin(td, "shebang.aln")
	fOut := xarPathJoin(td, "out.bin")
	fCmp := xarPathJoin(td, "cmp.bin")
	uDir := xarPathJoin(td, "u")
	_w := writeFile(fSb, "#!")
	_mu := sysMkdir(uDir)
	rPipe := sysExec([]any{selfExe, "--lang", "compact", "--file", fSb}, "")
	rFile := sysExec(
		[]any{"/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", selfExe, fSb, fOut},
		"",
	)
	fileBytes := func() any { if (alHead(rFile) == 0) { return readFile(fOut) }; return "" }()
	rCmp := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"",
			"_",
			selfExe,
			fSb,
			fCmp,
		},
		"",
	)
	cmpBytes := func() any { if (alHead(rCmp) == 0) { return readFile(fCmp) }; return "" }()
	rUnlk := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
			"_",
			selfExe,
			fSb,
			uDir,
		},
		"",
	)
	uEntries := sysReaddir(uDir)
	rSock := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
			"_",
			selfExe,
			fSb,
		},
		"",
	)
	ok := ((alHead(rPipe) == 0) &&
		alEqual(alHead(alTail(rPipe)), "#!") &&
		(alHead(rFile) == 0) &&
		alEqual(fileBytes, "#!") &&
		(alHead(rCmp) == 0) &&
		alEqual(cmpBytes, "#!AFTER\n") &&
		(alHead(rUnlk) == 0) &&
		alEqual(alHead(alTail(rUnlk)), "#!") &&
		(uEntries == nil) &&
		(alHead(rSock) == 0))
	return xarStReport(
		"sol-1-shebang-eof-stdout",
		ok,
		func() any { if alTruthy(ok) { return "compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair" }; return alCat("pipe=", formatSexp(alHead(alTail(rPipe))), " file=", formatSexp(fileBytes), " cmp=", formatSexp(cmpBytes), " unlk=", formatSexp(alHead(alTail(rUnlk))), " u-ent=", formatSexp(uEntries), " sock-rc=", alStr(alHead(rSock))) }(),
	)
}

// Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
// `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
// !caps: (!io !fs !exec !try)
func xarStNeonN23N24N25(td any) any {
	srcMac := alCat(";; Top-level addition macro.\n", "(defmacro add-mac (a b) `(+ ,a ,b))\n", ";; Module with macros.\n", "(module m_mac\n", "  (import result)\n", "  (export try-it when-mac)\n", "  ;; Captures thunk error.\n", "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n", "  ;; Conditional sequence macro.\n", "  (defmacro when-mac (c &rest body)\n", "    (cond\n", "      ((null body) `(if ,c nil nil))\n", "      (t `(if ,c (progn ,@body) nil)))))\n")
	srcMacRs := alCat(";; Typed top-level macro.\n", "(defmacro id-num ((x i64)) -> i64 x)\n", "(module m_typed\n", "  ;; Typed module macro.\n", "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n")
	srcTs := alCat(";; First module doc.\n", "(module mod_a\n", "  (import result)\n", "  (import exp.str :as s)\n", "  (import exp.path :only (join))\n", "  ;; Child doc after imports.\n", "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n", ";; Second module doc.\n", "(module mod_b\n", "  (import exp.str :as s)\n", "  (module inner_b\n", "    (import exp.json :as j)\n", "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n")
	srcRsLet := alCat("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n", "  (let (((h (fn (i64) i64)) g)) h))\n", "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n", "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n", "(def fc () -> i64\n", "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n", "(def fc-ret () -> (fn (i64) i64)\n", "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n", "(def fc-cap ((a i64)) -> i64\n", "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n", "(type F1 (fn (i64) i64))\n", "(def fc-ho ((cb F1)) -> i64\n", "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n", "    (funcall h cb 41)))\n", "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n", "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n", "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n", "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n", "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n", "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n")
	pMac := xarParseLisp(srcMac)
	pMrs := xarParseLisp(srcMacRs)
	pTs := xarParseLisp(srcTs)
	pLet := xarParseLisp(srcRsLet)
	if ((alHead(pMac) == nil) ||
		(alHead(pMrs) == nil) ||
		(alHead(pTs) == nil) ||
		(alHead(pLet) == nil)) {
		return xarStReport("neon-n23-n24-n25", nil, "parse failure in regression test sources")
	} else {
		return xarStMRenderSrc(
			srcMac,
			alTail(pMac),
			mPy("py")(mJs("js"), mTs("ts"), mRs("rust")),
			func() any {
				mrsOut := xarStMRs(srcMacRs, alTail(pMrs), "rust", nil)
				tsOut := xarStMRs(srcTs, alTail(pTs), "ts", nil)
				letRs := xarStMRs(srcRsLet, alTail(pLet), "rust", nil)
				return xarWithPyJsCheck(
					td,
					"n23m",
					mPy,
					mJs,
					pyOk,
					pyErr,
					jsOk,
					jsErr,
					xarStMWithVal(
						td,
						(mtsOk(mtsErr, "n23_mac.ts", mTs, "ts"))(
							tsOk(tsErr, "n24_hoist.ts", tsOut, "ts"),
							mrsOk(mrsErr, "n23_typed_mac.rs", mrsOut, "rust"),
							lrsOk(lrsErr, "n25_let_fn.rs", letRs, "rust"),
						),
						func() any {
							n23Chk := alAnd(
								(!(alTruthy(xarStrContainsP(mPy, "defmacro(")))),
								func() any {
									return alAnd(
										(!(alTruthy(xarStrContainsP(mJs, "defmacro(")))),
										func() any {
											return alAnd(
												(!(alTruthy(xarStrContainsP(mTs, "defmacro(")))),
												func() any {
													return alAnd(
														(!(alTruthy(xarStrContainsP(mRs, "defmacro(")))),
														func() any {
															return alAnd(
																xarHasAll(
																	mPy,
																	"# Top-level addition macro.\n# macro\ndef add_mac(a, b):",
																	"# macro\ndef m_mac__try_it(thunk):",
																	"# macro\ndef m_mac__when_mac(c, *body):",
																),
																func() any {
																	return alAnd(
																		xarHasAll(
																			mJs,
																			"/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)",
																			"// macro\nfunction m_mac__whenMac(c, ...body)",
																		),
																		func() any {
																			return alAnd(
																				xarHasAll(
																					mTs,
																					"import * as result from \"./result\";",
																					"// macro\nexport function addMac(a: unknown, b: unknown): unknown",
																					"  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown",
																				),
																				func() any {
																					return xarHasAll(
																						mRs,
																						"/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val",
																						"    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val",
																						"    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val",
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							impSPos := stringFind(tsOut, "import * as s from \"./exp/str\";", 0)
							impSDup := func() any { if (impSPos < 0) { return -1 }; return stringFind(tsOut, "import * as s from \"./exp/str\";", alWrap((impSPos + 1))) }()
							nsAPos := stringFind(tsOut, "/** First module doc. */\nexport namespace mod_a", 0)
							impJPos := stringFind(tsOut, "import * as j from \"./exp/json\";", 0)
							nsBPos := stringFind(tsOut, "/** Second module doc. */\nexport namespace mod_b", 0)
							n24Chk := alAnd(
								(impSPos >= 0),
								func() any {
									return alAnd(
										(impSDup < 0),
										func() any {
											return alAnd(
												(nsAPos >= 0),
												func() any {
													return alAnd(
														(impSPos < nsAPos),
														func() any {
															return alAnd(
																(impJPos >= 0),
																func() any {
																	return alAnd(
																		(nsBPos >= 0),
																		func() any {
																			return alAnd(
																				(impJPos < nsBPos),
																				func() any {
																					return xarStMChk(
																						tsOut,
																						_has(
																							"import * as result from \"./result\";",
																							"import { join } from \"./exp/path\";",
																							"  /** Child doc after imports. */\n  export function fa(",
																						),
																						_no("  import "),
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							n25Chk := xarStMChk(
								letRs,
								_has(
									"let h = g;",
									"let k = h;",
									"let h = (|x: i64| -> i64 {",
									"let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;",
									"let q: (Box<dyn Fn(i64) -> i64>, i64) = p;",
								),
								_no("let h: impl Fn", "let k: impl Fn"),
							)
							ok := alAnd(
								pyOk,
								func() any {
									return alAnd(
										jsOk,
										func() any {
											return alAnd(
												mtsOk,
												func() any {
													return alAnd(
														tsOk,
														func() any {
															return alAnd(
																mrsOk,
																func() any {
																	return alAnd(
																		lrsOk,
																		func() any {
																			return alAnd(n23Chk, func() any { return alAnd(n24Chk, func() any { return n25Chk }) })
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							return xarStReport(
								"neon-n23-n24-n25",
								ok,
								func() any {
									if alTruthy(ok) {
										return "N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings"
									} else {
										return alCat(xarStMOkstrs(
											"py"(pyOk, pyErr),
											"js"(jsOk, jsErr),
											"mts"(mtsOk, mtsErr),
											"ts"(tsOk, tsErr),
											"mrs"(mrsOk, mrsErr),
											"lrs"(lrsOk, lrsErr),
										), xarStMFlags("n23"(n23Chk), "n24"(n24Chk), "n25"(n25Chk)), " errs=", pyErr, "|", jsErr, "|", mtsErr, "|", tsErr, "|", mrsErr, "|", lrsErr)
									}
								}(),
							)
						}(),
					),
				)
			}(),
		)
	}
}

// Wave-T7 typing & effect parity: `(values ...)`, typed `bind`/`mv-let`, `(? T)` + narrowing,
// typed `lambda`, effect-polymorphic `(def (f a b !e) ... !e)`, 3-arg `(fn ... eff)`, `(future T)`/bare `future`,
// and `(tuple ...)` across all 7 targets with live python3, node, TS, gofmt, and erlc checks.
// !caps: (!io !fs !exec)
func xarStT7TypesAllLangs(td any) any {
	src := alCat("(data (Option a) None (Some (val a)))\n", "(type MaybeInt (? i64))\n", "(type MaybeFn (? (fn (i64) i64)))\n", "(type Triple (tuple i64 str bool))\n", "(type Single (tuple i64))\n", "(type IntFut (future i64))\n", "(type AnyFut future)\n", "(type PureThunk (fn () i64 ()))\n", "(type IoCb (fn (i64) str !io))\n", "(type RetOne (values i64))\n", "(type RetTwo (values i64 str))\n", "(type (EffAlias a !e) (fn (a) a !e))\n", "(type LongFnEmptyEff (fn (VeryLongTypeNameOne VeryLongTypeNameTwo VeryLongTypeNameThree) VeryLongReturnTypeName ()))\n", "(def !reset ((b i64)) -> i64 (+ b 1))\n", "(def keep-bang-call ((!buf i64)) -> i64\n", "  (!reset !buf)\n", "  !buf)\n", "(def single-val ((n i64)) -> (values i64)\n", "  (values n))\n", "(def empty-vals () -> (values)\n", "  (values))\n", "(def use-single-bind ((n i64)) -> i64\n", "  (+ 1 (bind ((a i64)) (single-val n) a)))\n", "(def maybe-inc ((x (? i64)) (xs (list (? i64)))) -> (? i64)\n", "  (if (null x) nil (+ x 1)))\n", "(def pair-vals ((n i64)) -> (values i64 str)\n", "  (values (+ n 1) \"ok\"))\n", "(def use-typed-bind ((n i64)) -> i64\n", "  (bind ((a i64) (b str)) (pair-vals n)\n", "    (mv-let ((c i64) d) (values a (len b))\n", "      (+ c d))))\n", "(def use-typed-lambda ((n i64)) -> i64\n", "  (let ((add (lambda ((x i64) y) -> i64 (+ x y)))\n", "        (inc (lambda ((z i64)) (+ z 1))))\n", "    (funcall add (funcall inc n) 10)))\n", "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n", "  (match o\n", "    (None None)\n", "    ((Some v) (Some (funcall f v)))))\n", "(def (with-io-eff a !e) ((f (fn (a) a (!io !e))) (x a)) -> a (!io !e)\n", "  (funcall f x))\n", "(def run-pure-cb ((f (fn () i64 ()))) -> i64 (!pure)\n", "  (funcall f))\n", "(def mk-triple () -> (tuple i64 str bool)\n", "  #(1 \"hi\" t))\n", "(def mk-single ((n i64)) -> (tuple i64)\n", "  #(n))\n", "(def fut-pass ((ft (future i64)) (raw future)) -> (future i64)\n", "  (if (null raw) ft ft))\n", "(def t7-demo () -> i64\n", "  (let* ((a (use-typed-bind 10))\n", "         (b (use-typed-lambda 5))\n", "         (c (maybe-inc 3 nil))\n", "         (d (run-pure-cb (lambda () -> i64 7)))\n", "         (e (use-single-bind 2))\n", "         (f (keep-bang-call 4)))\n", "    (+ (+ (+ a b) (+ c d)) (+ e f))))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("t7-types-all-langs", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(
				js("js"),
				ts("ts"),
				rs("rust"),
				goOut(_go),
				erlOut("erl"),
				cmpSrc(_cmpSrc),
				cmpAst(_cmp),
			),
			xarWithPyJsCheck(
				td,
				"t7ty",
				py,
				js,
				pySynOk,
				pySynErr,
				jsSynOk,
				jsSynErr,
				xarStMWithVal(
					td,
					(tsOk(tsErr, "t7_typing.ts", ts, "ts"))(
						goOk(goErr, "t7_typing.go", goOut, "go"),
						erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
					),
					func() any {
						pyb := xarWhichCached("python3", td)
						nodeb := xarWhichCached("node", td)
						pyWant := "47"
						jsWant := "47"
						pr := func() any {
							if alEqual(pyb, "") {
								xarSkip("python3", "t7-types python", alCat(td, "/x"))
								return []any{0, pyWant, ""}
							} else {
								return sysExec([]any{pyb, "-"}, alCat(py, "\nprint(t7_demo())\n"))
							}
						}()
						jr := func() any {
							if alEqual(nodeb, "") {
								xarSkip("node", "t7-types node", alCat(td, "/x"))
								return []any{0, jsWant, ""}
							} else {
								return sysExec([]any{nodeb, "-"}, alCat(js, "\nconsole.log(String(t7Demo()));\n"))
							}
						}()
						pyAnySrc := "(def any-tup ((x tuple) (y (? any))) -> (? any) (if (null y) nil x))\n"
						pyAnyP := xarParseLisp(pyAnySrc)
						pyAnyOk := func() any {
							if ((alHead(pyAnyP) == nil) || alEqual(pyb, "")) {
								return true
							} else {
								pya := xarStMRs(pyAnySrc, alTail(pyAnyP), "py", nil)
								rr := sysExec([]any{pyb, "-"}, alCat(pya, "\nprint(any_tup((1,), 2))\n"))
								return ((alHead(rr) == 0) && alEqual(xarTrim(alHead(alTail(rr))), "(1,)"))
							}
						}()
						pyRun := alAnd(
							pyAnyOk,
							func() any {
								return ((alHead(pr) == 0) && alEqual(xarTrim(alHead(alTail(pr))), pyWant))
							},
						)
						jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), jsWant))
						pyChk := xarStMChk(
							py,
							_has(
								"| 2 effectful]",
								"_bangreset(_bangbuf)",
								"type MaybeInt = int | None",
								"type Triple = tuple[int, str, bool]",
								"type Single = tuple[int]",
								"type IntFut = Future[int]",
								"type AnyFut = Future[Any]",
								"type PureThunk = Callable[[], int]",
								"type IoCb = Callable[[int], str]",
								"type RetOne = int",
								"type RetTwo = tuple[int, str]",
								"def maybe_inc(x: int | None, xs: list[int | None]) -> int | None:",
								"a, b = pair_vals(n)",
								"c, d = (a, al_len(b))",
								"add = (lambda x, y: (x + y))",
								"inc = (lambda z: (z + 1))",
								"# !caps: !e\ndef option_map[A, B](o: Option[A], f: Callable[[A], B]) -> Option[B]:",
								"# !caps: (!io !e)\ndef with_io_eff[A](f: Callable[[A], A], x: A) -> A:",
								"def fut_pass(ft: Future[int], raw: Future[Any]) -> Future[int]:",
							),
							_no("def option_map[A, B,", "# !caps: (!reset !buf)"),
						)
						jsChk := xarStMChk(
							js,
							_has(
								"@typedef {(bigint | null)} MaybeInt",
								"@typedef {[bigint, string, boolean]} Triple",
								"@typedef {Promise<bigint>} IntFut",
								"@typedef {Promise<any>} AnyFut",
								"const [a, b] = pairVals(n);",
								"const [c, d] = [a, al_len(b)];",
								"const a = singleVal(n);",
								"const add = ((x, y) => {",
								"@template A, B",
								"@caps !e",
								"function optionMap(o, f)",
							),
							_no("@template A, B,", "@caps (!reset !buf)"),
						)
						tsChk := xarStMChk(
							ts,
							_has(
								"export type MaybeInt = bigint | null;",
								"export type MaybeFn = ((a0: bigint) => bigint) | null;",
								"export type Triple = [bigint, string, boolean];",
								"export type Single = [bigint];",
								"export type IntFut = Promise<bigint>;",
								"export type AnyFut = Promise<any>;",
								"export type PureThunk = (() => bigint);",
								"export type IoCb = ((a0: bigint) => string);",
								"export type RetOne = bigint;",
								"export type RetTwo = [bigint, string];",
								"export function singleVal(n: bigint): bigint {\n  return n;",
								"const a: bigint = singleVal(n);",
								"export function maybeInc(x: bigint | null, xs: readonly (bigint | null)[]): bigint | null",
								"const [a, b]: [bigint, string] = pairVals(n);",
								"const [c, d]: [bigint, unknown] = [a, al_len(b)];",
								"const add = ((x: bigint, y: any): bigint => {",
								"const inc = ((z: bigint) => {",
								"/** @caps !e */\nexport function optionMap<A, B>(o: Option<A>, f: ((a0: A) => B)): Option<B>",
								"/** @caps (!io !e) */\nexport function withIoEff<A>(f: ((a0: A) => A), x: A): A",
							),
							_no("optionMap<A, B,"),
						)
						rsChk := xarStMChk(
							rs,
							_has(
								"pub type MaybeInt = Option<i64>;",
								"pub type Triple = (i64, String, bool);",
								"pub type Single = (i64,);",
								"pub type IntFut = Future<i64>;",
								"pub type AnyFut = Future<Value>;",
								"pub type PureThunk = Box<dyn Fn() -> i64>;",
								"pub type IoCb = Box<dyn Fn(i64) -> String>;",
								"pub type RetOne = i64;",
								"pub type RetTwo = (i64, String);",
								"let (a, b): (i64, String) = pair_vals(n);",
								"let (c, d): (i64, _) = (a, b.len());",
								"let add = (|x: i64, y| -> i64 {",
								"let inc = (|z: i64| {",
								"// !caps: !e\npub fn option_map<A, B>(o: Option<A>, f: impl Fn(A) -> B) -> Option<B>",
								"// !caps: (!io !e)\npub fn with_io_eff<A>(f: impl Fn(A) -> A, x: A) -> A",
							),
							_no("option_map<A, B,"),
						)
						goChk := xarStMChk(
							goOut,
							_has(
								"type MaybeInt = *int64",
								"type Triple = []any",
								"type Single = []any",
								"type IntFut = any",
								"type AnyFut = any",
								"type PureThunk = func() int64",
								"type IoCb = func(int64) string",
								"type RetOne = int64",
								"func emptyVals() any {",
								"func maybeInc(x *int64, xs []*int64) *int64",
								"func pairVals(n int64) (int64, string)",
								"a, b := pairVals(n)",
								"c, d := a, alLen(b)",
								"add := func(x int64, y any) int64 {",
								"// !caps: !e\nfunc optionMap[A any, B any](o Option[A], f func(A) B) Option[B]",
								"// !caps: (!io !e)\nfunc withIoEff[A any](f func(A) A, x A) A",
							),
							_no("optionMap[A any, B any,"),
						)
						erlChk := xarStMChk(
							erlOut,
							_has(
								"-type effalias(A) :: fun((A) -> A).",
								"-type maybeint() :: integer() | nil.",
								"-type triple() :: {integer(), string(), boolean()}.",
								"-type single() :: {integer()}.",
								"-type intfut() :: any().",
								"-type anyfut() :: any().",
								"-type purethunk() :: fun(() -> integer()).",
								"-type iocb() :: fun((integer()) -> string()).",
								"-type retone() :: integer().",
								"-type rettwo() :: {integer(), string()}.",
								"% -spec maybe_inc(integer() | nil, list(integer() | nil)) -> integer() | nil.",
								"% -spec pair_vals(integer()) -> {integer(), string()}.",
								"{values, A, B} = pair_vals(N)",
								"Add = fun(X, Y) -> (X + Y) end",
								"% !caps: !e\n% -spec option_map(option(A), fun((A) -> B)) -> option(B).",
								"% !caps: (!io !e)\n% -spec with_io_eff(fun((A) -> A), A) -> A.",
							),
							_no("effalias(A,"),
						)
						cmpOk := alAnd(
							(!(alHead(xarParseLisp(cmpSrc)) == nil)),
							func() any {
								return alAnd(
									(!(alHead(xarParseLisp(cmpAst)) == nil)),
									func() any {
										return alAnd(
											(!(alTruthy(xarStrContainsP(cmpAst, "verylongreturntypename\n      nil")))),
											func() any {
												return alAnd(
													xarHasAll(
														cmpSrc,
														"(? i64)",
														"(tuple i64 str bool)",
														"(future i64)",
														"(fn () i64 ())",
														"(fn (a) b !e)",
														"(def (option-map a b !e)",
														"(lambda ((x i64) y) -> i64",
														"(bind ((a i64) (b str))",
													),
													func() any {
														return xarHasAll(
															cmpAst,
															"(? i64)",
															"(tuple i64 str bool)",
															"(future i64)",
															"(fn () i64 ())",
															"(fn (a) b !e)",
															"(def (option-map a b !e)",
															"(lambda ((x i64) y) -> i64",
															"(bind ((a i64) (b str))",
														)
													},
												)
											},
										)
									},
								)
							},
						)
						ok := alAnd(
							pySynOk,
							func() any {
								return alAnd(
									jsSynOk,
									func() any {
										return alAnd(
											tsOk,
											func() any {
												return alAnd(
													goOk,
													func() any {
														return alAnd(
															erlOk,
															func() any {
																return alAnd(
																	pyRun,
																	func() any {
																		return alAnd(
																			jsRun,
																			func() any {
																				return alAnd(
																					pyChk,
																					func() any {
																						return alAnd(
																							jsChk,
																							func() any {
																								return alAnd(
																									tsChk,
																									func() any {
																										return alAnd(
																											rsChk,
																											func() any {
																												return alAnd(goChk, func() any { return alAnd(erlChk, func() any { return cmpOk }) })
																											},
																										)
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"t7-types-all-langs",
							ok,
							func() any {
								if alTruthy(ok) {
									return "all 7 targets + py/js run=47 + TS/gofmt/erlc + compact ok"
								} else {
									return alCat(xarStMOkstrs(
										"py-syn"(pySynOk, pySynErr),
										"js-syn"(jsSynOk, jsSynErr),
										"ts"(tsOk, tsErr),
										"go"(goOk, goErr),
										"erl"(erlOk, erlErr),
									), " py-run=", func() any { if alTruthy(pyRun) { return "t" }; return alCat("nil(", alHead(alTail(pr)), "|", nth(2, pr), ")") }(), " js-run=", func() any { if alTruthy(jsRun) { return "t" }; return alCat("nil(", alHead(alTail(jr)), "|", nth(2, jr), ")") }(), xarStMFlags(
										"py"(pyChk),
										"js"(jsChk),
										"ts-c"(tsChk),
										"rs"(rsChk),
										"go-c"(goChk),
										"erl-c"(erlChk),
										"cmp"(cmpOk),
									))
								}
							}(),
						)
					}(),
				),
			),
		)
	}
}

// Compute the longest single line length in a rendered output string for readability checks.
func xarStMaxLineLenLoop(s string, i int64, n int64, mx int64) int64 {
	if (i >= n) {
		return mx
	} else {
		nl := stringFind(s, "\n", i)
		end := func() any { if (nl < 0) { return n }; return nl }()
		ln := alWrap((end - i))
		mx2 := func() any { if (ln > mx) { return ln }; return mx }()
		return xarStMaxLineLenLoop(s, alWrap((end + 1)), n, mx2)
	}
}

// Verify multi-line formatting across Go, JS, TS, Python, Rust, and Erlang avoids giant single-line match/guard/list/and chains.
// !caps: (!io !fs !exec)
func xarStReadableMultiline(td any) any {
	src := alCat("(data (Option a) (None) (Some (val a)))\n", "(data Req (JitReq (reply-pid pid) (reply-port i64) (code list) (fn-name str) (payload map)) (Bye))\n", "(def unwrap-pos ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))\n", "  (match opt\n", "    (None fallback)\n", "    ((Some v) :when (> v 0) v)\n", "    ((Some _) fallback)))\n", "(def handle-req ((r Req)) -> i64\n", "  (match r\n", "    ((JitReq reply-pid reply-port code fn-name payload) :when (and (>= reply-port 1024) (<= reply-port 65535))\n", "     reply-port)\n", "    (Bye 0)))\n", "(def big-struct (a b c d e f g h)\n", "  (list 'summary (list 'alpha a 'beta b 'gamma c 'delta d) (list 'epsilon e 'zeta f 'eta g 'theta h)))\n", "(def long-and (a b c d e f)\n", "  (and (numberp a) (> a 0) (numberp b) (> b 0) (numberp c) (> c 0) (numberp d) (> d 0) (numberp e) (numberp f)))\n", "(def bad-subpat ((opt (Option any))) -> i64\n", "  (match opt ((Some (cons 1)) 5) (_ 0)))\n", "(def long-py-guard ((opt (Option i64)) (a i64) (b i64) (c i64) (d i64)) -> i64\n", "  (match opt ((Some v) :when (and (> v 0) (> a 0) (> b 0) (> c 0) (> d 0) (< v 100) (< a 100) (< b 100) (< c 100)) v) (_ -1)))\n")
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("readable-multiline", nil, alTail(pres))
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(js("js"), ts("ts"), rs("rust"), go_("go"), er("erl")),
			xarWithPyJsCheck(
				td,
				"ml",
				py,
				js,
				pyOk,
				pyErr,
				jsOk,
				jsErr,
				func() any {
					goOk, goErr := xarStGoCheckOne(td, "ml", go_)
					return xarStMWithVal(
						td,
						(erOk(erErr, "alien_mod.erl", er, "erl"))(),
						func() any {
							mxPy := xarStMaxLineLenLoop(py, 0, alLen(py), 0)
							mxJs := xarStMaxLineLenLoop(js, 0, alLen(js), 0)
							mxTs := xarStMaxLineLenLoop(ts, 0, alLen(ts), 0)
							mxRs := xarStMaxLineLenLoop(rs, 0, alLen(rs), 0)
							mxGo := xarStMaxLineLenLoop(go_, 0, alLen(go_), 0)
							mxEr := xarStMaxLineLenLoop(er, 0, alLen(er), 0)
							goClean := xarStMChk(
								go_,
								_has(
									"if __xar_v, ok := __xar_m.(Some[int64]); ok",
									"if __xar_v, ok := __xar_m.(JitReq); ok",
									"if _, ok := __xar_m.(Some[any]); ok {\n\t\tif false {",
								),
								_no("func() bool { _, ok :=", "&& func("),
							)
							jsClean := xarStMChk(js, _has("const replyPid = __xar_m.replyPid;"), _no("&& ((replyPid"))
							pyClean := alAnd(
								xarStrContainsP(py, "\n            (a > 0) and\n"),
								func() any {
									return alEqual(xarWrapPyCond("(a) and\n(b)"), "(\n    (a) and\n    (b)\n)")
								},
							)
							lensOk := ((mxPy <= 125) && (mxRs <= 125) && (mxGo <= 105) && (mxEr <= 175))
							ok := alAnd(
								pyOk,
								func() any {
									return alAnd(
										jsOk,
										func() any {
											return alAnd(
												goOk,
												func() any {
													return alAnd(
														erOk,
														func() any {
															return alAnd(
																goClean,
																func() any {
																	return alAnd(jsClean, func() any { return alAnd(pyClean, func() any { return lensOk }) })
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							return xarStReport(
								"readable-multiline",
								ok,
								alCat("py=", alStr(mxPy), " js=", alStr(mxJs), " ts=", alStr(mxTs), " rs=", alStr(mxRs), " go=", alStr(mxGo), " erl=", alStr(mxEr), " syn=", xarOkstr(pyOk, pyErr), "/", xarOkstr(jsOk, jsErr), "/", xarOkstr(goOk, goErr), "/", xarOkstr(erOk, erErr), " clean=", xarStMTf(goClean), "/", xarStMTf(jsClean), "/", xarStMTf(pyClean)),
							)
						}(),
					)
				}(),
			),
		)
	}
}

// Verify improper `case` key lists raise a clean error (never uncaught `Expected pair`) across all 6
// non-compact targets.
// !caps: !try
func xarStR17ImproperCaseOk(forms any, langs any) any {
	if (langs == nil) {
		return true
	} else {
		lg := alHead(langs)
		tr := xaTry(
			func() any {
				return xarRenderProgram(forms, lg, nil)
			},
		)
		if (vecp(tr) &&
			alEq(alAt(tr, 0), alSym("err")) &&
			alTruthy(xarStrContainsP(alStr(alAt(tr, 1)), "proper list"))) {
			return xarStR17ImproperCaseOk(forms, alTail(langs))
		} else {
			return nil
		}
	}
}

// Validate an Erlang rendered string by writing it to `alien_mod.erl`, running `erlc`, and cleaning up.
// !caps: (!io !fs !exec)
func xarStCheckErlStr(td any, srcErl any) any {
	return xarStMWithVal(td, (ok(err, "alien_mod.erl", srcErl, "erl"))(), alValues(ok, err))
}

// Check R1..R9 renderer regressions across Py/JS/TS/Rust/Go/Erlang with live tool validation.
// !caps: (!io !fs !exec !try)
func xarStNeonR1R9(td any) (any, any) {
	sR1 := "(def main () (let ((x 1)) x) (let ((x 2)) x))\n"
	sR2 := "(defmacro m-qq (x) ``(+ ,,x 1))\n(defmacro m-bad-th () `(->>))\n(def main () 42)\n"
	sR2Rs := "(newtype Score i64)\n(def main () 42)\n"
	sR3 := alCat("(module adt.core\n", "  (export Option None Some unwrap-or)\n", "  (data (Option a) (None) (Some (val a)))\n", "  (def unwrap-or ((o (Option i64)) (d i64)) -> i64 (match o (None d) ((Some v) v))))\n", "(import adt.core :as adt)\n", "(def main () (adt/unwrap-or (adt/Some 7) 0))\n")
	sR456 := alCat("(struct ri22b (p i64) (q i64))\n", "(struct Pair2 (a-1 i64) (a1 i64))\n", "(def f (x y) (match (list x y) ((list a b) :when (eq a (not b)) 1) (_ 0)))\n", "(def main () (let ((p (make-pair2 10 20))) (list (f t nil) (ri22b-p (make-ri22b 42 7)) (pair2-a-1 p) (pair2-a1 p))))\n")
	sR7 := "(def f (x) (match x (_ 2) (\"a\" 1)))\n(def main () (f \"a\"))\n"
	sR8 := "(def main () (let ((v (f64-vec-from-list (list 1.5 2.5)))) (list (f64-vec-len v) (f64-vec-ref v 1))))\n"
	sR9 := alCat("(def sum-all (a &rest xs) (cons a xs))\n", "(defmacro m-var (&rest xs) `(list ,@xs))\n", "(def main () (list (sum-all 1 2 3) (m-var 4 5 6)))\n")
	p1 := xarParseLisp(sR1)
	p2 := xarParseLisp(sR2)
	p2r := xarParseLisp(sR2Rs)
	p3 := xarParseLisp(sR3)
	p456 := xarParseLisp(sR456)
	p7 := xarParseLisp(sR7)
	p8 := xarParseLisp(sR8)
	p9 := xarParseLisp(sR9)
	if ((alHead(p1) == nil) ||
		(alHead(p2) == nil) ||
		(alHead(p2r) == nil) ||
		(alHead(p3) == nil) ||
		(alHead(p456) == nil) ||
		(alHead(p7) == nil) ||
		(alHead(p8) == nil) ||
		(alHead(p9) == nil)) {
		return nil, "parse error in r1-r9 fixtures"
	} else {
		return xarStMRender(
			alTail(p1),
			r1Js("js")(r1Ts("ts"), r1Go("go")),
			func() any {
				r2Erl := xarStMR(alTail(p2), "erl", nil)
				r2Rs := xarStMR(alTail(p2r), "rust", nil)
				r2Go := xarStMR(alTail(p2), "go", nil)
				r3Ts := xarStMRs(sR3, alTail(p3), "ts", nil)
				r456Erl := xarStMRs(sR456, alTail(p456), "erl", nil)
				r7Py := xarStMR(alTail(p7), "py", nil)
				return xarStMRender(
					alTail(p8),
					r8Py("py")(r8Js("js"), r8Go("go"), r8Erl("erl")),
					xarStMRender(
						alTail(p9),
						r9Py("py")(r9Go("go"), r9Erl("erl")),
						func() any {
							fR1js := xarPathJoin(td, "r1.js")
							fR1ts := xarPathJoin(td, "r1.ts")
							fR1go := xarPathJoin(td, "r1.go")
							fR3ts := xarPathJoin(td, "r3.ts")
							writeFile(fR1js, r1Js)
							writeFile(fR1ts, r1Ts)
							writeFile(fR1go, r1Go)
							writeFile(fR3ts, r3Ts)
							ok1j, e1j := xarValidateJs(fR1js)
							ok1t, e1t := xarValidateTs(fR1ts)
							ok1g, e1g := xarValidateGo(fR1go)
							ok2e, e2e := xarStCheckErlStr(td, r2Erl)
							ok3t, e3t := xarValidateTs(fR3ts)
							ok456, e456 := xarStCheckErlStr(td, r456Erl)
							ok8e, e8e := xarStCheckErlStr(td, r8Erl)
							ok9e, e9e := xarStCheckErlStr(td, r9Erl)
							xarSafeUnlink(fR1js)
							xarSafeUnlink(fR1ts)
							xarSafeUnlink(fR1go)
							xarSafeUnlink(fR3ts)
							ok7 := xarStRunPy(td, "r7 wildcard", r7Py, "print(main())", "2")
							ok8p := xarStRunPy(td, "r8 f64-vec py", r8Py, "print(main())", "[2, 2.5]")
							nodeb := xarWhichCached("node", td)
							jr8 := func() any {
								if alEqual(nodeb, "") {
									xarSkip("node", "r8 f64-vec js", alCat(td, "/x"))
									return []any{0, "2,2.5", ""}
								} else {
									return sysExec([]any{nodeb, "-"}, alCat(r8Js, "\nconsole.log(main().map(String).join(','));\n"))
								}
							}()
							ok8j := ((alHead(jr8) == 0) && alEqual(xarTrim(alHead(alTail(jr8))), "2,2.5"))
							txtOk := alAnd(
								xarStrContainsP(r2Rs, "pub fn al_toplevel()"),
								func() any {
									return alAnd(
										xarStrContainsP(r2Erl, "[quasiquote, ['+', [unquote, X], 1]]"),
										func() any {
											return alAnd(
												xarStrContainsP(r2Go, "alList(alSym(\"unquote\"), alUnquote(x))"),
												func() any {
													return alAnd(
														xarStMChk(r3Ts, _has("adt.core.unwrapOr(adt.core.Some(7n), 0n)"), _no("import adt = adt.core;")),
														func() any {
															return alAnd(
																xarStMChk(r456Erl, _has("make_pair2(A1, A1_1)"), _no("ri22b_p(X)")),
																func() any {
																	return alAnd(
																		xarStrContainsP(r8Go, "alVecFromList("),
																		func() any {
																			return alAnd(
																				xarHasAll(r9Py, "def sum_all(a, *xs):", "def m_var(*xs):"),
																				func() any {
																					return alAnd(
																						xarHasAll(r9Go, "func sumAll(a any, xs ...any) any", "func mVar(xs ...any) any"),
																						func() any {
																							return xarHasAll(r9Erl, "sum_all(1, [2, 3])", "m_var([4, 5, 6])")
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							allOk := alAnd(
								ok1j,
								func() any {
									return alAnd(
										ok1t,
										func() any {
											return alAnd(
												ok1g,
												func() any {
													return alAnd(
														ok2e,
														func() any {
															return alAnd(
																ok3t,
																func() any {
																	return alAnd(
																		ok456,
																		func() any {
																			return alAnd(
																				ok8e,
																				func() any {
																					return alAnd(
																						ok9e,
																						func() any {
																							return alAnd(
																								ok7,
																								func() any {
																									return alAnd(ok8p, func() any { return alAnd(ok8j, func() any { return txtOk }) })
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							return alValues(allOk, func() any { if alTruthy(allOk) { return "" }; return alCat("r1-r9[1j=", xarOkstr(ok1j, e1j), " 1t=", xarOkstr(ok1t, e1t), " 1g=", xarOkstr(ok1g, e1g), " 2e=", xarOkstr(ok2e, e2e), " 3t=", xarOkstr(ok3t, e3t), " 456=", xarOkstr(ok456, e456), " 8e=", xarOkstr(ok8e, e8e), " 9e=", xarOkstr(ok9e, e9e), xarStMFlags("7"(ok7), "8p"(ok8p), "8j"(ok8j), "txt"(txtOk)), "]") }())
						}(),
					),
				)
			}(),
		)
	}
}

// Compile and execute an Erlang rendered module via `erlc` + `erl -noshell`, checking output equals
// `want` (reporting `[SKIP]` when `erlc` or `erl` is absent).
// !caps: (!io !fs !exec)
func xarStRunErl(td any, label any, srcErl any, evalExpr any, want any) any {
	erlc := xarWhichCached("erlc", td)
	erl := xarWhich("erl")
	if alEqual(erlc, "") {
		xarSkip("erlc", label, alCat(td, "/x"))
		return true
	} else if alEqual(erl, "") {
		xarSkip("erl", label, alCat(td, "/x"))
		return true
	} else {
		ep := xarPathJoin(td, "alien_mod.erl")
		writeFile(ep, srcErl)
		cr := sysExec([]any{erlc, "-o", td, ep}, "")
		xarSafeUnlink(ep)
		if (!(alHead(cr) == 0)) {
			xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
			return nil
		} else {
			rr := sysExec(
				[]any{
					erl,
					"-noshell",
					"-pa",
					td,
					"-eval",
					alCat("io:format(\"~p~n\", [", evalExpr, "]), halt(0)."),
				},
				"",
			)
			xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
			return ((alHead(rr) == 0) && alEqual(xarTrim(alHead(alTail(rr))), want))
		}
	}
}

// Build a repeated ASCII string of length `n` for testing >255-byte Erlang atom truncation.
func xarStRepeatA(n any, acc any) any {
	if (n <= 0) {
		return bytesConcat(acc)
	} else {
		return xarStRepeatA(alWrap((n - 1)), alCons("a", acc))
	}
}

// Check R10..R17 renderer regressions across Py/JS/TS/Go/Erlang/compact with live tool validation.
// !caps: (!io !fs !exec !try)
func xarStNeonR10R17(td any) (any, any) {
	longNm := xarStRepeatA(300, nil)
	hugeInt := "179769313486231580793728971405303415079934132710037826936173778980444968292764750946649017977587207096330286416692887910946555547851940402630657488671505820681908902000708383676273854845817711531764475730270069855571366959622842914819860834936475292719074168444365510704342711559699508093042880177904174497792"
	sR10 := alCat("(def ", longNm, " (x) x)\n", "(def main () (list (f64 ", hugeInt, ") (f64 -", hugeInt, ") (", longNm, " 1)))\n")
	sR11 := "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) (+ x 1))))\n"
	sR12Py := alCat(";; doc", bytesByte(0), "nul\n(def main () 42)\n")
	sR12Erl := alCat(";; bad ", bytesByte(255), bytesByte(254), bytesByte(0), "\n(def main () 42)\n")
	sR13 := "(data (GBox a) (GBox (v a)))\n(def unwrap ((g (GBox i64))) -> i64 (match g ((GBox x) x)))\n(def main () (unwrap (GBox 9)))\n"
	sR14 := "(def id-any ((x any)) -> any x)\n(def id-pid ((p pid)) -> pid p)\n(def main () (list (f64/ 1.0 0.0) (id-any 7)))\n"
	sR15 := "(def f (x) (match x ('(1 2) \"list\") ('#(3 4) \"vec\") (_ \"miss\")))\n(def main () (list (f '(1 2)) (f '#(3 4)) (f '(1 3))))\n"
	sR16 := "(def mk (t) (cons 1 t))\n(def main () (list (fxshl 1 64) (fxshr 16 66) (match (mk nil) ((list a) a) (_ -1))))\n"
	sR17Cmp := "(defun f (x) (string-append x \"!\"))\n"
	sR17Bad := "(def main () (case 1 ((1 . 2) 3)))\n"
	p10 := xarParseLisp(sR10)
	p11 := xarParseLisp(sR11)
	p12p := xarParseLisp(sR12Py)
	p12e := xarParseLisp(sR12Erl)
	p13 := xarParseLisp(sR13)
	p14 := xarParseLisp(sR14)
	p15 := xarParseLisp(sR15)
	p16 := xarParseLisp(sR16)
	p17c := xarParseLisp(sR17Cmp)
	p17b := xarParseLisp(sR17Bad)
	if ((alHead(p10) == nil) ||
		(alHead(p11) == nil) ||
		(alHead(p12p) == nil) ||
		(alHead(p12e) == nil) ||
		(alHead(p13) == nil) ||
		(alHead(p14) == nil) ||
		(alHead(p15) == nil) ||
		(alHead(p16) == nil) ||
		(alHead(p17c) == nil) ||
		(alHead(p17b) == nil)) {
		return nil, "parse error in r10-r17 fixtures"
	} else {
		r10Erl := xarStMR(alTail(p10), "erl", nil)
		r11Go := xarStMRgo(sR11, alTail(p11), nil)
		r12Py := xarStMRs(sR12Py, alTail(p12p), "py", nil)
		r12Erl := xarStMRs(sR12Erl, alTail(p12e), "erl", nil)
		return xarStMRenderSrc(
			sR13,
			alTail(p13),
			r13Py("py")(r13Go(_go)),
			func() any {
				r14Py := xarStMR(alTail(p14), "py", nil)
				r15Js := xarStMR(alTail(p15), "js", nil)
				return xarStMRender(
					alTail(p16),
					r16Go("go")(r16Erl("erl")),
					func() any {
						r17Out := xarStMRcmpSrc(sR17Cmp, alTail(p17c), alPut(map[any]any{}, "annotate", true))
						f11 := xarPathJoin(td, "r11.go")
						f12p := xarPathJoin(td, "r12.py")
						f13g := xarPathJoin(td, "r13.go")
						f16g := xarPathJoin(td, "r16.go")
						writeFile(f11, r11Go)
						writeFile(f12p, r12Py)
						writeFile(f13g, r13Go)
						writeFile(f16g, r16Go)
						ok10, e10 := xarStCheckErlStr(td, r10Erl)
						ok11, e11 := xarValidateGo(f11)
						ok12p, e12p := xarValidatePy(f12p)
						ok12e, e12e := xarStCheckErlStr(td, r12Erl)
						ok13g, e13g := xarValidateGo(f13g)
						ok16g, e16g := xarValidateGo(f16g)
						ok16e, e16e := xarStCheckErlStr(td, r16Erl)
						xarSafeUnlink(f11)
						xarSafeUnlink(f12p)
						xarSafeUnlink(f13g)
						xarSafeUnlink(f16g)
						ok10r := xarStRunErl(td, "r10 erl huge f64", r10Erl, "alien_mod:main()", "[al_inf,al_neg_inf,1]")
						ok13p := xarStRunPy(td, "r13 py gbox", r13Py, "print(main())", "9")
						ok14p := xarStRunPy(td, "r14 py f64div", r14Py, "print(main())", "[inf, 7]")
						nodeb := xarWhichCached("node", td)
						jr15 := func() any {
							if alEqual(nodeb, "") {
								xarSkip("node", "r15 js quote match", alCat(td, "/x"))
								return []any{0, "list,vec,miss", ""}
							} else {
								return sysExec([]any{nodeb, "-"}, alCat(r15Js, "\nconsole.log(main().join(','));\n"))
							}
						}()
						ok15j := ((alHead(jr15) == 0) && alEqual(xarTrim(alHead(alTail(jr15))), "list,vec,miss"))
						ok17b := xarStR17ImproperCaseOk(alTail(p17b), []any{"py", "js", "ts", "rust", "go", "erl"})
						txtOk := alAnd(
							xarHasAll(r10Erl, "al_f64(", "error:badarg ->", "_h"),
							func() any {
								return alAnd(
									xarHasAll(
										r11Go,
										"if __xar_v, ok := __xar_m.(Va); ok",
										"if __xar_v, ok := __xar_m.(Vb); ok",
										"x := __xar_v.V",
									),
									func() any {
										return alAnd(
											(bytesFindByte(r12Py, 0, 0) < 0),
											func() any {
												return alAnd(
													(!(alTruthy(xarStrContainsP(r13Py, "GBox = GBox[A]")))),
													func() any {
														return alAnd(
															xarStMChk(r13Go, _has("GBox[int64]{V: 9}"), _no("type GBox[A any] interface")),
															func() any {
																return alAnd(
																	xarHasAll(r14Py, "from __future__ import annotations", "al_div(1.0, 0.0)"),
																	func() any {
																		return alAnd(
																			xarStrContainsP(r15Js, "al_equal("),
																			func() any {
																				return alAnd(
																					xarStrContainsP(r16Go, "alShl(1, 64)"),
																					func() any {
																						return alAnd(
																							xarHasAll(r16Erl, "(64 band 63)", "al_cons(1, T)"),
																							func() any {
																								return xarHasAll(r17Out, "; Alien: (defun f (x)", "(def f (x) (cat x \"!\"))")
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						allOk := alAnd(
							ok10,
							func() any {
								return alAnd(
									ok10r,
									func() any {
										return alAnd(
											ok11,
											func() any {
												return alAnd(
													ok12p,
													func() any {
														return alAnd(
															ok12e,
															func() any {
																return alAnd(
																	ok13g,
																	func() any {
																		return alAnd(
																			ok16g,
																			func() any {
																				return alAnd(
																					ok16e,
																					func() any {
																						return alAnd(
																							ok13p,
																							func() any {
																								return alAnd(
																									ok14p,
																									func() any {
																										return alAnd(ok15j, func() any { return alAnd(ok17b, func() any { return txtOk }) })
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return alValues(allOk, func() any { if alTruthy(allOk) { return "" }; return alCat("r10-r17[10=", xarOkstr(ok10, e10), " 10r=", xarStMTf(ok10r), " 11=", xarOkstr(ok11, e11), " 12p=", xarOkstr(ok12p, e12p), " 12e=", xarOkstr(ok12e, e12e), " 13g=", xarOkstr(ok13g, e13g), " 16g=", xarOkstr(ok16g, e16g), " 16e=", xarOkstr(ok16e, e16e), xarStMFlags("13p"(ok13p), "14p"(ok14p), "15j"(ok15j), "17b"(ok17b), "txt"(txtOk)), "]") }())
					}(),
				)
			}(),
		)
	}
}

// Regression suite covering all 17 renderer audit findings (R1 through R17) across Py/JS/TS/Rust/Go/Erlang/compact.
// !caps: (!io !fs !exec !try)
func xarStNeonR1R17(td any) any {
	ok1, err1 := xarStNeonR1R9(td)
	ok2, err2 := xarStNeonR10R17(td)
	ok := alAnd(ok1, func() any { return ok2 })
	return xarStReport(
		"neon-r1-r17",
		ok,
		func() any { if alTruthy(ok) { return "R1-R17 block scoping, qq/macros/rust-top, TS ns-alias, Erl guards/structs/atoms/f64/cons, Py wild/f64/ann, f64-vec, &rest, Go or-binds/GBox, NUL/UTF-8, JS quote-match, shift mask, compact --annotate & case error ok" }; return alCat(err1, " ", err2) }(),
	)
}

// Repeat a single-byte string `ch` `n` times for constructing long/non-UTF-8 Erlang atom fixtures.
func xarStRepeatByte(ch any, n any, acc any) any {
	if (n <= 0) {
		return bytesConcat(acc)
	} else {
		return xarStRepeatByte(ch, alWrap((n - 1)), alCons(ch, acc))
	}
}

// Verify adversarial review findings H1..H6 (bound `t`, TS tags/imports, multi-variant ADTs, Erlang
// struct raw-field helpers and non-UTF-8 atom cap, Rust `||` -> `_wild`).
// !caps: (!io !fs !exec !try)
func xarStNeonAdvH1H6(td any) (any, any) {
	sH1 := alCat("(def f1 (t) (if t 1 2))\n", "(def f2 (t) (list (and t 99) (or t 99) (not t)))\n", "(def f3 (t) (cond (nil 1) (t 2)))\n", "(def f4 (t) (match t (x :when t 1) (_ 0)))\n", "(def main () (list (f1 nil) (f1 0) (f1 5) (f2 nil) (f2 0) (f2 5) (f3 nil) (f3 5) (f4 nil) (f4 5)))\n")
	sH2a := alCat("(module a.b (export Option None Some) (data (Option u) (None) (Some (val u))))\n", "(import a.b :as a)\n", "(def use-opt ((o (a/Option i64))) -> i64 (match o (a/None 0) ((a/Some v) v)))\n", "(def main () (list (use-opt (a/Some 7)) (use-opt (a/None))))\n")
	sH2b := "(module a.b (export f) (def f () 1))\n(import ext.pkg :as a)\n(def main () (+ (a.b/f) (a/g)))\n"
	sH2c := "(module m1 (import ext.foo :as s) (def f () (s/a)))\n(module m2 (import ext.bar :as s) (def g () (s/b)))\n"
	sH3 := alCat("(data (GBox a) (GBox (v a)) (GEmpty))\n", "(data Box (Box (v i64)) (Empty))\n", "(def ug ((g (GBox i64))) -> i64 (match g ((GBox x) x) (GEmpty 0)))\n", "(def ub ((b Box)) -> i64 (match b ((Box x) x) (Empty 0)))\n", "(def main () (list (list (ug (GBox 9)) (ug (GEmpty))) (list (ub (Box 9)) (ub (Empty)))))\n")
	longS := xarStRepeatByte("a", 260, nil)
	sH4 := alCat("(struct Pair3 (a-1 i64) (a1 i64) (a_1 i64))\n", "(struct ", longS, "rec (", longS, "fld i64))\n", "(def main () (let ((v (make-pair3 1 2 3)) (w (make-", longS, "rec 7)))", " (list (pair3-a-1 v) (pair3-a1 v) (pair3-a_1 v) (", longS, "rec-", longS, "fld w))))\n")
	sH5 := alCat("(def main () '|", xarStRepeatByte(bytesByte(255), 130, nil), "|)\n")
	sH6 := "(def || (x) (+ x 4))\n(def main () (|| 0))\n"
	ph1 := xarParseLisp(sH1)
	ph2a := xarParseLisp(sH2a)
	ph2b := xarParseLisp(sH2b)
	ph2c := xarParseLisp(sH2c)
	ph3 := xarParseLisp(sH3)
	ph4 := xarParseLisp(sH4)
	ph5 := xarParseLisp(sH5)
	ph6 := xarParseLisp(sH6)
	if ((alHead(ph1) == nil) ||
		(alHead(ph2a) == nil) ||
		(alHead(ph2b) == nil) ||
		(alHead(ph2c) == nil) ||
		(alHead(ph3) == nil) ||
		(alHead(ph4) == nil) ||
		(alHead(ph5) == nil) ||
		(alHead(ph6) == nil)) {
		return nil, "parse error in adv h1-h6"
	} else {
		return xarStMRender(
			alTail(ph1),
			h1Py("py")(h1Js("js"), h1Go("go"), h1Erl("erl")),
			func() any {
				h2aTs := xarStMRs(sH2a, alTail(ph2a), "ts", nil)
				h2bTs := xarStMRs(sH2b, alTail(ph2b), "ts", nil)
				h2cTs := xarStMRs(sH2c, alTail(ph2c), "ts", nil)
				return xarStMRenderSrc(
					sH3,
					alTail(ph3),
					h3Py("py")(h3Go(_go)),
					func() any {
						h4Erl := xarStMR(alTail(ph4), "erl", nil)
						h5Erl := xarStMR(alTail(ph5), "erl", nil)
						h6Rs := xarStMR(alTail(ph6), "rust", nil)
						fH1j := xarPathJoin(td, "h1.js")
						fH2a := xarPathJoin(td, "h2a.ts")
						fH2b := xarPathJoin(td, "h2b.ts")
						fH2c := xarPathJoin(td, "h2c.ts")
						fH3g := xarPathJoin(td, "h3.go")
						writeFile(fH1j, h1Js)
						writeFile(fH2a, h2aTs)
						writeFile(fH2b, h2bTs)
						writeFile(fH2c, h2cTs)
						writeFile(fH3g, h3Go)
						ok1j, e1j := xarValidateJs(fH1j)
						ok1e, e1e := xarStCheckErlStr(td, h1Erl)
						ok2a, e2a := xarValidateTs(fH2a)
						ok2b, e2b := xarValidateTs(fH2b)
						ok2c, e2c := xarValidateTs(fH2c)
						ok3g, e3g := xarValidateGo(fH3g)
						ok4e, e4e := xarStCheckErlStr(td, h4Erl)
						ok5e, e5e := xarStCheckErlStr(td, h5Erl)
						xarSafeUnlink(fH1j)
						xarSafeUnlink(fH2a)
						xarSafeUnlink(fH2b)
						xarSafeUnlink(fH2c)
						xarSafeUnlink(fH3g)
						ok1p := xarStRunPy(
							td,
							"h1 bound t py",
							h1Py,
							"print(main())",
							"[2, 1, 1, [None, 99, True], [99, 0, None], [99, 5, None], None, 2, 0, 1]",
						)
						ok3p := xarStRunPy(td, "h3 multi-variant py", h3Py, "print(main())", "[[9, 0], [9, 0]]")
						txtOk := alAnd(
							xarHasAll(h1Go, "alTruthy(t)", "alAnd(t,", "alOr(t,"),
							func() any {
								return alAnd(
									xarHasAll(h1Erl, "al_truthy(T)", "when ((T =/= nil) andalso (T =/= false))"),
									func() any {
										return alAnd(
											xarStMChk(h2aTs, _has("tag === \"None\"", "tag === \"Some\""), _no("tag === \"a.b.")),
											func() any {
												return alAnd(
													xarHasAll(h2bTs, "import * as a_2 from \"./ext/pkg\";", "a_2.g()"),
													func() any {
														return alAnd(
															xarHasAll(
																h2cTs,
																"import * as s from \"./ext/foo\";",
																"import * as s_2 from \"./ext/bar\";",
																"s_2.b()",
															),
															func() any {
																return alAnd(
																	xarHasAll(
																		h3Go,
																		"type GBoxVariant[A any] struct",
																		"GBoxVariant[int64]{V: 9}",
																		"GEmpty[int64]{}",
																		"type BoxVariant struct",
																		"BoxVariant{V: 9}",
																	),
																	func() any {
																		return alAnd(
																			xarHasAll(h4Erl, "pair3_a_1(#pair3{a_1 = Val})", "pair3_a_1_2(#pair3{a_1_2 = Val})"),
																			func() any {
																				return xarStMChk(h6Rs, _has("pub fn _wild(", "_wild(0)"), _no("pub fn _("))
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						allOk := alAnd(
							ok1j,
							func() any {
								return alAnd(
									ok1e,
									func() any {
										return alAnd(
											ok2a,
											func() any {
												return alAnd(
													ok2b,
													func() any {
														return alAnd(
															ok2c,
															func() any {
																return alAnd(
																	ok3g,
																	func() any {
																		return alAnd(
																			ok4e,
																			func() any {
																				return alAnd(
																					ok5e,
																					func() any {
																						return alAnd(ok1p, func() any { return alAnd(ok3p, func() any { return txtOk }) })
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return alValues(allOk, func() any { if alTruthy(allOk) { return "" }; return alCat("h1-h6[1j=", xarOkstr(ok1j, e1j), " 1e=", xarOkstr(ok1e, e1e), " 2a=", xarOkstr(ok2a, e2a), " 2b=", xarOkstr(ok2b, e2b), " 2c=", xarOkstr(ok2c, e2c), " 3g=", xarOkstr(ok3g, e3g), " 4e=", xarOkstr(ok4e, e4e), " 5e=", xarOkstr(ok5e, e5e), xarStMFlags("1p"(ok1p), "3p"(ok3p), "txt"(txtOk)), "]") }())
					}(),
				)
			}(),
		)
	}
}

// Verify adversarial review findings M1..M4 and L1..L2 (top/mod JS/TS let blocks, Python int f64/,
// Go negative/63 shift helpers, Go typed guard IIFE, Go vec-sum, Python param-only annotations).
// !caps: (!io !fs !exec !try)
func xarStNeonAdvM1L2(td any) (any, any) {
	sM1 := "(let ((a 1)) a)\n(let ((a 2)) a)\n(module foo (let ((a 1)) a) (let ((a 2)) a))\n(def main () 0)\n"
	sM2 := "(def main () (list (f64/ 7 2) (f64/ 1 0) (f64/ -1 0) (f64/ 0 0)))\n"
	sM3 := "(def main () (list (fxshl 1 -1) (fxshl 1 63) (fxshl 1 64) (fxshr -16 -62)))\n"
	sM4 := "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) :when (> x 0) (+ x 1)) (_ 0)))\n"
	sL1 := "(def main () (list (f64-vec-sum (f64-vec-from-list (list 1.5 2.5))) (i64-vec-sum (i64-vec-from-list (list 3 4)))))\n"
	sL2 := "(def f ((x Foo)) x)\n(def main () (f 7))\n"
	pm1 := xarParseLisp(sM1)
	pm2 := xarParseLisp(sM2)
	pm3 := xarParseLisp(sM3)
	pm4 := xarParseLisp(sM4)
	pl1 := xarParseLisp(sL1)
	pl2 := xarParseLisp(sL2)
	if ((alHead(pm1) == nil) ||
		(alHead(pm2) == nil) ||
		(alHead(pm3) == nil) ||
		(alHead(pm4) == nil) ||
		(alHead(pl1) == nil) ||
		(alHead(pl2) == nil)) {
		return nil, "parse error in adv m1-l2"
	} else {
		return xarStMRender(
			alTail(pm1),
			m1Js("js")(m1Ts("ts")),
			func() any {
				m2Py := xarStMR(alTail(pm2), "py", nil)
				m3Go := xarStMR(alTail(pm3), "go", nil)
				m4Go := xarStMRgo(sM4, alTail(pm4), nil)
				l1Go := xarStMR(alTail(pl1), "go", nil)
				l2Py := xarStMR(alTail(pl2), "py", nil)
				return xarStMWithVal(
					td,
					(ok1j(e1j, "m1.js", m1Js, "js"))(
						ok1t(e1t, "m1.ts", m1Ts, "ts"),
						ok3g(e3g, "m3.go", m3Go, "go"),
						ok4g(e4g, "m4.go", m4Go, "go"),
						okl1(el1, "l1.go", l1Go, "go"),
					),
					func() any {
						okm2 := xarStRunPy(
							td,
							"m2 py int f64/",
							m2Py,
							"r = main(); print(r[0], r[1], r[2], r[3] != r[3])",
							"3.5 inf -inf True",
						)
						okl2 := xarStRunPy(td, "l2 py param ann", l2Py, "print(main())", "7")
						txtOk := alAnd(
							xarHasAll(m3Go, "alShl(1, -1)", "alShl(1, 63)", "alShr(-16, -62)"),
							func() any {
								return alAnd(
									xarHasAll(
										m4Go,
										"func() bool { x := __xar_m.(Va).V; _ = x; return (x > 0) }()",
										"func() bool { x := __xar_m.(Vb).V; _ = x; return (x > 0) }()",
									),
									func() any {
										return alAnd(
											xarStrContainsP(l1Go, "alVecSum("),
											func() any {
												return xarStrContainsP(l2Py, "from __future__ import annotations")
											},
										)
									},
								)
							},
						)
						allOk := alAnd(
							ok1j,
							func() any {
								return alAnd(
									ok1t,
									func() any {
										return alAnd(
											ok3g,
											func() any {
												return alAnd(
													ok4g,
													func() any {
														return alAnd(
															okl1,
															func() any {
																return alAnd(okm2, func() any { return alAnd(okl2, func() any { return txtOk }) })
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return alValues(allOk, func() any { if alTruthy(allOk) { return "" }; return alCat("m1-l2[1j=", xarOkstr(ok1j, e1j), " 1t=", xarOkstr(ok1t, e1t), " 3g=", xarOkstr(ok3g, e3g), " 4g=", xarOkstr(ok4g, e4g), " l1=", xarOkstr(okl1, el1), xarStMFlags("m2"(okm2), "l2"(okl2), "txt"(txtOk)), "]") }())
					}(),
				)
			}(),
		)
	}
}

// Verify extra review regressions: TS overlapping `:only` & inline-vs-external alias collision,
// Go `ret-typed` 2-arg `if` + return-position generic ADT, and Python top-level annotated `let`.
// !caps: (!io !fs !exec !try)
func xarStNeonAdvExtra(td any) (any, any) {
	sTsOnly := alCat("(module m1 (import exp.path :only (join dir)) (def f () (join (dir \"a\") \"b\")))\n", "(module m2 (import exp.path :only (join base)) (def g () (join (base \"a\") \"c\")))\n", "(import exp.path :only (join))\n", "(def main () (join \"x\" \"y\"))\n")
	sTsInex := alCat("(module a.b (export f) (def f () 1))\n", "(import a.b :as s)\n", "(module m1 (import ext.foo :as s) (def g () (s/h)))\n", "(def main () (+ (s/f) (m1/g)))\n")
	sGoRet := alCat("(data (GBox a) (GBox (v a)) (GEmpty))\n", "(def pos-only ((x i64)) -> i64 (if (> x 0) x))\n", "(def mk ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) (GEmpty)))\n", "(def mk-bare ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) GEmpty))\n")
	sPyLet := "(let (((x Foo) 7)) x)\n"
	pt1 := xarParseLisp(sTsOnly)
	pt2 := xarParseLisp(sTsInex)
	pg := xarParseLisp(sGoRet)
	pp := xarParseLisp(sPyLet)
	if ((alHead(pt1) == nil) || (alHead(pt2) == nil) || (alHead(pg) == nil) || (alHead(pp) == nil)) {
		return nil, "parse error in adv extra"
	} else {
		t1Ts := xarStMRs(sTsOnly, alTail(pt1), "ts", nil)
		t2Ts := xarStMRs(sTsInex, alTail(pt2), "ts", nil)
		gGo := xarStMRs(sGoRet, alTail(pg), "go", nil)
		pPy := xarStMRs(sPyLet, alTail(pp), "py", nil)
		fT1 := xarPathJoin(td, "ex_t1.ts")
		fT2 := xarPathJoin(td, "ex_t2.ts")
		fGo := xarPathJoin(td, "ex_go.go")
		writeFile(fT1, t1Ts)
		writeFile(fT2, t2Ts)
		writeFile(fGo, gGo)
		okt1, et1 := xarValidateTs(fT1)
		okt2, et2 := xarValidateTs(fT2)
		okg, eg := xarValidateGo(fGo)
		xarSafeUnlink(fT1)
		xarSafeUnlink(fT2)
		xarSafeUnlink(fGo)
		okp := xarStRunPy(td, "py top annotated let", pPy, "print(x)", "7")
		txtOk := alAnd(
			xarStMChk(
				t1Ts,
				_has("import { join, dir } from \"./exp/path\";", "import { base } from \"./exp/path\";"),
				_no("import { join } from"),
			),
			func() any {
				return alAnd(
					xarHasAll(t2Ts, "import s = a.b;", "import * as s_2 from \"./ext/foo\";", "s_2.h()", "s.f()"),
					func() any {
						return alAnd(
							xarStMChk(
								gGo,
								_has("panic(\"non-exhaustive\")", "return GBoxVariant[int64]{V: n}", "return GEmpty[int64]{}"),
								_no("return nil"),
							),
							func() any {
								return xarStrContainsP(pPy, "from __future__ import annotations")
							},
						)
					},
				)
			},
		)
		allOk := alAnd(
			okt1,
			func() any {
				return alAnd(
					okt2,
					func() any {
						return alAnd(okg, func() any { return alAnd(okp, func() any { return txtOk }) })
					},
				)
			},
		)
		return allOk, func() any { if alTruthy(allOk) { return "" }; return alCat("extra[t1=", xarOkstr(okt1, et1), " t2=", xarOkstr(okt2, et2), " go=", xarOkstr(okg, eg), xarStMFlags("py"(okp), "txt"(txtOk)), "]") }()
	}
}

// Regression suite covering all adversarial review findings (H1-H6, M1-M4, L1-L2, plus rebase/extra fixes).
// !caps: (!io !fs !exec !try)
func xarStNeonAdv12(td any) any {
	ok1, err1 := xarStNeonAdvH1H6(td)
	ok2, err2 := xarStNeonAdvM1L2(td)
	ok3, err3 := xarStNeonAdvExtra(td)
	ok := alAnd(ok1, func() any { return alAnd(ok2, func() any { return ok3 }) })
	return xarStReport(
		"neon-adv-12",
		ok,
		func() any { if alTruthy(ok) { return "H1-H6/M1-M4/L1-L2 + TS :only/inline-alias + Go ret-typed if/ADT + Py top-let annotations ok" }; return alCat(err1, " ", err2, " ", err3) }(),
	)
}

// Render one self-test source across all seven targets, returning the views in
// py/js/ts/rust/go/erl/compact order so one case can assert on every target at once.
func xarStRenderAll7(src any, forms any) any {
	return xarStMRenderSrc(
		src,
		forms,
		py("py")(js("js"), ts("ts"), rs("rust"), go_("go"), er("erl"), cp(_cmpSrc, nil)),
		[]any{py, js, ts, rs, go_, er, cp},
	)
}

// Live-validate the rendered views of one self-test source with python3, node, Node TS stripping,
// rustc, gofmt and erlc, skipping only the Rust check for sources using unmodelled Rust helpers.
// !caps: (!io !fs !exec !try)
func xarStValidateAll7(td any, tag any, rv any, rustLive any) (any, any) {
	fPy := xarPathJoin(td, alCat(tag, ".py"))
	fJs := xarPathJoin(td, alCat(tag, ".js"))
	fTs := xarPathJoin(td, alCat(tag, ".ts"))
	fRs := xarPathJoin(td, alCat(tag, ".rs"))
	fGo := xarPathJoin(td, alCat(tag, ".go"))
	writeFile(fPy, alAt(rv, 0))
	writeFile(fJs, alAt(rv, 1))
	writeFile(fTs, alAt(rv, 2))
	writeFile(fRs, alAt(rv, 3))
	writeFile(fGo, alAt(rv, 4))
	okp, ep := xarValidatePy(fPy)
	okj, ej := xarValidateJs(fJs)
	okt, et := xarValidateTs(fTs)
	okr, er := func() any { if alTruthy(rustLive) { return xarValidateRust(fRs, td) }; return alValues(true, "SKIPPED-BY-CASE") }()
	okg, eg := xarValidateGo(fGo)
	oke, ee := xarStCheckErlStr(td, alAt(rv, 5))
	xarSafeUnlink(fPy)
	xarSafeUnlink(fJs)
	xarSafeUnlink(fTs)
	xarSafeUnlink(fRs)
	xarSafeUnlink(fGo)
	return alAnd(
		okp,
		func() any {
			return alAnd(
				okj,
				func() any {
					return alAnd(
						okt,
						func() any {
							return alAnd(okr, func() any { return alAnd(okg, func() any { return oke }) })
						},
					)
				},
			)
		},
	), alCat(tag, ": py=", xarOkstr(okp, ep), " js=", xarOkstr(okj, ej), " ts=", xarOkstr(okt, et), " rs=", xarOkstr(okr, er), " go=", xarOkstr(okg, eg), " erl=", xarOkstr(oke, ee))
}

// Assert that the rendered views of the bar-escaped slash struct/ADT reproducer name the right
// struct record, enum and variants on every target (AdvRev-B R1 regression).
func xarStW8SlashAdtOk(rv any) any {
	return alAnd(
		xarHasAll(alAt(rv, 0), "class SDivA:", "class VDivA:", "class WDivA:", "DDivA = VDivA | WDivA"),
		func() any {
			return alAnd(
				xarHasAll(alAt(rv, 1), "class SDivA", "tag: \"VDivA\"", "tag: \"WDivA\""),
				func() any {
					return alAnd(
						xarHasAll(alAt(rv, 2), "export interface SDivA", "export type DDivA =", "tag: \"WDivA\""),
						func() any {
							return alAnd(
								xarHasAll(
									alAt(rv, 3),
									"pub struct SDivA",
									"pub enum DDivA",
									"pub fn make_s_div_a",
									"SDivA { x }",
									"DDivA::VDivA(y)",
									"DDivA::WDivA(z)",
								),
								func() any {
									return alAnd(
										(!(alTruthy(xarStrContainsP(alAt(rv, 3), "VDivDDivA")))),
										func() any {
											return alAnd(
												(!(alTruthy(xarStrContainsP(alAt(rv, 3), "SDivA(x)")))),
												func() any {
													return alAnd(
														xarHasAll(alAt(rv, 4), "type SDivA struct", "type VDivA struct", "type WDivA struct"),
														func() any {
															return alAnd(
																xarHasAll(
																	alAt(rv, 5),
																	"-record(s_div_a, {x})",
																	"#s_div_a{x = X}",
																	"{v_div_a, Y}",
																	"{w_div_a, Z}",
																	"make_s_div_a(10)",
																),
																func() any {
																	return alAnd(
																		(!(alTruthy(xarStrContainsP(alAt(rv, 5), "#s__a{")))),
																		func() any {
																			return alAnd(
																				(!(alTruthy(xarStrContainsP(alAt(rv, 5), "{a, Y}")))),
																				func() any {
																					return xarHasAll(
																						alAt(rv, 6),
																						"(struct |S/a| (x i64))",
																						"(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))",
																						"(|make-S/a| 10)",
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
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

// Assert that top-level slash names coexisting with a same-named `(module m ...)` resolve to the
// top-level entity while genuine module members keep their module qualification (AdvRev-B R1b).
func xarStW8SlashModOk(rv any, rva any) any {
	return alAnd(
		xarHasAll(alAt(rv, 0), "class M__MyStruct:", "class MDivS:", "m__foo()"),
		func() any {
			return alAnd(
				xarHasAll(alAt(rv, 3), "pub struct MDivS", "MDivD::MDivV", "m::foo()"),
				func() any {
					return alAnd(
						(!(alTruthy(xarStrContainsP(alAt(rv, 3), "MDivMDivD")))),
						func() any {
							return alAnd(
								xarHasAll(alAt(rv, 5), "-record(m_div_s, {x})", "#m_div_s{x = X}", "{m_div_v, Y}", "m__foo()"),
								func() any {
									return alAnd(
										xarHasAll(alAt(rva, 0), "m_div_s_p(make_m_div_s(5))", "m_div_s_x(make_m_div_s(6))", "m__foo()"),
										func() any {
											return alAnd(
												(!(alTruthy(xarStrContainsP(alAt(rva, 0), "m__s_x")))),
												func() any {
													return alAnd(
														xarHasAll(alAt(rva, 3), "m_div_s_x(make_m_div_s(6))", "m::foo()"),
														func() any {
															return alAnd(
																(!(alTruthy(xarStrContainsP(alAt(rva, 3), "m::s_x")))),
																func() any {
																	return alAnd(
																		xarHasAll(
																			alAt(rva, 5),
																			"m_div_s_x(#m_div_s{x = Val}) -> Val.",
																			"m_div_s_x(make_m_div_s(6))",
																			"m__foo()",
																		),
																		func() any {
																			return (!(alTruthy(xarStrContainsP(alAt(rva, 5), "m__s_x"))))
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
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

// Rust `make-<struct>` constructors are synthesized rather than declared, so they must pass through the same
// injective mangling as source names: two structs differing only in `-` vs `_`, and a user `make_x` def beside
// `(struct x ...)`, must render as distinct `pub fn`s that `rustc` accepts (W8-Rev-BugTools-Merge R3).
// !caps: (!io !fs !exec !try)
func xarStW8CtorMangle(td any) any {
	s4 := alCat("(struct a-b (x i64))\n", "(struct a_b (y i64))\n", "(def main () -> i64 42)\n")
	s5 := alCat("(struct point (x i64))\n", "(def make_point () -> i64 1)\n", "(def main () -> i64 (make_point))\n")
	p4 := xarParseLisp(s4)
	p5 := xarParseLisp(s5)
	if ((alHead(p4) == nil) || (alHead(p5) == nil)) {
		return []any{nil, "parse error in w8 ctor-mangle case"}
	} else {
		r4 := xarStMRs(s4, alTail(p4), "rust", nil)
		r5 := xarStMRs(s5, alTail(p5), "rust", nil)
		f4 := xarPathJoin(td, "w8_ctor4.rs")
		f5 := xarPathJoin(td, "w8_ctor5.rs")
		writeFile(f4, r4)
		writeFile(f5, r5)
		ok4, e4 := xarValidateRust(f4, td)
		ok5, e5 := xarValidateRust(f5, td)
		xarSafeUnlink(f4)
		xarSafeUnlink(f5)
		namesOk := alAnd(
			xarHasAll(r4, "pub fn make_a_b(x: i64) -> AB", "pub fn make_a_b_2(y: i64) -> AB2"),
			func() any {
				return xarHasAll(r5, "pub fn make_point_2(x: i64) -> Point", "pub fn make_point() -> i64")
			},
		)
		ok := alAnd(ok4, func() any { return alAnd(ok5, func() any { return namesOk }) })
		return []any{
			ok,
			alCat(xarStMOkstrs("ctor-dash-underscore"(ok4, e4), "ctor-vs-userdef"(ok5, e5)), " distinct_names=", xarStMTf(namesOk)),
		}
	}
}

// Verify bar-escaped slash type/struct names across all 7 targets plus module-qualified types and compact `|->|` return types.
// !caps: (!io !fs !exec !try)
func xarStW8BugRender(td any) any {
	s1 := "(type |T/a| (? i64))\n(struct |S/a| (x i64))\n(def main () -> i64 42)\n"
	s1m := alCat("(module m\n", "  (export MyStruct)\n", "  (struct MyStruct (v i64)))\n", "(import m)\n", "(type |m/a| (? i64))\n", "(def take-s ((s m/MyStruct)) -> i64 1)\n", "(def main () -> i64 42)\n")
	s2 := alCat("(type (map-get a) (list a))\n", "(def f ((x (map-get i64))) |->| (map-get i64) x)\n", "(def g () -> (fn ((map-get i64)) (map-get i64))\n", "  (lambda ((x (map-get i64))) |->| (map-get i64) x))\n", "(def main () -> i64 (car (f (list 42))))\n")
	s3 := alCat("(struct |S/a| (x i64))\n", "(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))\n", "(def f ((s |S/a|) (d |D/a|)) -> i64\n", "  (+ (match s ((|S/a| x) x))\n", "     (match d ((|V/a| y) y) ((|W/a| z) z))))\n", "(def main () -> i64 (f (|make-S/a| 10) (|W/a| 20)))\n")
	s3m := alCat("(module m\n", "  (export MyStruct foo)\n", "  (struct MyStruct (v i64))\n", "  (def foo () -> i64 7))\n", "(import m)\n", "(struct |m/s| (x i64))\n", "(data |m/D| (|m/V| (y i64)))\n", "(def use-m ((s |m/s|) (d |m/D|)) -> i64\n", "  (+ (match s ((|m/s| x) x)) (match d ((|m/V| y) y)) (m/foo)))\n", "(def main () -> i64 (use-m (|make-m/s| 1) (|m/V| 3)))\n")
	s3a := alCat("(struct |m/s| (x i64))\n", "(module m\n", "  (export foo)\n", "  (def foo () -> i64 7))\n", "(import m)\n", "(def g () -> i64 (if (|m/s-p| (|make-m/s| 5)) (|m/s-x| (|make-m/s| 6)) (m/foo)))\n", "(def main () -> i64 (g))\n")
	p1 := xarParseLisp(s1)
	p1m := xarParseLisp(s1m)
	p2 := xarParseLisp(s2)
	p3 := xarParseLisp(s3)
	p3m := xarParseLisp(s3m)
	p3a := xarParseLisp(s3a)
	if ((alHead(p1) == nil) ||
		(alHead(p1m) == nil) ||
		(alHead(p2) == nil) ||
		(alHead(p3) == nil) ||
		(alHead(p3m) == nil) ||
		(alHead(p3a) == nil)) {
		return xarStReport("w8-bug-render", nil, "parse error in w8-bug-render self-test")
	} else {
		return xarStMRenderSrc(
			s1,
			alTail(p1),
			r1Py("py")(r1Js("js"), r1Ts("ts"), r1Rs("rust"), r1Go("go"), r1Er("erl")),
			xarStMRenderSrc(
				s1m,
				alTail(p1m),
				r1mPy("py")(r1mTs("ts"), r1mRs("rust"), r1mGo("go")),
				func() any {
					r2Cmp := xarStMRcmpSrc(s2, alTail(p2), nil)
					fPy := xarPathJoin(td, "w8_r1.py")
					fJs := xarPathJoin(td, "w8_r1.js")
					fTs := xarPathJoin(td, "w8_r1.ts")
					fRs := xarPathJoin(td, "w8_r1.rs")
					fGo := xarPathJoin(td, "w8_r1.go")
					fmTs := xarPathJoin(td, "w8_r1m.ts")
					fmRs := xarPathJoin(td, "w8_r1m.rs")
					fmGo := xarPathJoin(td, "w8_r1m.go")
					writeFile(fPy, r1Py)
					writeFile(fJs, r1Js)
					writeFile(fTs, r1Ts)
					writeFile(fRs, r1Rs)
					writeFile(fGo, r1Go)
					writeFile(fmTs, r1mTs)
					writeFile(fmRs, r1mRs)
					writeFile(fmGo, r1mGo)
					okp, ep := xarValidatePy(fPy)
					okj, ej := xarValidateJs(fJs)
					okt, et := xarValidateTs(fTs)
					okr, er := xarValidateRust(fRs, td)
					okg, eg := xarValidateGo(fGo)
					oke, ee := xarStCheckErlStr(td, r1Er)
					okmt, emt := xarValidateTs(fmTs)
					okmr, emr := xarValidateRust(fmRs, td)
					okmg, emg := xarValidateGo(fmGo)
					xarSafeUnlink(fPy)
					xarSafeUnlink(fJs)
					xarSafeUnlink(fTs)
					xarSafeUnlink(fRs)
					xarSafeUnlink(fGo)
					xarSafeUnlink(fmTs)
					xarSafeUnlink(fmRs)
					xarSafeUnlink(fmGo)
					rv3 := xarStRenderAll7(s3, alTail(p3))
					rv3m := xarStRenderAll7(s3m, alTail(p3m))
					rv3a := xarStRenderAll7(s3a, alTail(p3a))
					ok3, e3 := xarStValidateAll7(td, "w8_s3", rv3, true)
					ok3m, e3m := xarStValidateAll7(td, "w8_s3m", rv3m, true)
					ok3a, e3a := xarStValidateAll7(td, "w8_s3a", rv3a, nil)
					t1Ok := alAnd(
						xarHasAll(r1Py, "type TDivA =", "class SDivA:"),
						func() any {
							return alAnd(
								xarHasAll(r1Js, "TDivA", "class SDivA"),
								func() any {
									return alAnd(
										xarHasAll(r1Ts, "export type TDivA =", "export interface SDivA"),
										func() any {
											return alAnd(
												xarHasAll(r1Rs, "pub type TDivA =", "pub struct SDivA"),
												func() any {
													return alAnd(
														xarHasAll(r1Go, "type TDivA =", "type SDivA struct"),
														func() any {
															return ((!(alTruthy(xarStrContainsP(r1Py, "t.TDivA")))) &&
																(!(alTruthy(xarStrContainsP(r1Rs, "t::TDivA")))) &&
																(!(alTruthy(xarStrContainsP(r1Go, "t.TDivA")))))
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
					tmOk := alAnd(
						xarHasAll(r1mPy, "type MDivA =", "M__MyStruct"),
						func() any {
							return alAnd(
								xarHasAll(r1mTs, "export type MDivA =", "m.MyStruct"),
								func() any {
									return alAnd(
										xarHasAll(r1mRs, "pub type MDivA =", "m::MyStruct"),
										func() any {
											return xarHasAll(r1mGo, "type MDivA =", "M__MyStruct")
										},
									)
								},
							)
						},
					)
					c2Ok := xarStMChk(
						r2Cmp,
						_has(
							"(def f ((x (map-get i64))) |->| (map-get i64) x)",
							"(lambda ((x (map-get i64))) |->| (map-get i64) x)",
						),
						_no("(get i64)"),
					)
					saOk := xarStW8SlashAdtOk(rv3)
					smOk := xarStW8SlashModOk(rv3m, rv3a)
					cm := xarStW8CtorMangle(td)
					cmOk := alAt(cm, 0)
					allOk := alAnd(
						okp,
						func() any {
							return alAnd(
								okj,
								func() any {
									return alAnd(
										okt,
										func() any {
											return alAnd(
												okr,
												func() any {
													return alAnd(
														okg,
														func() any {
															return alAnd(
																oke,
																func() any {
																	return alAnd(
																		okmt,
																		func() any {
																			return alAnd(
																				okmr,
																				func() any {
																					return alAnd(
																						okmg,
																						func() any {
																							return alAnd(
																								t1Ok,
																								func() any {
																									return alAnd(
																										tmOk,
																										func() any {
																											return alAnd(
																												c2Ok,
																												func() any {
																													return alAnd(
																														ok3,
																														func() any {
																															return alAnd(
																																ok3m,
																																func() any {
																																	return alAnd(
																																		ok3a,
																																		func() any {
																																			return alAnd(saOk, func() any { return alAnd(smOk, func() any { return cmOk }) })
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
					return xarStReport(
						"w8-bug-render",
						allOk,
						func() any {
							if alTruthy(allOk) {
								return "bar-escaped slash types, slash struct/ADT match patterns, slash-vs-module names across all 7 targets, compact |->| def/lambda and injectively mangled synthesized Rust make-* constructors ok"
							} else {
								return alCat(xarStMOkstrs(
									"py"(okp, ep),
									"js"(okj, ej),
									"ts"(okt, et),
									"rs"(okr, er),
									"go"(okg, eg),
									"erl"(oke, ee),
									"mts"(okmt, emt),
									"mrs"(okmr, emr),
									"mgo"(okmg, emg),
								), xarStMFlags("t1"(t1Ok), "tm"(tmOk), "c2"(c2Ok)), " [", e3, "] [", e3m, "] [", e3a, "]", xarStMFlags("sa"(saOk), "sm"(smOk)), " [", alAt(cm, 1), "]")
							}
						}(),
					)
				}(),
			),
		)
	}
}

// Alien source exercising every Wave-T9A typing form: closed unions `(or T1 T2 ...)` (bare, nested,
// generic, and inside `list`/`fn`/`pid`), typed actor handles `(pid M)`, and typed plus untyped
// `&rest` variadics.
func xarStT9aSrc() any {
	return alCat("(type IntOrStr (or i64 str))\n", "(type IntWorker (pid i64))\n", "(type (OrFirst a) (or a i64))\n", "(type (PidOf a) (pid a))\n", "(type UnionList (list (or i64 str)))\n", "(type UnionFn (fn ((or i64 str)) (or i64 str)))\n", "(type SymOrStr (or sym str))\n", "(def t9a-tag ((x (or i64 str))) -> str\n", "  (if (stringp x) \"str\" \"int\"))\n", "(def t9a-echo-pid ((p (pid i64))) -> (pid i64) p)\n", "(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool\n", "  (pidp p))\n", "(def t9a-union-len ((xs (list (or i64 str)))) -> i64\n", "  (len xs))\n", "(def t9a-count-rest ((a i64) &rest (xs (list i64))) -> i64\n", "  (+ a (len xs)))\n", "(def t9a-str-rest (&rest (ss (list str))) -> i64\n", "  (len ss))\n", "(def t9a-plain-rest ((a i64) &rest xs) -> i64\n", "  (+ a (len xs)))\n", "(def (t9a-first-or a) ((x (or a i64))) -> (or a i64) x)\n", "(def t9a-demo () -> i64\n", "  (+ (+ (t9a-count-rest 1 2 3 4) (t9a-str-rest \"a\" \"b\"))\n", "     (+ (+ (t9a-union-len (list 1 \"x\" 2)) (len (t9a-tag 7)))\n", "        (t9a-plain-rest 5 7 8))))\n")
}

// Fully typed Wave-T9A source whose Rust view is self-contained, so `rustc` can type-check the
// rendered `AlienVal` union, `Pid<M>` handle, and `Vec<T>` variadic signatures for real.
func xarStT9aRsSrc() any {
	return alCat("(type IntOrStr (or i64 str))\n", "(type IntWorker (pid i64))\n", "(type (PidOf a) (pid a))\n", "(type (OrFirst a) (or a i64))\n", "(type Nested (or i64 (or str bool)))\n", "(def t9a-rs-pid ((p (pid i64))) -> (pid i64) p)\n", "(def t9a-rs-union ((x (or i64 str))) -> (or i64 str) x)\n", "(def t9a-rs-rest ((a i64) &rest (xs (list i64))) -> i64 a)\n", "(def t9a-rs-call () -> i64 (+ (t9a-rs-rest 1 2 3 4) (t9a-rs-rest 5)))\n")
}

// Host-view shim supplying the ambient `Pid<M>` handle and `AlienVal` closed-union value the Rust
// view is written against (the Rust target is a view over the host's value type, as `Val` already is).
func xarStT9aRsShim() any {
	return alCat("use core::marker::PhantomData;\n", "#[derive(Debug, Clone, Copy, PartialEq, Eq)]\n", "pub struct Pid<M>(pub i64, pub PhantomData<M>);\n", "#[derive(Debug, Clone, PartialEq)]\n", "pub struct AlienVal<T>(pub i64, pub PhantomData<T>);\n")
}

// Python/JavaScript definitions for the Alien predicates the Wave-T9A source narrows unions with, so
// the rendered views run end to end under python3 and node.
func xarStT9aPyTail() any {
	return alCat("def stringp(x): return isinstance(x, str)\n", "def pidp(x): return isinstance(x, int)\n", "print(t9a_demo())\n")
}

// Node tail defining the same narrowing predicates before invoking the rendered demo.
func xarStT9aJsTail() any {
	return alCat("const stringp = (x) => typeof x === \"string\";\n", "const pidp = (x) => typeof x === \"bigint\";\n", "console.log(String(t9aDemo()));\n")
}

// Assert the Python view renders unions as PEP 604 alternatives, typed actors as `Pid[M]`, and typed
// `&rest` as a per-element `*xs: T` variadic (never the old `_rest` placeholder parameter).
func xarStT9aPyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"type IntOrStr = int | str",
			"type IntWorker = Pid[int]",
			"type OrFirst[A] = A | int",
			"type PidOf[A] = Pid[A]",
			"type UnionList = list[int | str]",
			"type SymOrStr = str",
			"def t9a_tag(x: int | str) -> str:",
			"def t9a_echo_pid(p: Pid[int]) -> Pid[int]:",
			"def t9a_pid_ok(p: Pid[int | str]) -> bool:",
			"def t9a_count_rest(a: int, *xs: int) -> int:",
			"def t9a_str_rest(*ss: str) -> int:",
			"def t9a_plain_rest(a: int, *xs) -> int:",
			"def t9a_first_or[A](x: A | int) -> A | int:",
		),
		_no(", _rest", "Or["),
	)
}

// Assert the JSDoc view spells unions as parenthesized alternatives, typed actors as `Pid<M>`, and
// variadics with the native `...xs` rest form.
func xarStT9aJsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			"@typedef {(bigint | string)} IntOrStr",
			"@typedef {Pid<bigint>} IntWorker",
			"@typedef {Pid<A>} PidOf",
			"@param {(bigint | string)} x",
			"@param {Pid<bigint>} p",
			"function t9aCountRest(a, ...xs)",
			"@param {...bigint} xs",
			"function t9aStrRest(...ss)",
			"function t9aPlainRest(a, ...xs)",
		),
		_no(", _rest"),
	)
}

// Assert the TypeScript view renders unions as `T1 | T2` (parenthesized inside array element
// position), typed actors as `Pid<M>`, and typed `&rest` as `...xs: readonly T[]`.
func xarStT9aTsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export type IntOrStr = bigint | string;",
			"export type IntWorker = Pid<bigint>;",
			"export type OrFirst<A> = A | bigint;",
			"export type PidOf<A> = Pid<A>;",
			"export type UnionList = readonly (bigint | string)[];",
			"export type UnionFn = ((a0: bigint | string) => bigint | string);",
			"export type SymOrStr = string;",
			"export function t9aTag(x: bigint | string): string {",
			"export function t9aPidOk(p: Pid<bigint | string>): boolean {",
			"export function t9aCountRest(a: bigint, ...xs: readonly bigint[]): bigint {",
			"export function t9aStrRest(...ss: readonly string[]): bigint {",
			"export function t9aPlainRest(a: bigint, ...xs: readonly unknown[]): bigint {",
		),
		_no(", _rest"),
	)
}

// Assert the Rust view renders unions as a commented `AlienVal`, typed actors as `Pid<M>`, and typed
// `&rest` as an owned `Vec<T>` tail.
func xarStT9aRsOk(rs any) any {
	return xarHasAll(
		rs,
		"pub type IntOrStr = AlienVal<(i64, String)>;",
		"pub type IntWorker = Pid<i64>;",
		"pub type OrFirst<A> = AlienVal<(A, i64)>;",
		"pub type PidOf<A> = Pid<A>;",
		"pub type UnionList = Vec<AlienVal<(i64, String)>>;",
		"pub type SymOrStr = AlienVal<(Symbol, String)>;",
		"pub fn t9a_pid_ok(p: Pid<AlienVal<(i64, String)>>) -> bool {",
		"pub fn t9a_count_rest(a: i64, xs: Vec<i64>) -> i64 {",
		"pub fn t9a_str_rest(ss: Vec<String>) -> i64 {",
	)
}

// Assert the Go view documents unions in an `any` comment, instantiates the generic `AlPid[M]`
// handle, and emits native `xs ...T` variadics.
func xarStT9aGoOk(goOut any) any {
	return xarStMChk(
		goOut,
		_has(
			"type AlPid[M any] any",
			"type IntOrStr = any /* int64 | string */",
			"type IntWorker = AlPid[int64]",
			"type OrFirst[A any] = any /* A | int64 */",
			"type PidOf[A any] = AlPid[A]",
			"type UnionList = []any /* int64 | string */",
			"type SymOrStr = any /* AlSym | string */",
			"func t9aPidOk(p AlPid[any /* int64 | string */]) bool {",
			"func t9aCountRest(a int64, xs ...int64) int64 {",
			"func t9aStrRest(ss ...string) int64 {",
			"func t9aPlainRest(a int64, xs ...any) int64 {",
		),
		_no("type AlPid any"),
	)
}

// Assert the Erlang view emits real `-type` attributes for unions, erases the message type of
// `(pid M)` to `pid()`, and packs a variadic tail into the single list argument its arity declares.
func xarStT9aErlOk(erlOut any) any {
	return xarStMChk(
		erlOut,
		_has(
			"-type intorstr() :: integer() | string().",
			"-type intworker() :: pid().",
			"-type orfirst(A) :: A | integer().",
			"-type pidof(_A) :: pid().",
			"-type unionlist() :: list(integer() | string()).",
			"-type unionfn() :: fun((integer() | string()) -> integer() | string()).",
			"-type symorstr() :: atom() | string().",
			"t9a_count_rest/2",
			"t9a_str_rest/1",
			"% -spec t9a_count_rest(integer(), list(integer())) -> integer().",
			"% -spec t9a_echo_pid(pid()) -> pid().",
			"t9a_count_rest(1, [2, 3, 4])",
			"t9a_str_rest([\"a\", \"b\"])",
			"t9a_plain_rest(5, [7, 8])",
		),
		_no("pid(integer())", "%% -type intorstr"),
	)
}

// Extra Alien source pinning the two Wave-T9A spellings the shared fixture never reaches in the
// C++20 view: the untyped `pid` handle (`AlPid<>`) and a nested union, which flattens into one
// comment because C++ block comments do not nest.
func xarStT9aCppExtraSrc() any {
	return alCat("(type AnyWorker pid)\n", "(type Nested (or i64 (or str bool)))\n", "(def t9a-cpp-any-pid ((p pid)) -> pid p)\n", "(def t9a-cpp-nested ((x (or i64 (or str bool)))) -> (or i64 (or str bool)) x)\n")
}

// Assert the C++20 view spells closed unions as an `AlVal` value plus an alternatives comment,
// typed actors as the generic `AlPid<M>` handle, and a typed `&rest` tail as one
// `const std::vector<T>&` parameter the call site fills with a braced list.
func xarStT9aCppOk(cppOut any, cppX any) any {
	return alAnd(
		xarStMChk(
			cppOut,
			_has(
				"template <typename M = void>\nstruct AlPid {",
				"using IntOrStr = AlVal /* int64_t | std::string */;",
				"using IntWorker = AlPid<int64_t>;",
				"template <typename A = AlVal>\nusing OrFirst = AlVal /* A | int64_t */;",
				"template <typename A = AlVal>\nusing PidOf = AlPid<A>;",
				"using UnionList = std::vector<AlVal /* int64_t | std::string */>;",
				"using UnionFn = std::function<AlVal /* int64_t | std::string */(AlVal /* int64_t | std::string */)>;",
				"using SymOrStr = AlVal /* AlSym | std::string */;",
				"[[nodiscard]] std::string t9a_tag(AlVal /* int64_t | std::string */ x) {",
				"[[nodiscard]] AlPid<int64_t> t9a_echo_pid(AlPid<int64_t> p) {",
				"[[nodiscard]] bool t9a_pid_ok(AlPid<AlVal /* int64_t | std::string */> p) {",
				"al_is_pid(p)",
				"[[nodiscard]] int64_t t9a_count_rest(int64_t a, const std::vector<int64_t>& xs) {",
				"[[nodiscard]] int64_t t9a_str_rest(const std::vector<std::string>& ss) {",
				"[[nodiscard]] int64_t t9a_plain_rest(int64_t a, const std::vector<AlVal>& xs) {",
				"t9a_count_rest(int64_t{1}, {int64_t{2}, int64_t{3}, int64_t{4}})",
				"t9a_str_rest({\"a\", \"b\"})",
				"t9a_plain_rest(int64_t{5}, {int64_t{7}, int64_t{8}})",
			),
			_no("Or<", ", _rest", "using AlPid = int64_t;"),
		),
		func() any {
			return xarHasAll(
				cppX,
				"using AnyWorker = AlPid<>;",
				"using Nested = AlVal /* int64_t | std::string | bool */;",
				"[[nodiscard]] AlPid<> t9a_cpp_any_pid(AlPid<> p) {",
			)
		},
	)
}

// Assert both compact rewriters round-trip every Wave-T9A form verbatim and still re-read as Alien.
func xarStT9aCmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		(!(alHead(xarParseLisp(cmpSrc)) == nil)),
		func() any {
			return alAnd(
				(!(alHead(xarParseLisp(cmpAst)) == nil)),
				func() any {
					return alAnd(
						xarHasAll(
							cmpSrc,
							"(type IntOrStr (or i64 str))",
							"(type IntWorker (pid i64))",
							"(type (OrFirst a) (or a i64))",
							"(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool",
							"&rest (xs (list i64))",
							"(def t9a-str-rest (&rest (ss (list str))) -> i64",
							"(def t9a-plain-rest ((a i64) &rest xs) -> i64",
						),
						func() any {
							return xarHasAll(
								cmpAst,
								"(type intorstr (or i64 str))",
								"(type intworker (pid i64))",
								"(type (orfirst a) (or a i64))",
								"&rest (xs (list i64))",
								"(def t9a-str-rest (&rest (ss (list str))) -> i64",
								"(def t9a-plain-rest ((a i64) &rest xs) -> i64",
							)
						},
					)
				},
			)
		},
	)
}

// Wave-T9A typing parity: closed unions `(or T1 T2 ...)`, typed actor handles `(pid M)`, and typed
// `&rest (xs (list T))` variadics rendered idiomatically across all 7 targets, with live python3 and
// node runs (`19`), Node TS stripping, `rustc`, `gofmt`, `erlc`, and compact round-trip checks.
// !caps: (!io !fs !exec)
func xarStT9aTypesAllLangs(td any) any {
	src := xarStT9aSrc()
	rsSrc := xarStT9aRsSrc()
	cxSrc := xarStT9aCppExtraSrc()
	pres := xarParseLisp(src)
	rsPres := xarParseLisp(rsSrc)
	cxPres := xarParseLisp(cxSrc)
	if ((alHead(pres) == nil) || (alHead(rsPres) == nil) || (alHead(cxPres) == nil)) {
		return xarStReport("t9a-types-all-langs", nil, "parse error in t9a-types-all-langs fixtures")
	} else {
		forms := alTail(pres)
		rsForms := alTail(rsPres)
		cxForms := alTail(cxPres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(
				js("js"),
				ts("ts"),
				rs("rust"),
				goOut(_go),
				erlOut("erl"),
				cmpSrc(_cmpSrc),
				cmpAst(_cmp),
			),
			func() any {
				rsLive := xarStMRs(rsSrc, rsForms, "rust", nil)
				cppOut := xarStMRs(src, forms, "cpp", nil)
				cppX := xarStMRs(cxSrc, cxForms, "cpp", nil)
				return xarWithPyJsCheck(
					td,
					"t9aty",
					py,
					js,
					pySynOk,
					pySynErr,
					jsSynOk,
					jsSynErr,
					xarStMWithVal(
						td,
						(tsOk(tsErr, "t9a_typing.ts", ts, "ts"))(
							goOk(goErr, "t9a_typing.go", goOut, "go"),
							rsOk(rsErr, "t9a_typing.rs", alCat(xarStT9aRsShim(), rsLive), "rust"),
							erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
							cppOk(cppErr, "t9a_cpp.cpp", cppOut, "cpp"),
							cppxOk(cppxErr, "t9a_cpp_x.cpp", cppX, "cpp"),
						),
						func() any {
							nodeb := xarWhichCached("node", td)
							jr := func() any {
								if alEqual(nodeb, "") {
									xarSkip("node", "t9a-types node", alCat(td, "/x"))
									return []any{0, "19", ""}
								} else {
									return sysExec([]any{nodeb, "-"}, alCat(js, "\n", xarStT9aJsTail()))
								}
							}()
							pyRun := xarStRunPy(td, "t9a-types python", py, xarStT9aPyTail(), "19")
							jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), "19"))
							pyChk := xarStT9aPyOk(py)
							jsChk := xarStT9aJsOk(js)
							tsChk := xarStT9aTsOk(ts)
							rsChk := alAnd(
								xarStT9aRsOk(rs),
								func() any {
									return xarHasAll(
										rsLive,
										"pub type Nested = AlienVal<(i64, String, bool)>;",
										"pub fn t9a_rs_union(x: AlienVal<(i64, String)>) -> AlienVal<(i64, String)> {",
										"pub fn t9a_rs_pid(p: Pid<i64>) -> Pid<i64> {",
										"pub fn t9a_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
										"(t9a_rs_rest(1, vec![2, 3, 4]) + t9a_rs_rest(5, vec![]))",
									)
								},
							)
							goChk := xarStT9aGoOk(goOut)
							erlChk := xarStT9aErlOk(erlOut)
							cmpOk := xarStT9aCmpOk(cmpSrc, cmpAst)
							cppChk := xarStT9aCppOk(cppOut, cppX)
							ok := alAnd(
								pySynOk,
								func() any {
									return alAnd(
										jsSynOk,
										func() any {
											return alAnd(
												tsOk,
												func() any {
													return alAnd(
														goOk,
														func() any {
															return alAnd(
																rsOk,
																func() any {
																	return alAnd(
																		erlOk,
																		func() any {
																			return alAnd(
																				cppOk,
																				func() any {
																					return alAnd(
																						cppxOk,
																						func() any {
																							return alAnd(
																								pyRun,
																								func() any {
																									return alAnd(
																										jsRun,
																										func() any {
																											return alAnd(
																												pyChk,
																												func() any {
																													return alAnd(
																														jsChk,
																														func() any {
																															return alAnd(
																																tsChk,
																																func() any {
																																	return alAnd(
																																		rsChk,
																																		func() any {
																																			return alAnd(
																																				goChk,
																																				func() any {
																																					return alAnd(erlChk, func() any { return alAnd(cppChk, func() any { return cmpOk }) })
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							return xarStReport(
								"t9a-types-all-langs",
								ok,
								func() any {
									if alTruthy(ok) {
										return "closed unions, typed (pid M) actors and typed &rest across all 8 targets + py/js run=19 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok"
									} else {
										return alCat(xarStMOkstrs(
											"py-syn"(pySynOk, pySynErr),
											"js-syn"(jsSynOk, jsSynErr),
											"ts"(tsOk, tsErr),
											"go"(goOk, goErr),
											"rs"(rsOk, rsErr),
											"erl"(erlOk, erlErr),
											"cpp"(cppOk, cppErr),
											"cppx"(cppxOk, cppxErr),
										), " py-run=", xarStMTf(pyRun), " js-run=", func() any { if alTruthy(jsRun) { return "t" }; return alCat("nil(", alHead(alTail(jr)), "|", nth(2, jr), ")") }(), xarStMFlags(
											"py"(pyChk),
											"js"(jsChk),
											"ts-c"(tsChk),
											"rs-c"(rsChk),
											"go-c"(goChk),
											"erl-c"(erlChk),
											"cpp-c"(cppChk),
											"cmp"(cmpOk),
										))
									}
								}(),
							)
						}(),
					),
				)
			}(),
		)
	}
}

// Write one rendered C++20 test program to a temporary `.cpp` file, syntax-check via `g++ -std=c++20 -fsyntax-only`, and unlink it.
// !caps: (!io !fs !exec)
func xarStCppCheckOne(td any, stem any, srcCpp any) any {
	return xarStMWithVal(td, (ok(err, alCat(stem, ".cpp"), srcCpp, "cpp"))(), alValues(ok, err))
}

// Self-test verifying the C++20 renderer across `cpp`/`c++`/`cxx` aliases, namespaces, structs, `std::variant` ADTs,
// `std::optional`, `std::get_if` matching, infix/bitwise ops, `sexp(...)` GPU AST literals, docblocks, and `g++ -std=c++20`.
// !caps: (!io !fs !exec)
func xarStCpp(td any) any {
	normOk := (alEqual(xarNormLang("cpp"), "cpp") &&
		alEqual(xarNormLang("c++"), "cpp") &&
		alEqual(xarNormLang("cxx"), "cpp") &&
		alEqual(xarNormLang("C++"), "cpp"))
	richSrc := alCat(";;; ============================================================================\n", ";;; Section 1: Banner comment should NOT attach as docblock\n", ";;; ============================================================================\n", "(def no-banner-doc ((x i64)) -> i64 x)\n\n", ";; Detached comment before blank line.\n\n", "(def detached-doc ((x i64)) -> i64 x)\n\n", ";; Core GPU and ADT module.\n", "(module adt.core\n", "  ;; Generic option sum type.\n", "  (data (Option a) (None) (Some (val a)))\n", "  ;; Recursive integer list.\n", "  (data IntList (Nil) (Cons (head i64) (tail IntList)))\n", "  ;; Shape ADT via deftype.\n", "  (deftype Shape (Circle (r f64)) (Rect (w f64) (h f64)))\n", "  ;; Boxed value struct.\n", "  (struct (Box a) (val a))\n", "  ;; Self-recursive node struct.\n", "  (defstruct Node (id i64) (next Node))\n", "  ;; Unwraps positive option values.\n", "  ;; Falls back when None or non-positive.\n", "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n", "    (decreases fb)\n", "    (match opt\n", "      (None fb)\n", "      ((Some v) :when (> v 0) v)\n", "      ((Some _) fb)))\n", "  ;; Optional lookup returning (? i64).\n", "  (def safe-div ((a i64) (b i64)) -> (? i64)\n", "    (if (= b 0) nil (/ a b)))\n", "  ;; Bitwise and arithmetic helper.\n", "  (def bit-mix ((a i64) (b i64)) -> i64\n", "    (let* ((lo (fxand a 255))\n", "           (hi (fxshl (fxor b 1) 4))\n", "           (sh (fxshr hi 2))\n", "           (xr (fxxor lo sh)))\n", "      (+ (mod xr 97) (- a b))))\n", "  ;; Computes grid dimensions as typed vector.\n", "  (def launch-grid ((n i64) (bs i64)) -> (list i64)\n", "    (list (/ (+ n (- bs 1)) bs) 1 1))\n", "  ;; Pure macro inside module.\n", "  (defmacro when-ok (c &rest body)\n", "    `(if ,c (progn ,@body) nil)))\n\n", "(import adt.core :as adt)\n\n", ";; Mutual recursion forward-declaration test.\n", "(def is-even ((n i64)) -> bool (if (= n 0) t (is-odd (- n 1))))\n", "(def is-odd ((n i64)) -> bool (if (= n 0) nil (is-even (- n 1))))\n\n", ";; Keyword mangling + effects + lambda + quoted GPU kernel AST.\n", "(def foo-bar ((class i64) (template i64) (operator i64) (and i64)) -> i64 !io\n", "  (let ((f (lambda (x) (+ x 1))))\n", "    (progn\n", "      (print (str (funcall f class)))\n", "      (+ class template operator and))))\n", "(def foo_bar (x) x)\n", "(def gpu-kernel-ast () -> any\n", "  '(def-kernel axpy\n", "     ((alpha f32) (x (slice f32 global)) (out (slice f32 global mut)) (n i32))\n", "     (:block (32 1 1))\n", "     (let ((idx i64 (tid-x)))\n", "       (if (< idx (cast i64 n))\n", "         (put! out idx (* alpha (at x idx)))))))\n", ";; Global entrypoint renamed safely away from C++ int ::main.\n", "(def main () -> i64\n", "  (let* (((opt (adt/Option i64)) (adt/Some (adt/box-val (adt/make-box 42))))\n", "         ((v i64) (adt/unwrap-pos opt 0))\n", "         (d (adt/safe-div v 2))\n", "         (raw \"a\\nb\\t\\\"", bytesByte(255), bytesByte(128), "ok\")\n", "         (ast (gpu-kernel-ast)))\n", "    (if (and (is-even 4) (!= v 0) (not (null d)) (not (null raw)) (not (null ast)))\n", "      (+ v (adt/bit-mix 10 3))\n", "      0)))\n")
	pres1 := xarParseLisp(xarStSyntheticSrc())
	pres2 := xarParseLisp(richSrc)
	if ((alHead(pres1) == nil) || (alHead(pres2) == nil)) {
		return xarStReport("cpp-renderer", nil, "failed to parse cpp self-test sources")
	} else {
		cppSyn := xarStMR(alTail(pres1), "cpp", true)
		return xarStMRenderSrc(
			richSrc,
			alTail(pres2),
			cppRich("cpp")(cppRichAnn("cpp", true)),
			func() any {
				ok1, err1 := xarStCppCheckOne(td, "cpp_syn", cppSyn)
				ok2, err2 := xarStCppCheckOne(td, "cpp_rich", cppRich)
				ok3, err3 := xarStCppCheckOne(td, "cpp_rich_ann", cppRichAnn)
				synChk := xarHasAll(
					cppSyn,
					"// [Alien pure view (cpp)",
					"#include <cstdint>",
					"#include <variant>",
					"#include <optional>",
					"// Alien: ",
					"struct Pt {",
					"make_pt(",
					"switch (al_int(",
					"al_sym(",
				)
				richChk := xarStMChk(
					cppRich,
					_has(
						"namespace adt::core {",
						"}  // namespace adt::core",
						"template <typename A = AlVal>\nstruct None {};",
						"template <typename A = AlVal>\nstruct Some {",
						"using Option = std::variant<None<A>, Some<A>>;",
						"using IntList = std::variant<Nil, Cons>;",
						"AlBox<IntList> tail;",
						"using Shape = std::variant<Circle, Rect>;",
						"AlBox<Node> next;",
						"std::optional<int64_t> safe_div(",
						"return std::nullopt;",
						"std::vector<int64_t> launch_grid(",
						"std::get_if<None<int64_t>>(&",
						"std::get_if<Some<int64_t>>(&",
						"// effects: !io",
						"[[nodiscard]] bool is_odd(int64_t n);",
						"class_",
						"template_",
						"operator_",
						"and_",
						"foo_bar(",
						"foo_bar_2(",
						"sexp(",
						"al_sym(\"def-kernel\")",
						"[=](auto x)",
						"int64_t main_()",
						"\\377\\200",
						"const auto ",
						"const int64_t ",
					),
					_no("/// Section 1:", "/// Detached comment"),
				)
				docChk := xarHasAll(
					cppRich,
					"/// Core GPU and ADT module.\nnamespace adt::core {",
					"/// Generic option sum type.\ntemplate <typename A = AlVal>\nstruct None",
					"/// Boxed value struct.\ntemplate <typename A = AlVal>\nstruct Box",
					"/// Unwraps positive option values.\n/// Falls back when None or non-positive.\n[[nodiscard]] int64_t unwrap_pos(",
				)
				annChk := xarStrContainsP(cppRichAnn, "// Alien: ")
				allOk := alAnd(
					normOk,
					func() any {
						return alAnd(
							ok1,
							func() any {
								return alAnd(
									ok2,
									func() any {
										return alAnd(
											ok3,
											func() any {
												return alAnd(
													synChk,
													func() any {
														return alAnd(richChk, func() any { return alAnd(docChk, func() any { return annChk }) })
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				return xarStReport(
					"cpp-renderer",
					allOk,
					func() any {
						if alTruthy(allOk) {
							return alCat("g++ -std=c++20=", xarStMTf(ok1), "/", xarStMTf(ok2), "/", xarStMTf(ok3), ", cpp/c++/cxx norm, namespace/variant/optional/get_if/sexp/docblocks ok")
						} else {
							return alCat("norm=", xarStMTf(normOk), xarStMFlags(
								"ok1"(ok1),
								"ok2"(ok2),
								"ok3"(ok3),
								"syn"(synChk),
								"rich"(richChk),
								"doc"(docChk),
								"ann"(annChk),
							), " e1=", err1, " e2=", err2, " e3=", err3)
						}
					}(),
				)
			}(),
		)
	}
}

// Alien source pinning the Wave-T9A renderer fixes: a type alias on a `&rest` binder (H14), narrowed
// closed-union and nullable returns (H15), `&rest` lambdas packed at their call sites (H16), and
// `(or T nil)` / `(or nil T)` canonicalized to the nullable wrapper (H17).
func xarStT9aFixSrc() any {
	return alCat("(type T9afIds (list i64))\n", "(type T9afNullI (or i64 nil))\n", "(type T9afScalar (or i64 str))\n", "(def t9af-head-alias ((a i64) &rest (xs T9afIds)) -> i64 (fx+ a (len xs)))\n", "(def t9af-or-nil ((x (or i64 nil))) -> i64 (if (null x) 0 x))\n", "(def t9af-nil-or ((x (or nil str))) -> i64 (if (null x) 0 (string-length x)))\n", "(def t9af-alias-nil ((x T9afNullI)) -> i64 (if (null x) 7 x))\n", "(def t9af-narrow ((x (or i64 str))) -> i64 (if (stringp x) (string-length x) x))\n", "(def t9af-alias-narrow ((x T9afScalar)) -> i64 (if (numberp x) x 0))\n", "(def t9af-opt-union ((x (? (or i64 str)))) -> i64\n", "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n", "(def t9af-lam ((n i64)) -> i64\n", "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 (fx+ a (len zs)))))\n", "    (fx+ (funcall f n 1 2 3)\n", "         (funcall (lambda ((a i64) &rest (ws (list i64))) -> i64 (fx+ a (len ws))) n 4 5))))\n", "(def t9af-demo () -> i64\n", "  (let* ((v1 (t9af-head-alias 1 2 3))\n", "         (v2 (t9af-or-nil 4))\n", "         (v3 (t9af-nil-or \"ab\"))\n", "         (v4 (t9af-alias-nil 7))\n", "         (v5 (t9af-narrow 9))\n", "         (v6 (t9af-alias-narrow 5))\n", "         (v7 (t9af-opt-union 8))\n", "         (v8 (t9af-opt-union nil))\n", "         (v9 (t9af-lam 1)))\n", "    (fx+ v1 (fx+ v2 (fx+ v3 (fx+ v4 (fx+ v5 (fx+ v6 (fx+ v7 (fx+ v8 v9))))))))))\n")
}

// Self-contained Wave-T9A fix source whose Rust view type-checks under `rustc` on its own: aliased
// and plain `&rest` tails, nullable unions in both member orders, and packed `&rest` lambda calls.
func xarStT9aFixRsSrc() any {
	return alCat("(type T9afRsIds (list i64))\n", "(def t9af-rs-rest ((a i64) &rest (xs T9afRsIds)) -> i64 a)\n", "(def t9af-rs-null ((x (or i64 nil))) -> (or nil i64) x)\n", "(def t9af-rs-lam ((n i64)) -> i64\n", "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 a)))\n", "    (fx+ (funcall f n 1 2 3) (t9af-rs-rest n 4 5))))\n")
}

// Wave-T9A closed-union regression source (`tests/regress/t9a_or_basic_ok.aln`) whose C++20 view must
// pass `g++ -std=c++20 -fsyntax-only` with zero errors now that narrowed union returns convert.
func xarStT9aFixOrSrc() any {
	return alCat("(type Scalar (or i64 str))\n", "(def wrap-i ((n i64)) -> (or i64 str) n)\n", "(def wrap-s ((s str)) -> (or i64 str) s)\n", "(def size ((x (or i64 str))) -> i64\n", "  (if (stringp x) (string-length x) x))\n", "(def nested ((x (or i64 (or str (or i64 sym))))) -> i64\n", "  (cond ((stringp x) 1) ((symbolp x) 2) (t x)))\n", "(def nullable ((x (? (or i64 str)))) -> i64\n", "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n", "(def via-alias ((x Scalar)) -> i64\n", "  (if (numberp x) x 0))\n", "(def pick ((n i64)) -> (or i64 str)\n", "  (cond ((> n 0) n) ((equal n 0) \"zero\") (t -1)))\n")
}

// Python tail defining the narrowing predicates the fix fixture uses before printing the demo total.
func xarStT9aFixPyTail() any {
	return alCat("def stringp(x): return isinstance(x, str)\n", "def numberp(x): return isinstance(x, int) and not isinstance(x, bool)\n", "print(t9af_demo())\n")
}

// Node tail defining the same predicates over the BigInt integer model before printing the total.
func xarStT9aFixJsTail() any {
	return alCat("const stringp = (x) => typeof x === \"string\";\n", "const numberp = (x) => typeof x === \"bigint\";\n", "console.log(String(t9afDemo()));\n")
}

// Assert the Python view unwraps an aliased `&rest` element type and spells both nil-union orders
// with `| None` instead of the dynamic `Any` fallback.
func xarStT9aFixPyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"type T9afIds = list[int]",
			"type T9afNullI = int | None",
			"def t9af_head_alias(a: int, *xs: int) -> int:",
			"def t9af_or_nil(x: int | None) -> int:",
			"def t9af_nil_or(x: str | None) -> int:",
			"def t9af_opt_union(x: int | str | None) -> int:",
		),
		_no("T9afIds]", "*xs: T9afIds", "| Any"),
	)
}

// Assert the JSDoc view documents the aliased variadic per element and both nil-union orders as
// `| null`, never the dynamic `*` / `unknown` fallback.
func xarStT9aFixJsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			"@typedef {(bigint | null)} T9afNullI",
			"@param {bigint} a @param {...bigint} xs",
			"@param {(bigint | null)} x",
			"@param {(string | null)} x",
			"@param {((bigint | string) | null)} x",
		),
		_no("...T9afIds"),
	)
}

// Assert the TypeScript view spells the aliased variadic as `...xs: readonly bigint[]` and the
// nil unions as `T | null`.
func xarStT9aFixTsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export type T9afNullI = bigint | null;",
			"export function t9afHeadAlias(a: bigint, ...xs: readonly bigint[]): bigint {",
			"export function t9afOrNil(x: bigint | null): bigint {",
			"export function t9afNilOr(x: string | null): bigint {",
		),
		_no("readonly T9afIds[]"),
	)
}

// Assert the Rust view owns the aliased `&rest` tail as `Vec<i64>`, renders both nil-union orders as
// `Option<T>`, and packs every variadic call (top level, let-bound lambda, inline lambda).
func xarStT9aFixRsOk(rs any, rsLive any) any {
	return alAnd(
		xarStMChk(
			rs,
			_has(
				"pub type T9afIds = Vec<i64>;",
				"pub type T9afNullI = Option<i64>;",
				"pub fn t9af_head_alias(a: i64, xs: Vec<i64>) -> i64 {",
				"pub fn t9af_or_nil(x: Option<i64>) -> i64 {",
				"pub fn t9af_nil_or(x: Option<String>) -> i64 {",
				"f(n, vec![1, 2, 3])",
				"})(n, vec![4, 5])",
			),
			_no("Vec<T9afIds>"),
		),
		func() any {
			return xarHasAll(
				rsLive,
				"pub fn t9af_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
				"pub fn t9af_rs_null(x: Option<i64>) -> Option<i64> {",
				"t9af_rs_rest(n, vec![4, 5])",
			)
		},
	)
}

// Assert the Go view keeps the aliased `&rest` tail as a native `...int64` variadic and renders both
// nil-union orders as pointer nullables.
func xarStT9aFixGoOk(goOut any) any {
	return xarStMChk(
		goOut,
		_has(
			"type T9afIds = []int64",
			"type T9afNullI = *int64",
			"func t9afHeadAlias(a int64, xs ...int64) int64 {",
			"func t9afOrNil(x *int64) int64 {",
			"func t9afNilOr(x *string) int64 {",
		),
		_no("...T9afIds"),
	)
}

// Assert the Erlang view declares the nil unions through its `nil` alternative and packs every
// `&rest` lambda call into the single list argument the rendered `fun` takes.
func xarStT9aFixErlOk(erlOut any) any {
	return xarHasAll(
		erlOut,
		"-type t9afnulli() :: integer() | nil.",
		"t9af_head_alias(1, [2, 3])",
		"F(N, [1, 2, 3])",
		"end)(N, [4, 5])",
	)
}

// Assert the C++20 view unwraps the aliased `&rest` element type, spells both nil-union orders as
// `std::optional<T>`, narrows every dynamic return through `al_narrow`, and packs `&rest` lambdas.
func xarStT9aFixCppOk(cppOut any) any {
	return xarStMChk(
		cppOut,
		_has(
			"using T9afIds = std::vector<int64_t>;",
			"using T9afNullI = std::optional<int64_t>;",
			"template <typename R, typename T> inline R al_narrow(T&& x) {",
			"[[nodiscard]] int64_t t9af_head_alias(int64_t a, const std::vector<int64_t>& xs) {",
			"[[nodiscard]] int64_t t9af_or_nil(std::optional<int64_t> x) {",
			"[[nodiscard]] int64_t t9af_nil_or(std::optional<std::string> x) {",
			"return al_narrow<int64_t>(x);",
			"f(n, {int64_t{1}, int64_t{2}, int64_t{3}})",
			"})(n, {int64_t{4}, int64_t{5}})",
		),
		_no("std::vector<T9afIds>"),
	)
}

// Wave-T9A fix regressions (H14 aliased `&rest` element types, H15 narrowed union and nullable
// returns in C++20, H16 packed `&rest` lambda call sites, H17 `(or T nil)` nullable canonicalization)
// across all 8 targets, with live python3, node, TypeScript, gofmt, erlc, rustc and g++ -std=c++20.
// !caps: (!io !fs !exec)
func xarStT9aFixes(td any) any {
	src := xarStT9aFixSrc()
	rsSrc := xarStT9aFixRsSrc()
	orSrc := xarStT9aFixOrSrc()
	pres := xarParseLisp(src)
	rsPres := xarParseLisp(rsSrc)
	orPres := xarParseLisp(orSrc)
	if ((alHead(pres) == nil) || (alHead(rsPres) == nil) || (alHead(orPres) == nil)) {
		return xarStReport("t9a-fixes", nil, "parse error in t9a-fixes fixtures")
	} else {
		forms := alTail(pres)
		rsForms := alTail(rsPres)
		orForms := alTail(orPres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cppOut("cpp")),
			func() any {
				rsLive := xarStMRs(rsSrc, rsForms, "rust", nil)
				orCpp := xarStMRs(orSrc, orForms, "cpp", nil)
				cmpSrc := xarStMRcmpSrc(src, forms, map[any]any{})
				return xarWithPyJsCheck(
					td,
					"t9afix",
					py,
					js,
					pySynOk,
					pySynErr,
					jsSynOk,
					jsSynErr,
					xarStMWithVal(
						td,
						(tsOk(tsErr, "t9a_fix.ts", ts, "ts"))(
							goOk(goErr, "t9a_fix.go", goOut, "go"),
							rsOk(rsErr, "t9a_fix.rs", rsLive, "rust"),
							erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
							cppOk(cppErr, "t9a_fix_cpp.cpp", cppOut, "cpp"),
							orcOk(orcErr, "t9a_fix_or.cpp", orCpp, "cpp"),
						),
						func() any {
							nodeb := xarWhichCached("node", td)
							jr := func() any {
								if alEqual(nodeb, "") {
									xarSkip("node", "t9a-fixes node", alCat(td, "/x"))
									return []any{0, "44", ""}
								} else {
									return sysExec([]any{nodeb, "-"}, alCat(js, "\n", xarStT9aFixJsTail()))
								}
							}()
							pyRun := xarStRunPy(td, "t9a-fixes python", py, xarStT9aFixPyTail(), "44")
							jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), "44"))
							pyChk := xarStT9aFixPyOk(py)
							jsChk := xarStT9aFixJsOk(js)
							tsChk := xarStT9aFixTsOk(ts)
							rsChk := xarStT9aFixRsOk(rs, rsLive)
							goChk := xarStT9aFixGoOk(goOut)
							erlChk := xarStT9aFixErlOk(erlOut)
							cppChk := xarStT9aFixCppOk(cppOut)
							cmpChk := xarHasAll(cmpSrc, "(type T9afNullI (or i64 nil))", "((a i64) &rest (xs T9afIds))")
							ok := alAnd(
								pySynOk,
								func() any {
									return alAnd(
										jsSynOk,
										func() any {
											return alAnd(
												tsOk,
												func() any {
													return alAnd(
														goOk,
														func() any {
															return alAnd(
																rsOk,
																func() any {
																	return alAnd(
																		erlOk,
																		func() any {
																			return alAnd(
																				cppOk,
																				func() any {
																					return alAnd(
																						orcOk,
																						func() any {
																							return alAnd(
																								pyRun,
																								func() any {
																									return alAnd(
																										jsRun,
																										func() any {
																											return alAnd(
																												pyChk,
																												func() any {
																													return alAnd(
																														jsChk,
																														func() any {
																															return alAnd(
																																tsChk,
																																func() any {
																																	return alAnd(
																																		rsChk,
																																		func() any {
																																			return alAnd(
																																				goChk,
																																				func() any {
																																					return alAnd(erlChk, func() any { return alAnd(cppChk, func() any { return cmpChk }) })
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							return xarStReport(
								"t9a-fixes",
								ok,
								func() any {
									if alTruthy(ok) {
										return "H14 aliased &rest elements, H15 narrowed union/nullable returns, H16 packed &rest lambdas, H17 (or T nil) nullables across all 8 targets + py/js run=44 + TS/gofmt/rustc/erlc/g++ -std=c++20 (t9a_or_basic_ok too)"
									} else {
										return alCat(xarStMOkstrs(
											"py-syn"(pySynOk, pySynErr),
											"js-syn"(jsSynOk, jsSynErr),
											"ts"(tsOk, tsErr),
											"go"(goOk, goErr),
											"rs"(rsOk, rsErr),
											"erl"(erlOk, erlErr),
											"cpp"(cppOk, cppErr),
											"or-cpp"(orcOk, orcErr),
										), " py-run=", xarStMTf(pyRun), " js-run=", func() any { if alTruthy(jsRun) { return "t" }; return alCat("nil(", alHead(alTail(jr)), "|", nth(2, jr), ")") }(), xarStMFlags(
											"py"(pyChk),
											"js"(jsChk),
											"ts-c"(tsChk),
											"rs-c"(rsChk),
											"go-c"(goChk),
											"erl-c"(erlChk),
											"cpp-c"(cppChk),
											"cmp"(cmpChk),
										))
									}
								}(),
							)
						}(),
					),
				)
			}(),
		)
	}
}

// Build a `depth`-deep nested `(pt-x (pt-x ... p))` Alien expression to verify O(N) rendering (C-C7 regression guard).
func xarStCppNestAcc(depth any, inner any) any {
	if (depth <= 0) {
		return inner
	} else {
		return xarStCppNestAcc(alWrap((depth - 1)), alCat("(pt-x ", inner, ")"))
	}
}

// Self-test compiling and executing C++20 regression programs under both `g++ -std=c++20 -Wall -Wextra -Werror` and `clang++ -std=c++20 -Wall -Wextra -Werror` covering C-C1..C-C7, C-H1..C-H9, and C-M1..C-M4.
// !caps: (!io !fs !exec)
func xarStCppRegress(td any) any {
	bidiRlo := alCat(bytesByte(226), bytesByte(128), bytesByte(174))
	nulStr := alCat("a", bytesByte(0), "b")
	regSrc := alCat(";; Trailing backslash comment should not splice the next line \\\n", ";; Trailing backslash with spaces \\   \n", "(def after-bs-doc ((x i64)) -> i64 (+ x 1))\n\n", ";; C-C6: Forward references to def, defmacro, struct, data, type, and inferred multi-return.\n", "(def call-fwd ((p LatePair)) -> i64\n", "  (bind (a b) (late-mv (latepair-x p))\n", "    (+ a b (late-mac 3))))\n", "(type LateInt i64)\n", "(struct LatePair (x LateInt) (y LateInt))\n", "(def late-mv (n) (if (> n 0) (values n (+ n 1)) (values 0 0)))\n", "(defmacro late-mac (v) (+ v 10))\n\n", ";; C-C3 & C-H6: Generic ADT whose type params match variant names + nested generic ADT match.\n", "(data (Result ok err) (Ok (val ok)) (Err (err err)))\n", "(data (Option a) (None) (Some (val a)))\n", "(def (result-unwrap-or ok err) ((r (Result ok err)) (d ok)) -> ok\n", "  (match r ((Ok v) v) ((Err _) d)))\n", "(def nested-gen-match ((o (Option (Result i64 str)))) -> i64\n", "  (match o (None -1) ((Some r) (match r ((Ok n) n) ((Err _) -2)))))\n\n", ";; C-C1: Guarded or-pattern with 4 bindings (>120 bytes, must not truncate with ...).\n", "(struct Quad (alpha-field i64) (beta-field i64) (gamma-field i64) (delta-field i64))\n", "(def guarded-or-long ((q Quad)) -> i64\n", "  (match q\n", "    ((or (Quad alpha-field beta-field gamma-field delta-field)\n", "         (Quad delta-field gamma-field beta-field alpha-field))\n", "     :when (> (+ alpha-field beta-field gamma-field delta-field) 10)\n", "     (+ alpha-field beta-field gamma-field delta-field))\n", "    (_ 0)))\n\n", ";; C-C4 & C-C5: Top-level init lambda uses [] and escaping closure captures by value [=].\n", "(defvar top-val (let ((a 20)) (+ a 22)))\n", "(def make-adder ((k i64)) -> (fn (i64) i64)\n", "  (lambda ((x i64)) -> i64 (+ x k)))\n", "(def use-future ((k i64)) (force (future (+ k 5))))\n", "(+ 1 2)\n\n", ";; C-H1 & C-H2 + MEDIUM-3: 64-bit literals, floored div/mod, 61-bit fixnum wrap, masked shifts.\n", "(def arith-check () -> i64\n", "  (let* ((big (+ 2000000000 2000000000))\n", "         (sh (fxshl 1 40))\n", "         (d1 (/ -7 2))\n", "         (m1 (mod -7 2))\n", "         (d2 (/ 7 -2))\n", "         (m2 (mod 7 -2))\n", "         (ms1 (fxshl 1 65))\n", "         (ms2 (fxshr -16 66))\n", "         (ms3 (fxshl 1 62))\n", "         (ms4 (fxshl 1 -1))\n", "         (ms5 (fxshl 1 60))\n", "         (ms6 (fxshr -16 -62))\n", "         (wrap-add (fx+ 1152921504606846975 1))\n", "         (wrap-neg (fx- -1152921504606846976))\n", "         (wrap-div (fx/ -1152921504606846976 -1))\n", "         (plain-neg (- -1152921504606846976)))\n", "    (if (and (= big 4000000000) (= sh 1099511627776)\n", "             (= d1 -4) (= m1 1) (= d2 -4) (= m2 -1)\n", "             (= ms1 2) (= ms2 -4) (= ms3 0) (= ms4 0)\n", "             (= ms5 -1152921504606846976) (= ms6 -4)\n", "             (= wrap-add -1152921504606846976)\n", "             (= wrap-neg -1152921504606846976)\n", "             (= wrap-div -1152921504606846976)\n", "             (= plain-neg 1152921504606846976))\n", "      1 0)))\n\n", ";; C-H3: Integer switch on static i64 and dynamic AlVal (non-int must NOT hit case 0).\n", "(def case-i64 ((k i64)) -> i64\n", "  (case k (0 100) (2 200) (else 300)))\n", "(def case-dyn (k) -> i64\n", "  (case k (0 100) (2 200) (else 300)))\n\n", ";; C-H4: Empty string and empty map are truthy; only nil/false are falsy.\n", "(def truthy-check () -> i64\n", "  (if (and (not (null \"\")) (not (null (map))) (not (null 0))\n", "           (null nil) (= (if \"\" 1 0) 1) (= (if (map) 1 0) 1))\n", "    1 0))\n\n", ";; C-H5: Recursive struct (AlBox + ->), recursive ADT, and forward sibling struct.\n", "(struct Chain (id i64) (next Chain))\n", "(data IList (INil) (ICons (hd i64) (tl IList)))\n", "(struct Outer (in Inner))\n", "(struct Inner (v i64))\n", "(def sum-ilist ((xs IList)) -> i64\n", "  (match xs (INil 0) ((ICons h tl) (+ h (sum-ilist tl)))))\n", "(def chain-second ((c Chain)) -> i64 (chain-id (chain-next c)))\n", "(def outer-val ((o Outer)) -> i64 (inner-v (outer-in o)))\n\n", ";; C-H7: Keyword symbols in expressions and match arms.\n", "(def kw-check ((k sym)) -> i64\n", "  (match k (:code 10) (:ok 20) (_ 0)))\n", "(def kw-val () -> sym :code)\n\n", ";; C-H8: Slash defs, C macros, qualified preds, shadowed top-level dedup.\n", "(module submod\n", "  (data Leaf (MkLeaf (x i64)))\n", "  (def val () -> i64 5))\n", "(def |submod/extra| () -> i64 9)\n", "(def macro-names ((errno i64) (NULL i64) (EOF i64) (stdin i64) (SIZE_MAX i64)) -> i64\n", "  (+ errno NULL EOF stdin SIZE_MAX))\n", "(def check-sub-pred (x) -> bool (submod/mkleaf-p x))\n", "(def dup-fn () -> i64 1)\n", "(def dup-fn () -> i64 2)\n\n", ";; C-H9 & C-M1..C-M4: Empty data, 1-var bind, mutable nil/bind/match, (or) bool, al_eq match, NUL/??/bidi, single-eval cmp.\n", "(data Empty)\n", "(def nil-ens () -> (? i64) (ensures (null result)) nil)\n", "(def noreturn-check ((b bool)) -> i64 !io\n", "  (if b (return-val 1) (if nil (error \"boom\") 42)))\n", "(def mut-checks () -> i64\n", "  (let ((x nil) (calls 0))\n", "    (setq x 7)\n", "    (bind (b1) 35\n", "      (setq b1 (+ b1 1))\n", "      (let* ((mres (let ((orig 10))\n", "                     (match orig (v (setq orig 99) (setq v (+ v 1)) v))))\n", "             (or-res (if (or) 1 2))\n", "             (eq-res (match \"hi\" (0 1) (\"hi\" 2) (_ 3)))\n", "             (cmp-ok (< 0 (progn (setq calls (+ calls 1)) 5) 10))\n", "             (nul-s \"", nulStr, "\")\n", "             (tri-s \"??=??/\")\n", "             (bidi-s \"x", bidiRlo, "y\"))\n", "        (if (and (= x 7) (= b1 36) (= mres 11) (= or-res 2) (= eq-res 2)\n", "                 cmp-ok (= calls 1) (= (len nul-s) 3) (= (byte nul-s 2) 98)\n", "                 (= (len tri-s) 6) (> (len bidi-s) 2))\n", "          1 0)))))\n\n", ";; Opus audit HIGH-1..2 & MEDIUM-1..4 regressions.\n", ";; HIGH-1: equal/eq with nil and strings must not trigger -Wnonnull or SEGV in string_view(nullptr).\n", "(def nil-eq-check ((s str)) -> i64\n", "  (if (and (equal nil nil) (not (equal s nil)) (not (equal nil s))\n", "           (eq nil nil) (not (eq s nil)) (not (eq nil s)))\n", "    1 0))\n", ";; HIGH-2: ternary with dynamic AlVal vs int64_t must not be ambiguous.\n", "(def dyn-id (x) x)\n", "(def tern-alval ((n i64)) -> i64\n", "  (let* ((y (dyn-id n))\n", "         (z (if (= y 0) 7 y)))\n", "    z))\n", ";; MEDIUM-1: module calling later top-level helper + top-level struct referencing later module type.\n", "(module mod-top-fwd\n", "  (def call-late ((x i64)) -> i64 (late-top-helper x)))\n", "(def pre-mod-fn ((x i64)) -> i64 (+ x 1))\n", "(module mod-mid-ty\n", "  (struct MidInner (v i64))\n", "  (def mk-mid ((x i64)) -> MidInner (make-midinner x)))\n", "(struct UsesMid (in mod-mid-ty/MidInner))\n", "(def late-top-helper ((x i64)) -> i64 (+ x 100))\n", "(def read-uses-mid ((u UsesMid)) -> i64 (mod-mid-ty/midinner-v (usesmid-in u)))\n", ";; MEDIUM-2: 1-var bind from tuple/multi-value extracts std::get<0>.\n", "(def two-vals () (values 1 2))\n", "(def bind-one-mv () -> i64\n", "  (bind (a) (two-vals)\n", "    (bind (b) (values 10 20)\n", "      (+ a b))))\n", ";; MEDIUM-4: concrete & generic recursive binary trees with recursive first field + 1-field nested variant.\n", "(data T2 (L2) (N2 (l T2) (v i64) (r T2)))\n", "(def build2 ((n i64)) -> T2\n", "  (if (<= n 0) (L2) (N2 (build2 (- n 1)) n (L2))))\n", "(def sum2 ((t T2)) -> i64\n", "  (match t ((L2) 0) ((N2 l v r) (+ (sum2 l) v (sum2 r)))))\n", "(data (Tree a) (TLeaf) (TBranch (l (Tree a)) (v a) (r (Tree a))))\n", "(def build-tree ((n i64)) -> (Tree i64)\n", "  (if (<= n 0) (TLeaf) (TBranch (build-tree (- n 1)) n (TLeaf))))\n", "(def (sum-tree a) ((t (Tree a))) -> i64\n", "  (match t ((TLeaf) 0) ((TBranch l v r) (+ (sum-tree l) (int v) (sum-tree r)))))\n", "(data Expr (Lit (n i64)) (Neg (inner Expr)))\n", "(def eval-expr ((e Expr)) -> i64\n", "  (match e ((Lit n) n) ((Neg inner) (- (eval-expr inner)))))\n", "(def double-neg () -> i64 (eval-expr (Neg (Neg (Lit 42)))))\n", ";; R12 AlVal multi-value mixed if + len on AlVal holding std::string.\n", "(def mv-mixed-if ((c bool)) -> i64\n", "  (bind (a) (if c (values 10 20) 30) a))\n", "(def mv-mixed-if-str ((c bool)) -> i64\n", "  (bind (a) (if c (values \"hello\" 20) \"yo\") (len a)))\n", "(def mv-mixed-if-het ((c bool)) -> i64\n", "  (bind (a) (if c (values (dyn-id \"hello\") 20) \"yo\") (len a)))\n", "(def len-alval-str ((s str)) -> i64\n", "  (let ((z (dyn-id s))) (len z)))\n", "(def ret-mv-single () -> i64 (values 77 88))\n", "(def packed-tup () -> (tuple i64 i64) (vec 7 8))\n", "(def hide-val (x) x)\n", "(def check-tup-not-int () -> bool (eq (hide-val (packed-tup)) 7))\n")
	driverCpp := alCat("\n#include <cstdio>\n", "int main() {\n", "  int ok = 1;\n", "  ok &= (after_bs_doc(41) == 42);\n", "  ok &= (call_fwd(make_latepair(5, 0)) == 24);\n", "  ok &= (result_unwrap_or(Result<int64_t, std::string>(Ok<int64_t, std::string>{42}), int64_t{0}) == 42);\n", "  ok &= (nested_gen_match(Option<Result<int64_t, std::string>>(Some<Result<int64_t, std::string>>{Ok<int64_t, std::string>{77}})) == 77);\n", "  ok &= (guarded_or_long(make_quad(1, 2, 3, 5)) == 11);\n", "  ok &= (guarded_or_long(make_quad(1, 1, 1, 1)) == 0);\n", "  ok &= (al_int(top_val) == 42);\n", "  auto add30 = make_adder(30);\n", "  ok &= (add30(12) == 42);\n", "  ok &= (al_int(use_future(37)) == 42);\n", "  ok &= (arith_check() == 1);\n", "  ok &= (case_i64(0) == 100 && case_i64(2) == 200 && case_i64(9) == 300);\n", "  ok &= (case_dyn(int64_t{2}) == 200 && case_dyn(AlVal(int64_t{2})) == 200 && case_dyn(AlVal(\"hi\")) == 300 && case_dyn(AlVal(nullptr)) == 300);\n", "  ok &= (truthy_check() == 1);\n", "  ok &= (chain_second(make_chain(10, make_chain(20, nullptr))) == 20);\n", "  ok &= (sum_ilist(ICons{10, ICons{32, INil{}}}) == 42);\n", "  ok &= (outer_val(make_outer(make_inner(88))) == 88);\n", "  ok &= (kw_check(kw_val()) == 10 && kw_check(al_sym(\":ok\")) == 20);\n", "  ok &= (submod_div_extra() == 9 && submod::val() == 5);\n", "  ok &= (macro_names(1, 2, 3, 4, 5) == 15);\n", "  ok &= (check_sub_pred(submod::MkLeaf{3}) && !check_sub_pred(int64_t{3}));\n", "  ok &= (dup_fn() == 2);\n", "  Empty e_val{}; (void)e_val;\n", "  ok &= (!nil_ens().has_value());\n", "  ok &= (mut_checks() == 1);\n", "  ok &= (nil_eq_check(\"hi\") == 1);\n", "  ok &= (tern_alval(0) == 7 && tern_alval(5) == 5);\n", "  ok &= (mod_top_fwd::call_late(5) == 105 && pre_mod_fn(41) == 42 && read_uses_mid(make_usesmid(mod_mid_ty::mk_mid(33))) == 33);\n", "  ok &= (bind_one_mv() == 11);\n", "  ok &= (sum2(build2(4)) == 10 && sum_tree(build_tree(4)) == 10 && double_neg() == 42);\n", "  ok &= (mv_mixed_if(true) == 10 && mv_mixed_if(false) == 30);\n", "  ok &= (mv_mixed_if_str(true) == 5 && mv_mixed_if_str(false) == 2);\n", "  ok &= (mv_mixed_if_het(true) == 5 && mv_mixed_if_het(false) == 2);\n", "  ok &= (len_alval_str(\"hello!\") == 6 && len_alval_str(std::string(\"a\\0b\", 3)) == 3 && len_alval_str(\"\") == 0);\n", "  ok &= (ret_mv_single() == 77);\n", "  ok &= (!check_tup_not_int());\n", "  std::printf(ok ? \"CPP20_REGRESS_OK\\n\" : \"CPP20_REGRESS_FAIL\\n\");\n", "  return ok ? 0 : 1;\n", "}\n")
	dosSrc := alCat("(struct Pt (x Pt))\n(def deep ((p Pt)) ", xarStCppNestAcc(24, "p"), ")\n")
	presReg := xarParseLisp(regSrc)
	presDos := xarParseLisp(dosSrc)
	if ((alHead(presReg) == nil) || (alHead(presDos) == nil)) {
		return xarStReport("cpp-regress", nil, "failed to parse cpp-regress sources")
	} else {
		t0 := sysTimeNs()
		dosOk := func() any {
			dosCpp := xarStMR(alTail(presDos), "cpp", nil)
			ms := xarMsSince(t0)
			return alAnd((ms < 250), func() any { return xarStrContainsP(dosCpp, "p.x->x->x") })
		}()
		regRes := func() any {
			cppCode := xarStMRs(regSrc, alTail(presReg), "cpp", true)
			return cppCode
		}()
		txtOk := xarStMChk(
			regRes,
			_has(
				"OkT",
				"ErrT",
				"AlBox<Chain>",
				"AlBox<IList>",
				"std::monostate",
				"[[noreturn]]",
				"std::string(\"a\\000b\", 3)",
				"?\\?=",
				"\\342\\200\\256",
				"xar_init_",
				"[]() -> int",
				"// effects: !io",
			),
			_no("... return", "__xar_", "__v"),
		)
		cp := xarPathJoin(td, "cpp_regress.cpp")
		writeFile(cp, alCat(regRes, driverCpp))
		gOk, gErr := xarCompileRunCpp("g++", cp, td, "CPP20_REGRESS_OK\n")
		cOk, cErr := xarCompileRunCpp("clang++", cp, td, "CPP20_REGRESS_OK\n")
		xarSafeUnlink(cp)
		allOk := alAnd(
			dosOk,
			func() any {
				return alAnd(txtOk, func() any { return alAnd(gOk, func() any { return cOk }) })
			},
		)
		return xarStReport(
			"cpp-regress",
			allOk,
			func() any { if alTruthy(allOk) { return alCat("g++(-Werror)=", xarOkstr(gOk, gErr), " clang++(-Werror)=", xarOkstr(cOk, cErr), ", C-C1..C-C7/C-H1..C-H9/C-M1..C-M4 exec & depth-24 O(N) ok") }; return alCat("dos=", xarStMTf(dosOk), " txt=", xarStMTf(txtOk), " g++=", xarOkstr(gOk, gErr), " clang++=", xarOkstr(cOk, cErr), " ge=", gErr, " ce=", cErr) }(),
		)
	}
}

// Alien source exercising every Wave-T9B typing form: effect-parameterized `struct`/`data`/`type`
// declarations and their `!io` applications, plus all six length-indexed vector annotations.
func xarStT9bSrc() any {
	return alCat("(struct (Router !e) (id i64))\n", "(struct (Route v w !e) (k v) (val w))\n", "(data (Res a !e) (Ok (v a)) (Err (m str)))\n", "(type RouterIo (Router !io))\n", "(type RouterPure (Router ()))\n", "(type RouteIo (Route str i64 !io))\n", "(type RouteFs (Route str i64 (!io !fs)))\n", "(type ResIo (Res i64 !io))\n", "(type Cells (f64-vec 4))\n", "(type Tags (vec str 3))\n", "(type Mask (u8-vec 8))\n", "(type Counts (i64-vec 5))\n", "(type Mixf (f32-vec 6))\n", "(type Idx (i32-vec 7))\n", "(type Grid (vec (vec i64 2) 3))\n", "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n", "(def t9b-router-id ((r (Router !io))) -> i64 (Router-id r))\n", "(def t9b-route-key ((r (Route str i64 !io))) -> str (Route-k r))\n", "(def t9b-board-cells ((b Board)) -> (f64-vec 4) (Board-cells b))\n", "(def t9b-tag-count ((ts (vec str 3))) -> i64 (len ts))\n", "(def t9b-cells-len ((cs (f64-vec 4))) -> i64 (len cs))\n", "(def t9b-mask-len ((m (u8-vec 8))) -> i64 (len m))\n", "(def t9b-grid-rows ((g (vec (vec i64 2) 3))) -> i64 (len g))\n", "(def t9b-demo () -> i64\n", "  (+ (+ (t9b-tag-count (vec \"a\" \"b\" \"c\")) (t9b-cells-len (vec 1.0 2.0 3.0 4.0)))\n", "     (t9b-mask-len (vec 1 2 3 4 5 6 7 8))))\n")
}

// Type-only Wave-T9B source whose Rust view is self-contained, so `rustc` type-checks the erased
// effect parameters and the `[T; N]` length-indexed arrays for real.
func xarStT9bRsSrc() any {
	return alCat("(struct (Router !e) (id i64))\n", "(struct (Route v w !e) (k v) (val w))\n", "(data (Res a !e) (Ok (v a)) (Err (m str)))\n", "(type RouterIo (Router !io))\n", "(type RouterPure (Router ()))\n", "(type RouteIo (Route str i64 !io))\n", "(type RouteFs (Route str i64 (!io !fs)))\n", "(type ResIo (Res i64 !io))\n", "(type Cells (f64-vec 4))\n", "(type Mask (u8-vec 8))\n", "(type Counts (i64-vec 5))\n", "(type Mixf (f32-vec 6))\n", "(type Idx (i32-vec 7))\n", "(type Tags (vec str 3))\n", "(type Grid (vec (vec i64 2) 3))\n", "(def t9b-rs-cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n", "(def t9b-rs-mask ((m (u8-vec 8))) -> (u8-vec 8) m)\n", "(def t9b-rs-counts ((c (i64-vec 5))) -> (i64-vec 5) c)\n", "(def t9b-rs-mix ((m (f32-vec 6))) -> (f32-vec 6) m)\n", "(def t9b-rs-idx ((i (i32-vec 7))) -> (i32-vec 7) i)\n", "(def t9b-rs-tags ((ts (vec str 3))) -> (vec str 3) ts)\n", "(def t9b-rs-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3) g)\n", "(def t9b-rs-router ((r (Router !io))) -> (Router !io) r)\n", "(def t9b-rs-route ((r (Route str i64 !io))) -> (Route str i64 !io) r)\n", "(def t9b-rs-res ((r (Res i64 !io))) -> (Res i64 !io) r)\n")
}

// Python tail invoking the rendered demo so the length-indexed view runs end to end under python3.
func xarStT9bPyTail() any {
	return "print(t9b_demo())\n"
}

// Node tail invoking the rendered demo so the JSDoc view runs end to end under node.
func xarStT9bJsTail() any {
	return "console.log(String(t9bDemo()));\n"
}

// Assert the Python view erases `!e`/`!io` from class and alias type parameters and spells every
// length-indexed vector as an imported `Annotated[list[T], N]`.
func xarStT9bPyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"from typing import Annotated",
			"class Route(Generic[V, W]):",
			"type RouterIo = Router",
			"type RouterPure = Router",
			"type RouteIo = Route[str, int]",
			"type RouteFs = Route[str, int]",
			"type ResIo = Res[int]",
			"type Cells = Annotated[list[float], 4]",
			"type Tags = Annotated[list[str], 3]",
			"type Mask = Annotated[list[int], 8]",
			"type Counts = Annotated[list[int], 5]",
			"type Mixf = Annotated[list[float], 6]",
			"type Idx = Annotated[list[int], 7]",
			"type Grid = Annotated[list[Annotated[list[int], 2]], 3]",
			"    cells: Annotated[list[float], 4]",
			"    tags: Annotated[list[str], 3]",
			"def t9b_router_id(r: Router) -> int:",
			"def t9b_route_key(r: Route[str, int]) -> str:",
			"def t9b_board_cells(b: Board) -> Annotated[list[float], 4]:",
			"def t9b_grid_rows(g: Annotated[list[Annotated[list[int], 2]], 3]) -> int:",
		),
		_no("Io]", "class Router(Generic"),
	)
}

// Assert the JSDoc view drops effect arguments from `@typedef` applications and spells a
// length-indexed `(vec T N)` as `Array<T>` (JSDoc types carry no comments) with typed arrays intact.
func xarStT9bJsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			"/** @typedef {Router} RouterIo */",
			"/** @typedef {Route<string, bigint>} RouteIo */",
			"/** @typedef {Res<bigint>} ResIo */",
			"/** @typedef {Float64Array} Cells */",
			"/** @typedef {Array<string>} Tags */",
			"/** @typedef {Uint8Array} Mask */",
			"/** @typedef {bigint[]} Counts */",
			"/** @typedef {Float32Array} Mixf */",
			"/** @typedef {Int32Array} Idx */",
			"/** @typedef {Array<Array<bigint>>} Grid */",
			"@param {Router} r",
			"@param {Route<string, bigint>} r",
		),
		_no("<Io>", "Io>"),
	)
}

// Assert the TypeScript view erases effect arguments and carries every vector length in a
// `/* len=N */` comment, parenthesizing a commented element before the array suffix.
func xarStT9bTsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export interface Route<V, W> {",
			"export type RouterIo = Router;",
			"export type RouterPure = Router;",
			"export type RouteIo = Route<string, bigint>;",
			"export type RouteFs = Route<string, bigint>;",
			"export type ResIo = Res<bigint>;",
			"export type Cells = Float64Array /* len=4 */;",
			"export type Tags = readonly string[] /* len=3 */;",
			"export type Mask = Uint8Array /* len=8 */;",
			"export type Counts = bigint[] /* len=5 */;",
			"export type Mixf = Float32Array /* len=6 */;",
			"export type Idx = Int32Array /* len=7 */;",
			"export type Grid = readonly (readonly bigint[] /* len=2 */)[] /* len=3 */;",
			"  readonly cells: Float64Array /* len=4 */;",
			"  readonly tags: readonly string[] /* len=3 */;",
			"export function t9bRouterId(r: Router): bigint {",
			"export function t9bTagCount(ts: readonly string[] /* len=3 */): bigint {",
		),
		_no("<Io>"),
	)
}

// Assert the Rust view erases effect parameters from struct and alias generics and lowers every
// length-indexed vector to a native fixed-size array `[T; N]`.
func xarStT9bRsOk(rs any, rsLive any) any {
	return alAnd(
		xarStMChk(
			rs,
			_has(
				"pub struct Route<V, W> {",
				"pub type RouterIo = Router;",
				"pub type RouteIo = Route<String, i64>;",
				"pub type ResIo = Res<i64>;",
				"pub type Cells = [f64; 4];",
				"pub type Tags = [String; 3];",
				"pub type Grid = [[i64; 2]; 3];",
				"    pub cells: [f64; 4],",
			),
			_no("<Io>"),
		),
		func() any {
			return xarHasAll(
				rsLive,
				"pub type RouterPure = Router;",
				"pub type RouteFs = Route<String, i64>;",
				"pub type Mask = [u8; 8];",
				"pub type Counts = [i64; 5];",
				"pub type Mixf = [f32; 6];",
				"pub type Idx = [i32; 7];",
				"pub fn t9b_rs_cells(c: [f64; 4]) -> [f64; 4] {",
				"pub fn t9b_rs_mask(m: [u8; 8]) -> [u8; 8] {",
				"pub fn t9b_rs_grid(g: [[i64; 2]; 3]) -> [[i64; 2]; 3] {",
				"pub fn t9b_rs_router(r: Router) -> Router {",
				"pub fn t9b_rs_route(r: Route<String, i64>) -> Route<String, i64> {",
				"pub fn t9b_rs_res(r: Res<i64>) -> Res<i64> {",
			)
		},
	)
}

// Assert the Go view erases effect arguments from instantiations and documents each slice length in
// a `/* len=N */` comment, keeping a nested length with its own `[]`.
func xarStT9bGoOk(goOut any) any {
	return xarStMChk(
		goOut,
		_has(
			"type Route[V any, W any] struct {",
			"type RouterIo = Router",
			"type RouterPure = Router",
			"type RouteIo = Route[string, int64]",
			"type RouteFs = Route[string, int64]",
			"type ResIo = Res[int64]",
			"type Cells = []float64 /* len=4 */",
			"type Tags = []string /* len=3 */",
			"type Mask = []uint8 /* len=8 */",
			"type Counts = []int64 /* len=5 */",
			"type Mixf = []float32 /* len=6 */",
			"type Idx = []int32 /* len=7 */",
			"type Grid = [] /* len=3 */ []int64 /* len=2 */",
			"\tCells []float64 /* len=4 */",
			"func t9bRouterId(r Router) int64 {",
			"func t9bCellsLen(cs []float64 /* len=4 */) int64 {",
		),
		_no("[Io]"),
	)
}

// Assert the Erlang view erases the effect argument of a record-backed type and emits real `-type`
// attributes for the length-indexed vectors, whose lists carry no length.
func xarStT9bErlOk(erlOut any) any {
	return xarStMChk(
		erlOut,
		_has(
			"-export_type([cells/0, tags/0, mask/0, counts/0, mixf/0, idx/0, grid/0]).",
			"-type cells() :: list(float()).",
			"-type tags() :: list(string()).",
			"-type mask() :: list(integer()).",
			"-type counts() :: list(integer()).",
			"-type mixf() :: list(float()).",
			"-type idx() :: list(integer()).",
			"-type grid() :: list(list(integer())).",
			"%% -type routerio() :: router().",
			"%% -type routerpure() :: router().",
			"%% -type routeio() :: route(string(), integer()).",
			"%% -type routefs() :: route(string(), integer()).",
			"%% -type resio() :: res(integer()).",
			"% -spec t9b_router_id(router()) -> integer().",
			"% -spec t9b_cells_len(list(float())) -> integer().",
		),
		_no("router(io())", "f64_vec(", "%% -type cells"),
	)
}

// Assert the C++20 view erases effect arguments from alias templates and documents each
// `std::vector` length in a non-nesting `/* len=N */` comment.
func xarStT9bCppOk(cppOut any) any {
	return xarStMChk(
		cppOut,
		_has(
			"using RouterIo = Router;",
			"using RouterPure = Router;",
			"using RouteIo = Route<std::string, int64_t>;",
			"using RouteFs = Route<std::string, int64_t>;",
			"using ResIo = Res<int64_t>;",
			"using Cells = std::vector<double> /* len=4 */;",
			"using Tags = std::vector<std::string> /* len=3 */;",
			"using Mask = std::vector<uint8_t> /* len=8 */;",
			"using Counts = std::vector<int64_t> /* len=5 */;",
			"using Mixf = std::vector<float> /* len=6 */;",
			"using Idx = std::vector<int32_t> /* len=7 */;",
			"using Grid = std::vector<std::vector<int64_t> /* len=2 */> /* len=3 */;",
			"  std::vector<double> /* len=4 */ cells;",
			"[[nodiscard]] int64_t t9b_router_id(Router r) {",
		),
		_no("Router<"),
	)
}

// Assert both compact rewriters round-trip every Wave-T9B form verbatim (effect parameters and
// vector lengths preserved) and still re-read as Alien.
func xarStT9bCmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		(!(alHead(xarParseLisp(cmpSrc)) == nil)),
		func() any {
			return alAnd(
				(!(alHead(xarParseLisp(cmpAst)) == nil)),
				func() any {
					return alAnd(
						xarHasAll(
							cmpSrc,
							"(struct (Router !e) (id i64))",
							"(struct (Route v w !e) (k v) (val w))",
							"(data (Res a !e) (Ok (v a)) (Err (m str)))",
							"(type RouterIo (Router !io))",
							"(type RouterPure (Router ()))",
							"(type RouteIo (Route str i64 !io))",
							"(type RouteFs (Route str i64 (!io !fs)))",
							"(type Cells (f64-vec 4))",
							"(type Grid (vec (vec i64 2) 3))",
							"(struct Board (cells (f64-vec 4)) (tags (vec str 3)))",
							"(def t9b-tag-count ((ts (vec str 3))) -> i64",
						),
						func() any {
							return xarHasAll(
								cmpAst,
								"(struct (router !e) (id i64))",
								"(struct (route v w !e) (k v) (val w))",
								"(type routerio (router !io))",
								"(type routerpure (router nil))",
								"(type routeio (route str i64 !io))",
								"(type routefs (route str i64 (!io !fs)))",
								"(type cells (f64-vec 4))",
								"(type grid (vec (vec i64 2) 3))",
								"(def t9b-tag-count ((ts (vec str 3))) -> i64",
							)
						},
					)
				},
			)
		},
	)
}

// Wave-T9B external-constructor fixture: `ExtRouter` and `ExtBox` are imported, so the renderer cannot resolve
// their headers and must still erase a declared `!e`, a concrete capability `!io`, `!pure`, and `()` across
// functions AND `struct`/`data`/`type` declarations (including single-field structs), while keeping `!Node`
// uniqueness arguments, real value type parameters, and Python's `Annotated` import for generic `(vec a 4)`.
func xarStT9bExtSrc() any {
	return alCat("(struct (ExtBox1 !e) (r (ExtRouter !e)))\n", "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))\n", "(type (ExtAlias !e) (ExtRouter !e))\n", "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))\n", "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))\n", "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))\n", "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))\n", "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)\n", "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)\n", "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)\n")
}

// Render the external-constructor fixture into one target view, so the erasure assertions cover all 8 targets
// with no external toolchain and therefore no optional-tool skips.
func xarStT9bExtView(src any, forms any, lang any) any {
	if alEqual(lang, "go") {
		o := xarStMRgo(src, forms, nil)
		return o
	} else if alEqual(lang, "compact") {
		o := xarStMRcmpSrc(src, forms, map[any]any{})
		return o
	} else {
		o := xarStMRs(src, forms, lang, nil)
		return o
	}
}

// Assert that an imported or external type constructor erases its effect argument on every target (across functions,
// single-field structs, data variants, and type aliases), and that generic `(vec a 4)` imports `Annotated` in Python.
func xarStT9bExtOk() any {
	src := xarStT9bExtSrc()
	pres := xarParseLisp(src)
	polySrc := "(def (t9b-poly-vec a) ((v (vec a 4))) -> i64 (len v))\n"
	polyPres := xarParseLisp(polySrc)
	if ((alHead(pres) == nil) || (alHead(polyPres) == nil)) {
		return nil
	} else {
		forms := alTail(pres)
		py := xarStT9bExtView(src, forms, "py")
		pyPoly := xarStT9bExtView(polySrc, alTail(polyPres), "py")
		js := xarStT9bExtView(src, forms, "js")
		ts := xarStT9bExtView(src, forms, "ts")
		rs := xarStT9bExtView(src, forms, "rust")
		goOut := xarStT9bExtView(src, forms, "go")
		erlOut := xarStT9bExtView(src, forms, "erl")
		cppOut := xarStT9bExtView(src, forms, "cpp")
		cmp := xarStT9bExtView(src, forms, "compact")
		return alAnd(
			xarStMHasNone(py, "Extrouter[E]", "Extrouter[Any]", "Extbox[A, E]"),
			func() any {
				return alAnd(
					xarStMHasNone(js, "Extrouter<E>", "Extrouter<unknown>", "Extbox<A, E>"),
					func() any {
						return alAnd(
							xarStMHasNone(ts, "Extrouter<E>", "Extrouter<unknown>", "<A, E>"),
							func() any {
								return alAnd(
									xarStMHasNone(rs, "Extrouter<E>", "Extrouter<Val>", "<A, E>"),
									func() any {
										return alAnd(
											xarStMHasNone(goOut, "Extrouter[E]", "Extrouter[any]", "[A any, E any]"),
											func() any {
												return alAnd(
													xarStMHasNone(erlOut, "extrouter(e())", "extrouter(any())"),
													func() any {
														return alAnd(
															xarStMHasNone(cppOut, "Extrouter<E>", "Extrouter<AlVal>", "typename A, typename E"),
															func() any {
																return alAnd(
																	xarHasAll(
																		pyPoly,
																		"from typing import Annotated",
																		"def t9b_poly_vec[A](v: Annotated[list[A], 4]) -> int:",
																	),
																	func() any {
																		return alAnd(
																			xarHasAll(
																				py,
																				"class ExtBox1:\n    r: Extrouter",
																				"type ExtAlias = Extrouter",
																				"def t9b_ext_var(r: Extrouter) -> int:",
																				"def t9b_ext_io(r: Extrouter) -> int:",
																				"def t9b_ext_pure(r: Extrouter) -> int:",
																				"def t9b_ext_empty(r: Extrouter) -> int:",
																				"def t9b_ext_ret(r: Extrouter) -> Extrouter:",
																				"def t9b_ext_val[A](r: Extbox[A]) -> Extbox[A]:",
																				"def t9b_ext_uniq(r: Extrouter[Node]) -> int:",
																			),
																			func() any {
																				return alAnd(
																					xarHasAll(
																						js,
																						"/** @typedef {{ tag: \"MkW\", r: Extrouter }} ExtWrap */",
																						"/** @typedef {Extrouter} ExtAlias */",
																						"/** @param {Extrouter} r @caps !e @returns {bigint} */",
																						"/** @param {Extrouter} r @caps !io @returns {bigint} */",
																						"/** @param {Extrouter} r @returns {bigint} */",
																						"/** @param {Extrouter} r @caps !e @returns {Extrouter} */",
																						"/** @template A @param {Extbox<A>} r @caps !e @returns {Extbox<A>} */",
																						"/** @param {Extrouter<Node>} r @caps !e @returns {bigint} */",
																					),
																					func() any {
																						return alAnd(
																							xarHasAll(
																								ts,
																								"export interface ExtBox1 {\n  readonly r: Extrouter;\n}",
																								"export type ExtWrap = { tag: \"MkW\"; r: Extrouter };",
																								"export type ExtAlias = Extrouter;",
																								"export function t9bExtVar(r: Extrouter): bigint {",
																								"export function t9bExtIo(r: Extrouter): bigint {",
																								"export function t9bExtPure(r: Extrouter): bigint {",
																								"export function t9bExtEmpty(r: Extrouter): bigint {",
																								"export function t9bExtRet(r: Extrouter): Extrouter {",
																								"export function t9bExtVal<A>(r: Extbox<A>): Extbox<A> {",
																								"export function t9bExtUniq(r: Extrouter<Node>): bigint {",
																							),
																							func() any {
																								return alAnd(
																									xarHasAll(
																										rs,
																										"pub struct ExtBox1 {\n    pub r: Extrouter,\n}",
																										"pub fn make_extbox1(r: Extrouter) -> ExtBox1 {",
																										"pub enum ExtWrap {\n    MkW(Extrouter),\n}",
																										"pub type ExtAlias = Extrouter;",
																										"pub fn t9b_ext_var(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_io(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_pure(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_empty(r: Extrouter) -> i64 {",
																										"pub fn t9b_ext_ret(r: Extrouter) -> Extrouter {",
																										"pub fn t9b_ext_val<A>(r: Extbox<A>) -> Extbox<A> {",
																										"pub fn t9b_ext_uniq(r: Extrouter<Node>) -> i64 {",
																									),
																									func() any {
																										return alAnd(
																											xarHasAll(
																												goOut,
																												"type ExtBox1 struct {\n\tR Extrouter\n}",
																												"func makeExtbox1(r Extrouter) ExtBox1 {",
																												"type ExtAlias = Extrouter",
																												"func t9bExtVar(r Extrouter) int64 {",
																												"func t9bExtIo(r Extrouter) int64 {",
																												"func t9bExtPure(r Extrouter) int64 {",
																												"func t9bExtEmpty(r Extrouter) int64 {",
																												"func t9bExtRet(r Extrouter) Extrouter {",
																												"func t9bExtVal[A any](r Extbox[A]) Extbox[A] {",
																												"func t9bExtUniq(r Extrouter[Node]) int64 {",
																											),
																											func() any {
																												return alAnd(
																													xarHasAll(
																														erlOut,
																														"make_extbox1(R) -> #extbox1{r = R}.",
																														"%% -type extwrap() :: {mkw, extrouter()}.",
																														"%% -type extalias() :: extrouter().",
																														"% -spec t9b_ext_var(extrouter()) -> integer().",
																														"% -spec t9b_ext_io(extrouter()) -> integer().",
																														"% -spec t9b_ext_pure(extrouter()) -> integer().",
																														"% -spec t9b_ext_empty(extrouter()) -> integer().",
																														"% -spec t9b_ext_ret(extrouter()) -> extrouter().",
																														"% -spec t9b_ext_val(extbox(A)) -> extbox(A).",
																														"% -spec t9b_ext_uniq(extrouter(node())) -> integer().",
																													),
																													func() any {
																														return alAnd(
																															xarHasAll(
																																cppOut,
																																"struct ExtBox1 {\n  Extrouter r;\n};",
																																"[[nodiscard]] inline ExtBox1 make_extbox1(Extrouter r) {",
																																"using ExtAlias = Extrouter;",
																																"[[nodiscard]] int64_t t9b_ext_var(Extrouter r) {",
																																"[[nodiscard]] int64_t t9b_ext_io(Extrouter r) {",
																																"[[nodiscard]] int64_t t9b_ext_pure(Extrouter r) {",
																																"[[nodiscard]] int64_t t9b_ext_empty(Extrouter r) {",
																																"[[nodiscard]] Extrouter t9b_ext_ret(Extrouter r) {",
																																"[[nodiscard]] Extbox<A> t9b_ext_val(Extbox<A> r) {",
																																"[[nodiscard]] int64_t t9b_ext_uniq([[maybe_unused]] Extrouter<Node> r) {",
																															),
																															func() any {
																																return xarHasAll(
																																	cmp,
																																	"(struct (ExtBox1 !e) (r (ExtRouter !e)))",
																																	"(data (ExtWrap !e) (MkW (r (ExtRouter !e))))",
																																	"(type (ExtAlias !e) (ExtRouter !e))",
																																	"(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))",
																																	"(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))",
																																	"(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))",
																																	"(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))",
																																	"(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)",
																																	"(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)",
																																	"(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)",
																																)
																															},
																														)
																													},
																												)
																											},
																										)
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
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

// Wave-T9B typing parity: effect-parameterized `struct`/`data`/`type` (`!e` erased in every target
// type parameter list, preserved in compact), imported or external constructors (`(ExtRouter !e)`),
// and length-indexed vectors `(vec T N)` / `(f64-vec N)` .. `(u8-vec N)` rendered idiomatically across
// all 8 targets, with live python3 and node runs (`15`), Node TS stripping, `rustc`, `gofmt`, `erlc`
// and `g++ -std=c++20` checks.
// !caps: (!io !fs !exec)
func xarStT9bTypesAllLangs(td any) any {
	src := xarStT9bSrc()
	rsSrc := xarStT9bRsSrc()
	pres := xarParseLisp(src)
	rsPres := xarParseLisp(rsSrc)
	if ((alHead(pres) == nil) || (alHead(rsPres) == nil)) {
		return xarStReport("t9b-types-all-langs", nil, "parse error in t9b-types-all-langs fixtures")
	} else {
		forms := alTail(pres)
		rsForms := alTail(rsPres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(
				js("js"),
				ts("ts"),
				rs("rust"),
				goOut(_go),
				erlOut("erl"),
				cmpSrc(_cmpSrc),
				cmpAst(_cmp),
			),
			func() any {
				rsLive := xarStMRs(rsSrc, rsForms, "rust", nil)
				cppOut := xarStMRs(src, forms, "cpp", nil)
				return xarWithPyJsCheck(
					td,
					"t9bty",
					py,
					js,
					pySynOk,
					pySynErr,
					jsSynOk,
					jsSynErr,
					xarStMWithVal(
						td,
						(tsOk(tsErr, "t9b_typing.ts", ts, "ts"))(
							goOk(goErr, "t9b_typing.go", goOut, "go"),
							rsOk(rsErr, "t9b_typing.rs", rsLive, "rust"),
							erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
							cppOk(cppErr, "t9b_cpp.cpp", cppOut, "cpp"),
						),
						func() any {
							nodeb := xarWhichCached("node", td)
							jr := func() any {
								if alEqual(nodeb, "") {
									xarSkip("node", "t9b-types node", alCat(td, "/x"))
									return []any{0, "15", ""}
								} else {
									return sysExec([]any{nodeb, "-"}, alCat(js, "\n", xarStT9bJsTail()))
								}
							}()
							pyRun := xarStRunPy(td, "t9b-types python", py, xarStT9bPyTail(), "15")
							jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), "15"))
							pyChk := xarStT9bPyOk(py)
							jsChk := xarStT9bJsOk(js)
							tsChk := xarStT9bTsOk(ts)
							rsChk := xarStT9bRsOk(rs, rsLive)
							goChk := xarStT9bGoOk(goOut)
							erlChk := xarStT9bErlOk(erlOut)
							cppChk := xarStT9bCppOk(cppOut)
							cmpOk := xarStT9bCmpOk(cmpSrc, cmpAst)
							extOk := xarStT9bExtOk()
							ok := alAnd(
								pySynOk,
								func() any {
									return alAnd(
										jsSynOk,
										func() any {
											return alAnd(
												tsOk,
												func() any {
													return alAnd(
														goOk,
														func() any {
															return alAnd(
																rsOk,
																func() any {
																	return alAnd(
																		erlOk,
																		func() any {
																			return alAnd(
																				cppOk,
																				func() any {
																					return alAnd(
																						pyRun,
																						func() any {
																							return alAnd(
																								jsRun,
																								func() any {
																									return alAnd(
																										pyChk,
																										func() any {
																											return alAnd(
																												jsChk,
																												func() any {
																													return alAnd(
																														tsChk,
																														func() any {
																															return alAnd(
																																rsChk,
																																func() any {
																																	return alAnd(
																																		goChk,
																																		func() any {
																																			return alAnd(
																																				erlChk,
																																				func() any {
																																					return alAnd(cppChk, func() any { return alAnd(cmpOk, func() any { return extOk }) })
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
							return xarStReport(
								"t9b-types-all-langs",
								ok,
								func() any {
									if alTruthy(ok) {
										return "effect-parameterized struct/data/type (declared and imported) and length-indexed vectors across all 8 targets + py/js run=15 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok"
									} else {
										return alCat(xarStMOkstrs(
											"py-syn"(pySynOk, pySynErr),
											"js-syn"(jsSynOk, jsSynErr),
											"ts"(tsOk, tsErr),
											"go"(goOk, goErr),
											"rs"(rsOk, rsErr),
											"erl"(erlOk, erlErr),
											"cpp"(cppOk, cppErr),
										), " py-run=", xarStMTf(pyRun), " js-run=", func() any { if alTruthy(jsRun) { return "t" }; return alCat("nil(", alHead(alTail(jr)), "|", nth(2, jr), ")") }(), xarStMFlags(
											"py"(pyChk),
											"js"(jsChk),
											"ts-c"(tsChk),
											"rs-c"(rsChk),
											"go-c"(goChk),
											"erl-c"(erlChk),
											"cpp-c"(cppChk),
											"ext"(extOk),
											"cmp"(cmpOk),
										))
									}
								}(),
							)
						}(),
					),
				)
			}(),
		)
	}
}

// Alien source exercising every Wave-T9C trait form: trait declarations with method headers, impls
// for several concrete types, and constrained generic headers (single, multiple and effect-variable).
func xarStT9cSrc() any {
	return alCat("(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (eqv ((x a) (y a)) -> bool))\n", "\n", "(trait (Eq a)\n", "  (same ((x a) (y a)) -> bool))\n", "\n", "(trait (Show a)\n", "  (show ((x a)) -> str))\n", "\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n", "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", "(impl (Ord str)\n", "  (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1))\n", "  (def eqv ((x str) (y str)) -> bool (equal x y)))\n", "\n", "(impl (Eq i64)\n", "  (def same ((x i64) (y i64)) -> bool (fx= x y)))\n", "\n", "(impl (Show i64)\n", "  (def show ((x i64)) -> str (str x)))\n", "\n", "(def (max-of (a Ord)) ((x a) (y a)) -> a\n", "  (if (fx> (cmp x y) 0) x y))\n", "\n", "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64\n", "  (cmp x y))\n", "\n", "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e\n", "  (cmp x y))\n", "\n", "(def main () -> i64 (fx+ (max-of 3 9) (rank 1 2)))\n")
}

// Python tail running the monomorphic forwarders of both `Ord` impls end to end.
func xarStT9cPyTail() any {
	return "print(str(main()) + \":\" + str(cmp(\"a\", \"b\")))\n"
}

// Node tail running the monomorphic forwarders of both `Ord` impls end to end.
func xarStT9cJsTail() any {
	return "console.log(String(main()) + \":\" + String(cmp(\"a\", \"b\")));\n"
}

// Assert the Python view renders traits as `Protocol` classes, impls as static-method bundles and a
// constrained header as a PEP 695 bound, with a type dispatch across the two `Ord` impls.
func xarStT9cPyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"from typing import Protocol",
			"class Ord[A](Protocol):",
			"    def cmp(self, x: A, y: A) -> int: ...",
			"    def eqv(self, x: A, y: A) -> bool: ...",
			"class Show[A](Protocol):",
			"def ord_i64_cmp(x: int, y: int) -> int:",
			"class Ord_i64:",
			"    cmp = staticmethod(ord_i64_cmp)",
			"class Ord_str:",
			"    cmp = staticmethod(ord_str_cmp)",
			"def cmp(x, y):",
			"    if isinstance(x, int) and not isinstance(x, bool):",
			"        return ord_i64_cmp(x, y)",
			"    return ord_str_cmp(x, y)",
			"def max_of[A: Ord](x: A, y: A) -> A:",
			"# requires: A: Eq + Ord",
			"def rank[A](x: A, y: A) -> int:",
			"def tagged[A: Ord, B: Show](x: A, y: A, tag: B) -> int:",
		),
		_no("trait(", "impl("),
	)
}

// Assert the JavaScript view renders a trait as a JSDoc typedef, an impl as a frozen dictionary and
// a bare trait-method call as a `typeof` dispatch.
func xarStT9cJsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			" * @typedef {Object} Ord",
			" * @property {(x: A, y: A) => bigint} cmp",
			" * @property {(x: A) => string} show",
			"const Ord_i64 = Object.freeze({ cmp: ordI64Cmp, eqv: ordI64Eqv });",
			"const Ord_str = Object.freeze({ cmp: ordStrCmp, eqv: ordStrEqv });",
			"function cmp(x, y) {",
			"  if (typeof x === \"bigint\") {",
			"    return ordI64Cmp(x, y);",
			"@requires A: Ord",
			"const show = showI64Show;",
		),
		_no("trait("),
	)
}

// Assert the TypeScript view renders a trait as an exported interface, an impl as a typed dictionary
// and constrained headers as `extends` bounds (intersection for several constraints).
func xarStT9cTsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export interface Ord<A = unknown> {",
			"  cmp(x: A, y: A): bigint;",
			"  eqv(x: A, y: A): boolean;",
			"export interface Show<A = unknown> {",
			"  show(x: A): string;",
			"const Ord_i64: Ord<bigint> = { cmp: ordI64Cmp, eqv: ordI64Eqv };",
			"const Ord_str: Ord<string> = { cmp: ordStrCmp, eqv: ordStrEqv };",
			"export function maxOf<A extends Ord>(x: A, y: A): A {",
			"export function rank<A extends Eq & Ord>(x: A, y: A): bigint {",
			"export function tagged<A extends Ord, B extends Show>(x: A, y: A, tag: B): bigint {",
		),
		_no("impl("),
	)
}

// Assert the Rust view renders a real `trait`, real `impl` blocks and trait-bounded generics whose
// method calls resolve through the bound.
func xarStT9cRsOk(rs any) any {
	return xarStMChk(
		rs,
		_has(
			"pub trait Ord {",
			"    fn cmp(x: Self, y: Self) -> i64;",
			"    fn eqv(x: Self, y: Self) -> bool;",
			"pub trait Show {",
			"    fn show(x: Self) -> String;",
			"impl Ord for i64 {",
			"    fn cmp(x: i64, y: i64) -> i64 {",
			"impl Ord for String {",
			"impl Eq for i64 {",
			"pub fn max_of<A: Ord + Clone>(x: A, y: A) -> A {",
			"    if (A::cmp(x.clone(), y.clone()) > 0) {",
			"pub fn rank<A: Eq + Ord + Clone>(x: A, y: A) -> i64 {",
			"pub fn tagged<A: Ord + Clone, B: Show + Clone>(x: A, y: A, tag: B) -> i64 {",
		),
		_no("pub fn al_toplevel", "pub fn cmp(x: i64"),
	)
}

// Assert the Go view renders a trait as a constraint interface, an impl as a dictionary type with a
// conformance check, and constrained generics as bounded type parameters.
func xarStT9cGoOk(go_ any) any {
	return xarStMChk(
		go_,
		_has(
			"type Ord[A any] interface {",
			"\tcmp(x A, y A) int64",
			"\teqv(x A, y A) bool",
			"type Show[A any] interface {",
			"type OrdI64 struct{}",
			"func (OrdI64) cmp(x int64, y int64) int64 {",
			"\treturn ordI64Cmp(x, y)",
			"var _ Ord[int64] = OrdI64{}",
			"var _ Ord[string] = OrdStr{}",
			"// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)\nfunc maxOf[A any](x A, y A) A {",
			"func rank[A any](x A, y A) int64 {",
			"func tagged[A any, B any](x A, y A, tag B) int64 {",
			"func show(x any) string {",
		),
		_no("func init() {\n\ttrait"),
	)
}

// Assert the Erlang view documents the trait as callbacks, emits per-impl functions, dispatches a
// multi-impl method with guards and forwards a single-impl one directly.
func xarStT9cErlOk(erl any) any {
	return xarStMChk(
		erl,
		_has(
			"% -callback cmp(A, A) -> integer().",
			"% -callback show(A) -> string().",
			"ord_i64_cmp(X, Y) ->",
			"ord_str_cmp(X, Y) ->",
			"cmp(X, Y) when is_integer(X) ->",
			"    ord_i64_cmp(X, Y);",
			"    ord_str_cmp(X, Y).",
			"show(X) ->",
			"% requires: A: Ord",
			"% requires: A: Eq + Ord",
		),
		_no("al_toplevel"),
	)
}

// Assert the C++20 view renders a trait as a concept over the impls' overload set, hoists the impl
// prototypes above it and spells constrained generics as terse or `requires` template headers.
func xarStT9cCppOk(cpp any) any {
	return xarStMChk(
		cpp,
		_has(
			"#include <concepts>",
			"concept Ord = requires(A cmp_x, A cmp_y, A eqv_x, A eqv_y) {",
			"  { cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
			"  { eqv(eqv_x, eqv_y) } -> std::convertible_to<bool>;",
			"concept Show = requires(A show_x) {",
			"[[nodiscard]] int64_t cmp(int64_t x, int64_t y);",
			"[[nodiscard]] int64_t cmp(int64_t x, int64_t y) {",
			"template <Ord A>",
			"requires (Eq<A> && Ord<A>)",
			"[[nodiscard]] int64_t rank(A x, A y) {",
		),
		_no("xar_init_"),
	)
}

// Assert both compact paths round-trip the trait, impl and constrained generic headers unchanged,
// the source-backed path keeping the declaration casing and the AST path the parsed lowercase names.
func xarStT9cCmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		xarHasAll(
			cmpSrc,
			"(trait (Ord a)",
			"  (cmp ((x a) (y a)) -> i64)",
			"(impl (Ord i64)",
			"(impl (Ord str)",
			"(def (max-of (a Ord)) ((x a) (y a)) -> a",
			"(def (rank (a Eq Ord)) ((x a) (y a)) -> i64",
			"(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e",
		),
		func() any {
			return xarHasAll(
				cmpAst,
				"(trait (ord a) (cmp ((x a) (y a)) -> i64)",
				"(impl (ord i64)",
				"(def cmp ((x i64) (y i64)) -> i64",
				"(def (max-of (a ord)) ((x a) (y a)) -> a",
				"(def (rank (a eq ord)) ((x a) (y a)) -> i64",
				"(def (tagged (a ord) (b show) !e)",
			)
		},
	)
}

// Alien source for the Wave-T9C edge battery: a method-free trait, an empty impl, a trait method
// whose bare name an ordinary function already owns, an impl declared before its trait, and a
// single-impl method reached by a bare call.
func xarStT9cEdgeSrc() any {
	return alCat("(trait (Empty a))\n", "(impl (Empty i64))\n", "(impl (Late i64)\n", "  (def tick ((x i64)) -> i64 (fx+ x 1)))\n", "(trait (Late a)\n", "  (tick ((x a)) -> i64))\n", "(def cmp ((a i64) (b i64)) -> i64 (fx- a b))\n", "(trait (Ord a)\n", "  (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64)\n", "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(trait (Show a)\n", "  (show ((x a)) -> str))\n", "(impl (Show i64)\n", "  (def show ((x i64)) -> str (str x)))\n", "(def main () -> i64 (fx+ (cmp 5 2) (tick 1)))\n")
}

// Assert the edge battery renders a method-free trait as a satisfiable concept, keeps an ordinary
// function that owns a trait method's name as the only holder of that name, and still reaches a
// single-impl method from a bare call.
func xarStT9cEdgeOk(py any, rs any, goOut any, cpp any) any {
	return alAnd(
		xarHasAll(
			cpp,
			"concept Empty = true;",
			"[[nodiscard]] int64_t ord_cmp(int64_t x, int64_t y);",
			"{ ord_cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
			"[[nodiscard]] int64_t cmp(int64_t a, int64_t b) {",
			"[[nodiscard]] int64_t tick(int64_t x) {",
		),
		func() any {
			return alAnd(
				xarStMChk(
					rs,
					_has(
						"pub trait Empty {",
						"pub fn cmp(a: i64, b: i64) -> i64 {",
						"impl Ord for i64 {",
						"pub fn tick<A: Late>(x: A) -> i64 {",
						"    A::tick(x)",
					),
					_no("pub fn cmp(x: i64, y: i64)"),
				),
				func() any {
					return alAnd(
						xarStMChk(
							py,
							_has(
								"class Empty[A](Protocol):",
								"    pass",
								"class Empty_i64:",
								"def cmp(a: int, b: int) -> int:",
								"tick = late_i64_tick",
							),
							_no("cmp = ord_i64_cmp"),
						),
						func() any {
							return xarStMChk(
								goOut,
								_has(
									"type Empty[A any] interface {",
									"var _ Empty[int64] = EmptyI64{}",
									"func tick(x any) int64 {",
								),
								_no("func cmp(x int64, y int64) int64 {"),
							)
						},
					)
				},
			)
		},
	)
}

// Render and live-validate the Wave-T9C edge battery, the shapes a trait with no methods, a name
// already owned by an ordinary function, and an impl preceding its trait would otherwise break.
// !caps: (!io !fs !exec)
func xarStT9cEdgeCheck(td any) any {
	src := xarStT9cEdgeSrc()
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return []any{nil, "parse error in t9c edge battery"}
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(rs("rust"), goOut(_go), cpp("cpp")),
			xarStMWithVal(
				td,
				(rsOk(rsErr, "t9c_edge.rs", rs, "rust"))(
					goOk(goErr, "t9c_edge.go", goOut, "go"),
					cppOk(cppErr, "t9c_edge_cpp.cpp", cpp, "cpp"),
				),
				func() any {
					txtOk := xarStT9cEdgeOk(py, rs, goOut, cpp)
					ok := alAnd(
						rsOk,
						func() any {
							return alAnd(goOk, func() any { return alAnd(cppOk, func() any { return txtOk }) })
						},
					)
					return []any{
						ok,
						alCat(xarStMOkstrs("edge-rs"(rsOk, rsErr), "edge-go"(goOk, goErr), "edge-cpp"(cppOk, cppErr)), " edge-txt=", xarStMTf(txtOk)),
					}
				}(),
			),
		)
	}
}

// Wave-T9C trait parity: lightweight traits, impls for several concrete types and constrained
// generic headers rendered idiomatically across all 8 targets, with live python3 and node runs
// (`8:1`), Node TS stripping, `rustc`, `gofmt`, `erlc` and `g++ -std=c++20` checks.
// !caps: (!io !fs !exec)
func xarStT9cTraitsAllLangs(td any) any {
	src := xarStT9cSrc()
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return xarStReport("t9c-traits-all-langs", nil, "parse error in t9c-traits-all-langs fixture")
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(
				js("js"),
				ts("ts"),
				rs("rust"),
				goOut(_go),
				erlOut("erl"),
				cmpSrc(_cmpSrc),
				cmpAst(_cmp),
				cppOut("cpp"),
			),
			xarWithPyJsCheck(
				td,
				"t9ctr",
				py,
				js,
				pySynOk,
				pySynErr,
				jsSynOk,
				jsSynErr,
				xarStMWithVal(
					td,
					(tsOk(tsErr, "t9c_traits.ts", ts, "ts"))(
						goOk(goErr, "t9c_traits.go", goOut, "go"),
						rsOk(rsErr, "t9c_traits.rs", rs, "rust"),
						erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
						cppOk(cppErr, "t9c_cpp.cpp", cppOut, "cpp"),
					),
					func() any {
						nodeb := xarWhichCached("node", td)
						jr := func() any {
							if alEqual(nodeb, "") {
								xarSkip("node", "t9c-traits node", alCat(td, "/x"))
								return []any{0, "8:1", ""}
							} else {
								return sysExec([]any{nodeb, "-"}, alCat(js, "\n", xarStT9cJsTail()))
							}
						}()
						pyRun := xarStRunPy(td, "t9c-traits python", py, xarStT9cPyTail(), "8:1")
						jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), "8:1"))
						pyChk := xarStT9cPyOk(py)
						jsChk := xarStT9cJsOk(js)
						tsChk := xarStT9cTsOk(ts)
						rsChk := xarStT9cRsOk(rs)
						goChk := xarStT9cGoOk(goOut)
						erlChk := xarStT9cErlOk(erlOut)
						cppChk := xarStT9cCppOk(cppOut)
						cmpOk := xarStT9cCmpOk(cmpSrc, cmpAst)
						edge := xarStT9cEdgeCheck(td)
						edgeOk := alAt(edge, 0)
						ok := alAnd(
							pySynOk,
							func() any {
								return alAnd(
									jsSynOk,
									func() any {
										return alAnd(
											tsOk,
											func() any {
												return alAnd(
													goOk,
													func() any {
														return alAnd(
															rsOk,
															func() any {
																return alAnd(
																	erlOk,
																	func() any {
																		return alAnd(
																			cppOk,
																			func() any {
																				return alAnd(
																					pyRun,
																					func() any {
																						return alAnd(
																							jsRun,
																							func() any {
																								return alAnd(
																									pyChk,
																									func() any {
																										return alAnd(
																											jsChk,
																											func() any {
																												return alAnd(
																													tsChk,
																													func() any {
																														return alAnd(
																															rsChk,
																															func() any {
																																return alAnd(
																																	goChk,
																																	func() any {
																																		return alAnd(
																																			erlChk,
																																			func() any {
																																				return alAnd(cppChk, func() any { return alAnd(cmpOk, func() any { return edgeOk }) })
																																			},
																																		)
																																	},
																																)
																															},
																														)
																													},
																												)
																											},
																										)
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return xarStReport(
							"t9c-traits-all-langs",
							ok,
							func() any {
								if alTruthy(ok) {
									return "lightweight traits, impls and constrained generics across all 8 targets + py/js run=8:1 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact + edge battery ok"
								} else {
									return alCat(xarStMOkstrs(
										"py-syn"(pySynOk, pySynErr),
										"js-syn"(jsSynOk, jsSynErr),
										"ts"(tsOk, tsErr),
										"go"(goOk, goErr),
										"rs"(rsOk, rsErr),
										"erl"(erlOk, erlErr),
										"cpp"(cppOk, cppErr),
									), xarStMFlags(
										"py-run"(pyRun),
										"js-run"(jsRun),
										"py"(pyChk),
										"js"(jsChk),
										"ts-c"(tsChk),
										"rs-c"(rsChk),
										"go-c"(goChk),
										"erl-c"(erlChk),
										"cpp-c"(cppChk),
										"cmp"(cmpOk),
									), " ", alAt(edge, 1))
								}
							}(),
						)
					}(),
				),
			),
		)
	}
}

// Alien fixture for W10-Render gap (a): multi-type-param same-trait calls, non-zero dispatch index,
// local let aliasing and shadowing, local method shadowing, concrete args, and 3-param + `!e`.
func xarStW10ASrc() any {
	return alCat("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(trait (Tag a) (tag-it ((k i64) (v a)) -> i64))\n", "(trait (Size a) (size ((x a)) -> i64))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if (equal x y) 0 1)))\n", "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n", "(impl (Tag i64) (def tag-it ((k i64) (v i64)) -> i64 (fx+ k v)))\n", "(impl (Tag bool) (def tag-it ((k i64) (v bool)) -> i64 (if (equal v t) k 0)))\n", "(impl (Size i64) (def size ((x i64)) -> i64 x))\n", "(data OptI64 (OptNone) (OptSome (v i64)))\n", "(def (both (a Ord) (b Ord)) ((x a) (y b)) -> i64\n", "  (let ((z y))\n", "    (fx+ (cmp x x) (fx+ (cmp y y) (fx+ (cmp z y) (cmp 5 2))))))\n", "(def (both-tag (a Tag) (b Tag)) ((x a) (y b)) -> i64\n", "  (fx+ (tag-it 1 x) (tag-it 2 y)))\n", "(def (shadow-var (a Ord) (b Ord)) ((x a) (y b)) -> i64\n", "  (let ((x y)) (cmp x x)))\n", "(def (shadow-method (a Ord)) ((x a)) -> i64\n", "  (let ((cmp (lambda ((u i64)) -> i64 (fx+ u 1)))) (cmp 5)))\n", "(def (concrete-let (a Ord)) ((x a)) -> i64\n", "  (let ((k 5) (s \"a\")) (fx+ (cmp x x) (fx+ (cmp k 2) (fx+ (cmp (fx+ 1 2) 3) (cmp s \"b\"))))))\n", "(def (shadow-bind-match (a Size)) ((x a) (o OptI64)) -> i64\n", "  (fx+ (size x) (fx+ (bind (x y) (values 5 6) (fx+ (size x) y)) (match o ((OptSome x) (size x)) (OptNone 0)))))\n", "(def (three-eff (a Ord) (b Ord) (c Ord) !e) ((x a) (y b) (z c)) -> i64 !e\n", "  (fx+ (cmp x x) (fx+ (cmp y y) (cmp z z))))\n", "(def main () -> i64\n", "  (fx+ (both 10 t) (fx+ (both-tag 5 t) (fx+ (shadow-var 1 t) (fx+ (shadow-method 2) (fx+ (concrete-let 3) (fx+ (shadow-bind-match 4 (OptSome 7)) (three-eff 1 t 2))))))))\n")
}

// Alien fixture for W10-Render gap (b1): impl for an undeclared trait must never invent `impl Ghost`.
func xarStW10B1Src() any {
	return alCat("(impl (Ghost i64) (def boo ((x i64)) -> i64 (fx+ x 1)))\n", "(def main () -> i64 (boo 5))\n")
}

// Alien fixture for W10-Render gap (b2): function-typed trait params (including Self-referencing fn
// types and repeated calls through a constrained generic) across Rust, C++20, Go, TS, Py, and Erl.
func xarStW10B2Src() any {
	return alCat("(trait (Fold a)\n", "  (fold1 ((x a) (f (fn (a i64) i64))) -> i64)\n", "  (fold2 ((x a) (g (fn (i64) i64))) -> i64))\n", "(impl (Fold i64)\n", "  (def fold1 ((x i64) (f (fn (i64 i64) i64))) -> i64 (f x 1))\n", "  (def fold2 ((x i64) (g (fn (i64) i64))) -> i64 (g x)))\n", "(def (run-fold (a Fold)) ((x a) (f (fn (a i64) i64)) (g (fn (i64) i64))) -> i64\n", "  (fx+ (fold1 x f) (fx+ (fold1 x f) (fold2 x g))))\n", "(def main () -> i64\n", "  (run-fold 5 (lambda ((a i64) (b i64)) -> i64 (fx+ a b)) (lambda ((n i64)) -> i64 (fx* n 2))))\n")
}

// Alien fixture for W10-Render gap (c1): multi-method trait with different impl parameter names,
// polymorphic `-> a` return, and zero-arg method across C++20, Go, TS, Py, and Erl.
func xarStW10C1Src() any {
	return alCat("(trait (Pick a)\n", "  (choose ((a1 a) (a2 a)) -> a)\n", "  (tag ((k i64) (v a)) -> i64)\n", "  (zero () -> i64))\n", "(impl (Pick i64)\n", "  (def choose ((x i64) (y i64)) -> i64 (if (fx> x y) x y))\n", "  (def tag ((k i64) (n i64)) -> i64 (fx+ k n))\n", "  (def zero () -> i64 0))\n", "(impl (Pick str)\n", "  (def choose ((s1 str) (s2 str)) -> str s1)\n", "  (def tag ((k i64) (s str)) -> i64 (fx+ k (len s)))\n", "  (def zero () -> i64 1))\n", "(def main () -> i64 (fx+ (choose 3 7) (fx+ (tag 1 \"hi\") (zero))))\n")
}

// Alien fixture for W10-Render gap (c2): length-indexed vectors `(vec i64 4)`, `(f64-vec 4)`,
// `(f64-vec 8)`, and `i64` (with `(vec i64 4)` declared before `(f64-vec 4)`) plus constrained
// generic with `!e` and sized-vector parameters.
func xarStW10C2Src() any {
	return alCat("(trait (Score a)\n", "  (score ((x a)) -> i64)\n", "  (pair-up ((x a) (v (f64-vec 4))) -> (vec a 2)))\n", "(impl (Score (vec i64 4))\n", "  (def score ((x (vec i64 4))) -> i64 (fx+ (at x 0) 100))\n", "  (def pair-up ((x (vec i64 4)) (v (f64-vec 4))) -> (vec (vec i64 4) 2) (vec x x)))\n", "(impl (Score (f64-vec 4))\n", "  (def score ((x (f64-vec 4))) -> i64 (int (f64-vec-ref x 0)))\n", "  (def pair-up ((x (f64-vec 4)) (v (f64-vec 4))) -> (vec (f64-vec 4) 2) (vec x v)))\n", "(impl (Score (f64-vec 8))\n", "  (def score ((x (f64-vec 8))) -> i64 (fx+ (int (f64-vec-ref x 0)) 10))\n", "  (def pair-up ((x (f64-vec 8)) (v (f64-vec 4))) -> (vec (f64-vec 8) 2) (vec x x)))\n", "(impl (Score i64)\n", "  (def score ((x i64)) -> i64 (fx+ x 1000))\n", "  (def pair-up ((x i64) (v (f64-vec 4))) -> (vec i64 2) (vec x x)))\n", "(def (combo (a Score) !e) ((x a) (ws (f64-vec 4)) (xs (vec a 3))) -> i64 !e\n", "  (fx+ (score x) (int (f64-vec-ref ws 0))))\n", "(def main () -> i64\n", "  (let ((v4 (f64-vec-from-list (list 1.0 2.0 3.0 4.0)))\n", "        (v8 (f64-vec-from-list (list 2.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0)))\n", "        ((vi (vec i64 4)) (vec 3 4 5 6)))\n", "    (fx+ (score v4) (fx+ (score v8) (fx+ (score vi) (score 4))))))\n")
}

// Alien fixture for W10-Render gap (c3): inline module containing a trait, impl, and constrained def.
func xarStW10C3Src() any {
	return alCat("(module m\n", "  (export Ord cmp use-cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n", "  (def (use-cmp (a Ord)) ((x a) (y a)) -> i64 (cmp x y)))\n", "(def main () -> i64 (m/use-cmp 5 3))\n")
}

// Validate W10-Render gap (a) and (b1)/(b2) in Rust plus cross-backend checks on (b1)/(b2).
// !caps: (!io !fs !exec)
func xarStW10AbCheck(td any) any {
	sa := xarStW10ASrc()
	sb1 := xarStW10B1Src()
	sb2 := xarStW10B2Src()
	pa := xarParseLisp(sa)
	pb1 := xarParseLisp(sb1)
	pb2 := xarParseLisp(sb2)
	if ((alHead(pa) == nil) || (alHead(pb1) == nil) || (alHead(pb2) == nil)) {
		return []any{nil, "parse error in w10 ab fixtures"}
	} else {
		rsa := xarStMRs(sa, alTail(pa), "rust", nil)
		return xarStMRenderSrc(
			sb1,
			alTail(pb1),
			rsb1("rust")(gob1(_go), tsb1("ts"), pyb1("py")),
			xarStMRenderSrc(
				sb2,
				alTail(pb2),
				rsb2("rust")(cppb2("cpp")),
				xarStMWithVal(
					td,
					(oka(ea, "w10_a.rs", rsa, "rust"))(
						okb1(eb1, "w10_b1.rs", rsb1, "rust"),
						okb2(eb2, "w10_b2.rs", rsb2, "rust"),
						okcb2(ecb2, "w10_b2_cpp.cpp", cppb2, "cpp"),
						okgb1(egb1, "w10_b1.go", gob1, "go"),
						oktb1(etb1, "w10_b1.ts", tsb1, "ts"),
					),
					func() any {
						aTxt := xarHasAll(
							rsa,
							"A::cmp(x.clone(), x.clone())",
							"B::cmp(y.clone(), y.clone())",
							"B::cmp(z.clone(), y.clone())",
							"cmp(5, 2)",
							"A::tag_it(1, x.clone())",
							"B::tag_it(2, y.clone())",
							"B::cmp(x_2.clone(), x_2.clone())",
							"cmp(5)",
							"cmp(k, 2)",
							"cmp(al_wrap((1 + 2)), 3)",
							"cmp(s.to_string(), \"b\".to_string())",
							"A::size(x.clone())",
							"size(x_2)",
							"C::cmp(z.clone(), z.clone())",
						)
						b1Txt := alAnd(
							xarStMChk(rsb1, _has("pub fn ghost_i64_boo"), _no("impl Ghost", "as Ghost")),
							func() any {
								return ((!(alTruthy(xarStrContainsP(gob1, "var _ Ghost")))) &&
									(!(alTruthy(xarStrContainsP(tsb1, ": Ghost<")))) &&
									(!(alTruthy(xarStrContainsP(pyb1, "from typing import Protocol")))))
							},
						)
						b2Txt := alAnd(
							xarStMChk(
								rsb2,
								_has(
									"fn fold1(x: Self, f: impl Fn(Self, i64) -> i64) -> i64 where Self: Sized;",
									"fn fold2(x: Self, g: impl Fn(i64) -> i64) -> i64;",
									"A::fold1(x.clone(), &f)",
									"A::fold2(x.clone(), &g)",
								),
								_no("f.clone()"),
							),
							func() any {
								return xarStrContainsP(cppb2, "std::type_identity_t<std::function<int64_t(A, int64_t)>>")
							},
						)
						ok := alAnd(
							oka,
							func() any {
								return alAnd(
									okb1,
									func() any {
										return alAnd(
											okb2,
											func() any {
												return alAnd(
													okcb2,
													func() any {
														return alAnd(
															okgb1,
															func() any {
																return alAnd(
																	oktb1,
																	func() any {
																		return alAnd(aTxt, func() any { return alAnd(b1Txt, func() any { return b2Txt }) })
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return []any{
							ok,
							alCat(xarStMOkstrs(
								"a-rs"(oka, ea),
								"b1-rs"(okb1, eb1),
								"b2-rs"(okb2, eb2),
								"b2-cpp"(okcb2, ecb2),
								"b1-go"(okgb1, egb1),
								"b1-ts"(oktb1, etb1),
							), xarStMFlags("a-txt"(aTxt), "b1-txt"(b1Txt), "b2-txt"(b2Txt))),
						}
					}(),
				),
			),
		)
	}
}

// Validate W10-Render gap (c) across C++20, Go, TS, Py, JS, and Erlang including live 1120 runs.
// !caps: (!io !fs !exec)
func xarStW10CCheck(td any) any {
	sc1 := xarStW10C1Src()
	sc2 := xarStW10C2Src()
	sc3 := xarStW10C3Src()
	pc1 := xarParseLisp(sc1)
	pc2 := xarParseLisp(sc2)
	pc3 := xarParseLisp(sc3)
	if ((alHead(pc1) == nil) || (alHead(pc2) == nil) || (alHead(pc3) == nil)) {
		return []any{nil, "parse error in w10 c fixtures"}
	} else {
		return xarStMRenderSrc(
			sc1,
			alTail(pc1),
			c1Cpp("cpp")(c1Go(_go)),
			xarStMRenderSrc(
				sc2,
				alTail(pc2),
				c2Cpp("cpp")(c2Go(_go), c2Ts("ts"), c2Py("py"), c2Js("js"), c2Erl("erl")),
				xarStMRenderSrc(
					sc3,
					alTail(pc3),
					c3Erl("erl")(c3Go(_go)),
					func() any {
						fg1 := xarPathJoin(td, "w10_c1.go")
						fg2 := xarPathJoin(td, "w10_c2.go")
						fg3 := xarPathJoin(td, "w10_c3.go")
						ft2 := xarPathJoin(td, "w10_c2.ts")
						fe2 := xarPathJoin(td, "alien_mod.erl")
						writeFile(fg1, c1Go)
						writeFile(fg2, c2Go)
						writeFile(fg3, c3Go)
						writeFile(ft2, c2Ts)
						writeFile(fe2, c2Erl)
						okc1, ec1 := xarStCppCheckOne(td, "w10_c1_cpp", c1Cpp)
						okc2, ec2 := xarStCppCheckOne(td, "w10_c2_cpp", c2Cpp)
						okg1, eg1 := xarValidateGo(fg1)
						okg2, eg2 := xarValidateGo(fg2)
						okg3, eg3 := xarValidateGo(fg3)
						okt2, et2 := xarValidateTs(ft2)
						oke2, ee2 := xarValidateErl(fe2, td)
						xarSafeUnlink(fe2)
						xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
						writeFile(fe2, c3Erl)
						oke3, ee3 := xarValidateErl(fe2, td)
						xarSafeUnlink(fg1)
						xarSafeUnlink(fg2)
						xarSafeUnlink(fg3)
						xarSafeUnlink(ft2)
						xarSafeUnlink(fe2)
						xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"))
						nodeb := xarWhichCached("node", td)
						jr := func() any {
							if alEqual(nodeb, "") {
								xarSkip("node", "w10-c2 node", alCat(td, "/x"))
								return []any{0, "1120", ""}
							} else {
								return sysExec([]any{nodeb, "-"}, alCat(c2Js, "\nconsole.log(String(main()));\n"))
							}
						}()
						pyRun := xarStRunPy(td, "w10-c2 python", c2Py, "print(main())\n", "1120")
						jsRun := ((alHead(jr) == 0) && alEqual(xarTrim(alHead(alTail(jr))), "1120"))
						c1Txt := alAnd(
							xarStMChk(
								c1Go,
								_has(
									"func choose(x any, y any) any {",
									"return pickStrChoose(x.(string), y.(string))",
									"return pickStrTag(k.(int64), n.(string))",
								),
								_no("s1.(string)"),
							),
							func() any {
								return xarStrContainsP(c1Cpp, "pick_str_zero()")
							},
						)
						c2Txt := alAnd(
							xarHasAll(
								c2Ts,
								"x instanceof Float64Array && x.length === 4",
								"x instanceof Float64Array && x.length === 8",
								"Array.isArray(x) && x.length === 4",
							),
							func() any {
								return alAnd(
									xarHasAll(
										c2Go,
										"len(x.([]float64 /* len=4 */)) == 4",
										"len(x.([]float64 /* len=8 */)) == 8",
										"func pairUp(x any, v any) any {",
									),
									func() any {
										return alAnd(
											xarHasAll(
												c2Erl,
												"element(1, X) =:= al_vec",
												"length(element(2, X)) =:= 4",
												"length(element(2, X)) =:= 8",
												"is_float(hd(element(2, X)))",
											),
											func() any {
												return xarStrContainsP(c2Cpp, "score_f64_vec_8_score")
											},
										)
									},
								)
							},
						)
						c3Txt := alAnd(
							xarStrContainsP(c3Erl, "m__cmp(X, Y)."),
							func() any {
								return xarStrContainsP(c3Go, "return m__ordI64Cmp(x, y)")
							},
						)
						ok := alAnd(
							okc1,
							func() any {
								return alAnd(
									okc2,
									func() any {
										return alAnd(
											okg1,
											func() any {
												return alAnd(
													okg2,
													func() any {
														return alAnd(
															okg3,
															func() any {
																return alAnd(
																	okt2,
																	func() any {
																		return alAnd(
																			oke2,
																			func() any {
																				return alAnd(
																					oke3,
																					func() any {
																						return alAnd(
																							pyRun,
																							func() any {
																								return alAnd(
																									jsRun,
																									func() any {
																										return alAnd(c1Txt, func() any { return alAnd(c2Txt, func() any { return c3Txt }) })
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
																	},
																)
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
						return []any{
							ok,
							alCat(xarStMOkstrs("c1-cpp"(okc1, ec1), "c2-cpp"(okc2, ec2), "g"(okg1, eg1)), "/", xarOkstr(okg2, eg2), "/", xarOkstr(okg3, eg3), " ts=", xarOkstr(okt2, et2), " erl=", xarOkstr(oke2, ee2), "/", xarOkstr(oke3, ee3), xarStMFlags("py-run"(pyRun), "js-run"(jsRun), "txt"(c1Txt)), "/", xarStMTf(c2Txt), "/", xarStMTf(c3Txt)),
						}
					}(),
				),
			),
		)
	}
}

// Self-test case 44: W10-Render gaps (a) Rust multi-type-param same-trait qualification, (b) no
// invented Rust impls for undeclared traits and `(fn ...)` trait params, and (c) multi-method,
// effect + trait, sized-vector dispatch, and module-scoped trait fixes across all backends.
// !caps: (!io !fs !exec)
func xarStW10RenderGaps(td any) any {
	ab := xarStW10AbCheck(td)
	cc := xarStW10CCheck(td)
	ok := alAnd(alAt(ab, 0), func() any { return alAt(cc, 0) })
	return xarStReport(
		"w10-render-gaps",
		ok,
		func() any { if alTruthy(ok) { return "Rust multi-tp same-trait + undeclared-trait + fn-param + C++20/Go/TS/Py/Erl multi-method/eff/sized-vec/module ok (py/js run=1120)" }; return alCat(alAt(ab, 1), " ", alAt(cc, 1)) }(),
	)
}

// Execute rendered JavaScript plus a driver tail under `node` (skipping cleanly when absent) and
// compare trimmed stdout against `want`.
// !caps: (!io !fs !exec)
func xarStRunJs(td any, label any, js any, tail any, want any) any {
	nodeb := xarWhichCached("node", td)
	if alEqual(nodeb, "") {
		xarSkip("node", label, alCat(td, "/x"))
		return true
	} else {
		r := sysExec([]any{nodeb, "-"}, alCat(js, "\n", tail, "\n"))
		return ((alHead(r) == 0) && alEqual(xarTrim(alHead(alTail(r))), want))
	}
}

// Strip TypeScript annotations via Node `stripTypeScriptTypes` and execute under ESM Node,
// comparing trimmed stdout against `want` (skipping cleanly when unavailable).
// !caps: (!io !fs !exec)
func xarStRunTs(td any, label any, ts any, tail any, want any) any {
	nodeb := xarWhichCached("node", td)
	if alEqual(nodeb, "") {
		xarSkip("node", label, alCat(td, "/x"))
		return true
	} else {
		tp := xarPathJoin(td, alCat("run_", label, ".ts"))
		_w := writeFile(tp, alCat(ts, "\n", tail, "\n"))
		jsCmd := alCat("const fs=require('fs'), m=require('module'), cp=require('child_process');", "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}", "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});", "const r=cp.spawnSync(process.execPath,['--input-type=module'],{input:out,encoding:'utf8'});", "if(r.status!==0){process.stderr.write(r.stderr||'ts exec failed');process.exit(r.status||1);}", "process.stdout.write(r.stdout||'');")
		r := sysExec([]any{nodeb, "-e", jsCmd, tp}, "")
		xarSafeUnlink(tp)
		if ((alHead(r) == 0) && alEqual(nth(1, r), "NO_STRIP_TS")) {
			xarSkip("node(stripTypeScriptTypes)", label, alCat(td, "/x"))
			return true
		} else {
			return ((alHead(r) == 0) && alEqual(xarTrim(alHead(alTail(r))), want))
		}
	}
}

// Compile and execute a rendered C++20 program plus a `main()` driver under `g++ -std=c++20 -Werror`.
// !caps: (!io !fs !exec)
func xarStRunCppOne(td any, stem any, cpp any, tail any, want any) any {
	cp := xarPathJoin(td, alCat(stem, ".cpp"))
	writeFile(cp, alCat(cpp, "\n", tail, "\n"))
	ok, _err := xarCompileRunCpp("g++", cp, td, alCat(want, "\n"))
	xarSafeUnlink(cp)
	return ok
}

// Render one multi-impl trait fixture to py/js/ts/erl/cpp and execute all 5 targets, asserting exact
// Alien parity on every target.
// !caps: (!io !fs !exec)
func xarStT10Run5(td any, stem any, src any, pyTail any, jsTail any, tsTail any, cppTail any, pyWant any, jsWant any, erlWant any, cppWant any) any {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return []any{nil, alCat(stem, ":parse-err")}
	} else {
		forms := alTail(pres)
		return xarStMRenderSrc(
			src,
			forms,
			py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
			func() any {
				okPy := xarStRunPy(td, alCat(stem, "-py"), py, pyTail, pyWant)
				okJs := xarStRunJs(td, alCat(stem, "-js"), js, jsTail, jsWant)
				okTs := xarStRunTs(td, alCat(stem, "-ts"), ts, tsTail, jsWant)
				okErl := xarStRunErl(td, alCat(stem, "-erl"), erl, "alien_mod:main()", erlWant)
				okCpp := xarStRunCppOne(td, alCat(stem, "_cpp"), cpp, cppTail, cppWant)
				ok := alAnd(
					okPy,
					func() any {
						return alAnd(
							okJs,
							func() any {
								return alAnd(okTs, func() any { return alAnd(okErl, func() any { return okCpp }) })
							},
						)
					},
				)
				return []any{
					ok,
					alCat(stem, "=", func() any { if alTruthy(okPy) { return "P" }; return "p" }(), func() any { if alTruthy(okJs) { return "J" }; return "j" }(), func() any { if alTruthy(okTs) { return "T" }; return "t" }(), func() any { if alTruthy(okErl) { return "E" }; return "e" }(), func() any { if alTruthy(okCpp) { return "C" }; return "c" }()),
				}
			}(),
		)
	}
}

// Self-test case 45: M4 multi-impl trait dispatch parity across Python, JS, TS, Erlang, and C++20
// covering `sym`+`bool`, multi-`struct` (`Point`+`Box`), multi-ADT (`Color`+`Shape`+`i64`), `bool`+`str`,
// module-scoped ADT (`geo/Color`+`i64`, M-C), and fail-closed TS dispatch on identical-field structs (M-D).
// !caps: (!io !fs !exec)
func xarStT10MultiImplTraits(td any) any {
	sSb := alCat("(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank sym) (def rank ((x sym)) -> i64 (len (str x))))\n", "(impl (Rank bool) (def rank ((x bool)) -> i64 (if x 1 0)))\n", "(def main () -> (list i64)\n", "  (let (((f bool) nil))\n", "    (list (rank 'abc) (rank 'z) (rank t) (rank f) (rank (equal 1 2)))))\n")
	sSt := alCat("(struct Point (px i64) (py i64))\n", "(struct Box (w i64) (h i64))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (- (+ (Point-px x) (Point-py x)) (+ (Point-px y) (Point-py y)))))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (* (Box-w x) (Box-h x)) (* (Box-w y) (Box-h y)))))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (b1 (make-Box 2 3)) (b2 (make-Box 1 1)))\n", "    (list (cmp p1 p2) (cmp p2 p1) (cmp b1 b2) (cmp b2 b2))))\n")
	sAdt := alCat("(data Color (Red (shade i64)) (Blue (shade i64)))\n", "(data Shape Zero (Circle (r i64)) (Square (s i64)))\n", "(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank Color) (def rank ((x Color)) -> i64 (match x ((Red s) s) ((Blue s) (+ 100 s)))))\n", "(impl (Rank Shape) (def rank ((x Shape)) -> i64 (match x (Zero 0) ((Circle r) (* 3 r)) ((Square s) (* s s)))))\n", "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n", "(def (twice (a Rank)) ((x a)) -> i64 (* 2 (rank x)))\n", "(def main () -> (list i64)\n", "  (list (rank (Red 3)) (rank (Blue 3)) (rank (Zero)) (rank (Circle 4)) (rank (Square 5)) (rank 7) (twice (Red 4)) (twice (Blue 4))))\n")
	sBs := alCat("(trait (Show a) (sh ((x a)) -> str))\n", "(impl (Show bool) (def sh ((x bool)) -> str (if x \"TRUE\" \"FALSE\")))\n", "(impl (Show str) (def sh ((x str)) -> str (cat \"S:\" x)))\n", "(def (wrap (a Show)) ((x a)) -> str (sh x))\n", "(def main () -> (list str)\n", "  (let (((f bool) nil))\n", "    (list (sh t) (sh f) (sh (equal 1 2)) (sh \"abc\") (wrap t) (wrap f) (wrap \"hi\"))))\n")
	sMod := alCat("(module geo\n", "  (export Color Red Blue)\n", "  (data Color (Red (shade i64)) (Blue (shade i64))))\n", "(trait (Rank a) (rank ((x a)) -> i64))\n", "(impl (Rank geo/Color) (def rank ((x geo/Color)) -> i64 (match x ((geo/Red s) s) ((geo/Blue s) (+ 100 s)))))\n", "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n", "(def main () -> (list i64) (list (rank (geo/Red 5)) (rank (geo/Blue -3)) (rank 7)))\n")
	sDup := alCat("(struct Point (x i64) (y i64))\n", "(struct Vec2 (x i64) (y i64))\n", "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (+ (- (Point-x x) (Point-x y)) (- (Point-y x) (Point-y y)))))\n", "(impl (Ord Vec2) (def cmp ((x Vec2) (y Vec2)) -> i64 (- (* (Vec2-x x) (Vec2-y x)) (* (Vec2-x y) (Vec2-y y)))))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (v1 (make-Vec2 2 3)) (v2 (make-Vec2 1 1)))\n", "    (list (cmp p1 p2) (cmp v1 v2) (cmp 10 3))))\n")
	cppVecI64 := alCat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }")
	cppVecStr := cppVecI64
	r1 := xarStT10Run5(
		td,
		"t10_sb",
		sSb,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[3, 1, 1, 0, 0]",
		"3,1,1,0,0",
		"[3,1,1,0,0]",
		"3,1,1,0,0",
	)
	r2 := xarStT10Run5(
		td,
		"t10_st",
		sSt,
		"make_point = Point\nmake_box = Box\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nbox_w = lambda b: b.w\nbox_h = lambda b: b.h\nprint(main())",
		"const makePoint=(px,py)=>new Point(px,py), makeBox=(w,h)=>new Box(w,h), pointPx=p=>p.px, pointPy=p=>p.py, boxW=b=>b.w, boxH=b=>b.h; console.log(main().map(String).join(','));",
		"const makePoint=(px:bigint,py:bigint):Point=>({px,py}), makeBox=(w:bigint,h:bigint):Box=>({w,h}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py, boxW=(b:Box)=>b.w, boxH=(b:Box)=>b.h; console.log(main().map(String).join(','));",
		cppVecI64,
		"[-7, 7, 5, 0]",
		"-7,7,5,0",
		"[-7,7,5,0]",
		"-7,7,5,0",
	)
	r3 := xarStT10Run5(
		td,
		"t10_adt",
		sAdt,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[3, 103, 0, 12, 25, 1007, 8, 208]",
		"3,103,0,12,25,1007,8,208",
		"[3,103,0,12,25,1007,8,208]",
		"3,103,0,12,25,1007,8,208",
	)
	r4 := xarStT10Run5(
		td,
		"t10_bs",
		sBs,
		"print(main())",
		"console.log(main().join(','));",
		"console.log(main().join(','));",
		cppVecStr,
		"['TRUE', 'FALSE', 'FALSE', 'S:abc', 'TRUE', 'FALSE', 'S:hi']",
		"TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi",
		"[\"TRUE\",\"FALSE\",\"FALSE\",\"S:abc\",\"TRUE\",\"FALSE\",\"S:hi\"]",
		"TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi",
	)
	r5 := xarStT10Run5(
		td,
		"t10_mod",
		sMod,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, 97, 1007]",
		"5,97,1007",
		"[5,97,1007]",
		"5,97,1007",
	)
	pDup := xarParseLisp(sDup)
	r6 := func() any {
		if (alHead(pDup) == nil) {
			return []any{nil, "t10_dup:parse-err"}
		} else {
			fs := alTail(pDup)
			return xarStMRenderSrc(
				sDup,
				fs,
				py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")),
				func() any {
					okPy := xarStRunPy(
						td,
						"t10_dup-py",
						py,
						"make_point = Point\nmake_vec2 = Vec2\npoint_x = lambda p: p.x\npoint_y = lambda p: p.y\nvec2_x = lambda v: v.x\nvec2_y = lambda v: v.y\nprint(main())",
						"[-7, 5, 7]",
					)
					okJs := xarStRunJs(
						td,
						"t10_dup-js",
						js,
						"const makePoint=(x,y)=>new Point(x,y), makeVec2=(x,y)=>new Vec2(x,y), pointX=p=>p.x, pointY=p=>p.y, vec2X=v=>v.x, vec2Y=v=>v.y; console.log(main().map(String).join(','));",
						"-7,5,7",
					)
					okTsTxt := xarStMChk(
						ts,
						_has("ambiguous TypeScript struct dispatch for cmp: Point, Vec2"),
						_no("export const cmp ="),
					)
					okTsRun := xarStRunTs(
						td,
						"t10_dup-ts",
						ts,
						alCat("const makePoint=(x:bigint,y:bigint):Point=>({x,y}), makeVec2=(x:bigint,y:bigint):Vec2=>({x,y}), pointX=(p:Point)=>p.x, pointY=(p:Point)=>p.y, vec2X=(v:Vec2)=>v.x, vec2Y=(v:Vec2)=>v.y;\n", "let e1='', e2='';\n", "try { cmp(makePoint(1n,2n), makePoint(5n,5n)); } catch (e: any) { e1 = e.message; }\n", "try { cmp(makeVec2(2n,3n), makeVec2(1n,1n)); } catch (e: any) { e2 = e.message; }\n", "console.log(String(cmp(10n,3n)) + '|' + String(e1.includes('ambiguous')) + '|' + String(e2.includes('ambiguous')));\n"),
						"7|true|true",
					)
					okErl := xarStRunErl(td, "t10_dup-erl", erl, "alien_mod:main()", "[-7,5,7]")
					okCpp := xarStRunCppOne(td, "t10_dup_cpp", cpp, cppVecI64, "-7,5,7")
					ok6 := alAnd(
						okPy,
						func() any {
							return alAnd(
								okJs,
								func() any {
									return alAnd(
										okTsTxt,
										func() any {
											return alAnd(okTsRun, func() any { return alAnd(okErl, func() any { return okCpp }) })
										},
									)
								},
							)
						},
					)
					return []any{
						ok6,
						alCat("t10_dup=", func() any { if alTruthy(okPy) { return "P" }; return "p" }(), func() any { if alTruthy(okJs) { return "J" }; return "j" }(), func() any { if (alTruthy(okTsTxt) && alTruthy(okTsRun)) { return "T" }; return "t" }(), func() any { if alTruthy(okErl) { return "E" }; return "e" }(), func() any { if alTruthy(okCpp) { return "C" }; return "c" }()),
					}
				}(),
			)
		}
	}()
	ok := alAnd(
		alAt(r1, 0),
		func() any {
			return alAnd(
				alAt(r2, 0),
				func() any {
					return alAnd(
						alAt(r3, 0),
						func() any {
							return alAnd(alAt(r4, 0), func() any { return alAnd(alAt(r5, 0), func() any { return alAt(r6, 0) }) })
						},
					)
				},
			)
		},
	)
	okT10 := xarStReport(
		"t10-multi-impl-traits",
		ok,
		func() any { if alTruthy(ok) { return "sym+bool, struct+struct, multi-ADT+i64, bool+str, module-ADT, and TS identical-field fail-closed dispatch verified across Py/JS/TS/Erl/C++20" }; return alCat(alAt(r1, 1), " ", alAt(r2, 1), " ", alAt(r3, 1), " ", alAt(r4, 1), " ", alAt(r5, 1), " ", alAt(r6, 1)) }(),
	)
	okMod := xarStT9cModTraits(td)
	return alAnd(okT10, func() any { return okMod })
}

// Validate and execute a rendered Go program with `go build` (printing `goCheck(7, 2)`), reporting `[SKIP]` if `go` is absent.
// !caps: (!io !fs !exec)
func xarStRunGoEx(td any, tag string, src string, tail string, want string) any {
	gob := xarWhichCached("go", alCat(td, "/x"))
	if alEqual(gob, "") {
		xarSkip("go", alCat(tag, " go build"), alCat(td, "/x"))
		return true
	} else {
		pkgLine := "package alien\n"
		pos := stringFind(src, pkgLine, 0)
		mainHdr := "package main\nimport \"fmt\"\nfunc main() { fmt.Println(goCheck(7, 2)) }\n"
		full0 := func() any { if (pos >= 0) { return alCat(alSub(src, 0, pos), mainHdr, alSub(src, alWrap((pos + alLen(pkgLine))), alLen(src))) }; return src }()
		full := func() any { if (alLen(tail) > 0) { return alCat(full0, "\n", tail, "\n") }; return full0 }()
		gp := xarPathJoin(td, alCat(tag, "_main.go"))
		bin := xarPathJoin(td, alCat(tag, "_bin"))
		writeFile(gp, full)
		bres := sysExec([]any{gob, "build", "-o", bin, gp}, "")
		xarSafeUnlink(gp)
		if (!(alHead(bres) == 0)) {
			xarSafeUnlink(bin)
			return nil
		} else {
			rres := sysExec([]any{bin}, "")
			xarSafeUnlink(bin)
			return ((alHead(rres) == 0) && alEqual(xarTrim(alHead(alTail(rres))), want))
		}
	}
}

// Validate and execute a rendered Go program without extra helper shims.
// !caps: (!io !fs !exec)
func xarStRunGo(td any, tag string, src string, want string) any {
	return xarStRunGoEx(td, tag, src, "", want)
}

// Verify same-named struct impls across modules (`m/Pt` and `n/Pt` implementing `a/Show`) across
// Python, JS, TS, Erlang, and Go with live execution and zero impl-record label collisions.
// !caps: (!io !fs !exec)
func xarStT9cSameStruct(td any) any {
	sSameSt := alCat("(module a\n", "  (export Show show)\n", "  (trait (Show a) (show ((x a)) -> i64)))\n", "(module m\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (x i64))\n", "  (def mk ((x i64)) -> Pt (make-pt x))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n", "(module n\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (u i64) (v i64))\n", "  (def mk ((y i64)) -> Pt (make-pt y y))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n", "(import a)\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def main () -> (list i64) (list (show (mm/mk 3)) (show (nn/mk 4))))\n")
	sGoSt := alCat("(module a\n", "  (export Show show)\n", "  (trait (Show a) (show ((x a)) -> i64)))\n", "(module m\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (x i64))\n", "  (def mk ((x i64)) -> Pt (make-pt x))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n", "(module n\n", "  (import a)\n", "  (export Pt mk)\n", "  (struct Pt (u i64) (v i64))\n", "  (def mk ((y i64)) -> Pt (make-pt y y))\n", "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n", "(import a)\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def go-check ((a i64) (b i64)) -> i64 (+ (* 1000 (show (mm/mk a))) (show (nn/mk b))))\n")
	pSt := xarParseLisp(sSameSt)
	pGo := xarParseLisp(sGoSt)
	if ((alHead(pSt) == nil) || (alHead(pGo) == nil)) {
		return []any{nil, "same_struct=parse-err"}
	} else {
		return xarStMRenderSrc(
			sSameSt,
			alTail(pSt),
			py("py")(js("js"), ts("ts"), erl("erl")),
			func() any {
				goSrc, _a, _b, _c, _d := xarRenderGoProgramSrc(sGoSt, alTail(pGo), nil)
				fg := xarPathJoin(td, "t9c_same_struct.go")
				writeFile(fg, goSrc)
				okGf, _eGf := xarValidateGo(fg)
				xarSafeUnlink(fg)
				okPyTxt := xarHasAll(py, "class A__Show_m_pt:", "class A__Show_n_pt:")
				okPyRun := xarStRunPy(
					td,
					"t9c_st_py",
					py,
					"m__make_pt = M__Pt\nn__make_pt = N__Pt\nm__pt_x = lambda p: p.x\nn__pt_u = lambda p: p.u\nn__pt_v = lambda p: p.v\nprint(main())",
					"[1003, 108]",
				)
				okJsTxt := xarHasAll(js, "const A__Show_m_pt =", "const A__Show_n_pt =")
				okJsRun := xarStRunJs(
					td,
					"t9c_st_js",
					js,
					"const m__makePt=x=>new M__Pt(x), n__makePt=(u,v)=>new N__Pt(u,v), m__ptX=p=>p.x, n__ptU=p=>p.u, n__ptV=p=>p.v; console.log(main().map(String).join(','));",
					"1003,108",
				)
				okTsRun := xarStRunTs(
					td,
					"t9c_st_ts",
					ts,
					"const makePt=(a:bigint,b?:bigint):any=>b===undefined?{x:a}:{u:a,v:b}, ptX=(p:any)=>p.x, ptU=(p:any)=>p.u, ptV=(p:any)=>p.v; console.log(main().map(String).join(','));",
					"1003,108",
				)
				okErlRun := xarStRunErl(td, "t9c_st_erl", erl, "alien_mod:main()", "[1003,108]")
				okGoTxt := xarHasAll(goSrc, "type A__ShowMPt struct{}", "type A__ShowNPt struct{}")
				okGoRun := xarStRunGoEx(
					td,
					"t9c_st_go",
					goSrc,
					"func m__ptX(p M__Pt) int64 { return p.X }\nfunc n__ptU(p N__Pt) int64 { return p.U }\nfunc n__ptV(p N__Pt) int64 { return p.V }",
					"1007104",
				)
				ok := alAnd(
					okPyTxt,
					func() any {
						return alAnd(
							okPyRun,
							func() any {
								return alAnd(
									okJsTxt,
									func() any {
										return alAnd(
											okJsRun,
											func() any {
												return alAnd(
													okTsRun,
													func() any {
														return alAnd(
															okErlRun,
															func() any {
																return alAnd(okGf, func() any { return alAnd(okGoTxt, func() any { return okGoRun }) })
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
				return []any{
					ok,
					alCat("same_struct=", func() any { if (alTruthy(okPyTxt) && alTruthy(okPyRun)) { return "P" }; return "p" }(), func() any { if (alTruthy(okJsTxt) && alTruthy(okJsRun)) { return "J" }; return "j" }(), func() any { if alTruthy(okTsRun) { return "T" }; return "t" }(), func() any { if alTruthy(okErlRun) { return "E" }; return "e" }(), func() any { if (alTruthy(okGf) && alTruthy(okGoTxt) && alTruthy(okGoRun)) { return "G" }; return "g" }()),
				}
			}(),
		)
	}
}

// Self-test case 46: module-scoped traits, same-name traits across modules, cross-module caller impls
// through constrained generics (C++20 prototype hoisting), and same-named struct impls across modules
// across all 7 targets (Python, JS, TS, Rust, Go, C++20, and Erlang) with live execution checks.
// !caps: (!io !fs !exec)
func xarStT9cModTraits(td any) any {
	sExp := alCat("(module m\n", "  (export Ord)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n", "(import m)\n", "(def main () -> (list i64) (list (cmp 7 2) (m/cmp 2 7) (cmp \"abc\" \"z\")))\n")
	sSame := alCat("(module m\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n", "(module n\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n", "(import m :as mm)\n", "(import n :as nn)\n", "(def main () -> (list i64) (list (mm/cmp 7 2) (nn/cmp 7 2)))\n")
	sCross := alCat("(module m\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n", "(import m :only (Ord cmp))\n", "(struct Box (w i64))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n", "(def main () -> (list i64) (list (cmp 9 4) (m/cmp 1 3) (cmp (make-box 7) (make-box 2))))\n")
	sCallerGen := alCat("(module m\n", "  (export Ord twice)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (def (twice (a Ord)) ((x a) (y a)) -> i64 (+ (cmp x y) (cmp x y))))\n", "(import m)\n", "(struct Box (w i64))\n", "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n", "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n", "(def main () -> (list i64) (list (twice 5 2) (twice \"abcd\" \"z\") (twice (make-box 7) (make-box 2))))\n")
	sGo := alCat("(module m\n", "  (export Ord)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n", "(module n\n", "  (export Ord cmp)\n", "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n", "(import m)\n", "(import n :as nn)\n", "(def go-check ((a i64) (b i64)) -> i64 (+ (* 100 (cmp a b)) (+ (* 10 (m/cmp b a)) (+ (cmp \"abc\" \"z\") (nn/cmp a b)))))\n")
	cppVecI64 := alCat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }")
	r1 := xarStT10Run5(
		td,
		"t9c_mod_exp",
		sExp,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, -5, 2]",
		"5,-5,2",
		"[5,-5,2]",
		"5,-5,2",
	)
	r2 := xarStT10Run5(
		td,
		"t9c_mod_same",
		sSame,
		"print(main())",
		"console.log(main().map(String).join(','));",
		"console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, 9]",
		"5,9",
		"[5,9]",
		"5,9",
	)
	r3 := xarStT10Run5(
		td,
		"t9c_mod_cross",
		sCross,
		"make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
		"const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
		"const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
		cppVecI64,
		"[5, -2, 5]",
		"5,-2,5",
		"[5,-2,5]",
		"5,-2,5",
	)
	r4 := xarStT10Run5(
		td,
		"t9c_mod_caller_gen",
		sCallerGen,
		"make_box = Box\nbox_w = lambda b: b.w\nprint(main())",
		"const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));",
		"const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));",
		cppVecI64,
		"[6, 6, 10]",
		"6,6,10",
		"[6,6,10]",
		"6,6,10",
	)
	r5 := xarStT9cSameStruct(td)
	pSame := xarParseLisp(sSame)
	pCross := xarParseLisp(sCross)
	pGo := xarParseLisp(sGo)
	if ((alHead(pSame) == nil) || (alHead(pCross) == nil) || (alHead(pGo) == nil)) {
		return xarStReport("t9c-mod-traits", nil, "parse error in t9c-mod-traits fixtures")
	} else {
		rsSame, _a1, _b1, _c1, _d1 := xarRenderProgramSrc(sSame, alTail(pSame), "rust", nil)
		rsCross, _a2, _b2, _c2, _d2 := xarRenderProgramSrc(sCross, alTail(pCross), "rust", nil)
		goSrc, _a3, _b3, _c3, _d3 := xarRenderGoProgramSrc(sGo, alTail(pGo), nil)
		fr := xarPathJoin(td, "t9c_mod_same.rs")
		fg := xarPathJoin(td, "t9c_mod_traits.go")
		writeFile(fr, rsSame)
		writeFile(fg, goSrc)
		okRs, eRs := xarValidateRust(fr, td)
		okGf, eGf := xarValidateGo(fg)
		xarSafeUnlink(fr)
		xarSafeUnlink(fg)
		okGoRun := xarStRunGo(td, "t9c_mod_go", goSrc, "461")
		okRsTxt := xarHasAll(rsCross, "use crate::m::{Ord, cmp};", "impl crate::m::Ord for Box {")
		okGoTxt := xarHasAll(
			goSrc,
			"type M__Ord[A any] interface {",
			"type N__Ord[A any] interface {",
			"type M__OrdI64 struct{}",
			"type N__OrdI64 struct{}",
			"func m__cmp(",
			"func n__cmp(",
		)
		ok := alAnd(
			alAt(r1, 0),
			func() any {
				return alAnd(
					alAt(r2, 0),
					func() any {
						return alAnd(
							alAt(r3, 0),
							func() any {
								return alAnd(
									alAt(r4, 0),
									func() any {
										return alAnd(
											alAt(r5, 0),
											func() any {
												return alAnd(
													okRs,
													func() any {
														return alAnd(
															okGf,
															func() any {
																return alAnd(okGoRun, func() any { return alAnd(okRsTxt, func() any { return okGoTxt }) })
															},
														)
													},
												)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
		return xarStReport(
			"t9c-mod-traits",
			ok,
			func() any { if alTruthy(ok) { return "module-scoped traits (export, same-name m/n, cross-module impl, caller-side generic C++20, same-named struct impls) verified live across Py/JS/TS/Erl/C++20 + rustc + gofmt + go build" }; return alCat(alAt(r1, 1), " ", alAt(r2, 1), " ", alAt(r3, 1), " ", alAt(r4, 1), " ", alAt(r5, 1), " rs=", xarOkstr(okRs, eRs), " gofmt=", xarOkstr(okGf, eGf), " go-run=", func() any { if alTruthy(okGoRun) { return "t" }; return "nil" }(), " rs-txt=", func() any { if alTruthy(okRsTxt) { return "t" }; return "nil" }(), " go-txt=", func() any { if alTruthy(okGoTxt) { return "t" }; return "nil" }()) }(),
		)
	}
}

// Executable Wave-T11 fixture: `int`/`number`/`num` signatures, single, multiple and 3-deep
// supertraits, defaults inherited and overridden (one written with `defun`, one returning the type
// variable from no argument), and parameterized impls over `(list a)`, nested lists and `(pair a b)`.
func xarStT11RunSrc() any {
	return alCat("(struct Point (px i64) (py i64))\n", "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Show a) (shw ((x a)) -> str))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(trait (Pretty a) :super ((Eq a) (Show a))\n", "  (def pretty ((x a)) -> str (cat \"<\" (shw x) \">\"))\n", "  (defun twice ((x a)) -> str (cat (shw x) (shw x))))\n", "(trait (Top a) :super (Pretty a)\n", "  (def top ((x a)) -> str (cat (pretty x) (twice x))))\n", "(trait (Zero a)\n", "  (zero () -> a)\n", "  (def dup-zero () -> a (zero)))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Eq Point) (def eqv ((x Point) (y Point)) -> bool (and (= (Point-px x) (Point-px y)) (= (Point-py x) (Point-py y)))))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (and (= (len x) (len y)) (eqv (list-head-or x 0) (list-head-or y 0)))))\n", "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n", "(impl (Show i64) (def shw ((x i64)) -> str (str x)))\n", "(impl (Show Point) (def shw ((x Point)) -> str (cat \"P\" (str (Point-px x)))))\n", "(impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> str (cat \"L\" (str (len x)))))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(impl (Ord Point)\n", "  (def lt ((x Point) (y Point)) -> bool (< (Point-px x) (Point-px y)))\n", "  (def le ((x Point) (y Point)) -> bool (<= (Point-py x) (Point-py y))))\n", "(impl (Pretty i64))\n", "(impl (Pretty Point) (def pretty ((x Point)) -> str (cat \"[\" (shw x) \"]\")))\n", "(impl (Top i64))\n", "(trait (Tag a) (tag ((x a)) -> str))\n", "(impl (Tag num) (def tag ((x num)) -> str \"num\"))\n", "(impl (Tag f64) (def tag ((x f64)) -> str \"f64\"))\n", "(impl (Tag int) (def tag ((x int)) -> str \"int\"))\n", "(impl (Zero i64) (def zero () -> i64 0))\n", "(def (le3 (a Ord)) ((x a) (y a) (z a)) -> bool (and (le x y) (le y z)))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def keep ((k number)) -> number k)\n", "(def add-num ((a num) (b num)) -> num (+ a b))\n", "(def sq ((n int)) -> int (* n n))\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def main () -> (list i64)\n", "  (let* ((p1 (make-Point 5 1)) (p2 (make-Point 1 2)) (p3 (make-Point 1 9)) (p4 (make-Point 5 2))\n", "         ((l12 (list i64)) (list 1 2)) ((l15 (list i64)) (list 1 5)) ((l22 (list i64)) (list 2 2))\n", "         ((n1 (list (list i64))) (list (list 1 2) (list 3))) ((n2 (list (list i64))) (list (list 9 9) (list 4))))\n", "    (list (b2i (le 1 2)) (b2i (le 2 1)) (b2i (le 2 2)) (b2i (le p1 p2)) (b2i (le p3 p4))\n", "          (b2i (le3 1 2 3)) (b2i (eqv l12 l15)) (b2i (eqv l12 l22)) (bump 41) (keep 7) (b2i (eqv n1 n2)) (dup-zero) (add-num 30 12))))\n", "(def strs () -> (list str)\n", "  (let (((l3 (list i64)) (list 1 2 3)))\n", "    (list (pretty 7) (pretty (make-Point 3 4)) (twice 7) (twice (make-Point 3 4)) (shw l3) (top 5) (tag 42) (tag 3.5) (str (sq 3037000500)))))\n")
}

// Typed Wave-T11 fixture whose Rust, Go and C++20 views are complete programs: every rendered
// signature (defaults, parameterized impls, `int`, `num`, `number`) is called, and `big` / `bad`
// must fail loudly (int overflow, int mixed with f64) instead of answering wrongly.
func xarStT11TypedSrc() any {
	return alCat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Show a) (shw ((x a)) -> i64))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(trait (Pretty a) :super ((Eq a) (Show a))\n", "  (def pretty ((x a)) -> i64 (+ 1 (shw x)))\n", "  (defun twice ((x a)) -> i64 (* 2 (shw x))))\n", "(trait (Top a) :super (Pretty a)\n", "  (def top ((x a)) -> i64 (+ (shw x) (pretty x))))\n", "(trait (Zero a)\n", "  (zero () -> a)\n", "  (def unit () -> a)\n", "  (def dup-zero () -> a (zero)))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Show i64) (def shw ((x i64)) -> i64 x))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(impl (Pretty i64) (def twice ((x i64)) -> i64 (* 3 x)))\n", "(impl (Top i64))\n", "(impl (Zero i64) (def zero () -> i64 0) (def unit () -> i64 1))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (= (len x) (len y))))\n", "(impl ((a Ord)) (Ord (list a)) (def lt ((x (list a)) (y (list a))) -> bool (< (len x) (len y))))\n", "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n", "(def (ge (a Ord)) ((x a) (y a)) -> bool (le y x))\n", "(def sq ((n int)) -> int (* n n))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def add-num ((a num) (b number)) -> num (+ a b))\n", "(def keep ((k number)) -> number k)\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def drive ((l1 (list i64)) (l2 (list i64)) (l3 (list i64)) (l4 (list i64))) -> i64\n", "  (+ (b2i (le 1 2)) (* 10 (b2i (le 2 1))) (* 100 (b2i (eqv l1 l2))) (* 1000 (b2i (le l3 l4)))\n", "     (pretty 7) (twice 7) (top 7) (b2i (ge 2 1)) (dup-zero) (unit)))\n", "(def dint () -> int (bump (sq 1000)))\n", "(def dnum () -> num (add-num (keep 30) 12))\n", "(def big () -> int (sq (sq (sq 3037000500))))\n", "(def bad () -> num (add-num 1 2.5))\n")
}

// Module-scoped Wave-T11 fixture: a top-level defaulting trait implemented inside one module, and a
// defaulting trait declared, implemented and called inside another.
func xarStT11ModSrc() any {
	return alCat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(module m1\n", "  (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "  (impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "  (def run1 () -> bool (le 1 2)))\n", "(module m2\n", "  (trait (Area a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl-area ((x a)) -> i64 (* 2 (area x))))\n", "  (impl (Area i64) (def area ((x i64)) -> i64 (* x x)))\n", "  (def run2 () -> i64 (dbl-area 3)))\n", "(def main () -> i64 (if (m1/run1) (m2/run2) 0))\n")
}

// Name-collision Wave-T11 fixture: user declarations already named like every synthesized name
// (`AlienInt`, `AlienNum`, `AlInt`, `OrdDefaults`, `Ord_i64`, `ord-default-le`).
func xarStT11ColSrc() any {
	return alCat("(struct AlienInt (v i64))\n", "(struct AlienNum (v i64))\n", "(struct AlInt (v i64))\n", "(struct OrdDefaults (v i64))\n", "(struct Ord_i64 (v i64))\n", "(def ord-default-le ((x i64) (y i64)) -> bool (= x y))\n", "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (lt ((x a) (y a)) -> bool)\n", "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n", "(trait (Tag a) (def tag ((x a)) -> str (str \"AlienSelfTy fn foo<T>(x)\")))\n", "(impl (Tag i64))\n", "(impl ((a Tag)) (Tag (list a)) (def tag ((x (list a))) -> str (str \"fn bar<U>(y)\")))\n", "(trait (Fmt a) (fmt ((x a)) -> i64))\n", "(impl (Fmt int) (def fmt ((x int)) -> i64 1))\n", "(impl (Fmt i64) (def fmt ((x i64)) -> i64 2))\n", "(def bump ((n int)) -> int (+ n 1))\n", "(def fmt1 () -> i64 (fmt (bump 0)))\n", "(def keep ((k num)) -> num k)\n", "(def main () -> i64 (if (le 1 2) (if (ord-default-le 5 5) 2 1) 0))\n")
}

// Rust driver for the typed fixture: a `main` printing every result and catching the two expected
// panics (the view defines `al_truthy` itself).
func xarStT11RsTail() any {
	return alCat("fn main() {\n", "    println!(\"{}|{}|{}\", drive(vec![1, 2], vec![3, 4], vec![1, 2], vec![5, 6, 7]), dint(), dnum());\n", "    std::panic::set_hook(Box::new(|_| {}));\n", "    println!(\"{}|{}\", if std::panic::catch_unwind(|| big()).is_err() { \"overflow\" } else { \"wrapped\" },\n", "             if std::panic::catch_unwind(|| bad()).is_err() { \"mixed\" } else { \"silent\" });\n", "}\n")
}

// C++20 driver for the typed fixture, catching the two expected exceptions.
func xarStT11CppTail() any {
	return alCat("#include <iostream>\n", "int main() {\n", "  std::cout << drive({1, 2}, {3, 4}, {1, 2}, {5, 6, 7}) << \"|\" << dint() << \"|\" << dnum().iv << \"\\n\";\n", "  const char* a = \"wrapped\"; const char* b = \"silent\";\n", "  try { (void)big(); } catch (const std::overflow_error&) { a = \"overflow\"; }\n", "  try { (void)bad(); } catch (const std::domain_error&) { b = \"mixed\"; }\n", "  std::cout << a << \"|\" << b << \"\\n\";\n", "  return 0;\n", "}\n")
}

// Compile a rendered Rust program plus `tail` into a binary with `rustc` and compare its stdout with
// `want` (reporting `[SKIP]` when `rustc` is absent).
// !caps: (!io !fs !exec)
func xarStRunRust(td any, stem any, rs any, tail any, want any) any {
	rc := xarWhichCached("rustc", td)
	if alEqual(rc, "") {
		xarSkip("rustc", alCat(stem, " rust run"), alCat(td, "/x"))
		return true
	} else {
		src := xarPathJoin(td, alCat(stem, ".rs"))
		exe := xarPathJoin(td, alCat(stem, "_bin"))
		_w := writeFile(src, alCat(rs, "\n", tail))
		cr := sysExec([]any{rc, "--edition=2021", "-o", exe, src}, "")
		xarSafeUnlink(src)
		if (!(alHead(cr) == 0)) {
			print(alCat("  ", stem, " rustc: ", xarTrim(nth(2, cr))))
			return nil
		} else {
			rr := sysExec([]any{exe}, "")
			xarSafeUnlink(exe)
			return ((alHead(rr) == 0) && alEqual(xarTrim(alHead(alTail(rr))), want))
		}
	}
}

// Type-check a rendered Go file as a real module with `go build` and `go vet` (offline, local
// toolchain), reporting `[SKIP]` when `go` is absent.
// !caps: (!io !fs !exec)
func xarStGoBuild(td any, stem any, goSrc any) any {
	gob := xarWhichCached("go", td)
	if alEqual(gob, "") {
		xarSkip("go", alCat(stem, " go build"), alCat(td, "/x"))
		return true
	} else {
		dir := xarPathJoin(td, alCat(stem, "_go"))
		_m := sysMkdir(dir)
		_a := writeFile(xarPathJoin(dir, "go.mod"), alCat("module ", stem, "\n\ngo 1.21\n"))
		_b := writeFile(xarPathJoin(dir, "view.go"), goSrc)
		sh := "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" build ./... && \"$1\" vet ./..."
		r := sysExec([]any{"/bin/sh", "-c", sh, "_", gob, dir}, "")
		sysExec([]any{"/bin/rm", "-rf", "--", dir}, "")
		if (alHead(r) == 0) {
			return true
		} else {
			print(alCat("  ", stem, " go build/vet: ", xarTrim(alCat(nth(1, r), nth(2, r)))))
			return nil
		}
	}
}

// Assert the Python view: `Protocol` supertrait bases, concrete default methods, inherited-default
// stubs, a monomorphized return-only default, PEP 695 constrained impl classes, checked `num` math.
func xarStT11PyOk(py any) any {
	return xarStMChk(
		py,
		_has(
			"class Ord[A](Eq[A], Protocol):",
			"    def le(self, x: A, y: A) -> bool:\n        return ord_default_le(x, y)",
			"class Pretty[A](Eq[A], Show[A], Protocol):",
			"class Top[A](Pretty[A], Protocol):",
			"    def twice(self, x: A) -> str:\n        return pretty_default_twice(x)",
			"def ord_i64_le(x: int, y: int) -> bool:\n    return ord_default_le(x, y)",
			"def zero_i64_dup_zero() -> int:\n    return zero()",
			"def ord_default_le[A: Ord](x: A, y: A) -> bool:",
			"class Eq_list_a[A: Eq]:",
			"class Eq_pair_a_b[A: Eq, B: Eq]:",
			"def bump(n: int) -> int:",
			"def keep(k: int | float) -> int | float:",
			"    return al_num_add(a, b)",
			"raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")",
		),
		_no(":super", ":alien"),
	)
}

// Assert the JavaScript view: JSDoc `@see` supertrait links, frozen defaults companions and stubs.
func xarStT11JsOk(js any) any {
	return xarStMChk(
		js,
		_has(
			" * @see Eq supertrait: every Ord impl also implements Eq<A>",
			" * @see Show supertrait: every Pretty impl also implements Show<A>",
			"const OrdDefaults = Object.freeze({ le: ordDefaultLe });",
			"const PrettyDefaults = Object.freeze({ pretty: prettyDefaultPretty, twice: prettyDefaultTwice });",
			"function ordI64Le(x, y) {\n  return ordDefaultLe(x, y);",
			"@template A @type {Eq<readonly A[]>} */",
			"/** @param {(bigint | number)} k @returns {(bigint | number)} */",
		),
		_no(":super", ":alien"),
	)
}

// Assert the TypeScript view: `extends` interfaces, impl objects that also expose their supertrait
// methods through lazy getters (plain and in generic factories), defaults companions, exact types.
func xarStT11TsOk(ts any) any {
	return xarStMChk(
		ts,
		_has(
			"export interface Ord<A = unknown> extends Eq<A> {",
			"export interface Pretty<A = unknown> extends Eq<A>, Show<A> {",
			"export interface Top<A = unknown> extends Pretty<A> {",
			"export const OrdDefaults = { le: ordDefaultLe } as const;",
			"const Ord_i64: Ord<bigint> = { get eqv() { return Eq_i64.eqv; }, lt: ordI64Lt, le: ordI64Le };",
			"const Pretty_i64: Pretty<bigint> = { get eqv() { return Eq_i64.eqv; }, get shw() { return Show_i64.shw; }, ",
			"const Top_i64: Top<bigint> = { get pretty() { return Pretty_i64.pretty; }, ",
			"const Eq_list_a = <A extends Eq>(): Eq<readonly A[]> => ({ eqv: eqListAEqv });",
			"export function bump(n: bigint): bigint {",
			"export function keep(k: (bigint | number)): (bigint | number) {",
		),
		_no(":super", ":alien"),
	)
}

// Assert the Rust typed view: checked `int` / `num` preamble stating the i128 limit, transitive
// supertrait calls through `Self::`, a concrete forwarder for a non-dispatching method, and
// `impl<...>` blocks that never strip a method's own generics or touch string literals.
func xarStT11RsOk(rs any) any {
	return xarStMChk(
		rs,
		_has(
			"// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and",
			"pub type AlienInt = i128;",
			"pub enum AlienNum {\n    Int(AlienInt),\n    F64(f64),\n}",
			"    a.into().checked_mul(b.into()).expect(\"Alien int overflow: exceeds the Rust view's i128 range\")",
			"pub trait Ord: Eq {",
			"pub trait Pretty: Eq + Show {",
			"pub trait Top: Pretty {",
			"    fn top(x: Self) -> i64 where Self: Sized + Clone {\n        (Self::shw(x.clone()) + Self::pretty(x.clone()))",
			"impl Pretty for i64 {\n    fn twice(x: i64) -> i64 {",
			"impl<A: Eq + Clone> Eq for Vec<A> {\n    fn eqv(x: Vec<A>, y: Vec<A>) -> bool {",
			"impl<A: Eq + Clone, B: Eq + Clone> Eq for (A, B) {",
			"pub fn dup_zero() -> i64 {\n    <i64 as Zero>::dup_zero()",
			"    fn unit() -> Self;",
			"pub fn sq(n: AlienInt) -> AlienInt {\n    al_int_mul(n, n)",
			"pub fn add_num(a: AlienNum, b: AlienNum) -> AlienNum {\n    al_num_add(a, b)",
			"    add_num(keep(al_num_from(30)), al_num_from(12))",
		),
		_no("AlienSelfTy", "default_", "bigint("),
	)
}

// Assert the Go typed view: checked 64-bit `AlInt`, embedded supertrait interfaces, the embeddable
// defaults struct, impl structs embedding supertrait impls (with type arguments) and defaults,
// `any` forwarders and unconstrained generics with a requires note.
func xarStT11GoOk(go_ any) any {
	return xarStMChk(
		go_,
		_has(
			"type AlInt = int64",
			"func alIntMul(a, b AlInt) AlInt {",
			"func sq(n AlInt) AlInt {\n\treturn alIntMul(n, n)",
			"func addNum(a any, b any) any {\n\treturn alNumAdd(a, b)",
			"type Ord[A any] interface {\n\tEq[A]\n\tlt(x A, y A) bool\n\tle(x A, y A) bool\n}",
			"type Top[A any] interface {\n\tPretty[A]\n",
			"type OrdDefaults[A any] struct{}",
			"func (OrdDefaults[A]) le(x A, y A) bool {\n\treturn ordDefaultLe(x, y)",
			"type OrdI64 struct {\n\tEqI64\n\tOrdDefaults[int64]\n}",
			"type TopI64 struct {\n\tPrettyI64\n\tTopDefaults[int64]\n}",
			"type OrdListA[A any] struct {\n\tEqListA[A]\n\tOrdDefaults[[]A]\n}",
			"func (ZeroI64) dupZero() int64 {",
			"func ordDefaultLe[A any](x A, y A) bool {",
			"func ge[A any](x A, y A) bool {",
		),
		_no("math/big", "*big.Int", "func (OrdI64) le("),
	)
}

// Assert the Erlang view: supertrait and optional-callback notes, stub forwarding, `number()` specs.
func xarStT11ErlOk(erl any) any {
	return xarStMChk(
		erl,
		_has(
			"% Supertraits: Eq (every Ord impl also implements each).",
			"% Supertraits: Eq, Show (every Pretty impl also implements each).",
			"% -optional_callbacks([le/2]).",
			"% Defaults: an impl omitting a method falls back to ord_default_le/2.",
			"ord_i64_le(X, Y) ->\n    ord_default_le(X, Y).",
			"% -spec keep(number()) -> number().",
			"al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}}).",
		),
		_no(":super", ":alien"),
	)
}

// Assert the C++20 typed view: the checked `AlInt` preamble, supertrait-conjoined concepts, and
// parameterized impl overloads declared unconstrained above the concept that must see them.
func xarStT11CppOk(cpp any) any {
	return alAnd(
		xarStMChk(
			cpp,
			_has(
				"using AlInt = int64_t;",
				"throw std::overflow_error(\"Alien int overflow: exceeds the C++20 view's 64-bit range\");",
				"throw std::domain_error(\"Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)\");",
				"[[nodiscard]] AlInt sq(AlInt n) {\n  return al_int_mul(n, n);",
				"concept Ord = Eq<A> && requires(A lt_x, A lt_y, A le_x, A le_y) {",
				"concept Top = Pretty<A> && requires(A top_x) {",
				"template <typename A = AlVal>\n[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);\n",
				"// requires: Eq<A> (checked by Alien; these overloads are declared unconstrained above the concept so it can see them)",
				"[[nodiscard]] bool le(int64_t x, int64_t y) {\n  return ord_default_le(x, y);",
				"[[nodiscard]] int64_t dup_zero() {\n  return zero();",
				"[[nodiscard]] int64_t unit();",
			),
			_no(":super"),
		),
		func() any {
			return (stringFind(cpp, "[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);", 0) < stringFind(cpp, "concept Eq = ", 0))
		},
	)
}

// Assert both compact paths keep `:super`, `defun` defaults and parameterized impl headers verbatim.
func xarStT11CmpOk(cmpSrc any, cmpAst any) any {
	return alAnd(
		xarHasAll(
			cmpSrc,
			"(trait (Ord a) :super (Eq a)",
			"(trait (Pretty a) :super ((Eq a) (Show a))",
			"  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))",
			"twice ((x a)) -> str (cat (shw x) (shw x))))",
			"(impl ((a Eq)) (Eq (list a))",
			"(impl ((a Eq) (b Eq)) (Eq (pair a b))",
			"(def keep ((k number)) -> number k)",
		),
		func() any {
			return xarHasAll(
				cmpAst,
				"(trait (ord a) :super (eq a)",
				"(trait (pretty a) :super ((eq a) (show a))",
				"(impl ((a eq)) (eq (list a))",
				"(def bump ((n int)) -> int",
			)
		},
	)
}

// Render one source to a target, returning only the output text.
// local
func xarStT11R(src any, lang string) any {
	pres := xarParseLisp(src)
	if (alHead(pres) == nil) {
		return ""
	} else {
		return xarStMRs(src, alTail(pres), lang, nil)
	}
}

// Run the executable fixture on Python, JavaScript, TypeScript, Erlang and C++20 (C++20's 64-bit
// view must throw on the exact 2^63-scale square that the other targets print).
// !caps: (!io !fs !exec)
func xarStT11RunCheck(td any) any {
	src := xarStT11RunSrc()
	want := "1,0,1,1,0,1,1,0,42,7,0,0,42|<7>,[P3],77,P3P3,L3,<5>55,int,f64,9223372037000250000"
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	okPy := xarStRunPy(
		td,
		"t11v2-py",
		py,
		"make_point = Point\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nprint(','.join(map(str, main())) + '|' + ','.join(strs()))",
		want,
	)
	okJs := xarStRunJs(
		td,
		"t11v2-js",
		js,
		"const makePoint=(px,py)=>new Point(px,py), pointPx=p=>p.px, pointPy=p=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
		want,
	)
	okTs := xarStRunTs(
		td,
		"t11v2-ts",
		ts,
		"const makePoint=(px:bigint,py:bigint):Point=>({px,py}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));",
		want,
	)
	okErl1 := xarStRunErl(td, "t11v2-erl1", erl, "alien_mod:main()", "[1,0,1,1,0,1,1,0,42,7,0,0,42]")
	okErl2 := xarStRunErl(
		td,
		"t11v2-erl2",
		erl,
		"alien_mod:strs()",
		"[\"<7>\",\"[P3]\",\"77\",\"P3P3\",\"L3\",\"<5>55\",\"int\",\"f64\",\"9223372037000250000\"]",
	)
	okCpp := xarStRunCppOne(
		td,
		"t11v2_run",
		cpp,
		alCat("#include <iostream>\n", "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"|\"; try { (void)strs(); std::cout << \"wrapped\"; } catch (const std::overflow_error&) { std::cout << \"overflow\"; } std::cout << \"\\n\"; return 0; }"),
		"1,0,1,1,0,1,1,0,42,7,0,0,42|overflow",
	)
	txt := alAnd(
		xarStT11PyOk(py),
		func() any {
			return alAnd(
				xarStT11JsOk(js),
				func() any {
					return alAnd(xarStT11TsOk(ts), func() any { return xarStT11ErlOk(erl) })
				},
			)
		},
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okErl1,
								func() any {
									return alAnd(okErl2, func() any { return alAnd(okCpp, func() any { return txt }) })
								},
							)
						},
					)
				},
			)
		},
	)
	return []any{
		ok,
		alCat("run:", xarStMFlags(
			"py"(okPy),
			"js"(okJs),
			"ts"(okTs),
			"erl"(alAnd(okErl1, func() any { return okErl2 })),
			"cpp"(okCpp),
			"txt"(txt),
		)),
	}
}

// Compile and run the typed fixture's Rust and C++20 views (every signature called; overflow and
// mixed arithmetic caught) and `go build` + `go vet` its Go view.
// !caps: (!io !fs !exec)
func xarStT11TypedCheck(td any) any {
	src := xarStT11TypedSrc()
	want := "1147|1000001|42\noverflow|mixed"
	rs := xarStT11R(src, "rust")
	go_ := xarStT11R(src, "go")
	cpp := xarStT11R(src, "cpp")
	okRs := xarStRunRust(td, "t11v2_typed", rs, xarStT11RsTail(), want)
	okGo := xarStGoBuild(td, "t11v2typed", go_)
	okCpp := xarStRunCppOne(td, "t11v2_typed_cpp", cpp, xarStT11CppTail(), want)
	txt := alAnd(
		xarStT11RsOk(rs),
		func() any {
			return alAnd(xarStT11GoOk(go_), func() any { return xarStT11CppOk(cpp) })
		},
	)
	ok := alAnd(
		okRs,
		func() any {
			return alAnd(okGo, func() any { return alAnd(okCpp, func() any { return txt }) })
		},
	)
	return []any{
		ok,
		alCat(" typed:", xarStMFlags(
			"rs"(okRs),
			"go"(okGo),
			"cpp"(okCpp),
			"rs-c"(xarStT11RsOk(rs)),
			"go-c"(xarStT11GoOk(go_)),
			"cpp-c"(xarStT11CppOk(cpp)),
		)),
	}
}

// Run the module-scoped fixture on Python, JavaScript, Erlang and C++20 (`18`), `go build` its Go
// view, and check that the TypeScript view homes the shared default beside the module's impls.
// !caps: (!io !fs !exec)
func xarStT11ModCheck(td any) any {
	src := xarStT11ModSrc()
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	go_ := xarStT11R(src, "go")
	okPy := xarStRunPy(td, "t11v2-mod-py", py, "print(main())", "18")
	okJs := xarStRunJs(td, "t11v2-mod-js", js, "console.log(String(main()));", "18")
	okErl := xarStRunErl(td, "t11v2-mod-erl", erl, "alien_mod:main()", "18")
	okCpp := xarStRunCppOne(
		td,
		"t11v2_mod_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << main_() << \"\\n\"; return 0; }",
		"18",
	)
	okGo := xarStGoBuild(td, "t11v2mod", go_)
	okTs := xarStMChk(
		ts,
		_has(
			"export namespace m1 {",
			"    return ordDefaultLe(x, y);",
			"  function ordDefaultLe<A extends Ord>(x: A, y: A): boolean {",
			"export namespace m2 {",
			"  export const AreaDefaults = { dblArea: areaDefaultDblArea } as const;",
		),
		_no("m1.ordDefaultLe"),
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okErl,
						func() any {
							return alAnd(okCpp, func() any { return alAnd(okGo, func() any { return okTs }) })
						},
					)
				},
			)
		},
	)
	return []any{
		ok,
		alCat(" mod:", xarStMFlags("py"(okPy), "js"(okJs), "erl"(okErl), "cpp"(okCpp), "go"(okGo), "ts-c"(okTs))),
	}
}

// Check that every synthesized name steps around the user's declarations in all 7 targets (fresh
// `AlienInt2`, `AlInt2`, `OrdDefaults2`, `Ord_i642`, `ord-default-le2`), running or compiling each
// view, that `--annotate` shows user source only, and that names merely mentioned in a string or
// comment emit no alias, helper or import.
// !caps: (!io !fs !exec)
func xarStT11ColCheck(td any) any {
	src := xarStT11ColSrc()
	forms := alTail(xarParseLisp(src))
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	go_ := xarStT11R(src, "go")
	rs := xarStT11R(src, "rust")
	pyAnn := xarStMRs(src, forms, "py", true)
	okPy := xarStRunPy(td, "t11v2-col-py", py, "print(str(main()) + ' ' + str(fmt1()))", "2 1")
	okJs := xarStRunJs(td, "t11v2-col-js", js, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1")
	okTs := xarStRunTs(td, "t11v2-col-ts", ts, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1")
	okErl := xarStRunErl(td, "t11v2-col-erl", erl, "{alien_mod:main(), alien_mod:fmt1()}", "{2,1}")
	okCpp := xarStRunCppOne(
		td,
		"t11v2_col_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << main_() << \" \" << fmt1() << \"\\n\"; return 0; }",
		"2 1",
	)
	okGo := xarStGoBuild(td, "t11v2col", go_)
	okRs := func() any {
		ok, _e := xarStMVal(td, "t11v2_col.rs", rs, "rust")
		return ok
	}()
	txt := alAnd(
		xarHasAll(
			rs,
			"pub type AlienInt2 = i128;",
			"pub enum AlienNum2 {",
			"pub struct AlienInt {",
			"        (\"AlienSelfTy fn foo<T>(x)\").to_string()",
			"        (\"fn bar<U>(y)\").to_string()",
			"impl Fmt for AlienInt2 {",
		),
		func() any {
			return alAnd(
				xarHasAll(
					go_,
					"type AlInt2 = int64",
					"type OrdDefaults2[A any] struct{}",
					"func bump(n AlInt2) AlInt2 {",
				),
				func() any {
					return alAnd(
						xarHasAll(cpp, "using AlInt2 = int64_t;", "struct AlInt {"),
						func() any {
							return alAnd(
								xarHasAll(
									ts,
									"export const OrdDefaults2 = { le: ordDefaultLe2 } as const;",
									"const Ord_i642: Ord<bigint> = {",
								),
								func() any {
									return alAnd(
										xarHasAll(
											py,
											"class Ord_i642:",
											"def ord_default_le2[A: Ord](x: A, y: A) -> bool:",
											"def ord_default_le(x: int, y: int) -> bool:",
										),
										func() any {
											return xarHasAll(erl, "ord_default_le2(X, Y) ->", "ord_default_le(X, Y) ->")
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	m1src := alCat(";; *big.Int AlienInt AlienNum AlInt\n", "(def s () -> str \"*big.Int AlienInt AlienNum AlInt al_int_add( alIntAdd( al_num_add(\")\n")
	m1 := alAnd(
		xarStMHasNone(
			xarStT11R(m1src, "rust"),
			"pub type AlienInt",
			"pub enum AlienNum",
			"pub fn al_int_add",
		),
		func() any {
			return alAnd(
				xarStMHasNone(xarStT11R(m1src, "cpp"), "using AlInt", "inline AlInt al_int_add"),
				func() any {
					return alAnd(
						xarStMHasNone(xarStT11R(m1src, "go"), "type AlInt", "math/big", "func alIntAdd"),
						func() any {
							return xarStMHasNone(xarStT11R(m1src, "py"), "def al_num_add")
						},
					)
				},
			)
		},
	)
	ann := xarStMChk(
		pyAnn,
		_has(
			"# Alien: (def bump ((n int)) -> int (+ n 1))",
			"# Alien: (impl (ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))",
		),
		_no("Alien: (def- ", ":alien", "al-int"),
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okErl,
								func() any {
									return alAnd(
										okCpp,
										func() any {
											return alAnd(
												okGo,
												func() any {
													return alAnd(
														okRs,
														func() any {
															return alAnd(txt, func() any { return alAnd(ann, func() any { return m1 }) })
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return []any{
		ok,
		alCat(" col:", xarStMFlags(
			"py"(okPy),
			"js"(okJs),
			"ts"(okTs),
			"erl"(okErl),
			"cpp"(okCpp),
			"go"(okGo),
			"rs"(okRs),
			"txt"(txt),
			"ann"(ann),
			"ast-only"(m1),
		)),
	}
}

// Self-test case 46 (check 50): Wave-T11 exact numerics (`int`, `num`, `number`), `:super`
// supertraits (single, multiple, 3-deep), default trait methods inherited and overridden (`def` and
// `defun`), and parameterized impls (list, nested list, pair) across all 8 targets. Executable
// views run to identical values under python3, node, Node TS stripping, erl and g++ -std=c++20;
// the typed Rust view is compiled and run with every signature called, the Go views pass `go build`
// and `go vet`, int overflow and int/f64 mixing fail loudly, module-scoped traits and name collisions
// are rendered correctly, and both compact paths round-trip.
// !caps: (!io !fs !exec)
func xarStT11IntNumTraitsV2(td any) any {
	r1 := xarStT11RunCheck(td)
	r2 := xarStT11TypedCheck(td)
	r3 := xarStT11ModCheck(td)
	r4 := xarStT11ColCheck(td)
	src := xarStT11RunSrc()
	forms := alTail(xarParseLisp(src))
	cmpOk := xarStMRenderSrc(src, forms, cmpSrc(_cmpSrc)(cmpAst(_cmp)), xarStT11CmpOk(cmpSrc, cmpAst))
	ok := alAnd(
		alAt(r1, 0),
		func() any {
			return alAnd(
				alAt(r2, 0),
				func() any {
					return alAnd(alAt(r3, 0), func() any { return alAnd(alAt(r4, 0), func() any { return cmpOk }) })
				},
			)
		},
	)
	return xarStReport(
		"t11-int-num-traits-v2",
		ok,
		func() any { if alTruthy(ok) { return "int/num/number, :super (single, multiple, 3-deep), def+defun defaults inherited/overridden, list/nested/pair parameterized impls: py/js/ts/erl/c++20 run=1,0,1,1,0,1,1,0,42,7,0,0,42|..., rust+c++20 typed run=1147|1000001|42 with overflow|mixed caught, go build+vet, modules, name collisions, annotate and compact ok" }; return alCat(alAt(r1, 1), alAt(r2, 1), alAt(r3, 1), alAt(r4, 1), " cmp=", func() any { if alTruthy(cmpOk) { return "t" }; return "nil" }()) }(),
	)
}

// Wave-T11 review fixture [Tools-C1]: two modules each declaring a same-name defaulting trait
// (`Ord`, whose `le` default returns a different constant) and a same-labelled impl target
// (`Point`, whose `Shape` impls carry different method sets), the two shapes a trait table keyed by
// bare trait name bound to the wrong module.
func xarStT11FixScopeSrc() any {
	return alCat("(module ma\n", "  (struct Point (px i64))\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64)\n", "    (def le ((x a) (y a)) -> i64 111))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n", "  (trait (Shape a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl ((x a)) -> i64 (* 2 (area x))))\n", "  (impl (Shape Point) (def area ((x Point)) -> i64 7))\n", "  (def run () -> i64 (le 1 2)))\n", "(module mb\n", "  (struct Point (px i64))\n", "  (trait (Ord a)\n", "    (cmp ((x a) (y a)) -> i64)\n", "    (def le ((x a) (y a)) -> i64 999))\n", "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n", "  (trait (Shape a)\n", "    (area ((x a)) -> i64)\n", "    (def dbl ((x a)) -> i64 (* 3 (area x)))\n", "    (def trip ((x a)) -> i64 (* 30 (area x))))\n", "  (impl (Shape Point) (def area ((x Point)) -> i64 5))\n", "  (def run () -> i64 (le 1 2)))\n", "(def main () -> i64 (ma/run))\n", "(def main2 () -> i64 (mb/run))\n")
}

// Assert every code target binds each module's impl to that module's own default and leaves `ma`'s
// same-labelled `Point` impl without `mb`'s extra `trip` method.
// local
func xarStT11FixScopeText(py any, js any, ts any, go_ any, rs any, erl any, cpp any) bool {
	return (alTruthy(xarStMChk(
			py,
			_has(
				"def ma__ord_default_le[A: Ma__Ord](x: A, y: A) -> int:\n    return 111",
				"def mb__ord_default_le[A: Mb__Ord](x: A, y: A) -> int:\n    return 999",
				"def ma__ord_i64_le(x: int, y: int) -> int:\n    return ma__ord_default_le(x, y)",
				"def mb__ord_i64_le(x: int, y: int) -> int:\n    return mb__ord_default_le(x, y)",
			),
			_no("ma__shape_default_trip", "ma__shape_point_trip", "ma__ord_default_le2"),
		)) &&
		alTruthy(xarStMChk(
			js,
			_has(
				"function ma__ordDefaultLe(x, y) {\n  return 111n;",
				"function mb__ordDefaultLe(x, y) {\n  return 999n;",
				"const Ma__ShapeDefaults = Object.freeze({ dbl: ma__shapeDefaultDbl });",
				"const Mb__ShapeDefaults = Object.freeze({ dbl: mb__shapeDefaultDbl, trip: mb__shapeDefaultTrip });",
			),
			_no("ma__shapeDefaultTrip", "ma__shapePointTrip"),
		)) &&
		alTruthy(xarStMChk(
			ts,
			_has(
				"export namespace ma {",
				"export namespace mb {",
				"  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 111n;",
				"  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 999n;",
				"  export const ShapeDefaults = { dbl: shapeDefaultDbl } as const;",
				"  export const ShapeDefaults = { dbl: shapeDefaultDbl, trip: shapeDefaultTrip } as const;",
			),
			_no("ma.ordDefaultLe", "mb.ordDefaultLe"),
		)) &&
		alTruthy(xarStMChk(
			go_,
			_has(
				"func ma__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 111",
				"func mb__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 999",
				"func (Ma__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn ma__ordDefaultLe(x, y)",
				"func (Mb__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn mb__ordDefaultLe(x, y)",
				"\tMa__ShapeDefaults[Ma__Point]",
				"\tMb__ShapeDefaults[Mb__Point]",
			),
			_no("func (Ma__ShapeDefaults[A]) trip(", "ma__shapeDefaultTrip"),
		)) &&
		alTruthy(xarStMChk(
			rs,
			_has(
				"pub mod ma {",
				"pub mod mb {",
				"        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            111",
				"        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            999",
				"            (2 * Self::area(x.clone()))",
				"            (3 * Self::area(x.clone()))",
			),
			_no("ma::ord_default_le"),
		)) &&
		alTruthy(xarStMChk(
			erl,
			_has(
				"ma__ord_default_le(X, Y) ->\n    111.",
				"mb__ord_default_le(X, Y) ->\n    999.",
				"ma__ord_i64_le(X, Y) ->\n    ma__ord_default_le(X, Y).",
				"mb__ord_i64_le(X, Y) ->\n    mb__ord_default_le(X, Y).",
			),
			_no("ma__shape_default_trip", "ma__shape_point_trip"),
		)) &&
		alTruthy(xarStMChk(
			cpp,
			_has(
				"namespace ma {",
				"namespace mb {",
				"[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{111};",
				"[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{999};",
				"[[nodiscard]] int64_t shape_default_trip(A x);",
			),
			_no("}  // namespace ma\n\nnamespace mb {\n\n[[nodiscard]] int64_t trip(Point x);\n[[nodiscard]] int64_t quad("),
		)))
}

// Self-test case 47 (check 50): Wave-T11 adversarial review finding Tools-C1. Two modules declaring
// same-name traits and same-labelled impl targets must bind each module to its own default and its
// own method set across all 7 code targets; Python, JavaScript, Erlang and C++20 run `111,999` and
// the Go and Rust views build.
// !caps: (!io !fs !exec)
func xarStT11FixModTraitScope(td any) any {
	src := xarStT11FixScopeSrc()
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	go_ := xarStT11R(src, "go")
	rs := xarStT11R(src, "rust")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	okPy := xarStRunPy(td, "t11fix-scope-py", py, "print(str(main()) + ',' + str(main2()))", "111,999")
	okJs := xarStRunJs(
		td,
		"t11fix-scope-js",
		js,
		"console.log(String(main()) + ',' + String(main2()));",
		"111,999",
	)
	okErl := xarStRunErl(td, "t11fix-scope-erl", erl, "{alien_mod:main(), alien_mod:main2()}", "{111,999}")
	okCpp := xarStRunCppOne(
		td,
		"t11fix_scope_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << main_() << \",\" << main2() << \"\\n\"; return 0; }",
		"111,999",
	)
	okGo := xarStGoBuild(td, "t11fixscope", go_)
	okRs := func() any {
		ok, _e := xarStMVal(td, "t11fix_scope.rs", rs, "rust")
		return ok
	}()
	txt := xarStT11FixScopeText(py, js, ts, go_, rs, erl, cpp)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okErl,
						func() any {
							return alAnd(
								okCpp,
								func() any {
									return alAnd(okGo, func() any { return alAnd(okRs, func() any { return txt }) })
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStReport(
		"t11-fix-mod-trait-scope",
		ok,
		func() any {
			if alTruthy(ok) {
				return "same-name module traits and same-labelled impl targets bind per module across py/js/ts/go/rust/erl/c++20: py/js/erl/c++20 run=111,999, go build+vet, rustc ok"
			} else {
				return alCat("scope:", xarStMFlags(
					"py"(okPy),
					"js"(okJs),
					"erl"(okErl),
					"cpp"(okCpp),
					"go"(okGo),
					"rs"(okRs),
					"txt"(txt),
				))
			}
		}(),
	)
}

// Wave-T11 review fixture [Tools-H6]: a trait default method whose body is an `(or ...)` over
// non-boolean-headed calls, plus a parameterized impl body doing the same, the shapes whose Go view
// returned the `any`-typed `alOr` thunk from a `bool` function and whose Rust view called `al_or`
// with no helper defined.
func xarStT11FixOrSrc() any {
	return alCat("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n", "(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> i64)\n", "  (def le ((x a) (y a)) -> bool (or (eqv x y) (< (cmp x y) 0))))\n", "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n", "(def same ((p i64) (q i64)) -> bool (= p q))\n", "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (or (same 7 7) (same 1 2))))\n", "(def b2i ((b bool)) -> i64 (if b 1 0))\n", "(def drive () -> i64 (+ (b2i (le 1 2)) (* 10 (b2i (le 2 2))) (* 100 (b2i (le 3 2)))))\n")
}

// Self-test case 48 (check 51): Wave-T11 adversarial review finding Tools-H6. A trait default and a
// parameterized impl whose bodies are `(or ...)` over non-boolean-headed calls must compile on every
// target: Go returns a native `bool` (never the `any`-typed `alOr` thunk) and the Rust preamble
// defines the `al_or` its default-method and parameterized-impl bodies call.
// !caps: (!io !fs !exec)
func xarStT11FixOrDefaults(td any) any {
	src := xarStT11FixOrSrc()
	py := xarStT11R(src, "py")
	js := xarStT11R(src, "js")
	ts := xarStT11R(src, "ts")
	go_ := xarStT11R(src, "go")
	rs := xarStT11R(src, "rust")
	erl := xarStT11R(src, "erl")
	cpp := xarStT11R(src, "cpp")
	okPy := xarStRunPy(td, "t11fix-or-py", py, "print(drive())", "11")
	okJs := xarStRunJs(td, "t11fix-or-js", js, "console.log(String(drive()));", "11")
	okTs := xarStRunTs(td, "t11fix-or-ts", ts, "console.log(String(drive()));", "11")
	okErl := xarStRunErl(td, "t11fix-or-erl", erl, "alien_mod:drive()", "11")
	okCpp := xarStRunCppOne(
		td,
		"t11fix_or_cpp",
		cpp,
		"#include <iostream>\nint main() { std::cout << drive() << \"\\n\"; return 0; }",
		"11",
	)
	okGo := xarStGoBuild(td, "t11fixor", go_)
	okRs := xarStRunRust(td, "t11fix_or", rs, "fn main() { println!(\"{}\", drive()); }\n", "11")
	txt := alAnd(
		xarStMChk(
			go_,
			_has(
				"func ordDefaultLe[A any](x A, y A) bool {\n\treturn (alTruthy(eqv(x, y)) || (cmp(x, y) < 0))",
				"func eqListAEqv[A any](x []A, y []A) bool {\n\treturn (alTruthy(same(7, 7)) || alTruthy(same(1, 2)))",
			),
			_no("alOr(", "alAnd("),
		),
		func() any {
			return alAnd(
				xarStMChk(
					rs,
					_has(
						"fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } }",
						"pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; }",
						"        al_or(Self::eqv(x.clone(), y.clone()), || (Self::cmp(x.clone(), y.clone()) < 0))",
						"        al_or(same(7, 7), || same(1, 2))",
					),
					_no("pub fn al_or"),
				),
				func() any {
					return alAnd(
						xarStMChk(
							py,
							_has(
								"def al_or(a, b): return a if al_truthy(a) else b()",
								"    return al_or(eqv(x, y), lambda: al_bool((cmp(x, y) < 0)))",
								"    return al_or(same(7, 7), lambda: same(1, 2))",
							),
							_no(":alien"),
						),
						func() any {
							return alAnd(
								xarStMChk(
									js,
									_has(
										"const al_or = (a, b) => (al_truthy(a) ? a : b());",
										"  return al_or(same(7n, 7n), () => same(1n, 2n));",
									),
									_no(":alien"),
								),
								func() any {
									return alAnd(
										xarStMChk(
											ts,
											_has(
												"const al_or = (a: any, b: any) => (al_truthy(a) ? a : b());",
												"  return al_or(same(7n, 7n), () => same(1n, 2n));",
											),
											_no(":alien"),
										),
										func() any {
											return alAnd(
												xarStMChk(erl, _has("ord_default_le(X, Y) ->\n    case eqv(X, Y) of"), _no(":alien")),
												func() any {
													return xarStMChk(
														cpp,
														_has("[[nodiscard]] bool ord_default_le(A x, A y) {\n  return (al_truthy(eqv(x, y)) || (cmp(x, y) < int64_t{0}));"),
														_no(":alien"),
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	ok := alAnd(
		okPy,
		func() any {
			return alAnd(
				okJs,
				func() any {
					return alAnd(
						okTs,
						func() any {
							return alAnd(
								okErl,
								func() any {
									return alAnd(
										okCpp,
										func() any {
											return alAnd(okGo, func() any { return alAnd(okRs, func() any { return txt }) })
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStReport(
		"t11-fix-or-defaults",
		ok,
		func() any {
			if alTruthy(ok) {
				return "trait default and parameterized impl bodies using (or ...) compile and run on all 7 targets: py/js/ts/erl/c++20/rust run=11, go build+vet with native bool ||, rust preamble defines al_or"
			} else {
				return alCat("or:", xarStMFlags(
					"py"(okPy),
					"js"(okJs),
					"ts"(okTs),
					"erl"(okErl),
					"cpp"(okCpp),
					"go"(okGo),
					"rs"(okRs),
					"txt"(txt),
				))
			}
		}(),
	)
}

// Dispatch one numbered self-test case (1..48) in an isolated temp directory for `--st-case` worker subprocesses.
// !caps: (!io !fs !exec !try)
func xarStRunOne(idx any, td any) any {
	__xar_case_k := idx
	switch __xar_case_k {
	case 1:
		return xarStSynthetic(td)
	case 2:
		return xarStEffectsPureByDefault(td)
	case 3:
		return xarStMiniAlien(td)
	case 4:
		return xarStTypedHints(td)
	case 5:
		return xarStCompact()
	case 6:
		return xarStContracts(td)
	case 7:
		return xarStAdtAndDecreases(td)
	case 8:
		return xarStSecurityFixes(td)
	case 9:
		return xarStSprint234(td)
	case 10:
		return xarStFidelity(td)
	case 11:
		return xarStCompactFidelity()
	case 12:
		return xarStModScopeAndRefinements(td)
	case 13:
		return xarStBytesCase(td)
	case 14:
		return xarStShadowing(td)
	case 15:
		return xarStFloatLiterals(td)
	case 16:
		return xarStReaderParity(td)
	case 17:
		return xarStFix3(td)
	case 18:
		return xarStThreadLast(td)
	case 19:
		return xarStJsInts(td)
	case 20:
		return xarStSymCase(td)
	case 21:
		return xarStDocblocks(td)
	case 22:
		return xarStGo(td)
	case 23:
		return xarStErl(td)
	case 24:
		return xarStR410Match(td)
	case 25:
		return xarStR411Sem(td)
	case 26:
		return xarStRevParity(td)
	case 27:
		return xarStSol5Compact()
	case 28:
		return xarStContainersAndHelpers(td)
	case 29:
		return xarStWave2Typing(td)
	case 30:
		return xarStSol1ShebangEof(td)
	case 31:
		return xarStNeonN23N24N25(td)
	case 32:
		return xarStElseOrPatterns(td)
	case 33:
		return xarStT7TypesAllLangs(td)
	case 34:
		return xarStReadableMultiline(td)
	case 35:
		return xarStNeonR1R17(td)
	case 36:
		return xarStNeonAdv12(td)
	case 37:
		return xarStW8BugRender(td)
	case 38:
		return xarStCpp(td)
	case 39:
		return xarStT9aTypesAllLangs(td)
	case 40:
		return xarStT9aFixes(td)
	case 41:
		return xarStCppRegress(td)
	case 42:
		return xarStT9bTypesAllLangs(td)
	case 43:
		return xarStT9cTraitsAllLangs(td)
	case 44:
		return xarStW10RenderGaps(td)
	case 45:
		return xarStT10MultiImplTraits(td)
	case 46:
		return xarStT11IntNumTraitsV2(td)
	case 47:
		return xarStT11FixModTraitScope(td)
	case 48:
		return xarStT11FixOrDefaults(td)
	default:
		return nil
	}
}

// Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator.
// !caps: (!actors !fs !exec !try)
func xarStWorker(parent any, selfExe any, td any) any {
	idx := recv()
	if (idx == nil) {
		return nil
	} else {
		subd := alCat(td, "/c_", alStr(idx))
		_mk := sysMkdir(subd)
		tr := xaTry(
			func() any {
				return sysExec([]any{selfExe, "--st-case", alStr(idx), subd}, "")
			},
		)
		res := func() any { if (vecp(tr) && alEq(alAt(tr, 0), alSym("ok"))) { return alAt(tr, 1) }; return []any{-1, "", alCat("self-test worker exception: ", alStr(alAt(tr, 1)))} }()
		send(parent, []any{alSym("ok"), self(), idx, alHead(res), alHead(alTail(res)), nth(2, res)})
		return xarStWorker(parent, selfExe, td)
	}
}

// Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases.
// !caps: (!actors !fs !exec !try)
func xarStSpawnWorkers(parent any, selfExe any, td any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(xarStWorker, []any{parent, selfExe, td})
		monitor(pid)
		return xarStSpawnWorkers(parent, selfExe, td, alWrap((n - 1)), alCons(pid, acc))
	}
}

// Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments.
// !caps: !actors
func xarStDispatchInit(pids any, jobs any, pend any, active any) any {
	if (pids == nil) {
		return alValues(jobs, pend, active)
	} else if (jobs == nil) {
		send(alHead(pids), nil)
		return xarStDispatchInit(alTail(pids), nil, pend, active)
	} else {
		send(alHead(pids), alHead(jobs))
		return xarStDispatchInit(
			alTail(pids),
			alTail(jobs),
			alWrap((pend + 1)),
			alPut(active, alHead(pids), alHead(jobs)),
		)
	}
}

// Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages.
// !caps: !actors
func xarStPoolLoop(rem any, pend any, alive any, rmap any, active any) any {
	if ((pend <= 0) && (alive <= 0)) {
		return rmap
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("down"))) {
			wpid := nth(1, msg)
			cur := alGet(active, wpid)
			nalive := alWrap((alive - 1))
			if (cur == nil) {
				return xarStPoolLoop(rem, pend, nalive, rmap, active)
			} else {
				return xarStPoolLoop(
					rem,
					alWrap((pend - 1)),
					nalive,
					alPut(rmap, cur, []any{alSym("ok"), nil, cur, -1, "", alCat("[FAIL] self-test case ", alStr(cur), " crashed")}),
					alDel(active, wpid),
				)
			}
		} else if (vecp(msg) && (alLen(msg) == 6) && alEq(alAt(msg, 0), alSym("ok"))) {
			wpid := alAt(msg, 1)
			idx := alAt(msg, 2)
			nmap := alPut(rmap, idx, msg)
			nact := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
			if (rem == nil) {
				send(wpid, nil)
				return xarStPoolLoop(nil, alWrap((pend - 1)), alive, nmap, nact)
			} else {
				send(wpid, alHead(rem))
				return xarStPoolLoop(alTail(rem), pend, alive, nmap, alPut(nact, wpid, alHead(rem)))
			}
		} else {
			return xarStPoolLoop(rem, pend, alive, rmap, active)
		}
	}
}

// Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines.
func xarStripNl1(s string) string {
	n := alLen(s)
	if ((n > 0) && (alAt(s, alWrap((n - 1))) == 10)) {
		return alSub(s, 0, alWrap((n - 1)))
	} else {
		return s
	}
}

// Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status.
// !caps: (!io !fs)
func xarStCollect(i any, n any, td any, rmap any, allOk any, nskip any) (any, any) {
	if (i > n) {
		return allOk, nskip
	} else {
		m := alGet(rmap, i)
		subd := alCat(td, "/c_", alStr(i))
		skp := xarSkipCount(subd)
		if (m == nil) {
			print(alCat("[FAIL] self-test case ", alStr(i), " missing result"))
			return xarStCollect(alWrap((i + 1)), n, td, rmap, nil, alWrap((nskip + skp)))
		} else {
			rc := alAt(m, 3)
			out := alAt(m, 4)
			err := alAt(m, 5)
			if (alLen(out) > 0) {
				print(xarStripNl1(out))
			}
			if (alLen(err) > 0) {
				print(xarStripNl1(err))
			}
			if ((!(rc == 0)) && (alLen(out) == 0) && (alLen(err) == 0)) {
				print(alCat("[FAIL] self-test case ", alStr(i), " exited rc=", alStr(rc)))
			}
			return xarStCollect(
				alWrap((i + 1)),
				n,
				td,
				rmap,
				alAnd(allOk, func() any { return (rc == 0) }),
				alWrap((nskip + skp)),
			)
		}
	}
}

// Orchestrate all 48 built-in `--self-test` cases (51 reported checks), report optional-tool skip counts and elapsed
// time, clean up the temp dir, and return exit code 0 or 1.
// !caps: (!io !fs !exec !actors !try)
func xarRunSelfTest() any {
	td := xarMakeTempDir()
	if (td == nil) {
		xarPreflight()
		xarStReport("mktemp-dir", nil, "failed to create private temp dir")
		return 1
	} else {
		_pf := xarPreflightTd(td)
		t0 := sysTimeNs()
		argv0 := alHead(sysArgv())
		selfExe := func() any { if (stringp(argv0) && (stringFind(argv0, "/", 0) >= 0)) { return argv0 }; return "/proc/self/exe" }()
		order := []any{
			15,
			46,
			45,
			41,
			40,
			42,
			43,
			44,
			38,
			39,
			37,
			35,
			36,
			48,
			47,
			32,
			33,
			34,
			6,
			10,
			12,
			16,
			21,
			22,
			28,
			29,
			30,
			31,
			3,
			2,
			20,
			14,
			8,
			9,
			4,
			19,
			1,
			7,
			13,
			17,
			18,
			23,
			24,
			25,
			26,
			27,
			5,
			11,
		}
		pids := xarStSpawnWorkers(self(), selfExe, td, 6, nil)
		rem, pend, active := xarStDispatchInit(pids, order, 0, map[any]any{})
		rmap := xarStPoolLoop(rem, pend, 6, map[any]any{}, active)
		allOk, nskip := xarStCollect(1, 48, td, rmap, true, 0)
		ms := xarFormatMs((sysTimeNs() - t0))
		print(alCat("SUMMARY: ", func() any { if alTruthy(allOk) { return "all checks PASS" }; return "FAIL present" }(), "; SKIP=", alStr(nskip), " optional-tool checks skipped (not counted as PASS)"))
		xarRmTempDir(td)
		print(alCat("SELF-TEST ", func() any { if alTruthy(allOk) { return "ALL PASSED" }; return "FAILED" }(), " in ", ms, " ms"))
		if alTruthy(allOk) {
			return 0
		} else {
			return 1
		}
	}
}

