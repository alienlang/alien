// [Alien pure view (ts) | 5 fns, 0 structs | 4 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * alien-verify only: a measured cycle through a dispatcher is still a call-graph cycle, so the Gabow SCC (which
 * sees the dispatcher's edges to every packed impl) classifies it as mutual recursion and fails closed.
 */
// local
function xanStT21ExtraBad(): unknown {
  return [
    [
      "t21_dyn_rec_measured",
      ("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))" + " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))" + " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))" + " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
      "Verification error in walk: mutually recursive typed function is not supported"
    ],
    [
      "t21_rf_result_param_kind_test",
      "(def f ((result int (funcall (lambda ((q i64)) (> q 0)) result))) -> (i64 (= result 1)) 1) (def g () -> i64 (f 4611686018427387904))",
      "could not prove requires of f"
    ],
    [
      "t21_rf_bad_cond_capture",
      "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
      "Non-bool variable used as condition: x"
    ],
    [
      "t21_rf_bad_cond_let_capture",
      "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
      "could not prove ensures in f"
    ],
    [
      "t21_rf_bad_alias_cond_capture",
      "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
      "could not prove ensures in f"
    ],
    [
      "t21_rf_bad_callhead_not",
      "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
      "Hygiene violation in requires of f: cannot call local variable 'x' in call-head position"
    ],
    [
      "t21_rf_bad_callhead_fn",
      "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
      "Hygiene violation in requires of h: cannot call local variable 'x' in call-head position"
    ],
    [
      "t21_rf_bad_rp_callhead",
      "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
      "Hygiene violation in requires of h: cannot call local variable '__xa_rf0' in call-head position"
    ]
  ];
}

/** Run every positive; `(cons ok count-or-detail)`. */
// local
/** @caps (!try) */
function xanStT21AllGood(cases: unknown, n: bigint): unknown {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const r = xanVerifySource(al_at(head(cases), 1n));
    if (al_truthy(head(r))) {
      return xanStT21AllGood(tail(cases), al_wrap((n + 1n)));
    } else {
      return cons(null, (al_at(head(cases), 0n) + ": " + tail(r)));
    }
  }
}

/** Run every kernel negative: each must be rejected by a failed proof obligation, never accepted. */
// local
/** @caps (!try) */
function xanStT21AllRefuted(cases: unknown, n: bigint): unknown {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const r = xanVerifySource(al_at(head(cases), 1n));
    if (al_truthy(head(r))) {
      return cons(null, ("accepted false contract: " + al_at(head(cases), 0n)));
    } else if ((!(al_truthy(xanStrContainsP(tail(r), "could not prove"))))) {
      return cons(null, (al_at(head(cases), 0n) + " not refuted: " + tail(r)));
    } else {
      return xanStT21AllRefuted(tail(cases), al_wrap((n + 1n)));
    }
  }
}

/** Run every fail-closed negative and confirm its exact diagnostic. */
// local
/** @caps (!try) */
function xanStT21AllBad(cases: unknown, n: bigint): unknown {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const c = head(cases);
    const r = xanVerifySource(al_at(c, 1n));
    if (al_truthy(head(r))) {
      return cons(null, ("accepted: " + al_at(c, 0n)));
    } else if ((!(al_truthy(xanStrContainsP(tail(r), al_at(c, 2n)))))) {
      return cons(null, (al_at(c, 0n) + ": wrong reason (" + tail(r) + ") expected (" + al_at(c, 2n) + ")"));
    } else {
      return xanStT21AllBad(tail(cases), al_wrap((n + 1n)));
    }
  }
}

/** Wave-T21 self-test suite for alien-verify. */
/** @caps (!io !try) */
export function xanStT21DynRefines(): unknown {
  const gr = xanStT21AllGood(xat21StGood(), 0n);
  const nr = xanStT21AllRefuted(xat21StRefuted(), 0n);
  const br = xanStT21AllBad(xanAppendFast(xat21StBad(), xanStT21ExtraBad()), 0n);
  const ok = (al_truthy(head(gr)) ? (al_truthy(head(nr)) ? head(br) : null) : null);
  return xanStReport(
    "t21d-dyn-refines",
    ok,
    ((!al_truthy(head(gr))) ? ("positive suite failed: " + al_str(tail(gr))) : ((!al_truthy(head(nr))) ? ("kernel-negative suite failed: " + al_str(tail(nr))) : ((!al_truthy(head(br))) ? ("fail-closed suite failed: " + al_str(tail(br))) : ("positive=" + al_str(tail(gr)) + " refuted=" + al_str(tail(nr)) + "/" + al_str(tail(nr)) + " rejected=" + al_str(tail(br)) + "/" + al_str(tail(br))))))
  );
}

