// [Alien pure view (go) | 75 fns, 0 structs | 58 effectful]
// effects: sys-exec=28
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

// Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer.
// !caps: !exec
func xarEnsureCacheDirSlow(dir string) XarResult {
	shCmd := alCat("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; ", "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; ", xarShPortableFns(), "chk_pfx() { ", "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; ", "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; ", "cur=\"/\"; p=\"${p#/}\"; ", "while [ -n \"$p\" ]; do ", "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; ", "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; ", "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; ", "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; ", "done; return 0; }; ", "chk_pfx \"$d\" || exit 2; ", "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; ", "need_purge=0; me=$(id -u) || exit 1; ", "if [ -e \"$d\" ]; then ", "[ -d \"$d\" ] || exit 3; ", "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; ", "[ \"$ow\" = \"$me\" ] || exit 4; ", "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "else ", "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "cm_d 0700 \"$d\" 2>/dev/null || exit 5; ", "need_purge=1; ", "fi; ", "chk_pfx \"$d\" || exit 2; ", "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; ", "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; ", "sent=\"$d/.alien-run-v2-owner\"; ", "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; ", "if [ \"$need_purge\" = 1 ]; then ", "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; ", "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; ", "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; ", "done; set -f; ", "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; ", "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; ", "fi; ", "readlink -f -- \"$d\"")
	ex := sysExec(xarSafeShArgv(shCmd, []any{"_", dir}), "")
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

// Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount.
// !caps: (!fs-ro !exec !try)
func xarCacheSentinelOkP(canonDir string, procSt XarVecres, mnts any) bool {
	if (!(alTruthy(alVecGetOr(procSt, 2, nil)) && alTruthy(xarPosixDacMountP(mnts, canonDir)))) {
		return nil
	} else {
		uidStr := alVecGetOr(procSt, 1, "")
		sent := xarPathJoin(canonDir, ".alien-run-v2-owner")
		st1 := sysLstat(sent)
		if (!(alTruthy(xarRegStatP(st1)) && ((nth(2, st1) & 4095) == 384))) {
			return nil
		} else {
			bs := xarStatBatch(nil, []any{canonDir, sent})
			if ((alHead(bs) == nil) ||
				(!(alTruthy(xarStatRecDir0700P(nth(0, alTail(bs)), uidStr)))) ||
				(!(alTruthy(xarStatRecRegP(nth(1, alTail(bs)), uidStr, 384))))) {
				return nil
			} else {
				sr := xarTryMmapFile(sent)
				if (alHead(sr) == nil) {
					return nil
				} else {
					st2 := sysLstat(sent)
					return (alEqual(st1, st2) && alEqual(xarTrim(alTail(sr)), uidStr))
				}
			}
		}
	}
}

// Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel.
// !caps: (!fs-ro !exec !try)
func xarEnsureCacheDir(dir any, procEnv any, procSt XarVecres, mnts any) XarResult {
	if ((dir == nil) || (alLen(dir) == 0) || alTruthy(xarHasBadCtrlP(dir))) {
		return alCons(nil, "invalid cache directory path")
	} else {
		shit := xarPathSymlinkHit(dir, procEnv)
		if (!(shit == nil)) {
			return alCons(nil, alCat("Security error: refusing symlinked cache directory: ", shit))
		} else {
			clean := xarStripTrailingSlashes(dir, alLen(dir))
			st := sysLstat(clean)
			if (alTruthy(xarDirStatP(st)) &&
				((nth(2, st) & 4095) == 448) &&
				alTruthy(alVecGetOr(procSt, 2, nil))) {
				rp := xarRealpath(clean)
				if ((!(rp == nil)) && alTruthy(xarCacheSentinelOkP(rp, procSt, mnts))) {
					return alCons(true, rp)
				} else {
					return xarEnsureCacheDirSlow(dir)
				}
			} else {
				return xarEnsureCacheDirSlow(dir)
			}
		}
	}
}

// Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks).
// !caps: !exec
func xarDefaultTmpCache(procEnv any, procSt XarVecres) XarResult {
	if (alTruthy(alVecGetOr(procSt, 0, nil)) && (!(alVecGetOr(procSt, 1, nil) == nil))) {
		tdRaw := xarGetenv(procEnv, "TMPDIR")
		td := func() any { if ((!(tdRaw == nil)) && (alLen(tdRaw) > 0)) { return tdRaw }; return "/tmp" }()
		return alCons(true, alCat(td, "/alien-script-cache-", alVecGetOr(procSt, 1, "")))
	} else {
		ex := sysExec(
			xarSafeShArgv(
				"IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"",
				nil,
			),
			"",
		)
		out := nth(1, ex)
		if ((nth(0, ex) == 0) && (alLen(out) > 0)) {
			return alCons(true, out)
		} else {
			return alCons(nil, "failed to determine default temporary cache directory")
		}
	}
}

// Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR.
// !caps: (!fs-ro !exec !try)
func xarResolveCacheDir(explicit any, repoRoot any, procEnv any, procSt XarVecres, mnts any) XarResult {
	if (!(explicit == nil)) {
		return xarEnsureCacheDir(explicit, procEnv, procSt, mnts)
	} else {
		envC := xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE")
		if ((!(envC == nil)) && (alLen(envC) > 0)) {
			return xarEnsureCacheDir(envC, procEnv, procSt, mnts)
		} else if (!(repoRoot == nil)) {
			repoC := xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts")
			r := xarEnsureCacheDir(repoC, procEnv, procSt, mnts)
			if alTruthy(alHead(r)) {
				return r
			} else if alTruthy(xarStrContainsP(alTail(r), "Security error")) {
				return r
			} else {
				return xarLetOk(
					(tmpC(xarDefaultTmpCache(procEnv, procSt)))(),
					xarEnsureCacheDir(tmpC, procEnv, procSt, mnts),
				)
			}
		} else {
			return xarLetOk(
				(tmpC(xarDefaultTmpCache(procEnv, procSt)))(),
				xarEnsureCacheDir(tmpC, procEnv, procSt, mnts),
			)
		}
	}
}

// Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1.
// !caps: !exec
func xarCacheCheckOwnersSlow(cacheDir string, entry string, sidecar string) bool {
	shCmd := alCat("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; ", xarShPortableFns(), "me=$(id -u) || exit 1; ", "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; ", "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; ", "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0")
	ex := sysExec(xarSafeShArgv(shCmd, []any{"_", cacheDir, entry, sidecar}), "")
	return (nth(0, ex) == 0)
}

// Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity.
// !caps: (!fs-ro !exec !try)
func xarCacheCheck(cacheDir string, key string, procSt XarVecres, mnts any) any {
	entry := xarPathJoin(cacheDir, alCat("script-", key))
	sidecar := alCat(entry, ".sha256")
	stDir := sysLstat(cacheDir)
	stBin := sysLstat(entry)
	stSha := sysLstat(sidecar)
	if (!(alTruthy(xarDirStatP(stDir)) &&
		((nth(2, stDir) & 4095) == 448) &&
		alTruthy(xarRegStatP(stBin)) &&
		((nth(2, stBin) & 4095) == 448) &&
		alTruthy(xarRegStatP(stSha)) &&
		((nth(2, stSha) & 4095) == 384))) {
		return nil
	} else {
		ownOk := func() any {
			if (alTruthy(alVecGetOr(procSt, 2, nil)) && alTruthy(xarPosixDacMountP(mnts, cacheDir))) {
				uidStr := alVecGetOr(procSt, 1, "")
				bs := xarStatBatch(nil, []any{cacheDir, entry, sidecar})
				return alAnd(
					alHead(bs),
					func() any {
						return alAnd(
							xarStatRecDir0700P(nth(0, alTail(bs)), uidStr),
							func() any {
								return alAnd(
									xarStatRecRegP(nth(1, alTail(bs)), uidStr, 448),
									func() any {
										return xarStatRecRegP(nth(2, alTail(bs)), uidStr, 384)
									},
								)
							},
						)
					},
				)
			} else {
				return xarCacheCheckOwnersSlow(cacheDir, entry, sidecar)
			}
		}()
		if (!alTruthy(ownOk)) {
			return nil
		} else {
			sr := xarTryMmapFile(sidecar)
			if ((alHead(sr) == nil) || (!(alEqual(stSha, sysLstat(sidecar))))) {
				return nil
			} else {
				want := xarTrim(alTail(sr))
				if (!alTruthy(xarHex64P(want))) {
					return nil
				} else {
					br := xarTryMmapFile(entry)
					if ((alHead(br) == nil) || (!(alEqual(stBin, sysLstat(entry))))) {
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
}

// Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags.
func xarBuildAlienCmd(cli string, compiler string, libDir any, opts XarOpts, scriptPath string, outBin string) XarStrlist {
	p0 := []any{cli, "--compiler", compiler}
	p1 := func() any { if (!(libDir == nil)) { return append(p0, []any{"--lib-dir", libDir}) }; return p0 }()
	p2 := func() any { if alTruthy(alMapGetOr(opts, "o2", nil)) { return append(p1, []any{"-O2"}) }; return p1 }()
	p3 := func() any {
		if alTruthy(alMapGetOr(opts, "no-typecheck", nil)) {
			return append(p2, []any{"--no-typecheck"})
		} else if alTruthy(alMapGetOr(opts, "strict-types", nil)) {
			return append(p2, []any{"--strict-types"})
		} else {
			return p2
		}
	}()
	caps := alMapGetOr(opts, "caps", nil)
	p4 := func() any { if (!(caps == nil)) { return append(p3, []any{"--caps", caps}) }; return p3 }()
	p5 := func() any { if alTruthy(alMapGetOr(opts, "check-contracts", nil)) { return append(p4, []any{"--check-contracts"}) }; return p4 }()
	p6 := func() any { if alTruthy(alMapGetOr(opts, "fast", nil)) { return append(p5, []any{"--fast"}) }; return p5 }()
	p7 := func() any { if alTruthy(alMapGetOr(opts, "shake", nil)) { return append(p6, []any{"--shake"}) }; return p6 }()
	safeScript := func() any {
		if (alTruthy(xarStartsWithDashP(scriptPath)) &&
			(xarLastSlash(scriptPath, alWrap((alLen(scriptPath) - 1))) < 0)) {
			return alCat("./", scriptPath)
		} else {
			return scriptPath
		}
	}()
	return append(p7, []any{"--file", safeScript, "--bin", outBin})
}

// Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err).
// !caps: !exec
func xarCompileToBin(cli string, compiler string, libDir any, opts XarOpts, scriptPath string, outBin string) XarVecres {
	cmd := xarBuildAlienCmd(cli, compiler, libDir, opts, scriptPath, outBin)
	argv := xarShellArgv(append([]any{"exec \"$@\"", "_"}, cmd))
	ex := sysExec(argv, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	if (rc == 0) {
		return []any{alSym("ok"), nil}
	} else {
		return []any{alSym("err"), xarNormRc(rc), out, err}
	}
}

// Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod.
// !caps: (!fs-ro !exec)
func xarEnsureFileMode(path string, wantMode int64, octStr string) bool {
	st := sysLstat(path)
	if (!alTruthy(xarRegStatP(st))) {
		return nil
	} else if ((nth(2, st) & 4095) == wantMode) {
		return true
	} else if (!(nth(0, sysExec([]any{"chmod", "--", octStr, path}, "")) == 0)) {
		return nil
	} else {
		st2 := sysLstat(path)
		return (alTruthy(xarRegStatP(st2)) && ((nth(2, st2) & 4095) == wantMode))
	}
}

// Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir.
// !caps: (!fs !exec !try)
func xarPublishHintInStage(stageDir string, cacheDir string, hintKey any, fullKey string) any {
	if ((hintKey == nil) || (alLen(hintKey) == 0)) {
		return nil
	} else {
		stagedHint := xarPathJoin(stageDir, "script.hint")
		hintPath := xarPathJoin(cacheDir, alCat(".hint-", hintKey))
		wh := xaTry(
			func() any {
				return bytesWriteFile(alCat(fullKey, "\n"), stagedHint, 384)
			},
		)
		if (alEq(alVecGetOr(wh, 0, alSym("err")), alSym("ok")) &&
			alTruthy(xarEnsureFileMode(stagedHint, 384, "00600"))) {
			_r := xaTry(
				func() any {
					return sysRename(stagedHint, hintPath)
				},
			)
			return nil
		} else {
			return nil
		}
	}
}

// Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking.
// !caps: (!io !fs !try)
func xarRefreshHintBestEffort(cacheDir string, hintKey any, fullKey string) any {
	if ((hintKey == nil) || (alLen(hintKey) == 0)) {
		return nil
	} else {
		hintPath := xarPathJoin(cacheDir, alCat(".hint-", hintKey))
		tmpPath := xarPathJoin(cacheDir, alCat(".tmp.hint-", alStr(sysTimeNs())))
		wh := xaTry(
			func() any {
				return bytesWriteFile(alCat(fullKey, "\n"), tmpPath, 384)
			},
		)
		if alEq(alVecGetOr(wh, 0, alSym("err")), alSym("ok")) {
			st := sysLstat(tmpPath)
			if (alTruthy(xarRegStatP(st)) && ((nth(2, st) & 4095) == 384)) {
				rn := xaTry(
					func() any {
						return sysRename(tmpPath, hintPath)
					},
				)
				if (alEq(alVecGetOr(rn, 0, alSym("err")), alSym("ok")) && alTruthy(alVecGetOr(rn, 1, nil))) {
					return nil
				} else {
					_u := xaTry(
						func() any {
							return sysUnlink(tmpPath)
						},
					)
					return nil
				}
			} else {
				_u := xaTry(
					func() any {
						return sysUnlink(tmpPath)
					},
				)
				return nil
			}
		} else {
			return nil
		}
	}
}

// True when the script and every transitively imported module still hash to key after compilation, proving the
// compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
// local
// !caps: (!fs-ro !try)
func xarSourcesStillMatchP(key string, opts XarOpts, toolFp string, scriptPath string, libDir any) bool {
	dr := xarCollectScriptDeps(scriptPath, libDir)
	return (alTruthy(alHead(dr)) &&
		alEqual(xarComputeCacheKey(opts, toolFp, alVecGetOr(alTail(dr), 0, ""), alVecGetOr(alTail(dr), 1, nil)), key))
}

// Push the path of each resolved module file onto acc.
// local
func xarStampModPaths(mods []XarVecres, acc XarStrlist) XarStrlist {
	if (mods == nil) {
		return acc
	} else {
		return xarStampModPaths(alTail(mods), alCons(alVecGetOr(alHead(mods), 1, ""), acc))
	}
}

// Kernel identity stamps (dev, inode, size, and mtime and ctime in ns) of every file a compile reads, the script and
// each transitively resolved module, or nil when the sources or their metadata cannot be read. Any write updates
// ctime, which no user call can set back (a rename-over save also changes the inode), so equal stamps before and
// after a compile prove no source changed in between, even an edit undone before the content re-hash (an A-B-A edit
// that a content check alone would miss): such a compile is retried on the new sources. Directories are not stamped:
// unrelated files coming and going in a busy script directory such as /tmp must not force recompiles.
// local
// !caps: (!fs-ro !exec !try)
func xarSourceStamps(scriptPath string, libDir any) any {
	dr := xarCollectScriptDeps(scriptPath, libDir)
	if (!alTruthy(alHead(dr))) {
		return nil
	} else {
		sr := xarStatBatch(true, xarStampModPaths(alVecGetOr(alTail(dr), 1, nil), []any{scriptPath}))
		if alTruthy(alHead(sr)) {
			return xarStampFps(alTail(sr), nil)
		} else {
			return nil
		}
	}
}

// The fingerprint field of each stat record, in order.
// local
func xarStampFps(recs any, acc XarStrlist) XarStrlist {
	if (recs == nil) {
		return reverse(acc)
	} else {
		return xarStampFps(alTail(recs), alCons(alAt(alHead(recs), 3), acc))
	}
}

// Create directory `dir` below a private staging directory unless it already exists; true when it is a directory.
// local
// !caps: (!fs !try)
func xarSnapMkdir(dir string) bool {
	return (alTruthy(xarDirStatP(xarTryLstat(dir))) ||
		alTruthy(func() any {
			_r := xaTry(
				func() any {
					return sysMkdir(dir)
				},
			)
			return xarDirStatP(xarTryLstat(dir))
		}()))
}

// Write the source bytes `txt` to the new mode-0600 file `path`; true on success.
// local
// !caps: (!fs !try)
func xarSnapWrite(path string, txt string) bool {
	return alEq(alVecGetOr(xaTry(
		func() any {
			return bytesWriteFile(txt, path, 384)
		},
	), 0, alSym("err")), alSym("ok"))
}

// Snapshot path of the module with name segments `segs` below `dir` (`a.b.c` -> dir/a/b/c.aln), creating its
// directories; nil when one cannot be created.
// local
// !caps: (!fs !try)
func xarSnapModPath(dir string, segs XarStrlist) any {
	if (segs == nil) {
		return nil
	} else if (alTail(segs) == nil) {
		return xarPathJoin(dir, alCat(alHead(segs), ".aln"))
	} else {
		sub := xarPathJoin(dir, alHead(segs))
		if alTruthy(xarSnapMkdir(sub)) {
			return xarSnapModPath(sub, alTail(segs))
		} else {
			return nil
		}
	}
}

// Write each resolved module's bytes at its module path below `root`; nil, or the error.
// local
// !caps: (!fs !try)
func xarSnapWriteMods(root string, mods []XarVecres) any {
	if (mods == nil) {
		return nil
	} else {
		name := alVecGetOr(alHead(mods), 0, "")
		path := xarSnapModPath(root, xarSplitModSegs(name))
		if (path == nil) {
			return alCat("cannot stage module ", name)
		} else if (!(alTruthy(xarSnapWrite(path, alVecGetOr(alHead(mods), 2, ""))))) {
			return alCat("cannot stage module file ", path)
		} else {
			return xarSnapWriteMods(root, alTail(mods))
		}
	}
}

// Write the compile snapshot into stage-dir/src: the script bytes `src` as `0-entry.aln` (a name no module path
// segment can take) and each resolved module (`mods`) at its module path, the exact bytes the cache key hashes. The
// compiler then resolves every import inside this private directory first, so no symlink retarget, module created in
// the script's directory (shadowing a --lib-dir module) or edit of a user file can change what it compiles. Returns
// (t . entry-path) or (nil . error).
// local
// !caps: (!fs !try)
func xarWriteSnapshot(stageDir string, src string, mods []XarVecres) XarResult {
	root := xarPathJoin(stageDir, "src")
	if (!alTruthy(xarSnapMkdir(root))) {
		return alCons(nil, alCat("cannot create compile snapshot directory ", root))
	} else {
		err := xarSnapWriteMods(root, mods)
		entry := xarPathJoin(root, "0-entry.aln")
		if (!(err == nil)) {
			return alCons(nil, err)
		} else if (!(alTruthy(xarSnapWrite(entry, src)))) {
			return alCons(nil, alCat("cannot stage script file ", entry))
		} else {
			return alCons(true, entry)
		}
	}
}

// True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps).
// local
func xarStaleTempNameP(name string) bool {
	return ((alLen(name) > 5) &&
		alTruthy(stringEqAt(name, 0, ".tmp.")) &&
		(alTruthy(stringEqAt(name, 5, "stage.")) ||
			alTruthy(stringEqAt(name, 5, "hint-")) ||
			alTruthy(stringEqAt(name, 5, "owner."))))
}

// Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long).
// local
// !caps: (!fs !exec !try)
func xarSweepStaleLoop(cacheDir string, names XarStrlist, nowSec int64) any {
	if (names == nil) {
		return nil
	} else {
		nm := alHead(names)
		if (!alTruthy(xarStaleTempNameP(nm))) {
			return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
		} else {
			p := xarPathJoin(cacheDir, nm)
			st := xarTryLstat(p)
			if ((st == nil) || (!((nth(1, st) + 86400) < nowSec))) {
				return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
			} else if alTruthy(xarDirStatP(st)) {
				xarRmTempDir(p)
				return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
			} else {
				_u := xaTry(
					func() any {
						return sysUnlink(p)
					},
				)
				return xarSweepStaleLoop(cacheDir, alTail(names), nowSec)
			}
		}
	}
}

// Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir.
// local
// !caps: (!fs !exec !try)
func xarSweepStaleTemps(cacheDir string, stageDir string) any {
	st := xarTryLstat(stageDir)
	r := xaTry(
		func() any {
			return sysReaddir(cacheDir)
		},
	)
	if (alTruthy(xarDirStatP(st)) && alEq(alVecGetOr(r, 0, alSym("err")), alSym("ok"))) {
		return xarSweepStaleLoop(cacheDir, alVecGetOr(r, 1, nil), nth(1, st))
	} else {
		return nil
	}
}

// Compile a snapshot of exactly the script and module bytes `key` hashes (`src`, `mods`, see xar-write-snapshot) into a
// private staging directory inside cache-dir and atomically publish sidecar, binary, and optional hint, so the binary
// cached under `key` is always built from the sources `key` names. Returns #(changed) without publishing when a user
// source changed while compiling (its content no longer hashes to key, or its stamps moved or could not be read, see
// xar-source-stamps), so the caller re-hashes and compiles the new sources.
// !caps: (!fs !exec !try)
func xarCacheCompileStore(cacheDir string, key string, hintKey any, cli string, compiler string, libDir any, opts XarOpts, scriptPath string, toolFp string, src string, mods []XarVecres) XarVecres {
	return xarLetOkWith(
		e([]any{alSym("sys-err"), e}),
		(stageDir(xarMktempDirIn(cacheDir, ".tmp.stage")))(),
		func() any {
			_sw := xarSweepStaleTemps(cacheDir, stageDir)
			stagedBin := xarPathJoin(stageDir, "script")
			stagedSha := xarPathJoin(stageDir, "script.sha256")
			entry := xarPathJoin(cacheDir, alCat("script-", key))
			sidecar := alCat(entry, ".sha256")
			stamps := xarSourceStamps(scriptPath, libDir)
			snap := xarWriteSnapshot(stageDir, src, mods)
			cres := func() any { if alTruthy(alHead(snap)) { return xarCompileToBin(cli, compiler, libDir, opts, alTail(snap), stagedBin) }; return []any{alSym("sys-err"), alTail(snap)} }()
			if (!(alEq(alVecGetOr(cres, 0, alSym("err")), alSym("ok")))) {
				xarRmTempDir(stageDir)
				return cres
			} else if (!((!(stamps == nil)) &&
				alTruthy(xarSourcesStillMatchP(key, opts, toolFp, scriptPath, libDir)) &&
				alEqual(xarSourceStamps(scriptPath, libDir), stamps))) {
				xarRmTempDir(stageDir)
				return []any{alSym("changed"), nil}
			} else {
				return xarCachePublishStaged(stageDir, stagedBin, stagedSha, entry, sidecar, cacheDir, hintKey, key)
			}
		}(),
	)
}

// Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames.
// local
// !caps: (!fs !exec !try)
func xarCachePublishStaged(stageDir string, stagedBin string, stagedSha string, entry string, sidecar string, cacheDir string, hintKey any, key string) XarVecres {
	if (!alTruthy(xarRegularFileP(stagedBin))) {
		xarRmTempDir(stageDir)
		return []any{alSym("sys-err"), "compiler succeeded but produced no binary"}
	} else if (!(alTruthy(xarEnsureFileMode(stagedBin, 448, "0700")))) {
		xarRmTempDir(stageDir)
		return []any{alSym("sys-err"), "failed to chmod 0700 staged script binary"}
	} else {
		br := xarTryMmapFile(stagedBin)
		if (alHead(br) == nil) {
			xarRmTempDir(stageDir)
			return []any{alSym("sys-err"), alTail(br)}
		} else {
			bsha := xarSha256Hex(alTail(br))
			wr := xaTry(
				func() any {
					return bytesWriteFile(alCat(bsha, "\n"), stagedSha, 384)
				},
			)
			if (!(alEq(alVecGetOr(wr, 0, alSym("err")), alSym("ok")))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to write cache sha256 sidecar"}
			} else if (!(alTruthy(xarEnsureFileMode(stagedSha, 384, "0600")))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"}
			} else if (!(alTruthy(sysRename(stagedSha, sidecar)))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to publish cache sha256 sidecar"}
			} else if (!(alTruthy(sysRename(stagedBin, entry)))) {
				xarRmTempDir(stageDir)
				return []any{alSym("sys-err"), "failed to publish cached script binary"}
			} else {
				xarPublishHintInStage(stageDir, cacheDir, hintKey, key)
				xarRmTempDir(stageDir)
				return []any{alSym("ok"), entry}
			}
		}
	}
}

// Shield an executable path containing '=' from env's NAME=VALUE argument parser.
// local
// !caps: (!fs-ro !try)
func xarEqualsSafeArgv(exe string, args XarStrlist) XarStrlist {
	niceBin := func() any {
		if (alTruthy(xarRegularFileP("/usr/bin/nice")) && alTruthy(xarExecutableP("/usr/bin/nice"))) {
			return "/usr/bin/nice"
		} else if (alTruthy(xarRegularFileP("/bin/nice")) && alTruthy(xarExecutableP("/bin/nice"))) {
			return "/bin/nice"
		} else {
			return nil
		}
	}()
	if alTruthy(niceBin) {
		return alCons(niceBin, alCons("-n", alCons("0", alCons("--", alCons(exe, args)))))
	} else {
		return alCons("/bin/sh", alCons("-c", alCons("exec -- \"$@\"", alCons("_", alCons(exe, args)))))
	}
}

// Resolve the source label and launch the compiled script without interpreting its path or modifying its options.
// !caps: (!fs-ro !try)
func xarBuildExecArgv(binPath string, scriptPath string, scriptArgs XarStrlist) XarStrlist {
	absScript := xarRealpath(scriptPath)
	haveScript := ((!(absScript == nil)) && (!alTruthy(xarHasBadCtrlP(absScript))))
	safeBin := func() any { if alTruthy(xarAbsPathP(binPath)) { return binPath }; return alCat("./", binPath) }()
	envBin := func() any {
		if alTruthy(xarRegularFileP("/usr/bin/env")) {
			return "/usr/bin/env"
		} else if alTruthy(xarRegularFileP("/bin/env")) {
			return "/bin/env"
		} else {
			return nil
		}
	}()
	envCmd := func() any { if (alTruthy(envBin) && (stringFind(safeBin, "=", 0) >= 0)) { return xarEqualsSafeArgv(safeBin, scriptArgs) }; return alCons(safeBin, scriptArgs) }()
	if (alTruthy(haveScript) && alTruthy(envBin)) {
		return alCons(envBin, alCons("--", alCons(alCat("ALIEN_SCRIPT_PATH=", absScript), envCmd)))
	} else if alTruthy(haveScript) {
		return alCons("/bin/sh", alCons("-c", alCons("ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"", alCons("_", alCons(absScript, alCons(safeBin, scriptArgs))))))
	} else if alTruthy(envBin) {
		return alCons(envBin, alCons("-u", alCons("ALIEN_SCRIPT_PATH", alCons("--", envCmd))))
	} else {
		return alCons("/bin/sh", alCons("-c", alCons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", alCons("_", alCons(safeBin, scriptArgs)))))
	}
}

// Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code.
// !caps: (!io !fs-ro !exec !try)
func xarRunCompiled(binPath string, scriptPath string, scriptArgs XarStrlist) int64 {
	cmd := xarBuildExecArgv(binPath, scriptPath, scriptArgs)
	ex := sysExec(cmd, "")
	rc := nth(0, ex)
	out := nth(1, ex)
	err := nth(2, ex)
	xarForwardIo(out, err)
	return xarNormRc(rc)
}

// Emit compiler diagnostics on failed script compilation and return its normalized exit code.
// !caps: (!io !fs-ro !exec !try)
func xarReportCompileFail(cres XarVecres) int64 {
	rc := alVecGetOr(cres, 1, 1)
	out := alVecGetOr(cres, 2, "")
	err := alVecGetOr(cres, 3, "")
	xarForwardIo(out, err)
	if (rc == 0) {
		return 1
	} else {
		return rc
	}
}

// Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
// fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
// local
// !caps: (!fs-ro !try)
func xarNoCacheEntryDiagnostic(scriptPath string, libDir any) any {
	dr := xarCollectScriptDeps(scriptPath, libDir)
	if alTruthy(alHead(dr)) {
		return xarEntryDiagnostic(
			scriptPath,
			alVecGetOr(alTail(dr), 0, ""),
			alVecGetOr(alTail(dr), 1, nil),
			true,
		)
	} else {
		sr := xarTryReadFile(scriptPath)
		if alTruthy(alHead(sr)) {
			return xarEntryDiagnostic(scriptPath, alTail(sr), nil, nil)
		} else {
			return nil
		}
	}
}

// Execute a script in --no-cache mode inside a private temp directory that is always removed after execution.
// !caps: (!io !fs !exec !try)
func xarRunNoCache(opts XarOpts, cli string, compiler string, libDir any) int64 {
	scriptPath := alMapGetOr(opts, "script", "")
	scriptArgs := alMapGetOr(opts, "script-args", nil)
	diag := xarNoCacheEntryDiagnostic(scriptPath, libDir)
	if (!(diag == nil)) {
		return xarErr(diag, 1)
	} else {
		return xarLetOkWith(
			e(xarErr(e, 1)),
			tmpDir(xarMktempDir("alien-run"))(),
			func() any {
				tmpBin := xarPathJoin(tmpDir, "script")
				cres := xarCompileToBin(cli, compiler, libDir, opts, scriptPath, tmpBin)
				if (!(alEq(alVecGetOr(cres, 0, alSym("err")), alSym("ok")))) {
					xarRmTempDir(tmpDir)
					return xarReportCompileFail(cres)
				} else {
					rc := xarRunCompiled(tmpBin, scriptPath, scriptArgs)
					xarRmTempDir(tmpDir)
					return rc
				}
			}(),
		)
	}
}

// Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing.
// !caps: !exec
func xarPickFastCacheDir(explicit any, repoRoot any, procEnv any, procSt XarVecres) any {
	if (!(explicit == nil)) {
		return explicit
	} else {
		envC := xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE")
		if ((!(envC == nil)) && (alLen(envC) > 0)) {
			return envC
		} else if (!(repoRoot == nil)) {
			return xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts")
		} else if (alTruthy(alVecGetOr(procSt, 0, nil)) && (!(alVecGetOr(procSt, 1, nil) == nil))) {
			tdRaw := xarGetenv(procEnv, "TMPDIR")
			td := func() any { if ((!(tdRaw == nil)) && (alLen(tdRaw) > 0)) { return tdRaw }; return "/tmp" }()
			return alCat(td, "/alien-script-cache-", alVecGetOr(procSt, 1, ""))
		} else {
			return nil
		}
	}
}

// Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths.
// !caps: (!fs-ro !try)
func xarMakeHintKey(opts XarOpts, compiler string, cli string, src string, mods []XarVecres) any {
	rp1 := xarRealpath(compiler)
	rp2 := xarRealpath(cli)
	if ((rp1 == nil) || (rp2 == nil)) {
		return nil
	} else {
		st1 := sysLstat(rp1)
		st2 := sysLstat(rp2)
		if (alTruthy(xarRegStatP(st1)) && alTruthy(xarRegStatP(st2))) {
			return xarComputeHintKey(opts, rp1, st1, rp2, st2, src, mods)
		} else {
			return nil
		}
	}
}

// Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file.
// !caps: (!fs-ro !try)
func xarReadValidHintKey(canonDir string, hkey string) any {
	hpath := xarPathJoin(canonDir, alCat(".hint-", hkey))
	stH := sysLstat(hpath)
	if (!(alTruthy(xarRegStatP(stH)) && ((nth(2, stH) & 4095) == 384) && (nth(0, stH) <= 128))) {
		return nil
	} else {
		hr := xarTryMmapFile(hpath)
		if (alHead(hr) == nil) {
			return nil
		} else {
			candKey := xarTrim(alTail(hr))
			if alTruthy(xarHex64P(candKey)) {
				return candKey
			} else {
				return nil
			}
		}
	}
}

// Return `(cons canon-path lstat-tuple)` avoiding redundant ancestor `xar-realpath` walks when `p` is already clean & non-symlink.
// local
// !caps: (!fs-ro !try)
func xarFastCanonReg(p string) any {
	st0 := func() any { if alTruthy(xarAbsCleanP(p)) { return sysLstat(p) }; return nil }()
	if alTruthy(xarRegStatP(st0)) {
		return alCons(p, st0)
	} else {
		rp := xarRealpath(p)
		if (rp == nil) {
			return nil
		} else {
			st := sysLstat(rp)
			if alTruthy(xarRegStatP(st)) {
				return alCons(rp, st)
			} else {
				return nil
			}
		}
	}
}

// Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate.
// !caps: (!fs-ro !exec !try)
func xarVerifyFastWarmEntry(canonDir string, stDir0 any, sent string, stSent any, rpComp string, stC1 any, rpCli string, stC2 any, candKey string, opts XarOpts, bodySha string, uidStr string) XarTagresult {
	entry := xarPathJoin(canonDir, alCat("script-", candKey))
	sidecar := alCat(entry, ".sha256")
	stBin := sysLstat(entry)
	stSha := sysLstat(sidecar)
	if (!(alTruthy(xarRegStatP(stBin)) &&
		((nth(2, stBin) & 4095) == 448) &&
		alTruthy(xarRegStatP(stSha)) &&
		((nth(2, stSha) & 4095) == 384))) {
		return alCons(alSym("miss"), nil)
	} else {
		bs := xarStatBatch(nil, []any{canonDir, sent, rpComp, rpCli, entry, sidecar})
		if (alHead(bs) == nil) {
			return alCons(alSym("miss"), nil)
		} else {
			recs := alTail(bs)
			rDir := nth(0, recs)
			rSent := nth(1, recs)
			rComp := nth(2, recs)
			rCli := nth(3, recs)
			rBin := nth(4, recs)
			rSha := nth(5, recs)
			if (!(alTruthy(xarStatRecDir0700P(rDir, uidStr)) &&
				alTruthy(xarStatRecRegP(rSent, uidStr, 384)) &&
				alTruthy(xarStatRecAnyRegP(rComp)) &&
				alTruthy(xarStatRecAnyRegP(rCli)) &&
				alTruthy(xarStatRecRegP(rBin, uidStr, 448)) &&
				alTruthy(xarStatRecRegP(rSha, uidStr, 384)))) {
				return alCons(alSym("miss"), nil)
			} else {
				toolFp := alCat(rpComp, ":", alAt(rComp, 3), "\n", rpCli, ":", alAt(rCli, 3))
				realKey := xarComputeCacheKeySha(opts, toolFp, bodySha)
				if (!(alEqual(realKey, candKey))) {
					return alCons(alSym("miss"), nil)
				} else {
					sentR := xarTryMmapFile(sent)
					sr := xarTryMmapFile(sidecar)
					br := xarTryMmapFile(entry)
					if (alTruthy(alHead(sentR)) &&
						alEqual(stSent, sysLstat(sent)) &&
						alEqual(xarTrim(alTail(sentR)), uidStr) &&
						alTruthy(alHead(sr)) &&
						alEqual(stSha, sysLstat(sidecar)) &&
						alTruthy(xarHex64P(xarTrim(alTail(sr)))) &&
						alTruthy(alHead(br)) &&
						alEqual(stBin, sysLstat(entry)) &&
						alEqual(stC1, sysLstat(rpComp)) &&
						alEqual(stC2, sysLstat(rpCli)) &&
						alEqual(stDir0, sysLstat(canonDir)) &&
						alEqual(xarTrim(alTail(sr)), xarSha256Hex(alTail(br)))) {
						return alCons(alSym("hit"), entry)
					} else {
						return alCons(alSym("miss"), nil)
					}
				}
			}
		}
	}
}

// Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
// Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
// !caps: (!fs-ro !exec !try)
func xarTryFastWarmHit(rawDir any, opts XarOpts, compiler string, cli string, src string, mods []XarVecres, procEnv any, procSt XarVecres, mnts any) XarTagresult {
	if ((rawDir == nil) || (alLen(rawDir) == 0) || alTruthy(xarHasBadCtrlP(rawDir))) {
		return alCons(alSym("miss"), nil)
	} else {
		shit := xarPathSymlinkHit(rawDir, procEnv)
		if (!(shit == nil)) {
			return alCons(alSym("sec"), alCat("Security error: refusing symlinked cache directory: ", shit))
		} else if (!(alTruthy(alVecGetOr(procSt, 2, nil)))) {
			return alCons(alSym("miss"), nil)
		} else {
			uidStr := alVecGetOr(procSt, 1, "")
			clean := xarStripTrailingSlashes(rawDir, alLen(rawDir))
			stDir0 := sysLstat(clean)
			if (!(alTruthy(xarDirStatP(stDir0)) && ((nth(2, stDir0) & 4095) == 448))) {
				return alCons(alSym("miss"), nil)
			} else {
				canonDir := func() any { if alTruthy(xarAbsCleanP(clean)) { return clean }; return xarRealpath(clean) }()
				if ((canonDir == nil) || (!(alTruthy(xarPosixDacMountP(mnts, canonDir))))) {
					return alCons(alSym("miss"), nil)
				} else {
					sent := xarPathJoin(canonDir, ".alien-run-v2-owner")
					stSent := sysLstat(sent)
					c1 := func() any { if (alTruthy(xarRegStatP(stSent)) && ((nth(2, stSent) & 4095) == 384)) { return xarFastCanonReg(compiler) }; return nil }()
					c2 := func() any { if (!(c1 == nil)) { return xarFastCanonReg(cli) }; return nil }()
					if (c2 == nil) {
						return alCons(alSym("miss"), nil)
					} else {
						rpComp := alHead(c1)
						stC1 := alTail(c1)
						rpCli := alHead(c2)
						stC2 := alTail(c2)
						bodySha := xarBuildKeyBodySha(src, mods)
						hkey := xarComputeHintKeySha(opts, rpComp, stC1, rpCli, stC2, bodySha)
						candKey := xarReadValidHintKey(canonDir, hkey)
						if (candKey == nil) {
							return alCons(alSym("miss"), nil)
						} else {
							return xarVerifyFastWarmEntry(
								canonDir,
								stDir0,
								sent,
								stSent,
								rpComp,
								stC1,
								rpCli,
								stC2,
								candKey,
								opts,
								bodySha,
								uidStr,
							)
						}
					}
				}
			}
		}
	}
}

// Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it.
// !caps: (!io !fs !exec !try)
func xarRunCached(opts XarOpts, cli string, compiler string, libDir any, repoRoot any, procEnv any, procSt XarVecres, mnts any) int64 {
	return xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, 1)
}

// One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation.
// local
// !caps: (!io !fs !exec !try)
func xarRunCachedTry(opts XarOpts, cli string, compiler string, libDir any, repoRoot any, procEnv any, procSt XarVecres, mnts any, attempt int64) int64 {
	scriptPath := alMapGetOr(opts, "script", "")
	scriptArgs := alMapGetOr(opts, "script-args", nil)
	buildOnly := alMapGetOr(opts, "build-only", nil)
	return xarLetOkWith(
		e(xarErr(e, 1)),
		(deps(xarCollectScriptDeps(scriptPath, libDir)))(),
		func() any {
			src := alVecGetOr(deps, 0, "")
			mods := alVecGetOr(deps, 1, nil)
			rawCdir := xarPickFastCacheDir(alMapGetOr(opts, "cache-dir", nil), repoRoot, procEnv, procSt)
			fast := xarTryFastWarmHit(rawCdir, opts, compiler, cli, src, mods, procEnv, procSt, mnts)
			if alEq(alHead(fast), alSym("sec")) {
				return xarErr(alTail(fast), 1)
			} else if alEq(alHead(fast), alSym("hit")) {
				binPath := alTail(fast)
				if alTruthy(buildOnly) {
					print(binPath)
					return 0
				} else {
					return xarRunCompiled(binPath, scriptPath, scriptArgs)
				}
			} else {
				return xarLetOkWith(
					e(xarErr(e, 1)),
					(cacheDir(xarResolveCacheDir(alMapGetOr(opts, "cache-dir", nil), repoRoot, procEnv, procSt, mnts)))(toolFp(xarStatFingerprint(compiler, cli))),
					func() any {
						key := xarComputeCacheKey(opts, toolFp, src, mods)
						hkey := xarMakeHintKey(opts, compiler, cli, src, mods)
						hit := xarCacheCheck(cacheDir, key, procSt, mnts)
						if (!(hit == nil)) {
							binPath := alTail(hit)
							xarRefreshHintBestEffort(cacheDir, hkey, key)
							if alTruthy(buildOnly) {
								print(binPath)
								return 0
							} else {
								return xarRunCompiled(binPath, scriptPath, scriptArgs)
							}
						} else {
							diag := xarEntryDiagnostic(scriptPath, src, mods, true)
							if (!(diag == nil)) {
								return xarErr(diag, 1)
							} else {
								sres := xarCacheCompileStore(
									cacheDir,
									key,
									hkey,
									cli,
									compiler,
									libDir,
									opts,
									scriptPath,
									toolFp,
									src,
									mods,
								)
								if alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("ok")) {
									binPath := alVecGetOr(sres, 1, "")
									if alTruthy(buildOnly) {
										print(binPath)
										return 0
									} else {
										return xarRunCompiled(binPath, scriptPath, scriptArgs)
									}
								} else if alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("err")) {
									return xarReportCompileFail(sres)
								} else if (alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("changed")) && (attempt < 3)) {
									return xarRunCachedTry(
										opts,
										cli,
										compiler,
										libDir,
										repoRoot,
										procEnv,
										procSt,
										mnts,
										alWrap((attempt + 1)),
									)
								} else if alEq(alVecGetOr(sres, 0, alSym("sys-err")), alSym("changed")) {
									return xarErr(
										alCat("script or imported module sources kept changing during compilation (", alStr(attempt), " attempts); refusing to cache a binary that does not match them"),
										1,
									)
								} else {
									return xarErr(alVecGetOr(sres, 1, "cache compile error"), 1)
								}
							}
						}
					}(),
				)
			}
		}(),
	)
}

// Check whether a single capability token is one of the 9 supported static capability names.
func xarCapsNameOkP(s any) any {
	return (alEqual(s, "io") ||
		alEqual(s, "fs-ro") ||
		alEqual(s, "fs-rw") ||
		alEqual(s, "fs") ||
		alEqual(s, "net") ||
		alEqual(s, "exec") ||
		alEqual(s, "actors") ||
		alEqual(s, "jit") ||
		alEqual(s, "try"))
}

// Validate each comma-separated capability token inside a --caps specification.
func xarCapsPartsValidLoop(s any, n any, start any, i any) any {
	if (i >= n) {
		return xarCapsNameOkP(alSub(s, start, n))
	} else if (alAt(s, i) == 44) {
		return alAnd(
			xarCapsNameOkP(alSub(s, start, i)),
			func() any {
				return xarCapsPartsValidLoop(s, n, alWrap((i + 1)), alWrap((i + 1)))
			},
		)
	} else {
		return xarCapsPartsValidLoop(s, n, start, alWrap((i + 1)))
	}
}

// Accept none, all, *, empty string, or a comma-separated list of known capability names.
func xarCapsValidP(s any) any {
	return alOr(
		alEqual(s, ""),
		func() any {
			return alOr(
				alEqual(s, "none"),
				func() any {
					return alOr(
						alEqual(s, "all"),
						func() any {
							return alOr(alEqual(s, "*"), func() any { return xarCapsPartsValidLoop(s, alLen(s), 0, 0) })
						},
					)
				},
			)
		},
	)
}

// Print alien-run usage and option reference to stdout.
// !caps: !io
func xarPrintHelp() int64 {
	print("Usage: alien-run [options] [--] <script.aln> [script-args...]")
	print("Options:")
	print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)")
	print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)")
	print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)")
	print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)")
	print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)")
	print("  --check-contracts     Enable runtime requires/ensures contract checks")
	print("  --fast                Use warm compile daemon when running (falls back to cold)")
	print("  --shake               Enable dead-code elimination for smaller cached binaries")
	print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)")
	print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)")
	print("  --no-typecheck        Skip offline static type checking for faster script launch")
	print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any")
	print("  -O2, --O2, --o2       Compile script with -O2 optimization")
	print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap")
	print("  --self-test           Run the built-in self-test suite")
	print("  -h, --help            Print usage and exit 0")
	return 0
}

// Initialize the default CLI option map.
func xarDefaultOpts() XarOpts {
	return map[any]any{}
}

// Consume a required string value for flag and continue parsing alien-run options.
func xarTakeOpt(flag string, rest XarStrlist, opts XarOpts, key string) XarResult {
	if (rest == nil) {
		return alCons(nil, alCat("missing value for ", flag))
	} else {
		return xarParseArgsLoop(alTail(rest), alPut(opts, key, alHead(rest)))
	}
}

// Consume, lowercase, and validate a --caps argument before continuing option parsing.
func xarTakeCaps(rest any, opts any) any {
	if (rest == nil) {
		return alCons(nil, "missing value for --caps")
	} else {
		v := stringDowncase(alHead(rest))
		if alTruthy(xarCapsValidP(v)) {
			return xarParseArgsLoop(alTail(rest), alPut(opts, "caps", v))
		} else {
			return alCons(nil, alCat("invalid --caps value: ", alHead(rest), " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)"))
		}
	}
}

// Accumulate ASCII decimal digits in [0, 4294967296] without 61-bit fixnum wraparound or BigInt allocation.
// local
func xarGcSizeLoop(s string, i int64, n int64, acc int64) bool {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			d := alWrap((c - 48))
			if ((acc > 429496729) || ((acc == 429496729) && (d > 6))) {
				return nil
			} else {
				return xarGcSizeLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + d)))
			}
		} else {
			panic("non-exhaustive")
		}
	}
}

// Return true when `s` is a non-empty unsigned decimal integer in 0..4294967296 (matching alien-runner and alien).
// local
func xarGcSizeOkP(s string) bool {
	n := alLen(s)
	return ((n > 0) && alTruthy(xarGcSizeLoop(s, 0, n, 0)))
}

// Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim.
func xarParseArgsLoop(args XarStrlist, opts XarOpts) XarResult {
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
		} else if alEqual(a, "--no-typecheck") {
			return xarParseArgsLoop(rest, alPut(opts, "no-typecheck", true))
		} else if alEqual(a, "--strict-types") {
			return xarParseArgsLoop(rest, alPut(opts, "strict-types", true))
		} else if (alEqual(a, "-O2") || alEqual(a, "--o2") || alEqual(a, "--O2")) {
			return xarParseArgsLoop(rest, alPut(opts, "o2", true))
		} else if alEqual(a, "--check-contracts") {
			return xarParseArgsLoop(rest, alPut(opts, "check-contracts", true))
		} else if alEqual(a, "--fast") {
			return xarParseArgsLoop(rest, alPut(opts, "fast", true))
		} else if alEqual(a, "--shake") {
			return xarParseArgsLoop(rest, alPut(opts, "shake", true))
		} else if alEqual(a, "--caps") {
			return xarTakeCaps(rest, opts)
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
			} else if (!alTruthy(xarGcSizeOkP(alHead(rest)))) {
				return alCons(nil, alCat("invalid integer for ", a, " (expected 0..4294967296): ", alHead(rest)))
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

// Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID.
// !caps: !io
func xarStRecord(ok bool, name string, detail string, st []int64) []int64 {
	passed := alVecGetOr(st, 0, 0)
	failed := alVecGetOr(st, 1, 0)
	label := alCat(alStr(alWrap((alWrap((passed + failed)) + 1))), ". ", name)
	if alTruthy(ok) {
		print(alCat("[PASS] ", label, func() any { if (alLen(detail) > 0) { return alCat(" (", detail, ")") }; return "" }()))
		return []any{alWrap((passed + 1)), failed}
	} else {
		print(alCat("[FAIL] ", label, func() any { if (alLen(detail) > 0) { return alCat(": ", detail) }; return "" }()))
		return []any{passed, alWrap((failed + 1))}
	}
}

// Read a portable stat stamp for self-tests that compare cached inode metadata.
// !caps: !exec
func xarStStamp(fmt string, path string) string {
	cmd := alCat("PATH=/usr/bin:/bin; ", xarShPortableFns(), "st \"$1\" -- \"$2\"")
	ex := sysExec([]any{"/bin/sh", "-c", cmd, "_", fmt, path}, "")
	out := xarTrim(nth(1, ex))
	if (nth(0, ex) == 0) {
		return out
	} else {
		return ""
	}
}

// Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind).
// !caps: !fs-ro
func xarStDirEntryCount(dir string) int64 {
	xs := sysReaddir(dir)
	return xarStCountRealEntries(xs, 0)
}

// Tail-recursively count directory entries excluding "." and "..".
func xarStCountRealEntries(xs XarStrlist, acc int64) int64 {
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

// Verify that every element of a string list is pairwise distinct (for cache key separation checks).
func xarStAllDistinctP(xs any) any {
	if (xs == nil) {
		return true
	} else if alTruthy(xarStrListContainsP(alTail(xs), alHead(xs))) {
		return nil
	} else {
		return xarStAllDistinctP(alTail(xs))
	}
}

// Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size.
func xarStBaseCmd(selfExe string, cli string, compiler string, gcSize any) XarStrlist {
	if (!(gcSize == nil)) {
		return []any{selfExe, "--gc-size", gcSize, "--cli", cli, "--compiler", compiler}
	} else {
		return []any{selfExe, "--cli", cli, "--compiler", compiler}
	}
}

// Run a child alien-run invocation and return #(rc out err elapsed-ns).
// !caps: (!io !exec)
func xarStExec(cmd XarStrlist) XarVecres {
	t0 := sysTimeNs()
	ex := sysExec(cmd, "")
	t1 := sysTimeNs()
	return []any{xarNormRc(nth(0, ex)), nth(1, ex), nth(2, ex), (t1 - t0)}
}

// Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation.
// !caps: (!io !exec)
func xarStExecTmpdir(tmpdir string, cmd XarStrlist) XarVecres {
	return xarStExec(
		append(
			[]any{"/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir},
			cmd,
		),
	)
}

// Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests.
// !caps: (!io !exec)
func xarStExecEnvNocache(tmpdir string, cmd XarStrlist) XarVecres {
	return xarStExec(
		append(
			[]any{
				"/bin/sh",
				"-c",
				"TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
				"_",
				tmpdir,
			},
			cmd,
		),
	)
}

// Return t iff string s ends with exact suffix sfx.
func xarEndsWithP(s string, sfx string) bool {
	slen := alLen(s)
	flen := alLen(sfx)
	return ((slen >= flen) && alTruthy(xarMatchAtLoop(s, alWrap((slen - flen)), sfx, 0, flen)))
}

// Read inode:nlink to verify hardlink rejection and inode replacement.
// !caps: !exec
func xarStInoNlink(path string) string {
	return xarStStamp("%i:%h", path)
}

// Check mountinfo over-mount guards, hardlink nlink == 1 enforcement, and realpath trailing-slash rules.
// local
// !caps: (!io !fs !exec !try)
func xarStAuditFsChecks(base XarStrlist, work string, st0 []int64) []int64 {
	mi1 := alCat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n")
	mi2 := alCat(mi1, "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n")
	mi3 := alCat(mi2, "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n")
	mi4 := alCat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n", "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n")
	mi5 := alCat("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n", "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n", "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n")
	ok15 := alAnd(
		(!(alTruthy(xarMountExecOkP(mi1, "/a/parent/sub/comp")))),
		func() any {
			return alAnd(
				xarMountExecOkP(mi2, "/a/parent/sub/comp"),
				func() any {
					return ((!(alTruthy(xarMountExecOkP(mi3, "/a/parent/sub/comp")))) &&
						(!(alTruthy(xarPosixDacMountP(mi4, "/a/parent/sub/c")))) &&
						(!(alTruthy(xarPosixDacMountP(mi5, "/a/parent/sub/c")))))
				},
			)
		},
	)
	st15 := xarStRecord(
		ok15,
		"mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)",
		func() any { if alTruthy(ok15) { return "5 over-mount cases verified" }; return "over-mount bypassed" }(),
		st0,
	)
	hlCache := xarPathJoin(work, "hl_cache")
	hlOther := xarPathJoin(work, "hl_other")
	hlScript := xarPathJoin(work, "hl_s.aln")
	_mhl := sysMkdir(hlOther)
	_whl := writeFile(hlScript, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n")
	r160 := xarMStRun(base, "--cache-dir", hlCache, "--build-only", hlScript)
	hlBin := xarTrim(alVecGetOr(r160, 1, ""))
	hlSha := alCat(hlBin, ".sha256")
	hlSent := xarPathJoin(hlCache, ".alien-run-v2-owner")
	in1 := xarStInoNlink(hlBin)
	_l1 := sysExec([]any{"ln", "--", hlBin, xarPathJoin(hlOther, "b1")}, "")
	_l2 := sysExec([]any{"ln", "--", hlSent, xarPathJoin(hlOther, "s1")}, "")
	r161 := xarMStRun(base, "--cache-dir", hlCache, hlScript)
	in2 := xarStInoNlink(hlBin)
	sn2 := xarStInoNlink(hlSent)
	_l3 := sysExec([]any{"ln", "--", hlBin, xarPathJoin(hlOther, "b2")}, "")
	r162 := xarMStRun(base, "--cache-dir", hlCache, hlScript)
	in3 := xarStInoNlink(hlBin)
	sh3 := xarStInoNlink(hlSha)
	_l4 := sysExec([]any{"ln", "--", hlSha, xarPathJoin(hlOther, "h4")}, "")
	r163 := xarMStRun(base, "--cache-dir", hlCache, hlScript)
	sh4 := xarStInoNlink(hlSha)
	ok16 := alAnd(
		xarMRc0(r160),
		func() any {
			return alAnd(
				xarMOkOut(r161, "hl-ok\n"),
				func() any {
					return alAnd(
						(!(alEqual(in1, in2))),
						func() any {
							return alAnd(
								xarEndsWithP(in2, ":1"),
								func() any {
									return alAnd(
										xarEndsWithP(sn2, ":1"),
										func() any {
											return alAnd(
												xarMOkOut(r162, "hl-ok\n"),
												func() any {
													return alAnd(
														(!(alEqual(in2, in3))),
														func() any {
															return alAnd(
																xarEndsWithP(in3, ":1"),
																func() any {
																	return alAnd(
																		xarMOkOut(r163, "hl-ok\n"),
																		func() any {
																			return alAnd((!(alEqual(sh3, sh4))), func() any { return xarEndsWithP(sh4, ":1") })
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	st16 := xarStRecord(
		ok16,
		"cache fast path enforces nlink == 1 on sentinel/binary/sidecar",
		func() any { if alTruthy(ok16) { return "hardlinks rejected & replaced" }; return alCat(in1, " -> ", in2, " -> ", in3, " / ", sh3, " -> ", sh4) }(),
		st15,
	)
	rpFile := xarPathJoin(work, "rp_reg_file")
	rpDir := xarPathJoin(work, "rp_real_dir")
	rpBad := xarPathJoin(work, "rp_bad_slash")
	rpFlink := xarPathJoin(work, "rp_file_link")
	rpBadCh := xarPathJoin(work, "rp_bad_chain")
	rpGood := xarPathJoin(work, "rp_good_slash")
	rpDlink := xarPathJoin(work, "rp_dir_link")
	rpGoodCh := xarPathJoin(work, "rp_good_chain")
	_wrf := writeFile(rpFile, "x")
	_mrd := sysMkdir(rpDir)
	_rl1 := sysExec([]any{"ln", "-s", alCat(rpFile, "/"), rpBad}, "")
	_rl2 := sysExec([]any{"ln", "-s", rpFile, rpFlink}, "")
	_rl3 := sysExec([]any{"ln", "-s", alCat(rpFlink, "/"), rpBadCh}, "")
	_rl4 := sysExec([]any{"ln", "-s", alCat(rpDir, "/"), rpGood}, "")
	_rl5 := sysExec([]any{"ln", "-s", rpDir, rpDlink}, "")
	_rl6 := sysExec([]any{"ln", "-s", alCat(rpDlink, "/"), rpGoodCh}, "")
	rpDirC := xarRealpath(rpDir)
	ok17 := ((xarRealpath(rpBad) == nil) &&
		(xarRealpath(rpBadCh) == nil) &&
		(!(rpDirC == nil)) &&
		alEqual(xarRealpath(rpGood), rpDirC) &&
		alEqual(xarRealpath(rpGoodCh), rpDirC))
	return xarStRecord(
		ok17,
		"xar-realpath preserves trailing '/' on symlink targets",
		func() any { if alTruthy(ok17) { return "file/ -> nil, dir/ -> dir" }; return "trailing-slash mismatch" }(),
		st16,
	)
}

// Check tool discovery, dev:ino:ctime fingerprinting, ALIEN_SCRIPT_PATH sanitizing, and hostile shell envs.
// local
// !caps: (!io !fs !exec !try)
func xarStAuditEnvChecks(selfExe string, cli string, compiler string, base XarStrlist, work string, cacheDir string, fastScript string, st17 []int64) []int64 {
	f3Sh := alCat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; ", "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; ", "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; ", "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; ", "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; ", "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); ", "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; ", "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; ", "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; ", "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; ", "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; ", "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; ", "exit 0")
	r18 := xarStExec([]any{"/bin/sh", "-c", f3Sh, "_", work, selfExe, cli, compiler, fastScript, cacheDir})
	ok18 := xarMRc0(r18)
	st18 := xarStRecord(
		ok18,
		"no untrusted CWD ./build/ tool or ./lib/ fallback (F3)",
		func() any { if alTruthy(ok18) { return "CWD hijack & lib injection blocked" }; return alCat("rc=", xarMRcStr(r18), " ", alVecGetOr(r18, 2, "")) }(),
		st17,
	)
	f4Sh := alCat("set -eu; ", xarShPortableFns(), "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; ", "mkdir -p \"$w/fp/build\"; ", "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; ", "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; ", "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; ", "sz=$(st %s -- \"$w/fp/build/alien-compiler\"); ", "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 0755 \"$w/fp/build/c.new\"; ", "touch -r \"$w/fp/build/alien-compiler\" \"$w/fp/build/c.new\"; mv_t \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; ", "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; ", "exit 0")
	r19 := xarStExec([]any{"/bin/sh", "-c", f4Sh, "_", work, selfExe, cli, compiler})
	ok19 := xarMRc0(r19)
	st19 := xarStRecord(
		ok19,
		"compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)",
		func() any { if alTruthy(ok19) { return "same-size/mtime swap caused cache miss" }; return alCat("rc=", xarMRcStr(r19)) }(),
		st18,
	)
	f11Sh := alCat("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; ", "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; ", "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; ", "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); ", "[ \"$out\" = \"UNSET\" ]")
	r20 := xarStExec(append([]any{"/bin/sh", "-c", f11Sh, "_", work, cacheDir}, base))
	ok20 := xarMRc0(r20)
	st20 := xarStRecord(
		ok20,
		"stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)",
		func() any { if alTruthy(ok20) { return "ALIEN_SCRIPT_PATH=UNSET" }; return alCat("rc=", xarMRcStr(r20), " ", alVecGetOr(r20, 2, "")) }(),
		st19,
	)
	bfSh := alCat("set -eu; ", xarShPortableFns(), "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; ", "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; ", "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; ", "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; ", "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; ", "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" ", "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; ", "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" ", "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); ", "[ \"$out2\" = \"fast-ok\" ]; [ \"$(st '%a' -- \"$c0777\")\" = \"700\" ]; ", "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" ", "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); ", "[ \"$out3\" = \"fast-ok\" ]")
	r21 := xarStExec([]any{"/bin/sh", "-c", bfSh, "_", work, selfExe, cli, compiler, fastScript})
	ok21 := xarMRc0(r21)
	st21 := xarStRecord(
		ok21,
		"BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]",
		func() any { if alTruthy(ok21) { return "mktemp/0700/exec-ok hardened" }; return alCat("rc=", xarMRcStr(r21), " ", alVecGetOr(r21, 2, "")) }(),
		st20,
	)
	eqSh := alCat("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; ", "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; ", "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); ", "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]")
	r22 := xarStExec([]any{"/bin/sh", "-c", eqSh, "_", work, selfExe, cli, compiler, fastScript})
	ok22 := xarMRc0(r22)
	return xarStRecord(
		ok22,
		"SHELLOPTS=xtrace does not pollute stderr on '=' cache paths",
		func() any { if alTruthy(ok22) { return "stderr clean on '=' cache path" }; return alCat("rc=", xarMRcStr(r22), " ", alVecGetOr(r22, 2, "")) }(),
		st21,
	)
}

// Check filesystem, tool discovery, script path, and environment invariants after the core runner checks.
// !caps: (!io !fs !exec !try)
func xarStRunAuditChecks(selfExe string, cli string, compiler string, base XarStrlist, work string, cacheDir string, fastScript string, st0 []int64) []int64 {
	st17 := xarStAuditFsChecks(base, work, st0)
	return xarStAuditEnvChecks(selfExe, cli, compiler, base, work, cacheDir, fastScript, st17)
}

// Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout.
// local
// !caps: (!io !exec)
func xarStEntryRejectedP(base XarStrlist, flags XarStrlist, script string, diagSub string) bool {
	r := xarStExec(append(base, append(flags, []any{script})))
	return ((alVecGetOr(r, 0, 0) == 1) &&
		alEqual(alVecGetOr(r, 1, "x"), "") &&
		alTruthy(xarStrContainsP(alVecGetOr(r, 2, ""), diagSub)))
}

// Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
// a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
// !caps: (!io !fs !exec !try)
func xarStRunEntryChecks(cli string, base XarStrlist, work string, st0 []int64) []int64 {
	epMain := xarPathJoin(work, "ep_main.aln")
	epPriv := xarPathJoin(work, "ep_priv.aln")
	epUnexp := xarPathJoin(work, "ep_unexported.aln")
	epMod := xarPathJoin(work, "ep_module.aln")
	epNone := xarPathJoin(work, "ep_none.aln")
	epTop := xarPathJoin(work, "ep_toplevel.aln")
	epCall := xarPathJoin(work, "ep_main_called.aln")
	epMac := xarPathJoin(work, "ep_macro.aln")
	epGen := xarPathJoin(work, "ep_generic.aln")
	epCache := xarPathJoin(work, "ep_cache")
	_w1 := writeFile(epMain, "(def main () -> i64 !io (print \"main-ran\") 7)\n")
	_w2 := writeFile(epPriv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n")
	_w3 := writeFile(
		epUnexp,
		"(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n",
	)
	_w4 := writeFile(
		epMod,
		"(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n",
	)
	_w5 := writeFile(epNone, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n")
	_w6 := writeFile(epTop, "(def helper () 1)\n(print \"top-ran\")\n")
	_w7 := writeFile(epCall, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n")
	_w8 := writeFile(
		epMac,
		"(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n",
	)
	_w9 := writeFile(epGen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n")
	cf := []any{"--cache-dir", epCache}
	rejOk := alAnd(
		xarStEntryRejectedP(base, cf, epMain, "defines main but no xa-cli-main entrypoint"),
		func() any {
			return alAnd(
				xarStEntryRejectedP(
					base,
					[]any{"--no-cache"},
					epMain,
					"defines main but no xa-cli-main entrypoint",
				),
				func() any {
					return alAnd(
						xarStEntryRejectedP(
							base,
							append(cf, []any{"--build-only"}),
							epMain,
							"defines main but no xa-cli-main",
						),
						func() any {
							return alAnd(
								xarStEntryRejectedP(base, cf, epPriv, "defined with def- or defun-local"),
								func() any {
									return alAnd(
										xarStEntryRejectedP(base, cf, epUnexp, "omits xa-cli-main"),
										func() any {
											return alAnd(
												xarStEntryRejectedP(base, cf, epMod, "module-scoped"),
												func() any {
													return xarStEntryRejectedP(base, cf, epNone, "defines no xa-cli-main entrypoint")
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	rTop := xarStExec(append(base, append(cf, []any{epTop})))
	rCall := xarStExec(append(base, append(cf, []any{epCall})))
	rMac := xarStExec(append(base, append(cf, []any{epMac})))
	rGen := xarStExec(append(base, append(cf, []any{epGen})))
	left := func() any { if alTruthy(xarDirP(epCache)) { return xarStDirEntryCount(epCache) }; return 0 }()
	ok24 := alAnd(
		rejOk,
		func() any {
			return alAnd(
				xarMOkOut(rTop, "top-ran\n"),
				func() any {
					return alAnd(
						xarMOkOut(rCall, "called-ran\n"),
						func() any {
							return ((alVecGetOr(rMac, 0, 1) == 5) &&
								alEqual(alVecGetOr(rMac, 1, ""), "macro-ran\n") &&
								(alVecGetOr(rGen, 0, 1) == 6) &&
								alEqual(alVecGetOr(rGen, 1, ""), "generic-ran\n"))
						},
					)
				},
			)
		},
	)
	st24 := xarStRecord(
		ok24,
		"missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0",
		func() any { if alTruthy(ok24) { return "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run" }; return alCat("rejected=", func() any { if alTruthy(rejOk) { return "ok" }; return "FAIL" }(), " top=", xarMRcStr(rTop), " call=", xarMRcStr(rCall), " macro=", xarMRcStr(rMac), " generic=", xarMRcStr(rGen), " cache-entries=", alStr(left)) }(),
		st0,
	)
	ttDir := xarPathJoin(work, "toctou")
	_md := sysMkdir(ttDir)
	ttScript := xarPathJoin(ttDir, "s.aln")
	ttCli := xarPathJoin(ttDir, "fakecli")
	ttCache := xarPathJoin(ttDir, "cache")
	v1Src := "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n"
	_wv1 := writeFile(ttScript, v1Src)
	_wfc := writeFile(
		ttCli,
		alCat("#!/bin/sh\n", "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; ", "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n", "exec \"$XAR_TT_CLI\" \"$@\"\n"),
	)
	_cfc := sysExec([]any{"chmod", "--", "755", ttCli}, "")
	ttEnv := []any{"/usr/bin/env", alCat("XAR_TT_DIR=", ttDir), alCat("XAR_TT_CLI=", cli)}
	ttCmd := append(ttEnv, append(base, []any{"--cli", ttCli, "--cache-dir", ttCache, ttScript}))
	r25a := xarStExec(ttCmd)
	_wv2 := writeFile(ttScript, v1Src)
	r25b := xarStExec(ttCmd)
	ok25 := alAnd(xarMOkOut(r25a, "v2\n"), func() any { return xarMOkOut(r25b, "v1\n") })
	st25 := xarStRecord(
		ok25,
		"source edited mid-compile is never cached under the pre-edit key",
		func() any { if alTruthy(ok25) { return "edit re-hashed & recompiled; restored source recompiled" }; return alCat("run1=", xarMOut1(r25a), " run2=", xarMOut1(r25b), " ", alVecGetOr(r25a, 2, ""), alVecGetOr(r25b, 2, "")) }(),
		st24,
	)
	swCache := xarPathJoin(work, "sweep_cache")
	swScript := xarPathJoin(work, "sweep_s.aln")
	_ws1 := writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n")
	r26a := xarMStRun(base, "--cache-dir", swCache, swScript)
	swSh := alCat("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; ", ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; ", "touch -t 200001010000 -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"")
	r26s := xarStExec([]any{"/bin/sh", "-c", swSh, "_", swCache})
	_ws2 := writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n")
	r26b := xarMStRun(base, "--cache-dir", swCache, swScript)
	ok26 := alAnd(
		xarMRc0(r26a),
		func() any {
			return alAnd(
				xarMRc0(r26s),
				func() any {
					return alAnd(
						xarMOkOut(r26b, "sw2\n"),
						func() any {
							return alAnd(
								(xarTryLstat(xarPathJoin(swCache, ".tmp.stage.OLDX")) == nil),
								func() any {
									return alAnd(
										(xarTryLstat(xarPathJoin(swCache, ".tmp.hint-1")) == nil),
										func() any {
											return alAnd(
												xarDirP(xarPathJoin(swCache, ".tmp.stage.NEWX")),
												func() any {
													return (!(xarTryLstat(xarPathJoin(swCache, ".tmp.keep")) == nil))
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	st26 := xarStRecord(
		ok26,
		"day-old staging dirs/temps of killed runs are swept on the next cold compile",
		func() any { if alTruthy(ok26) { return "stale stage dir & hint temp removed; fresh stage dir kept" }; return alCat("rc=", xarMRcStr(r26a), "/", xarMRcStr(r26s), "/", xarMRcStr(r26b), " ", alVecGetOr(r26s, 2, "")) }(),
		st25,
	)
	return st26
}

// Run self-test checks 27 and 28: an edit to only a transitively imported --lib-dir module (same size, mtime put back) is
// seen at once by a run, by --build-only and by the built binary; and a module edited and restored while the compiler
// runs (an A-B-A edit whose content re-hash matches; only its ctime moves) never caches the binary of the transient
// content under the restored content's key.
// local
// !caps: (!io !fs !exec !try)
func xarStRunLibcacheChecks(cli string, base XarStrlist, work string, st0 []int64) []int64 {
	lcDir := xarPathJoin(work, "libcache")
	lcLib := xarPathJoin(lcDir, "lib")
	lcCache := xarPathJoin(lcDir, "cache")
	lcScript := xarPathJoin(lcDir, "app.aln")
	lcLeaf := xarPathJoin(xarPathJoin(lcLib, "ab"), "leaf.aln")
	_md := func() any {
		sysMkdir(lcDir)
		sysMkdir(lcLib)
		return sysMkdir(xarPathJoin(lcLib, "ab"))
	}()
	_wl := writeFile(lcLeaf, "(module ab.leaf\n  (export leaf)\n  (def leaf () 1))\n")
	_wm := writeFile(
		xarPathJoin(lcLib, "ab.aln"),
		"(module ab\n  (export ab-val)\n  (import ab.leaf)\n  (def ab-val () (+ (leaf) 40)))\n",
	)
	_ws := writeFile(
		lcScript,
		"(import ab)\n(def xa-cli-main () !io\n  (print (cat \"ab=\" (str (ab-val))))\n  0)\n",
	)
	lcArgs := []any{"--lib-dir", lcLib, "--cache-dir", lcCache}
	r27a := xarStExec(append(base, append(lcArgs, []any{lcScript})))
	r27e := xarStExec(
		[]any{
			"/bin/sh",
			"-c",
			alCat("set -eu; f=\"$1\"; cp -p -- \"$f\" \"$f.ref\"; ", "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 2))' > \"$f\"; ", "touch -r \"$f.ref\" -- \"$f\"; rm -f -- \"$f.ref\""),
			"_",
			lcLeaf,
		},
	)
	r27b := xarStExec(append(base, append(lcArgs, []any{lcScript})))
	b27 := xarStExec(append(base, append(lcArgs, []any{"--build-only", lcScript})))
	d27 := func() any { if alTruthy(xarMRc0(b27)) { return xarStExec([]any{xarMOut1(b27)}) }; return []any{1, "", "", 0} }()
	ok27 := alAnd(
		xarMOkOut(r27a, "ab=41\n"),
		func() any {
			return alAnd(
				xarMRc0(r27e),
				func() any {
					return alAnd(xarMOkOut(r27b, "ab=42\n"), func() any { return xarMOkOut(d27, "ab=42\n") })
				},
			)
		},
	)
	st27 := xarStRecord(
		ok27,
		"edit to only an imported --lib-dir module is seen by run, --build-only and its binary",
		func() any { if alTruthy(ok27) { return "same-size leaf edit with mtime restored recompiled" }; return alCat("run1=", xarMOut1(r27a), " edit=", xarMRcStr(r27e), " run2=", xarMOut1(r27b), " built=", xarMOut1(d27), " ", alVecGetOr(r27b, 2, "")) }(),
		st0,
	)
	abCli := xarPathJoin(lcDir, "abacli")
	_wc := writeFile(
		abCli,
		alCat("#!/bin/sh\n", "if [ ! -e \"$XAR_AB_DIR/marker\" ]; then : > \"$XAR_AB_DIR/marker\"; f=\"$XAR_AB_LEAF\"; ", "cp -p -- \"$f\" \"$f.keep\"; ", "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 7))' > \"$f\"; ", "\"$XAR_AB_CLI\" \"$@\"; rc=$?; cp -p -- \"$f.keep\" \"$f\"; rm -f -- \"$f.keep\"; exit $rc; fi\n", "exec \"$XAR_AB_CLI\" \"$@\"\n"),
	)
	_cc := sysExec([]any{"chmod", "--", "755", abCli}, "")
	abEnv := []any{
		"/usr/bin/env",
		alCat("XAR_AB_DIR=", lcDir),
		alCat("XAR_AB_LEAF=", lcLeaf),
		alCat("XAR_AB_CLI=", cli),
	}
	abArgs := []any{"--cli", abCli, "--lib-dir", lcLib, "--cache-dir", xarPathJoin(lcDir, "abacache")}
	r28a := xarStExec(append(abEnv, append(base, append(abArgs, []any{lcScript}))))
	r28b := xarStExec(append(abEnv, append(base, append(abArgs, []any{lcScript}))))
	b28 := xarStExec(append(abEnv, append(base, append(abArgs, []any{"--build-only", lcScript}))))
	d28 := func() any { if alTruthy(xarMRc0(b28)) { return xarStExec([]any{xarMOut1(b28)}) }; return []any{1, "", "", 0} }()
	ok28 := alAnd(
		xarMOkOut(r28a, "ab=42\n"),
		func() any {
			return alAnd(xarMOkOut(r28b, "ab=42\n"), func() any { return xarMOkOut(d28, "ab=42\n") })
		},
	)
	return xarStRecord(
		ok28,
		"module edited and restored mid-compile (A-B-A, same content hash) is never cached stale",
		func() any { if alTruthy(ok28) { return "ctime stamp mismatch re-hashed & recompiled the restored source" }; return alCat("run1=", xarMOut1(r28a), " run2=", xarMOut1(r28b), " built=", xarMOut1(d28), " ", alVecGetOr(r28a, 2, "")) }(),
		st27,
	)
}

// Write an executable wrapper CLI that runs the shell fragments `once-pre` before and `once-post` after the first real
// compile only (with $D the case directory), then delegates every later compile unchanged to $XAR_SN_CLI.
// local
// !caps: (!fs !exec)
func xarStWriteOnceCli(path string, oncePre string, oncePost string) any {
	_w := writeFile(
		path,
		alCat("#!/bin/sh\n", "D=\"$XAR_SN_DIR\"\n", "if [ ! -e \"$D/marker\" ]; then : > \"$D/marker\"; ", oncePre, " \"$XAR_SN_CLI\" \"$@\"; rc=$?; ", oncePost, " exit $rc; fi\n", "exec \"$XAR_SN_CLI\" \"$@\"\n"),
	)
	return sysExec([]any{"chmod", "--", "755", path}, "")
}

// Run one snapshot case with wrapper `wcli` (run, run again, --build-only and the built binary), true when every run
// prints `want`; `detail` collects the outputs for the failure report.
// local
// !caps: (!io !fs !exec !try)
func xarStSnapCase(cli string, base XarStrlist, dir string, wcli string, extra XarStrlist, script string, want string) any {
	env := []any{"/usr/bin/env", alCat("XAR_SN_DIR=", dir), alCat("XAR_SN_CLI=", cli)}
	args := append([]any{"--cli", wcli, "--cache-dir", xarPathJoin(dir, "cache")}, extra)
	r1 := xarStExec(append(env, append(base, append(args, []any{script}))))
	r2 := xarStExec(append(env, append(base, append(args, []any{script}))))
	b := xarStExec(append(env, append(base, append(args, []any{"--build-only", script}))))
	d := func() any { if alTruthy(xarMRc0(b)) { return xarStExec([]any{xarMOut1(b)}) }; return []any{1, "", "", 0} }()
	return alCons(alAnd(
		xarMOkOut(r1, want),
		func() any {
			return alAnd(xarMOkOut(r2, want), func() any { return xarMOkOut(d, want) })
		},
	), alCat("run1=", xarMOut1(r1), " run2=", xarMOut1(r2), " built=", xarMOut1(d), " ", alVecGetOr(r1, 2, "")))
}

// Run self-test checks 29 and 30: the binary cached under a key is built from exactly the sources the key hashes, even
// when, during the first compile only, the symlinked script is retargeted to another file and back (#29) or a module
// shadowing the --lib-dir one appears in the script's directory and is removed again (#30).
// local
// !caps: (!io !fs !exec !try)
func xarStRunSnapshotChecks(cli string, base XarStrlist, work string, st0 []int64) []int64 {
	slDir := xarPathJoin(work, "snaplink")
	shDir := xarPathJoin(work, "snapshadow")
	shLib := xarPathJoin(shDir, "lib")
	_md := func() any {
		sysMkdir(slDir)
		sysMkdir(shDir)
		sysMkdir(shLib)
		return sysMkdir(xarPathJoin(shLib, "ab"))
	}()
	_w1 := writeFile(xarPathJoin(slDir, "s1.aln"), "(def xa-cli-main () !io\n  (print \"S1\")\n  0)\n")
	_w2 := writeFile(xarPathJoin(slDir, "s2.aln"), "(def xa-cli-main () !io\n  (print \"S2\")\n  0)\n")
	_ln := sysExec([]any{"ln", "-s", "--", "s1.aln", xarPathJoin(slDir, "app.aln")}, "")
	slCli := xarPathJoin(slDir, "swapcli")
	_c1 := xarStWriteOnceCli(slCli, "ln -sfn s2.aln \"$D/app.aln\";", "ln -sfn s1.aln \"$D/app.aln\";")
	r29 := xarStSnapCase(cli, base, slDir, slCli, nil, xarPathJoin(slDir, "app.aln"), "S1\n")
	st29 := xarStRecord(
		alHead(r29),
		"script symlink retargeted and restored mid-compile never caches the other file",
		func() any { if alTruthy(alHead(r29)) { return "compiled the hashed snapshot of the symlink target" }; return alTail(r29) }(),
		st0,
	)
	_wl := writeFile(
		xarPathJoin(xarPathJoin(shLib, "ab"), "leaf.aln"),
		"(module ab.leaf\n  (export leaf)\n  (def leaf () 10))\n",
	)
	_ws := writeFile(
		xarPathJoin(shDir, "app.aln"),
		"(import ab.leaf)\n(def xa-cli-main () !io\n  (print (str (leaf)))\n  0)\n",
	)
	shCli := xarPathJoin(shDir, "shadowcli")
	_c2 := xarStWriteOnceCli(
		shCli,
		"mkdir -p -- \"$D/ab\"; printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 99))' > \"$D/ab/leaf.aln\";",
		"rm -rf -- \"$D/ab\";",
	)
	r30 := xarStSnapCase(
		cli,
		base,
		shDir,
		shCli,
		[]any{"--lib-dir", shLib},
		xarPathJoin(shDir, "app.aln"),
		"10\n",
	)
	return xarStRecord(
		alHead(r30),
		"module shadowing a --lib-dir module in the script directory mid-compile never caches it",
		func() any { if alTruthy(alHead(r30)) { return "compiled the hashed --lib-dir module snapshot" }; return alTail(r30) }(),
		st29,
	)
}

// Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency.
// !caps: (!io !fs !exec !try)
func xarStRunSafetyAndSpeed(base XarStrlist, work string, cacheDir string, st0 []int64) []int64 {
	pureScript := xarPathJoin(work, "pure_ok.aln")
	ioScript := xarPathJoin(work, "io_need.aln")
	ccScript := xarPathJoin(work, "contracts.aln")
	fastScript := xarPathJoin(work, "fast_hello.aln")
	writeFile(pureScript, "(def xa-cli-main ()\n  0)\n")
	writeFile(ioScript, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n")
	writeFile(
		ccScript,
		alCat("(def pos-inc (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 0))\n", "  (+ x 1))\n", "(def bad-ens (x)\n", "  (requires (> x 0))\n", "  (ensures (> result 100))\n", "  (+ x 1))\n", "(def xa-cli-main () !io\n", "  (let ((a (cdr (sys-argv))))\n", "    (cond\n", "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n", "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n", "      (t (print (pos-inc 5)) 0))))\n"),
	)
	writeFile(fastScript, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n")
	r10Pure := xarMStRun(base, "--cache-dir", cacheDir, "--caps", "none", pureScript)
	r10Io := xarMStRun(base, "--cache-dir", cacheDir, "--caps", "none", ioScript)
	r10IoOk := xarMStRun(base, "--cache-dir", cacheDir, "--caps", "io", ioScript)
	ok10 := alAnd(
		xarMRc0(r10Pure),
		func() any {
			return alAnd(
				xarMFailHas(r10Io, "Capability error"),
				func() any {
					return xarMOkOut(r10IoOk, "io-ok\n")
				},
			)
		},
	)
	st10 := xarStRecord(
		ok10,
		"--caps static isolation (pure ok, !io rejected under none)",
		alCat("pure=", xarMRcStr(r10Pure), ", io/none=", xarMRcStr(r10Io), ", io/io=", xarMRcStr(r10IoOk)),
		st0,
	)
	r11Ok := xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", ccScript)
	r11Req := xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", ccScript, "req")
	r11Ens := xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", ccScript, "ens")
	ok11 := alAnd(
		xarMOkOut(r11Ok, "6\n"),
		func() any {
			return alAnd(
				xarMFailHas(r11Req, "Contract violation"),
				func() any {
					return xarMFailHas(r11Ens, "Contract violation")
				},
			)
		},
	)
	st11 := xarStRecord(
		ok11,
		"--check-contracts catches requires & ensures violations",
		alCat("ok=", xarMRcStr(r11Ok), ", req=", xarMRcStr(r11Req), ", ens=", xarMRcStr(r11Ens)),
		st10,
	)
	bBase := xarMStRun(base, "--cache-dir", cacheDir, "--build-only", ioScript)
	bO2 := xarMStRun(base, "--cache-dir", cacheDir, "-O2", "--build-only", ioScript)
	bCaps := xarMStRun(base, "--cache-dir", cacheDir, "--caps", "io", "--build-only", ioScript)
	bCc := xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", "--build-only", ioScript)
	bShk := xarMStRun(base, "--cache-dir", cacheDir, "--shake", "--build-only", ioScript)
	bFst := xarMStRun(base, "--cache-dir", cacheDir, "--fast", "--build-only", ioScript)
	paths12 := []any{
		xarMOut1(bBase),
		xarMOut1(bO2),
		xarMOut1(bCaps),
		xarMOut1(bCc),
		xarMOut1(bShk),
		xarMOut1(bFst),
	}
	stB0 := sysLstat(alHead(paths12))
	stS0 := sysLstat(alCat(alHead(paths12), ".sha256"))
	ok12 := alAnd(
		xarMRc0(bBase),
		func() any {
			return alAnd(
				xarMRc0(bO2),
				func() any {
					return alAnd(
						xarMRc0(bCaps),
						func() any {
							return alAnd(
								xarMRc0(bCc),
								func() any {
									return alAnd(
										xarMRc0(bShk),
										func() any {
											return alAnd(
												xarMRc0(bFst),
												func() any {
													return alAnd(
														xarStAllDistinctP(paths12),
														func() any {
															return alAnd(
																xarRegStatP(stB0),
																func() any {
																	return alAnd(
																		((nth(2, stB0) & 4095) == 448),
																		func() any {
																			return alAnd(xarRegStatP(stS0), func() any { return ((nth(2, stS0) & 4095) == 384) })
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	st12 := xarStRecord(
		ok12,
		"distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast",
		func() any { if alTruthy(ok12) { return "6 distinct 0700/0600 entries" }; return "cache key collision or build error" }(),
		st11,
	)
	spScript := xarPathJoin(work, "script_path_check.aln")
	_wsp := writeFile(
		spScript,
		"(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n",
	)
	r13Sp := xarMStRun(base, "--cache-dir", cacheDir, spScript)
	wantSp := xarRealpath(spScript)
	r13Cold := xarMStRun(base, "--cache-dir", cacheDir, fastScript)
	r13Warm := xarMStRun(base, "--cache-dir", cacheDir, fastScript)
	ok13 := alAnd(
		xarMRc0(r13Sp),
		func() any {
			return alAnd(
				(!(wantSp == nil)),
				func() any {
					return alAnd(
						alEqual(xarMOut1(r13Sp), wantSp),
						func() any {
							return alAnd(
								xarMOkOut(r13Cold, "fast-ok\n"),
								func() any {
									return alAnd(
										xarMOkOut(r13Warm, "fast-ok\n"),
										func() any {
											return ((alVecGetOr(r13Warm, 3, 0) < alVecGetOr(r13Cold, 3, 0)) &&
												(alVecGetOr(r13Warm, 3, 0) < 50000000))
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	st13 := xarStRecord(
		ok13,
		"fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH",
		alCat("cold=", xarFormatMs(alVecGetOr(r13Cold, 3, 0)), "ms, warm=", xarFormatMs(alVecGetOr(r13Warm, 3, 0)), "ms"),
		st12,
	)
	return st13
}

// Run core self-tests 1-8: cold/warm caching, invalidation, args, exit codes, --build-only, and --no-cache.
// local
// !caps: (!io !fs !exec !try)
func xarStRunCoreChecks(base XarStrlist, rawBase XarStrlist, work string, libDir string, cacheDir string, tmpRoot string, modLeaf string, appScript string, argsScript string, exitScript string) []int64 {
	unusedCache := xarPathJoin(work, "unused_nocache_dir")
	cmdApp := append(base, []any{"--lib-dir", libDir, "--cache-dir", cacheDir, appScript})
	r1 := xarStExec(cmdApp)
	b1 := xarMStRun(base, "--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript)
	bin1 := xarTrim(alVecGetOr(b1, 1, ""))
	stamp1 := xarStStamp("%i:%Z", bin1)
	ok1 := alAnd(
		xarMOkOut(r1, "val=15\n"),
		func() any {
			return alAnd(
				xarMRc0(b1),
				func() any {
					return alAnd(xarRegularFileP(bin1), func() any { return xarRegularFileP(alCat(bin1, ".sha256")) })
				},
			)
		},
	)
	st1 := xarStRecord(
		ok1,
		"cold compile + transitive --lib-dir import",
		alCat("cold=", xarFormatMs(alVecGetOr(r1, 3, 0)), "ms"),
		[]any{0, 0},
	)
	r2 := xarStExec(cmdApp)
	stamp2 := xarStStamp("%i:%Z", bin1)
	ok2 := alAnd(
		xarMOkOut(r2, "val=15\n"),
		func() any {
			return ((alLen(stamp1) > 0) &&
				alEqual(stamp1, stamp2) &&
				(alVecGetOr(r2, 3, 0) < alVecGetOr(r1, 3, 0)))
		},
	)
	st2 := xarStRecord(
		ok2,
		"warm cache hit (reused + faster)",
		alCat("warm=", xarFormatMs(alVecGetOr(r2, 3, 0)), "ms vs cold=", xarFormatMs(alVecGetOr(r1, 3, 0)), "ms"),
		st1,
	)
	writeFile(
		appScript,
		"(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n",
	)
	r3 := xarStExec(cmdApp)
	b3 := xarMStRun(base, "--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript)
	bin3 := xarTrim(alVecGetOr(b3, 1, ""))
	ok3 := alAnd(xarMOkOut(r3, "val2=15\n"), func() any { return (!(alEqual(bin3, bin1))) })
	st3 := xarStRecord(
		ok3,
		"cache invalidation on script change",
		func() any { if alTruthy(ok3) { return "new cache key" }; return alCat("out=", alVecGetOr(r3, 1, "")) }(),
		st2,
	)
	writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n")
	r4 := xarStExec(cmdApp)
	b4 := xarMStRun(base, "--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript)
	bin4 := xarTrim(alVecGetOr(b4, 1, ""))
	ok4 := alAnd(xarMOkOut(r4, "val2=42\n"), func() any { return (!(alEqual(bin4, bin3))) })
	st4 := xarStRecord(
		ok4,
		"cache invalidation on transitive module change",
		func() any { if alTruthy(ok4) { return "new cache key" }; return alCat("out=", alVecGetOr(r4, 1, "")) }(),
		st3,
	)
	r5a := xarMStRun(
		base,
		"--cache-dir",
		cacheDir,
		argsScript,
		"--help",
		"--unknown",
		"-h",
		"--",
		"-j",
		"4",
	)
	r5b := xarMStRun(base, "--cache-dir", cacheDir, "--", argsScript, "--help")
	ok5 := alAnd(
		xarMOkOut(r5a, "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n"),
		func() any {
			return xarMOkOut(r5b, "(\"--help\")\n")
		},
	)
	st5 := xarStRecord(
		ok5,
		"verbatim argument forwarding (--help/--unknown/--)",
		func() any { if alTruthy(ok5) { return "forwarded exact" }; return alCat("out=", alVecGetOr(r5a, 1, "")) }(),
		st4,
	)
	e0 := xarMStRun(base, "--cache-dir", cacheDir, exitScript, "0")
	e1 := xarMStRun(base, "--cache-dir", cacheDir, exitScript, "1")
	e2 := xarMStRun(base, "--cache-dir", cacheDir, exitScript, "2")
	e42 := xarMStRun(base, "--cache-dir", cacheDir, exitScript, "42")
	ok6 := alAnd(
		xarMRc0(e0),
		func() any {
			return ((alVecGetOr(e1, 0, 0) == 1) && (alVecGetOr(e2, 0, 0) == 2) && (alVecGetOr(e42, 0, 0) == 42))
		},
	)
	st6 := xarStRecord(
		ok6,
		"exact exit code propagation (0, 1, 2, 42)",
		alCat(xarMRcStr(e0), ",", xarMRcStr(e1), ",", xarMRcStr(e2), ",", xarMRcStr(e42)),
		st5,
	)
	b7 := xarMStRun(base, "--cache-dir", cacheDir, "--build-only", argsScript)
	bin7 := xarMOut1(b7)
	d7 := func() any { if (alTruthy(xarMRc0(b7)) && alTruthy(xarAbsPathP(bin7)) && alTruthy(xarExecutableP(bin7))) { return xarStExec([]any{bin7, "direct", "--ok"}) }; return []any{1, "", "", 0} }()
	bad7 := xarMStRun(base, "--build-only", "--no-cache", argsScript)
	gcOk := alAnd(
		alHead(xarParseArgsLoop([]any{"--gc-size", "4294967296", argsScript}, xarDefaultOpts())),
		func() any {
			return alAnd(
				alHead(xarParseArgsLoop([]any{"--gc-size", "0", argsScript}, xarDefaultOpts())),
				func() any {
					return ((alHead(xarParseArgsLoop([]any{"--gc-size", "4294967297", argsScript}, xarDefaultOpts())) == nil) &&
						(alHead(xarParseArgsLoop([]any{"--gc-size", "2305843009213693953", argsScript}, xarDefaultOpts())) == nil) &&
						(alHead(xarParseArgsLoop([]any{"--gc-thresh", "999999999999999999999999", argsScript}, xarDefaultOpts())) == nil))
				},
			)
		},
	)
	ok7 := alAnd(
		xarMRc0(b7),
		func() any {
			return alAnd(
				xarMOkOut(d7, "(\"direct\" \"--ok\")\n"),
				func() any {
					return alAnd((alVecGetOr(bad7, 0, 0) == 2), func() any { return gcOk })
				},
			)
		},
	)
	st7 := xarStRecord(
		ok7,
		"--build-only direct exec, --no-cache conflict & --gc-size 0..4294967296 bound",
		func() any { if alTruthy(ok7) { return "verified" }; return alCat("rc=", xarMRcStr(b7), "/", xarMRcStr(d7), "/", xarMRcStr(bad7)) }(),
		st6,
	)
	r8a := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", argsScript, "nocache"}))
	left8a := xarStDirEntryCount(tmpRoot)
	r8b := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", exitScript, "42"}))
	left8b := xarStDirEntryCount(tmpRoot)
	r8c := xarStExecEnvNocache(
		tmpRoot,
		append(rawBase, []any{"--cache-dir", unusedCache, argsScript, "env-nocache"}),
	)
	left8c := xarStDirEntryCount(tmpRoot)
	r8d := xarStExecEnvNocache(
		tmpRoot,
		append(rawBase, []any{"--cache-dir", cacheDir, "--build-only", argsScript}),
	)
	ok8 := alAnd(
		xarMOkOut(r8a, "(\"nocache\")\n"),
		func() any {
			return alAnd(
				(left8a == 0),
				func() any {
					return alAnd(
						(alVecGetOr(r8b, 0, 0) == 42),
						func() any {
							return alAnd(
								(left8b == 0),
								func() any {
									return alAnd(
										xarMOkOut(r8c, "(\"env-nocache\")\n"),
										func() any {
											return alAnd(
												(left8c == 0),
												func() any {
													return alAnd(
														(!alTruthy(xarDirP(unusedCache))),
														func() any {
															return alAnd(xarMRc0(r8d), func() any { return xarRegularFileP(xarMOut1(r8d)) })
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStRecord(
		ok8,
		"--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup",
		alCat("leftover=", alStr(left8a), ",", alStr(left8b), ",", alStr(left8c)),
		st7,
	)
}

// Run self-test 9: cache and module symlink guards (fail closed on symlinked cache/lib paths, allow symlinked CWD).
// local
// !caps: (!io !fs !exec !try)
func xarStRunSymlinkChecks(base XarStrlist, work string, cacheDir string, realSymTgt string, symCache string, symWork string, argsScript string, st8 []int64) []int64 {
	r9a := xarMStRun(base, "--cache-dir", symCache, argsScript)
	r9b := xarMStRun(base, "--cache-dir", alCat(symCache, " "), argsScript)
	r9c := xarMStRunIn(symCache, base, "--cache-dir", "relcache", argsScript)
	r9e := xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../sym_cache/sub"), argsScript)
	dangSym := xarPathJoin(work, "dang_sym")
	_ds9 := sysExec([]any{"ln", "-s", xarPathJoin(realSymTgt, "nonexistent"), dangSym}, "")
	r9j := xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../sym_cache/.."), argsScript)
	r9k := xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../dang_sym/.."), argsScript)
	r9l := xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../dang_sym/../sub"), argsScript)
	sgidParent := xarPathJoin(work, "sgid_parent")
	_sg1 := sysMkdir(sgidParent)
	_sg2 := sysExec([]any{"chmod", "--", "2755", sgidParent}, "")
	r9d := xarMStRun(base, "--cache-dir", xarPathJoin(sgidParent, "subcache"), argsScript, "sgid-ok")
	realCwd9 := xarPathJoin(work, "real_cwd9")
	dangPwd9 := xarPathJoin(work, "dangling_pwd9")
	_rc9 := sysMkdir(realCwd9)
	_dp9 := sysExec([]any{"ln", "-s", xarPathJoin(work, "no_such_dir/../real_cwd9"), dangPwd9}, "")
	r9f := xarStExec(
		append(
			[]any{
				"/bin/sh",
				"-c",
				"CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
				"_",
				realCwd9,
				dangPwd9,
			},
			base,
			[]any{"--cache-dir", "okcache", argsScript, "dpwd-ok"},
		),
	)
	r9g := xarMStRunIn(symWork, base, "--lib-dir", "lib", "--cache-dir", cacheDir, "./app.aln")
	r9h := xarMStRunIn(work, base, "--lib-dir", "sym_lib", "--cache-dir", cacheDir, "./app.aln")
	r9i := xarMStRunIn(work, base, "--lib-dir", "ghost/../sym_lib", "--cache-dir", cacheDir, "./app.aln")
	r9m := xarMStRunIn(
		work,
		base,
		"--lib-dir",
		"ghost/../sym_lib/../lib",
		"--cache-dir",
		cacheDir,
		"./app.aln",
	)
	tgtCnt := xarStDirEntryCount(realSymTgt)
	ok9 := alAnd(
		xarMAllFailHas("symlink", r9a, r9c, r9e, r9j, r9k, r9l, r9h, r9i, r9m),
		func() any {
			return alAnd(
				xarMRc0(r9b),
				func() any {
					return alAnd(
						(tgtCnt == 0),
						func() any {
							return alAnd(
								xarMOkOut(r9d, "(\"sgid-ok\")\n"),
								func() any {
									return alAnd(xarMOkOut(r9f, "(\"dpwd-ok\")\n"), func() any { return xarMOkOut(r9g, "val2=42\n") })
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStRecord(
		ok9,
		"cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)",
		alCat("rc=", xarMRcStr(r9a), "/", xarMRcStr(r9c), "/", xarMRcStr(r9e), "/", xarMRcStr(r9g), "/", xarMRcStr(r9h), "/", xarMRcStr(r9i), ", target-entries=", alStr(tgtCnt)),
		st8,
	)
}

// Run self-tests 14-15: --no-typecheck bypass, --strict-types conflict, and typecheck-mode cache key separation.
// local
// !caps: (!io !fs !exec !try)
func xarStRunTypecheckChecks(base XarStrlist, work string, cacheDir string, tmpRoot string, argsScript string, notcScript string, st13 []int64) []int64 {
	r14a := xarMStRun(base, "--cache-dir", cacheDir, notcScript)
	r14b := xarMStRun(base, "--cache-dir", cacheDir, "--no-typecheck", notcScript)
	r14c := xarStExecTmpdir(tmpRoot, append(base, []any{"--no-cache", "--no-typecheck", notcScript}))
	b14a := xarMStRun(base, "--cache-dir", cacheDir, "--build-only", argsScript)
	b14b := xarMStRun(base, "--cache-dir", cacheDir, "--no-typecheck", "--build-only", argsScript)
	bin14a := xarMOut1(b14a)
	bin14b := xarMOut1(b14b)
	ok14 := alAnd(
		(!(alVecGetOr(r14a, 0, 0) == 0)),
		func() any {
			return alAnd(
				alOr(
					xarStrContainsP(alVecGetOr(r14a, 2, ""), "Type error"),
					func() any {
						return xarStrContainsP(alVecGetOr(r14a, 1, ""), "Type error")
					},
				),
				func() any {
					return alAnd(
						xarMOkOut(r14b, "2\n"),
						func() any {
							return alAnd(
								xarMOkOut(r14c, "2\n"),
								func() any {
									return alAnd(
										xarMRc0(b14a),
										func() any {
											return alAnd(
												xarMRc0(b14b),
												func() any {
													return alAnd(
														xarRegularFileP(bin14a),
														func() any {
															return alAnd(xarRegularFileP(bin14b), func() any { return (!(alEqual(bin14a, bin14b))) })
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	st14 := xarStRecord(
		ok14,
		"--no-typecheck bypass + cache key separation",
		func() any { if alTruthy(ok14) { return "distinct cache keys" }; return alCat("rc=", xarMRcStr(r14a), "/", xarMRcStr(r14b), "/", xarMRcStr(r14c)) }(),
		st13,
	)
	strictScript := xarPathJoin(work, "strict_ok.aln")
	_w15 := writeFile(strictScript, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n")
	r15Cf := xarMStRun(base, "--strict-types", "--no-typecheck", strictScript)
	r15Run := xarMStRun(base, "--cache-dir", cacheDir, "--strict-types", strictScript)
	b15d := xarMStRun(base, "--cache-dir", cacheDir, "--build-only", strictScript)
	b15n := xarMStRun(base, "--cache-dir", cacheDir, "--no-typecheck", "--build-only", strictScript)
	b15s := xarMStRun(base, "--cache-dir", cacheDir, "--strict-types", "--build-only", strictScript)
	bin15d := xarMOut1(b15d)
	bin15n := xarMOut1(b15n)
	bin15s := xarMOut1(b15s)
	ok15s := alAnd(
		xarMFailHas(r15Cf, "--strict-types cannot be combined with --no-typecheck"),
		func() any {
			return alAnd(
				xarMOkOut(r15Run, "strict-ok\n"),
				func() any {
					return alAnd(
						xarMRc0(b15d),
						func() any {
							return alAnd(
								xarMRc0(b15n),
								func() any {
									return alAnd(
										xarMRc0(b15s),
										func() any {
											return alAnd(
												xarRegularFileP(bin15d),
												func() any {
													return alAnd(
														xarRegularFileP(bin15n),
														func() any {
															return alAnd(
																xarRegularFileP(bin15s),
																func() any {
																	return ((!(alEqual(bin15s, bin15d))) && (!(alEqual(bin15s, bin15n))))
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	return xarStRecord(
		ok15s,
		"--strict-types flag parsing, --no-typecheck conflict, and distinct cache key",
		func() any { if alTruthy(ok15s) { return "3 distinct tc/no-tc/strict cache keys" }; return alCat("cf=", xarMRcStr(r15Cf), " run=", xarMRcStr(r15Run)) }(),
		st14,
	)
}

// Execute the 30-check built-in self-test suite in an isolated temporary workspace.
// !caps: (!io !fs !exec !try)
func xarRunSelfTest(opts XarOpts, selfExe string, selfDir string, mnts any) int64 {
	return xarLetOkWith(
		e(xarErr(e, 1)),
		(cli(
			xarResolveTool(
				alMapGetOr(opts, "cli", nil),
				selfDir,
				[]any{"alien"},
				"alien CLI",
				"--cli",
				mnts,
			),
		))(
			compiler(
				xarResolveTool(
					alMapGetOr(opts, "compiler", nil),
					selfDir,
					[]any{"alien-compiler", "xa_stage2"},
					"compiler",
					"--compiler",
					mnts,
				),
			),
			work(xarMktempDir("alien-run-selftest")),
		),
		func() any {
			procEnv := xarLoadProcEnv()
			gcSize := alMapGetOr(opts, "gc-size", nil)
			cliRp := xarRealpath(cli)
			compRp := xarRealpath(compiler)
			cliAbs := func() any { if (!(cliRp == nil)) { return cliRp }; return cli }()
			compAbs := func() any { if (!(compRp == nil)) { return compRp }; return compiler }()
			rawBase := xarStBaseCmd(selfExe, cliAbs, compAbs, gcSize)
			base := func() any { if alEqual(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1") { return append([]any{"/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"}, rawBase) }; return rawBase }()
			libDir := xarPathJoin(work, "lib")
			subDir := xarPathJoin(libDir, "sub")
			cacheDir := xarPathJoin(work, "cache")
			tmpRoot := xarPathJoin(work, "tmproot")
			realSymTgt := xarPathJoin(work, "real_cache")
			symCache := xarPathJoin(work, "sym_cache")
			symWork := xarPathJoin(work, "sym_work")
			symLib := xarPathJoin(work, "sym_lib")
			modLeaf := xarPathJoin(subDir, "leaf.aln")
			modWrap := xarPathJoin(libDir, "wrap.aln")
			appScript := xarPathJoin(work, "app.aln")
			argsScript := xarPathJoin(work, "args.aln")
			exitScript := xarPathJoin(work, "exit_code.aln")
			notcScript := xarPathJoin(work, "notc.aln")
			sysMkdir(libDir)
			sysMkdir(subDir)
			sysMkdir(tmpRoot)
			sysMkdir(realSymTgt)
			sysExec([]any{"ln", "-s", realSymTgt, symCache}, "")
			sysExec([]any{"ln", "-s", work, symWork}, "")
			sysExec([]any{"ln", "-s", libDir, symLib}, "")
			writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n")
			writeFile(
				modWrap,
				"(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n",
			)
			writeFile(
				appScript,
				"(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n",
			)
			writeFile(
				argsScript,
				"(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n",
			)
			writeFile(
				exitScript,
				"(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n",
			)
			writeFile(
				notcScript,
				"(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n",
			)
			st8 := xarStRunCoreChecks(
				base,
				rawBase,
				work,
				libDir,
				cacheDir,
				tmpRoot,
				modLeaf,
				appScript,
				argsScript,
				exitScript,
			)
			st9 := xarStRunSymlinkChecks(base, work, cacheDir, realSymTgt, symCache, symWork, argsScript, st8)
			st13 := xarStRunSafetyAndSpeed(base, work, cacheDir, st9)
			st15s := xarStRunTypecheckChecks(base, work, cacheDir, tmpRoot, argsScript, notcScript, st13)
			st23 := xarStRunAuditChecks(
				selfExe,
				cliAbs,
				compAbs,
				base,
				work,
				cacheDir,
				xarPathJoin(work, "fast_hello.aln"),
				st15s,
			)
			stFinal := xarStRunSnapshotChecks(
				cliAbs,
				base,
				work,
				xarStRunLibcacheChecks(cliAbs, base, work, xarStRunEntryChecks(cliAbs, base, work, st23)),
			)
			xarRmTempDir(work)
			print(alCat("alien-run self-test: ", alStr(alVecGetOr(stFinal, 0, 0)), " passed, ", alStr(alVecGetOr(stFinal, 1, 1)), " failed"))
			if (alVecGetOr(stFinal, 1, 1) == 0) {
				return 0
			} else {
				return 1
			}
		}(),
	)
}

