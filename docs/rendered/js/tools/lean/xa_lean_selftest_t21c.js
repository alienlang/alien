// [Alien pure view (js) | 9 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Positive Pillar C program exercising linear lengths and all six builtins across modelled families. */
// local
/** @returns {string} */
function xalStT21cPosSrc() {
  return ("(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" + "  (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432))\n" + "  (vec-append a b))\n" + "(def join-lit () -> (i64-vec 9)\n" + "  (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))\n" + "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N))\n" + "  (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724))\n" + "  (vec-append a b))\n" + "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N))\n" + "  (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456))\n" + "  (vec-append a b))\n" + "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n" + "  (requires (<= (+ (vec-len a) (vec-len b)) 33554432))\n" + "  (vec-append a b))\n" + "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1))\n" + "  (requires (< (i64-vec-len v) 33554432))\n" + "  (vec-push v x))\n" + "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1))\n" + "  (requires (< (i64-vec-len v) 33554432))\n" + "  (vec-push v 9223372036854775807))\n" + "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1))\n" + "  (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807)))\n" + "  (vec-push v x))\n" + "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1))\n" + "  (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647)))\n" + "  (vec-push v x))\n" + "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1))\n" + "  (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255)))\n" + "  (vec-push v x))\n" + "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec\n" + "  (requires (< (f32-vec-len v) 134217724))\n" + "  (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1)))\n" + "  (vec-push v x))\n" + "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64\n" + "  (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v))))\n" + "  (ensures (= result (- hi lo)))\n" + "  (i64-vec-len (vec-sub v lo hi)))\n" + "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64\n" + "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n" + "  (ensures (= result k))\n" + "  (i64-vec-len (vec-take v k)))\n" + "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64\n" + "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n" + "  (ensures (= result (- (i64-vec-len v) k)))\n" + "  (i64-vec-len (vec-drop v k)))\n" + "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1))\n" + "  (vec-tail v))\n" + "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N)\n" + "  (requires (< (i64-vec-len v) 33554432))\n" + "  (vec-tail (vec-push v x)))\n" + "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N)\n" + "  (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v))))\n" + "  (vec-append (vec-take v k) (vec-drop v k)))\n" + "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N)\n" + "  (vec-tail a))\n" + "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N)\n" + "  (requires (< (i64-vec-len a) 33554432))\n" + "  (vec-push a 0))\n" + "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64\n" + "  (ensures (= result (* 2 (i64-vec-len a))))\n" + "  (i64-vec-len b))\n" + "(def c5 ((a (i64-vec (+ 2 3)))) -> i64\n" + "  (ensures (= result 5))\n" + "  (i64-vec-len a))\n" + "(def (push-append-sub M N) ((a (i64-vec M)) (b (i64-vec N)) (x (i64 p (and (>= p 0) (<= p 10))))) -> (i64-vec (+ M N))\n" + "  (requires (and (<= (i64-vec-len a) 1000) (<= (i64-vec-len b) 1000)))\n" + "  (let ((j (vec-push (vec-append a b) x)))\n" + "    (vec-sub j 0 (+ (i64-vec-len a) (i64-vec-len b)))))\n");
}

/** Extraction-time fail-closed rejections (C10, C1/C2/C7/C8, nested/union lengths, family/element mismatches). */
// local
/** @returns {readonly [string, string][]} */
function xalStT21cExtractNegs() {
  return [
    cons(
      "(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))",
      "Unmodelled length obligation"
    ),
    cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
    cons(
      "(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
      "Unmodelled length obligation"
    ),
    cons(
      "(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
      "float-lane anchor"
    ),
    cons(
      "(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))",
      "Unmodelled length obligation"
    ),
    cons(
      "(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))",
      "Unmodelled length obligation"
    ),
    cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
    cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
    cons(
      "(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))",
      "Unmodelled length obligation"
    ),
    cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
    cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
    cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
    cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
    cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator"),
    cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "top level"),
    cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "top level"),
    cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "top level"),
    cons(
      "(def (let-lin-bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec M) (let (((j (i64-vec (+ M N))) a)) j))",
      "malformed or duplicate let bindings"
    ),
    cons(
      "(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))",
      "family mismatch"
    ),
    cons("(def bad ((v f32-vec)) -> f32-vec (vec-push v \"bad\"))", "element type mismatch")
  ];
}

/** Kernel-refuted Pillar C negatives: pair of (Alien source . expected checked Lean call substring). */
// local
/** @returns {readonly [string, string][]} */
function xalStT21cKernelNegs() {
  return [
    cons(
      "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))",
      "aVecAppendChecked 33554432"
    ),
    cons(
      "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))",
      "aVecAppendChecked 33554432"
    ),
    cons(
      "(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))",
      "aVecPushChecked 33554432"
    ),
    cons(
      "(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
      "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"
    ),
    cons(
      "(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))",
      "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"
    ),
    cons(
      "(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))",
      "aVecPushIntChecked 134217724 (-2147483648) 2147483647"
    ),
    cons(
      "(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))",
      "aVecPushIntChecked 268435456 0 255"
    ),
    cons(
      "(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (i64-vec-len (vec-sub v lo hi)))",
      "aVecSubChecked"
    ),
    cons(
      "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))",
      "aVecTakeChecked"
    ),
    cons(
      "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))",
      "aVecDropChecked"
    ),
    cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "aVecTailChecked"),
    cons(
      "(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))",
      "theorem bad_spec"
    )
  ];
}

/** Verify every extraction-time negative fails with its intended diagnostic substring. */
// local
/** @param {readonly [string, string][]} cases @param {bigint} n @returns {[boolean, unknown]} */
function xalStT21cChkNegs(cases, n) {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const c = head(cases);
    const pr = xalParseLisp(head(c));
    if ((head(pr) === null)) {
      return cons(null, ("parse failed unexpectedly: " + head(c)));
    } else {
      const [ok, msg, _dc, _lc] = xalTranslateProgramOpts(tail(pr), "T21cNeg", null);
      if (al_truthy(ok)) {
        return cons(null, ("unexpectedly extracted: " + head(c)));
      } else if ((!(al_truthy(xalStrContainsP(msg, tail(c)))))) {
        return cons(null, ("wrong diagnostic '" + msg + "' (expected '" + tail(c) + "') in: " + head(c)));
      } else {
        return xalStT21cChkNegs(tail(cases), al_wrap((n + 1n)));
      }
    }
  }
}

/** Verify every kernel-negative extracts cleanly with 0 sorry and contains its intended Lean obligation. */
// local
/** @param {readonly [string, string][]} cases @param {boolean} usePre @param {bigint} n @returns {[boolean, unknown]} */
function xalStT21cChkKnegs(cases, usePre, n) {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const c = head(cases);
    const pr = xalParseLisp(head(c));
    if ((head(pr) === null)) {
      return cons(null, ("kneg parse failed: " + head(c)));
    } else {
      const [ok, code, _dc, _lc] = xalTranslateProgramOpts(tail(pr), "T21cKNeg", usePre);
      if ((ok === null)) {
        return cons(null, ("kneg failed to extract: " + code + " in: " + head(c)));
      } else if (al_truthy(xalStrContainsP(code, "sorry"))) {
        return cons(null, ("kneg emitted sorry in: " + head(c)));
      } else if ((!(al_truthy(xalStrContainsP(code, tail(c)))))) {
        return cons(null, ("kneg missing intended obligation '" + tail(c) + "' in: " + head(c)));
      } else {
        return xalStT21cChkKnegs(tail(cases), usePre, al_wrap((n + 1n)));
      }
    }
  }
}

/** Confirm the positive Lean extraction contains every expected theorem and checked operation with 0 sorry. */
// local
/** @param {string} code @returns {boolean} */
function xalStT21cPosModelOkP(code) {
  return (
    (!(al_truthy(xalStrContainsP(code, "sorry"))))
      ? (
        al_truthy(xalStrContainsP(code, "theorem join_i64_spec"))
          ? (
            al_truthy(xalStrContainsP(code, "theorem join_i32_spec"))
              ? (
                al_truthy(xalStrContainsP(code, "theorem join_u8_spec"))
                  ? (
                    al_truthy(xalStrContainsP(code, "theorem join_vec_spec"))
                      ? (
                        al_truthy(xalStrContainsP(code, "theorem push_i64_spec"))
                          ? (
                            al_truthy(xalStrContainsP(code, "theorem push_i64_max_spec"))
                              ? (
                                al_truthy(xalStrContainsP(code, "theorem push_i64_int_spec"))
                                  ? (
                                    al_truthy(xalStrContainsP(code, "theorem push_i32_spec"))
                                      ? (
                                        al_truthy(xalStrContainsP(code, "theorem push_u8_spec"))
                                          ? (
                                            al_truthy(xalStrContainsP(code, "theorem push_f32_spec"))
                                              ? (
                                                al_truthy(xalStrContainsP(code, "theorem slice_v_spec"))
                                                  ? (
                                                    al_truthy(xalStrContainsP(code, "theorem take_v_spec"))
                                                      ? (
                                                        al_truthy(xalStrContainsP(code, "theorem drop_v_spec"))
                                                          ? (
                                                            al_truthy(xalStrContainsP(code, "theorem my_tail_spec"))
                                                              ? (
                                                                al_truthy(xalStrContainsP(code, "theorem push_tail_spec"))
                                                                  ? (
                                                                    al_truthy(xalStrContainsP(code, "theorem split_join_spec"))
                                                                      ? (
                                                                        al_truthy(xalStrContainsP(code, "theorem drop1_spec"))
                                                                          ? (
                                                                            al_truthy(xalStrContainsP(code, "theorem grow1_spec"))
                                                                              ? (
                                                                                al_truthy(xalStrContainsP(code, "theorem dbl_spec"))
                                                                                  ? (
                                                                                    al_truthy(xalStrContainsP(code, "theorem c5_spec"))
                                                                                      ? (
                                                                                        al_truthy(xalStrContainsP(code, "aVecAppendChecked"))
                                                                                          ? (
                                                                                            al_truthy(xalStrContainsP(code, "aVecPushChecked"))
                                                                                              ? (
                                                                                                al_truthy(xalStrContainsP(code, "aVecPushIntChecked"))
                                                                                                  ? (
                                                                                                    al_truthy(xalStrContainsP(code, "aVecSubChecked"))
                                                                                                      ? (
                                                                                                        al_truthy(xalStrContainsP(code, "aVecTakeChecked"))
                                                                                                          ? (
                                                                                                            al_truthy(xalStrContainsP(code, "aVecDropChecked"))
                                                                                                              ? xalStrContainsP(code, "aVecTailChecked")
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

/** Extract only source strings from (src . marker) kernel-negative pairs for live Lean batching. */
// local
/** @param {readonly [string, string][]} cases @param {readonly string[]} acc @returns {readonly string[]} */
function xalStT21cKnegSrcs(cases, acc) {
  if ((cases === null)) {
    return reverse(acc);
  } else {
    return xalStT21cKnegSrcs(tail(cases), cons(head(head(cases)), acc));
  }
}

/** Prepare Wave-T21 Pillar C Lean 4 jobs: extraction checks run always; kernel checks run when lean is installed. */
/** @caps !fs */
function xalStPrepT21c(leanBin, tmpDir, usePre) {
  const nr = xalStT21cChkNegs(xalStT21cExtractNegs(), 0n);
  const kn = xalStT21cKernelNegs();
  const kr = (al_truthy(head(nr)) ? xalStT21cChkKnegs(kn, usePre, 0n) : cons(true, 0n));
  const pr = (
    (al_truthy(head(nr)) && al_truthy(head(kr)))
      ? xalParseLisp(xalStT21cPosSrc())
      : cons(null, "")
  );
  if ((head(nr) === null)) {
    return [sym("done"), null, ("T21C negative extraction failed: " + tail(nr))];
  } else if ((head(kr) === null)) {
    return [sym("done"), null, ("T21C kernel-neg extraction failed: " + tail(kr))];
  } else if ((head(pr) === null)) {
    return [sym("done"), null, ("T21C positive parse failed: " + tail(pr))];
  } else {
    const [ok, code, dc, _lc] = xalTranslateProgramOpts(tail(pr), "T21cTest", usePre);
    if ((ok === null)) {
      return [sym("done"), null, ("T21C positive extraction failed: " + code)];
    } else if ((!al_truthy(xalStT21cPosModelOkP(code)))) {
      return [
        sym("done"),
        null,
        "T21C positive extraction missing expected theorem or checked op (or emitted sorry)"
      ];
    } else if ((leanBin === null)) {
      return [sym("skip")];
    } else {
      const p = (tmpDir + "/t21c_pos.lean");
      const thms = xalStCountOcc(code, "\ntheorem ", 0n, 0n);
      const nb = (() => {
        writeFile(p, code);
        return xalStPrepNegBatches(xalStT21cKnegSrcs(kn, null), tmpDir, "T21cNeg", 0n, null, null);
      })();
      return [sym("run"), cons(["t21c_pos", p], head(nb)), [p, dc, thms, tail(nr), tail(kr), tail(nb)]];
    }
  }
}

/** Verify live Lean 4.36.0 results for Wave-T21 Pillar C (0 sorry, 0 sorryAx, 0 warnings, all knegs refuted). */
/** @caps (!io !exec) */
function xalStFinishT21c(leanBin, tmpDir, prep, resMap, usePre) {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("t21c-linear-vecn-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("t21c-linear-vecn-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "t21c_pos", al_at(st, 0n), usePre);
    const okPos = (
      (nth(0n, ex) === 0n)
        ? (
          al_truthy(xalStNoSorryAxP(nth(1n, ex), nth(2n, ex)))
            ? xalStNoWarnP(nth(1n, ex), nth(2n, ex))
            : null
        )
        : null
    );
    const okNeg = xalStTaNegsRefutedP(leanBin, tmpDir, resMap, al_at(st, 5n), usePre);
    const ok = (al_truthy(okPos) ? okNeg : null);
    return xalStReport(
      "t21c-linear-vecn-lean4",
      ok,
      (
        al_truthy(ok)
          ? ("exit=0 sorry=0 sorryAx=0 warnings=0 defuns=" + al_str(al_at(st, 1n)) + " theorems=" + al_str(al_at(st, 2n)) + " extract_rejected=" + al_str(al_at(st, 3n)) + "/" + al_str(al_at(st, 3n)) + " kernel_refuted=" + al_str(al_at(st, 4n)) + "/" + al_str(al_at(st, 4n)))
          : ("exit=" + al_str(nth(0n, ex)) + " ok_pos=" + al_str(okPos) + " ok_neg=" + al_str(okNeg) + " out=" + nth(1n, ex) + " err=" + nth(2n, ex))
      )
    );
  }
}

