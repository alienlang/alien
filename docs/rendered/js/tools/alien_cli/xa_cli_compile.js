// [Alien pure view (js) | 204 fns, 0 structs | 85 effectful]
// effects: sys-exec=15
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Build the compiler CLI input flags for either --aln-manifest or --aln-file-arg. */
/** @param {XacOpts} opts @returns {XacStrlist} */
function xacInputFlags(opts) {
  const man = (opts.get("manifest") ?? null);
  if ((!(man === null))) {
    return ["--aln-manifest", man];
  } else {
    return ["--aln-file-arg", (opts.get("file") ?? null)];
  }
}

/** Print the human-readable build summary line using a precomputed byte size when >= 0 to avoid re-statting output. */
// local
/** @param {XacOpts} opts @param {string} binPath @param {string} backend @param {bigint} t0 @param {bigint} knownSz @caps (!io !fs-ro !try) */
function xacBuildSummarySized(opts, binPath, backend, t0, knownSz) {
  const t1 = sysTimeNs();
  const sz = ((knownSz >= 0n) ? knownSz : xacFileSize(binPath));
  const ms = xacFormatMs((t1 - t0));
  const desc = (
    al_truthy(xacNonX64TargetP(opts))
      ? ("target=" + (opts.get("target") ?? null))
      : ("backend=" + backend)
  );
  return print(("Built " + binPath + " (" + al_str(sz) + " B, " + desc + ") in " + ms + " ms"));
}

/** Print the human-readable build summary line with output size, backend/target, and elapsed ms. */
/** @param {XacOpts} opts @param {string} binPath @param {string} backend @param {bigint} t0 @caps (!io !fs-ro !try) */
function xacBuildSummary(opts, binPath, backend, t0) {
  return xacBuildSummarySized(opts, binPath, backend, t0, -1n);
}

/** Emit compile-stage success output as single-line JSON or stderr diagnostics plus build summary, reusing known-sz when >= 0. */
// local
/** @param {XacOpts} opts @param {string} binPath @param {string} backend @param {string} err @param {bigint} t0 @param {bigint} knownSz @caps (!io !fs !try) */
function xacEmitBuildOkSized(opts, binPath, backend, err, t0, knownSz) {
  if (al_truthy((opts.get("json") ?? null))) {
    const t1 = sysTimeNs();
    const sz = ((knownSz >= 0n) ? knownSz : xacFileSize(binPath));
    const ms = xacFormatMs((t1 - t0));
    const tgtJson = (
      al_truthy(xacNonX64TargetP(opts))
        ? (",\"target\":" + xacJsonStr((opts.get("target") ?? null)))
        : ""
    );
    const wjson = (opts.get("warn-json") ?? null);
    const warnFld = (stringp(wjson) ? (",\"warnings\":" + wjson) : "");
    return print(
      bytesConcat(
        [
          "{\"ok\":true,\"stage\":\"compile\",\"bin\":",
          xacJsonStr(binPath),
          ",\"bytes\":",
          al_str(sz),
          ",\"backend\":",
          xacJsonStr(backend),
          tgtJson,
          warnFld,
          ",\"ms\":",
          ms,
          "}"
        ]
      )
    );
  } else {
    xacWriteStderr(err);
    return xacBuildSummarySized(opts, binPath, backend, t0, knownSz);
  }
}

/** Emit compile-stage success output as single-line JSON or stderr diagnostics plus a build summary. */
/** @param {XacOpts} opts @param {string} binPath @param {string} backend @param {string} err @param {bigint} t0 @caps (!io !fs !try) */
function xacEmitBuildOk(opts, binPath, backend, err, t0) {
  return xacEmitBuildOkSized(opts, binPath, backend, err, t0, -1n);
}

/** Build next to the destination so publication is a same-filesystem rename. */
/** @param {unknown} destination @caps (!fs-ro !exec !try) @returns {XacResult<string>} */
function xacBuildStagingDir(destination) {
  if ((destination === null)) {
    return xacMktempDir("xa_cli_bin");
  } else {
    const template = xacPathJoin(xacDirname(destination), ".alien-build.XXXXXX");
    const ex = sysExec(["mktemp", "-d", "--", template], "");
    const out = head(tail(ex));
    if (((head(ex) === 0n) && (al_len(out) > 1n))) {
      return cons(true, al_sub(out, 0n, al_wrap((al_len(out) - 1n))));
    } else {
      return cons(null, "failed to create private staging directory next to output");
    }
  }
}

/** Atomically rename a staged binary into the requested --bin destination and emit build success output with known byte size. */
// local
/** @param {XacOpts} opts @param {string} staged @param {string} backend @param {string} err @param {bigint} t0 @param {boolean} emitOk @param {bigint} knownSz @caps (!io !fs !try) @returns {bigint} */
function xacFinishBuildSized(opts, staged, backend, err, t0, emitOk, knownSz) {
  const destination = (opts.get("bin") ?? null);
  if ((al_truthy(destination) && (!(al_truthy(sysRename(staged, destination)))))) {
    return xacErrOpts(opts, "compile", ("could not publish output: " + destination), 1n, t0);
  } else {
    if (al_truthy(emitOk)) {
      xacEmitBuildOkSized(opts, (al_truthy(destination) ? destination : staged), backend, err, t0, knownSz);
    }
    return 0n;
  }
}

/** Atomically rename a staged binary into the requested --bin destination and emit build success output. */
/** @param {XacOpts} opts @param {string} staged @param {string} backend @param {string} err @param {bigint} t0 @param {boolean} emitOk @caps (!io !fs !try) @returns {bigint} */
function xacFinishBuild(opts, staged, backend, err, t0, emitOk) {
  return xacFinishBuildSized(opts, staged, backend, err, t0, emitOk, -1n);
}

/** True when rich diagnostic snippets/carets are disabled via `--diag-format=plain` or `ALIEN_DIAG_PLAIN=1`. */
// local
/** @param {XacOpts} opts @caps (!fs-ro !exec !try) @returns {boolean} */
function xacDiagPlainP(opts) {
  return (
    al_equal((opts.get("diag-format") ?? null), "plain") ||
    al_equal(xacGetenv("ALIEN_DIAG_PLAIN"), "1")
  );
}

/** Tail-recursive helper repeating single-char string `ch` `n` times. */
// local
/** @param {string} ch @param {bigint} n @param {XacStrlist} acc @returns {string} */
function xacDiagRepLoop(ch, n, acc) {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else {
    return xacDiagRepLoop(ch, al_wrap((n - 1n)), cons(ch, acc));
  }
}

/** Repeat a single-char string `ch` `n` times (clamped to `0..256`). */
// local
/** @param {string} ch @param {bigint} n @returns {string} */
function xacDiagRep(ch, n) {
  const c = ((n < 0n) ? 0n : ((n > 256n) ? 256n : n));
  return xacDiagRepLoop(ch, c, null);
}

/** True for ASCII bytes that belong to a Lisp symbol token. */
// local
/** @param {bigint} c @returns {boolean} */
function xacDiagSymChP(c) {
  return (
    al_bool((c > 32n)) &&
    (
      al_bool((c < 127n)) &&
      (
        al_bool((!(c === 40n))) &&
        (
          al_bool((!(c === 41n))) &&
          (
            al_bool((!(c === 91n))) &&
            (
              al_bool((!(c === 93n))) &&
              (
                al_bool((!(c === 34n))) &&
                (
                  al_bool((!(c === 39n))) &&
                  (al_bool((!(c === 59n))) && (al_bool((!(c === 44n))) && al_bool((!(c === 96n)))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Extract 1-based line `target` from `text` (stripping trailing `\r`), or nil when out of range. */
// local
/** @param {string} text @param {bigint} i @param {bigint} n @param {bigint} cur @param {bigint} target @returns {unknown} */
function xacDiagLineLoop(text, i, n, cur, target) {
  if ((i > n)) {
    return null;
  } else {
    const nl = stringFind(text, "\n", i);
    const end = ((nl < 0n) ? n : nl);
    if ((cur === target)) {
      const e2 = (((end > i) && (al_at(text, al_wrap((end - 1n))) === 13n)) ? al_wrap((end - 1n)) : end);
      return al_sub(text, i, e2);
    } else if ((nl < 0n)) {
      return null;
    } else {
      return xacDiagLineLoop(text, al_wrap((nl + 1n)), n, al_wrap((cur + 1n)), target);
    }
  }
}

/** First non-space/tab byte offset in `s` (or `len(s)` if blank). */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacDiagFirstNonws(s, i, n) {
  if (((i >= n) || ((!(al_at(s, i) === 32n)) && (!(al_at(s, i) === 9n))))) {
    return i;
  } else {
    return xacDiagFirstNonws(s, al_wrap((i + 1n)), n);
  }
}

/** Format a source-line snippet and caret underline block for `<file>:<lineno>[:<col>]`. */
// local
/** @param {string} file @param {bigint} lineno @param {bigint} col @param {bigint} tlen @param {string} lineText @returns {string} */
function xacDiagRenderSpan(file, lineno, col, tlen, lineText) {
  const lnum = al_str(lineno);
  const pad = xacDiagRep(" ", al_len(lnum));
  const ln = al_len(lineText);
  const c0 = ((col > 0n) ? al_wrap((col - 1n)) : xacDiagFirstNonws(lineText, 0n, ln));
  const c1 = ((c0 > ln) ? ln : c0);
  const w0 = ((tlen > 0n) ? tlen : al_wrap((ln - c1)));
  const w = ((w0 < 1n) ? 1n : ((w0 > 64n) ? 64n : w0));
  const loc = ((col > 0n) ? (file + ":" + lnum + ":" + al_str(col)) : (file + ":" + lnum));
  return ("  --> " + loc + "\n" + "  " + lnum + " | " + lineText + "\n" + "  " + pad + " | " + xacDiagRep(" ", c1) + xacDiagRep("^", w) + "\n");
}

/** Walk backwards from `i` to find the start of a file path token in an error message. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function xacDiagPathStart(s, i) {
  if ((i <= 0n)) {
    return 0n;
  } else {
    const c = al_at(s, al_wrap((i - 1n)));
    if (((c <= 32n) || (c === 34n) || (c === 39n) || (c === 40n) || (c === 41n) || (c === 91n))) {
      return i;
    } else {
      return xacDiagPathStart(s, al_wrap((i - 1n)));
    }
  }
}

/** Scan decimal digits starting at `i` in `s`, returning `(cons value next-idx)` or `nil`. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @param {bigint} cnt @returns {unknown} */
function xacDiagScanDigits(s, i, n, acc, cnt) {
  if (((i < n) && (al_at(s, i) >= 48n) && (al_at(s, i) <= 57n) && (cnt < 9n))) {
    return xacDiagScanDigits(s, al_wrap((i + 1n)), n, al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n)))), al_wrap((cnt + 1n)));
  } else if ((cnt > 0n)) {
    return cons(acc, i);
  } else {
    return null;
  }
}

/** Parse the first `<path>.aln:<line>[:<col>]` span from `err`, returning `(vec path line col)` or `nil`. */
// local
/** @param {string} err @param {bigint} from @returns {unknown} */
function xacDiagParseSpan(err, from) {
  const hit = stringFind(err, ".aln:", from);
  if ((hit < 0n)) {
    return null;
  } else {
    const n = al_len(err);
    const d1 = xacDiagScanDigits(err, al_wrap((hit + 5n)), n, 0n, 0n);
    if ((d1 === null)) {
      return xacDiagParseSpan(err, al_wrap((hit + 5n)));
    } else {
      const ps = xacDiagPathStart(err, hit);
      const path = al_sub(err, ps, al_wrap((hit + 4n)));
      const line = head(d1);
      const p2 = tail(d1);
      const d2 = (
        ((p2 < n) && (al_at(err, p2) === 58n))
          ? xacDiagScanDigits(err, al_wrap((p2 + 1n)), n, 0n, 0n)
          : null
      );
      const col = ((d2 === null) ? 0n : head(d2));
      if ((line > 0n)) {
        return [path, line, col];
      } else {
        return xacDiagParseSpan(err, al_wrap((hit + 5n)));
      }
    }
  }
}

/** Skip a string literal starting at `i` (just after opening `"`) and return `(cons next-i next-line)`. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} ln @returns {unknown} */
function xacDiagSkipStr(s, i, n, ln) {
  if ((i >= n)) {
    return cons(i, ln);
  } else if ((al_at(s, i) === 92n)) {
    const nl = (((al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 10n)) ? al_wrap((ln + 1n)) : ln);
    return xacDiagSkipStr(s, al_wrap((i + 2n)), n, nl);
  } else if ((al_at(s, i) === 34n)) {
    return cons(al_wrap((i + 1n)), ln);
  } else if ((al_at(s, i) === 10n)) {
    return xacDiagSkipStr(s, al_wrap((i + 1n)), n, al_wrap((ln + 1n)));
  } else {
    return xacDiagSkipStr(s, al_wrap((i + 1n)), n, ln);
  }
}

/** Find the end of a symbol token starting at `i` in `s`. */
// local
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacDiagSymEnd(s, i, n) {
  if (((i < n) && al_truthy(xacDiagSymChP(al_at(s, i))))) {
    return xacDiagSymEnd(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/** Find the first occurrence of standalone symbol `sym` in `text` (skipping comments/strings; optionally only after `(`). */
// local
/** @param {string} text @param {bigint} i @param {bigint} n @param {bigint} ln @param {bigint} lstart @param {string} sym_2 @param {boolean} callOnly @param {boolean} prevLp @returns {unknown} */
function xacDiagFindTok(text, i, n, ln, lstart, sym_2, callOnly, prevLp) {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(text, i);
    if ((c === 10n)) {
      return xacDiagFindTok(text, al_wrap((i + 1n)), n, al_wrap((ln + 1n)), al_wrap((i + 1n)), sym_2, callOnly, null);
    } else if ((c === 59n)) {
      const nl = stringFind(text, "\n", i);
      if ((nl < 0n)) {
        return null;
      } else {
        return xacDiagFindTok(text, al_wrap((nl + 1n)), n, al_wrap((ln + 1n)), al_wrap((nl + 1n)), sym_2, callOnly, null);
      }
    } else if ((c === 34n)) {
      const sr = xacDiagSkipStr(text, al_wrap((i + 1n)), n, ln);
      return xacDiagFindTok(text, head(sr), n, tail(sr), ((tail(sr) === ln) ? lstart : head(sr)), sym_2, callOnly, null);
    } else if ((c === 40n)) {
      return xacDiagFindTok(text, al_wrap((i + 1n)), n, ln, lstart, sym_2, callOnly, true);
    } else if (al_truthy(xacDiagSymChP(c))) {
      const e = xacDiagSymEnd(text, i, n);
      const tok = al_sub(text, i, e);
      if ((al_equal(tok, sym_2) && ((!al_truthy(callOnly)) || al_truthy(prevLp)))) {
        return [ln, al_wrap((al_wrap((i - lstart)) + 1n)), al_len(sym_2)];
      } else {
        return xacDiagFindTok(text, e, n, ln, lstart, sym_2, callOnly, null);
      }
    } else if (((c === 32n) || (c === 9n) || (c === 13n))) {
      return xacDiagFindTok(text, al_wrap((i + 1n)), n, ln, lstart, sym_2, callOnly, prevLp);
    } else {
      return xacDiagFindTok(text, al_wrap((i + 1n)), n, ln, lstart, sym_2, callOnly, null);
    }
  }
}

/** Advance `(i, j)` past matching bytes of `a` and `b` for CLI bounded edit distance. */
// local
/** @param {string} a @param {bigint} i @param {bigint} na @param {string} b @param {bigint} j @param {bigint} nb @returns {unknown} */
function xacDiagSkipEq(a, i, na, b, j, nb) {
  if (((i < na) && (j < nb) && (al_at(a, i) === al_at(b, j)))) {
    return xacDiagSkipEq(a, al_wrap((i + 1n)), na, b, al_wrap((j + 1n)), nb);
  } else {
    return cons(i, j);
  }
}

/** Tail-recursive bounded Damerau-Levenshtein distance (`<= lim`, `lim <= 2`) for CLI typo hints. */
// local
/** @param {string} a @param {bigint} na @param {string} b @param {bigint} nb @param {bigint} lim @param {bigint} best @returns {bigint} */
function xacDiagEd2Loop(stk, a, na, b, nb, lim, best) {
  if (((stk === null) || (best === 0n))) {
    return best;
  } else {
    const it = head(stk);
    const rest = tail(stk);
    const used = al_at(it, 2n);
    if ((used >= best)) {
      return xacDiagEd2Loop(rest, a, na, b, nb, lim, best);
    } else {
      const ij = xacDiagSkipEq(a, al_at(it, 0n), na, b, al_at(it, 1n), nb);
      const i = head(ij);
      const j = tail(ij);
      if (((i === na) && (j === nb))) {
        return xacDiagEd2Loop(rest, a, na, b, nb, lim, ((used < best) ? used : best));
      } else if ((al_wrap((used + 1n)) >= best)) {
        return xacDiagEd2Loop(rest, a, na, b, nb, lim, best);
      } else {
        const u1 = al_wrap((used + 1n));
        const s1 = (((i < na) && (j < nb)) ? cons([al_wrap((i + 1n)), al_wrap((j + 1n)), u1], rest) : rest);
        const s2 = ((i < na) ? cons([al_wrap((i + 1n)), j, u1], s1) : s1);
        const s3 = ((j < nb) ? cons([i, al_wrap((j + 1n)), u1], s2) : s2);
        const s4 = (
          ((al_wrap((i + 1n)) < na) &&
            (al_wrap((j + 1n)) < nb) &&
            (al_at(a, i) === al_at(b, al_wrap((j + 1n)))) &&
            (al_at(a, al_wrap((i + 1n))) === al_at(b, j)))
            ? cons([al_wrap((i + 2n)), al_wrap((j + 2n)), u1], s3)
            : s3
        );
        return xacDiagEd2Loop(s4, a, na, b, nb, lim, best);
      }
    }
  }
}

/** Lexicographical byte comparison `a < b` for deterministic CLI suggestion tie-breaking. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} na @param {bigint} nb @returns {boolean} */
function xacDiagStrLt(a, b, i, na, nb) {
  if (((i >= na) && (i >= nb))) {
    return null;
  } else if ((i >= na)) {
    return true;
  } else if ((i >= nb)) {
    return null;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return xacDiagStrLt(a, b, al_wrap((i + 1n)), na, nb);
  }
}

/** True when `s` is an internal compiler-generated symbol that should never be suggested. */
// local
/** @param {string} s @returns {boolean} */
function xacDiagInternalSymP(s) {
  return (
    (al_len(s) === 0n)
      ? true
      : al_or(
        ((al_len(s) >= 5n) ? stringEqAt(s, 0n, "__xa_") : null),
        () => al_or(
          ((al_len(s) >= 6n) ? stringEqAt(s, 0n, "__xam_") : null),
          () => ((al_len(s) >= 5n) ? stringEqAt(s, 0n, "__mg_") : null)
        )
      )
  );
}

/** Scan `text` for the closest distinct symbol to `sym` within edit distance `<= lim`, returning `(cons best-d best-s)`. */
// local
/** @param {string} text @param {bigint} i @param {bigint} n @param {string} sym_2 @param {bigint} lim @param {bigint} bestD @param {unknown} bestS @returns {unknown} */
function xacDiagSuggestInSrc(text, i, n, sym_2, lim, bestD, bestS) {
  if ((i >= n)) {
    return cons(bestD, bestS);
  } else {
    const c = al_at(text, i);
    if ((c === 59n)) {
      const nl = stringFind(text, "\n", i);
      if ((nl < 0n)) {
        return cons(bestD, bestS);
      } else {
        return xacDiagSuggestInSrc(text, al_wrap((nl + 1n)), n, sym_2, lim, bestD, bestS);
      }
    } else if ((c === 34n)) {
      const sr = xacDiagSkipStr(text, al_wrap((i + 1n)), n, 1n);
      return xacDiagSuggestInSrc(text, head(sr), n, sym_2, lim, bestD, bestS);
    } else if (al_truthy(xacDiagSymChP(c))) {
      const e = xacDiagSymEnd(text, i, n);
      const tok = al_sub(text, i, e);
      const na = al_len(sym_2);
      const nb = al_len(tok);
      const df = ((na >= nb) ? al_wrap((na - nb)) : al_wrap((nb - na)));
      if ((al_equal(tok, sym_2) ||
        (df > lim) ||
        al_truthy(xacDiagInternalSymP(tok)) ||
        ((nb >= 1n) && (al_at(tok, 0n) >= 48n) && (al_at(tok, 0n) <= 57n)))) {
        return xacDiagSuggestInSrc(text, e, n, sym_2, lim, bestD, bestS);
      } else {
        const d = xacDiagEd2Loop([[0n, 0n, 0n]], sym_2, na, tok, nb, lim, al_wrap((lim + 1n)));
        if (((d <= lim) &&
          ((d < bestD) ||
            ((d === bestD) &&
              ((bestS === null) || al_truthy(xacDiagStrLt(tok, bestS, 0n, nb, al_len(bestS)))))))) {
          return xacDiagSuggestInSrc(text, e, n, sym_2, lim, d, tok);
        } else {
          return xacDiagSuggestInSrc(text, e, n, sym_2, lim, bestD, bestS);
        }
      }
    } else {
      return xacDiagSuggestInSrc(text, al_wrap((i + 1n)), n, sym_2, lim, bestD, bestS);
    }
  }
}

/** Scan a candidate list for the closest distinct symbol to `sym` within edit distance `<= lim`. */
// local
/** @param {string} sym_2 @param {XacStrlist} cands @param {bigint} lim @param {bigint} bestD @param {unknown} bestS @returns {unknown} */
function xacDiagBestInList(sym_2, cands, lim, bestD, bestS) {
  if ((cands === null)) {
    return cons(bestD, bestS);
  } else {
    const c = head(cands);
    const na = al_len(sym_2);
    const nb = al_len(c);
    const df = ((na >= nb) ? al_wrap((na - nb)) : al_wrap((nb - na)));
    if ((al_equal(c, sym_2) || (df > lim) || al_truthy(xacDiagInternalSymP(c)))) {
      return xacDiagBestInList(sym_2, tail(cands), lim, bestD, bestS);
    } else {
      const d = xacDiagEd2Loop([[0n, 0n, 0n]], sym_2, na, c, nb, lim, al_wrap((lim + 1n)));
      if (((d <= lim) &&
        ((d < bestD) ||
          ((d === bestD) &&
            ((bestS === null) || al_truthy(xacDiagStrLt(c, bestS, 0n, nb, al_len(bestS)))))))) {
        return xacDiagBestInList(sym_2, tail(cands), lim, d, c);
      } else {
        return xacDiagBestInList(sym_2, tail(cands), lim, bestD, bestS);
      }
    }
  }
}

/** Collect `<sname>-<field>` accessor names from a `struct`/`defstruct` field list. */
// local
/** @param {string} sname @param {unknown} fields @param {XacStrlist} acc @returns {XacStrlist} */
function xacDiagStructFields(sname, fields, acc) {
  if ((!pairp(fields))) {
    return acc;
  } else {
    const f = head(fields);
    const fn = ((symbolp(f) && (!(f === null))) ? stringDowncase(al_str(f)) : ((pairp(f) && symbolp(head(f)) && (!(head(f) === null))) ? stringDowncase(al_str(head(f))) : null));
    return xacDiagStructFields(sname, tail(fields), (al_truthy(fn) ? cons((sname + "-" + fn), acc) : acc));
  }
}

/** Collect generated `make-<S>`, `<S>?`, and `<S>-<field>` names from top-level `struct`/`defstruct` forms. */
// local
/** @param {unknown} forms @param {XacStrlist} acc @returns {XacStrlist} */
function xacDiagStructCandsLoop(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const h = ((pairp(f) && symbolp(head(f)) && (!(head(f) === null))) ? stringDowncase(al_str(head(f))) : "");
    if (((al_equal(h, "struct") || al_equal(h, "defstruct")) &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))) &&
      (!(head(tail(f)) === null)))) {
      const sn = stringDowncase(al_str(head(tail(f))));
      const __th_1 = cons(("make-" + sn), cons((sn + "?"), acc));
      const __th_2 = xacDiagStructFields(sn, tail(tail(f)), __th_1);
      return xacDiagStructCandsLoop(tail(forms), __th_2);
    } else {
      return xacDiagStructCandsLoop(tail(forms), acc);
    }
  }
}

/** Best-effort parse of `src` to collect generated struct accessor candidates (returns nil on parse errors). */
// local
/** @param {string} src @caps !try @returns {XacStrlist} */
function xacDiagStructCands(src) {
  const tr = xaTry(
    (() => {
      return parseLisp(src);
    })
  );
  if (al_eq(al_at(tr, 0n), sym("ok"))) {
    return xacDiagStructCandsLoop(al_at(tr, 1n), null);
  } else {
    return null;
  }
}

/**
 * Choose the closest "did you mean" candidate for `sym`: prefer user-defined / in-file symbols and struct
 * accessors over builtins, require edit distance `<= 1` for length `<= 3`, and skip short builtin false positives.
 */
// local
/** @param {string} src @param {string} sym_2 @caps !try @returns {unknown} */
function xacDiagSuggest(src, sym_2) {
  const n = al_len(sym_2);
  const lim = ((n <= 3n) ? 1n : 2n);
  const r1 = xacDiagSuggestInSrc(src, 0n, al_len(src), sym_2, lim, 3n, null);
  const r2 = xacDiagBestInList(sym_2, xacDiagStructCands(src), lim, head(r1), tail(r1));
  if ((!(tail(r2) === null))) {
    return tail(r2);
  } else if ((n < 3n)) {
    return null;
  } else {
    return tail(xacDiagBestInList(sym_2, [
      "let",
      "let*",
      "cond",
      "case",
      "progn",
      "lambda",
      "list",
      "vec",
      "map",
      "cat",
      "str",
      "len",
      "put",
      "get",
      "has",
      "del",
      "sub",
      "car",
      "cdr",
      "cons",
      "null",
      "not",
      "and",
      "equal",
      "print",
      "println",
      "error",
      "append",
      "reverse",
      "nth",
      "vec-len",
      "vec-ref",
      "map-get",
      "map-put",
      "string-append",
      "string-find"
    ], lim, 3n, null));
  }
}

/** Extract the symbol token immediately following `needle` in `err`, or nil when absent. */
// local
/** @param {string} err @param {string} needle @returns {unknown} */
function xacDiagIdentAfter(err, needle) {
  const p = stringFind(err, needle, 0n);
  if ((p < 0n)) {
    return null;
  } else {
    const s0 = al_wrap((p + al_len(needle)));
    const e = xacDiagSymEnd(err, s0, al_len(err));
    if ((e > s0)) {
      return al_sub(err, s0, e);
    } else {
      return null;
    }
  }
}

/** Stat first and safely read a small regular source file (<= 2 MiB) for diagnostic snippet rendering, or nil. */
// local
/** @param {unknown} path @caps (!fs-ro !try) @returns {unknown} */
function xacDiagReadSrc(path) {
  if (((path === null) || (!stringp(path)))) {
    return null;
  } else {
    const st = xacTryStat(path);
    if (((st === null) ||
      al_truthy(nth(3n, st)) ||
      (!((nth(2n, st) & 61440n) === 32768n)) ||
      (head(st) < 0n) ||
      (head(st) > 2097152n))) {
      return null;
    } else {
      const tr = xaTry(
        (() => {
          return readFile(path);
        })
      );
      if ((al_eq(al_at(tr, 0n), sym("ok")) &&
        stringp(al_at(tr, 1n)) &&
        (al_len(al_at(tr, 1n)) <= 2097152n))) {
        return al_at(tr, 1n);
      } else {
        return null;
      }
    }
  }
}

/** True when `p` looks like an internal CLI temp/staged/bundled/macro-expanded source file. */
// local
/** @param {string} p @returns {boolean} */
function xacDiagTempPathP(p) {
  return (
    al_bool((stringFind(p, "/.alien-build.", 0n) >= 0n)) ||
    (
      al_bool((stringFind(p, "/xa_mac_", 0n) >= 0n)) ||
      (
        al_bool((stringFind(p, "/xa_bundle_", 0n) >= 0n)) ||
        al_bool((stringFind(p, "/xa_src_", 0n) >= 0n))
      )
    )
  );
}

/** True when span path `sp-path` refers to the user's original source file (never a synthetic temp file). */
// local
/** @param {string} spPath @param {unknown} userFp @caps (!fs-ro !exec !try) @returns {boolean} */
function xacDiagSpanUserP(spPath, userFp) {
  if (al_truthy(xacDiagTempPathP(spPath))) {
    return null;
  } else if (((userFp === null) || (!stringp(userFp)))) {
    return true;
  } else if (al_equal(spPath, userFp)) {
    return true;
  } else {
    const r1 = xacRealpath(spPath);
    const r2 = xacRealpath(userFp);
    return (stringp(r1) && (stringp(r2) && al_equal(r1, r2)));
  }
}

/** Render caret snippet and optional "did you mean" hint by searching the user's original source file `fp`. */
// local
/** @param {unknown} fp @param {string} base @param {string} err @caps (!fs-ro !try) @returns {string} */
function xacEnrichDiagFromUser(fp, base, err) {
  const src = xacDiagReadSrc(fp);
  if (((src === null) || (!stringp(fp)) || al_truthy(xacDiagTempPathP(fp)))) {
    return err;
  } else {
    const ub = xacDiagIdentAfter(err, "Unbound variable: ");
    const ar = (al_truthy(ub) ? null : xacDiagIdentAfter(err, "Arity mismatch: "));
    const te = ((al_truthy(ub) || al_truthy(ar)) ? null : xacDiagIdentAfter(err, "Type error in "));
    const te2 = (
      (al_truthy(te) && (al_len(te) > 0n) && (al_at(te, al_wrap((al_len(te) - 1n))) === 58n))
        ? al_sub(te, 0n, al_wrap((al_len(te) - 1n)))
        : te
    );
    const tok = (al_truthy(ub) ? ub : (al_truthy(ar) ? ar : te2));
    const loc = (
      al_truthy(tok)
        ? xacDiagFindTok(src, 0n, al_len(src), 1n, 0n, tok, al_bool((!(ar === null))), null)
        : null
    );
    const ltxt = (al_truthy(loc) ? xacDiagLineLoop(src, 0n, al_len(src), 1n, al_at(loc, 0n)) : null);
    const snip = (
      al_truthy(ltxt)
        ? xacDiagRenderSpan(fp, al_at(loc, 0n), al_at(loc, 1n), al_at(loc, 2n), ltxt)
        : ""
    );
    const cand = ((al_truthy(ub) && (stringFind(err, "did you mean", 0n) < 0n)) ? xacDiagSuggest(src, ub) : null);
    const hint = (al_truthy(cand) ? ("  hint: did you mean '" + cand + "'?\n") : "");
    if (((al_len(snip) === 0n) && (al_len(hint) === 0n))) {
      return err;
    } else {
      return (base + snip + hint);
    }
  }
}

/**
 * Append a source-line caret snippet and optional "did you mean" hint to `err` while preserving `err` intact.
 * Always uses the original user `--file` path (`orig-file`) and never renders internal temp/expanded files.
 */
// local
/** @param {XacOpts} opts @param {string} err @caps (!fs-ro !exec !try) @returns {string} */
function xacEnrichDiag(opts, err) {
  if ((al_truthy(xacDiagPlainP(opts)) || (al_len(err) === 0n))) {
    return err;
  } else {
    const base = ((al_at(err, al_wrap((al_len(err) - 1n))) === 10n) ? err : (err + "\n"));
    const userFp = xacOrigLabel(opts, "file");
    const sp = xacDiagParseSpan(err, 0n);
    if (((!(sp === null)) && al_truthy(xacDiagSpanUserP(al_at(sp, 0n), userFp)))) {
      const disp = ((stringp(userFp) && (!al_truthy(xacDiagTempPathP(userFp)))) ? userFp : al_at(sp, 0n));
      const src = xacDiagReadSrc(disp);
      const ltxt = (al_truthy(src) ? xacDiagLineLoop(src, 0n, al_len(src), 1n, al_at(sp, 1n)) : null);
      if (al_truthy(ltxt)) {
        return (base + xacDiagRenderSpan(disp, al_at(sp, 1n), al_at(sp, 2n), 0n, ltxt));
      } else {
        return err;
      }
    } else {
      return xacEnrichDiagFromUser(userFp, base, err);
    }
  }
}

/** Report a compile-stage failure via structured JSON or forwarded child stdout/stderr (with rich carets/hints). */
/** @param {XacOpts} opts @param {string} out @param {string} err @param {bigint} rc @param {string} fallback @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacEmitBuildFail(opts, out, err, rc, fallback, t0) {
  const nrc = xacNormRc(rc);
  if (al_truthy((opts.get("json") ?? null))) {
    return xacEmitJsonErr("compile", xacPickErrMsg(out, err, fallback), nrc, t0);
  } else {
    xacForwardIo(out, xacEnrichDiag(opts, err));
    return nrc;
  }
}

/** Push repeatable `--debug-prefix-map <val>` flags onto a reversed argv list. */
// local
/** @param {XacStrlist} maps @param {XacStrlist} rev @returns {XacStrlist} */
function xacPushDebugPrefixMaps(maps, rev) {
  if ((maps === null)) {
    return rev;
  } else {
    return xacPushDebugPrefixMaps(tail(maps), cons(head(maps), cons("--debug-prefix-map", rev)));
  }
}

/** Compile and link via the incremental XAO linker (alien-link), generating a temp manifest for single/bundled files. */
/** @param {XacOpts} opts @param {string} compiler @param {string} selfDir @param {string} binPath @param {bigint} t0 @param {boolean} emitOk @caps (!io !fs !exec !try) @returns {bigint} */
function xacBuildXao(opts, compiler, selfDir, binPath, t0, emitOk) {
  const secErr = xacUnsupportedXaoFlagsErr(opts, "--xao-cache");
  const xaoDir = (opts.get("xao-cache") ?? null);
  const badXao = ((!(xaoDir === null)) ? ((al_len(xaoDir) === 0n) ? true : xacHasBadPathCtrlP(xaoDir)) : null);
  const xaoHit = (
    ((!(secErr === null)) || (xaoDir === null) || al_truthy(badXao))
      ? null
      : xacPathSymlinkHit(xaoDir)
  );
  if ((!(secErr === null))) {
    return xacErrOpts(opts, "compile", secErr, 1n, t0);
  } else if (al_truthy(badXao)) {
    return xacErrOpts(opts, "compile", "invalid --xao-cache path", 1n, t0);
  } else if ((!(xaoHit === null))) {
    return xacErrOpts(
      opts,
      "compile",
      ("Security error: refusing symlinked --xao-cache path: " + xaoHit),
      1n,
      t0
    );
  } else {
    return xacLetOkWith(
      e(xacErrOpts(opts, "compile", e, 1n, t0)),
      (linker(xacResolveXaoLinker(opts, selfDir)))(),
      (
        al_truthy(xacOutputAliasP(binPath, linker))
          ? xacErrOpts(opts, "compile", "output aliases the XAO linker", 1n, t0)
          : (() => {
            const manOpt = (opts.get("manifest") ?? null);
            return xacLetOkWith(
              e(xacErrOpts(opts, "compile", e, 1n, t0)),
              (tmpDir(((manOpt === null) ? xacMktempDir("xa_cli_man") : cons(true, null))))(),
              (() => {
                const tmpMan = ((manOpt === null) ? xacPathJoin(tmpDir, "tmp.manifest") : null);
                const manPath = ((manOpt === null) ? tmpMan : manOpt);
                if ((!(tmpMan === null))) {
                  const xfiles = (opts.get("xao-files") ?? null);
                  const mtxt = ((xfiles === null) ? ((opts.get("file") ?? null) + "\n") : (stringJoin(xfiles, "\n") + "\n"));
                  writeFile(tmpMan, mtxt);
                }
                const workersS = (opts.get("workers") ?? null);
                const r0 = reverse([linker, "--manifest", manPath, "--out-elf", binPath, "--compiler", compiler, "--cache-dir", xaoDir]);
                const r1 = (al_truthy(xacPosUintStr(workersS)) ? xacPushOptKv(r0, "--workers", workersS) : r0);
                const r2 = (al_truthy(xacA64TargetP(opts)) ? xacPushOptKv(r1, "--target", "aarch64-linux") : r1);
                const r3 = xacPushOptFlag(r2, "--verify-ir", (opts.get("verify-ir") ?? null));
                const r4 = xacPushOptFlag(r3, "--strict-types", (opts.get("strict-types") ?? null));
                const r5 = xacPushOptFlag(r4, "--no-typecheck", (opts.get("no-typecheck") ?? null));
                const r6 = xacPushOptFlag(r5, "-O2", (opts.get("o2") ?? null));
                const r7 = (al_truthy((opts.get("acr-coop") ?? null)) ? cons("--acr-coop", r6) : (al_truthy((opts.get("acr") ?? null)) ? cons("--acr", r6) : r6));
                const fpc = (opts.get("fp-contract") ?? null);
                const r8 = ((fpc === null) ? r7 : cons(("--fp-contract=" + fpc), r7));
                const lseF = (al_truthy(xacA64TargetP(opts)) ? xacA64LseFlag(opts) : null);
                const dpF = (al_truthy(xacA64TargetP(opts)) ? xacA64DotprodFlag(opts) : null);
                const r9 = ((lseF === null) ? r8 : cons(lseF, r8));
                const r9b = ((dpF === null) ? r9 : cons(dpF, r9));
                const r10 = xacPushOptFlag(r9b, "-g", (opts.get("debug-info") ?? null));
                const r11 = xacPushDebugPrefixMaps(reverse((opts.get("debug-prefix-map-rev") ?? null)), r10);
                const cmd = reverse(r11);
                const ex = sysExec(cmd, "");
                const rc = nth(0n, ex);
                const out = nth(1n, ex);
                const err = nth(2n, ex);
                xacRmTempDir(tmpDir);
                if (((!(rc === 0n)) &&
                  al_truthy((opts.get("xao-nan-fallback") ?? null)) &&
                  (manOpt === null) &&
                  al_truthy((() => {
                    const comb = (out + err);
                    return (
                      al_bool((stringFind(comb, "Cannot serialize f64 NaN as Alien source", 0n) >= 0n)) ||
                      al_bool((stringFind(comb, "defined in a separately compiled unit", 0n) >= 0n))
                    );
                  })()))) {
                  return -2n;
                } else if ((!(rc === 0n))) {
                  return xacEmitBuildFail(opts, out, err, rc, "xao linker failed", t0);
                } else if ((!al_truthy(xacRegularFileP(binPath)))) {
                  if (al_truthy((opts.get("json") ?? null))) {
                    return xacEmitJsonErr(
                      "compile",
                      xacPickErrMsg(out, err, ("xao linker produced no output: " + binPath)),
                      1n,
                      t0
                    );
                  } else {
                    xacForwardIo(out, err);
                    return xacErr(("xao linker produced no output: " + binPath));
                  }
                } else {
                  const gcszS = (opts.get("gc-size") ?? null);
                  const pr = (al_truthy(xacPosUintStr(gcszS)) ? xacPatchElfGcSize(binPath, gcszS) : cons(true, ""));
                  if ((head(pr) === null)) {
                    return xacErrOpts(opts, "compile", tail(pr), 1n, t0);
                  } else {
                    if (al_truthy(emitOk)) {
                      xacEmitBuildOk(opts, binPath, "xao", err, t0);
                    }
                    return 0n;
                  }
                }
              })()
            );
          })()
      )
    );
  }
}

/**
 * Build the argument S-expression for the x86-64 and AArch64 `*-full-prof` entrypoints: caps, shake unless
 * `--no-shake` (matching their packed defaults), profile, packed, O2, contract checks, trace target.
 */
/** @param {XacOpts} opts @returns {string} */
function xacAirFullProfArgs(opts) {
  const traceRaw = (opts.get("trace") ?? null);
  const traceEnc = ((traceRaw === null) ? "nil" : xacLispStr(traceRaw));
  return ("(" + xacLispStr(al_map_get_or(opts, "caps", "all")) + " " + (al_truthy((opts.get("no-shake") ?? null)) ? "nil " : "t ") + (al_truthy((opts.get("profile") ?? null)) ? "t " : "nil ") + "t " + (al_truthy((opts.get("o2") ?? null)) ? "t " : "nil ") + (al_truthy((opts.get("check-contracts") ?? null)) ? "t " : "nil ") + traceEnc + ")");
}

/** Return `"--a64-lse"`, `"--no-a64-lse"`, or `nil` for the effective AArch64 LSE override in `opts`. */
// local
/** @param {XacOpts} opts @returns {unknown} */
function xacA64LseFlag(opts) {
  const v = (opts.get("a64-lse") ?? null);
  if (al_equal(v, "on")) {
    return "--a64-lse";
  } else if (al_equal(v, "off")) {
    return "--no-a64-lse";
  } else {
    return null;
  }
}

/** Return `"--a64-dotprod"`, `"--no-a64-dotprod"`, or `nil` for the effective AArch64 dotprod override in `opts`. */
// local
/** @param {XacOpts} opts @returns {unknown} */
function xacA64DotprodFlag(opts) {
  const v = (opts.get("a64-dotprod") ?? null);
  if (al_equal(v, "on")) {
    return "--a64-dotprod";
  } else if (al_equal(v, "off")) {
    return "--no-a64-dotprod";
  } else {
    return null;
  }
}

/**
 * Argument S-expression of `xa-compile-air-m4b-elf-dbg` (`-g`): the `*-full-prof` arguments followed by the
 * `xac-debug-spec` source description.
 */
/** @param {XacOpts} opts @param {string} spec @returns {string} */
function xacAirDbgArgs(opts, spec) {
  const full = xacAirFullProfArgs(opts);
  return (al_sub(full, 0n, al_wrap((al_len(full) - 1n))) + " " + spec + ")");
}

/** True when `-g` is linking a Mach-O executable or shared library on an Apple target (needs `dsymutil` before `.o` removal). */
// local
/** @param {XacOpts} opts @returns {boolean} */
function xacAppleDebugLinkP(opts) {
  return (
    (!((opts.get("debug-info") ?? null) === null))
      ? (
        al_truthy(xacAppleTargetP(opts))
          ? (
            al_bool((!((opts.get("link-exe") ?? null) === null))) ||
            (
              al_bool((!((opts.get("link-shared") ?? null) === null))) ||
              al_bool((!((opts.get("darwin-tmp-link") ?? null) === null)))
            )
          )
          : null
      )
      : null
  );
}

/**
 * True when Apple Mach-O linking can run on this host (native macOS, or explicit `ALIEN_APPLE_DSYM_TEST=1`
 * test hook with both `$CC` and `$DSYMUTIL` set). Arbitrary `CC=gcc` on Linux is NOT treated as an Apple host.
 */
// local
/** @caps (!fs-ro !exec !try) @returns {boolean} */
function xacAppleLinkHostOkP() {
  return al_or(
    xacHostDarwinP(),
    () => (
      al_equal(xacGetenv("ALIEN_APPLE_DSYM_TEST"), "1")
        ? (() => {
          const cc = xacGetenv("CC");
          const ds = xacGetenv("DSYMUTIL");
          return (stringp(cc) && (al_bool((al_len(cc) > 0n)) && (stringp(ds) && al_bool((al_len(ds) > 0n)))));
        })()
        : null
    )
  );
}

/**
 * Why `-g` cannot serve these build options (x86-64/AArch64 Linux static ELF/objects, Apple Silicon Mach-O
 * objects/archives/linked binaries on macOS, and Windows x64 COFF `--out-obj` / `--link-staticlib`), or nil when it
 * can or was not given. A `--debug-prefix-map` needs `-g` and the form OLD=NEW with a non-empty OLD.
 */
/** @param {XacOpts} opts @caps (!fs-ro !exec !try) @returns {unknown} */
function xacDebugInfoErr(opts) {
  const badMap = xacDebugBadMap((opts.get("debug-prefix-map-rev") ?? null));
  if (((!((opts.get("debug-prefix-map-rev") ?? null) === null)) &&
    ((opts.get("debug-info") ?? null) === null))) {
    return "--debug-prefix-map requires -g";
  } else if ((!(badMap === null))) {
    return ("--debug-prefix-map expects OLD=NEW with a non-empty OLD, got: " + badMap);
  } else if (((opts.get("debug-info") ?? null) === null)) {
    return null;
  } else if ((al_truthy(xacNonX64TargetP(opts)) &&
    (!al_truthy(xacA64TargetP(opts))) &&
    (!al_truthy(xacAppleTargetP(opts))) &&
    (!al_truthy(xacAndroidTargetP(opts))) &&
    (!al_truthy(xacWindowsTargetP(opts))) &&
    (!al_truthy(xacWasmTargetP(opts))))) {
    return ("-g is not supported for --target " + (opts.get("target") ?? null) + " yet (x86-64/AArch64 Linux & Android, Apple Silicon Mach-O, Windows x64 COFF, and wasm32 only, see docs/DEBUG-INFO.md)");
  } else if ((al_truthy(xacAppleDebugLinkP(opts)) && (!al_truthy(xacAppleLinkHostOkP())))) {
    return ("-g with " + ((!((opts.get("link-shared") ?? null) === null)) ? "--link-shared" : ((!((opts.get("link-exe") ?? null) === null)) ? "--link-exe" : "temporary linking")) + " on Apple targets requires a macOS host with Apple clang and dsymutil (on Linux cross-compilation, use --out-obj <path.o> -g or --link-staticlib <path.a> -g)");
  } else if ((al_truthy(xacWindowsTargetP(opts)) &&
    ((!((opts.get("link-exe") ?? null) === null)) ||
      (!((opts.get("link-shared") ?? null) === null))))) {
    return ("-g is not supported with " + ((!((opts.get("link-shared") ?? null) === null)) ? "--link-shared" : "--link-exe") + " on Windows targets (use --out-obj <path.obj> -g and link with lld-link /debug:dwarf, or --link-staticlib <path.lib> -g)");
  } else if (((al_truthy((opts.get("xao-cache") ?? null)) || al_truthy((opts.get("auto-xao") ?? null))) &&
    al_truthy(xacNonX64TargetP(opts)) &&
    (!al_truthy(xacA64TargetP(opts))))) {
    return "-g with --xao-cache or --auto-xao is only supported on Linux ELF64 targets (x86-64-linux, aarch64-linux)";
  } else {
    return null;
  }
}

/** The first `--debug-prefix-map` value without an `=` after a non-empty OLD, or nil. */
/** @param {unknown} vals @returns {unknown} */
function xacDebugBadMap(vals) {
  if ((vals === null)) {
    return null;
  } else if ((stringFind(head(vals), "=", 0n) <= 0n)) {
    return head(vals);
  } else {
    return xacDebugBadMap(tail(vals));
  }
}

/**
 * `(mode . message)` when `-g` or `--debug-prefix-map` reaches a mode that builds no binary or object (render, lean,
 * verify, the JIT, the daemons, fmt, emit-air ...), which would otherwise drop it silently; nil when none applies.
 */
/** @param {XacOpts} opts @returns {unknown} */
function xacDebugInfoModeErr(opts) {
  const nc = xacActiveNonCompileFlag(opts);
  if (((!(nc === null)) &&
    (al_truthy((opts.get("debug-info") ?? null)) ||
      (!((opts.get("debug-prefix-map-rev") ?? null) === null))))) {
    return cons(
      "cli",
      ((al_truthy((opts.get("debug-info") ?? null)) ? "-g" : "--debug-prefix-map") + " cannot be combined with " + nc + " (debug info is only produced by builds)")
    );
  } else {
    return null;
  }
}

/**
 * `(old . new)` pairs of the `--debug-prefix-map OLD=NEW` values in command-line order, OLD kept as given: the
 * compiler resolves it against the compilation directory, while an OLD made absolute here could gain an `=` from
 * that directory and match nothing once the object path re-splits `--debug-map OLD=NEW` at its first `=`.
 */
/** @param {unknown} rev @param {unknown} acc @returns {unknown} */
function xacDebugMaps(rev, acc) {
  if ((rev === null)) {
    return acc;
  } else {
    const v = head(rev);
    const e = stringFind(v, "=", 0n);
    return xacDebugMaps(tail(rev), cons(cons(al_sub(v, 0n, e), al_sub(v, al_wrap((e + 1n)), al_len(v))), acc));
  }
}

/** Absolute forms of `paths` against `cwd`. */
/** @param {string} cwd @param {XacStrlist} paths @param {XacStrlist} acc @returns {XacStrlist} */
function xacAbsPaths(cwd, paths, acc) {
  if ((paths === null)) {
    return reverse(acc);
  } else {
    return xacAbsPaths(cwd, tail(paths), cons(xacCallerPath(cwd, head(paths)), acc));
  }
}

/** Paths of the modules an entry file imports (after the entry itself, without duplicates), or nil when it has none. */
/** @param {XacOpts} opts @param {string} cwd @param {string} entry @caps (!fs !exec !try) @returns {XacStrlist} */
function xacDebugImportPaths(opts, cwd, entry) {
  const r = xaTry(
    (() => {
      return xacResolveEntryDepsEx(opts, entry, true);
    })
  );
  if ((al_eq(al_at(r, 0n), sym("ok")) &&
    pairp(al_at(r, 1n)) &&
    al_eq(head(al_at(r, 1n)), sym("mods")))) {
    return xacDebugPairPaths(cwd, tail(al_at(r, 1n)), entry, null);
  } else {
    return null;
  }
}

/** Absolute paths of `(path . source)` pairs, skipping `entry`. */
/** @param {string} cwd @param {unknown} pairs @param {string} entry @param {XacStrlist} acc @returns {XacStrlist} */
function xacDebugPairPaths(cwd, pairs, entry, acc) {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const p = xacCallerPath(cwd, head(head(pairs)));
    return xacDebugPairPaths(cwd, tail(pairs), entry, (al_equal(p, entry) ? acc : cons(p, acc)));
  }
}

/** Insert string `s` into the ascending list `xs`. */
/** @param {string} s @param {XacStrlist} xs @returns {XacStrlist} */
function xacStrInsert(s, xs) {
  if ((xs === null)) {
    return [s];
  } else if (al_truthy(xacStrLtP(s, head(xs), 0n))) {
    return cons(s, xs);
  } else {
    return cons(head(xs), xacStrInsert(s, tail(xs)));
  }
}

/** Byte-wise lexicographic `a < b` from index `i`. */
/** @param {string} a @param {string} b @param {bigint} i @returns {boolean} */
function xacStrLtP(a, b, i) {
  if ((i >= al_len(b))) {
    return null;
  } else if ((i >= al_len(a))) {
    return true;
  } else if ((al_at(a, i) < al_at(b, i))) {
    return true;
  } else if ((al_at(a, i) > al_at(b, i))) {
    return null;
  } else {
    return xacStrLtP(a, b, al_wrap((i + 1n)));
  }
}

/**
 * Runtime source files among directory entries `names` (sorted): `xa_air_rt*.aln` except the generated template
 * shards, plus `xa_comp_mod.aln`, its `xa_comp_mod_*.aln` shards (trampolines, init program, runtime data labels),
 * and `xa_stdlib_embed.aln` (the embedded standard library functions); with `acr-p` (`--acr`) also the ACR runtime
 * sources `xa_acr_*.aln` except the routine-free `xa_acr_pass.aln`.
 */
/** @param {unknown} names @param {boolean} acrP @param {XacStrlist} acc @returns {XacStrlist} */
function xacDebugRtNames(names, acrP, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const n = head(names);
    return xacDebugRtNames(tail(names), acrP, (
      (stringp(n) &&
        al_truthy(xacStrEndsWithP(n, ".aln")) &&
        (al_equal(n, "xa_comp_mod.aln") ||
          al_truthy(xacStartsWithP(n, "xa_comp_mod_")) ||
          al_equal(n, "xa_stdlib_embed.aln") ||
          (al_truthy(acrP) &&
            al_truthy(xacStartsWithP(n, "xa_acr_")) &&
            (!(al_equal(n, "xa_acr_pass.aln")))) ||
          (al_truthy(xacStartsWithP(n, "xa_air_rt")) && (stringFind(n, "_tmpl", 0n) < 0n))))
        ? xacStrInsert(n, acc)
        : acc
    ));
  }
}

/**
 * Runtime sources for `-g` line info as `(checkout-root . paths)`: those of `<checkout>/src` when the compiler is
 * `<checkout>/build/...`, else `(nil)` (runtime routines are then lined to a pseudo file).
 */
/** @param {string} cwd @param {string} compiler @param {boolean} acrP @caps (!fs-ro !try) @returns {unknown} */
function xacDebugRtSources(cwd, compiler, acrP) {
  const root = xacDirname(xacDirname(xacCallerPath(cwd, compiler)));
  const src = xacPathJoin(root, "src");
  const r = xaTry(
    (() => {
      return sysReaddir(src);
    })
  );
  if ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))) {
    return cons(root, xacAbsPaths(src, xacDebugRtNames(al_at(r, 1n), acrP, null), null));
  } else {
    return [null];
  }
}

/** Alien list literal of strings. */
/** @param {XacStrlist} xs @param {XacStrlist} acc @returns {string} */
function xacLispStrList(xs, acc) {
  if ((xs === null)) {
    return ("(" + bytesConcat(reverse(acc)) + ")");
  } else {
    return xacLispStrList(tail(xs), cons((((acc === null) ? "" : " ") + xacLispStr(head(xs))), acc));
  }
}

/**
 * `-g` source description `(comp-dir program-sources runtime-sources prefix-maps runtime-root)`: the original entry
 * file (not its bundle or macro-expanded copy) and its imports, or the manifest's files, then the runtime sources,
 * the `--debug-prefix-map` pairs and the checkout root the runtime sources are named relative to.
 */
/** @param {XacOpts} opts @param {string} compiler @caps (!fs !exec !try) @returns {readonly unknown[]} */
function xacDebugParts(opts, compiler) {
  const cwd = al_or(xacCurrentDir(), () => "/");
  const man = (opts.get("manifest") ?? null);
  const entry = xacCallerPath(cwd, al_or(xacOrigLabel(opts, "file"), () => (al_truthy(man) ? man : "")));
  const prog = (
    al_truthy(man)
      ? xacAbsPaths(cwd, xacManifestDupPaths(readFile(man), 0n, xacDirname(man), null), null)
      : cons(entry, xacDebugImportPaths(opts, cwd, entry))
  );
  const rt = xacDebugRtSources(cwd, compiler, al_bool((!((opts.get("acr") ?? null) === null))));
  return [cwd, prog, tail(rt), xacDebugMaps((opts.get("debug-prefix-map-rev") ?? null), null), head(rt)];
}

/** Alien list literal of `(old . new)` string pairs. */
/** @param {unknown} ps @param {XacStrlist} acc @returns {string} */
function xacLispPairList(ps, acc) {
  if ((ps === null)) {
    return ("(" + bytesConcat(reverse(acc)) + ")");
  } else {
    return xacLispPairList(tail(ps), cons(
      (((acc === null) ? "" : " ") + "(" + xacLispStr(head(head(ps))) + " . " + xacLispStr(tail(head(ps))) + ")"),
      acc
    ));
  }
}

/** The `-g` source description as the Alien source text `xa-compile-air-m4b-elf-dbg` takes. */
/** @param {XacOpts} opts @param {string} compiler @caps (!fs !exec !try) @returns {string} */
function xacDebugSpec(opts, compiler) {
  const p = xacDebugParts(opts, compiler);
  return ("(" + xacLispStr(nth(0n, p)) + " " + xacLispStrList(nth(1n, p), null) + " " + xacLispStrList(nth(2n, p), null) + " " + xacLispPairList(nth(3n, p), null) + " " + ((nth(4n, p) === null) ? "nil" : xacLispStr(nth(4n, p))) + ")");
}

/**
 * Push the `-g` source description as `xa-compile-air-obj-cli` flags onto the reversed argv `acc` (unchanged for
 * nil): `--debug-comp-dir`, `--debug-src`, `--debug-rt` and `--debug-map` per entry, and `--debug-rt-root`.
 */
/** @param {unknown} parts @param {XacStrlist} acc @returns {XacStrlist} */
function xacDebugObjFlags(parts, acc) {
  if ((parts === null)) {
    return acc;
  } else {
    const a1 = xacDebugPushEach("--debug-rt", nth(2n, parts), xacDebugPushEach("--debug-src", nth(1n, parts), cons(nth(0n, parts), cons("--debug-comp-dir", acc))));
    return xacPushOptKv(
      xacDebugPushEach("--debug-map", xacDebugMapStrs(nth(3n, parts), null), a1),
      "--debug-rt-root",
      nth(4n, parts)
    );
  }
}

/** `OLD=NEW` strings of `(old . new)` pairs, in order. */
/** @param {unknown} ps @param {XacStrlist} acc @returns {XacStrlist} */
function xacDebugMapStrs(ps, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xacDebugMapStrs(tail(ps), cons((head(head(ps)) + "=" + tail(head(ps))), acc));
  }
}

/** Push `flag path` for every path onto the reversed argv `acc`. */
/** @param {string} flag @param {XacStrlist} paths @param {XacStrlist} acc @returns {XacStrlist} */
function xacDebugPushEach(flag, paths, acc) {
  if ((paths === null)) {
    return acc;
  } else {
    return xacDebugPushEach(flag, tail(paths), cons(head(paths), cons(flag, acc)));
  }
}

/**
 * True when an `--acr` ELF build needs the ACR options entry (`xa-acr-compile-elf-opts` / `-a64-elf-opts`): a `--caps`
 * other than `all`, `--check-contracts`, or `-g`; any other build keeps its byte-identical packed ACR entry.
 */
/** @param {XacOpts} opts @returns {boolean} */
function xacAcrOptsEntryP(opts) {
  const caps = (opts.get("caps") ?? null);
  return (
    (al_bool((!(caps === null))) && al_bool((!(al_equal(caps, "all"))))) ||
    (
      al_bool((!((opts.get("check-contracts") ?? null) === null))) ||
      al_bool((!((opts.get("debug-spec") ?? null) === null)))
    )
  );
}

/**
 * Argument S-expression of the ACR options entry: `(o2 preempt rt-qos caps contracts dbg)`, dbg being the
 * `xac-debug-spec` source description or nil.
 */
/** @param {XacOpts} opts @returns {string} */
function xacAcrOptsArgs(opts) {
  const spec = (opts.get("debug-spec") ?? null);
  return ("(" + (al_truthy((opts.get("o2") ?? null)) ? "t " : "nil ") + (al_truthy((opts.get("acr-coop") ?? null)) ? "nil " : "t ") + (al_truthy((opts.get("acr-rt-qos") ?? null)) ? "t " : "nil ") + xacLispStr(al_map_get_or(opts, "caps", "all")) + " " + (al_truthy((opts.get("check-contracts") ?? null)) ? "t " : "nil ") + ((spec === null) ? "nil" : spec) + ")");
}

/** Add the ISA and optional DWARF spec to the arguments of the verified-only ELF entry. */
// local
/** @param {XacOpts} opts @param {boolean} isA64 @returns {string} */
function xacAirVerifiedArgs(opts, isA64) {
  const full = xacAirFullProfArgs(opts);
  return (al_sub(full, 0n, al_wrap((al_len(full) - 1n))) + (al_truthy(isA64) ? " t " : " nil ") + al_or((opts.get("debug-spec") ?? null), () => "nil") + ")");
}

/** Dispatch ELF compilation to the native backend, requiring a verified-only entry for --verify-ir. */
/** @param {XacOpts} opts @param {string} compiler @param {string} binPath @caps !exec @returns {readonly unknown[]} */
function xacRunElfCompile(opts, compiler, binPath) {
  if ((al_truthy(xacHasBadCtrlP((opts.get("caps") ?? null))) ||
    al_truthy(xacHasBadCtrlP((opts.get("trace") ?? null))))) {
    return [1n, "", "unsafe control character in compiler option"];
  } else {
    const isA64 = xacA64TargetP(opts);
    const useFull = al_or(
      (opts.get("profile") ?? null),
      () => (
        (!((opts.get("caps") ?? null) === null))
          ? true
          : (
            (!((opts.get("check-contracts") ?? null) === null))
              ? true
              : ((!((opts.get("trace") ?? null) === null)) ? true : (opts.get("no-shake") ?? null))
          )
      )
    );
    const inFlags = xacInputFlags(opts);
    const tail0 = ["--out-elf", binPath];
    const tail1 = (al_truthy((opts.get("no-typecheck") ?? null)) ? append(tail0, ["--no-typecheck"]) : (al_truthy((opts.get("strict-types") ?? null)) ? append(tail0, ["--strict-types"]) : tail0));
    const lseF = (al_truthy(isA64) ? xacA64LseFlag(opts) : null);
    const dpF = (al_truthy(isA64) ? xacA64DotprodFlag(opts) : null);
    const verifyIr = (opts.get("verify-ir") ?? null);
    const fpc = (opts.get("fp-contract") ?? null);
    const extra = append(
      (al_truthy(verifyIr) ? ["--verify-ir"] : null),
      (al_truthy(lseF) ? [lseF] : null),
      (al_truthy(dpF) ? [dpF] : null),
      ((fpc === null) ? null : [("--fp-contract=" + fpc)])
    );
    const tail_2 = (al_truthy(extra) ? append(tail1, cons("--", extra)) : tail1);
    const cmd = ((al_truthy((opts.get("acr") ?? null)) && ((opts.get("acr-fastpath") ?? null) === null)) ? (() => {
      const coop = (opts.get("acr-coop") ?? null);
      const o2 = (opts.get("o2") ?? null);
      const base = ((al_truthy(isA64) && al_truthy(coop)) ? "xa-acr-compile-a64-elf-coop-packed" : ((al_truthy(isA64) && al_truthy(o2)) ? "xa-acr-compile-a64-elf-o2-packed" : (al_truthy(isA64) ? "xa-acr-compile-a64-elf-packed" : (al_truthy(coop) ? "xa-acr-compile-elf-coop-packed" : (al_truthy(o2) ? "xa-acr-compile-elf-o2-packed" : "xa-acr-compile-elf-packed")))));
      const entry = (al_truthy((opts.get("acr-rt-qos") ?? null)) ? xacAcrRtQosEntry(base) : base);
      if (al_truthy(xacAcrOptsEntryP(opts))) {
        return append(
          [compiler, "--call", (al_truthy(isA64) ? "xa-acr-compile-a64-elf-opts" : "xa-acr-compile-elf-opts")],
          inFlags,
          ["--args", xacAcrOptsArgs(opts)],
          tail_2
        );
      } else {
        return append([compiler, "--call", entry], inFlags, tail_2);
      }
    })() : (al_truthy(verifyIr) ? append(
      [compiler, "--call", "xa-compile-air-elf-verified"],
      inFlags,
      ["--args", xacAirVerifiedArgs(opts, isA64)],
      tail_2
    ) : (al_truthy((opts.get("debug-spec") ?? null)) ? append(
      [
        compiler,
        "--call",
        (al_truthy(isA64) ? "xa-compile-air-a64-elf-dbg" : "xa-compile-air-m4b-elf-dbg")
      ],
      inFlags,
      ["--args", xacAirDbgArgs(opts, (opts.get("debug-spec") ?? null))],
      tail_2
    ) : (al_truthy(useFull) ? append(
      [
        compiler,
        "--call",
        (al_truthy(isA64) ? "xa-compile-air-a64-to-elf-full-prof" : "xa-compile-air-m4b-elf-full-prof")
      ],
      inFlags,
      ["--args", xacAirFullProfArgs(opts)],
      tail_2
    ) : (al_truthy((opts.get("o2") ?? null)) ? append(
      [
        compiler,
        "--call",
        (al_truthy(isA64) ? "xa-compile-air-a64-to-elf-o2" : "xa-compile-air-m4b-elf-o2")
      ],
      inFlags,
      tail_2
    ) : append(
      [
        compiler,
        "--call",
        (al_truthy(isA64) ? "xa-compile-air-a64-to-elf-packed" : "xa-compile-air-m4b-elf-packed")
      ],
      inFlags,
      tail_2
    ))))));
    return sysExec(cmd, "");
  }
}

/** Read a little-endian unsigned 16-bit integer from byte string `s` at `off`. */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function xacElfU16(s, off) {
  return (al_at(s, off) | al_wrap((al_at(s, al_wrap((off + 1n))) << 8n)));
}

/** Read a little-endian unsigned 32-bit integer from byte string `s` at `off`. */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function xacElfU32(s, off) {
  return ((al_at(s, off) | al_wrap((al_at(s, al_wrap((off + 1n))) << 8n))) | (al_wrap((al_at(s, al_wrap((off + 2n))) << 16n)) | al_wrap((al_at(s, al_wrap((off + 3n))) << 24n))));
}

/** Read a little-endian 64-bit integer from byte string `s` at `off` (valid for file offsets, sizes, and user vaddrs). */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function xacElfU64Lo(s, off) {
  return (xacElfU32(s, off) + (xacElfU32(s, al_wrap((off + 4n))) * 4294967296n));
}

/** Return true when `rem` consecutive bytes of `s` starting at `off` are all zero. */
// local
/** @param {string} s @param {bigint} off @param {bigint} rem @returns {boolean} */
function xacElfZerosP(s, off, rem) {
  if ((rem <= 0n)) {
    return true;
  } else if ((!(al_at(s, off) === 0n))) {
    return null;
  } else {
    return xacElfZerosP(s, al_wrap((off + 1n)), al_wrap((rem - 1n)));
  }
}

/**
 * Match the 416-byte runtime global scalar layout around `rt_semi_size` (`33554432`) in RW PT_LOAD: 80 zero bytes, the
 * slot, zero `rt_multicore_active`/`rt_weak_swept`/`rt_node_id`, `rt_next_local_id` = 2, then 296 zero bytes (the
 * split-`.bss` scalars of a direct link, or the inline `rt_actor_buckets` zeros of an XAO link).
 */
// local
/** @param {string} seg @param {bigint} pos @returns {boolean} */
function xacElfSemiMatchP(seg, pos) {
  return (
    (pos >= 80n)
      ? (
        (al_wrap((pos + 336n)) <= al_len(seg))
          ? (
            (xacElfU32(seg, pos) === 33554432n)
              ? (
                (xacElfU32(seg, al_wrap((pos + 4n))) === 0n)
                  ? (
                    (xacElfU32(seg, al_wrap((pos + 32n))) === 2n)
                      ? (
                        (xacElfU32(seg, al_wrap((pos + 36n))) === 0n)
                          ? (
                            al_truthy(xacElfZerosP(seg, al_wrap((pos - 80n)), 80n))
                              ? (
                                al_truthy(xacElfZerosP(seg, al_wrap((pos + 8n)), 24n))
                                  ? xacElfZerosP(seg, al_wrap((pos + 40n)), 296n)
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

/** Scan 8-byte aligned offsets in RW PT_LOAD for a unique `rt_semi_size` structural match; returns offset or -1. */
// local
/** @param {string} seg @param {bigint} pos @param {bigint} lim @param {bigint} found @returns {bigint} */
function xacElfFindSemiLoop(seg, pos, lim, found) {
  if ((pos > lim)) {
    return found;
  } else if (al_truthy(xacElfSemiMatchP(seg, pos))) {
    if ((found >= 0n)) {
      return -1n;
    } else {
      return xacElfFindSemiLoop(seg, al_wrap((pos + 8n)), lim, pos);
    }
  } else {
    return xacElfFindSemiLoop(seg, al_wrap((pos + 8n)), lim, found);
  }
}

/** Locate `rt_semi_size` in RW PT_LOAD bytes `seg` (fast path at the canonical direct-link offset, else unique scan). */
// local
/** @param {string} seg @param {boolean} isA64 @returns {bigint} */
function xacElfFindSemi(seg, isA64) {
  const fast = (al_truthy(isA64) ? 1040n : 456n);
  if (al_truthy(xacElfSemiMatchP(seg, fast))) {
    return fast;
  } else {
    return xacElfFindSemiLoop(seg, 80n, al_wrap((al_len(seg) - 336n)), -1n);
  }
}

/**
 * Read the RW PT_LOAD bytes to search: the first page when the canonical slot matches there, else the whole
 * file-backed segment (XAO links place about 68 KiB of unit data ahead of the x86-64 runtime globals), up to 256 MiB.
 */
// local
/** @param {bigint} fd @param {bigint} rwOff @param {bigint} rwSz @param {boolean} isA64 @caps !fs @returns {string} */
function xacElfSemiSeg(fd, rwOff, rwSz, isA64) {
  const head_2 = fdPread(fd, ((rwSz > 4096n) ? 4096n : rwSz), rwOff);
  if (((rwSz <= 4096n) || al_truthy(xacElfSemiMatchP(head_2, (al_truthy(isA64) ? 1040n : 456n))))) {
    return head_2;
  } else {
    return fdPread(fd, ((rwSz > 268435456n) ? 268435456n : rwSz), rwOff);
  }
}

/** Locate AArch64 `_start`'s default `movz x21, #64, lsl #16` (0xd2a00815) followed by x23=0, x22=1, cmp x22, x19. */
// local
/** @param {string} chunk @param {bigint} pos @returns {bigint} */
function xacElfFindA64Movz(chunk, pos) {
  if ((al_wrap((pos + 16n)) > al_len(chunk))) {
    return -1n;
  } else if (((xacElfU32(chunk, pos) === 3533703189n) &&
    (xacElfU32(chunk, al_wrap((pos + 4n))) === 3531603991n) &&
    (xacElfU32(chunk, al_wrap((pos + 8n))) === 3531604022n) &&
    (xacElfU32(chunk, al_wrap((pos + 12n))) === 3943891679n))) {
    return pos;
  } else {
    return xacElfFindA64Movz(chunk, al_wrap((pos + 4n)));
  }
}

/** Scan ELF64 program headers to find the RX PT_LOAD `(p_offset . p_vaddr)` and RW PT_LOAD `(p_offset . p_filesz)`. */
// local
/** @param {string} ph @param {bigint} idx @param {bigint} phnum @param {bigint} phent @param {unknown} rx @param {unknown} rw @returns {[unknown, unknown]} */
function xacElfScanPhdrs(ph, idx, phnum, phent, rx, rw) {
  if ((idx >= phnum)) {
    return cons(rx, rw);
  } else {
    const off = al_wrap((idx * phent));
    const ptype = xacElfU32(ph, off);
    const pflags = xacElfU32(ph, al_wrap((off + 4n)));
    const poff = xacElfU64Lo(ph, al_wrap((off + 8n)));
    const pvaddr = xacElfU64Lo(ph, al_wrap((off + 16n)));
    const pfsz = xacElfU64Lo(ph, al_wrap((off + 32n)));
    const rx1 = (((rx === null) && (ptype === 1n) && (!((pflags & 1n) === 0n))) ? cons(poff, pvaddr) : rx);
    const rw1 = (((rw === null) && (ptype === 1n) && (!((pflags & 2n) === 0n))) ? cons(poff, pfsz) : rw);
    return xacElfScanPhdrs(ph, al_wrap((idx + 1n)), phnum, phent, rx1, rw1);
  }
}

/** Clamp and align compile-time `--gc-size` into `[65536, 1073741824]` (4 KiB on x86-64, 64 KiB on AArch64). */
// local
/** @param {string} raw @param {boolean} isA64 @returns {bigint} */
function xacClampElfGcSize(raw, isA64) {
  const v0 = xacParseUint(raw);
  const v1 = ((v0 === null) ? 65536n : ((v0 < 65536n) ? 65536n : ((v0 > 1073741824n) ? 1073741824n : v0)));
  const v2 = (al_truthy(isA64) ? (al_wrap((v1 + 65535n)) & -65536n) : (al_wrap((v1 + 4095n)) & -4096n));
  if ((v2 > 1073741824n)) {
    return 1073741824n;
  } else {
    return v2;
  }
}

/** Patch an open ELF64 executable fd in place with compile-time `--gc-size` (x86-64 `rt_semi_size`, AArch64 `rt_semi_size` + `_start` x21). */
// local
/** @param {bigint} fd @param {string} gcszS @caps !fs @returns {XacResult<string>} */
function xacPatchElfGcSizeFd(fd, gcszS) {
  const hdr = fdPread(fd, 64n, 0n);
  if (((al_len(hdr) < 64n) ||
    (!(al_at(hdr, 0n) === 127n)) ||
    (!(al_at(hdr, 1n) === 69n)) ||
    (!(al_at(hdr, 2n) === 76n)) ||
    (!(al_at(hdr, 3n) === 70n)) ||
    (!(al_at(hdr, 4n) === 2n)))) {
    return cons(null, "cannot apply --gc-size: output is not an ELF64 executable");
  } else {
    const mach = xacElfU16(hdr, 18n);
    const isA64 = al_bool((mach === 183n));
    const eEntry = xacElfU64Lo(hdr, 24n);
    const phoff = xacElfU64Lo(hdr, 32n);
    const phent = xacElfU16(hdr, 54n);
    const phnum = xacElfU16(hdr, 56n);
    if ((((!(mach === 62n)) && (!al_truthy(isA64))) || (phent < 56n) || (phnum <= 0n) || (phnum > 64n))) {
      return cons(null, "cannot apply --gc-size: unsupported ELF64 header layout");
    } else {
      const ph = fdPread(fd, al_wrap((phent * phnum)), phoff);
      const segs = (
        (al_len(ph) < al_wrap((phent * phnum)))
          ? cons(null, null)
          : xacElfScanPhdrs(ph, 0n, phnum, phent, null, null)
      );
      const rx = head(segs);
      const rw = tail(segs);
      if (((rx === null) || (rw === null))) {
        return cons(null, "cannot apply --gc-size: missing ELF64 PT_LOAD segments");
      } else {
        const rwOff = head(rw);
        const rwSz = tail(rw);
        const semiRel = xacElfFindSemi(xacElfSemiSeg(fd, rwOff, rwSz, isA64), isA64);
        if ((semiRel < 0n)) {
          return cons(null, "cannot apply --gc-size: rt_semi_size slot not found in ELF64 image");
        } else {
          const sz = xacClampElfGcSize(gcszS, isA64);
          const szBytes = bytesConcat([bytesU32((sz & 4294967295n)), bytesU32(0n)]);
          const w1 = fdPwrite(fd, szBytes, al_wrap((rwOff + semiRel)));
          if ((!(w1 === 8n))) {
            return cons(null, "cannot apply --gc-size: failed writing rt_semi_size");
          } else if ((!al_truthy(isA64))) {
            return cons(true, "");
          } else {
            const entryOff = al_wrap((head(rx) + al_wrap((eEntry - tail(rx)))));
            const chunk = fdPread(fd, 256n, entryOff);
            const mrel = ((xacElfFindA64Movz(chunk, 56n) === 56n) ? 56n : xacElfFindA64Movz(chunk, 0n));
            if ((mrel < 0n)) {
              return cons(null, "cannot apply --gc-size: AArch64 _start nursery immediate not found");
            } else {
              const k = (sz >> 16n);
              const insn = (3533701141n | al_wrap(((k & 65535n) << 5n)));
              const w2 = fdPwrite(fd, bytesU32(insn), al_wrap((entryOff + mrel)));
              if ((w2 === 4n)) {
                return cons(true, "");
              } else {
                return cons(null, "cannot apply --gc-size: failed writing AArch64 _start nursery immediate");
              }
            }
          }
        }
      }
    }
  }
}

/**
 * Propagate compile-time `--gc-size` into a staged ELF64 executable without altering file permissions.
 * Uses portable `fd-open` flags 66 = O_RDWR (2) | O_NOFOLLOW (64) (`O_CREAT` is bit 4 in `rt_w1f_flags`).
 */
/** @param {string} binPath @param {string} gcszS @caps (!fs !try) @returns {XacResult<string>} */
function xacPatchElfGcSize(binPath, gcszS) {
  const fd = fdOpen(binPath, 66n, 0n);
  if ((fd < 0n)) {
    return cons(null, ("cannot open staged ELF for --gc-size propagation: " + binPath));
  } else {
    const tr = xaTry(
      (() => {
        return xacPatchElfGcSizeFd(fd, gcszS);
      })
    );
    const _cl = fdClose(fd);
    if (al_eq(al_at(tr, 0n), sym("ok"))) {
      return al_at(tr, 1n);
    } else {
      return cons(null, ("failed applying --gc-size to ELF64 output: " + al_str(al_at(tr, 1n))));
    }
  }
}

/** Invoke ELF compilation, verify the non-empty staged regular output file via lstat, and publish it with known byte size. */
/** @param {XacOpts} opts @param {string} compiler @param {string} binPath @param {string} bname @param {bigint} t0 @param {boolean} emitOk @caps (!io !fs !exec !try) @returns {bigint} */
function xacBuildElfAs(opts, compiler, binPath, bname, t0, emitOk) {
  const ex = xacRunElfCompile((
    al_truthy((opts.get("debug-info") ?? null))
      ? mapPut(opts, "debug-spec", xacDebugSpec(opts, compiler))
      : opts
  ), compiler, binPath);
  const rc = nth(0n, ex);
  const out = nth(1n, ex);
  const err = nth(2n, ex);
  if ((!(rc === 0n))) {
    return xacEmitBuildFail(opts, out, err, rc, "compiler failed", t0);
  } else {
    const st = xacTryLstat(binPath);
    if (((st === null) ||
      al_truthy(nth(3n, st)) ||
      (!((nth(2n, st) & 61440n) === 32768n)) ||
      (nth(0n, st) <= 0n))) {
      if (al_truthy((opts.get("json") ?? null))) {
        return xacEmitJsonErr("compile", xacPickErrMsg(out, err, "compiler produced no output"), 1n, t0);
      } else {
        xacForwardIo(out, err);
        return xacErr("compiler produced no output");
      }
    } else {
      const gcszS = (opts.get("gc-size") ?? null);
      const pr = (al_truthy(xacPosUintStr(gcszS)) ? xacPatchElfGcSize(binPath, gcszS) : cons(true, ""));
      if ((head(pr) === null)) {
        return xacErrOpts(opts, "compile", tail(pr), 1n, t0);
      } else {
        return xacFinishBuildSized(opts, binPath, bname, err, t0, emitOk, nth(0n, st));
      }
    }
  }
}

/** Compile an Alien source or manifest to an x86-64 ELF64 binary under the `x86-64` backend label. */
/** @param {XacOpts} opts @param {string} compiler @param {string} binPath @param {bigint} t0 @param {boolean} emitOk @caps (!io !fs !exec !try) @returns {bigint} */
function xacBuildElf(opts, compiler, binPath, t0, emitOk) {
  return xacBuildElfAs(opts, compiler, binPath, "x86-64", t0, emitOk);
}

/**
 * Check whether the requested build options are eligible for the warm AF_UNIX background compile daemon
 * (x86-64-linux ELF, without --out-obj/--link-*, XAO, `--gc-size` or profiling).
 */
/** @param {XacOpts} opts @returns {boolean} */
function xacFastEligibleP(opts) {
  return (
    al_bool((!((opts.get("fast") ?? null) === null))) &&
    (
      al_bool((!al_truthy(xacNonX64TargetP(opts)))) &&
      (
        al_bool((!al_truthy(xacObjModeP(opts)))) &&
        (
          al_bool(((opts.get("emit-air") ?? null) === null)) &&
          (
            al_bool(((opts.get("emit-air-l") ?? null) === null)) &&
            (
              al_bool(((opts.get("xao-cache") ?? null) === null)) &&
              (
                al_bool(((opts.get("gc-size") ?? null) === null)) &&
                (
                  al_bool(((opts.get("verify-ir") ?? null) === null)) &&
                  (
                    al_bool((!(al_equal((opts.get("fp-contract") ?? null), "fast")))) &&
                    (
                      al_bool(((opts.get("profile") ?? null) === null)) &&
                      al_bool(((opts.get("debug-info") ?? null) === null))
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Resolve the caller's physical working directory via getcwd(2) under xa-try, returning nil on failure. */
/** @caps (!fs-ro !try) @returns {unknown} */
function xacCurrentDir() {
  const r = xaTry(
    (() => {
      return sysGetcwd();
    })
  );
  if ((al_eq(al_at(r, 0n), sym("ok")) && al_truthy(xacAbsPathP(al_at(r, 1n))))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Absolutize a relative path against the caller's working directory for daemon IPC requests. */
/** @param {unknown} cwd @param {string} path @returns {string} */
function xacCallerPath(cwd, path) {
  if (al_truthy(xacAbsPathP(path))) {
    return path;
  } else {
    return xacPathJoin(cwd, path);
  }
}

/**
 * Attempt a warm AF_UNIX compile-v2 RPC against a fingerprint-verified daemon, returning nil to fall back to cold compile.
 * Requests carry the explicit `--no-typecheck` slot (14 elements) and shake unless `--no-shake`, mirroring the cold
 * `xa-compile-air-m4b-*` entries.
 */
/** @param {XacOpts} opts @param {string} compiler @param {string} binPath @caps (!fs !exec !try) @returns {boolean} */
function xacTryBuildFast(opts, compiler, binPath) {
  const man = (opts.get("manifest") ?? null);
  const src = (al_truthy(man) ? man : (opts.get("file") ?? null));
  const cwd = xacCurrentDir();
  const caps = al_map_get_or(opts, "caps", "all");
  const trace = (opts.get("trace") ?? null);
  if (((cwd === null) ||
    al_truthy(xacHasBadCtrlP(src)) ||
    al_truthy(xacHasBadCtrlP(cwd)) ||
    al_truthy(xacHasBadCtrlP(binPath)) ||
    al_truthy(xacHasBadCtrlP(caps)) ||
    al_truthy(xacHasBadCtrlP(trace)))) {
    return null;
  } else {
    const endpoint = xacDaemonClientEndpoint(opts, compiler);
    if ((head(endpoint) === null)) {
      return null;
    } else {
      const sock = head(tail(endpoint));
      const fingerprint = tail(tail(endpoint));
      if ((!(al_truthy(xacDaemonMatchesP(sock, fingerprint))))) {
        return null;
      } else {
        const noTcPart = (al_truthy((opts.get("no-typecheck") ?? null)) ? " t" : (al_truthy((opts.get("strict-types") ?? null)) ? " strict" : " nil"));
        const shk = al_bool(((opts.get("no-shake") ?? null) === null));
        const req = bytesConcat(
          [
            "(compile-v2 ",
            xacLispStr(xacCallerPath(cwd, src)),
            " ",
            xacLispStr(xacCallerPath(cwd, binPath)),
            " ",
            xacLispStr(caps),
            " ",
            (al_truthy(shk) ? "t" : "nil"),
            " t ",
            (al_truthy((opts.get("o2") ?? null)) ? "t" : "nil"),
            " ",
            (al_truthy((opts.get("check-contracts") ?? null)) ? "t" : "nil"),
            " ",
            (al_truthy(trace) ? xacLispStr(trace) : "nil"),
            " ",
            (al_truthy(man) ? "t" : "nil"),
            " nil ",
            xacLispStr(fingerprint),
            " ",
            xacLispStr(cwd),
            noTcPart,
            ")"
          ]
        );
        const res = xacUxRpc(sock, req, "30s", "30000");
        return (
          al_truthy(head(res))
            ? (al_truthy(xacStartsWithP(tail(res), "OK ")) ? xacRegularFileP(binPath) : null)
            : null
        );
      }
    }
  }
}

/**
 * Locate an external host tool (qemu) in standard system bin dirs or an owner-, mode- and ancestor-verified
 * ~/.local/bin (`xac-sh-trust-fns`); the bare name when neither has it.
 */
/** @param {string} name @caps !exec @returns {string} */
function xacResolveExtBin(name) {
  const shCmd = (xacShTrustFns() + "; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; for d in /usr/bin /bin /usr/local/bin; do p=\"$d/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; exit 0; fi; done; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\" && chk_hit \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac");
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
  const p = ((head(ex) === 0n) ? head(tail(ex)) : "");
  if ((al_len(p) > 0n)) {
    return p;
  } else {
    return name;
  }
}

/**
 * Execute the built binary's --run/--call entrypoint (or direct standalone execution for --acr without --bin),
 * applying optional ALIEN_ACR_WORKERS and qemu-aarch64 emulation, and cleaning up temporary executables afterward.
 */
/** @param {XacOpts} opts @param {string} binPath @param {boolean} tmpBin @param {string} usedBackend @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacRunBuilt(opts, binPath, tmpBin, usedBackend, t0) {
  const runFn = (opts.get("run") ?? null);
  const acrAutoRun = (
    al_truthy((opts.get("acr") ?? null))
      ? (al_truthy(tmpBin) ? al_bool((runFn === null)) : null)
      : null
  );
  if (((runFn === null) && (!al_truthy(acrAutoRun)))) {
    if (al_truthy(tmpBin)) {
      xacSafeUnlink(binPath);
    }
    return 0n;
  } else {
    const needQemu = (
      al_truthy((opts.get("acr") ?? null))
        ? (al_truthy(xacA64TargetP(opts)) ? al_bool((!al_truthy(xacJitHostA64P()))) : null)
        : null
    );
    const qbin = (al_truthy(needQemu) ? xacJitFindQemu() : null);
    if ((al_truthy(needQemu) && (qbin === null))) {
      if (al_truthy(tmpBin)) {
        xacSafeUnlink(binPath);
      }
      return xacErrOpts(
        opts,
        "run",
        "--acr --target aarch64-linux execution requires qemu-aarch64 (not found)",
        1n,
        t0
      );
    } else {
      const exePath = (al_truthy(needQemu) ? xacJitAbsComp(binPath) : xacExplicitPath(binPath));
      const baseCmd = ((runFn === null) ? [exePath] : [exePath, "--call", runFn]);
      const cmd0 = xacAppendRunFlags(baseCmd, opts);
      const cmd1 = (al_truthy(needQemu) ? cons(qbin, cmd0) : cmd0);
      const acrW = (opts.get("acr-workers") ?? null);
      const cmd = (
        (!(acrW === null))
          ? cons(
            "/bin/sh",
            cons(
              "-c",
              cons(
                "ALIEN_ACR_WORKERS=\"$1\"; shift; export ALIEN_ACR_WORKERS; exec \"$@\"",
                cons("alien-acr", cons(acrW, cmd1))
              )
            )
          )
          : cmd1
      );
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      const nrc = xacNormRc(rc);
      if (al_truthy((opts.get("json") ?? null))) {
        if ((rc === 0n)) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"run\",\"bin\":",
                xacJsonStr((al_truthy(tmpBin) ? "" : binPath)),
                ",\"backend\":",
                xacJsonStr(usedBackend),
                ",\"stdout\":",
                xacJsonStr(out),
                ",\"stderr\":",
                xacJsonStr(err),
                ",\"rc\":0,\"ms\":",
                xacFormatMs((sysTimeNs() - t0)),
                "}"
              ]
            )
          );
        } else {
          xacEmitJsonErr("run", xacPickErrMsg(out, err, "program exited with non-zero status"), nrc, t0);
        }
      } else {
        xacForwardIo(out, err);
      }
      if (al_truthy(tmpBin)) {
        xacSafeUnlink(binPath);
      }
      return nrc;
    }
  }
}

/** Check whether --acr builds an object: Apple Mach-O, Android ELF64, or an x86-64-linux / aarch64-linux library ELF64. */
/** @param {XacOpts} opts @returns {boolean} */
function xacAcrObjTargetP(opts) {
  return al_or(
    xacAppleTargetP(opts),
    () => al_or(
      xacAndroidTargetP(opts),
      () => (
        al_truthy(xacEffectiveLibP(opts))
          ? (al_equal(xacTargetName(opts), "x86-64-linux") ? true : xacA64TargetP(opts))
          : null
      )
    )
  );
}

/** Object format named in --acr object diagnostics ("a Mach-O" on Apple, "an ELF64" on Android). */
/** @param {XacOpts} opts @returns {string} */
function xacAcrObjKind(opts) {
  if (al_truthy(xacAppleTargetP(opts))) {
    return "a Mach-O";
  } else {
    return "an ELF64";
  }
}

/**
 * Compiler argv for an Apple or Android --acr object: the AArch64 ACR object compiler (Mach-O with the kqueue reactor on
 * Apple, ELF64 with the Linux epoll reactor and Bionic pthreads on aarch64-linux-android) or the tc-r15 x86-64 ACR
 * object compiler (x86-64-linux-android). iOS targets always build a library, like the stock object path.
 */
/** @param {XacOpts} opts @param {string} compiler @param {string} objPath @returns {XacStrlist} */
function xacAppleAcrObjArgv(opts, compiler, objPath) {
  const entry = (
    (al_equal(xacTargetName(opts), "x86-64-linux-android") ||
      al_equal(xacTargetName(opts), "x86-64-linux"))
      ? "xa-acr-compile-x64-obj-cli"
      : "xa-acr-compile-a64-obj-cli"
  );
  const rBase = reverse([compiler, "--call", entry]);
  const rTc = xacPushOptFlag(rBase, "--strict-types", (opts.get("strict-types") ?? null));
  const r0 = append([objPath, "--out-obj", xacTargetName(opts), "--target", "--"], rTc);
  const r1 = xacPushOptFlag(r0, "--lib", xacEffectiveLibP(opts));
  const r2 = xacPushOptKv(r1, "--lib-prefix", (opts.get("lib-prefix") ?? null));
  const r2a = xacPushOptKv(r2, "--gc-size", (opts.get("gc-size") ?? null));
  const r2b = xacPushOptKv(r2a, "--emit-header", (opts.get("emit-header") ?? null));
  const r2c = xacPushOptKv(r2b, "--emit-modulemap", (opts.get("emit-modulemap") ?? null));
  const r2s = xacPushOptFlag(r2c, "--strict-c-abi", (opts.get("strict-c-abi") ?? null));
  const lseF = (al_truthy(xacAnyA64TargetP(opts)) ? xacA64LseFlag(opts) : null);
  const dpF = (al_truthy(xacAnyA64TargetP(opts)) ? xacA64DotprodFlag(opts) : null);
  const r2d0 = ((!(lseF === null)) ? cons(lseF, r2s) : r2s);
  const r2d = ((!(dpF === null)) ? cons(dpF, r2d0) : r2d0);
  const fpc = (opts.get("fp-contract") ?? null);
  const r2e = ((fpc === null) ? r2d : cons(("--fp-contract=" + fpc), r2d));
  const r3 = cons((al_truthy((opts.get("o2") ?? null)) ? "-O2" : "-O1"), r2e);
  const r4 = xacPushOptKv(r3, "--file", (opts.get("file") ?? null));
  return reverse(r4);
}

/** Build deterministic compiler argv for --out-obj compilation (and --link-* temp object emission). */
/** @param {XacOpts} opts @param {string} compiler @param {string} objPath @returns {XacStrlist} */
function xacObjCompileArgv(opts, compiler, objPath) {
  if ((al_truthy((opts.get("acr") ?? null)) && al_truthy(xacAcrObjTargetP(opts)))) {
    return xacAppleAcrObjArgv(opts, compiler, objPath);
  } else {
    return xacStockObjCompileArgv(opts, compiler, objPath);
  }
}

/** Build the stock-runtime compiler argv for --out-obj compilation. */
/** @param {XacOpts} opts @param {string} compiler @param {string} objPath @returns {XacStrlist} */
function xacStockObjCompileArgv(opts, compiler, objPath) {
  const r0 = reverse(
    [
      compiler,
      "--call",
      "xa-compile-air-obj-cli",
      "--",
      "--target",
      xacTargetName(opts),
      "--out-obj",
      objPath
    ]
  );
  const r1 = xacPushOptFlag(r0, "--lib", xacEffectiveLibP(opts));
  const r2 = xacPushOptKv(r1, "--lib-prefix", (opts.get("lib-prefix") ?? null));
  const r3a = xacPushOptKv(r2, "--emit-header", (opts.get("emit-header") ?? null));
  const r3 = xacPushOptKv(r3a, "--emit-modulemap", (opts.get("emit-modulemap") ?? null));
  const r4 = xacPushOptKv(r3, "--minos", (opts.get("minos") ?? null));
  const r5 = xacPushOptKv(r4, "--sdk-version", (opts.get("sdk-version") ?? null));
  const r5a = xacPushOptKv(r5, "--gc-size", (opts.get("gc-size") ?? null));
  const r6 = cons((al_truthy((opts.get("o2") ?? null)) ? "-O2" : "-O1"), r5a);
  const r7 = xacPushOptKv(r6, "--caps", (opts.get("caps") ?? null));
  const r8 = (al_truthy((opts.get("no-typecheck") ?? null)) ? cons("--no-typecheck", r7) : (al_truthy((opts.get("strict-types") ?? null)) ? cons("--strict-types", r7) : r7));
  const r9 = cons((al_truthy((opts.get("no-shake") ?? null)) ? "--no-shake" : "--shake"), r8);
  const r10 = xacPushOptFlag(
    xacPushOptFlag(
      xacPushOptFlag(r9, "--strict-c-abi", (opts.get("strict-c-abi") ?? null)),
      "--check-contracts",
      (opts.get("check-contracts") ?? null)
    ),
    "--verify-ir",
    (opts.get("verify-ir") ?? null)
  );
  const lseF = xacA64LseFlag(opts);
  const dpF = xacA64DotprodFlag(opts);
  const r10l = ((!(lseF === null)) ? cons(lseF, r10) : r10);
  const r10a = xacPushWasmFlags(opts, ((!(dpF === null)) ? cons(dpF, r10l) : r10l));
  const fpc = (opts.get("fp-contract") ?? null);
  const r10b = ((fpc === null) ? r10a : cons(("--fp-contract=" + fpc), r10a));
  const man = (opts.get("manifest") ?? null);
  const r10c = xacPushOptKv(
    xacPushOptKv(r10b, "--mod-cache", (opts.get("_mc-dir") ?? null)),
    "--mod-cache-comp-fp",
    (opts.get("_mc-comp-fp") ?? null)
  );
  const r11 = (
    (!(man === null))
      ? xacPushOptKv(r10c, "--aln-manifest", man)
      : xacPushOptKv(r10c, "--file", (opts.get("file") ?? null))
  );
  return reverse(xacDebugObjFlags((opts.get("debug-parts") ?? null), r11));
}

/** Prefix each item in a reversed list with pfx in original CLI order (e.g. "-L" or "-l"). */
/** @param {XacStrlist} items @param {string} pfx @param {XacStrlist} acc @returns {XacStrlist} */
function xacPrefixLinkArgsLoop(items, pfx, acc) {
  if ((items === null)) {
    return acc;
  } else {
    return xacPrefixLinkArgsLoop(tail(items), pfx, cons((pfx + head(items)), acc));
  }
}

/** Locate a host linking tool (cc or ar) in vetted system/user directories, returning its path or nil. */
/** @param {string} name @caps (!fs-ro !exec !try) @returns {unknown} */
function xacFindHostBin(name) {
  return xacJitFindQemuOne(name);
}

/** Return the Android NDK clang driver name for the selected target and --android-api (e.g. aarch64-linux-android26-clang). */
/** @param {XacOpts} opts @returns {string} */
function xacAndroidClangName(opts) {
  const arch = (al_equal((opts.get("target") ?? null), "x86-64-linux-android") ? "x86_64" : "aarch64");
  return (arch + "-linux-android" + xacAndroidApi(opts) + "-clang");
}

/** Probe one NDK root env var for toolchains/llvm/prebuilt/linux-x86_64/bin/<name>, returning a vetted path or nil. */
/** @param {string} var_ @param {string} name @caps (!fs-ro !exec !try) @returns {unknown} */
function xacNdkEnvProbe(var_, name) {
  const root = xacGetenv(var_);
  if (((root === null) || (al_len(root) === 0n) || (!al_truthy(xacAbsPathP(root))))) {
    return null;
  } else {
    const p = xacPathJoin(root, ("toolchains/llvm/prebuilt/linux-x86_64/bin/" + name));
    if ((al_truthy(xacRegularFileP(p)) && al_truthy(xacExecutableP(p)))) {
      return p;
    } else {
      return null;
    }
  }
}

/** Locate the Android NDK clang driver via ANDROID_NDK_HOME/ANDROID_NDK_ROOT/ANDROID_NDK or vetted PATH dirs. */
/** @param {XacOpts} opts @caps (!fs-ro !exec !try) @returns {unknown} */
function xacFindAndroidClang(opts) {
  const name = xacAndroidClangName(opts);
  const p1 = xacNdkEnvProbe("ANDROID_NDK_HOME", name);
  const p2 = ((p1 === null) ? xacNdkEnvProbe("ANDROID_NDK_ROOT", name) : p1);
  const p3 = ((p2 === null) ? xacNdkEnvProbe("ANDROID_NDK", name) : p2);
  if ((p3 === null)) {
    return xacFindHostBin(name);
  } else {
    return p3;
  }
}

/** Locate a Windows COFF linker (lld-link preferred, then link.exe), returning its path or nil. */
/** @caps (!fs-ro !exec !try) @returns {unknown} */
function xacFindWinLinker() {
  const l1 = xacFindHostBin("lld-link");
  if ((l1 === null)) {
    return xacFindHostBin("link.exe");
  } else {
    return l1;
  }
}

/** Return t when an archiver path names llvm-ar (so Apple archives get `--format=darwin` and a symbol table). */
/** @param {string} p @returns {boolean} */
function xacLlvmArPathP(p) {
  return al_bool((stringFind(p, "llvm-ar", 0n) >= 0n));
}

/**
 * Locate an archiver that writes a Darwin-format symbol table for Apple --link-staticlib: $LLVM_AR (absolute llvm-ar),
 * llvm-ar in vetted dirs, else the host BSD ar only on a macOS host; nil when none qualifies (GNU ar cannot index Mach-O).
 */
/** @caps (!fs-ro !exec !try) @returns {unknown} */
function xacFindAppleAr() {
  const ev = xacGetenv("LLVM_AR");
  const p1 = (
    (stringp(ev) &&
      al_truthy(xacAbsPathP(ev)) &&
      al_truthy(xacLlvmArPathP(ev)) &&
      al_truthy(xacRegularFileP(ev)) &&
      al_truthy(xacExecutableP(ev)))
      ? ev
      : null
  );
  const p2 = ((p1 === null) ? xacFindHostBin("llvm-ar") : p1);
  if (((p2 === null) && al_truthy(xacHostDarwinP()))) {
    return xacFindHostBin("ar");
  } else {
    return p2;
  }
}

/** Return the active link mode label (link-staticlib, link-shared, link-exe) or nil. */
/** @param {XacOpts} opts @returns {unknown} */
function xacLinkMode(opts) {
  if ((!((opts.get("link-staticlib") ?? null) === null))) {
    return "link-staticlib";
  } else if ((!((opts.get("link-shared") ?? null) === null))) {
    return "link-shared";
  } else if ((!((opts.get("link-exe") ?? null) === null))) {
    return "link-exe";
  } else {
    return null;
  }
}

/** Shell-quote each argv entry in order for a copy-pasteable diagnostic command line. */
/** @param {XacStrlist} argv @param {XacStrlist} acc @returns {XacStrlist} */
function xacArgvQuoteLoop(argv, acc) {
  if ((argv === null)) {
    return reverse(acc);
  } else {
    return xacArgvQuoteLoop(tail(argv), cons(xacShQuote(head(argv)), acc));
  }
}

/** Render an argv list as a single shell-quoted command line for diagnostics. */
/** @param {XacStrlist} argv @returns {string} */
function xacArgvToCmdline(argv) {
  return stringJoin(xacArgvQuoteLoop(argv, null), " ");
}

/**
 * Check that the host or cross linker/archiver required by --link-exe/--link-shared/--link-staticlib exists.
 * Android needs the NDK clang driver and Windows needs lld-link/link.exe; missing tools fail with the exact command.
 */
/** @param {XacOpts} opts @caps (!fs-ro !exec !try) @returns {XacResult<unknown>} */
function xacPreflightLinkTool(opts) {
  const mode = xacLinkMode(opts);
  const tgt = xacTargetName(opts);
  const dest = al_or(
    (opts.get("link-exe") ?? null),
    () => al_or((opts.get("link-shared") ?? null), () => (opts.get("link-staticlib") ?? null))
  );
  if ((mode === null)) {
    return cons(true, null);
  } else if ((al_equal(mode, "link-staticlib") && al_truthy(xacAppleTargetP(opts)))) {
    const ar = xacFindAppleAr();
    if ((ar === null)) {
      return cons(
        null,
        ("--link-staticlib for " + tgt + " requires llvm-ar (Darwin-format archive symbol table; GNU ar cannot index Mach-O):" + " set LLVM_AR=/abs/path/llvm-ar or install llvm-ar on PATH; exact command: " + xacArgvToCmdline(xacBuildHostLinkArgv(opts, "llvm-ar", "<staged>/out.o", dest)))
      );
    } else {
      return cons(true, ar);
    }
  } else if (al_equal(mode, "link-staticlib")) {
    const ar = xacFindHostBin("ar");
    if ((ar === null)) {
      return cons(null, "--link-staticlib requires host archiver 'ar' (not found on PATH)");
    } else {
      return cons(true, ar);
    }
  } else if (al_truthy(xacAndroidTargetP(opts))) {
    const name = xacAndroidClangName(opts);
    const cl = xacFindAndroidClang(opts);
    if ((cl === null)) {
      return cons(
        null,
        ("--" + mode + " for " + tgt + " requires Android NDK clang '" + name + "' (not found on PATH or under $ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin);" + " exact command: " + xacArgvToCmdline(xacBuildHostLinkArgv(opts, name, "<staged>/out.o", dest)))
      );
    } else {
      return cons(true, cl);
    }
  } else if (al_truthy(xacWindowsTargetP(opts))) {
    const ln = xacFindWinLinker();
    if ((ln === null)) {
      return cons(
        null,
        ("--" + mode + " for " + tgt + " requires lld-link or link.exe (not found on PATH);" + " exact command: " + xacArgvToCmdline(xacBuildHostLinkArgv(opts, "lld-link", "<staged>/out.obj", dest)))
      );
    } else {
      return cons(true, ln);
    }
  } else {
    const cc = (al_truthy(xacAppleTargetP(opts)) ? xacFindAppleCc() : xacFindHostBin("cc"));
    if ((cc === null)) {
      return cons(null, ("--" + mode + " requires host C compiler 'cc' (not found on PATH)"));
    } else {
      return cons(true, cc);
    }
  }
}

/**
 * Host C driver for Apple links: $CC when it names a vetted absolute executable or a bare tool name found by
 * `xac-find-host-bin` (as `cc` is), else `cc` (Apple clang on macOS; SDKROOT reaches it through the environment).
 */
// local
/** @caps (!fs-ro !exec !try) @returns {unknown} */
function xacFindAppleCc() {
  const ev = xacGetenv("CC");
  const hit = (((ev === null) || (al_len(ev) === 0n) || al_truthy(xacHasBadPathCtrlP(ev))) ? null : (al_truthy(xacAbsPathP(ev)) ? (al_truthy(xacJitSafeExecP(ev)) ? ev : null) : ((stringFind(ev, "/", 0n) >= 0n) ? null : xacFindHostBin(ev))));
  if ((hit === null)) {
    return xacFindHostBin("cc");
  } else {
    return hit;
  }
}

/** Prefix each item in a reversed list with pfx and append sfx in original CLI order (Windows /libpath: and .lib). */
/** @param {XacStrlist} items @param {string} pfx @param {string} sfx @param {XacStrlist} acc @returns {XacStrlist} */
function xacWrapLinkArgsLoop(items, pfx, sfx, acc) {
  if ((items === null)) {
    return acc;
  } else {
    return xacWrapLinkArgsLoop(tail(items), pfx, sfx, cons((pfx + head(items) + sfx), acc));
  }
}

/** Build Windows lld-link/link.exe argv for a DLL (/dll /noentry) or console EXE against the staged COFF object. */
/** @param {XacOpts} opts @param {string} tool @param {string} objPath @param {string} outPath @returns {XacStrlist} */
function xacBuildWinLinkArgv(opts, tool, objPath, outPath) {
  const dirArgs = xacWrapLinkArgsLoop(al_map_get_or(opts, "link-dirs-rev", null), "/libpath:", "", null);
  const libArgs = xacWrapLinkArgsLoop(al_map_get_or(opts, "link-libs-rev", null), "", ".lib", null);
  const sysLibs = ["kernel32.lib", "ws2_32.lib", "bcrypt.lib"];
  const head_2 = (
    (!((opts.get("link-shared") ?? null) === null))
      ? [tool, "/nologo", "/dll", "/noentry", ("/out:" + outPath), objPath]
      : [tool, "/nologo", "/subsystem:console", ("/out:" + outPath), objPath]
  );
  return append(
    head_2,
    dirArgs,
    libArgs,
    sysLibs,
    ((!((opts.get("link-shared") ?? null) === null)) ? null : ["libcmt.lib"])
  );
}

/**
 * Build linker argv for --link-exe, --link-shared, or --link-staticlib against a staged object file
 * (host cc on Linux/Apple, NDK clang on Android, lld-link/link.exe on Windows, ar for static archives).
 */
/** @param {XacOpts} opts @param {string} tool @param {string} objPath @param {string} outPath @returns {XacStrlist} */
function xacBuildHostLinkArgv(opts, tool, objPath, outPath) {
  const dirArgs = xacPrefixLinkArgsLoop(al_map_get_or(opts, "link-dirs-rev", null), "-L", null);
  const libArgs = xacPrefixLinkArgsLoop(al_map_get_or(opts, "link-libs-rev", null), "-l", null);
  const apple = xacAppleTargetP(opts);
  const android = xacAndroidTargetP(opts);
  if (((!((opts.get("link-staticlib") ?? null) === null)) &&
    al_truthy(apple) &&
    al_truthy(xacLlvmArPathP(tool)))) {
    return [tool, "rcsD", "--format=darwin", outPath, objPath];
  } else if ((!((opts.get("link-staticlib") ?? null) === null))) {
    return [tool, "rcs", outPath, objPath];
  } else if (al_truthy(xacWindowsTargetP(opts))) {
    return xacBuildWinLinkArgv(opts, tool, objPath, outPath);
  } else if ((!((opts.get("link-shared") ?? null) === null))) {
    const head_2 = (al_truthy(apple) ? append([tool, "-dynamiclib"], xacDarwinLinkArchArgs(opts), [objPath]) : (al_truthy(android) ? append([tool, "-shared", objPath], xacAndroidSharedArgs(opts)) : append([tool, "-shared", objPath, "-pthread"], xacSonameArgs(opts))));
    return append(head_2, dirArgs, libArgs, (al_truthy(android) ? ["-llog", "-o", outPath] : ["-o", outPath]));
  } else {
    const head_2 = (al_truthy(apple) ? append([tool], xacDarwinLinkArchArgs(opts), [objPath]) : (al_truthy(android) ? [tool, objPath] : [tool, objPath, "-pthread"]));
    return append(
      head_2,
      dirArgs,
      libArgs,
      ["-o", outPath],
      (al_truthy(xacDarwinTargetP(opts)) ? ["-lpthread", "-lm"] : null)
    );
  }
}

/** Return the final path component of a POSIX path (the whole path when it has no slash). */
// local
/** @param {string} path @returns {string} */
function xacPathBasename(path) {
  return al_sub(path, al_wrap((xacLastSlash(path, al_wrap((al_len(path) - 1n))) + 1n)), al_len(path));
}

/** Return t when every byte from i on is in the portable DT_SONAME set [A-Za-z0-9._+-] (no '/', ',', blanks or controls). */
// local
/** @param {string} s @param {bigint} i @returns {boolean} */
function xacSonameCharsOkP(s, i) {
  if ((i >= al_len(s))) {
    return true;
  } else {
    const c = al_at(s, i);
    if ((((c >= 48n) && (c <= 57n)) ||
      ((c >= 65n) && (c <= 90n)) ||
      ((c >= 97n) && (c <= 122n)) ||
      (c === 46n) ||
      (c === 95n) ||
      (c === 43n) ||
      (c === 45n))) {
      return xacSonameCharsOkP(s, al_wrap((i + 1n)));
    } else {
      return null;
    }
  }
}

/**
 * DT_SONAME of an ELF --link-shared output: --soname when given, else the --link-shared basename on Android
 * (Bionic's loader and Gradle jniLibs resolve libraries by soname); nil when the link sets no soname.
 */
/** @param {XacOpts} opts @returns {unknown} */
function xacLinkSoname(opts) {
  const explicit = (opts.get("soname") ?? null);
  const dest = (opts.get("link-shared") ?? null);
  if ((!(explicit === null))) {
    return explicit;
  } else if (((!(dest === null)) && al_truthy(xacAndroidTargetP(opts)))) {
    return xacPathBasename(dest);
  } else {
    return null;
  }
}

/**
 * Diagnostic for an unusable --soname (or derived Android soname), or nil: it needs an ELF --link-shared output
 * and 1..255 portable bytes other than "." and "..".
 */
/** @param {XacOpts} opts @returns {unknown} */
function xacSonameErr(opts) {
  const so = xacLinkSoname(opts);
  const explicit = al_bool((!((opts.get("soname") ?? null) === null)));
  if ((al_truthy(explicit) && ((opts.get("link-shared") ?? null) === null))) {
    return "--soname requires --link-shared";
  } else if ((al_truthy(explicit) &&
    (al_truthy(xacAppleTargetP(opts)) ||
      al_truthy(xacWindowsTargetP(opts)) ||
      al_truthy(xacWasmTargetP(opts))))) {
    return "--soname applies only to ELF (Linux / Android) --link-shared outputs";
  } else if ((so === null)) {
    return null;
  } else if (((al_len(so) === 0n) ||
    (al_len(so) > 255n) ||
    al_equal(so, ".") ||
    al_equal(so, "..") ||
    (!(al_truthy(xacSonameCharsOkP(so, 0n)))))) {
    return ("invalid " + (al_truthy(explicit) ? "--soname" : "Android soname derived from the --link-shared file name") + " value: '" + so + "' (expected 1..255 bytes of [A-Za-z0-9._+-]" + (al_truthy(explicit) ? ")" : "; pass --soname <name>)"));
  } else {
    return null;
  }
}

/** `-Xlinker -soname -Xlinker <name>` (the -Wl, form would split a name on commas), or nil without a soname. */
// local
/** @param {XacOpts} opts @returns {XacStrlist} */
function xacSonameArgs(opts) {
  const so = xacLinkSoname(opts);
  if ((so === null)) {
    return null;
  } else {
    return ["-Xlinker", "-soname", "-Xlinker", so];
  }
}

/**
 * Android .so hardening flags: DT_SONAME, a non-executable PT_GNU_STACK and a hard link error on any text
 * relocation (DF_TEXTREL), which Android 6.0+ refuses to load for 64-bit libraries.
 */
// local
/** @param {XacOpts} opts @returns {XacStrlist} */
function xacAndroidSharedArgs(opts) {
  return append(xacSonameArgs(opts), ["-Wl,-z,noexecstack", "-Wl,-z,text"]);
}

/**
 * clang driver flags pinning a macOS link to arm64 and to the object's LC_BUILD_VERSION minos (--minos, else 14.0), so
 * ld64 never warns that the object targets a newer macOS than the link; iOS links keep the toolchain defaults.
 */
// local
/** @param {XacOpts} opts @returns {XacStrlist} */
function xacDarwinLinkArchArgs(opts) {
  if (al_truthy(xacDarwinTargetP(opts))) {
    return ["-arch", "arm64", ("-mmacosx-version-min=" + al_map_get_or(opts, "minos", "14.0"))];
  } else {
    return null;
  }
}

/** Return the staged object filename matching the target's object format (out.o, out.obj, or out.wasm). */
/** @param {XacOpts} opts @returns {string} */
function xacStagedObjName(opts) {
  if (al_truthy(xacWindowsTargetP(opts))) {
    return "out.obj";
  } else if (al_truthy(xacWasmTargetP(opts))) {
    return "out.wasm";
  } else {
    return "out.o";
  }
}

/** Print the exact Android NDK / Windows cross-link command line to stderr before running it (skipped under --json). */
/** @param {XacOpts} opts @param {XacStrlist} argv @caps (!io !fs) @returns {unknown} */
function xacEchoCrossLinkCmd(opts, argv) {
  if ((((opts.get("json") ?? null) === null) &&
    ((opts.get("link-staticlib") ?? null) === null) &&
    (al_truthy(xacAndroidTargetP(opts)) || al_truthy(xacWindowsTargetP(opts))))) {
    return xacWriteStderr(("xa_cli: link: " + xacArgvToCmdline(argv) + "\n"));
  } else {
    return null;
  }
}

/**
 * Compile to a staged .o file and either publish --out-obj or invoke host cc/ar for --link-exe/--link-shared/--link-staticlib.
 * A native macOS `darwin-tmp-link` build links into a private temporary directory that is removed afterwards.
 */
/** @param {XacOpts} opts @param {string} compiler @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacDoCompileObj(opts, compiler, t0) {
  if (al_truthy((opts.get("darwin-tmp-link") ?? null))) {
    return xacLetOkWith(
      e(xacErrOpts(opts, "compile", e, 1n, t0)),
      dir(xacMktempDir("xa_cli_bin"))(),
      (() => {
        const rc = xacDoCompileObjAt(mapPut(opts, "link-exe", xacPathJoin(dir, "a.out")), compiler, t0);
        xacRmTempDir(dir);
        return rc;
      })()
    );
  } else {
    return xacDoCompileObjAt(opts, compiler, t0);
  }
}

/** Host dsymutil tool for Apple `-g` links: `$DSYMUTIL` when vetted, else `dsymutil` on PATH. */
// local
/** @caps (!fs-ro !exec !try) @returns {unknown} */
function xacFindAppleDsymutil() {
  const ev = xacGetenv("DSYMUTIL");
  const hit = (((ev === null) || (al_len(ev) === 0n) || al_truthy(xacHasBadPathCtrlP(ev))) ? null : (al_truthy(xacAbsPathP(ev)) ? (al_truthy(xacJitSafeExecP(ev)) ? ev : null) : ((stringFind(ev, "/", 0n) >= 0n) ? null : xacFindHostBin(ev))));
  if ((hit === null)) {
    return xacFindHostBin("dsymutil");
  } else {
    return hit;
  }
}

/** Preflight `dsymutil` when Apple `-g` linking needs `.dSYM` bundle generation before deleting the temp `.o`. */
// local
/** @param {XacOpts} opts @caps (!fs-ro !exec !try) @returns {XacResult<unknown>} */
function xacPreflightAppleDsymutil(opts) {
  if ((!al_truthy(xacAppleDebugLinkP(opts)))) {
    return cons(true, null);
  } else {
    const ds = xacFindAppleDsymutil();
    if ((ds === null)) {
      return cons(
        null,
        ("-g with --" + al_or(xacLinkMode(opts), () => "link-exe") + " on Apple targets requires 'dsymutil' to generate <out>.dSYM" + " (not found on PATH; install Xcode Command Line Tools or set DSYMUTIL=/abs/path/dsymutil)")
      );
    } else {
      return cons(true, ds);
    }
  }
}

/** True when `path` exists as a symbolic link (via `lstat`, S_IFLNK = 0120000 = 40960). */
// local
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xacAppleSymlinkP(path) {
  const lst = xacTryLstat(path);
  return (al_bool((!(lst === null))) && al_bool(((nth(2n, lst) & 61440n) === 40960n)));
}

/**
 * Run `dsymutil <dest> -o <dest>.dSYM.tmp.<ns>` while `staged-obj` still exists, refuse pre-existing
 * `<dest>.dSYM` symlinks, atomically publish only on success, and clean up `dest` + partial bundle on failure.
 */
// local
/** @param {XacOpts} opts @param {string} dsymutil @param {string} dest @param {string} stagedObj @param {string} tmpDir @param {boolean} emitOk @param {boolean} willRun @param {boolean} tmpLink @param {string} bname @param {string} lerr @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacFinishAppleDsym(opts, dsymutil, dest, stagedObj, tmpDir, emitOk, willRun, tmpLink, bname, lerr, t0) {
  const dsymOut = (dest + ".dSYM");
  const stagedDsym = (dsymOut + ".tmp." + al_str(sysTimeNs()));
  if (al_truthy(xacAppleSymlinkP(dsymOut))) {
    xacSafeUnlink(stagedObj);
    xacRmTempDir(tmpDir);
    xacSafeUnlink(dest);
    return xacErrOpts(opts, "compile", ("refusing symlinked dSYM output: " + dsymOut), 1n, t0);
  } else {
    const dex = sysExec([dsymutil, dest, "-o", stagedDsym], "");
    const drc = nth(0n, dex);
    const dout = nth(1n, dex);
    const derr = nth(2n, dex);
    xacSafeUnlink(stagedObj);
    xacRmTempDir(tmpDir);
    if ((!(drc === 0n))) {
      xacRmTempDir(stagedDsym);
      xacSafeUnlink(dest);
      return xacEmitBuildFail(opts, dout, derr, drc, "dsymutil failed", t0);
    } else if ((xacTryStat(stagedDsym) === null)) {
      xacRmTempDir(stagedDsym);
      xacSafeUnlink(dest);
      return xacErrOpts(opts, "compile", ("dsymutil did not produce expected bundle: " + dsymOut), 1n, t0);
    } else if (al_truthy(xacAppleSymlinkP(dsymOut))) {
      xacRmTempDir(stagedDsym);
      xacSafeUnlink(dest);
      return xacErrOpts(opts, "compile", ("refusing symlinked dSYM output: " + dsymOut), 1n, t0);
    } else {
      if ((!(xacTryLstat(dsymOut) === null))) {
        xacRmTempDir(dsymOut);
      }
      if ((!(al_truthy(sysRename(stagedDsym, dsymOut))))) {
        xacRmTempDir(stagedDsym);
        xacSafeUnlink(dest);
        return xacErrOpts(opts, "compile", ("could not publish dSYM bundle: " + dsymOut), 1n, t0);
      } else {
        if (al_truthy(emitOk)) {
          xacEmitBuildOk(opts, dest, bname, lerr, t0);
        }
        if (al_truthy(willRun)) {
          return xacRunBuilt(opts, dest, tmpLink, bname, t0);
        } else {
          return 0n;
        }
      }
    }
  }
}

/**
 * `xac-do-compile-obj` for a resolved destination: a temporary macOS link runs only under --run or --acr (like the
 * Linux temporary ELF), prints no build line, and its executable is unlinked after the run.
 */
// local
/** @param {XacOpts} opts @param {string} compiler @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacDoCompileObjAt(opts, compiler, t0) {
  return xacLetOkWith(
    e(xacErrOpts(opts, "compile", e, 1n, t0)),
    linkTool(xacPreflightLinkTool(opts))(dsymutilTool(xacPreflightAppleDsymutil(opts))),
    (() => {
      const outObj = (opts.get("out-obj") ?? null);
      const linkExe = (opts.get("link-exe") ?? null);
      const linkShared = (opts.get("link-shared") ?? null);
      const linkStatic = (opts.get("link-staticlib") ?? null);
      const dest = (
        al_truthy(outObj)
          ? outObj
          : (al_truthy(linkExe) ? linkExe : (al_truthy(linkShared) ? linkShared : linkStatic))
      );
      const tmpLink = al_bool((!((opts.get("darwin-tmp-link") ?? null) === null)));
      const willRun = (
        (!(linkExe === null))
          ? (
            (!((opts.get("run") ?? null) === null))
              ? true
              : (al_truthy(tmpLink) ? al_bool((!((opts.get("acr") ?? null) === null))) : null)
          )
          : null
      );
      const emitOk = (al_truthy((opts.get("json") ?? null)) ? al_bool((!al_truthy(willRun))) : (al_truthy(tmpLink) ? null : true));
      return xacLetOkWith(
        e(xacErrOpts(opts, "compile", e, 1n, t0)),
        tmpDir(xacBuildStagingDir(dest))(),
        (() => {
          const stagedObj = xacPathJoin(tmpDir, xacStagedObjName(opts));
          const cmd = xacObjCompileArgv((
            al_truthy((opts.get("debug-info") ?? null))
              ? mapPut(opts, "debug-parts", xacDebugParts(opts, compiler))
              : opts
          ), compiler, stagedObj);
          const ex = sysExec(cmd, "");
          const rc = nth(0n, ex);
          const out = nth(1n, ex);
          const err = nth(2n, ex);
          if ((!(rc === 0n))) {
            xacRmTempDir(tmpDir);
            return xacEmitBuildFail(opts, out, err, rc, "compiler failed", t0);
          } else if ((!al_truthy(xacRegularFileP(stagedObj)))) {
            xacRmTempDir(tmpDir);
            if (al_truthy((opts.get("json") ?? null))) {
              return xacEmitJsonErr("compile", xacPickErrMsg(out, err, "compiler produced no object output"), 1n, t0);
            } else {
              xacForwardIo(out, err);
              return xacErr("compiler produced no object output");
            }
          } else if ((!(outObj === null))) {
            const pubOk = sysRename(stagedObj, outObj);
            xacRmTempDir(tmpDir);
            if ((!al_truthy(pubOk))) {
              return xacErrOpts(opts, "compile", ("could not publish output: " + outObj), 1n, t0);
            } else {
              if (al_truthy(emitOk)) {
                xacEmitBuildOk(opts, outObj, "obj", err, t0);
              }
              return 0n;
            }
          } else {
            const stagedLink = xacPathJoin(tmpDir, "out_linked");
            const lcmd = xacBuildHostLinkArgv(opts, linkTool, stagedObj, stagedLink);
            const _echo = xacEchoCrossLinkCmd(opts, lcmd);
            const lex = sysExec(lcmd, "");
            const lrc = nth(0n, lex);
            const lout = nth(1n, lex);
            const lerr = nth(2n, lex);
            const bname = ((!(linkStatic === null)) ? "link-staticlib" : ((!(linkShared === null)) ? "link-shared" : "link-exe"));
            const needDsym = al_bool((!(dsymutilTool === null)));
            if ((!al_truthy(needDsym))) {
              xacSafeUnlink(stagedObj);
            }
            if ((!(lrc === 0n))) {
              if (al_truthy(needDsym)) {
                xacSafeUnlink(stagedObj);
              }
              xacRmTempDir(tmpDir);
              return xacEmitBuildFail(opts, lout, lerr, lrc, (bname + " failed"), t0);
            } else if ((!al_truthy(xacRegularFileP(stagedLink)))) {
              if (al_truthy(needDsym)) {
                xacSafeUnlink(stagedObj);
              }
              xacRmTempDir(tmpDir);
              if (al_truthy((opts.get("json") ?? null))) {
                return xacEmitJsonErr("compile", xacPickErrMsg(lout, lerr, (bname + " produced no output")), 1n, t0);
              } else {
                xacForwardIo(lout, lerr);
                return xacErr((bname + " produced no output"));
              }
            } else if ((!(al_truthy(sysRename(stagedLink, dest))))) {
              if (al_truthy(needDsym)) {
                xacSafeUnlink(stagedObj);
              }
              xacRmTempDir(tmpDir);
              return xacErrOpts(opts, "compile", ("could not publish output: " + dest), 1n, t0);
            } else if (al_truthy(needDsym)) {
              return xacFinishAppleDsym(opts, dsymutilTool, dest, stagedObj, tmpDir, emitOk, willRun, tmpLink, bname, lerr, t0);
            } else {
              xacRmTempDir(tmpDir);
              if (al_truthy(emitOk)) {
                xacEmitBuildOk(opts, dest, bname, lerr, t0);
              }
              if (al_truthy(willRun)) {
                return xacRunBuilt(opts, dest, tmpLink, bname, t0);
              } else {
                return 0n;
              }
            }
          }
        })()
      );
    })()
  );
}

/** Allocate staging for a build: returns (cons t (vec tmp-dir staged-file)) or (cons nil err). */
// local
/** @param {XacOpts} opts @param {unknown} destination @param {unknown} xaoDestination @caps (!fs !exec !try) @returns {XacResult<unknown>} */
function xacAllocBuildStage(opts, destination, xaoDestination) {
  if (al_truthy(xaoDestination)) {
    return cons(true, [null, null]);
  } else if (((!(destination === null)) &&
    ((opts.get("xao-cache") ?? null) === null) &&
    (!al_truthy(xacFastEligibleP(opts))))) {
    const stageDir = xacDirname(destination);
    const sf = xacAllocStagingFile(stageDir, "");
    if ((pairp(sf) && al_eq(head(sf), sym("file")))) {
      return cons(true, [null, tail(sf)]);
    } else {
      const dr = xacBuildStagingDir(destination);
      if (al_truthy(head(dr))) {
        return cons(true, [tail(dr), null]);
      } else {
        return dr;
      }
    }
  } else {
    const dr = xacBuildStagingDir(destination);
    if (al_truthy(head(dr))) {
      return cons(true, [tail(dr), null]);
    } else {
      return dr;
    }
  }
}

/** Stage and execute the selected build (object/link, ACR, XAO, AArch64, fast daemon, or cold x86-64) and optionally run it. */
/** @param {XacOpts} opts @param {string} compiler @param {string} selfDir @param {bigint} t0 @caps (!io !fs !net !exec !try) @returns {bigint} */
function xacDoCompileWith(opts, compiler, selfDir, t0) {
  if (al_truthy(xacObjModeP(opts))) {
    return xacDoCompileObj(opts, compiler, t0);
  } else {
    const destination = (opts.get("bin") ?? null);
    const xaoDestination = (al_truthy((opts.get("xao-cache") ?? null)) ? destination : null);
    return xacLetOkWith(
      e(xacErrOpts(opts, "compile", e, 1n, t0)),
      (stage(xacAllocBuildStage(opts, destination, xaoDestination)))(),
      (() => {
        const tmpDir = al_at(stage, 0n);
        const stagedFile = al_at(stage, 1n);
        const staged = (
          al_truthy(xaoDestination)
            ? xaoDestination
            : (al_truthy(stagedFile) ? stagedFile : xacPathJoin(tmpDir, "out_bin"))
        );
        const fastStaged = (al_truthy(tmpDir) ? xacPathJoin(tmpDir, "out_fast") : null);
        const willRun = (
          (!((opts.get("run") ?? null) === null))
            ? true
            : (al_truthy((opts.get("acr") ?? null)) ? al_bool((destination === null)) : null)
        );
        const emitOk = (al_truthy((opts.get("check-only") ?? null)) ? null : (al_truthy((opts.get("json") ?? null)) ? al_bool((!al_truthy(willRun))) : ((al_truthy((opts.get("acr") ?? null)) && (destination === null)) ? null : true)));
        const res = (al_truthy((opts.get("xao-cache") ?? null)) ? cons(xacBuildXao(opts, compiler, selfDir, staged, t0, emitOk), "xao") : ((al_truthy((opts.get("acr") ?? null)) && ((opts.get("acr-fastpath") ?? null) === null)) ? (() => {
          const bname = (al_truthy(xacA64TargetP(opts)) ? "acr-a64" : "acr");
          return cons(xacBuildElfAs(opts, compiler, staged, bname, t0, emitOk), bname);
        })() : (al_truthy(xacA64TargetP(opts)) ? cons(xacBuildElfAs(opts, compiler, staged, "aarch64", t0, emitOk), "aarch64") : ((al_truthy(xacFastEligibleP(opts)) && al_truthy(xacTryBuildFast(opts, compiler, fastStaged))) ? cons(xacFinishBuild(opts, fastStaged, "daemon", "", t0, emitOk), "daemon") : cons(xacBuildElf(opts, compiler, staged, t0, emitOk), "x86-64")))));
        const brc = head(res);
        const usedBackend = tail(res);
        if ((brc === -2n)) {
          const xfiles = (opts.get("xao-files") ?? null);
          const multiX = (pairp(xfiles) && pairp(tail(xfiles)));
          const fbFile = ((pairp(xfiles) && (!al_truthy(multiX))) ? head(xfiles) : (opts.get("file") ?? null));
          const fbOpts = mapPut(mapDel(mapDel(mapDel(mapDel(opts, "xao-cache"), "auto-xao"), "xao-files"), "xao-nan-fallback"), "file", fbFile);
          if ((!(tmpDir === null))) {
            xacRmTempDir(tmpDir);
          } else if ((!(stagedFile === null))) {
            const _ = xaTry(
              (() => {
                return sysUnlink(stagedFile);
              })
            );
            null;
          } else {
            null;
          }
          if (al_truthy(multiX)) {
            return xacDoCompileFile(fbOpts, fbFile, compiler, selfDir, t0);
          } else {
            return xacDoCompileWith(fbOpts, compiler, selfDir, t0);
          }
        } else {
          const runPath = (al_truthy(destination) ? destination : (al_equal(usedBackend, "daemon") ? fastStaged : staged));
          const rc = (
            (brc === 0n)
              ? xacRunBuilt(opts, runPath, al_bool((destination === null)), usedBackend, t0)
              : brc
          );
          if ((!(tmpDir === null))) {
            xacRmTempDir(tmpDir);
          } else if (((!(stagedFile === null)) && (!(brc === 0n)))) {
            const _ = xaTry(
              (() => {
                return sysUnlink(stagedFile);
              })
            );
            null;
          } else {
            null;
          }
          if (((rc === 0n) && al_truthy((opts.get("check-only") ?? null)))) {
            return xacEmitCheckOk(opts, t0);
          } else {
            return rc;
          }
        }
      })()
    );
  }
}

/** Report a successful --check-only compile (every front-end and back-end check passed; no artifact kept). */
// local
/** @param {XacOpts} opts @param {bigint} t0 @caps !io @returns {bigint} */
function xacEmitCheckOk(opts, t0) {
  const src = al_or(
    (opts.get("orig-file") ?? null),
    () => al_or((opts.get("file") ?? null), () => al_or((opts.get("manifest") ?? null), () => ""))
  );
  const ms = xacFormatMs((sysTimeNs() - t0));
  if (al_truthy((opts.get("json") ?? null))) {
    print(("{\"ok\":true,\"stage\":\"check\",\"file\":" + xacJsonStr(src) + ",\"ms\":" + ms + "}"));
  } else {
    print(("Checked " + src + " (no errors, no artifact) in " + ms + " ms"));
  }
  return 0n;
}

/** Remove the temporary optimized source file and temp directory produced by alien-opt. */
/** @param {unknown} optPair @caps (!fs !exec !try) */
function xacCleanupOptPair(optPair) {
  if ((!(optPair === null))) {
    xacSafeUnlink(tail(optPair));
    return xacRmTempDir(head(optPair));
  } else {
    return null;
  }
}

/** Run the proof-carrying E-Graph optimizer (alien-opt) into a private temp file before compilation or extraction. */
/** @param {XacOpts} opts @param {string} selfDir @param {string} srcPath @caps (!io !fs !exec !try) @returns {XacResult<unknown>} */
function xacRunEgraphOpt(opts, selfDir, srcPath) {
  return xacLetOk(
    (optBin(xacResolveOptBin(opts, selfDir)))(tmpDir(xacMktempDir("xa_cli_opt"))),
    (() => {
      const tmpOpt = xacPathJoin(tmpDir, "opt.aln");
      const lawsP = (opts.get("opt-laws") ?? null);
      const wantStats = (opts.get("opt-stats") ?? null);
      const r0 = reverse([optBin, "--file", srcPath, "--out", tmpOpt]);
      const r1 = ((wantStats === null) ? r0 : xacPushOptFlag(r0, "--stats", true));
      const r2 = ((lawsP === null) ? r1 : xacPushOptKv(r1, "--laws", lawsP));
      const cmd = reverse(r2);
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      if ((!(rc === 0n))) {
        xacRmTempDir(tmpDir);
        if (((opts.get("json") ?? null) === null)) {
          xacForwardIo(out, err);
        }
        return cons(
          null,
          (
            al_truthy((opts.get("json") ?? null))
              ? xacPickErrMsg(out, err, "alien-opt failed")
              : "alien-opt failed"
          )
        );
      } else {
        if (((opts.get("json") ?? null) === null)) {
          if (al_truthy(wantStats)) {
            xacWriteStdout(out);
          }
          xacWriteStderr(err);
        }
        return cons(true, cons(tmpDir, tmpOpt));
      }
    })()
  );
}

/** Invoke alien-lean on a prepared source file with optional --out, --module, and --stats flags. */
/** @param {XacOpts} opts @param {string} selfDir @param {string} srcPath @param {string} origPath @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacRunLeanOn(opts, selfDir, srcPath, origPath, t0) {
  return xacLetOkWith(
    e(xacErrOpts(opts, "lean", e, 1n, t0)),
    (leanBin(xacResolveLeanBin(opts, selfDir)))(),
    (() => {
      const outP = (opts.get("lean-out") ?? null);
      const modP = (opts.get("lean-module") ?? null);
      const statsP = (opts.get("stats") ?? null);
      const r0 = reverse([leanBin, "--file", srcPath]);
      const r1 = ((outP === null) ? r0 : xacPushOptKv(r0, "--out", outP));
      const r2 = ((modP === null) ? r1 : xacPushOptKv(r1, "--module", modP));
      const r3 = ((statsP === null) ? r2 : xacPushOptFlag(r2, "--stats", true));
      const cmd = reverse(r3);
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      const nrc = xacNormRc(rc);
      if (al_truthy((opts.get("json") ?? null))) {
        if ((rc === 0n)) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"lean\",\"file\":",
                xacJsonStr(origPath),
                ",\"stdout\":",
                xacJsonStr(out),
                ",\"stderr\":",
                xacJsonStr(err),
                ",\"rc\":0,\"ms\":",
                xacFormatMs((sysTimeNs() - t0)),
                "}"
              ]
            )
          );
          return 0n;
        } else {
          return xacEmitJsonErr("lean", xacPickErrMsg(out, err, "alien-lean failed"), nrc, t0);
        }
      } else {
        xacForwardIo(out, err);
        return nrc;
      }
    })()
  );
}

/** Handle --lean mode: bundle imports, expand macros, optionally run alien-opt, and extract to Lean 4. */
/** @param {XacOpts} opts @param {string} selfDir @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacDoLean(opts, selfDir, t0) {
  const fileP = (opts.get("file") ?? null);
  if (al_truthy((opts.get("no-typecheck") ?? null))) {
    return xacErrOpts(
      opts,
      "lean",
      "--lean cannot be combined with --no-typecheck (formal verification/extraction requires full static type checking)",
      1n,
      t0
    );
  } else if (al_truthy(xacNonX64TargetP(opts))) {
    return xacErrOpts(
      opts,
      "lean",
      ("--lean does not support --target " + (opts.get("target") ?? null)),
      1n,
      t0
    );
  } else if ((fileP === null)) {
    return xacErrOpts(opts, "lean", "--lean requires --file <path>", 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "lean", ("input file not found: " + fileP), 1n, t0);
  } else {
    return xacLetTagged(
      e(xacErrOpts(opts, "lean", e, 1n, t0)),
      sym("bundled"),
      workPath0,
      bpair,
      xacPrepareBundledFile(opts, fileP, selfDir),
      xacLetTagged(
        e(
          (() => {
            xacCleanupBundle(bpair);
            return xacErrOpts(opts, "lean", e, 1n, t0);
          })()
        ),
        sym("expanded"),
        workPath,
        mpair,
        xacMaybeExpandMacros(opts, selfDir, workPath0, bpair),
        (
          al_truthy((opts.get("opt") ?? null))
            ? xacLetOkWith(
              e(
                (() => {
                  xacCleanupMac(mpair);
                  xacCleanupBundle(bpair);
                  return xacErrOpts(opts, "opt", e, 1n, t0);
                })()
              ),
              (optPair(xacRunEgraphOpt(opts, selfDir, workPath)))(),
              (() => {
                const rc = xacRunLeanOn(opts, selfDir, tail(optPair), fileP, t0);
                xacCleanupOptPair(optPair);
                xacCleanupMac(mpair);
                xacCleanupBundle(bpair);
                return rc;
              })()
            )
            : (() => {
              const rc = xacRunLeanOn(opts, selfDir, workPath, fileP, t0);
              xacCleanupMac(mpair);
              xacCleanupBundle(bpair);
              return rc;
            })()
        )
      )
    );
  }
}

/** Invoke alien-render on a prepared source file to translate Alien into py, js, ts, rust, go, erl, cpp, or compact syntax. */
/** @param {XacOpts} opts @param {string} selfDir @param {string} srcPath @param {string} origPath @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacRunRenderOn(opts, selfDir, srcPath, origPath, t0) {
  return xacLetOkWith(
    e(xacErrOpts(opts, "render", e, 1n, t0)),
    (renderBin(xacResolveRenderBin(opts, selfDir)))(),
    (() => {
      const langP = (opts.get("render") ?? null);
      const outP = (opts.get("lean-out") ?? null);
      const annP = (opts.get("annotate") ?? null);
      const statsP = (opts.get("stats") ?? null);
      const r0 = reverse([renderBin, "--file", srcPath, "--lang", langP]);
      const r1 = ((outP === null) ? r0 : xacPushOptKv(r0, "--out", outP));
      const r2 = ((annP === null) ? r1 : xacPushOptFlag(r1, "--annotate", true));
      const r3 = ((statsP === null) ? r2 : xacPushOptFlag(r2, "--stats", true));
      const cmd = reverse(r3);
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = nth(1n, ex);
      const err = nth(2n, ex);
      const nrc = xacNormRc(rc);
      if (al_truthy((opts.get("json") ?? null))) {
        if ((rc === 0n)) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"render\",\"file\":",
                xacJsonStr(origPath),
                ",\"lang\":",
                xacJsonStr(langP),
                ",\"stdout\":",
                xacJsonStr(out),
                ",\"stderr\":",
                xacJsonStr(err),
                ",\"rc\":0,\"ms\":",
                xacFormatMs((sysTimeNs() - t0)),
                "}"
              ]
            )
          );
          return 0n;
        } else {
          return xacEmitJsonErr("render", xacPickErrMsg(out, err, "alien-render failed"), nrc, t0);
        }
      } else {
        xacForwardIo(out, err);
        return nrc;
      }
    })()
  );
}

/** Handle --render mode: bundle imports, expand macros, optionally run alien-opt, and render to the target syntax. */
/** @param {XacOpts} opts @param {string} selfDir @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacDoRender(opts, selfDir, t0) {
  const fileP = (opts.get("file") ?? null);
  if (al_truthy(xacNonX64TargetP(opts))) {
    return xacErrOpts(
      opts,
      "render",
      ("--render does not support --target " + (opts.get("target") ?? null)),
      1n,
      t0
    );
  } else if ((fileP === null)) {
    return xacErrOpts(opts, "render", "--render requires --file <path>", 1n, t0);
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "render", ("input file not found: " + fileP), 1n, t0);
  } else {
    return xacLetTagged(
      e(xacErrOpts(opts, "render", e, 1n, t0)),
      sym("bundled"),
      workPath0,
      bpair,
      xacPrepareBundledFile(opts, fileP, selfDir),
      xacLetTagged(
        e(
          (() => {
            xacCleanupBundle(bpair);
            return xacErrOpts(opts, "render", e, 1n, t0);
          })()
        ),
        sym("expanded"),
        workPath,
        mpair,
        xacMaybeExpandMacros(opts, selfDir, workPath0, bpair),
        (
          al_truthy((opts.get("opt") ?? null))
            ? xacLetOkWith(
              e(
                (() => {
                  xacCleanupMac(mpair);
                  xacCleanupBundle(bpair);
                  return xacErrOpts(opts, "opt", e, 1n, t0);
                })()
              ),
              (optPair(xacRunEgraphOpt(opts, selfDir, workPath)))(),
              (() => {
                const rc = xacRunRenderOn(opts, selfDir, tail(optPair), fileP, t0);
                xacCleanupOptPair(optPair);
                xacCleanupMac(mpair);
                xacCleanupBundle(bpair);
                return rc;
              })()
            )
            : (() => {
              const rc = xacRunRenderOn(opts, selfDir, workPath, fileP, t0);
              xacCleanupMac(mpair);
              xacCleanupBundle(bpair);
              return rc;
            })()
        )
      )
    );
  }
}

/** Return true if a path is a symlink or not a regular file via sys-lstat (guards --fmt-in-place without forking). */
/** @param {unknown} path @caps (!fs-ro !try) @returns {boolean} */
function xacPathNotRegularP(path) {
  return (
    (path === null)
      ? true
      : (
        (al_len(path) === 0n)
          ? true
          : al_or(xacHasBadCtrlP(path), () => al_bool((!al_truthy(xacLstatRegularP(path)))))
      )
  );
}

/** Tail-recursively replace every occurrence of needle in text with repl. */
/** @param {string} text @param {string} needle @param {string} repl @param {bigint} pos @param {XacStrlist} acc @returns {string} */
function xacReplaceAllLoop(text, needle, repl, pos, acc) {
  const hit = stringFind(text, needle, pos);
  if ((hit < 0n)) {
    return bytesConcat(reverse(cons(al_sub(text, pos, al_len(text)), acc)));
  } else {
    return xacReplaceAllLoop(text, needle, repl, al_wrap((hit + al_len(needle))), cons(repl, cons(al_sub(text, pos, hit), acc)));
  }
}

/** Rewrite temporary snapshot paths back to the user's original filename in formatter diagnostics. */
/** @param {string} text @param {string} needle @param {string} repl @returns {string} */
function xacReplaceAll(text, needle, repl) {
  if (((al_len(needle) === 0n) || al_equal(needle, repl))) {
    return text;
  } else {
    return xacReplaceAllLoop(text, needle, repl, 0n, null);
  }
}

/** Handle --fmt / --fmt-in-place / --fmt-check: validate safety constraints and invoke alien-fmt with requested pass toggles. */
/** @param {XacOpts} opts @param {string} selfDir @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacDoFmt(opts, selfDir, t0) {
  const fileP = (opts.get("file") ?? null);
  const origP = xacOrigLabel(opts, "file");
  const inPlace = (opts.get("fmt-in-place") ?? null);
  const checkOnly = (opts.get("fmt-check") ?? null);
  if ((fileP === null)) {
    return xacErrOpts(opts, "fmt", "--fmt requires --file <path>", 1n, t0);
  } else if ((al_truthy(inPlace) && al_truthy(checkOnly))) {
    return xacErrOpts(opts, "fmt", "--fmt-in-place and --fmt-check are mutually exclusive", 1n, t0);
  } else if ((al_truthy(inPlace) && (!((opts.get("orig-file") ?? null) === null)))) {
    return xacErrOpts(
      opts,
      "fmt",
      "--fmt-in-place requires a regular file path (not a pipe/fd stream)",
      1n,
      t0
    );
  } else if ((al_truthy(inPlace) && al_truthy(xacPathNotRegularP(fileP)))) {
    return xacErrOpts(
      opts,
      "fmt",
      ("--fmt-in-place refuses to overwrite symlink or non-regular file: " + origP),
      1n,
      t0
    );
  } else if ((!al_truthy(xacRegularFileP(fileP)))) {
    return xacErrOpts(opts, "fmt", ("input file not found: " + origP), 1n, t0);
  } else {
    const fres = xacResolveFmtBin(opts, selfDir);
    if ((head(fres) === null)) {
      return xacErrOpts(opts, "fmt", tail(fres), 1n, t0);
    } else {
      const fmtBin = tail(fres);
      const r0 = [fmtBin];
      const r1 = (al_truthy(inPlace) ? cons("-i", r0) : r0);
      const r2 = (al_truthy(checkOnly) ? cons("--check", r1) : r1);
      const r3 = (al_truthy((opts.get("no-letstar") ?? null)) ? cons("--no-letstar", r2) : r2);
      const r4 = (al_truthy((opts.get("no-thread") ?? null)) ? cons("--no-thread", r3) : r3);
      const r5 = (al_truthy((opts.get("no-cond") ?? null)) ? cons("--no-cond", r4) : r4);
      const r6 = (al_truthy((opts.get("no-and") ?? null)) ? cons("--no-and", r5) : r5);
      const cmd = reverse(cons(fileP, cons("--", r6)));
      const ex = sysExec(cmd, "");
      const rc = nth(0n, ex);
      const out = xacReplaceAll(nth(1n, ex), fileP, origP);
      const err = xacReplaceAll(nth(2n, ex), fileP, origP);
      const nrc = xacNormRc(rc);
      if (al_truthy((opts.get("json") ?? null))) {
        if ((rc === 0n)) {
          print(
            bytesConcat(
              [
                "{\"ok\":true,\"stage\":\"fmt\",\"file\":",
                xacJsonStr(origP),
                ",\"in_place\":",
                (al_truthy(inPlace) ? "true" : "false"),
                ",\"check\":",
                (al_truthy(checkOnly) ? "true" : "false"),
                ",\"stdout\":",
                xacJsonStr(out),
                ",\"stderr\":",
                xacJsonStr(err),
                ",\"rc\":0,\"ms\":",
                xacFormatMs((sysTimeNs() - t0)),
                "}"
              ]
            )
          );
          return 0n;
        } else {
          return xacEmitJsonErr("fmt", xacPickErrMsg(out, err, "alien-fmt failed"), nrc, t0);
        }
      } else {
        xacForwardIo(out, err);
        return nrc;
      }
    }
  }
}

/** Validate ownership/permissions along --xao-cache ancestors and atomically cache a SHA-256-keyed multi-file bundle; pgdecide/pgsafe stay byte-identical to the linker's self-contained xal-pgsafe-defs-script (Phase 22 runs them without the st prelude; no /usr/bin/getent, e.g. macOS, rejects). */
/** @param {unknown} xaoDir @param {string} bundleSrc @caps (!fs-ro !exec !try) @returns {XacResult<string>} */
function xacEnsureBundleCached(xaoDir, bundleSrc) {
  if (((xaoDir === null) || (al_len(xaoDir) === 0n) || al_truthy(xacHasBadPathCtrlP(xaoDir)))) {
    return cons(null, "invalid --xao-cache path");
  } else {
    const shit = xacPathSymlinkHit(xaoDir);
    if ((!(shit === null))) {
      return cons(null, ("Security error: refusing symlinked --xao-cache path: " + shit));
    } else {
      const script = ("set -eu; PATH=/usr/bin:/bin; umask 077; " + xacShPortableFns() + "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; " + "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$2; case $directory in /*) ;; *) exit 1;; esac; chk_pfx \"$directory\"; me=$(id -u); " + "pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; " + "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; " + "parent=$directory; while :; do " + "if [ -e \"$parent\" ]; then " + "owner=$(st %u -- \"$parent\"); [ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; " + "mode=$(st %a -- \"$parent\"); " + "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$parent\" \"$mode\"; fi; " + "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; " + "mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; _ua=$(st %u:%a -- \"$directory\"); { [ \"$_ua\" = \"$me:700\" ] || [ \"$_ua\" = \"$me:2700\" ]; }; " + "t=$(mktemp -- \"$directory/.bundle.XXXXXXXX\"); trap 'rm -f -- \"$t\"' EXIT; cat > \"$t\"; " + "digest=$(sha256_ < \"$t\"); f=$directory/_bundle_${digest%% *}.aln; " + "if [ ! -L \"$f\" ] && [ -f \"$f\" ] && [ \"$(st %u:%a:%h -- \"$f\")\" = \"$me:600:1\" ] && cmp -s -- \"$t\" \"$f\"; then :; " + "else mv_t \"$t\" \"$f\"; fi; printf %s \"$f\"");
      const phys = xacRealpathMissing(xaoDir);
      const ex = (
        stringp(phys)
          ? sysExec(["/bin/sh", "-c", script, "_", xaoDir, phys], bundleSrc)
          : [1n, "", ""]
      );
      if ((head(ex) === 0n)) {
        return cons(true, head(tail(ex)));
      } else {
        return cons(null, ("Cannot prepare source bundle in private XAO cache: " + xaoDir));
      }
    }
  }
}

/** Return true iff source text src contains none of the conservative actor/import/socket needles. */
/** @param {string} src @param {XacStrlist} needles @returns {boolean} */
function xacAcrNoNeedlesP(src, needles) {
  if ((needles === null)) {
    return true;
  } else if ((stringFind(src, head(needles), 0n) >= 0n)) {
    return null;
  } else {
    return xacAcrNoNeedlesP(src, tail(needles));
  }
}

/**
 * Conservatively check whether single-file source path is strictly actor-free for stock delegation under --acr.
 * The reader folds ASCII case in every symbol (`SPAWN`, `|Import|` and `DefMacro` name the lowercase forms), so the
 * lowercase needles are matched against an ASCII-lowercased copy of the source.
 */
/** @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xacAcrSourceActorFreeP(path) {
  const r = xaTry(
    (() => {
      return readFile(path);
    })
  );
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    return xacAcrNoNeedlesP(stringDowncase(al_at(r, 1n)), [
      "import",
      "load",
      "include",
      "require",
      "defmacro",
      "spawn",
      "self",
      "send",
      "recv",
      "receive",
      "monitor",
      "!actors",
      "supervisor",
      "link",
      "unlink",
      "trap-exit",
      "exit-actor",
      "epoll",
      "__acr",
      "acr-",
      "acr_",
      "unix-",
      "node-",
      "future",
      "pmap",
      "pfold",
      "par-run",
      "par-let",
      "proc-",
      "sys-exec",
      "read-line",
      "mmap-file",
      "xa-jit"
    ]);
  }
}

/** Extract canonical manifest-safe file paths from resolved `(path . src)` pairs, returning nil if any path has CR/LF. */
// local
/** @param {readonly XacStrpair[]} pairs @param {XacStrlist} acc @caps (!fs-ro !exec !try) @returns {unknown} */
function xacXaoPairPathsLoop(pairs, acc) {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const raw = head(head(pairs));
    const p = al_or(xacRealpath(raw), () => raw);
    if (((stringFind(p, "\n", 0n) >= 0n) || (stringFind(p, "\r", 0n) >= 0n))) {
      return null;
    } else {
      return xacXaoPairPathsLoop(tail(pairs), cons(p, acc));
    }
  }
}

/** Ordered list of all output-affecting option keys hashed into `--mod-cache` Layer-3 keys. */
// local
/** @returns {XacStrlist} */
function xacMcHashedOptKeys() {
  return [
    "target",
    "o2",
    "o1-set",
    "shake",
    "no-shake",
    "caps",
    "pure",
    "strict-types",
    "no-typecheck",
    "strict-c-abi",
    "check-contracts",
    "lib",
    "lib-prefix",
    "minos",
    "sdk-version",
    "android-api",
    "a64-lse",
    "a64-dotprod",
    "gc-size",
    "fp-contract",
    "acr",
    "runtime-set",
    "acr-coop",
    "acr-rt-qos",
    "acr-workers",
    "no-actor-fastpath",
    "acr-fastpath",
    "opt",
    "opt-laws",
    "opt-bin",
    "trace",
    "wasm-no-eh",
    "wasm-no-simd",
    "wasm-no-tail-call",
    "wasm-compact",
    "wasm-strip",
    "wasm-import-memory",
    "wasm-embedded",
    "wasm-min-pages",
    "wasm-max-pages"
  ];
}

/** Driver/routing option keys that do not alter compiled output bytes (safe to ignore in Layer-3 keys). */
// local
/** @returns {XacStrlist} */
function xacMcDriverOptKeys() {
  return [
    "file",
    "bin",
    "out-obj",
    "mod-cache",
    "lib-dir",
    "compiler",
    "json",
    "no-macro-cache",
    "fast",
    "native",
    "orig-file",
    "target-set",
    "_mc-dir",
    "_mc-comp-fp"
  ];
}

/** Deny-by-default check: every active option in `opts` must be explicitly allowlisted for Layer-3 caching. */
// local
/** @param {XacOpts} opts @param {XacStrlist} ks @param {XacStrlist} hashed @param {XacStrlist} driver @returns {boolean} */
function xacMcOptsAllowedLoop(opts, ks, hashed, driver) {
  if ((ks === null)) {
    return true;
  } else {
    const k = head(ks);
    if (((opts.get(k) ?? null) === null)) {
      return xacMcOptsAllowedLoop(opts, tail(ks), hashed, driver);
    } else if ((al_truthy(xacStrListContainsP(hashed, k)) || al_truthy(xacStrListContainsP(driver, k)))) {
      return xacMcOptsAllowedLoop(opts, tail(ks), hashed, driver);
    } else {
      return null;
    }
  }
}

/** True when `opts` is a pure single-output build with only allowlisted keys (fails closed on `--opt-stats`, `--run`, `-g`, etc.). */
// local
/** @param {XacOpts} opts @returns {boolean} */
function xacMcArtEligibleP(opts) {
  const outP = al_or((opts.get("out-obj") ?? null), () => (opts.get("bin") ?? null));
  return (
    stringp(outP)
      ? (
        (al_len(outP) > 0n)
          ? xacMcOptsAllowedLoop(opts, mapKeys(opts), xacMcHashedOptKeys(), xacMcDriverOptKeys())
          : null
      )
      : null
  );
}

/** Canonical string encoding of one option key/value pair for `--mod-cache` key derivation. */
// local
/** @param {XacOpts} opts @param {string} k @returns {string} */
function xacMcOptStr(opts, k) {
  const v = (opts.get(k) ?? null);
  if ((v === null)) {
    return "";
  } else if (al_eq(v, true)) {
    return (k + "=1\n");
  } else if (stringp(v)) {
    return (k + "=" + v + "\n");
  } else {
    return (k + "=" + al_str(v) + "\n");
  }
}

/** Build the canonical frontend/target/codegen flags digest string for `--mod-cache` Layer-3 isolation. */
// local
/** @param {XacOpts} opts @param {XacStrlist} ks @param {XacStrlist} acc @returns {string} */
function xacMcArtFlagsLoop(opts, ks, acc) {
  if ((ks === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xacMcArtFlagsLoop(opts, tail(ks), cons(xacMcOptStr(opts, head(ks)), acc));
  }
}

/** Digest `--opt` external inputs (`alien-opt` binary SHA-256 and `--opt-laws` file content SHA-256); nil fails closed. */
// local
/** @param {XacOpts} opts @param {string} mcDir @param {string} selfDir @caps (!fs !exec !try) @returns {unknown} */
function xacMcOptExtraFp(opts, mcDir, selfDir) {
  if (((opts.get("opt") ?? null) === null)) {
    return "";
  } else {
    const ob = xacResolveOptBin(opts, selfDir);
    if ((head(ob) === null)) {
      return null;
    } else {
      const ofp = xacMcCompFp(mcDir, tail(ob));
      if ((!stringp(ofp))) {
        return null;
      } else {
        const lp = (opts.get("opt-laws") ?? null);
        if ((lp === null)) {
          return ("opt-bin-fp=" + ofp + "\n");
        } else {
          const lr = xaTry(
            (() => {
              return readFile(lp);
            })
          );
          if ((al_eq(al_at(lr, 0n), sym("ok")) && stringp(al_at(lr, 1n)))) {
            return ("opt-bin-fp=" + ofp + "\nopt-laws-sha=" + xacMacroDigest(al_at(lr, 1n)) + "\n");
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Compute the strict SHA-256 Layer-3 cache key (binding CLI self-fp, compiler fp, opt inputs, all flags, and source bytes), or nil. */
// local
/** @param {XacOpts} opts @param {string} mcDir @param {string} selfFp @param {string} compFp @param {string} selfDir @param {string} src @caps (!fs !exec !try) @returns {unknown} */
function xacMcArtKey(opts, mcDir, selfFp, compFp, selfDir, src) {
  const optExtra = xacMcOptExtraFp(opts, mcDir, selfDir);
  if ((optExtra === null)) {
    return null;
  } else {
    const fstr = xacMcArtFlagsLoop(opts, xacMcHashedOptKeys(), [((!((opts.get("out-obj") ?? null) === null)) ? "kind=obj\n" : "kind=elf\n")]);
    return xacMacroDigest(("ALNMC3\n" + selfFp + "\n" + compFp + "\n" + optExtra + fstr + "\n" + al_str(al_len(src)) + "\n" + xacMacroDigest(src)));
  }
}

/** Read and verify a private mode-0600 `ALNMC3` cached binary artifact bound to `key`; returns raw bytes or nil. */
// local
/** @param {string} path @param {string} key @caps (!fs-ro !try) @returns {unknown} */
function xacMcArtRead(path, key) {
  const st = xacTryLstat(path);
  if ((!(al_truthy(st) && (nth(2n, st) === 33152n) && (head(st) <= 134217728n)))) {
    return null;
  } else {
    const r = xaTry(
      (() => {
        return readFile(path);
      })
    );
    if ((!(al_eq(al_at(r, 0n), sym("ok")) && stringp(al_at(r, 1n))))) {
      return null;
    } else {
      const raw = al_at(r, 1n);
      const n = al_len(raw);
      if (((n < 74n) || (!(al_equal(al_sub(raw, 0n, 7n), "ALNMC3\n"))) || (!(al_at(raw, 71n) === 10n)))) {
        return null;
      } else {
        const csum = al_sub(raw, 7n, 71n);
        const nl3 = bytesFindByte(raw, 72n, 10n);
        if (((nl3 < 73n) || (al_wrap((nl3 + 1n)) >= n))) {
          return null;
        } else {
          const dlen = al_sub(raw, 72n, nl3);
          const payload = al_sub(raw, al_wrap((nl3 + 1n)), n);
          const want = xacMacroDigest(("ALNMC3-SUM\n" + key + "\n" + payload));
          if ((al_equal(al_str(al_len(payload)), dlen) && al_equal(want, csum))) {
            return payload;
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Atomically write a key-bound mode-0600 `ALNMC3` artifact via random UUID temp + `sys-rename` + bounded pruning. */
// local
/** @param {string} dir @param {string} path @param {string} key @param {string} payload @caps (!fs !try) @returns {unknown} */
function xacMcArtWrite(dir, path, key, payload) {
  const id = xacReadProcUuid();
  if ((id === null)) {
    return null;
  } else {
    const csum = xacMacroDigest(("ALNMC3-SUM\n" + key + "\n" + payload));
    const hdr = ("ALNMC3\n" + csum + "\n" + al_str(al_len(payload)) + "\n");
    const body = bytesConcat([hdr, payload]);
    const tmp = xacPathJoin(dir, (".tmp." + id + ".mc3"));
    const wr = xaTry(
      (() => {
        return (al_truthy(bytesWriteFile(body, tmp, 384n)) ? sysRename(tmp, path) : null);
      })
    );
    if ((al_eq(al_at(wr, 0n), sym("ok")) && al_truthy(al_at(wr, 1n)))) {
      return xacMcPruneDir(dir, path);
    } else {
      xaTry(
        (() => {
          return sysUnlink(tmp);
        })
      );
      return null;
    }
  }
}

/** Atomically publish a Layer-3 cache hit via a private staging dir + `sys-rename` (never following output symlinks). */
// local
/** @param {XacOpts} opts @param {string} artHit @param {unknown} bpair @param {bigint} t0 @caps (!io !fs !exec !try) @returns {bigint} */
function xacMcPublishHit(opts, artHit, bpair, t0) {
  const isObj = al_bool((!((opts.get("out-obj") ?? null) === null)));
  const outP = (al_truthy(isObj) ? (opts.get("out-obj") ?? null) : (opts.get("bin") ?? null));
  const mode = (al_truthy(isObj) ? 420n : 493n);
  return xacLetOkWith(
    e(
      (() => {
        xacCleanupBundle(bpair);
        return xacErrOpts(opts, "compile", e, 1n, t0);
      })()
    ),
    tmpDir(xacBuildStagingDir(outP))(),
    (() => {
      const staged = xacPathJoin(tmpDir, "out.bin");
      const wr = xaTry(
        (() => {
          return (al_truthy(bytesWriteFile(artHit, staged, mode)) ? sysRename(staged, outP) : null);
        })
      );
      const _rm = xacRmTempDir(tmpDir);
      const _cb = xacCleanupBundle(bpair);
      if ((al_eq(al_at(wr, 0n), sym("ok")) && al_truthy(al_at(wr, 1n)))) {
        xacEmitBuildOkSized(opts, outP, "mod-cache", "", t0, al_len(artHit));
        return 0n;
      } else {
        return xacErrOpts(opts, "compile", ("could not publish output: " + outP), 1n, t0);
      }
    })()
  );
}

/** Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes. */
// local
/** @param {XacOpts} opts @param {string} fileP @param {string} compiler @param {string} selfDir @param {bigint} t0 @param {boolean} libOk @caps (!io !fs !net !exec !try) @returns {bigint} */
function xacDoCompileFileEx(opts, fileP, compiler, selfDir, t0, libOk) {
  const wantXao = (
    al_bool((!((opts.get("xao-cache") ?? null) === null))) ||
    al_bool((!((opts.get("auto-xao") ?? null) === null)))
  );
  const acrFp = (
    al_truthy((opts.get("acr") ?? null))
      ? (
        (!al_truthy(wantXao))
          ? (
            ((opts.get("acr-coop") ?? null) === null)
              ? (
                ((opts.get("acr-rt-qos") ?? null) === null)
                  ? (
                    ((opts.get("acr-workers") ?? null) === null)
                      ? (
                        ((opts.get("no-actor-fastpath") ?? null) === null)
                          ? (
                            (!al_truthy(xacA64TargetP(opts)))
                              ? ((!al_truthy(xacAppleTargetP(opts))) ? xacAcrSourceActorFreeP(fileP) : null)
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
  const opts0 = (al_truthy(acrFp) ? mapPut(opts, "acr-fastpath", true) : opts);
  const effOpts = (
    (al_truthy((opts0.get("auto-xao") ?? null)) && ((opts0.get("xao-cache") ?? null) === null))
      ? mapPut(opts0, "xao-cache", xacPathJoin(xacDirname(fileP), ".alien_xao_cache"))
      : opts0
  );
  const xaoDir = (effOpts.get("xao-cache") ?? null);
  const useXao = (al_bool((!(xaoDir === null))) && al_bool(((effOpts.get("opt") ?? null) === null)));
  if (al_truthy(useXao)) {
    const secErr = xacUnsupportedXaoFlagsErr(
      effOpts,
      (al_truthy((effOpts.get("auto-xao") ?? null)) ? "--auto-xao" : "--xao-cache")
    );
    if ((!(secErr === null))) {
      return xacErrOpts(effOpts, "compile", secErr, 1n, t0);
    } else {
      const dres = xacResolveEntryDepsEx(effOpts, fileP, libOk);
      if (al_eq(head(dres), sym("err"))) {
        return xacErrOpts(effOpts, "compile", tail(dres), 1n, t0);
      } else if (al_eq(head(dres), sym("direct"))) {
        const absF = al_or(xacRealpath(fileP), () => fileP);
        return xacDoCompileWith(mapPut(mapPut(effOpts, "xao-files", [absF]), "xao-nan-fallback", true), compiler, selfDir, t0);
      } else {
        const xpaths = xacXaoPairPathsLoop(tail(dres), null);
        if ((!(xpaths === null))) {
          return xacDoCompileWith(mapPut(mapPut(mapPut(effOpts, "orig-file", xacOrigLabel(effOpts, "file")), "xao-files", xpaths), "xao-nan-fallback", true), compiler, selfDir, t0);
        } else {
          const bsrc = xacConcatPairContentsLoop(tail(dres), null);
          return xacLetOkWith(
            e(xacErrOpts(effOpts, "compile", e, 1n, t0)),
            (cached(xacEnsureBundleCached(xaoDir, bsrc)))(),
            xacDoCompileWith(mapPut(mapPut(mapPut(effOpts, "orig-file", xacOrigLabel(effOpts, "file")), "xao-files", [cached]), "xao-nan-fallback", true), compiler, selfDir, t0)
          );
        }
      }
    }
  } else {
    const mcRes = xacMcResolveDirChecked(effOpts);
    if (al_eq(head(mcRes), sym("err"))) {
      return xacErrOpts(effOpts, "compile", tail(mcRes), 1n, t0);
    } else {
      return xacLetTagged(
        e(xacErrOpts(effOpts, "compile", e, 1n, t0)),
        sym("bundled"),
        workPath,
        bpair,
        xacPrepareBundledFileEx(effOpts, fileP, libOk, selfDir, cons(null, compiler)),
        (() => {
          const mcDir = (al_eq(head(mcRes), sym("ok")) ? tail(mcRes) : null);
          const compFp = (stringp(mcDir) ? xacMcCompFp(mcDir, compiler) : null);
          const selfFp = (stringp(compFp) ? xacMcSelfFp(mcDir) : null);
          const workSrc = ((stringp(selfFp) && al_truthy(xacMcArtEligibleP(effOpts))) ? readFile(workPath) : null);
          const artKey = (stringp(workSrc) ? xacMcArtKey(effOpts, mcDir, selfFp, compFp, selfDir, workSrc) : null);
          const artPath = (stringp(artKey) ? xacPathJoin(mcDir, ("art_" + artKey + ".mc3")) : null);
          const artHit = (stringp(artPath) ? xacMcArtRead(artPath, artKey) : null);
          if (stringp(artHit)) {
            return xacMcPublishHit(effOpts, artHit, bpair, t0);
          } else {
            const stRes = (((bpair === null) && stringp(artKey)) ? xacStageSource(workSrc) : cons(true, null));
            if ((!al_truthy(head(stRes)))) {
              return xacErrOpts(effOpts, "compile", tail(stRes), 1n, t0);
            } else {
              const directStage = tail(stRes);
              const effWorkPath = (al_truthy(directStage) ? tail(directStage) : workPath);
              const optsMc = (
                (stringp(mcDir) && stringp(compFp))
                  ? mapPut(mapPut(effOpts, "_mc-dir", mcDir), "_mc-comp-fp", compFp)
                  : effOpts
              );
              const optsW = mapPut(mapPut(optsMc, "orig-file", xacOrigLabel(effOpts, "file")), "file", effWorkPath);
              const rc = (
                al_truthy((optsW.get("opt") ?? null))
                  ? xacLetTagged(
                    e(
                      (() => {
                        xacCleanupSourceStage(directStage);
                        xacCleanupBundle(bpair);
                        return xacErrOpts(optsW, "opt", e, 1n, t0);
                      })()
                    ),
                    sym("expanded"),
                    macPath,
                    mpair,
                    xacMacroSourceInput(optsW, cons(null, compiler), effWorkPath, bpair, true),
                    xacLetOkWith(
                      e(
                        (() => {
                          xacCleanupMac(mpair);
                          xacCleanupSourceStage(directStage);
                          xacCleanupBundle(bpair);
                          return xacErrOpts(optsW, "opt", e, 1n, t0);
                        })()
                      ),
                      (optPair(xacRunEgraphOpt(optsW, selfDir, macPath)))(),
                      (() => {
                        const r2 = xacDoCompileWith(mapPut(optsW, "file", tail(optPair)), compiler, selfDir, t0);
                        xacCleanupOptPair(optPair);
                        xacCleanupMac(mpair);
                        xacCleanupSourceStage(directStage);
                        xacCleanupBundle(bpair);
                        return r2;
                      })()
                    )
                  )
                  : (() => {
                    const mac = xacMacroCompileInput(optsW, cons(null, compiler), effWorkPath, bpair);
                    const mpair = (al_eq(head(mac), sym("expanded")) ? tail(mac) : null);
                    const runOpts = (al_truthy(mpair) ? mapPut(optsW, "file", tail(mpair)) : optsW);
                    const r2 = xacDoCompileWith(runOpts, compiler, selfDir, t0);
                    xacCleanupMac(mpair);
                    xacCleanupSourceStage(directStage);
                    xacCleanupBundle(bpair);
                    return r2;
                  })()
              );
              if (((rc === 0n) && stringp(artPath))) {
                const outP = al_or((effOpts.get("out-obj") ?? null), () => (effOpts.get("bin") ?? null));
                const rd = xaTry(
                  (() => {
                    return readFile(outP);
                  })
                );
                if ((al_eq(al_at(rd, 0n), sym("ok")) && stringp(al_at(rd, 1n)))) {
                  xacMcArtWrite(mcDir, artPath, artKey, al_at(rd, 1n));
                }
              }
              return rc;
            }
          }
        })()
      );
    }
  }
}

/** Compile a single --file input, routing through XAO dependency caching or import bundling + optional macro/E-Graph passes. */
/** @param {XacOpts} opts @param {string} fileP @param {string} compiler @param {string} selfDir @param {bigint} t0 @caps (!io !fs !net !exec !try) @returns {bigint} */
function xacDoCompileFile(opts, fileP, compiler, selfDir, t0) {
  return xacDoCompileFileEx(opts, fileP, compiler, selfDir, t0, null);
}

/** Compare precomputed stat tuples for output and input, falling back to realpath / test -ef only when size/mtime/mode match. */
// local
/** @param {unknown} output @param {unknown} outSt @param {unknown} input @param {unknown} inSt @caps (!fs-ro !exec !try) @returns {boolean} */
function xacOutputAliasStsP(output, outSt, input, inSt) {
  if (((output === null) || (outSt === null) || (input === null) || (inSt === null))) {
    return null;
  } else if (((!(al_equal(nth(0n, outSt), nth(0n, inSt)))) ||
    (!(al_equal(nth(1n, outSt), nth(1n, inSt)))) ||
    (!(nth(2n, outSt) === nth(2n, inSt))))) {
    return null;
  } else {
    const ro = xacRealpath(output);
    const ri = xacRealpath(input);
    if ((al_truthy(ro) && al_truthy(ri) && al_equal(ro, ri))) {
      return true;
    } else {
      return al_bool((head(sysExec(["/bin/sh", "-c", "[ \"$1\" -ef \"$2\" ]", "_", output, input], "")) === 0n));
    }
  }
}

/** Check whether output (with precomputed sys-stat tuple out-st) aliases input, falling back to shell test -ef only for distinct canonical paths sharing size/mtime/mode (hard links). */
/** @param {unknown} output @param {unknown} outSt @param {unknown} input @caps (!fs-ro !exec !try) @returns {boolean} */
function xacOutputAliasStP(output, outSt, input) {
  if (((output === null) || (outSt === null) || (input === null))) {
    return null;
  } else {
    return xacOutputAliasStsP(output, outSt, input, xacTryStat(input));
  }
}

/** Check whether two existing paths refer to the same file without forking in the common non-hardlink case. */
/** @param {unknown} output @param {unknown} input @caps (!fs-ro !exec !try) @returns {boolean} */
function xacOutputAliasP(output, input) {
  if (((output === null) || (input === null))) {
    return null;
  } else {
    return xacOutputAliasStP(output, xacTryStat(output), input);
  }
}

/** Scan every non-comment manifest entry to ensure a build output path does not alias any manifest input file. */
/** @param {string} text @param {bigint} pos @param {string} output @param {unknown} outSt @param {unknown} manDir @caps (!exec !fs-ro !try) @returns {boolean} */
function xacManifestOutputAliasLoop(text, pos, output, outSt, manDir) {
  if ((pos >= al_len(text))) {
    return null;
  } else {
    const nl = stringFind(text, "\n", pos);
    const end = ((nl < 0n) ? al_len(text) : nl);
    const entry = xacTrim(al_sub(text, pos, end));
    if (((al_len(entry) > 0n) &&
      (!(al_at(entry, 0n) === 35n)) &&
      al_truthy(xacOutputAliasStP(output, outSt, (
        (al_truthy(manDir) && (!al_truthy(xacAbsPathP(entry))) && (!al_truthy(xacRegularFileP(entry))))
          ? xacPathJoin(manDir, entry)
          : entry
      ))))) {
      return true;
    } else {
      return xacManifestOutputAliasLoop(text, al_wrap((end + 1n)), output, outSt, manDir);
    }
  }
}

/** Check whether a proposed build output aliases the compiler, source, manifest, or manifest members, reusing cached stat tuples. */
// local
/** @param {XacOpts} opts @param {unknown} output @param {string} compiler @param {unknown} compSt @param {unknown} fileSt @caps (!exec !fs-ro !try) @returns {boolean} */
function xacBuildOutputAliasWithStP(opts, output, compiler, compSt, fileSt) {
  if ((output === null)) {
    return null;
  } else {
    const outSt = xacTryStat(output);
    if ((outSt === null)) {
      return null;
    } else {
      const manifest = (opts.get("manifest") ?? null);
      const fileP = (opts.get("file") ?? null);
      return al_or(
        (
          (compSt === null)
            ? xacOutputAliasStP(output, outSt, compiler)
            : xacOutputAliasStsP(output, outSt, compiler, compSt)
        ),
        () => al_or(
          ((fileP === null) ? null : ((fileSt === null) ? xacOutputAliasStP(output, outSt, fileP) : xacOutputAliasStsP(output, outSt, fileP, fileSt))),
          () => al_or(
            xacOutputAliasStP(output, outSt, manifest),
            () => (
              al_truthy(manifest)
                ? xacManifestOutputAliasLoop(readFile(manifest), 0n, output, outSt, (al_truthy((opts.get("xao-cache") ?? null)) ? xacDirname(manifest) : null))
                : null
            )
          )
        )
      );
    }
  }
}

/** Check whether a proposed build output aliases the compiler binary, source file, manifest, or any manifest member. */
/** @param {XacOpts} opts @param {unknown} output @param {string} compiler @caps (!exec !fs-ro !try) @returns {boolean} */
function xacBuildOutputAliasP(opts, output, compiler) {
  return xacBuildOutputAliasWithStP(opts, output, compiler, null, null);
}

/**
 * Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
 * `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
 * their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
 * `strict` (whole-program build, one flat scope) also rejects private `def-` collisions; XAO builds give every file its
 * own scope for private helpers (a private helper may shadow a public name of another file inside its own unit), so only
 * two PUBLIC definitions of one name in different files are an error there.
 * Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil for other forms.
 */
/** @param {unknown} f @returns {unknown} */
function xacDupDefName(f) {
  if ((pairp(f) &&
    pairp(tail(f)) &&
    symbolp(head(f)) &&
    (al_equal(al_str(head(f)), "def") ||
      al_equal(al_str(head(f)), "defun") ||
      al_equal(al_str(head(f)), "def-") ||
      al_equal(al_str(head(f)), "defun-local")))) {
    const hdr = nth(1n, f);
    const nm = (symbolp(hdr) ? hdr : ((pairp(hdr) && symbolp(head(hdr))) ? head(hdr) : null));
    if (al_truthy(nm)) {
      return cons(al_str(nm), (al_equal(al_str(head(f)), "def") || al_equal(al_str(head(f)), "defun")));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Scan one file's top-level forms for cross-file duplicate definitions under strict or public-only rules. */
/** @param {readonly unknown[]} forms @param {string} path @param {XacDupseenmap} seen @param {boolean} strict @returns {unknown} */
function xacDupScanForms(forms, path, seen, strict) {
  if ((forms === null)) {
    return seen;
  } else {
    const d = xacDupDefName(head(forms));
    const nm = (al_truthy(d) ? head(d) : null);
    const prev = (al_truthy(nm) ? (seen.get(nm) ?? null) : null);
    const pubPath = (al_truthy(prev) ? tail(prev) : null);
    if ((nm === null)) {
      return xacDupScanForms(tail(forms), path, seen, strict);
    } else if ((al_truthy(strict) && al_truthy(prev) && (!(al_equal(head(prev), path))))) {
      return ("Duplicate definition of " + nm + " (in " + head(prev) + " and " + path + ")");
    } else if ((al_truthy(tail(d)) && al_truthy(pubPath) && (!(al_equal(pubPath, path))))) {
      return ("Duplicate definition of " + nm + " (in " + pubPath + " and " + path + ")");
    } else {
      return xacDupScanForms(tail(forms), path, mapPut(seen, nm, cons(
        (al_truthy(prev) ? head(prev) : path),
        (al_truthy(tail(d)) ? (al_truthy(pubPath) ? pubPath : path) : pubPath)
      )), strict);
    }
  }
}

/** Parse and check a list of manifest files for duplicate top-level definitions across files. */
/** @param {XacStrlist} paths @param {XacDupseenmap} seen @param {boolean} strict @caps !fs-ro @returns {unknown} */
function xacDupScanFiles(paths, seen, strict) {
  if ((paths === null)) {
    return null;
  } else {
    const pr = xacParseLisp(readFile(head(paths)));
    const r = (al_truthy(head(pr)) ? xacDupScanForms(tail(pr), head(paths), seen, strict) : seen);
    if (stringp(r)) {
      return r;
    } else {
      return xacDupScanFiles(tail(paths), r, strict);
    }
  }
}

/** Resolve non-comment regular file paths listed in a manifest for cross-file duplicate checking. */
/** @param {string} text @param {bigint} pos @param {string} manDir @param {XacStrlist} acc @caps (!fs-ro !try) @returns {XacStrlist} */
function xacManifestDupPaths(text, pos, manDir, acc) {
  if ((pos >= al_len(text))) {
    return reverse(acc);
  } else {
    const nl = stringFind(text, "\n", pos);
    const end = ((nl < 0n) ? al_len(text) : nl);
    const entry = xacTrim(al_sub(text, pos, end));
    const p = (
      ((!al_truthy(xacAbsPathP(entry))) && (!al_truthy(xacRegularFileP(entry))))
        ? xacPathJoin(manDir, entry)
        : entry
    );
    return xacManifestDupPaths(text, al_wrap((end + 1n)), manDir, (
      ((al_len(entry) > 0n) && (!(al_at(entry, 0n) === 35n)) && al_truthy(xacRegularFileP(p)))
        ? cons(p, acc)
        : acc
    ));
  }
}

/** Run cross-file duplicate definition validation over all files referenced by a manifest. */
/** @param {string} manifest @param {boolean} strict @caps (!fs-ro !try) @returns {unknown} */
function xacManifestDupErr(manifest, strict) {
  return xacDupScanFiles(xacManifestDupPaths(readFile(manifest), 0n, xacDirname(manifest), null), new Map(), strict);
}

/** Name defined by a top-level `def`/`defun`/`def-`/`defun-local` form (plain or generic `(name tp ...)` header), or nil. */
/** @param {unknown} f @returns {unknown} */
function xacTopDefName(f) {
  if ((pairp(f) &&
    symbolp(head(f)) &&
    pairp(tail(f)) &&
    al_truthy(xacStrListContainsP(["def", "defun", "def-", "defun-local"], al_str(head(f)))))) {
    const nm = nth(1n, f);
    if (symbolp(nm)) {
      return al_str(nm);
    } else if ((pairp(nm) && symbolp(head(nm)) && pairp(tail(nm)))) {
      return al_str(head(nm));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when a top-level `(export ...)` form's symbol list names `nm`. */
/** @param {unknown} syms @param {string} nm @returns {boolean} */
function xacExportNamesP(syms, nm) {
  if ((!pairp(syms))) {
    return null;
  } else if ((symbolp(head(syms)) && al_equal(al_str(head(syms)), nm))) {
    return true;
  } else {
    return xacExportNamesP(tail(syms), nm);
  }
}

/** Scan top-level forms into `#(cli-main-public fn-defined exports-seen cli-main-listed)` for `xac-run-shadowed-p`. */
/** @param {unknown} forms @param {string} fn @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xacRunShadowScan(forms, fn, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    const hd = ((pairp(f) && symbolp(head(f))) ? al_str(head(f)) : "");
    const nm = xacTopDefName(f);
    return xacRunShadowScan(tail(forms), fn, (al_equal(hd, "export") ? [
      al_at(acc, 0n),
      al_at(acc, 1n),
      true,
      al_or(al_at(acc, 3n), () => xacExportNamesP(tail(f), "xa-cli-main"))
    ] : ((nm === null) ? acc : [
      al_or(
        al_at(acc, 0n),
        () => (al_equal(nm, "xa-cli-main") && (al_equal(hd, "def") || al_equal(hd, "defun")))
      ),
      al_or(al_at(acc, 1n), () => al_equal(nm, fn)),
      al_at(acc, 2n),
      al_at(acc, 3n)
    ])));
  }
}

/**
 * A compiled program whose exported `xa-cli-main` owns argv ignores `--call`, so `--run <fn>` naming another
 * top-level function of the entry file would silently run `xa-cli-main` instead (`--jit-aln` calls `fn`).
 */
/** @param {string} path @param {unknown} fn @caps (!fs-ro !try) @returns {boolean} */
function xacRunShadowedP(path, fn) {
  if (((!stringp(fn)) || al_equal(stringDowncase(fn), "xa-cli-main"))) {
    return null;
  } else {
    const r = xaTry(
      (() => {
        return readFile(path);
      })
    );
    const txt = (al_eq(al_at(r, 0n), sym("ok")) ? al_at(r, 1n) : "");
    if ((stringFind(stringDowncase(txt), "xa-cli-main", 0n) < 0n)) {
      return null;
    } else {
      const pr = tryParseLisp(txt);
      if ((!(al_eq(al_at(pr, 0n), sym("ok"))))) {
        return null;
      } else {
        const acc = xacRunShadowScan(al_at(pr, 1n), stringDowncase(fn), [null, null, null, null]);
        return (
          al_truthy(al_at(acc, 0n))
            ? (al_truthy(al_at(acc, 1n)) ? ((!(al_truthy(al_at(acc, 2n)))) ? true : al_at(acc, 3n)) : null)
            : null
        );
      }
    }
  }
}

/** Guard a writable output path against empty strings, control chars, symlinks, input aliasing, and directories. */
/** @param {XacOpts} opts @param {string} flag @param {unknown} outP @param {string} compiler @caps (!fs-ro !exec !try) @returns {unknown} */
function xacValidateOutPath(opts, flag, outP, compiler) {
  if ((outP === null)) {
    return null;
  } else if (((al_len(outP) === 0n) || al_truthy(xacHasBadPathCtrlP(outP)))) {
    return ("invalid " + flag + " path: " + outP);
  } else {
    const shit = xacPathSymlinkHit(outP);
    if ((!(shit === null))) {
      return ("Security error: refusing symlinked " + flag + " path: " + shit);
    } else if (al_truthy(xacBuildOutputAliasP(opts, outP, compiler))) {
      return (flag + " aliases a compiler input");
    } else if (al_truthy((() => {
      const st = xacTryStat(outP);
      return (al_truthy(st) ? nth(3n, st) : null);
    })())) {
      return (flag + " path is a directory: " + outP);
    } else {
      return null;
    }
  }
}

/** Validate all active object/link/header output paths and check for output-to-header aliasing. */
/** @param {XacOpts} opts @param {string} compiler @caps (!fs-ro !exec !try) @returns {unknown} */
function xacValidateObjOutputs(opts, compiler) {
  const outObj = (opts.get("out-obj") ?? null);
  const linkExe = (opts.get("link-exe") ?? null);
  const linkShared = (opts.get("link-shared") ?? null);
  const linkStatic = (opts.get("link-staticlib") ?? null);
  const hdr = (opts.get("emit-header") ?? null);
  const primary = (
    al_truthy(outObj)
      ? outObj
      : (al_truthy(linkExe) ? linkExe : (al_truthy(linkShared) ? linkShared : linkStatic))
  );
  const e1 = xacValidateOutPath(opts, "--out-obj", outObj, compiler);
  const e2 = (al_truthy(e1) ? e1 : xacValidateOutPath(opts, "--link-exe", linkExe, compiler));
  const e3 = (al_truthy(e2) ? e2 : xacValidateOutPath(opts, "--link-shared", linkShared, compiler));
  const e4 = (al_truthy(e3) ? e3 : xacValidateOutPath(opts, "--link-staticlib", linkStatic, compiler));
  const mm = (opts.get("emit-modulemap") ?? null);
  const e5 = (al_truthy(e4) ? e4 : xacValidateOutPath(opts, "--emit-header", hdr, compiler));
  const e6 = (al_truthy(e5) ? e5 : xacValidateOutPath(opts, "--emit-modulemap", mm, compiler));
  if ((!(e6 === null))) {
    return e6;
  } else if ((al_truthy(xacWasmFlagsP(opts)) && (!(al_truthy(xacWasmTargetP(opts)) && (!(outObj === null)))))) {
    return "--wasm-* flags require --target wasm32-unknown-unknown or wasm32-wasi with --out-obj <path.wasm>";
  } else if ((al_truthy((opts.get("wasm-import-memory") ?? null)) &&
    (!(al_equal((opts.get("target") ?? null), "wasm32-unknown-unknown"))))) {
    return "--wasm-import-memory requires --target wasm32-web (wasm32-unknown-unknown)";
  } else if ((!(xacSonameErr(opts) === null))) {
    return xacSonameErr(opts);
  } else if (((!(hdr === null)) &&
    (!(primary === null)) &&
    (al_equal(hdr, primary) || al_truthy(xacOutputAliasP(hdr, primary))))) {
    return "--emit-header path aliases the primary build output";
  } else if (((!(mm === null)) &&
    (!(primary === null)) &&
    (al_equal(mm, primary) || al_truthy(xacOutputAliasP(mm, primary))))) {
    return "--emit-modulemap path aliases the primary build output";
  } else if (((!(mm === null)) &&
    (!(hdr === null)) &&
    (al_equal(mm, hdr) || al_truthy(xacOutputAliasP(mm, hdr))))) {
    return "--emit-modulemap path aliases the --emit-header path";
  } else {
    return null;
  }
}

/** Run opt-in static warnings (`--warn=...`) on `file-p`, emitting stderr/JSON output and failing under `-Werror`. */
// local
/** @param {XacOpts} opts @param {string} fileP @param {bigint} t0 @caps (!io !fs !exec !try) @returns {XacResult<unknown>} */
function xacRunStaticWarnings(opts, fileP, t0) {
  const mask = al_map_get_or(opts, "warn-mask", 0n);
  if ((mask === 0n)) {
    return cons(true, opts);
  } else {
    const rd = xaTry(
      (() => {
        return readFile(fileP);
      })
    );
    const src = ((al_eq(al_at(rd, 0n), sym("ok")) && stringp(al_at(rd, 1n))) ? al_at(rd, 1n) : "");
    const ws = xacWarnAnalyzeSrc(src, mask);
    const wjson = xacWarnJsonArray(fileP, ws, null);
    if ((ws === null)) {
      return cons(true, (al_truthy((opts.get("json") ?? null)) ? mapPut(opts, "warn-json", "[]") : opts));
    } else if (al_truthy((opts.get("warn-error") ?? null))) {
      if (al_truthy((opts.get("json") ?? null))) {
        const ms = xacFormatMs((sysTimeNs() - t0));
        print(("{\"ok\":false,\"stage\":\"compile\",\"error\":\"warnings treated as errors (-Werror)\",\"warnings\":" + wjson + ",\"ms\":" + ms + "}"));
      } else {
        xacWriteStderr(xacWarnFormatText(fileP, src, ws, xacDiagPlainP(opts), null));
        xacWriteStderr("xa_cli: error: warnings treated as errors (-Werror)\n");
      }
      return cons(null, 1n);
    } else {
      if ((!(al_truthy((opts.get("json") ?? null))))) {
        xacWriteStderr(xacWarnFormatText(fileP, src, ws, xacDiagPlainP(opts), null));
      }
      return cons(true, (al_truthy((opts.get("json") ?? null)) ? mapPut(opts, "warn-json", wjson) : opts));
    }
  }
}

/** Top-level compile mode dispatcher with optional precomputed sys-stat tuple for --file. */
// local
/** @param {XacOpts} opts @param {string} selfDir @param {bigint} t0 @param {unknown} cachedFileSt @caps (!io !fs !net !exec !try) @returns {bigint} */
function xacDoCompileSt(opts, selfDir, t0, cachedFileSt) {
  const fileP = (opts.get("file") ?? null);
  const manP = (opts.get("manifest") ?? null);
  const fileSt = ((fileP === null) ? null : (al_truthy(cachedFileSt) ? cachedFileSt : xacTryStat(fileP)));
  if ((al_truthy((opts.get("sandbox") ?? null)) || al_truthy((opts.get("safe-jit") ?? null)))) {
    return xacErrOpts(opts, "cli", "--sandbox and --safe-jit require --jit-aln <path>", 1n, t0);
  } else if ((!(xacDebugInfoErr(opts) === null))) {
    return xacErrOpts(opts, "cli", xacDebugInfoErr(opts), 1n, t0);
  } else if (((fileP === null) && (manP === null))) {
    return xacErrOpts(
      opts,
      "cli",
      "provide --file <path>, --aln-manifest <path>, --jit-aln <path>, --compile-daemon, or --assemble <dir>",
      1n,
      t0
    );
  } else if (((!(fileP === null)) && (!al_truthy(xacStatRegularP(fileSt))))) {
    return xacErrOpts(opts, "cli", ("input file not found: " + fileP), 1n, t0);
  } else if (((!(manP === null)) && (!al_truthy(xacRegularFileP(manP))))) {
    return xacErrOpts(opts, "cli", ("manifest file not found: " + manP), 1n, t0);
  } else if (((!(fileP === null)) && al_truthy(xacRunShadowedP(fileP, (opts.get("run") ?? null))))) {
    return xacErrOpts(
      opts,
      "run",
      ("--run " + (opts.get("run") ?? null) + " would run xa-cli-main instead: the program exports xa-cli-main, which owns argv" + " and ignores --call (pass --run xa-cli-main to run the script entry, or use --jit-aln to call " + (opts.get("run") ?? null) + ")"),
      1n,
      t0
    );
  } else {
    const dupErr = (
      (manP === null)
        ? null
        : xacManifestDupErr(manP, al_bool(((opts.get("xao-cache") ?? null) === null)))
    );
    if (stringp(dupErr)) {
      return xacErrOpts(opts, "compile", dupErr, 1n, t0);
    } else {
      const libErr = xacValidateLibDir(opts);
      if ((!(libErr === null))) {
        return xacErrOpts(opts, "cli", libErr, 1n, t0);
      } else {
        return xacLetOkWith(
          e(xacErrOpts(opts, "compile", e, 1n, t0)),
          (compPair(xacResolveCompilerSt(opts, selfDir)))(),
          (() => {
            const compiler = head(compPair);
            const compSt = tail(compPair);
            const binary = (opts.get("bin") ?? null);
            const objErr = xacValidateObjOutputs(opts, head(compPair));
            if ((!(objErr === null))) {
              return xacErrOpts(opts, "compile", objErr, 1n, t0);
            } else if (al_truthy(xacBuildOutputAliasWithStP(opts, binary, compiler, compSt, fileSt))) {
              return xacErrOpts(opts, "compile", "output aliases a compiler input", 1n, t0);
            } else if (al_truthy(fileP)) {
              const wr = xacRunStaticWarnings(opts, fileP, t0);
              if (al_truthy(head(wr))) {
                return xacDoCompileFileEx(tail(wr), fileP, compiler, selfDir, t0, true);
              } else {
                return tail(wr);
              }
            } else {
              return xacDoCompileWith(opts, compiler, selfDir, t0);
            }
          })()
        );
      }
    }
  }
}

/** Top-level compile mode dispatcher: validate inputs, duplicate definitions, --lib-dir, --run shadowing and output aliasing before building. */
/** @param {XacOpts} opts @param {string} selfDir @param {bigint} t0 @caps (!io !fs !net !exec !try) @returns {bigint} */
function xacDoCompile(opts, selfDir, t0) {
  return xacDoCompileSt(opts, selfDir, t0, null);
}

/** The limits are spliced unquoted into the daemon request: digits only, positive, no bignums. */
/** @param {unknown} s @returns {boolean} */
function xacEvalLimitOkP(s) {
  return (al_truthy(xacPosUintStr(s)) ? al_bool((al_len(s) <= 18n)) : null);
}

/**
 * Resolve and authenticate the local endpoint, then require the daemon to run the selected compiler build before
 * sending the eval request: a daemon left over from a replaced compiler would otherwise evaluate with the stale build
 * (`--fast` builds cold in that case).
 */
// local
/** @param {XacOpts} opts @param {string} compiler @param {string} req @caps (!fs-ro !exec !try) @returns {XacResult<string>} */
function xacEvalRpc(opts, compiler, req) {
  return xacLetOk(
    (endpoint(xacDaemonClientEndpoint(opts, compiler)))(),
    (() => {
      const sock = head(endpoint);
      const idr = xacUxRpc(sock, "(identity)", "7s", "7000");
      if ((head(idr) === null)) {
        return idr;
      } else if (al_truthy(xacDaemonIdentityMatchesP(idr, tail(endpoint)))) {
        return xacUxRpc(sock, req, "7s", "7000");
      } else {
        return cons(
          null,
          "the daemon runs a different compiler build (restart it: --daemon-stop, then --daemon-start)"
        );
      }
    })()
  );
}

/**
 * Handle --eval-fast: validate limits/syntax, check daemon socket trust and compiler identity, and run a sandboxed
 * eval RPC over AF_UNIX.
 */
/** @param {XacOpts} opts @param {string} selfDir @param {bigint} t0 @caps (!io !fs !net !exec !try) @returns {bigint} */
function xacDoEvalFast(opts, selfDir, t0) {
  const fnName = (opts.get("run") ?? null);
  if ((fnName === null)) {
    return xacErrOpts(opts, "eval-fast", "--eval-fast requires --run <fn>", 1n, t0);
  } else {
    const codeStr = (opts.get("eval-fast") ?? null);
    const argsStr = al_map_get_or(opts, "args", "()");
    const capsStr = al_map_get_or(opts, "caps", "none");
    const maxBytes = al_map_get_or(opts, "max-bytes", "1048576");
    const maxSteps = al_map_get_or(opts, "max-steps", "1000000");
    if ((al_len(codeStr) > 1048576n)) {
      return xacErrOpts(opts, "eval-fast", "eval-fast expression exceeds 1048576 byte limit", 1n, t0);
    } else if ((al_len(argsStr) > 1048576n)) {
      return xacErrOpts(opts, "eval-fast", "eval-fast --args exceeds 1048576 byte limit", 1n, t0);
    } else if ((!(al_truthy(xacEvalLimitOkP(maxBytes)) && al_truthy(xacEvalLimitOkP(maxSteps))))) {
      return xacErrOpts(
        opts,
        "eval-fast",
        "--max-bytes and --max-steps must be positive decimal integers (at most 18 digits)",
        1n,
        t0
      );
    } else if ((al_truthy(xacHasBadCtrlP(codeStr)) ||
      al_truthy(xacHasBadCtrlP(fnName)) ||
      al_truthy(xacHasBadCtrlP(argsStr)) ||
      al_truthy(xacHasBadCtrlP(capsStr)))) {
      return xacErrOpts(opts, "eval-fast", "unsafe control character in eval-fast input", 1n, t0);
    } else {
      return xacLetOkWith(
        e(xacErrOpts(opts, "eval-fast", ("parse error: " + e), 1n, t0)),
        _pchk(xacParseLisp(codeStr))(),
        (() => {
          const noTcPart = (al_truthy((opts.get("no-typecheck") ?? null)) ? " t" : (al_truthy((opts.get("strict-types") ?? null)) ? " strict" : ""));
          const req = bytesConcat(
            [
              "(eval ",
              xacLispStr(codeStr),
              " ",
              xacLispStr(fnName),
              " ",
              xacLispStr(argsStr),
              " ",
              xacLispStr(capsStr),
              " ",
              maxBytes,
              " ",
              maxSteps,
              noTcPart,
              ")"
            ]
          );
          return xacLetOkWith(
            e(
              xacErrOpts(
                opts,
                "eval-fast",
                (
                  al_equal(e, "daemon not running")
                    ? "eval-fast requires a running daemon (run --daemon-start first)"
                    : e
                ),
                1n,
                t0
              )
            ),
            (compiler(xacResolveCompiler(opts, selfDir)))(rep(xacEvalRpc(opts, compiler, req))),
            (al_truthy(xacStartsWithP(rep, "OK ")) ? (() => {
              const valS = al_sub(rep, 3n, al_len(rep));
              const ms = xacFormatMs((sysTimeNs() - t0));
              if (al_truthy((opts.get("json") ?? null))) {
                print(
                  bytesConcat(
                    [
                      "{\"ok\":true,\"stage\":\"eval-fast\",\"fn\":",
                      xacJsonStr(fnName),
                      ",\"result\":",
                      xacJsonStr(valS),
                      ",\"ms\":",
                      ms,
                      "}"
                    ]
                  )
                );
              } else {
                print(valS);
              }
              return 0n;
            })() : (al_truthy(xacStartsWithP(rep, "ERR ")) ? (() => {
              const emsg = al_sub(rep, 4n, al_len(rep));
              if (al_truthy((opts.get("json") ?? null))) {
                return xacEmitJsonErrFn("eval-fast", emsg, fnName, 1n, t0);
              } else {
                xacWriteStderr(("xa_cli: error: " + emsg + "\n"));
                return 1n;
              }
            })() : xacErrOpts(opts, "eval-fast", ("unexpected daemon reply: " + rep), 1n, t0)))
          );
        })()
      );
    }
  }
}

/** Locate a trusted Lean 4 executable in PATH or owner-verified ~/.local/~/.elan directories. */
/** @caps (!fs-ro !exec !try) @returns {unknown} */
function xacProbeLeanExe() {
  const shCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) ;; *) p=;; esac; if [ -n \"$p\" ] && [ -f \"$p\" ] && [ -x \"$p\" ]; then printf %s \"$p\"; else nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf %s \"$c\"; break; fi; done ;; esac ;; esac; fi";
  const ex = sysExec(["/bin/sh", "-c", shCmd], "");
  const out = xacTrim(nth(1n, ex));
  if (((al_len(out) > 0n) && al_truthy(xacExecutableP(out)))) {
    return out;
  } else {
    return null;
  }
}

/** Tail-recursively count occurrences of a single byte value in text using bytes-find-byte. */
/** @param {string} text @param {bigint} b @param {bigint} pos @param {bigint} acc @returns {bigint} */
function xacCountByteLoop(text, b, pos, acc) {
  const hit = bytesFindByte(text, pos, b);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xacCountByteLoop(text, b, al_wrap((hit + 1n)), al_wrap((acc + 1n)));
  }
}

/** Tail-recursively count non-overlapping occurrences of a multi-byte substring. */
/** @param {string} text @param {string} needle @param {bigint} pos @param {bigint} nlen @param {bigint} acc @returns {bigint} */
function xacCountSubstrLoop(text, needle, pos, nlen, acc) {
  const hit = stringFind(text, needle, pos);
  if ((hit < 0n)) {
    return acc;
  } else {
    return xacCountSubstrLoop(text, needle, (hit + nlen), nlen, (acc + 1n));
  }
}

/** Count occurrences of needle in text, dispatching single-byte needles to the fast byte scanner. */
/** @param {unknown} text @param {unknown} needle @returns {bigint} */
function xacCountSubstr(text, needle) {
  if (((text === null) || (needle === null) || (al_len(needle) === 0n))) {
    return 0n;
  } else if ((al_len(needle) === 1n)) {
    return xacCountByteLoop(text, al_at(needle, 0n), 0n, 0n);
  } else {
    return xacCountSubstrLoop(text, needle, 0n, al_len(needle), 0n);
  }
}

/** Count lines in a text buffer for verification summary metrics. */
/** @param {unknown} text @returns {bigint} */
function xacCountLines(text) {
  if (((text === null) || (al_len(text) === 0n))) {
    return 0n;
  } else {
    const nls = xacCountSubstr(text, "\n");
    if ((al_at(text, -1n) === 10n)) {
      return nls;
    } else {
      return (nls + 1n);
    }
  }
}

/** Check whether a byte can start a Lean 4 identifier (ASCII letter or underscore). */
/** @param {bigint} c @returns {boolean} */
function xacLeanIdentStartP(c) {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    ((al_bool((c >= 65n)) && al_bool((c <= 90n))) || al_bool((c === 95n)))
  );
}

/** Check whether a byte can continue a Lean 4 identifier (alphanumeric, underscore, or prime). */
/** @param {bigint} c @returns {boolean} */
function xacLeanIdentCharP(c) {
  return (
    (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
    (
      (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
      ((al_bool((c >= 48n)) && al_bool((c <= 57n))) || (al_bool((c === 95n)) || al_bool((c === 39n))))
    )
  );
}

/** Advance past a Lean 4 character literal (including escapes and UTF-8 code points) when scanning Lean source. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacLeanSkipChar(s, i, n) {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c === 39n) || (c === 10n) || (c === 13n))) {
      return i;
    } else if ((c === 92n)) {
      if ((al_wrap((i + 1n)) >= n)) {
        return i;
      } else {
        const e1 = al_at(s, al_wrap((i + 1n)));
        const closePos = ((e1 === 120n) ? al_wrap((i + 4n)) : ((e1 === 117n) ? al_wrap((i + 6n)) : ((e1 === 85n) ? al_wrap((i + 10n)) : al_wrap((i + 2n)))));
        if (((closePos < n) && (al_at(s, closePos) === 39n))) {
          return al_wrap((closePos + 1n));
        } else {
          return i;
        }
      }
    } else {
      const w = ((c < 128n) ? 1n : (((c >= 192n) && (c < 224n)) ? 2n : (((c >= 224n) && (c < 240n)) ? 3n : ((c >= 240n) ? 4n : 1n))));
      const closePos = al_wrap((i + w));
      if (((closePos < n) && (al_at(s, closePos) === 39n))) {
        return al_wrap((closePos + 1n));
      } else {
        return i;
      }
    }
  }
}

/**
 * Identify Lean 4 soundness-bypassing tokens (sorry, admit, sorryAx, axiom, opaque, unsafe, extern, partial, native_decide).
 * Extraction leaves unmodelled results to an explicit AValModel, so no `opaque` constant is ever legitimate output.
 */
/** @param {string} tok @returns {boolean} */
function xacLeanForbiddenTokP(tok) {
  return (
    al_equal(tok, "sorry") ||
    (
      al_equal(tok, "admit") ||
      (
        al_equal(tok, "sorryAx") ||
        (
          al_equal(tok, "axiom") ||
          (
            al_equal(tok, "opaque") ||
            (
              al_equal(tok, "unsafe") ||
              (
                al_equal(tok, "implemented_by") ||
                (al_equal(tok, "extern") || (al_equal(tok, "partial") || al_equal(tok, "native_decide")))
              )
            )
          )
        )
      )
    )
  );
}

/** Scan Lean 4 output lines for any case-insensitive 'warning:' diagnostic. */
/** @param {string} text @param {bigint} i @param {bigint} n @returns {boolean} */
function xacHasLeanWarningLoop(text, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const nl = xacFindNl(text, i, n);
    const line = stringDowncase(al_sub(text, i, nl));
    const nxt = ((nl < n) ? al_wrap((nl + 1n)) : n);
    if (al_truthy(xacStrContainsP(line, "warning:"))) {
      return true;
    } else {
      return xacHasLeanWarningLoop(text, nxt, n);
    }
  }
}

/** Return true if Lean 4 kernel output contains any warning line. */
/** @param {unknown} text @returns {boolean} */
function xacHasLeanWarningP(text) {
  if ((text === null)) {
    return null;
  } else {
    return xacHasLeanWarningLoop(text, 0n, al_len(text));
  }
}

/** Skip from '--' through the end of the current line in Lean 4 source. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacLeanSkipLineComment(s, i, n) {
  if ((i >= n)) {
    return n;
  } else if ((al_at(s, i) === 10n)) {
    return al_wrap((i + 1n));
  } else {
    return xacLeanSkipLineComment(s, al_wrap((i + 1n)), n);
  }
}

/** Skip nested Lean 4 '/- ... -/' block comments while tracking nesting depth. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @returns {bigint} */
function xacLeanSkipBlockComment(s, i, n, depth) {
  if (((i >= n) || (depth <= 0n))) {
    return i;
  } else {
    const c = al_at(s, i);
    if (((c === 47n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 45n))) {
      return xacLeanSkipBlockComment(s, al_wrap((i + 2n)), n, al_wrap((depth + 1n)));
    } else if (((c === 45n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 47n))) {
      return xacLeanSkipBlockComment(s, al_wrap((i + 2n)), n, al_wrap((depth - 1n)));
    } else {
      return xacLeanSkipBlockComment(s, al_wrap((i + 1n)), n, depth);
    }
  }
}

/** Skip a double-quoted Lean 4 string literal, respecting backslash escapes. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacLeanSkipStr(s, i, n) {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return al_wrap((i + 1n));
    } else if ((c === 92n)) {
      return xacLeanSkipStr(s, al_wrap((i + 2n)), n);
    } else {
      return xacLeanSkipStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Scan inside an interpolated Lean 4 s!"..." string until closing quote or an embedded '{' expression. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {[boolean, bigint]} */
function xacLeanSkipInterpStr(s, i, n) {
  if ((i >= n)) {
    return cons(null, n);
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return cons(null, al_wrap((i + 1n)));
    } else if ((c === 92n)) {
      return xacLeanSkipInterpStr(s, al_wrap((i + 2n)), n);
    } else if ((c === 123n)) {
      return cons(true, al_wrap((i + 1n)));
    } else {
      return xacLeanSkipInterpStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Count leading '#' delimiters of a Lean 4 raw string literal r#"..."#. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} cnt @returns {[bigint, bigint]} */
function xacLeanCountHashes(s, i, n, cnt) {
  if (((i < n) && (al_at(s, i) === 35n))) {
    return xacLeanCountHashes(s, al_wrap((i + 1n)), n, al_wrap((cnt + 1n)));
  } else {
    return cons(cnt, i);
  }
}

/** Check whether the exact closing count of '#' characters immediately follows a raw string quote. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} rem @returns {boolean} */
function xacLeanMatchHashesP(s, i, n, rem) {
  if ((rem <= 0n)) {
    return true;
  } else if ((i >= n)) {
    return null;
  } else if ((al_at(s, i) === 35n)) {
    return xacLeanMatchHashesP(s, al_wrap((i + 1n)), n, al_wrap((rem - 1n)));
  } else {
    return null;
  }
}

/** Advance past a Lean 4 raw string literal matching its opening '#' count. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} hashes @returns {bigint} */
function xacLeanSkipRawStr(s, i, n, hashes) {
  if ((i >= n)) {
    return n;
  } else if (((al_at(s, i) === 34n) && al_truthy(xacLeanMatchHashesP(s, al_wrap((i + 1n)), n, hashes)))) {
    return al_wrap((al_wrap((i + 1n)) + hashes));
  } else {
    return xacLeanSkipRawStr(s, al_wrap((i + 1n)), n, hashes);
  }
}

/** Scan to the end of a Lean 4 identifier token starting at index i. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xacLeanScanIdentEnd(s, i, n) {
  if (((i < n) && al_truthy(xacLeanIdentCharP(al_at(s, i))))) {
    return xacLeanScanIdentEnd(s, al_wrap((i + 1n)), n);
  } else {
    return i;
  }
}

/**
 * Source reader: the compiler's own pure try-parse-lisp (authoritative; same grammar every mode compiles with), adapted
 * to the (ok-flag . forms-or-message) convention used here.
 * the compiler's error messages start with a capital letter; this tool reports them lower-cased (its historical wording)
 */
/** @param {unknown} msg @returns {unknown} */
function xacLcFirst(msg) {
  if ((stringp(msg) && (al_len(msg) > 0n))) {
    return (stringDowncase(al_sub(msg, 0n, 1n)) + al_sub(msg, 1n, al_len(msg)));
  } else {
    return msg;
  }
}

/** Parse Alien source via pure try-parse-lisp, normalizing errors to (nil . msg) without requiring !try. */
/** @param {string} src @returns {XacResult<unknown>} */
function xacParseLisp(src) {
  const r = tryParseLisp(src);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return cons(true, al_at(r, 1n));
  } else {
    return cons(null, xacLcFirst(al_at(r, 1n)));
  }
}

/** Check whether a byte is Alien Lisp whitespace (space, tab, LF, CR). */
/** @param {bigint} cc @returns {boolean} */
function xacIsWs(cc) {
  return (
    al_bool((cc === 32n)) ||
    (al_bool((cc === 9n)) || (al_bool((cc === 10n)) || al_bool((cc === 13n))))
  );
}

/** Check whether a byte terminates an Alien Lisp symbol token (whitespace, parens, comment, quote, comma, backquote). */
/** @param {bigint} cc @returns {boolean} */
function xacIsDelim(cc) {
  return al_or(
    xacIsWs(cc),
    () => (
      al_bool((cc === 40n)) ||
      (
        al_bool((cc === 41n)) ||
        (
          al_bool((cc === 59n)) ||
          (
            al_bool((cc === 34n)) ||
            (al_bool((cc === 39n)) || (al_bool((cc === 44n)) || al_bool((cc === 96n))))
          )
        )
      )
    )
  );
}

/** Skip an Alien ';' line comment up to the next LF byte or end of buffer. */
/** @param {string} s @param {bigint} idx @param {bigint} n @returns {bigint} */
function xacSkipComment(s, idx, n) {
  const nl = bytesFindByte(s, idx, 10n);
  if ((nl < 0n)) {
    return n;
  } else {
    return nl;
  }
}

/** Skip an Alien double-quoted string literal, honoring backslash escapes. */
/** @param {string} s @param {bigint} idx @param {bigint} n @returns {bigint} */
function xacSkipStrBytes(s, idx, n) {
  if ((idx >= n)) {
    return n;
  } else {
    const cc = al_at(s, idx);
    if ((cc === 34n)) {
      return al_wrap((idx + 1n));
    } else if (((cc === 92n) && (al_wrap((idx + 1n)) < n))) {
      return xacSkipStrBytes(s, al_wrap((idx + 2n)), n);
    } else {
      return xacSkipStrBytes(s, al_wrap((idx + 1n)), n);
    }
  }
}

/**
 * Forward the opt-in wasm32 flags onto a reversed compiler argv; the preset goes first so an explicit
 * --wasm-min-pages after it still overrides its page floor.
 */
/** @param {XacOpts} opts @param {XacStrlist} rev @returns {XacStrlist} */
function xacPushWasmFlags(opts, rev) {
  const r0 = xacPushOptFlag(rev, "--wasm-embedded", (opts.get("wasm-embedded") ?? null));
  const r1 = xacPushOptFlag(r0, "--wasm-no-eh", (opts.get("wasm-no-eh") ?? null));
  const r2 = xacPushOptFlag(r1, "--wasm-no-simd", (opts.get("wasm-no-simd") ?? null));
  const r3 = xacPushOptFlag(r2, "--wasm-no-tail-call", (opts.get("wasm-no-tail-call") ?? null));
  const r4 = xacPushOptFlag(r3, "--wasm-compact", (opts.get("wasm-compact") ?? null));
  const r5 = xacPushOptFlag(r4, "--wasm-strip", (opts.get("wasm-strip") ?? null));
  const r6 = xacPushOptFlag(r5, "--wasm-import-memory", (opts.get("wasm-import-memory") ?? null));
  const r7 = xacPushOptKv(r6, "--wasm-min-pages", (opts.get("wasm-min-pages") ?? null));
  return xacPushOptKv(r7, "--wasm-max-pages", (opts.get("wasm-max-pages") ?? null));
}

