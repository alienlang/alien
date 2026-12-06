// [Alien pure view (ts) | 10 fns, 0 structs | 4 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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

/** Shared Wave-T18D declarations used across positive and negative suites. */
// local
function xalStT18Prelude(): string {
  return ("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(type PrivPort (Port q (<= q 1023)))\n" + "(type NE (str s (> (string-length s) 0)))\n" + "(type PortList (list Port))\n" + "(type Config (record (:host NE) (:port Port) (:timeout :opt Port)))\n" + "(type Opn (record (:host str) (:port i64) &open))\n" + "(type OpnRef (record (:host NE) (:port Port) (:timeout :opt i64) &open))\n");
}

/** Positive Wave-T18D program: refined list/vec/pvec/map, refined records, and open records. */
// local
function xalStT18PosSrc(): string {
  return (xalStT18Prelude() + "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n" + "(def head-port ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 65535))) (car xs))\n" + "(def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs)))) (ensures (>= result 1)) (nth i xs))\n" + "(def head-or-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 80))\n" + "(def tail-ports ((xs (list Port))) -> (list Port) (cdr xs))\n" + "(def add-port ((p Port) (xs (list Port))) -> (list Port) (cons p xs))\n" + "(def mk-ports () -> (list Port) (list 80 443))\n" + "(def empty-ports () -> (list Port) nil)\n" + "(def rev-ports ((xs (list Port))) -> (list Port) (reverse xs))\n" + "(def cat-ports ((xs (list Port)) (ys (list Port))) -> (list Port) (append xs ys))\n" + "(def len-nonnull-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (if (> (len xs) 0) (car xs) 80))\n" + "(def call-first-port () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))\n" + "(def priv-head ((xs (list PrivPort))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 1023))) (car xs))\n" + "(def ne-head-len ((xs (list NE))) -> i64 (requires (not (null xs))) (ensures (>= result 1)) (string-length (car xs)))\n" + "(def alias-first-port ((xs PortList)) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n" + "(def vec-get-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 1)) (vec-ref v i))\n" + "(def vec-at-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len v)))) (ensures (>= result 1)) (at v i))\n" + "(def vec-getor-port ((v (vec Port)) (i i64)) -> i64 (ensures (>= result 1)) (vec-get-or v i 80))\n" + "(def vec-set-port ((v (vec Port)) (i i64) (p Port)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (vec-set v i p))\n" + "(def vec-put-lit ((v (vec Port)) (i i64)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (put v i 443))\n" + "(def mk-vec-ports () -> (vec Port) (vec 80 443))\n" + "(def vec-if-head ((v (vec Port))) -> i64 (ensures (>= result 1)) (if (> (vec-len v) 0) (vec-ref v 0) 80))\n" + "(def vec-set-from-list ((v (vec Port)) (xs (list Port))) -> (vec Port) (requires (and (> (vec-len v) 0) (not (null xs)))) (vec-set v 0 (car xs)))\n" + "(def id-pvec ((pv (pvec Port))) -> (pvec Port) pv)\n" + "(def call-pvec ((pv (pvec Port))) -> (pvec Port) (id-pvec pv))\n" + "(def map-get-port ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n" + "(def map-if-get ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (has m k) (get m k) 80))\n" + "(def map-getor-port ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 80))\n" + "(def map-put-port ((m (map str Port)) (k str) (p Port)) -> (map str Port) (put m k p))\n" + "(def map-del-port ((m (map str Port)) (k str)) -> (map str Port) (del m k))\n" + "(def mk-map-ports () -> (map str Port) (map \"http\" 80 \"https\" 443))\n" + "(def empty-map-ports () -> (map str Port) (make-map))\n" + "(def sym-map-get ((m (map sym Port)) (k sym)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n" + "(def cfg-port ((c Config)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (get c ':port))\n" + "(def cfg-host-len ((c Config)) -> i64 (ensures (>= result 1)) (string-length (get c ':host)))\n" + "(def cfg-tmo-if ((c Config)) -> i64 (ensures (>= result 1)) (if (has c ':timeout) (get c ':timeout) 80))\n" + "(def cfg-tmo-getor ((c Config)) -> i64 (ensures (>= result 1)) (get-or c ':timeout 80))\n" + "(def cfg-mk () -> Config (map ':host \"localhost\" ':port 80))\n" + "(def cfg-call-ok () -> i64 (ensures (>= result 1)) (cfg-port (map ':host \"h\" ':port 80)))\n" + "(def cfg-put-ok ((c Config)) -> Config (put c ':port 443))\n" + "(def cfg-put-var ((c Config) (p Port)) -> Config (put c ':port p))\n" + "(def cfg-del-tmo ((c Config)) -> Config (del c ':timeout))\n" + "(def cfg-roundtrip ((c Config)) -> i64 (ensures (= result 443)) (cfg-port (cfg-put-ok c)))\n" + "(def opn-get-port ((o Opn)) -> i64 (get o ':port))\n" + "(def opn-getor-port ((o Opn)) -> i64 (get-or o ':port 80))\n" + "(def opn-has-host ((o Opn)) -> bool (ensures (eq result t)) (has o ':host))\n" + "(def opn-put-port ((o Opn)) -> Opn (put o ':port 443))\n" + "(def opn-put-keeps-host ((o Opn)) -> str (ensures (equal result (get o ':host))) (get (put o ':port 443) ':host))\n" + "(def opn-extra-lit () -> Opn (map ':host \"h\" ':port 80 ':extra 99))\n" + "(def opnref-port ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port))\n" + "(def opnref-put-ok ((o OpnRef)) -> OpnRef (put o ':port 443))\n" + "(def opnref-opt-getor ((o OpnRef)) -> i64 (get-or o ':timeout 5000))\n" + "(def opnref-extra-lit () -> OpnRef (map ':host \"h\" ':port 80 ':extra 99))\n");
}

/** Appended positive theorems verifying open-record extra-key preservation and `aAllPvec` semantics. */
// local
function xalStT18ExtraPosThms(opnPred: string): string {
  return ("theorem t18_open_put_preserves_extra (o : AVal) (h : " + opnPred + " o = true) :\n" + "    aMapGet (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapGet o (AVal.sym \":extra\") := by\n" + "  grind [" + opnPred + ", aMapGet_put_sym_ne]\n" + "#print axioms t18_open_put_preserves_extra\n" + "theorem t18_open_put_preserves_extra_has (o : AVal) (h : " + opnPred + " o = true) :\n" + "    aMapHasB (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapHasB o (AVal.sym \":extra\") := by\n" + "  grind [" + opnPred + ", aMapHasB_put_sym_ne]\n" + "#print axioms t18_open_put_preserves_extra_has\n" + "theorem t18_pvec_ok : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n" + "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n" + "               AVal.vec (AVal.int 80 :: List.replicate 31 AVal.nil)]) = true := by decide\n" + "#print axioms t18_pvec_ok\n" + "theorem t18_pvec_bad_false : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n" + "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n" + "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = false := by decide\n" + "#print axioms t18_pvec_bad_false\n");
}

/** Direct Lean theorems appended to the extracted file that the Lean 4.36.0 kernel MUST refute. */
// local
function xalStT18DirectNegs(opnPred: string): readonly string[] {
  return [
    ("theorem t18_neg_open_extra_absent (o : AVal) (h : " + opnPred + " o = true) :\n" + "    aMapHasB o (AVal.sym \":extra\") = false := by\n" + "  grind [" + opnPred + "]\n"),
    ("theorem t18_neg_pvec_zero : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n" + "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n" + "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = true := by decide\n")
  ];
}

/** Wave-T18D programs that MUST fail closed at extraction (unmodelled shapes & forgery paths). */
// local
function xalStT18ExtractNegs(): readonly string[] {
  const pre = xalStT18Prelude();
  return [
    (pre + "(def f ((xs (list (list Port)))) -> i64 0)"),
    (pre + "(def f ((xs (vec (list Port)))) -> i64 0)"),
    (pre + "(def f ((xs (list (vec Port)))) -> i64 0)"),
    (pre + "(def f ((m (map str (list Port)))) -> i64 0)"),
    (pre + "(def f ((pv (pvec (vec Port)))) -> i64 0)"),
    (pre + "(def f ((m (map Port i64))) -> i64 0)"),
    (pre + "(def f ((xs (list (i64 p (> p 0))))) -> i64 0)"),
    (pre + "(struct S (xs (list Port))) (def f ((s S)) -> i64 0)"),
    (pre + "(data D (Mk (v (vec Port)))) (def f ((d D)) -> i64 0)"),
    (pre + "(def f ((c (record (:a (list Port))))) -> i64 0)"),
    (pre + "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"),
    (pre + "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (nth 0 xs))"),
    (pre + "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
    (pre + "(def f ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"),
    (pre + "(def f ((o Opn)) -> any (map-keys o))"),
    (pre + "(def f ((o Opn) (k sym)) -> any (get o k))"),
    (pre + "(def f ((o Opn)) -> any (get o ':undeclared))"),
    (pre + "(def f ((o Opn)) -> any (get-or o ':undeclared 0))"),
    (pre + "(def f ((o Opn)) -> bool (has o ':undeclared))"),
    (pre + "(def f ((o Opn)) -> Opn (put o ':undeclared 1))"),
    (pre + "(def f ((o Opn)) -> i64 (len o))"),
    (pre + "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (use-cfg (map ':host \"h\" ':port 0))"),
    (pre + "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 !io (use-cfg (map ':host \"h\" ':port 0)))"),
    (pre + "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def- unt (x) (use-cfg x))"),
    (pre + "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (law bad-l (x) (use-cfg x) 1)"),
    (pre + "(def bad ((x any)) -> i64 (let (((c Config) x)) (get c ':port)))"),
    (pre + "(def bad ((c Config)) -> any (get c ':port))"),
    (pre + "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (first-p (list 0))"),
    (pre + "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 !io (first-p (list 0)))"),
    (pre + "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def- unt (xs) (first-p xs))"),
    (pre + "(def v-id ((v (vec Port))) -> (vec Port) v) (def- tamper (v) (vec-set v 0 0))"),
    "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (list AnyInt) (list (Box-v b)))",
    "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (vec AnyInt) (vec (Box-v b)))",
    "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (map str AnyInt) (map \"k\" (Box-v b)))",
    "(type AnyStr (str s (>= (string-length s) 0))) (struct (Box a) (v a)) (def mk ((b (Box str))) -> (list AnyStr) (list (Box-v b)))",
    "(def f ((a i64-vec) (b i64-vec) (i i64)) -> i64 (if (and (>= i 0) (= (length a) (length b)) (< i (i64-vec-len a))) (i64-vec-ref b i) 0))",
    (pre + "(def mk () -> (? Config) (map ':host \"h\" ':port 0))"),
    (pre + "(def mk ((xs (list Config))) -> i64 0)"),
    (pre + "(def mk ((xs (vec Config))) -> i64 0)"),
    (pre + "(def mk ((m (map str Config))) -> i64 0)"),
    (pre + "(def mk () -> (or i64 Config) 0)"),
    (pre + "(struct WrapC (c Config)) (def f ((w WrapC)) -> i64 0)"),
    (pre + "(def bad-oob ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v 99 80))) 80))"),
    (pre + "(def bad-oob-neg ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v (- 0 99) 80))) 80))"),
    (pre + "(def bad-put-oob ((v (vec Port)) (i i64)) -> (vec Port) (put v i 80))"),
    "(type BigFx (int x (fx> x 0))) (def f ((xs (list BigFx))) -> int (requires (not (null xs))) (ensures (> result 0)) (car xs))",
    "(type BigSum (i64 x (fx> (+ x x) 0))) (def f ((xs (list BigSum))) -> i64 (requires (not (null xs))) (ensures (> result 0)) (car xs))",
    "(type BigFx (int x (fx> x 0))) (type RecFx (record (:x BigFx))) (def f ((r RecFx)) -> int (get r ':x))",
    "(def f ((x __xal_t18_ctr)) -> i64 0)"
  ];
}

/** Wave-T18D programs that MUST extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel. */
// local
function xalStT18KernelNegs(): readonly string[] {
  const pre = xalStT18Prelude();
  return [
    (pre + "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"),
    (pre + "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"\" ':port 80)))"),
    (pre + "(def bad-ret ((c Config)) -> Config (put c ':port 0))"),
    (pre + "(def bad-hi ((c Config)) -> Config (put c ':port 70000))"),
    (pre + "(def bad-tmo ((c Config)) -> Config (put c ':timeout 0))"),
    (pre + "(def bad-over ((c Config)) -> i64 (ensures (>= result 2)) (get c ':port))"),
    (pre + "(def bad-drop ((c Config)) -> i64 (ensures (>= result 1)) (let ((c2 (put c ':port 0))) (get c2 ':port)))"),
    (pre + "(def use-opn ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port)) (def bad () -> i64 (use-opn (map ':host \"h\" ':port 0 ':extra 1)))"),
    (pre + "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 (first-p (list 80 0)))"),
    (pre + "(def bad () -> (list Port) (list 0))"),
    (pre + "(def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"),
    (pre + "(def bad ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (>= result 2)) (car xs))"),
    (pre + "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"),
    (pre + "(def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (let ((v2 (vec-set v 0 0))) 1))"),
    (pre + "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (put v 0 0))"),
    (pre + "(def bad () -> (vec Port) (vec 80 0))"),
    (pre + "(def bad ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 2)) (vec-ref v i))"),
    (pre + "(def bad ((m (map str Port))) -> (map str Port) (put m \"a\" 0))"),
    (pre + "(def bad ((m (map str Port))) -> i64 (let ((m2 (put m \"a\" 0))) 1))"),
    (pre + "(def bad () -> (map str Port) (map \"a\" 0))"),
    (pre + "(def bad ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 2)) (get m k))")
  ];
}

/** Writes direct Lean negative theorems appended to `code`, returning `(cons jobs keys)`. */
// local
/** @caps !fs */
function xalStT18WriteDirectNegs(negs: unknown, code: string, tmpDir: string, i: bigint, jobs: unknown, keys: unknown): unknown {
  if ((negs === null)) {
    return cons(reverse(jobs), reverse(keys));
  } else {
    const key = ("t18_dneg_" + al_str(i));
    const p = (tmpDir + "/" + key + ".lean");
    writeFile(p, xalStT15Insert(code, "T18Test", head(negs)));
    return xalStT18WriteDirectNegs(tail(negs), code, tmpDir, al_wrap((i + 1n)), cons([key, p], jobs), cons(cons(key, p), keys));
  }
}

/** Checks that every direct Lean negative file fails with a genuine proof refutation. */
// local
/** @caps !exec */
function xalStT18DnegsRefutedP(leanBin: unknown, tmpDir: unknown, resMap: unknown, keys: unknown, usePre: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else {
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, head(head(keys)), tail(head(keys)), usePre);
    const out = (nth(1n, ex) + "\n" + nth(2n, ex));
    return (
      (!(nth(0n, ex) === 0n))
        ? (
          al_truthy(al_or(xalStErrKindsOk(out), () => xalStrContainsP(out, "`grind` failed")))
            ? xalStT18DnegsRefutedP(leanBin, tmpDir, resMap, tail(keys), usePre)
            : null
        )
        : null
    );
  }
}

/** Prepares the Wave-T18D suite: positive theorems, extraction-time rejections, and kernel negatives. */
/** @caps !fs */
export function xalStPrepT18(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  const negs = xalStT18ExtractNegs();
  const allRej = xalStAllRejectedP(negs);
  const pres = xalParseLisp(xalStT18PosSrc());
  if ((allRej === null)) {
    return [sym("done"), null, "T18 negative extraction case was not rejected"];
  } else if ((head(pres) === null)) {
    return [sym("done"), null, tail(pres)];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "T18Test", usePre);
    if ((ok === null)) {
      return [sym("done"), null, ("T18 positive suite failed to extract: " + leanCode)];
    } else {
      const forms = tail(pres);
      const opnPred = xalStT15PredName("opn", null, forms);
      const p = (tmpDir + "/t18_refine.lean");
      const full = xalStT15Insert(leanCode, "T18Test", xalStT18ExtraPosThms(opnPred));
      const thms = xalStCountOcc(full, "\ntheorem ", 0n, 0n);
      const hasModel = (
        al_truthy(xalStrContainsP(leanCode, "theorem first_port_spec"))
          ? (
            al_truthy(xalStrContainsP(leanCode, "theorem cfg_port_spec"))
              ? (
                al_truthy(xalStrContainsP(leanCode, "theorem opn_put_keeps_host_spec"))
                  ? (
                    al_truthy(xalStrContainsP(leanCode, "aAllList"))
                      ? (
                        al_truthy(xalStrContainsP(leanCode, "aAllVec"))
                          ? (
                            al_truthy(xalStrContainsP(leanCode, "aAllPvec"))
                              ? (
                                al_truthy(xalStrContainsP(leanCode, "aAllMapVals"))
                                  ? (
                                    al_truthy(xalStrContainsP(leanCode, "aVecSetChecked"))
                                      ? (
                                        al_truthy(xalStrContainsP(leanCode, "aMapPutChecked"))
                                          ? al_bool((!(al_truthy(xalStrContainsP(full, "sorry")))))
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
      const kn = (() => {
        writeFile(p, full);
        return xalStPrepNegBatches(xalStT18KernelNegs(), tmpDir, "T18Neg", 0n, null, null);
      })();
      const dn = xalStT18WriteDirectNegs(xalStT18DirectNegs(opnPred), leanCode, tmpDir, 0n, null, null);
      return [
        sym("run"),
        cons(["t18_refine", p], xalAppendFast(head(kn), head(dn))),
        [p, dcnt, xalProperListLen(negs), hasModel, thms, tail(kn), tail(dn)]
      ];
    }
  }
}

/** Checks the live Lean 4.36.0 results for the Wave-T18D suite. */
/** @caps (!io !exec) */
export function xalStFinishT18(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  const name = "t18-refcontainers-records-lean4";
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip(name);
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport(name, al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "t18_refine", al_at(st, 0n), usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const kernOk = xalStTaNegsRefutedP(leanBin, tmpDir, resMap, al_at(st, 5n), usePre);
    const dirOk = xalStT18DnegsRefutedP(leanBin, tmpDir, resMap, al_at(st, 6n), usePre);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(al_at(st, 3n))
            ? (al_truthy(noSorryAx) ? (al_truthy(noWarn) ? (al_truthy(kernOk) ? dirOk : null) : null) : null)
            : null
        )
        : null
    );
    return xalStReport(
      name,
      pass,
      (
        al_truthy(pass)
          ? ("exit=0 sorry=0 warnings=0 theorems=" + al_str(al_at(st, 4n)) + " defuns=" + al_str(al_at(st, 1n)) + " rejected=" + al_str(al_at(st, 2n)) + " kernel_refuted=" + al_str(al_wrap((xalProperListLen(xalStT18KernelNegs()) + xalProperListLen(al_at(st, 6n))))))
          : ("rc=" + al_str(rc) + " warn_ok=" + (al_truthy(noWarn) ? "t" : "nil") + " has_model=" + (al_truthy(al_at(st, 3n)) ? "t" : "nil") + " kern_ok=" + (al_truthy(kernOk) ? "t" : "nil") + " dir_ok=" + (al_truthy(dirOk) ? "t" : "nil") + " err=" + err + " out=" + out)
      )
    );
  }
}

