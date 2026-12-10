// [Alien pure view (ts) | 10 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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

/** Shared Store prelude: effect-parameterized trait with pure Mem and impure Disk (!fs) impls. */
// local
function xalStT18bStore(): string {
  return ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n" + "(struct Mem (v i64))\n" + "(struct Disk (v i64))\n" + "(impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" + "(impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n");
}

/** Shared Source prelude for dyn fail-closed tests. */
// local
function xalStT18bSource(): string {
  return ("(trait (Source s !e) (read-key ((x s) (k str)) -> i64 !e))\n" + "(struct Mem (v i64))\n" + "(struct Disk (v i64))\n" + "(impl (Source Mem) (def read-key ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" + "(impl (Source Disk !fs) (def read-key ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n");
}

/**
 * Wave-T18B whole-file positive program: pure effect-trait instances, :where generic, parameterized impl,
 * associated types, supertrait default method, and unreached effectful shell using Disk + dyn.
 */
// local
function xalStT18bPosSrc(): string {
  return (xalStT18bStore() + "(struct (Cached s) (inner s))\n" + "(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n" + "  (def store-get ((x (Cached s)) (k str)) -> i64 !e (+ 1 (store-get (Cached-inner x) k))))\n" + "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n" + "(trait (Store2 s !e) :super (Store s !e)\n" + "  (def store-twice ((x s) (k str)) -> i64 !e (+ (store-get x k) (store-get x k))))\n" + "(impl (Store2 Mem))\n" + "(trait (Seq s !e) (:type Elem) (seq-head ((xs s)) -> Elem !e))\n" + "(struct MemSeq (xs (list i64)))\n" + "(struct DiskSeq (v i64))\n" + "(impl (Seq MemSeq) (:type Elem i64) (def seq-head ((xs MemSeq)) -> i64 (len (MemSeq-xs xs))))\n" + "(impl (Seq DiskSeq !fs) (:type Elem i64) (def seq-head ((xs DiskSeq)) -> i64 !fs (progn (read-file \"x\") 0)))\n" + "(def (first-i64 c !e :where (Seq c !e) (= (Elem c) i64)) ((xs c)) -> i64 !e (seq-head xs))\n" + "(def demo1 ((m Mem)) -> i64 (ensures (>= result 0)) (store-get m \"k\"))\n" + "(def demo2 ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n" + "(def demo3 ((c (Cached Mem))) -> i64 (ensures (>= result 1)) (store-get c \"k\"))\n" + "(def demo4 ((m Mem)) -> i64 (ensures (>= result 0)) (store-twice m \"k\"))\n" + "(def demo5 ((m MemSeq)) -> i64 (ensures (>= result 0)) (first-i64 m))\n" + "(def io-shell ((d Disk) (xs (list (dyn (Store !fs))))) -> i64 !fs (progn (store-get d \"k\") (pack-dyn (Store !fs) d) 0))\n");
}

/** Module-scoped positive program with effect-parameterized trait, pure+impure impls, and :where generic. */
// local
function xalStT18bModPosSrc(): string {
  return ("(module st (export Store store-get Mem make-Mem Mem-v Disk make-Disk lookup)\n" + "  (trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n" + "  (struct Mem (v i64))\n" + "  (struct Disk (v i64))\n" + "  (impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" + "  (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n" + "  (def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k)))\n" + "(import st)\n" + "(def demo ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n");
}

/** Shared program for `--roots` positive (pure-ok) and negative (io-bad, dyn-bad) reachability tests. */
// local
function xalStT18bRootsSrc(): string {
  return (xalStT18bStore() + "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n" + "(def pure-ok ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n" + "(def io-bad ((d Disk)) -> i64 !fs (lookup d \"k\"))\n" + "(def dyn-bad ((d (dyn (Store !fs)))) -> i64 !fs 0)\n");
}

/** Extraction-time negatives `(vec roots source expected-substr)`: every one must fail with the exact diagnostic. */
// local
function xalStT18bExtractNegs(): unknown {
  const st = xalStT18bStore();
  const src = xalStT18bSource();
  const rsrc = xalStT18bRootsSrc();
  return [
    [
      null,
      (st + "(def bad ((d Disk)) -> i64 (store-get d \"k\"))"),
      "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
    ],
    [
      null,
      (st + "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))" + " (def bad ((d Disk)) -> i64 (lookup d \"k\"))"),
      "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
    ],
    [
      null,
      (st + "(struct (Cached s) (inner s))" + " (impl (s !e :where (Store s !e)) (Store (Cached s) !e)" + "   (def store-get ((x (Cached s)) (k str)) -> i64 !e (store-get (Cached-inner x) k)))" + " (def bad ((c (Cached Disk))) -> i64 (store-get c \"k\"))"),
      "Trait error: instance store for (cached disk) is effectful (!fs) and cannot be extracted"
    ],
    [
      ["io-bad"],
      rsrc,
      "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
    ],
    [
      null,
      ("(trait (Log s !e) (emit ((x s)) -> i64 (!io !e)))" + " (struct Mem (v i64))" + " (impl (Log Mem) (def emit ((x Mem)) -> i64 !io (progn (print (Mem-v x)) 1)))" + " (def bad ((m Mem)) -> i64 (emit m))"),
      "Trait error: instance log for mem is effectful (!io) and cannot be extracted"
    ],
    [
      null,
      (src + "(def bad ((d (dyn Source))) -> i64 0)"),
      "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
    ],
    [
      null,
      (src + "(def bad ((xs (list (dyn (Source !fs))))) -> i64 0)"),
      "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
    ],
    [
      null,
      (src + "(def bad ((d Disk)) -> any (pack-dyn (Source !fs) d))"),
      "Unmodelled dyn value: (dyn source) packs disk, whose method read-key is impure"
    ],
    [
      null,
      (src + "(def bad (m) (pack-dyn (Source !fs) m))"),
      "Unmodelled dyn pack site: cannot determine the concrete type packed at (pack-dyn (source !fs) ...) in defun bad"
    ],
    [
      null,
      (src + "(type DynSrc (dyn Source)) (def bad ((d DynSrc)) -> i64 0)"),
      "Unmodelled dyn value: (dyn source) has no pack site in the verified program"
    ],
    [
      null,
      "(trait (Show s) (shw ((x s)) -> i64)) (struct Pt (x i64)) (impl (Show Pt) (def shw ((x Pt)) -> i64 (Pt-x x))) (def bad ((d (dyn Show))) -> i64 0)",
      "Unmodelled dyn value: (dyn show) has no pack site in the verified program (needed by defun bad)"
    ],
    [
      ["dyn-bad"],
      rsrc,
      "Unmodelled dyn value: (dyn store) has no pack site in the verified program (needed by defun dyn-bad)"
    ],
    [
      null,
      ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" + " (struct Bad (v i64))" + " (def io-helper ((n i64)) -> i64 !io (print n) n)" + " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (io-helper (Bad-v x))))" + " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
      "io-helper"
    ],
    [
      null,
      ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" + " (struct Bad (v i64))" + " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (progn (print (Bad-v x)) 1)))" + " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
      "purity violation"
    ],
    [
      null,
      ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" + " (struct Disk (v i64))" + " (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))" + " (def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))"),
      "Verification target pure-only has zero checked instances"
    ],
    [
      null,
      "(trait (Bad s !io) (m ((x s)) -> i64 !io))",
      "Trait error: invalid effect parameter !io in the header of trait bad"
    ],
    [
      null,
      "(trait (Bad s (!e Show)) (m ((x s)) -> i64 !e))",
      "Trait error: effect parameter !e of trait bad cannot carry trait constraints"
    ],
    [
      null,
      "(trait (Bad s !e) (m ((x s)) -> i64 !z))",
      "Trait error: undeclared effect variable !z in method m of trait bad"
    ],
    [
      null,
      "(trait (Unused s !e) (m ((x s)) -> i64))",
      "Trait error: effect parameter !e of trait unused is not used by any method"
    ],
    [
      null,
      "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem !e) (def m ((x Mem)) -> i64 !e 1))",
      "Impl error: concrete impl of trait store for mem cannot use effect variable !e"
    ],
    [
      null,
      "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem) (def m ((x Mem)) -> i64 !io 1))",
      "Impl error: method m of trait store for mem declares effects that differ from the trait"
    ],
    [
      null,
      "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct (Wrap s) (x s)) (impl (s !e) (Store (Wrap s) !e) (def m ((x (Wrap s))) -> i64 !e 1))",
      "Impl error: effect parameter !e of impl of trait store is not determined by a :where constraint"
    ],
    [
      null,
      (st + "(def (bad (a Store)) ((s a)) -> i64 (store-get s \"k\"))"),
      "Type error: constraint (a store) in bad must give the effect arguments of trait store"
    ],
    [
      null,
      ("(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64))" + " (impl (Store Mem) (def m ((x Mem)) -> i64 1))" + " (impl (Store Mem !io) (def m ((x Mem)) -> i64 !io 2))"),
      "Impl error: overlapping impls of trait store"
    ],
    [
      null,
      (st + "(def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))" + " (def bad ((d Disk)) -> i64 (pure-only d \"k\"))"),
      "Type error: impl store for disk has effects !fs incompatible with !pure required by pure-only (covariant effect parameter !e)"
    ]
  ];
}

/** Verify every extraction negative fails with its expected substring; returns `(cons ok detail-or-count)`. */
// local
function xalStT18bChkNegs(cases: unknown, n: bigint): unknown {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const c = head(cases);
    const roots = al_at(c, 0n);
    const src = al_at(c, 1n);
    const want = al_at(c, 2n);
    const pr = xalParseLisp(src);
    if ((head(pr) === null)) {
      return cons(null, ("parse failed on negative: " + tail(pr)));
    } else {
      const [ok, msg, _dc, _lc] = xalTranslateProgramRoots(tail(pr), "T18bNeg", null, roots);
      if (al_truthy(ok)) {
        return cons(null, ("accepted negative case: " + src));
      } else if ((!(al_truthy(xalStrContainsP(msg, want))))) {
        return cons(null, ("wrong diagnostic (" + msg + ") expected (" + want + ")"));
      } else {
        return xalStT18bChkNegs(tail(cases), al_wrap((n + 1n)));
      }
    }
  }
}

/** Kernel-refuted negative source: false ensures contract over a pure effect-trait call must be refuted by Lean 4. */
// local
function xalStT18bKnegSrc(): string {
  return (xalStT18bStore() + "(def bad ((m Mem)) -> i64 (ensures (>= result 5)) (store-get m \"k\"))\n");
}

/** Prepare Wave-T18B live Lean 4 jobs: whole-file positive, --roots positive, module positive, and kernel negative. */
/** @caps !fs */
export function xalStPrepT18b(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  const nr = xalStT18bChkNegs(xalStT18bExtractNegs(), 0n);
  if ((head(nr) === null)) {
    return [sym("done"), null, ("T18B negative extraction failed: " + tail(nr))];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const p1 = xalParseLisp(xalStT18bPosSrc());
    const p2 = xalParseLisp(xalStT18bRootsSrc());
    const p3 = xalParseLisp(xalStT18bModPosSrc());
    const p4 = xalParseLisp(xalStT18bKnegSrc());
    if (((head(p1) === null) || (head(p2) === null) || (head(p3) === null) || (head(p4) === null))) {
      return [sym("done"), null, "T18B positive/kneg source failed to parse"];
    } else {
      const [ok1, c1, dc1, _lc1] = xalTranslateProgramOpts(tail(p1), "T18bTest", usePre);
      const [ok2, c2, _dc2, _lc2] = xalTranslateProgramRoots(tail(p2), "T18bRootsTest", usePre, ["pure-ok"]);
      const [ok3, c3, _dc3, _lc3] = xalTranslateProgramOpts(tail(p3), "T18bModTest", usePre);
      const [ok4, c4, _dc4, _lc4] = xalTranslateProgramOpts(tail(p4), "T18bKNeg", usePre);
      if ((ok1 === null)) {
        return [sym("done"), null, ("T18B whole-file positive failed to extract: " + c1)];
      } else if ((ok2 === null)) {
        return [sym("done"), null, ("T18B --roots positive failed to extract: " + c2)];
      } else if ((ok3 === null)) {
        return [sym("done"), null, ("T18B module positive failed to extract: " + c3)];
      } else if ((ok4 === null)) {
        return [sym("done"), null, ("T18B kernel negative failed to extract: " + c4)];
      } else {
        const f1 = (tmpDir + "/t18b_pos.lean");
        const f2 = (tmpDir + "/t18b_roots.lean");
        const f3 = (tmpDir + "/t18b_mod.lean");
        const f4 = (tmpDir + "/t18b_kneg.lean");
        const hasModel = (
          (!(al_truthy(xalStrContainsP(c1, "sorry"))))
            ? (
              (!(al_truthy(xalStrContainsP(c2, "sorry"))))
                ? (
                  (!(al_truthy(xalStrContainsP(c3, "sorry"))))
                    ? (
                      al_truthy(xalStrContainsP(c1, "theorem demo1_spec"))
                        ? (
                          al_truthy(xalStrContainsP(c1, "theorem demo2_spec"))
                            ? (
                              al_truthy(xalStrContainsP(c1, "theorem demo3_spec"))
                                ? (
                                  al_truthy(xalStrContainsP(c1, "theorem demo4_spec"))
                                    ? (
                                      al_truthy(xalStrContainsP(c1, "theorem demo5_spec"))
                                        ? (
                                          al_truthy(xalStrContainsP(c2, "theorem pure_ok_spec"))
                                            ? xalStrContainsP(c3, "theorem demo_spec")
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
        writeFile(f1, c1);
        writeFile(f2, c2);
        writeFile(f3, c3);
        writeFile(f4, c4);
        return [
          sym("run"),
          [["t18b_pos", f1], ["t18b_roots", f2], ["t18b_mod", f3], ["t18b_kneg", f4]],
          [f1, f2, f3, f4, dc1, tail(nr), hasModel]
        ];
      }
    }
  }
}

/** Check live Lean 4.36.0 results for the Wave-T18B suite (0 sorry, 0 sorryAx, 0 warnings, kernel negative refuted). */
/** @caps (!io !exec) */
export function xalStFinishT18b(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("t18b-eff-traits-dyn-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("t18b-eff-traits-dyn-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const e1 = xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_pos", al_at(st, 0n), usePre);
    const e2 = xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_roots", al_at(st, 1n), usePre);
    const e3 = xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_mod", al_at(st, 2n), usePre);
    const e4 = xalStGetLeanRes(leanBin, tmpDir, resMap, "t18b_kneg", al_at(st, 3n), usePre);
    const ok1 = (
      (nth(0n, e1) === 0n)
        ? (
          al_truthy(xalStNoSorryAxP(nth(1n, e1), nth(2n, e1)))
            ? xalStNoWarnP(nth(1n, e1), nth(2n, e1))
            : null
        )
        : null
    );
    const ok2 = (
      (nth(0n, e2) === 0n)
        ? (
          al_truthy(xalStNoSorryAxP(nth(1n, e2), nth(2n, e2)))
            ? xalStNoWarnP(nth(1n, e2), nth(2n, e2))
            : null
        )
        : null
    );
    const ok3 = (
      (nth(0n, e3) === 0n)
        ? (
          al_truthy(xalStNoSorryAxP(nth(1n, e3), nth(2n, e3)))
            ? xalStNoWarnP(nth(1n, e3), nth(2n, e3))
            : null
        )
        : null
    );
    const k4Out = (nth(1n, e4) + "\n" + nth(2n, e4));
    const ok4 = ((!(nth(0n, e4) === 0n)) ? xalStrContainsP(k4Out, "unsolved goals") : null);
    const pass = (
      al_truthy(al_at(st, 6n))
        ? (al_truthy(ok1) ? (al_truthy(ok2) ? (al_truthy(ok3) ? ok4 : null) : null) : null)
        : null
    );
    return xalStReport(
      "t18b-eff-traits-dyn-lean4",
      pass,
      (
        al_truthy(pass)
          ? ("exit=0 sorry=0 warnings=0 defuns=" + al_str(al_at(st, 4n)) + " rejected=" + al_str(al_at(st, 5n)) + " roots_ok=t mod_ok=t kernel_refuted=1/1")
          : ("has_model=" + (al_truthy(al_at(st, 6n)) ? "t" : "nil") + " ok1=" + (al_truthy(ok1) ? "t" : "nil") + " rc1=" + al_str(nth(0n, e1)) + " err1=" + nth(2n, e1) + " ok2=" + (al_truthy(ok2) ? "t" : "nil") + " rc2=" + al_str(nth(0n, e2)) + " err2=" + nth(2n, e2) + " ok3=" + (al_truthy(ok3) ? "t" : "nil") + " rc3=" + al_str(nth(0n, e3)) + " err3=" + nth(2n, e3) + " ok4=" + (al_truthy(ok4) ? "t" : "nil") + " rc4=" + al_str(nth(0n, e4)))
      )
    );
  }
}

