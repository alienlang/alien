// [Alien pure view (js) | 26 fns, 0 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * alien-lean only: a measured cycle through a dispatcher becomes a fuel-indexed `mutual` block, from which no
 * contract theorem is extracted (fail closed), so the cycle never yields an unproved claim.
 */
// local
function xalStT21ExtraBad() {
  return [
    [
      "t21_dyn_rec_measured",
      ("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))" + " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))" + " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))" + " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
      "cannot extract contract for walk"
    ],
    [
      "t21_rf_bad_cond_capture",
      "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
      "cannot extract contract for f"
    ],
    [
      "t21_rf_bad_cond_let_capture",
      "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
      "cannot extract contract for f"
    ],
    [
      "t21_rf_bad_alias_cond_capture",
      "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
      "cannot extract contract for f"
    ],
    [
      "t21_rf_bad_callhead_not",
      "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
      "purity violation in defun f: disallowed or unmodeled op (x ...)"
    ],
    [
      "t21_rf_bad_callhead_fn",
      "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
      "purity violation in defun h: disallowed or unmodeled op (x ...)"
    ],
    [
      "t21_rf_bad_rp_callhead",
      "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
      "purity violation in defun h: disallowed or unmodeled op (__xa_rf0 ...)"
    ]
  ];
}

/** Extract one corpus program (sliced to `roots` when non-nil): `(vec ok lean-text-or-error)`. */
// local
/** @param {string} src @param {string} mod */
function xalStT21Extract(src, mod, usePre, roots) {
  const p = xalParseLisp(src);
  if ((head(p) === null)) {
    return [null, tail(p)];
  } else {
    const [ok, c, _dc, _lc] = xalTranslateProgramRoots(tail(p), mod, usePre, roots);
    return [ok, c];
  }
}

/**
 * alien-lean only: a pack site inside a parameter refinement of a function outside `--roots` still joins the
 * closed set (the walk covers parameter predicates), so the sliced extraction keeps the variant and refutes the claim.
 */
// local
function xalStT21ExtraRefuted() {
  return [
    [
      "t21_neg_dyn_param_pred_pack_roots",
      ("(trait (Get a) (get-val ((x a)) -> i64)) (struct One (v i64)) (struct Two (v i64))" + " (impl (Get One) (def get-val ((x One)) -> i64 1)) (impl (Get Two) (def get-val ((x Two)) -> i64 2))" + " (def run ((d (dyn Get))) -> (i64 (= result 1)) (get-val d))" + " (def sneaky ((x i64 (> (run (pack-dyn Get (make-Two 0))) 0))) -> i64 x)"),
      "run_spec",
      "¬ (run_typed (XaDynGet.__xa_dync_get__two (Two.mk 0)) = 1)",
      ["run"]
    ]
  ];
}

/** Every fail-closed case is rejected at extraction with its diagnostic: `(cons ok count-or-detail)`. */
// local
/** @param {bigint} n */
function xalStT21ChkBad(cases, n) {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const c = head(cases);
    const r = xalStT21Extract(al_at(c, 1n), "T21Bad", null, null);
    if (al_truthy(al_at(r, 0n))) {
      return cons(null, ("accepted fail-closed case " + al_at(c, 0n)));
    } else if ((!(al_truthy(xalStrContainsP(al_at(r, 1n), al_at(c, 2n)))))) {
      return cons(
        null,
        (al_at(c, 0n) + ": wrong diagnostic (" + al_at(r, 1n) + ") expected (" + al_at(c, 2n) + ")")
      );
    } else {
      return xalStT21ChkBad(tail(cases), al_wrap((n + 1n)));
    }
  }
}

/** 1-based line number of a byte offset. */
// local
/** @param {string} s @param {bigint} off @param {bigint} i @param {bigint} n @returns {bigint} */
function xalStT21LineOf(s, off, i, n) {
  if ((i >= off)) {
    return n;
  } else if ((al_at(s, i) === 10n)) {
    return xalStT21LineOf(s, off, al_wrap((i + 1n)), al_wrap((n + 1n)));
  } else {
    return xalStT21LineOf(s, off, al_wrap((i + 1n)), n);
  }
}

/**
 * Byte span `(cons start end)` of a contract theorem block: from its `set_option ... in` prefix (when present) to
 * the end of its `#print axioms` line; nil when absent.
 */
// local
/** @param {string} s @param {string} spec */
function xalStT21Block(s, spec) {
  const i = stringFind(s, ("theorem " + spec + " "), 0n);
  const pfx = "set_option linter.unusedSimpArgs false in\n";
  const j = ((i < 0n) ? -1n : stringFind(s, ("#print axioms " + spec + "\n"), i));
  if (((i < 0n) || (j < 0n))) {
    return null;
  } else if (((i >= al_len(pfx)) && al_equal(al_sub(s, al_wrap((i - al_len(pfx))), i), pfx))) {
    return cons(al_wrap((i - al_len(pfx))), al_wrap((j + al_len(("#print axioms " + spec + "\n")))));
  } else {
    return cons(i, al_wrap((j + al_len(("#print axioms " + spec + "\n")))));
  }
}

/** Offset of the last `\nend ` (the namespace close), or -1. */
// local
/** @param {string} s @param {bigint} from @param {bigint} last @returns {bigint} */
function xalStT21LastEnd(s, from, last) {
  const k = stringFind(s, "\nend ", from);
  if ((k < 0n)) {
    return last;
  } else {
    return xalStT21LastEnd(s, al_wrap((k + 1n)), k);
  }
}

/**
 * Companion witness file: the negative's own extraction with its failing theorem removed and the claim's negation
 * on a concrete packed value proved by `decide`, with its axiom audit.
 */
// local
/** @param {string} s @param {string} spec @param {string} wname @param {string} prop */
function xalStT21Witness(s, spec, wname, prop) {
  const b = xalStT21Block(s, spec);
  if ((b === null)) {
    return null;
  } else {
    const s2 = (al_sub(s, 0n, head(b)) + al_sub(s, tail(b), al_len(s)));
    const k = xalStT21LastEnd(s2, 0n, -1n);
    if ((k < 0n)) {
      return null;
    } else {
      return (al_sub(s2, 0n, al_wrap((k + 1n))) + "theorem " + wname + " : " + prop + " := by decide\n#print axioms " + wname + "\n\n" + al_sub(s2, al_wrap((k + 1n)), al_len(s2)));
    }
  }
}

/** Lean error line numbers `<file>:<L>:<C>: error` in a combined output. */
// local
/** @param {string} out @param {bigint} from */
function xalStT21ErrLines(out, from, acc) {
  const k = stringFind(out, ": error", from);
  if ((k < 0n)) {
    return acc;
  } else {
    return xalStT21ErrLines(out, al_wrap((k + 7n)), cons(xalStT21ErrLine(out, k), acc));
  }
}

/** Parse the `<L>` of the `:<L>:<C>: error` ending at `k` (or -1). */
// local
/** @param {string} out @param {bigint} k @returns {bigint} */
function xalStT21ErrLine(out, k) {
  const c1 = xalStT21BackColon(out, al_wrap((k - 1n)));
  const c0 = ((c1 < 0n) ? -1n : xalStT21BackColon(out, al_wrap((c1 - 1n))));
  if ((c0 < 0n)) {
    return -1n;
  } else {
    return xalStT21Uint(out, al_wrap((c0 + 1n)), c1, 0n);
  }
}

/** Nearest `:` at or before `i` (stopping at a newline), or -1. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function xalStT21BackColon(s, i) {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === 58n)) {
    return i;
  } else if ((al_at(s, i) === 10n)) {
    return -1n;
  } else {
    return xalStT21BackColon(s, al_wrap((i - 1n)));
  }
}

/** Decimal value of `s[i..j)`, or -1 when it is not all digits. */
// local
/** @param {string} s @param {bigint} i @param {bigint} j @param {bigint} acc @returns {bigint} */
function xalStT21Uint(s, i, j, acc) {
  if ((i >= j)) {
    if ((j > 0n)) {
      return acc;
    } else {
      return -1n;
    }
  } else if (((al_at(s, i) >= 48n) && (al_at(s, i) <= 57n))) {
    return xalStT21Uint(s, al_wrap((i + 1n)), j, al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n)))));
  } else {
    return -1n;
  }
}

/** True when a refuted run failed, every error lies inside the named theorem block, and at least one error exists. */
// local
/** @param {string} text @param {string} spec @param {bigint} rc @param {string} out @returns {boolean} */
function xalStT21NamedFailP(text, spec, rc, out) {
  const b = xalStT21Block(text, spec);
  const ls = xalStT21ErrLines(out, 0n, null);
  return (
    (!(rc === 0n))
      ? (
        (!(b === null))
          ? (
            (!(ls === null))
              ? xalStT21AllInP(ls, xalStT21LineOf(text, head(b), 0n, 1n), xalStT21LineOf(text, tail(b), 0n, 1n))
              : null
          )
          : null
      )
      : null
  );
}

/** Every line number lies in `[lo, hi]`. */
// local
/** @param {bigint} lo @param {bigint} hi @returns {boolean} */
function xalStT21AllInP(ls, lo, hi) {
  if ((ls === null)) {
    return true;
  } else if (((head(ls) >= lo) && (head(ls) <= hi))) {
    return xalStT21AllInP(tail(ls), lo, hi);
  } else {
    return null;
  }
}

/** Only the standard axioms (`propext`, `Classical.choice`, `Quot.sound`) appear in `#print axioms` reports. */
// local
/** @param {string} out @param {bigint} from @returns {boolean} */
function xalStT21StdAxiomsP(out, from) {
  const k = stringFind(out, "depends on axioms: [", from);
  if ((k < 0n)) {
    return true;
  } else {
    const e = stringFind(out, "]", k);
    return (
      (e > k)
        ? (
          al_truthy(xalStT21AxListOkP(al_sub(out, al_wrap((k + 20n)), e), 0n))
            ? xalStT21StdAxiomsP(out, e)
            : null
        )
        : null
    );
  }
}

/** Each comma-separated axiom (whitespace ignored) is standard. */
// local
/** @param {string} s @param {bigint} i @returns {boolean} */
function xalStT21AxListOkP(s, i) {
  const c = stringFind(s, ",", i);
  const e = ((c < 0n) ? al_len(s) : c);
  const nm = xalStT21Trim(al_sub(s, i, e));
  return (
    (al_equal(nm, "propext") || al_equal(nm, "Classical.choice") || al_equal(nm, "Quot.sound"))
      ? ((c < 0n) ? true : xalStT21AxListOkP(s, al_wrap((c + 1n))))
      : null
  );
}

/** Strip spaces, tabs, CR and LF from both ends. */
// local
/** @param {string} s @returns {string} */
function xalStT21Trim(s) {
  const n = al_len(s);
  if ((n === 0n)) {
    return s;
  } else if (al_truthy(xalStT21WsP(al_at(s, 0n)))) {
    return xalStT21Trim(al_sub(s, 1n, n));
  } else if (al_truthy(xalStT21WsP(al_at(s, al_wrap((n - 1n)))))) {
    return xalStT21Trim(al_sub(s, 0n, al_wrap((n - 1n))));
  } else {
    return s;
  }
}

/** Whitespace byte. */
// local
/** @param {bigint} c @returns {boolean} */
function xalStT21WsP(c) {
  return (
    al_bool((c === 32n)) ||
    (al_bool((c === 9n)) || (al_bool((c === 10n)) || al_bool((c === 13n))))
  );
}

/** Write extracted positives: `(cons ok (list (vec key path)...))` or `(cons nil detail)`. */
// local
/** @param {bigint} k @caps !fs */
function xalStT21PrepPos(cases, tmpDir, usePre, k, acc) {
  if ((cases === null)) {
    return cons(true, reverse(acc));
  } else {
    const c = head(cases);
    const r = xalStT21Extract(al_at(c, 1n), ("T21Pos" + al_str(k)), usePre, null);
    if ((!(al_truthy(al_at(r, 0n))))) {
      return cons(null, (al_at(c, 0n) + " failed to extract: " + al_at(r, 1n)));
    } else {
      const f = (tmpDir + "/t21_pos_" + al_str(k) + ".lean");
      writeFile(f, al_at(r, 1n));
      return xalStT21PrepPos(tail(cases), tmpDir, usePre, al_wrap((k + 1n)), cons([("t21_pos_" + al_str(k)), f], acc));
    }
  }
}

/** Write extracted negatives and their witnesses: entries `(vec key path text spec wkey wpath name)`. */
// local
/** @param {bigint} k @caps !fs */
function xalStT21PrepNeg(cases, tmpDir, usePre, k, acc) {
  if ((cases === null)) {
    return cons(true, reverse(acc));
  } else {
    const c = head(cases);
    const r = xalStT21Extract(al_at(c, 1n), ("T21Neg" + al_str(k)), usePre, ((al_len(c) > 4n) ? al_at(c, 4n) : null));
    if ((!(al_truthy(al_at(r, 0n))))) {
      return cons(null, (al_at(c, 0n) + " failed to extract: " + al_at(r, 1n)));
    } else {
      const key = ("t21_neg_" + al_str(k));
      const f = (tmpDir + "/" + key + ".lean");
      const wtext = (
        (al_at(c, 3n) === null)
          ? null
          : xalStT21Witness(al_at(r, 1n), al_at(c, 2n), (al_at(c, 0n) + "_witness"), al_at(c, 3n))
      );
      const wf = (tmpDir + "/" + key + "_wit.lean");
      if (((!(al_at(c, 3n) === null)) && (wtext === null))) {
        return cons(null, (al_at(c, 0n) + ": theorem " + al_at(c, 2n) + " not found in the extraction"));
      } else {
        writeFile(f, al_at(r, 1n));
        if ((wtext === null)) {
          null;
        } else {
          writeFile(wf, wtext);
        }
        return xalStT21PrepNeg(tail(cases), tmpDir, usePre, al_wrap((k + 1n)), cons(
          [key, f, al_at(r, 1n), al_at(c, 2n), ((wtext === null) ? null : (key + "_wit")), wf, al_at(c, 0n)],
          acc
        ));
      }
    }
  }
}

/** Lean jobs `(list key path)` of positives, negatives and witnesses. */
// local
function xalStT21Jobs(pos, neg, acc) {
  if ((!(pos === null))) {
    return xalStT21Jobs(tail(pos), neg, cons([al_at(head(pos), 0n), al_at(head(pos), 1n)], acc));
  } else if ((!(neg === null))) {
    const n = head(neg);
    return xalStT21Jobs(null, tail(neg), (() => {
      const a1 = cons([al_at(n, 0n), al_at(n, 1n)], acc);
      if ((al_at(n, 4n) === null)) {
        return a1;
      } else {
        return cons([al_at(n, 4n), al_at(n, 5n)], a1);
      }
    })());
  } else {
    return reverse(acc);
  }
}

/** Prepare the Wave-T21 suite: fail-closed extraction checks, then the live Lean jobs. */
/** @caps !fs */
function xalStPrepT21(leanBin, tmpDir, usePre) {
  const br = xalStT21ChkBad(xat21App(xat21StBad(), xalStT21ExtraBad()), 0n);
  if ((head(br) === null)) {
    return [sym("done"), null, ("T21 fail-closed extraction failed: " + tail(br))];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const pr = xalStT21PrepPos(xat21StGood(), tmpDir, usePre, 0n, null);
    const nr = xalStT21PrepNeg(xat21App(xat21StRefuted(), xalStT21ExtraRefuted()), tmpDir, usePre, 0n, null);
    if ((head(pr) === null)) {
      return [sym("done"), null, ("T21 positive: " + tail(pr))];
    } else if ((head(nr) === null)) {
      return [sym("done"), null, ("T21 negative: " + tail(nr))];
    } else {
      return [sym("run"), xalStT21Jobs(tail(pr), tail(nr), null), [tail(pr), tail(nr), tail(br)]];
    }
  }
}

/** A clean run: exit 0, no sorry / sorryAx, no warnings, standard axioms only. */
// local
/** @returns {boolean} */
function xalStT21CleanP(e) {
  return (
    (nth(0n, e) === 0n)
      ? (
        al_truthy(xalStNoSorryAxP(nth(1n, e), nth(2n, e)))
          ? (
            al_truthy(xalStNoWarnP(nth(1n, e), nth(2n, e)))
              ? xalStT21StdAxiomsP((nth(1n, e) + "\n" + nth(2n, e)), 0n)
              : null
          )
          : null
      )
      : null
  );
}

/** Check positives: the first failing key, or nil. */
// local
/** @caps !exec */
function xalStT21FinPos(pos, leanBin, tmpDir, resMap, usePre) {
  if ((pos === null)) {
    return null;
  } else if (al_truthy(xalStT21CleanP(xalStGetLeanRes(leanBin, tmpDir, resMap, al_at(head(pos), 0n), al_at(head(pos), 1n), usePre)))) {
    return xalStT21FinPos(tail(pos), leanBin, tmpDir, resMap, usePre);
  } else {
    return al_at(head(pos), 0n);
  }
}

/** Check negatives and witnesses: `(vec first-failure refuted witnesses)`. */
// local
/** @param {bigint} nr @param {bigint} nw @caps !exec */
function xalStT21FinNeg(neg, leanBin, tmpDir, resMap, usePre, nr, nw) {
  if ((neg === null)) {
    return [null, nr, nw];
  } else {
    const n = head(neg);
    const e = xalStGetLeanRes(leanBin, tmpDir, resMap, al_at(n, 0n), al_at(n, 1n), usePre);
    const ok = xalStT21NamedFailP(al_at(n, 2n), al_at(n, 3n), nth(0n, e), (nth(1n, e) + "\n" + nth(2n, e)));
    const w = (
      (al_at(n, 4n) === null)
        ? null
        : xalStGetLeanRes(leanBin, tmpDir, resMap, al_at(n, 4n), al_at(n, 5n), usePre)
    );
    const wok = ((w === null) ? true : xalStT21CleanP(w));
    if ((!al_truthy(ok))) {
      return [
        (al_at(n, 6n) + " was not refuted at " + al_at(n, 3n) + " (rc " + al_str(nth(0n, e)) + ")"),
        nr,
        nw
      ];
    } else if ((!al_truthy(wok))) {
      return [(al_at(n, 6n) + " witness failed: " + nth(2n, w) + nth(1n, w)), nr, nw];
    } else {
      return xalStT21FinNeg(tail(neg), leanBin, tmpDir, resMap, usePre, al_wrap((nr + 1n)), ((w === null) ? nw : al_wrap((nw + 1n))));
    }
  }
}

/** Report the Wave-T21 live Lean 4 suite. */
/** @caps (!io !exec) */
function xalStFinishT21(leanBin, tmpDir, prep, resMap, usePre) {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("t21d-dyn-refines-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("t21d-dyn-refines-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const pf = xalStT21FinPos(al_at(st, 0n), leanBin, tmpDir, resMap, usePre);
    const nf = xalStT21FinNeg(al_at(st, 1n), leanBin, tmpDir, resMap, usePre, 0n, 0n);
    const pass = (al_bool((pf === null)) && al_bool((al_at(nf, 0n) === null)));
    return xalStReport(
      "t21d-dyn-refines-lean4",
      pass,
      (al_truthy(pass) ? ("exit=0 sorry=0 sorryAx=0 warnings=0 std_axioms=t positive_files=" + al_str(xalProperListLen(al_at(st, 0n))) + " kernel_refuted=" + al_str(al_at(nf, 1n)) + "/" + al_str(xalProperListLen(al_at(st, 1n))) + " decide_witnesses=" + al_str(al_at(nf, 2n)) + " extract_rejected=" + al_str(al_at(st, 2n))) : ((pf === null) ? al_at(nf, 0n) : ("positive failed: " + pf)))
    );
  }
}

