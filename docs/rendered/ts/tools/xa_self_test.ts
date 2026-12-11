// [Alien pure view (ts) | 53 fns, 0 structs | 24 effectful]
// effects: sys-exec=7, spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Strict --only parsing: decimal digits only, 1-2 chars, and < total phases (24).
 * Check that a CLI argument string consists solely of ASCII decimal digits.
 */
export function xatAllDigits(s: unknown, idx: unknown, n: unknown): unknown {
  if ((idx >= n)) {
    return true;
  } else if (((al_at(s, idx) >= 48n) && (al_at(s, idx) <= 57n))) {
    return xatAllDigits(s, al_wrap((idx + 1n)), n);
  } else {
    return null;
  }
}

/** Validate and store `--only N` (strictly 0..23). */
export function xatParseOnly(cfg: unknown, v: unknown): unknown {
  if (((al_len(v) > 0n) &&
    (al_len(v) <= 2n) &&
    al_truthy(xatAllDigits(v, 0n, al_len(v))) &&
    (al_int(v) < 24n))) {
    return mapPut(cfg, "only", al_int(v));
  } else {
    return mapPut(cfg, "bad-arg", ("--only expects a phase number 0..23, got '" + xatTrunc(v, 40n) + "'"));
  }
}

/** Validate and store `--jobs N` (strictly 1..64). */
export function xatParseJobs(cfg: unknown, v: unknown): unknown {
  if (((al_len(v) > 0n) && (al_len(v) <= 2n) && al_truthy(xatAllDigits(v, 0n, al_len(v))))) {
    const n = al_int(v);
    if (((n >= 1n) && (n <= 64n))) {
      return mapPut(cfg, "jobs", n);
    } else {
      return mapPut(cfg, "bad-arg", ("--jobs expects an integer 1..64, got '" + xatTrunc(v, 40n) + "'"));
    }
  } else {
    return mapPut(cfg, "bad-arg", ("--jobs expects an integer 1..64, got '" + xatTrunc(v, 40n) + "'"));
  }
}

/** Check integer membership in a phase-number list (for duplicate detection and Phase 6 cookie checks). */
export function xatIntInList(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((x === head(xs))) {
    return true;
  } else {
    return xatIntInList(x, tail(xs));
  }
}

/** Parse a comma-separated `--phases` list, rejecting out-of-range or duplicate phase numbers. */
export function xatParsePhasesLoop(s: unknown, acc: unknown): unknown {
  const c = stringFind(s, ",", 0n);
  const tok = ((c < 0n) ? s : al_sub(s, 0n, c));
  if ((!((al_len(tok) > 0n) &&
    (al_len(tok) <= 2n) &&
    al_truthy(xatAllDigits(tok, 0n, al_len(tok))) &&
    (al_int(tok) < 24n)))) {
    return cons(("--phases expects comma-separated numbers 0..23, got '" + xatTrunc(s, 40n) + "'"), null);
  } else {
    const p = al_int(tok);
    if (al_truthy(xatIntInList(p, acc))) {
      return cons(("--phases contains duplicate phase " + al_str(p)), null);
    } else if ((c < 0n)) {
      return cons(null, reverse(cons(p, acc)));
    } else {
      return xatParsePhasesLoop(al_sub(s, al_wrap((c + 1n)), al_len(s)), cons(p, acc));
    }
  }
}

/** Parse `--phases LIST` into the config map or record a `bad-arg` usage error. */
export function xatParsePhases(cfg: unknown, v: unknown): unknown {
  const res = xatParsePhasesLoop(v, null);
  if ((!(head(res) === null))) {
    return mapPut(cfg, "bad-arg", head(res));
  } else {
    return mapPut(cfg, "phases", tail(res));
  }
}

/** Parse all CLI flags (`--dir`, `--compiler`, `--eval`, `--linker`, `--cli`, `--only`, `--phases`, `--jobs`, `--worker`, etc.). */
export function xatParseArgsLoop(args: unknown, cfg: unknown): unknown {
  if (((args === null) || al_truthy((cfg.get("bad-arg") ?? null)))) {
    return cfg;
  } else {
    const a = head(args);
    const rem = tail(args);
    if ((al_truthy(member(
        a,
        [
          "--dir",
          "--compiler",
          "--eval",
          "--linker",
          "--cli",
          "--only",
          "--phases",
          "--jobs",
          "--skip-out",
          "--summary-out",
          "--work-dir",
          "--regress-dir"
        ]
      )) &&
      ((rem === null) ||
        al_equal(head(rem), "") ||
        al_truthy(xatStartswith(head(rem), "--")) ||
        al_equal(head(rem), "-h")))) {
      return mapPut(cfg, "bad-arg", ("missing value for " + a));
    } else if ((al_equal(a, "--dir") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "dir", head(rem)));
    } else if ((al_equal(a, "--compiler") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "compiler", head(rem)));
    } else if ((al_equal(a, "--eval") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "eval", head(rem)));
    } else if ((al_equal(a, "--linker") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "linker", head(rem)));
    } else if ((al_equal(a, "--cli") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "cli", head(rem)));
    } else if ((al_equal(a, "--only") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), xatParseOnly(cfg, head(rem)));
    } else if ((al_equal(a, "--jobs") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), xatParseJobs(cfg, head(rem)));
    } else if ((al_equal(a, "--phases") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), xatParsePhases(cfg, head(rem)));
    } else if (al_equal(a, "--worker")) {
      return xatParseArgsLoop(rem, mapPut(cfg, "worker", true));
    } else if (al_equal(a, "--skip-bootstrap")) {
      return xatParseArgsLoop(rem, mapPut(cfg, "skip-bootstrap", true));
    } else if ((al_equal(a, "--skip-out") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "skip-out", head(rem)));
    } else if ((al_equal(a, "--summary-out") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "summary-out", head(rem)));
    } else if ((al_equal(a, "--work-dir") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), (
        ((al_len(head(rem)) > 1n) && (al_at(head(rem), 0n) === 47n))
          ? mapPut(cfg, "work-dir", head(rem))
          : mapPut(cfg, "bad-arg", ("--work-dir expects an absolute path, got '" + xatTrunc(head(rem), 60n) + "'"))
      ));
    } else if ((al_equal(a, "--regress-dir") && pairp(rem))) {
      return xatParseArgsLoop(tail(rem), mapPut(cfg, "regress-dir", head(rem)));
    } else if ((al_equal(a, "--help") || al_equal(a, "-h"))) {
      return xatParseArgsLoop(rem, mapPut(cfg, "help", true));
    } else {
      return xatParseArgsLoop(rem, mapPut(cfg, "bad-arg", ("unknown or incomplete argument '" + xatTrunc(a, 60n) + "'")));
    }
  }
}

/** Parse CLI arguments into a config map and reject mutually exclusive `--only` + `--phases`. */
export function xatParseArgs(args: unknown): unknown {
  const cfg = xatParseArgsLoop(args, xatDefaultCfg());
  if ((!((cfg.get("bad-arg") ?? null) === null))) {
    return cfg;
  } else if ((((cfg.get("only") ?? null) >= 0n) && (!((cfg.get("phases") ?? null) === null)))) {
    return mapPut(cfg, "bad-arg", "--only and --phases cannot be combined");
  } else if (((!((cfg.get("skip-bootstrap") ?? null) === null)) && ((cfg.get("only") ?? null) === 2n))) {
    return mapPut(cfg, "bad-arg", "--skip-bootstrap cannot be combined with --only 2");
  } else {
    return cfg;
  }
}

/** Create a private 0700 run directory under the requested parent or the system temp root. */
/** @caps !exec */
export function xatMktempDir(parent: unknown): unknown {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      ("PATH=/usr/bin:/bin; umask 077; d=$1; " + "if [ -n \"$d\" ]; then mkdir -p \"$d\" || exit 1; else d=${TMPDIR:-/tmp}; fi; " + "case $d in /*) ;; *) d=$PWD/$d ;; esac; mktemp -d \"$d/xa_self_test.XXXXXXXX\""),
      "sh",
      parent
    ],
    ""
  );
  const rc = nth(0n, ex);
  const td = xatRstripNl(nth(1n, ex));
  if (((rc === 0n) && (al_len(td) > 0n) && (al_at(td, 0n) === 47n))) {
    return cons(true, td);
  } else {
    return cons(null, ("Could not create private temp dir: " + xatTrim(nth(2n, ex))));
  }
}

/** Run the native phase subset and mark Linux-only or otherwise unported coverage separately. */
/** @caps (!io !fs !exec) */
export function xatDarwinPhase(n: unknown, cfg: unknown, td: unknown): unknown {
  const phase = al_str(n);
  const label = ("Phase " + phase + ": Linux ELF/kernel or unported fixtures");
  appendFile(xatPathJoin(td, "skips.log"), ("Darwin|" + label + "\n"));
  if ((!(al_truthy(xatIntInList(n, [1n, 6n, 7n, 8n, 9n, 17n, 18n, 19n, 21n]))))) {
    return sym("xat-skipped");
  } else {
    const root = xatSlRoot((cfg.get("dir") ?? null));
    const cwd = sysGetcwd();
    const r = sysExec(
      [
        "/bin/sh",
        "-c",
        "cd \"$1\" || exit; shift; exec \"$@\"",
        "sh",
        root,
        "build/alien-run",
        "--lib-dir",
        "lib",
        "tests/multi_target/darwin_portable_test.aln",
        "--",
        phase,
        td,
        xatDmAbs((cfg.get("compiler") ?? null), cwd),
        xatDmAbs((cfg.get("eval") ?? null), cwd),
        xatDmAbs((cfg.get("cli") ?? null), cwd)
      ],
      ""
    );
    if (al_equal(head(tail(r)), "")) {
      null;
    } else {
      print(xatRstripNl(head(tail(r))));
    }
    if ((head(r) === 0n)) {
      return null;
    } else {
      return ("Darwin Phase " + phase + " failed (rc=" + al_str(head(r)) + "): " + nth(2n, r));
    }
  }
}

/** Dispatch phase index 0..23, using the native Mach-O subset instead of executing Linux ELF fixtures on Darwin. */
/** @caps (!io !fs !net !exec !actors !try) */
export function xatRunPhaseN(n: unknown, cfg: unknown, td: unknown, pexp: unknown): unknown {
  if ((n === 0n)) {
    return [xatRunPhase0(cfg), pexp];
  } else if (al_truthy((cfg.get("darwin") ?? null))) {
    return [xatDarwinPhase(n, cfg, td), pexp];
  } else if ((n === 1n)) {
    return xatRunPhase1(cfg, td);
  } else if ((n === 2n)) {
    return [xatRunPhase2(cfg, td), pexp];
  } else if ((n === 3n)) {
    if (al_equal(pexp, "")) {
      return [(() => {
        xatSkip("Phase 1 parity result", "Phase 3 (depends on a passing Phase 1)", td);
        return sym("xat-skipped");
      })(), pexp];
    } else {
      return [xatRunPhase3(cfg, td, pexp), pexp];
    }
  } else if ((n === 4n)) {
    return [xatRunPhase4(cfg, td), pexp];
  } else if ((n === 5n)) {
    return [xatRunPhase5(cfg, td), pexp];
  } else if ((n === 6n)) {
    return [xatRunPhase6(cfg, td), pexp];
  } else if ((n === 7n)) {
    return [xatRunPhase7(cfg, td), pexp];
  } else if ((n === 8n)) {
    return [xatRunPhase8(cfg, td), pexp];
  } else if ((n === 9n)) {
    return [xatRunPhase9(cfg, td), pexp];
  } else if ((n === 10n)) {
    return [xatRunPhase10(cfg, td), pexp];
  } else if ((n === 11n)) {
    return [xatRunPhase11(cfg, td), pexp];
  } else if ((n === 12n)) {
    return [xatRunPhase12(cfg, td), pexp];
  } else if ((n === 13n)) {
    return [xatRunPhase13(cfg, td), pexp];
  } else if ((n === 14n)) {
    return [xatRunPhase14(cfg, td), pexp];
  } else if ((n === 15n)) {
    return [xatRunPhase15(cfg, td), pexp];
  } else if ((n === 16n)) {
    return [xatRunPhase16(cfg, td), pexp];
  } else if ((n === 17n)) {
    return [xatRunPhase17(cfg, td), pexp];
  } else if ((n === 18n)) {
    return [xatRunPhase18(cfg, td), pexp];
  } else if ((n === 19n)) {
    return [xatRunPhase19(cfg, td), pexp];
  } else if ((n === 20n)) {
    return [xatRunPhase20(cfg, td), pexp];
  } else if ((n === 21n)) {
    return [xatRunPhase21(cfg, td), pexp];
  } else if ((n === 22n)) {
    return [xatRunSecToolchain(cfg, td), pexp];
  } else {
    return [xatRunRegress(cfg, td), pexp];
  }
}

/** Return the total number of self-test phases (24: Phases 0..23). */
export function xatTotalPhases(): unknown {
  return 24n;
}

/** Return the ordered list of all phase numbers `0..23`. */
export function xatAllPhaseNums(): unknown {
  return [
    0n,
    1n,
    2n,
    3n,
    4n,
    5n,
    6n,
    7n,
    8n,
    9n,
    10n,
    11n,
    12n,
    13n,
    14n,
    15n,
    16n,
    17n,
    18n,
    19n,
    20n,
    21n,
    22n,
    23n
  ];
}

/** Ensure phase 1 produces its parity data before phase 3 when both are requested. */
export function xatOrderPhaseDeps(phases: unknown, defer3: unknown): unknown {
  if ((phases === null)) {
    return null;
  } else if ((head(phases) === 1n)) {
    if (al_truthy(defer3)) {
      return cons(1n, cons(3n, tail(phases)));
    } else {
      return phases;
    }
  } else if (((head(phases) === 3n) && al_truthy(xatIntInList(1n, tail(phases))))) {
    return xatOrderPhaseDeps(tail(phases), true);
  } else {
    return cons(head(phases), xatOrderPhaseDeps(tail(phases), defer3));
  }
}

/** Determine the phase list to run from `--only`, `--phases`, or all 24 phases by default. */
export function xatSelectedPhases(cfg: unknown): unknown {
  if (((cfg.get("only") ?? null) >= 0n)) {
    return [(cfg.get("only") ?? null)];
  } else if ((!((cfg.get("phases") ?? null) === null))) {
    return xatOrderPhaseDeps((cfg.get("phases") ?? null), null);
  } else {
    return xatAllPhaseNums();
  }
}

/**
 * Pretty-print each `tool|label` record from `skips.log` in the final test summary (tool "=": a forwarded child skip,
 * printed verbatim).
 */
/** @caps (!io) */
export function xatPrintSkipsLoop(s: unknown, idx: unknown, n: unknown): unknown {
  if ((idx >= n)) {
    return null;
  } else {
    const nl = stringFind(s, "\n", idx);
    const end = ((nl < 0n) ? n : nl);
    const line = al_sub(s, idx, end);
    const bar = stringFind(line, "|", 0n);
    if ((bar < 0n)) {
      null;
    } else {
      const tool = al_sub(line, 0n, bar);
      const label = al_sub(line, al_wrap((bar + 1n)), al_len(line));
      print(("  [SKIP] " + label + (al_equal(tool, "Darwin") ? " on Darwin" : (al_equal(tool, "=") ? "" : (": " + tool + " not found")))));
    }
    return xatPrintSkipsLoop(s, al_wrap((end + 1n)), n);
  }
}

/**
 * Runs selected phases sequentially, threading Phase 1 parity output into Phase 3.
 * A phase that returns the symbol xat-skipped (never a list/string, which are failure values) executed nothing: it counts as SKIPPED, never as passed.
 * A passing phase during which skips.log grew counts as passed-with-skips.
 * Returns (list npass fail-list nphase-with-skips nphase-skipped).
 * Count the total number of `[SKIP]` entries logged so far in a temp directory.
 */
/** @caps !fs */
export function xatSkipCount(td: unknown): unknown {
  const sk = xatReadSkips(td);
  return xatCountLinesLoop(sk, 0n, al_len(sk), 0n);
}

/** Execute a selected list of phases sequentially, threading Phase 1 parity output into Phase 3 and tracking skips/failures. */
/** @caps (!io !fs !net !exec !actors !try) */
export function xatRunPhaseList(phases: unknown, cfg: unknown, td: unknown, pexp: unknown, npass: unknown, fails: unknown, nws: unknown, nps: unknown): unknown {
  if ((phases === null)) {
    return [npass, reverse(fails), nws, nps];
  } else {
    const n = head(phases);
    const sk0 = xatSkipCount(td);
    const [e, pe2] = (
  ((n === 2n) && (!((cfg.get("skip-bootstrap") ?? null) === null)))
    ? (() => {
      xatSkip("=", "Phase 2: omitted via --skip-bootstrap", td);
      return [sym("xat-skipped"), pexp];
    })()
    : xatRunPhaseN(n, cfg, td, pexp)
);
    const pexp2 = ((n === 1n) ? pe2 : pexp);
    if ((e === null)) {
      return xatRunPhaseList(tail(phases), cfg, td, pexp2, al_wrap((npass + 1n)), fails, ((xatSkipCount(td) > sk0) ? al_wrap((nws + 1n)) : nws), nps);
    } else if (al_eq(e, sym("xat-skipped"))) {
      print(("  [SKIP] Phase " + al_str(n) + " executed nothing"));
      return xatRunPhaseList(tail(phases), cfg, td, pexp2, npass, fails, nws, al_wrap((nps + 1n)));
    } else {
      print(("  [FAIL] " + e));
      return xatRunPhaseList(tail(phases), cfg, td, pexp2, npass, cons(e, fails), nws, nps);
    }
  }
}

/** Print each accumulated failure message under the final `Failed phases:` summary. */
/** @caps !io */
export function xatPrintFails(fails: unknown): unknown {
  if ((fails === null)) {
    return null;
  } else {
    print(("  [FAIL] " + head(fails)));
    return xatPrintFails(tail(fails));
  }
}

/** Replace newlines with spaces so multi-line failure diagnostics fit one line per entry in worker summary files. */
export function xatFlattenStrLoop(s: unknown, idx: unknown, n: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return stringJoin(reverse(acc), " ");
  } else {
    const nl = stringFind(s, "\n", idx);
    if ((nl < 0n)) {
      return stringJoin(reverse(cons(al_sub(s, idx, n), acc)), " ");
    } else {
      return xatFlattenStrLoop(s, al_wrap((nl + 1n)), n, cons(al_sub(s, idx, nl), acc));
    }
  }
}

/** Remove CR bytes before flattening a failure string for single-line summary serialization. */
export function xatStripCrLoop(s: unknown, idx: unknown, n: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return stringJoin(reverse(acc), "");
  } else {
    const cr = stringFind(s, "\r", idx);
    if ((cr < 0n)) {
      return stringJoin(reverse(cons(al_sub(s, idx, n), acc)), "");
    } else {
      return xatStripCrLoop(s, al_wrap((cr + 1n)), n, cons(al_sub(s, idx, cr), acc));
    }
  }
}

/** Normalize a failure message to a single non-empty trimmed line for worker summary handoff. */
export function xatFlattenFail(s: unknown): unknown {
  const s2 = xatStripCrLoop(s, 0n, al_len(s), null);
  const flat = xatTrim(xatFlattenStrLoop(s2, 0n, al_len(s2), null));
  if (al_equal(flat, "")) {
    return "(empty failure)";
  } else {
    return flat;
  }
}

/** Flatten every failure string in a list for writing to `--summary-out`. */
export function xatMapFlattenFails(fails: unknown, acc: unknown): unknown {
  if ((fails === null)) {
    return reverse(acc);
  } else {
    return xatMapFlattenFails(tail(fails), cons(xatFlattenFail(head(fails)), acc));
  }
}

/** Persist a parallel phase worker's skips and pass/skip/fail summary to `--skip-out` and `--summary-out`. */
/** @caps !fs */
export function xatWriteWorkerOuts(cfg: unknown, skips: unknown, npass: unknown, nws: unknown, nps: unknown, fails: unknown): unknown {
  const skipOut = (cfg.get("skip-out") ?? null);
  const sumOut = (cfg.get("summary-out") ?? null);
  if (((!(skipOut === null)) && (!(al_equal(skipOut, ""))))) {
    writeFile(skipOut, skips);
  }
  if (((!(sumOut === null)) && (!(al_equal(sumOut, ""))))) {
    const hdr = [al_str(npass), al_str(nws), al_str(nps)];
    const lines = xatAppendList(hdr, xatMapFlattenFails(fails, null));
    return writeFile(sumOut, (stringJoin(lines, "\n") + "\n"));
  } else {
    return null;
  }
}

/** Write worker outputs or print the top-level summary banner, clean up the temp dir, and return exit code 0 or 1. */
/** @caps (!io !fs !exec) */
export function xatCleanupAndFinishCfg(cfg: unknown, td: unknown, t0: unknown, res: unknown): unknown {
  const skips = xatReadSkips(td);
  const nskip = xatCountLinesLoop(skips, 0n, al_len(skips), 0n);
  const npass = head(res);
  const fails = head(tail(res));
  const nws = nth(2n, res);
  const nps = nth(3n, res);
  const nfail = xatListLen(fails);
  const totMs = xatMsSince(t0);
  const workerP = al_bool((!((cfg.get("worker") ?? null) === null)));
  xatWriteWorkerOuts(cfg, skips, npass, nws, nps, fails);
  if ((!al_truthy(workerP))) {
    print(("=== SUMMARY: PASS=" + al_str(al_wrap((npass - nws))) + " PASS-WITH-SKIPS=" + al_str(nws) + " SKIPPED-PHASES=" + al_str(nps) + " FAIL=" + al_str(nfail) + " SKIP=" + al_str(nskip) + " (phases fully passed / phases passed with some sub-checks skipped / phases that executed nothing / phases failed / optional-tool checks skipped) ==="));
    if ((nskip > 0n)) {
      print("Skipped checks (NOT counted as PASS):");
      xatPrintSkipsLoop(skips, 0n, al_len(skips));
    }
    if ((nfail > 0n)) {
      print("Failed phases:");
      xatPrintFails(fails);
    }
  }
  xatDmKillLeftovers(td);
  sysExec(["/bin/rm", "-rf", "--", td], "");
  if ((al_wrap((npass + nfail)) === 0n)) {
    if ((!al_truthy(workerP))) {
      print(
        (
          (nps > 0n)
            ? "FAILED: zero phases executed; every selected phase was skipped (nothing was verified)"
            : "FAILED: zero phases executed (nothing was verified)"
        )
      );
    }
    return 1n;
  } else if ((nfail === 0n)) {
    if ((!al_truthy(workerP))) {
      if (((nskip > 0n) || (nps > 0n))) {
        print(("PASSED WITH " + al_str(nskip) + " SKIPPED CHECKS: " + al_str(al_wrap((npass - nws))) + " phases fully passed, " + al_str(nws) + " passed with skipped sub-checks, " + al_str(nps) + " phases skipped entirely (see [SKIP] lines; skipped checks are NOT verified) (" + al_str(totMs) + " ms total)"));
      } else {
        print(("ALL " + al_str(npass) + " PURE-LISP ZERO-PYTHON VERIFICATION PHASES PASSED (" + al_str(totMs) + " ms total, 0 optional-tool checks SKIPPED)!"));
      }
    }
    return 0n;
  } else {
    if ((!al_truthy(workerP))) {
      print(("FAILED: " + al_str(nfail) + " phase(s) after " + al_str(totMs) + " ms"));
    }
    return 1n;
  }
}

/** Convenience wrapper around `xat-cleanup-and-finish-cfg` using default configuration. */
/** @caps (!io !fs !exec) */
export function xatCleanupAndFinish(td: unknown, t0: unknown, res: unknown): unknown {
  return xatCleanupAndFinishCfg(xatDefaultCfg(), td, t0, res);
}

/** Assemble the shared path flags forwarded to every parallel `--worker` child process. */
export function xatBuildWorkerBaseArgs(cfg: unknown): unknown {
  const base = [
    "--dir",
    (cfg.get("dir") ?? null),
    "--compiler",
    (cfg.get("compiler") ?? null),
    "--eval",
    (cfg.get("eval") ?? null),
    "--linker",
    (cfg.get("linker") ?? null),
    "--cli",
    (cfg.get("cli") ?? null),
    "--regress-dir",
    (cfg.get("regress-dir") ?? null)
  ];
  return base;
}

/**
 * Canonical indices 0..21 correspond to Phases 0..22 display order:
 * 0, 1+3, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22.
 * Phase 23 (Regress) work units are scheduled in the SAME unified worker pool right behind them!
 * Dispatch queue is ordered LPT (longest-processing-time-first) to minimize tail latency.
 */
export function xatLptPhaseBuckets(): unknown {
  return [
    [sym("phase"), 5n, "6"],
    [sym("phase"), 16n, "17"],
    [sym("phase"), 17n, "18"],
    [sym("phase"), 20n, "21"],
    [sym("phase"), 2n, "2"],
    [sym("phase"), 21n, "22"],
    [sym("phase"), 14n, "15"],
    [sym("phase"), 12n, "13"],
    [sym("phase"), 4n, "5"],
    [sym("phase"), 10n, "11"],
    [sym("phase"), 11n, "12"],
    [sym("phase"), 8n, "9"],
    [sym("phase"), 18n, "19"],
    [sym("phase"), 9n, "10"],
    [sym("phase"), 13n, "14"],
    [sym("phase"), 0n, "0"],
    [sym("phase"), 15n, "16"],
    [sym("phase"), 19n, "20"],
    [sym("phase"), 3n, "4"],
    [sym("phase"), 1n, "1,3"],
    [sym("phase"), 6n, "7"],
    [sym("phase"), 7n, "8"]
  ];
}

/** Filter Phase 2 bucket out of LPT list when --skip-bootstrap is set. */
export function xatFilterLptBuckets(buckets: unknown, skipBoot: unknown): unknown {
  if ((buckets === null)) {
    return null;
  } else if ((al_truthy(skipBoot) && al_equal(al_at(head(buckets), 2n), "2"))) {
    return xatFilterLptBuckets(tail(buckets), skipBoot);
  } else {
    return cons(head(buckets), xatFilterLptBuckets(tail(buckets), skipBoot));
  }
}

/** Return the canonical ordered list of all 22 self-test phase specs (`"0"` through `"22"`, with `"1,3"` paired) for ordered output aggregation. */
export function xatCanonicalSpecs22(): unknown {
  return [
    "0",
    "1,3",
    "2",
    "4",
    "5",
    "6",
    "7",
    "8",
    "9",
    "10",
    "11",
    "12",
    "13",
    "14",
    "15",
    "16",
    "17",
    "18",
    "19",
    "20",
    "21",
    "22"
  ];
}

/**
 * Unified worker actor: handles both Phase 0..22 subprocess buckets and Phase 23 regress units
 * in the same pool of `jobs` workers so zero cores sit idle on the tail!
 */
/** @caps (!actors !fs !net !exec !try) */
export function xatUnifiedWorker(parent: unknown, wid: unknown, selfExe: unknown, baseArgs: unknown, comp: unknown, evalBin: unknown, qemu: unknown, td: unknown, dm: unknown, dmTried: unknown): unknown {
  const job = recv();
  if ((job === null)) {
    xatDmStop(dm);
    return null;
  } else if (al_eq(al_at(job, 0n), sym("phase"))) {
    const idx = al_at(job, 1n);
    const spec = al_at(job, 2n);
    const skipP = (td + "/w_" + al_str(idx) + ".skips");
    const sumP = (td + "/w_" + al_str(idx) + ".sum");
    const wArgs = [
      "--phases",
      spec,
      "--jobs",
      "1",
      "--worker",
      "--work-dir",
      (td + "/c_" + al_str(idx)),
      "--skip-out",
      skipP,
      "--summary-out",
      sumP
    ];
    const argv = cons(selfExe, xatAppendList(baseArgs, wArgs));
    const tr = xaTry(
      (() => {
        return sysExec(argv, "");
      })
    );
    const res = (
      (vecp(tr) && al_eq(al_at(tr, 0n), sym("ok")))
        ? al_at(tr, 1n)
        : [-1n, "", ("phase worker exception: " + al_str(al_at(tr, 1n)))]
    );
    send(parent, [sym("ph-ok"), self(), idx, spec, head(res), head(tail(res)), nth(2n, res)]);
    return xatUnifiedWorker(parent, wid, selfExe, baseArgs, comp, evalBin, qemu, td, dm, dmTried);
  } else {
    const needDm = ((dm === null) ? ((!al_truthy(dmTried)) ? xatRgUnitNeedsDmP(job) : null) : null);
    const dm2 = (al_truthy(needDm) ? xatDmStart(comp, td, ("u" + al_str(wid))) : dm);
    const tried2 = (al_truthy(needDm) ? true : dmTried);
    const name = al_at(job, 3n);
    const tr = xaTry(
      (() => {
        return xatRgExecUnit(dm2, comp, evalBin, qemu, td, job);
      })
    );
    const okP = (vecp(tr) && al_eq(al_at(tr, 0n), sym("ok")));
    const pairs = (
      al_truthy(okP)
        ? head(al_at(tr, 1n))
        : xatRgUnitFailPairs(job, ("regress " + name + ": worker exception: " + al_str(al_at(tr, 1n))))
    );
    const dm3 = (
      (al_truthy(okP) && al_truthy(tail(al_at(tr, 1n))))
        ? dm2
        : (() => {
          if ((!al_truthy(okP))) {
            xatDmStop(dm2);
          }
          return null;
        })()
    );
    send(parent, [sym("rg-ok"), self(), name, pairs]);
    return xatUnifiedWorker(parent, wid, selfExe, baseArgs, comp, evalBin, qemu, td, dm3, tried2);
  }
}

/** Spawn and monitor `n` unified pool workers that run both self-test phase buckets and regression units. */
/** @caps (!actors !fs !net !exec !try) */
export function xatUnifiedSpawnWorkers(parent: unknown, selfExe: unknown, baseArgs: unknown, comp: unknown, evalBin: unknown, qemu: unknown, td: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    const pid = spawn(xatUnifiedWorker, [parent, n, selfExe, baseArgs, comp, evalBin, qemu, td, null, null]);
    monitor(pid);
    return xatUnifiedSpawnWorkers(parent, selfExe, baseArgs, comp, evalBin, qemu, td, al_wrap((n - 1n)), cons(pid, acc));
  }
}

/** Synthesize an rc=-1 failure message tuple for a phase bucket whose worker actor died. */
export function xatPhaseCrashMsg(job: unknown, reason: unknown): unknown {
  return [
    sym("ph-ok"),
    null,
    al_at(job, 1n),
    al_at(job, 2n),
    -1n,
    "",
    ("phase worker crashed (" + al_str(reason) + ")")
  ];
}

/** Synthesize crash failures for all remaining queued phase and regression jobs when every unified-pool worker dies. */
export function xatUnifiedFailQueued(remJobs: unknown, reason: unknown, phMap: unknown, rgMap: unknown): unknown {
  if ((remJobs === null)) {
    return [phMap, rgMap];
  } else {
    const job = head(remJobs);
    if (al_eq(al_at(job, 0n), sym("phase"))) {
      return xatUnifiedFailQueued(tail(remJobs), reason, mapPut(phMap, al_at(job, 1n), xatPhaseCrashMsg(job, reason)), rgMap);
    } else {
      const name = al_at(job, 3n);
      const msg = ("regress " + name + ": not run (all pool workers crashed: " + al_str(reason) + ")");
      return xatUnifiedFailQueued(tail(remJobs), reason, phMap, xatRgStorePairs(rgMap, name, xatRgUnitFailPairs(job, msg)));
    }
  }
}

/**
 * Workers are monitored: a worker that dies without replying yields a (down pid reason)
 * message, its active job is recorded as failed, and the loop waits until both pending == 0
 * and alive == 0 so every worker finishes xat-dm-stop before parent cleans up td.
 */
/** @caps !actors */
export function xatUnifiedPoolLoop(remJobs: unknown, pending: unknown, alive: unknown, phMap: unknown, rgMap: unknown, active: unknown): unknown {
  if (((pending <= 0n) && (alive <= 0n))) {
    return [phMap, rgMap];
  } else {
    const msg = recv();
    if ((pairp(msg) && al_eq(head(msg), sym("down")))) {
      const wpid = nth(1n, msg);
      const reason = nth(2n, msg);
      const cur = (active.get(wpid) ?? null);
      const nalive = al_wrap((alive - 1n));
      if ((cur === null)) {
        return xatUnifiedPoolLoop(remJobs, pending, nalive, phMap, rgMap, active);
      } else {
        const nactive = mapDel(active, wpid);
        const npend = al_wrap((pending - 1n));
        if (al_eq(al_at(cur, 0n), sym("phase"))) {
          const nph = mapPut(phMap, al_at(cur, 1n), xatPhaseCrashMsg(cur, reason));
          if (((npend <= 0n) && pairp(remJobs))) {
            const [fph, frg] = xatUnifiedFailQueued(remJobs, reason, nph, rgMap);
            return xatUnifiedPoolLoop(null, 0n, nalive, fph, frg, nactive);
          } else {
            return xatUnifiedPoolLoop(remJobs, npend, nalive, nph, rgMap, nactive);
          }
        } else {
          const name = al_at(cur, 3n);
          const cmsg = ("regress " + name + ": worker crashed (" + al_str(reason) + ")");
          const nrg = xatRgStorePairs(rgMap, name, xatRgUnitFailPairs(cur, cmsg));
          if (((npend <= 0n) && pairp(remJobs))) {
            const [fph, frg] = xatUnifiedFailQueued(remJobs, reason, phMap, nrg);
            return xatUnifiedPoolLoop(null, 0n, nalive, fph, frg, nactive);
          } else {
            return xatUnifiedPoolLoop(remJobs, npend, nalive, phMap, nrg, nactive);
          }
        }
      }
    } else if ((vecp(msg) && (al_len(msg) === 7n) && al_eq(al_at(msg, 0n), sym("ph-ok")))) {
      const wpid = al_at(msg, 1n);
      const nph = mapPut(phMap, al_at(msg, 2n), msg);
      const nactive = (active.has(wpid) ? mapDel(active, wpid) : active);
      if ((remJobs === null)) {
        send(wpid, null);
        return xatUnifiedPoolLoop(null, al_wrap((pending - 1n)), alive, nph, rgMap, nactive);
      } else {
        send(wpid, head(remJobs));
        return xatUnifiedPoolLoop(tail(remJobs), pending, alive, nph, rgMap, mapPut(nactive, wpid, head(remJobs)));
      }
    } else if ((vecp(msg) && (al_len(msg) === 4n) && al_eq(al_at(msg, 0n), sym("rg-ok")))) {
      const wpid = al_at(msg, 1n);
      const name = al_at(msg, 2n);
      const nrg = xatRgStorePairs(rgMap, name, al_at(msg, 3n));
      if ((remJobs === null)) {
        send(wpid, null);
        return xatUnifiedPoolLoop(null, al_wrap((pending - 1n)), alive, phMap, nrg, mapDel(active, wpid));
      } else {
        send(wpid, head(remJobs));
        return xatUnifiedPoolLoop(tail(remJobs), pending, alive, phMap, nrg, mapPut(active, wpid, head(remJobs)));
      }
    } else {
      return xatUnifiedPoolLoop(remJobs, pending, alive, phMap, rgMap, active);
    }
  }
}

/** Strip a single trailing newline before re-printing captured worker stdout/stderr. */
export function xatStripOneNl(s: unknown): unknown {
  const n = al_len(s);
  if (((n > 0n) && (al_at(s, al_wrap((n - 1n))) === 10n))) {
    return al_sub(s, 0n, al_wrap((n - 1n)));
  } else {
    return s;
  }
}

/** Merge a child worker's `.skips` file into the parent coordinator's `skips.log`. */
/** @caps !fs */
export function xatAppendSkipFile(parentTd: unknown, skipP: unknown): unknown {
  if (al_truthy(xatStatExists(skipP))) {
    const s = readFile(skipP);
    if (al_equal(s, "")) {
      return null;
    } else {
      const lp = (parentTd + "/skips.log");
      const old = (al_truthy(xatStatExists(lp)) ? readFile(lp) : "");
      return writeFile(lp, (old + s));
    }
  } else {
    return null;
  }
}

/** Split text on LF bytes into a list of line strings. */
export function xatSplitLinesLoop(s: unknown, idx: unknown, n: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return reverse(acc);
  } else {
    const nl = stringFind(s, "\n", idx);
    if ((nl < 0n)) {
      return reverse(cons(al_sub(s, idx, n), acc));
    } else {
      return xatSplitLinesLoop(s, al_wrap((nl + 1n)), n, cons(al_sub(s, idx, nl), acc));
    }
  }
}

/** Validate a 1..9 digit unsigned decimal counter parsed from a worker summary file. */
export function xatValidUintP(s: unknown): unknown {
  return ((al_len(s) > 0n) ? ((al_len(s) <= 9n) ? xatAllDigits(s, 0n, al_len(s)) : null) : null);
}

/** Drop empty lines from parsed worker summary failure lists. */
export function xatFilterNonempty(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if (al_equal(x, "")) {
      return xatFilterNonempty(tail(xs), acc);
    } else {
      return xatFilterNonempty(tail(xs), cons(x, acc));
    }
  }
}

/** Parse a worker's `.sum` file into `(npass nws nps fail-lines)`, or nil if missing/corrupt. */
/** @caps !fs */
export function xatParseSummaryFile(sumP: unknown): unknown {
  if ((!al_truthy(xatStatExists(sumP)))) {
    return null;
  } else {
    const raw = readFile(sumP);
    const lines = xatSplitLinesLoop(raw, 0n, al_len(raw), null);
    if ((xatListLen(lines) < 3n)) {
      return null;
    } else {
      const l0 = nth(0n, lines);
      const l1 = nth(1n, lines);
      const l2 = nth(2n, lines);
      const rest = tail(tail(tail(lines)));
      if ((al_truthy(xatValidUintP(l0)) && al_truthy(xatValidUintP(l1)) && al_truthy(xatValidUintP(l2)))) {
        return [al_int(l0), al_int(l1), al_int(l2), xatFilterNonempty(rest, null)];
      } else {
        return null;
      }
    }
  }
}

/** Replay worker logs in canonical 0..23 order (honoring skip-boot for bucket 2), merge skip logs, and sum pass/skip/fail counts. */
/** @caps (!io !fs) */
export function xatAggregateBucketsSb(idx: unknown, specs: unknown, td: unknown, resMap: unknown, skipBoot: unknown, npass: unknown, failsRev: unknown, nws: unknown, nps: unknown): unknown {
  if ((pairp(specs) && al_truthy(skipBoot) && al_equal(head(specs), "2"))) {
    print("  [SKIP] Phase 2 omitted via --skip-bootstrap");
    xatSkip("=", "Phase 2: omitted via --skip-bootstrap", td);
    return xatAggregateBucketsSb(al_wrap((idx + 1n)), tail(specs), td, resMap, skipBoot, npass, failsRev, nws, al_wrap((nps + 1n)));
  } else if ((specs === null)) {
    return [npass, reverse(failsRev), nws, nps];
  } else {
    const one = xatAggregateBuckets(idx, [head(specs)], td, resMap, npass, failsRev, nws, nps);
    return xatAggregateBucketsSb(al_wrap((idx + 1n)), tail(specs), td, resMap, skipBoot, head(one), reverse(head(tail(one))), nth(2n, one), nth(3n, one));
  }
}

/** Replay worker logs in canonical 0..23 order, merge skip logs, and sum pass/skip/fail counts across all buckets. */
/** @caps (!io !fs) */
export function xatAggregateBuckets(idx: unknown, specs: unknown, td: unknown, resMap: unknown, npass: unknown, failsRev: unknown, nws: unknown, nps: unknown): unknown {
  if ((specs === null)) {
    return [npass, reverse(failsRev), nws, nps];
  } else {
    const spec = head(specs);
    const msg = (resMap.get(idx) ?? null);
    if ((msg === null)) {
      const syn = ("Phase bucket " + spec + " failed unexpectedly (rc=-1)");
      print(("  [FAIL] " + syn));
      return xatAggregateBuckets(al_wrap((idx + 1n)), tail(specs), td, resMap, npass, cons(syn, failsRev), nws, nps);
    } else {
      const rc = al_at(msg, 4n);
      const out = al_at(msg, 5n);
      const err = al_at(msg, 6n);
      const skipP = (td + "/w_" + al_str(idx) + ".skips");
      const sumP = (td + "/w_" + al_str(idx) + ".sum");
      const _po = (al_equal(out, "") ? null : print(xatStripOneNl(out)));
      const _pe = (al_equal(err, "") ? null : print(xatStripOneNl(err)));
      const _as = xatAppendSkipFile(td, skipP);
      const parsed = xatParseSummaryFile(sumP);
      if ((parsed === null)) {
        const syn = ("Phase bucket " + spec + " failed unexpectedly (rc=" + al_str(rc) + ")");
        print(("  [FAIL] " + syn));
        return xatAggregateBuckets(al_wrap((idx + 1n)), tail(specs), td, resMap, npass, cons(syn, failsRev), nws, nps);
      } else {
        const cNpass = nth(0n, parsed);
        const cNws = nth(1n, parsed);
        const cNps = nth(2n, parsed);
        const cFails = nth(3n, parsed);
        const zeroRun = (al_bool((cNpass === 0n)) && (al_bool((cNps === 0n)) && al_bool((cFails === null))));
        const synNeeded = (al_truthy(zeroRun) ? zeroRun : (al_bool((!(rc === 0n))) && al_bool((cFails === null))));
        const syn = (
          al_truthy(synNeeded)
            ? (
              al_truthy(zeroRun)
                ? ("Phase bucket " + spec + " executed zero phases (rc=" + al_str(rc) + ")")
                : ("Phase bucket " + spec + " failed unexpectedly (rc=" + al_str(rc) + ")")
            )
            : ""
        );
        const _psyn = (al_truthy(synNeeded) ? print(("  [FAIL] " + syn)) : null);
        const nfails = (al_truthy(synNeeded) ? cons(syn, failsRev) : xatRevPrepend(cFails, failsRev));
        return xatAggregateBuckets(al_wrap((idx + 1n)), tail(specs), td, resMap, al_wrap((npass + cNpass)), nfails, al_wrap((nws + cNws)), al_wrap((nps + cNps)));
      }
    }
  }
}

/** Orchestrate parallel LPT-scheduled execution of all 23 phase buckets across child worker processes. */
/** @caps (!io !fs !net !exec !actors !try) */
export function xatRunParallelPhases(cfg: unknown, td: unknown): unknown {
  const t0Rg = sysTimeNs();
  const argv0 = head(sysArgv());
  const selfExe = ((stringp(argv0) && (stringFind(argv0, "/", 0n) >= 0n)) ? argv0 : "/proc/self/exe");
  const baseArgs = xatBuildWorkerBaseArgs(cfg);
  const comp = (cfg.get("compiler") ?? null);
  const evalBin = (cfg.get("eval") ?? null);
  const jobs = (cfg.get("jobs") ?? null);
  const prep = xatRgPrepare(cfg, td);
  const rgOk = al_eq(al_at(prep, 0n), sym("ok"));
  const rgUnits = (al_truthy(rgOk) ? al_at(prep, 2n) : null);
  const rgQemu = (al_truthy(rgOk) ? al_at(prep, 3n) : "");
  const skipBoot = al_bool((!((cfg.get("skip-bootstrap") ?? null) === null)));
  const allJobs = xatAppendList(xatFilterLptBuckets(xatLptPhaseBuckets(), skipBoot), rgUnits);
  const nj = xatListLen(allJobs);
  const nw = ((jobs < nj) ? jobs : nj);
  const pids = xatUnifiedSpawnWorkers(self(), selfExe, baseArgs, comp, evalBin, rgQemu, td, nw, null);
  const [rem, pend, active] = xatRgDispatchInit(pids, allJobs, 0n, new Map());
  const [phMap, rgMap] = xatUnifiedPoolLoop(rem, pend, nw, new Map(), new Map(), active);
  const baseRes = xatAggregateBucketsSb(0n, xatCanonicalSpecs22(), td, phMap, skipBoot, 0n, null, 0n, 0n);
  const npass0 = head(baseRes);
  const fails0 = head(tail(baseRes));
  const nws0 = nth(2n, baseRes);
  const nps0 = nth(3n, baseRes);
  const sk0 = xatSkipCount(td);
  const rgErr = (al_truthy(rgOk) ? xatRgAggregate(prep, rgMap, td, t0Rg) : al_at(prep, 1n));
  if ((rgErr === null)) {
    return [al_wrap((npass0 + 1n)), fails0, ((xatSkipCount(td) > sk0) ? al_wrap((nws0 + 1n)) : nws0), nps0];
  } else {
    print(("  [FAIL] " + rgErr));
    return [npass0, xatAppendList(fails0, [rgErr]), nws0, nps0];
  }
}

/** Return the CLI usage and environment help text for `alien-test`. */
export function xatUsageLine(): unknown {
  return "usage: alien-test [--dir D] [--compiler P] [--eval P] [--linker P] [--cli P] [--regress-dir D] [--only N(0..23)] [--phases LIST] [--jobs N(1..64)] [--skip-bootstrap] [--work-dir ABS] [--help|-h]\n  --work-dir is a parent for per-run scratch; existing contents are preserved.\n  defaults: --dir/--regress-dir/tool paths resolve next to this executable (build/ -> repo root) when they exist, else relative to CWD.\n  phase 6 (actors/TCP) needs ALIEN_NODE_COOKIE (16..256 bytes) in the environment; make/alien-runner set it, e.g. ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') alien-test";
}

/** Print the banner/preflight, create the scratch workspace, run phases (parallel or sequential), and finish. */
/** @caps (!io !fs !net !exec !actors !try) */
export function xatMainRun(t0: unknown, cfg: unknown): unknown {
  const workerP = al_bool((!((cfg.get("worker") ?? null) === null)));
  if ((!al_truthy(workerP))) {
    print(("=== Alien Pure-Lisp Zero-Python Self-Test Suite (compiler=" + (cfg.get("compiler") ?? null) + ") ==="));
    xatPreflight();
  }
  if ((!((cfg.get("bad-arg") ?? null) === null))) {
    print(("usage error: " + (cfg.get("bad-arg") ?? null)));
    print(xatUsageLine());
    return 2n;
  } else {
    const tdRes = xatMktempDir((cfg.get("work-dir") ?? null));
    if ((head(tdRes) === null)) {
      print(("[FAIL] " + tail(tdRes)));
      return 1n;
    } else {
      const td = tail(tdRes);
      if ((((cfg.get("only") ?? null) < 0n) &&
        ((cfg.get("phases") ?? null) === null) &&
        (!al_truthy(workerP)) &&
        (!(al_truthy((cfg.get("darwin") ?? null)))) &&
        ((cfg.get("jobs") ?? null) > 1n))) {
        return xatCleanupAndFinishCfg(cfg, td, t0, xatRunParallelPhases(cfg, td));
      } else {
        return xatCleanupAndFinishCfg(cfg, td, t0, xatRunPhaseList(xatSelectedPhases(cfg), cfg, td, "", 0n, null, 0n, 0n));
      }
    }
  }
}

/** Recursive macro helper chaining sequential phase calls and short-circuiting to cleanup on first error. */
// macro
export function xatRunPhasesStep(td: unknown, t0: unknown, ...steps: readonly unknown[]): unknown {
  if ((steps === null)) {
    return [sym("xat-cleanup-and-finish"), td, t0, null];
  } else {
    const st = head(steps);
    if ((pairp(st) && al_eq(head(st), sym("bind")))) {
      return [sym("bind"), nth(1n, st), nth(2n, st), [sym("if"), [sym("not"), [sym("null"), head(nth(1n, st))]], [sym("xat-cleanup-and-finish"), td, t0, head(nth(1n, st))], [sym("xat-run-phases-step"), td, t0, ...tail(steps)]]];
    } else {
      return [sym("let"), [[sym("err#"), st]], [sym("if"), [sym("not"), [sym("null"), sym("err#")]], [sym("xat-cleanup-and-finish"), td, t0, sym("err#")], [sym("xat-run-phases-step"), td, t0, ...tail(steps)]]];
    }
  }
}

/** Macro wrapper sequencing phase steps with shared `td`/`t0` and early exit on failure. */
// macro
export function xatRunPhases(td: unknown, t0: unknown, ...steps: readonly unknown[]): unknown {
  return [sym("let"), [[sym("td#"), td], [sym("t0#"), t0]], [sym("xat-run-phases-step"), sym("td#"), sym("t0#"), ...steps]];
}

/** Find the executable directory via Linux procfs, else argv/PATH and bounded BSD readlink resolution. */
/** @caps (!io !exec) */
export function xatSelfDir(): unknown {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      ("xat_path=$PATH; PATH=/usr/bin:/bin; p=$(readlink \"/proc/$PPID/exe\" 2>/dev/null); xat_proc=$p; " + "if [ -z \"$p\" ]; then p=$1; case $p in */*) ;; *) p=$(PATH=$xat_path command -v \"$p\") || exit 1 ;; esac; fi; case $p in /*) ;; *) p=$PWD/$p ;; esac; " + "i=0; while [ -L \"$p\" ]; do [ \"$i\" -lt 40 ] || exit 1; q=$(readlink \"$p\") || exit 1; case $q in /*) p=$q ;; *) p=${p%/*}/$q ;; esac; i=$((i+1)); done; " + "[ -n \"$xat_proc\" ] || { [ -f \"$p\" ] && [ -x \"$p\" ] || exit 1; }; CDPATH= cd -P \"${p%/*}/.\" && pwd -P"),
      "_",
      head(sysArgv())
    ],
    ""
  );
  const out = xatRstripNl(nth(1n, ex));
  if (((nth(0n, ex) === 0n) && (al_len(out) > 0n) && (al_at(out, 0n) === 47n))) {
    return out;
  } else {
    return "";
  }
}

/** <base>/<n>, or "" when base is unknown. */
export function xatJoinOrEmpty(base: unknown, n: unknown): unknown {
  if (al_equal(base, "")) {
    return "";
  } else {
    return xatPathJoin(base, n);
  }
}

/**
 * Replace a still-default relative path by its executable-relative twin when that exists.
 * kind: "tool" => <selfdir>/<basename>, "root" => <dirname selfdir>/<default>.
 */
/** @caps (!fs-ro) */
export function xatResolveDefault(cfg: unknown, key: unknown, dflt: unknown, cand: unknown): unknown {
  if ((al_equal((cfg.get(key) ?? null), dflt) &&
    (!(al_equal(cand, ""))) &&
    al_truthy(xatStatExists(cand)))) {
    return mapPut(cfg, key, cand);
  } else {
    return cfg;
  }
}

/** Resolve default tool and repo paths relative to the running executable when located inside an Alien checkout. */
/** @caps (!io !fs-ro !exec) */
export function xatResolveDefaults(cfg: unknown): unknown {
  const sd = xatSelfDir();
  const root0 = (al_equal(sd, "") ? "" : xatDirname(sd));
  const root = (
    ((!(al_equal(root0, ""))) &&
      al_truthy(xatStatExists(xatPathJoin(root0, "src/xa_ir_asm.aln"))) &&
      al_truthy(xatStatExists(xatPathJoin(root0, "tests/regress/README"))))
      ? root0
      : ""
  );
  const c = xatResolveDefault(cfg, "compiler", "build/alien-compiler", xatJoinOrEmpty(sd, "alien-compiler"));
  const c_2 = xatResolveDefault(c, "eval", "build/alien-eval", xatJoinOrEmpty(sd, "alien-eval"));
  const c_3 = xatResolveDefault(c_2, "linker", "build/alien-link", xatJoinOrEmpty(sd, "alien-link"));
  const c_4 = xatResolveDefault(c_3, "cli", "build/alien", xatJoinOrEmpty(sd, "alien"));
  const c_5 = xatResolveDefault(c_4, "dir", "src", xatJoinOrEmpty(root, "src"));
  const c_6 = xatResolveDefault(c_5, "regress-dir", "tests/regress", xatJoinOrEmpty(root, "tests/regress"));
  return c_6;
}

/** Phase 6 needs a 16..256 byte ALIEN_NODE_COOKIE: fail with a clear hint instead of a LispError. */
/** @caps !exec */
export function xatCookieOk(): unknown {
  return al_bool((head(sysExec(["/bin/sh", "-c", "n=${#ALIEN_NODE_COOKIE}; [ \"$n\" -ge 16 ] && [ \"$n\" -le 256 ]"], "")) === 0n));
}

/** Check whether Phase 6 (which requires `ALIEN_NODE_COOKIE`) is included in the selected phases. */
export function xatSelectedHas6(cfg: unknown): unknown {
  return xatIntInList(6n, xatSelectedPhases(cfg));
}

/** Exported standalone `alien-test` CLI entrypoint parsing args, checking `ALIEN_NODE_COOKIE`, and launching the suite. */
/** @caps (!io !fs !net !exec !actors !try) */
export function xaCliMain(): unknown {
  const t0 = sysTimeNs();
  const cfg0 = xatParseArgs(tail(sysArgv()));
  const cfg = (
    ((cfg0.get("bad-arg") ?? null) === null)
      ? mapPut(xatResolveDefaults(cfg0), "darwin", al_equal(head(tail(sysExec(["uname", "-sm"], ""))), "Darwin arm64\n"))
      : cfg0
  );
  if ((!((cfg.get("bad-arg") ?? null) === null))) {
    print(("usage error: " + (cfg.get("bad-arg") ?? null)));
    print(xatUsageLine());
    return 2n;
  } else if ((!((cfg.get("help") ?? null) === null))) {
    print(xatUsageLine());
    return 0n;
  } else if (((!(al_truthy((cfg.get("darwin") ?? null)))) &&
    ((cfg.get("worker") ?? null) === null) &&
    al_truthy(xatSelectedHas6(cfg)) &&
    (!al_truthy(xatCookieOk())))) {
    print("[FAIL] Phase 6 (actors/TCP) requires ALIEN_NODE_COOKIE (16..256 bytes) in the environment; it is unset or the wrong length.");
    print("  Example: ALIEN_NODE_COOKIE=$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \\n') build/alien-test ...   (make and build/alien-runner set this automatically; or skip with --phases excluding 6)");
    return 2n;
  } else {
    return xatMainRun(t0, cfg);
  }
}

