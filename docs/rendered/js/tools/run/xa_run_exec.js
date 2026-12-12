// [Alien pure view (js) | 75 fns, 0 structs | 58 effectful]
// effects: sys-exec=28
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Cold/fallback cache directory creator, symlink verifier, stale-foreign-entry purger, and mode-0700/ownership sentinel enforcer. */
/** @param {string} dir @caps !exec @returns {XarResult} */
function xarEnsureCacheDirSlow(dir) {
  const shCmd = ("IFS=' \t\n'; set -f; unset -f '[' test true pwd umask id stat chmod mkdir rm mktemp printf mv readlink 2>/dev/null; " + "unset GLOBIGNORE; PATH=/usr/bin:/bin; d=\"$1\"; " + xarShPortableFns() + "chk_pfx() { " + "p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 2; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; " + "while [ -n \"$p\" ]; do " + "seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then if os_lnk \"$cur\"; then cur=\"/private$cur\"; else printf '%s' \"$cur\"; return 2; fi; fi; " + "done; return 0; }; " + "chk_pfx \"$d\" || exit 2; " + "if [ -L \"$d\" ]; then printf '%s' \"$d\"; exit 2; fi; " + "need_purge=0; me=$(id -u) || exit 1; " + "if [ -e \"$d\" ]; then " + "[ -d \"$d\" ] || exit 3; " + "ow=$(st '%u' -- \"$d\" 2>/dev/null) || exit 1; " + "[ \"$ow\" = \"$me\" ] || exit 4; " + "if [ \"$(st '%a' -- \"$d\" 2>/dev/null)\" != \"700\" ]; then need_purge=1; fi; " + "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " + "else " + "(umask 077 && mkdir -p -- \"$d\") 2>/dev/null || exit 6; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "cm_d 0700 \"$d\" 2>/dev/null || exit 5; " + "need_purge=1; " + "fi; " + "chk_pfx \"$d\" || exit 2; " + "[ -d \"$d\" ] && [ ! -L \"$d\" ] || exit 2; " + "[ \"$(st '%u:%a' -- \"$d\" 2>/dev/null)\" = \"$me:700\" ] || exit 5; " + "sent=\"$d/.alien-run-v2-owner\"; " + "if [ ! -f \"$sent\" ] || [ -L \"$sent\" ] || [ \"$(st '%u:%a:%h' -- \"$sent\" 2>/dev/null)\" != \"$me:600:1\" ]; then need_purge=1; fi; " + "if [ \"$need_purge\" = 1 ]; then " + "set +f; for f in \"$d\"/script-* \"$d\"/.hint-*; do set -f; " + "[ -e \"$f\" ] || [ -L \"$f\" ] || continue; " + "if [ -L \"$f\" ] || [ \"$(st '%u:%h' -- \"$f\" 2>/dev/null)\" != \"$me:1\" ]; then rm -f -- \"$f\" 2>/dev/null || true; fi; " + "done; set -f; " + "tmp_s=$(mktemp -- \"$d/.tmp.owner.XXXXXX\" 2>/dev/null) || exit 5; " + "chmod -- 0600 \"$tmp_s\" 2>/dev/null && printf '%s\\n' \"$me\" > \"$tmp_s\" && mv -f -- \"$tmp_s\" \"$sent\" 2>/dev/null || { rm -f -- \"$tmp_s\" 2>/dev/null; exit 5; }; " + "fi; " + "readlink -f -- \"$d\"");
  const ex = sysExec(xarSafeShArgv(shCmd, ["_", dir]), "");
  const rc = nth(0n, ex);
  const out = xarStripOneNl(nth(1n, ex));
  if (((rc === 0n) && al_truthy(xarAbsPathP(out)))) {
    return cons(true, out);
  } else if ((rc === 2n)) {
    return cons(
      null,
      ("Security error: refusing symlinked cache directory: " + ((al_len(out) > 0n) ? out : dir))
    );
  } else if ((rc === 3n)) {
    return cons(null, ("cache directory path is not a directory: " + dir));
  } else if ((rc === 4n)) {
    return cons(null, ("Security error: cache directory not owned by current user: " + dir));
  } else if ((rc === 5n)) {
    return cons(null, ("Security error: failed to enforce mode 0700 on cache directory: " + dir));
  } else if ((rc === 6n)) {
    return cons(null, ("failed to create cache directory: " + dir));
  } else {
    return cons(null, ("failed to validate cache directory: " + dir));
  }
}

/** Check whether a mode-0600 nlink=1 ownership sentinel inside cache-dir matches the current euid on a POSIX-DAC mount. */
/** @param {string} canonDir @param {XarVecres} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {boolean} */
function xarCacheSentinelOkP(canonDir, procSt, mnts) {
  if ((!(al_truthy(al_vec_get_or(procSt, 2n, null)) && al_truthy(xarPosixDacMountP(mnts, canonDir))))) {
    return null;
  } else {
    const uidStr = al_vec_get_or(procSt, 1n, "");
    const sent = xarPathJoin(canonDir, ".alien-run-v2-owner");
    const st1 = sysLstat(sent);
    if ((!(al_truthy(xarRegStatP(st1)) && ((nth(2n, st1) & 4095n) === 384n)))) {
      return null;
    } else {
      const bs = xarStatBatch(null, [canonDir, sent]);
      if (((head(bs) === null) ||
        (!(al_truthy(xarStatRecDir0700P(nth(0n, tail(bs)), uidStr)))) ||
        (!(al_truthy(xarStatRecRegP(nth(1n, tail(bs)), uidStr, 384n)))))) {
        return null;
      } else {
        const sr = xarTryMmapFile(sent);
        if ((head(sr) === null)) {
          return null;
        } else {
          const st2 = sysLstat(sent);
          return (al_equal(st1, st2) && al_equal(xarTrim(tail(sr)), uidStr));
        }
      }
    }
  }
}

/** Validate or create a mode-0700 user-owned non-symlink cache directory; verified hits avoid the shell via lstat + direct stat + sentinel. */
/** @param {unknown} dir @param {unknown} procEnv @param {XarVecres} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarEnsureCacheDir(dir, procEnv, procSt, mnts) {
  if (((dir === null) || (al_len(dir) === 0n) || al_truthy(xarHasBadCtrlP(dir)))) {
    return cons(null, "invalid cache directory path");
  } else {
    const shit = xarPathSymlinkHit(dir, procEnv);
    if ((!(shit === null))) {
      return cons(null, ("Security error: refusing symlinked cache directory: " + shit));
    } else {
      const clean = xarStripTrailingSlashes(dir, al_len(dir));
      const st = sysLstat(clean);
      if ((al_truthy(xarDirStatP(st)) &&
        ((nth(2n, st) & 4095n) === 448n) &&
        al_truthy(al_vec_get_or(procSt, 2n, null)))) {
        const rp = xarRealpath(clean);
        if (((!(rp === null)) && al_truthy(xarCacheSentinelOkP(rp, procSt, mnts)))) {
          return cons(true, rp);
        } else {
          return xarEnsureCacheDirSlow(dir);
        }
      } else {
        return xarEnsureCacheDirSlow(dir);
      }
    }
  }
}

/** Compute the per-user fallback cache path ${TMPDIR:-/tmp}/alien-script-cache-<uid> using /proc/self data (zero forks). */
/** @param {unknown} procEnv @param {XarVecres} procSt @caps !exec @returns {XarResult} */
function xarDefaultTmpCache(procEnv, procSt) {
  if ((al_truthy(al_vec_get_or(procSt, 0n, null)) && (!(al_vec_get_or(procSt, 1n, null) === null)))) {
    const tdRaw = xarGetenv(procEnv, "TMPDIR");
    const td = (((!(tdRaw === null)) && (al_len(tdRaw) > 0n)) ? tdRaw : "/tmp");
    return cons(true, (td + "/alien-script-cache-" + al_vec_get_or(procSt, 1n, "")));
  } else {
    const ex = sysExec(
      xarSafeShArgv(
        "IFS=' \t\n'; set -f; unset -f id printf 2>/dev/null; PATH=/usr/bin:/bin; printf '%s/alien-script-cache-%s' \"${TMPDIR:-/tmp}\" \"$(id -u)\"",
        null
      ),
      ""
    );
    const out = nth(1n, ex);
    if (((nth(0n, ex) === 0n) && (al_len(out) > 0n))) {
      return cons(true, out);
    } else {
      return cons(null, "failed to determine default temporary cache directory");
    }
  }
}

/** Resolve and validate the binary cache directory from --cache-dir, $ALIEN_SCRIPT_CACHE, <repo>/.build_cache/scripts, or $TMPDIR. */
/** @param {unknown} explicit @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecres} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarResult} */
function xarResolveCacheDir(explicit, repoRoot, procEnv, procSt, mnts) {
  if ((!(explicit === null))) {
    return xarEnsureCacheDir(explicit, procEnv, procSt, mnts);
  } else {
    const envC = xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE");
    if (((!(envC === null)) && (al_len(envC) > 0n))) {
      return xarEnsureCacheDir(envC, procEnv, procSt, mnts);
    } else if ((!(repoRoot === null))) {
      const repoC = xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts");
      const r = xarEnsureCacheDir(repoC, procEnv, procSt, mnts);
      if (al_truthy(head(r))) {
        return r;
      } else if (al_truthy(xarStrContainsP(tail(r), "Security error"))) {
        return r;
      } else {
        return xarLetOk(
          (tmpC(xarDefaultTmpCache(procEnv, procSt)))(),
          xarEnsureCacheDir(tmpC, procEnv, procSt, mnts)
        );
      }
    } else {
      return xarLetOk(
        (tmpC(xarDefaultTmpCache(procEnv, procSt)))(),
        xarEnsureCacheDir(tmpC, procEnv, procSt, mnts)
      );
    }
  }
}

/** Privileged/non-POSIX-mount ownership check verifying cache-dir, entry, and sidecar are owned by current uid with nlink=1. */
/** @param {string} cacheDir @param {string} entry @param {string} sidecar @caps !exec @returns {boolean} */
function xarCacheCheckOwnersSlow(cacheDir, entry, sidecar) {
  const shCmd = ("IFS=' \t\n'; set -f; unset -f '[' test id stat 2>/dev/null; PATH=/usr/bin:/bin; " + xarShPortableFns() + "me=$(id -u) || exit 1; " + "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ \"$(st '%u:%a' -- \"$1\" 2>/dev/null)\" = \"$me:700\" ] || exit 1; " + "[ -f \"$2\" ] && [ ! -L \"$2\" ] && [ -x \"$2\" ] && [ \"$(st '%u:%h' -- \"$2\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; " + "[ -f \"$3\" ] && [ ! -L \"$3\" ] && [ \"$(st '%u:%h' -- \"$3\" 2>/dev/null)\" = \"$me:1\" ] || exit 1; exit 0");
  const ex = sysExec(xarSafeShArgv(shCmd, ["_", cacheDir, entry, sidecar]), "");
  return al_bool((nth(0n, ex) === 0n));
}

/** Verify an existing cached binary and its .sha256 sidecar, enforcing uid ownership and nlink == 1 plus sha256 integrity. */
/** @param {string} cacheDir @param {string} key @param {XarVecres} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {unknown} */
function xarCacheCheck(cacheDir, key, procSt, mnts) {
  const entry = xarPathJoin(cacheDir, ("script-" + key));
  const sidecar = (entry + ".sha256");
  const stDir = sysLstat(cacheDir);
  const stBin = sysLstat(entry);
  const stSha = sysLstat(sidecar);
  if ((!(al_truthy(xarDirStatP(stDir)) &&
    ((nth(2n, stDir) & 4095n) === 448n) &&
    al_truthy(xarRegStatP(stBin)) &&
    ((nth(2n, stBin) & 4095n) === 448n) &&
    al_truthy(xarRegStatP(stSha)) &&
    ((nth(2n, stSha) & 4095n) === 384n)))) {
    return null;
  } else {
    const ownOk = (
      (al_truthy(al_vec_get_or(procSt, 2n, null)) && al_truthy(xarPosixDacMountP(mnts, cacheDir)))
        ? (() => {
          const uidStr = al_vec_get_or(procSt, 1n, "");
          const bs = xarStatBatch(null, [cacheDir, entry, sidecar]);
          return (
            al_truthy(head(bs))
              ? (
                al_truthy(xarStatRecDir0700P(nth(0n, tail(bs)), uidStr))
                  ? (
                    al_truthy(xarStatRecRegP(nth(1n, tail(bs)), uidStr, 448n))
                      ? xarStatRecRegP(nth(2n, tail(bs)), uidStr, 384n)
                      : null
                  )
                  : null
              )
              : null
          );
        })()
        : xarCacheCheckOwnersSlow(cacheDir, entry, sidecar)
    );
    if ((!al_truthy(ownOk))) {
      return null;
    } else {
      const sr = xarTryMmapFile(sidecar);
      if (((head(sr) === null) || (!(al_equal(stSha, sysLstat(sidecar)))))) {
        return null;
      } else {
        const want = xarTrim(tail(sr));
        if ((!al_truthy(xarHex64P(want)))) {
          return null;
        } else {
          const br = xarTryMmapFile(entry);
          if (((head(br) === null) || (!(al_equal(stBin, sysLstat(entry)))))) {
            return null;
          } else if (al_equal(want, xarSha256Hex(tail(br)))) {
            return cons(true, entry);
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Build the argv list for invoking the alien CLI to compile a script with all safety, typecheck, and optimization flags. */
/** @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @param {string} outBin @returns {XarStrlist} */
function xarBuildAlienCmd(cli, compiler, libDir, opts, scriptPath, outBin) {
  const p0 = [cli, "--compiler", compiler];
  const p1 = ((!(libDir === null)) ? append(p0, ["--lib-dir", libDir]) : p0);
  const p2 = (al_truthy(al_map_get_or(opts, "o2", null)) ? append(p1, ["-O2"]) : p1);
  const p3 = (al_truthy(al_map_get_or(opts, "no-typecheck", null)) ? append(p2, ["--no-typecheck"]) : (al_truthy(al_map_get_or(opts, "strict-types", null)) ? append(p2, ["--strict-types"]) : p2));
  const caps = al_map_get_or(opts, "caps", null);
  const p4 = ((!(caps === null)) ? append(p3, ["--caps", caps]) : p3);
  const p5 = (
    al_truthy(al_map_get_or(opts, "check-contracts", null))
      ? append(p4, ["--check-contracts"])
      : p4
  );
  const p6 = (al_truthy(al_map_get_or(opts, "fast", null)) ? append(p5, ["--fast"]) : p5);
  const p7 = (al_truthy(al_map_get_or(opts, "shake", null)) ? append(p6, ["--shake"]) : p6);
  const safeScript = (
    (al_truthy(xarStartsWithDashP(scriptPath)) &&
      (xarLastSlash(scriptPath, al_wrap((al_len(scriptPath) - 1n))) < 0n))
      ? ("./" + scriptPath)
      : scriptPath
  );
  return append(p7, ["--file", safeScript, "--bin", outBin]);
}

/** Invoke the alien CLI to compile script-path into out-bin, returning #(ok nil) or #(err rc out err). */
/** @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @param {string} outBin @caps !exec @returns {XarVecres} */
function xarCompileToBin(cli, compiler, libDir, opts, scriptPath, outBin) {
  const cmd = xarBuildAlienCmd(cli, compiler, libDir, opts, scriptPath, outBin);
  const argv = xarShellArgv(append(["exec \"$@\"", "_"], cmd));
  const ex = sysExec(argv, "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  if ((rc === 0n)) {
    return [sym("ok"), null];
  } else {
    return [sym("err"), xarNormRc(rc), out, err];
  }
}

/** Enforce an exact permission mode on a staged regular file and re-verify via sys-lstat after chmod. */
/** @param {string} path @param {bigint} wantMode @param {string} octStr @caps (!fs-ro !exec) @returns {boolean} */
function xarEnsureFileMode(path, wantMode, octStr) {
  const st = sysLstat(path);
  if ((!al_truthy(xarRegStatP(st)))) {
    return null;
  } else if (((nth(2n, st) & 4095n) === wantMode)) {
    return true;
  } else if ((!(nth(0n, sysExec(["chmod", "--", octStr, path], "")) === 0n))) {
    return null;
  } else {
    const st2 = sysLstat(path);
    return (al_truthy(xarRegStatP(st2)) ? al_bool(((nth(2n, st2) & 4095n) === wantMode)) : null);
  }
}

/** Best-effort atomically write a mode-0600 speculative hint file inside stage-dir and rename it into cache-dir. */
/** @param {string} stageDir @param {string} cacheDir @param {unknown} hintKey @param {string} fullKey @caps (!fs !exec !try) @returns {unknown} */
function xarPublishHintInStage(stageDir, cacheDir, hintKey, fullKey) {
  if (((hintKey === null) || (al_len(hintKey) === 0n))) {
    return null;
  } else {
    const stagedHint = xarPathJoin(stageDir, "script.hint");
    const hintPath = xarPathJoin(cacheDir, (".hint-" + hintKey));
    const wh = xaTry(
      (() => {
        return bytesWriteFile((fullKey + "\n"), stagedHint, 384n);
      })
    );
    if ((al_eq(al_vec_get_or(wh, 0n, sym("err")), sym("ok")) &&
      al_truthy(xarEnsureFileMode(stagedHint, 384n, "00600")))) {
      const _r = xaTry(
        (() => {
          return sysRename(stagedHint, hintPath);
        })
      );
      return null;
    } else {
      return null;
    }
  }
}

/** Best-effort atomically refresh a missing or stale mode-0600 speculative hint file inside cache-dir without forking. */
/** @param {string} cacheDir @param {unknown} hintKey @param {string} fullKey @caps (!io !fs !try) @returns {unknown} */
function xarRefreshHintBestEffort(cacheDir, hintKey, fullKey) {
  if (((hintKey === null) || (al_len(hintKey) === 0n))) {
    return null;
  } else {
    const hintPath = xarPathJoin(cacheDir, (".hint-" + hintKey));
    const tmpPath = xarPathJoin(cacheDir, (".tmp.hint-" + al_str(sysTimeNs())));
    const wh = xaTry(
      (() => {
        return bytesWriteFile((fullKey + "\n"), tmpPath, 384n);
      })
    );
    if (al_eq(al_vec_get_or(wh, 0n, sym("err")), sym("ok"))) {
      const st = sysLstat(tmpPath);
      if ((al_truthy(xarRegStatP(st)) && ((nth(2n, st) & 4095n) === 384n))) {
        const rn = xaTry(
          (() => {
            return sysRename(tmpPath, hintPath);
          })
        );
        if ((al_eq(al_vec_get_or(rn, 0n, sym("err")), sym("ok")) && al_truthy(al_vec_get_or(rn, 1n, null)))) {
          return null;
        } else {
          const _u = xaTry(
            (() => {
              return sysUnlink(tmpPath);
            })
          );
          return null;
        }
      } else {
        const _u = xaTry(
          (() => {
            return sysUnlink(tmpPath);
          })
        );
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * True when the script and every transitively imported module still hash to key after compilation, proving the
 * compiler read the exact sources the key covers (a concurrent edit must never be cached under the old key).
 */
// local
/** @param {string} key @param {XarOpts} opts @param {string} toolFp @param {string} scriptPath @param {unknown} libDir @caps (!fs-ro !try) @returns {boolean} */
function xarSourcesStillMatchP(key, opts, toolFp, scriptPath, libDir) {
  const dr = xarCollectScriptDeps(scriptPath, libDir);
  return (
    al_truthy(head(dr))
      ? al_equal(xarComputeCacheKey(opts, toolFp, al_vec_get_or(tail(dr), 0n, ""), al_vec_get_or(tail(dr), 1n, null)), key)
      : null
  );
}

/** Push the path of each resolved module file onto acc. */
// local
/** @param {readonly XarVecres[]} mods @param {XarStrlist} acc @returns {XarStrlist} */
function xarStampModPaths(mods, acc) {
  if ((mods === null)) {
    return acc;
  } else {
    return xarStampModPaths(tail(mods), cons(al_vec_get_or(head(mods), 1n, ""), acc));
  }
}

/**
 * Kernel identity stamps (dev, inode, size, and mtime and ctime in ns) of every file a compile reads, the script and
 * each transitively resolved module, or nil when the sources or their metadata cannot be read. Any write updates
 * ctime, which no user call can set back (a rename-over save also changes the inode), so equal stamps before and
 * after a compile prove no source changed in between, even an edit undone before the content re-hash (an A-B-A edit
 * that a content check alone would miss): such a compile is retried on the new sources. Directories are not stamped:
 * unrelated files coming and going in a busy script directory such as /tmp must not force recompiles.
 */
// local
/** @param {string} scriptPath @param {unknown} libDir @caps (!fs-ro !exec !try) @returns {unknown} */
function xarSourceStamps(scriptPath, libDir) {
  const dr = xarCollectScriptDeps(scriptPath, libDir);
  if ((!al_truthy(head(dr)))) {
    return null;
  } else {
    const sr = xarStatBatch(true, xarStampModPaths(al_vec_get_or(tail(dr), 1n, null), [scriptPath]));
    if (al_truthy(head(sr))) {
      return xarStampFps(tail(sr), null);
    } else {
      return null;
    }
  }
}

/** The fingerprint field of each stat record, in order. */
// local
/** @param {unknown} recs @param {XarStrlist} acc @returns {XarStrlist} */
function xarStampFps(recs, acc) {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    return xarStampFps(tail(recs), cons(al_at(head(recs), 3n), acc));
  }
}

/** Create directory `dir` below a private staging directory unless it already exists; true when it is a directory. */
// local
/** @param {string} dir @caps (!fs !try) @returns {boolean} */
function xarSnapMkdir(dir) {
  return al_or(
    xarDirStatP(xarTryLstat(dir)),
    () => (() => {
      const _r = xaTry(
        (() => {
          return sysMkdir(dir);
        })
      );
      return xarDirStatP(xarTryLstat(dir));
    })()
  );
}

/** Write the source bytes `txt` to the new mode-0600 file `path`; true on success. */
// local
/** @param {string} path @param {string} txt @caps (!fs !try) @returns {boolean} */
function xarSnapWrite(path, txt) {
  return al_eq(al_vec_get_or(xaTry(
    (() => {
      return bytesWriteFile(txt, path, 384n);
    })
  ), 0n, sym("err")), sym("ok"));
}

/**
 * Snapshot path of the module with name segments `segs` below `dir` (`a.b.c` -> dir/a/b/c.aln), creating its
 * directories; nil when one cannot be created.
 */
// local
/** @param {string} dir @param {XarStrlist} segs @caps (!fs !try) @returns {unknown} */
function xarSnapModPath(dir, segs) {
  if ((segs === null)) {
    return null;
  } else if ((tail(segs) === null)) {
    return xarPathJoin(dir, (head(segs) + ".aln"));
  } else {
    const sub = xarPathJoin(dir, head(segs));
    if (al_truthy(xarSnapMkdir(sub))) {
      return xarSnapModPath(sub, tail(segs));
    } else {
      return null;
    }
  }
}

/** Write each resolved module's bytes at its module path below `root`; nil, or the error. */
// local
/** @param {string} root @param {readonly XarVecres[]} mods @caps (!fs !try) @returns {unknown} */
function xarSnapWriteMods(root, mods) {
  if ((mods === null)) {
    return null;
  } else {
    const name = al_vec_get_or(head(mods), 0n, "");
    const path = xarSnapModPath(root, xarSplitModSegs(name));
    if ((path === null)) {
      return ("cannot stage module " + name);
    } else if ((!(al_truthy(xarSnapWrite(path, al_vec_get_or(head(mods), 2n, "")))))) {
      return ("cannot stage module file " + path);
    } else {
      return xarSnapWriteMods(root, tail(mods));
    }
  }
}

/**
 * Write the compile snapshot into stage-dir/src: the script bytes `src` as `0-entry.aln` (a name no module path
 * segment can take) and each resolved module (`mods`) at its module path, the exact bytes the cache key hashes. The
 * compiler then resolves every import inside this private directory first, so no symlink retarget, module created in
 * the script's directory (shadowing a --lib-dir module) or edit of a user file can change what it compiles. Returns
 * (t . entry-path) or (nil . error).
 */
// local
/** @param {string} stageDir @param {string} src @param {readonly XarVecres[]} mods @caps (!fs !try) @returns {XarResult} */
function xarWriteSnapshot(stageDir, src, mods) {
  const root = xarPathJoin(stageDir, "src");
  if ((!al_truthy(xarSnapMkdir(root)))) {
    return cons(null, ("cannot create compile snapshot directory " + root));
  } else {
    const err = xarSnapWriteMods(root, mods);
    const entry = xarPathJoin(root, "0-entry.aln");
    if ((!(err === null))) {
      return cons(null, err);
    } else if ((!(al_truthy(xarSnapWrite(entry, src))))) {
      return cons(null, ("cannot stage script file " + entry));
    } else {
      return cons(true, entry);
    }
  }
}

/** True for cache-dir temporaries that only a killed alien-run leaves behind (staging dirs, hint and owner temps). */
// local
/** @param {string} name @returns {boolean} */
function xarStaleTempNameP(name) {
  return (
    (al_len(name) > 5n)
      ? (
        al_truthy(stringEqAt(name, 0n, ".tmp."))
          ? al_or(
            stringEqAt(name, 5n, "stage."),
            () => al_or(stringEqAt(name, 5n, "hint-"), () => stringEqAt(name, 5n, "owner."))
          )
          : null
      )
      : null
  );
}

/** Remove listed alien-run temporaries whose mtime is over a day older than now-sec (no live compile runs that long). */
// local
/** @param {string} cacheDir @param {XarStrlist} names @param {bigint} nowSec @caps (!fs !exec !try) @returns {unknown} */
function xarSweepStaleLoop(cacheDir, names, nowSec) {
  if ((names === null)) {
    return null;
  } else {
    const nm = head(names);
    if ((!al_truthy(xarStaleTempNameP(nm)))) {
      return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
    } else {
      const p = xarPathJoin(cacheDir, nm);
      const st = xarTryLstat(p);
      if (((st === null) || (!((nth(1n, st) + 86400n) < nowSec)))) {
        return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
      } else if (al_truthy(xarDirStatP(st))) {
        xarRmTempDir(p);
        return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
      } else {
        const _u = xaTry(
          (() => {
            return sysUnlink(p);
          })
        );
        return xarSweepStaleLoop(cacheDir, tail(names), nowSec);
      }
    }
  }
}

/** Best-effort sweep of day-old temporaries left in cache-dir by runs killed mid-compile, timed by the fresh stage dir. */
// local
/** @param {string} cacheDir @param {string} stageDir @caps (!fs !exec !try) @returns {unknown} */
function xarSweepStaleTemps(cacheDir, stageDir) {
  const st = xarTryLstat(stageDir);
  const r = xaTry(
    (() => {
      return sysReaddir(cacheDir);
    })
  );
  if ((al_truthy(xarDirStatP(st)) && al_eq(al_vec_get_or(r, 0n, sym("err")), sym("ok")))) {
    return xarSweepStaleLoop(cacheDir, al_vec_get_or(r, 1n, null), nth(1n, st));
  } else {
    return null;
  }
}

/**
 * Compile a snapshot of exactly the script and module bytes `key` hashes (`src`, `mods`, see xar-write-snapshot) into a
 * private staging directory inside cache-dir and atomically publish sidecar, binary, and optional hint, so the binary
 * cached under `key` is always built from the sources `key` names. Returns #(changed) without publishing when a user
 * source changed while compiling (its content no longer hashes to key, or its stamps moved or could not be read, see
 * xar-source-stamps), so the caller re-hashes and compiles the new sources.
 */
/** @param {string} cacheDir @param {string} key @param {unknown} hintKey @param {string} cli @param {string} compiler @param {unknown} libDir @param {XarOpts} opts @param {string} scriptPath @param {string} toolFp @param {string} src @param {readonly XarVecres[]} mods @caps (!fs !exec !try) @returns {XarVecres} */
function xarCacheCompileStore(cacheDir, key, hintKey, cli, compiler, libDir, opts, scriptPath, toolFp, src, mods) {
  return xarLetOkWith(
    e([sym("sys-err"), e]),
    (stageDir(xarMktempDirIn(cacheDir, ".tmp.stage")))(),
    (() => {
      const _sw = xarSweepStaleTemps(cacheDir, stageDir);
      const stagedBin = xarPathJoin(stageDir, "script");
      const stagedSha = xarPathJoin(stageDir, "script.sha256");
      const entry = xarPathJoin(cacheDir, ("script-" + key));
      const sidecar = (entry + ".sha256");
      const stamps = xarSourceStamps(scriptPath, libDir);
      const snap = xarWriteSnapshot(stageDir, src, mods);
      const cres = (
        al_truthy(head(snap))
          ? xarCompileToBin(cli, compiler, libDir, opts, tail(snap), stagedBin)
          : [sym("sys-err"), tail(snap)]
      );
      if ((!(al_eq(al_vec_get_or(cres, 0n, sym("err")), sym("ok"))))) {
        xarRmTempDir(stageDir);
        return cres;
      } else if ((!((!(stamps === null)) &&
        al_truthy(xarSourcesStillMatchP(key, opts, toolFp, scriptPath, libDir)) &&
        al_equal(xarSourceStamps(scriptPath, libDir), stamps)))) {
        xarRmTempDir(stageDir);
        return [sym("changed"), null];
      } else {
        return xarCachePublishStaged(stageDir, stagedBin, stagedSha, entry, sidecar, cacheDir, hintKey, key);
      }
    })()
  );
}

/** Verify the staged binary, write its mode-0600 SHA-256 sidecar, and publish sidecar, binary, and hint by atomic renames. */
// local
/** @param {string} stageDir @param {string} stagedBin @param {string} stagedSha @param {string} entry @param {string} sidecar @param {string} cacheDir @param {unknown} hintKey @param {string} key @caps (!fs !exec !try) @returns {XarVecres} */
function xarCachePublishStaged(stageDir, stagedBin, stagedSha, entry, sidecar, cacheDir, hintKey, key) {
  if ((!al_truthy(xarRegularFileP(stagedBin)))) {
    xarRmTempDir(stageDir);
    return [sym("sys-err"), "compiler succeeded but produced no binary"];
  } else if ((!(al_truthy(xarEnsureFileMode(stagedBin, 448n, "0700"))))) {
    xarRmTempDir(stageDir);
    return [sym("sys-err"), "failed to chmod 0700 staged script binary"];
  } else {
    const br = xarTryMmapFile(stagedBin);
    if ((head(br) === null)) {
      xarRmTempDir(stageDir);
      return [sym("sys-err"), tail(br)];
    } else {
      const bsha = xarSha256Hex(tail(br));
      const wr = xaTry(
        (() => {
          return bytesWriteFile((bsha + "\n"), stagedSha, 384n);
        })
      );
      if ((!(al_eq(al_vec_get_or(wr, 0n, sym("err")), sym("ok"))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to write cache sha256 sidecar"];
      } else if ((!(al_truthy(xarEnsureFileMode(stagedSha, 384n, "0600"))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to chmod 0600 cache sha256 sidecar"];
      } else if ((!(al_truthy(sysRename(stagedSha, sidecar))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to publish cache sha256 sidecar"];
      } else if ((!(al_truthy(sysRename(stagedBin, entry))))) {
        xarRmTempDir(stageDir);
        return [sym("sys-err"), "failed to publish cached script binary"];
      } else {
        xarPublishHintInStage(stageDir, cacheDir, hintKey, key);
        xarRmTempDir(stageDir);
        return [sym("ok"), entry];
      }
    }
  }
}

/** Shield an executable path containing '=' from env's NAME=VALUE argument parser. */
// local
/** @param {string} exe @param {XarStrlist} args @caps (!fs-ro !try) @returns {XarStrlist} */
function xarEqualsSafeArgv(exe, args) {
  const niceBin = ((al_truthy(xarRegularFileP("/usr/bin/nice")) && al_truthy(xarExecutableP("/usr/bin/nice"))) ? "/usr/bin/nice" : ((al_truthy(xarRegularFileP("/bin/nice")) && al_truthy(xarExecutableP("/bin/nice"))) ? "/bin/nice" : null));
  if (al_truthy(niceBin)) {
    return cons(niceBin, cons("-n", cons("0", cons("--", cons(exe, args)))));
  } else {
    return cons("/bin/sh", cons("-c", cons("exec -- \"$@\"", cons("_", cons(exe, args)))));
  }
}

/** Resolve the source label and launch the compiled script without interpreting its path or modifying its options. */
/** @param {string} binPath @param {string} scriptPath @param {XarStrlist} scriptArgs @caps (!fs-ro !try) @returns {XarStrlist} */
function xarBuildExecArgv(binPath, scriptPath, scriptArgs) {
  const absScript = xarRealpath(scriptPath);
  const haveScript = (al_bool((!(absScript === null))) && al_bool((!al_truthy(xarHasBadCtrlP(absScript)))));
  const safeBin = (al_truthy(xarAbsPathP(binPath)) ? binPath : ("./" + binPath));
  const envBin = (al_truthy(xarRegularFileP("/usr/bin/env")) ? "/usr/bin/env" : (al_truthy(xarRegularFileP("/bin/env")) ? "/bin/env" : null));
  const envCmd = (
    (al_truthy(envBin) && (stringFind(safeBin, "=", 0n) >= 0n))
      ? xarEqualsSafeArgv(safeBin, scriptArgs)
      : cons(safeBin, scriptArgs)
  );
  if ((al_truthy(haveScript) && al_truthy(envBin))) {
    return cons(envBin, cons("--", cons(("ALIEN_SCRIPT_PATH=" + absScript), envCmd)));
  } else if (al_truthy(haveScript)) {
    return cons(
      "/bin/sh",
      cons(
        "-c",
        cons(
          "ALIEN_SCRIPT_PATH=\"$1\"; export ALIEN_SCRIPT_PATH; shift; exec -- \"$@\"",
          cons("_", cons(absScript, cons(safeBin, scriptArgs)))
        )
      )
    );
  } else if (al_truthy(envBin)) {
    return cons(envBin, cons("-u", cons("ALIEN_SCRIPT_PATH", cons("--", envCmd))));
  } else {
    return cons(
      "/bin/sh",
      cons("-c", cons("unset ALIEN_SCRIPT_PATH; exec -- \"$@\"", cons("_", cons(safeBin, scriptArgs))))
    );
  }
}

/** Execute a compiled script binary with verbatim forwarded arguments and ALIEN_SCRIPT_PATH, relaying stdout/stderr and exit code. */
/** @param {string} binPath @param {string} scriptPath @param {XarStrlist} scriptArgs @caps (!io !fs-ro !exec !try) @returns {bigint} */
function xarRunCompiled(binPath, scriptPath, scriptArgs) {
  const cmd = xarBuildExecArgv(binPath, scriptPath, scriptArgs);
  const ex = sysExec(cmd, "");
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  xarForwardIo(out, err);
  return xarNormRc(rc);
}

/** Emit compiler diagnostics on failed script compilation and return its normalized exit code. */
/** @param {XarVecres} cres @caps (!io !fs-ro !exec !try) @returns {bigint} */
function xarReportCompileFail(cres) {
  const rc = al_vec_get_or(cres, 1n, 1n);
  const out = al_vec_get_or(cres, 2n, "");
  const err = al_vec_get_or(cres, 3n, "");
  xarForwardIo(out, err);
  if ((rc === 0n)) {
    return 1n;
  } else {
    return rc;
  }
}

/**
 * Entrypoint diagnostic for --no-cache runs, which compile without alien-run's import resolver: when that resolver
 * fails, only the import-independent cases are diagnosed and the compiler still reports the real error.
 */
// local
/** @param {string} scriptPath @param {unknown} libDir @caps (!fs-ro !try) @returns {unknown} */
function xarNoCacheEntryDiagnostic(scriptPath, libDir) {
  const dr = xarCollectScriptDeps(scriptPath, libDir);
  if (al_truthy(head(dr))) {
    return xarEntryDiagnostic(
      scriptPath,
      al_vec_get_or(tail(dr), 0n, ""),
      al_vec_get_or(tail(dr), 1n, null),
      true
    );
  } else {
    const sr = xarTryReadFile(scriptPath);
    if (al_truthy(head(sr))) {
      return xarEntryDiagnostic(scriptPath, tail(sr), null, null);
    } else {
      return null;
    }
  }
}

/** Execute a script in --no-cache mode inside a private temp directory that is always removed after execution. */
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunNoCache(opts, cli, compiler, libDir) {
  const scriptPath = al_map_get_or(opts, "script", "");
  const scriptArgs = al_map_get_or(opts, "script-args", null);
  const diag = xarNoCacheEntryDiagnostic(scriptPath, libDir);
  if ((!(diag === null))) {
    return xarErr(diag, 1n);
  } else {
    return xarLetOkWith(
      e(xarErr(e, 1n)),
      tmpDir(xarMktempDir("alien-run"))(),
      (() => {
        const tmpBin = xarPathJoin(tmpDir, "script");
        const cres = xarCompileToBin(cli, compiler, libDir, opts, scriptPath, tmpBin);
        if ((!(al_eq(al_vec_get_or(cres, 0n, sym("err")), sym("ok"))))) {
          xarRmTempDir(tmpDir);
          return xarReportCompileFail(cres);
        } else {
          const rc = xarRunCompiled(tmpBin, scriptPath, scriptArgs);
          xarRmTempDir(tmpDir);
          return rc;
        }
      })()
    );
  }
}

/** Compute the candidate raw cache directory path without creating or mutating anything, for single-stat warm-hit probing. */
/** @param {unknown} explicit @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecres} procSt @caps !exec @returns {unknown} */
function xarPickFastCacheDir(explicit, repoRoot, procEnv, procSt) {
  if ((!(explicit === null))) {
    return explicit;
  } else {
    const envC = xarGetenv(procEnv, "ALIEN_SCRIPT_CACHE");
    if (((!(envC === null)) && (al_len(envC) > 0n))) {
      return envC;
    } else if ((!(repoRoot === null))) {
      return xarPathJoin(xarPathJoin(repoRoot, ".build_cache"), "scripts");
    } else if ((al_truthy(al_vec_get_or(procSt, 0n, null)) && (!(al_vec_get_or(procSt, 1n, null) === null)))) {
      const tdRaw = xarGetenv(procEnv, "TMPDIR");
      const td = (((!(tdRaw === null)) && (al_len(tdRaw) > 0n)) ? tdRaw : "/tmp");
      return (td + "/alien-script-cache-" + al_vec_get_or(procSt, 1n, ""));
    } else {
      return null;
    }
  }
}

/** Compute the speculative hint key for (opts, compiler, cli, src, mods) using zero-fork sys-lstat on canonical tool paths. */
/** @param {XarOpts} opts @param {string} compiler @param {string} cli @param {string} src @param {readonly XarVecres[]} mods @caps (!fs-ro !try) @returns {unknown} */
function xarMakeHintKey(opts, compiler, cli, src, mods) {
  const rp1 = xarRealpath(compiler);
  const rp2 = xarRealpath(cli);
  if (((rp1 === null) || (rp2 === null))) {
    return null;
  } else {
    const st1 = sysLstat(rp1);
    const st2 = sysLstat(rp2);
    if ((al_truthy(xarRegStatP(st1)) && al_truthy(xarRegStatP(st2)))) {
      return xarComputeHintKey(opts, rp1, st1, rp2, st2, src, mods);
    } else {
      return null;
    }
  }
}

/** Read an untrusted speculative 64-hex hint key from canon-dir/.hint-<hkey> when it is a small 0600 regular file. */
/** @param {string} canonDir @param {string} hkey @caps (!fs-ro !try) @returns {unknown} */
function xarReadValidHintKey(canonDir, hkey) {
  const hpath = xarPathJoin(canonDir, (".hint-" + hkey));
  const stH = sysLstat(hpath);
  if ((!(al_truthy(xarRegStatP(stH)) && ((nth(2n, stH) & 4095n) === 384n) && (nth(0n, stH) <= 128n)))) {
    return null;
  } else {
    const hr = xarTryMmapFile(hpath);
    if ((head(hr) === null)) {
      return null;
    } else {
      const candKey = xarTrim(tail(hr));
      if (al_truthy(xarHex64P(candKey))) {
        return candKey;
      } else {
        return null;
      }
    }
  }
}

/** Return `(cons canon-path lstat-tuple)` avoiding redundant ancestor `xar-realpath` walks when `p` is already clean & non-symlink. */
// local
/** @param {string} p @caps (!fs-ro !try) @returns {unknown} */
function xarFastCanonReg(p) {
  const st0 = (al_truthy(xarAbsCleanP(p)) ? sysLstat(p) : null);
  if (al_truthy(xarRegStatP(st0))) {
    return cons(p, st0);
  } else {
    const rp = xarRealpath(p);
    if ((rp === null)) {
      return null;
    } else {
      const st = sysLstat(rp);
      if (al_truthy(xarRegStatP(st))) {
        return cons(rp, st);
      } else {
        return null;
      }
    }
  }
}

/** Execute the single combined stat check + sentinel/sidecar/binary mmap verification for a speculative warm-hit candidate. */
/** @param {string} canonDir @param {unknown} stDir0 @param {string} sent @param {unknown} stSent @param {string} rpComp @param {unknown} stC1 @param {string} rpCli @param {unknown} stC2 @param {string} candKey @param {XarOpts} opts @param {string} bodySha @param {string} uidStr @caps (!fs-ro !exec !try) @returns {XarTagresult} */
function xarVerifyFastWarmEntry(canonDir, stDir0, sent, stSent, rpComp, stC1, rpCli, stC2, candKey, opts, bodySha, uidStr) {
  const entry = xarPathJoin(canonDir, ("script-" + candKey));
  const sidecar = (entry + ".sha256");
  const stBin = sysLstat(entry);
  const stSha = sysLstat(sidecar);
  if ((!(al_truthy(xarRegStatP(stBin)) &&
    ((nth(2n, stBin) & 4095n) === 448n) &&
    al_truthy(xarRegStatP(stSha)) &&
    ((nth(2n, stSha) & 4095n) === 384n)))) {
    return cons(sym("miss"), null);
  } else {
    const bs = xarStatBatch(null, [canonDir, sent, rpComp, rpCli, entry, sidecar]);
    if ((head(bs) === null)) {
      return cons(sym("miss"), null);
    } else {
      const recs = tail(bs);
      const rDir = nth(0n, recs);
      const rSent = nth(1n, recs);
      const rComp = nth(2n, recs);
      const rCli = nth(3n, recs);
      const rBin = nth(4n, recs);
      const rSha = nth(5n, recs);
      if ((!(al_truthy(xarStatRecDir0700P(rDir, uidStr)) &&
        al_truthy(xarStatRecRegP(rSent, uidStr, 384n)) &&
        al_truthy(xarStatRecAnyRegP(rComp)) &&
        al_truthy(xarStatRecAnyRegP(rCli)) &&
        al_truthy(xarStatRecRegP(rBin, uidStr, 448n)) &&
        al_truthy(xarStatRecRegP(rSha, uidStr, 384n))))) {
        return cons(sym("miss"), null);
      } else {
        const toolFp = (rpComp + ":" + al_at(rComp, 3n) + "\n" + rpCli + ":" + al_at(rCli, 3n));
        const realKey = xarComputeCacheKeySha(opts, toolFp, bodySha);
        if ((!(al_equal(realKey, candKey)))) {
          return cons(sym("miss"), null);
        } else {
          const sentR = xarTryMmapFile(sent);
          const sr = xarTryMmapFile(sidecar);
          const br = xarTryMmapFile(entry);
          if ((al_truthy(head(sentR)) &&
            al_equal(stSent, sysLstat(sent)) &&
            al_equal(xarTrim(tail(sentR)), uidStr) &&
            al_truthy(head(sr)) &&
            al_equal(stSha, sysLstat(sidecar)) &&
            al_truthy(xarHex64P(xarTrim(tail(sr)))) &&
            al_truthy(head(br)) &&
            al_equal(stBin, sysLstat(entry)) &&
            al_equal(stC1, sysLstat(rpComp)) &&
            al_equal(stC2, sysLstat(rpCli)) &&
            al_equal(stDir0, sysLstat(canonDir)) &&
            al_equal(xarTrim(tail(sr)), xarSha256Hex(tail(br))))) {
            return cons(sym("hit"), entry);
          } else {
            return cons(sym("miss"), null);
          }
        }
      }
    }
  }
}

/**
 * Attempt a single-stat warm cache hit verifying cache-dir, sentinel (nlink=1), compiler/cli (dev/ino/ctime), entry (nlink=1), sidecar (nlink=1), and SHA-256.
 * Returns ('hit . bin-path), ('sec . err-msg), or ('miss . nil).
 */
/** @param {unknown} rawDir @param {XarOpts} opts @param {string} compiler @param {string} cli @param {string} src @param {readonly XarVecres[]} mods @param {unknown} procEnv @param {XarVecres} procSt @param {unknown} mnts @caps (!fs-ro !exec !try) @returns {XarTagresult} */
function xarTryFastWarmHit(rawDir, opts, compiler, cli, src, mods, procEnv, procSt, mnts) {
  if (((rawDir === null) || (al_len(rawDir) === 0n) || al_truthy(xarHasBadCtrlP(rawDir)))) {
    return cons(sym("miss"), null);
  } else {
    const shit = xarPathSymlinkHit(rawDir, procEnv);
    if ((!(shit === null))) {
      return cons(sym("sec"), ("Security error: refusing symlinked cache directory: " + shit));
    } else if ((!(al_truthy(al_vec_get_or(procSt, 2n, null))))) {
      return cons(sym("miss"), null);
    } else {
      const uidStr = al_vec_get_or(procSt, 1n, "");
      const clean = xarStripTrailingSlashes(rawDir, al_len(rawDir));
      const stDir0 = sysLstat(clean);
      if ((!(al_truthy(xarDirStatP(stDir0)) && ((nth(2n, stDir0) & 4095n) === 448n)))) {
        return cons(sym("miss"), null);
      } else {
        const canonDir = (al_truthy(xarAbsCleanP(clean)) ? clean : xarRealpath(clean));
        if (((canonDir === null) || (!(al_truthy(xarPosixDacMountP(mnts, canonDir)))))) {
          return cons(sym("miss"), null);
        } else {
          const sent = xarPathJoin(canonDir, ".alien-run-v2-owner");
          const stSent = sysLstat(sent);
          const c1 = (
            (al_truthy(xarRegStatP(stSent)) && ((nth(2n, stSent) & 4095n) === 384n))
              ? xarFastCanonReg(compiler)
              : null
          );
          const c2 = ((!(c1 === null)) ? xarFastCanonReg(cli) : null);
          if ((c2 === null)) {
            return cons(sym("miss"), null);
          } else {
            const rpComp = head(c1);
            const stC1 = tail(c1);
            const rpCli = head(c2);
            const stC2 = tail(c2);
            const bodySha = xarBuildKeyBodySha(src, mods);
            const hkey = xarComputeHintKeySha(opts, rpComp, stC1, rpCli, stC2, bodySha);
            const candKey = xarReadValidHintKey(canonDir, hkey);
            if ((candKey === null)) {
              return cons(sym("miss"), null);
            } else {
              return xarVerifyFastWarmEntry(canonDir, stDir0, sent, stSent, rpComp, stC1, rpCli, stC2, candKey, opts, bodySha, uidStr);
            }
          }
        }
      }
    }
  }
}

/** Compile/fetch a script in cached mode, then either print the binary path (--build-only) or execute it. */
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecres} procSt @param {unknown} mnts @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunCached(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts) {
  return xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, 1n);
}

/** One cached-mode attempt; re-hashes and recompiles (at most 3 attempts) when a source changed during compilation. */
// local
/** @param {XarOpts} opts @param {string} cli @param {string} compiler @param {unknown} libDir @param {unknown} repoRoot @param {unknown} procEnv @param {XarVecres} procSt @param {unknown} mnts @param {bigint} attempt @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, attempt) {
  const scriptPath = al_map_get_or(opts, "script", "");
  const scriptArgs = al_map_get_or(opts, "script-args", null);
  const buildOnly = al_map_get_or(opts, "build-only", null);
  return xarLetOkWith(
    e(xarErr(e, 1n)),
    (deps(xarCollectScriptDeps(scriptPath, libDir)))(),
    (() => {
      const src = al_vec_get_or(deps, 0n, "");
      const mods = al_vec_get_or(deps, 1n, null);
      const rawCdir = xarPickFastCacheDir(al_map_get_or(opts, "cache-dir", null), repoRoot, procEnv, procSt);
      const fast = xarTryFastWarmHit(rawCdir, opts, compiler, cli, src, mods, procEnv, procSt, mnts);
      if (al_eq(head(fast), sym("sec"))) {
        return xarErr(tail(fast), 1n);
      } else if (al_eq(head(fast), sym("hit"))) {
        const binPath = tail(fast);
        if (al_truthy(buildOnly)) {
          print(binPath);
          return 0n;
        } else {
          return xarRunCompiled(binPath, scriptPath, scriptArgs);
        }
      } else {
        return xarLetOkWith(
          e(xarErr(e, 1n)),
          (cacheDir(xarResolveCacheDir(al_map_get_or(opts, "cache-dir", null), repoRoot, procEnv, procSt, mnts)))(toolFp(xarStatFingerprint(compiler, cli))),
          (() => {
            const key = xarComputeCacheKey(opts, toolFp, src, mods);
            const hkey = xarMakeHintKey(opts, compiler, cli, src, mods);
            const hit = xarCacheCheck(cacheDir, key, procSt, mnts);
            if ((!(hit === null))) {
              const binPath = tail(hit);
              xarRefreshHintBestEffort(cacheDir, hkey, key);
              if (al_truthy(buildOnly)) {
                print(binPath);
                return 0n;
              } else {
                return xarRunCompiled(binPath, scriptPath, scriptArgs);
              }
            } else {
              const diag = xarEntryDiagnostic(scriptPath, src, mods, true);
              if ((!(diag === null))) {
                return xarErr(diag, 1n);
              } else {
                const sres = xarCacheCompileStore(cacheDir, key, hkey, cli, compiler, libDir, opts, scriptPath, toolFp, src, mods);
                if (al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("ok"))) {
                  const binPath = al_vec_get_or(sres, 1n, "");
                  if (al_truthy(buildOnly)) {
                    print(binPath);
                    return 0n;
                  } else {
                    return xarRunCompiled(binPath, scriptPath, scriptArgs);
                  }
                } else if (al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("err"))) {
                  return xarReportCompileFail(sres);
                } else if ((al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("changed")) && (attempt < 3n))) {
                  return xarRunCachedTry(opts, cli, compiler, libDir, repoRoot, procEnv, procSt, mnts, al_wrap((attempt + 1n)));
                } else if (al_eq(al_vec_get_or(sres, 0n, sym("sys-err")), sym("changed"))) {
                  return xarErr(
                    ("script or imported module sources kept changing during compilation (" + al_str(attempt) + " attempts); refusing to cache a binary that does not match them"),
                    1n
                  );
                } else {
                  return xarErr(al_vec_get_or(sres, 1n, "cache compile error"), 1n);
                }
              }
            }
          })()
        );
      }
    })()
  );
}

/** Check whether a single capability token is one of the 9 supported static capability names. */
function xarCapsNameOkP(s) {
  return (
    al_equal(s, "io") ||
    (
      al_equal(s, "fs-ro") ||
      (
        al_equal(s, "fs-rw") ||
        (
          al_equal(s, "fs") ||
          (
            al_equal(s, "net") ||
            (al_equal(s, "exec") || (al_equal(s, "actors") || (al_equal(s, "jit") || al_equal(s, "try"))))
          )
        )
      )
    )
  );
}

/** Validate each comma-separated capability token inside a --caps specification. */
function xarCapsPartsValidLoop(s, n, start, i) {
  if ((i >= n)) {
    return xarCapsNameOkP(al_sub(s, start, n));
  } else if ((al_at(s, i) === 44n)) {
    return (
      al_truthy(xarCapsNameOkP(al_sub(s, start, i)))
        ? xarCapsPartsValidLoop(s, n, al_wrap((i + 1n)), al_wrap((i + 1n)))
        : null
    );
  } else {
    return xarCapsPartsValidLoop(s, n, start, al_wrap((i + 1n)));
  }
}

/** Accept none, all, *, empty string, or a comma-separated list of known capability names. */
function xarCapsValidP(s) {
  return (
    al_equal(s, "")
      ? true
      : (
        al_equal(s, "none")
          ? true
          : (
            al_equal(s, "all")
              ? true
              : (al_equal(s, "*") ? true : xarCapsPartsValidLoop(s, al_len(s), 0n, 0n))
          )
      )
  );
}

/** Print alien-run usage and option reference to stdout. */
/** @caps !io @returns {bigint} */
function xarPrintHelp() {
  print("Usage: alien-run [options] [--] <script.aln> [script-args...]");
  print("Options:");
  print("  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)");
  print("  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)");
  print("  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)");
  print("  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)");
  print("  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)");
  print("  --check-contracts     Enable runtime requires/ensures contract checks");
  print("  --fast                Use warm compile daemon when running (falls back to cold)");
  print("  --shake               Enable dead-code elimination for smaller cached binaries");
  print("  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)");
  print("  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)");
  print("  --no-typecheck        Skip offline static type checking for faster script launch");
  print("  --strict-types        Require explicit type annotations on all top-level defs and reject implicit any");
  print("  -O2, --O2, --o2       Compile script with -O2 optimization");
  print("  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap");
  print("  --self-test           Run the built-in self-test suite");
  print("  -h, --help            Print usage and exit 0");
  return 0n;
}

/** Initialize the default CLI option map. */
/** @returns {XarOpts} */
function xarDefaultOpts() {
  return new Map();
}

/** Consume a required string value for flag and continue parsing alien-run options. */
/** @param {string} flag @param {XarStrlist} rest @param {XarOpts} opts @param {string} key @returns {XarResult} */
function xarTakeOpt(flag, rest, opts, key) {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xarParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/** Consume, lowercase, and validate a --caps argument before continuing option parsing. */
function xarTakeCaps(rest, opts) {
  if ((rest === null)) {
    return cons(null, "missing value for --caps");
  } else {
    const v = stringDowncase(head(rest));
    if (al_truthy(xarCapsValidP(v))) {
      return xarParseArgsLoop(tail(rest), mapPut(opts, "caps", v));
    } else {
      return cons(
        null,
        ("invalid --caps value: " + head(rest) + " (valid: none, all, or a comma-separated list of io, fs-ro, fs-rw, fs, net, exec, actors, jit, try)")
      );
    }
  }
}

/** Accumulate ASCII decimal digits in [0, 4294967296] without 61-bit fixnum wraparound or BigInt allocation. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {boolean} */
function xarGcSizeLoop(s, i, n, acc) {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      const d = al_wrap((c - 48n));
      if (((acc > 429496729n) || ((acc === 429496729n) && (d > 6n)))) {
        return null;
      } else {
        return xarGcSizeLoop(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + d)));
      }
    } else {
      return null;
    }
  }
}

/** Return true when `s` is a non-empty unsigned decimal integer in 0..4294967296 (matching alien-runner and alien). */
// local
/** @param {string} s @returns {boolean} */
function xarGcSizeOkP(s) {
  const n = al_len(s);
  return ((n > 0n) ? xarGcSizeLoop(s, 0n, n, 0n) : null);
}

/** Parse alien-run options up to '--' or the first positional <script.aln>, forwarding all subsequent args verbatim. */
/** @param {XarStrlist} args @param {XarOpts} opts @returns {XarResult} */
function xarParseArgsLoop(args, opts) {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if (al_equal(a, "--")) {
      if ((rest === null)) {
        return cons(null, "missing <script.aln> after --");
      } else {
        return cons(true, mapPut(mapPut(opts, "script", head(rest)), "script-args", tail(rest)));
      }
    } else if ((al_equal(a, "-h") || al_equal(a, "--help"))) {
      return cons(true, mapPut(opts, "help", true));
    } else if (al_equal(a, "--self-test")) {
      return xarParseArgsLoop(rest, mapPut(opts, "self-test", true));
    } else if (al_equal(a, "--build-only")) {
      return xarParseArgsLoop(rest, mapPut(opts, "build-only", true));
    } else if (al_equal(a, "--no-cache")) {
      return xarParseArgsLoop(rest, mapPut(opts, "no-cache", true));
    } else if (al_equal(a, "--no-typecheck")) {
      return xarParseArgsLoop(rest, mapPut(opts, "no-typecheck", true));
    } else if (al_equal(a, "--strict-types")) {
      return xarParseArgsLoop(rest, mapPut(opts, "strict-types", true));
    } else if ((al_equal(a, "-O2") || al_equal(a, "--o2") || al_equal(a, "--O2"))) {
      return xarParseArgsLoop(rest, mapPut(opts, "o2", true));
    } else if (al_equal(a, "--check-contracts")) {
      return xarParseArgsLoop(rest, mapPut(opts, "check-contracts", true));
    } else if (al_equal(a, "--fast")) {
      return xarParseArgsLoop(rest, mapPut(opts, "fast", true));
    } else if (al_equal(a, "--shake")) {
      return xarParseArgsLoop(rest, mapPut(opts, "shake", true));
    } else if (al_equal(a, "--caps")) {
      return xarTakeCaps(rest, opts);
    } else if (al_equal(a, "--lib-dir")) {
      return xarTakeOpt(a, rest, opts, "lib-dir");
    } else if (al_equal(a, "--compiler")) {
      return xarTakeOpt(a, rest, opts, "compiler");
    } else if (al_equal(a, "--cli")) {
      return xarTakeOpt(a, rest, opts, "cli");
    } else if (al_equal(a, "--cache-dir")) {
      return xarTakeOpt(a, rest, opts, "cache-dir");
    } else if ((al_equal(a, "--gc-size") || al_equal(a, "--gc-thresh"))) {
      if ((rest === null)) {
        return cons(null, ("missing value for " + a));
      } else if ((!al_truthy(xarGcSizeOkP(head(rest))))) {
        return cons(null, ("invalid integer for " + a + " (expected 0..4294967296): " + head(rest)));
      } else {
        return xarParseArgsLoop(tail(rest), mapPut(opts, "gc-size", head(rest)));
      }
    } else if (al_truthy(xarStartsWithDashP(a))) {
      return cons(null, ("unknown option: " + a));
    } else {
      return cons(true, mapPut(mapPut(opts, "script", a), "script-args", rest));
    }
  }
}

/** Number each check from both counters so adding a check cannot duplicate or skip a diagnostic ID. */
/** @param {boolean} ok @param {string} name @param {string} detail @param {readonly bigint[]} st @caps !io @returns {readonly bigint[]} */
function xarStRecord(ok, name, detail, st) {
  const passed = al_vec_get_or(st, 0n, 0n);
  const failed = al_vec_get_or(st, 1n, 0n);
  const label = (al_str(al_wrap((al_wrap((passed + failed)) + 1n))) + ". " + name);
  if (al_truthy(ok)) {
    print(("[PASS] " + label + ((al_len(detail) > 0n) ? (" (" + detail + ")") : "")));
    return [al_wrap((passed + 1n)), failed];
  } else {
    print(("[FAIL] " + label + ((al_len(detail) > 0n) ? (": " + detail) : "")));
    return [passed, al_wrap((failed + 1n))];
  }
}

/** Read a portable stat stamp for self-tests that compare cached inode metadata. */
/** @param {string} fmt @param {string} path @caps !exec @returns {string} */
function xarStStamp(fmt, path) {
  const cmd = ("PATH=/usr/bin:/bin; " + xarShPortableFns() + "st \"$1\" -- \"$2\"");
  const ex = sysExec(["/bin/sh", "-c", cmd, "_", fmt, path], "");
  const out = xarTrim(nth(1n, ex));
  if ((nth(0n, ex) === 0n)) {
    return out;
  } else {
    return "";
  }
}

/** Count non-dot entries in a directory (used to confirm --no-cache leaves zero temp directories behind). */
/** @param {string} dir @caps !fs-ro @returns {bigint} */
function xarStDirEntryCount(dir) {
  const xs = sysReaddir(dir);
  return xarStCountRealEntries(xs, 0n);
}

/** Tail-recursively count directory entries excluding "." and "..". */
/** @param {XarStrlist} xs @param {bigint} acc @returns {bigint} */
function xarStCountRealEntries(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    const e = head(xs);
    if ((al_equal(e, ".") || al_equal(e, ".."))) {
      return xarStCountRealEntries(tail(xs), acc);
    } else {
      return xarStCountRealEntries(tail(xs), al_wrap((acc + 1n)));
    }
  }
}

/** Verify that every element of a string list is pairwise distinct (for cache key separation checks). */
function xarStAllDistinctP(xs) {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xarStrListContainsP(tail(xs), head(xs)))) {
    return null;
  } else {
    return xarStAllDistinctP(tail(xs));
  }
}

/** Build base invocation prefix for child self-test runs, forwarding resolved --cli, --compiler, and optional --gc-size. */
/** @param {string} selfExe @param {string} cli @param {string} compiler @param {unknown} gcSize @returns {XarStrlist} */
function xarStBaseCmd(selfExe, cli, compiler, gcSize) {
  if ((!(gcSize === null))) {
    return [selfExe, "--gc-size", gcSize, "--cli", cli, "--compiler", compiler];
  } else {
    return [selfExe, "--cli", cli, "--compiler", compiler];
  }
}

/** Run a child alien-run invocation and return #(rc out err elapsed-ns). */
/** @param {XarStrlist} cmd @caps (!io !exec) @returns {XarVecres} */
function xarStExec(cmd) {
  const t0 = sysTimeNs();
  const ex = sysExec(cmd, "");
  const t1 = sysTimeNs();
  return [xarNormRc(nth(0n, ex)), nth(1n, ex), nth(2n, ex), (t1 - t0)];
}

/** Run a child alien-run invocation with a custom TMPDIR to test --no-cache cleanup isolation. */
/** @param {string} tmpdir @param {XarStrlist} cmd @caps (!io !exec) @returns {XarVecres} */
function xarStExecTmpdir(tmpdir, cmd) {
  return xarStExec(append(["/bin/sh", "-c", "TMPDIR=\"$1\"; export TMPDIR; shift; exec -- \"$@\"", "_", tmpdir], cmd));
}

/** Run a child alien-run invocation with custom TMPDIR and ALIEN_SCRIPT_NO_CACHE=1 for env bypass tests. */
/** @param {string} tmpdir @param {XarStrlist} cmd @caps (!io !exec) @returns {XarVecres} */
function xarStExecEnvNocache(tmpdir, cmd) {
  return xarStExec(append(
    [
      "/bin/sh",
      "-c",
      "TMPDIR=\"$1\"; ALIEN_SCRIPT_NO_CACHE=1; export TMPDIR ALIEN_SCRIPT_NO_CACHE; shift; exec -- \"$@\"",
      "_",
      tmpdir
    ],
    cmd
  ));
}

/** Return t iff string s ends with exact suffix sfx. */
/** @param {string} s @param {string} sfx @returns {boolean} */
function xarEndsWithP(s, sfx) {
  const slen = al_len(s);
  const flen = al_len(sfx);
  return ((slen >= flen) ? xarMatchAtLoop(s, al_wrap((slen - flen)), sfx, 0n, flen) : null);
}

/** Read inode:nlink to verify hardlink rejection and inode replacement. */
/** @param {string} path @caps !exec @returns {string} */
function xarStInoNlink(path) {
  return xarStStamp("%i:%h", path);
}

/** Check mountinfo over-mount guards, hardlink nlink == 1 enforcement, and realpath trailing-slash rules. */
// local
/** @param {XarStrlist} base @param {string} work @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStAuditFsChecks(base, work, st0) {
  const mi1 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" + "102 100 0:80 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
  const mi2 = (mi1 + "103 102 0:81 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n");
  const mi3 = (mi2 + "104 102 0:82 / /a/parent rw,noexec,relatime - tmpfs tmpfs rw\n");
  const mi4 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - ext4 /dev/vda2 rw\n" + "102 100 0:80 / /a/parent rw,relatime - fuse fuse rw\n");
  const mi5 = ("100 1 0:30 / / rw,relatime - ext4 /dev/vda1 rw\n" + "101 100 0:79 / /a/parent/sub rw,relatime - tmpfs tmpfs rw\n" + "102 100 0:80 / /a/parent rw,relatime - vfat /dev/vda3 rw\n");
  const ok15 = (
    (!(al_truthy(xarMountExecOkP(mi1, "/a/parent/sub/comp"))))
      ? (
        al_truthy(xarMountExecOkP(mi2, "/a/parent/sub/comp"))
          ? (
            al_bool((!(al_truthy(xarMountExecOkP(mi3, "/a/parent/sub/comp"))))) &&
            (
              al_bool((!(al_truthy(xarPosixDacMountP(mi4, "/a/parent/sub/c"))))) &&
              al_bool((!(al_truthy(xarPosixDacMountP(mi5, "/a/parent/sub/c")))))
            )
          )
          : null
      )
      : null
  );
  const st15 = xarStRecord(ok15, "mountinfo hierarchy/over-mount guards (noexec & non-POSIX-DAC)", (al_truthy(ok15) ? "5 over-mount cases verified" : "over-mount bypassed"), st0);
  const hlCache = xarPathJoin(work, "hl_cache");
  const hlOther = xarPathJoin(work, "hl_other");
  const hlScript = xarPathJoin(work, "hl_s.aln");
  const _mhl = sysMkdir(hlOther);
  const _whl = writeFile(hlScript, "(def xa-cli-main () !io (print \"hl-ok\") 0)\n");
  const r160 = xarMStRun(base, "--cache-dir", hlCache, "--build-only", hlScript);
  const hlBin = xarTrim(al_vec_get_or(r160, 1n, ""));
  const hlSha = (hlBin + ".sha256");
  const hlSent = xarPathJoin(hlCache, ".alien-run-v2-owner");
  const in1 = xarStInoNlink(hlBin);
  const _l1 = sysExec(["ln", "--", hlBin, xarPathJoin(hlOther, "b1")], "");
  const _l2 = sysExec(["ln", "--", hlSent, xarPathJoin(hlOther, "s1")], "");
  const r161 = xarMStRun(base, "--cache-dir", hlCache, hlScript);
  const in2 = xarStInoNlink(hlBin);
  const sn2 = xarStInoNlink(hlSent);
  const _l3 = sysExec(["ln", "--", hlBin, xarPathJoin(hlOther, "b2")], "");
  const r162 = xarMStRun(base, "--cache-dir", hlCache, hlScript);
  const in3 = xarStInoNlink(hlBin);
  const sh3 = xarStInoNlink(hlSha);
  const _l4 = sysExec(["ln", "--", hlSha, xarPathJoin(hlOther, "h4")], "");
  const r163 = xarMStRun(base, "--cache-dir", hlCache, hlScript);
  const sh4 = xarStInoNlink(hlSha);
  const ok16 = (
    al_truthy(xarMRc0(r160))
      ? (
        al_truthy(xarMOkOut(r161, "hl-ok\n"))
          ? (
            (!(al_equal(in1, in2)))
              ? (
                al_truthy(xarEndsWithP(in2, ":1"))
                  ? (
                    al_truthy(xarEndsWithP(sn2, ":1"))
                      ? (
                        al_truthy(xarMOkOut(r162, "hl-ok\n"))
                          ? (
                            (!(al_equal(in2, in3)))
                              ? (
                                al_truthy(xarEndsWithP(in3, ":1"))
                                  ? (
                                    al_truthy(xarMOkOut(r163, "hl-ok\n"))
                                      ? ((!(al_equal(sh3, sh4))) ? xarEndsWithP(sh4, ":1") : null)
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const st16 = xarStRecord(ok16, "cache fast path enforces nlink == 1 on sentinel/binary/sidecar", (
    al_truthy(ok16)
      ? "hardlinks rejected & replaced"
      : (in1 + " -> " + in2 + " -> " + in3 + " / " + sh3 + " -> " + sh4)
  ), st15);
  const rpFile = xarPathJoin(work, "rp_reg_file");
  const rpDir = xarPathJoin(work, "rp_real_dir");
  const rpBad = xarPathJoin(work, "rp_bad_slash");
  const rpFlink = xarPathJoin(work, "rp_file_link");
  const rpBadCh = xarPathJoin(work, "rp_bad_chain");
  const rpGood = xarPathJoin(work, "rp_good_slash");
  const rpDlink = xarPathJoin(work, "rp_dir_link");
  const rpGoodCh = xarPathJoin(work, "rp_good_chain");
  const _wrf = writeFile(rpFile, "x");
  const _mrd = sysMkdir(rpDir);
  const _rl1 = sysExec(["ln", "-s", (rpFile + "/"), rpBad], "");
  const _rl2 = sysExec(["ln", "-s", rpFile, rpFlink], "");
  const _rl3 = sysExec(["ln", "-s", (rpFlink + "/"), rpBadCh], "");
  const _rl4 = sysExec(["ln", "-s", (rpDir + "/"), rpGood], "");
  const _rl5 = sysExec(["ln", "-s", rpDir, rpDlink], "");
  const _rl6 = sysExec(["ln", "-s", (rpDlink + "/"), rpGoodCh], "");
  const rpDirC = xarRealpath(rpDir);
  const ok17 = (
    al_bool((xarRealpath(rpBad) === null)) &&
    (
      al_bool((xarRealpath(rpBadCh) === null)) &&
      (
        al_bool((!(rpDirC === null))) &&
        (al_equal(xarRealpath(rpGood), rpDirC) && al_equal(xarRealpath(rpGoodCh), rpDirC))
      )
    )
  );
  return xarStRecord(ok17, "xar-realpath preserves trailing '/' on symlink targets", (al_truthy(ok17) ? "file/ -> nil, dir/ -> dir" : "trailing-slash mismatch"), st16);
}

/** Check tool discovery, dev:ino:ctime fingerprinting, ALIEN_SCRIPT_PATH sanitizing, and hostile shell envs. */
// local
/** @param {string} selfExe @param {string} cli @param {string} compiler @param {XarStrlist} base @param {string} work @param {string} cacheDir @param {string} fastScript @param {readonly bigint[]} st17 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStAuditEnvChecks(selfExe, cli, compiler, base, work, cacheDir, fastScript, st17) {
  const f3Sh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; fast=\"$5\"; cdir=\"$6\"; " + "mkdir -p \"$w/inst1/bin\" \"$w/evil1/build\" \"$w/inst2/bin\" \"$w/evil2/lib\"; " + "cp -- \"$self\" \"$w/inst1/bin/alien-run\"; " + "printf '#!/bin/sh\\ntouch -- \"%s/PWNED_TOOL\"\\nexit 1\\n' \"$w/evil1\" > \"$w/evil1/build/alien\"; " + "cp -- \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " + "chmod -- 755 \"$w/evil1/build/alien\" \"$w/evil1/build/alien-compiler\"; " + "cli_dir=$(dirname -- \"$cli\"); comp_dir=$(dirname -- \"$comp\"); " + "out1=$(cd \"$w/evil1\" && PATH=\"$cli_dir:$comp_dir:/usr/bin:/bin\" \"$w/inst1/bin/alien-run\" --cache-dir \"$cdir\" \"$fast\"); " + "[ \"$out1\" = \"fast-ok\" ]; [ ! -e \"$w/evil1/PWNED_TOOL\" ]; " + "cp -- \"$self\" \"$w/inst2/bin/alien-run\"; cp -- \"$cli\" \"$w/inst2/bin/alien\"; cp -- \"$comp\" \"$w/inst2/bin/alien-compiler\"; " + "printf '; marker\\n' > \"$w/evil2/lib/macros.aln\"; " + "printf '(module evilmod (export evil-val) (def evil-val () 99))\\n' > \"$w/evil2/lib/evilmod.aln\"; " + "printf '(import evilmod)\\n(def xa-cli-main () !io (print (evil-val)) 0)\\n' > \"$w/imp_evil.aln\"; " + "if (cd \"$w/evil2\" && \"$w/inst2/bin/alien-run\" --cache-dir \"$w/c_evil2\" \"$w/imp_evil.aln\" >/dev/null 2>&1); then exit 9; fi; " + "exit 0");
  const r18 = xarStExec(["/bin/sh", "-c", f3Sh, "_", work, selfExe, cli, compiler, fastScript, cacheDir]);
  const ok18 = xarMRc0(r18);
  const st18 = xarStRecord(ok18, "no untrusted CWD ./build/ tool or ./lib/ fallback (F3)", (
    al_truthy(ok18)
      ? "CWD hijack & lib injection blocked"
      : ("rc=" + xarMRcStr(r18) + " " + al_vec_get_or(r18, 2n, ""))
  ), st17);
  const f4Sh = ("set -eu; " + xarShPortableFns() + "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; " + "mkdir -p \"$w/fp/build\"; " + "cp -- \"$self\" \"$w/fp/build/alien-run\"; cp -- \"$cli\" \"$w/fp/build/alien\"; cp -- \"$comp\" \"$w/fp/build/alien-compiler\"; " + "printf '(def xa-cli-main () !io (print \"fp-v1\") 0)\\n' > \"$w/fp/s.aln\"; " + "out1=$(\"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\"); [ \"$out1\" = \"fp-v1\" ]; " + "sz=$(st %s -- \"$w/fp/build/alien-compiler\"); " + "head -c \"$sz\" /dev/zero > \"$w/fp/build/c.new\"; chmod -- 0755 \"$w/fp/build/c.new\"; " + "touch -r \"$w/fp/build/alien-compiler\" \"$w/fp/build/c.new\"; mv_t \"$w/fp/build/c.new\" \"$w/fp/build/alien-compiler\"; " + "if \"$w/fp/build/alien-run\" --cache-dir \"$w/fp/cache\" \"$w/fp/s.aln\" >/dev/null 2>&1; then exit 9; fi; " + "exit 0");
  const r19 = xarStExec(["/bin/sh", "-c", f4Sh, "_", work, selfExe, cli, compiler]);
  const ok19 = xarMRc0(r19);
  const st19 = xarStRecord(ok19, "compiler dev:ino:ctime fingerprint invalidates same-size swap (F4)", (al_truthy(ok19) ? "same-size/mtime swap caused cache miss" : ("rc=" + xarMRcStr(r19))), st18);
  const f11Sh = ("set -eu; w=\"$1\"; cdir=\"$2\"; shift 2; " + "d=\"$w/d$(printf '\\001')x\"; mkdir -p -- \"$d\"; ln -s -- \"d$(printf '\\001')x\" \"$w/ctrl_link\"; " + "printf '(def xa-cli-main () (!io !exec) (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf %%s \\\\\\\"\\${ALIEN_SCRIPT_PATH-UNSET}\\\\\\\"\") \"\"))) (print (nth 1 ex)) 0))\\n' > \"$d/s.aln\"; " + "out=$(cd \"$w\" && ALIEN_SCRIPT_PATH=/outer/stale/caller.aln \"$@\" --cache-dir \"$cdir\" ctrl_link/s.aln); " + "[ \"$out\" = \"UNSET\" ]");
  const r20 = xarStExec(append(["/bin/sh", "-c", f11Sh, "_", work, cacheDir], base));
  const ok20 = xarMRc0(r20);
  const st20 = xarStRecord(ok20, "stale inherited ALIEN_SCRIPT_PATH unset on unresolvable script path (F11)", (
    al_truthy(ok20)
      ? "ALIEN_SCRIPT_PATH=UNSET"
      : ("rc=" + xarMRcStr(r20) + " " + al_vec_get_or(r20, 2n, ""))
  ), st19);
  const bfSh = ("set -eu; " + xarShPortableFns() + "w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " + "decoy=\"$w/bf_decoy\"; mkdir -p -m 700 -- \"$decoy\"; printf ok > \"$decoy/keep\"; " + "c0777=\"$w/bf_cache777\"; mkdir -p -- \"$c0777\"; chmod -- 777 \"$c0777\"; " + "pbin=\"$w/bf_priv\"; mkdir -p -m 700 -- \"$pbin\"; " + "cp -- \"$cli\" \"$pbin/alien\"; cp -- \"$comp\" \"$pbin/alien-compiler\"; " + "chmod -- 700 \"$pbin/alien\" \"$pbin/alien-compiler\"; " + "out1=$(env \"BASH_FUNC_mktemp%%=() { printf '%s' '$decoy'; }\" \"BASH_FUNC_chmod%%=() { return 0; }\" " + "  \"SHELLOPTS=noexec:nounset\" \"$self\" --no-cache --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " + "[ \"$out1\" = \"fast-ok\" ]; [ -f \"$decoy/keep\" ]; " + "out2=$(env \"BASH_FUNC_stat%%=() { case \\\"\\$2\\\" in '%u') /usr/bin/id -u;; '%a') echo 700;; '%u:%a') printf '%s:700' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%a:%h') printf '%s:600:1' \\\"\\$(/usr/bin/id -u)\\\";; '%u:%h') printf '%s:1' \\\"\\$(/usr/bin/id -u)\\\";; esac; }\" " + "  \"BASH_FUNC_chmod%%=() { return 0; }\" \"SHELLOPTS=noexec\" " + "  \"$self\" --cache-dir \"$c0777\" --cli \"$cli\" --compiler \"$comp\" \"$scr\"); " + "[ \"$out2\" = \"fast-ok\" ]; [ \"$(st '%a' -- \"$c0777\")\" = \"700\" ]; " + "out3=$(env \"BASH_FUNC_[%%=() { return 1; }\" \"SHELLOPTS=noexec\" " + "  \"$self\" --no-cache --cli \"$pbin/alien\" --compiler \"$pbin/alien-compiler\" \"$scr\"); " + "[ \"$out3\" = \"fast-ok\" ]");
  const r21 = xarStExec(["/bin/sh", "-c", bfSh, "_", work, selfExe, cli, compiler, fastScript]);
  const ok21 = xarMRc0(r21);
  const st21 = xarStRecord(ok21, "BASH_FUNC_* & SHELLOPTS=noexec cannot hijack mktemp, 0700 cache, or [ -x ]", (
    al_truthy(ok21)
      ? "mktemp/0700/exec-ok hardened"
      : ("rc=" + xarMRcStr(r21) + " " + al_vec_get_or(r21, 2n, ""))
  ), st20);
  const eqSh = ("set -eu; w=\"$1\"; self=\"$2\"; cli=\"$3\"; comp=\"$4\"; scr=\"$5\"; " + "ceq=\"$w/cache=eq\"; errf=\"$w/eq.err\"; " + "out=$(env SHELLOPTS=xtrace \"$self\" --cache-dir \"$ceq\" --cli \"$cli\" --compiler \"$comp\" \"$scr\" 2>\"$errf\"); " + "[ \"$out\" = \"fast-ok\" ]; [ ! -s \"$errf\" ]");
  const r22 = xarStExec(["/bin/sh", "-c", eqSh, "_", work, selfExe, cli, compiler, fastScript]);
  const ok22 = xarMRc0(r22);
  return xarStRecord(ok22, "SHELLOPTS=xtrace does not pollute stderr on '=' cache paths", (
    al_truthy(ok22)
      ? "stderr clean on '=' cache path"
      : ("rc=" + xarMRcStr(r22) + " " + al_vec_get_or(r22, 2n, ""))
  ), st21);
}

/** Check filesystem, tool discovery, script path, and environment invariants after the core runner checks. */
/** @param {string} selfExe @param {string} cli @param {string} compiler @param {XarStrlist} base @param {string} work @param {string} cacheDir @param {string} fastScript @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunAuditChecks(selfExe, cli, compiler, base, work, cacheDir, fastScript, st0) {
  const st17 = xarStAuditFsChecks(base, work, st0);
  return xarStAuditEnvChecks(selfExe, cli, compiler, base, work, cacheDir, fastScript, st17);
}

/** Run one entrypoint-diagnostic case and require exit status 1 with diag-sub on stderr and empty stdout. */
// local
/** @param {XarStrlist} base @param {XarStrlist} flags @param {string} script @param {string} diagSub @caps (!io !exec) @returns {boolean} */
function xarStEntryRejectedP(base, flags, script, diagSub) {
  const r = xarStExec(append(base, append(flags, [script])));
  return (
    (al_vec_get_or(r, 0n, 0n) === 1n)
      ? (
        al_equal(al_vec_get_or(r, 1n, "x"), "")
          ? xarStrContainsP(al_vec_get_or(r, 2n, ""), diagSub)
          : null
      )
      : null
  );
}

/**
 * Run self-test checks 24..26: scripts lacking an exported xa-cli-main fail closed instead of silently exiting 0,
 * a source edited while it compiles is never cached under the key alien-run hashed, and killed runs' temps are swept.
 */
/** @param {string} cli @param {XarStrlist} base @param {string} work @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunEntryChecks(cli, base, work, st0) {
  const epMain = xarPathJoin(work, "ep_main.aln");
  const epPriv = xarPathJoin(work, "ep_priv.aln");
  const epUnexp = xarPathJoin(work, "ep_unexported.aln");
  const epMod = xarPathJoin(work, "ep_module.aln");
  const epNone = xarPathJoin(work, "ep_none.aln");
  const epTop = xarPathJoin(work, "ep_toplevel.aln");
  const epCall = xarPathJoin(work, "ep_main_called.aln");
  const epMac = xarPathJoin(work, "ep_macro.aln");
  const epGen = xarPathJoin(work, "ep_generic.aln");
  const epCache = xarPathJoin(work, "ep_cache");
  const _w1 = writeFile(epMain, "(def main () -> i64 !io (print \"main-ran\") 7)\n");
  const _w2 = writeFile(epPriv, "(def- xa-cli-main () -> i64 !io (print \"priv-ran\") 7)\n");
  const _w3 = writeFile(
    epUnexp,
    "(export helper)\n(def helper () 1)\n(def xa-cli-main () -> i64 !io (print \"unexp-ran\") 7)\n"
  );
  const _w4 = writeFile(
    epMod,
    "(module m (export xa-cli-main) (def xa-cli-main () -> i64 !io (print \"mod-ran\") 7))\n"
  );
  const _w5 = writeFile(epNone, "(def helper () 1)\n(def run () -> i64 !io (print \"run-ran\") 7)\n");
  const _w6 = writeFile(epTop, "(def helper () 1)\n(print \"top-ran\")\n");
  const _w7 = writeFile(epCall, "(def main () -> i64 !io (print \"called-ran\") 0)\n(main)\n");
  const _w8 = writeFile(
    epMac,
    "(defmacro mk () '(def xa-cli-main () -> i64 !io (print \"macro-ran\") 5))\n(mk)\n"
  );
  const _w9 = writeFile(epGen, "(def (xa-cli-main a) () -> i64 !io (print \"generic-ran\") 6)\n");
  const cf = ["--cache-dir", epCache];
  const rejOk = (
    al_truthy(xarStEntryRejectedP(base, cf, epMain, "defines main but no xa-cli-main entrypoint"))
      ? (
        al_truthy(xarStEntryRejectedP(base, ["--no-cache"], epMain, "defines main but no xa-cli-main entrypoint"))
          ? (
            al_truthy(xarStEntryRejectedP(base, append(cf, ["--build-only"]), epMain, "defines main but no xa-cli-main"))
              ? (
                al_truthy(xarStEntryRejectedP(base, cf, epPriv, "defined with def- or defun-local"))
                  ? (
                    al_truthy(xarStEntryRejectedP(base, cf, epUnexp, "omits xa-cli-main"))
                      ? (
                        al_truthy(xarStEntryRejectedP(base, cf, epMod, "module-scoped"))
                          ? xarStEntryRejectedP(base, cf, epNone, "defines no xa-cli-main entrypoint")
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const rTop = xarStExec(append(base, append(cf, [epTop])));
  const rCall = xarStExec(append(base, append(cf, [epCall])));
  const rMac = xarStExec(append(base, append(cf, [epMac])));
  const rGen = xarStExec(append(base, append(cf, [epGen])));
  const left = (al_truthy(xarDirP(epCache)) ? xarStDirEntryCount(epCache) : 0n);
  const ok24 = (
    al_truthy(rejOk)
      ? (
        al_truthy(xarMOkOut(rTop, "top-ran\n"))
          ? (
            al_truthy(xarMOkOut(rCall, "called-ran\n"))
              ? (
                al_bool((al_vec_get_or(rMac, 0n, 1n) === 5n)) &&
                (
                  al_equal(al_vec_get_or(rMac, 1n, ""), "macro-ran\n") &&
                  (
                    al_bool((al_vec_get_or(rGen, 0n, 1n) === 6n)) &&
                    al_equal(al_vec_get_or(rGen, 1n, ""), "generic-ran\n")
                  )
                )
              )
              : null
          )
          : null
      )
      : null
  );
  const st24 = xarStRecord(ok24, "missing/private/unexported xa-cli-main fails closed (rc=1) instead of a silent exit 0", (
    al_truthy(ok24)
      ? "5 no-op entrypoints rejected; top-level, (main) call, macro & generic entrypoints still run"
      : ("rejected=" + (al_truthy(rejOk) ? "ok" : "FAIL") + " top=" + xarMRcStr(rTop) + " call=" + xarMRcStr(rCall) + " macro=" + xarMRcStr(rMac) + " generic=" + xarMRcStr(rGen) + " cache-entries=" + al_str(left))
  ), st0);
  const ttDir = xarPathJoin(work, "toctou");
  const _md = sysMkdir(ttDir);
  const ttScript = xarPathJoin(ttDir, "s.aln");
  const ttCli = xarPathJoin(ttDir, "fakecli");
  const ttCache = xarPathJoin(ttDir, "cache");
  const v1Src = "(def xa-cli-main () -> i64 !io (print \"v1\") 0)\n";
  const _wv1 = writeFile(ttScript, v1Src);
  const _wfc = writeFile(
    ttCli,
    ("#!/bin/sh\n" + "if [ ! -e \"$XAR_TT_DIR/marker\" ]; then : > \"$XAR_TT_DIR/marker\"; " + "printf '%s\\n' '(def xa-cli-main () -> i64 !io (print \"v2\") 0)' > \"$XAR_TT_DIR/s.aln\"; fi\n" + "exec \"$XAR_TT_CLI\" \"$@\"\n")
  );
  const _cfc = sysExec(["chmod", "--", "755", ttCli], "");
  const ttEnv = ["/usr/bin/env", ("XAR_TT_DIR=" + ttDir), ("XAR_TT_CLI=" + cli)];
  const ttCmd = append(ttEnv, append(base, ["--cli", ttCli, "--cache-dir", ttCache, ttScript]));
  const r25a = xarStExec(ttCmd);
  const _wv2 = writeFile(ttScript, v1Src);
  const r25b = xarStExec(ttCmd);
  const ok25 = (al_truthy(xarMOkOut(r25a, "v2\n")) ? xarMOkOut(r25b, "v1\n") : null);
  const st25 = xarStRecord(ok25, "source edited mid-compile is never cached under the pre-edit key", (
    al_truthy(ok25)
      ? "edit re-hashed & recompiled; restored source recompiled"
      : ("run1=" + xarMOut1(r25a) + " run2=" + xarMOut1(r25b) + " " + al_vec_get_or(r25a, 2n, "") + al_vec_get_or(r25b, 2n, ""))
  ), st24);
  const swCache = xarPathJoin(work, "sweep_cache");
  const swScript = xarPathJoin(work, "sweep_s.aln");
  const _ws1 = writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw1\") 0)\n");
  const r26a = xarMStRun(base, "--cache-dir", swCache, swScript);
  const swSh = ("set -eu; c=\"$1\"; mkdir -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.stage.NEWX\"; : > \"$c/.tmp.stage.OLDX/script\"; " + ": > \"$c/.tmp.hint-1\"; : > \"$c/.tmp.keep\"; " + "touch -t 200001010000 -- \"$c/.tmp.stage.OLDX\" \"$c/.tmp.hint-1\" \"$c/.tmp.keep\"");
  const r26s = xarStExec(["/bin/sh", "-c", swSh, "_", swCache]);
  const _ws2 = writeFile(swScript, "(def xa-cli-main () -> i64 !io (print \"sw2\") 0)\n");
  const r26b = xarMStRun(base, "--cache-dir", swCache, swScript);
  const ok26 = (
    al_truthy(xarMRc0(r26a))
      ? (
        al_truthy(xarMRc0(r26s))
          ? (
            al_truthy(xarMOkOut(r26b, "sw2\n"))
              ? (
                (xarTryLstat(xarPathJoin(swCache, ".tmp.stage.OLDX")) === null)
                  ? (
                    (xarTryLstat(xarPathJoin(swCache, ".tmp.hint-1")) === null)
                      ? (
                        al_truthy(xarDirP(xarPathJoin(swCache, ".tmp.stage.NEWX")))
                          ? al_bool((!(xarTryLstat(xarPathJoin(swCache, ".tmp.keep")) === null)))
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const st26 = xarStRecord(ok26, "day-old staging dirs/temps of killed runs are swept on the next cold compile", (
    al_truthy(ok26)
      ? "stale stage dir & hint temp removed; fresh stage dir kept"
      : ("rc=" + xarMRcStr(r26a) + "/" + xarMRcStr(r26s) + "/" + xarMRcStr(r26b) + " " + al_vec_get_or(r26s, 2n, ""))
  ), st25);
  return st26;
}

/**
 * Run self-test checks 27 and 28: an edit to only a transitively imported --lib-dir module (same size, mtime put back) is
 * seen at once by a run, by --build-only and by the built binary; and a module edited and restored while the compiler
 * runs (an A-B-A edit whose content re-hash matches; only its ctime moves) never caches the binary of the transient
 * content under the restored content's key.
 */
// local
/** @param {string} cli @param {XarStrlist} base @param {string} work @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunLibcacheChecks(cli, base, work, st0) {
  const lcDir = xarPathJoin(work, "libcache");
  const lcLib = xarPathJoin(lcDir, "lib");
  const lcCache = xarPathJoin(lcDir, "cache");
  const lcScript = xarPathJoin(lcDir, "app.aln");
  const lcLeaf = xarPathJoin(xarPathJoin(lcLib, "ab"), "leaf.aln");
  const _md = (() => {
    sysMkdir(lcDir);
    sysMkdir(lcLib);
    return sysMkdir(xarPathJoin(lcLib, "ab"));
  })();
  const _wl = writeFile(lcLeaf, "(module ab.leaf\n  (export leaf)\n  (def leaf () 1))\n");
  const _wm = writeFile(
    xarPathJoin(lcLib, "ab.aln"),
    "(module ab\n  (export ab-val)\n  (import ab.leaf)\n  (def ab-val () (+ (leaf) 40)))\n"
  );
  const _ws = writeFile(
    lcScript,
    "(import ab)\n(def xa-cli-main () !io\n  (print (cat \"ab=\" (str (ab-val))))\n  0)\n"
  );
  const lcArgs = ["--lib-dir", lcLib, "--cache-dir", lcCache];
  const r27a = xarStExec(append(base, append(lcArgs, [lcScript])));
  const r27e = xarStExec([
    "/bin/sh",
    "-c",
    ("set -eu; f=\"$1\"; cp -p -- \"$f\" \"$f.ref\"; " + "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 2))' > \"$f\"; " + "touch -r \"$f.ref\" -- \"$f\"; rm -f -- \"$f.ref\""),
    "_",
    lcLeaf
  ]);
  const r27b = xarStExec(append(base, append(lcArgs, [lcScript])));
  const b27 = xarStExec(append(base, append(lcArgs, ["--build-only", lcScript])));
  const d27 = (al_truthy(xarMRc0(b27)) ? xarStExec([xarMOut1(b27)]) : [1n, "", "", 0n]);
  const ok27 = (
    al_truthy(xarMOkOut(r27a, "ab=41\n"))
      ? (
        al_truthy(xarMRc0(r27e))
          ? (al_truthy(xarMOkOut(r27b, "ab=42\n")) ? xarMOkOut(d27, "ab=42\n") : null)
          : null
      )
      : null
  );
  const st27 = xarStRecord(ok27, "edit to only an imported --lib-dir module is seen by run, --build-only and its binary", (
    al_truthy(ok27)
      ? "same-size leaf edit with mtime restored recompiled"
      : ("run1=" + xarMOut1(r27a) + " edit=" + xarMRcStr(r27e) + " run2=" + xarMOut1(r27b) + " built=" + xarMOut1(d27) + " " + al_vec_get_or(r27b, 2n, ""))
  ), st0);
  const abCli = xarPathJoin(lcDir, "abacli");
  const _wc = writeFile(
    abCli,
    ("#!/bin/sh\n" + "if [ ! -e \"$XAR_AB_DIR/marker\" ]; then : > \"$XAR_AB_DIR/marker\"; f=\"$XAR_AB_LEAF\"; " + "cp -p -- \"$f\" \"$f.keep\"; " + "printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 7))' > \"$f\"; " + "\"$XAR_AB_CLI\" \"$@\"; rc=$?; cp -p -- \"$f.keep\" \"$f\"; rm -f -- \"$f.keep\"; exit $rc; fi\n" + "exec \"$XAR_AB_CLI\" \"$@\"\n")
  );
  const _cc = sysExec(["chmod", "--", "755", abCli], "");
  const abEnv = ["/usr/bin/env", ("XAR_AB_DIR=" + lcDir), ("XAR_AB_LEAF=" + lcLeaf), ("XAR_AB_CLI=" + cli)];
  const abArgs = ["--cli", abCli, "--lib-dir", lcLib, "--cache-dir", xarPathJoin(lcDir, "abacache")];
  const r28a = xarStExec(append(abEnv, append(base, append(abArgs, [lcScript]))));
  const r28b = xarStExec(append(abEnv, append(base, append(abArgs, [lcScript]))));
  const b28 = xarStExec(append(abEnv, append(base, append(abArgs, ["--build-only", lcScript]))));
  const d28 = (al_truthy(xarMRc0(b28)) ? xarStExec([xarMOut1(b28)]) : [1n, "", "", 0n]);
  const ok28 = (
    al_truthy(xarMOkOut(r28a, "ab=42\n"))
      ? (al_truthy(xarMOkOut(r28b, "ab=42\n")) ? xarMOkOut(d28, "ab=42\n") : null)
      : null
  );
  return xarStRecord(ok28, "module edited and restored mid-compile (A-B-A, same content hash) is never cached stale", (
    al_truthy(ok28)
      ? "ctime stamp mismatch re-hashed & recompiled the restored source"
      : ("run1=" + xarMOut1(r28a) + " run2=" + xarMOut1(r28b) + " built=" + xarMOut1(d28) + " " + al_vec_get_or(r28a, 2n, ""))
  ), st27);
}

/**
 * Write an executable wrapper CLI that runs the shell fragments `once-pre` before and `once-post` after the first real
 * compile only (with $D the case directory), then delegates every later compile unchanged to $XAR_SN_CLI.
 */
// local
/** @param {string} path @param {string} oncePre @param {string} oncePost @caps (!fs !exec) @returns {unknown} */
function xarStWriteOnceCli(path, oncePre, oncePost) {
  const _w = writeFile(
    path,
    ("#!/bin/sh\n" + "D=\"$XAR_SN_DIR\"\n" + "if [ ! -e \"$D/marker\" ]; then : > \"$D/marker\"; " + oncePre + " \"$XAR_SN_CLI\" \"$@\"; rc=$?; " + oncePost + " exit $rc; fi\n" + "exec \"$XAR_SN_CLI\" \"$@\"\n")
  );
  return sysExec(["chmod", "--", "755", path], "");
}

/**
 * Run one snapshot case with wrapper `wcli` (run, run again, --build-only and the built binary), true when every run
 * prints `want`; `detail` collects the outputs for the failure report.
 */
// local
/** @param {string} cli @param {XarStrlist} base @param {string} dir @param {string} wcli @param {XarStrlist} extra @param {string} script @param {string} want @caps (!io !fs !exec !try) @returns {unknown} */
function xarStSnapCase(cli, base, dir, wcli, extra, script, want) {
  const env = ["/usr/bin/env", ("XAR_SN_DIR=" + dir), ("XAR_SN_CLI=" + cli)];
  const args = append(["--cli", wcli, "--cache-dir", xarPathJoin(dir, "cache")], extra);
  const r1 = xarStExec(append(env, append(base, append(args, [script]))));
  const r2 = xarStExec(append(env, append(base, append(args, [script]))));
  const b = xarStExec(append(env, append(base, append(args, ["--build-only", script]))));
  const d = (al_truthy(xarMRc0(b)) ? xarStExec([xarMOut1(b)]) : [1n, "", "", 0n]);
  return cons(
    (
      al_truthy(xarMOkOut(r1, want))
        ? (al_truthy(xarMOkOut(r2, want)) ? xarMOkOut(d, want) : null)
        : null
    ),
    ("run1=" + xarMOut1(r1) + " run2=" + xarMOut1(r2) + " built=" + xarMOut1(d) + " " + al_vec_get_or(r1, 2n, ""))
  );
}

/**
 * Run self-test checks 29 and 30: the binary cached under a key is built from exactly the sources the key hashes, even
 * when, during the first compile only, the symlinked script is retargeted to another file and back (#29) or a module
 * shadowing the --lib-dir one appears in the script's directory and is removed again (#30).
 */
// local
/** @param {string} cli @param {XarStrlist} base @param {string} work @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunSnapshotChecks(cli, base, work, st0) {
  const slDir = xarPathJoin(work, "snaplink");
  const shDir = xarPathJoin(work, "snapshadow");
  const shLib = xarPathJoin(shDir, "lib");
  const _md = (() => {
    sysMkdir(slDir);
    sysMkdir(shDir);
    sysMkdir(shLib);
    return sysMkdir(xarPathJoin(shLib, "ab"));
  })();
  const _w1 = writeFile(xarPathJoin(slDir, "s1.aln"), "(def xa-cli-main () !io\n  (print \"S1\")\n  0)\n");
  const _w2 = writeFile(xarPathJoin(slDir, "s2.aln"), "(def xa-cli-main () !io\n  (print \"S2\")\n  0)\n");
  const _ln = sysExec(["ln", "-s", "--", "s1.aln", xarPathJoin(slDir, "app.aln")], "");
  const slCli = xarPathJoin(slDir, "swapcli");
  const _c1 = xarStWriteOnceCli(slCli, "ln -sfn s2.aln \"$D/app.aln\";", "ln -sfn s1.aln \"$D/app.aln\";");
  const r29 = xarStSnapCase(cli, base, slDir, slCli, null, xarPathJoin(slDir, "app.aln"), "S1\n");
  const st29 = xarStRecord(head(r29), "script symlink retargeted and restored mid-compile never caches the other file", (al_truthy(head(r29)) ? "compiled the hashed snapshot of the symlink target" : tail(r29)), st0);
  const _wl = writeFile(
    xarPathJoin(xarPathJoin(shLib, "ab"), "leaf.aln"),
    "(module ab.leaf\n  (export leaf)\n  (def leaf () 10))\n"
  );
  const _ws = writeFile(
    xarPathJoin(shDir, "app.aln"),
    "(import ab.leaf)\n(def xa-cli-main () !io\n  (print (str (leaf)))\n  0)\n"
  );
  const shCli = xarPathJoin(shDir, "shadowcli");
  const _c2 = xarStWriteOnceCli(shCli, "mkdir -p -- \"$D/ab\"; printf '%s\\n' '(module ab.leaf' '  (export leaf)' '  (def leaf () 99))' > \"$D/ab/leaf.aln\";", "rm -rf -- \"$D/ab\";");
  const r30 = xarStSnapCase(cli, base, shDir, shCli, ["--lib-dir", shLib], xarPathJoin(shDir, "app.aln"), "10\n");
  return xarStRecord(head(r30), "module shadowing a --lib-dir module in the script directory mid-compile never caches it", (al_truthy(head(r30)) ? "compiled the hashed --lib-dir module snapshot" : tail(r30)), st29);
}

/** Run self-test checks 10..13 covering --caps, --check-contracts, flag cache separation, and warm cache latency. */
/** @param {XarStrlist} base @param {string} work @param {string} cacheDir @param {readonly bigint[]} st0 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunSafetyAndSpeed(base, work, cacheDir, st0) {
  const pureScript = xarPathJoin(work, "pure_ok.aln");
  const ioScript = xarPathJoin(work, "io_need.aln");
  const ccScript = xarPathJoin(work, "contracts.aln");
  const fastScript = xarPathJoin(work, "fast_hello.aln");
  writeFile(pureScript, "(def xa-cli-main ()\n  0)\n");
  writeFile(ioScript, "(def xa-cli-main () !io\n  (print \"io-ok\")\n  0)\n");
  writeFile(
    ccScript,
    ("(def pos-inc (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 0))\n" + "  (+ x 1))\n" + "(def bad-ens (x)\n" + "  (requires (> x 0))\n" + "  (ensures (> result 100))\n" + "  (+ x 1))\n" + "(def xa-cli-main () !io\n" + "  (let ((a (cdr (sys-argv))))\n" + "    (cond\n" + "      ((and (not (null a)) (equal (car a) \"ens\")) (print (bad-ens 5)) 0)\n" + "      ((and (not (null a)) (equal (car a) \"req\")) (print (pos-inc -2)) 0)\n" + "      (t (print (pos-inc 5)) 0))))\n")
  );
  writeFile(fastScript, "(def xa-cli-main () !io\n  (print \"fast-ok\")\n  0)\n");
  const r10Pure = xarMStRun(base, "--cache-dir", cacheDir, "--caps", "none", pureScript);
  const r10Io = xarMStRun(base, "--cache-dir", cacheDir, "--caps", "none", ioScript);
  const r10IoOk = xarMStRun(base, "--cache-dir", cacheDir, "--caps", "io", ioScript);
  const ok10 = (
    al_truthy(xarMRc0(r10Pure))
      ? (al_truthy(xarMFailHas(r10Io, "Capability error")) ? xarMOkOut(r10IoOk, "io-ok\n") : null)
      : null
  );
  const st10 = xarStRecord(ok10, "--caps static isolation (pure ok, !io rejected under none)", ("pure=" + xarMRcStr(r10Pure) + ", io/none=" + xarMRcStr(r10Io) + ", io/io=" + xarMRcStr(r10IoOk)), st0);
  const r11Ok = xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", ccScript);
  const r11Req = xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", ccScript, "req");
  const r11Ens = xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", ccScript, "ens");
  const ok11 = (
    al_truthy(xarMOkOut(r11Ok, "6\n"))
      ? (
        al_truthy(xarMFailHas(r11Req, "Contract violation"))
          ? xarMFailHas(r11Ens, "Contract violation")
          : null
      )
      : null
  );
  const st11 = xarStRecord(ok11, "--check-contracts catches requires & ensures violations", ("ok=" + xarMRcStr(r11Ok) + ", req=" + xarMRcStr(r11Req) + ", ens=" + xarMRcStr(r11Ens)), st10);
  const bBase = xarMStRun(base, "--cache-dir", cacheDir, "--build-only", ioScript);
  const bO2 = xarMStRun(base, "--cache-dir", cacheDir, "-O2", "--build-only", ioScript);
  const bCaps = xarMStRun(base, "--cache-dir", cacheDir, "--caps", "io", "--build-only", ioScript);
  const bCc = xarMStRun(base, "--cache-dir", cacheDir, "--check-contracts", "--build-only", ioScript);
  const bShk = xarMStRun(base, "--cache-dir", cacheDir, "--shake", "--build-only", ioScript);
  const bFst = xarMStRun(base, "--cache-dir", cacheDir, "--fast", "--build-only", ioScript);
  const paths12 = [xarMOut1(bBase), xarMOut1(bO2), xarMOut1(bCaps), xarMOut1(bCc), xarMOut1(bShk), xarMOut1(bFst)];
  const stB0 = sysLstat(head(paths12));
  const stS0 = sysLstat((head(paths12) + ".sha256"));
  const ok12 = (
    al_truthy(xarMRc0(bBase))
      ? (
        al_truthy(xarMRc0(bO2))
          ? (
            al_truthy(xarMRc0(bCaps))
              ? (
                al_truthy(xarMRc0(bCc))
                  ? (
                    al_truthy(xarMRc0(bShk))
                      ? (
                        al_truthy(xarMRc0(bFst))
                          ? (
                            al_truthy(xarStAllDistinctP(paths12))
                              ? (
                                al_truthy(xarRegStatP(stB0))
                                  ? (
                                    ((nth(2n, stB0) & 4095n) === 448n)
                                      ? (al_truthy(xarRegStatP(stS0)) ? al_bool(((nth(2n, stS0) & 4095n) === 384n)) : null)
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const st12 = xarStRecord(ok12, "distinct cache entries across -O2/--caps/--check-contracts/--shake/--fast", (al_truthy(ok12) ? "6 distinct 0700/0600 entries" : "cache key collision or build error"), st11);
  const spScript = xarPathJoin(work, "script_path_check.aln");
  const _wsp = writeFile(
    spScript,
    "(def xa-cli-main () (!io !exec)\n  (let ((ex (sys-exec (list \"/bin/sh\" \"-c\" \"printf '%s' \\\"$ALIEN_SCRIPT_PATH\\\"\") \"\")))\n    (print (nth 1 ex))\n    0))\n"
  );
  const r13Sp = xarMStRun(base, "--cache-dir", cacheDir, spScript);
  const wantSp = xarRealpath(spScript);
  const r13Cold = xarMStRun(base, "--cache-dir", cacheDir, fastScript);
  const r13Warm = xarMStRun(base, "--cache-dir", cacheDir, fastScript);
  const ok13 = (
    al_truthy(xarMRc0(r13Sp))
      ? (
        (!(wantSp === null))
          ? (
            al_equal(xarMOut1(r13Sp), wantSp)
              ? (
                al_truthy(xarMOkOut(r13Cold, "fast-ok\n"))
                  ? (
                    al_truthy(xarMOkOut(r13Warm, "fast-ok\n"))
                      ? (
                        al_bool((al_vec_get_or(r13Warm, 3n, 0n) < al_vec_get_or(r13Cold, 3n, 0n))) &&
                        al_bool((al_vec_get_or(r13Warm, 3n, 0n) < 50000000n))
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const st13 = xarStRecord(ok13, "fast warm cache hit latency (<50ms) + ALIEN_SCRIPT_PATH", ("cold=" + xarFormatMs(al_vec_get_or(r13Cold, 3n, 0n)) + "ms, warm=" + xarFormatMs(al_vec_get_or(r13Warm, 3n, 0n)) + "ms"), st12);
  return st13;
}

/** Run core self-tests 1-8: cold/warm caching, invalidation, args, exit codes, --build-only, and --no-cache. */
// local
/** @param {XarStrlist} base @param {XarStrlist} rawBase @param {string} work @param {string} libDir @param {string} cacheDir @param {string} tmpRoot @param {string} modLeaf @param {string} appScript @param {string} argsScript @param {string} exitScript @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunCoreChecks(base, rawBase, work, libDir, cacheDir, tmpRoot, modLeaf, appScript, argsScript, exitScript) {
  const unusedCache = xarPathJoin(work, "unused_nocache_dir");
  const cmdApp = append(base, ["--lib-dir", libDir, "--cache-dir", cacheDir, appScript]);
  const r1 = xarStExec(cmdApp);
  const b1 = xarMStRun(base, "--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript);
  const bin1 = xarTrim(al_vec_get_or(b1, 1n, ""));
  const stamp1 = xarStStamp("%i:%Z", bin1);
  const ok1 = (
    al_truthy(xarMOkOut(r1, "val=15\n"))
      ? (
        al_truthy(xarMRc0(b1))
          ? (al_truthy(xarRegularFileP(bin1)) ? xarRegularFileP((bin1 + ".sha256")) : null)
          : null
      )
      : null
  );
  const st1 = xarStRecord(ok1, "cold compile + transitive --lib-dir import", ("cold=" + xarFormatMs(al_vec_get_or(r1, 3n, 0n)) + "ms"), [0n, 0n]);
  const r2 = xarStExec(cmdApp);
  const stamp2 = xarStStamp("%i:%Z", bin1);
  const ok2 = (
    al_truthy(xarMOkOut(r2, "val=15\n"))
      ? (
        al_bool((al_len(stamp1) > 0n)) &&
        (al_equal(stamp1, stamp2) && al_bool((al_vec_get_or(r2, 3n, 0n) < al_vec_get_or(r1, 3n, 0n))))
      )
      : null
  );
  const st2 = xarStRecord(ok2, "warm cache hit (reused + faster)", ("warm=" + xarFormatMs(al_vec_get_or(r2, 3n, 0n)) + "ms vs cold=" + xarFormatMs(al_vec_get_or(r1, 3n, 0n)) + "ms"), st1);
  writeFile(
    appScript,
    "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val2=\" (str (wrap-val))))\n  0)\n"
  );
  const r3 = xarStExec(cmdApp);
  const b3 = xarMStRun(base, "--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript);
  const bin3 = xarTrim(al_vec_get_or(b3, 1n, ""));
  const ok3 = (al_truthy(xarMOkOut(r3, "val2=15\n")) ? al_bool((!(al_equal(bin3, bin1)))) : null);
  const st3 = xarStRecord(ok3, "cache invalidation on script change", (al_truthy(ok3) ? "new cache key" : ("out=" + al_vec_get_or(r3, 1n, ""))), st2);
  writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 37))\n");
  const r4 = xarStExec(cmdApp);
  const b4 = xarMStRun(base, "--lib-dir", libDir, "--cache-dir", cacheDir, "--build-only", appScript);
  const bin4 = xarTrim(al_vec_get_or(b4, 1n, ""));
  const ok4 = (al_truthy(xarMOkOut(r4, "val2=42\n")) ? al_bool((!(al_equal(bin4, bin3)))) : null);
  const st4 = xarStRecord(ok4, "cache invalidation on transitive module change", (al_truthy(ok4) ? "new cache key" : ("out=" + al_vec_get_or(r4, 1n, ""))), st3);
  const r5a = xarMStRun(base, "--cache-dir", cacheDir, argsScript, "--help", "--unknown", "-h", "--", "-j", "4");
  const r5b = xarMStRun(base, "--cache-dir", cacheDir, "--", argsScript, "--help");
  const ok5 = (
    al_truthy(xarMOkOut(r5a, "(\"--help\" \"--unknown\" \"-h\" \"--\" \"-j\" \"4\")\n"))
      ? xarMOkOut(r5b, "(\"--help\")\n")
      : null
  );
  const st5 = xarStRecord(ok5, "verbatim argument forwarding (--help/--unknown/--)", (al_truthy(ok5) ? "forwarded exact" : ("out=" + al_vec_get_or(r5a, 1n, ""))), st4);
  const e0 = xarMStRun(base, "--cache-dir", cacheDir, exitScript, "0");
  const e1 = xarMStRun(base, "--cache-dir", cacheDir, exitScript, "1");
  const e2 = xarMStRun(base, "--cache-dir", cacheDir, exitScript, "2");
  const e42 = xarMStRun(base, "--cache-dir", cacheDir, exitScript, "42");
  const ok6 = (
    al_truthy(xarMRc0(e0))
      ? (
        al_bool((al_vec_get_or(e1, 0n, 0n) === 1n)) &&
        (al_bool((al_vec_get_or(e2, 0n, 0n) === 2n)) && al_bool((al_vec_get_or(e42, 0n, 0n) === 42n)))
      )
      : null
  );
  const st6 = xarStRecord(ok6, "exact exit code propagation (0, 1, 2, 42)", (xarMRcStr(e0) + "," + xarMRcStr(e1) + "," + xarMRcStr(e2) + "," + xarMRcStr(e42)), st5);
  const b7 = xarMStRun(base, "--cache-dir", cacheDir, "--build-only", argsScript);
  const bin7 = xarMOut1(b7);
  const d7 = (
    (al_truthy(xarMRc0(b7)) && al_truthy(xarAbsPathP(bin7)) && al_truthy(xarExecutableP(bin7)))
      ? xarStExec([bin7, "direct", "--ok"])
      : [1n, "", "", 0n]
  );
  const bad7 = xarMStRun(base, "--build-only", "--no-cache", argsScript);
  const gcOk = (
    al_truthy(head(xarParseArgsLoop(["--gc-size", "4294967296", argsScript], xarDefaultOpts())))
      ? (
        al_truthy(head(xarParseArgsLoop(["--gc-size", "0", argsScript], xarDefaultOpts())))
          ? (
            al_bool((head(xarParseArgsLoop(["--gc-size", "4294967297", argsScript], xarDefaultOpts())) === null)) &&
            (
              al_bool((head(xarParseArgsLoop(["--gc-size", "2305843009213693953", argsScript], xarDefaultOpts())) === null)) &&
              al_bool((head(xarParseArgsLoop(["--gc-thresh", "999999999999999999999999", argsScript], xarDefaultOpts())) === null))
            )
          )
          : null
      )
      : null
  );
  const ok7 = (
    al_truthy(xarMRc0(b7))
      ? (
        al_truthy(xarMOkOut(d7, "(\"direct\" \"--ok\")\n"))
          ? ((al_vec_get_or(bad7, 0n, 0n) === 2n) ? gcOk : null)
          : null
      )
      : null
  );
  const st7 = xarStRecord(ok7, "--build-only direct exec, --no-cache conflict & --gc-size 0..4294967296 bound", (
    al_truthy(ok7)
      ? "verified"
      : ("rc=" + xarMRcStr(b7) + "/" + xarMRcStr(d7) + "/" + xarMRcStr(bad7))
  ), st6);
  const r8a = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", argsScript, "nocache"]));
  const left8a = xarStDirEntryCount(tmpRoot);
  const r8b = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", exitScript, "42"]));
  const left8b = xarStDirEntryCount(tmpRoot);
  const r8c = xarStExecEnvNocache(tmpRoot, append(rawBase, ["--cache-dir", unusedCache, argsScript, "env-nocache"]));
  const left8c = xarStDirEntryCount(tmpRoot);
  const r8d = xarStExecEnvNocache(tmpRoot, append(rawBase, ["--cache-dir", cacheDir, "--build-only", argsScript]));
  const ok8 = (
    al_truthy(xarMOkOut(r8a, "(\"nocache\")\n"))
      ? (
        (left8a === 0n)
          ? (
            (al_vec_get_or(r8b, 0n, 0n) === 42n)
              ? (
                (left8b === 0n)
                  ? (
                    al_truthy(xarMOkOut(r8c, "(\"env-nocache\")\n"))
                      ? (
                        (left8c === 0n)
                          ? (
                            (!al_truthy(xarDirP(unusedCache)))
                              ? (al_truthy(xarMRc0(r8d)) ? xarRegularFileP(xarMOut1(r8d)) : null)
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return xarStRecord(ok8, "--no-cache & ALIEN_SCRIPT_NO_CACHE=1 temp dir cleanup", ("leftover=" + al_str(left8a) + "," + al_str(left8b) + "," + al_str(left8c)), st7);
}

/** Run self-test 9: cache and module symlink guards (fail closed on symlinked cache/lib paths, allow symlinked CWD). */
// local
/** @param {XarStrlist} base @param {string} work @param {string} cacheDir @param {string} realSymTgt @param {string} symCache @param {string} symWork @param {string} argsScript @param {readonly bigint[]} st8 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunSymlinkChecks(base, work, cacheDir, realSymTgt, symCache, symWork, argsScript, st8) {
  const r9a = xarMStRun(base, "--cache-dir", symCache, argsScript);
  const r9b = xarMStRun(base, "--cache-dir", (symCache + " "), argsScript);
  const r9c = xarMStRunIn(symCache, base, "--cache-dir", "relcache", argsScript);
  const r9e = xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../sym_cache/sub"), argsScript);
  const dangSym = xarPathJoin(work, "dang_sym");
  const _ds9 = sysExec(["ln", "-s", xarPathJoin(realSymTgt, "nonexistent"), dangSym], "");
  const r9j = xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../sym_cache/.."), argsScript);
  const r9k = xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../dang_sym/.."), argsScript);
  const r9l = xarMStRun(base, "--cache-dir", xarPathJoin(work, "ghost/../dang_sym/../sub"), argsScript);
  const sgidParent = xarPathJoin(work, "sgid_parent");
  const _sg1 = sysMkdir(sgidParent);
  const _sg2 = sysExec(["chmod", "--", "2755", sgidParent], "");
  const r9d = xarMStRun(base, "--cache-dir", xarPathJoin(sgidParent, "subcache"), argsScript, "sgid-ok");
  const realCwd9 = xarPathJoin(work, "real_cwd9");
  const dangPwd9 = xarPathJoin(work, "dangling_pwd9");
  const _rc9 = sysMkdir(realCwd9);
  const _dp9 = sysExec(["ln", "-s", xarPathJoin(work, "no_such_dir/../real_cwd9"), dangPwd9], "");
  const r9f = xarStExec(append(
    [
      "/bin/sh",
      "-c",
      "CDPATH=; cd -- \"$1\" && PWD=\"$2\" && export PWD && shift 2 && exec -- \"$@\"",
      "_",
      realCwd9,
      dangPwd9
    ],
    base,
    ["--cache-dir", "okcache", argsScript, "dpwd-ok"]
  ));
  const r9g = xarMStRunIn(symWork, base, "--lib-dir", "lib", "--cache-dir", cacheDir, "./app.aln");
  const r9h = xarMStRunIn(work, base, "--lib-dir", "sym_lib", "--cache-dir", cacheDir, "./app.aln");
  const r9i = xarMStRunIn(work, base, "--lib-dir", "ghost/../sym_lib", "--cache-dir", cacheDir, "./app.aln");
  const r9m = xarMStRunIn(
    work,
    base,
    "--lib-dir",
    "ghost/../sym_lib/../lib",
    "--cache-dir",
    cacheDir,
    "./app.aln"
  );
  const tgtCnt = xarStDirEntryCount(realSymTgt);
  const ok9 = (
    al_truthy(xarMAllFailHas("symlink", r9a, r9c, r9e, r9j, r9k, r9l, r9h, r9i, r9m))
      ? (
        al_truthy(xarMRc0(r9b))
          ? (
            (tgtCnt === 0n)
              ? (
                al_truthy(xarMOkOut(r9d, "(\"sgid-ok\")\n"))
                  ? (al_truthy(xarMOkOut(r9f, "(\"dpwd-ok\")\n")) ? xarMOkOut(r9g, "val2=42\n") : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return xarStRecord(ok9, "cache & module symlink guards (cache-cwd fail-closed, mod-cwd ok)", ("rc=" + xarMRcStr(r9a) + "/" + xarMRcStr(r9c) + "/" + xarMRcStr(r9e) + "/" + xarMRcStr(r9g) + "/" + xarMRcStr(r9h) + "/" + xarMRcStr(r9i) + ", target-entries=" + al_str(tgtCnt)), st8);
}

/** Run self-tests 14-15: --no-typecheck bypass, --strict-types conflict, and typecheck-mode cache key separation. */
// local
/** @param {XarStrlist} base @param {string} work @param {string} cacheDir @param {string} tmpRoot @param {string} argsScript @param {string} notcScript @param {readonly bigint[]} st13 @caps (!io !fs !exec !try) @returns {readonly bigint[]} */
function xarStRunTypecheckChecks(base, work, cacheDir, tmpRoot, argsScript, notcScript, st13) {
  const r14a = xarMStRun(base, "--cache-dir", cacheDir, notcScript);
  const r14b = xarMStRun(base, "--cache-dir", cacheDir, "--no-typecheck", notcScript);
  const r14c = xarStExecTmpdir(tmpRoot, append(base, ["--no-cache", "--no-typecheck", notcScript]));
  const b14a = xarMStRun(base, "--cache-dir", cacheDir, "--build-only", argsScript);
  const b14b = xarMStRun(base, "--cache-dir", cacheDir, "--no-typecheck", "--build-only", argsScript);
  const bin14a = xarMOut1(b14a);
  const bin14b = xarMOut1(b14b);
  const ok14 = (
    (!(al_vec_get_or(r14a, 0n, 0n) === 0n))
      ? (
        al_truthy(al_or(
          xarStrContainsP(al_vec_get_or(r14a, 2n, ""), "Type error"),
          () => xarStrContainsP(al_vec_get_or(r14a, 1n, ""), "Type error")
        ))
          ? (
            al_truthy(xarMOkOut(r14b, "2\n"))
              ? (
                al_truthy(xarMOkOut(r14c, "2\n"))
                  ? (
                    al_truthy(xarMRc0(b14a))
                      ? (
                        al_truthy(xarMRc0(b14b))
                          ? (
                            al_truthy(xarRegularFileP(bin14a))
                              ? (al_truthy(xarRegularFileP(bin14b)) ? al_bool((!(al_equal(bin14a, bin14b)))) : null)
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const st14 = xarStRecord(ok14, "--no-typecheck bypass + cache key separation", (
    al_truthy(ok14)
      ? "distinct cache keys"
      : ("rc=" + xarMRcStr(r14a) + "/" + xarMRcStr(r14b) + "/" + xarMRcStr(r14c))
  ), st13);
  const strictScript = xarPathJoin(work, "strict_ok.aln");
  const _w15 = writeFile(strictScript, "(def xa-cli-main () -> i64 !io (print \"strict-ok\") 0)\n");
  const r15Cf = xarMStRun(base, "--strict-types", "--no-typecheck", strictScript);
  const r15Run = xarMStRun(base, "--cache-dir", cacheDir, "--strict-types", strictScript);
  const b15d = xarMStRun(base, "--cache-dir", cacheDir, "--build-only", strictScript);
  const b15n = xarMStRun(base, "--cache-dir", cacheDir, "--no-typecheck", "--build-only", strictScript);
  const b15s = xarMStRun(base, "--cache-dir", cacheDir, "--strict-types", "--build-only", strictScript);
  const bin15d = xarMOut1(b15d);
  const bin15n = xarMOut1(b15n);
  const bin15s = xarMOut1(b15s);
  const ok15s = (
    al_truthy(xarMFailHas(r15Cf, "--strict-types cannot be combined with --no-typecheck"))
      ? (
        al_truthy(xarMOkOut(r15Run, "strict-ok\n"))
          ? (
            al_truthy(xarMRc0(b15d))
              ? (
                al_truthy(xarMRc0(b15n))
                  ? (
                    al_truthy(xarMRc0(b15s))
                      ? (
                        al_truthy(xarRegularFileP(bin15d))
                          ? (
                            al_truthy(xarRegularFileP(bin15n))
                              ? (
                                al_truthy(xarRegularFileP(bin15s))
                                  ? (al_bool((!(al_equal(bin15s, bin15d)))) && al_bool((!(al_equal(bin15s, bin15n)))))
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return xarStRecord(ok15s, "--strict-types flag parsing, --no-typecheck conflict, and distinct cache key", (
    al_truthy(ok15s)
      ? "3 distinct tc/no-tc/strict cache keys"
      : ("cf=" + xarMRcStr(r15Cf) + " run=" + xarMRcStr(r15Run))
  ), st14);
}

/** Execute the 30-check built-in self-test suite in an isolated temporary workspace. */
/** @param {XarOpts} opts @param {string} selfExe @param {string} selfDir @param {unknown} mnts @caps (!io !fs !exec !try) @returns {bigint} */
function xarRunSelfTest(opts, selfExe, selfDir, mnts) {
  return xarLetOkWith(
    e(xarErr(e, 1n)),
    (cli(xarResolveTool(al_map_get_or(opts, "cli", null), selfDir, ["alien"], "alien CLI", "--cli", mnts)))(
      compiler(
        xarResolveTool(
          al_map_get_or(opts, "compiler", null),
          selfDir,
          ["alien-compiler", "xa_stage2"],
          "compiler",
          "--compiler",
          mnts
        )
      ),
      work(xarMktempDir("alien-run-selftest"))
    ),
    (() => {
      const procEnv = xarLoadProcEnv();
      const gcSize = al_map_get_or(opts, "gc-size", null);
      const cliRp = xarRealpath(cli);
      const compRp = xarRealpath(compiler);
      const cliAbs = ((!(cliRp === null)) ? cliRp : cli);
      const compAbs = ((!(compRp === null)) ? compRp : compiler);
      const rawBase = xarStBaseCmd(selfExe, cliAbs, compAbs, gcSize);
      const base = (
        al_equal(xarGetenv(procEnv, "ALIEN_SCRIPT_NO_CACHE"), "1")
          ? append(["/usr/bin/env", "-u", "ALIEN_SCRIPT_NO_CACHE"], rawBase)
          : rawBase
      );
      const libDir = xarPathJoin(work, "lib");
      const subDir = xarPathJoin(libDir, "sub");
      const cacheDir = xarPathJoin(work, "cache");
      const tmpRoot = xarPathJoin(work, "tmproot");
      const realSymTgt = xarPathJoin(work, "real_cache");
      const symCache = xarPathJoin(work, "sym_cache");
      const symWork = xarPathJoin(work, "sym_work");
      const symLib = xarPathJoin(work, "sym_lib");
      const modLeaf = xarPathJoin(subDir, "leaf.aln");
      const modWrap = xarPathJoin(libDir, "wrap.aln");
      const appScript = xarPathJoin(work, "app.aln");
      const argsScript = xarPathJoin(work, "args.aln");
      const exitScript = xarPathJoin(work, "exit_code.aln");
      const notcScript = xarPathJoin(work, "notc.aln");
      sysMkdir(libDir);
      sysMkdir(subDir);
      sysMkdir(tmpRoot);
      sysMkdir(realSymTgt);
      sysExec(["ln", "-s", realSymTgt, symCache], "");
      sysExec(["ln", "-s", work, symWork], "");
      sysExec(["ln", "-s", libDir, symLib], "");
      writeFile(modLeaf, "(module sub.leaf\n  (export leaf-val)\n  (def leaf-val () 10))\n");
      writeFile(
        modWrap,
        "(module wrap\n  (export wrap-val)\n  (import sub.leaf)\n  (def wrap-val () (+ (leaf-val) 5)))\n"
      );
      writeFile(
        appScript,
        "(import wrap)\n(def xa-cli-main () !io\n  (print (cat \"val=\" (str (wrap-val))))\n  0)\n"
      );
      writeFile(argsScript, "(def xa-cli-main () !io\n  (print (format-sexp (cdr (sys-argv))))\n  0)\n");
      writeFile(
        exitScript,
        "(def xa-cli-main () !io\n  (let ((a (cdr (sys-argv))))\n    (if (null a) 0 (string-to-number (car a)))))\n"
      );
      writeFile(
        notcScript,
        "(def f ((xs (list i64))) -> i64 (len xs))\n(def xa-cli-main () !io\n  (print (str (f (list \"a\" \"b\"))))\n  0)\n"
      );
      const st8 = xarStRunCoreChecks(base, rawBase, work, libDir, cacheDir, tmpRoot, modLeaf, appScript, argsScript, exitScript);
      const st9 = xarStRunSymlinkChecks(base, work, cacheDir, realSymTgt, symCache, symWork, argsScript, st8);
      const st13 = xarStRunSafetyAndSpeed(base, work, cacheDir, st9);
      const st15s = xarStRunTypecheckChecks(base, work, cacheDir, tmpRoot, argsScript, notcScript, st13);
      const st23 = xarStRunAuditChecks(selfExe, cliAbs, compAbs, base, work, cacheDir, xarPathJoin(work, "fast_hello.aln"), st15s);
      const stFinal = xarStRunSnapshotChecks(cliAbs, base, work, xarStRunLibcacheChecks(cliAbs, base, work, xarStRunEntryChecks(cliAbs, base, work, st23)));
      xarRmTempDir(work);
      print(("alien-run self-test: " + al_str(al_vec_get_or(stFinal, 0n, 0n)) + " passed, " + al_str(al_vec_get_or(stFinal, 1n, 1n)) + " failed"));
      if ((al_vec_get_or(stFinal, 1n, 1n) === 0n)) {
        return 0n;
      } else {
        return 1n;
      }
    })()
  );
}

