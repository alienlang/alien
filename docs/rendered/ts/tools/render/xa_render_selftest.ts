// [Alien pure view (ts) | 229 fns, 0 structs | 121 effectful]
// effects: sys-exec=64, spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v: any, i: any, d: any): any { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_list_head_or(xs: any, d: any): any { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Assert that none of `needles` appear in pre-bound haystack `h`. */
// macro
export function xarStMHasNoneIn(h: unknown, ...needles: readonly unknown[]): unknown {
  if ((needles === null)) {
    return [sym("not"), null];
  } else if ((tail(needles) === null)) {
    return [sym("not"), [sym("xar-str-contains-p"), h, head(needles)]];
  } else {
    return [sym("and"), [sym("not"), [sym("xar-str-contains-p"), h, head(needles)]], [sym("xar-st-m-has-none-in"), h, ...tail(needles)]];
  }
}

/** Evaluate `hay` once and assert that none of the listed substrings appear in it. */
// macro
export function xarStMHasNone(hay: unknown, ...needles: readonly unknown[]): unknown {
  if ((needles === null)) {
    return [sym("progn"), hay, [sym("not"), null]];
  } else {
    return [sym("let"), [[sym("h#"), hay]], [sym("xar-st-m-has-none-in"), sym("h#"), ...needles]];
  }
}

/** Evaluate `hay` once and check `(:has s1 ...)` and `(:no s1 ...)` substring assertions. */
// macro
export function xarStMChk(hay: unknown, ...clauses: readonly unknown[]): unknown {
  const go = ((self, h, cls, acc) => {
    if ((cls === null)) {
      return reverse(acc);
    } else {
      const cl = head(cls);
      const chk = (
        al_eq(head(cl), sym(":no"))
          ? [sym("xar-st-m-has-none-in"), h, ...tail(cl)]
          : [sym("xar-has-all-in"), h, ...tail(cl)]
      );
      return self(self, h, tail(cls), cons(chk, acc));
    }
  });
  if ((clauses === null)) {
    return [sym("progn"), hay, [sym("not"), null]];
  } else {
    return [sym("let"), [[sym("h#"), hay]], [sym("and"), ...(go(go, sym("h#"), clauses, null))]];
  }
}

/** Render `forms` to one or more targets `(var lang [ann])`, binding each output string in a flat `let`. */
// macro
export function xarStMRender(forms: unknown, specs: unknown, ...body: readonly unknown[]): unknown {
  const bforms = ((body === null) ? [null] : body);
  const go = ((self, f, sp, acc) => {
    if ((sp === null)) {
      return reverse(acc);
    } else {
      const it = head(sp);
      const v = head(it);
      const lg = head(tail(it));
      const an = ((tail(tail(it)) === null) ? null : head(tail(tail(it))));
      return self(self, f, tail(sp), cons([v, [sym("xar-st-m-r"), f, lg, an]], acc));
    }
  });
  return [sym("let"), [[sym("fs#"), forms]], [sym("let"), go(go, sym("fs#"), specs, null), ...bforms]];
}

/** Render `forms` with original `src` to one or more targets, binding each output string in a flat `let`. */
// macro
export function xarStMRenderSrc(src: unknown, forms: unknown, specs: unknown, ...body: readonly unknown[]): unknown {
  const bforms = ((body === null) ? [null] : body);
  const go = ((self, s, f, sp, acc) => {
    if ((sp === null)) {
      return reverse(acc);
    } else {
      const it = head(sp);
      const v = head(it);
      const lg = head(tail(it));
      const an = ((tail(tail(it)) === null) ? null : head(tail(tail(it))));
      const rhs = (al_eq(lg, sym(":go")) ? [sym("xar-st-m-rgo"), s, f, an] : (al_eq(lg, sym(":cmp-src")) ? [sym("xar-st-m-rcmp-src"), s, f, ((an === null) ? [sym("map")] : an)] : (al_eq(lg, sym(":cmp")) ? [sym("xar-st-m-rcmp"), f, ((an === null) ? "" : an), [sym("map")]] : [sym("xar-st-m-rs"), s, f, lg, an])));
      return self(self, s, f, tail(sp), cons([v, rhs], acc));
    }
  });
  return [sym("let"), [[sym("src#"), src], [sym("fs#"), forms]], [sym("let"), go(go, sym("src#"), sym("fs#"), specs, null), ...bforms]];
}

/** Validate one or more `(ok-var err-var fname content kind)` specs in `td` with automatic unlink. */
// macro
export function xarStMWithVal(td: unknown, specs: unknown, ...body: readonly unknown[]): unknown {
  const bforms = ((body === null) ? [null] : body);
  const go = ((self, tdv, sp) => {
    if ((sp === null)) {
      return [sym("progn"), ...bforms];
    } else {
      const it = head(sp);
      const okv = head(it);
      const errv = head(tail(it));
      const fn = head(tail(tail(it)));
      const cnt = head(tail(tail(tail(it))));
      const knd = head(tail(tail(tail(tail(it)))));
      return [sym("bind"), [okv, errv], [sym("xar-st-m-val"), tdv, fn, cnt, knd], self(self, tdv, tail(sp))];
    }
  });
  return [sym("let"), [[sym("td#"), td]], go(go, sym("td#"), specs)];
}

/** Format boolean diagnostic flags `((label expr) ...)` into `" k1=<t|nil> k2=<t|nil>..."`. */
// macro
export function xarStMFlags(...pairs: readonly unknown[]): unknown {
  const go = ((self, ps, acc) => {
    if ((ps === null)) {
      return reverse(acc);
    } else {
      const p = head(ps);
      return self(self, tail(ps), cons([sym("xar-st-m-tf"), head(tail(p))], cons((" " + head(p) + "="), acc)));
    }
  });
  return [sym("cat"), ...(go(go, pairs, null))];
}

/** Format validator result triples `((label ok err) ...)` using `xar-okstr`. */
// macro
export function xarStMOkstrs(...triples: readonly unknown[]): unknown {
  const go = ((self, ts, first, acc) => {
    if ((ts === null)) {
      return reverse(acc);
    } else {
      const it = head(ts);
      const lbl = (al_truthy(first) ? (head(it) + "=") : (" " + head(it) + "="));
      return self(self, tail(ts), null, cons([sym("xar-okstr"), head(tail(it)), head(tail(tail(it)))], cons(lbl, acc)));
    }
  });
  return [sym("cat"), ...(go(go, triples, true, null))];
}

/** Return `"t"` for truthy and `"nil"` for nil in self-test diagnostic strings. */
// local
function xarStMTf(b: unknown): unknown {
  if (al_truthy(b)) {
    return "t";
  } else {
    return "nil";
  }
}

/** Render `forms` to `lang` and return only the rendered output string. */
// local
function xarStMR(forms: unknown, lang: unknown, ann: unknown): unknown {
  const [out, _d, _s, _i, _l] = xarRenderProgram(forms, lang, ann);
  return out;
}

/** Render `forms` with original `src` to `lang` and return only the rendered output string. */
// local
function xarStMRs(src: unknown, forms: unknown, lang: unknown, ann: unknown): unknown {
  const [out, _d, _s, _i, _l] = xarRenderProgramSrc(src, forms, lang, ann);
  return out;
}

/** Render `forms` with original `src` to Go and return only the rendered output string. */
// local
function xarStMRgo(src: unknown, forms: unknown, ann: unknown): unknown {
  const [out, _d, _s, _i, _l] = xarRenderGoProgramSrc(src, forms, ann);
  return out;
}

/** Render `forms` with original `src` to Compact Alien and return only the rendered output string. */
// local
function xarStMRcmpSrc(src: unknown, forms: unknown, docmap: unknown): unknown {
  const [out, _d, _s, _i, _l] = xarRenderCompactSrc(src, forms, docmap);
  return out;
}

/** Render `forms` from AST to Compact Alien and return only the rendered output string. */
// local
function xarStMRcmp(forms: unknown, pfx: unknown, docmap: unknown): unknown {
  const [out, _d, _s, _i, _l] = xarRenderCompact(forms, pfx, docmap);
  return out;
}

/** Write `content` to `td/fname`, validate with `kind`, unlink temp files, and return `(values ok err)`. */
// local
/** @caps (!io !fs !exec) */
function xarStMVal(td: unknown, fname: unknown, content: unknown, kind: unknown): unknown {
  const p = xarPathJoin(td, fname);
  writeFile(p, content);
  const [ok, err] = (al_equal(kind, "py") ? xarValidatePy(p) : (al_equal(kind, "js") ? xarValidateJs(p) : (al_equal(kind, "ts") ? xarValidateTs(p) : (al_equal(kind, "rust") ? xarValidateRust(p, td) : (al_equal(kind, "go") ? xarValidateGo(p) : (al_equal(kind, "erl") ? xarValidateErl(p, td) : xarValidateCpp(p)))))));
  xarSafeUnlink(p);
  if ((al_equal(kind, "erl") && (al_len(fname) > 4n))) {
    xarSafeUnlink(xarPathJoin(td, (al_sub(fname, 0n, al_wrap((al_len(fname) - 4n))) + ".beam")));
  }
  return [ok, err];
}

/**
 * Print a `[PASS]` or `[FAIL]` self-test status line with optional detail text and return the boolean
 * outcome.
 */
/** @caps !io */
export function xarStReport(name: unknown, ok: unknown, detail: unknown): unknown {
  print(((al_truthy(ok) ? "[PASS] " : "[FAIL] ") + name + ((al_len(detail) === 0n) ? "" : (" -- " + detail))));
  return ok;
}

/**
 * ---- Optional-tool preflight (python3/node are OPTIONAL; missing => explicit [SKIP]) ----
 * sys-exec resolves bare names only in /usr/bin:/bin:/usr/local/bin: probe those dirs in that
 * exact order (preferring Python >= 3.10 for PEP 634 match/case checks) plus validated
 * $HOME/.local/bin and exec by absolute path. Skips are appended to <td>/skips.log.
 */
/** @caps !fs-ro */
export function xarExecFileP(p: unknown): unknown {
  const st = sysStat(p);
  return (
    al_bool((!(st === null))) &&
    (al_bool((!(al_truthy(nth(3n, st))))) && al_bool((!((nth(2n, st) & 73n) === 0n))))
  );
}

/**
 * Check that a system directory/binary (e.g. /usr/local/bin/python3) is not world-writable and
 * (if group-writable) is owned by root or current user's group.
 */
/** @caps !exec */
export function xarTrustedSysPathP(p: unknown): unknown {
  const shCmd = "chk() { m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; [ \"$4\" = root ] || [ -O \"$1\" ] || return 1;; esac; return 0; }; d=$(dirname -- \"$1\"); [ -f \"$1\" ] && [ -x \"$1\" ] && chk \"$d\" && chk \"$1\"";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", p], "");
  return al_bool((head(ex) === 0n));
}

/**
 * Probe a list of standard binary directories for an executable regular file matching the requested
 * tool name.
 */
/** @caps !fs-ro */
export function xarWhichLoop(name: unknown, dirs: unknown): unknown {
  if ((dirs === null)) {
    return "";
  } else {
    const p = (head(dirs) + "/" + name);
    if (al_truthy(xarExecFileP(p))) {
      return p;
    } else {
      return xarWhichLoop(name, tail(dirs));
    }
  }
}

/**
 * Safely locate an executable in `$HOME/.local/bin` only if both directory and binary pass ownership
 * and non-world-writable checks.
 */
/** @caps !exec */
export function xarWhichLocal(name: unknown): unknown {
  const shCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
  if ((head(ex) === 0n)) {
    return head(tail(ex));
  } else {
    return "";
  }
}

/** Probe a candidate Python binary to ensure its version is >= 3.10 as required by rendered Python code. */
/** @caps !exec */
export function xarPy310OkP(p: unknown): unknown {
  const ex = sysExec([p, "-c", "import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)"], "");
  return al_bool((head(ex) === 0n));
}

/** Scan candidate Python paths with executable and optional `/usr/local/` trust checks, preferring the first >= 3.10 interpreter while keeping an older fallback. */
/** @caps (!fs-ro !exec) */
export function xarWhichPyLoop(cands: unknown, firstAny: unknown, checkTrust: unknown): unknown {
  if ((cands === null)) {
    return [null, firstAny];
  } else {
    const p = head(cands);
    if (((al_len(p) > 0n) &&
      al_truthy(xarExecFileP(p)) &&
      ((!al_truthy(checkTrust)) ||
        (!(al_truthy(stringEqAt(p, 0n, "/usr/local/")))) ||
        al_truthy(xarTrustedSysPathP(p))))) {
      if (al_truthy(xarPy310OkP(p))) {
        return [true, p];
      } else {
        return xarWhichPyLoop(tail(cands), (al_equal(firstAny, "") ? p : firstAny), checkTrust);
      }
    } else {
      return xarWhichPyLoop(tail(cands), firstAny, checkTrust);
    }
  }
}

/** Resolve the best available `python3` binary across trusted system paths first, then user-owned `~/.local/bin` versioned candidates. */
/** @caps (!fs-ro !exec) */
export function xarWhichPy(): unknown {
  const [ok0, p0] = xarWhichPyLoop(["/usr/bin/python3", "/bin/python3", "/usr/local/bin/python3"], "", true);
  if (al_truthy(ok0)) {
    return p0;
  } else {
    const locCands = [
      xarWhichLocal("python3"),
      xarWhichLocal("python3.12"),
      xarWhichLocal("python3.11"),
      xarWhichLocal("python3.10")
    ];
    const [_ok1, p1] = xarWhichPyLoop(locCands, p0, null);
    return p1;
  }
}

/**
 * Resolve an optional host tool (`python3`/`node`) to its absolute path across standard bin dirs and
 * validated `$HOME/.local/bin`.
 */
/** @caps (!fs-ro !exec) */
export function xarWhich(name: unknown): unknown {
  if (al_equal(name, "python3")) {
    return xarWhichPy();
  } else {
    const p = xarWhichLoop(name, ["/usr/bin", "/bin", "/usr/local/bin"]);
    if (al_equal(p, "")) {
      return xarWhichLocal(name);
    } else {
      return p;
    }
  }
}

/** Verify that a cached tool path from the self-test temp directory still points to a trusted system or owned `~/.local/bin` executable. */
/** @caps (!fs-ro !exec) */
export function xarTrustedCachedToolP(name: unknown, p: unknown): unknown {
  if (al_equal(p, "")) {
    return true;
  } else if ((al_equal(p, ("/usr/bin/" + name)) || al_equal(p, ("/bin/" + name)))) {
    return xarExecFileP(p);
  } else if (al_equal(p, ("/usr/local/bin/" + name))) {
    return (al_truthy(xarExecFileP(p)) ? xarTrustedSysPathP(p) : null);
  } else if (al_equal(name, "python3")) {
    return (
      al_equal(p, xarWhichLocal("python3")) ||
      (
        al_equal(p, xarWhichLocal("python3.12")) ||
        (al_equal(p, xarWhichLocal("python3.11")) || al_equal(p, xarWhichLocal("python3.10")))
      )
    );
  } else {
    return al_equal(p, xarWhichLocal(name));
  }
}

/** Confirm that a self-test cache directory is a non-symlink, user-owned `0700` directory before trusting cached tool paths inside it. */
/** @caps !exec */
export function xarCacheDirSafeP(td: unknown): unknown {
  const shCmd = "[ -d \"$1\" ] && [ ! -L \"$1\" ] && [ -O \"$1\" ] && [ \"$(stat -c '%a' -- \"$1\" 2>/dev/null)\" = 700 ]";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", td], "");
  return al_bool((head(ex) === 0n));
}

/** Atomically write a resolved tool path (`chmod 600` + rename) into `td` so parallel self-test workers skip redundant tool discovery. */
/** @caps !exec */
export function xarWriteToolCache(td: unknown, name: unknown, p: unknown): unknown {
  const shCmd = "t=$(mktemp \"$1/.tmp.tool.XXXXXX\") || exit 1; printf '%s' \"$3\" > \"$t\" && chmod 600 -- \"$t\" && mv -f -- \"$t\" \"$1/tool_$2.path\" || { rm -f -- \"$t\"; exit 1; }";
  return sysExec(["/bin/sh", "-c", shCmd, "_", td, name, p], "");
}

/**
 * Read-only cached lookup inside self-test temp dir (written atomically by xar-preflight-td before
 * spawning workers). Strictly validates both td ownership/mode and the cached executable against
 * the trusted system/$HOME/.local/bin allowlist; refuses any untrusted path.
 */
/** @caps (!fs !exec) */
export function xarWhichCached(name: unknown, refPath: unknown): unknown {
  const td = xarTdOf(refPath);
  const cf = (al_equal(td, "") ? "" : (td + "/tool_" + name + ".path"));
  if (((al_len(cf) > 0n) && (!(sysStat(cf) === null)) && al_truthy(xarCacheDirSafeP(td)))) {
    const p = readFile(cf);
    if (al_truthy(xarTrustedCachedToolP(name, p))) {
      return p;
    } else {
      return xarWhich(name);
    }
  } else {
    return xarWhich(name);
  }
}

/**
 * Extract the `xa_render_st_*` self-test temporary directory prefix from a test file path for skip
 * logging.
 */
export function xarTdOf(path: unknown): unknown {
  const pos = stringFind(path, "xa_render_st_", 0n);
  if ((pos < 0n)) {
    return "";
  } else {
    const sl = stringFind(path, "/", pos);
    if ((sl < 0n)) {
      return path;
    } else {
      return al_sub(path, 0n, sl);
    }
  }
}

/** Extract the enclosing self-test temp directory (including per-case `c_<idx>` subdirectories) from a path so `[SKIP]` notices log to the right `skips.log`. */
export function xarSkipTdOf(path: unknown): unknown {
  const pos = stringFind(path, "xa_render_st_", 0n);
  if ((pos < 0n)) {
    return "";
  } else {
    const sl = stringFind(path, "/", pos);
    if ((sl < 0n)) {
      return path;
    } else {
      const nxt = al_wrap((sl + 1n));
      if (al_truthy(stringEqAt(path, nxt, "c_"))) {
        const sl2 = stringFind(path, "/", nxt);
        if ((sl2 < 0n)) {
          return path;
        } else {
          return al_sub(path, 0n, sl2);
        }
      } else {
        return al_sub(path, 0n, sl);
      }
    }
  }
}

/**
 * Emit an explicit `[SKIP]` line for a missing optional tool and record it in the self-test
 * `skips.log`.
 */
/** @caps (!io !fs) */
export function xarSkip(tool: unknown, label: unknown, refPath: unknown): unknown {
  const td = xarSkipTdOf(refPath);
  print(("[SKIP] " + label + ": " + tool + " not found"));
  if (al_equal(td, "")) {
    null;
  } else {
    const lp = (td + "/skips.log");
    const old = ((sysStat(lp) === null) ? "" : readFile(lp));
    writeFile(lp, (old + tool + "|" + label + "\n"));
  }
  return null;
}

/** Count newline characters in a string (used to tally recorded `[SKIP]` entries in `skips.log`). */
export function xarCountNl(s: unknown, idx: unknown, acc: unknown): unknown {
  if ((idx >= al_len(s))) {
    return acc;
  } else {
    return xarCountNl(s, al_wrap((idx + 1n)), ((al_at(s, idx) === 10n) ? al_wrap((acc + 1n)) : acc));
  }
}

/**
 * Read `skips.log` from the self-test temp directory and return the total number of skipped
 * optional-tool checks.
 */
/** @caps !fs */
export function xarSkipCount(td: unknown): unknown {
  const lp = (td + "/skips.log");
  if ((sysStat(lp) === null)) {
    return 0n;
  } else {
    return xarCountNl(readFile(lp), 0n, 0n);
  }
}

/** "t" / "nil" / "skip" for report details */
export function xarOkstr(ok: unknown, err: unknown): unknown {
  if (al_equal(err, "SKIPPED")) {
    return "skip";
  } else if (al_truthy(ok)) {
    return "t";
  } else {
    return "nil";
  }
}

/** Run dependency preflight for optional `python3`/`node`/`gofmt`/`erlc`/`rustc`/`g++`/`go` tools, print availability, and cache resolved paths in `td` for parallel workers. */
/** @caps (!io !fs !exec) */
export function xarPreflightTd(td: unknown): unknown {
  print("--- dependency preflight (python3/node/gofmt/erlc/rustc/g++/go are optional; checks needing them [SKIP] when missing) ---");
  {
    const py = xarWhich("python3");
    const nd = xarWhich("node");
    const gf = xarWhich("gofmt");
    const el = xarWhich("erlc");
    const rs = xarWhich("rustc");
    const gp = xarWhich("g++");
    const go = xarWhich("go");
    xarWriteToolCache(td, "go", go);
    xarWriteToolCache(td, "python3", py);
    xarWriteToolCache(td, "node", nd);
    xarWriteToolCache(td, "gofmt", gf);
    xarWriteToolCache(td, "erlc", el);
    xarWriteToolCache(td, "rustc", rs);
    xarWriteToolCache(td, "g++", gp);
    print(("  python3: " + (al_equal(py, "") ? "MISSING" : py)));
    print(("  node: " + (al_equal(nd, "") ? "MISSING" : nd)));
    print(("  gofmt: " + (al_equal(gf, "") ? "MISSING" : gf)));
    print(("  erlc: " + (al_equal(el, "") ? "MISSING" : el)));
    print(("  rustc: " + (al_equal(rs, "") ? "MISSING" : rs)));
    print(("  g++: " + (al_equal(gp, "") ? "MISSING" : gp)));
    print(("  go: " + (al_equal(go, "") ? "MISSING" : go)));
  }
  return print("--- end preflight ---");
}

/**
 * Print the startup dependency preflight banner reporting whether optional host validator tools
 * were found.
 */
/** @caps (!io !fs-ro !exec) */
export function xarPreflight(): unknown {
  print("--- dependency preflight (python3/node/gofmt/erlc/g++ are optional; checks needing them [SKIP] when missing) ---");
  {
    const py = xarWhich("python3");
    const nd = xarWhich("node");
    const gf = xarWhich("gofmt");
    const el = xarWhich("erlc");
    const gp = xarWhich("g++");
    print(("  python3: " + (al_equal(py, "") ? "MISSING" : py)));
    print(("  node: " + (al_equal(nd, "") ? "MISSING" : nd)));
    print(("  gofmt: " + (al_equal(gf, "") ? "MISSING" : gf)));
    print(("  erlc: " + (al_equal(el, "") ? "MISSING" : el)));
    print(("  g++: " + (al_equal(gp, "") ? "MISSING" : gp)));
  }
  return print("--- end preflight ---");
}

/**
 * Syntax-check a rendered Python file via `python3 -c 'import ast...'`, returning `(values t
 * "SKIPPED")` if `python3` is absent.
 */
/** @caps (!io !fs !exec) */
export function xarValidatePy(path: unknown): unknown {
  const py = xarWhichCached("python3", path);
  if (al_equal(py, "")) {
    xarSkip("python3", ("python syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([py, "-c", "import ast, sys; ast.parse(open(sys.argv[1]).read())", path], "");
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/**
 * Syntax-check a rendered JS file via `node --check`, returning `(values t "SKIPPED")` if `node` is
 * absent.
 */
/** @caps (!io !fs !exec) */
export function xarValidateJs(path: unknown): unknown {
  const node = xarWhichCached("node", path);
  if (al_equal(node, "")) {
    xarSkip("node", ("javascript syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([node, "--check", path], "");
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/**
 * Validate rendered TypeScript via Node `stripTypeScriptTypes` plus ESM `--check`, returning
 * `(values t "SKIPPED")` if `node` or `stripTypeScriptTypes` is unavailable.
 */
/** @caps (!io !fs !exec) */
export function xarValidateTs(path: unknown): unknown {
  const node = xarWhichCached("node", path);
  if (al_equal(node, "")) {
    xarSkip("node", ("typescript syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const jsCmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" + "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" + "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" + "const r=cp.spawnSync(process.execPath,['--input-type=module','--check'],{input:out,encoding:'utf8'});" + "if(r.status!==0){process.stderr.write(r.stderr||'esm check failed');process.exit(r.status||1);}");
    const res = sysExec([node, "-e", jsCmd, path], "");
    if (((head(res) === 0n) && al_equal(nth(1n, res), "NO_STRIP_TS"))) {
      xarSkip("node(stripTypeScriptTypes)", ("typescript syntax check " + path), path);
      return [true, "SKIPPED"];
    } else {
      return [al_bool((head(res) === 0n)), nth(2n, res)];
    }
  }
}

/**
 * Validate self-contained rendered Rust via `rustc --edition=2021 --crate-type=lib --emit=metadata`,
 * returning `(values t "SKIPPED")` if `rustc` is absent.
 */
/** @caps (!io !fs !exec) */
export function xarValidateRust(path: unknown, td: unknown): unknown {
  const rs = xarWhichCached("rustc", path);
  if (al_equal(rs, "")) {
    xarSkip("rustc", ("rust syntax check " + path), path);
    return [true, "SKIPPED"];
  } else {
    const rmeta = xarPathJoin(td, "check.rmeta");
    const res = sysExec([rs, "--edition=2021", "--crate-type=lib", "--emit=metadata", "-o", rmeta, path], "");
    xarSafeUnlink(rmeta);
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/** Validate rendered Go output syntax via `gofmt -e`, reporting an explicit `[SKIP]` when `gofmt` is absent. */
/** @caps (!io !fs !exec) */
export function xarValidateGo(path: unknown): unknown {
  const gf = xarWhichCached("gofmt", path);
  if (al_equal(gf, "")) {
    xarSkip("gofmt", "go syntax check", path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([gf, "-e", path], "");
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/** Validate rendered Erlang output by compiling with `erlc` into a temp directory, reporting an explicit `[SKIP]` when `erlc` is absent. */
/** @caps (!io !fs !exec) */
export function xarValidateErl(path: unknown, td: unknown): unknown {
  const erlc = xarWhichCached("erlc", path);
  if (al_equal(erlc, "")) {
    xarSkip("erlc", "erlang erlc check", path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([erlc, "-o", td, path], "");
    return [al_bool((head(res) === 0n)), (nth(1n, res) + nth(2n, res))];
  }
}

/** Validate rendered C++20 output via `g++ -std=c++20 -Wall -Wextra -Werror -fsyntax-only`, reporting an explicit `[SKIP]` when `g++` is absent. */
/** @caps (!io !fs !exec) */
export function xarValidateCpp(path: unknown): unknown {
  const gpp = xarWhichCached("g++", path);
  if (al_equal(gpp, "")) {
    xarSkip("g++", "c++20 syntax check", path);
    return [true, "SKIPPED"];
  } else {
    const res = sysExec([gpp, "-std=c++20", "-Wall", "-Wextra", "-Werror", "-fsyntax-only", path], "");
    return [al_bool((head(res) === 0n)), nth(2n, res)];
  }
}

/** Compile a rendered C++20 program with `tool` (`g++` or `clang++`) under `-std=c++20 -Wall -Wextra -Werror` and execute it, expecting exit 0 and `want-out`. */
/** @caps (!io !fs !exec) */
export function xarCompileRunCpp(tool: unknown, path: unknown, td: unknown, wantOut: unknown): unknown {
  const bin = xarWhichCached(tool, path);
  if (al_equal(bin, "")) {
    xarSkip(tool, ("c++20 compile+run (" + tool + ")"), path);
    return [true, "SKIPPED"];
  } else {
    const exe = xarPathJoin(td, ("run_" + tool));
    const cres = sysExec([bin, "-std=c++20", "-Wall", "-Wextra", "-Werror", path, "-o", exe], "");
    if ((!(head(cres) === 0n))) {
      xarSafeUnlink(exe);
      return [null, (tool + " compile: " + nth(2n, cres))];
    } else {
      const rres = sysExec([exe], "");
      xarSafeUnlink(exe);
      if (((head(rres) === 0n) && al_equal(nth(1n, rres), wantOut))) {
        return [true, ""];
      } else {
        return [null, (tool + " run rc=" + al_str(head(rres)) + " out=" + nth(1n, rres) + " err=" + nth(2n, rres))];
      }
    }
  }
}

/**
 * Synthetic Alien program exercising exports, structs, shadowing `let*`, `mv-let`, `case`, `cond`,
 * `match`, f64, vectors, and quotes.
 */
export function xarStSyntheticSrc(): unknown {
  return ("(export calc-pt)\n" + "(defstruct pt x y)\n" + "(defstruct box tag inner)\n" + "(defun-local helper-inc (x)\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + "(defun match-stmt-demo (bx)\n" + "  (match bx\n" + "    ((box 'ok (pt px py)) (fx+ px py))\n" + "    (_ 0)))\n" + "(defun calc-pt (a b s m v)\n" + "  (let ((pt1 (make-pt a b))\n" + "        (a (fx+ a 10)))\n" + "    (mv-let (q r) (values (fx+ a b) (mod a 3))\n" + "      (let* ((fn (lambda (k) (fx+ k q)))\n" + "             (sub (slice s 0 2))\n" + "             (ch (char-code-at sub 0))\n" + "             (mv1 (map-put (make-map) 'k r))\n" + "             (has (map-has mv1 'k))\n" + "             (got (map-get mv1 'k))\n" + "             (v0 (vec-ref v 0))\n" + "             (fv (f64+ (f64 1) (f64 \"2.5\")))\n" + "             (c1 (case got ((0 1) 'low) (2 'two) (else 'other)))\n" + "             (c2 (cond ((null has) (error \"missing\")) ((fx> ch 0) (funcall fn r)) (t 0)))\n" + "             (m1 (match (make-box 'ok pt1)\n" + "                   ((box 'ok (pt px py)) (fx+ px py))\n" + "                   (_ (error \"bad box\")))))\n" + "        (let ((e1 (+ 1 (let ((z 2)) (if (fx= z 2) (fx+ m1 c2) (error \"never\"))))))\n" + "          (values e1 v0 fv c1 (helper-inc 4) #(1 2 3) '(a 1 \"x\")))))))\n");
}

/** Strip trailing ASCII whitespace and newlines from a string. */
export function xarTrimWsEnd(s: unknown, i: unknown): unknown {
  if ((i <= 0n)) {
    return "";
  } else {
    const cc = al_at(s, al_wrap((i - 1n)));
    if (((cc === 10n) || (cc === 13n) || (cc === 32n) || (cc === 9n))) {
      return xarTrimWsEnd(s, al_wrap((i - 1n)));
    } else {
      return al_sub(s, 0n, i);
    }
  }
}

/** Convenience wrapper trimming trailing whitespace from a string (e.g. `sys-exec` stdout). */
export function xarTrim(s: unknown): unknown {
  return xarTrimWsEnd(s, al_len(s));
}

/**
 * Create a scratch `/tmp/xa_render_st_XXXXXX` directory via `mktemp -d` for self-test syntax and
 * execution checks.
 */
/** @caps !exec */
export function xarMakeTempDir(): unknown {
  const res = sysExec(["mktemp", "-d", "/tmp/xa_render_st_XXXXXX"], "");
  if ((head(res) === 0n)) {
    const raw = nth(1n, res);
    const td = xarTrimWsEnd(raw, al_len(raw));
    if ((al_len(td) > 0n)) {
      return td;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Remove `skips.log` and the self-test temporary directory once all checks complete. */
/** @caps (!fs-rw !exec) */
export function xarRmTempDir(td: unknown): unknown {
  if ((!(td === null))) {
    return sysExec(["/bin/rm", "-rf", "--", td], "");
  } else {
    return null;
  }
}

/**
 * Self-test rendering the synthetic all-features program to py/js/ts/rust and validating Python/JS
 * syntax and idioms.
 */
/** @caps (!io !fs !exec) */
export function xarStSynthetic(td: unknown): unknown {
  return xarWithParsed(
    "synthetic-all-features",
    forms,
    xarStSyntheticSrc(),
    xarStMRender(forms, (pyOut("py", true))(jsOut("js", true), tsOut("ts"), rsOut("rust")), xarWithPyJsCheck(
      td,
      "syn",
      pyOut,
      jsOut,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const hasPure = (
          al_truthy(xarHasAll(pyOut, "pure view (python)", "0 effectful"))
            ? xarHasAll(jsOut, "pure view (js)", "0 effectful")
            : null
        );
        const hasIdioms = (
          al_truthy(xarHasAll(pyOut, "@dataclass(frozen=True)", "match "))
            ? (
              al_truthy(xarStrContainsP(jsOut, "function "))
                ? (
                  al_truthy(xarStrContainsP(tsOut, "export interface "))
                    ? xarStrContainsP(rsOut, "pub struct ")
                    : null
                )
                : null
            )
            : null
        );
        const ok = (al_truthy(pyOk) ? (al_truthy(jsOk) ? (al_truthy(hasPure) ? hasIdioms : null) : null) : null);
        return xarStReport("synthetic-all-features", ok, (
          al_truthy(ok)
            ? "py ast.parse=0, js node--check=0, ts/rust idioms ok"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("pure"(hasPure), "idioms"(hasIdioms)) + " py_err=" + pyErr + " js_err=" + jsErr)
        ));
      })()
    ))
  );
}

/**
 * Self-test verifying pure-by-default banners, static capability comments/tags (`!io`, `!fs-ro`,
 * `!dyn`, `!exec`), and absence of legacy `!pure`/`!IMPURE` markers.
 */
/** @caps (!io !fs !exec) */
export function xarStEffectsPureByDefault(td: unknown): unknown {
  const src = ("(def pure-add ((x i64) (y i64)) -> i64 (+ x y))\n" + "(def log-msg ((s str)) -> i64 !io (print s) 0)\n" + "(def read-and-log ((p str)) -> i64 (!io !fs-ro) (print (read-file p)) 0)\n" + "(def apply-dyn ((f (fn (i64) i64)) (x i64)) -> i64 !dyn (funcall f x))\n" + "(def run-cmd ((cmd str)) -> i64 !exec (car (sys-exec (list cmd) \"\")))\n");
  return xarWithParsed(
    "effects-pure-by-default",
    forms,
    src,
    (() => {
      const [pyOut, _d1, _s1, ef1, _l1] = xarRenderProgram(forms, "py", null);
      return xarStMRender(forms, jsOut("js")(tsOut("ts"), rsOut("rust")), (() => {
        const [cmpOut, _d5, _s5, ef5, _l5] = xarRenderProgram(forms, "compact", null);
        return xarWithPyJsCheck(
          td,
          "eff",
          pyOut,
          jsOut,
          pyOk,
          pyErr,
          jsOk,
          jsErr,
          (() => {
            const reCmp = xarParseLisp(cmpOut);
            const noLegacy = (
              al_bool((!(al_truthy(xarStrContainsP(pyOut, "!IMPURE"))))) &&
              (
                al_bool((!(al_truthy(xarStrContainsP(jsOut, "!IMPURE"))))) &&
                (
                  al_bool((!(al_truthy(xarStrContainsP(pyOut, "!pure"))))) &&
                  al_bool((!(al_truthy(xarStrContainsP(jsOut, "@pure")))))
                )
              )
            );
            const hasBanner = (
              (ef1 === 4n)
                ? (
                  (ef5 === 4n)
                    ? (
                      al_truthy(xarHasAll(
                        pyOut,
                        "[Alien pure view (python) | 5 fns, 0 structs | 4 effectful]",
                        "effects: sys-exec=1"
                      ))
                        ? xarStrContainsP(jsOut, "[Alien pure view (js) | 5 fns, 0 structs | 4 effectful]")
                        : null
                    )
                    : null
                )
                : null
            );
            const hasCaps = (
              al_truthy(xarHasAll(pyOut, "# !caps: !io\n", "# !caps: (!io !fs-ro)\n", "# !caps: !dyn\n", "# !caps: !exec\n"))
                ? (
                  al_truthy(xarHasAll(jsOut, "@caps !io", "@caps (!io !fs-ro)", "@caps !dyn"))
                    ? (
                      al_truthy(xarStrContainsP(tsOut, "@caps !dyn"))
                        ? (
                          al_truthy(xarHasAll(rsOut, "// !caps: !dyn\n", "// !caps: (!io !fs-ro)\n"))
                            ? (
                              (!(head(reCmp) === null))
                                ? xarHasAll(cmpOut, "-> i64 !io", "-> i64 (!io !fs-ro)", "-> i64 !dyn")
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
            const ok = (
              al_truthy(pyOk)
                ? (
                  al_truthy(jsOk)
                    ? (al_truthy(noLegacy) ? (al_truthy(hasBanner) ? hasCaps : null) : null)
                    : null
                )
                : null
            );
            return xarStReport("effects-pure-by-default", ok, (
              al_truthy(ok)
                ? "py ast.parse=0, js node--check=0, pure-by-default & !io/!fs-ro/!dyn/!exec ok"
                : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("leg"(noLegacy), "bnr"(hasBanner), "caps"(hasCaps)) + " py_err=" + pyErr + " js_err=" + jsErr)
            ));
          })()
        );
      })());
    })()
  );
}

/**
 * Stress self-test rendering `bench/mini_alien.aln` (when present) to Python and JS and
 * syntax-checking both.
 */
/** @caps (!io !fs !exec) */
export function xarStMiniAlien(td: unknown): unknown {
  if ((!al_truthy(xarRegularFileP("bench/mini_alien.aln")))) {
    return xarStReport("stress-mini-alien", true, "skipped (bench/mini_alien.aln not in cwd)");
  } else {
    const t0 = sysTimeNs();
    return xarWithParsed(
      "stress-mini-alien",
      forms,
      readFile("bench/mini_alien.aln"),
      (() => {
        const [pyOut, df, _st, _imp, pyl] = xarRenderProgram(forms, "py", null);
        const [jsOut, _df2, _st2, _imp2, jsl] = xarRenderProgram(forms, "js", null);
        const dtMs = xarFormatMs((sysTimeNs() - t0));
        return xarWithPyJsCheck(
          td,
          "mini",
          pyOut,
          jsOut,
          pyOk,
          pyErr,
          jsOk,
          jsErr,
          (() => {
            const ok = (al_truthy(pyOk) ? jsOk : null);
            return xarStReport("stress-mini-alien", ok, (
              al_truthy(ok)
                ? ("defuns=" + al_str(df) + " py_lines=" + al_str(pyl) + " js_lines=" + al_str(jsl) + " render_ms=" + dtMs)
                : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + " py_err=" + pyErr + " js_err=" + jsErr)
            ));
          })()
        );
      })()
    );
  }
}

/**
 * Self-test checking gradual type hints, PEP 484 / JSDoc / TS / Rust signatures, typed containers,
 * and short alias ops across all 4 target languages.
 */
/** @caps (!io !fs !exec) */
export function xarStTypedHints(td: unknown): unknown {
  const src = ("(defstruct point (x i64) (y i64))\n" + "(defstruct box (val f64))\n" + "(defstruct legacy-pt (x y))\n" + "(defstruct node (tag sym) val (next any))\n" + "(struct pair-box (a i64) (b str))\n" + "(defun add-pts ((a point) (b point)) -> point\n" + "  (let (((x i64) (fx+ (point-x a) (point-x b)))\n" + "        ((y i64) (fx+ (point-y a) (point-y b))))\n" + "    (make-point x y)))\n" + "(defun-local stats-fn ((xs (list i64)) (m (map str i64)) (fv f64-vec) n (f (fn (i64) i64))) -> (values i64 str)\n" + "  (let* (((k i64) (funcall f (vec-ref xs 0)))\n" + "         (v (f64-vec-ref fv 0)))\n" + "    (values (fx+ k (map-get m \"a\")) (number-to-string n))))\n" + "(def short-ops ((s str) (xs (list i64)) (v f64)) -> (values i64 str)\n" + "  (bind (k c) (values (len xs) (byte s 0))\n" + "    (let* ((m0 (map))\n" + "           (m1 (map \"a\" k \"b\" c))\n" + "           (m2 (put m1 \"c\" (int v)))\n" + "           (m3 (del m2 \"b\"))\n" + "           (ok (has m3 \"a\"))\n" + "           (g (get m3 \"a\"))\n" + "           (s1 (cat (sub s 0 1) (str g)))\n" + "           (x0 (at xs 0))\n" + "           (sy (sym s1)))\n" + "      (values (if ok (+ x0 g) 0) (str sy)))))\n" + "(def- local-inc ((x i64)) -> i64 (+ x 1))\n");
  return xarWithParsed(
    "typed-hints-all-langs",
    forms,
    src,
    xarStMRender(forms, pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")), xarWithPyJsCheck(
      td,
      "ty",
      pyOut,
      jsOut,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const pyChk = xarHasAll(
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
          "def local_inc(x: int) -> int:"
        );
        const jsChk = xarHasAll(
          jsOut,
          "@param {Point}",
          "@returns {Point}",
          "new Map([[\"a\", k], [\"b\", c]])",
          "al_at(s, 0n)",
          "al_int(v)"
        );
        const tsChk = xarHasAll(
          tsOut,
          "export function addPts(a: Point, b: Point): Point",
          "readonly x: bigint;",
          "readonly val: number;",
          "ReadonlyMap<string, bigint>",
          "Float64Array",
          "export interface PairBox",
          "export function shortOps(s: string, xs: readonly bigint[], v: number): [bigint, string]",
          "new Map()",
          "al_len(xs)"
        );
        const rsChk = xarHasAll(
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
          "g.to_string()"
        );
        const ok = (
          al_truthy(pyOk)
            ? (
              al_truthy(jsOk)
                ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? rsChk : null) : null) : null)
                : null
            )
            : null
        );
        return xarStReport("typed-hints-all-langs", ok, (
          al_truthy(ok)
            ? "py ast.parse=0 + PEP484, js node--check=0 + JSDoc, ts/rust typed ok"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
        ));
      })()
    ))
  );
}

/**
 * Self-test verifying source-preserving compact rewriting: canonical renames, preserved
 * comments/quotes, shadowing safety, size shrink, and re-parse parity.
 */
/** @caps !io */
export function xarStCompact(): unknown {
  const src = ("; keep-this-comment!\n" + "(defstruct pt (x i64) (y i64))\n" + "(defun-local helper ((n i64)) -> i64 (fx+ n 1))\n" + "(defun process ((s str) (i i64) (v vec) (fv f64-vec)) -> i64\n" + "  (mv-let (a b) (values (string-length s) (vec-ref v 0))\n" + "    (let* ((m0 (make-map))\n" + "           (m1 (map-put m0 \"k\" (number-to-string a)))\n" + "           (g (map-get m1 \"k\"))\n" + "           (c (char-code-at s i))\n" + "           (msg (string-append g \"\\n\\\"ok\\\"\"))\n" + "           (q '(defun string-append map-get))\n" + "           (fv-ok (fx+ (f64-vec-len fv) (f64->int (f64-vec-ref fv 0))))\n" + "           (sh1 (let ((str \"x\")) (number-to-string 5)))\n" + "           (sh2 (let ((sub (lambda (x) x))) (sub 1)))\n" + "           (sh3 (let ((string-length (lambda (x) x)) (sub 1))\n" + "                  (fx+ (string-length sub) (len msg)))))\n" + "      (fx+ (helper b) (fx+ c (fx+ (string-length (car q)) (fx+ fv-ok (fx+ (string-length sh1) (fx+ sh2 sh3)))))))))\n");
  return xarWithParsed(
    "compact-rerender-roundtrip",
    forms,
    src,
    (() => {
      const cmpOut = xarStMRcmpSrc(src, forms, new Map());
      const hasRenames = xarHasAll(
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
        "(char-code-at s i)"
      );
      const hasComment = xarStrContainsP(cmpOut, "; keep-this-comment!");
      const hasQuote = xarStrContainsP(cmpOut, "'(defun string-append map-get)");
      const hasF64vec = xarHasAll(cmpOut, "(f64-vec-len fv)", "(f64-vec-ref fv 0)");
      const hasShadow = xarHasAll(cmpOut, "(number-to-string 5)", "(sub 1)", "(string-length sub)");
      const hasTypes = xarStrContainsP(cmpOut, "((s str) (i i64) (v vec) (fv f64-vec)) -> i64");
      const shrankOk = (
        al_bool((al_len(cmpOut) < al_len(src))) &&
        al_bool((xarCountLines(cmpOut) === xarCountLines(src)))
      );
      const reparsedStd = xaStdParseLisp(cmpOut);
      const reparsedFast = xarParseLisp(cmpOut);
      const parseOk = (
        al_bool((!(head(reparsedFast) === null))) &&
        (
          al_bool((xarProperListLen(reparsedStd) === 3n)) &&
          al_bool((xarProperListLen(tail(reparsedFast)) === 3n))
        )
      );
      const ok = (
        al_truthy(hasRenames)
          ? (
            al_truthy(hasComment)
              ? (
                al_truthy(hasQuote)
                  ? (
                    al_truthy(hasF64vec)
                      ? (
                        al_truthy(hasShadow)
                          ? (al_truthy(hasTypes) ? (al_truthy(shrankOk) ? parseOk : null) : null)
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
      return xarStReport("compact-rerender-roundtrip", ok, (
        al_truthy(ok)
          ? "renames, comments, f64-vec, quote-safety, shadowing, shrink, and parse-lisp ok"
          : ("renames=" + xarStMTf(hasRenames) + xarStMFlags("comment"(hasComment), "quote"(hasQuote), "f64vec"(hasF64vec), "shadow"(hasShadow), "types"(hasTypes), "shrink"(shrankOk), "parse"(parseOk)))
      ));
    })()
  );
}

/**
 * Self-test checking `(requires ...)` / `(ensures ...)` contract emission plus `i64-vec`, `f64-vec`,
 * and `xa-jit-sandbox` rendering across all 5 targets.
 */
/** @caps (!io !fs !exec) */
export function xarStContracts(td: unknown): unknown {
  const src = ("(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n" + "  (requires (<= lo hi))\n" + "  (ensures (and (>= result lo) (<= result hi)))\n" + "  (if (< x lo) lo (if (> x hi) hi x)))\n" + "(def vec-op-demo ((xs i64-vec) (fv f64-vec) (g f64-vec)) -> i64\n" + "  (requires (> (vec-len xs) 0))\n" + "  (ensures (>= result 0))\n" + "  (let* ((v1 (i64-vec-make 3 1))\n" + "         (v2 (i64-vec-from-list '(1 2 3)))\n" + "         (v3 (i64-vec-set v1 0 9))\n" + "         (s1 (i64-vec-sum v3))\n" + "         (fv2 (f64-vec-set fv 0 (f64 1)))\n" + "         (fsum (f64-vec-sum (f64-vec-scale (f64-vec-mul (f64-vec-add fv2 g) fv) (f64 2))))\n" + "         (jb (xa-jit-sandbox '((def id (z) z)) \"id\" '(1))))\n" + "    (if (and (i64-vecp v2) (f64-vecp fv)) (+ (i64-vec-len xs) (+ (i64-vec-ref v2 0) (+ s1 (int fsum)))) jb)))\n");
  return xarWithParsed(
    "contracts-and-wave1",
    forms,
    src,
    xarStMRender(forms, pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")), (() => {
      const cmpOut = xarStMRcmpSrc(src, forms, new Map());
      return xarWithPyJsCheck(
        td,
        "ctr",
        pyOut,
        jsOut,
        pyOk,
        pyErr,
        jsOk,
        jsErr,
        (() => {
          const pyChk = xarHasAll(
            pyOut,
            "assert (lo <= hi), \"requires\"",
            "assert ((result >= lo) and (result <= hi)), \"ensures\"",
            "return result",
            "xs: list[int]",
            "f64_vec_set(",
            "isinstance(fv, list)",
            "sum("
          );
          const jsChk = xarHasAll(
            jsOut,
            "@requires (lo <= hi)",
            "@ensures ((result >= lo) && (result <= hi))",
            "f64VecSet(",
            "(fv instanceof Float64Array)",
            "@param {bigint[]} xs"
          );
          const tsChk = xarHasAll(
            tsOut,
            "@requires (lo <= hi)",
            "@ensures ((result >= lo) && (result <= hi))",
            "f64VecSet(",
            "xs: bigint[]"
          );
          const rsChk = xarHasAll(
            rsOut,
            "debug_assert!((lo <= hi));",
            "debug_assert!(((result >= lo) && (result <= hi)));",
            "xs: Vec<i64>",
            "f64_vec_set(",
            "let result ="
          );
          const cmpChk = xarHasAll(
            cmpOut,
            "(requires (<= lo hi))",
            "(requires (> (vec-len xs) 0))",
            "(f64-vec-set ",
            "(f64-vecp fv)",
            "(ensures (>= result 0))"
          );
          const ok = (
            al_truthy(pyOk)
              ? (
                al_truthy(jsOk)
                  ? (
                    al_truthy(pyChk)
                      ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? cmpChk : null) : null) : null)
                      : null
                  )
                  : null
              )
              : null
          );
          return xarStReport("contracts-and-wave1", ok, (
            al_truthy(ok)
              ? "py/js/ts/rust/compact contracts + i64-vec/f64-vec/sandbox ok"
              : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk), "cmp_chk"(cmpChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
          ));
        })()
      );
    })())
  );
}

/**
 * Self-test checking `(data ...)` ADTs, recursive Rust `Box<T>`, `t`/`else` match defaults,
 * `(decreases ...)` comments, and mmap/Unix-socket I/O accounting.
 */
/** @caps (!io !fs !exec) */
export function xarStAdtAndDecreases(td: unknown): unknown {
  const src = ("(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit n) n)\n" + "    ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n" + "(def sample-expr () -> Expr\n" + "  (Add (Lit 2) (Lit 3)))\n" + "(def is-lit ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Lit _) 1)\n" + "    (t 0)))\n" + "(def is-lit-expr ((e Expr)) -> i64\n" + "  (+ 0 (match e\n" + "         ((Lit _) 1)\n" + "         (t 0))))\n" + "(def is-add ((e Expr)) -> i64\n" + "  (match e\n" + "    ((Add _ _) 1)\n" + "    (else 0)))\n" + "(def bool-t ((b bool)) -> i64\n" + "  (match b\n" + "    (t 1)\n" + "    (else 0)))\n" + "(def sum-to ((n i64)) -> i64\n" + "  (requires (>= n 0))\n" + "  (decreases n)\n" + "  (ensures (>= result 0))\n" + "  (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n" + "(def wave1-demo ((p str) (a f64) (x f64-vec) (y f64-vec)) -> i64\n" + "  (let* ((raw (mmap-file p))\n" + "         (ax (f64-vec-axpy a x y))\n" + "         (st (xa-jit-sandbox-stats))\n" + "         (srv (unix-listen \"/tmp/s\"))\n" + "         (cli (unix-connect \"/tmp/s\"))\n" + "         (acc (unix-accept srv))\n" + "         (ln (unix-read-line acc))\n" + "         (wr (unix-write cli \"ok\")))\n" + "    (unix-close acc)\n" + "    (unix-close cli)\n" + "    (unix-close srv)\n" + "    (+ (len raw) (+ (f64-vec-len ax) (+ (len st) (+ (len ln) wr))))))\n");
  return xarWithParsed(
    "adt-and-decreases",
    forms,
    src,
    xarStMRender(forms, pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")), (() => {
      const cmpOut = xarStMRcmpSrc(src, forms, new Map());
      return xarWithPyJsCheck(
        td,
        "adt",
        pyOut,
        jsOut,
        pyOk,
        pyErr,
        jsOk,
        jsErr,
        (() => {
          const pyChk = xarHasAll(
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
            "effects: xa-jit-call=1, io=9"
          );
          const jsChk = xarHasAll(
            jsOut,
            "@typedef",
            "function Lit(n)",
            "function Add(a, b)",
            "} else {",
            "(__xar_m === true)",
            "// decreases: n",
            "mmapFile(",
            "f64VecAxpy("
          );
          const tsChk = xarHasAll(
            tsOut,
            "export type Expr = ",
            "export function Lit(",
            "export function Add(",
            "} else {",
            "(__xar_m === true)",
            "// decreases: n"
          );
          const rsChk = xarHasAll(
            rsOut,
            "#[derive(Debug, Clone, PartialEq)]",
            "pub enum Expr",
            "Lit(i64),",
            "Add(Box<Expr>, Box<Expr>),",
            "Expr::Add(Box::new(Expr::Lit(2)), Box::new(Expr::Lit(3)))",
            "_ => {",
            "true => {",
            "// decreases: n"
          );
          const cmpFast = xarParseLisp(cmpOut);
          const cmpChk = (
            (!(head(cmpFast) === null))
              ? xarHasAll(cmpOut, "(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))", "(decreases n)")
              : null
          );
          const ok = (
            al_truthy(pyOk)
              ? (
                al_truthy(jsOk)
                  ? (
                    al_truthy(pyChk)
                      ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? cmpChk : null) : null) : null)
                      : null
                  )
                  : null
              )
              : null
          );
          return xarStReport("adt-and-decreases", ok, (
            al_truthy(ok)
              ? "py ast.parse=0, js node--check=0, ts/rust/compact data + decreases + wave1 ok"
              : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk), "cmp_chk"(cmpChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
          ));
        })()
      );
    })())
  );
}

/**
 * Self-test checking 0-field ADT constructors, original-case PascalCase preservation, collision-free
 * JS/TS `_tag`, comment `* /`/newline sanitization, and `_xa_m0` hygiene.
 */
/** @caps (!io !fs !exec) */
export function xarStSecurityFixes(td: unknown): unknown {
  const src = ("(data Opt (None) (Some (val i64)))\n" + "(data TagNode (Leaf (tag sym)) (EmptyVal))\n" + "(def opt-or ((o Opt) (d i64)) -> i64\n" + "  (match o (None d) ((Some v) v)))\n" + "(def mk-none () -> Opt None)\n" + "(def mk-empty-tag () -> TagNode EmptyVal)\n" + "(def match-tag ((n TagNode)) -> sym\n" + "  (match n (EmptyVal 'empty) ((Leaf v) v)))\n" + "(def cmt-safe ((s str) (n i64)) -> i64\n" + "  (requires (equal s \"*/ alert(1) /*\"))\n" + "  (decreases \"a\\nb\")\n" + "  n)\n" + "(def py-sym-match ((_g0 i64) (x any)) -> i64\n" + "  (match x ('ok _g0) (_ 0)))\n");
  return xarWithParsed(
    "security-fixes",
    forms,
    src,
    xarStMRenderSrc(src, forms, pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")), xarWithPyJsCheck(
      td,
      "sec",
      pyOut,
      jsOut,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const sanNl = al_equal(xarSanitizeComment("a\nb*/c", true), "a b* /c");
        const pyChk = (
          al_truthy(sanNl)
            ? xarHasAll(
              pyOut,
              "return None_()",
              "case None_():",
              "class EmptyVal:",
              "TagNode = Leaf | EmptyVal",
              "return EmptyVal()",
              "case EmptyVal():",
              "_xa_m0",
              "# decreases: \"a\\nb\""
            )
            : null
        );
        const jsChk = xarStMChk(jsOut, _has(
          "return None();",
          "=== \"None\"",
          "_tag: \"Leaf\", tag",
          "return EmptyVal();",
          "_tag === \"EmptyVal\"",
          "// decreases: \"a\\nb\"",
          "* / alert(1)"
        ), _no("*/ alert(1)"));
        const tsChk = xarStMChk(tsOut, _has(
          "return None();",
          "export type TagNode =",
          "return EmptyVal();",
          "{ _tag: \"Leaf\"; tag:",
          "_tag === \"EmptyVal\"",
          "// decreases: \"a\\nb\"",
          "* / alert(1)"
        ), _no("*/ alert(1)"));
        const rsChk = xarHasAll(rsOut, "Opt::None", "pub enum TagNode", "TagNode::EmptyVal =>", "// decreases: \"a\\nb\"");
        const ok = (
          al_truthy(pyOk)
            ? (
              al_truthy(jsOk)
                ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? rsChk : null) : null) : null)
                : null
            )
            : null
        );
        return xarStReport("security-fixes", ok, (
          al_truthy(ok)
            ? "0-field ADT, CamelCase TagNode/EmptyVal, JS/TS _tag, comment sanitize, py _xa_m0 ok"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
        ));
      })()
    ))
  );
}

/**
 * Self-test covering generic ADTs/structs, parameter/return refinements, `:when` guards,
 * `with-arena`, `par-let`, `recv-match`, typed arrays, and `(module ...)`.
 */
/** @caps (!io !fs !exec) */
export function xarStSprint234(td: unknown): unknown {
  const src = ("(data (Option a) (None) (Some (val a)))\n" + "(data (Result a e) (Ok (val a)) (Err (err e)))\n" + "(struct (Box a) (val a))\n" + "(data Msg (Ping (n i64)))\n" + "(def mk-opt ((x i64 (> x 0))) -> (Option i64)\n" + "  (Some x))\n" + "(def unwrap-pos ((o (Option i64))) -> (i64 (>= result 0)) (!io !fs-ro)\n" + "  (match o\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some v) 0)\n" + "    (None 0)))\n" + "(def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n" + "  (funcall f x))\n" + "(def vec-work ((a !f32-vec) (b i32-vec) (c u8-vec)) -> f64\n" + "  (with-arena\n" + "    (let (((tmp !f32-vec) (f32-vec-make 4 (f64 \"1.0\"))))\n" + "      (let ((d (f32-vec-dot a tmp))\n" + "            (s1 (i32-vec-sum b))\n" + "            (idx (u8-vec-find c 65 0)))\n" + "        (if (>= idx 0) (+ d (f64 s1)) d)))))\n" + "(def check-res ((r (Result i64 str))) -> i64\n" + "  (match r\n" + "    ((Ok v) :when (> v 10) v)\n" + "    ((Ok v) (unwrap-pos (Some v)))\n" + "    ((Err _) -1)))\n" + "(def guard-fall ((x i64)) -> i64\n" + "  (match x\n" + "    (n :when (> n 5) n)\n" + "    (_ 0)))\n" + "(def wait-msg () -> i64\n" + "  (recv-match\n" + "    ((Ping v) :when (> v 0) v)\n" + "    ((:after 50) 0)))\n" + "(def par-demo ((xs (list i64)) (f (fn (i64) i64))) -> i64\n" + "  (par-let (((a i64) (force (future 10)))\n" + "            (b (if (futurep (future 1)) 1 0)))\n" + "    (let ((ys (pmap-vec f xs)))\n" + "      (+ (+ a b) (pfold (lambda (x) x) (lambda (acc v) (+ acc v)) 0 ys)))))\n" + "(module Geo\n" + "  (export norm2)\n" + "  (import Extra :only (helper) :as ex)\n" + "  (def norm2 ((x i64)) -> i64\n" + "    (+ (ex/helper x) 1)))\n");
  return xarWithParsed(
    "sprint234",
    forms,
    src,
    xarStMRenderSrc(src, forms, pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust"), cmpSrc(_cmpSrc, null)), (() => {
      const cmpAst = xarStMR(forms, "compact", null);
      return xarWithPyJsCheck(
        td,
        "sp234",
        pyOut,
        jsOut,
        pyOk,
        pyErr,
        jsOk,
        jsErr,
        (() => {
          const reSrc = xarParseLisp(cmpSrc);
          const reAst = xarParseLisp(cmpAst);
          const pyChk = xarStMChk(pyOut, _has(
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
            "!unique"
          ), _no("!pure"));
          const jsChk = xarStMChk(jsOut, _has(
            "f32VecDot",
            "@caps (!io !fs-ro)",
            "@caps !dyn",
            "with-arena",
            "// par-let",
            "pmapVec",
            "pfold",
            "recv-match",
            "ex.helper",
            "&&"
          ), _no("@pure"));
          const tsChk = xarHasAll(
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
            "Float32Array"
          );
          const rsChk = xarHasAll(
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
            "Vec<f32>"
          );
          const cmpChk = (
            (!(head(reSrc) === null))
              ? (
                (!(head(reAst) === null))
                  ? (
                    al_truthy(xarHasAll(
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
                      "(module Geo"
                    ))
                      ? xarHasAll(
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
                        "(module geo"
                      )
                      : null
                  )
                  : null
              )
              : null
          );
          const ok = (
            al_truthy(pyOk)
              ? (
                al_truthy(jsOk)
                  ? (
                    al_truthy(pyChk)
                      ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? cmpChk : null) : null) : null)
                      : null
                  )
                  : null
              )
              : null
          );
          return xarStReport("sprint234", ok, (
            al_truthy(ok)
              ? "py ast.parse=0, js node--check=0, generics/caps/refinements/vecs/when/arena/recv/module ok"
              : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk), "cmp_chk"(cmpChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
          ));
        })()
      );
    })())
  );
}

/**
 * Alien fixture program exercising injective mangling, floored `/`/`mod`, parallel `let`, Alien
 * truthiness, `eq`/`equal`, negative `at`, `fx` wrap, and BigInt literals.
 */
export function xarStFidSrc(): unknown {
  return ("(def foo-bar (x) (+ x 1))\n" + "(def foo_bar (x) (+ x 1000))\n" + "(def a? (x) x)\n" + "(def a-p (x) x)\n" + "(def class (x) x)\n" + "(def class_ (x) x)\n" + "(def calls () (list (foo-bar 1) (foo_bar 1) (a? 1) (a-p 1) (class 1) (class_ 1)))\n" + "(def divs (a b) (list (/ a b) (mod a b) (fx/ a b) (fxmod a b)))\n" + "(def lets () (let ((x 1) (y 2)) (let ((x y) (y x)) (list x y))))\n" + "(def lets2 () (let ((x 1)) (let* ((f (lambda () x)) (x 2)) (list (f) x))))\n" + "(def truthy (x) (if x 'yes 'no))\n" + "(def andor (a b) (list (and a b) (or a b) (not a) (or (f a) 0) (and (= a 1) 42) (if (and (< a 1) (g b)) 1 2)))\n" + "(def idx (v) (list (at v -1) (at v 0) (vec-ref v -2) (vec-ref v 1)))\n" + "(def fxs (a) (list (fx+ a 1) (fx* a a) (fxshl a 3) (fx- a)))\n" + "(def eqs (a b) (list (equal a b) (eq a b) (= a b)))\n" + "(def big () 100000000000000000000)\n");
}

/**
 * Self-test verifying semantics-preserving rendering of injective mangling, floored division/modulo,
 * parallel `let`, truthiness, equality, indexing, 61-bit wrap, and BigInts.
 */
/** @caps (!io !fs !exec) */
export function xarStFidelity(td: unknown): unknown {
  return xarWithParsed(
    "render-fidelity",
    forms,
    xarStFidSrc(),
    xarStMRender(forms, py("py")(js("js"), ts("ts"), rs("rust")), xarWithPyJsCheck(
      td,
      "fid",
      py,
      js,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const mPy = xarHasAll(
          py,
          "def foo_bar(x)",
          "def foo_bar_2(x)",
          "foo_bar_2(1)",
          "def a_p_2(x)",
          "def class__2(x)"
        );
        const mJs = xarHasAll(js, "function fooBar(x)", "function foo_bar(x)", "function aP(x)", "function aP_2(x)");
        const mRs = xarHasAll(rs, "fn foo_bar(x", "fn foo_bar_2(x", "fn a_p_2(x");
        const dPy = xarHasAll(py, "al_div(a, b)", "def al_div(a, b):", "(a % b)", "al_wrap((a // b))");
        const dJs = xarStMChk(js, _has("al_div(a, b)", "al_mod(a, b)", "function al_div(a, b)", "function al_mod(a, b)"), _no("(a / b)", "(a % b)"));
        const dTs = xarHasAll(ts, "al_div(a, b)", "function al_mod(a: any, b: any)");
        const dRs = xarStMChk(rs, _has(
          "al_div(a, b)",
          "al_mod(a, b)",
          "fn al_div(a: i64, b: i64)",
          "(if (a == 1) { 42 } else { None })"
        ), _no("(a / b)"));
        const lRs = xarHasAll(rs, "let x_2 = y;", "let y_2 = x;");
        const lPy = xarHasAll(py, "x_2 = y", "y_2 = x", "x_2 = 2");
        const tPy = xarStMChk(py, _has(
          "if al_truthy(x):",
          "def al_truthy(x)",
          "al_truthy(a)",
          "al_or(",
          "((a < 1) and al_truthy(g(b)))"
        ), _no("if x:"));
        const tJs = xarStMChk(js, _has("if (al_truthy(x))", "const al_truthy ="), _no("if (x)"));
        const tTs = xarStrContainsP(ts, "al_truthy(x)");
        const eJs = xarHasAll(js, "al_equal(a, b)", "al_eq(a, b)", "function al_equal(a, b)");
        const ePy = xarHasAll(py, "al_eq(a, b)", "def al_eq(a, b)");
        const iAll = (
          al_truthy(xarStrContainsP(py, "al_at(v, -1)"))
            ? (
              al_truthy(xarStrContainsP(js, "al_at(v, -1n)"))
                ? (
                  al_truthy(xarStrContainsP(rs, "al_vec_ref(v, -2)"))
                    ? (al_truthy(xarStrContainsP(js, "al_vec_ref(v, 1n)")) ? xarStrContainsP(py, "v[1]") : null)
                    : null
                )
                : null
            )
            : null
        );
        const wAll = (
          al_truthy(xarHasAll(py, "al_wrap((a + 1))", "def al_wrap(x)"))
            ? (
              al_truthy(xarStrContainsP(js, "al_wrap((a * a))"))
                ? (
                  al_truthy(xarStrContainsP(rs, "al_wrap((a << 3))"))
                    ? xarStrContainsP(ts, "al_wrap((-a))")
                    : null
                )
                : null
            )
            : null
        );
        const bAll = (
          al_truthy(xarStrContainsP(js, "100000000000000000000n"))
            ? (
              al_truthy(xarStrContainsP(py, "return 100000000000000000000"))
                ? xarStrContainsP(rs, "100000000000000000000i128")
                : null
            )
            : null
        );
        const ok = (
          al_truthy(pyOk)
            ? (
              al_truthy(jsOk)
                ? (
                  al_truthy(mPy)
                    ? (
                      al_truthy(mJs)
                        ? (
                          al_truthy(mRs)
                            ? (
                              al_truthy(dPy)
                                ? (
                                  al_truthy(dJs)
                                    ? (
                                      al_truthy(dTs)
                                        ? (
                                          al_truthy(dRs)
                                            ? (
                                              al_truthy(lRs)
                                                ? (
                                                  al_truthy(lPy)
                                                    ? (
                                                      al_truthy(tPy)
                                                        ? (
                                                          al_truthy(tJs)
                                                            ? (
                                                              al_truthy(tTs)
                                                                ? (
                                                                  al_truthy(eJs)
                                                                    ? (al_truthy(ePy) ? (al_truthy(iAll) ? (al_truthy(wAll) ? bAll : null) : null) : null)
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
        return xarStReport("render-fidelity", ok, (
          al_truthy(ok)
            ? "injective names, floored div/mod, parallel let, truthiness, equality, negative at, fx wrap, bigint ok"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + " mangle=" + xarStMTf(mPy) + xarStMTf(mJs) + xarStMTf(mRs) + " div=" + xarStMTf(dPy) + xarStMTf(dJs) + xarStMTf(dTs) + xarStMTf(dRs) + " let=" + xarStMTf(lRs) + xarStMTf(lPy) + " truthy=" + xarStMTf(tPy) + xarStMTf(tJs) + xarStMTf(tTs) + " eq=" + xarStMTf(eJs) + xarStMTf(ePy) + xarStMFlags("at"(iAll), "wrap"(wAll), "big"(bAll)) + " py_err=" + pyErr + " js_err=" + jsErr)
        ));
      })()
    ))
  );
}

/**
 * Assert that typed builtins (`string-length`, `vec-ref`, `number-to-string`, etc.) are never
 * rewritten to non-equivalent polymorphic aliases.
 */
export function xarStCfKept(o: unknown): unknown {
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
    "(vec-len a)"
  );
}

/**
 * Assert that provably identical aliases (`string-append`->`cat`, `substring`->`sub`,
 * `map-get`/`has`/`del`) still canonicalize.
 */
export function xarStCfSafe(o: unknown): unknown {
  return xarHasAll(o, "(cat s s)", "(sub s 0 1)", "(get a b)", "(has a b)", "(del a b)");
}

/**
 * Self-test confirming both source and AST compact rewriters preserve typed builtins, canonicalize
 * exact aliases, and respect pattern-bound shadowing.
 */
/** @caps !io */
export function xarStCompactFidelity(): unknown {
  const src = ("(def f (a b s)\n" + "  (list (number-to-string a) (symbol-to-string a) (string-length s) (vec-ref a 0)\n" + "        (char-code-at s 0) (map-put a b 1) (vec-set a 0 1) (string-to-number s)\n" + "        (f64->str a) (f64->int a) (string-to-symbol s) (map-len a) (vec-len a)\n" + "        (string-append s s) (substring s 0 1) (map-get a b) (map-has a b) (map-del a b)))\n" + "(def g (e) (match e ((or (Some sub) (Other sub)) (substring \"ab\" 0 1))))\n");
  return xarWithParsed(
    "compact-fidelity",
    forms,
    src,
    xarStMRenderSrc(src, forms, out(_cmpSrc)(out2(_cmp)), (() => {
      const ok = (
        al_truthy(xarStCfKept(out))
          ? (
            al_truthy(xarStCfKept(out2))
              ? (
                al_truthy(xarStCfSafe(out))
                  ? (
                    al_truthy(xarStCfSafe(out2))
                      ? (
                        al_truthy(xarStrContainsP(out, "(substring \"ab\" 0 1)"))
                          ? xarStrContainsP(out2, "(substring \"ab\" 0 1)")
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
      return xarStReport("compact-fidelity", ok, (
        al_truthy(ok)
          ? "typed builtins are never rewritten to polymorphic ops; provably identical aliases still canonicalize"
          : ("src-rewriter=" + out + " ast-rewriter=" + out2)
      ));
    })())
  );
}

/**
 * Self-test verifying inline module flattening/scoping in Py/JS, TS namespaces, Rust `pub mod`, and
 * generic-arity vs refinement return-type disambiguation.
 */
/** @caps (!io !fs !exec) */
export function xarStModScopeAndRefinements(td: unknown): unknown {
  const src = ("(struct Point (x i64) (y i64))\n" + "(struct (Box a) (val a))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(def use-list-ref ((xs (list i64))) -> (list (not (null result))) xs)\n" + "(def use-point-ref ((x i64)) -> (Point (> (point-x result) 0)) (make-point x 1))\n" + "(def use-box-opt ((x i64)) -> (Box (Option i64)) (make-box (Some x)))\n" + "(def use-box-ref ((x i64)) -> ((Box i64) (> (box-val result) 0)) (make-box x))\n" + "(module Alpha\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 1))\n" + "  (def use-tag ((tv TagAdt)) -> (Tag (> (tag-v result) 0))\n" + "    (match tv ((MakeTag n) (make-tag n)) (EmptyTag (make-tag 1)))))\n" + "(module Beta\n" + "  (export helper Tag MakeTag EmptyTag)\n" + "  (struct Tag (v i64))\n" + "  (data TagAdt (MakeTag (n i64)) (EmptyTag))\n" + "  (def helper ((x i64)) -> i64 (+ x 10))\n" + "  (def use-beta ((x i64)) -> i64 (helper x)))\n" + "(module foo-bar (export k) (def k () -> i64 1))\n" + "(module foo_bar (export k) (def k () -> i64 2))\n" + "(import Alpha :as al)\n" + "(import Beta :only (helper))\n" + "(import ExtMod :only (extfn))\n" + "(def test-mods () -> i64 (+ (+ (al/helper 5) (helper 5)) (extfn 1)))\n");
  return xarWithParsed(
    "mod-scope-and-refinements",
    forms,
    src,
    xarStMRenderSrc(src, forms, pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")), (() => {
      const cmpAst = xarStMR(forms, "compact", null);
      return xarWithPyJsCheck(
        td,
        "r3m2h1",
        pyOut,
        jsOut,
        pyOk,
        pyErr,
        jsOk,
        jsErr,
        (() => {
          const pyChk = xarStMChk(pyOut, _has(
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
            "from extmod import extfn"
          ), _no("import alpha", "from beta import"));
          const jsChk = xarStMChk(jsOut, _has(
            "@returns {Box<Option<bigint>>}",
            "@ensures (pointX(result) > 0n)",
            "@ensures (!(result === null))",
            "function alpha__helper(",
            "function beta__helper(",
            "class Alpha__Tag",
            "class Beta__Tag",
            "alpha__helper(5n)",
            "beta__helper(5n)",
            "// import extmod (extfn)"
          ), _no("// import alpha", "// import beta"));
          const tsRsCmpChk = (
            al_truthy(xarHasAll(tsOut, "Box<Option<bigint>>", "@ensures (pointX(result) > 0n)", "import al = alpha;"))
              ? (
                al_truthy(xarHasAll(
                  rsOut,
                  "Box<Option<i64>>",
                  "pub mod foo_bar",
                  "pub mod foo_bar_2",
                  "use crate::alpha as al;",
                  "debug_assert!((point_x(result) > 0));"
                ))
                  ? xarHasAll(
                    cmpAst,
                    "-> (box (option i64))",
                    "-> (point (> (point-x result) 0))",
                    "-> (list (not (null result)))"
                  )
                  : null
              )
              : null
          );
          const ok = (
            al_truthy(pyOk)
              ? (al_truthy(jsOk) ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? tsRsCmpChk : null) : null) : null)
              : null
          );
          return xarStReport("mod-scope-and-refinements", ok, (
            al_truthy(ok)
              ? "inline module scoping (py/js) & generic-arity refinements ok"
              : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "trc"(tsRsCmpChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
          ));
        })()
      );
    })())
  );
}

/**
 * Review fix: byte-string semantics for len/at/byte/sub and `case` with a nil key.
 * Alien fixture program exercising finite/subnormal/signed-zero f64 literals, quoted floats, float
 * match patterns, and non-literal symbol tokens.
 */
export function xarStFloatSrc(): unknown {
  return ("(def area ((r f64)) -> f64 (f64* 3.14159 (f64* r r)))\n" + "(def lits () (list 1.5 -0.0 1e22 5e-324 0.1 100000.0 '(2.5 a) #(1.5 2)))\n" + "(def odd () (list 'a.b '1e 'e5 '1. '.5 '1.2.3 '1/2 '0x1f))\n" + "(def pick ((x f64)) (match x (1.5 'half) (_ 'other)))\n" + "(def plain () (list 1.5 1e22 5e-324 0.1 100000.0 0.25))\n");
}

/**
 * f64 literals render as host float literals in every language, quoted floats stay floats, tokens that are not
 * literals (a.b 1e e5 1. .5 1.2.3 1/2 0x1f) stay symbols; python3 / node execution checks SKIP when the tool is missing.
 */
/** @caps (!io !fs !exec) */
export function xarStFloatLiterals(td: unknown): unknown {
  return xarWithParsed(
    "float-literals",
    forms,
    xarStFloatSrc(),
    xarStMRender(forms, py("py")(js("js"), ts("ts"), rs("rust")), xarStFloatCheck(td, py, js, ts, rs))
  );
}

/**
 * Syntax-check and optionally execute rendered Python and JS float-literal output, asserting exact
 * literal rendering and non-literal symbol preservation.
 */
/** @caps (!io !fs !exec) */
export function xarStFloatCheck(td: unknown, py: unknown, js: unknown, ts: unknown, rs: unknown): unknown {
  const pyp = xarPathJoin(td, "fl.py");
  const jsp = xarPathJoin(td, "fl.js");
  writeFile(pyp, py);
  writeFile(jsp, js);
  const [pyOk, pyErr] = xarValidatePy(pyp);
  const [jsOk, jsErr] = xarValidateJs(jsp);
  const pyb = xarWhichCached("python3", td);
  const nodeb = xarWhichCached("node", td);
  const pr = (
    al_equal(pyb, "")
      ? (() => {
        xarSkip("python3", "float-literals python execution", pyp);
        return [0n, "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]", ""];
      })()
      : sysExec([pyb, "-"], (py + "\nprint(plain())\n"))
  );
  const jr = (
    al_equal(nodeb, "")
      ? (() => {
        xarSkip("node", "float-literals node execution", jsp);
        return [0n, "1.5,1e+22,5e-324,0.1,100000,0.25", ""];
      })()
      : sysExec([nodeb, "-"], (js + "\nconsole.log(plain().join(\",\"));\n"))
  );
  const txtOk = (
    al_truthy(xarHasAll(
      py,
      "(3.14159 * (r * r))",
      "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0, [2.5, sym(\"a\")], [1.5, 2]]",
      "al_equal(__xar_m, 1.5)",
      "sym(\"a.b\"), sym(\"1e\"), sym(\"e5\"), sym(\"1.\"), sym(\".5\"), sym(\"1.2.3\"), sym(\"1/2\"), sym(\"0x1f\")"
    ))
      ? (
        al_truthy(xarHasAll(
          js,
          "(3.14159 * (r * r))",
          "[1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,",
          "(__xar_m === 1.5)"
        ))
          ? (
            al_truthy(xarHasAll(ts, "(3.14159 * (r * r))", "-0.0"))
              ? xarHasAll(rs, "(3.14159 * (r * r))", "vec![1.5, -0.0, 1.0e+22, 5.0e-324, 0.1, 100000.0,", "1.5 =>")
              : null
          )
          : null
      )
      : null
  );
  const runOk = (
    al_bool((head(pr) === 0n)) &&
    (
      al_equal(xarTrim(head(tail(pr))), "[1.5, 1e+22, 5e-324, 0.1, 100000.0, 0.25]") &&
      (
        al_bool((head(jr) === 0n)) &&
        al_equal(xarTrim(head(tail(jr))), "1.5,1e+22,5e-324,0.1,100000,0.25")
      )
    )
  );
  const ok = (al_truthy(pyOk) ? (al_truthy(jsOk) ? (al_truthy(txtOk) ? runOk : null) : null) : null);
  xarSafeUnlink(pyp);
  xarSafeUnlink(jsp);
  return xarStReport("float-literals", ok, (
    al_truthy(ok)
      ? "f64 literals render as py/js/ts/rust float literals (quoted + match patterns too); non-literal tokens stay symbols"
      : ("txt=" + xarStMTf(txtOk) + " run=" + xarStMTf(runOk) + " py_err=" + pyErr + " js_err=" + jsErr + " py=" + xarTrim(head(tail(pr))) + " js=" + xarTrim(head(tail(jr))) + "\n" + py)
  ));
}

/**
 * JS/TS integers are BigInt: exact beyond 2^53, floored `/` and `mod` on negatives, integer index use, 61-bit fx wrap,
 * and mixing an integer with an f64 is an error as in Alien.  Executes the rendered JS with node (SKIP when absent).
 */
/** @caps (!io !fs !exec) */
export function xarStJsInts(td: unknown): unknown {
  const src = ("(def fact (n) (if (<= n 1) 1 (* n (fact (- n 1)))))\n" + "(def main () (list (fact 25) (+ 9007199254740993 1) (/ -7 2) (mod -7 2) (/ 7 -2) (mod 7 -2)" + " (vec-ref #(10 20 30) (- 3 2)) (at \"abc\" (+ 1 0)) (len \"héllo\") (+ 9007199254740993 1 -5)" + " (int \"12abc\") (int 3.7) (fx+ 1152921504606846975 1) (fxshl 1 62)" + " (if (= 9007199254740993 (+ 9007199254740992 1)) 1 0) (str (* 99999999999 99999999999))" + " (int \" 5\") (int \"\\t5\") (int \"\\n5\") (int \" +5x\") (int \"- 5\") (int \"1e3\")" + " (case 7 (1 \"one\") (2 \"two\") (t \"other\")) (case 2 (1 \"one\") (2 \"two\") (t \"other\"))))\n" + "(def bad () (+ 1 1.5))\n" + "(def idx ((i i64)) (vec-ref #(10 20 30) i))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("js-integers", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRender(forms, js("js")(ts("ts")), (() => {
      const nodeb = xarWhichCached("node", td);
      const want = "15511210043330985984000000,9007199254740994,-4,1,-4,-1,20,98,6,9007199254740989,12,3,-1152921504606846976,0,1,9999999999800000000001,5,5,5,5,0,1,other,two TypeError 30";
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "js-integers execution", (td + "/x"));
            return [0n, want, ""];
          })()
          : sysExec(
            [nodeb, "-"],
            (js + "\nlet e = \"none\"; try { bad(); } catch (x) { e = x.constructor.name; }\n" + "console.log(main().map(String).join(\",\"), e, String(idx(2n)));\n")
          )
      );
      const ok = (
        (head(jr) === 0n)
          ? (
            al_equal(xarTrim(head(tail(jr))), want)
              ? (
                al_truthy(xarHasAll(js, "9007199254740993n", "integer model: every Alien integer is a BigInt"))
                  ? xarStrContainsP(ts, "bigint")
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("js-integers", ok, (
        al_truthy(ok)
          ? "js/ts integers are exact BigInt (fact 25, 2^53+1, floored negative div/mod, index use, fx wrap); int+f64 throws"
          : ("js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)))
      ));
    })());
  }
}

/**
 * Self-test verifying UTF-8 byte-string semantics for `len`/`at`/`byte`/`sub` under Python/Node and
 * confirming a `nil` `case` key never matches.
 */
/** @caps (!io !fs !exec) */
export function xarStBytesCase(td: unknown): unknown {
  const src = ("(def main () (let ((s \"héllo\")) (list (len s) (at s 1) (byte s 1) (len (sub s 0 3)))))\n" + "(def cs (x) (case x ((1 2) 1) (nil 0) (else 9)))\n" + "(def cm (x) (case x (nil 0) (else 3)))\n");
  return xarWithParsed(
    "bytes-and-nil-case",
    forms,
    src,
    xarStMRender(forms, py("py")(js("js"), rs("rust")), (() => {
      const pyb = xarWhichCached("python3", td);
      const nodeb = xarWhichCached("node", td);
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "bytes-and-nil-case python execution", (td + "/x"));
            return [0n, "[6, 195, 195, 3] 9 3 1 1 9", ""];
          })()
          : sysExec([pyb, "-"], (py + "\nprint(main(), cs(None), cm(None), cs(1), cs(2), cs(5))\n"))
      );
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "bytes-and-nil-case javascript execution", (td + "/x"));
            return [0n, "6,195,195,3 9 3 1 1 9", ""];
          })()
          : sysExec(
            [nodeb, "-"],
            (js + "\nconsole.log(main().join(\",\"), String(cs(null)), String(cm(null)), String(cs(1n)), String(cs(2n)), String(cs(5n)));\n")
          )
      );
      const ok = (
        (head(pr) === 0n)
          ? (
            al_equal(xarTrim(head(tail(pr))), "[6, 195, 195, 3] 9 3 1 1 9")
              ? (
                (head(jr) === 0n)
                  ? (
                    al_equal(xarTrim(head(tail(jr))), "6,195,195,3 9 3 1 1 9")
                      ? (
                        (!(al_truthy(xarStrContainsP(py, "case None"))))
                          ? (
                            (!(al_truthy(xarStrContainsP(js, "case null"))))
                              ? xarStMChk(rs, _has("approximate: byte-string sub"), _no("None =>"))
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
      return xarStReport("bytes-and-nil-case", ok, (
        al_truthy(ok)
          ? "py/js len/at/byte/sub use UTF-8 byte semantics; rust marks sub approximate; nil case key never matches"
          : ("py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)))
      ));
    })())
  );
}

/**
 * Self-test verifying that `let`/`par-let` bindings never capture outer top-level or imported module
 * defs and deduplicate across all 4 targets.
 */
/** @caps (!io !fs !exec) */
export function xarStShadowing(td: unknown): unknown {
  const src = ("(def g () 10)\n" + "(def- h () 5)\n" + "(def f () (par-let ((g 20) (y (+ (g) 1))) (+ g y)))\n" + "(def f1 () (let ((x (h))) (let ((h 20)) (+ x h))))\n" + "(def f2 (x) (let ((x 20) (y (+ x 1))) y))\n" + "(def f3 (g) (+ g 1))\n" + "(def f4 (par-let) (+ 1 (par-let ((x 2)) x)))\n" + "(module ShMod\n" + "  (export mg mf)\n" + "  (def mg () 10)\n" + "  (def mf () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y))))\n" + "(import ShMod)\n" + "(def mf-imp () (par-let ((mg 20) (y (+ (mg) 1))) (+ mg y)))\n");
  return xarWithParsed(
    "shadowing-dedup",
    forms,
    src,
    xarStMRenderSrc(src, forms, pyOut("py")(jsOut("js"), tsOut("ts"), rsOut("rust")), xarWithPyJsCheck(
      td,
      "shad",
      pyOut,
      jsOut,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const pyChk = xarStMChk(pyOut, _has(
          "g_2 = 20",
          "y = (g() + 1)",
          "return (g_2 + y)",
          "h_2 = 20",
          "x_2 = 20",
          "def f3(g):",
          "def mf_imp():",
          "mg_2 = 20"
        ), _no("par_let(x("));
        const jsChk = xarStMChk(jsOut, _has(
          "const g_2 = 20n;",
          "const y = (g() + 1n);",
          "return (g_2 + y);",
          "const h_2 = 20n;",
          "const x_2 = 20n;",
          "function f3(g)",
          "const mg_2 = 20n;"
        ), _no("parLet(x("));
        const tsChk = xarStMChk(tsOut, _has(
          "const g_2 = 20n;",
          "const y = (g() + 1n);",
          "const h_2 = 20n;",
          "const x_2 = 20n;",
          "function f3(g: unknown)",
          "const mg_2 = 20n;"
        ), _no("parLet(x(", "const mg = 20n;"));
        const rsChk = xarStMChk(rsOut, _has(
          "let g_2 = 20;",
          "let y = (g() + 1);",
          "(g_2 + y)",
          "let h_2 = 20;",
          "let x_2 = 20;",
          "let y = (x + 1);",
          "pub fn f3(g: Val)",
          "let mg_2 = 20;"
        ), _no("par_let(x(", "let mg = 20;"));
        const ok = (
          al_truthy(pyOk)
            ? (
              al_truthy(jsOk)
                ? (al_truthy(pyChk) ? (al_truthy(jsChk) ? (al_truthy(tsChk) ? rsChk : null) : null) : null)
                : null
            )
            : null
        );
        return xarStReport("shadowing-dedup", ok, (
          al_truthy(ok)
            ? "top-level/module def shadowing & Rust let dedup ok"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
        ));
      })()
    ))
  );
}

/**
 * Self-test checking `->>` thread-last desugaring order in Python execution, hygienic `__th_1` temps
 * in JS/Rust, compact preservation, and bad-step rejection.
 */
/** @caps (!io !fs !exec) */
export function xarStThreadLast(td: unknown): unknown {
  const src = ("(def inc (x) (+ x 1))\n" + "(def g (a b) (+ a b))\n" + "(def h (a b) (- a b))\n" + "(def demo () (->> 5 inc (- 20) inc))\n" + "(def ord () !io (->> (progn (print 1) 10) (g (progn (print 2) 5)) (h (progn (print 3) 100))))\n" + "(print (demo))\n" + "(print (ord))\n");
  return xarWithParsed(
    "thread-last-render",
    forms,
    src,
    xarStMRenderSrc(src, forms, pyOut("py")(jsOut("js"), rsOut("rust")), (() => {
      const cmpOut = xarCompactSrcRewrite(src, forms);
      const pyP = xarPathJoin(td, "th.py");
      const _w = writeFile(pyP, pyOut);
      const pyb = xarWhichCached("python3", td);
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "thread-last-render python execution", (td + "/x"));
            return [0n, "15\n1\n2\n3\n85", ""];
          })()
          : sysExec([pyb, pyP], "")
      );
      const _u = xarSafeUnlink(pyP);
      const pyOk = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(nth(1n, pr)), "15\n1\n2\n3\n85"));
      const jsChk = xarHasAll(jsOut, "__th_1", "inc(");
      const rsChk = xarHasAll(rsOut, "__th_1", "inc(");
      const cmpChk = xarStrContainsP(cmpOut, "(->> 5 inc (- 20) inc)");
      const badChk = (
        al_bool((!al_truthy(xarThreadStepOkP(42n)))) &&
        (
          al_bool((!al_truthy(xarThreadStepOkP(true)))) &&
          (
            al_bool((!(al_truthy(xarThreadStepOkP([true, 1n]))))) &&
            (
              al_bool((!(al_truthy(xarThreadStepOkP([null, 2n]))))) &&
              (
                al_bool((!(al_truthy(xarThreadStepOkP([42n, 2n]))))) &&
                al_bool((!(al_truthy(xarThreadStepOkP([sym("let"), [[sym("x"), 1n]], sym("x")])))))
              )
            )
          )
        )
      );
      const ok = (
        al_truthy(pyOk)
          ? (al_truthy(jsChk) ? (al_truthy(rsChk) ? (al_truthy(cmpChk) ? badChk : null) : null) : null)
          : null
      );
      return xarStReport("thread-last-render", ok, (
        al_truthy(ok)
          ? "py=15,1,2,3,85 js/rs/compact/bad-step ok"
          : ("py=" + xarTrim(nth(1n, pr)) + xarStMFlags("js"(jsChk), "rs"(rsChk), "cmp"(cmpChk), "bad"(badChk)))
      ));
    })())
  );
}

/**
 * ---- Reader parity: the renderer reads source with the compiler's own reader (vector literals only re-shaped to the
 * renderer's (__xa_vec_lit ...) convention) and keeps its raw-text scanners (decl-case scan, compact rewrite) in step
 * with |...| tokens. tests/reader_corpus.aln is rendered to every target and syntax-checked where python3/node exist.
 * Corpus of tricky reader edge cases (`|...|` escaped symbols, dotted pairs, floats, strings,
 * comments, and malformed inputs) for reader-parity testing.
 */
export function xarRcSnippets(): unknown {
  return [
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
    "|"
  ];
}

/** Check that two parsed ASTs are structurally equal and format identically via `format-program`. */
export function xarRcSame(a: unknown, b: unknown): unknown {
  return (al_equal(a, b) && al_equal(formatProgram(a), formatProgram(b)));
}

/**
 * Verify that `xar-parse-lisp` accepts/rejects an input identically to builtin `parse-lisp` and
 * yields the exact adapted AST.
 */
/** @caps !try */
export function xarRcCheck(txt: unknown): unknown {
  const b = xaTry(
    (() => {
      return parseLisp(txt);
    })
  );
  const m = xarParseLisp(txt);
  if (al_eq(al_at(b, 0n), sym("ok"))) {
    if ((head(m) === null)) {
      return "tool rejects input the compiler accepts";
    } else if (al_truthy(xarRcSame(xarVl(al_at(b, 1n)), tail(m)))) {
      return null;
    } else {
      return "AST differs from the compiler's reader";
    }
  } else if (al_truthy(head(m))) {
    return "tool accepts input the compiler rejects";
  } else {
    return null;
  }
}

/**
 * Run `xar-rc-check` across every snippet in the reader-parity test list, returning the first
 * mismatch or nil.
 */
/** @caps !try */
export function xarRcCheckAll(items: unknown, i: unknown): unknown {
  if ((items === null)) {
    return null;
  } else {
    const e = xarRcCheck(head(items));
    if ((e === null)) {
      return xarRcCheckAll(tail(items), al_wrap((i + 1n)));
    } else {
      return ("snippet " + al_str(i) + ": " + e);
    }
  }
}

/** Locate `tests/reader_corpus.aln` relative to either the repo root or a subdirectory. */
/** @caps !fs-ro */
export function xarRcCorpusPath(): unknown {
  if ((!(sysStat("tests/reader_corpus.aln") === null))) {
    return "tests/reader_corpus.aln";
  } else if ((!(sysStat("../tests/reader_corpus.aln") === null))) {
    return "../tests/reader_corpus.aln";
  } else {
    return null;
  }
}

/** names defined by "def NAME(" lines of a python rendering */
export function xarRcPyDefNames(py: string, i: bigint, n: bigint, acc: XarStrlist): XarStrlist {
  const p = stringFind(py, "\ndef ", i);
  if ((p < 0n)) {
    return reverse(acc);
  } else {
    const q = stringFind(py, "(", al_wrap((p + 5n)));
    if ((q < 0n)) {
      return reverse(acc);
    } else {
      return xarRcPyDefNames(py, q, n, cons(al_sub(py, al_wrap((p + 5n)), q), acc));
    }
  }
}

/** Return true when all rendered Python `def` names in a list are pairwise distinct. */
export function xarRcDistinctP(names: XarStrlist, seen: XarStrset): boolean {
  if ((names === null)) {
    return true;
  } else if (seen.has(head(names))) {
    return null;
  } else {
    return xarRcDistinctP(tail(names), mapPut(seen, head(names), true));
  }
}

/**
 * Self-test checking reader parity on snippets and `tests/reader_corpus.aln`, distinct mangling of
 * `|a b|`/`a_b`/`|a-b|`/`|a;b|`, and compact AST roundtrip.
 */
/** @caps (!io !fs !exec !try) */
export function xarStReaderParity(td: unknown): unknown {
  const e1 = xarRcCheckAll(xarRcSnippets(), 0n);
  const cp = xarRcCorpusPath();
  const src = ((cp === null) ? null : readFile(cp));
  const e2 = ((src === null) ? null : xarRcCheck(src));
  const pres = ((src === null) ? cons(true, null) : xarParseLisp(src));
  const forms = tail(pres);
  const clashSrc = "(def |a b| (x) x)\n(def a_b (x) (|a b| x))\n(def |a-b| (x) (a_b x))\n(def |a;b| (x) x)\n(def main () (list (|a b| 1) (a_b 2) (|a-b| 3) (|a;b| 4)))\n";
  const cres = xarParseLisp(clashSrc);
  if ((cp === null)) {
    print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
  } else {
    print((((e2 === null) ? "[PASS] " : "[FAIL] ") + "reader-corpus " + cp + ((e2 === null) ? "" : (": " + e2))));
  }
  const ok1 = al_bool((e1 === null));
  const ok2 = al_bool((e2 === null));
  print(((al_truthy(ok1) ? "[PASS] " : "[FAIL] ") + "reader-snippets" + (al_truthy(ok1) ? "" : (": " + e1))));
  const cpy = xarStMR(tail(cres), "py", null);
  const names = xarRcPyDefNames(("\n" + cpy), 0n, al_len(cpy), null);
  const ok3 = ((al_len(names) === 5n) ? xarRcDistinctP(names, new Map()) : null);
  print(((al_truthy(ok3) ? "[PASS] " : "[FAIL] ") + "mangled-names-distinct (|a b| a_b |a-b| |a;b|): " + formatSexp(names)));
  if ((src === null)) {
    return (al_truthy(ok1) ? ok3 : null);
  } else {
    return xarStMRender(forms, py("py")(js("js"), ts("ts"), rs("rust")), (() => {
      const cmp = xarCompactSrcRewrite(src, forms);
      const cmpAst = xarParseLisp(cmp);
      const ok4 = (al_truthy(head(cmpAst)) ? xarRcSame(tail(cmpAst), forms) : null);
      const pyp = xarPathJoin(td, "rc.py");
      const jsp = xarPathJoin(td, "rc.js");
      writeFile(pyp, py);
      writeFile(jsp, js);
      const [pyOk, pyErr] = xarValidatePy(pyp);
      const [jsOk, jsErr] = xarValidateJs(jsp);
      const all = (
        al_truthy(ok1)
          ? (
            al_truthy(ok2)
              ? (
                al_truthy(ok3)
                  ? (
                    al_truthy(ok4)
                      ? (
                        al_truthy(pyOk)
                          ? (
                            al_truthy(jsOk)
                              ? (
                                al_truthy(xarHasAll(py, "sym(\";\")", "sym(\"a b\")", "(x + 1000)"))
                                  ? (
                                    al_truthy(xarStrContainsP(js, "(x + 1000n)"))
                                      ? (al_truthy(xarStrContainsP(rs, "(x + 1000)")) ? xarStrContainsP(ts, "(x + 1000n)") : null)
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
      xarSafeUnlink(pyp);
      xarSafeUnlink(jsp);
      return xarStReport("reader-render-corpus", all, (
        al_truthy(all)
          ? "corpus rendered to py/js/ts/rust, compact rewrite re-reads to the same AST, code after |;| |\"| kept"
          : ("compact=" + xarStMTf(ok4) + " py_err=" + pyErr + " js_err=" + jsErr + "\n" + py)
      ));
    })());
  }
}

/**
 * Fix round 3: `/` in binder names, user defs shadowing builtins/helpers, +-inf literals, non-UTF-8 string bytes.
 * Helper rendering an Alien snippet to Python, JS, and Rust for the round-3 regression checks.
 */
/** @caps !io */
export function xarStRenderPy(src: string): unknown {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return cons(null, tail(pres));
  } else {
    return xarStMRender(tail(pres), py("py")(js("js"), rs("rust")), cons(true, [py, js, rs]));
  }
}

/**
 * Execute rendered Python code plus a driver tail under `python3` (skipping cleanly when absent) and
 * compare stdout against expected output.
 */
/** @caps (!io !fs !exec) */
export function xarStRunPy(td: unknown, label: unknown, py: unknown, tail_2: unknown, want: unknown): unknown {
  const pyb = xarWhichCached("python3", td);
  if (al_equal(pyb, "")) {
    xarSkip("python3", label, (td + "/x"));
    return true;
  } else {
    const r = sysExec([pyb, "-"], (py + "\n" + tail_2 + "\n"));
    return (al_bool((head(r) === 0n)) && al_equal(xarTrim(head(tail(r))), want));
  }
}

/**
 * Self-test verifying `/` inside binder names, user defs shadowing builtins/helpers, `+-inf`
 * literals, and non-UTF-8 byte escaping across Py/JS/Rust.
 */
/** @caps (!io !fs !exec) */
export function xarStFix3(td: unknown): unknown {
  const r1 = xarStRenderPy(("(def a/b (x) (+ x 1))\n(def a_div_b (x) 100)\n" + "(def main () (let ((c/d 5)) (list (a/b c/d) ((lambda (e/f) (+ e/f 1)) 2) (a_div_b 3))))\n"));
  const r2 = xarStRenderPy(("(def sym (x) 42)\n(def len (x) 7)\n(def list (x) 8)\n(def max (a b) 9)\n(def cons (a b) 10)\n" + "(def q () 'a)\n" + "(def main () (+ (sym 1) (+ (len 2) (+ (max 1 2) (+ (list 3) (let ((head 3) (tail 4)) (+ head tail)))))))\n"));
  const r3 = xarStRenderPy("(def main () (+ 1e999 (+ -1e999 '(1e999)))) (def two () (list 1e999 -1e999 '(1e999 2.5))) (def minf (x) (match x (1e999 1) (-1e999 -1) (_ 0)))\n");
  const r4 = xarStRenderPy(("(def main () (len \"a" + bytesByte(255n) + "b" + bytesByte(128n) + "\"))\n(def u () \"caf" + bytesByte(195n) + bytesByte(169n) + "\")\n"));
  const ok1 = (
    al_truthy(head(r1))
      ? (
        (!(al_truthy(xarStrContainsP(head(tail(r1)), "a.b"))))
          ? (
            (!(al_truthy(xarStrContainsP(head(tail(r1)), "c.d"))))
              ? (
                (!(al_truthy(xarStrContainsP(nth(2n, r1), "a.b"))))
                  ? (
                    (!(al_truthy(xarStrContainsP(nth(3n, r1), "a::b"))))
                      ? xarStRunPy(td, "slash-binders python execution", head(tail(r1)), "print(main())", "[6, 3, 100]")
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
  const ok2 = (
    al_truthy(head(r2))
      ? (
        al_truthy(xarStrContainsP(head(tail(r2)), "sym_2(1)"))
          ? (
            (!(al_truthy(xarStrContainsP(head(tail(r2)), "string_to_symbol"))))
              ? (
                al_truthy(xarStrContainsP(head(tail(r2)), "return sym(\"a\")"))
                  ? (
                    al_truthy(xarStrContainsP(nth(2n, r2), "len_2(2n)"))
                      ? (
                        al_truthy(xarStrContainsP(nth(3n, r2), "len_2(2)"))
                          ? (
                            (!(al_truthy(xarStrContainsP(head(tail(r2)), "al_len"))))
                              ? xarStRunPy(td, "shadowed-builtins python execution", head(tail(r2)), "sym = lambda s: s\nprint(main())", "73")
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
  const ok3 = (
    al_truthy(head(r3))
      ? (
        al_truthy(xarStrContainsP(head(tail(r3)), "float('inf')"))
          ? (
            al_truthy(xarStrContainsP(nth(2n, r3), "Infinity"))
              ? (
                al_truthy(xarStrContainsP(nth(3n, r3), "f64::INFINITY"))
                  ? (
                    al_truthy(xarStrContainsP(nth(3n, r3), "f64::NEG_INFINITY"))
                      ? (
                        (!(al_truthy(xarStrContainsP(head(tail(r3)), "case inf:"))))
                          ? (
                            (!(al_truthy(xarStrContainsP(nth(3n, r3), "inf =>"))))
                              ? xarStRunPy(td, "inf-literals python execution", head(tail(r3)), "print(two(), [minf(float('inf')), minf(-float('inf')), minf(42)])", "[inf, -inf, [inf, 2.5]] [1, -1, 0]")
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
  const ok4 = (
    al_truthy(head(r4))
      ? (
        al_truthy(xarStrContainsP(head(tail(r4)), "\\udcff"))
          ? (
            al_truthy(xarStrContainsP(head(tail(r4)), "\\udc80"))
              ? (
                al_truthy(xarStrContainsP(head(tail(r4)), ("caf" + bytesByte(195n) + bytesByte(169n))))
                  ? (
                    al_truthy(xarStrContainsP(nth(2n, r4), "\\udcff"))
                      ? (
                        al_truthy(xarStrContainsP(nth(3n, r4), "\\u{FFFD}"))
                          ? xarStRunPy(td, "non-utf8-bytes python execution", head(tail(r4)), "print(main())", "4")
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
  const ok = (al_truthy(ok1) ? (al_truthy(ok2) ? (al_truthy(ok3) ? ok4 : null) : null) : null);
  return xarStReport("fix3-slash-shadow-inf-bytes", ok, (
    al_truthy(ok)
      ? "slash binders, builtin shadowing, inf literals, non-UTF-8 bytes"
      : ("slash=" + xarStMTf(ok1) + xarStMFlags("shadow"(ok2), "inf"(ok3), "bytes"(ok4)))
  ));
}

/**
 * Symbol `case` keys, a `t`/`else` default that is not the last clause, and the JS `int` helper on VT / FF / NUL.
 * The rendered code is executed under python3 / node and compared with what Alien itself returns.
 */
/** @caps (!io !fs !exec) */
export function xarStSymCase(td: unknown): unknown {
  const src = ("(def c9 (x) (case x (t \"all\") (1 \"one\")))\n" + "(def c8 (x) (case x (else \"all\") (1 \"one\")))\n" + "(def c7 (x) (case x (1 \"one\") (else \"dflt\") (2 \"two\")))\n" + "(def cs (x) (case x (a 1) (b 2) (else 3)))\n" + "(def cl (x) (case x ((a b) 1) ((c) 2) (otherwise 4) (else 3)))\n" + "(def main () (list (c9 1) (c9 5) (c8 1) (c7 1) (c7 2) (cs 'b) (cs 'z) (cl 'b) (cl 'c) (cl 'otherwise) (cl 'q) (cs 'a) (cl 'a)))\n" + "(def ints () (list (int \"" + bytesByte(11n) + "12\") (int \"" + bytesByte(12n) + "12\") (int \"" + bytesByte(0n) + "12\") " + "(int \"12" + bytesByte(0n) + "5\") (int \" " + bytesByte(11n) + "-3\") (int \" \t-7x\") (int \"+5\") (int \"\")))\n");
  const want = "all,all,all,one,dflt,2,3,1,2,4,3,1,1";
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("symbol-case-keys", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRender(forms, py("py")(js("js"), ts("ts"), rs("rust")), (() => {
      const pyb = xarWhichCached("python3", td);
      const nodeb = xarWhichCached("node", td);
      const pr = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "symbol-case-keys python execution", (td + "/x"));
            return [0n, want, ""];
          })()
          : sysExec([pyb, "-"], (py + "\nprint(\",\".join(map(str, main())))\n"))
      );
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "symbol-case-keys javascript execution", (td + "/x"));
            return [0n, (want + " 0,0,0,12,0,-7,5,0"), ""];
          })()
          : sysExec(
            [nodeb, "-"],
            (js + "\nconsole.log(main().map(String).join(\",\"), ints().map(String).join(\",\"));\n")
          )
      );
      const ok = (
        (head(pr) === 0n)
          ? (
            al_equal(xarTrim(head(tail(pr))), want)
              ? (
                (head(jr) === 0n)
                  ? (
                    al_equal(xarTrim(head(tail(jr))), (want + " 0,0,0,12,0,-7,5,0"))
                      ? (
                        al_truthy(xarHasAll(ts, "const sym = (s: string): symbol => Symbol.for(s)", "case sym(\"a\"):"))
                          ? xarStMChk(rs, _has("== sym(\"a\")"), _no("const sym"))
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
      return xarStReport("symbol-case-keys", ok, (
        al_truthy(ok)
          ? "symbol case keys (single and list) and a non-last t/else default behave as in Alien under python3/node; js int skips only space/tab/CR/LF (VT, FF, leading NUL give 0; embedded NUL stops the number)"
          : ("py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)))
      ));
    })());
  }
}

/** Self-test verifying `;;` docblock preservation, escaping, indentation, `--annotate` interplay, and banner/header filtering across py/js/ts/rust. */
/** @caps (!io !fs !exec) */
export function xarStDocblocks(td: unknown): unknown {
  const src = (";;; FILE-HEADER-MUST-NOT-ATTACH\n" + ";;; Second file header line\n" + "\n" + ";;; ========\n" + ";; --------\n" + ";; Core math module.\r\n" + "(module doc.math\n" + "  (export Box make-box Val ok-p add-safe)\n" + "  ;; Tagged value ADT.\n" + "  (data Val (Empty) (Num (v i64))) ;; TRAILING-MUST-NOT-ATTACH\n" + "  (struct Box (x i64))\n" + "\n" + "  ;; Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n" + "  ;;\n" + "  ;;   - preserves extra leading space\n" + "  (def add-safe ((x i64) (y i64)) -> i64\n" + "    (+ x y)))\n" + "\n" + "(import doc.math :as dm)\n" + "\n" + ";; Private helper after elided inline import.\n" + "(def- helper-double ((n i64)) -> i64\n" + "  (dm/add-safe n n))\n" + "\n" + ";;; ========\n" + ";;; SECTION-BANNER-MUST-NOT-ATTACH\n" + ";;; ========\n" + "(def no-doc-after-divider ((n i64)) -> i64 n)\n" + "\n" + ";; Pipe-escaped function docblock.\n" + "(def |pipe-fn| ((x i64)) -> i64 x)\n" + "\n" + ";; Macro docblock.\n" + "(defmacro id-mac (x) x)\n");
  return xarWithParsed(
    "docblocks",
    forms,
    src,
    xarStMRenderSrc(src, forms, pyOut("py")(
      jsOut("js"),
      tsOut("ts"),
      rsOut("rust"),
      goOut("go"),
      erlOut("erl"),
      pyAnn("py", true),
      jsAnn("js", true),
      rsAnn("rust", true)
    ), xarWithPyJsCheck(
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
        (() => {
          const pyChk = (
            al_truthy(xarHasAll(
              pyOut,
              "# Core math module.\n# module doc.math",
              "# Tagged value ADT.\n",
              "# Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n#\n#   - preserves extra leading space\n",
              "# Private helper after elided inline import.\n# local\ndef helper_double",
              "# Pipe-escaped function docblock.\n",
              "# Macro docblock.\n"
            ))
              ? (
                al_truthy(xarHasAll(pyAnn, "# Alien: ", "# Private helper after elided inline import."))
                  ? xarStMHasNone(pyOut, "FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========", "--------", "\r")
                  : null
              )
              : null
          );
          const jsChk = (
            al_truthy(xarHasAll(
              jsOut,
              "/** Core math module. */\n// module doc.math",
              "/** Tagged value ADT. */\n",
              "/**\n * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n *\n *   - preserves extra leading space\n */\n",
              "/** Private helper after elided inline import. */\n// local\n",
              "/** Macro docblock. */\n"
            ))
              ? (
                al_truthy(xarHasAll(jsAnn, "// Alien: ", "/** Private helper after elided inline import. */"))
                  ? xarStMHasNone(jsOut, "*/ alert(1)", "FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========")
                  : null
              )
              : null
          );
          const tsChk = xarStMChk(tsOut, _has(
            "/** Core math module. */\nexport namespace doc.math",
            "  /** Tagged value ADT. */\n",
            "  /**\n   * Adds x and y; handles tricky chars: * / alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n   *\n   *   - preserves extra leading space\n   */\n",
            "/** Private helper after elided inline import. */\n"
          ), _no(
            "*/ alert(1)",
            "FILE-HEADER-MUST-NOT-ATTACH",
            "SECTION-BANNER-MUST-NOT-ATTACH",
            "TRAILING-MUST-NOT-ATTACH"
          ));
          const rsChk = (
            al_truthy(xarHasAll(
              rsOut,
              "/// Core math module.\npub mod doc {",
              "        /// Tagged value ADT.\n",
              "        /// Adds x and y; handles tricky chars: */ alert(1), \"\"\"triple\"\"\", 'q', \\bs, λ.\n        ///\n        ///   - preserves extra leading space\n        pub fn add_safe",
              "/// Private helper after elided inline import.\n// local\nfn helper_double",
              "/// Macro docblock.\n"
            ))
              ? (
                al_truthy(xarHasAll(rsAnn, "// Alien: ", "/// Private helper after elided inline import."))
                  ? xarStMHasNone(rsOut, "FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH", "========")
                  : null
              )
              : null
          );
          const goChk = xarStMChk(goOut, _has(
            "// Core math module.\n// module doc.math",
            "// Pipe-escaped function docblock.\nfunc pipeFn",
            "// Private helper after elided inline import.\n// local\nfunc helperDouble"
          ), _no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH"));
          const erlChk = xarStMChk(erlOut, _has(
            "%% Core math module.\n% module doc.math",
            "%% Pipe-escaped function docblock.\n% -spec pipe_fn(",
            "%% Private helper after elided inline import.\n% local\n"
          ), _no("FILE-HEADER-MUST-NOT-ATTACH", "SECTION-BANNER-MUST-NOT-ATTACH", "TRAILING-MUST-NOT-ATTACH"));
          const ok = (
            al_truthy(pyOk)
              ? (
                al_truthy(jsOk)
                  ? (
                    al_truthy(pyaOk)
                      ? (
                        al_truthy(jsaOk)
                          ? (
                            al_truthy(pyChk)
                              ? (
                                al_truthy(jsChk)
                                  ? (al_truthy(tsChk) ? (al_truthy(rsChk) ? (al_truthy(goChk) ? erlChk : null) : null) : null)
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
          return xarStReport("docblocks", ok, (
            al_truthy(ok)
              ? "docblocks preserved in py/js/ts/rust/go/erl (nested module indent, */ escape, |pipe-fn|, --annotate, banners/dividers/trailing skipped)"
              : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr), "pya_ok"(pyaOk, pyaErr), "jsa_ok"(jsaOk, jsaErr)) + xarStMFlags("py_chk"(pyChk), "js_chk"(jsChk), "ts_chk"(tsChk), "rs_chk"(rsChk), "go_chk"(goChk), "erl_chk"(erlChk)) + " py_err=" + pyErr + " js_err=" + jsErr)
          ));
        })()
      )
    ))
  );
}

/** Write one rendered Go test program to a temporary `.go` file, syntax-check it via `gofmt`, and unlink it. */
/** @caps (!io !fs !exec) */
export function xarStGoCheckOne(td: unknown, stem: unknown, srcGo: unknown): unknown {
  return xarStMWithVal(td, (ok(err, (stem + ".go"), srcGo, "go"))(), [ok, err]);
}

/** Self-test verifying the Go renderer across `go`/`golang` aliases, ADTs, generics, injective mangling, docblocks, actors, contracts, and `gofmt`. */
/** @caps (!io !fs !exec) */
export function xarStGo(td: unknown): unknown {
  const normOk = (
    al_equal(xarNormLang("go"), "go") &&
    (al_equal(xarNormLang("golang"), "go") && al_equal(xarNormLang("GoLang"), "go"))
  );
  const richSrc = (";;; ============================================================================\n" + ";;; Section 1: Should NOT attach as docblock\n" + ";;; ============================================================================\n" + "(def no-banner-doc ((x i64)) -> i64 x)\n\n" + ";; Detached comment before blank line.\n\n" + "(def detached-doc ((x i64)) -> i64 x)\n\n" + ";; Core ADT module.\n" + "(module adt.core\n" + "  ;; Generic option sum type.\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (data (Result ok err) (Ok (val ok)) (Err (msg err)))\n" + "  ;; Boxed value struct.\n" + "  (struct (Box a) (val a))\n" + "  ;; Unwraps positive option values.\n" + "  ;; Falls back when None or non-positive.\n" + "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" + "    (decreases fb)\n" + "    (match opt\n" + "      (None fb)\n" + "      ((Some v) :when (> v 0) v)\n" + "      ((Some _) fb)))\n" + "  ;; Pure macro inside module.\n" + "  (defmacro when-ok (c &rest body)\n" + "    `(if ,c (progn ,@body) nil)))\n\n" + "(import adt.core :as adt)\n\n" + ";; Injective mangling + Go keywords + literals + actors.\n" + "(def foo-bar ((type i64) (func i64) (range i64) (select i64)) -> i64\n" + "  (+ type func range select))\n" + "(def foo_bar ((chan i64) (defer i64) (go i64) (map map)) -> any !actors\n" + "  (let* ((big 1000000000000000000000000000000)\n" + "         (inf 1e999)\n" + "         (ninf -1e999)\n" + "         (nan (f64/ (f64 0) (f64 0)))\n" + "         (raw \"a\\nb\\t\\\"" + bytesByte(255n) + bytesByte(128n) + "caf" + bytesByte(195n) + bytesByte(169n) + "\")\n" + "         (opt (adt/Some (adt/box-val (adt/make-box 42))))\n" + "         (res (adt/unwrap-pos opt 0))\n" + "         (fut (par-let ((a (force (future 10))) (b 20)) (+ a b)))\n" + "         (rm (recv-match\n" + "               ((or 'ping 'pong) 1)\n" + "               ((:after 100) 0))))\n" + "    (with-arena\n" + "      (catch-return\n" + "        (if (> res 0)\n" + "          (return-val (list big inf ninf nan raw fut rm chan defer go (get map 'k)))\n" + "          (foo-bar 1 2 3 4))))))\n" + "(def punct-arg (|-|) (+ |-| 1))\n");
  const pres1 = xarParseLisp(xarStSyntheticSrc());
  const pres2 = xarParseLisp(richSrc);
  if (((head(pres1) === null) || (head(pres2) === null))) {
    return xarStReport("go-renderer", null, "failed to parse go self-test sources");
  } else {
    const goSyn = xarStMR(tail(pres1), "go", true);
    return xarStMRenderSrc(richSrc, tail(pres2), goRich("go")(goRichAnn("go", true)), (() => {
      const [ok1, err1] = xarStGoCheckOne(td, "go_syn", goSyn);
      const [ok2, err2] = xarStGoCheckOne(td, "go_rich", goRich);
      const [ok3, err3] = xarStGoCheckOne(td, "go_rich_ann", goRichAnn);
      const synChk = xarHasAll(
        goSyn,
        "// [Alien pure view (go)",
        "package alien",
        "// Alien: ",
        "type Pt struct",
        "func makePt(",
        "switch ",
        "alSym(",
        "alWrap("
      );
      const richChk = xarStMChk(goRich, _has(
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
        "if r := recover(); r != nil"
      ), _no("alIsStruct", "func punctArg(_ ", "import \""));
      const docChk = (
        al_truthy(xarStMChk(goRich, _has(
          "// Core ADT module.\n// module adt.core\n",
          "// Generic option sum type.\ntype AdtCore__Option",
          "// Boxed value struct.\ntype AdtCore__Box",
          "// Unwraps positive option values.\n// Falls back when None or non-positive.\nfunc adt_core__unwrapPos",
          "// Pure macro inside module.\n// macro\nfunc adt_core__whenOk",
          "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"
        ), _no("Should NOT attach", "Detached comment")))
          ? xarHasAll(
            goRichAnn,
            "// Alien: ",
            "// Injective mangling + Go keywords + literals + actors.\nfunc fooBar"
          )
          : null
      );
      const ok = (
        al_truthy(normOk)
          ? (
            al_truthy(ok1)
              ? (
                al_truthy(ok2)
                  ? (al_truthy(ok3) ? (al_truthy(synChk) ? (al_truthy(richChk) ? docChk : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("go-renderer", ok, (
        al_truthy(ok)
          ? ("gofmt=" + xarOkstr(ok1, err1) + "/" + xarOkstr(ok2, err2) + "/" + xarOkstr(ok3, err3) + ", go/golang norm, ADT/generics, injective mangling, docblocks & --annotate ok")
          : ("norm=" + xarStMTf(normOk) + " ok1=" + xarOkstr(ok1, err1) + " ok2=" + xarOkstr(ok2, err2) + " ok3=" + xarOkstr(ok3, err3) + xarStMFlags("syn"(synChk), "rich"(richChk), "doc"(docChk)) + " e1=" + err1 + " e2=" + err2 + " e3=" + err3)
      ));
    })());
  }
}

/** Self-test verifying the Erlang renderer across `-module`/`-export`, records, ADTs, shadowing, actors, injective mangling, docblocks, and `erlc`. */
/** @caps (!io !fs !exec) */
export function xarStErl(td: unknown): unknown {
  const src = (";;; ============================================================================\n" + ";;; Section 1: Erlang self-test\n" + ";;; ============================================================================\n" + "\n" + ";; Detached comment followed by blank line must NOT attach.\n" + "\n" + ";; Option ADT for testing tagged tuples.\n" + "(data (Option a) (None) (Some (val a)))\n" + ";; Point record.\n" + "(defstruct pt x y)\n" + ";; Helper with shadowed let* bindings.\n" + "(def- helper-inc ((x i64))\n" + "  (let* ((x (fx+ x 1))\n" + "         (y (fx* x 2))\n" + "         (x (fx+ y 3)))\n" + "    x))\n" + ";; Actor demo with spawn, send, recv-match, and timeout.\n" + "(def actor-demo ((opt (Option i64))) !actors\n" + "  (let* ((me (self))\n" + "         (_p (spawn helper-inc (list 5)))\n" + "         (_s (send me (Some 42)))\n" + "         (v (match opt\n" + "              (None 0)\n" + "              ((Some n) :when (> n 0) n)\n" + "              ((Some _) 0)))\n" + "         (r (recv-match\n" + "              ((Some m) :when (> m 0) m)\n" + "              ((:after 100) nil))))\n" + "    (if (and r (> v 0))\n" + "      (+ r v 1000000000000000000000000000000)\n" + "      (list (f64 \"nan\") (f64 \"inf\") (f64 \"-inf\") #(1 2) (map 'k 1)))))\n" + "(def foo-bar (x) x)\n" + "(def foo_bar (x) (+ x 1))\n" + "(def case (after) (if after 1 2))\n" + "(def guard-truthy (v) (match v (x :when x 1) (x :when (and x (> x 0)) 2) (_ 0)))\n" + "(def under-arg (__) (+ __ 1))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("erlang-renderer", null, tail(pres));
  } else {
    const forms = tail(pres);
    const [out, df, st, ef, _lines] = xarRenderProgramSrc(src, forms, "erl", null);
    const outAnn = xarStMRs(src, forms, "erl", true);
    const outNodoc = xarStMR(forms, "erl", null);
    const ep = xarPathJoin(td, "alien_mod.erl");
    writeFile(ep, out);
    const [erlcOk, erlcErr] = xarValidateErl(ep, td);
    xarSafeUnlink(ep);
    xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
    const okHdr = xarHasAll(
      out,
      "% [Alien pure view (erlang) | 7 fns, 2 structs | 1 effectful]",
      "-module(alien_mod).",
      "-export([actor_demo/1, foo_bar/1, foo_bar_2/1, case_/1, guard_truthy/1, under_arg/1])."
    );
    const okNoPriv = al_bool((!(al_truthy(xarStrContainsP(out, "helper_inc/1")))));
    const okStructs = xarHasAll(
      out,
      "-record(pt, {x, y}).",
      "%% -type option(A) :: {none} | {some, A}.",
      "make_pt(X, Y) -> #pt{x = X, y = Y}."
    );
    const okShadow = xarHasAll(out, "X_1 = al_wrap((X + 1))", "X_2 = al_wrap((Y + 3))");
    const okActors = xarHasAll(
      out,
      "self()",
      "spawn(fun() -> helper_inc(5) end)",
      "(Me ! {some, 42})",
      "receive",
      "{some, M} when (M > 0) -> M",
      "after 100 ->"
    );
    const okExprs = xarStMChk(out, _has(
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
      "under_arg(_V) ->"
    ), _no("when al_truthy(", "when (al_truthy(", "under_arg(_)"));
    const okNoUnusedHelpers = al_bool((!(al_truthy(xarStrContainsP(out, "al_div(")))));
    const okDocs = (
      al_truthy(xarStMChk(out, _has(
        "%% Option ADT for testing tagged tuples.\n%% -type option(A)",
        "%% Point record.\n-record(pt, {x, y}).",
        "%% Helper with shadowed let* bindings.\n% local\n",
        "%% Actor demo with spawn, send, recv-match, and timeout.\n% !caps: !actors"
      ), _no("Detached comment", "Section 1: Erlang self-test")))
        ? (
          al_truthy(xarHasAll(outAnn, "% Alien: (def actor-demo", "%% Actor demo with spawn"))
            ? xarStMChk(outNodoc, _has("-module(alien_mod)."), _no("%% Actor demo with spawn"))
            : null
        )
        : null
    );
    const okCounts = (al_bool((df === 7n)) && (al_bool((st === 2n)) && al_bool((ef === 1n))));
    const ok = (
      al_truthy(erlcOk)
        ? (
          al_truthy(okHdr)
            ? (
              al_truthy(okNoPriv)
                ? (
                  al_truthy(okStructs)
                    ? (
                      al_truthy(okShadow)
                        ? (
                          al_truthy(okActors)
                            ? (
                              al_truthy(okExprs)
                                ? (al_truthy(okNoUnusedHelpers) ? (al_truthy(okDocs) ? okCounts : null) : null)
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
    return xarStReport("erlang-renderer", ok, (
      al_truthy(ok)
        ? ("erlc=" + xarOkstr(erlcOk, erlcErr) + " header/export/records/ADTs/shadowing/actors/mangling/docblocks+annotate ok")
        : ("erlc=" + xarOkstr(erlcOk, erlcErr) + " err=" + xarTrim(erlcErr) + " hdr=" + al_str(okHdr) + " nopriv=" + al_str(okNoPriv) + " structs=" + al_str(okStructs) + " shadow=" + al_str(okShadow) + " actors=" + al_str(okActors) + " exprs=" + al_str(okExprs) + " unused=" + al_str(okNoUnusedHelpers) + " docs=" + al_str(okDocs) + " counts=" + al_str(okCounts))
    ));
  }
}

/** Verify that both AST-level and source-preserving compact renderers keep `map-get-or` un-renamed when `get-or` is shadowed. */
export function xarStCompactShadowKeptP(src: string): boolean {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return null;
  } else {
    const forms = tail(pres);
    const [cmp, _a, _b, _c, _d] = xarRenderCompact(forms, "", null);
    const cs = xarStMRcmpSrc(src, forms, null);
    return (al_truthy(xarStrContainsP(cmp, "(map-get-or m")) ? xarStrContainsP(cs, "(map-get-or m") : null);
  }
}

/**
 * Self-test verifying parameterized containers (`pvec`/`!vec`/`!map`/`pair`), `@unique` annotations,
 * container/index guards for `map-get-or`/`get-or`/`vec-get-or`/`pvec-get-or`/`list-head-or`/`try-parse-lisp`,
 * and compact shadow protection across all 7 targets (py, js, ts, rust, go, erl, compact).
 */
/** @caps (!io !fs !exec) */
export function xarStContainersAndHelpers(td: unknown): unknown {
  const src = ("(struct Bag (pv (pvec i64)) (uv (!vec str)) (um (!map str i64)) (pr (pair str i64)) (nested (pvec (vec i64))))\n" + "(def lookup ((m (!map str i64)) (v (!vec i64)) (p (pvec i64)) (xs (list i64))) -> (pair str i64)\n" + "  (let* (((u (!vec i64)) v)\n" + "         (a (map-get-or m \"a\" 99))\n" + "         (b (get-or m \"nilk\" 99))\n" + "         (c (map-get-or m \"missing\" 7))\n" + "         (d (vec-get-or u -1 -1))\n" + "         (e (vec-get-or u 9 -5))\n" + "         (f (pvec-get-or p 0 -2))\n" + "         (g (pvec-get-or p -9 -3))\n" + "         (h (list-head-or xs 11))\n" + "         (k (list-head-or nil 13)))\n" + "    (list a b c d e f g h k)))\n" + "(def parse-demo ((s str)) (try-parse-lisp s))\n" + "(def run-demo ()\n" + "  (lookup (map \"a\" 1 \"nilk\" nil) #(10 20) #(30 40) '(5 6)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("containers-and-helpers", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRender(forms, py("py")(js("js"), ts("ts"), rs("rust"), goOut("go"), erlOut("erl")), (() => {
      const [cmp, _a7, _b7, _c7, _d7] = xarRenderCompact(forms, "", null);
      return xarStMWithVal(td, (goFmtOk(goFmtErr, "ct_helpers.go", goOut, "go"))(erlcOk(erlcErr, "alien_mod.erl", erlOut, "erl")), (() => {
        const pyb = xarWhichCached("python3", td);
        const nodeb = xarWhichCached("node", td);
        const pyWant = "1,None,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok";
        const jsWant = "1,null,7,20,-5,30,-3,5,13|ok|ok|ok|ok|ok|ok";
        const pyDrv = (py + "\ndef _chk(fn):\n" + "    try:\n" + "        fn()\n" + "        return 'bad'\n" + "    except TypeError:\n" + "        return 'ok'\n" + "print(\",\".join(map(str, run_demo()))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], 5.5, -1))" + " + '|' + _chk(lambda: al_vec_get_or([10,20], True, -1))" + " + '|' + _chk(lambda: al_vec_get_or('hello', 0, -1))" + " + '|' + _chk(lambda: al_map_get_or([0, 20], 0, 99))" + " + '|' + _chk(lambda: al_list_head_or('abc', -1))" + " + '|' + _chk(lambda: al_list_head_or(42, -1)))\n");
        const jsDrv = (js + "\nfunction _chk(fn) { try { fn(); return 'bad'; } catch (e) { return e instanceof TypeError ? 'ok' : 'bad:' + e; } }\n" + "console.log(runDemo().map(String).join(',')" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], 5.5, -1n))" + " + '|' + _chk(() => al_vec_get_or([10n, 20n], true, -1n))" + " + '|' + _chk(() => al_vec_get_or('hello', 0n, -1n))" + " + '|' + _chk(() => al_map_get_or([0n, 20n], 0n, 99n))" + " + '|' + _chk(() => al_list_head_or('abc', -1n))" + " + '|' + _chk(() => al_list_head_or(42n, -1n)));\n");
        const pr = (
          al_equal(pyb, "")
            ? (() => {
              xarSkip("python3", "containers-and-helpers python", (td + "/x"));
              return [0n, pyWant, ""];
            })()
            : sysExec([pyb, "-"], pyDrv)
        );
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "containers-and-helpers node", (td + "/x"));
              return [0n, jsWant, ""];
            })()
            : sysExec([nodeb, "-"], jsDrv)
        );
        const pyOk = (
          (head(pr) === 0n)
            ? (
              al_equal(xarTrim(head(tail(pr))), pyWant)
                ? xarHasAll(
                  py,
                  "pv: list[int]",
                  "uv: list[str]",
                  "um: dict[str, int]",
                  "pr: tuple[str, int]",
                  "u: list[int] = v  # !unique",
                  "try_parse_lisp(s)"
                )
                : null
            )
            : null
        );
        const jsOk = (
          (head(jr) === 0n)
            ? (al_equal(xarTrim(head(tail(jr))), jsWant) ? xarStrContainsP(js, "tryParseLisp(s)") : null)
            : null
        );
        const tsOk = xarHasAll(
          ts,
          "pv: readonly bigint[]",
          "uv: readonly string[]",
          "um: ReadonlyMap<string, bigint>",
          "pr: [string, bigint]",
          "nested: readonly (readonly bigint[])[]",
          "const u: readonly bigint[] = v; // !unique",
          "al_map_get_or",
          "al_vec_get_or",
          "al_list_head_or"
        );
        const rsOk = xarHasAll(
          rs,
          "pv: Vec<i64>",
          "uv: Vec<String>",
          "um: HashMap<String, i64>",
          "pr: (String, i64)",
          "let u: Vec<i64> = v; // !unique",
          "try_parse_lisp(s)"
        );
        const goOk = (
          al_truthy(goFmtOk)
            ? xarHasAll(
              goOut,
              "Pv []int64",
              "Uv []string",
              "Um map[string]int64",
              "Nested [][]int64",
              "alMapGetOr(",
              "alVecGetOr(",
              "alListHeadOr(",
              "tryParseLisp(s)"
            )
            : null
        );
        const erlOk = (
          al_truthy(erlcOk)
            ? xarHasAll(
              erlOut,
              "list(integer())",
              "#{string() => integer()}",
              "al_map_get_or(",
              "al_vec_get_or(",
              "al_list_head_or(",
              "al_try_parse_lisp(S)"
            )
            : null
        );
        const cmpRe = xarParseLisp(cmp);
        const shOk = (
          al_truthy(xarStCompactShadowKeptP("(defmacro get-or (m k d) 0)\n(def f (m) (map-get-or m \"a\" 1))\n"))
            ? (
              al_truthy(xarStCompactShadowKeptP("(data D (get-or (x i64)))\n(def f (m) (map-get-or m \"a\" 1))\n"))
                ? (
                  al_truthy(xarStCompactShadowKeptP("(struct get (or i64))\n(def f (m) (map-get-or m \"a\" 1))\n"))
                    ? xarStCompactShadowKeptP("(import ext :only (get-or))\n(def f (m) (map-get-or m \"a\" 1))\n")
                    : null
                )
                : null
            )
            : null
        );
        const cmpOk = (
          (!(head(cmpRe) === null))
            ? (
              al_truthy(xarHasAll(
                cmp,
                "(pvec i64)",
                "(!vec i64)",
                "(!map str i64)",
                "(get-or m",
                "(vec-get-or u",
                "(pvec-get-or p",
                "(list-head-or xs",
                "(try-parse-lisp s)"
              ))
                ? shOk
                : null
            )
            : null
        );
        const ok = (
          al_truthy(pyOk)
            ? (
              al_truthy(jsOk)
                ? (
                  al_truthy(tsOk)
                    ? (al_truthy(rsOk) ? (al_truthy(goOk) ? (al_truthy(erlOk) ? cmpOk : null) : null) : null)
                    : null
                )
                : null
            )
            : null
        );
        return xarStReport("containers-and-helpers", ok, (
          al_truthy(ok)
            ? "pvec/!vec/!map types, @unique comments, py/js/go/erl container+index guards, gofmt+erlc, compact shadow guards ok"
            : ("py=" + al_str(pyOk) + ":" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + al_str(jsOk) + ":" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " ts=" + al_str(tsOk) + " rs=" + al_str(rsOk) + " go=" + al_str(goOk) + ":" + goFmtErr + " erl=" + al_str(erlOk) + ":" + erlcErr + " cmp=" + al_str(cmpOk) + " sh=" + al_str(shOk))
        ));
      })());
    })());
  }
}

/** R4-10: match or-patterns with bindings (py/js/ts/rust + expr + guarded), nested cons-patterns, Rust non-ADT fallback. */
/** @caps (!io !fs !exec) */
export function xarStR410Match(td: unknown): unknown {
  const src = ("(data E (A (x i64) (y i64)) (B (y i64) (x i64)))\n" + "(def f ((e E)) -> i64 (match e ((or (A x y) (B y x)) (- x y))))\n" + "(def fg ((e E)) -> i64 (match e ((or (A x y) (B y x)) :when (> x y) (- x y)) (_ 0)))\n" + "(def fexpr ((e E)) -> i64 (+ 1 (match e ((or (A x y) (B y x)) (- x y)))))\n" + "(def g (xs) (match xs ((cons a (cons b rest)) (list a b rest)) ((cons a nil) (list a)) (nil 'empty) (_ 'other)))\n" + "(def g2 (xs) (match xs ((cons a (list b c)) (list a b c)) (_ 'nope)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("r4-10-match-or-cons-rust", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRender(forms, py("py")(js("js"), ts("ts"), rs("rust")), xarWithPyJsCheck(
      td,
      "r410",
      py,
      js,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const pyb = xarWhichCached("python3", td);
        const nodeb = xarWhichCached("node", td);
        const pyWant = "7 7 7 0 8 8 [1, 2, [3, 4]] [9] empty other [10, 20, 30] nope";
        const pr = (
          al_equal(pyb, "")
            ? (() => {
              xarSkip("python3", "r4-10 python execution", (td + "/x"));
              return [0n, pyWant, ""];
            })()
            : sysExec(
              [pyb, "-"],
              (py + "\nprint(f(A(10, 3)), f(B(3, 10)), fg(A(10, 3)), fg(B(10, 3)), " + "fexpr(A(10, 3)), fexpr(B(3, 10)), " + "g([1, 2, 3, 4]), g([9]), g(None), g(42), g2([10, 20, 30]), g2([10]))\n")
            )
        );
        const jsWant = "7,7,7,0,8,8";
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "r4-10 node execution", (td + "/x"));
              return [0n, jsWant, ""];
            })()
            : sysExec(
              [nodeb, "-"],
              (js + "\nconsole.log([f(A(10n, 3n)), f(B(3n, 10n)), fg(A(10n, 3n)), fg(B(10n, 3n)), " + "fexpr(A(10n, 3n)), fexpr(B(3n, 10n))].map(String).join(\",\"));\n")
            )
        );
        const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
        const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
        const rsOk = xarStMChk(rs, _has("E::A(x, y) | E::B(y, x) =>", "is_pair(__xar_m)", ".is_none()"), _no("y_2", "x_2", "===", "null"));
        const tsOk = xarHasAll(ts, "const x = __xar_m.x;", "const y = __xar_m.y;");
        const pyTxt = xarStMChk(py, _has("case A(x, y) | B(y, x):", "case [a, b, *rest]:"), _no("*["));
        const ok = (
          al_truthy(pyOk)
            ? (
              al_truthy(jsOk)
                ? (
                  al_truthy(pyRun)
                    ? (al_truthy(jsRun) ? (al_truthy(rsOk) ? (al_truthy(tsOk) ? pyTxt : null) : null) : null)
                    : null
                )
                : null
            )
            : null
        );
        return xarStReport("r4-10-match-or-cons-rust", ok, (
          al_truthy(ok)
            ? "or-pattern bindings (py/js/ts/rust + guarded + expr), flattened cons patterns, Rust non-ADT fallback ok"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + " py_run=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js_run=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + xarStMFlags("rs"(rsOk), "ts"(tsOk), "py_txt"(pyTxt)))
        ));
      })()
    ));
  }
}

/** Tests whether rendering a parsed program in `lang` fails closed (raises) instead of producing output. */
/** @caps !try */
export function xarStRenderRaisesP(forms: unknown, lang: unknown): unknown {
  const r = xaTry(
    (() => {
      const out = xarStMR(forms, lang, null);
      return out;
    })
  );
  return al_bool((!(al_eq(al_at(r, 0n), sym("ok")))));
}

/** Tests whether rendering fails closed for every language in a list. */
/** @caps !try */
export function xarStRenderRaisesAllP(forms: unknown, langs: unknown): unknown {
  if ((langs === null)) {
    return true;
  } else if (al_truthy(xarStRenderRaisesP(forms, head(langs)))) {
    return xarStRenderRaisesAllP(forms, tail(langs));
  } else {
    return null;
  }
}

/**
 * Neon-audit #5: nested `else` binds and a top-level `else` head stays the catch-all (live py/node values match the
 * compiler); asymmetric or-patterns and binding ors a target cannot express faithfully fail closed.
 */
/** @caps (!io !fs !exec !try) */
export function xarStElseOrPatterns(td: unknown): unknown {
  const src = ("(data Wrapper (WrapElse (item any)))\n" + "(data Pair2 (P2 (a any) (b any)))\n" + "(def f ()\n" + "  (let ((else 1))\n" + "    (list (match (WrapElse 99) ((WrapElse else) else))\n" + "          (match (P2 3 4) ((P2 _ else) else))\n" + "          (match 7 (else else))\n" + "          (match (P2 5 6) ((or (P2 else 0) (P2 else 6)) else) (_ 0))\n" + "          (match (WrapElse 8) ((WrapElse else) :when (> else 5) else) (_ 0)))))\n" + "(def g (a b) (match (P2 a b) ((or (P2 x _) (P2 _ x)) :when (>= x 1) x) (_ 0)))\n");
  const nogoSrc = ("(data Wrapper (WrapElse (item any)))\n" + "(def f () (let ((else 1)) (list (match (WrapElse 99) ((WrapElse else) else)) (match 7 (else else)))))\n");
  const asymSrc = "(data Color Red Blue)\n(def f () (let ((else 1)) (match (Blue) ((or Red else) else))))\n";
  const pres = xarParseLisp(src);
  const gres = xarParseLisp(nogoSrc);
  const ares = xarParseLisp(asymSrc);
  if (((head(pres) === null) || (head(gres) === null) || (head(ares) === null))) {
    return xarStReport("else-or-pattern-semantics", null, "self-test source parse error");
  } else {
    const forms = tail(pres);
    const gforms = tail(gres);
    const aforms = tail(ares);
    return xarStMRender(forms, py("py")(js("js")), xarStMRender(gforms, rs("rust")(er("erl"), go("go")), xarWithPyJsCheck(
      td,
      "elsepat",
      py,
      js,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const pyb = xarWhichCached("python3", td);
        const nodeb = xarWhichCached("node", td);
        const pyWant = "[99, 4, 1, 5, 8] 0 3 0";
        const pr = (
          al_equal(pyb, "")
            ? (() => {
              xarSkip("python3", "else-pattern python execution", (td + "/x"));
              return [0n, pyWant, ""];
            })()
            : sysExec([pyb, "-"], (py + "\nprint(f(), g(0, 5), g(3, 0), g(0, 0))\n"))
        );
        const jsWant = "99,4,1,5,8 0 3 0";
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "else-pattern node execution", (td + "/x"));
              return [0n, jsWant, ""];
            })()
            : sysExec(
              [nodeb, "-"],
              (js + "\nconsole.log([f().map(String).join(\",\"), g(0n, 5n), g(3n, 0n), g(0n, 0n)].map(String).join(\" \"));\n")
            )
        );
        const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
        const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
        const rsOk = al_bool((!(al_truthy(xarStrContainsP(rs, "WrapElse(_)")))));
        const erOk = al_bool((!(al_truthy(xarStrContainsP(er, "{wrapelse, _} -> Else")))));
        const goOk = xarHasAll(go, "if __xar_v, ok := __xar_m.(", "else__2 := __xar_v.Item", "return else__2");
        const rejAsym = xarStRenderRaisesAllP(aforms, ["py", "js", "ts", "rust", "go", "erl"]);
        const rejGuard = xarStRenderRaisesAllP(forms, ["rust", "erl"]);
        const ok = (
          al_truthy(pyOk)
            ? (
              al_truthy(jsOk)
                ? (
                  al_truthy(pyRun)
                    ? (
                      al_truthy(jsRun)
                        ? (
                          al_truthy(rsOk)
                            ? (al_truthy(erOk) ? (al_truthy(goOk) ? (al_truthy(rejAsym) ? rejGuard : null) : null) : null)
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
        return xarStReport("else-or-pattern-semantics", ok, (
          al_truthy(ok)
            ? "nested else binds and top-level else stays the catch-all (py/js live, rust/erl/go text); asymmetric or and unfaithful guarded rust/erl binding ors fail closed"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + " py_run=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js_run=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + xarStMFlags("rs"(rsOk), "erl"(erOk), "go"(goOk), "rej_asym"(rejAsym), "rej_guard"(rejGuard)))
        ));
      })()
    )));
  }
}

/** R4-11: live py + node execution parity for nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63. */
/** @caps (!io !fs !exec) */
export function xarStR411Sem(td: unknown): unknown {
  const src = ("(def f ()\n" + "  (list (eq t 1) (equal 1 1.0)\n" + "        (null (= 1 2)) (eq (= 1 2) nil) (eq (= 1 2) 0)\n" + "        (/ 5.0 2.0) (/ -5.0 2.0) (/ -7 2)\n" + "        (fxshl 1 64) (fxshl 1 -1) (fxshr -8 64) (fxshr 8 -1)\n" + "        (+ (+) 1) (* (*) 5)\n" + "        (not t) (not nil)\n" + "        (int \"12abc\") (int \"abc\") (int -3.7)\n" + "        (equal (list 1 2) (list 1.0 2.0)) (equal (list (= 1 2)) (list nil))\n" + "        (case (= 1 2) ((nil) 1) (0 3) (else 9))\n" + "        (case (= 1 1) (1 10) (else 20))\n" + "        (case 1.0 (1 10) (else 30))))\n" + "(def cstmt (x) (case x ((nil) 1) (0 3) (1 10) (else 9)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("r4-11-sem-parity", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRender(forms, py("py")(js("js"), ts("ts")), xarWithPyJsCheck(
      td,
      "r411",
      py,
      js,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const pyb = xarWhichCached("python3", td);
        const nodeb = xarWhichCached("node", td);
        const pyWant = "[None, None, True, True, None, 2.5, -2.5, -4, 1, 0, -8, 0, 1, 5, None, True, 12, 0, -3, None, True, 1, 20, 30] [1, 3, 9, 9]";
        const pr = (
          al_equal(pyb, "")
            ? (() => {
              xarSkip("python3", "r4-11 python execution", (td + "/x"));
              return [0n, pyWant, ""];
            })()
            : sysExec([pyb, "-"], (py + "\nprint(f(), [cstmt(None), cstmt(0), cstmt(True), cstmt(1.0)])\n"))
        );
        const jsWant = "null,null,true,true,null,2.5,-2.5,-4,1,0,-8,0,1,5,null,true,12,0,-3,null,true,1,20,30 1,3,9,9";
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "r4-11 node execution", (td + "/x"));
              return [0n, jsWant, ""];
            })()
            : sysExec(
              [nodeb, "-"],
              (js + "\nconsole.log(f().map(String).join(\",\"), [cstmt(null), cstmt(0n), cstmt(true), cstmt(1.0)].map(String).join(\",\"));\n")
            )
        );
        const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
        const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
        const tsOk = xarHasAll(ts, "0n", "1n", "al_bool", "al_eq", "al_equal", "& 63n");
        const ok = (
          al_truthy(pyOk)
            ? (al_truthy(jsOk) ? (al_truthy(pyRun) ? (al_truthy(jsRun) ? tsOk : null) : null) : null)
            : null
        );
        return xarStReport("r4-11-sem-parity", ok, (
          al_truthy(ok)
            ? "py/js/ts nil/bool predicates, al_eq/al_equal/al_div/al_int, 0-ary (+)/(*), fxshl/fxshr & 63 match Alien"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + " py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " ts=" + xarStMTf(tsOk))
        ));
      })()
    ));
  }
}

/**
 * Rev-FixR5R4Tools H5, M1, M3, M4, L1, L2: live Python + Node parity for numeric match patterns,
 * dict-key al_equal, shadowed-builtin expr-mode :when guards, IEEE 754 f64 div-by-zero, *rest -> None, and strict `=`.
 */
/** @caps (!io !fs !exec) */
export function xarStRevParity(td: unknown): unknown {
  const src = ("(data E (A (x any) (y any)) (B (y any) (x any)))\n" + "(def mnum (x) (match x (1 'one) (0 'zero) (1.0 'fone) ('1 'qone) (_ 'other)))\n" + "(def mcons (xs)\n" + "  (match xs\n" + "    ((cons a (cons b rest)) :when (null rest) (list 'two a b))\n" + "    ((cons a (cons b rest)) (list a b rest))\n" + "    (nil 'empty)\n" + "    (_ 'other)))\n" + "(def mcons-tail (xs) (match xs ((cons a rest) (list a (null rest) rest)) (_ 'other)))\n" + "(def mguard-shadow (e)\n" + "  (+ 10 (match e\n" + "          ((or (A not _) (B _ not)) :when (not 1) 5)\n" + "          (_ 0))))\n" + "(def sem-extra ()\n" + "  (list\n" + "    (mnum t) (mnum 1.0) (mnum 1) (mnum nil) (mnum 0)\n" + "    (equal (map 1 10) (map t 10))\n" + "    (equal (map 1 10) (map 1.0 10))\n" + "    (equal (map 1 10) (map 1 10))\n" + "    (mguard-shadow (A (lambda (z) 0) 99))\n" + "    (mguard-shadow (B 99 (lambda (z) 0)))\n" + "    (mguard-shadow (A (lambda (z) nil) 99))\n" + "    (= 1 1.0) (= t 1) (= 1 1) (= 1.5 1.5)\n" + "    (if (= 1 1.0) 1 0) (if (= t 1) 1 0)\n" + "    (/ 1.0 0.0) (/ -1.0 0.0) (/ 1.0 -0.0) (/ -1.0 -0.0) (f64= (/ 0.0 0.0) (/ 0.0 0.0))))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("rev-h5-m1-m3-m4-l1-l2", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRender(forms, py("py")(js("js")), xarWithPyJsCheck(
      td,
      "revp",
      py,
      js,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const pyb = xarWhichCached("python3", td);
        const nodeb = xarWhichCached("node", td);
        const pyWant = "[other, fone, one, other, zero, None, None, True, 15, 15, 10, None, None, True, True, 0, 0, inf, -inf, -inf, inf, None] [two, 1, 2] [1, 2, [3]] [9, True, None]";
        const pr = (
          al_equal(pyb, "")
            ? (() => {
              xarSkip("python3", "rev-parity python execution", (td + "/x"));
              return [0n, pyWant, ""];
            })()
            : sysExec(
              [pyb, "-"],
              (py + "\nprint(sem_extra(), mcons([1, 2]), mcons([1, 2, 3]), mcons_tail([9]))\n")
            )
        );
        const jsWant = "Symbol(other),Symbol(fone),Symbol(one),Symbol(other),Symbol(zero),null,null,true,15,15,10,null,null,true,true,0,0,Infinity,-Infinity,-Infinity,Infinity,null";
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "rev-parity node execution", (td + "/x"));
              return [0n, jsWant, ""];
            })()
            : sysExec([nodeb, "-"], (js + "\nconsole.log(semExtra().map(String).join(\",\"));\n"))
        );
        const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
        const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
        const pyTxt = xarStMChk(py, _has("al_num_eq(", "rest = rest or None"), _no("case 1:"));
        const ok = (
          al_truthy(pyOk)
            ? (al_truthy(jsOk) ? (al_truthy(pyRun) ? (al_truthy(jsRun) ? pyTxt : null) : null) : null)
            : null
        );
        return xarStReport("rev-h5-m1-m3-m4-l1-l2", ok, (
          al_truthy(ok)
            ? "H5 numeric match, M1 dict-key al_equal, M3 shadowed expr guard, M4 IEEE f64/0, L1 *rest->None, L2 strict = ok"
            : (xarStMOkstrs("py_ok"(pyOk, pyErr), "js_ok"(jsOk, jsErr)) + " py=" + xarTrim(head(tail(pr))) + " " + xarTrim(nth(2n, pr)) + " js=" + xarTrim(head(tail(jr))) + " " + xarTrim(nth(2n, jr)) + " txt=" + xarStMTf(pyTxt))
        ));
      })()
    ));
  }
}

/** Sol-5: compact mode must track quasiquote/unquote nesting depth and decode pipe-escaped binders like |cat|. */
/** @caps !io */
export function xarStSol5Compact(): unknown {
  const src = ("(def q () `(defun foo () (string-append \"a\" \"b\")))\n" + "(def q2 (x) `(defun foo () ,(string-append x \"b\") `(inner ,(string-append \"c\" \"d\") ,,(string-append x \"e\"))))\n" + "(def q3 () (quasiquote (defun bar () (string-append \"x\" \"y\"))))\n" + "(def s (|cat|) (string-append \"a\" \"b\"))\n" + "(def s2 () (let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def s3 () (let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\")))\n" + "(def ok-act () (string-append \"a\" \"b\"))\n");
  return xarWithParsed(
    "sol-5-compact-qq-bar",
    forms,
    src,
    xarStMRenderSrc(src, forms, outSrc(_cmpSrc)(outAst(_cmp)), (() => {
      const srcOk = xarStMChk(outSrc, _has(
        "`(defun foo () (string-append \"a\" \"b\"))",
        ",(cat x \"b\")",
        "`(inner ,(string-append \"c\" \"d\") ,,(cat x \"e\"))",
        "(quasiquote (defun bar () (string-append \"x\" \"y\")))",
        "(def s (|cat|) (string-append \"a\" \"b\"))",
        "(let ((|\\c\\aT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
        "(let ((|CAT| (lambda (a b) 77))) (string-append \"a\" \"b\"))",
        "(def ok-act () (cat \"a\" \"b\"))"
      ), _no("`(def foo"));
      const astOk = xarStMChk(outAst, _has(
        "(quasiquote (defun foo nil (string-append \"a\" \"b\")))",
        "(unquote (cat x \"b\"))",
        "(unquote (string-append \"c\" \"d\"))",
        "(unquote (cat x \"e\"))",
        "(def s (cat) (string-append \"a\" \"b\"))",
        "(let ((cat (lambda (a b) 77))) (string-append \"a\" \"b\"))",
        "(def ok-act ()\n  (cat \"a\" \"b\"))"
      ), _no("(quasiquote (def foo"));
      const ok = (al_truthy(srcOk) ? astOk : null);
      return xarStReport("sol-5-compact-qq-bar", ok, (
        al_truthy(ok)
          ? "compact source & AST rewriters preserve quasiquote depth and decode |cat|/|\\c\\aT|/|CAT| binders"
          : ("src_ok=" + xarStMTf(srcOk) + " ast_ok=" + xarStMTf(astOk) + "\nSRC:\n" + outSrc + "\nAST:\n" + outAst)
      ));
    })())
  );
}

/**
 * Regression helper for Wave 2 adversarial findings (H1-H3, M4-M8): nested-module Erlang types,
 * colliding type params with Python `compile()`, `_`/arity-mismatch/built-in Erlang types, `!a` unique params, multiline `(fn () R)`, and Rust `Box<dyn Fn>`.
 */
/** @caps (!io !fs !exec) */
export function xarStWave2EdgeChecks(td: unknown): unknown {
  const src = ("(struct (ColBox a-b a_b) (x a-b) (y a_b))\n" + "(type (ColAlias a-b a_b) (pair a-b a_b))\n" + "(def (collide a-b a_b) ((x a-b) (y a_b)) -> (pair a-b a_b) (cons x y))\n" + "(def (take-uniq a) ((x !a)) -> !a x)\n" + "(def higher ((f (fn ((fn (i64) i64)) i64))) -> i64 (f (lambda (n) n)))\n" + "(type LongThunk (fn () (map str (map str (map str (map str (pair i64 str)))))))\n" + "(module Outer (module Inner (type DeepAlias i64)))\n" + "(type (UnderTp _) i64)\n" + "(type (UnderUse _) _)\n" + "(type (ExtraList a b) (list a b))\n" + "(type (ExtraPair a b c) (pair a b c))\n" + "(type (ExtraStruct a b) (struct a b))\n" + "(type (BadHead a) ((i64 a) i64))\n" + "(type (ImpFn a b) (fn (a . b) i64))\n" + "(module ValOnly (export foo) (def foo ((x i64)) -> i64 x))\n" + "(import ValOnly)\n" + "(type foo i64)\n" + "(type bar foo)\n" + "(type node i64)\n" + "(type (list a) a)\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return [null, tail(pres)];
  } else {
    const forms = tail(pres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cmpAst(_cmp)), (() => {
      const pyp = xarPathJoin(td, "w2_edge.py");
      const jsp = xarPathJoin(td, "w2_edge.js");
      const gp = xarPathJoin(td, "w2_edge.go");
      const ep = xarPathJoin(td, "alien_mod.erl");
      writeFile(pyp, py);
      writeFile(jsp, js);
      writeFile(gp, goOut);
      writeFile(ep, erlOut);
      const [jsOk, jsErr] = xarValidateJs(jsp);
      const [goOk, goErr] = xarValidateGo(gp);
      const [erlcOk, erlcErr] = xarValidateErl(ep, td);
      const pyb = xarWhichCached("python3", td);
      const pycRes = (
        al_equal(pyb, "")
          ? (() => {
            xarSkip("python3", "wave2-edge python compile", (td + "/x"));
            return [0n, "", ""];
          })()
          : sysExec([pyb, "-c", "import sys; compile(open(sys.argv[1]).read(), sys.argv[1], 'exec')", pyp], "")
      );
      const pyOk = al_bool((head(pycRes) === 0n));
      const pyErr = nth(2n, pycRes);
      xarSafeUnlink(pyp);
      xarSafeUnlink(jsp);
      xarSafeUnlink(gp);
      xarSafeUnlink(ep);
      xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
      const h2Ok = (
        al_truthy(xarHasAll(
          py,
          "AB = TypeVar(\"AB\")",
          "AB2 = TypeVar(\"AB2\")",
          "class ColBox(Generic[AB, AB2]):",
          "type ColAlias[AB, AB2] = tuple[AB, AB2]",
          "def collide[AB, AB2](x: AB, y: AB2) -> tuple[AB, AB2]:"
        ))
          ? (
            al_truthy(xarHasAll(
              ts,
              "export type ColAlias<AB, AB2> = [AB, AB2];",
              "export function collide<AB, AB2>(x: AB, y: AB2): [AB, AB2]"
            ))
              ? (
                al_truthy(xarHasAll(
                  rs,
                  "pub type ColAlias<AB, AB2> = (AB, AB2);",
                  "pub fn collide<AB, AB2>(x: AB, y: AB2) -> (AB, AB2)"
                ))
                  ? xarHasAll(
                    goOut,
                    "type ColAlias[AB any, AB2 any] = struct{ Head AB; Tail AB2 }",
                    "func collide[AB any, AB2 any](x AB, y AB2) struct{ Head AB; Tail AB2 }"
                  )
                  : null
              )
              : null
          )
          : null
      );
      const m4Ok = (
        al_truthy(xarStrContainsP(py, "def take_uniq[A](x: A) -> A:"))
          ? (
            al_truthy(xarStrContainsP(js, "@template A @param {A} x @unique x: !a, -> !a @returns {A}"))
              ? (
                al_truthy(xarStrContainsP(ts, "export function takeUniq<A>(x: A): A"))
                  ? (
                    al_truthy(xarStrContainsP(rs, "pub fn take_uniq<A>(x: A) -> A"))
                      ? (
                        al_truthy(xarStrContainsP(goOut, "func takeUniq[A any](x A) A"))
                          ? xarStrContainsP(erlOut, "-spec take_uniq(A) -> A.")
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
      const m6Ok = xarStMChk(cmpAst, _has("(fn ()"), _no("(fn nil"));
      const m8Ok = xarStrContainsP(rs, "pub fn higher(f: impl Fn(Box<dyn Fn(i64) -> i64>) -> i64) -> i64");
      const erlOk = (
        al_truthy(erlcOk)
          ? (
            (!(al_truthy(xarStrContainsP(erlcErr, "local redefinition of built-in type"))))
              ? xarStMChk(erlOut, _has(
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
                "%% -type list(A) :: A."
              ), _no("valonly__foo()", "node/0", "list/1"))
              : null
          )
          : null
      );
      const ok = (
        al_truthy(pyOk)
          ? (
            al_truthy(jsOk)
              ? (
                al_truthy(goOk)
                  ? (
                    al_truthy(erlOk)
                      ? (al_truthy(h2Ok) ? (al_truthy(m4Ok) ? (al_truthy(m6Ok) ? m8Ok : null) : null) : null)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      return [ok, (
        al_truthy(ok)
          ? ""
          : ("edge[py=" + xarOkstr(pyOk, pyErr) + " js=" + xarOkstr(jsOk, jsErr) + " go=" + xarOkstr(goOk, goErr) + " erlc=" + xarOkstr(erlcOk, erlcErr) + xarStMFlags("h2"(h2Ok), "m4"(m4Ok), "m6"(m6Ok), "m8"(m8Ok), "erl"(erlOk)) + "]")
      )];
    })());
  }
}

/**
 * Wave 2 typing parity: explicit fn type params, type aliases (concrete/generic/module-scoped/phantom),
 * and checked `(fn () R)` / `(fn (A B) R)` across all 7 targets with live python3, node, gofmt, and erlc.
 */
/** @caps (!io !fs !exec) */
export function xarStWave2Typing(td: unknown): unknown {
  const src = (";; Integer score alias.\n" + "(type Score i64)\n" + ";; String-to-i64 environment map.\n" + "(type Env (map str i64))\n" + "(type (Table v) (map str v))\n" + "(type Thunk (fn () i64))\n" + "(type (Mapper a b) (fn ((list a) (fn (a) b)) (list b)))\n" + "(type (Phantom v) i64)\n" + ";; Swap the two elements of a pair.\n" + "(def (swap a b) ((p (pair a b))) -> (pair b a)\n" + "  (cons (cdr p) (car p)))\n" + "(def- (id t) ((x t)) -> t\n" + "  (let (((y t) x)) y))\n" + "(defun (apply-fn a b) ((f (fn (a) b)) (x a)) -> b\n" + "  (f x))\n" + "(defun-local (const-fn a b) ((x a) (y b)) -> a\n" + "  x)\n" + "(def run-thunk ((f (fn () i64))) -> Score\n" + "  (f))\n" + "(def combine2 ((f (fn (i64 str) bool)) (n i64) (s str)) -> bool\n" + "  (f n s))\n" + "(def (map-head a b) ((xs (list a)) (f (fn (a) b))) -> (list b)\n" + "  (list (f (car xs))))\n" + "(def lookup-score ((e Env) (k str)) -> Score\n" + "  (map-get-or e k 0))\n" + "(def pvec-erl-ops ((p (pvec i64))) -> i64\n" + "  (if (pvecp p) (+ (pvec-len p) (pvec-ref p 0)) 0))\n" + "(module PolyMod\n" + "  (export mswap mid BoxTable)\n" + "  (type (BoxTable v) (map str v))\n" + "  ;; Module-scoped generic swap.\n" + "  (def (mswap a b) ((p (pair a b))) -> (pair b a)\n" + "    (cons (cdr p) (car p)))\n" + "  (def (mid a) ((x a)) -> a x))\n" + "(def use-mod ()\n" + "  (list (apply-fn (lambda (n) (+ n 1)) 41)\n" + "        (const-fn 7 \"ok\")\n" + "        (run-thunk (lambda () 99))\n" + "        (id 5)\n" + "        (PolyMod/mid 20)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("wave2-typing-all-langs", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cmpSrc(_cmpSrc), cmpAst(_cmp)), xarWithPyJsCheck(
      td,
      "w2ty",
      py,
      js,
      pySynOk,
      pySynErr,
      jsSynOk,
      jsSynErr,
      xarStMWithVal(td, (goFmtOk(goFmtErr, "w2_typing.go", goOut, "go"))(erlcOk(erlcErr, "alien_mod.erl", erlOut, "erl")), (() => {
        const pyb = xarWhichCached("python3", td);
        const nodeb = xarWhichCached("node", td);
        const pyWant = "[42, 7, 99, 5, 20]";
        const jsWant = "42,7,99,5,20";
        const pr = (
          al_equal(pyb, "")
            ? (() => {
              xarSkip("python3", "wave2-typing python", (td + "/x"));
              return [0n, pyWant, ""];
            })()
            : sysExec([pyb, "-"], (py + "\nprint(use_mod())\n"))
        );
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "wave2-typing node", (td + "/x"));
              return [0n, jsWant, ""];
            })()
            : sysExec([nodeb, "-"], (js + "\nconsole.log(useMod().map(String).join(','));\n"))
        );
        const pyRun = (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant));
        const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
        const pyChk = xarHasAll(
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
          "polymod__mid("
        );
        const jsChk = xarHasAll(
          js,
          "/** @typedef {bigint} Score */",
          "/** @typedef {ReadonlyMap<string, bigint>} Env */",
          "/** @template V @typedef {ReadonlyMap<string, V>} Table */",
          "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction swap(p)",
          "/** @template T @param {T} x @returns {T} */\nfunction id(x)",
          "/** @template V @typedef {ReadonlyMap<string, V>} Polymod__BoxTable */",
          "/** @template A, B @param {[A, B]} p @returns {[B, A]} */\nfunction polymod__mswap(p)"
        );
        const tsChk = xarHasAll(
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
          "export function mswap<A, B>(p: [A, B]): [B, A]"
        );
        const rsChk = xarHasAll(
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
          "pub fn mswap<A, B>(p: (A, B)) -> (B, A)"
        );
        const goChk = xarHasAll(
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
          "func polymod__mswap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A }"
        );
        const erlChk = xarHasAll(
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
          "al_at(P, 0)"
        );
        const cmpSrcOk = (
          (!(head(xarParseLisp(cmpSrc)) === null))
            ? xarStMChk(cmpSrc, _has(
              "(type Score i64)",
              "(type Env (map str i64))",
              "(type (Table v) (map str v))",
              "(type Thunk (fn () i64))",
              "(def (swap a b) ((p (pair a b))) -> (pair b a)",
              "(def- (id t) ((x t)) -> t",
              "(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b",
              "(def- (const-fn a b) ((x a) (y b)) -> a"
            ), _no("(defun ", "(defun-local "))
            : null
        );
        const cmpAstOk = (
          (!(head(xarParseLisp(cmpAst)) === null))
            ? xarStMChk(cmpAst, _has(
              "(type score i64)",
              "(type env (map str i64))",
              "(type (table v) (map str v))",
              "(type thunk (fn () i64))",
              "(def (swap a b)",
              "(def- (id t)",
              "(def (apply-fn a b)",
              "(def- (const-fn a b)"
            ), _no("(fn nil ", "(defun ", "(defun-local "))
            : null
        );
        const ok = (
          al_truthy(pySynOk)
            ? (
              al_truthy(jsSynOk)
                ? (
                  al_truthy(goFmtOk)
                    ? (
                      al_truthy(erlcOk)
                        ? (
                          al_truthy(pyRun)
                            ? (
                              al_truthy(jsRun)
                                ? (
                                  al_truthy(pyChk)
                                    ? (
                                      al_truthy(jsChk)
                                        ? (
                                          al_truthy(tsChk)
                                            ? (
                                              al_truthy(rsChk)
                                                ? (al_truthy(goChk) ? (al_truthy(erlChk) ? (al_truthy(cmpSrcOk) ? cmpAstOk : null) : null) : null)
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
            )
            : null
        );
        const [edgeOk, edgeErr] = xarStWave2EdgeChecks(td);
        const allOk = (al_truthy(ok) ? edgeOk : null);
        return xarStReport("wave2-typing-all-langs", allOk, (
          al_truthy(allOk)
            ? "fn type params, type aliases (concrete/generic/module/phantom/nested/edge), (fn () R)/(fn (A B) R) across py/js/ts/rust/go/erl/compact + python3/node/gofmt/erlc ok"
            : (xarStMOkstrs("py_syn"(pySynOk, pySynErr), "js_syn"(jsSynOk, jsSynErr), "gofmt"(goFmtOk, goFmtErr), "erlc"(erlcOk, erlcErr)) + " py_run=" + (al_truthy(pyRun) ? "t" : ("nil:" + xarTrim(head(tail(pr))) + "|" + xarTrim(nth(2n, pr)))) + " js_run=" + (al_truthy(jsRun) ? "t" : ("nil:" + xarTrim(head(tail(jr))) + "|" + xarTrim(nth(2n, jr)))) + xarStMFlags("py"(pyChk), "js"(jsChk), "ts"(tsChk), "rs"(rsChk), "go"(goChk), "erl"(erlChk), "cmp_src"(cmpSrcOk), "cmp_ast"(cmpAstOk)) + " " + edgeErr)
        ));
      })())
    ));
  }
}

/** Sol-1 + Rev-H1: CLI compact stdout must preserve EOF-only `#!` (exact bytes 23 21) on pipe, file, compound redirect, unlinked fd (0 files created), and socketpair. */
/** @caps (!io !fs !exec !try) */
export function xarStSol1ShebangEof(td: unknown): unknown {
  const selfR = xaTry(
    (() => {
      return sysReadlink("/proc/self/exe");
    })
  );
  const selfExe = (
    (al_eq(al_at(selfR, 0n), sym("ok")) &&
      stringp(al_at(selfR, 1n)) &&
      (al_len(al_at(selfR, 1n)) > 0n))
      ? al_at(selfR, 1n)
      : head(sysArgv())
  );
  const fSb = xarPathJoin(td, "shebang.aln");
  const fOut = xarPathJoin(td, "out.bin");
  const fCmp = xarPathJoin(td, "cmp.bin");
  const uDir = xarPathJoin(td, "u");
  const _w = writeFile(fSb, "#!");
  const _mu = sysMkdir(uDir);
  const rPipe = sysExec([selfExe, "--lang", "compact", "--file", fSb], "");
  const rFile = sysExec(
    ["/bin/sh", "-c", "\"$1\" --lang compact --file \"$2\" > \"$3\"", "_", selfExe, fSb, fOut],
    ""
  );
  const fileBytes = ((head(rFile) === 0n) ? readFile(fOut) : "");
  const rCmp = sysExec(
    [
      "/bin/sh",
      "-c",
      "(\"$1\" --lang compact --file \"$2\"; printf 'AFTER\\n') > \"$3\"",
      "_",
      selfExe,
      fSb,
      fCmp
    ],
    ""
  );
  const cmpBytes = ((head(rCmp) === 0n) ? readFile(fCmp) : "");
  const rUnlk = sysExec(
    [
      "/bin/sh",
      "-c",
      "exec 3<>\"$3/t\"; rm -f -- \"$3/t\"; \"$1\" --lang compact --file \"$2\" >&3 || exit 1; cat /proc/self/fd/3; exec 3>&-",
      "_",
      selfExe,
      fSb,
      uDir
    ],
    ""
  );
  const uEntries = sysReaddir(uDir);
  const rSock = sysExec(
    [
      "/bin/sh",
      "-c",
      "if command -v python3 >/dev/null 2>&1; then python3 -c 'import socket,subprocess,sys; a,b=socket.socketpair(); subprocess.run([sys.argv[1],\"--lang\",\"compact\",\"--file\",sys.argv[2]],stdout=b,check=True); b.close(); data=a.recv(64); a.close(); sys.exit(0 if data==b\"#!\" else 1)' \"$1\" \"$2\"; else exit 0; fi",
      "_",
      selfExe,
      fSb
    ],
    ""
  );
  const ok = (
    al_bool((head(rPipe) === 0n)) &&
    (
      al_equal(head(tail(rPipe)), "#!") &&
      (
        al_bool((head(rFile) === 0n)) &&
        (
          al_equal(fileBytes, "#!") &&
          (
            al_bool((head(rCmp) === 0n)) &&
            (
              al_equal(cmpBytes, "#!AFTER\n") &&
              (
                al_bool((head(rUnlk) === 0n)) &&
                (
                  al_equal(head(tail(rUnlk)), "#!") &&
                  (al_bool((uEntries === null)) && al_bool((head(rSock) === 0n)))
                )
              )
            )
          )
        )
      )
    )
  );
  return xarStReport("sol-1-shebang-eof-stdout", ok, (
    al_truthy(ok)
      ? "compact CLI stdout preserves exact EOF-only #! bytes (23 21) on pipe, file, compound redirect, unlinked fd, and socketpair"
      : ("pipe=" + formatSexp(head(tail(rPipe))) + " file=" + formatSexp(fileBytes) + " cmp=" + formatSexp(cmpBytes) + " unlk=" + formatSexp(head(tail(rUnlk))) + " u-ent=" + formatSexp(uEntries) + " sock-rc=" + al_str(head(rSock)))
  ));
}

/**
 * Regression check for N-23 (`defmacro` in Py/JS/TS/Rust), N-24 (TS hoisted ES `import` outside
 * `export namespace` with docblock preservation & dedup), and N-25 (Rust typed `let`/`let*` of `fn`).
 */
/** @caps (!io !fs !exec !try) */
export function xarStNeonN23N24N25(td: unknown): unknown {
  const srcMac = (";; Top-level addition macro.\n" + "(defmacro add-mac (a b) `(+ ,a ,b))\n" + ";; Module with macros.\n" + "(module m_mac\n" + "  (import result)\n" + "  (export try-it when-mac)\n" + "  ;; Captures thunk error.\n" + "  (defmacro try-it (thunk) `(from-try (xa-try ,thunk)))\n" + "  ;; Conditional sequence macro.\n" + "  (defmacro when-mac (c &rest body)\n" + "    (cond\n" + "      ((null body) `(if ,c nil nil))\n" + "      (t `(if ,c (progn ,@body) nil)))))\n");
  const srcMacRs = (";; Typed top-level macro.\n" + "(defmacro id-num ((x i64)) -> i64 x)\n" + "(module m_typed\n" + "  ;; Typed module macro.\n" + "  (defmacro inc-num ((x i64)) -> i64 (+ x 1)))\n");
  const srcTs = (";; First module doc.\n" + "(module mod_a\n" + "  (import result)\n" + "  (import exp.str :as s)\n" + "  (import exp.path :only (join))\n" + "  ;; Child doc after imports.\n" + "  (def fa ((x str)) -> str (join (s/trim x) \"a\")))\n" + ";; Second module doc.\n" + "(module mod_b\n" + "  (import exp.str :as s)\n" + "  (module inner_b\n" + "    (import exp.json :as j)\n" + "    (def fb ((x str)) -> str (j/encode (s/trim x)))))\n");
  const srcRsLet = ("(def fa ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let (((h (fn (i64) i64)) g)) h))\n" + "(def fb ((g (fn (i64) i64))) -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) g) ((k (fn (i64) i64)) h)) k))\n" + "(def fc () -> i64\n" + "  (let (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) (funcall h 41)))\n" + "(def fc-ret () -> (fn (i64) i64)\n" + "  (let* (((h (fn (i64) i64)) (lambda (x) (+ x 1)))) h))\n" + "(def fc-cap ((a i64)) -> i64\n" + "  (par-let (((h (fn (i64) i64)) (lambda (x) (+ x a)))) (funcall h 41)))\n" + "(type F1 (fn (i64) i64))\n" + "(def fc-ho ((cb F1)) -> i64\n" + "  (let (((h (fn ((fn (i64) i64) i64) i64)) (lambda (g x) (funcall g x))))\n" + "    (funcall h cb 41)))\n" + "(def fd1 ((xs (vec (fn (i64) i64)))) -> (vec (fn (i64) i64))\n" + "  (let (((ys (vec (fn (i64) i64))) xs)) ys))\n" + "(def fd2 ((xs (list (fn (i64) i64)))) -> (list (fn (i64) i64))\n" + "  (let* (((ys (list (fn (i64) i64))) xs)) ys))\n" + "(def fd3 ((p (pair (fn (i64) i64) i64))) -> (pair (fn (i64) i64) i64)\n" + "  (let* (((q (pair (fn (i64) i64) i64)) p)) q))\n");
  const pMac = xarParseLisp(srcMac);
  const pMrs = xarParseLisp(srcMacRs);
  const pTs = xarParseLisp(srcTs);
  const pLet = xarParseLisp(srcRsLet);
  if (((head(pMac) === null) ||
    (head(pMrs) === null) ||
    (head(pTs) === null) ||
    (head(pLet) === null))) {
    return xarStReport("neon-n23-n24-n25", null, "parse failure in regression test sources");
  } else {
    return xarStMRenderSrc(srcMac, tail(pMac), mPy("py")(mJs("js"), mTs("ts"), mRs("rust")), (() => {
      const mrsOut = xarStMRs(srcMacRs, tail(pMrs), "rust", null);
      const tsOut = xarStMRs(srcTs, tail(pTs), "ts", null);
      const letRs = xarStMRs(srcRsLet, tail(pLet), "rust", null);
      return xarWithPyJsCheck(
        td,
        "n23m",
        mPy,
        mJs,
        pyOk,
        pyErr,
        jsOk,
        jsErr,
        xarStMWithVal(td, (mtsOk(mtsErr, "n23_mac.ts", mTs, "ts"))(
          tsOk(tsErr, "n24_hoist.ts", tsOut, "ts"),
          mrsOk(mrsErr, "n23_typed_mac.rs", mrsOut, "rust"),
          lrsOk(lrsErr, "n25_let_fn.rs", letRs, "rust")
        ), (() => {
          const n23Chk = (
            (!(al_truthy(xarStrContainsP(mPy, "defmacro("))))
              ? (
                (!(al_truthy(xarStrContainsP(mJs, "defmacro("))))
                  ? (
                    (!(al_truthy(xarStrContainsP(mTs, "defmacro("))))
                      ? (
                        (!(al_truthy(xarStrContainsP(mRs, "defmacro("))))
                          ? (
                            al_truthy(xarHasAll(
                              mPy,
                              "# Top-level addition macro.\n# macro\ndef add_mac(a, b):",
                              "# macro\ndef m_mac__try_it(thunk):",
                              "# macro\ndef m_mac__when_mac(c, *body):"
                            ))
                              ? (
                                al_truthy(xarHasAll(
                                  mJs,
                                  "/** Top-level addition macro. */\n// macro\nfunction addMac(a, b)",
                                  "// macro\nfunction m_mac__whenMac(c, ...body)"
                                ))
                                  ? (
                                    al_truthy(xarHasAll(
                                      mTs,
                                      "import * as result from \"./result\";",
                                      "// macro\nexport function addMac(a: unknown, b: unknown): unknown",
                                      "  // macro\n  export function whenMac(c: unknown, ...body: readonly unknown[]): unknown"
                                    ))
                                      ? xarHasAll(
                                        mRs,
                                        "/// Top-level addition macro.\n// macro\npub fn add_mac(a: Val, b: Val) -> Val",
                                        "    /// Captures thunk error.\n    // macro\n    pub fn try_it(thunk: Val) -> Val",
                                        "    // macro\n    pub fn when_mac(c: Val, body: Val) -> Val"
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
          const impSPos = stringFind(tsOut, "import * as s from \"./exp/str\";", 0n);
          const impSDup = (
            (impSPos < 0n)
              ? -1n
              : stringFind(tsOut, "import * as s from \"./exp/str\";", al_wrap((impSPos + 1n)))
          );
          const nsAPos = stringFind(tsOut, "/** First module doc. */\nexport namespace mod_a", 0n);
          const impJPos = stringFind(tsOut, "import * as j from \"./exp/json\";", 0n);
          const nsBPos = stringFind(tsOut, "/** Second module doc. */\nexport namespace mod_b", 0n);
          const n24Chk = (
            (impSPos >= 0n)
              ? (
                (impSDup < 0n)
                  ? (
                    (nsAPos >= 0n)
                      ? (
                        (impSPos < nsAPos)
                          ? (
                            (impJPos >= 0n)
                              ? (
                                (nsBPos >= 0n)
                                  ? (
                                    (impJPos < nsBPos)
                                      ? xarStMChk(tsOut, _has(
                                        "import * as result from \"./result\";",
                                        "import { join } from \"./exp/path\";",
                                        "  /** Child doc after imports. */\n  export function fa("
                                      ), _no("  import "))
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
          const n25Chk = xarStMChk(letRs, _has(
            "let h = g;",
            "let k = h;",
            "let h = (|x: i64| -> i64 {",
            "let ys: Vec<Box<dyn Fn(i64) -> i64>> = xs;",
            "let q: (Box<dyn Fn(i64) -> i64>, i64) = p;"
          ), _no("let h: impl Fn", "let k: impl Fn"));
          const ok = (
            al_truthy(pyOk)
              ? (
                al_truthy(jsOk)
                  ? (
                    al_truthy(mtsOk)
                      ? (
                        al_truthy(tsOk)
                          ? (
                            al_truthy(mrsOk)
                              ? (al_truthy(lrsOk) ? (al_truthy(n23Chk) ? (al_truthy(n24Chk) ? n25Chk : null) : null) : null)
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
          return xarStReport("neon-n23-n24-n25", ok, (
            al_truthy(ok)
              ? "N-23 defmacro (Py/JS/TS/Rust), N-24 TS hoisted imports + dedup + docs, N-25 Rust let/let* fn bindings"
              : (xarStMOkstrs("py"(pyOk, pyErr), "js"(jsOk, jsErr), "mts"(mtsOk, mtsErr), "ts"(tsOk, tsErr), "mrs"(mrsOk, mrsErr), "lrs"(lrsOk, lrsErr)) + xarStMFlags("n23"(n23Chk), "n24"(n24Chk), "n25"(n25Chk)) + " errs=" + pyErr + "|" + jsErr + "|" + mtsErr + "|" + tsErr + "|" + mrsErr + "|" + lrsErr)
          ));
        })())
      );
    })());
  }
}

/**
 * Wave-T7 typing & effect parity: `(values ...)`, typed `bind`/`mv-let`, `(? T)` + narrowing,
 * typed `lambda`, effect-polymorphic `(def (f a b !e) ... !e)`, 3-arg `(fn ... eff)`, `(future T)`/bare `future`,
 * and `(tuple ...)` across all 7 targets with live python3, node, TS, gofmt, and erlc checks.
 */
/** @caps (!io !fs !exec) */
export function xarStT7TypesAllLangs(td: unknown): unknown {
  const src = ("(data (Option a) None (Some (val a)))\n" + "(type MaybeInt (? i64))\n" + "(type MaybeFn (? (fn (i64) i64)))\n" + "(type Triple (tuple i64 str bool))\n" + "(type Single (tuple i64))\n" + "(type IntFut (future i64))\n" + "(type AnyFut future)\n" + "(type PureThunk (fn () i64 ()))\n" + "(type IoCb (fn (i64) str !io))\n" + "(type RetOne (values i64))\n" + "(type RetTwo (values i64 str))\n" + "(type (EffAlias a !e) (fn (a) a !e))\n" + "(type LongFnEmptyEff (fn (VeryLongTypeNameOne VeryLongTypeNameTwo VeryLongTypeNameThree) VeryLongReturnTypeName ()))\n" + "(def !reset ((b i64)) -> i64 (+ b 1))\n" + "(def keep-bang-call ((!buf i64)) -> i64\n" + "  (!reset !buf)\n" + "  !buf)\n" + "(def single-val ((n i64)) -> (values i64)\n" + "  (values n))\n" + "(def empty-vals () -> (values)\n" + "  (values))\n" + "(def use-single-bind ((n i64)) -> i64\n" + "  (+ 1 (bind ((a i64)) (single-val n) a)))\n" + "(def maybe-inc ((x (? i64)) (xs (list (? i64)))) -> (? i64)\n" + "  (if (null x) nil (+ x 1)))\n" + "(def pair-vals ((n i64)) -> (values i64 str)\n" + "  (values (+ n 1) \"ok\"))\n" + "(def use-typed-bind ((n i64)) -> i64\n" + "  (bind ((a i64) (b str)) (pair-vals n)\n" + "    (mv-let ((c i64) d) (values a (len b))\n" + "      (+ c d))))\n" + "(def use-typed-lambda ((n i64)) -> i64\n" + "  (let ((add (lambda ((x i64) y) -> i64 (+ x y)))\n" + "        (inc (lambda ((z i64)) (+ z 1))))\n" + "    (funcall add (funcall inc n) 10)))\n" + "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e\n" + "  (match o\n" + "    (None None)\n" + "    ((Some v) (Some (funcall f v)))))\n" + "(def (with-io-eff a !e) ((f (fn (a) a (!io !e))) (x a)) -> a (!io !e)\n" + "  (funcall f x))\n" + "(def run-pure-cb ((f (fn () i64 ()))) -> i64 (!pure)\n" + "  (funcall f))\n" + "(def mk-triple () -> (tuple i64 str bool)\n" + "  #(1 \"hi\" t))\n" + "(def mk-single ((n i64)) -> (tuple i64)\n" + "  #(n))\n" + "(def fut-pass ((ft (future i64)) (raw future)) -> (future i64)\n" + "  (if (null raw) ft ft))\n" + "(def t7-demo () -> i64\n" + "  (let* ((a (use-typed-bind 10))\n" + "         (b (use-typed-lambda 5))\n" + "         (c (maybe-inc 3 nil))\n" + "         (d (run-pure-cb (lambda () -> i64 7)))\n" + "         (e (use-single-bind 2))\n" + "         (f (keep-bang-call 4)))\n" + "    (+ (+ (+ a b) (+ c d)) (+ e f))))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("t7-types-all-langs", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cmpSrc(_cmpSrc), cmpAst(_cmp)), xarWithPyJsCheck(
      td,
      "t7ty",
      py,
      js,
      pySynOk,
      pySynErr,
      jsSynOk,
      jsSynErr,
      xarStMWithVal(td, (tsOk(tsErr, "t7_typing.ts", ts, "ts"))(
        goOk(goErr, "t7_typing.go", goOut, "go"),
        erlOk(erlErr, "alien_mod.erl", erlOut, "erl")
      ), (() => {
        const pyb = xarWhichCached("python3", td);
        const nodeb = xarWhichCached("node", td);
        const pyWant = "47";
        const jsWant = "47";
        const pr = (
          al_equal(pyb, "")
            ? (() => {
              xarSkip("python3", "t7-types python", (td + "/x"));
              return [0n, pyWant, ""];
            })()
            : sysExec([pyb, "-"], (py + "\nprint(t7_demo())\n"))
        );
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "t7-types node", (td + "/x"));
              return [0n, jsWant, ""];
            })()
            : sysExec([nodeb, "-"], (js + "\nconsole.log(String(t7Demo()));\n"))
        );
        const pyAnySrc = "(def any-tup ((x tuple) (y (? any))) -> (? any) (if (null y) nil x))\n";
        const pyAnyP = xarParseLisp(pyAnySrc);
        const pyAnyOk = (
          ((head(pyAnyP) === null) || al_equal(pyb, ""))
            ? true
            : (() => {
              const pya = xarStMRs(pyAnySrc, tail(pyAnyP), "py", null);
              const rr = sysExec([pyb, "-"], (pya + "\nprint(any_tup((1,), 2))\n"));
              return (al_bool((head(rr) === 0n)) && al_equal(xarTrim(head(tail(rr))), "(1,)"));
            })()
        );
        const pyRun = (
          al_truthy(pyAnyOk)
            ? (al_bool((head(pr) === 0n)) && al_equal(xarTrim(head(tail(pr))), pyWant))
            : null
        );
        const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), jsWant));
        const pyChk = xarStMChk(py, _has(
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
          "def fut_pass(ft: Future[int], raw: Future[Any]) -> Future[int]:"
        ), _no("def option_map[A, B,", "# !caps: (!reset !buf)"));
        const jsChk = xarStMChk(js, _has(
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
          "function optionMap(o, f)"
        ), _no("@template A, B,", "@caps (!reset !buf)"));
        const tsChk = xarStMChk(ts, _has(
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
          "/** @caps (!io !e) */\nexport function withIoEff<A>(f: ((a0: A) => A), x: A): A"
        ), _no("optionMap<A, B,"));
        const rsChk = xarStMChk(rs, _has(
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
          "// !caps: (!io !e)\npub fn with_io_eff<A>(f: impl Fn(A) -> A, x: A) -> A"
        ), _no("option_map<A, B,"));
        const goChk = xarStMChk(goOut, _has(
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
          "// !caps: (!io !e)\nfunc withIoEff[A any](f func(A) A, x A) A"
        ), _no("optionMap[A any, B any,"));
        const erlChk = xarStMChk(erlOut, _has(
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
          "% !caps: (!io !e)\n% -spec with_io_eff(fun((A) -> A), A) -> A."
        ), _no("effalias(A,"));
        const cmpOk = (
          (!(head(xarParseLisp(cmpSrc)) === null))
            ? (
              (!(head(xarParseLisp(cmpAst)) === null))
                ? (
                  (!(al_truthy(xarStrContainsP(cmpAst, "verylongreturntypename\n      nil"))))
                    ? (
                      al_truthy(xarHasAll(
                        cmpSrc,
                        "(? i64)",
                        "(tuple i64 str bool)",
                        "(future i64)",
                        "(fn () i64 ())",
                        "(fn (a) b !e)",
                        "(def (option-map a b !e)",
                        "(lambda ((x i64) y) -> i64",
                        "(bind ((a i64) (b str))"
                      ))
                        ? xarHasAll(
                          cmpAst,
                          "(? i64)",
                          "(tuple i64 str bool)",
                          "(future i64)",
                          "(fn () i64 ())",
                          "(fn (a) b !e)",
                          "(def (option-map a b !e)",
                          "(lambda ((x i64) y) -> i64",
                          "(bind ((a i64) (b str))"
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
        const ok = (
          al_truthy(pySynOk)
            ? (
              al_truthy(jsSynOk)
                ? (
                  al_truthy(tsOk)
                    ? (
                      al_truthy(goOk)
                        ? (
                          al_truthy(erlOk)
                            ? (
                              al_truthy(pyRun)
                                ? (
                                  al_truthy(jsRun)
                                    ? (
                                      al_truthy(pyChk)
                                        ? (
                                          al_truthy(jsChk)
                                            ? (
                                              al_truthy(tsChk)
                                                ? (al_truthy(rsChk) ? (al_truthy(goChk) ? (al_truthy(erlChk) ? cmpOk : null) : null) : null)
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
            )
            : null
        );
        return xarStReport("t7-types-all-langs", ok, (
          al_truthy(ok)
            ? "all 7 targets + py/js run=47 + TS/gofmt/erlc + compact ok"
            : (xarStMOkstrs("py-syn"(pySynOk, pySynErr), "js-syn"(jsSynOk, jsSynErr), "ts"(tsOk, tsErr), "go"(goOk, goErr), "erl"(erlOk, erlErr)) + " py-run=" + (al_truthy(pyRun) ? "t" : ("nil(" + head(tail(pr)) + "|" + nth(2n, pr) + ")")) + " js-run=" + (al_truthy(jsRun) ? "t" : ("nil(" + head(tail(jr)) + "|" + nth(2n, jr) + ")")) + xarStMFlags("py"(pyChk), "js"(jsChk), "ts-c"(tsChk), "rs"(rsChk), "go-c"(goChk), "erl-c"(erlChk), "cmp"(cmpOk)))
        ));
      })())
    ));
  }
}

/** Compute the longest single line length in a rendered output string for readability checks. */
export function xarStMaxLineLenLoop(s: string, i: bigint, n: bigint, mx: bigint): bigint {
  if ((i >= n)) {
    return mx;
  } else {
    const nl = stringFind(s, "\n", i);
    const end = ((nl < 0n) ? n : nl);
    const ln = al_wrap((end - i));
    const mx2 = ((ln > mx) ? ln : mx);
    return xarStMaxLineLenLoop(s, al_wrap((end + 1n)), n, mx2);
  }
}

/** Verify multi-line formatting across Go, JS, TS, Python, Rust, and Erlang avoids giant single-line match/guard/list/and chains. */
/** @caps (!io !fs !exec) */
export function xarStReadableMultiline(td: unknown): unknown {
  const src = ("(data (Option a) (None) (Some (val a)))\n" + "(data Req (JitReq (reply-pid pid) (reply-port i64) (code list) (fn-name str) (payload map)) (Bye))\n" + "(def unwrap-pos ((opt (Option i64)) (fallback i64 (>= fallback 0))) -> (i64 (>= result 0))\n" + "  (match opt\n" + "    (None fallback)\n" + "    ((Some v) :when (> v 0) v)\n" + "    ((Some _) fallback)))\n" + "(def handle-req ((r Req)) -> i64\n" + "  (match r\n" + "    ((JitReq reply-pid reply-port code fn-name payload) :when (and (>= reply-port 1024) (<= reply-port 65535))\n" + "     reply-port)\n" + "    (Bye 0)))\n" + "(def big-struct (a b c d e f g h)\n" + "  (list 'summary (list 'alpha a 'beta b 'gamma c 'delta d) (list 'epsilon e 'zeta f 'eta g 'theta h)))\n" + "(def long-and (a b c d e f)\n" + "  (and (numberp a) (> a 0) (numberp b) (> b 0) (numberp c) (> c 0) (numberp d) (> d 0) (numberp e) (numberp f)))\n" + "(def bad-subpat ((opt (Option any))) -> i64\n" + "  (match opt ((Some (cons 1)) 5) (_ 0)))\n" + "(def long-py-guard ((opt (Option i64)) (a i64) (b i64) (c i64) (d i64)) -> i64\n" + "  (match opt ((Some v) :when (and (> v 0) (> a 0) (> b 0) (> c 0) (> d 0) (< v 100) (< a 100) (< b 100) (< c 100)) v) (_ -1)))\n");
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("readable-multiline", null, tail(pres));
  } else {
    const forms = tail(pres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), go("go"), er("erl")), xarWithPyJsCheck(
      td,
      "ml",
      py,
      js,
      pyOk,
      pyErr,
      jsOk,
      jsErr,
      (() => {
        const [goOk, goErr] = xarStGoCheckOne(td, "ml", go);
        return xarStMWithVal(td, (erOk(erErr, "alien_mod.erl", er, "erl"))(), (() => {
          const mxPy = xarStMaxLineLenLoop(py, 0n, al_len(py), 0n);
          const mxJs = xarStMaxLineLenLoop(js, 0n, al_len(js), 0n);
          const mxTs = xarStMaxLineLenLoop(ts, 0n, al_len(ts), 0n);
          const mxRs = xarStMaxLineLenLoop(rs, 0n, al_len(rs), 0n);
          const mxGo = xarStMaxLineLenLoop(go, 0n, al_len(go), 0n);
          const mxEr = xarStMaxLineLenLoop(er, 0n, al_len(er), 0n);
          const goClean = xarStMChk(go, _has(
            "if __xar_v, ok := __xar_m.(Some[int64]); ok",
            "if __xar_v, ok := __xar_m.(JitReq); ok",
            "if _, ok := __xar_m.(Some[any]); ok {\n\t\tif false {"
          ), _no("func() bool { _, ok :=", "&& func("));
          const jsClean = xarStMChk(js, _has("const replyPid = __xar_m.replyPid;"), _no("&& ((replyPid"));
          const pyClean = (
            al_truthy(xarStrContainsP(py, "\n            (a > 0) and\n"))
              ? al_equal(xarWrapPyCond("(a) and\n(b)"), "(\n    (a) and\n    (b)\n)")
              : null
          );
          const lensOk = (
            al_bool((mxPy <= 125n)) &&
            (al_bool((mxRs <= 125n)) && (al_bool((mxGo <= 105n)) && al_bool((mxEr <= 175n))))
          );
          const ok = (
            al_truthy(pyOk)
              ? (
                al_truthy(jsOk)
                  ? (
                    al_truthy(goOk)
                      ? (
                        al_truthy(erOk)
                          ? (al_truthy(goClean) ? (al_truthy(jsClean) ? (al_truthy(pyClean) ? lensOk : null) : null) : null)
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          );
          return xarStReport("readable-multiline", ok, ("py=" + al_str(mxPy) + " js=" + al_str(mxJs) + " ts=" + al_str(mxTs) + " rs=" + al_str(mxRs) + " go=" + al_str(mxGo) + " erl=" + al_str(mxEr) + " syn=" + xarOkstr(pyOk, pyErr) + "/" + xarOkstr(jsOk, jsErr) + "/" + xarOkstr(goOk, goErr) + "/" + xarOkstr(erOk, erErr) + " clean=" + xarStMTf(goClean) + "/" + xarStMTf(jsClean) + "/" + xarStMTf(pyClean)));
        })());
      })()
    ));
  }
}

/**
 * Verify improper `case` key lists raise a clean error (never uncaught `Expected pair`) across all 6
 * non-compact targets.
 */
/** @caps !try */
export function xarStR17ImproperCaseOk(forms: unknown, langs: unknown): unknown {
  if ((langs === null)) {
    return true;
  } else {
    const lg = head(langs);
    const tr = xaTry(
      (() => {
        return xarRenderProgram(forms, lg, null);
      })
    );
    if ((vecp(tr) &&
      al_eq(al_at(tr, 0n), sym("err")) &&
      al_truthy(xarStrContainsP(al_str(al_at(tr, 1n)), "proper list")))) {
      return xarStR17ImproperCaseOk(forms, tail(langs));
    } else {
      return null;
    }
  }
}

/** Validate an Erlang rendered string by writing it to `alien_mod.erl`, running `erlc`, and cleaning up. */
/** @caps (!io !fs !exec) */
export function xarStCheckErlStr(td: unknown, srcErl: unknown): unknown {
  return xarStMWithVal(td, (ok(err, "alien_mod.erl", srcErl, "erl"))(), [ok, err]);
}

/** Check R1..R9 renderer regressions across Py/JS/TS/Rust/Go/Erlang with live tool validation. */
/** @caps (!io !fs !exec !try) */
export function xarStNeonR1R9(td: unknown): unknown {
  const sR1 = "(def main () (let ((x 1)) x) (let ((x 2)) x))\n";
  const sR2 = "(defmacro m-qq (x) ``(+ ,,x 1))\n(defmacro m-bad-th () `(->>))\n(def main () 42)\n";
  const sR2Rs = "(newtype Score i64)\n(def main () 42)\n";
  const sR3 = ("(module adt.core\n" + "  (export Option None Some unwrap-or)\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  (def unwrap-or ((o (Option i64)) (d i64)) -> i64 (match o (None d) ((Some v) v))))\n" + "(import adt.core :as adt)\n" + "(def main () (adt/unwrap-or (adt/Some 7) 0))\n");
  const sR456 = ("(struct ri22b (p i64) (q i64))\n" + "(struct Pair2 (a-1 i64) (a1 i64))\n" + "(def f (x y) (match (list x y) ((list a b) :when (eq a (not b)) 1) (_ 0)))\n" + "(def main () (let ((p (make-pair2 10 20))) (list (f t nil) (ri22b-p (make-ri22b 42 7)) (pair2-a-1 p) (pair2-a1 p))))\n");
  const sR7 = "(def f (x) (match x (_ 2) (\"a\" 1)))\n(def main () (f \"a\"))\n";
  const sR8 = "(def main () (let ((v (f64-vec-from-list (list 1.5 2.5)))) (list (f64-vec-len v) (f64-vec-ref v 1))))\n";
  const sR9 = ("(def sum-all (a &rest xs) (cons a xs))\n" + "(defmacro m-var (&rest xs) `(list ,@xs))\n" + "(def main () (list (sum-all 1 2 3) (m-var 4 5 6)))\n");
  const p1 = xarParseLisp(sR1);
  const p2 = xarParseLisp(sR2);
  const p2r = xarParseLisp(sR2Rs);
  const p3 = xarParseLisp(sR3);
  const p456 = xarParseLisp(sR456);
  const p7 = xarParseLisp(sR7);
  const p8 = xarParseLisp(sR8);
  const p9 = xarParseLisp(sR9);
  if (((head(p1) === null) ||
    (head(p2) === null) ||
    (head(p2r) === null) ||
    (head(p3) === null) ||
    (head(p456) === null) ||
    (head(p7) === null) ||
    (head(p8) === null) ||
    (head(p9) === null))) {
    return [null, "parse error in r1-r9 fixtures"];
  } else {
    return xarStMRender(tail(p1), r1Js("js")(r1Ts("ts"), r1Go("go")), (() => {
      const r2Erl = xarStMR(tail(p2), "erl", null);
      const r2Rs = xarStMR(tail(p2r), "rust", null);
      const r2Go = xarStMR(tail(p2), "go", null);
      const r3Ts = xarStMRs(sR3, tail(p3), "ts", null);
      const r456Erl = xarStMRs(sR456, tail(p456), "erl", null);
      const r7Py = xarStMR(tail(p7), "py", null);
      return xarStMRender(tail(p8), r8Py("py")(r8Js("js"), r8Go("go"), r8Erl("erl")), xarStMRender(tail(p9), r9Py("py")(r9Go("go"), r9Erl("erl")), (() => {
        const fR1js = xarPathJoin(td, "r1.js");
        const fR1ts = xarPathJoin(td, "r1.ts");
        const fR1go = xarPathJoin(td, "r1.go");
        const fR3ts = xarPathJoin(td, "r3.ts");
        writeFile(fR1js, r1Js);
        writeFile(fR1ts, r1Ts);
        writeFile(fR1go, r1Go);
        writeFile(fR3ts, r3Ts);
        const [ok1j, e1j] = xarValidateJs(fR1js);
        const [ok1t, e1t] = xarValidateTs(fR1ts);
        const [ok1g, e1g] = xarValidateGo(fR1go);
        const [ok2e, e2e] = xarStCheckErlStr(td, r2Erl);
        const [ok3t, e3t] = xarValidateTs(fR3ts);
        const [ok456, e456] = xarStCheckErlStr(td, r456Erl);
        const [ok8e, e8e] = xarStCheckErlStr(td, r8Erl);
        const [ok9e, e9e] = xarStCheckErlStr(td, r9Erl);
        xarSafeUnlink(fR1js);
        xarSafeUnlink(fR1ts);
        xarSafeUnlink(fR1go);
        xarSafeUnlink(fR3ts);
        const ok7 = xarStRunPy(td, "r7 wildcard", r7Py, "print(main())", "2");
        const ok8p = xarStRunPy(td, "r8 f64-vec py", r8Py, "print(main())", "[2, 2.5]");
        const nodeb = xarWhichCached("node", td);
        const jr8 = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "r8 f64-vec js", (td + "/x"));
              return [0n, "2,2.5", ""];
            })()
            : sysExec([nodeb, "-"], (r8Js + "\nconsole.log(main().map(String).join(','));\n"))
        );
        const ok8j = (al_bool((head(jr8) === 0n)) && al_equal(xarTrim(head(tail(jr8))), "2,2.5"));
        const txtOk = (
          al_truthy(xarStrContainsP(r2Rs, "pub fn al_toplevel()"))
            ? (
              al_truthy(xarStrContainsP(r2Erl, "[quasiquote, ['+', [unquote, X], 1]]"))
                ? (
                  al_truthy(xarStrContainsP(r2Go, "alList(alSym(\"unquote\"), alUnquote(x))"))
                    ? (
                      al_truthy(xarStMChk(r3Ts, _has("adt.core.unwrapOr(adt.core.Some(7n), 0n)"), _no("import adt = adt.core;")))
                        ? (
                          al_truthy(xarStMChk(r456Erl, _has("make_pair2(A1, A1_1)"), _no("ri22b_p(X)")))
                            ? (
                              al_truthy(xarStrContainsP(r8Go, "alVecFromList("))
                                ? (
                                  al_truthy(xarHasAll(r9Py, "def sum_all(a, *xs):", "def m_var(*xs):"))
                                    ? (
                                      al_truthy(xarHasAll(r9Go, "func sumAll(a any, xs ...any) any", "func mVar(xs ...any) any"))
                                        ? xarHasAll(r9Erl, "sum_all(1, [2, 3])", "m_var([4, 5, 6])")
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
        const allOk = (
          al_truthy(ok1j)
            ? (
              al_truthy(ok1t)
                ? (
                  al_truthy(ok1g)
                    ? (
                      al_truthy(ok2e)
                        ? (
                          al_truthy(ok3t)
                            ? (
                              al_truthy(ok456)
                                ? (
                                  al_truthy(ok8e)
                                    ? (
                                      al_truthy(ok9e)
                                        ? (al_truthy(ok7) ? (al_truthy(ok8p) ? (al_truthy(ok8j) ? txtOk : null) : null) : null)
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
        return [allOk, (
          al_truthy(allOk)
            ? ""
            : ("r1-r9[1j=" + xarOkstr(ok1j, e1j) + " 1t=" + xarOkstr(ok1t, e1t) + " 1g=" + xarOkstr(ok1g, e1g) + " 2e=" + xarOkstr(ok2e, e2e) + " 3t=" + xarOkstr(ok3t, e3t) + " 456=" + xarOkstr(ok456, e456) + " 8e=" + xarOkstr(ok8e, e8e) + " 9e=" + xarOkstr(ok9e, e9e) + xarStMFlags("7"(ok7), "8p"(ok8p), "8j"(ok8j), "txt"(txtOk)) + "]")
        )];
      })()));
    })());
  }
}

/**
 * Compile and execute an Erlang rendered module via `erlc` + `erl -noshell`, checking output equals
 * `want` (reporting `[SKIP]` when `erlc` or `erl` is absent).
 */
/** @caps (!io !fs !exec) */
export function xarStRunErl(td: unknown, label: unknown, srcErl: unknown, evalExpr: unknown, want: unknown): unknown {
  const erlc = xarWhichCached("erlc", td);
  const erl = xarWhich("erl");
  if (al_equal(erlc, "")) {
    xarSkip("erlc", label, (td + "/x"));
    return true;
  } else if (al_equal(erl, "")) {
    xarSkip("erl", label, (td + "/x"));
    return true;
  } else {
    const ep = xarPathJoin(td, "alien_mod.erl");
    writeFile(ep, srcErl);
    const cr = sysExec([erlc, "-o", td, ep], "");
    xarSafeUnlink(ep);
    if ((!(head(cr) === 0n))) {
      xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
      return null;
    } else {
      const rr = sysExec(
        [erl, "-noshell", "-pa", td, "-eval", ("io:format(\"~p~n\", [" + evalExpr + "]), halt(0).")],
        ""
      );
      xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
      return (al_bool((head(rr) === 0n)) && al_equal(xarTrim(head(tail(rr))), want));
    }
  }
}

/** Build a repeated ASCII string of length `n` for testing >255-byte Erlang atom truncation. */
export function xarStRepeatA(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else {
    return xarStRepeatA(al_wrap((n - 1n)), cons("a", acc));
  }
}

/** Check R10..R17 renderer regressions across Py/JS/TS/Go/Erlang/compact with live tool validation. */
/** @caps (!io !fs !exec !try) */
export function xarStNeonR10R17(td: unknown): unknown {
  const longNm = xarStRepeatA(300n, null);
  const hugeInt = "179769313486231580793728971405303415079934132710037826936173778980444968292764750946649017977587207096330286416692887910946555547851940402630657488671505820681908902000708383676273854845817711531764475730270069855571366959622842914819860834936475292719074168444365510704342711559699508093042880177904174497792";
  const sR10 = ("(def " + longNm + " (x) x)\n" + "(def main () (list (f64 " + hugeInt + ") (f64 -" + hugeInt + ") (" + longNm + " 1)))\n");
  const sR11 = "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) (+ x 1))))\n";
  const sR12Py = (";; doc" + bytesByte(0n) + "nul\n(def main () 42)\n");
  const sR12Erl = (";; bad " + bytesByte(255n) + bytesByte(254n) + bytesByte(0n) + "\n(def main () 42)\n");
  const sR13 = "(data (GBox a) (GBox (v a)))\n(def unwrap ((g (GBox i64))) -> i64 (match g ((GBox x) x)))\n(def main () (unwrap (GBox 9)))\n";
  const sR14 = "(def id-any ((x any)) -> any x)\n(def id-pid ((p pid)) -> pid p)\n(def main () (list (f64/ 1.0 0.0) (id-any 7)))\n";
  const sR15 = "(def f (x) (match x ('(1 2) \"list\") ('#(3 4) \"vec\") (_ \"miss\")))\n(def main () (list (f '(1 2)) (f '#(3 4)) (f '(1 3))))\n";
  const sR16 = "(def mk (t) (cons 1 t))\n(def main () (list (fxshl 1 64) (fxshr 16 66) (match (mk nil) ((list a) a) (_ -1))))\n";
  const sR17Cmp = "(defun f (x) (string-append x \"!\"))\n";
  const sR17Bad = "(def main () (case 1 ((1 . 2) 3)))\n";
  const p10 = xarParseLisp(sR10);
  const p11 = xarParseLisp(sR11);
  const p12p = xarParseLisp(sR12Py);
  const p12e = xarParseLisp(sR12Erl);
  const p13 = xarParseLisp(sR13);
  const p14 = xarParseLisp(sR14);
  const p15 = xarParseLisp(sR15);
  const p16 = xarParseLisp(sR16);
  const p17c = xarParseLisp(sR17Cmp);
  const p17b = xarParseLisp(sR17Bad);
  if (((head(p10) === null) ||
    (head(p11) === null) ||
    (head(p12p) === null) ||
    (head(p12e) === null) ||
    (head(p13) === null) ||
    (head(p14) === null) ||
    (head(p15) === null) ||
    (head(p16) === null) ||
    (head(p17c) === null) ||
    (head(p17b) === null))) {
    return [null, "parse error in r10-r17 fixtures"];
  } else {
    const r10Erl = xarStMR(tail(p10), "erl", null);
    const r11Go = xarStMRgo(sR11, tail(p11), null);
    const r12Py = xarStMRs(sR12Py, tail(p12p), "py", null);
    const r12Erl = xarStMRs(sR12Erl, tail(p12e), "erl", null);
    return xarStMRenderSrc(sR13, tail(p13), r13Py("py")(r13Go(_go)), (() => {
      const r14Py = xarStMR(tail(p14), "py", null);
      const r15Js = xarStMR(tail(p15), "js", null);
      return xarStMRender(tail(p16), r16Go("go")(r16Erl("erl")), (() => {
        const r17Out = xarStMRcmpSrc(sR17Cmp, tail(p17c), mapPut(new Map(), "annotate", true));
        const f11 = xarPathJoin(td, "r11.go");
        const f12p = xarPathJoin(td, "r12.py");
        const f13g = xarPathJoin(td, "r13.go");
        const f16g = xarPathJoin(td, "r16.go");
        writeFile(f11, r11Go);
        writeFile(f12p, r12Py);
        writeFile(f13g, r13Go);
        writeFile(f16g, r16Go);
        const [ok10, e10] = xarStCheckErlStr(td, r10Erl);
        const [ok11, e11] = xarValidateGo(f11);
        const [ok12p, e12p] = xarValidatePy(f12p);
        const [ok12e, e12e] = xarStCheckErlStr(td, r12Erl);
        const [ok13g, e13g] = xarValidateGo(f13g);
        const [ok16g, e16g] = xarValidateGo(f16g);
        const [ok16e, e16e] = xarStCheckErlStr(td, r16Erl);
        xarSafeUnlink(f11);
        xarSafeUnlink(f12p);
        xarSafeUnlink(f13g);
        xarSafeUnlink(f16g);
        const ok10r = xarStRunErl(td, "r10 erl huge f64", r10Erl, "alien_mod:main()", "[al_inf,al_neg_inf,1]");
        const ok13p = xarStRunPy(td, "r13 py gbox", r13Py, "print(main())", "9");
        const ok14p = xarStRunPy(td, "r14 py f64div", r14Py, "print(main())", "[inf, 7]");
        const nodeb = xarWhichCached("node", td);
        const jr15 = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "r15 js quote match", (td + "/x"));
              return [0n, "list,vec,miss", ""];
            })()
            : sysExec([nodeb, "-"], (r15Js + "\nconsole.log(main().join(','));\n"))
        );
        const ok15j = (al_bool((head(jr15) === 0n)) && al_equal(xarTrim(head(tail(jr15))), "list,vec,miss"));
        const ok17b = xarStR17ImproperCaseOk(tail(p17b), ["py", "js", "ts", "rust", "go", "erl"]);
        const txtOk = (
          al_truthy(xarHasAll(r10Erl, "al_f64(", "error:badarg ->", "_h"))
            ? (
              al_truthy(xarHasAll(
                r11Go,
                "if __xar_v, ok := __xar_m.(Va); ok",
                "if __xar_v, ok := __xar_m.(Vb); ok",
                "x := __xar_v.V"
              ))
                ? (
                  (bytesFindByte(r12Py, 0n, 0n) < 0n)
                    ? (
                      (!(al_truthy(xarStrContainsP(r13Py, "GBox = GBox[A]"))))
                        ? (
                          al_truthy(xarStMChk(r13Go, _has("GBox[int64]{V: 9}"), _no("type GBox[A any] interface")))
                            ? (
                              al_truthy(xarHasAll(r14Py, "from __future__ import annotations", "al_div(1.0, 0.0)"))
                                ? (
                                  al_truthy(xarStrContainsP(r15Js, "al_equal("))
                                    ? (
                                      al_truthy(xarStrContainsP(r16Go, "alShl(1, 64)"))
                                        ? (
                                          al_truthy(xarHasAll(r16Erl, "(64 band 63)", "al_cons(1, T)"))
                                            ? xarHasAll(r17Out, "; Alien: (defun f (x)", "(def f (x) (cat x \"!\"))")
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
        const allOk = (
          al_truthy(ok10)
            ? (
              al_truthy(ok10r)
                ? (
                  al_truthy(ok11)
                    ? (
                      al_truthy(ok12p)
                        ? (
                          al_truthy(ok12e)
                            ? (
                              al_truthy(ok13g)
                                ? (
                                  al_truthy(ok16g)
                                    ? (
                                      al_truthy(ok16e)
                                        ? (
                                          al_truthy(ok13p)
                                            ? (al_truthy(ok14p) ? (al_truthy(ok15j) ? (al_truthy(ok17b) ? txtOk : null) : null) : null)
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
        return [allOk, (
          al_truthy(allOk)
            ? ""
            : ("r10-r17[10=" + xarOkstr(ok10, e10) + " 10r=" + xarStMTf(ok10r) + " 11=" + xarOkstr(ok11, e11) + " 12p=" + xarOkstr(ok12p, e12p) + " 12e=" + xarOkstr(ok12e, e12e) + " 13g=" + xarOkstr(ok13g, e13g) + " 16g=" + xarOkstr(ok16g, e16g) + " 16e=" + xarOkstr(ok16e, e16e) + xarStMFlags("13p"(ok13p), "14p"(ok14p), "15j"(ok15j), "17b"(ok17b), "txt"(txtOk)) + "]")
        )];
      })());
    })());
  }
}

/** Regression suite covering all 17 renderer audit findings (R1 through R17) across Py/JS/TS/Rust/Go/Erlang/compact. */
/** @caps (!io !fs !exec !try) */
export function xarStNeonR1R17(td: unknown): unknown {
  const [ok1, err1] = xarStNeonR1R9(td);
  const [ok2, err2] = xarStNeonR10R17(td);
  const ok = (al_truthy(ok1) ? ok2 : null);
  return xarStReport("neon-r1-r17", ok, (
    al_truthy(ok)
      ? "R1-R17 block scoping, qq/macros/rust-top, TS ns-alias, Erl guards/structs/atoms/f64/cons, Py wild/f64/ann, f64-vec, &rest, Go or-binds/GBox, NUL/UTF-8, JS quote-match, shift mask, compact --annotate & case error ok"
      : (err1 + " " + err2)
  ));
}

/** Repeat a single-byte string `ch` `n` times for constructing long/non-UTF-8 Erlang atom fixtures. */
export function xarStRepeatByte(ch: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else {
    return xarStRepeatByte(ch, al_wrap((n - 1n)), cons(ch, acc));
  }
}

/**
 * Verify adversarial review findings H1..H6 (bound `t`, TS tags/imports, multi-variant ADTs, Erlang
 * struct raw-field helpers and non-UTF-8 atom cap, Rust `||` -> `_wild`).
 */
/** @caps (!io !fs !exec !try) */
export function xarStNeonAdvH1H6(td: unknown): unknown {
  const sH1 = ("(def f1 (t) (if t 1 2))\n" + "(def f2 (t) (list (and t 99) (or t 99) (not t)))\n" + "(def f3 (t) (cond (nil 1) (t 2)))\n" + "(def f4 (t) (match t (x :when t 1) (_ 0)))\n" + "(def main () (list (f1 nil) (f1 0) (f1 5) (f2 nil) (f2 0) (f2 5) (f3 nil) (f3 5) (f4 nil) (f4 5)))\n");
  const sH2a = ("(module a.b (export Option None Some) (data (Option u) (None) (Some (val u))))\n" + "(import a.b :as a)\n" + "(def use-opt ((o (a/Option i64))) -> i64 (match o (a/None 0) ((a/Some v) v)))\n" + "(def main () (list (use-opt (a/Some 7)) (use-opt (a/None))))\n");
  const sH2b = "(module a.b (export f) (def f () 1))\n(import ext.pkg :as a)\n(def main () (+ (a.b/f) (a/g)))\n";
  const sH2c = "(module m1 (import ext.foo :as s) (def f () (s/a)))\n(module m2 (import ext.bar :as s) (def g () (s/b)))\n";
  const sH3 = ("(data (GBox a) (GBox (v a)) (GEmpty))\n" + "(data Box (Box (v i64)) (Empty))\n" + "(def ug ((g (GBox i64))) -> i64 (match g ((GBox x) x) (GEmpty 0)))\n" + "(def ub ((b Box)) -> i64 (match b ((Box x) x) (Empty 0)))\n" + "(def main () (list (list (ug (GBox 9)) (ug (GEmpty))) (list (ub (Box 9)) (ub (Empty)))))\n");
  const longS = xarStRepeatByte("a", 260n, null);
  const sH4 = ("(struct Pair3 (a-1 i64) (a1 i64) (a_1 i64))\n" + "(struct " + longS + "rec (" + longS + "fld i64))\n" + "(def main () (let ((v (make-pair3 1 2 3)) (w (make-" + longS + "rec 7)))" + " (list (pair3-a-1 v) (pair3-a1 v) (pair3-a_1 v) (" + longS + "rec-" + longS + "fld w))))\n");
  const sH5 = ("(def main () '|" + xarStRepeatByte(bytesByte(255n), 130n, null) + "|)\n");
  const sH6 = "(def || (x) (+ x 4))\n(def main () (|| 0))\n";
  const ph1 = xarParseLisp(sH1);
  const ph2a = xarParseLisp(sH2a);
  const ph2b = xarParseLisp(sH2b);
  const ph2c = xarParseLisp(sH2c);
  const ph3 = xarParseLisp(sH3);
  const ph4 = xarParseLisp(sH4);
  const ph5 = xarParseLisp(sH5);
  const ph6 = xarParseLisp(sH6);
  if (((head(ph1) === null) ||
    (head(ph2a) === null) ||
    (head(ph2b) === null) ||
    (head(ph2c) === null) ||
    (head(ph3) === null) ||
    (head(ph4) === null) ||
    (head(ph5) === null) ||
    (head(ph6) === null))) {
    return [null, "parse error in adv h1-h6"];
  } else {
    return xarStMRender(tail(ph1), h1Py("py")(h1Js("js"), h1Go("go"), h1Erl("erl")), (() => {
      const h2aTs = xarStMRs(sH2a, tail(ph2a), "ts", null);
      const h2bTs = xarStMRs(sH2b, tail(ph2b), "ts", null);
      const h2cTs = xarStMRs(sH2c, tail(ph2c), "ts", null);
      return xarStMRenderSrc(sH3, tail(ph3), h3Py("py")(h3Go(_go)), (() => {
        const h4Erl = xarStMR(tail(ph4), "erl", null);
        const h5Erl = xarStMR(tail(ph5), "erl", null);
        const h6Rs = xarStMR(tail(ph6), "rust", null);
        const fH1j = xarPathJoin(td, "h1.js");
        const fH2a = xarPathJoin(td, "h2a.ts");
        const fH2b = xarPathJoin(td, "h2b.ts");
        const fH2c = xarPathJoin(td, "h2c.ts");
        const fH3g = xarPathJoin(td, "h3.go");
        writeFile(fH1j, h1Js);
        writeFile(fH2a, h2aTs);
        writeFile(fH2b, h2bTs);
        writeFile(fH2c, h2cTs);
        writeFile(fH3g, h3Go);
        const [ok1j, e1j] = xarValidateJs(fH1j);
        const [ok1e, e1e] = xarStCheckErlStr(td, h1Erl);
        const [ok2a, e2a] = xarValidateTs(fH2a);
        const [ok2b, e2b] = xarValidateTs(fH2b);
        const [ok2c, e2c] = xarValidateTs(fH2c);
        const [ok3g, e3g] = xarValidateGo(fH3g);
        const [ok4e, e4e] = xarStCheckErlStr(td, h4Erl);
        const [ok5e, e5e] = xarStCheckErlStr(td, h5Erl);
        xarSafeUnlink(fH1j);
        xarSafeUnlink(fH2a);
        xarSafeUnlink(fH2b);
        xarSafeUnlink(fH2c);
        xarSafeUnlink(fH3g);
        const ok1p = xarStRunPy(td, "h1 bound t py", h1Py, "print(main())", "[2, 1, 1, [None, 99, True], [99, 0, None], [99, 5, None], None, 2, 0, 1]");
        const ok3p = xarStRunPy(td, "h3 multi-variant py", h3Py, "print(main())", "[[9, 0], [9, 0]]");
        const txtOk = (
          al_truthy(xarHasAll(h1Go, "alTruthy(t)", "alAnd(t,", "alOr(t,"))
            ? (
              al_truthy(xarHasAll(h1Erl, "al_truthy(T)", "when ((T =/= nil) andalso (T =/= false))"))
                ? (
                  al_truthy(xarStMChk(h2aTs, _has("tag === \"None\"", "tag === \"Some\""), _no("tag === \"a.b.")))
                    ? (
                      al_truthy(xarHasAll(h2bTs, "import * as a_2 from \"./ext/pkg\";", "a_2.g()"))
                        ? (
                          al_truthy(xarHasAll(
                            h2cTs,
                            "import * as s from \"./ext/foo\";",
                            "import * as s_2 from \"./ext/bar\";",
                            "s_2.b()"
                          ))
                            ? (
                              al_truthy(xarHasAll(
                                h3Go,
                                "type GBoxVariant[A any] struct",
                                "GBoxVariant[int64]{V: 9}",
                                "GEmpty[int64]{}",
                                "type BoxVariant struct",
                                "BoxVariant{V: 9}"
                              ))
                                ? (
                                  al_truthy(xarHasAll(h4Erl, "pair3_a_1(#pair3{a_1 = Val})", "pair3_a_1_2(#pair3{a_1_2 = Val})"))
                                    ? xarStMChk(h6Rs, _has("pub fn _wild(", "_wild(0)"), _no("pub fn _("))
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
        const allOk = (
          al_truthy(ok1j)
            ? (
              al_truthy(ok1e)
                ? (
                  al_truthy(ok2a)
                    ? (
                      al_truthy(ok2b)
                        ? (
                          al_truthy(ok2c)
                            ? (
                              al_truthy(ok3g)
                                ? (
                                  al_truthy(ok4e)
                                    ? (al_truthy(ok5e) ? (al_truthy(ok1p) ? (al_truthy(ok3p) ? txtOk : null) : null) : null)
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
        return [allOk, (
          al_truthy(allOk)
            ? ""
            : ("h1-h6[1j=" + xarOkstr(ok1j, e1j) + " 1e=" + xarOkstr(ok1e, e1e) + " 2a=" + xarOkstr(ok2a, e2a) + " 2b=" + xarOkstr(ok2b, e2b) + " 2c=" + xarOkstr(ok2c, e2c) + " 3g=" + xarOkstr(ok3g, e3g) + " 4e=" + xarOkstr(ok4e, e4e) + " 5e=" + xarOkstr(ok5e, e5e) + xarStMFlags("1p"(ok1p), "3p"(ok3p), "txt"(txtOk)) + "]")
        )];
      })());
    })());
  }
}

/**
 * Verify adversarial review findings M1..M4 and L1..L2 (top/mod JS/TS let blocks, Python int f64/,
 * Go negative/63 shift helpers, Go typed guard IIFE, Go vec-sum, Python param-only annotations).
 */
/** @caps (!io !fs !exec !try) */
export function xarStNeonAdvM1L2(td: unknown): unknown {
  const sM1 = "(let ((a 1)) a)\n(let ((a 2)) a)\n(module foo (let ((a 1)) a) (let ((a 2)) a))\n(def main () 0)\n";
  const sM2 = "(def main () (list (f64/ 7 2) (f64/ 1 0) (f64/ -1 0) (f64/ 0 0)))\n";
  const sM3 = "(def main () (list (fxshl 1 -1) (fxshl 1 63) (fxshl 1 64) (fxshr -16 -62)))\n";
  const sM4 = "(data Box (Va (v i64)) (Vb (v i64)))\n(def unwrap ((b Box)) -> i64 (match b ((or (Va x) (Vb x)) :when (> x 0) (+ x 1)) (_ 0)))\n";
  const sL1 = "(def main () (list (f64-vec-sum (f64-vec-from-list (list 1.5 2.5))) (i64-vec-sum (i64-vec-from-list (list 3 4)))))\n";
  const sL2 = "(def f ((x Foo)) x)\n(def main () (f 7))\n";
  const pm1 = xarParseLisp(sM1);
  const pm2 = xarParseLisp(sM2);
  const pm3 = xarParseLisp(sM3);
  const pm4 = xarParseLisp(sM4);
  const pl1 = xarParseLisp(sL1);
  const pl2 = xarParseLisp(sL2);
  if (((head(pm1) === null) ||
    (head(pm2) === null) ||
    (head(pm3) === null) ||
    (head(pm4) === null) ||
    (head(pl1) === null) ||
    (head(pl2) === null))) {
    return [null, "parse error in adv m1-l2"];
  } else {
    return xarStMRender(tail(pm1), m1Js("js")(m1Ts("ts")), (() => {
      const m2Py = xarStMR(tail(pm2), "py", null);
      const m3Go = xarStMR(tail(pm3), "go", null);
      const m4Go = xarStMRgo(sM4, tail(pm4), null);
      const l1Go = xarStMR(tail(pl1), "go", null);
      const l2Py = xarStMR(tail(pl2), "py", null);
      return xarStMWithVal(td, (ok1j(e1j, "m1.js", m1Js, "js"))(
        ok1t(e1t, "m1.ts", m1Ts, "ts"),
        ok3g(e3g, "m3.go", m3Go, "go"),
        ok4g(e4g, "m4.go", m4Go, "go"),
        okl1(el1, "l1.go", l1Go, "go")
      ), (() => {
        const okm2 = xarStRunPy(td, "m2 py int f64/", m2Py, "r = main(); print(r[0], r[1], r[2], r[3] != r[3])", "3.5 inf -inf True");
        const okl2 = xarStRunPy(td, "l2 py param ann", l2Py, "print(main())", "7");
        const txtOk = (
          al_truthy(xarHasAll(m3Go, "alShl(1, -1)", "alShl(1, 63)", "alShr(-16, -62)"))
            ? (
              al_truthy(xarHasAll(
                m4Go,
                "func() bool { x := __xar_m.(Va).V; _ = x; return (x > 0) }()",
                "func() bool { x := __xar_m.(Vb).V; _ = x; return (x > 0) }()"
              ))
                ? (
                  al_truthy(xarStrContainsP(l1Go, "alVecSum("))
                    ? xarStrContainsP(l2Py, "from __future__ import annotations")
                    : null
                )
                : null
            )
            : null
        );
        const allOk = (
          al_truthy(ok1j)
            ? (
              al_truthy(ok1t)
                ? (
                  al_truthy(ok3g)
                    ? (
                      al_truthy(ok4g)
                        ? (al_truthy(okl1) ? (al_truthy(okm2) ? (al_truthy(okl2) ? txtOk : null) : null) : null)
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
        return [allOk, (
          al_truthy(allOk)
            ? ""
            : ("m1-l2[1j=" + xarOkstr(ok1j, e1j) + " 1t=" + xarOkstr(ok1t, e1t) + " 3g=" + xarOkstr(ok3g, e3g) + " 4g=" + xarOkstr(ok4g, e4g) + " l1=" + xarOkstr(okl1, el1) + xarStMFlags("m2"(okm2), "l2"(okl2), "txt"(txtOk)) + "]")
        )];
      })());
    })());
  }
}

/**
 * Verify extra review regressions: TS overlapping `:only` & inline-vs-external alias collision,
 * Go `ret-typed` 2-arg `if` + return-position generic ADT, and Python top-level annotated `let`.
 */
/** @caps (!io !fs !exec !try) */
export function xarStNeonAdvExtra(td: unknown): unknown {
  const sTsOnly = ("(module m1 (import exp.path :only (join dir)) (def f () (join (dir \"a\") \"b\")))\n" + "(module m2 (import exp.path :only (join base)) (def g () (join (base \"a\") \"c\")))\n" + "(import exp.path :only (join))\n" + "(def main () (join \"x\" \"y\"))\n");
  const sTsInex = ("(module a.b (export f) (def f () 1))\n" + "(import a.b :as s)\n" + "(module m1 (import ext.foo :as s) (def g () (s/h)))\n" + "(def main () (+ (s/f) (m1/g)))\n");
  const sGoRet = ("(data (GBox a) (GBox (v a)) (GEmpty))\n" + "(def pos-only ((x i64)) -> i64 (if (> x 0) x))\n" + "(def mk ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) (GEmpty)))\n" + "(def mk-bare ((n i64)) -> (GBox i64) (if (> n 0) (GBox n) GEmpty))\n");
  const sPyLet = "(let (((x Foo) 7)) x)\n";
  const pt1 = xarParseLisp(sTsOnly);
  const pt2 = xarParseLisp(sTsInex);
  const pg = xarParseLisp(sGoRet);
  const pp = xarParseLisp(sPyLet);
  if (((head(pt1) === null) || (head(pt2) === null) || (head(pg) === null) || (head(pp) === null))) {
    return [null, "parse error in adv extra"];
  } else {
    const t1Ts = xarStMRs(sTsOnly, tail(pt1), "ts", null);
    const t2Ts = xarStMRs(sTsInex, tail(pt2), "ts", null);
    const gGo = xarStMRs(sGoRet, tail(pg), "go", null);
    const pPy = xarStMRs(sPyLet, tail(pp), "py", null);
    const fT1 = xarPathJoin(td, "ex_t1.ts");
    const fT2 = xarPathJoin(td, "ex_t2.ts");
    const fGo = xarPathJoin(td, "ex_go.go");
    writeFile(fT1, t1Ts);
    writeFile(fT2, t2Ts);
    writeFile(fGo, gGo);
    const [okt1, et1] = xarValidateTs(fT1);
    const [okt2, et2] = xarValidateTs(fT2);
    const [okg, eg] = xarValidateGo(fGo);
    xarSafeUnlink(fT1);
    xarSafeUnlink(fT2);
    xarSafeUnlink(fGo);
    const okp = xarStRunPy(td, "py top annotated let", pPy, "print(x)", "7");
    const txtOk = (
      al_truthy(xarStMChk(t1Ts, _has("import { join, dir } from \"./exp/path\";", "import { base } from \"./exp/path\";"), _no("import { join } from")))
        ? (
          al_truthy(xarHasAll(t2Ts, "import s = a.b;", "import * as s_2 from \"./ext/foo\";", "s_2.h()", "s.f()"))
            ? (
              al_truthy(xarStMChk(gGo, _has("panic(\"non-exhaustive\")", "return GBoxVariant[int64]{V: n}", "return GEmpty[int64]{}"), _no("return nil")))
                ? xarStrContainsP(pPy, "from __future__ import annotations")
                : null
            )
            : null
        )
        : null
    );
    const allOk = (
      al_truthy(okt1)
        ? (al_truthy(okt2) ? (al_truthy(okg) ? (al_truthy(okp) ? txtOk : null) : null) : null)
        : null
    );
    return [allOk, (
      al_truthy(allOk)
        ? ""
        : ("extra[t1=" + xarOkstr(okt1, et1) + " t2=" + xarOkstr(okt2, et2) + " go=" + xarOkstr(okg, eg) + xarStMFlags("py"(okp), "txt"(txtOk)) + "]")
    )];
  }
}

/** Regression suite covering all adversarial review findings (H1-H6, M1-M4, L1-L2, plus rebase/extra fixes). */
/** @caps (!io !fs !exec !try) */
export function xarStNeonAdv12(td: unknown): unknown {
  const [ok1, err1] = xarStNeonAdvH1H6(td);
  const [ok2, err2] = xarStNeonAdvM1L2(td);
  const [ok3, err3] = xarStNeonAdvExtra(td);
  const ok = (al_truthy(ok1) ? (al_truthy(ok2) ? ok3 : null) : null);
  return xarStReport("neon-adv-12", ok, (
    al_truthy(ok)
      ? "H1-H6/M1-M4/L1-L2 + TS :only/inline-alias + Go ret-typed if/ADT + Py top-let annotations ok"
      : (err1 + " " + err2 + " " + err3)
  ));
}

/**
 * Render one self-test source across all seven targets, returning the views in
 * py/js/ts/rust/go/erl/compact order so one case can assert on every target at once.
 */
export function xarStRenderAll7(src: unknown, forms: unknown): unknown {
  return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), go("go"), er("erl"), cp(_cmpSrc, null)), [py, js, ts, rs, go, er, cp]);
}

/**
 * Live-validate the rendered views of one self-test source with python3, node, Node TS stripping,
 * rustc, gofmt and erlc, skipping only the Rust check for sources using unmodelled Rust helpers.
 */
/** @caps (!io !fs !exec !try) */
export function xarStValidateAll7(td: unknown, tag: unknown, rv: unknown, rustLive: unknown): unknown {
  const fPy = xarPathJoin(td, (tag + ".py"));
  const fJs = xarPathJoin(td, (tag + ".js"));
  const fTs = xarPathJoin(td, (tag + ".ts"));
  const fRs = xarPathJoin(td, (tag + ".rs"));
  const fGo = xarPathJoin(td, (tag + ".go"));
  writeFile(fPy, al_at(rv, 0n));
  writeFile(fJs, al_at(rv, 1n));
  writeFile(fTs, al_at(rv, 2n));
  writeFile(fRs, al_at(rv, 3n));
  writeFile(fGo, al_at(rv, 4n));
  const [okp, ep] = xarValidatePy(fPy);
  const [okj, ej] = xarValidateJs(fJs);
  const [okt, et] = xarValidateTs(fTs);
  const [okr, er] = (al_truthy(rustLive) ? xarValidateRust(fRs, td) : [true, "SKIPPED-BY-CASE"]);
  const [okg, eg] = xarValidateGo(fGo);
  const [oke, ee] = xarStCheckErlStr(td, al_at(rv, 5n));
  xarSafeUnlink(fPy);
  xarSafeUnlink(fJs);
  xarSafeUnlink(fTs);
  xarSafeUnlink(fRs);
  xarSafeUnlink(fGo);
  return [(
    al_truthy(okp)
      ? (
        al_truthy(okj)
          ? (al_truthy(okt) ? (al_truthy(okr) ? (al_truthy(okg) ? oke : null) : null) : null)
          : null
      )
      : null
  ), (tag + ": py=" + xarOkstr(okp, ep) + " js=" + xarOkstr(okj, ej) + " ts=" + xarOkstr(okt, et) + " rs=" + xarOkstr(okr, er) + " go=" + xarOkstr(okg, eg) + " erl=" + xarOkstr(oke, ee))];
}

/**
 * Assert that the rendered views of the bar-escaped slash struct/ADT reproducer name the right
 * struct record, enum and variants on every target (AdvRev-B R1 regression).
 */
export function xarStW8SlashAdtOk(rv: unknown): unknown {
  return (
    al_truthy(xarHasAll(al_at(rv, 0n), "class SDivA:", "class VDivA:", "class WDivA:", "DDivA = VDivA | WDivA"))
      ? (
        al_truthy(xarHasAll(al_at(rv, 1n), "class SDivA", "tag: \"VDivA\"", "tag: \"WDivA\""))
          ? (
            al_truthy(xarHasAll(al_at(rv, 2n), "export interface SDivA", "export type DDivA =", "tag: \"WDivA\""))
              ? (
                al_truthy(xarHasAll(
                  al_at(rv, 3n),
                  "pub struct SDivA",
                  "pub enum DDivA",
                  "pub fn make_s_div_a",
                  "SDivA { x }",
                  "DDivA::VDivA(y)",
                  "DDivA::WDivA(z)"
                ))
                  ? (
                    (!(al_truthy(xarStrContainsP(al_at(rv, 3n), "VDivDDivA"))))
                      ? (
                        (!(al_truthy(xarStrContainsP(al_at(rv, 3n), "SDivA(x)"))))
                          ? (
                            al_truthy(xarHasAll(al_at(rv, 4n), "type SDivA struct", "type VDivA struct", "type WDivA struct"))
                              ? (
                                al_truthy(xarHasAll(
                                  al_at(rv, 5n),
                                  "-record(s_div_a, {x})",
                                  "#s_div_a{x = X}",
                                  "{v_div_a, Y}",
                                  "{w_div_a, Z}",
                                  "make_s_div_a(10)"
                                ))
                                  ? (
                                    (!(al_truthy(xarStrContainsP(al_at(rv, 5n), "#s__a{"))))
                                      ? (
                                        (!(al_truthy(xarStrContainsP(al_at(rv, 5n), "{a, Y}"))))
                                          ? xarHasAll(
                                            al_at(rv, 6n),
                                            "(struct |S/a| (x i64))",
                                            "(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))",
                                            "(|make-S/a| 10)"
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
          )
          : null
      )
      : null
  );
}

/**
 * Assert that top-level slash names coexisting with a same-named `(module m ...)` resolve to the
 * top-level entity while genuine module members keep their module qualification (AdvRev-B R1b).
 */
export function xarStW8SlashModOk(rv: unknown, rva: unknown): unknown {
  return (
    al_truthy(xarHasAll(al_at(rv, 0n), "class M__MyStruct:", "class MDivS:", "m__foo()"))
      ? (
        al_truthy(xarHasAll(al_at(rv, 3n), "pub struct MDivS", "MDivD::MDivV", "m::foo()"))
          ? (
            (!(al_truthy(xarStrContainsP(al_at(rv, 3n), "MDivMDivD"))))
              ? (
                al_truthy(xarHasAll(al_at(rv, 5n), "-record(m_div_s, {x})", "#m_div_s{x = X}", "{m_div_v, Y}", "m__foo()"))
                  ? (
                    al_truthy(xarHasAll(al_at(rva, 0n), "m_div_s_p(make_m_div_s(5))", "m_div_s_x(make_m_div_s(6))", "m__foo()"))
                      ? (
                        (!(al_truthy(xarStrContainsP(al_at(rva, 0n), "m__s_x"))))
                          ? (
                            al_truthy(xarHasAll(al_at(rva, 3n), "m_div_s_x(make_m_div_s(6))", "m::foo()"))
                              ? (
                                (!(al_truthy(xarStrContainsP(al_at(rva, 3n), "m::s_x"))))
                                  ? (
                                    al_truthy(xarHasAll(
                                      al_at(rva, 5n),
                                      "m_div_s_x(#m_div_s{x = Val}) -> Val.",
                                      "m_div_s_x(make_m_div_s(6))",
                                      "m__foo()"
                                    ))
                                      ? al_bool((!(al_truthy(xarStrContainsP(al_at(rva, 5n), "m__s_x")))))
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
}

/**
 * Rust `make-<struct>` constructors are synthesized rather than declared, so they must pass through the same
 * injective mangling as source names: two structs differing only in `-` vs `_`, and a user `make_x` def beside
 * `(struct x ...)`, must render as distinct `pub fn`s that `rustc` accepts (W8-Rev-BugTools-Merge R3).
 */
/** @caps (!io !fs !exec !try) */
export function xarStW8CtorMangle(td: unknown): unknown {
  const s4 = ("(struct a-b (x i64))\n" + "(struct a_b (y i64))\n" + "(def main () -> i64 42)\n");
  const s5 = ("(struct point (x i64))\n" + "(def make_point () -> i64 1)\n" + "(def main () -> i64 (make_point))\n");
  const p4 = xarParseLisp(s4);
  const p5 = xarParseLisp(s5);
  if (((head(p4) === null) || (head(p5) === null))) {
    return [null, "parse error in w8 ctor-mangle case"];
  } else {
    const r4 = xarStMRs(s4, tail(p4), "rust", null);
    const r5 = xarStMRs(s5, tail(p5), "rust", null);
    const f4 = xarPathJoin(td, "w8_ctor4.rs");
    const f5 = xarPathJoin(td, "w8_ctor5.rs");
    writeFile(f4, r4);
    writeFile(f5, r5);
    const [ok4, e4] = xarValidateRust(f4, td);
    const [ok5, e5] = xarValidateRust(f5, td);
    xarSafeUnlink(f4);
    xarSafeUnlink(f5);
    const namesOk = (
      al_truthy(xarHasAll(r4, "pub fn make_a_b(x: i64) -> AB", "pub fn make_a_b_2(y: i64) -> AB2"))
        ? xarHasAll(r5, "pub fn make_point_2(x: i64) -> Point", "pub fn make_point() -> i64")
        : null
    );
    const ok = (al_truthy(ok4) ? (al_truthy(ok5) ? namesOk : null) : null);
    return [
      ok,
      (xarStMOkstrs("ctor-dash-underscore"(ok4, e4), "ctor-vs-userdef"(ok5, e5)) + " distinct_names=" + xarStMTf(namesOk))
    ];
  }
}

/** Verify bar-escaped slash type/struct names across all 7 targets plus module-qualified types and compact `|->|` return types. */
/** @caps (!io !fs !exec !try) */
export function xarStW8BugRender(td: unknown): unknown {
  const s1 = "(type |T/a| (? i64))\n(struct |S/a| (x i64))\n(def main () -> i64 42)\n";
  const s1m = ("(module m\n" + "  (export MyStruct)\n" + "  (struct MyStruct (v i64)))\n" + "(import m)\n" + "(type |m/a| (? i64))\n" + "(def take-s ((s m/MyStruct)) -> i64 1)\n" + "(def main () -> i64 42)\n");
  const s2 = ("(type (map-get a) (list a))\n" + "(def f ((x (map-get i64))) |->| (map-get i64) x)\n" + "(def g () -> (fn ((map-get i64)) (map-get i64))\n" + "  (lambda ((x (map-get i64))) |->| (map-get i64) x))\n" + "(def main () -> i64 (car (f (list 42))))\n");
  const s3 = ("(struct |S/a| (x i64))\n" + "(data |D/a| (|V/a| (y i64)) (|W/a| (z i64)))\n" + "(def f ((s |S/a|) (d |D/a|)) -> i64\n" + "  (+ (match s ((|S/a| x) x))\n" + "     (match d ((|V/a| y) y) ((|W/a| z) z))))\n" + "(def main () -> i64 (f (|make-S/a| 10) (|W/a| 20)))\n");
  const s3m = ("(module m\n" + "  (export MyStruct foo)\n" + "  (struct MyStruct (v i64))\n" + "  (def foo () -> i64 7))\n" + "(import m)\n" + "(struct |m/s| (x i64))\n" + "(data |m/D| (|m/V| (y i64)))\n" + "(def use-m ((s |m/s|) (d |m/D|)) -> i64\n" + "  (+ (match s ((|m/s| x) x)) (match d ((|m/V| y) y)) (m/foo)))\n" + "(def main () -> i64 (use-m (|make-m/s| 1) (|m/V| 3)))\n");
  const s3a = ("(struct |m/s| (x i64))\n" + "(module m\n" + "  (export foo)\n" + "  (def foo () -> i64 7))\n" + "(import m)\n" + "(def g () -> i64 (if (|m/s-p| (|make-m/s| 5)) (|m/s-x| (|make-m/s| 6)) (m/foo)))\n" + "(def main () -> i64 (g))\n");
  const p1 = xarParseLisp(s1);
  const p1m = xarParseLisp(s1m);
  const p2 = xarParseLisp(s2);
  const p3 = xarParseLisp(s3);
  const p3m = xarParseLisp(s3m);
  const p3a = xarParseLisp(s3a);
  if (((head(p1) === null) ||
    (head(p1m) === null) ||
    (head(p2) === null) ||
    (head(p3) === null) ||
    (head(p3m) === null) ||
    (head(p3a) === null))) {
    return xarStReport("w8-bug-render", null, "parse error in w8-bug-render self-test");
  } else {
    return xarStMRenderSrc(s1, tail(p1), r1Py("py")(r1Js("js"), r1Ts("ts"), r1Rs("rust"), r1Go("go"), r1Er("erl")), xarStMRenderSrc(s1m, tail(p1m), r1mPy("py")(r1mTs("ts"), r1mRs("rust"), r1mGo("go")), (() => {
      const r2Cmp = xarStMRcmpSrc(s2, tail(p2), null);
      const fPy = xarPathJoin(td, "w8_r1.py");
      const fJs = xarPathJoin(td, "w8_r1.js");
      const fTs = xarPathJoin(td, "w8_r1.ts");
      const fRs = xarPathJoin(td, "w8_r1.rs");
      const fGo = xarPathJoin(td, "w8_r1.go");
      const fmTs = xarPathJoin(td, "w8_r1m.ts");
      const fmRs = xarPathJoin(td, "w8_r1m.rs");
      const fmGo = xarPathJoin(td, "w8_r1m.go");
      writeFile(fPy, r1Py);
      writeFile(fJs, r1Js);
      writeFile(fTs, r1Ts);
      writeFile(fRs, r1Rs);
      writeFile(fGo, r1Go);
      writeFile(fmTs, r1mTs);
      writeFile(fmRs, r1mRs);
      writeFile(fmGo, r1mGo);
      const [okp, ep] = xarValidatePy(fPy);
      const [okj, ej] = xarValidateJs(fJs);
      const [okt, et] = xarValidateTs(fTs);
      const [okr, er] = xarValidateRust(fRs, td);
      const [okg, eg] = xarValidateGo(fGo);
      const [oke, ee] = xarStCheckErlStr(td, r1Er);
      const [okmt, emt] = xarValidateTs(fmTs);
      const [okmr, emr] = xarValidateRust(fmRs, td);
      const [okmg, emg] = xarValidateGo(fmGo);
      xarSafeUnlink(fPy);
      xarSafeUnlink(fJs);
      xarSafeUnlink(fTs);
      xarSafeUnlink(fRs);
      xarSafeUnlink(fGo);
      xarSafeUnlink(fmTs);
      xarSafeUnlink(fmRs);
      xarSafeUnlink(fmGo);
      const rv3 = xarStRenderAll7(s3, tail(p3));
      const rv3m = xarStRenderAll7(s3m, tail(p3m));
      const rv3a = xarStRenderAll7(s3a, tail(p3a));
      const [ok3, e3] = xarStValidateAll7(td, "w8_s3", rv3, true);
      const [ok3m, e3m] = xarStValidateAll7(td, "w8_s3m", rv3m, true);
      const [ok3a, e3a] = xarStValidateAll7(td, "w8_s3a", rv3a, null);
      const t1Ok = (
        al_truthy(xarHasAll(r1Py, "type TDivA =", "class SDivA:"))
          ? (
            al_truthy(xarHasAll(r1Js, "TDivA", "class SDivA"))
              ? (
                al_truthy(xarHasAll(r1Ts, "export type TDivA =", "export interface SDivA"))
                  ? (
                    al_truthy(xarHasAll(r1Rs, "pub type TDivA =", "pub struct SDivA"))
                      ? (
                        al_truthy(xarHasAll(r1Go, "type TDivA =", "type SDivA struct"))
                          ? (
                            al_bool((!(al_truthy(xarStrContainsP(r1Py, "t.TDivA"))))) &&
                            (
                              al_bool((!(al_truthy(xarStrContainsP(r1Rs, "t::TDivA"))))) &&
                              al_bool((!(al_truthy(xarStrContainsP(r1Go, "t.TDivA")))))
                            )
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
      const tmOk = (
        al_truthy(xarHasAll(r1mPy, "type MDivA =", "M__MyStruct"))
          ? (
            al_truthy(xarHasAll(r1mTs, "export type MDivA =", "m.MyStruct"))
              ? (
                al_truthy(xarHasAll(r1mRs, "pub type MDivA =", "m::MyStruct"))
                  ? xarHasAll(r1mGo, "type MDivA =", "M__MyStruct")
                  : null
              )
              : null
          )
          : null
      );
      const c2Ok = xarStMChk(r2Cmp, _has(
        "(def f ((x (map-get i64))) |->| (map-get i64) x)",
        "(lambda ((x (map-get i64))) |->| (map-get i64) x)"
      ), _no("(get i64)"));
      const saOk = xarStW8SlashAdtOk(rv3);
      const smOk = xarStW8SlashModOk(rv3m, rv3a);
      const cm = xarStW8CtorMangle(td);
      const cmOk = al_at(cm, 0n);
      const allOk = (
        al_truthy(okp)
          ? (
            al_truthy(okj)
              ? (
                al_truthy(okt)
                  ? (
                    al_truthy(okr)
                      ? (
                        al_truthy(okg)
                          ? (
                            al_truthy(oke)
                              ? (
                                al_truthy(okmt)
                                  ? (
                                    al_truthy(okmr)
                                      ? (
                                        al_truthy(okmg)
                                          ? (
                                            al_truthy(t1Ok)
                                              ? (
                                                al_truthy(tmOk)
                                                  ? (
                                                    al_truthy(c2Ok)
                                                      ? (
                                                        al_truthy(ok3)
                                                          ? (
                                                            al_truthy(ok3m)
                                                              ? (al_truthy(ok3a) ? (al_truthy(saOk) ? (al_truthy(smOk) ? cmOk : null) : null) : null)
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
      return xarStReport("w8-bug-render", allOk, (
        al_truthy(allOk)
          ? "bar-escaped slash types, slash struct/ADT match patterns, slash-vs-module names across all 7 targets, compact |->| def/lambda and injectively mangled synthesized Rust make-* constructors ok"
          : (xarStMOkstrs("py"(okp, ep), "js"(okj, ej), "ts"(okt, et), "rs"(okr, er), "go"(okg, eg), "erl"(oke, ee), "mts"(okmt, emt), "mrs"(okmr, emr), "mgo"(okmg, emg)) + xarStMFlags("t1"(t1Ok), "tm"(tmOk), "c2"(c2Ok)) + " [" + e3 + "] [" + e3m + "] [" + e3a + "]" + xarStMFlags("sa"(saOk), "sm"(smOk)) + " [" + al_at(cm, 1n) + "]")
      ));
    })()));
  }
}

/**
 * Alien source exercising every Wave-T9A typing form: closed unions `(or T1 T2 ...)` (bare, nested,
 * generic, and inside `list`/`fn`/`pid`), typed actor handles `(pid M)`, and typed plus untyped
 * `&rest` variadics.
 */
export function xarStT9aSrc(): unknown {
  return ("(type IntOrStr (or i64 str))\n" + "(type IntWorker (pid i64))\n" + "(type (OrFirst a) (or a i64))\n" + "(type (PidOf a) (pid a))\n" + "(type UnionList (list (or i64 str)))\n" + "(type UnionFn (fn ((or i64 str)) (or i64 str)))\n" + "(type SymOrStr (or sym str))\n" + "(def t9a-tag ((x (or i64 str))) -> str\n" + "  (if (stringp x) \"str\" \"int\"))\n" + "(def t9a-echo-pid ((p (pid i64))) -> (pid i64) p)\n" + "(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool\n" + "  (pidp p))\n" + "(def t9a-union-len ((xs (list (or i64 str)))) -> i64\n" + "  (len xs))\n" + "(def t9a-count-rest ((a i64) &rest (xs (list i64))) -> i64\n" + "  (+ a (len xs)))\n" + "(def t9a-str-rest (&rest (ss (list str))) -> i64\n" + "  (len ss))\n" + "(def t9a-plain-rest ((a i64) &rest xs) -> i64\n" + "  (+ a (len xs)))\n" + "(def (t9a-first-or a) ((x (or a i64))) -> (or a i64) x)\n" + "(def t9a-demo () -> i64\n" + "  (+ (+ (t9a-count-rest 1 2 3 4) (t9a-str-rest \"a\" \"b\"))\n" + "     (+ (+ (t9a-union-len (list 1 \"x\" 2)) (len (t9a-tag 7)))\n" + "        (t9a-plain-rest 5 7 8))))\n");
}

/**
 * Fully typed Wave-T9A source whose Rust view is self-contained, so `rustc` can type-check the
 * rendered `AlienVal` union, `Pid<M>` handle, and `Vec<T>` variadic signatures for real.
 */
export function xarStT9aRsSrc(): unknown {
  return ("(type IntOrStr (or i64 str))\n" + "(type IntWorker (pid i64))\n" + "(type (PidOf a) (pid a))\n" + "(type (OrFirst a) (or a i64))\n" + "(type Nested (or i64 (or str bool)))\n" + "(def t9a-rs-pid ((p (pid i64))) -> (pid i64) p)\n" + "(def t9a-rs-union ((x (or i64 str))) -> (or i64 str) x)\n" + "(def t9a-rs-rest ((a i64) &rest (xs (list i64))) -> i64 a)\n" + "(def t9a-rs-call () -> i64 (+ (t9a-rs-rest 1 2 3 4) (t9a-rs-rest 5)))\n");
}

/**
 * Host-view shim supplying the ambient `Pid<M>` handle and `AlienVal` closed-union value the Rust
 * view is written against (the Rust target is a view over the host's value type, as `Val` already is).
 */
export function xarStT9aRsShim(): unknown {
  return ("use core::marker::PhantomData;\n" + "#[derive(Debug, Clone, Copy, PartialEq, Eq)]\n" + "pub struct Pid<M>(pub i64, pub PhantomData<M>);\n" + "#[derive(Debug, Clone, PartialEq)]\n" + "pub struct AlienVal<T>(pub i64, pub PhantomData<T>);\n");
}

/**
 * Python/JavaScript definitions for the Alien predicates the Wave-T9A source narrows unions with, so
 * the rendered views run end to end under python3 and node.
 */
export function xarStT9aPyTail(): unknown {
  return ("def stringp(x): return isinstance(x, str)\n" + "def pidp(x): return isinstance(x, int)\n" + "print(t9a_demo())\n");
}

/** Node tail defining the same narrowing predicates before invoking the rendered demo. */
export function xarStT9aJsTail(): unknown {
  return ("const stringp = (x) => typeof x === \"string\";\n" + "const pidp = (x) => typeof x === \"bigint\";\n" + "console.log(String(t9aDemo()));\n");
}

/**
 * Assert the Python view renders unions as PEP 604 alternatives, typed actors as `Pid[M]`, and typed
 * `&rest` as a per-element `*xs: T` variadic (never the old `_rest` placeholder parameter).
 */
export function xarStT9aPyOk(py: unknown): unknown {
  return xarStMChk(py, _has(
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
    "def t9a_first_or[A](x: A | int) -> A | int:"
  ), _no(", _rest", "Or["));
}

/**
 * Assert the JSDoc view spells unions as parenthesized alternatives, typed actors as `Pid<M>`, and
 * variadics with the native `...xs` rest form.
 */
export function xarStT9aJsOk(js: unknown): unknown {
  return xarStMChk(js, _has(
    "@typedef {(bigint | string)} IntOrStr",
    "@typedef {Pid<bigint>} IntWorker",
    "@typedef {Pid<A>} PidOf",
    "@param {(bigint | string)} x",
    "@param {Pid<bigint>} p",
    "function t9aCountRest(a, ...xs)",
    "@param {...bigint} xs",
    "function t9aStrRest(...ss)",
    "function t9aPlainRest(a, ...xs)"
  ), _no(", _rest"));
}

/**
 * Assert the TypeScript view renders unions as `T1 | T2` (parenthesized inside array element
 * position), typed actors as `Pid<M>`, and typed `&rest` as `...xs: readonly T[]`.
 */
export function xarStT9aTsOk(ts: unknown): unknown {
  return xarStMChk(ts, _has(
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
    "export function t9aPlainRest(a: bigint, ...xs: readonly unknown[]): bigint {"
  ), _no(", _rest"));
}

/**
 * Assert the Rust view renders unions as a commented `AlienVal`, typed actors as `Pid<M>`, and typed
 * `&rest` as an owned `Vec<T>` tail.
 */
export function xarStT9aRsOk(rs: unknown): unknown {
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
    "pub fn t9a_str_rest(ss: Vec<String>) -> i64 {"
  );
}

/**
 * Assert the Go view documents unions in an `any` comment, instantiates the generic `AlPid[M]`
 * handle, and emits native `xs ...T` variadics.
 */
export function xarStT9aGoOk(goOut: unknown): unknown {
  return xarStMChk(goOut, _has(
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
    "func t9aPlainRest(a int64, xs ...any) int64 {"
  ), _no("type AlPid any"));
}

/**
 * Assert the Erlang view emits real `-type` attributes for unions, erases the message type of
 * `(pid M)` to `pid()`, and packs a variadic tail into the single list argument its arity declares.
 */
export function xarStT9aErlOk(erlOut: unknown): unknown {
  return xarStMChk(erlOut, _has(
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
    "t9a_plain_rest(5, [7, 8])"
  ), _no("pid(integer())", "%% -type intorstr"));
}

/**
 * Extra Alien source pinning the two Wave-T9A spellings the shared fixture never reaches in the
 * C++20 view: the untyped `pid` handle (`AlPid<>`) and a nested union, which flattens into one
 * comment because C++ block comments do not nest.
 */
export function xarStT9aCppExtraSrc(): unknown {
  return ("(type AnyWorker pid)\n" + "(type Nested (or i64 (or str bool)))\n" + "(def t9a-cpp-any-pid ((p pid)) -> pid p)\n" + "(def t9a-cpp-nested ((x (or i64 (or str bool)))) -> (or i64 (or str bool)) x)\n");
}

/**
 * Assert the C++20 view spells closed unions as an `AlVal` value plus an alternatives comment,
 * typed actors as the generic `AlPid<M>` handle, and a typed `&rest` tail as one
 * `const std::vector<T>&` parameter the call site fills with a braced list.
 */
export function xarStT9aCppOk(cppOut: unknown, cppX: unknown): unknown {
  return (
    al_truthy(xarStMChk(cppOut, _has(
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
      "t9a_plain_rest(int64_t{5}, {int64_t{7}, int64_t{8}})"
    ), _no("Or<", ", _rest", "using AlPid = int64_t;")))
      ? xarHasAll(
        cppX,
        "using AnyWorker = AlPid<>;",
        "using Nested = AlVal /* int64_t | std::string | bool */;",
        "[[nodiscard]] AlPid<> t9a_cpp_any_pid(AlPid<> p) {"
      )
      : null
  );
}

/** Assert both compact rewriters round-trip every Wave-T9A form verbatim and still re-read as Alien. */
export function xarStT9aCmpOk(cmpSrc: unknown, cmpAst: unknown): unknown {
  return (
    (!(head(xarParseLisp(cmpSrc)) === null))
      ? (
        (!(head(xarParseLisp(cmpAst)) === null))
          ? (
            al_truthy(xarHasAll(
              cmpSrc,
              "(type IntOrStr (or i64 str))",
              "(type IntWorker (pid i64))",
              "(type (OrFirst a) (or a i64))",
              "(def t9a-pid-ok ((p (pid (or i64 str)))) -> bool",
              "&rest (xs (list i64))",
              "(def t9a-str-rest (&rest (ss (list str))) -> i64",
              "(def t9a-plain-rest ((a i64) &rest xs) -> i64"
            ))
              ? xarHasAll(
                cmpAst,
                "(type intorstr (or i64 str))",
                "(type intworker (pid i64))",
                "(type (orfirst a) (or a i64))",
                "&rest (xs (list i64))",
                "(def t9a-str-rest (&rest (ss (list str))) -> i64",
                "(def t9a-plain-rest ((a i64) &rest xs) -> i64"
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Wave-T9A typing parity: closed unions `(or T1 T2 ...)`, typed actor handles `(pid M)`, and typed
 * `&rest (xs (list T))` variadics rendered idiomatically across all 7 targets, with live python3 and
 * node runs (`19`), Node TS stripping, `rustc`, `gofmt`, `erlc`, and compact round-trip checks.
 */
/** @caps (!io !fs !exec) */
export function xarStT9aTypesAllLangs(td: unknown): unknown {
  const src = xarStT9aSrc();
  const rsSrc = xarStT9aRsSrc();
  const cxSrc = xarStT9aCppExtraSrc();
  const pres = xarParseLisp(src);
  const rsPres = xarParseLisp(rsSrc);
  const cxPres = xarParseLisp(cxSrc);
  if (((head(pres) === null) || (head(rsPres) === null) || (head(cxPres) === null))) {
    return xarStReport("t9a-types-all-langs", null, "parse error in t9a-types-all-langs fixtures");
  } else {
    const forms = tail(pres);
    const rsForms = tail(rsPres);
    const cxForms = tail(cxPres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cmpSrc(_cmpSrc), cmpAst(_cmp)), (() => {
      const rsLive = xarStMRs(rsSrc, rsForms, "rust", null);
      const cppOut = xarStMRs(src, forms, "cpp", null);
      const cppX = xarStMRs(cxSrc, cxForms, "cpp", null);
      return xarWithPyJsCheck(
        td,
        "t9aty",
        py,
        js,
        pySynOk,
        pySynErr,
        jsSynOk,
        jsSynErr,
        xarStMWithVal(td, (tsOk(tsErr, "t9a_typing.ts", ts, "ts"))(
          goOk(goErr, "t9a_typing.go", goOut, "go"),
          rsOk(rsErr, "t9a_typing.rs", (xarStT9aRsShim() + rsLive), "rust"),
          erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
          cppOk(cppErr, "t9a_cpp.cpp", cppOut, "cpp"),
          cppxOk(cppxErr, "t9a_cpp_x.cpp", cppX, "cpp")
        ), (() => {
          const nodeb = xarWhichCached("node", td);
          const jr = (
            al_equal(nodeb, "")
              ? (() => {
                xarSkip("node", "t9a-types node", (td + "/x"));
                return [0n, "19", ""];
              })()
              : sysExec([nodeb, "-"], (js + "\n" + xarStT9aJsTail()))
          );
          const pyRun = xarStRunPy(td, "t9a-types python", py, xarStT9aPyTail(), "19");
          const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), "19"));
          const pyChk = xarStT9aPyOk(py);
          const jsChk = xarStT9aJsOk(js);
          const tsChk = xarStT9aTsOk(ts);
          const rsChk = (
            al_truthy(xarStT9aRsOk(rs))
              ? xarHasAll(
                rsLive,
                "pub type Nested = AlienVal<(i64, String, bool)>;",
                "pub fn t9a_rs_union(x: AlienVal<(i64, String)>) -> AlienVal<(i64, String)> {",
                "pub fn t9a_rs_pid(p: Pid<i64>) -> Pid<i64> {",
                "pub fn t9a_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
                "(t9a_rs_rest(1, vec![2, 3, 4]) + t9a_rs_rest(5, vec![]))"
              )
              : null
          );
          const goChk = xarStT9aGoOk(goOut);
          const erlChk = xarStT9aErlOk(erlOut);
          const cmpOk = xarStT9aCmpOk(cmpSrc, cmpAst);
          const cppChk = xarStT9aCppOk(cppOut, cppX);
          const ok = (
            al_truthy(pySynOk)
              ? (
                al_truthy(jsSynOk)
                  ? (
                    al_truthy(tsOk)
                      ? (
                        al_truthy(goOk)
                          ? (
                            al_truthy(rsOk)
                              ? (
                                al_truthy(erlOk)
                                  ? (
                                    al_truthy(cppOk)
                                      ? (
                                        al_truthy(cppxOk)
                                          ? (
                                            al_truthy(pyRun)
                                              ? (
                                                al_truthy(jsRun)
                                                  ? (
                                                    al_truthy(pyChk)
                                                      ? (
                                                        al_truthy(jsChk)
                                                          ? (
                                                            al_truthy(tsChk)
                                                              ? (
                                                                al_truthy(rsChk)
                                                                  ? (al_truthy(goChk) ? (al_truthy(erlChk) ? (al_truthy(cppChk) ? cmpOk : null) : null) : null)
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
          return xarStReport("t9a-types-all-langs", ok, (
            al_truthy(ok)
              ? "closed unions, typed (pid M) actors and typed &rest across all 8 targets + py/js run=19 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok"
              : (xarStMOkstrs("py-syn"(pySynOk, pySynErr), "js-syn"(jsSynOk, jsSynErr), "ts"(tsOk, tsErr), "go"(goOk, goErr), "rs"(rsOk, rsErr), "erl"(erlOk, erlErr), "cpp"(cppOk, cppErr), "cppx"(cppxOk, cppxErr)) + " py-run=" + xarStMTf(pyRun) + " js-run=" + (al_truthy(jsRun) ? "t" : ("nil(" + head(tail(jr)) + "|" + nth(2n, jr) + ")")) + xarStMFlags("py"(pyChk), "js"(jsChk), "ts-c"(tsChk), "rs-c"(rsChk), "go-c"(goChk), "erl-c"(erlChk), "cpp-c"(cppChk), "cmp"(cmpOk)))
          ));
        })())
      );
    })());
  }
}

/** Write one rendered C++20 test program to a temporary `.cpp` file, syntax-check via `g++ -std=c++20 -fsyntax-only`, and unlink it. */
/** @caps (!io !fs !exec) */
export function xarStCppCheckOne(td: unknown, stem: unknown, srcCpp: unknown): unknown {
  return xarStMWithVal(td, (ok(err, (stem + ".cpp"), srcCpp, "cpp"))(), [ok, err]);
}

/**
 * Self-test verifying the C++20 renderer across `cpp`/`c++`/`cxx` aliases, namespaces, structs, `std::variant` ADTs,
 * `std::optional`, `std::get_if` matching, infix/bitwise ops, `sexp(...)` GPU AST literals, docblocks, and `g++ -std=c++20`.
 */
/** @caps (!io !fs !exec) */
export function xarStCpp(td: unknown): unknown {
  const normOk = (
    al_equal(xarNormLang("cpp"), "cpp") &&
    (
      al_equal(xarNormLang("c++"), "cpp") &&
      (al_equal(xarNormLang("cxx"), "cpp") && al_equal(xarNormLang("C++"), "cpp"))
    )
  );
  const richSrc = (";;; ============================================================================\n" + ";;; Section 1: Banner comment should NOT attach as docblock\n" + ";;; ============================================================================\n" + "(def no-banner-doc ((x i64)) -> i64 x)\n\n" + ";; Detached comment before blank line.\n\n" + "(def detached-doc ((x i64)) -> i64 x)\n\n" + ";; Core GPU and ADT module.\n" + "(module adt.core\n" + "  ;; Generic option sum type.\n" + "  (data (Option a) (None) (Some (val a)))\n" + "  ;; Recursive integer list.\n" + "  (data IntList (Nil) (Cons (head i64) (tail IntList)))\n" + "  ;; Shape ADT via deftype.\n" + "  (deftype Shape (Circle (r f64)) (Rect (w f64) (h f64)))\n" + "  ;; Boxed value struct.\n" + "  (struct (Box a) (val a))\n" + "  ;; Self-recursive node struct.\n" + "  (defstruct Node (id i64) (next Node))\n" + "  ;; Unwraps positive option values.\n" + "  ;; Falls back when None or non-positive.\n" + "  (def unwrap-pos ((opt (Option i64)) (fb i64 (>= fb 0))) -> (i64 (>= result 0))\n" + "    (decreases fb)\n" + "    (match opt\n" + "      (None fb)\n" + "      ((Some v) :when (> v 0) v)\n" + "      ((Some _) fb)))\n" + "  ;; Optional lookup returning (? i64).\n" + "  (def safe-div ((a i64) (b i64)) -> (? i64)\n" + "    (if (= b 0) nil (/ a b)))\n" + "  ;; Bitwise and arithmetic helper.\n" + "  (def bit-mix ((a i64) (b i64)) -> i64\n" + "    (let* ((lo (fxand a 255))\n" + "           (hi (fxshl (fxor b 1) 4))\n" + "           (sh (fxshr hi 2))\n" + "           (xr (fxxor lo sh)))\n" + "      (+ (mod xr 97) (- a b))))\n" + "  ;; Computes grid dimensions as typed vector.\n" + "  (def launch-grid ((n i64) (bs i64)) -> (list i64)\n" + "    (list (/ (+ n (- bs 1)) bs) 1 1))\n" + "  ;; Pure macro inside module.\n" + "  (defmacro when-ok (c &rest body)\n" + "    `(if ,c (progn ,@body) nil)))\n\n" + "(import adt.core :as adt)\n\n" + ";; Mutual recursion forward-declaration test.\n" + "(def is-even ((n i64)) -> bool (if (= n 0) t (is-odd (- n 1))))\n" + "(def is-odd ((n i64)) -> bool (if (= n 0) nil (is-even (- n 1))))\n\n" + ";; Keyword mangling + effects + lambda + quoted GPU kernel AST.\n" + "(def foo-bar ((class i64) (template i64) (operator i64) (and i64)) -> i64 !io\n" + "  (let ((f (lambda (x) (+ x 1))))\n" + "    (progn\n" + "      (print (str (funcall f class)))\n" + "      (+ class template operator and))))\n" + "(def foo_bar (x) x)\n" + "(def gpu-kernel-ast () -> any\n" + "  '(def-kernel axpy\n" + "     ((alpha f32) (x (slice f32 global)) (out (slice f32 global mut)) (n i32))\n" + "     (:block (32 1 1))\n" + "     (let ((idx i64 (tid-x)))\n" + "       (if (< idx (cast i64 n))\n" + "         (put! out idx (* alpha (at x idx)))))))\n" + ";; Global entrypoint renamed safely away from C++ int ::main.\n" + "(def main () -> i64\n" + "  (let* (((opt (adt/Option i64)) (adt/Some (adt/box-val (adt/make-box 42))))\n" + "         ((v i64) (adt/unwrap-pos opt 0))\n" + "         (d (adt/safe-div v 2))\n" + "         (raw \"a\\nb\\t\\\"" + bytesByte(255n) + bytesByte(128n) + "ok\")\n" + "         (ast (gpu-kernel-ast)))\n" + "    (if (and (is-even 4) (!= v 0) (not (null d)) (not (null raw)) (not (null ast)))\n" + "      (+ v (adt/bit-mix 10 3))\n" + "      0)))\n");
  const pres1 = xarParseLisp(xarStSyntheticSrc());
  const pres2 = xarParseLisp(richSrc);
  if (((head(pres1) === null) || (head(pres2) === null))) {
    return xarStReport("cpp-renderer", null, "failed to parse cpp self-test sources");
  } else {
    const cppSyn = xarStMR(tail(pres1), "cpp", true);
    return xarStMRenderSrc(richSrc, tail(pres2), cppRich("cpp")(cppRichAnn("cpp", true)), (() => {
      const [ok1, err1] = xarStCppCheckOne(td, "cpp_syn", cppSyn);
      const [ok2, err2] = xarStCppCheckOne(td, "cpp_rich", cppRich);
      const [ok3, err3] = xarStCppCheckOne(td, "cpp_rich_ann", cppRichAnn);
      const synChk = xarHasAll(
        cppSyn,
        "// [Alien pure view (cpp)",
        "#include <cstdint>",
        "#include <variant>",
        "#include <optional>",
        "// Alien: ",
        "struct Pt {",
        "make_pt(",
        "switch (al_int(",
        "al_sym("
      );
      const richChk = xarStMChk(cppRich, _has(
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
        "const int64_t "
      ), _no("/// Section 1:", "/// Detached comment"));
      const docChk = xarHasAll(
        cppRich,
        "/// Core GPU and ADT module.\nnamespace adt::core {",
        "/// Generic option sum type.\ntemplate <typename A = AlVal>\nstruct None",
        "/// Boxed value struct.\ntemplate <typename A = AlVal>\nstruct Box",
        "/// Unwraps positive option values.\n/// Falls back when None or non-positive.\n[[nodiscard]] int64_t unwrap_pos("
      );
      const annChk = xarStrContainsP(cppRichAnn, "// Alien: ");
      const allOk = (
        al_truthy(normOk)
          ? (
            al_truthy(ok1)
              ? (
                al_truthy(ok2)
                  ? (
                    al_truthy(ok3)
                      ? (al_truthy(synChk) ? (al_truthy(richChk) ? (al_truthy(docChk) ? annChk : null) : null) : null)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      return xarStReport("cpp-renderer", allOk, (
        al_truthy(allOk)
          ? ("g++ -std=c++20=" + xarStMTf(ok1) + "/" + xarStMTf(ok2) + "/" + xarStMTf(ok3) + ", cpp/c++/cxx norm, namespace/variant/optional/get_if/sexp/docblocks ok")
          : ("norm=" + xarStMTf(normOk) + xarStMFlags("ok1"(ok1), "ok2"(ok2), "ok3"(ok3), "syn"(synChk), "rich"(richChk), "doc"(docChk), "ann"(annChk)) + " e1=" + err1 + " e2=" + err2 + " e3=" + err3)
      ));
    })());
  }
}

/**
 * Alien source pinning the Wave-T9A renderer fixes: a type alias on a `&rest` binder (H14), narrowed
 * closed-union and nullable returns (H15), `&rest` lambdas packed at their call sites (H16), and
 * `(or T nil)` / `(or nil T)` canonicalized to the nullable wrapper (H17).
 */
export function xarStT9aFixSrc(): unknown {
  return ("(type T9afIds (list i64))\n" + "(type T9afNullI (or i64 nil))\n" + "(type T9afScalar (or i64 str))\n" + "(def t9af-head-alias ((a i64) &rest (xs T9afIds)) -> i64 (fx+ a (len xs)))\n" + "(def t9af-or-nil ((x (or i64 nil))) -> i64 (if (null x) 0 x))\n" + "(def t9af-nil-or ((x (or nil str))) -> i64 (if (null x) 0 (string-length x)))\n" + "(def t9af-alias-nil ((x T9afNullI)) -> i64 (if (null x) 7 x))\n" + "(def t9af-narrow ((x (or i64 str))) -> i64 (if (stringp x) (string-length x) x))\n" + "(def t9af-alias-narrow ((x T9afScalar)) -> i64 (if (numberp x) x 0))\n" + "(def t9af-opt-union ((x (? (or i64 str)))) -> i64\n" + "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n" + "(def t9af-lam ((n i64)) -> i64\n" + "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 (fx+ a (len zs)))))\n" + "    (fx+ (funcall f n 1 2 3)\n" + "         (funcall (lambda ((a i64) &rest (ws (list i64))) -> i64 (fx+ a (len ws))) n 4 5))))\n" + "(def t9af-demo () -> i64\n" + "  (let* ((v1 (t9af-head-alias 1 2 3))\n" + "         (v2 (t9af-or-nil 4))\n" + "         (v3 (t9af-nil-or \"ab\"))\n" + "         (v4 (t9af-alias-nil 7))\n" + "         (v5 (t9af-narrow 9))\n" + "         (v6 (t9af-alias-narrow 5))\n" + "         (v7 (t9af-opt-union 8))\n" + "         (v8 (t9af-opt-union nil))\n" + "         (v9 (t9af-lam 1)))\n" + "    (fx+ v1 (fx+ v2 (fx+ v3 (fx+ v4 (fx+ v5 (fx+ v6 (fx+ v7 (fx+ v8 v9))))))))))\n");
}

/**
 * Self-contained Wave-T9A fix source whose Rust view type-checks under `rustc` on its own: aliased
 * and plain `&rest` tails, nullable unions in both member orders, and packed `&rest` lambda calls.
 */
export function xarStT9aFixRsSrc(): unknown {
  return ("(type T9afRsIds (list i64))\n" + "(def t9af-rs-rest ((a i64) &rest (xs T9afRsIds)) -> i64 a)\n" + "(def t9af-rs-null ((x (or i64 nil))) -> (or nil i64) x)\n" + "(def t9af-rs-lam ((n i64)) -> i64\n" + "  (let ((f (lambda ((a i64) &rest (zs (list i64))) -> i64 a)))\n" + "    (fx+ (funcall f n 1 2 3) (t9af-rs-rest n 4 5))))\n");
}

/**
 * Wave-T9A closed-union regression source (`tests/regress/t9a_or_basic_ok.aln`) whose C++20 view must
 * pass `g++ -std=c++20 -fsyntax-only` with zero errors now that narrowed union returns convert.
 */
export function xarStT9aFixOrSrc(): unknown {
  return ("(type Scalar (or i64 str))\n" + "(def wrap-i ((n i64)) -> (or i64 str) n)\n" + "(def wrap-s ((s str)) -> (or i64 str) s)\n" + "(def size ((x (or i64 str))) -> i64\n" + "  (if (stringp x) (string-length x) x))\n" + "(def nested ((x (or i64 (or str (or i64 sym))))) -> i64\n" + "  (cond ((stringp x) 1) ((symbolp x) 2) (t x)))\n" + "(def nullable ((x (? (or i64 str)))) -> i64\n" + "  (cond ((null x) -1) ((stringp x) (string-length x)) (t x)))\n" + "(def via-alias ((x Scalar)) -> i64\n" + "  (if (numberp x) x 0))\n" + "(def pick ((n i64)) -> (or i64 str)\n" + "  (cond ((> n 0) n) ((equal n 0) \"zero\") (t -1)))\n");
}

/** Python tail defining the narrowing predicates the fix fixture uses before printing the demo total. */
export function xarStT9aFixPyTail(): unknown {
  return ("def stringp(x): return isinstance(x, str)\n" + "def numberp(x): return isinstance(x, int) and not isinstance(x, bool)\n" + "print(t9af_demo())\n");
}

/** Node tail defining the same predicates over the BigInt integer model before printing the total. */
export function xarStT9aFixJsTail(): unknown {
  return ("const stringp = (x) => typeof x === \"string\";\n" + "const numberp = (x) => typeof x === \"bigint\";\n" + "console.log(String(t9afDemo()));\n");
}

/**
 * Assert the Python view unwraps an aliased `&rest` element type and spells both nil-union orders
 * with `| None` instead of the dynamic `Any` fallback.
 */
export function xarStT9aFixPyOk(py: unknown): unknown {
  return xarStMChk(py, _has(
    "type T9afIds = list[int]",
    "type T9afNullI = int | None",
    "def t9af_head_alias(a: int, *xs: int) -> int:",
    "def t9af_or_nil(x: int | None) -> int:",
    "def t9af_nil_or(x: str | None) -> int:",
    "def t9af_opt_union(x: int | str | None) -> int:"
  ), _no("T9afIds]", "*xs: T9afIds", "| Any"));
}

/**
 * Assert the JSDoc view documents the aliased variadic per element and both nil-union orders as
 * `| null`, never the dynamic `*` / `unknown` fallback.
 */
export function xarStT9aFixJsOk(js: unknown): unknown {
  return xarStMChk(js, _has(
    "@typedef {(bigint | null)} T9afNullI",
    "@param {bigint} a @param {...bigint} xs",
    "@param {(bigint | null)} x",
    "@param {(string | null)} x",
    "@param {((bigint | string) | null)} x"
  ), _no("...T9afIds"));
}

/**
 * Assert the TypeScript view spells the aliased variadic as `...xs: readonly bigint[]` and the
 * nil unions as `T | null`.
 */
export function xarStT9aFixTsOk(ts: unknown): unknown {
  return xarStMChk(ts, _has(
    "export type T9afNullI = bigint | null;",
    "export function t9afHeadAlias(a: bigint, ...xs: readonly bigint[]): bigint {",
    "export function t9afOrNil(x: bigint | null): bigint {",
    "export function t9afNilOr(x: string | null): bigint {"
  ), _no("readonly T9afIds[]"));
}

/**
 * Assert the Rust view owns the aliased `&rest` tail as `Vec<i64>`, renders both nil-union orders as
 * `Option<T>`, and packs every variadic call (top level, let-bound lambda, inline lambda).
 */
export function xarStT9aFixRsOk(rs: unknown, rsLive: unknown): unknown {
  return (
    al_truthy(xarStMChk(rs, _has(
      "pub type T9afIds = Vec<i64>;",
      "pub type T9afNullI = Option<i64>;",
      "pub fn t9af_head_alias(a: i64, xs: Vec<i64>) -> i64 {",
      "pub fn t9af_or_nil(x: Option<i64>) -> i64 {",
      "pub fn t9af_nil_or(x: Option<String>) -> i64 {",
      "f(n, vec![1, 2, 3])",
      "})(n, vec![4, 5])"
    ), _no("Vec<T9afIds>")))
      ? xarHasAll(
        rsLive,
        "pub fn t9af_rs_rest(a: i64, xs: Vec<i64>) -> i64 {",
        "pub fn t9af_rs_null(x: Option<i64>) -> Option<i64> {",
        "t9af_rs_rest(n, vec![4, 5])"
      )
      : null
  );
}

/**
 * Assert the Go view keeps the aliased `&rest` tail as a native `...int64` variadic and renders both
 * nil-union orders as pointer nullables.
 */
export function xarStT9aFixGoOk(goOut: unknown): unknown {
  return xarStMChk(goOut, _has(
    "type T9afIds = []int64",
    "type T9afNullI = *int64",
    "func t9afHeadAlias(a int64, xs ...int64) int64 {",
    "func t9afOrNil(x *int64) int64 {",
    "func t9afNilOr(x *string) int64 {"
  ), _no("...T9afIds"));
}

/**
 * Assert the Erlang view declares the nil unions through its `nil` alternative and packs every
 * `&rest` lambda call into the single list argument the rendered `fun` takes.
 */
export function xarStT9aFixErlOk(erlOut: unknown): unknown {
  return xarHasAll(
    erlOut,
    "-type t9afnulli() :: integer() | nil.",
    "t9af_head_alias(1, [2, 3])",
    "F(N, [1, 2, 3])",
    "end)(N, [4, 5])"
  );
}

/**
 * Assert the C++20 view unwraps the aliased `&rest` element type, spells both nil-union orders as
 * `std::optional<T>`, narrows every dynamic return through `al_narrow`, and packs `&rest` lambdas.
 */
export function xarStT9aFixCppOk(cppOut: unknown): unknown {
  return xarStMChk(cppOut, _has(
    "using T9afIds = std::vector<int64_t>;",
    "using T9afNullI = std::optional<int64_t>;",
    "template <typename R, typename T> inline R al_narrow(T&& x) {",
    "[[nodiscard]] int64_t t9af_head_alias(int64_t a, const std::vector<int64_t>& xs) {",
    "[[nodiscard]] int64_t t9af_or_nil(std::optional<int64_t> x) {",
    "[[nodiscard]] int64_t t9af_nil_or(std::optional<std::string> x) {",
    "return al_narrow<int64_t>(x);",
    "f(n, {int64_t{1}, int64_t{2}, int64_t{3}})",
    "})(n, {int64_t{4}, int64_t{5}})"
  ), _no("std::vector<T9afIds>"));
}

/**
 * Wave-T9A fix regressions (H14 aliased `&rest` element types, H15 narrowed union and nullable
 * returns in C++20, H16 packed `&rest` lambda call sites, H17 `(or T nil)` nullable canonicalization)
 * across all 8 targets, with live python3, node, TypeScript, gofmt, erlc, rustc and g++ -std=c++20.
 */
/** @caps (!io !fs !exec) */
export function xarStT9aFixes(td: unknown): unknown {
  const src = xarStT9aFixSrc();
  const rsSrc = xarStT9aFixRsSrc();
  const orSrc = xarStT9aFixOrSrc();
  const pres = xarParseLisp(src);
  const rsPres = xarParseLisp(rsSrc);
  const orPres = xarParseLisp(orSrc);
  if (((head(pres) === null) || (head(rsPres) === null) || (head(orPres) === null))) {
    return xarStReport("t9a-fixes", null, "parse error in t9a-fixes fixtures");
  } else {
    const forms = tail(pres);
    const rsForms = tail(rsPres);
    const orForms = tail(orPres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cppOut("cpp")), (() => {
      const rsLive = xarStMRs(rsSrc, rsForms, "rust", null);
      const orCpp = xarStMRs(orSrc, orForms, "cpp", null);
      const cmpSrc = xarStMRcmpSrc(src, forms, new Map());
      return xarWithPyJsCheck(
        td,
        "t9afix",
        py,
        js,
        pySynOk,
        pySynErr,
        jsSynOk,
        jsSynErr,
        xarStMWithVal(td, (tsOk(tsErr, "t9a_fix.ts", ts, "ts"))(
          goOk(goErr, "t9a_fix.go", goOut, "go"),
          rsOk(rsErr, "t9a_fix.rs", rsLive, "rust"),
          erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
          cppOk(cppErr, "t9a_fix_cpp.cpp", cppOut, "cpp"),
          orcOk(orcErr, "t9a_fix_or.cpp", orCpp, "cpp")
        ), (() => {
          const nodeb = xarWhichCached("node", td);
          const jr = (
            al_equal(nodeb, "")
              ? (() => {
                xarSkip("node", "t9a-fixes node", (td + "/x"));
                return [0n, "44", ""];
              })()
              : sysExec([nodeb, "-"], (js + "\n" + xarStT9aFixJsTail()))
          );
          const pyRun = xarStRunPy(td, "t9a-fixes python", py, xarStT9aFixPyTail(), "44");
          const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), "44"));
          const pyChk = xarStT9aFixPyOk(py);
          const jsChk = xarStT9aFixJsOk(js);
          const tsChk = xarStT9aFixTsOk(ts);
          const rsChk = xarStT9aFixRsOk(rs, rsLive);
          const goChk = xarStT9aFixGoOk(goOut);
          const erlChk = xarStT9aFixErlOk(erlOut);
          const cppChk = xarStT9aFixCppOk(cppOut);
          const cmpChk = xarHasAll(cmpSrc, "(type T9afNullI (or i64 nil))", "((a i64) &rest (xs T9afIds))");
          const ok = (
            al_truthy(pySynOk)
              ? (
                al_truthy(jsSynOk)
                  ? (
                    al_truthy(tsOk)
                      ? (
                        al_truthy(goOk)
                          ? (
                            al_truthy(rsOk)
                              ? (
                                al_truthy(erlOk)
                                  ? (
                                    al_truthy(cppOk)
                                      ? (
                                        al_truthy(orcOk)
                                          ? (
                                            al_truthy(pyRun)
                                              ? (
                                                al_truthy(jsRun)
                                                  ? (
                                                    al_truthy(pyChk)
                                                      ? (
                                                        al_truthy(jsChk)
                                                          ? (
                                                            al_truthy(tsChk)
                                                              ? (
                                                                al_truthy(rsChk)
                                                                  ? (al_truthy(goChk) ? (al_truthy(erlChk) ? (al_truthy(cppChk) ? cmpChk : null) : null) : null)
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
          return xarStReport("t9a-fixes", ok, (
            al_truthy(ok)
              ? "H14 aliased &rest elements, H15 narrowed union/nullable returns, H16 packed &rest lambdas, H17 (or T nil) nullables across all 8 targets + py/js run=44 + TS/gofmt/rustc/erlc/g++ -std=c++20 (t9a_or_basic_ok too)"
              : (xarStMOkstrs("py-syn"(pySynOk, pySynErr), "js-syn"(jsSynOk, jsSynErr), "ts"(tsOk, tsErr), "go"(goOk, goErr), "rs"(rsOk, rsErr), "erl"(erlOk, erlErr), "cpp"(cppOk, cppErr), "or-cpp"(orcOk, orcErr)) + " py-run=" + xarStMTf(pyRun) + " js-run=" + (al_truthy(jsRun) ? "t" : ("nil(" + head(tail(jr)) + "|" + nth(2n, jr) + ")")) + xarStMFlags("py"(pyChk), "js"(jsChk), "ts-c"(tsChk), "rs-c"(rsChk), "go-c"(goChk), "erl-c"(erlChk), "cpp-c"(cppChk), "cmp"(cmpChk)))
          ));
        })())
      );
    })());
  }
}

/** Build a `depth`-deep nested `(pt-x (pt-x ... p))` Alien expression to verify O(N) rendering (C-C7 regression guard). */
export function xarStCppNestAcc(depth: unknown, inner: unknown): unknown {
  if ((depth <= 0n)) {
    return inner;
  } else {
    return xarStCppNestAcc(al_wrap((depth - 1n)), ("(pt-x " + inner + ")"));
  }
}

/** Self-test compiling and executing C++20 regression programs under both `g++ -std=c++20 -Wall -Wextra -Werror` and `clang++ -std=c++20 -Wall -Wextra -Werror` covering C-C1..C-C7, C-H1..C-H9, and C-M1..C-M4. */
/** @caps (!io !fs !exec) */
export function xarStCppRegress(td: unknown): unknown {
  const bidiRlo = (bytesByte(226n) + bytesByte(128n) + bytesByte(174n));
  const nulStr = ("a" + bytesByte(0n) + "b");
  const regSrc = (";; Trailing backslash comment should not splice the next line \\\n" + ";; Trailing backslash with spaces \\   \n" + "(def after-bs-doc ((x i64)) -> i64 (+ x 1))\n\n" + ";; C-C6: Forward references to def, defmacro, struct, data, type, and inferred multi-return.\n" + "(def call-fwd ((p LatePair)) -> i64\n" + "  (bind (a b) (late-mv (latepair-x p))\n" + "    (+ a b (late-mac 3))))\n" + "(type LateInt i64)\n" + "(struct LatePair (x LateInt) (y LateInt))\n" + "(def late-mv (n) (if (> n 0) (values n (+ n 1)) (values 0 0)))\n" + "(defmacro late-mac (v) (+ v 10))\n\n" + ";; C-C3 & C-H6: Generic ADT whose type params match variant names + nested generic ADT match.\n" + "(data (Result ok err) (Ok (val ok)) (Err (err err)))\n" + "(data (Option a) (None) (Some (val a)))\n" + "(def (result-unwrap-or ok err) ((r (Result ok err)) (d ok)) -> ok\n" + "  (match r ((Ok v) v) ((Err _) d)))\n" + "(def nested-gen-match ((o (Option (Result i64 str)))) -> i64\n" + "  (match o (None -1) ((Some r) (match r ((Ok n) n) ((Err _) -2)))))\n\n" + ";; C-C1: Guarded or-pattern with 4 bindings (>120 bytes, must not truncate with ...).\n" + "(struct Quad (alpha-field i64) (beta-field i64) (gamma-field i64) (delta-field i64))\n" + "(def guarded-or-long ((q Quad)) -> i64\n" + "  (match q\n" + "    ((or (Quad alpha-field beta-field gamma-field delta-field)\n" + "         (Quad delta-field gamma-field beta-field alpha-field))\n" + "     :when (> (+ alpha-field beta-field gamma-field delta-field) 10)\n" + "     (+ alpha-field beta-field gamma-field delta-field))\n" + "    (_ 0)))\n\n" + ";; C-C4 & C-C5: Top-level init lambda uses [] and escaping closure captures by value [=].\n" + "(defvar top-val (let ((a 20)) (+ a 22)))\n" + "(def make-adder ((k i64)) -> (fn (i64) i64)\n" + "  (lambda ((x i64)) -> i64 (+ x k)))\n" + "(def use-future ((k i64)) (force (future (+ k 5))))\n" + "(+ 1 2)\n\n" + ";; C-H1 & C-H2 + MEDIUM-3: 64-bit literals, floored div/mod, 61-bit fixnum wrap, masked shifts.\n" + "(def arith-check () -> i64\n" + "  (let* ((big (+ 2000000000 2000000000))\n" + "         (sh (fxshl 1 40))\n" + "         (d1 (/ -7 2))\n" + "         (m1 (mod -7 2))\n" + "         (d2 (/ 7 -2))\n" + "         (m2 (mod 7 -2))\n" + "         (ms1 (fxshl 1 65))\n" + "         (ms2 (fxshr -16 66))\n" + "         (ms3 (fxshl 1 62))\n" + "         (ms4 (fxshl 1 -1))\n" + "         (ms5 (fxshl 1 60))\n" + "         (ms6 (fxshr -16 -62))\n" + "         (wrap-add (fx+ 1152921504606846975 1))\n" + "         (wrap-neg (fx- -1152921504606846976))\n" + "         (wrap-div (fx/ -1152921504606846976 -1))\n" + "         (plain-neg (- -1152921504606846976)))\n" + "    (if (and (= big 4000000000) (= sh 1099511627776)\n" + "             (= d1 -4) (= m1 1) (= d2 -4) (= m2 -1)\n" + "             (= ms1 2) (= ms2 -4) (= ms3 0) (= ms4 0)\n" + "             (= ms5 -1152921504606846976) (= ms6 -4)\n" + "             (= wrap-add -1152921504606846976)\n" + "             (= wrap-neg -1152921504606846976)\n" + "             (= wrap-div -1152921504606846976)\n" + "             (= plain-neg 1152921504606846976))\n" + "      1 0)))\n\n" + ";; C-H3: Integer switch on static i64 and dynamic AlVal (non-int must NOT hit case 0).\n" + "(def case-i64 ((k i64)) -> i64\n" + "  (case k (0 100) (2 200) (else 300)))\n" + "(def case-dyn (k) -> i64\n" + "  (case k (0 100) (2 200) (else 300)))\n\n" + ";; C-H4: Empty string and empty map are truthy; only nil/false are falsy.\n" + "(def truthy-check () -> i64\n" + "  (if (and (not (null \"\")) (not (null (map))) (not (null 0))\n" + "           (null nil) (= (if \"\" 1 0) 1) (= (if (map) 1 0) 1))\n" + "    1 0))\n\n" + ";; C-H5: Recursive struct (AlBox + ->), recursive ADT, and forward sibling struct.\n" + "(struct Chain (id i64) (next Chain))\n" + "(data IList (INil) (ICons (hd i64) (tl IList)))\n" + "(struct Outer (in Inner))\n" + "(struct Inner (v i64))\n" + "(def sum-ilist ((xs IList)) -> i64\n" + "  (match xs (INil 0) ((ICons h tl) (+ h (sum-ilist tl)))))\n" + "(def chain-second ((c Chain)) -> i64 (chain-id (chain-next c)))\n" + "(def outer-val ((o Outer)) -> i64 (inner-v (outer-in o)))\n\n" + ";; C-H7: Keyword symbols in expressions and match arms.\n" + "(def kw-check ((k sym)) -> i64\n" + "  (match k (:code 10) (:ok 20) (_ 0)))\n" + "(def kw-val () -> sym :code)\n\n" + ";; C-H8: Slash defs, C macros, qualified preds, shadowed top-level dedup.\n" + "(module submod\n" + "  (data Leaf (MkLeaf (x i64)))\n" + "  (def val () -> i64 5))\n" + "(def |submod/extra| () -> i64 9)\n" + "(def macro-names ((errno i64) (NULL i64) (EOF i64) (stdin i64) (SIZE_MAX i64)) -> i64\n" + "  (+ errno NULL EOF stdin SIZE_MAX))\n" + "(def check-sub-pred (x) -> bool (submod/mkleaf-p x))\n" + "(def dup-fn () -> i64 1)\n" + "(def dup-fn () -> i64 2)\n\n" + ";; C-H9 & C-M1..C-M4: Empty data, 1-var bind, mutable nil/bind/match, (or) bool, al_eq match, NUL/??/bidi, single-eval cmp.\n" + "(data Empty)\n" + "(def nil-ens () -> (? i64) (ensures (null result)) nil)\n" + "(def noreturn-check ((b bool)) -> i64 !io\n" + "  (if b (return-val 1) (if nil (error \"boom\") 42)))\n" + "(def mut-checks () -> i64\n" + "  (let ((x nil) (calls 0))\n" + "    (setq x 7)\n" + "    (bind (b1) 35\n" + "      (setq b1 (+ b1 1))\n" + "      (let* ((mres (let ((orig 10))\n" + "                     (match orig (v (setq orig 99) (setq v (+ v 1)) v))))\n" + "             (or-res (if (or) 1 2))\n" + "             (eq-res (match \"hi\" (0 1) (\"hi\" 2) (_ 3)))\n" + "             (cmp-ok (< 0 (progn (setq calls (+ calls 1)) 5) 10))\n" + "             (nul-s \"" + nulStr + "\")\n" + "             (tri-s \"??=??/\")\n" + "             (bidi-s \"x" + bidiRlo + "y\"))\n" + "        (if (and (= x 7) (= b1 36) (= mres 11) (= or-res 2) (= eq-res 2)\n" + "                 cmp-ok (= calls 1) (= (len nul-s) 3) (= (byte nul-s 2) 98)\n" + "                 (= (len tri-s) 6) (> (len bidi-s) 2))\n" + "          1 0)))))\n\n" + ";; Opus audit HIGH-1..2 & MEDIUM-1..4 regressions.\n" + ";; HIGH-1: equal/eq with nil and strings must not trigger -Wnonnull or SEGV in string_view(nullptr).\n" + "(def nil-eq-check ((s str)) -> i64\n" + "  (if (and (equal nil nil) (not (equal s nil)) (not (equal nil s))\n" + "           (eq nil nil) (not (eq s nil)) (not (eq nil s)))\n" + "    1 0))\n" + ";; HIGH-2: ternary with dynamic AlVal vs int64_t must not be ambiguous.\n" + "(def dyn-id (x) x)\n" + "(def tern-alval ((n i64)) -> i64\n" + "  (let* ((y (dyn-id n))\n" + "         (z (if (= y 0) 7 y)))\n" + "    z))\n" + ";; MEDIUM-1: module calling later top-level helper + top-level struct referencing later module type.\n" + "(module mod-top-fwd\n" + "  (def call-late ((x i64)) -> i64 (late-top-helper x)))\n" + "(def pre-mod-fn ((x i64)) -> i64 (+ x 1))\n" + "(module mod-mid-ty\n" + "  (struct MidInner (v i64))\n" + "  (def mk-mid ((x i64)) -> MidInner (make-midinner x)))\n" + "(struct UsesMid (in mod-mid-ty/MidInner))\n" + "(def late-top-helper ((x i64)) -> i64 (+ x 100))\n" + "(def read-uses-mid ((u UsesMid)) -> i64 (mod-mid-ty/midinner-v (usesmid-in u)))\n" + ";; MEDIUM-2: 1-var bind from tuple/multi-value extracts std::get<0>.\n" + "(def two-vals () (values 1 2))\n" + "(def bind-one-mv () -> i64\n" + "  (bind (a) (two-vals)\n" + "    (bind (b) (values 10 20)\n" + "      (+ a b))))\n" + ";; MEDIUM-4: concrete & generic recursive binary trees with recursive first field + 1-field nested variant.\n" + "(data T2 (L2) (N2 (l T2) (v i64) (r T2)))\n" + "(def build2 ((n i64)) -> T2\n" + "  (if (<= n 0) (L2) (N2 (build2 (- n 1)) n (L2))))\n" + "(def sum2 ((t T2)) -> i64\n" + "  (match t ((L2) 0) ((N2 l v r) (+ (sum2 l) v (sum2 r)))))\n" + "(data (Tree a) (TLeaf) (TBranch (l (Tree a)) (v a) (r (Tree a))))\n" + "(def build-tree ((n i64)) -> (Tree i64)\n" + "  (if (<= n 0) (TLeaf) (TBranch (build-tree (- n 1)) n (TLeaf))))\n" + "(def (sum-tree a) ((t (Tree a))) -> i64\n" + "  (match t ((TLeaf) 0) ((TBranch l v r) (+ (sum-tree l) (int v) (sum-tree r)))))\n" + "(data Expr (Lit (n i64)) (Neg (inner Expr)))\n" + "(def eval-expr ((e Expr)) -> i64\n" + "  (match e ((Lit n) n) ((Neg inner) (- (eval-expr inner)))))\n" + "(def double-neg () -> i64 (eval-expr (Neg (Neg (Lit 42)))))\n" + ";; R12 AlVal multi-value mixed if + len on AlVal holding std::string.\n" + "(def mv-mixed-if ((c bool)) -> i64\n" + "  (bind (a) (if c (values 10 20) 30) a))\n" + "(def mv-mixed-if-str ((c bool)) -> i64\n" + "  (bind (a) (if c (values \"hello\" 20) \"yo\") (len a)))\n" + "(def mv-mixed-if-het ((c bool)) -> i64\n" + "  (bind (a) (if c (values (dyn-id \"hello\") 20) \"yo\") (len a)))\n" + "(def len-alval-str ((s str)) -> i64\n" + "  (let ((z (dyn-id s))) (len z)))\n" + "(def ret-mv-single () -> i64 (values 77 88))\n" + "(def packed-tup () -> (tuple i64 i64) (vec 7 8))\n" + "(def hide-val (x) x)\n" + "(def check-tup-not-int () -> bool (eq (hide-val (packed-tup)) 7))\n");
  const driverCpp = ("\n#include <cstdio>\n" + "int main() {\n" + "  int ok = 1;\n" + "  ok &= (after_bs_doc(41) == 42);\n" + "  ok &= (call_fwd(make_latepair(5, 0)) == 24);\n" + "  ok &= (result_unwrap_or(Result<int64_t, std::string>(Ok<int64_t, std::string>{42}), int64_t{0}) == 42);\n" + "  ok &= (nested_gen_match(Option<Result<int64_t, std::string>>(Some<Result<int64_t, std::string>>{Ok<int64_t, std::string>{77}})) == 77);\n" + "  ok &= (guarded_or_long(make_quad(1, 2, 3, 5)) == 11);\n" + "  ok &= (guarded_or_long(make_quad(1, 1, 1, 1)) == 0);\n" + "  ok &= (al_int(top_val) == 42);\n" + "  auto add30 = make_adder(30);\n" + "  ok &= (add30(12) == 42);\n" + "  ok &= (al_int(use_future(37)) == 42);\n" + "  ok &= (arith_check() == 1);\n" + "  ok &= (case_i64(0) == 100 && case_i64(2) == 200 && case_i64(9) == 300);\n" + "  ok &= (case_dyn(int64_t{2}) == 200 && case_dyn(AlVal(int64_t{2})) == 200 && case_dyn(AlVal(\"hi\")) == 300 && case_dyn(AlVal(nullptr)) == 300);\n" + "  ok &= (truthy_check() == 1);\n" + "  ok &= (chain_second(make_chain(10, make_chain(20, nullptr))) == 20);\n" + "  ok &= (sum_ilist(ICons{10, ICons{32, INil{}}}) == 42);\n" + "  ok &= (outer_val(make_outer(make_inner(88))) == 88);\n" + "  ok &= (kw_check(kw_val()) == 10 && kw_check(al_sym(\":ok\")) == 20);\n" + "  ok &= (submod_div_extra() == 9 && submod::val() == 5);\n" + "  ok &= (macro_names(1, 2, 3, 4, 5) == 15);\n" + "  ok &= (check_sub_pred(submod::MkLeaf{3}) && !check_sub_pred(int64_t{3}));\n" + "  ok &= (dup_fn() == 2);\n" + "  Empty e_val{}; (void)e_val;\n" + "  ok &= (!nil_ens().has_value());\n" + "  ok &= (mut_checks() == 1);\n" + "  ok &= (nil_eq_check(\"hi\") == 1);\n" + "  ok &= (tern_alval(0) == 7 && tern_alval(5) == 5);\n" + "  ok &= (mod_top_fwd::call_late(5) == 105 && pre_mod_fn(41) == 42 && read_uses_mid(make_usesmid(mod_mid_ty::mk_mid(33))) == 33);\n" + "  ok &= (bind_one_mv() == 11);\n" + "  ok &= (sum2(build2(4)) == 10 && sum_tree(build_tree(4)) == 10 && double_neg() == 42);\n" + "  ok &= (mv_mixed_if(true) == 10 && mv_mixed_if(false) == 30);\n" + "  ok &= (mv_mixed_if_str(true) == 5 && mv_mixed_if_str(false) == 2);\n" + "  ok &= (mv_mixed_if_het(true) == 5 && mv_mixed_if_het(false) == 2);\n" + "  ok &= (len_alval_str(\"hello!\") == 6 && len_alval_str(std::string(\"a\\0b\", 3)) == 3 && len_alval_str(\"\") == 0);\n" + "  ok &= (ret_mv_single() == 77);\n" + "  ok &= (!check_tup_not_int());\n" + "  std::printf(ok ? \"CPP20_REGRESS_OK\\n\" : \"CPP20_REGRESS_FAIL\\n\");\n" + "  return ok ? 0 : 1;\n" + "}\n");
  const dosSrc = ("(struct Pt (x Pt))\n(def deep ((p Pt)) " + xarStCppNestAcc(24n, "p") + ")\n");
  const presReg = xarParseLisp(regSrc);
  const presDos = xarParseLisp(dosSrc);
  if (((head(presReg) === null) || (head(presDos) === null))) {
    return xarStReport("cpp-regress", null, "failed to parse cpp-regress sources");
  } else {
    const t0 = sysTimeNs();
    const dosOk = (() => {
      const dosCpp = xarStMR(tail(presDos), "cpp", null);
      const ms = xarMsSince(t0);
      return ((ms < 250n) ? xarStrContainsP(dosCpp, "p.x->x->x") : null);
    })();
    const regRes = (() => {
      const cppCode = xarStMRs(regSrc, tail(presReg), "cpp", true);
      return cppCode;
    })();
    const txtOk = xarStMChk(regRes, _has(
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
      "// effects: !io"
    ), _no("... return", "__xar_", "__v"));
    const cp = xarPathJoin(td, "cpp_regress.cpp");
    writeFile(cp, (regRes + driverCpp));
    const [gOk, gErr] = xarCompileRunCpp("g++", cp, td, "CPP20_REGRESS_OK\n");
    const [cOk, cErr] = xarCompileRunCpp("clang++", cp, td, "CPP20_REGRESS_OK\n");
    xarSafeUnlink(cp);
    const allOk = (al_truthy(dosOk) ? (al_truthy(txtOk) ? (al_truthy(gOk) ? cOk : null) : null) : null);
    return xarStReport("cpp-regress", allOk, (
      al_truthy(allOk)
        ? ("g++(-Werror)=" + xarOkstr(gOk, gErr) + " clang++(-Werror)=" + xarOkstr(cOk, cErr) + ", C-C1..C-C7/C-H1..C-H9/C-M1..C-M4 exec & depth-24 O(N) ok")
        : ("dos=" + xarStMTf(dosOk) + " txt=" + xarStMTf(txtOk) + " g++=" + xarOkstr(gOk, gErr) + " clang++=" + xarOkstr(cOk, cErr) + " ge=" + gErr + " ce=" + cErr)
    ));
  }
}

/**
 * Alien source exercising every Wave-T9B typing form: effect-parameterized `struct`/`data`/`type`
 * declarations and their `!io` applications, plus all six length-indexed vector annotations.
 */
export function xarStT9bSrc(): unknown {
  return ("(struct (Router !e) (id i64))\n" + "(struct (Route v w !e) (k v) (val w))\n" + "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" + "(type RouterIo (Router !io))\n" + "(type RouterPure (Router ()))\n" + "(type RouteIo (Route str i64 !io))\n" + "(type RouteFs (Route str i64 (!io !fs)))\n" + "(type ResIo (Res i64 !io))\n" + "(type Cells (f64-vec 4))\n" + "(type Tags (vec str 3))\n" + "(type Mask (u8-vec 8))\n" + "(type Counts (i64-vec 5))\n" + "(type Mixf (f32-vec 6))\n" + "(type Idx (i32-vec 7))\n" + "(type Grid (vec (vec i64 2) 3))\n" + "(struct Board (cells (f64-vec 4)) (tags (vec str 3)))\n" + "(def t9b-router-id ((r (Router !io))) -> i64 (Router-id r))\n" + "(def t9b-route-key ((r (Route str i64 !io))) -> str (Route-k r))\n" + "(def t9b-board-cells ((b Board)) -> (f64-vec 4) (Board-cells b))\n" + "(def t9b-tag-count ((ts (vec str 3))) -> i64 (len ts))\n" + "(def t9b-cells-len ((cs (f64-vec 4))) -> i64 (len cs))\n" + "(def t9b-mask-len ((m (u8-vec 8))) -> i64 (len m))\n" + "(def t9b-grid-rows ((g (vec (vec i64 2) 3))) -> i64 (len g))\n" + "(def t9b-demo () -> i64\n" + "  (+ (+ (t9b-tag-count (vec \"a\" \"b\" \"c\")) (t9b-cells-len (vec 1.0 2.0 3.0 4.0)))\n" + "     (t9b-mask-len (vec 1 2 3 4 5 6 7 8))))\n");
}

/**
 * Type-only Wave-T9B source whose Rust view is self-contained, so `rustc` type-checks the erased
 * effect parameters and the `[T; N]` length-indexed arrays for real.
 */
export function xarStT9bRsSrc(): unknown {
  return ("(struct (Router !e) (id i64))\n" + "(struct (Route v w !e) (k v) (val w))\n" + "(data (Res a !e) (Ok (v a)) (Err (m str)))\n" + "(type RouterIo (Router !io))\n" + "(type RouterPure (Router ()))\n" + "(type RouteIo (Route str i64 !io))\n" + "(type RouteFs (Route str i64 (!io !fs)))\n" + "(type ResIo (Res i64 !io))\n" + "(type Cells (f64-vec 4))\n" + "(type Mask (u8-vec 8))\n" + "(type Counts (i64-vec 5))\n" + "(type Mixf (f32-vec 6))\n" + "(type Idx (i32-vec 7))\n" + "(type Tags (vec str 3))\n" + "(type Grid (vec (vec i64 2) 3))\n" + "(def t9b-rs-cells ((c (f64-vec 4))) -> (f64-vec 4) c)\n" + "(def t9b-rs-mask ((m (u8-vec 8))) -> (u8-vec 8) m)\n" + "(def t9b-rs-counts ((c (i64-vec 5))) -> (i64-vec 5) c)\n" + "(def t9b-rs-mix ((m (f32-vec 6))) -> (f32-vec 6) m)\n" + "(def t9b-rs-idx ((i (i32-vec 7))) -> (i32-vec 7) i)\n" + "(def t9b-rs-tags ((ts (vec str 3))) -> (vec str 3) ts)\n" + "(def t9b-rs-grid ((g (vec (vec i64 2) 3))) -> (vec (vec i64 2) 3) g)\n" + "(def t9b-rs-router ((r (Router !io))) -> (Router !io) r)\n" + "(def t9b-rs-route ((r (Route str i64 !io))) -> (Route str i64 !io) r)\n" + "(def t9b-rs-res ((r (Res i64 !io))) -> (Res i64 !io) r)\n");
}

/** Python tail invoking the rendered demo so the length-indexed view runs end to end under python3. */
export function xarStT9bPyTail(): unknown {
  return "print(t9b_demo())\n";
}

/** Node tail invoking the rendered demo so the JSDoc view runs end to end under node. */
export function xarStT9bJsTail(): unknown {
  return "console.log(String(t9bDemo()));\n";
}

/**
 * Assert the Python view erases `!e`/`!io` from class and alias type parameters and spells every
 * length-indexed vector as an imported `Annotated[list[T], N]`.
 */
export function xarStT9bPyOk(py: unknown): unknown {
  return xarStMChk(py, _has(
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
    "def t9b_grid_rows(g: Annotated[list[Annotated[list[int], 2]], 3]) -> int:"
  ), _no("Io]", "class Router(Generic"));
}

/**
 * Assert the JSDoc view drops effect arguments from `@typedef` applications and spells a
 * length-indexed `(vec T N)` as `Array<T>` (JSDoc types carry no comments) with typed arrays intact.
 */
export function xarStT9bJsOk(js: unknown): unknown {
  return xarStMChk(js, _has(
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
    "@param {Route<string, bigint>} r"
  ), _no("<Io>", "Io>"));
}

/**
 * Assert the TypeScript view erases effect arguments and carries every vector length in a
 * `/* len=N * /` comment, parenthesizing a commented element before the array suffix.
 */
export function xarStT9bTsOk(ts: unknown): unknown {
  return xarStMChk(ts, _has(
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
    "export function t9bTagCount(ts: readonly string[] /* len=3 */): bigint {"
  ), _no("<Io>"));
}

/**
 * Assert the Rust view erases effect parameters from struct and alias generics and lowers every
 * length-indexed vector to a native fixed-size array `[T; N]`.
 */
export function xarStT9bRsOk(rs: unknown, rsLive: unknown): unknown {
  return (
    al_truthy(xarStMChk(rs, _has(
      "pub struct Route<V, W> {",
      "pub type RouterIo = Router;",
      "pub type RouteIo = Route<String, i64>;",
      "pub type ResIo = Res<i64>;",
      "pub type Cells = [f64; 4];",
      "pub type Tags = [String; 3];",
      "pub type Grid = [[i64; 2]; 3];",
      "    pub cells: [f64; 4],"
    ), _no("<Io>")))
      ? xarHasAll(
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
        "pub fn t9b_rs_res(r: Res<i64>) -> Res<i64> {"
      )
      : null
  );
}

/**
 * Assert the Go view erases effect arguments from instantiations and documents each slice length in
 * a `/* len=N * /` comment, keeping a nested length with its own `[]`.
 */
export function xarStT9bGoOk(goOut: unknown): unknown {
  return xarStMChk(goOut, _has(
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
    "func t9bCellsLen(cs []float64 /* len=4 */) int64 {"
  ), _no("[Io]"));
}

/**
 * Assert the Erlang view erases the effect argument of a record-backed type and emits real `-type`
 * attributes for the length-indexed vectors, whose lists carry no length.
 */
export function xarStT9bErlOk(erlOut: unknown): unknown {
  return xarStMChk(erlOut, _has(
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
    "% -spec t9b_cells_len(list(float())) -> integer()."
  ), _no("router(io())", "f64_vec(", "%% -type cells"));
}

/**
 * Assert the C++20 view erases effect arguments from alias templates and documents each
 * `std::vector` length in a non-nesting `/* len=N * /` comment.
 */
export function xarStT9bCppOk(cppOut: unknown): unknown {
  return xarStMChk(cppOut, _has(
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
    "[[nodiscard]] int64_t t9b_router_id(Router r) {"
  ), _no("Router<"));
}

/**
 * Assert both compact rewriters round-trip every Wave-T9B form verbatim (effect parameters and
 * vector lengths preserved) and still re-read as Alien.
 */
export function xarStT9bCmpOk(cmpSrc: unknown, cmpAst: unknown): unknown {
  return (
    (!(head(xarParseLisp(cmpSrc)) === null))
      ? (
        (!(head(xarParseLisp(cmpAst)) === null))
          ? (
            al_truthy(xarHasAll(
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
              "(def t9b-tag-count ((ts (vec str 3))) -> i64"
            ))
              ? xarHasAll(
                cmpAst,
                "(struct (router !e) (id i64))",
                "(struct (route v w !e) (k v) (val w))",
                "(type routerio (router !io))",
                "(type routerpure (router nil))",
                "(type routeio (route str i64 !io))",
                "(type routefs (route str i64 (!io !fs)))",
                "(type cells (f64-vec 4))",
                "(type grid (vec (vec i64 2) 3))",
                "(def t9b-tag-count ((ts (vec str 3))) -> i64"
              )
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Wave-T9B external-constructor fixture: `ExtRouter` and `ExtBox` are imported, so the renderer cannot resolve
 * their headers and must still erase a declared `!e`, a concrete capability `!io`, `!pure`, and `()` across
 * functions AND `struct`/`data`/`type` declarations (including single-field structs), while keeping `!Node`
 * uniqueness arguments, real value type parameters, and Python's `Annotated` import for generic `(vec a 4)`.
 */
export function xarStT9bExtSrc(): unknown {
  return ("(struct (ExtBox1 !e) (r (ExtRouter !e)))\n" + "(data (ExtWrap !e) (MkW (r (ExtRouter !e))))\n" + "(type (ExtAlias !e) (ExtRouter !e))\n" + "(def (t9b-ext-var !e) ((r (ExtRouter !e))) -> i64 !e (ExtRouter-tag r))\n" + "(def t9b-ext-io ((r (ExtRouter !io))) -> i64 !io (ExtRouter-tag r))\n" + "(def t9b-ext-pure ((r (ExtRouter !pure))) -> i64 (ExtRouter-tag r))\n" + "(def t9b-ext-empty ((r (ExtRouter ()))) -> i64 (ExtRouter-tag r))\n" + "(def (t9b-ext-ret !e) ((r (ExtRouter !e))) -> (ExtRouter !e) !e r)\n" + "(def (t9b-ext-val a !e) ((r (ExtBox a !e))) -> (ExtBox a !e) r)\n" + "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)\n");
}

/**
 * Render the external-constructor fixture into one target view, so the erasure assertions cover all 8 targets
 * with no external toolchain and therefore no optional-tool skips.
 */
export function xarStT9bExtView(src: unknown, forms: unknown, lang: unknown): unknown {
  if (al_equal(lang, "go")) {
    const o = xarStMRgo(src, forms, null);
    return o;
  } else if (al_equal(lang, "compact")) {
    const o = xarStMRcmpSrc(src, forms, new Map());
    return o;
  } else {
    const o = xarStMRs(src, forms, lang, null);
    return o;
  }
}

/**
 * Assert that an imported or external type constructor erases its effect argument on every target (across functions,
 * single-field structs, data variants, and type aliases), and that generic `(vec a 4)` imports `Annotated` in Python.
 */
export function xarStT9bExtOk(): unknown {
  const src = xarStT9bExtSrc();
  const pres = xarParseLisp(src);
  const polySrc = "(def (t9b-poly-vec a) ((v (vec a 4))) -> i64 (len v))\n";
  const polyPres = xarParseLisp(polySrc);
  if (((head(pres) === null) || (head(polyPres) === null))) {
    return null;
  } else {
    const forms = tail(pres);
    const py = xarStT9bExtView(src, forms, "py");
    const pyPoly = xarStT9bExtView(polySrc, tail(polyPres), "py");
    const js = xarStT9bExtView(src, forms, "js");
    const ts = xarStT9bExtView(src, forms, "ts");
    const rs = xarStT9bExtView(src, forms, "rust");
    const goOut = xarStT9bExtView(src, forms, "go");
    const erlOut = xarStT9bExtView(src, forms, "erl");
    const cppOut = xarStT9bExtView(src, forms, "cpp");
    const cmp = xarStT9bExtView(src, forms, "compact");
    return (
      al_truthy(xarStMHasNone(py, "Extrouter[E]", "Extrouter[Any]", "Extbox[A, E]"))
        ? (
          al_truthy(xarStMHasNone(js, "Extrouter<E>", "Extrouter<unknown>", "Extbox<A, E>"))
            ? (
              al_truthy(xarStMHasNone(ts, "Extrouter<E>", "Extrouter<unknown>", "<A, E>"))
                ? (
                  al_truthy(xarStMHasNone(rs, "Extrouter<E>", "Extrouter<Val>", "<A, E>"))
                    ? (
                      al_truthy(xarStMHasNone(goOut, "Extrouter[E]", "Extrouter[any]", "[A any, E any]"))
                        ? (
                          al_truthy(xarStMHasNone(erlOut, "extrouter(e())", "extrouter(any())"))
                            ? (
                              al_truthy(xarStMHasNone(cppOut, "Extrouter<E>", "Extrouter<AlVal>", "typename A, typename E"))
                                ? (
                                  al_truthy(xarHasAll(
                                    pyPoly,
                                    "from typing import Annotated",
                                    "def t9b_poly_vec[A](v: Annotated[list[A], 4]) -> int:"
                                  ))
                                    ? (
                                      al_truthy(xarHasAll(
                                        py,
                                        "class ExtBox1:\n    r: Extrouter",
                                        "type ExtAlias = Extrouter",
                                        "def t9b_ext_var(r: Extrouter) -> int:",
                                        "def t9b_ext_io(r: Extrouter) -> int:",
                                        "def t9b_ext_pure(r: Extrouter) -> int:",
                                        "def t9b_ext_empty(r: Extrouter) -> int:",
                                        "def t9b_ext_ret(r: Extrouter) -> Extrouter:",
                                        "def t9b_ext_val[A](r: Extbox[A]) -> Extbox[A]:",
                                        "def t9b_ext_uniq(r: Extrouter[Node]) -> int:"
                                      ))
                                        ? (
                                          al_truthy(xarHasAll(
                                            js,
                                            "/** @typedef {{ tag: \"MkW\", r: Extrouter }} ExtWrap */",
                                            "/** @typedef {Extrouter} ExtAlias */",
                                            "/** @param {Extrouter} r @caps !e @returns {bigint} */",
                                            "/** @param {Extrouter} r @caps !io @returns {bigint} */",
                                            "/** @param {Extrouter} r @returns {bigint} */",
                                            "/** @param {Extrouter} r @caps !e @returns {Extrouter} */",
                                            "/** @template A @param {Extbox<A>} r @caps !e @returns {Extbox<A>} */",
                                            "/** @param {Extrouter<Node>} r @caps !e @returns {bigint} */"
                                          ))
                                            ? (
                                              al_truthy(xarHasAll(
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
                                                "export function t9bExtUniq(r: Extrouter<Node>): bigint {"
                                              ))
                                                ? (
                                                  al_truthy(xarHasAll(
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
                                                    "pub fn t9b_ext_uniq(r: Extrouter<Node>) -> i64 {"
                                                  ))
                                                    ? (
                                                      al_truthy(xarHasAll(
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
                                                        "func t9bExtUniq(r Extrouter[Node]) int64 {"
                                                      ))
                                                        ? (
                                                          al_truthy(xarHasAll(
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
                                                            "% -spec t9b_ext_uniq(extrouter(node())) -> integer()."
                                                          ))
                                                            ? (
                                                              al_truthy(xarHasAll(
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
                                                                "[[nodiscard]] int64_t t9b_ext_uniq([[maybe_unused]] Extrouter<Node> r) {"
                                                              ))
                                                                ? xarHasAll(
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
                                                                  "(def (t9b-ext-uniq !e) ((r (ExtRouter !Node))) -> i64 7)"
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
  }
}

/**
 * Wave-T9B typing parity: effect-parameterized `struct`/`data`/`type` (`!e` erased in every target
 * type parameter list, preserved in compact), imported or external constructors (`(ExtRouter !e)`),
 * and length-indexed vectors `(vec T N)` / `(f64-vec N)` .. `(u8-vec N)` rendered idiomatically across
 * all 8 targets, with live python3 and node runs (`15`), Node TS stripping, `rustc`, `gofmt`, `erlc`
 * and `g++ -std=c++20` checks.
 */
/** @caps (!io !fs !exec) */
export function xarStT9bTypesAllLangs(td: unknown): unknown {
  const src = xarStT9bSrc();
  const rsSrc = xarStT9bRsSrc();
  const pres = xarParseLisp(src);
  const rsPres = xarParseLisp(rsSrc);
  if (((head(pres) === null) || (head(rsPres) === null))) {
    return xarStReport("t9b-types-all-langs", null, "parse error in t9b-types-all-langs fixtures");
  } else {
    const forms = tail(pres);
    const rsForms = tail(rsPres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), rs("rust"), goOut(_go), erlOut("erl"), cmpSrc(_cmpSrc), cmpAst(_cmp)), (() => {
      const rsLive = xarStMRs(rsSrc, rsForms, "rust", null);
      const cppOut = xarStMRs(src, forms, "cpp", null);
      return xarWithPyJsCheck(
        td,
        "t9bty",
        py,
        js,
        pySynOk,
        pySynErr,
        jsSynOk,
        jsSynErr,
        xarStMWithVal(td, (tsOk(tsErr, "t9b_typing.ts", ts, "ts"))(
          goOk(goErr, "t9b_typing.go", goOut, "go"),
          rsOk(rsErr, "t9b_typing.rs", rsLive, "rust"),
          erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
          cppOk(cppErr, "t9b_cpp.cpp", cppOut, "cpp")
        ), (() => {
          const nodeb = xarWhichCached("node", td);
          const jr = (
            al_equal(nodeb, "")
              ? (() => {
                xarSkip("node", "t9b-types node", (td + "/x"));
                return [0n, "15", ""];
              })()
              : sysExec([nodeb, "-"], (js + "\n" + xarStT9bJsTail()))
          );
          const pyRun = xarStRunPy(td, "t9b-types python", py, xarStT9bPyTail(), "15");
          const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), "15"));
          const pyChk = xarStT9bPyOk(py);
          const jsChk = xarStT9bJsOk(js);
          const tsChk = xarStT9bTsOk(ts);
          const rsChk = xarStT9bRsOk(rs, rsLive);
          const goChk = xarStT9bGoOk(goOut);
          const erlChk = xarStT9bErlOk(erlOut);
          const cppChk = xarStT9bCppOk(cppOut);
          const cmpOk = xarStT9bCmpOk(cmpSrc, cmpAst);
          const extOk = xarStT9bExtOk();
          const ok = (
            al_truthy(pySynOk)
              ? (
                al_truthy(jsSynOk)
                  ? (
                    al_truthy(tsOk)
                      ? (
                        al_truthy(goOk)
                          ? (
                            al_truthy(rsOk)
                              ? (
                                al_truthy(erlOk)
                                  ? (
                                    al_truthy(cppOk)
                                      ? (
                                        al_truthy(pyRun)
                                          ? (
                                            al_truthy(jsRun)
                                              ? (
                                                al_truthy(pyChk)
                                                  ? (
                                                    al_truthy(jsChk)
                                                      ? (
                                                        al_truthy(tsChk)
                                                          ? (
                                                            al_truthy(rsChk)
                                                              ? (
                                                                al_truthy(goChk)
                                                                  ? (al_truthy(erlChk) ? (al_truthy(cppChk) ? (al_truthy(cmpOk) ? extOk : null) : null) : null)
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
          return xarStReport("t9b-types-all-langs", ok, (
            al_truthy(ok)
              ? "effect-parameterized struct/data/type (declared and imported) and length-indexed vectors across all 8 targets + py/js run=15 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact ok"
              : (xarStMOkstrs("py-syn"(pySynOk, pySynErr), "js-syn"(jsSynOk, jsSynErr), "ts"(tsOk, tsErr), "go"(goOk, goErr), "rs"(rsOk, rsErr), "erl"(erlOk, erlErr), "cpp"(cppOk, cppErr)) + " py-run=" + xarStMTf(pyRun) + " js-run=" + (al_truthy(jsRun) ? "t" : ("nil(" + head(tail(jr)) + "|" + nth(2n, jr) + ")")) + xarStMFlags("py"(pyChk), "js"(jsChk), "ts-c"(tsChk), "rs-c"(rsChk), "go-c"(goChk), "erl-c"(erlChk), "cpp-c"(cppChk), "ext"(extOk), "cmp"(cmpOk)))
          ));
        })())
      );
    })());
  }
}

/**
 * Alien source exercising every Wave-T9C trait form: trait declarations with method headers, impls
 * for several concrete types, and constrained generic headers (single, multiple and effect-variable).
 */
export function xarStT9cSrc(): unknown {
  return ("(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (eqv ((x a) (y a)) -> bool))\n" + "\n" + "(trait (Eq a)\n" + "  (same ((x a) (y a)) -> bool))\n" + "\n" + "(trait (Show a)\n" + "  (show ((x a)) -> str))\n" + "\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (if (fx< x y) -1 (if (fx> x y) 1 0)))\n" + "  (def eqv ((x i64) (y i64)) -> bool (fx= x y)))\n" + "\n" + "(impl (Ord str)\n" + "  (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1))\n" + "  (def eqv ((x str) (y str)) -> bool (equal x y)))\n" + "\n" + "(impl (Eq i64)\n" + "  (def same ((x i64) (y i64)) -> bool (fx= x y)))\n" + "\n" + "(impl (Show i64)\n" + "  (def show ((x i64)) -> str (str x)))\n" + "\n" + "(def (max-of (a Ord)) ((x a) (y a)) -> a\n" + "  (if (fx> (cmp x y) 0) x y))\n" + "\n" + "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64\n" + "  (cmp x y))\n" + "\n" + "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e\n" + "  (cmp x y))\n" + "\n" + "(def main () -> i64 (fx+ (max-of 3 9) (rank 1 2)))\n");
}

/** Python tail running the monomorphic forwarders of both `Ord` impls end to end. */
export function xarStT9cPyTail(): unknown {
  return "print(str(main()) + \":\" + str(cmp(\"a\", \"b\")))\n";
}

/** Node tail running the monomorphic forwarders of both `Ord` impls end to end. */
export function xarStT9cJsTail(): unknown {
  return "console.log(String(main()) + \":\" + String(cmp(\"a\", \"b\")));\n";
}

/**
 * Assert the Python view renders traits as `Protocol` classes, impls as static-method bundles and a
 * constrained header as a PEP 695 bound, with a type dispatch across the two `Ord` impls.
 */
export function xarStT9cPyOk(py: unknown): unknown {
  return xarStMChk(py, _has(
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
    "def tagged[A: Ord, B: Show](x: A, y: A, tag: B) -> int:"
  ), _no("trait(", "impl("));
}

/**
 * Assert the JavaScript view renders a trait as a JSDoc typedef, an impl as a frozen dictionary and
 * a bare trait-method call as a `typeof` dispatch.
 */
export function xarStT9cJsOk(js: unknown): unknown {
  return xarStMChk(js, _has(
    " * @typedef {Object} Ord",
    " * @property {(x: A, y: A) => bigint} cmp",
    " * @property {(x: A) => string} show",
    "const Ord_i64 = Object.freeze({ cmp: ordI64Cmp, eqv: ordI64Eqv });",
    "const Ord_str = Object.freeze({ cmp: ordStrCmp, eqv: ordStrEqv });",
    "function cmp(x, y) {",
    "  if (typeof x === \"bigint\") {",
    "    return ordI64Cmp(x, y);",
    "@requires A: Ord",
    "const show = showI64Show;"
  ), _no("trait("));
}

/**
 * Assert the TypeScript view renders a trait as an exported interface, an impl as a typed dictionary
 * and constrained headers as `extends` bounds (intersection for several constraints).
 */
export function xarStT9cTsOk(ts: unknown): unknown {
  return xarStMChk(ts, _has(
    "export interface Ord<A = unknown> {",
    "  cmp(x: A, y: A): bigint;",
    "  eqv(x: A, y: A): boolean;",
    "export interface Show<A = unknown> {",
    "  show(x: A): string;",
    "const Ord_i64: Ord<bigint> = { cmp: ordI64Cmp, eqv: ordI64Eqv };",
    "const Ord_str: Ord<string> = { cmp: ordStrCmp, eqv: ordStrEqv };",
    "export function maxOf<A extends Ord>(x: A, y: A): A {",
    "export function rank<A extends Eq & Ord>(x: A, y: A): bigint {",
    "export function tagged<A extends Ord, B extends Show>(x: A, y: A, tag: B): bigint {"
  ), _no("impl("));
}

/**
 * Assert the Rust view renders a real `trait`, real `impl` blocks and trait-bounded generics whose
 * method calls resolve through the bound.
 */
export function xarStT9cRsOk(rs: unknown): unknown {
  return xarStMChk(rs, _has(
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
    "pub fn tagged<A: Ord + Clone, B: Show + Clone>(x: A, y: A, tag: B) -> i64 {"
  ), _no("pub fn al_toplevel", "pub fn cmp(x: i64"));
}

/**
 * Assert the Go view renders a trait as a constraint interface, an impl as a dictionary type with a
 * conformance check, and constrained generics as bounded type parameters.
 */
export function xarStT9cGoOk(go: unknown): unknown {
  return xarStMChk(go, _has(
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
    "func show(x any) string {"
  ), _no("func init() {\n\ttrait"));
}

/**
 * Assert the Erlang view documents the trait as callbacks, emits per-impl functions, dispatches a
 * multi-impl method with guards and forwards a single-impl one directly.
 */
export function xarStT9cErlOk(erl: unknown): unknown {
  return xarStMChk(erl, _has(
    "% -callback cmp(A, A) -> integer().",
    "% -callback show(A) -> string().",
    "ord_i64_cmp(X, Y) ->",
    "ord_str_cmp(X, Y) ->",
    "cmp(X, Y) when is_integer(X) ->",
    "    ord_i64_cmp(X, Y);",
    "    ord_str_cmp(X, Y).",
    "show(X) ->",
    "% requires: A: Ord",
    "% requires: A: Eq + Ord"
  ), _no("al_toplevel"));
}

/**
 * Assert the C++20 view renders a trait as a concept over the impls' overload set, hoists the impl
 * prototypes above it and spells constrained generics as terse or `requires` template headers.
 */
export function xarStT9cCppOk(cpp: unknown): unknown {
  return xarStMChk(cpp, _has(
    "#include <concepts>",
    "concept Ord = requires(A cmp_x, A cmp_y, A eqv_x, A eqv_y) {",
    "  { cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
    "  { eqv(eqv_x, eqv_y) } -> std::convertible_to<bool>;",
    "concept Show = requires(A show_x) {",
    "[[nodiscard]] int64_t cmp(int64_t x, int64_t y);",
    "[[nodiscard]] int64_t cmp(int64_t x, int64_t y) {",
    "template <Ord A>",
    "requires (Eq<A> && Ord<A>)",
    "[[nodiscard]] int64_t rank(A x, A y) {"
  ), _no("xar_init_"));
}

/**
 * Assert both compact paths round-trip the trait, impl and constrained generic headers unchanged,
 * the source-backed path keeping the declaration casing and the AST path the parsed lowercase names.
 */
export function xarStT9cCmpOk(cmpSrc: unknown, cmpAst: unknown): unknown {
  return (
    al_truthy(xarHasAll(
      cmpSrc,
      "(trait (Ord a)",
      "  (cmp ((x a) (y a)) -> i64)",
      "(impl (Ord i64)",
      "(impl (Ord str)",
      "(def (max-of (a Ord)) ((x a) (y a)) -> a",
      "(def (rank (a Eq Ord)) ((x a) (y a)) -> i64",
      "(def (tagged (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> i64 !e"
    ))
      ? xarHasAll(
        cmpAst,
        "(trait (ord a) (cmp ((x a) (y a)) -> i64)",
        "(impl (ord i64)",
        "(def cmp ((x i64) (y i64)) -> i64",
        "(def (max-of (a ord)) ((x a) (y a)) -> a",
        "(def (rank (a eq ord)) ((x a) (y a)) -> i64",
        "(def (tagged (a ord) (b show) !e)"
      )
      : null
  );
}

/**
 * Alien source for the Wave-T9C edge battery: a method-free trait, an empty impl, a trait method
 * whose bare name an ordinary function already owns, an impl declared before its trait, and a
 * single-impl method reached by a bare call.
 */
export function xarStT9cEdgeSrc(): unknown {
  return ("(trait (Empty a))\n" + "(impl (Empty i64))\n" + "(impl (Late i64)\n" + "  (def tick ((x i64)) -> i64 (fx+ x 1)))\n" + "(trait (Late a)\n" + "  (tick ((x a)) -> i64))\n" + "(def cmp ((a i64) (b i64)) -> i64 (fx- a b))\n" + "(trait (Ord a)\n" + "  (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord i64)\n" + "  (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(trait (Show a)\n" + "  (show ((x a)) -> str))\n" + "(impl (Show i64)\n" + "  (def show ((x i64)) -> str (str x)))\n" + "(def main () -> i64 (fx+ (cmp 5 2) (tick 1)))\n");
}

/**
 * Assert the edge battery renders a method-free trait as a satisfiable concept, keeps an ordinary
 * function that owns a trait method's name as the only holder of that name, and still reaches a
 * single-impl method from a bare call.
 */
export function xarStT9cEdgeOk(py: unknown, rs: unknown, goOut: unknown, cpp: unknown): unknown {
  return (
    al_truthy(xarHasAll(
      cpp,
      "concept Empty = true;",
      "[[nodiscard]] int64_t ord_cmp(int64_t x, int64_t y);",
      "{ ord_cmp(cmp_x, cmp_y) } -> std::convertible_to<int64_t>;",
      "[[nodiscard]] int64_t cmp(int64_t a, int64_t b) {",
      "[[nodiscard]] int64_t tick(int64_t x) {"
    ))
      ? (
        al_truthy(xarStMChk(rs, _has(
          "pub trait Empty {",
          "pub fn cmp(a: i64, b: i64) -> i64 {",
          "impl Ord for i64 {",
          "pub fn tick<A: Late>(x: A) -> i64 {",
          "    A::tick(x)"
        ), _no("pub fn cmp(x: i64, y: i64)")))
          ? (
            al_truthy(xarStMChk(py, _has(
              "class Empty[A](Protocol):",
              "    pass",
              "class Empty_i64:",
              "def cmp(a: int, b: int) -> int:",
              "tick = late_i64_tick"
            ), _no("cmp = ord_i64_cmp")))
              ? xarStMChk(goOut, _has("type Empty[A any] interface {", "var _ Empty[int64] = EmptyI64{}", "func tick(x any) int64 {"), _no("func cmp(x int64, y int64) int64 {"))
              : null
          )
          : null
      )
      : null
  );
}

/**
 * Render and live-validate the Wave-T9C edge battery, the shapes a trait with no methods, a name
 * already owned by an ordinary function, and an impl preceding its trait would otherwise break.
 */
/** @caps (!io !fs !exec) */
export function xarStT9cEdgeCheck(td: unknown): unknown {
  const src = xarStT9cEdgeSrc();
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return [null, "parse error in t9c edge battery"];
  } else {
    const forms = tail(pres);
    return xarStMRenderSrc(src, forms, py("py")(rs("rust"), goOut(_go), cpp("cpp")), xarStMWithVal(td, (rsOk(rsErr, "t9c_edge.rs", rs, "rust"))(
      goOk(goErr, "t9c_edge.go", goOut, "go"),
      cppOk(cppErr, "t9c_edge_cpp.cpp", cpp, "cpp")
    ), (() => {
      const txtOk = xarStT9cEdgeOk(py, rs, goOut, cpp);
      const ok = (al_truthy(rsOk) ? (al_truthy(goOk) ? (al_truthy(cppOk) ? txtOk : null) : null) : null);
      return [
        ok,
        (xarStMOkstrs("edge-rs"(rsOk, rsErr), "edge-go"(goOk, goErr), "edge-cpp"(cppOk, cppErr)) + " edge-txt=" + xarStMTf(txtOk))
      ];
    })()));
  }
}

/**
 * Wave-T9C trait parity: lightweight traits, impls for several concrete types and constrained
 * generic headers rendered idiomatically across all 8 targets, with live python3 and node runs
 * (`8:1`), Node TS stripping, `rustc`, `gofmt`, `erlc` and `g++ -std=c++20` checks.
 */
/** @caps (!io !fs !exec) */
export function xarStT9cTraitsAllLangs(td: unknown): unknown {
  const src = xarStT9cSrc();
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return xarStReport("t9c-traits-all-langs", null, "parse error in t9c-traits-all-langs fixture");
  } else {
    const forms = tail(pres);
    return xarStMRenderSrc(src, forms, py("py")(
      js("js"),
      ts("ts"),
      rs("rust"),
      goOut(_go),
      erlOut("erl"),
      cmpSrc(_cmpSrc),
      cmpAst(_cmp),
      cppOut("cpp")
    ), xarWithPyJsCheck(
      td,
      "t9ctr",
      py,
      js,
      pySynOk,
      pySynErr,
      jsSynOk,
      jsSynErr,
      xarStMWithVal(td, (tsOk(tsErr, "t9c_traits.ts", ts, "ts"))(
        goOk(goErr, "t9c_traits.go", goOut, "go"),
        rsOk(rsErr, "t9c_traits.rs", rs, "rust"),
        erlOk(erlErr, "alien_mod.erl", erlOut, "erl"),
        cppOk(cppErr, "t9c_cpp.cpp", cppOut, "cpp")
      ), (() => {
        const nodeb = xarWhichCached("node", td);
        const jr = (
          al_equal(nodeb, "")
            ? (() => {
              xarSkip("node", "t9c-traits node", (td + "/x"));
              return [0n, "8:1", ""];
            })()
            : sysExec([nodeb, "-"], (js + "\n" + xarStT9cJsTail()))
        );
        const pyRun = xarStRunPy(td, "t9c-traits python", py, xarStT9cPyTail(), "8:1");
        const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), "8:1"));
        const pyChk = xarStT9cPyOk(py);
        const jsChk = xarStT9cJsOk(js);
        const tsChk = xarStT9cTsOk(ts);
        const rsChk = xarStT9cRsOk(rs);
        const goChk = xarStT9cGoOk(goOut);
        const erlChk = xarStT9cErlOk(erlOut);
        const cppChk = xarStT9cCppOk(cppOut);
        const cmpOk = xarStT9cCmpOk(cmpSrc, cmpAst);
        const edge = xarStT9cEdgeCheck(td);
        const edgeOk = al_at(edge, 0n);
        const ok = (
          al_truthy(pySynOk)
            ? (
              al_truthy(jsSynOk)
                ? (
                  al_truthy(tsOk)
                    ? (
                      al_truthy(goOk)
                        ? (
                          al_truthy(rsOk)
                            ? (
                              al_truthy(erlOk)
                                ? (
                                  al_truthy(cppOk)
                                    ? (
                                      al_truthy(pyRun)
                                        ? (
                                          al_truthy(jsRun)
                                            ? (
                                              al_truthy(pyChk)
                                                ? (
                                                  al_truthy(jsChk)
                                                    ? (
                                                      al_truthy(tsChk)
                                                        ? (
                                                          al_truthy(rsChk)
                                                            ? (
                                                              al_truthy(goChk)
                                                                ? (al_truthy(erlChk) ? (al_truthy(cppChk) ? (al_truthy(cmpOk) ? edgeOk : null) : null) : null)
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
        return xarStReport("t9c-traits-all-langs", ok, (
          al_truthy(ok)
            ? "lightweight traits, impls and constrained generics across all 8 targets + py/js run=8:1 + TS/rustc/gofmt/erlc/g++ -std=c++20 + compact + edge battery ok"
            : (xarStMOkstrs("py-syn"(pySynOk, pySynErr), "js-syn"(jsSynOk, jsSynErr), "ts"(tsOk, tsErr), "go"(goOk, goErr), "rs"(rsOk, rsErr), "erl"(erlOk, erlErr), "cpp"(cppOk, cppErr)) + xarStMFlags("py-run"(pyRun), "js-run"(jsRun), "py"(pyChk), "js"(jsChk), "ts-c"(tsChk), "rs-c"(rsChk), "go-c"(goChk), "erl-c"(erlChk), "cpp-c"(cppChk), "cmp"(cmpOk)) + " " + al_at(edge, 1n))
        ));
      })())
    ));
  }
}

/**
 * Alien fixture for W10-Render gap (a): multi-type-param same-trait calls, non-zero dispatch index,
 * local let aliasing and shadowing, local method shadowing, concrete args, and 3-param + `!e`.
 */
export function xarStW10ASrc(): unknown {
  return ("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(trait (Tag a) (tag-it ((k i64) (v a)) -> i64))\n" + "(trait (Size a) (size ((x a)) -> i64))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if (equal x y) 0 1)))\n" + "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n" + "(impl (Tag i64) (def tag-it ((k i64) (v i64)) -> i64 (fx+ k v)))\n" + "(impl (Tag bool) (def tag-it ((k i64) (v bool)) -> i64 (if (equal v t) k 0)))\n" + "(impl (Size i64) (def size ((x i64)) -> i64 x))\n" + "(data OptI64 (OptNone) (OptSome (v i64)))\n" + "(def (both (a Ord) (b Ord)) ((x a) (y b)) -> i64\n" + "  (let ((z y))\n" + "    (fx+ (cmp x x) (fx+ (cmp y y) (fx+ (cmp z y) (cmp 5 2))))))\n" + "(def (both-tag (a Tag) (b Tag)) ((x a) (y b)) -> i64\n" + "  (fx+ (tag-it 1 x) (tag-it 2 y)))\n" + "(def (shadow-var (a Ord) (b Ord)) ((x a) (y b)) -> i64\n" + "  (let ((x y)) (cmp x x)))\n" + "(def (shadow-method (a Ord)) ((x a)) -> i64\n" + "  (let ((cmp (lambda ((u i64)) -> i64 (fx+ u 1)))) (cmp 5)))\n" + "(def (concrete-let (a Ord)) ((x a)) -> i64\n" + "  (let ((k 5) (s \"a\")) (fx+ (cmp x x) (fx+ (cmp k 2) (fx+ (cmp (fx+ 1 2) 3) (cmp s \"b\"))))))\n" + "(def (shadow-bind-match (a Size)) ((x a) (o OptI64)) -> i64\n" + "  (fx+ (size x) (fx+ (bind (x y) (values 5 6) (fx+ (size x) y)) (match o ((OptSome x) (size x)) (OptNone 0)))))\n" + "(def (three-eff (a Ord) (b Ord) (c Ord) !e) ((x a) (y b) (z c)) -> i64 !e\n" + "  (fx+ (cmp x x) (fx+ (cmp y y) (cmp z z))))\n" + "(def main () -> i64\n" + "  (fx+ (both 10 t) (fx+ (both-tag 5 t) (fx+ (shadow-var 1 t) (fx+ (shadow-method 2) (fx+ (concrete-let 3) (fx+ (shadow-bind-match 4 (OptSome 7)) (three-eff 1 t 2))))))))\n");
}

/** Alien fixture for W10-Render gap (b1): impl for an undeclared trait must never invent `impl Ghost`. */
export function xarStW10B1Src(): unknown {
  return ("(impl (Ghost i64) (def boo ((x i64)) -> i64 (fx+ x 1)))\n" + "(def main () -> i64 (boo 5))\n");
}

/**
 * Alien fixture for W10-Render gap (b2): function-typed trait params (including Self-referencing fn
 * types and repeated calls through a constrained generic) across Rust, C++20, Go, TS, Py, and Erl.
 */
export function xarStW10B2Src(): unknown {
  return ("(trait (Fold a)\n" + "  (fold1 ((x a) (f (fn (a i64) i64))) -> i64)\n" + "  (fold2 ((x a) (g (fn (i64) i64))) -> i64))\n" + "(impl (Fold i64)\n" + "  (def fold1 ((x i64) (f (fn (i64 i64) i64))) -> i64 (f x 1))\n" + "  (def fold2 ((x i64) (g (fn (i64) i64))) -> i64 (g x)))\n" + "(def (run-fold (a Fold)) ((x a) (f (fn (a i64) i64)) (g (fn (i64) i64))) -> i64\n" + "  (fx+ (fold1 x f) (fx+ (fold1 x f) (fold2 x g))))\n" + "(def main () -> i64\n" + "  (run-fold 5 (lambda ((a i64) (b i64)) -> i64 (fx+ a b)) (lambda ((n i64)) -> i64 (fx* n 2))))\n");
}

/**
 * Alien fixture for W10-Render gap (c1): multi-method trait with different impl parameter names,
 * polymorphic `-> a` return, and zero-arg method across C++20, Go, TS, Py, and Erl.
 */
export function xarStW10C1Src(): unknown {
  return ("(trait (Pick a)\n" + "  (choose ((a1 a) (a2 a)) -> a)\n" + "  (tag ((k i64) (v a)) -> i64)\n" + "  (zero () -> i64))\n" + "(impl (Pick i64)\n" + "  (def choose ((x i64) (y i64)) -> i64 (if (fx> x y) x y))\n" + "  (def tag ((k i64) (n i64)) -> i64 (fx+ k n))\n" + "  (def zero () -> i64 0))\n" + "(impl (Pick str)\n" + "  (def choose ((s1 str) (s2 str)) -> str s1)\n" + "  (def tag ((k i64) (s str)) -> i64 (fx+ k (len s)))\n" + "  (def zero () -> i64 1))\n" + "(def main () -> i64 (fx+ (choose 3 7) (fx+ (tag 1 \"hi\") (zero))))\n");
}

/**
 * Alien fixture for W10-Render gap (c2): length-indexed vectors `(vec i64 4)`, `(f64-vec 4)`,
 * `(f64-vec 8)`, and `i64` (with `(vec i64 4)` declared before `(f64-vec 4)`) plus constrained
 * generic with `!e` and sized-vector parameters.
 */
export function xarStW10C2Src(): unknown {
  return ("(trait (Score a)\n" + "  (score ((x a)) -> i64)\n" + "  (pair-up ((x a) (v (f64-vec 4))) -> (vec a 2)))\n" + "(impl (Score (vec i64 4))\n" + "  (def score ((x (vec i64 4))) -> i64 (fx+ (at x 0) 100))\n" + "  (def pair-up ((x (vec i64 4)) (v (f64-vec 4))) -> (vec (vec i64 4) 2) (vec x x)))\n" + "(impl (Score (f64-vec 4))\n" + "  (def score ((x (f64-vec 4))) -> i64 (int (f64-vec-ref x 0)))\n" + "  (def pair-up ((x (f64-vec 4)) (v (f64-vec 4))) -> (vec (f64-vec 4) 2) (vec x v)))\n" + "(impl (Score (f64-vec 8))\n" + "  (def score ((x (f64-vec 8))) -> i64 (fx+ (int (f64-vec-ref x 0)) 10))\n" + "  (def pair-up ((x (f64-vec 8)) (v (f64-vec 4))) -> (vec (f64-vec 8) 2) (vec x x)))\n" + "(impl (Score i64)\n" + "  (def score ((x i64)) -> i64 (fx+ x 1000))\n" + "  (def pair-up ((x i64) (v (f64-vec 4))) -> (vec i64 2) (vec x x)))\n" + "(def (combo (a Score) !e) ((x a) (ws (f64-vec 4)) (xs (vec a 3))) -> i64 !e\n" + "  (fx+ (score x) (int (f64-vec-ref ws 0))))\n" + "(def main () -> i64\n" + "  (let ((v4 (f64-vec-from-list (list 1.0 2.0 3.0 4.0)))\n" + "        (v8 (f64-vec-from-list (list 2.0 0.0 0.0 0.0 0.0 0.0 0.0 0.0)))\n" + "        ((vi (vec i64 4)) (vec 3 4 5 6)))\n" + "    (fx+ (score v4) (fx+ (score v8) (fx+ (score vi) (score 4))))))\n");
}

/** Alien fixture for W10-Render gap (c3): inline module containing a trait, impl, and constrained def. */
export function xarStW10C3Src(): unknown {
  return ("(module m\n" + "  (export Ord cmp use-cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (fx- x y)))\n" + "  (def (use-cmp (a Ord)) ((x a) (y a)) -> i64 (cmp x y)))\n" + "(def main () -> i64 (m/use-cmp 5 3))\n");
}

/** Validate W10-Render gap (a) and (b1)/(b2) in Rust plus cross-backend checks on (b1)/(b2). */
/** @caps (!io !fs !exec) */
export function xarStW10AbCheck(td: unknown): unknown {
  const sa = xarStW10ASrc();
  const sb1 = xarStW10B1Src();
  const sb2 = xarStW10B2Src();
  const pa = xarParseLisp(sa);
  const pb1 = xarParseLisp(sb1);
  const pb2 = xarParseLisp(sb2);
  if (((head(pa) === null) || (head(pb1) === null) || (head(pb2) === null))) {
    return [null, "parse error in w10 ab fixtures"];
  } else {
    const rsa = xarStMRs(sa, tail(pa), "rust", null);
    return xarStMRenderSrc(sb1, tail(pb1), rsb1("rust")(gob1(_go), tsb1("ts"), pyb1("py")), xarStMRenderSrc(sb2, tail(pb2), rsb2("rust")(cppb2("cpp")), xarStMWithVal(td, (oka(ea, "w10_a.rs", rsa, "rust"))(
      okb1(eb1, "w10_b1.rs", rsb1, "rust"),
      okb2(eb2, "w10_b2.rs", rsb2, "rust"),
      okcb2(ecb2, "w10_b2_cpp.cpp", cppb2, "cpp"),
      okgb1(egb1, "w10_b1.go", gob1, "go"),
      oktb1(etb1, "w10_b1.ts", tsb1, "ts")
    ), (() => {
      const aTxt = xarHasAll(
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
        "C::cmp(z.clone(), z.clone())"
      );
      const b1Txt = (
        al_truthy(xarStMChk(rsb1, _has("pub fn ghost_i64_boo"), _no("impl Ghost", "as Ghost")))
          ? (
            al_bool((!(al_truthy(xarStrContainsP(gob1, "var _ Ghost"))))) &&
            (
              al_bool((!(al_truthy(xarStrContainsP(tsb1, ": Ghost<"))))) &&
              al_bool((!(al_truthy(xarStrContainsP(pyb1, "from typing import Protocol")))))
            )
          )
          : null
      );
      const b2Txt = (
        al_truthy(xarStMChk(rsb2, _has(
          "fn fold1(x: Self, f: impl Fn(Self, i64) -> i64) -> i64 where Self: Sized;",
          "fn fold2(x: Self, g: impl Fn(i64) -> i64) -> i64;",
          "A::fold1(x.clone(), &f)",
          "A::fold2(x.clone(), &g)"
        ), _no("f.clone()")))
          ? xarStrContainsP(cppb2, "std::type_identity_t<std::function<int64_t(A, int64_t)>>")
          : null
      );
      const ok = (
        al_truthy(oka)
          ? (
            al_truthy(okb1)
              ? (
                al_truthy(okb2)
                  ? (
                    al_truthy(okcb2)
                      ? (
                        al_truthy(okgb1)
                          ? (al_truthy(oktb1) ? (al_truthy(aTxt) ? (al_truthy(b1Txt) ? b2Txt : null) : null) : null)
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
      return [
        ok,
        (xarStMOkstrs("a-rs"(oka, ea), "b1-rs"(okb1, eb1), "b2-rs"(okb2, eb2), "b2-cpp"(okcb2, ecb2), "b1-go"(okgb1, egb1), "b1-ts"(oktb1, etb1)) + xarStMFlags("a-txt"(aTxt), "b1-txt"(b1Txt), "b2-txt"(b2Txt)))
      ];
    })())));
  }
}

/** Validate W10-Render gap (c) across C++20, Go, TS, Py, JS, and Erlang including live 1120 runs. */
/** @caps (!io !fs !exec) */
export function xarStW10CCheck(td: unknown): unknown {
  const sc1 = xarStW10C1Src();
  const sc2 = xarStW10C2Src();
  const sc3 = xarStW10C3Src();
  const pc1 = xarParseLisp(sc1);
  const pc2 = xarParseLisp(sc2);
  const pc3 = xarParseLisp(sc3);
  if (((head(pc1) === null) || (head(pc2) === null) || (head(pc3) === null))) {
    return [null, "parse error in w10 c fixtures"];
  } else {
    return xarStMRenderSrc(sc1, tail(pc1), c1Cpp("cpp")(c1Go(_go)), xarStMRenderSrc(sc2, tail(pc2), c2Cpp("cpp")(c2Go(_go), c2Ts("ts"), c2Py("py"), c2Js("js"), c2Erl("erl")), xarStMRenderSrc(sc3, tail(pc3), c3Erl("erl")(c3Go(_go)), (() => {
      const fg1 = xarPathJoin(td, "w10_c1.go");
      const fg2 = xarPathJoin(td, "w10_c2.go");
      const fg3 = xarPathJoin(td, "w10_c3.go");
      const ft2 = xarPathJoin(td, "w10_c2.ts");
      const fe2 = xarPathJoin(td, "alien_mod.erl");
      writeFile(fg1, c1Go);
      writeFile(fg2, c2Go);
      writeFile(fg3, c3Go);
      writeFile(ft2, c2Ts);
      writeFile(fe2, c2Erl);
      const [okc1, ec1] = xarStCppCheckOne(td, "w10_c1_cpp", c1Cpp);
      const [okc2, ec2] = xarStCppCheckOne(td, "w10_c2_cpp", c2Cpp);
      const [okg1, eg1] = xarValidateGo(fg1);
      const [okg2, eg2] = xarValidateGo(fg2);
      const [okg3, eg3] = xarValidateGo(fg3);
      const [okt2, et2] = xarValidateTs(ft2);
      const [oke2, ee2] = xarValidateErl(fe2, td);
      xarSafeUnlink(fe2);
      xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
      writeFile(fe2, c3Erl);
      const [oke3, ee3] = xarValidateErl(fe2, td);
      xarSafeUnlink(fg1);
      xarSafeUnlink(fg2);
      xarSafeUnlink(fg3);
      xarSafeUnlink(ft2);
      xarSafeUnlink(fe2);
      xarSafeUnlink(xarPathJoin(td, "alien_mod.beam"));
      const nodeb = xarWhichCached("node", td);
      const jr = (
        al_equal(nodeb, "")
          ? (() => {
            xarSkip("node", "w10-c2 node", (td + "/x"));
            return [0n, "1120", ""];
          })()
          : sysExec([nodeb, "-"], (c2Js + "\nconsole.log(String(main()));\n"))
      );
      const pyRun = xarStRunPy(td, "w10-c2 python", c2Py, "print(main())\n", "1120");
      const jsRun = (al_bool((head(jr) === 0n)) && al_equal(xarTrim(head(tail(jr))), "1120"));
      const c1Txt = (
        al_truthy(xarStMChk(c1Go, _has(
          "func choose(x any, y any) any {",
          "return pickStrChoose(x.(string), y.(string))",
          "return pickStrTag(k.(int64), n.(string))"
        ), _no("s1.(string)")))
          ? xarStrContainsP(c1Cpp, "pick_str_zero()")
          : null
      );
      const c2Txt = (
        al_truthy(xarHasAll(
          c2Ts,
          "x instanceof Float64Array && x.length === 4",
          "x instanceof Float64Array && x.length === 8",
          "Array.isArray(x) && x.length === 4"
        ))
          ? (
            al_truthy(xarHasAll(
              c2Go,
              "len(x.([]float64 /* len=4 */)) == 4",
              "len(x.([]float64 /* len=8 */)) == 8",
              "func pairUp(x any, v any) any {"
            ))
              ? (
                al_truthy(xarHasAll(
                  c2Erl,
                  "element(1, X) =:= al_vec",
                  "length(element(2, X)) =:= 4",
                  "length(element(2, X)) =:= 8",
                  "is_float(hd(element(2, X)))"
                ))
                  ? xarStrContainsP(c2Cpp, "score_f64_vec_8_score")
                  : null
              )
              : null
          )
          : null
      );
      const c3Txt = (
        al_truthy(xarStrContainsP(c3Erl, "m__cmp(X, Y)."))
          ? xarStrContainsP(c3Go, "return m__ordI64Cmp(x, y)")
          : null
      );
      const ok = (
        al_truthy(okc1)
          ? (
            al_truthy(okc2)
              ? (
                al_truthy(okg1)
                  ? (
                    al_truthy(okg2)
                      ? (
                        al_truthy(okg3)
                          ? (
                            al_truthy(okt2)
                              ? (
                                al_truthy(oke2)
                                  ? (
                                    al_truthy(oke3)
                                      ? (
                                        al_truthy(pyRun)
                                          ? (al_truthy(jsRun) ? (al_truthy(c1Txt) ? (al_truthy(c2Txt) ? c3Txt : null) : null) : null)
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
      return [
        ok,
        (xarStMOkstrs("c1-cpp"(okc1, ec1), "c2-cpp"(okc2, ec2), "g"(okg1, eg1)) + "/" + xarOkstr(okg2, eg2) + "/" + xarOkstr(okg3, eg3) + " ts=" + xarOkstr(okt2, et2) + " erl=" + xarOkstr(oke2, ee2) + "/" + xarOkstr(oke3, ee3) + xarStMFlags("py-run"(pyRun), "js-run"(jsRun), "txt"(c1Txt)) + "/" + xarStMTf(c2Txt) + "/" + xarStMTf(c3Txt))
      ];
    })())));
  }
}

/**
 * Self-test case 44: W10-Render gaps (a) Rust multi-type-param same-trait qualification, (b) no
 * invented Rust impls for undeclared traits and `(fn ...)` trait params, and (c) multi-method,
 * effect + trait, sized-vector dispatch, and module-scoped trait fixes across all backends.
 */
/** @caps (!io !fs !exec) */
export function xarStW10RenderGaps(td: unknown): unknown {
  const ab = xarStW10AbCheck(td);
  const cc = xarStW10CCheck(td);
  const ok = (al_truthy(al_at(ab, 0n)) ? al_at(cc, 0n) : null);
  return xarStReport("w10-render-gaps", ok, (
    al_truthy(ok)
      ? "Rust multi-tp same-trait + undeclared-trait + fn-param + C++20/Go/TS/Py/Erl multi-method/eff/sized-vec/module ok (py/js run=1120)"
      : (al_at(ab, 1n) + " " + al_at(cc, 1n))
  ));
}

/**
 * Execute rendered JavaScript plus a driver tail under `node` (skipping cleanly when absent) and
 * compare trimmed stdout against `want`.
 */
/** @caps (!io !fs !exec) */
export function xarStRunJs(td: unknown, label: unknown, js: unknown, tail_2: unknown, want: unknown): unknown {
  const nodeb = xarWhichCached("node", td);
  if (al_equal(nodeb, "")) {
    xarSkip("node", label, (td + "/x"));
    return true;
  } else {
    const r = sysExec([nodeb, "-"], (js + "\n" + tail_2 + "\n"));
    return (al_bool((head(r) === 0n)) && al_equal(xarTrim(head(tail(r))), want));
  }
}

/**
 * Strip TypeScript annotations via Node `stripTypeScriptTypes` and execute under ESM Node,
 * comparing trimmed stdout against `want` (skipping cleanly when unavailable).
 */
/** @caps (!io !fs !exec) */
export function xarStRunTs(td: unknown, label: unknown, ts: unknown, tail_2: unknown, want: unknown): unknown {
  const nodeb = xarWhichCached("node", td);
  if (al_equal(nodeb, "")) {
    xarSkip("node", label, (td + "/x"));
    return true;
  } else {
    const tp = xarPathJoin(td, ("run_" + label + ".ts"));
    const _w = writeFile(tp, (ts + "\n" + tail_2 + "\n"));
    const jsCmd = ("const fs=require('fs'), m=require('module'), cp=require('child_process');" + "if(typeof m.stripTypeScriptTypes!=='function'){process.stdout.write('NO_STRIP_TS');process.exit(0);}" + "const out=m.stripTypeScriptTypes(fs.readFileSync(process.argv[1],'utf8'),{mode:'transform'});" + "const r=cp.spawnSync(process.execPath,['--input-type=module'],{input:out,encoding:'utf8'});" + "if(r.status!==0){process.stderr.write(r.stderr||'ts exec failed');process.exit(r.status||1);}" + "process.stdout.write(r.stdout||'');");
    const r = sysExec([nodeb, "-e", jsCmd, tp], "");
    xarSafeUnlink(tp);
    if (((head(r) === 0n) && al_equal(nth(1n, r), "NO_STRIP_TS"))) {
      xarSkip("node(stripTypeScriptTypes)", label, (td + "/x"));
      return true;
    } else {
      return (al_bool((head(r) === 0n)) && al_equal(xarTrim(head(tail(r))), want));
    }
  }
}

/** Compile and execute a rendered C++20 program plus a `main()` driver under `g++ -std=c++20 -Werror`. */
/** @caps (!io !fs !exec) */
export function xarStRunCppOne(td: unknown, stem: unknown, cpp: unknown, tail_2: unknown, want: unknown): unknown {
  const cp = xarPathJoin(td, (stem + ".cpp"));
  writeFile(cp, (cpp + "\n" + tail_2 + "\n"));
  const [ok, _err] = xarCompileRunCpp("g++", cp, td, (want + "\n"));
  xarSafeUnlink(cp);
  return ok;
}

/**
 * Render one multi-impl trait fixture to py/js/ts/erl/cpp and execute all 5 targets, asserting exact
 * Alien parity on every target.
 */
/** @caps (!io !fs !exec) */
export function xarStT10Run5(td: unknown, stem: unknown, src: unknown, pyTail: unknown, jsTail: unknown, tsTail: unknown, cppTail: unknown, pyWant: unknown, jsWant: unknown, erlWant: unknown, cppWant: unknown): unknown {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return [null, (stem + ":parse-err")];
  } else {
    const forms = tail(pres);
    return xarStMRenderSrc(src, forms, py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")), (() => {
      const okPy = xarStRunPy(td, (stem + "-py"), py, pyTail, pyWant);
      const okJs = xarStRunJs(td, (stem + "-js"), js, jsTail, jsWant);
      const okTs = xarStRunTs(td, (stem + "-ts"), ts, tsTail, jsWant);
      const okErl = xarStRunErl(td, (stem + "-erl"), erl, "alien_mod:main()", erlWant);
      const okCpp = xarStRunCppOne(td, (stem + "_cpp"), cpp, cppTail, cppWant);
      const ok = (
        al_truthy(okPy)
          ? (al_truthy(okJs) ? (al_truthy(okTs) ? (al_truthy(okErl) ? okCpp : null) : null) : null)
          : null
      );
      return [
        ok,
        (stem + "=" + (al_truthy(okPy) ? "P" : "p") + (al_truthy(okJs) ? "J" : "j") + (al_truthy(okTs) ? "T" : "t") + (al_truthy(okErl) ? "E" : "e") + (al_truthy(okCpp) ? "C" : "c"))
      ];
    })());
  }
}

/**
 * Self-test case 45: M4 multi-impl trait dispatch parity across Python, JS, TS, Erlang, and C++20
 * covering `sym`+`bool`, multi-`struct` (`Point`+`Box`), multi-ADT (`Color`+`Shape`+`i64`), `bool`+`str`,
 * module-scoped ADT (`geo/Color`+`i64`, M-C), and fail-closed TS dispatch on identical-field structs (M-D).
 */
/** @caps (!io !fs !exec) */
export function xarStT10MultiImplTraits(td: unknown): unknown {
  const sSb = ("(trait (Rank a) (rank ((x a)) -> i64))\n" + "(impl (Rank sym) (def rank ((x sym)) -> i64 (len (str x))))\n" + "(impl (Rank bool) (def rank ((x bool)) -> i64 (if x 1 0)))\n" + "(def main () -> (list i64)\n" + "  (let (((f bool) nil))\n" + "    (list (rank 'abc) (rank 'z) (rank t) (rank f) (rank (equal 1 2)))))\n");
  const sSt = ("(struct Point (px i64) (py i64))\n" + "(struct Box (w i64) (h i64))\n" + "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (- (+ (Point-px x) (Point-py x)) (+ (Point-px y) (Point-py y)))))\n" + "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (* (Box-w x) (Box-h x)) (* (Box-w y) (Box-h y)))))\n" + "(def main () -> (list i64)\n" + "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (b1 (make-Box 2 3)) (b2 (make-Box 1 1)))\n" + "    (list (cmp p1 p2) (cmp p2 p1) (cmp b1 b2) (cmp b2 b2))))\n");
  const sAdt = ("(data Color (Red (shade i64)) (Blue (shade i64)))\n" + "(data Shape Zero (Circle (r i64)) (Square (s i64)))\n" + "(trait (Rank a) (rank ((x a)) -> i64))\n" + "(impl (Rank Color) (def rank ((x Color)) -> i64 (match x ((Red s) s) ((Blue s) (+ 100 s)))))\n" + "(impl (Rank Shape) (def rank ((x Shape)) -> i64 (match x (Zero 0) ((Circle r) (* 3 r)) ((Square s) (* s s)))))\n" + "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n" + "(def (twice (a Rank)) ((x a)) -> i64 (* 2 (rank x)))\n" + "(def main () -> (list i64)\n" + "  (list (rank (Red 3)) (rank (Blue 3)) (rank (Zero)) (rank (Circle 4)) (rank (Square 5)) (rank 7) (twice (Red 4)) (twice (Blue 4))))\n");
  const sBs = ("(trait (Show a) (sh ((x a)) -> str))\n" + "(impl (Show bool) (def sh ((x bool)) -> str (if x \"TRUE\" \"FALSE\")))\n" + "(impl (Show str) (def sh ((x str)) -> str (cat \"S:\" x)))\n" + "(def (wrap (a Show)) ((x a)) -> str (sh x))\n" + "(def main () -> (list str)\n" + "  (let (((f bool) nil))\n" + "    (list (sh t) (sh f) (sh (equal 1 2)) (sh \"abc\") (wrap t) (wrap f) (wrap \"hi\"))))\n");
  const sMod = ("(module geo\n" + "  (export Color Red Blue)\n" + "  (data Color (Red (shade i64)) (Blue (shade i64))))\n" + "(trait (Rank a) (rank ((x a)) -> i64))\n" + "(impl (Rank geo/Color) (def rank ((x geo/Color)) -> i64 (match x ((geo/Red s) s) ((geo/Blue s) (+ 100 s)))))\n" + "(impl (Rank i64) (def rank ((x i64)) -> i64 (+ 1000 x)))\n" + "(def main () -> (list i64) (list (rank (geo/Red 5)) (rank (geo/Blue -3)) (rank 7)))\n");
  const sDup = ("(struct Point (x i64) (y i64))\n" + "(struct Vec2 (x i64) (y i64))\n" + "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord Point) (def cmp ((x Point) (y Point)) -> i64 (+ (- (Point-x x) (Point-x y)) (- (Point-y x) (Point-y y)))))\n" + "(impl (Ord Vec2) (def cmp ((x Vec2) (y Vec2)) -> i64 (- (* (Vec2-x x) (Vec2-y x)) (* (Vec2-x y) (Vec2-y y)))))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "(def main () -> (list i64)\n" + "  (let* ((p1 (make-Point 1 2)) (p2 (make-Point 5 5)) (v1 (make-Vec2 2 3)) (v2 (make-Vec2 1 1)))\n" + "    (list (cmp p1 p2) (cmp v1 v2) (cmp 10 3))))\n");
  const cppVecI64 = ("#include <iostream>\n" + "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }");
  const cppVecStr = cppVecI64;
  const r1 = xarStT10Run5(td, "t10_sb", sSb, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cppVecI64, "[3, 1, 1, 0, 0]", "3,1,1,0,0", "[3,1,1,0,0]", "3,1,1,0,0");
  const r2 = xarStT10Run5(td, "t10_st", sSt, "make_point = Point\nmake_box = Box\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nbox_w = lambda b: b.w\nbox_h = lambda b: b.h\nprint(main())", "const makePoint=(px,py)=>new Point(px,py), makeBox=(w,h)=>new Box(w,h), pointPx=p=>p.px, pointPy=p=>p.py, boxW=b=>b.w, boxH=b=>b.h; console.log(main().map(String).join(','));", "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), makeBox=(w:bigint,h:bigint):Box=>({w,h}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py, boxW=(b:Box)=>b.w, boxH=(b:Box)=>b.h; console.log(main().map(String).join(','));", cppVecI64, "[-7, 7, 5, 0]", "-7,7,5,0", "[-7,7,5,0]", "-7,7,5,0");
  const r3 = xarStT10Run5(td, "t10_adt", sAdt, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cppVecI64, "[3, 103, 0, 12, 25, 1007, 8, 208]", "3,103,0,12,25,1007,8,208", "[3,103,0,12,25,1007,8,208]", "3,103,0,12,25,1007,8,208");
  const r4 = xarStT10Run5(td, "t10_bs", sBs, "print(main())", "console.log(main().join(','));", "console.log(main().join(','));", cppVecStr, "['TRUE', 'FALSE', 'FALSE', 'S:abc', 'TRUE', 'FALSE', 'S:hi']", "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi", "[\"TRUE\",\"FALSE\",\"FALSE\",\"S:abc\",\"TRUE\",\"FALSE\",\"S:hi\"]", "TRUE,FALSE,FALSE,S:abc,TRUE,FALSE,S:hi");
  const r5 = xarStT10Run5(td, "t10_mod", sMod, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cppVecI64, "[5, 97, 1007]", "5,97,1007", "[5,97,1007]", "5,97,1007");
  const pDup = xarParseLisp(sDup);
  const r6 = (
    (head(pDup) === null)
      ? [null, "t10_dup:parse-err"]
      : (() => {
        const fs = tail(pDup);
        return xarStMRenderSrc(sDup, fs, py("py")(js("js"), ts("ts"), erl("erl"), cpp("cpp")), (() => {
          const okPy = xarStRunPy(td, "t10_dup-py", py, "make_point = Point\nmake_vec2 = Vec2\npoint_x = lambda p: p.x\npoint_y = lambda p: p.y\nvec2_x = lambda v: v.x\nvec2_y = lambda v: v.y\nprint(main())", "[-7, 5, 7]");
          const okJs = xarStRunJs(td, "t10_dup-js", js, "const makePoint=(x,y)=>new Point(x,y), makeVec2=(x,y)=>new Vec2(x,y), pointX=p=>p.x, pointY=p=>p.y, vec2X=v=>v.x, vec2Y=v=>v.y; console.log(main().map(String).join(','));", "-7,5,7");
          const okTsTxt = xarStMChk(ts, _has("ambiguous TypeScript struct dispatch for cmp: Point, Vec2"), _no("export const cmp ="));
          const okTsRun = xarStRunTs(td, "t10_dup-ts", ts, ("const makePoint=(x:bigint,y:bigint):Point=>({x,y}), makeVec2=(x:bigint,y:bigint):Vec2=>({x,y}), pointX=(p:Point)=>p.x, pointY=(p:Point)=>p.y, vec2X=(v:Vec2)=>v.x, vec2Y=(v:Vec2)=>v.y;\n" + "let e1='', e2='';\n" + "try { cmp(makePoint(1n,2n), makePoint(5n,5n)); } catch (e: any) { e1 = e.message; }\n" + "try { cmp(makeVec2(2n,3n), makeVec2(1n,1n)); } catch (e: any) { e2 = e.message; }\n" + "console.log(String(cmp(10n,3n)) + '|' + String(e1.includes('ambiguous')) + '|' + String(e2.includes('ambiguous')));\n"), "7|true|true");
          const okErl = xarStRunErl(td, "t10_dup-erl", erl, "alien_mod:main()", "[-7,5,7]");
          const okCpp = xarStRunCppOne(td, "t10_dup_cpp", cpp, cppVecI64, "-7,5,7");
          const ok6 = (
            al_truthy(okPy)
              ? (
                al_truthy(okJs)
                  ? (al_truthy(okTsTxt) ? (al_truthy(okTsRun) ? (al_truthy(okErl) ? okCpp : null) : null) : null)
                  : null
              )
              : null
          );
          return [
            ok6,
            ("t10_dup=" + (al_truthy(okPy) ? "P" : "p") + (al_truthy(okJs) ? "J" : "j") + ((al_truthy(okTsTxt) && al_truthy(okTsRun)) ? "T" : "t") + (al_truthy(okErl) ? "E" : "e") + (al_truthy(okCpp) ? "C" : "c"))
          ];
        })());
      })()
  );
  const ok = (
    al_truthy(al_at(r1, 0n))
      ? (
        al_truthy(al_at(r2, 0n))
          ? (
            al_truthy(al_at(r3, 0n))
              ? (al_truthy(al_at(r4, 0n)) ? (al_truthy(al_at(r5, 0n)) ? al_at(r6, 0n) : null) : null)
              : null
          )
          : null
      )
      : null
  );
  const okT10 = xarStReport("t10-multi-impl-traits", ok, (
    al_truthy(ok)
      ? "sym+bool, struct+struct, multi-ADT+i64, bool+str, module-ADT, and TS identical-field fail-closed dispatch verified across Py/JS/TS/Erl/C++20"
      : (al_at(r1, 1n) + " " + al_at(r2, 1n) + " " + al_at(r3, 1n) + " " + al_at(r4, 1n) + " " + al_at(r5, 1n) + " " + al_at(r6, 1n))
  ));
  const okMod = xarStT9cModTraits(td);
  return (al_truthy(okT10) ? okMod : null);
}

/** Validate and execute a rendered Go program with `go build` (printing `goCheck(7, 2)`), reporting `[SKIP]` if `go` is absent. */
/** @caps (!io !fs !exec) */
export function xarStRunGoEx(td: unknown, tag: string, src: string, tail_2: string, want: string): unknown {
  const gob = xarWhichCached("go", (td + "/x"));
  if (al_equal(gob, "")) {
    xarSkip("go", (tag + " go build"), (td + "/x"));
    return true;
  } else {
    const pkgLine = "package alien\n";
    const pos = stringFind(src, pkgLine, 0n);
    const mainHdr = "package main\nimport \"fmt\"\nfunc main() { fmt.Println(goCheck(7, 2)) }\n";
    const full0 = (
      (pos >= 0n)
        ? (al_sub(src, 0n, pos) + mainHdr + al_sub(src, al_wrap((pos + al_len(pkgLine))), al_len(src)))
        : src
    );
    const full = ((al_len(tail_2) > 0n) ? (full0 + "\n" + tail_2 + "\n") : full0);
    const gp = xarPathJoin(td, (tag + "_main.go"));
    const bin = xarPathJoin(td, (tag + "_bin"));
    writeFile(gp, full);
    const bres = sysExec([gob, "build", "-o", bin, gp], "");
    xarSafeUnlink(gp);
    if ((!(head(bres) === 0n))) {
      xarSafeUnlink(bin);
      return null;
    } else {
      const rres = sysExec([bin], "");
      xarSafeUnlink(bin);
      return (al_bool((head(rres) === 0n)) && al_equal(xarTrim(head(tail(rres))), want));
    }
  }
}

/** Validate and execute a rendered Go program without extra helper shims. */
/** @caps (!io !fs !exec) */
export function xarStRunGo(td: unknown, tag: string, src: string, want: string): unknown {
  return xarStRunGoEx(td, tag, src, "", want);
}

/**
 * Verify same-named struct impls across modules (`m/Pt` and `n/Pt` implementing `a/Show`) across
 * Python, JS, TS, Erlang, and Go with live execution and zero impl-record label collisions.
 */
/** @caps (!io !fs !exec) */
export function xarStT9cSameStruct(td: unknown): unknown {
  const sSameSt = ("(module a\n" + "  (export Show show)\n" + "  (trait (Show a) (show ((x a)) -> i64)))\n" + "(module m\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (x i64))\n" + "  (def mk ((x i64)) -> Pt (make-pt x))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n" + "(module n\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (u i64) (v i64))\n" + "  (def mk ((y i64)) -> Pt (make-pt y y))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n" + "(import a)\n" + "(import m :as mm)\n" + "(import n :as nn)\n" + "(def main () -> (list i64) (list (show (mm/mk 3)) (show (nn/mk 4))))\n");
  const sGoSt = ("(module a\n" + "  (export Show show)\n" + "  (trait (Show a) (show ((x a)) -> i64)))\n" + "(module m\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (x i64))\n" + "  (def mk ((x i64)) -> Pt (make-pt x))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (pt-x p) 1000))))\n" + "(module n\n" + "  (import a)\n" + "  (export Pt mk)\n" + "  (struct Pt (u i64) (v i64))\n" + "  (def mk ((y i64)) -> Pt (make-pt y y))\n" + "  (impl (Show Pt) (def show ((p Pt)) -> i64 (+ (+ (pt-u p) (pt-v p)) 100))))\n" + "(import a)\n" + "(import m :as mm)\n" + "(import n :as nn)\n" + "(def go-check ((a i64) (b i64)) -> i64 (+ (* 1000 (show (mm/mk a))) (show (nn/mk b))))\n");
  const pSt = xarParseLisp(sSameSt);
  const pGo = xarParseLisp(sGoSt);
  if (((head(pSt) === null) || (head(pGo) === null))) {
    return [null, "same_struct=parse-err"];
  } else {
    return xarStMRenderSrc(sSameSt, tail(pSt), py("py")(js("js"), ts("ts"), erl("erl")), (() => {
      const [goSrc, _a, _b, _c, _d] = xarRenderGoProgramSrc(sGoSt, tail(pGo), null);
      const fg = xarPathJoin(td, "t9c_same_struct.go");
      writeFile(fg, goSrc);
      const [okGf, _eGf] = xarValidateGo(fg);
      xarSafeUnlink(fg);
      const okPyTxt = xarHasAll(py, "class A__Show_m_pt:", "class A__Show_n_pt:");
      const okPyRun = xarStRunPy(td, "t9c_st_py", py, "m__make_pt = M__Pt\nn__make_pt = N__Pt\nm__pt_x = lambda p: p.x\nn__pt_u = lambda p: p.u\nn__pt_v = lambda p: p.v\nprint(main())", "[1003, 108]");
      const okJsTxt = xarHasAll(js, "const A__Show_m_pt =", "const A__Show_n_pt =");
      const okJsRun = xarStRunJs(td, "t9c_st_js", js, "const m__makePt=x=>new M__Pt(x), n__makePt=(u,v)=>new N__Pt(u,v), m__ptX=p=>p.x, n__ptU=p=>p.u, n__ptV=p=>p.v; console.log(main().map(String).join(','));", "1003,108");
      const okTsRun = xarStRunTs(td, "t9c_st_ts", ts, "const makePt=(a:bigint,b?:bigint):any=>b===undefined?{x:a}:{u:a,v:b}, ptX=(p:any)=>p.x, ptU=(p:any)=>p.u, ptV=(p:any)=>p.v; console.log(main().map(String).join(','));", "1003,108");
      const okErlRun = xarStRunErl(td, "t9c_st_erl", erl, "alien_mod:main()", "[1003,108]");
      const okGoTxt = xarHasAll(goSrc, "type A__ShowMPt struct{}", "type A__ShowNPt struct{}");
      const okGoRun = xarStRunGoEx(td, "t9c_st_go", goSrc, "func m__ptX(p M__Pt) int64 { return p.X }\nfunc n__ptU(p N__Pt) int64 { return p.U }\nfunc n__ptV(p N__Pt) int64 { return p.V }", "1007104");
      const ok = (
        al_truthy(okPyTxt)
          ? (
            al_truthy(okPyRun)
              ? (
                al_truthy(okJsTxt)
                  ? (
                    al_truthy(okJsRun)
                      ? (
                        al_truthy(okTsRun)
                          ? (al_truthy(okErlRun) ? (al_truthy(okGf) ? (al_truthy(okGoTxt) ? okGoRun : null) : null) : null)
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
      return [
        ok,
        ("same_struct=" + ((al_truthy(okPyTxt) && al_truthy(okPyRun)) ? "P" : "p") + ((al_truthy(okJsTxt) && al_truthy(okJsRun)) ? "J" : "j") + (al_truthy(okTsRun) ? "T" : "t") + (al_truthy(okErlRun) ? "E" : "e") + ((al_truthy(okGf) && al_truthy(okGoTxt) && al_truthy(okGoRun)) ? "G" : "g"))
      ];
    })());
  }
}

/**
 * Self-test case 46: module-scoped traits, same-name traits across modules, cross-module caller impls
 * through constrained generics (C++20 prototype hoisting), and same-named struct impls across modules
 * across all 7 targets (Python, JS, TS, Rust, Go, C++20, and Erlang) with live execution checks.
 */
/** @caps (!io !fs !exec) */
export function xarStT9cModTraits(td: unknown): unknown {
  const sExp = ("(module m\n" + "  (export Ord)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n" + "(import m)\n" + "(def main () -> (list i64) (list (cmp 7 2) (m/cmp 2 7) (cmp \"abc\" \"z\")))\n");
  const sSame = ("(module m\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n" + "(module n\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n" + "(import m :as mm)\n" + "(import n :as nn)\n" + "(def main () -> (list i64) (list (mm/cmp 7 2) (nn/cmp 7 2)))\n");
  const sCross = ("(module m\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y))))\n" + "(import m :only (Ord cmp))\n" + "(struct Box (w i64))\n" + "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n" + "(def main () -> (list i64) (list (cmp 9 4) (m/cmp 1 3) (cmp (make-box 7) (make-box 2))))\n");
  const sCallerGen = ("(module m\n" + "  (export Ord twice)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "  (def (twice (a Ord)) ((x a) (y a)) -> i64 (+ (cmp x y) (cmp x y))))\n" + "(import m)\n" + "(struct Box (w i64))\n" + "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n" + "(impl (Ord Box) (def cmp ((x Box) (y Box)) -> i64 (- (box-w x) (box-w y))))\n" + "(def main () -> (list i64) (list (twice 5 2) (twice \"abcd\" \"z\") (twice (make-box 7) (make-box 2))))\n");
  const sGo = ("(module m\n" + "  (export Ord)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "  (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y)))))\n" + "(module n\n" + "  (export Ord cmp)\n" + "  (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (+ x y))))\n" + "(import m)\n" + "(import n :as nn)\n" + "(def go-check ((a i64) (b i64)) -> i64 (+ (* 100 (cmp a b)) (+ (* 10 (m/cmp b a)) (+ (cmp \"abc\" \"z\") (nn/cmp a b)))))\n");
  const cppVecI64 = ("#include <iostream>\n" + "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"\\n\"; return 0; }");
  const r1 = xarStT10Run5(td, "t9c_mod_exp", sExp, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cppVecI64, "[5, -5, 2]", "5,-5,2", "[5,-5,2]", "5,-5,2");
  const r2 = xarStT10Run5(td, "t9c_mod_same", sSame, "print(main())", "console.log(main().map(String).join(','));", "console.log(main().map(String).join(','));", cppVecI64, "[5, 9]", "5,9", "[5,9]", "5,9");
  const r3 = xarStT10Run5(td, "t9c_mod_cross", sCross, "make_box = Box\nbox_w = lambda b: b.w\nprint(main())", "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));", "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));", cppVecI64, "[5, -2, 5]", "5,-2,5", "[5,-2,5]", "5,-2,5");
  const r4 = xarStT10Run5(td, "t9c_mod_caller_gen", sCallerGen, "make_box = Box\nbox_w = lambda b: b.w\nprint(main())", "const makeBox=(w)=>new Box(w), boxW=b=>b.w; console.log(main().map(String).join(','));", "const makeBox=(w:bigint):Box=>({w}), boxW=(b:Box)=>b.w; console.log(main().map(String).join(','));", cppVecI64, "[6, 6, 10]", "6,6,10", "[6,6,10]", "6,6,10");
  const r5 = xarStT9cSameStruct(td);
  const pSame = xarParseLisp(sSame);
  const pCross = xarParseLisp(sCross);
  const pGo = xarParseLisp(sGo);
  if (((head(pSame) === null) || (head(pCross) === null) || (head(pGo) === null))) {
    return xarStReport("t9c-mod-traits", null, "parse error in t9c-mod-traits fixtures");
  } else {
    const [rsSame, _a1, _b1, _c1, _d1] = xarRenderProgramSrc(sSame, tail(pSame), "rust", null);
    const [rsCross, _a2, _b2, _c2, _d2] = xarRenderProgramSrc(sCross, tail(pCross), "rust", null);
    const [goSrc, _a3, _b3, _c3, _d3] = xarRenderGoProgramSrc(sGo, tail(pGo), null);
    const fr = xarPathJoin(td, "t9c_mod_same.rs");
    const fg = xarPathJoin(td, "t9c_mod_traits.go");
    writeFile(fr, rsSame);
    writeFile(fg, goSrc);
    const [okRs, eRs] = xarValidateRust(fr, td);
    const [okGf, eGf] = xarValidateGo(fg);
    xarSafeUnlink(fr);
    xarSafeUnlink(fg);
    const okGoRun = xarStRunGo(td, "t9c_mod_go", goSrc, "461");
    const okRsTxt = xarHasAll(rsCross, "use crate::m::{Ord, cmp};", "impl crate::m::Ord for Box {");
    const okGoTxt = xarHasAll(
      goSrc,
      "type M__Ord[A any] interface {",
      "type N__Ord[A any] interface {",
      "type M__OrdI64 struct{}",
      "type N__OrdI64 struct{}",
      "func m__cmp(",
      "func n__cmp("
    );
    const ok = (
      al_truthy(al_at(r1, 0n))
        ? (
          al_truthy(al_at(r2, 0n))
            ? (
              al_truthy(al_at(r3, 0n))
                ? (
                  al_truthy(al_at(r4, 0n))
                    ? (
                      al_truthy(al_at(r5, 0n))
                        ? (
                          al_truthy(okRs)
                            ? (al_truthy(okGf) ? (al_truthy(okGoRun) ? (al_truthy(okRsTxt) ? okGoTxt : null) : null) : null)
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
    return xarStReport("t9c-mod-traits", ok, (
      al_truthy(ok)
        ? "module-scoped traits (export, same-name m/n, cross-module impl, caller-side generic C++20, same-named struct impls) verified live across Py/JS/TS/Erl/C++20 + rustc + gofmt + go build"
        : (al_at(r1, 1n) + " " + al_at(r2, 1n) + " " + al_at(r3, 1n) + " " + al_at(r4, 1n) + " " + al_at(r5, 1n) + " rs=" + xarOkstr(okRs, eRs) + " gofmt=" + xarOkstr(okGf, eGf) + " go-run=" + (al_truthy(okGoRun) ? "t" : "nil") + " rs-txt=" + (al_truthy(okRsTxt) ? "t" : "nil") + " go-txt=" + (al_truthy(okGoTxt) ? "t" : "nil"))
    ));
  }
}

/**
 * Executable Wave-T11 fixture: `int`/`number`/`num` signatures, single, multiple and 3-deep
 * supertraits, defaults inherited and overridden (one written with `defun`, one returning the type
 * variable from no argument), and parameterized impls over `(list a)`, nested lists and `(pair a b)`.
 */
export function xarStT11RunSrc(): unknown {
  return ("(struct Point (px i64) (py i64))\n" + "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Show a) (shw ((x a)) -> str))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(trait (Pretty a) :super ((Eq a) (Show a))\n" + "  (def pretty ((x a)) -> str (cat \"<\" (shw x) \">\"))\n" + "  (defun twice ((x a)) -> str (cat (shw x) (shw x))))\n" + "(trait (Top a) :super (Pretty a)\n" + "  (def top ((x a)) -> str (cat (pretty x) (twice x))))\n" + "(trait (Zero a)\n" + "  (zero () -> a)\n" + "  (def dup-zero () -> a (zero)))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Eq Point) (def eqv ((x Point) (y Point)) -> bool (and (= (Point-px x) (Point-px y)) (= (Point-py x) (Point-py y)))))\n" + "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (and (= (len x) (len y)) (eqv (list-head-or x 0) (list-head-or y 0)))))\n" + "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n" + "(impl (Show i64) (def shw ((x i64)) -> str (str x)))\n" + "(impl (Show Point) (def shw ((x Point)) -> str (cat \"P\" (str (Point-px x)))))\n" + "(impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> str (cat \"L\" (str (len x)))))\n" + "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "(impl (Ord Point)\n" + "  (def lt ((x Point) (y Point)) -> bool (< (Point-px x) (Point-px y)))\n" + "  (def le ((x Point) (y Point)) -> bool (<= (Point-py x) (Point-py y))))\n" + "(impl (Pretty i64))\n" + "(impl (Pretty Point) (def pretty ((x Point)) -> str (cat \"[\" (shw x) \"]\")))\n" + "(impl (Top i64))\n" + "(trait (Tag a) (tag ((x a)) -> str))\n" + "(impl (Tag num) (def tag ((x num)) -> str \"num\"))\n" + "(impl (Tag f64) (def tag ((x f64)) -> str \"f64\"))\n" + "(impl (Tag int) (def tag ((x int)) -> str \"int\"))\n" + "(impl (Zero i64) (def zero () -> i64 0))\n" + "(def (le3 (a Ord)) ((x a) (y a) (z a)) -> bool (and (le x y) (le y z)))\n" + "(def bump ((n int)) -> int (+ n 1))\n" + "(def keep ((k number)) -> number k)\n" + "(def add-num ((a num) (b num)) -> num (+ a b))\n" + "(def sq ((n int)) -> int (* n n))\n" + "(def b2i ((b bool)) -> i64 (if b 1 0))\n" + "(def main () -> (list i64)\n" + "  (let* ((p1 (make-Point 5 1)) (p2 (make-Point 1 2)) (p3 (make-Point 1 9)) (p4 (make-Point 5 2))\n" + "         ((l12 (list i64)) (list 1 2)) ((l15 (list i64)) (list 1 5)) ((l22 (list i64)) (list 2 2))\n" + "         ((n1 (list (list i64))) (list (list 1 2) (list 3))) ((n2 (list (list i64))) (list (list 9 9) (list 4))))\n" + "    (list (b2i (le 1 2)) (b2i (le 2 1)) (b2i (le 2 2)) (b2i (le p1 p2)) (b2i (le p3 p4))\n" + "          (b2i (le3 1 2 3)) (b2i (eqv l12 l15)) (b2i (eqv l12 l22)) (bump 41) (keep 7) (b2i (eqv n1 n2)) (dup-zero) (add-num 30 12))))\n" + "(def strs () -> (list str)\n" + "  (let (((l3 (list i64)) (list 1 2 3)))\n" + "    (list (pretty 7) (pretty (make-Point 3 4)) (twice 7) (twice (make-Point 3 4)) (shw l3) (top 5) (tag 42) (tag 3.5) (str (sq 3037000500)))))\n");
}

/**
 * Typed Wave-T11 fixture whose Rust, Go and C++20 views are complete programs: every rendered
 * signature (defaults, parameterized impls, `int`, `num`, `number`) is called, and `big` / `bad`
 * must fail loudly (int overflow, int mixed with f64) instead of answering wrongly.
 */
export function xarStT11TypedSrc(): unknown {
  return ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Show a) (shw ((x a)) -> i64))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(trait (Pretty a) :super ((Eq a) (Show a))\n" + "  (def pretty ((x a)) -> i64 (+ 1 (shw x)))\n" + "  (defun twice ((x a)) -> i64 (* 2 (shw x))))\n" + "(trait (Top a) :super (Pretty a)\n" + "  (def top ((x a)) -> i64 (+ (shw x) (pretty x))))\n" + "(trait (Zero a)\n" + "  (zero () -> a)\n" + "  (def unit () -> a)\n" + "  (def dup-zero () -> a (zero)))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Show i64) (def shw ((x i64)) -> i64 x))\n" + "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "(impl (Pretty i64) (def twice ((x i64)) -> i64 (* 3 x)))\n" + "(impl (Top i64))\n" + "(impl (Zero i64) (def zero () -> i64 0) (def unit () -> i64 1))\n" + "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (= (len x) (len y))))\n" + "(impl ((a Ord)) (Ord (list a)) (def lt ((x (list a)) (y (list a))) -> bool (< (len x) (len y))))\n" + "(impl ((a Eq) (b Eq)) (Eq (pair a b)) (def eqv ((x (pair a b)) (y (pair a b))) -> bool t))\n" + "(def (ge (a Ord)) ((x a) (y a)) -> bool (le y x))\n" + "(def sq ((n int)) -> int (* n n))\n" + "(def bump ((n int)) -> int (+ n 1))\n" + "(def add-num ((a num) (b number)) -> num (+ a b))\n" + "(def keep ((k number)) -> number k)\n" + "(def b2i ((b bool)) -> i64 (if b 1 0))\n" + "(def drive ((l1 (list i64)) (l2 (list i64)) (l3 (list i64)) (l4 (list i64))) -> i64\n" + "  (+ (b2i (le 1 2)) (* 10 (b2i (le 2 1))) (* 100 (b2i (eqv l1 l2))) (* 1000 (b2i (le l3 l4)))\n" + "     (pretty 7) (twice 7) (top 7) (b2i (ge 2 1)) (dup-zero) (unit)))\n" + "(def dint () -> int (bump (sq 1000)))\n" + "(def dnum () -> num (add-num (keep 30) 12))\n" + "(def big () -> int (sq (sq (sq 3037000500))))\n" + "(def bad () -> num (add-num 1 2.5))\n");
}

/**
 * Module-scoped Wave-T11 fixture: a top-level defaulting trait implemented inside one module, and a
 * defaulting trait declared, implemented and called inside another.
 */
export function xarStT11ModSrc(): unknown {
  return ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(module m1\n" + "  (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "  (impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "  (def run1 () -> bool (le 1 2)))\n" + "(module m2\n" + "  (trait (Area a)\n" + "    (area ((x a)) -> i64)\n" + "    (def dbl-area ((x a)) -> i64 (* 2 (area x))))\n" + "  (impl (Area i64) (def area ((x i64)) -> i64 (* x x)))\n" + "  (def run2 () -> i64 (dbl-area 3)))\n" + "(def main () -> i64 (if (m1/run1) (m2/run2) 0))\n");
}

/**
 * Name-collision Wave-T11 fixture: user declarations already named like every synthesized name
 * (`AlienInt`, `AlienNum`, `AlInt`, `OrdDefaults`, `Ord_i64`, `ord-default-le`).
 */
export function xarStT11ColSrc(): unknown {
  return ("(struct AlienInt (v i64))\n" + "(struct AlienNum (v i64))\n" + "(struct AlInt (v i64))\n" + "(struct OrdDefaults (v i64))\n" + "(struct Ord_i64 (v i64))\n" + "(def ord-default-le ((x i64) (y i64)) -> bool (= x y))\n" + "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (lt ((x a) (y a)) -> bool)\n" + "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))\n" + "(trait (Tag a) (def tag ((x a)) -> str (str \"AlienSelfTy fn foo<T>(x)\")))\n" + "(impl (Tag i64))\n" + "(impl ((a Tag)) (Tag (list a)) (def tag ((x (list a))) -> str (str \"fn bar<U>(y)\")))\n" + "(trait (Fmt a) (fmt ((x a)) -> i64))\n" + "(impl (Fmt int) (def fmt ((x int)) -> i64 1))\n" + "(impl (Fmt i64) (def fmt ((x i64)) -> i64 2))\n" + "(def bump ((n int)) -> int (+ n 1))\n" + "(def fmt1 () -> i64 (fmt (bump 0)))\n" + "(def keep ((k num)) -> num k)\n" + "(def main () -> i64 (if (le 1 2) (if (ord-default-le 5 5) 2 1) 0))\n");
}

/**
 * Rust driver for the typed fixture: a `main` printing every result and catching the two expected
 * panics (the view defines `al_truthy` itself).
 */
export function xarStT11RsTail(): unknown {
  return ("fn main() {\n" + "    println!(\"{}|{}|{}\", drive(vec![1, 2], vec![3, 4], vec![1, 2], vec![5, 6, 7]), dint(), dnum());\n" + "    std::panic::set_hook(Box::new(|_| {}));\n" + "    println!(\"{}|{}\", if std::panic::catch_unwind(|| big()).is_err() { \"overflow\" } else { \"wrapped\" },\n" + "             if std::panic::catch_unwind(|| bad()).is_err() { \"mixed\" } else { \"silent\" });\n" + "}\n");
}

/** C++20 driver for the typed fixture, catching the two expected exceptions. */
export function xarStT11CppTail(): unknown {
  return ("#include <iostream>\n" + "int main() {\n" + "  std::cout << drive({1, 2}, {3, 4}, {1, 2}, {5, 6, 7}) << \"|\" << dint() << \"|\" << dnum().iv << \"\\n\";\n" + "  const char* a = \"wrapped\"; const char* b = \"silent\";\n" + "  try { (void)big(); } catch (const std::overflow_error&) { a = \"overflow\"; }\n" + "  try { (void)bad(); } catch (const std::domain_error&) { b = \"mixed\"; }\n" + "  std::cout << a << \"|\" << b << \"\\n\";\n" + "  return 0;\n" + "}\n");
}

/**
 * Compile a rendered Rust program plus `tail` into a binary with `rustc` and compare its stdout with
 * `want` (reporting `[SKIP]` when `rustc` is absent).
 */
/** @caps (!io !fs !exec) */
export function xarStRunRust(td: unknown, stem: unknown, rs: unknown, tail_2: unknown, want: unknown): unknown {
  const rc = xarWhichCached("rustc", td);
  if (al_equal(rc, "")) {
    xarSkip("rustc", (stem + " rust run"), (td + "/x"));
    return true;
  } else {
    const src = xarPathJoin(td, (stem + ".rs"));
    const exe = xarPathJoin(td, (stem + "_bin"));
    const _w = writeFile(src, (rs + "\n" + tail_2));
    const cr = sysExec([rc, "--edition=2021", "-o", exe, src], "");
    xarSafeUnlink(src);
    if ((!(head(cr) === 0n))) {
      print(("  " + stem + " rustc: " + xarTrim(nth(2n, cr))));
      return null;
    } else {
      const rr = sysExec([exe], "");
      xarSafeUnlink(exe);
      return (al_bool((head(rr) === 0n)) && al_equal(xarTrim(head(tail(rr))), want));
    }
  }
}

/**
 * Type-check a rendered Go file as a real module with `go build` and `go vet` (offline, local
 * toolchain), reporting `[SKIP]` when `go` is absent.
 */
/** @caps (!io !fs !exec) */
export function xarStGoBuild(td: unknown, stem: unknown, goSrc: unknown): unknown {
  const gob = xarWhichCached("go", td);
  if (al_equal(gob, "")) {
    xarSkip("go", (stem + " go build"), (td + "/x"));
    return true;
  } else {
    const dir = xarPathJoin(td, (stem + "_go"));
    const _m = sysMkdir(dir);
    const _a = writeFile(xarPathJoin(dir, "go.mod"), ("module " + stem + "\n\ngo 1.21\n"));
    const _b = writeFile(xarPathJoin(dir, "view.go"), goSrc);
    const sh = "cd \"$2\" && export GOFLAGS=-mod=mod GOTOOLCHAIN=local GOPROXY=off && \"$1\" build ./... && \"$1\" vet ./...";
    const r = sysExec(["/bin/sh", "-c", sh, "_", gob, dir], "");
    sysExec(["/bin/rm", "-rf", "--", dir], "");
    if ((head(r) === 0n)) {
      return true;
    } else {
      print(("  " + stem + " go build/vet: " + xarTrim((nth(1n, r) + nth(2n, r)))));
      return null;
    }
  }
}

/**
 * Assert the Python view: `Protocol` supertrait bases, concrete default methods, inherited-default
 * stubs, a monomorphized return-only default, PEP 695 constrained impl classes, checked `num` math.
 */
export function xarStT11PyOk(py: unknown): unknown {
  return xarStMChk(py, _has(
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
    "raise TypeError(\"Alien num arithmetic: cannot mix int and f64\")"
  ), _no(":super", ":alien"));
}

/** Assert the JavaScript view: JSDoc `@see` supertrait links, frozen defaults companions and stubs. */
export function xarStT11JsOk(js: unknown): unknown {
  return xarStMChk(js, _has(
    " * @see Eq supertrait: every Ord impl also implements Eq<A>",
    " * @see Show supertrait: every Pretty impl also implements Show<A>",
    "const OrdDefaults = Object.freeze({ le: ordDefaultLe });",
    "const PrettyDefaults = Object.freeze({ pretty: prettyDefaultPretty, twice: prettyDefaultTwice });",
    "function ordI64Le(x, y) {\n  return ordDefaultLe(x, y);",
    "@template A @type {Eq<readonly A[]>} */",
    "/** @param {(bigint | number)} k @returns {(bigint | number)} */"
  ), _no(":super", ":alien"));
}

/**
 * Assert the TypeScript view: `extends` interfaces, impl objects that also expose their supertrait
 * methods through lazy getters (plain and in generic factories), defaults companions, exact types.
 */
export function xarStT11TsOk(ts: unknown): unknown {
  return xarStMChk(ts, _has(
    "export interface Ord<A = unknown> extends Eq<A> {",
    "export interface Pretty<A = unknown> extends Eq<A>, Show<A> {",
    "export interface Top<A = unknown> extends Pretty<A> {",
    "export const OrdDefaults = { le: ordDefaultLe } as const;",
    "const Ord_i64: Ord<bigint> = { get eqv() { return Eq_i64.eqv; }, lt: ordI64Lt, le: ordI64Le };",
    "const Pretty_i64: Pretty<bigint> = { get eqv() { return Eq_i64.eqv; }, get shw() { return Show_i64.shw; }, ",
    "const Top_i64: Top<bigint> = { get pretty() { return Pretty_i64.pretty; }, ",
    "const Eq_list_a = <A extends Eq>(): Eq<readonly A[]> => ({ eqv: eqListAEqv });",
    "export function bump(n: bigint): bigint {",
    "export function keep(k: (bigint | number)): (bigint | number) {"
  ), _no(":super", ":alien"));
}

/**
 * Assert the Rust typed view: checked `int` / `num` preamble stating the i128 limit, transitive
 * supertrait calls through `Self::`, a concrete forwarder for a non-dispatching method, and
 * `impl<...>` blocks that never strip a method's own generics or touch string literals.
 */
export function xarStT11RsOk(rs: unknown): unknown {
  return xarStMChk(rs, _has(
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
    "    add_num(keep(al_num_from(30)), al_num_from(12))"
  ), _no("AlienSelfTy", "default_", "bigint("));
}

/**
 * Assert the Go typed view: checked 64-bit `AlInt`, embedded supertrait interfaces, the embeddable
 * defaults struct, impl structs embedding supertrait impls (with type arguments) and defaults,
 * `any` forwarders and unconstrained generics with a requires note.
 */
export function xarStT11GoOk(go: unknown): unknown {
  return xarStMChk(go, _has(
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
    "func ge[A any](x A, y A) bool {"
  ), _no("math/big", "*big.Int", "func (OrdI64) le("));
}

/** Assert the Erlang view: supertrait and optional-callback notes, stub forwarding, `number()` specs. */
export function xarStT11ErlOk(erl: unknown): unknown {
  return xarStMChk(erl, _has(
    "% Supertraits: Eq (every Ord impl also implements each).",
    "% Supertraits: Eq, Show (every Pretty impl also implements each).",
    "% -optional_callbacks([le/2]).",
    "% Defaults: an impl omitting a method falls back to ord_default_le/2.",
    "ord_i64_le(X, Y) ->\n    ord_default_le(X, Y).",
    "% -spec keep(number()) -> number().",
    "al_num_add(A, B) -> erlang:error({badarith, {cannot_mix_int_and_f64, A, B}})."
  ), _no(":super", ":alien"));
}

/**
 * Assert the C++20 typed view: the checked `AlInt` preamble, supertrait-conjoined concepts, and
 * parameterized impl overloads declared unconstrained above the concept that must see them.
 */
export function xarStT11CppOk(cpp: unknown): unknown {
  return (
    al_truthy(xarStMChk(cpp, _has(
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
      "[[nodiscard]] int64_t unit();"
    ), _no(":super")))
      ? al_bool((stringFind(cpp, "[[nodiscard]] bool eqv(std::vector<A> x, std::vector<A> y);", 0n) < stringFind(cpp, "concept Eq = ", 0n)))
      : null
  );
}

/** Assert both compact paths keep `:super`, `defun` defaults and parameterized impl headers verbatim. */
export function xarStT11CmpOk(cmpSrc: unknown, cmpAst: unknown): unknown {
  return (
    al_truthy(xarHasAll(
      cmpSrc,
      "(trait (Ord a) :super (Eq a)",
      "(trait (Pretty a) :super ((Eq a) (Show a))",
      "  (def le ((x a) (y a)) -> bool (if (eqv x y) t (lt x y))))",
      "twice ((x a)) -> str (cat (shw x) (shw x))))",
      "(impl ((a Eq)) (Eq (list a))",
      "(impl ((a Eq) (b Eq)) (Eq (pair a b))",
      "(def keep ((k number)) -> number k)"
    ))
      ? xarHasAll(
        cmpAst,
        "(trait (ord a) :super (eq a)",
        "(trait (pretty a) :super ((eq a) (show a))",
        "(impl ((a eq)) (eq (list a))",
        "(def bump ((n int)) -> int"
      )
      : null
  );
}

/** Render one source to a target, returning only the output text. */
// local
function xarStT11R(src: unknown, lang: string): unknown {
  const pres = xarParseLisp(src);
  if ((head(pres) === null)) {
    return "";
  } else {
    return xarStMRs(src, tail(pres), lang, null);
  }
}

/**
 * Run the executable fixture on Python, JavaScript, TypeScript, Erlang and C++20 (C++20's 64-bit
 * view must throw on the exact 2^63-scale square that the other targets print).
 */
/** @caps (!io !fs !exec) */
export function xarStT11RunCheck(td: unknown): unknown {
  const src = xarStT11RunSrc();
  const want = "1,0,1,1,0,1,1,0,42,7,0,0,42|<7>,[P3],77,P3P3,L3,<5>55,int,f64,9223372037000250000";
  const py = xarStT11R(src, "py");
  const js = xarStT11R(src, "js");
  const ts = xarStT11R(src, "ts");
  const erl = xarStT11R(src, "erl");
  const cpp = xarStT11R(src, "cpp");
  const okPy = xarStRunPy(td, "t11v2-py", py, "make_point = Point\npoint_px = lambda p: p.px\npoint_py = lambda p: p.py\nprint(','.join(map(str, main())) + '|' + ','.join(strs()))", want);
  const okJs = xarStRunJs(td, "t11v2-js", js, "const makePoint=(px,py)=>new Point(px,py), pointPx=p=>p.px, pointPy=p=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));", want);
  const okTs = xarStRunTs(td, "t11v2-ts", ts, "const makePoint=(px:bigint,py:bigint):Point=>({px,py}), pointPx=(p:Point)=>p.px, pointPy=(p:Point)=>p.py; console.log(main().map(String).join(',') + '|' + strs().join(','));", want);
  const okErl1 = xarStRunErl(td, "t11v2-erl1", erl, "alien_mod:main()", "[1,0,1,1,0,1,1,0,42,7,0,0,42]");
  const okErl2 = xarStRunErl(td, "t11v2-erl2", erl, "alien_mod:strs()", "[\"<7>\",\"[P3]\",\"77\",\"P3P3\",\"L3\",\"<5>55\",\"int\",\"f64\",\"9223372037000250000\"]");
  const okCpp = xarStRunCppOne(td, "t11v2_run", cpp, ("#include <iostream>\n" + "int main() { auto v = main_(); for (size_t i = 0; i < v.size(); ++i) std::cout << (i ? \",\" : \"\") << v[i]; std::cout << \"|\"; try { (void)strs(); std::cout << \"wrapped\"; } catch (const std::overflow_error&) { std::cout << \"overflow\"; } std::cout << \"\\n\"; return 0; }"), "1,0,1,1,0,1,1,0,42,7,0,0,42|overflow");
  const txt = (
    al_truthy(xarStT11PyOk(py))
      ? (al_truthy(xarStT11JsOk(js)) ? (al_truthy(xarStT11TsOk(ts)) ? xarStT11ErlOk(erl) : null) : null)
      : null
  );
  const ok = (
    al_truthy(okPy)
      ? (
        al_truthy(okJs)
          ? (
            al_truthy(okTs)
              ? (al_truthy(okErl1) ? (al_truthy(okErl2) ? (al_truthy(okCpp) ? txt : null) : null) : null)
              : null
          )
          : null
      )
      : null
  );
  return [
    ok,
    ("run:" + xarStMFlags("py"(okPy), "js"(okJs), "ts"(okTs), "erl"((al_truthy(okErl1) ? okErl2 : null)), "cpp"(okCpp), "txt"(txt)))
  ];
}

/**
 * Compile and run the typed fixture's Rust and C++20 views (every signature called; overflow and
 * mixed arithmetic caught) and `go build` + `go vet` its Go view.
 */
/** @caps (!io !fs !exec) */
export function xarStT11TypedCheck(td: unknown): unknown {
  const src = xarStT11TypedSrc();
  const want = "1147|1000001|42\noverflow|mixed";
  const rs = xarStT11R(src, "rust");
  const go = xarStT11R(src, "go");
  const cpp = xarStT11R(src, "cpp");
  const okRs = xarStRunRust(td, "t11v2_typed", rs, xarStT11RsTail(), want);
  const okGo = xarStGoBuild(td, "t11v2typed", go);
  const okCpp = xarStRunCppOne(td, "t11v2_typed_cpp", cpp, xarStT11CppTail(), want);
  const txt = (al_truthy(xarStT11RsOk(rs)) ? (al_truthy(xarStT11GoOk(go)) ? xarStT11CppOk(cpp) : null) : null);
  const ok = (al_truthy(okRs) ? (al_truthy(okGo) ? (al_truthy(okCpp) ? txt : null) : null) : null);
  return [
    ok,
    (" typed:" + xarStMFlags("rs"(okRs), "go"(okGo), "cpp"(okCpp), "rs-c"(xarStT11RsOk(rs)), "go-c"(xarStT11GoOk(go)), "cpp-c"(xarStT11CppOk(cpp))))
  ];
}

/**
 * Run the module-scoped fixture on Python, JavaScript, Erlang and C++20 (`18`), `go build` its Go
 * view, and check that the TypeScript view homes the shared default beside the module's impls.
 */
/** @caps (!io !fs !exec) */
export function xarStT11ModCheck(td: unknown): unknown {
  const src = xarStT11ModSrc();
  const py = xarStT11R(src, "py");
  const js = xarStT11R(src, "js");
  const ts = xarStT11R(src, "ts");
  const erl = xarStT11R(src, "erl");
  const cpp = xarStT11R(src, "cpp");
  const go = xarStT11R(src, "go");
  const okPy = xarStRunPy(td, "t11v2-mod-py", py, "print(main())", "18");
  const okJs = xarStRunJs(td, "t11v2-mod-js", js, "console.log(String(main()));", "18");
  const okErl = xarStRunErl(td, "t11v2-mod-erl", erl, "alien_mod:main()", "18");
  const okCpp = xarStRunCppOne(td, "t11v2_mod_cpp", cpp, "#include <iostream>\nint main() { std::cout << main_() << \"\\n\"; return 0; }", "18");
  const okGo = xarStGoBuild(td, "t11v2mod", go);
  const okTs = xarStMChk(ts, _has(
    "export namespace m1 {",
    "    return ordDefaultLe(x, y);",
    "  function ordDefaultLe<A extends Ord>(x: A, y: A): boolean {",
    "export namespace m2 {",
    "  export const AreaDefaults = { dblArea: areaDefaultDblArea } as const;"
  ), _no("m1.ordDefaultLe"));
  const ok = (
    al_truthy(okPy)
      ? (
        al_truthy(okJs)
          ? (al_truthy(okErl) ? (al_truthy(okCpp) ? (al_truthy(okGo) ? okTs : null) : null) : null)
          : null
      )
      : null
  );
  return [
    ok,
    (" mod:" + xarStMFlags("py"(okPy), "js"(okJs), "erl"(okErl), "cpp"(okCpp), "go"(okGo), "ts-c"(okTs)))
  ];
}

/**
 * Check that every synthesized name steps around the user's declarations in all 7 targets (fresh
 * `AlienInt2`, `AlInt2`, `OrdDefaults2`, `Ord_i642`, `ord-default-le2`), running or compiling each
 * view, that `--annotate` shows user source only, and that names merely mentioned in a string or
 * comment emit no alias, helper or import.
 */
/** @caps (!io !fs !exec) */
export function xarStT11ColCheck(td: unknown): unknown {
  const src = xarStT11ColSrc();
  const forms = tail(xarParseLisp(src));
  const py = xarStT11R(src, "py");
  const js = xarStT11R(src, "js");
  const ts = xarStT11R(src, "ts");
  const erl = xarStT11R(src, "erl");
  const cpp = xarStT11R(src, "cpp");
  const go = xarStT11R(src, "go");
  const rs = xarStT11R(src, "rust");
  const pyAnn = xarStMRs(src, forms, "py", true);
  const okPy = xarStRunPy(td, "t11v2-col-py", py, "print(str(main()) + ' ' + str(fmt1()))", "2 1");
  const okJs = xarStRunJs(td, "t11v2-col-js", js, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1");
  const okTs = xarStRunTs(td, "t11v2-col-ts", ts, "console.log(String(main()) + ' ' + String(fmt1()));", "2 1");
  const okErl = xarStRunErl(td, "t11v2-col-erl", erl, "{alien_mod:main(), alien_mod:fmt1()}", "{2,1}");
  const okCpp = xarStRunCppOne(td, "t11v2_col_cpp", cpp, "#include <iostream>\nint main() { std::cout << main_() << \" \" << fmt1() << \"\\n\"; return 0; }", "2 1");
  const okGo = xarStGoBuild(td, "t11v2col", go);
  const okRs = (() => {
    const [ok, _e] = xarStMVal(td, "t11v2_col.rs", rs, "rust");
    return ok;
  })();
  const txt = (
    al_truthy(xarHasAll(
      rs,
      "pub type AlienInt2 = i128;",
      "pub enum AlienNum2 {",
      "pub struct AlienInt {",
      "        (\"AlienSelfTy fn foo<T>(x)\").to_string()",
      "        (\"fn bar<U>(y)\").to_string()",
      "impl Fmt for AlienInt2 {"
    ))
      ? (
        al_truthy(xarHasAll(
          go,
          "type AlInt2 = int64",
          "type OrdDefaults2[A any] struct{}",
          "func bump(n AlInt2) AlInt2 {"
        ))
          ? (
            al_truthy(xarHasAll(cpp, "using AlInt2 = int64_t;", "struct AlInt {"))
              ? (
                al_truthy(xarHasAll(
                  ts,
                  "export const OrdDefaults2 = { le: ordDefaultLe2 } as const;",
                  "const Ord_i642: Ord<bigint> = {"
                ))
                  ? (
                    al_truthy(xarHasAll(
                      py,
                      "class Ord_i642:",
                      "def ord_default_le2[A: Ord](x: A, y: A) -> bool:",
                      "def ord_default_le(x: int, y: int) -> bool:"
                    ))
                      ? xarHasAll(erl, "ord_default_le2(X, Y) ->", "ord_default_le(X, Y) ->")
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
  const m1src = (";; *big.Int AlienInt AlienNum AlInt\n" + "(def s () -> str \"*big.Int AlienInt AlienNum AlInt al_int_add( alIntAdd( al_num_add(\")\n");
  const m1 = (
    al_truthy(xarStMHasNone(xarStT11R(m1src, "rust"), "pub type AlienInt", "pub enum AlienNum", "pub fn al_int_add"))
      ? (
        al_truthy(xarStMHasNone(xarStT11R(m1src, "cpp"), "using AlInt", "inline AlInt al_int_add"))
          ? (
            al_truthy(xarStMHasNone(xarStT11R(m1src, "go"), "type AlInt", "math/big", "func alIntAdd"))
              ? xarStMHasNone(xarStT11R(m1src, "py"), "def al_num_add")
              : null
          )
          : null
      )
      : null
  );
  const ann = xarStMChk(pyAnn, _has(
    "# Alien: (def bump ((n int)) -> int (+ n 1))",
    "# Alien: (impl (ord i64) (def lt ((x i64) (y i64)) -> bool (< x y)))"
  ), _no("Alien: (def- ", ":alien", "al-int"));
  const ok = (
    al_truthy(okPy)
      ? (
        al_truthy(okJs)
          ? (
            al_truthy(okTs)
              ? (
                al_truthy(okErl)
                  ? (
                    al_truthy(okCpp)
                      ? (
                        al_truthy(okGo)
                          ? (al_truthy(okRs) ? (al_truthy(txt) ? (al_truthy(ann) ? m1 : null) : null) : null)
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
  return [
    ok,
    (" col:" + xarStMFlags("py"(okPy), "js"(okJs), "ts"(okTs), "erl"(okErl), "cpp"(okCpp), "go"(okGo), "rs"(okRs), "txt"(txt), "ann"(ann), "ast-only"(m1)))
  ];
}

/**
 * Self-test case 46 (check 50): Wave-T11 exact numerics (`int`, `num`, `number`), `:super`
 * supertraits (single, multiple, 3-deep), default trait methods inherited and overridden (`def` and
 * `defun`), and parameterized impls (list, nested list, pair) across all 8 targets. Executable
 * views run to identical values under python3, node, Node TS stripping, erl and g++ -std=c++20;
 * the typed Rust view is compiled and run with every signature called, the Go views pass `go build`
 * and `go vet`, int overflow and int/f64 mixing fail loudly, module-scoped traits and name collisions
 * are rendered correctly, and both compact paths round-trip.
 */
/** @caps (!io !fs !exec) */
export function xarStT11IntNumTraitsV2(td: unknown): unknown {
  const r1 = xarStT11RunCheck(td);
  const r2 = xarStT11TypedCheck(td);
  const r3 = xarStT11ModCheck(td);
  const r4 = xarStT11ColCheck(td);
  const src = xarStT11RunSrc();
  const forms = tail(xarParseLisp(src));
  const cmpOk = xarStMRenderSrc(src, forms, cmpSrc(_cmpSrc)(cmpAst(_cmp)), xarStT11CmpOk(cmpSrc, cmpAst));
  const ok = (
    al_truthy(al_at(r1, 0n))
      ? (
        al_truthy(al_at(r2, 0n))
          ? (al_truthy(al_at(r3, 0n)) ? (al_truthy(al_at(r4, 0n)) ? cmpOk : null) : null)
          : null
      )
      : null
  );
  return xarStReport("t11-int-num-traits-v2", ok, (
    al_truthy(ok)
      ? "int/num/number, :super (single, multiple, 3-deep), def+defun defaults inherited/overridden, list/nested/pair parameterized impls: py/js/ts/erl/c++20 run=1,0,1,1,0,1,1,0,42,7,0,0,42|..., rust+c++20 typed run=1147|1000001|42 with overflow|mixed caught, go build+vet, modules, name collisions, annotate and compact ok"
      : (al_at(r1, 1n) + al_at(r2, 1n) + al_at(r3, 1n) + al_at(r4, 1n) + " cmp=" + (al_truthy(cmpOk) ? "t" : "nil"))
  ));
}

/**
 * Wave-T11 review fixture [Tools-C1]: two modules each declaring a same-name defaulting trait
 * (`Ord`, whose `le` default returns a different constant) and a same-labelled impl target
 * (`Point`, whose `Shape` impls carry different method sets), the two shapes a trait table keyed by
 * bare trait name bound to the wrong module.
 */
export function xarStT11FixScopeSrc(): unknown {
  return ("(module ma\n" + "  (struct Point (px i64))\n" + "  (trait (Ord a)\n" + "    (cmp ((x a) (y a)) -> i64)\n" + "    (def le ((x a) (y a)) -> i64 111))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n" + "  (trait (Shape a)\n" + "    (area ((x a)) -> i64)\n" + "    (def dbl ((x a)) -> i64 (* 2 (area x))))\n" + "  (impl (Shape Point) (def area ((x Point)) -> i64 7))\n" + "  (def run () -> i64 (le 1 2)))\n" + "(module mb\n" + "  (struct Point (px i64))\n" + "  (trait (Ord a)\n" + "    (cmp ((x a) (y a)) -> i64)\n" + "    (def le ((x a) (y a)) -> i64 999))\n" + "  (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n" + "  (trait (Shape a)\n" + "    (area ((x a)) -> i64)\n" + "    (def dbl ((x a)) -> i64 (* 3 (area x)))\n" + "    (def trip ((x a)) -> i64 (* 30 (area x))))\n" + "  (impl (Shape Point) (def area ((x Point)) -> i64 5))\n" + "  (def run () -> i64 (le 1 2)))\n" + "(def main () -> i64 (ma/run))\n" + "(def main2 () -> i64 (mb/run))\n");
}

/**
 * Assert every code target binds each module's impl to that module's own default and leaves `ma`'s
 * same-labelled `Point` impl without `mb`'s extra `trip` method.
 */
// local
function xarStT11FixScopeText(py: unknown, js: unknown, ts: unknown, go: unknown, rs: unknown, erl: unknown, cpp: unknown): boolean {
  return (
    al_truthy(xarStMChk(py, _has(
      "def ma__ord_default_le[A: Ma__Ord](x: A, y: A) -> int:\n    return 111",
      "def mb__ord_default_le[A: Mb__Ord](x: A, y: A) -> int:\n    return 999",
      "def ma__ord_i64_le(x: int, y: int) -> int:\n    return ma__ord_default_le(x, y)",
      "def mb__ord_i64_le(x: int, y: int) -> int:\n    return mb__ord_default_le(x, y)"
    ), _no("ma__shape_default_trip", "ma__shape_point_trip", "ma__ord_default_le2")))
      ? (
        al_truthy(xarStMChk(js, _has(
          "function ma__ordDefaultLe(x, y) {\n  return 111n;",
          "function mb__ordDefaultLe(x, y) {\n  return 999n;",
          "const Ma__ShapeDefaults = Object.freeze({ dbl: ma__shapeDefaultDbl });",
          "const Mb__ShapeDefaults = Object.freeze({ dbl: mb__shapeDefaultDbl, trip: mb__shapeDefaultTrip });"
        ), _no("ma__shapeDefaultTrip", "ma__shapePointTrip")))
          ? (
            al_truthy(xarStMChk(ts, _has(
              "export namespace ma {",
              "export namespace mb {",
              "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 111n;",
              "  function ordDefaultLe<A extends Ord>(x: A, y: A): bigint {\n    return 999n;",
              "  export const ShapeDefaults = { dbl: shapeDefaultDbl } as const;",
              "  export const ShapeDefaults = { dbl: shapeDefaultDbl, trip: shapeDefaultTrip } as const;"
            ), _no("ma.ordDefaultLe", "mb.ordDefaultLe")))
              ? (
                al_truthy(xarStMChk(go, _has(
                  "func ma__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 111",
                  "func mb__ordDefaultLe[A any](x A, y A) int64 {\n\treturn 999",
                  "func (Ma__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn ma__ordDefaultLe(x, y)",
                  "func (Mb__OrdDefaults[A]) le(x A, y A) int64 {\n\treturn mb__ordDefaultLe(x, y)",
                  "\tMa__ShapeDefaults[Ma__Point]",
                  "\tMb__ShapeDefaults[Mb__Point]"
                ), _no("func (Ma__ShapeDefaults[A]) trip(", "ma__shapeDefaultTrip")))
                  ? (
                    al_truthy(xarStMChk(rs, _has(
                      "pub mod ma {",
                      "pub mod mb {",
                      "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            111",
                      "        fn le(x: Self, y: Self) -> i64 where Self: Sized + Clone {\n            999",
                      "            (2 * Self::area(x.clone()))",
                      "            (3 * Self::area(x.clone()))"
                    ), _no("ma::ord_default_le")))
                      ? (
                        al_truthy(xarStMChk(erl, _has(
                          "ma__ord_default_le(X, Y) ->\n    111.",
                          "mb__ord_default_le(X, Y) ->\n    999.",
                          "ma__ord_i64_le(X, Y) ->\n    ma__ord_default_le(X, Y).",
                          "mb__ord_i64_le(X, Y) ->\n    mb__ord_default_le(X, Y)."
                        ), _no("ma__shape_default_trip", "ma__shape_point_trip")))
                          ? xarStMChk(cpp, _has(
                            "namespace ma {",
                            "namespace mb {",
                            "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{111};",
                            "[[nodiscard]] int64_t ord_default_le([[maybe_unused]] A x, [[maybe_unused]] A y) {\n  return int64_t{999};",
                            "[[nodiscard]] int64_t shape_default_trip(A x);"
                          ), _no("}  // namespace ma\n\nnamespace mb {\n\n[[nodiscard]] int64_t trip(Point x);\n[[nodiscard]] int64_t quad("))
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
}

/**
 * Self-test case 47 (check 50): Wave-T11 adversarial review finding Tools-C1. Two modules declaring
 * same-name traits and same-labelled impl targets must bind each module to its own default and its
 * own method set across all 7 code targets; Python, JavaScript, Erlang and C++20 run `111,999` and
 * the Go and Rust views build.
 */
/** @caps (!io !fs !exec) */
export function xarStT11FixModTraitScope(td: unknown): unknown {
  const src = xarStT11FixScopeSrc();
  const py = xarStT11R(src, "py");
  const js = xarStT11R(src, "js");
  const ts = xarStT11R(src, "ts");
  const go = xarStT11R(src, "go");
  const rs = xarStT11R(src, "rust");
  const erl = xarStT11R(src, "erl");
  const cpp = xarStT11R(src, "cpp");
  const okPy = xarStRunPy(td, "t11fix-scope-py", py, "print(str(main()) + ',' + str(main2()))", "111,999");
  const okJs = xarStRunJs(td, "t11fix-scope-js", js, "console.log(String(main()) + ',' + String(main2()));", "111,999");
  const okErl = xarStRunErl(td, "t11fix-scope-erl", erl, "{alien_mod:main(), alien_mod:main2()}", "{111,999}");
  const okCpp = xarStRunCppOne(td, "t11fix_scope_cpp", cpp, "#include <iostream>\nint main() { std::cout << main_() << \",\" << main2() << \"\\n\"; return 0; }", "111,999");
  const okGo = xarStGoBuild(td, "t11fixscope", go);
  const okRs = (() => {
    const [ok, _e] = xarStMVal(td, "t11fix_scope.rs", rs, "rust");
    return ok;
  })();
  const txt = xarStT11FixScopeText(py, js, ts, go, rs, erl, cpp);
  const ok = (
    al_truthy(okPy)
      ? (
        al_truthy(okJs)
          ? (
            al_truthy(okErl)
              ? (al_truthy(okCpp) ? (al_truthy(okGo) ? (al_truthy(okRs) ? txt : null) : null) : null)
              : null
          )
          : null
      )
      : null
  );
  return xarStReport("t11-fix-mod-trait-scope", ok, (
    al_truthy(ok)
      ? "same-name module traits and same-labelled impl targets bind per module across py/js/ts/go/rust/erl/c++20: py/js/erl/c++20 run=111,999, go build+vet, rustc ok"
      : ("scope:" + xarStMFlags("py"(okPy), "js"(okJs), "erl"(okErl), "cpp"(okCpp), "go"(okGo), "rs"(okRs), "txt"(txt)))
  ));
}

/**
 * Wave-T11 review fixture [Tools-H6]: a trait default method whose body is an `(or ...)` over
 * non-boolean-headed calls, plus a parameterized impl body doing the same, the shapes whose Go view
 * returned the `any`-typed `alOr` thunk from a `bool` function and whose Rust view called `al_or`
 * with no helper defined.
 */
export function xarStT11FixOrSrc(): unknown {
  return ("(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n" + "(trait (Ord a) :super (Eq a)\n" + "  (cmp ((x a) (y a)) -> i64)\n" + "  (def le ((x a) (y a)) -> bool (or (eqv x y) (< (cmp x y) 0))))\n" + "(impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n" + "(def same ((p i64) (q i64)) -> bool (= p q))\n" + "(impl ((a Eq)) (Eq (list a)) (def eqv ((x (list a)) (y (list a))) -> bool (or (same 7 7) (same 1 2))))\n" + "(def b2i ((b bool)) -> i64 (if b 1 0))\n" + "(def drive () -> i64 (+ (b2i (le 1 2)) (* 10 (b2i (le 2 2))) (* 100 (b2i (le 3 2)))))\n");
}

/**
 * Self-test case 48 (check 51): Wave-T11 adversarial review finding Tools-H6. A trait default and a
 * parameterized impl whose bodies are `(or ...)` over non-boolean-headed calls must compile on every
 * target: Go returns a native `bool` (never the `any`-typed `alOr` thunk) and the Rust preamble
 * defines the `al_or` its default-method and parameterized-impl bodies call.
 */
/** @caps (!io !fs !exec) */
export function xarStT11FixOrDefaults(td: unknown): unknown {
  const src = xarStT11FixOrSrc();
  const py = xarStT11R(src, "py");
  const js = xarStT11R(src, "js");
  const ts = xarStT11R(src, "ts");
  const go = xarStT11R(src, "go");
  const rs = xarStT11R(src, "rust");
  const erl = xarStT11R(src, "erl");
  const cpp = xarStT11R(src, "cpp");
  const okPy = xarStRunPy(td, "t11fix-or-py", py, "print(drive())", "11");
  const okJs = xarStRunJs(td, "t11fix-or-js", js, "console.log(String(drive()));", "11");
  const okTs = xarStRunTs(td, "t11fix-or-ts", ts, "console.log(String(drive()));", "11");
  const okErl = xarStRunErl(td, "t11fix-or-erl", erl, "alien_mod:drive()", "11");
  const okCpp = xarStRunCppOne(td, "t11fix_or_cpp", cpp, "#include <iostream>\nint main() { std::cout << drive() << \"\\n\"; return 0; }", "11");
  const okGo = xarStGoBuild(td, "t11fixor", go);
  const okRs = xarStRunRust(td, "t11fix_or", rs, "fn main() { println!(\"{}\", drive()); }\n", "11");
  const txt = (
    al_truthy(xarStMChk(go, _has(
      "func ordDefaultLe[A any](x A, y A) bool {\n\treturn (alTruthy(eqv(x, y)) || (cmp(x, y) < 0))",
      "func eqListAEqv[A any](x []A, y []A) bool {\n\treturn (alTruthy(same(7, 7)) || alTruthy(same(1, 2)))"
    ), _no("alOr(", "alAnd(")))
      ? (
        al_truthy(xarStMChk(rs, _has(
          "fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } }",
          "pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; }",
          "        al_or(Self::eqv(x.clone(), y.clone()), || (Self::cmp(x.clone(), y.clone()) < 0))",
          "        al_or(same(7, 7), || same(1, 2))"
        ), _no("pub fn al_or")))
          ? (
            al_truthy(xarStMChk(py, _has(
              "def al_or(a, b): return a if al_truthy(a) else b()",
              "    return al_or(eqv(x, y), lambda: al_bool((cmp(x, y) < 0)))",
              "    return al_or(same(7, 7), lambda: same(1, 2))"
            ), _no(":alien")))
              ? (
                al_truthy(xarStMChk(js, _has(
                  "const al_or = (a, b) => (al_truthy(a) ? a : b());",
                  "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                ), _no(":alien")))
                  ? (
                    al_truthy(xarStMChk(ts, _has(
                      "const al_or = (a: any, b: any) => (al_truthy(a) ? a : b());",
                      "  return al_or(same(7n, 7n), () => same(1n, 2n));"
                    ), _no(":alien")))
                      ? (
                        al_truthy(xarStMChk(erl, _has("ord_default_le(X, Y) ->\n    case eqv(X, Y) of"), _no(":alien")))
                          ? xarStMChk(cpp, _has("[[nodiscard]] bool ord_default_le(A x, A y) {\n  return (al_truthy(eqv(x, y)) || (cmp(x, y) < int64_t{0}));"), _no(":alien"))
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
  const ok = (
    al_truthy(okPy)
      ? (
        al_truthy(okJs)
          ? (
            al_truthy(okTs)
              ? (
                al_truthy(okErl)
                  ? (al_truthy(okCpp) ? (al_truthy(okGo) ? (al_truthy(okRs) ? txt : null) : null) : null)
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return xarStReport("t11-fix-or-defaults", ok, (
    al_truthy(ok)
      ? "trait default and parameterized impl bodies using (or ...) compile and run on all 7 targets: py/js/ts/erl/c++20/rust run=11, go build+vet with native bool ||, rust preamble defines al_or"
      : ("or:" + xarStMFlags("py"(okPy), "js"(okJs), "ts"(okTs), "erl"(okErl), "cpp"(okCpp), "go"(okGo), "rs"(okRs), "txt"(txt)))
  ));
}

/** Dispatch one numbered self-test case (1..48) in an isolated temp directory for `--st-case` worker subprocesses. */
/** @caps (!io !fs !exec !try) */
export function xarStRunOne(idx: unknown, td: unknown): unknown {
  switch (idx) {
    case 1n:
    {
      return xarStSynthetic(td);
    }
    case 2n:
    {
      return xarStEffectsPureByDefault(td);
    }
    case 3n:
    {
      return xarStMiniAlien(td);
    }
    case 4n:
    {
      return xarStTypedHints(td);
    }
    case 5n:
    {
      return xarStCompact();
    }
    case 6n:
    {
      return xarStContracts(td);
    }
    case 7n:
    {
      return xarStAdtAndDecreases(td);
    }
    case 8n:
    {
      return xarStSecurityFixes(td);
    }
    case 9n:
    {
      return xarStSprint234(td);
    }
    case 10n:
    {
      return xarStFidelity(td);
    }
    case 11n:
    {
      return xarStCompactFidelity();
    }
    case 12n:
    {
      return xarStModScopeAndRefinements(td);
    }
    case 13n:
    {
      return xarStBytesCase(td);
    }
    case 14n:
    {
      return xarStShadowing(td);
    }
    case 15n:
    {
      return xarStFloatLiterals(td);
    }
    case 16n:
    {
      return xarStReaderParity(td);
    }
    case 17n:
    {
      return xarStFix3(td);
    }
    case 18n:
    {
      return xarStThreadLast(td);
    }
    case 19n:
    {
      return xarStJsInts(td);
    }
    case 20n:
    {
      return xarStSymCase(td);
    }
    case 21n:
    {
      return xarStDocblocks(td);
    }
    case 22n:
    {
      return xarStGo(td);
    }
    case 23n:
    {
      return xarStErl(td);
    }
    case 24n:
    {
      return xarStR410Match(td);
    }
    case 25n:
    {
      return xarStR411Sem(td);
    }
    case 26n:
    {
      return xarStRevParity(td);
    }
    case 27n:
    {
      return xarStSol5Compact();
    }
    case 28n:
    {
      return xarStContainersAndHelpers(td);
    }
    case 29n:
    {
      return xarStWave2Typing(td);
    }
    case 30n:
    {
      return xarStSol1ShebangEof(td);
    }
    case 31n:
    {
      return xarStNeonN23N24N25(td);
    }
    case 32n:
    {
      return xarStElseOrPatterns(td);
    }
    case 33n:
    {
      return xarStT7TypesAllLangs(td);
    }
    case 34n:
    {
      return xarStReadableMultiline(td);
    }
    case 35n:
    {
      return xarStNeonR1R17(td);
    }
    case 36n:
    {
      return xarStNeonAdv12(td);
    }
    case 37n:
    {
      return xarStW8BugRender(td);
    }
    case 38n:
    {
      return xarStCpp(td);
    }
    case 39n:
    {
      return xarStT9aTypesAllLangs(td);
    }
    case 40n:
    {
      return xarStT9aFixes(td);
    }
    case 41n:
    {
      return xarStCppRegress(td);
    }
    case 42n:
    {
      return xarStT9bTypesAllLangs(td);
    }
    case 43n:
    {
      return xarStT9cTraitsAllLangs(td);
    }
    case 44n:
    {
      return xarStW10RenderGaps(td);
    }
    case 45n:
    {
      return xarStT10MultiImplTraits(td);
    }
    case 46n:
    {
      return xarStT11IntNumTraitsV2(td);
    }
    case 47n:
    {
      return xarStT11FixModTraitScope(td);
    }
    case 48n:
    {
      return xarStT11FixOrDefaults(td);
    }
    default:
    {
      return null;
    }
  }
}

/** Actor worker loop that executes assigned self-test case indices in isolated `--st-case` subprocesses and reports exit status and output to the coordinator. */
/** @caps (!actors !fs !exec !try) */
export function xarStWorker(parent: unknown, selfExe: unknown, td: unknown): unknown {
  const idx = recv();
  if ((idx === null)) {
    return null;
  } else {
    const subd = (td + "/c_" + al_str(idx));
    const _mk = sysMkdir(subd);
    const tr = xaTry(
      (() => {
        return sysExec([selfExe, "--st-case", al_str(idx), subd], "");
      })
    );
    const res = (
      (vecp(tr) && al_eq(al_at(tr, 0n), sym("ok")))
        ? al_at(tr, 1n)
        : [-1n, "", ("self-test worker exception: " + al_str(al_at(tr, 1n)))]
    );
    send(parent, [sym("ok"), self(), idx, head(res), head(tail(res)), nth(2n, res)]);
    return xarStWorker(parent, selfExe, td);
  }
}

/** Spawn and monitor `n` actor workers for parallel execution of renderer self-test cases. */
/** @caps (!actors !fs !exec !try) */
export function xarStSpawnWorkers(parent: unknown, selfExe: unknown, td: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    const pid = spawn(xarStWorker, [parent, selfExe, td]);
    monitor(pid);
    return xarStSpawnWorkers(parent, selfExe, td, al_wrap((n - 1n)), cons(pid, acc));
  }
}

/** Send each newly spawned self-test worker its initial job (or `nil` to shut down surplus workers) and track active assignments. */
/** @caps !actors */
export function xarStDispatchInit(pids: unknown, jobs: unknown, pend: unknown, active: unknown): unknown {
  if ((pids === null)) {
    return [jobs, pend, active];
  } else if ((jobs === null)) {
    send(head(pids), null);
    return xarStDispatchInit(tail(pids), null, pend, active);
  } else {
    send(head(pids), head(jobs));
    return xarStDispatchInit(tail(pids), tail(jobs), al_wrap((pend + 1n)), mapPut(active, head(pids), head(jobs)));
  }
}

/** Coordinate the parallel self-test worker pool: collect results, feed remaining jobs to idle workers, and synthesize crash failures on worker `'down` messages. */
/** @caps !actors */
export function xarStPoolLoop(rem: unknown, pend: unknown, alive: unknown, rmap: unknown, active: unknown): unknown {
  if (((pend <= 0n) && (alive <= 0n))) {
    return rmap;
  } else {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
      const wpid = nth(1n, msg);
      const cur = active.get(wpid);
      const nalive = al_wrap((alive - 1n));
      if ((cur === null)) {
        return xarStPoolLoop(rem, pend, nalive, rmap, active);
      } else {
        return xarStPoolLoop(rem, al_wrap((pend - 1n)), nalive, mapPut(rmap, cur, [sym("ok"), null, cur, -1n, "", ("[FAIL] self-test case " + al_str(cur) + " crashed")]), mapDel(active, wpid));
      }
    } else if ((vecp(msg) && (al_len(msg) === 6n) && al_eq(al_at(msg, 0n), sym("ok")))) {
      const wpid = al_at(msg, 1n);
      const idx = al_at(msg, 2n);
      const nmap = mapPut(rmap, idx, msg);
      const nact = (active.has(wpid) ? mapDel(active, wpid) : active);
      if ((rem === null)) {
        send(wpid, null);
        return xarStPoolLoop(null, al_wrap((pend - 1n)), alive, nmap, nact);
      } else {
        send(wpid, head(rem));
        return xarStPoolLoop(tail(rem), pend, alive, nmap, mapPut(nact, wpid, head(rem)));
      }
    } else {
      return xarStPoolLoop(rem, pend, alive, rmap, active);
    }
  }
}

/** Trim a single trailing newline from captured subprocess output so `print` does not emit extra blank lines. */
export function xarStripNl1(s: string): string {
  const n = al_len(s);
  if (((n > 0n) && (al_at(s, al_wrap((n - 1n))) === 10n))) {
    return al_sub(s, 0n, al_wrap((n - 1n)));
  } else {
    return s;
  }
}

/** Print buffered worker outputs in deterministic case order (1..n), tally per-case `[SKIP]` counts, and compute overall pass/fail status. */
/** @caps (!io !fs) */
export function xarStCollect(i: unknown, n: unknown, td: unknown, rmap: unknown, allOk: unknown, nskip: unknown): unknown {
  if ((i > n)) {
    return [allOk, nskip];
  } else {
    const m = rmap.get(i);
    const subd = (td + "/c_" + al_str(i));
    const skp = xarSkipCount(subd);
    if ((m === null)) {
      print(("[FAIL] self-test case " + al_str(i) + " missing result"));
      return xarStCollect(al_wrap((i + 1n)), n, td, rmap, null, al_wrap((nskip + skp)));
    } else {
      const rc = al_at(m, 3n);
      const out = al_at(m, 4n);
      const err = al_at(m, 5n);
      if ((al_len(out) > 0n)) {
        print(xarStripNl1(out));
      }
      if ((al_len(err) > 0n)) {
        print(xarStripNl1(err));
      }
      if (((!(rc === 0n)) && (al_len(out) === 0n) && (al_len(err) === 0n))) {
        print(("[FAIL] self-test case " + al_str(i) + " exited rc=" + al_str(rc)));
      }
      return xarStCollect(al_wrap((i + 1n)), n, td, rmap, (al_truthy(allOk) ? al_bool((rc === 0n)) : null), al_wrap((nskip + skp)));
    }
  }
}

/**
 * Orchestrate all 48 built-in `--self-test` cases (51 reported checks), report optional-tool skip counts and elapsed
 * time, clean up the temp dir, and return exit code 0 or 1.
 */
/** @caps (!io !fs !exec !actors !try) */
export function xarRunSelfTest(): unknown {
  const td = xarMakeTempDir();
  if ((td === null)) {
    xarPreflight();
    xarStReport("mktemp-dir", null, "failed to create private temp dir");
    return 1n;
  } else {
    const _pf = xarPreflightTd(td);
    const t0 = sysTimeNs();
    const argv0 = head(sysArgv());
    const selfExe = ((stringp(argv0) && (stringFind(argv0, "/", 0n) >= 0n)) ? argv0 : "/proc/self/exe");
    const order = [
      15n,
      46n,
      45n,
      41n,
      40n,
      42n,
      43n,
      44n,
      38n,
      39n,
      37n,
      35n,
      36n,
      48n,
      47n,
      32n,
      33n,
      34n,
      6n,
      10n,
      12n,
      16n,
      21n,
      22n,
      28n,
      29n,
      30n,
      31n,
      3n,
      2n,
      20n,
      14n,
      8n,
      9n,
      4n,
      19n,
      1n,
      7n,
      13n,
      17n,
      18n,
      23n,
      24n,
      25n,
      26n,
      27n,
      5n,
      11n
    ];
    const pids = xarStSpawnWorkers(self(), selfExe, td, 6n, null);
    const [rem, pend, active] = xarStDispatchInit(pids, order, 0n, new Map());
    const rmap = xarStPoolLoop(rem, pend, 6n, new Map(), active);
    const [allOk, nskip] = xarStCollect(1n, 48n, td, rmap, true, 0n);
    const ms = xarFormatMs((sysTimeNs() - t0));
    print(("SUMMARY: " + (al_truthy(allOk) ? "all checks PASS" : "FAIL present") + "; SKIP=" + al_str(nskip) + " optional-tool checks skipped (not counted as PASS)"));
    xarRmTempDir(td);
    print(("SELF-TEST " + (al_truthy(allOk) ? "ALL PASSED" : "FAILED") + " in " + ms + " ms"));
    if (al_truthy(allOk)) {
      return 0n;
    } else {
      return 1n;
    }
  }
}

