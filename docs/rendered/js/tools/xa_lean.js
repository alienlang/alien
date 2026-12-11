// [Alien pure view (js) | 15 fns, 0 structs | 7 effectful]
// effects: sys-exec=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Count CPUs visible to this process, not the caller's OpenMP thread request. Fall back to serial if unknown. */
// local
/** @caps (!fs-ro !exec) @returns {bigint} */
function xalStCpus() {
  if ((!al_truthy(xalExecutableP("/usr/bin/nproc")))) {
    return 1n;
  } else {
    const ex = sysExec(["/bin/sh", "-c", "unset OMP_NUM_THREADS OMP_THREAD_LIMIT; exec /usr/bin/nproc"], "");
    const raw = xalTrimRight(nth(1n, ex));
    const nbytes = al_len(raw);
    if (((head(ex) === 0n) &&
      (nbytes > 0n) &&
      (nbytes <= 9n) &&
      al_truthy(xalAllDigits(raw, 0n, nbytes)))) {
      const n = al_int(raw);
      if ((n > 0n)) {
        return n;
      } else {
        return 1n;
      }
    } else {
      return 1n;
    }
  }
}

/** Resolves Lean, selects serial or parallel self-test execution, and prints the summary banner with elapsed time. */
/** @param {ReadonlyMap<string, unknown>} opts @param {string} tmpDir @caps (!io !fs !exec !actors !try) @returns {bigint} */
function xalRunSelfTestIn(opts, tmpDir) {
  const t0 = sysTimeNs();
  const leanBin = xalResolveLean(al_map_get_or(opts, "lean", null));
  const cpus = ((leanBin === null) ? 1n : xalStCpus());
  const cap = ((cpus >= 48n) ? 16n : 8n);
  const njobs = xalMin2(cpus, xalMin2(cap, al_map_get_or(opts, "jobs", 12n)));
  const threads = xalMin2(3n, al_wrap(al_div(xalMin2(24n, cpus), njobs)));
  const preOk = (
    al_truthy(xalStPreludeOpaque())
      ? (al_truthy(xalStT18cLeanErasure()) ? xalStMvBoxing() : null)
      : null
  );
  const res = (al_truthy(preOk) ? xalRunSelfTestSuites(leanBin, tmpDir, njobs, threads) : cons(null, 0n));
  const allOk = head(res);
  const skips = tail(res);
  const ms = xalFormatMs((sysTimeNs() - t0));
  print(("SELF-TEST " + ((!al_truthy(allOk)) ? "FAILED" : ((skips > 0n) ? ("PASSED WITH " + al_str(skips) + " SKIPPED CHECKS (suite-level; lean not found; not counted as PASS)") : "ALL PASSED")) + " in " + ms + " ms"));
  if (al_truthy(allOk)) {
    return 0n;
  } else {
    return 1n;
  }
}

/** Creates a private `0700` temp directory via `mktemp -d`, runs the self-test under `xa-try`, and cleans up unconditionally. */
/** @caps (!io !fs !exec !actors !try) */
function xalRunSelfTest(opts) {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      "umask 077 && exec /usr/bin/mktemp -d \"$1\"",
      "_",
      "/tmp/alien-lean-test.XXXXXXXX"
    ],
    ""
  );
  const tmpDir = xalTrimRight(nth(1n, ex));
  if (((!(head(ex) === 0n)) || (al_len(tmpDir) === 0n))) {
    return xalErr("could not create private Lean self-test directory");
  } else {
    const result = xaTry(
      (() => {
        return xalRunSelfTestIn(opts, tmpDir);
      })
    );
    const cleanup = sysExec(["/usr/bin/rm", "-rf", "--", tmpDir], "");
    if ((!(head(cleanup) === 0n))) {
      return xalErr("could not remove private Lean self-test directory");
    } else if (al_eq(al_at(result, 0n), sym("ok"))) {
      return al_at(result, 1n);
    } else {
      return xalErr(("Lean self-test failed: " + formatSexp(al_at(result, 1n))));
    }
  }
}

/** Prints the `alien-lean` CLI usage summary and flags to stdout and returns exit code 0. */
/** @caps !io */
function xalPrintHelp() {
  print("Alien -> Lean 4 Mechanized Pure AST Extractor");
  print("");
  print("Usage: alien-lean [options]");
  print("  --file <in.aln>      Input pure Alien source file to translate");
  print("  --out <out.lean>     Output Lean 4 file path (default: stdout)");
  print("  --module <Name>      Lean 4 namespace name (default: AlienExtracted)");
  print("  --roots <a,b,...>    Extract only these definitions and their callees (module-qualified names optional)");
  print("  --emit-prelude       Emit standalone shared AlienPrelude.lean module");
  print("  --import-prelude     Import shared AlienPrelude instead of inlining the prelude");
  print("  --lean <path>        Explicit lean4 binary path for --self-test");
  print("  --jobs <N>           Requested Lean workers for --self-test (1..16; capped at 8 on narrower hosts)");
  print("  --stats              Print LEAN stats line");
  print("  --self-test          Extract suite & verify live with Lean 4 kernel (0 sorry)");
  print("  --help, -h           Show this help message");
  return 0n;
}

/** Default to a wide-host worker request; execution applies the affinity and thread caps. */
/** @returns {ReadonlyMap<string, unknown>} */
function xalDefaultOpts() {
  return mapPut(mapPut(new Map(), "module", "AlienExtracted"), "jobs", 12n);
}

/** Consumes a required string argument following a CLI flag and resumes argument parsing. */
/** @param {string} flag @param {XalStrlist} rest @param {ReadonlyMap<string, unknown>} opts @param {string} key @returns {XalRespair} */
function xalTakeStr(flag, rest, opts, key) {
  if ((rest === null)) {
    return cons(null, ("missing value for " + flag));
  } else {
    return xalParseArgsLoop(tail(rest), mapPut(opts, key, head(rest)));
  }
}

/** Parses and bounds-checks the `--jobs` worker count string as an integer in `1..16`. */
/** @param {string} s */
function xalParseJobsStr(s) {
  const n = al_len(s);
  if (((n === 0n) || (!(al_truthy(xalAllDigits(s, 0n, n)))))) {
    return null;
  } else {
    const v = al_int(s);
    if (((v >= 1n) && (v <= 16n))) {
      return al_wrap((0n + v));
    } else {
      return null;
    }
  }
}

/** Consumes and validates the `--jobs` flag value, returning exit code 2 on missing or out-of-range values. */
/** @param {XalStrlist} rest @param {ReadonlyMap<string, unknown>} opts @returns {XalRespair} */
function xalTakeJobs(rest, opts) {
  if ((rest === null)) {
    return cons(null, cons("missing value for --jobs", 2n));
  } else {
    const v = xalParseJobsStr(head(rest));
    if ((v === null)) {
      return cons(null, cons(("invalid --jobs value (expected integer 1..16): " + head(rest)), 2n));
    } else {
      return xalParseArgsLoop(tail(rest), mapPut(opts, "jobs", v));
    }
  }
}

/** Tail-recursively parses `alien-lean` CLI flags into an options map or an error diagnostic. */
/** @param {XalStrlist} args @param {ReadonlyMap<string, unknown>} opts @returns {XalRespair} */
function xalParseArgsLoop(args, opts) {
  if ((args === null)) {
    return cons(true, opts);
  } else {
    const a = head(args);
    const rest = tail(args);
    if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xalParseArgsLoop(rest, mapPut(opts, "help", true));
    } else if (al_equal(a, "--file")) {
      return xalTakeStr(a, rest, opts, "file");
    } else if (al_equal(a, "--out")) {
      return xalTakeStr(a, rest, opts, "out");
    } else if (al_equal(a, "--module")) {
      return xalTakeStr(a, rest, opts, "module");
    } else if (al_equal(a, "--roots")) {
      return xalTakeStr(a, rest, opts, "roots");
    } else if (al_equal(a, "--emit-prelude")) {
      return xalParseArgsLoop(rest, mapPut(opts, "emit-prelude", true));
    } else if (al_equal(a, "--import-prelude")) {
      return xalParseArgsLoop(rest, mapPut(opts, "import-prelude", true));
    } else if (al_equal(a, "--lean")) {
      return xalTakeStr(a, rest, opts, "lean");
    } else if (al_equal(a, "--jobs")) {
      return xalTakeJobs(rest, opts);
    } else if (al_equal(a, "--stats")) {
      return xalParseArgsLoop(rest, mapPut(opts, "stats", true));
    } else if (al_equal(a, "--self-test")) {
      return xalParseArgsLoop(rest, mapPut(opts, "self-test", true));
    } else if (al_equal(a, "--")) {
      return cons(true, opts);
    } else {
      return cons(null, ("unknown argument: " + a));
    }
  }
}

/** Formats the single-line `LEAN defuns=... pure_ok=... lean_lines=... ms=...` metrics output for `--stats`. */
function xalFormatStats(dcnt, pureOk, lcnt, ms) {
  return ("LEAN defuns=" + al_str(dcnt) + " pure_ok=" + (al_truthy(pureOk) ? "t" : "nil") + " lean_lines=" + al_str(lcnt) + " ms=" + al_str(ms));
}

/** Splits a `--roots` value at commas, dropping empty segments. */
// local
/** @param {string} s @param {bigint} i @param {bigint} start @param {readonly string[]} acc @returns {readonly string[]} */
function xalSplitCommas(s, i, start, acc) {
  if ((i === al_len(s))) {
    return reverse(((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else if ((al_at(s, i) === 44n)) {
    return xalSplitCommas(s, al_wrap((i + 1n)), al_wrap((i + 1n)), ((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else {
    return xalSplitCommas(s, al_wrap((i + 1n)), start, acc);
  }
}

/** Parses for `--roots` slicing: the f64 check runs now, the non-UTF-8 check after pruning (xal-roots-prune). */
// local
/** @param {string} src @returns {XalRespair} */
function xalParseLispForRoots(src) {
  const r = tryParseLisp(src);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return cons(null, ("parse error: " + al_str(al_at(r, 1n))));
  } else if (al_truthy(xalHasF64P([al_at(r, 1n)]))) {
    return cons(
      null,
      "float literal is not modelled by the Lean extractor (f64 values are unmodelled; extraction fails closed)"
    );
  } else {
    return cons(true, al_at(r, 1n));
  }
}

/** Reads an Alien source file, extracts it to Lean 4, writes to `--out` or stdout, and optionally prints stats. */
/** @param {ReadonlyMap<string, unknown>} opts @caps (!io !fs) @returns {bigint} */
function xalRunExtractFile(opts) {
  const inPath = al_map_get_or(opts, "file", null);
  if ((inPath === null)) {
    return xalErr("missing --file <in.aln> (or pass --self-test / --help)");
  } else if ((!al_truthy(xalRegularFileP(inPath)))) {
    return xalErr(("input file not found: " + inPath));
  } else {
    const t0 = sysTimeNs();
    const rootsS = al_map_get_or(opts, "roots", null);
    const roots = ((rootsS === null) ? null : xalSplitCommas(rootsS, 0n, 0n, null));
    const src = readFile(inPath);
    const pres = (((!(rootsS === null)) && (roots === null)) ? cons(null, "--roots needs at least one name") : ((roots === null) ? xalParseLispGuarded(src) : xalParseLispForRoots(src)));
    if ((head(pres) === null)) {
      return xalErr(("parse error in " + inPath + ": " + tail(pres)));
    } else {
      const modName = al_map_get_or(opts, "module", "AlienExtracted");
      const outPath = al_map_get_or(opts, "out", null);
      const wantStats = al_map_get_or(opts, "stats", null);
      const [ok, res, dcnt, lcnt] = xalTranslateProgramRoots(
  xalT18cLeanEraseForms(tail(pres), null),
  modName,
  (al_truthy((opts.get("import-prelude") ?? null)) ? sym("open") : null),
  roots
);
      if ((ok === null)) {
        return xalErr(res);
      } else {
        const ms = xalMsSince(t0);
        const stLine = xalFormatStats(dcnt, true, lcnt, ms);
        if ((!(outPath === null))) {
          writeFile(outPath, res);
          if (al_truthy(wantStats)) {
            print(stLine);
          }
        } else {
          xalWriteStdout(res);
          if (al_truthy(wantStats)) {
            xalWriteStderr((stLine + "\n"));
          }
        }
        return 0n;
      }
    }
  }
}

/** Emits the standalone shared AlienPrelude.lean module to `--out` or stdout. */
// local
/** @param {ReadonlyMap<string, unknown>} opts @caps (!io !fs) @returns {bigint} */
function xalRunEmitPrelude(opts) {
  const outPath = al_map_get_or(opts, "out", null);
  const res = xalEmitPreludeStandalone();
  if ((!(outPath === null))) {
    writeFile(outPath, res);
  } else {
    xalWriteStdout(res);
  }
  return 0n;
}

/** Exported `alien-lean` CLI entrypoint dispatching `--help`, `--self-test`, `--emit-prelude`, and single-file Lean 4 extraction. */
/** @caps (!io !fs !exec !actors !try) */
function xaCliMain() {
  const argv = sysArgv();
  const args = ((argv === null) ? null : tail(argv));
  if ((args === null)) {
    return xalErr("no arguments given (use --help for usage)");
  } else {
    const pres = xalParseArgsLoop(args, xalDefaultOpts());
    if ((head(pres) === null)) {
      if (pairp(tail(pres))) {
        return xalErrCode(head(tail(pres)), tail(tail(pres)));
      } else {
        return xalErr(tail(pres));
      }
    } else {
      const opts = tail(pres);
      if (al_truthy((opts.get("help") ?? null))) {
        return xalPrintHelp();
      } else if (al_truthy((opts.get("self-test") ?? null))) {
        return xalRunSelfTest(opts);
      } else if (al_truthy((opts.get("emit-prelude") ?? null))) {
        return xalRunEmitPrelude(opts);
      } else {
        return xalRunExtractFile(opts);
      }
    }
  }
}

