// [Alien pure view (go) | 108 fns, 0 structs | 49 effectful]
// effects: sys-exec=22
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }

// Short-circuiting Result binder: (t . val) binds val; (nil . err) returns early.
// macro
func xarLetOk(bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alSym("res#"), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xar-let-ok"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Result binder invoking custom error handler (evar ebody) on (nil . err).
// macro
func xarLetOkWith(errSpec any, bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		evar := alHead(errSpec)
		ebody := alHead(alTail(errSpec))
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("null"), alList(alSym("car"), alSym("res#"))), alList(alSym("let"), alList(alList(alUnquote(evar), alList(alSym("cdr"), alSym("res#")))), alUnquote(ebody)), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xar-let-ok-with"), alUnquote(errSpec), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Tagged-error binder invoking custom error handler (evar ebody) on ('err . msg).
// macro
func xarLetErrWith(errSpec any, bnds any, body ...any) any {
	if (bnds == nil) {
		if (alTail(body) == nil) {
			return alHead(body)
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
		}
	} else {
		b := alHead(bnds)
		evar := alHead(errSpec)
		ebody := alHead(alTail(errSpec))
		return alQuasiquote(alList(alSym("let"), alList(alList(alSym("res#"), alUnquote(nth(1, b)))), alList(alSym("if"), alList(alSym("eq"), alList(alSym("car"), alSym("res#")), alList(alSym("quote"), alSym("err"))), alList(alSym("let"), alList(alList(alUnquote(evar), alList(alSym("cdr"), alSym("res#")))), alUnquote(ebody)), alList(alSym("let"), alList(alList(alUnquote(alHead(b)), alList(alSym("cdr"), alSym("res#")))), alList(alSym("xar-let-err-with"), alUnquote(errSpec), alUnquote(alTail(bnds)), alUnquoteSplice(body))))))
	}
}

// Write non-empty text to stdout without duplicating a trailing newline.
// !caps: !io
func xarWriteStdout(s any) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (alAt(s, -1) == 10) {
		return print(alSub(s, 0, alWrap((n - 1))))
	} else {
		return print(s)
	}
}

// Write non-empty text to fd 2 via print-err without duplicating a trailing newline.
// !caps: !io
func xarPrintErrRaw(s any, n any) any {
	if (alAt(s, -1) == 10) {
		return printErr(alSub(s, 0, alWrap((n - 1))))
	} else {
		return printErr(s)
	}
}

// Write non-empty text to stderr when /dev/stderr exists, falling back to stdout otherwise.
// !caps: (!io !fs-ro)
func xarWriteStderr(s any) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if (!(sysStat("/dev/stderr") == nil)) {
		return xarPrintErrRaw(s, n)
	} else {
		return xarWriteStdout(s)
	}
}

// Relay captured child stdout and stderr faithfully without adding spurious blank lines.
// !caps: (!io !fs-ro)
func xarForwardIo(out any, err any) any {
	xarWriteStdout(out)
	xarWriteStderr(err)
	return nil
}

// Convert negative signal exit codes from sys-exec into standard POSIX 128+sig status codes.
func xarNormRc(rc any) any {
	if (rc < 0) {
		return alWrap((128 + alWrap((0 - rc))))
	} else {
		return rc
	}
}

// Print an alien-run error line to stderr and return the requested process exit code.
// !caps: (!io !fs-ro)
func xarErr(msg any, code any) any {
	xarWriteStderr(alCat("alien-run: error: ", msg, "\n"))
	return code
}

// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte.
func xarHexNibble(v any) any {
	if (v < 10) {
		return bytesByte(alWrap((48 + v)))
	} else {
		return bytesByte(alWrap((87 + v)))
	}
}

// Tail-recursively convert a raw byte string into a lowercase hexadecimal string.
func xarBytesToHexLoop(b any, i any, n any, acc any) any {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(b, i)
		return xarBytesToHexLoop(b, alWrap((i + 1)), n, alCons(xarHexNibble((c & 15)), alCons(xarHexNibble(((c >> 4) & 15)), acc)))
	}
}

// Compute the lowercase 64-character hexadecimal SHA-256 digest of a byte string using builtin sha256.
func xarSha256Hex(s any) any {
	raw := sha256(s)
	return xarBytesToHexLoop(raw, 0, alLen(raw), nil)
}

// Test whether an ASCII byte code is a lowercase hexadecimal digit ('0'-'9' or 'a'-'f').
func xarHexCharP(c any) any {
	return (((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 102)))
}

// Tail-recursively verify that every byte of a string is lowercase hexadecimal.
func xarHex64Loop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(xarHexCharP(alAt(s, i))) {
		return xarHex64Loop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Validate that a string is a well-formed 64-character lowercase hexadecimal SHA-256 digest.
func xarHex64P(s any) any {
	return alAnd(stringp(s), func() any { return alAnd((alLen(s) == 64), func() any { return xarHex64Loop(s, 0, 64) }) })
}

// Identify unsafe ASCII control bytes (NUL..US including CR/LF/TAB, plus DEL) rejected in paths and flags.
func xarBadCtrlByteP(cc any) any {
	return ((cc < 32) || (cc == 127))
}

// Tail-recursively scan a string for disallowed ASCII control bytes.
func xarHasBadCtrlLoop(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xarBadCtrlByteP(alAt(s, i))) {
		return true
	} else {
		return xarHasBadCtrlLoop(s, alWrap((i + 1)), n)
	}
}

// Return true if a string contains any unsafe control byte.
func xarHasBadCtrlP(s any) any {
	if (s == nil) {
		return nil
	} else {
		return xarHasBadCtrlLoop(s, 0, alLen(s))
	}
}

// Strip at most one trailing LF byte without altering leading or trailing spaces in filenames.
func xarStripOneNl(s any) any {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		if ((n > 0) && (alAt(s, alWrap((n - 1))) == 10)) {
			return alSub(s, 0, alWrap((n - 1)))
		} else {
			return s
		}
	}
}

// Tail-recursively check that every byte in a string is an ASCII decimal digit ('0'-'9').
func xarUintStrLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if ((alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xarUintStrLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Validate that a string is a non-empty unsigned ASCII decimal integer.
func xarUintStrP(s any) any {
	return alAnd(stringp(s), func() any { return alAnd((alLen(s) > 0), func() any { return xarUintStrLoop(s, 0, alLen(s)) }) })
}

// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
func xarWsByteP(cc any) any {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Advance past leading ASCII whitespace to find the first non-blank index.
func xarTrimLeft(s any, i any, n any) any {
	if (i >= n) {
		return i
	} else if alTruthy(xarWsByteP(alAt(s, i))) {
		return xarTrimLeft(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
func xarTrimRight(s any, lo any, hi any) any {
	if (hi <= lo) {
		return lo
	} else if alTruthy(xarWsByteP(alAt(s, alWrap((hi - 1))))) {
		return xarTrimRight(s, lo, alWrap((hi - 1)))
	} else {
		return hi
	}
}

// Strip leading and trailing ASCII whitespace, returning empty string for nil.
func xarTrim(s any) any {
	if (s == nil) {
		return ""
	} else {
		n := alLen(s)
		lo := xarTrimLeft(s, 0, n)
		hi := xarTrimRight(s, lo, n)
		return alSub(s, lo, hi)
	}
}

// Scan backward to find the last '/' separator in a path, or -1 if none.
func xarLastSlash(s any, i any) any {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 47) {
		return i
	} else {
		return xarLastSlash(s, alWrap((i - 1)))
	}
}

// Strip trailing slashes from a POSIX path while preserving root "/".
func xarStripTrailingSlashes(path any, hi any) any {
	if ((hi > 1) && (alAt(path, alWrap((hi - 1))) == 47)) {
		return xarStripTrailingSlashes(path, alWrap((hi - 1)))
	} else {
		return alSub(path, 0, hi)
	}
}

// Return the parent directory portion of a POSIX path.
func xarDirname(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return "."
	} else {
		clean := xarStripTrailingSlashes(path, alLen(path))
		n := alLen(clean)
		idx := xarLastSlash(clean, alWrap((n - 1)))
		if (idx < 0) {
			return "."
		} else if (idx == 0) {
			return "/"
		} else {
			return alSub(clean, 0, idx)
		}
	}
}

// Return the final path component of a POSIX path after stripping trailing slashes.
func xarBasename(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return ""
	} else {
		clean := xarStripTrailingSlashes(path, alLen(path))
		n := alLen(clean)
		idx := xarLastSlash(clean, alWrap((n - 1)))
		if (idx < 0) {
			return clean
		} else {
			return alSub(clean, alWrap((idx + 1)), n)
		}
	}
}

// Join a directory and child entry name with a single slash separator.
func xarPathJoin(dir any, name any) any {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, -1) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Check whether a path is non-empty and starts with '/'.
func xarAbsPathP(p any) any {
	return ((!(p == nil)) && (alLen(p) > 0) && (alAt(p, 0) == 47))
}

// Prefix a bare filename with "./" so execve and downstream tools never mistake it for a PATH lookup or flag.
func xarExplicitPath(p any) any {
	if ((p == nil) || (alLen(p) == 0) || (xarLastSlash(p, alWrap((alLen(p) - 1))) >= 0)) {
		return p
	} else {
		return alCat("./", p)
	}
}

// Test whether a CLI token begins with '-'.
func xarStartsWithDashP(s any) any {
	return ((!(s == nil)) && (alLen(s) > 0) && (alAt(s, 0) == 45))
}

// Compare needle bytes against haystack starting at pos.
func xarMatchAtLoop(hay any, pos any, needle any, j any, nlen any) any {
	if (j >= nlen) {
		return true
	} else if (alAt(hay, alWrap((pos + j))) == alAt(needle, j)) {
		return xarMatchAtLoop(hay, pos, needle, alWrap((j + 1)), nlen)
	} else {
		return nil
	}
}

// Linearly scan haystack positions for the first occurrence of needle.
func xarStrFindLoop(hay any, pos any, maxpos any, needle any, nlen any) any {
	if (pos > maxpos) {
		return -1
	} else if alTruthy(xarMatchAtLoop(hay, pos, needle, 0, nlen)) {
		return pos
	} else {
		return xarStrFindLoop(hay, alWrap((pos + 1)), maxpos, needle, nlen)
	}
}

// Return true if needle occurs anywhere inside haystack.
func xarStrContainsP(hay any, needle any) any {
	if ((hay == nil) || (needle == nil)) {
		return nil
	} else {
		hlen := alLen(hay)
		nlen := alLen(needle)
		if (nlen == 0) {
			return true
		} else if (nlen > hlen) {
			return nil
		} else {
			return (xarStrFindLoop(hay, 0, alWrap((hlen - nlen)), needle, nlen) >= 0)
		}
	}
}

// Test string list membership by structural equality.
func xarStrListContainsP(xs any, target any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), target) {
		return true
	} else {
		return xarStrListContainsP(alTail(xs), target)
	}
}

// Format a nanosecond duration as milliseconds rounded to one decimal place.
func xarFormatMs(dtNs any) any {
	safeDt := func() any { if (dtNs < 0) { return 0 }; return dtNs }()
	tenths := alDiv((safeDt + 50000), 100000)
	whole := alDiv(tenths, 10)
	frac := alMod(tenths, 10)
	return alCat(alStr(whole), ".", alStr(frac))
}

// Lowercase the first character of a parse-lisp error message for consistent formatting.
func xarLcFirst(msg any) any {
	if (stringp(msg) && (alLen(msg) > 0)) {
		return alCat(stringDowncase(alSub(msg, 0, 1)), alSub(msg, 1, alLen(msg)))
	} else {
		return msg
	}
}

// Check via sys-stat that a path exists and is a regular file (S_IFREG).
// !caps: !fs-ro
func xarRegularFileP(path any) any {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && ((nth(2, st) & 61440) == 32768))
}

// Check via sys-stat that a path exists and is a directory.
// !caps: !fs-ro
func xarDirP(path any) any {
	st := sysStat(path)
	return ((!(st == nil)) && (!(nth(3, st) == nil)))
}

// Check via sys-stat that a non-directory path has at least one execute permission bit.
// !caps: !fs-ro
func xarExecutableP(path any) any {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Verify via shell test -x that the current user actually has execute permission on path.
// !caps: !exec
func xarExecOkP(path any) any {
	return (nth(0, sysExec([]any{"/bin/sh", "-c", "[ -x \"$1\" ]", "_", path}, "")) == 0)
}

// Walk every prefix component of a path (expanding logical $PWD for relative paths) and return the first symlink found.
// !caps: !exec
func xarPathSymlinkHit(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return nil
	} else if alTruthy(xarHasBadCtrlP(path)) {
		return path
	} else {
		shCmd := alCat("PATH=/usr/bin:/bin; p=\"$1\"; ", "while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "[ -n \"$p\" ] || exit 0; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "[ -n \"$seg\" ] || continue; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; ", "done; exit 0")
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", path}, "")
		if (nth(0, ex) == 2) {
			return nth(1, ex)
		} else {
			return nil
		}
	}
}

// Resolve canonical absolute path via readlink -f, stripping only the single trailing newline.
// !caps: !exec
func xarRealpath(path any) any {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xarHasBadCtrlP(path))) {
		return nil
	} else {
		ex := sysExec([]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f -- \"$1\" 2>/dev/null", "_", path}, "")
		out := xarStripOneNl(nth(1, ex))
		if ((nth(0, ex) == 0) && alTruthy(xarAbsPathP(out))) {
			return out
		} else {
			return nil
		}
	}
}

// Return the canonical absolute path of the running executable via /proc/$PPID/exe, falling back to argv0.
// !caps: !exec
func xarRealSelfExe(argv0 any) any {
	ex := sysExec([]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; readlink -f \"/proc/$PPID/exe\" 2>/dev/null"}, "")
	out := xarStripOneNl(nth(1, ex))
	if ((nth(0, ex) == 0) && (alLen(out) > 1) && alTruthy(xarAbsPathP(out))) {
		return out
	} else if alTruthy(xarAbsPathP(argv0)) {
		return argv0
	} else {
		return ""
	}
}

// Return the canonical directory containing the running executable, or "" when unknown.
// !caps: !exec
func xarRealSelfDir(argv0 any) any {
	exe := xarRealSelfExe(argv0)
	if alTruthy(xarAbsPathP(exe)) {
		return xarDirname(exe)
	} else {
		return ""
	}
}

// Resolve a binary name on PATH, accepting only absolute executable hits to prevent CWD hijacking.
// !caps: (!fs-ro !exec)
func xarWhich(name any) any {
	ex := sysExec([]any{"/bin/sh", "-c", "p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) [ -x \"$p\" ] && printf %s \"$p\" ;; esac", "_", name}, "")
	rc := nth(0, ex)
	out := xarStripOneNl(nth(1, ex))
	if ((rc == 0) && alTruthy(xarAbsPathP(out)) && alTruthy(xarRegularFileP(out)) && alTruthy(xarExecutableP(out))) {
		return out
	} else {
		return nil
	}
}

// Join candidate binary names onto an absolute directory path for sibling probing.
func xarJoinAbsAll(dir any, names any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		p := func() any { if alTruthy(xarAbsPathP(dir)) { return xarPathJoin(dir, alHead(names)) }; return "" }()
		return xarJoinAbsAll(dir, alTail(names), alCons(p, acc))
	}
}

// Return the first regular, executable path from a candidate list, canonicalizing relative hits.
// !caps: (!fs-ro !exec)
func xarProbeExec(paths any) any {
	if (paths == nil) {
		return nil
	} else {
		p := alHead(paths)
		if ((!(p == nil)) && (alLen(p) > 0) && alTruthy(xarRegularFileP(p)) && alTruthy(xarExecutableP(p)) && alTruthy(xarExecOkP(p))) {
			rp := xarRealpath(p)
			if (!(rp == nil)) {
				return rp
			} else {
				return p
			}
		} else {
			return xarProbeExec(alTail(paths))
		}
	}
}

// Search candidate binary names on trusted PATH and return the first hit.
// !caps: (!fs-ro !exec)
func xarWhichFirst(names any) any {
	if (names == nil) {
		return nil
	} else {
		hit := xarWhich(alHead(names))
		if (!(hit == nil)) {
			return hit
		} else {
			return xarWhichFirst(alTail(names))
		}
	}
}

// Resolve an explicit or auto-discovered helper binary (sibling of self, build/ fallback, or trusted PATH).
// !caps: (!fs-ro !exec)
func xarResolveTool(explicit any, selfDir any, names any, relFallbacks any, label any, flag any) any {
	if (!(explicit == nil)) {
		if ((alLen(explicit) == 0) || alTruthy(xarHasBadCtrlP(explicit))) {
			return alCons(nil, alCat(label, " binary path is invalid"))
		} else {
			ep := xarExplicitPath(explicit)
			if (!alTruthy(xarRegularFileP(ep))) {
				return alCons(nil, alCat(label, " binary not found: ", explicit))
			} else if (!(alTruthy(xarExecutableP(ep)) && alTruthy(xarExecOkP(ep)))) {
				return alCons(nil, alCat(label, " binary is not executable: ", explicit))
			} else {
				return alCons(true, ep)
			}
		}
	} else {
		sib := xarProbeExec(xarJoinAbsAll(selfDir, names, nil))
		if (!(sib == nil)) {
			return alCons(true, sib)
		} else {
			rel := xarProbeExec(relFallbacks)
			if (!(rel == nil)) {
				return alCons(true, rel)
			} else {
				wh := xarWhichFirst(names)
				if (!(wh == nil)) {
					return alCons(true, wh)
				} else {
					return alCons(nil, alCat("no native ", alHead(names), " found (pass ", flag, " <path> or run 'make all')"))
				}
			}
		}
	}
}

// Detect the Alien repository root from the runner's build/ parent, CLI's build/ parent, or CWD with Alien markers.
// !caps: (!fs-ro !exec)
func xarDetectRepoRoot(selfDir any, cliPath any) any {
	selfParent := func() any { if (alTruthy(xarAbsPathP(selfDir)) && alEqual(xarBasename(selfDir), "build")) { return xarDirname(selfDir) }; return nil }()
	cliDir := func() any { if alTruthy(xarAbsPathP(cliPath)) { return xarDirname(cliPath) }; return "" }()
	cliParent := func() any { if (alTruthy(xarAbsPathP(cliDir)) && alEqual(xarBasename(cliDir), "build")) { return xarDirname(cliDir) }; return nil }()
	if ((!(selfParent == nil)) && alTruthy(xarDirP(selfParent))) {
		return selfParent
	} else if ((!(cliParent == nil)) && alTruthy(xarDirP(cliParent))) {
		return cliParent
	} else {
		cwd := xarRealpath(".")
		if ((!(cwd == nil)) && (alTruthy(xarRegularFileP(xarPathJoin(cwd, "src/xa_compiler_all.aln"))) || alTruthy(xarRegularFileP(xarPathJoin(cwd, "lib/macros.aln"))))) {
			return cwd
		} else {
			return nil
		}
	}
}

// Validate an explicit --lib-dir or auto-detect <repo>/lib when present and symlink-free.
// !caps: (!fs-ro !exec)
func xarResolveLibDir(explicit any, repoRoot any) any {
	if (!(explicit == nil)) {
		if ((alLen(explicit) == 0) || alTruthy(xarHasBadCtrlP(explicit))) {
			return alCons(nil, alCat("--lib-dir is invalid: ", explicit))
		} else {
			shit := xarPathSymlinkHit(explicit)
			if (!(shit == nil)) {
				return alCons(nil, alCat("Security error: refusing symlinked --lib-dir path: ", shit))
			} else if (!alTruthy(xarDirP(explicit))) {
				return alCons(nil, alCat("--lib-dir is not an existing directory: ", explicit))
			} else {
				return alCons(true, explicit)
			}
		}
	} else if (repoRoot == nil) {
		return alCons(true, nil)
	} else {
		cand := xarPathJoin(repoRoot, "lib")
		if (alTruthy(xarDirP(cand)) && (xarPathSymlinkHit(cand) == nil)) {
			return alCons(true, cand)
		} else {
			return alCons(true, nil)
		}
	}
}

// Create a mode-0700 private temporary directory under $TMPDIR or /tmp.
// !caps: !exec
func xarMktempDir(pfx any) any {
	ex := sysExec([]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", pfx}, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	if ((rc == 0) && (alLen(out) > 0)) {
		return alCons(true, out)
	} else {
		return alCons(nil, "failed to create private temporary directory")
	}
}

// Create a mode-0700 private staging directory inside parent so atomic renames stay on one filesystem.
// !caps: !exec
func xarMktempDirIn(parent any, pfx any) any {
	ex := sysExec([]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; d=$(mktemp -d -- \"${1}/${2}.XXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\"", "_", parent, pfx}, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	if ((rc == 0) && (alLen(out) > 0)) {
		return alCons(true, out)
	} else {
		return alCons(nil, "failed to create staging directory in cache")
	}
}

// Recursively delete a temporary directory created by alien-run.
// !caps: !exec
func xarRmTempDir(dir any) any {
	if ((!(dir == nil)) && (alLen(dir) > 0)) {
		_ = sysExec([]any{"rm", "-rf", "--", dir}, "")
		return nil
	} else {
		return nil
	}
}

// Compute stable stat fingerprints (dev:ino:size:mtime:ctime) for compiler and CLI binaries.
// !caps: !exec
func xarStatFingerprint(compiler any, cli any) any {
	shCmd := alCat("PATH=/usr/bin:/bin; ", "a=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$1\" 2>/dev/null) || exit 1; ", "b=$(stat -Lc '%d:%i:%s:%Y:%Z' -- \"$2\" 2>/dev/null) || exit 1; ", "printf '%s\\n%s' \"$a\" \"$b\"")
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", compiler, cli}, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	if ((rc == 0) && (alLen(out) > 0)) {
		return alCons(true, out)
	} else {
		return alCons(nil, "failed to stat compiler/CLI binaries for cache fingerprint")
	}
}

// Parse Alien source via builtin parse-lisp under xa-try, normalizing errors to (nil . msg).
// !caps: !try
func xarParseLisp(src any) any {
	r := xaTry(func() any {
	return parseLisp(src)
})
	if alEq(alAt(r, 0), alSym("ok")) {
		return alCons(true, alAt(r, 1))
	} else {
		return alCons(nil, xarLcFirst(alAt(r, 1)))
	}
}

// Fold an ASCII uppercase byte (A-Z) to lowercase (a-z).
func xarAsciiTolower(c any) any {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c + 32))
	} else {
		return c
	}
}

// Test whether the 6 bytes at index i spell 'import' case-insensitively.
func xarImportAtP(s any, i any, n any) any {
	return ((alWrap((i + 6)) <= n) && (xarAsciiTolower(alAt(s, i)) == 105) && (xarAsciiTolower(alAt(s, alWrap((i + 1)))) == 109) && (xarAsciiTolower(alAt(s, alWrap((i + 2)))) == 112) && (xarAsciiTolower(alAt(s, alWrap((i + 3)))) == 111) && (xarAsciiTolower(alAt(s, alWrap((i + 4)))) == 114) && (xarAsciiTolower(alAt(s, alWrap((i + 5)))) == 116))
}

// Conservative prescan for any potential import form or '|'/'\' escape that requires full parsing.
func xarMayHaveImportLoop(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xarImportAtP(s, i, n)) {
		return true
	} else if (alAt(s, i) == 124) {
		return true
	} else if (alAt(s, i) == 92) {
		return true
	} else {
		return xarMayHaveImportLoop(s, alWrap((i + 1)), n)
	}
}

// Return true if source text could contain an (import ...) form and needs AST import scanning.
func xarMayHaveImportP(s any) any {
	if (s == nil) {
		return nil
	} else {
		return xarMayHaveImportLoop(s, 0, alLen(s))
	}
}

// Check whether a byte is a valid leading character of a module segment (letter or underscore).
func xarModSegStartP(c any) any {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Check whether a byte is valid inside a module segment (alphanumeric, underscore, or hyphen).
func xarModSegCharP(c any) any {
	return alOr(xarModSegStartP(c), func() any { return (((c >= 48) && (c <= 57)) || (c == 45)) })
}

// Validate dot-separated module segments (at most 8 segments, non-empty, safe identifier charset).
func xarValidModNameLoop(s any, i any, n any, segLen any, segCnt any) any {
	if (i >= n) {
		return ((segLen > 0) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if ((segLen == 0) || (segCnt >= 8)) {
				return nil
			} else {
				return xarValidModNameLoop(s, alWrap((i + 1)), n, 0, alWrap((segCnt + 1)))
			}
		} else if (segLen == 0) {
			if alTruthy(xarModSegStartP(c)) {
				return xarValidModNameLoop(s, alWrap((i + 1)), n, 1, segCnt)
			} else {
				return nil
			}
		} else if alTruthy(xarModSegCharP(c)) {
			return xarValidModNameLoop(s, alWrap((i + 1)), n, alWrap((segLen + 1)), segCnt)
		} else {
			return nil
		}
	}
}

// Enforce safe dotted module name syntax (1..64 bytes) to block path traversal in (import ...).
func xarValidModNameP(name any) any {
	if ((name == nil) || (!stringp(name))) {
		return nil
	} else {
		n := alLen(name)
		if ((n == 0) || (n > 64)) {
			return nil
		} else {
			return xarValidModNameLoop(name, 0, n, 0, 1)
		}
	}
}

// Tail-recursively split a validated dotted module name on '.' into relative path segments.
func xarSplitModSegsLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return reverse(alCons(alSub(s, start, n), acc))
	} else if (alAt(s, i) == 46) {
		return xarSplitModSegsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(alSub(s, start, i), acc))
	} else {
		return xarSplitModSegsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Split a module name like 'exp.sh' into relative directory and filename segments.
func xarSplitModSegs(name any) any {
	return xarSplitModSegsLoop(name, 0, alLen(name), 0, nil)
}

// Convert module path segments into shell arguments, appending '.aln' to the leaf filename.
func xarModProbeArgsLoop(segs any, acc any) any {
	if (segs == nil) {
		return reverse(acc)
	} else if (alTail(segs) == nil) {
		return reverse(alCons(alCat(alHead(segs), ".aln"), acc))
	} else {
		return xarModProbeArgsLoop(alTail(segs), alCons(alHead(segs), acc))
	}
}

// Safely probe a module under entry-dir first and optional lib-dir second in one symlink-safe shell check.
// !caps: !exec
func xarProbeModRoots(entryDir any, libDir any, segs any) any {
	if alTruthy(xarHasBadCtrlP(entryDir)) {
		return alCons(alSym("sec"), alCat("Security error: invalid search root: ", entryDir))
	} else if ((!(libDir == nil)) && alTruthy(xarHasBadCtrlP(libDir))) {
		return alCons(alSym("sec"), alCat("Security error: invalid search root: ", libDir))
	} else {
		shCmd := alCat("PATH=/usr/bin:/bin; r1=\"$1\"; r2=\"$2\"; shift 2; ", "probe_one() { ", "r=\"$1\"; shift; ", "while [ \"${#r}\" -gt 1 ]; do case \"$r\" in */) r=\"${r%/}\";; *) break;; esac; done; ", "[ -n \"$r\" ] || return 1; ", "p=\"$r\"; case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "[ -n \"$seg\" ] || continue; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; ", "done; ", "cur=\"$r\"; if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; ", "while [ \"$#\" -gt 1 ]; do ", "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; ", "if [ ! -e \"$cur\" ] || [ ! -d \"$cur\" ]; then return 1; fi; ", "shift; done; ", "case \"$cur\" in */) cur=\"${cur}$1\";; *) cur=\"${cur}/$1\";; esac; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; return 2; fi; ", "if [ ! -e \"$cur\" ]; then return 1; fi; ", "if [ ! -f \"$cur\" ]; then printf '%s' \"$cur\"; return 3; fi; ", "printf '%s' \"$cur\"; return 0; }; ", "probe_one \"$r1\" \"$@\"; rc=$?; ", "if [ \"$rc\" -ne 1 ]; then exit \"$rc\"; fi; ", "if [ -n \"$r2\" ]; then probe_one \"$r2\" \"$@\"; exit $?; fi; ", "exit 1")
		args := xarModProbeArgsLoop(segs, nil)
		cmd := append([]any{"/bin/sh", "-c", shCmd, "_", entryDir, func() any { if (libDir == nil) { return "" }; return libDir }()}, args)
		ex := sysExec(cmd, "")
		rc := nth(0, ex)
		out := nth(1, ex)
		if (rc == 0) {
			return alCons(alSym("ok"), out)
		} else if (rc == 2) {
			return alCons(alSym("sec"), alCat("Security error: refusing symlinked module path: ", out))
		} else if (rc == 3) {
			return alCons(alSym("sec"), alCat("Security error: module path is not a regular file: ", out))
		} else {
			return alCons(alSym("missing"), nil)
		}
	}
}

// Locate an imported module file by probing the script's directory first and --lib-dir second.
// !caps: !exec
func xarFindModFile(modName any, entryDir any, libDir any) any {
	if (!alTruthy(xarValidModNameP(modName))) {
		return alCons(alSym("err"), alCat("Security error: invalid module name: ", modName))
	} else {
		segs := xarSplitModSegs(modName)
		r := xarProbeModRoots(entryDir, libDir, segs)
		if alEq(alHead(r), alSym("ok")) {
			return r
		} else if alEq(alHead(r), alSym("sec")) {
			return alCons(alSym("err"), alTail(r))
		} else if (!(libDir == nil)) {
			return alCons(alSym("err"), alCat("Module error: module '", modName, "' not found in ", entryDir, " or ", libDir))
		} else {
			return alCons(alSym("err"), alCat("Module error: module '", modName, "' not found in ", entryDir))
		}
	}
}

// Format a non-symbol (import ...) argument for error diagnostics.
func xarFormatBadModArg(arg any) any {
	if stringp(arg) {
		return arg
	} else if (arg == nil) {
		return "nil"
	} else if alEq(arg, true) {
		return "t"
	} else if symbolp(arg) {
		return alStr(arg)
	} else {
		return formatSexp(arg)
	}
}

// Validate one (import <sym>) form against module naming rules and self-import cycles, deduplicating imports.
func xarCheckImportForm(form any, curMod any, seenImps any, impsRev any) any {
	if (!pairp(alTail(form))) {
		return alCons(nil, "Security error: invalid module name: ")
	} else {
		arg := alHead(alTail(form))
		if (!symbolp(arg)) {
			return alCons(nil, alCat("Security error: invalid module name: ", xarFormatBadModArg(arg)))
		} else {
			nm := alStr(arg)
			if (!alTruthy(xarValidModNameP(nm))) {
				return alCons(nil, alCat("Security error: invalid module name: ", nm))
			} else if ((!(curMod == nil)) && alEqual(nm, curMod)) {
				return alCons(nil, alCat("Module error: circular import detected: ", curMod, " -> ", curMod))
			} else if alHas(seenImps, nm) {
				return alCons(true, alCons(seenImps, impsRev))
			} else {
				return alCons(true, alCons(alPut(seenImps, nm, true), alCons(nm, impsRev)))
			}
		}
	}
}

// Scan direct child forms inside a (module ...) block to collect its (import ...) declarations.
func xarScanModChildren(forms any, curMod any, seenImps any, impsRev any) any {
	if (!pairp(forms)) {
		return alCons(true, alCons(seenImps, impsRev))
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xarLetOk((ir(xarCheckImportForm(f, curMod, seenImps, impsRev)))(), xarScanModChildren(alTail(forms), curMod, alHead(ir), alTail(ir)))
		} else {
			return xarScanModChildren(alTail(forms), curMod, seenImps, impsRev)
		}
	}
}

// Walk top-level forms of a file to collect inline (module ...) names and deduplicated (import ...) names.
func xarScanAstModsLoop(forms any, inlines any, seenImps any, impsRev any) any {
	if (!pairp(forms)) {
		return alCons(true, []any{inlines, reverse(impsRev)})
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("module"))) {
			mname := func() any { if (pairp(alTail(f)) && symbolp(alHead(alTail(f)))) { return alStr(alHead(alTail(f))) }; return nil }()
			in2 := func() any { if (!(mname == nil)) { return alPut(inlines, mname, true) }; return inlines }()
			return xarLetOk((cr(func() any { if pairp(alTail(f)) { return xarScanModChildren(alTail(alTail(f)), mname, seenImps, impsRev) }; return alCons(true, alCons(seenImps, impsRev)) }()))(), xarScanAstModsLoop(alTail(forms), in2, alHead(cr), alTail(cr)))
		} else if (pairp(f) && alEq(alHead(f), alSym("import"))) {
			return xarLetOk((ir(xarCheckImportForm(f, nil, seenImps, impsRev)))(), xarScanAstModsLoop(alTail(forms), inlines, alHead(ir), alTail(ir)))
		} else {
			return xarScanAstModsLoop(alTail(forms), inlines, seenImps, impsRev)
		}
	}
}

// Extract inline module names and ordered external import names from parsed top-level AST forms.
func xarScanAstModsImports(forms any) any {
	return xarScanAstModsLoop(forms, map[any]any{}, map[any]any{}, nil)
}

// Filter out inline-defined modules from an import list so only external file dependencies remain.
func xarFilterExtImportsLoop(imps any, inlines any, acc any) any {
	if (imps == nil) {
		return reverse(acc)
	} else {
		m := alHead(imps)
		if alHas(inlines, m) {
			return xarFilterExtImportsLoop(alTail(imps), inlines, acc)
		} else {
			return xarFilterExtImportsLoop(alTail(imps), inlines, alCons(m, acc))
		}
	}
}

// Format a circular import chain from the active DFS stack for diagnostics.
func xarFormatCycleLoop(active any, target any, acc any) any {
	if (active == nil) {
		return stringJoin(alCons(target, acc), " -> ")
	} else {
		m := alHead(active)
		if alEqual(m, target) {
			return stringJoin(alCons(m, acc), " -> ")
		} else {
			return xarFormatCycleLoop(alTail(active), target, alCons(m, acc))
		}
	}
}

// Push pending ('visit mod depth) frames onto the explicit iterative DFS stack.
func xarPushVisitFrames(imps any, depth any, stack any) any {
	if (imps == nil) {
		return stack
	} else {
		return xarPushVisitFrames(alTail(imps), depth, alCons([]any{alSym("visit"), alHead(imps), depth}, stack))
	}
}

// Parse an Alien source file and extract its inline module names and import list.
// !caps: !try
func xarScanFileImports(path any, txt any) any {
	return xarLetOkWith(e(alCons(nil, alCat("parse error in ", path, ": ", e))), forms(xarParseLisp(txt))(), xarScanAstModsImports(forms))
}

// Safely read a file under xa-try, converting runtime I/O errors into (nil . msg).
// !caps: (!fs-ro !try)
func xarTryReadFile(path any) any {
	r := xaTry(func() any {
	return readFile(path)
})
	if alEq(alAt(r, 0), alSym("ok")) {
		return alCons(true, alAt(r, 1))
	} else {
		return alCons(nil, alCat("cannot read ", path, ": ", func() any { if stringp(alAt(r, 1)) { return alAt(r, 1) }; return formatSexp(alAt(r, 1)) }()))
	}
}

// Iteratively resolve transitive external (import ...) dependencies in deterministic DFS post-order with cycle/depth/count guards.
// !caps: (!fs-ro !exec !try)
func xarResolveDfsLoop(stack any, visiting any, active any, visited any, cnt any, orderedRev any, entryDir any, libDir any) any {
	if (stack == nil) {
		return alCons(true, reverse(orderedRev))
	} else {
		fr := alHead(stack)
		rem := alTail(stack)
		tag := alHead(fr)
		mname := nth(1, fr)
		if alEq(tag, alSym("finish")) {
			mpath := nth(2, fr)
			mtxt := nth(3, fr)
			return xarResolveDfsLoop(rem, alDel(visiting, mname), alTail(active), alPut(visited, mname, true), cnt, alCons([]any{mname, mpath, mtxt}, orderedRev), entryDir, libDir)
		} else {
			depth := nth(2, fr)
			if alHas(visited, mname) {
				return xarResolveDfsLoop(rem, visiting, active, visited, cnt, orderedRev, entryDir, libDir)
			} else if alHas(visiting, mname) {
				return alCons(nil, alCat("Module error: circular import detected: ", xarFormatCycleLoop(active, mname, []any{mname})))
			} else if (depth > 64) {
				return alCons(nil, "Module error: import recursion depth exceeds limit (64)")
			} else if (cnt >= 256) {
				return alCons(nil, "Module error: resolved module count exceeds limit (256)")
			} else {
				return xarLetErrWith(e(alCons(nil, e)), (mpath(xarFindModFile(mname, entryDir, libDir)))(), xarLetOk(mtxt(xarTryReadFile(mpath))(info(xarScanFileImports(mpath, mtxt))), func() any {
	inlines := alAt(info, 0)
	imps := alAt(info, 1)
	if (!(alHas(inlines, mname))) {
		return alCons(nil, alCat("Module error: file ", mpath, " must declare (module ", mname, " ...)"))
	} else if alTruthy(xarStrListContainsP(imps, mname)) {
		return alCons(nil, alCat("Module error: circular import detected: ", mname, " -> ", mname))
	} else {
		extImps := xarFilterExtImportsLoop(imps, inlines, nil)
		st1 := alCons([]any{alSym("finish"), mname, mpath, mtxt}, rem)
		st2 := xarPushVisitFrames(reverse(extImps), alWrap((depth + 1)), st1)
		return xarResolveDfsLoop(st2, alPut(visiting, mname, true), alCons(mname, active), visited, alWrap((cnt + 1)), orderedRev, entryDir, libDir)
	}
}()))
			}
		}
	}
}

// Read the script source and resolve all transitive imported modules into (t . #(src mods)).
// !caps: (!fs-ro !exec !try)
func xarCollectScriptDeps(scriptPath any, libDir any) any {
	return xarLetOk(src(xarTryReadFile(scriptPath))(), func() any {
	if (!alTruthy(xarMayHaveImportP(src))) {
		return alCons(true, []any{src, nil})
	} else {
		return xarLetOk((info(xarScanFileImports(scriptPath, src)))(), func() any {
	inlines := alAt(info, 0)
	imps := alAt(info, 1)
	extImps := xarFilterExtImportsLoop(imps, inlines, nil)
	if (extImps == nil) {
		return alCons(true, []any{src, nil})
	} else {
		entryDir := xarDirname(scriptPath)
		initSt := xarPushVisitFrames(reverse(extImps), 1, nil)
		return xarLetOk((mods(xarResolveDfsLoop(initSt, map[any]any{}, nil, map[any]any{}, 0, nil, entryDir, libDir)))(), alCons(true, []any{src, mods}))
	}
}())
	}
}())
}

// Append length-framed module name and source byte entries onto the SHA-256 preimage list.
func xarKeyAppendMods(mods any, acc any) any {
	if (mods == nil) {
		return reverse(acc)
	} else {
		m := alHead(mods)
		mname := alAt(m, 0)
		mtxt := alAt(m, 2)
		entry := bytesConcat([]any{"mod:", alStr(alLen(mname)), ":", mname, ":", alStr(alLen(mtxt)), ":", mtxt, "\n"})
		return xarKeyAppendMods(alTail(mods), alCons(entry, acc))
	}
}

// Compute the single SHA-256 hex cache key covering version tag, optimization tier, tool fingerprint, script, and transitive modules.
func xarComputeCacheKey(o2 any, toolFp any, src any, mods any) any {
	tier := func() any { if alTruthy(o2) { return "O2" }; return "O1" }()
	hdr := []any{"alien-run-v1\n", "tier:", alStr(alLen(tier)), ":", tier, "\n", "tools:", alStr(alLen(toolFp)), ":", toolFp, "\n", "script:", alStr(alLen(src)), ":", src, "\n"}
	parts := append(hdr, xarKeyAppendMods(mods, nil))
	return xarSha256Hex(bytesConcat(parts))
}

// Validate or create a mode-0700 user-owned non-symlink cache directory and return its canonical path.
// !caps: !exec
func xarEnsureCacheDir(dir any) any {
	if ((dir == nil) || (alLen(dir) == 0) || alTruthy(xarHasBadCtrlP(dir))) {
		return alCons(nil, "invalid cache directory path")
	} else {
		shCmd := alCat("PATH=/usr/bin:/bin; d=\"$1\"; ", "p=\"$d\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || exit 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "[ -n \"$seg\" ] || continue; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then printf '%s' \"$cur\"; exit 2; fi; ", "done; ", "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; ", "if [ -e \"$d\" ]; then ", "[ -d \"$d\" ] || exit 3; ", "me=$(id -u) || exit 1; ", "ow=$(stat -c '%u' -- \"$d\" 2>/dev/null) || exit 1; ", "[ \"$ow\" = \"$me\" ] || exit 4; ", "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; ", "else ", "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "chmod 00700 -- \"$d\" 2>/dev/null || exit 5; ", "fi; ", "me=$(id -u) || exit 1; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "[ \"$(stat -c '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; ", "readlink -f -- \"$d\"")
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", dir}, "")
		rc := nth(0, ex)
		out := xarStripOneNl(nth(1, ex))
		if ((rc == 0) && alTruthy(xarAbsPathP(out))) {
			return alCons(true, out)
		} else if (rc == 2) {
			return alCons(nil, alCat("Security error: refusing symlinked cache directory: ", func() any { if (alLen(out) > 0) { return out }; return dir }()))
		} else if (rc == 3) {
			return alCons(nil, alCat("cache directory path is not a directory: ", dir))
		} else if (rc == 4) {
			return alCons(nil, alCat("Security error: cache directory not owned by current user: ", dir))
		} else if (rc == 5) {
			return alCons(nil, alCat("Security error: failed to enforce mode 0700 on cache directory: ", dir))
		} else if (rc == 6) {
			return alCons(nil, alCat("failed to create cache directory: ", dir))
		} else {
			return alCons(nil, alCat("failed to validate cache directory: ", dir))
		}
	}
}

// Read $ALIEN_SCRIPT_CACHE from the process environment, returning "" when unset.
// !caps: !exec
func xarGetEnvCache() any {
	ex := sysExec([]any{"/bin/sh", "-c", "printf %s \"${ALIEN_SCRIPT_CACHE:-}\""}, "")
	if (nth(0, ex) == 0) {
		return nth(1, ex)
	} else {
		return ""
	}
}

// Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid>.
// !caps: !exec
func xarDefaultTmpCache() any {
	ex := sysExec([]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\""}, "")
	out := nth(1, ex)
	if ((nth(0, ex) == 0) && (alLen(out) > 0)) {
		return alCons(true, out)
	} else {
		return alCons(nil, "failed to determine default temporary cache directory")
	}
}

// Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
// !caps: !exec
func xarResolveCacheDir(explicit any, repoRoot any) any {
	if (!(explicit == nil)) {
		return xarEnsureCacheDir(explicit)
	} else {
		envC := xarGetEnvCache()
		if (alLen(envC) > 0) {
			return xarEnsureCacheDir(envC)
		} else if (!(repoRoot == nil)) {
			repoC := xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts")
			r := xarEnsureCacheDir(repoC)
			if alTruthy(alHead(r)) {
				return r
			} else if alTruthy(xarStrContainsP(alTail(r), "Security error")) {
				return r
			} else {
				return xarLetOk(tmpC(xarDefaultTmpCache())(), xarEnsureCacheDir(tmpC))
			}
		} else {
			return xarLetOk(tmpC(xarDefaultTmpCache())(), xarEnsureCacheDir(tmpC))
		}
	}
}

// Verify an existing cached binary and its .sha256 sidecar (ownership, non-symlink, executable, exact SHA-256 match).
// !caps: (!fs-ro !exec !try)
func xarCacheCheck(cacheDir any, key any) any {
	entry := xarPathJoin(cacheDir, alCat("script-", key))
	sidecar := alCat(entry, ".sha256")
	shCmd := alCat("PATH=/usr/bin:/bin; me=$(id -u) || exit 1; ", "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(stat -c '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; ", "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(stat -c '%u' -- \"$2\" 2>/dev/null)\" = \"$me\" ] || exit 1; ", "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(stat -c '%u' -- \"$3\" 2>/dev/null)\" = \"$me\" ] || exit 1; exit 0")
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", cacheDir, entry, sidecar}, "")
	if (!(nth(0, ex) == 0)) {
		return nil
	} else {
		sr := xarTryReadFile(sidecar)
		if (alHead(sr) == nil) {
			return nil
		} else {
			want := xarTrim(alTail(sr))
			if (!alTruthy(xarHex64P(want))) {
				return nil
			} else {
				br := xarTryReadFile(entry)
				if (alHead(br) == nil) {
					return nil
				} else if alEqual(want, xarSha256Hex(alTail(br))) {
					return alCons(true, entry)
				} else {
					return nil
				}
			}
		}
	}
}

// Build the argv list for invoking the alien CLI to compile a script to an ELF binary.
func xarBuildAlienCmd(cli any, compiler any, libDir any, o2 any, scriptPath any, outBin any) any {
	p0 := []any{cli, "--compiler", compiler}
	p1 := func() any { if (!(libDir == nil)) { return append(p0, []any{"--lib-dir", libDir}) }; return p0 }()
	p2 := func() any { if alTruthy(o2) { return append(p1, []any{"-O2"}) }; return p1 }()
	safeScript := func() any { if (alTruthy(xarStartsWithDashP(scriptPath)) && (xarLastSlash(scriptPath, alWrap((alLen(scriptPath) - 1))) < 0)) { return alCat("./", scriptPath) }; return scriptPath }()
	return append(p2, []any{"--file", safeScript, "--bin", outBin})
}

// Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
// !caps: !exec
func xarCompileToBin(cli any, compiler any, libDir any, o2 any, scriptPath any, outBin any) any {
	cmd := xarBuildAlienCmd(cli, compiler, libDir, o2, scriptPath, outBin)
	ex := sysExec(cmd, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	if (rc == 0) {
		return []any{alSym("ok"), nil}
	} else {
		return []any{alSym("err"), xarNormRc(rc), out, err}
	}
}

// Compile script into a private staging directory inside cache-dir and atomically publish sidecar before binary.
// !caps: (!fs !exec !try)
func xarCacheCompileStore(cacheDir any, key any, cli any, compiler any, libDir any, o2 any, scriptPath any) any {
	return xarLetOkWith(e([]any{alSym("sys-err"), e}), (stageDir(xarMktempDirIn(cacheDir, ".tmp.stage")))(), func() any {
	stagedBin := xarPathJoin(stageDir, "script")
	stagedSha := xarPathJoin(stageDir, "script.sha256")
	entry := xarPathJoin(cacheDir, alCat("script-", key))
	sidecar := alCat(entry, ".sha256")
	cres := xarCompileToBin(cli, compiler, libDir, o2, scriptPath, stagedBin)
	if (!(alEq(alAt(cres, 0), alSym("ok")))) {
		xarRmTempDir(stageDir)
		return cres
	} else if (!alTruthy(xarRegularFileP(stagedBin))) {
		xarRmTempDir(stageDir)
		return []any{alSym("sys-err"), "compiler succeeded but produced no binary"}
	} else {
		chm := sysExec([]any{"chmod", "00755", "--", stagedBin}, "")
		if (!(nth(0, chm) == 0)) {
			xarRmTempDir(stageDir)
			return []any{alSym("sys-err"), "failed to chmod 755 staged script binary"}
		} else {
			br := xarTryReadFile(stagedBin)
			if (alHead(br) == nil) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), alTail(br)}
			} else {
				bsha := xarSha256Hex(alTail(br))
				wr := xaTry(func() any {
	return bytesWriteFile(alCat(bsha, "\n"), stagedSha, 384)
})
				if (!(alEq(alAt(wr, 0), alSym("ok")))) {
					xarRmTempDir(stageDir)
					return []any{alSym("sys-err"), "failed to write cache sha256 sidecar"}
				} else if (!(alTruthy(sysRename(stagedSha, sidecar)))) {
					xarRmTempDir(stageDir)
					return []any{alSym("sys-err"), "failed to publish cache sha256 sidecar"}
				} else if (!(alTruthy(sysRename(stagedBin, entry)))) {
					xarRmTempDir(stageDir)
					return []any{alSym("sys-err"), "failed to publish cached script binary"}
				} else {
					xarRmTempDir(stageDir)
					return []any{alSym("ok"), entry}
				}
			}
		}
	}
}())
}

// Execute a compiled script binary with verbatim forwarded arguments and relay stdout/stderr and exit code.
// !caps: (!io !fs-ro !exec)
func xarRunCompiled(binPath any, scriptArgs any) any {
	ex := sysExec(alCons(binPath, scriptArgs), "")
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	xarForwardIo(out, err)
	return xarNormRc(rc)
}

// Emit compiler diagnostics on failed script compilation and return its normalized exit code.
// !caps: (!io !fs-ro)
func xarReportCompileFail(cres any) any {
	rc := alAt(cres, 1)
	out := alAt(cres, 2)
	err := alAt(cres, 3)
	xarForwardIo(out, err)
	if (rc == 0) {
		return 1
	} else {
		return rc
	}
}

// Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
// !caps: (!io !fs !exec !try)
func xarRunNoCache(opts any, cli any, compiler any, libDir any) any {
	scriptPath := alGet(opts, "script")
	scriptArgs := alGet(opts, "script-args")
	o2 := alGet(opts, "o2")
	return xarLetOkWith(e(xarErr(e, 1)), tmpDir(xarMktempDir("alien-run"))(), func() any {
	tmpBin := xarPathJoin(tmpDir, "script")
	cres := xarCompileToBin(cli, compiler, libDir, o2, scriptPath, tmpBin)
	if (!(alEq(alAt(cres, 0), alSym("ok")))) {
		xarRmTempDir(tmpDir)
		return xarReportCompileFail(cres)
	} else {
		rc := xarRunCompiled(tmpBin, scriptArgs)
		xarRmTempDir(tmpDir)
		return rc
	}
}())
}

// Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
// !caps: (!io !fs !exec !try)
func xarRunCached(opts any, cli any, compiler any, libDir any, repoRoot any) any {
	scriptPath := alGet(opts, "script")
	scriptArgs := alGet(opts, "script-args")
	o2 := alGet(opts, "o2")
	buildOnly := alGet(opts, "build-only")
	return xarLetOkWith(e(xarErr(e, 1)), (cacheDir(xarResolveCacheDir(alGet(opts, "cache-dir"), repoRoot)))(deps(xarCollectScriptDeps(scriptPath, libDir)), toolFp(xarStatFingerprint(compiler, cli))), func() any {
	src := alAt(deps, 0)
	mods := alAt(deps, 1)
	key := xarComputeCacheKey(o2, toolFp, src, mods)
	hit := xarCacheCheck(cacheDir, key)
	if (!(hit == nil)) {
		binPath := alTail(hit)
		if alTruthy(buildOnly) {
			print(binPath)
			return 0
		} else {
			return xarRunCompiled(binPath, scriptArgs)
		}
	} else {
		sres := xarCacheCompileStore(cacheDir, key, cli, compiler, libDir, o2, scriptPath)
		if alEq(alAt(sres, 0), alSym("ok")) {
			binPath := alAt(sres, 1)
			if alTruthy(buildOnly) {
				print(binPath)
				return 0
			} else {
				return xarRunCompiled(binPath, scriptArgs)
			}
		} else if alEq(alAt(sres, 0), alSym("err")) {
			return xarReportCompileFail(sres)
		} else {
			return xarErr(alAt(sres, 1), 1)
		}
	}
}())
}

// Print alien-run usage and option reference to stdout.
// !caps: !io
func xarPrintHelp() any {
	print("Usage: alien-run [options] [--] <script.aln> [script-args...]")
	print("Options:")
	print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib if present)")
	print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or build/alien-compiler)")
	print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or build/alien)")
	print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)")
	print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)")
	print("  --no-cache            Bypass binary cache and compile into a private temp dir (cleaned up after run)")
	print("  -O2, --o2             Compile script with -O2 optimization")
	print("  --self-test           Run built-in self-test suite")
	print("  -h, --help            Print usage and exit 0")
	return 0
}

// Initialize the default CLI option map.
func xarDefaultOpts() any {
	return alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(map[any]any{}, "lib-dir", nil), "compiler", nil), "cli", nil), "cache-dir", nil), "build-only", nil), "no-cache", nil), "o2", nil), "self-test", nil), "help", nil), "gc-size", nil), "script", nil)
}

// Consume a required string value for flag and continue parsing alien-run options.
func xarTakeOpt(flag any, rest any, opts any, key any) any {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		return xarParseArgsLoop(alTail(rest), alPut(opts, key, alHead(rest)))
	}
}

// Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
func xarParseArgsLoop(args any, opts any) any {
	if (args == nil) {
		return alCons(true, opts)
	} else {
		a := alHead(args)
		rest := alTail(args)
		if alEqual(a, "--") {
			if (rest == nil) {
				return alCons(nil, "missing <script.aln> after --")
			} else {
				return alCons(true, alPut(alPut(opts, "script", alHead(rest)), "script-args", alTail(rest)))
			}
		} else if (alEqual(a, "-h") || alEqual(a, "--help")) {
			return alCons(true, alPut(opts, "help", true))
		} else if alEqual(a, "--self-test") {
			return xarParseArgsLoop(rest, alPut(opts, "self-test", true))
		} else if alEqual(a, "--build-only") {
			return xarParseArgsLoop(rest, alPut(opts, "build-only", true))
		} else if alEqual(a, "--no-cache") {
			return xarParseArgsLoop(rest, alPut(opts, "no-cache", true))
		} else if (alEqual(a, "-O2") || alEqual(a, "--o2") || alEqual(a, "--O2")) {
			return xarParseArgsLoop(rest, alPut(opts, "o2", true))
		} else if alEqual(a, "--lib-dir") {
			return xarTakeOpt(a, rest, opts, "lib-dir")
		} else if alEqual(a, "--compiler") {
			return xarTakeOpt(a, rest, opts, "compiler")
		} else if alEqual(a, "--cli") {
			return xarTakeOpt(a, rest, opts, "cli")
		} else if alEqual(a, "--cache-dir") {
			return xarTakeOpt(a, rest, opts, "cache-dir")
		} else if (alEqual(a, "--gc-size") || alEqual(a, "--gc-thresh")) {
			if (rest == nil) {
				return alCons(nil, alCat("missing value for ", a))
			} else if (!alTruthy(xarUintStrP(alHead(rest)))) {
				return alCons(nil, alCat("invalid integer for ", a, ": ", alHead(rest)))
			} else {
				return xarParseArgsLoop(alTail(rest), alPut(opts, "gc-size", alHead(rest)))
			}
		} else if alTruthy(xarStartsWithDashP(a)) {
			return alCons(nil, alCat("unknown option: ", a))
		} else {
			return alCons(true, alPut(alPut(opts, "script", a), "script-args", rest))
		}
	}
}

// Record one self-test check result, printing [PASS] or [FAIL] and incrementing pass/fail counters.
// !caps: !io
func xarStRecord(ok any, name any, detail any, st any) any {
	passed := alAt(st, 0)
	failed := alAt(st, 1)
	if alTruthy(ok) {
		print(alCat("[PASS] ", name, func() any { if (alLen(detail) > 0) { return alCat(" (", detail, ")") }; return "" }()))
		return []any{alWrap((passed + 1)), failed}
	} else {
		print(alCat("[FAIL] ", name, func() any { if (alLen(detail) > 0) { return alCat(": ", detail) }; return "" }()))
		return []any{passed, alWrap((failed + 1))}
	}
}

// Read stat inode:ctime for a path to verify whether a cached binary file was reused untouched.
// !caps: !exec
func xarStInodeStamp(path any) any {
	ex := sysExec([]any{"/bin/sh", "-c", "PATH=/usr/bin:/bin; stat -c '%i:%Z' -- \"$1\" 2>/dev/null", "_", path}, "")
	out := xarTrim(nth(1, ex))
	if (nth(0, ex) == 0) {
		return out
	} else {
		return ""
	}
}

// Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
// !caps: !fs-ro
func xarStDirEntryCount(dir any) any {
	xs := sysReaddir(dir)
	return xarStCountRealEntries(xs, 0)
}

// Tail-recursively count directory entries excluding "." and "..".
func xarStCountRealEntries(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		e := alHead(xs)
		if (alEqual(e, ".") || alEqual(e, "..")) {
			return xarStCountRealEntries(alTail(xs), acc)
		} else {
			return xarStCountRealEntries(alTail(xs), alWrap((acc + 1)))
		}
	}
}

// Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
func xarStBaseCmd(selfExe any, cli any, compiler any, gcSize any) any {
	if (!(gcSize == nil)) {
		return []any{selfExe, "--gc-size", gcSize, "--cli", cli, "--compiler", compiler}
	} else {
		return []any{selfExe, "--cli", cli, "--compiler", compiler}
	}
}

// Run a child alien-run invocation and return #(rc out err elapsed-ns).
// !caps: (!io !exec)
func xarStExec(cmd any) any {
	t0 := sysTimeNs()
	ex := sysExec(cmd, "")
	t1 := sysTimeNs()
	return []any{xarNormRc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)}
}

// Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
// !caps: (!io !exec)
func xarStExecTmpdir(tmpdir any, cmd any) any {
	shCmd := append([]any{"/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir}, cmd)
	t0 := sysTimeNs()
	ex := sysExec(shCmd, "")
	t1 := sysTimeNs()
	return []any{xarNormRc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)}
}

// Execute the 9-check built-in self-test suite in an isolated temporary workspace.
// !caps: (!io !fs !exec !try)
func xarRunSelfTest(opts any, selfExe any, selfDir any) any {
	return xarLetOkWith(e(xarErr(e, 1)), (cli(xarResolveTool(alGet(opts, "cli"), selfDir, []any{"alien"}, []any{"build/alien"}, "alien CLI", "--cli")))(compiler(xarResolveTool(alGet(opts, "compiler"), selfDir, []any{"alien-compiler", "xa_stage2"}, []any{"build/alien-compiler"}, "compiler", "--compiler")), work(xarMktempDir("alien-run-selftest"))), func() any {
	gcSize := alGet(opts, "gc-size")
	base := xarStBaseCmd(selfExe, cli, compiler, gcSize)
	libDir := xarPathJoin(work, "lib")
	subDir := xarPathJoin(libDir, "sub")
	cacheDir := xarPathJoin(work, "cache")
	tmpRoot := xarPathJoin(work, "tmproot")
	realSymTgt := xarPathJoin(work, "real_cache")
	symCache := xarPathJoin(work, "sym_cache")
	modLeaf := xarPathJoin(subDir, "leaf.aln")
	modWrap := xarPathJoin(libDir, "wrap.aln")
	appScript := xarPathJoin(work, "app.aln")
	argsScript := xarPathJoin(work, "args.aln")
	exitScript := xarPathJoin(work, "exit_code.aln")
	sysMkdir(libDir)
	sysMkdir(subDir)
	sysMkdir(tmpRoot)
	sysMkdir(realSymTgt)
	sysExec([]any{"ln", "-s", realSymTgt, symCache}, "")
	writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n")
	writeFile(modWrap, "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n")
	writeFile(appScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n")
	writeFile(argsScript, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n")
	writeFile(exitScript, "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n")
	cmdApp := append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, appScript})
	r1 := xarStExec(cmdApp)
	b1 := xarStExec(append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript}))
	bin1 := xarTrim(alAt(b1, 1))
	stamp1 := xarStInodeStamp(bin1)
	ok1 := alAnd((alAt(r1, 0) == 0), func() any { return alAnd(alEqual(alAt(r1, 1), "val=15\n"), func() any { return alAnd((alAt(b1, 0) == 0), func() any { return alAnd(xarRegularFileP(bin1), func() any { return xarRegularFileP(alCat(bin1, ".sha256")) }) }) }) })
	st1 := xarStRecord(ok1, "1. cold compile + transitive --lib-dir import", alCat("cold=", xarFormatMs(alAt(r1, 3)), "ms"), []any{0, 0})
	r2 := xarStExec(cmdApp)
	stamp2 := xarStInodeStamp(bin1)
	ok2 := ((alAt(r2, 0) == 0) && alEqual(alAt(r2, 1), "val=15\n") && (alLen(stamp1) > 0) && alEqual(stamp1, stamp2) && (alAt(r2, 3) < alAt(r1, 3)))
	st2 := xarStRecord(ok2, "2. warm cache hit (reused + faster)", alCat("warm=", xarFormatMs(alAt(r2, 3)), "ms vs cold=", xarFormatMs(alAt(r1, 3)), "ms"), st1)
	writeFile(appScript, "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n")
	r3 := xarStExec(cmdApp)
	b3 := xarStExec(append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript}))
	bin3 := xarTrim(alAt(b3, 1))
	ok3 := ((alAt(r3, 0) == 0) && alEqual(alAt(r3, 1), "val2=15\n") && (!(alEqual(bin3, bin1))))
	st3 := xarStRecord(ok3, "3. cache invalidation on script change", func() any { if alTruthy(ok3) { return "new cache key" }; return alCat("out=", alAt(r3, 1)) }(), st2)
	writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n")
	r4 := xarStExec(cmdApp)
	b4 := xarStExec(append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript}))
	bin4 := xarTrim(alAt(b4, 1))
	ok4 := ((alAt(r4, 0) == 0) && alEqual(alAt(r4, 1), "val2=42\n") && (!(alEqual(bin4, bin3))))
	st4 := xarStRecord(ok4, "4. cache invalidation on transitive module change", func() any { if alTruthy(ok4) { return "new cache key" }; return alCat("out=", alAt(r4, 1)) }(), st3)
	r5a := xarStExec(append(base, []any{"--cache-dir", cacheDir, argsScript, "--help", "--unknown", "-h", "--", "-j", "4"}))
	r5b := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--", argsScript, "--help"}))
	ok5 := ((alAt(r5a, 0) == 0) && alEqual(alAt(r5a, 1), "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n") && (alAt(r5b, 0) == 0) && alEqual(alAt(r5b, 1), "(\"--help\")\n"))
	st5 := xarStRecord(ok5, "5. verbatim argument forwarding (--help/--unknown/--)", func() any { if alTruthy(ok5) { return "forwarded exact" }; return alCat("out=", alAt(r5a, 1)) }(), st4)
	e0 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "0"}))
	e1 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "1"}))
	e2 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "2"}))
	e42 := xarStExec(append(base, []any{"--cache-dir", cacheDir, exitScript, "42"}))
	ok6 := ((alAt(e0, 0) == 0) && (alAt(e1, 0) == 1) && (alAt(e2, 0) == 2) && (alAt(e42, 0) == 42))
	st6 := xarStRecord(ok6, "6. exact exit code propagation (0, 1, 2, 42)", alCat(alStr(alAt(e0, 0)), ",", alStr(alAt(e1, 0)), ",", alStr(alAt(e2, 0)), ",", alStr(alAt(e42, 0))), st5)
	b7 := xarStExec(append(base, []any{"--cache-dir", cacheDir, "--build-only", argsScript}))
	bin7 := xarStripOneNl(alAt(b7, 1))
	d7 := func() any { if ((alAt(b7, 0) == 0) && alTruthy(xarAbsPathP(bin7)) && alTruthy(xarExecutableP(bin7))) { return xarStExec([]any{bin7, "direct", "--ok"}) }; return []any{1, "", ""} }()
	bad7 := xarStExec(append(base, []any{"--build-only", "--no-cache", argsScript}))
	ok7 := ((alAt(b7, 0) == 0) && (alAt(d7, 0) == 0) && alEqual(alAt(d7, 1), "(\"direct\" \"--ok\")\n") && (alAt(bad7, 0) == 2))
	st7 := xarStRecord(ok7, "7. --build-only direct exec + --no-cache conflict (rc=2)", func() any { if alTruthy(ok7) { return "verified" }; return alCat("rc=", alStr(alAt(b7, 0)), "/", alStr(alAt(d7, 0)), "/", alStr(alAt(bad7, 0))) }(), st6)
	r8a := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", argsScript, "nocache"}))
	left8a := xarStDirEntryCount(tmpRoot)
	r8b := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", exitScript, "42"}))
	left8b := xarStDirEntryCount(tmpRoot)
	ok8 := ((alAt(r8a, 0) == 0) && alEqual(alAt(r8a, 1), "(\"nocache\")\n") && (left8a == 0) && (alAt(r8b, 0) == 42) && (left8b == 0))
	st8 := xarStRecord(ok8, "8. --no-cache temp directory cleanup", alCat("leftover=", alStr(left8a), ",", alStr(left8b)), st7)
	r9a := xarStExec(append(base, []any{"--cache-dir", symCache, argsScript}))
	r9b := xarStExec(append(base, []any{"--cache-dir", alCat(symCache, " "), argsScript}))
	r9c := xarStExec(append([]any{"/bin/sh", "-c", "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"", "_", symCache}, base, []any{"--cache-dir", "relcache", argsScript}))
	sgidParent := xarPathJoin(work, "sgid_parent")
	_sg1 := sysMkdir(sgidParent)
	_sg2 := sysExec([]any{"chmod", "2755", "--", sgidParent}, "")
	r9d := xarStExec(append(base, []any{"--cache-dir", xarPathJoin(sgidParent, "subcache"), argsScript, "sgid-ok"}))
	tgtCnt := xarStDirEntryCount(realSymTgt)
	ok9 := alAnd((!(alAt(r9a, 0) == 0)), func() any { return alAnd(xarStrContainsP(alAt(r9a, 2), "symlink"), func() any { return alAnd((alAt(r9b, 0) == 0), func() any { return alAnd((tgtCnt == 0), func() any { return alAnd((!(alAt(r9c, 0) == 0)), func() any { return alAnd(xarStrContainsP(alAt(r9c, 2), "symlink"), func() any { return ((alAt(r9d, 0) == 0) && alEqual(alAt(r9d, 1), "(\"sgid-ok\")\n")) }) }) }) }) }) })
	st9 := xarStRecord(ok9, "9. cache security guards (symlink/trailing-space/symlink-cwd/setgid)", alCat("rc=", alStr(alAt(r9a, 0)), "/", alStr(alAt(r9c, 0)), ", target-entries=", alStr(tgtCnt)), st8)
	xarRmTempDir(work)
	print(alCat("alien-run self-test: ", alStr(alAt(st9, 0)), " passed, ", alStr(alAt(st9, 1)), " failed"))
	if (alAt(st9, 1) == 0) {
		return 0
	} else {
		return 1
	}
}())
}

// Exported standalone alien-run entrypoint: parse options, resolve toolchain, and dispatch run or self-test.
// !caps: (!io !fs !exec !try)
func xaCliMain() any {
	argv := sysArgv()
	argv0 := func() any { if (argv == nil) { return "" }; return alHead(argv) }()
	args := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	if (args == nil) {
		return xarErr("no script given (use --help for usage)", 2)
	} else {
		return xarLetOkWith(e(xarErr(e, 2)), (opts(xarParseArgsLoop(args, xarDefaultOpts())))(), func() any {
	if alTruthy(alGet(opts, "help")) {
		return xarPrintHelp()
	} else if alTruthy(alGet(opts, "self-test")) {
		selfExe := xarRealSelfExe(argv0)
		selfDir := func() any { if alTruthy(xarAbsPathP(selfExe)) { return xarDirname(selfExe) }; return "" }()
		return xarRunSelfTest(opts, selfExe, selfDir)
	} else if (alTruthy(alGet(opts, "build-only")) && alTruthy(alGet(opts, "no-cache"))) {
		return xarErr("--build-only cannot be combined with --no-cache", 2)
	} else if (alGet(opts, "script") == nil) {
		return xarErr("missing <script.aln> (use --help for usage)", 2)
	} else {
		scriptPath := alGet(opts, "script")
		if ((alLen(scriptPath) == 0) || alTruthy(xarHasBadCtrlP(scriptPath))) {
			return xarErr("invalid script path", 1)
		} else if (!alTruthy(xarRegularFileP(scriptPath))) {
			return xarErr(alCat("script file not found or not a regular file: ", scriptPath), 1)
		} else {
			selfDir := xarRealSelfDir(argv0)
			return xarLetOkWith(e(xarErr(e, 1)), (cli(xarResolveTool(alGet(opts, "cli"), selfDir, []any{"alien"}, []any{"build/alien"}, "alien CLI", "--cli")))(compiler(xarResolveTool(alGet(opts, "compiler"), selfDir, []any{"alien-compiler", "xa_stage2"}, []any{"build/alien-compiler"}, "compiler", "--compiler"))), func() any {
	repoRoot := xarDetectRepoRoot(selfDir, cli)
	return xarLetOkWith(e(xarErr(e, 1)), (libDir(xarResolveLibDir(alGet(opts, "lib-dir"), repoRoot)))(), func() any { if alTruthy(alGet(opts, "no-cache")) { return xarRunNoCache(opts, cli, compiler, libDir) }; return xarRunCached(opts, cli, compiler, libDir, repoRoot) }())
}())
		}
	}
}())
	}
}

