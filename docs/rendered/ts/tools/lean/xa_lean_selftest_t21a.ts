// [Alien pure view (ts) | 16 fns, 0 structs | 5 effectful]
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

/**
 * Positive Wave-T21A program covering i64, f64, str, custom field, generic, phantom, chained, refined,
 * nested struct field with refined newtype, carrier form, and traits on nominal newtypes.
 */
// local
function xalStT21aPosSrc(): string {
  return ("(newtype UserId i64)\n" + "(newtype OrderId i64)\n" + "(newtype Meters f64)\n" + "(newtype Price f64 amount)\n" + "(newtype Name str)\n" + "(newtype (Tagged a) a)\n" + "(struct User (u i64))\n" + "(newtype (Id a) i64)\n" + "(newtype A i64)\n" + "(newtype B A)\n" + "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(struct Server (port Port))\n" + "(struct Pt (x i64))\n" + "(newtype Wrap Pt)\n" + "(newtype Flag bool)\n" + "(data Ep (Tcp (p Port)) (Udp (n i64)))\n" + "(struct carid (val (__xa_ntbase i64)))\n" + "(struct carport (val (__xa_ntbase i64) (and (>= val 1) (<= val 65535))))\n" + "(trait (Tag a) (tag-num ((x a)) -> i64))\n" + "(impl (Tag UserId) (def tag-num ((x UserId)) -> i64 (userid-val x)))\n" + "(impl (Tag OrderId) (def tag-num ((x OrderId)) -> i64 (+ (orderid-val x) 1)))\n" + "(def rt-uid ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n" + "(def upd-uid ((u UserId) (y i64)) -> i64 (ensures (= result y)) (userid-val (userid-with-val u y)))\n" + "(def id-m ((m Meters)) -> Meters (make-meters (meters-val m)))\n" + "(def id-pr ((p Price)) -> Price (price-with-amount p (price-amount p)))\n" + "(def name-len ((n Name)) -> i64 (ensures (= result (len (name-val n)))) (len (name-val n)))\n" + "(def rt-tag ((x i64)) -> i64 (ensures (= result x)) (tagged-val (make-tagged x)))\n" + "(def mk-ph ((x i64)) -> (Id User) (make-id x))\n" + "(def rt-ph ((x i64)) -> i64 (ensures (= result x)) (id-val (mk-ph x)))\n" + "(def rt-chain ((x i64)) -> i64 (ensures (= result x)) (a-val (b-val (make-b (make-a x)))))\n" + "(def rt-car ((x i64)) -> i64 (ensures (= result x)) (carid-val (make-carid x)))\n" + "(def ok-carport ((p Carport)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (carport-val p))\n" + "(def use-port ((p Port)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val p))\n" + "(def ok-80 () -> i64 (ensures (= result 80)) (port-val (make-port 80)))\n" + "(def mk-srv ((x i64)) -> Server (requires (and (>= x 1) (<= x 65535))) (make-Server (make-port x)))\n" + "(def srv-port ((s Server)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val (Server-port s)))\n" + "(def mk-ep ((p Port)) -> Ep (Tcp p))\n" + "(def ep-ok ((e Ep)) -> (i64 (>= result 1)) (match e ((Tcp p) (port-val p)) ((Udp n) 1)))\n" + "(def tag-u ((u UserId)) -> i64 (ensures (= result (userid-val u))) (tag-num u))\n" + "(def tag-o ((o OrderId)) -> i64 (ensures (= result (+ (orderid-val o) 1))) (tag-num o))\n" + "(def eq-uid ((u UserId) (v UserId)) -> bool (ensures (equal result (= (userid-val u) (userid-val v)))) (= u v))\n" + "(def same-uid ((u UserId)) -> UserId (ensures (= result u)) u)\n" + "(def eq-mk ((x i64) (y i64)) -> bool (ensures (equal result (= x y))) (= (make-userid x) (make-userid y)))\n" + "(def eq-name ((a Name) (b Name)) -> bool (ensures (equal result (equal (name-val a) (name-val b)))) (equal a b))\n" + "(def eq-port ((p Port) (q Port)) -> bool (ensures (equal result (= (port-val p) (port-val q)))) (= p q))\n" + "(def uid-p-ok ((u UserId)) -> bool (ensures (eq result t)) (userid-p u))\n" + "(def opt-uid ((u (? UserId))) -> i64 (ensures (>= result 0)) (if (null u) 0 (let ((v (userid-val u))) (if (>= v 0) v 0))))\n" + "(def mk-opt-uid ((x i64)) -> (? UserId) (ensures (if (null result) (< x 0) (= (userid-val result) x)))\n" + "  (if (< x 0) nil (make-userid x)))\n" + "(def use-opt-uid ((x i64)) -> i64 (ensures (>= result 0)) (opt-uid (make-userid x)))\n" + "(def eq-b ((x B) (y B)) -> bool (ensures (equal result (= (a-val (b-val x)) (a-val (b-val y))))) (= x y))\n" + "(def opt-port ((p (? Port))) -> i64 (ensures (>= result 1)) (if (null p) 1 (port-val p)))\n" + "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n" + "(def uid-p-req ((x i64)) -> bool (requires (> x 0)) (ensures (eq result t)) (userid-p (req-uid x)))\n");
}

/**
 * Kernel-rejected Wave-T24 paper cut A negatives: false claims over newtype `=` (chains included), `<n>-p` (whose
 * operand keeps its callee `requires`), `(? N)` and `(? Port)` invariants, and an unguarded `make-port` under a
 * nullable return or inside an equality.
 */
// local
function xalStT24Knegs(): unknown {
  const nts = "(newtype UserId i64)\n(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n";
  return [
    [
      "t24_kneg_eq",
      "T24KNegEq",
      (nts + "(def bad ((u UserId) (v UserId)) -> bool (ensures (eq result t)) (= u v))\n")
    ],
    [
      "t24_kneg_eq_mk",
      "T24KNegEqMk",
      (nts + "(def bad ((x i64) (y i64)) -> bool (ensures (eq result t)) (= (make-userid x) (make-userid y)))\n")
    ],
    [
      "t24_kneg_pred",
      "T24KNegPred",
      (nts + "(def bad ((u UserId)) -> bool (ensures (not result)) (userid-p u))\n")
    ],
    [
      "t24_kneg_opt",
      "T24KNegOpt",
      (nts + "(def bad ((u (? UserId))) -> i64 (ensures (>= result 1)) (if (null u) 0 (userid-val u)))\n")
    ],
    [
      "t24_kneg_opt_port",
      "T24KNegOptPort",
      (nts + "(def bad ((x i64)) -> (? Port) (if (< x 0) nil (make-port x)))\n")
    ],
    [
      "t24_kneg_eq_port",
      "T24KNegEqPort",
      (nts + "(def bad ((x i64)) -> bool (= (make-port x) (make-port 5)))\n")
    ],
    [
      "t24_kneg_pred_req",
      "T24KNegPredReq",
      (nts + "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n" + "(def bad ((x i64)) -> bool (ensures (eq result t)) (userid-p (req-uid x)))\n")
    ],
    [
      "t24_kneg_opt_port_inv",
      "T24KNegOptPortInv",
      (nts + "(def bad ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 (port-val p)))\n")
    ],
    [
      "t24_kneg_chain_eq",
      "T24KNegChainEq",
      (nts + "(newtype A UserId)\n(def bad ((x A) (y A)) -> bool (ensures (eq result t)) (= x y))\n")
    ]
  ];
}

/** Module-scoped newtype positive program (carrier form inside a module, affine `&Buf` and plain-base `&Ids` borrows). */
// local
function xalStT21aModSrc(): string {
  return ("(module acct (export UserId make-userid userid-val Port make-port port-val)\n" + "  (newtype UserId i64)\n" + "  (struct port (val (__xa_ntbase (i64 p (and (>= p 1) (<= p 65535)))))))\n" + "(import acct)\n" + "(newtype Buf !i64-vec)\n" + "(def peek-buf ((b &Buf)) -> i64 (ensures (>= result 0)) (i64-vec-len (buf-val b)))\n" + "(newtype Ids i64-vec)\n" + "(def peek-ids ((m &Ids)) -> i64 (ensures (>= result 0)) (i64-vec-len (ids-val m)))\n" + "(def ok-mod ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n" + "(def ok-mport ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n");
}

/** Kernel-rejected negative 1: `(make-port 0)` violates refined newtype obligation. */
// local
function xalStT21aKnegZero(): string {
  return ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(def bad () -> Port (make-port 0))\n");
}

/** Kernel-rejected negative 2: passing an unrefined i64 into `make-port` without proving range. */
// local
function xalStT21aKnegUnref(): string {
  return ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def bad ((x i64)) -> i64 (ensures (>= result 1)) (use-port (make-port x)))\n");
}

/**
 * Kernel-rejected negative 3 (`t21_neg_nt_refine_forge_any`): untyped `any` (`AVal`) law claiming `port-val`
 * always satisfies `>= 1` must be refuted by the Lean kernel (on the erased AVal path, `port_val (AVal.int 0) = AVal.int 0`).
 */
// local
function xalStT21aKnegForgeAny(): string {
  return ("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(law forge-any (x) (>= (port-val x) 1) t)\n");
}

/** Kernel-rejected negative 4 (C1): struct-based and bool-based newtype predicates MUST NOT prove constant `t` on `AVal`. */
// local
function xalStT21aKnegWrapP(): string {
  return ("(struct Pt (x i64))\n" + "(newtype Wrap Pt)\n" + "(law bad-wrap (x) (wrap-p x) t)\n");
}

/** Kernel-rejected negative 5 (C1): bool-based newtype predicate uses `aIsBoolMember`, never constant `aTrue`. */
// local
function xalStT21aKnegFlagP(): string {
  return ("(newtype Flag bool)\n" + "(law bad-flag (x) (flag-p x) t)\n");
}

/** Extraction-rejected negatives `(vec source expected-substr)`: forge-through-any in defs, `->>` bad head, diagnostics. */
// local
function xalStT21aExtractNegs(): unknown {
  const port = "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n";
  return [
    [
      (port + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def forge ((x any)) -> i64 (ensures (>= result 1)) (use-port x))\n"),
      "cannot extract contract for forge"
    ],
    [
      (port + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def forge ((x any)) -> i64 (use-port x))\n"),
      "untyped function 'forge' calls or references 'use-port'"
    ],
    [
      (port + "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n" + "(def forge (x) (use-port x))\n"),
      "untyped function 'forge' calls or references 'use-port'"
    ],
    ["(def bad ((x i64)) -> i64 (->> x newtype))\n", "Invalid ->> step"],
    ["(newtype or i64)\n", "newtype: invalid type name"],
    ["(newtype (Box tuple) (list tuple))\n", "newtype: invalid type parameter"],
    ["(newtype (Bad a a) a)\n", "newtype: duplicate type parameter"],
    ["(newtype Bad !nil)\n", "newtype: invalid base type"],
    ["(newtype Bad i64 p)\n", "newtype: invalid field name"],
    ["(newtype Bad i64 _)\n", "newtype: invalid field name"],
    ["(newtype A B) (newtype B A)\n", "newtype: cyclic newtype definition"],
    ["(newtype (Buf N) (vec i64 N))\n", "newtype: length parameter"],
    [
      ("(struct Pt (x i64)) (newtype Wrap Pt)\n" + "(def f ((x (or Wrap str))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
      "cannot extract contract for f"
    ],
    [
      ("(struct Pt (x i64)) (newtype Wrap Pt)\n" + "(def f ((x (? Wrap))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
      "cannot extract contract for f"
    ],
    [
      ("(newtype Flag bool)\n" + "(def f ((a Flag)) -> bool (ensures (eq result t)) (if (equal a (make-flag nil)) t (equal a (make-flag t))))\n"),
      "cannot extract contract for f"
    ]
  ];
}

/** Checks every extraction-time negative case, returning `(cons ok count-or-detail)`. */
// local
function xalStT21aChkNegs(cases: unknown, n: bigint): unknown {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const c = head(cases);
    const src = al_at(c, 0n);
    const want = al_at(c, 1n);
    const pr = xalParseLisp(src);
    if ((head(pr) === null)) {
      return cons(null, ("parse failed on negative: " + tail(pr)));
    } else {
      const [ok, msg, _dc, _lc] = xalTranslateProgramOpts(tail(pr), "T21aNeg", null);
      if (al_truthy(ok)) {
        return cons(null, ("accepted negative case: " + src));
      } else if ((!(al_truthy(xalStrContainsP(msg, want))))) {
        return cons(null, ("wrong diagnostic (" + msg + ") expected (" + want + ")"));
      } else {
        return xalStT21aChkNegs(tail(cases), al_wrap((n + 1n)));
      }
    }
  }
}

/**
 * Verifies structural properties of extracted positive Lean code: typed `structure` without proof field,
 * erased untyped `AVal` path (no `AVal.rawStruct` / `__struct_userid` / `__struct_port`), and 0 `sorry`.
 */
// local
function xalStT21aModelOkP(c1: string, c2: string): boolean {
  return (
    (!(al_truthy(xalStrContainsP(c1, "sorry"))))
      ? (
        (!(al_truthy(xalStrContainsP(c2, "sorry"))))
          ? (
            al_truthy(xalStrContainsP(c1, "structure Userid where\n  val : Int"))
              ? (
                al_truthy(xalStrContainsP(c1, "structure Port where\n  val : Int"))
                  ? (
                    al_truthy(xalStrContainsP(c1, "structure Meters where\n  val : Float"))
                      ? (
                        al_truthy(xalStrContainsP(c1, "structure Name where\n  val : List UInt8"))
                          ? (
                            al_truthy(xalStrContainsP(c1, "structure Id (a : Type) where\n  val : Int"))
                              ? (
                                (!(al_truthy(xalStrContainsP(c1, "__struct_userid"))))
                                  ? (
                                    (!(al_truthy(xalStrContainsP(c1, "__struct_port"))))
                                      ? (
                                        (!(al_truthy(xalStrContainsP(c1, "__struct_meters"))))
                                          ? (
                                            (!(al_truthy(xalStrContainsP(c1, "AVal.rawStruct 0 \"__struct_userid\""))))
                                              ? (
                                                al_truthy(xalStrContainsP(
                                                  c1,
                                                  "def wrap_p (v : AVal) : AVal := if (aIsRawStruct 0 \"__struct_pt\" 1) v then aTrue else AVal.nil"
                                                ))
                                                  ? (
                                                    al_truthy(xalStrContainsP(c1, "def flag_p (v : AVal) : AVal := if aIsBoolMember v then aTrue else AVal.nil"))
                                                      ? (
                                                        al_truthy(xalStrContainsP(c1, "theorem rt_uid_spec"))
                                                          ? (
                                                            al_truthy(xalStrContainsP(c1, "theorem use_port_spec"))
                                                              ? (
                                                                al_truthy(xalStrContainsP(c1, "theorem srv_port_spec"))
                                                                  ? (
                                                                    al_truthy(xalStrContainsP(c1, "theorem ep_ok_spec"))
                                                                      ? (
                                                                        al_truthy(xalStrContainsP(c1, "theorem tag_u_spec"))
                                                                          ? (
                                                                            al_truthy(xalStrContainsP(c1, "theorem eq_uid_spec"))
                                                                              ? (
                                                                                al_truthy(xalStrContainsP(c1, "theorem eq_name_spec"))
                                                                                  ? (
                                                                                    al_truthy(xalStrContainsP(c1, "theorem uid_p_ok_spec"))
                                                                                      ? (
                                                                                        al_truthy(xalStrContainsP(c1, "theorem opt_uid_spec"))
                                                                                          ? (
                                                                                            al_truthy(xalStrContainsP(c1, "theorem mk_opt_uid_spec"))
                                                                                              ? (
                                                                                                al_truthy(xalStrContainsP(c1, "theorem eq_b_spec"))
                                                                                                  ? (
                                                                                                    al_truthy(xalStrContainsP(c1, "theorem opt_port_spec"))
                                                                                                      ? (
                                                                                                        al_truthy(xalStrContainsP(c1, "theorem uid_p_req_spec"))
                                                                                                          ? (
                                                                                                            al_truthy(xalStrContainsP(c2, "theorem ok_mod_spec"))
                                                                                                              ? (
                                                                                                                al_truthy(xalStrContainsP(c2, "theorem ok_mport_spec"))
                                                                                                                  ? (
                                                                                                                    al_truthy(xalStrContainsP(c2, "theorem peek_buf_spec"))
                                                                                                                      ? xalStrContainsP(c2, "theorem peek_ids_spec")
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
          )
          : null
      )
      : null
  );
}

/** Extracts and writes one kernel-negative `.lean` file, returning `(cons t (list key path))` or `(cons nil err)`. */
// local
/** @caps !fs */
function xalStT21aPrepKneg(key: string, modName: string, src: string, tmpDir: string, usePre: unknown): unknown {
  const pr = xalParseLisp(src);
  if ((head(pr) === null)) {
    return cons(null, ("T21A " + key + " failed to parse"));
  } else {
    const [ok, code, _dc, _lc] = xalTranslateProgramOpts(tail(pr), modName, usePre);
    if ((ok === null)) {
      return cons(null, ("T21A " + key + " failed to extract: " + code));
    } else {
      const fp = (tmpDir + "/" + key + ".lean");
      writeFile(fp, code);
      return cons(true, [key, fp]);
    }
  }
}

/** Extracts and writes a list of `(list key mod-name src)` kernel negatives, returning `(cons t jobs)` or `(cons nil err)`. */
// local
/** @caps !fs */
function xalStT21aPrepKnegs(specs: unknown, tmpDir: string, usePre: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return cons(true, reverse(acc));
  } else {
    const sp = head(specs);
    const r = xalStT21aPrepKneg(nth(0n, sp), nth(1n, sp), nth(2n, sp), tmpDir, usePre);
    if ((head(r) === null)) {
      return r;
    } else {
      return xalStT21aPrepKnegs(tail(specs), tmpDir, usePre, cons(tail(r), acc));
    }
  }
}

/**
 * Checks that every kernel-negative job failed under Lean 4 (`unsolved goals`, or an unprovable `requires` auto-param),
 * returning `(cons ok count-or-detail)`.
 */
// local
/** @caps (!io !exec) */
function xalStT21aChkKnegs(jobs: unknown, leanBin: unknown, tmpDir: unknown, resMap: unknown, usePre: unknown, n: bigint): unknown {
  if ((jobs === null)) {
    return cons(true, n);
  } else {
    const j = head(jobs);
    const e = xalStGetLeanRes(leanBin, tmpDir, resMap, nth(0n, j), nth(1n, j), usePre);
    const out = (nth(1n, e) + "\n" + nth(2n, e));
    if (((!(nth(0n, e) === 0n)) &&
      (al_truthy(xalStrContainsP(out, "unsolved goals")) ||
        al_truthy(xalStrContainsP(out, "could not synthesize default value"))))) {
      return xalStT21aChkKnegs(tail(jobs), leanBin, tmpDir, resMap, usePre, al_wrap((n + 1n)));
    } else {
      return cons(null, (nth(0n, j) + " rc=" + al_str(nth(0n, e)) + " out=" + out));
    }
  }
}

/** Prepares Wave-T21A live Lean 4 jobs: whole-file positive, module positive, and 14 kernel-refuted negatives. */
/** @caps !fs */
export function xalStPrepT21a(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  const nr = xalStT21aChkNegs(xalStT21aExtractNegs(), 0n);
  if ((head(nr) === null)) {
    return [sym("done"), null, ("T21A negative extraction failed: " + tail(nr))];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const p1 = xalParseLisp(xalStT21aPosSrc());
    const p2 = xalParseLisp(xalStT21aModSrc());
    if (((head(p1) === null) || (head(p2) === null))) {
      return [sym("done"), null, "T21A positive source failed to parse"];
    } else {
      const [ok1, c1, dc1, _lc1] = xalTranslateProgramOpts(tail(p1), "T21aPos", usePre);
      const [ok2, c2, _dc2, _lc2] = xalTranslateProgramOpts(tail(p2), "T21aMod", usePre);
      if ((ok1 === null)) {
        return [sym("done"), null, ("T21A positive failed to extract: " + c1)];
      } else if ((ok2 === null)) {
        return [sym("done"), null, ("T21A module positive failed to extract: " + c2)];
      } else {
        const kr = xalStT21aPrepKnegs(cons(
          ["t21a_kneg_zero", "T21aKNegZero", xalStT21aKnegZero()],
          cons(
            ["t21a_kneg_unref", "T21aKNegUnref", xalStT21aKnegUnref()],
            cons(
              ["t21a_kneg_forge_any", "T21aKNegForgeAny", xalStT21aKnegForgeAny()],
              cons(
                ["t21a_kneg_wrap_p", "T21aKNegWrapP", xalStT21aKnegWrapP()],
                cons(["t21a_kneg_flag_p", "T21aKNegFlagP", xalStT21aKnegFlagP()], xalStT24Knegs())
              )
            )
          )
        ), tmpDir, usePre, null);
        if ((head(kr) === null)) {
          return [sym("done"), null, tail(kr)];
        } else {
          const f1 = (tmpDir + "/t21a_pos.lean");
          const f2 = (tmpDir + "/t21a_mod.lean");
          const mok = xalStT21aModelOkP(c1, c2);
          writeFile(f1, c1);
          writeFile(f2, c2);
          return [
            sym("run"),
            cons(["t21a_pos", f1], cons(["t21a_mod", f2], tail(kr))),
            [f1, f2, tail(kr), dc1, tail(nr), mok]
          ];
        }
      }
    }
  }
}

/** Verifies live Lean 4.36.0 results for Wave-T21A (0 sorry, 0 sorryAx, 0 warnings, 14/14 kernel negatives refuted). */
/** @caps (!io !exec) */
export function xalStFinishT21a(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("t21a-newtypes-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("t21a-newtypes-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const e1 = xalStGetLeanRes(leanBin, tmpDir, resMap, "t21a_pos", al_at(st, 0n), usePre);
    const e2 = xalStGetLeanRes(leanBin, tmpDir, resMap, "t21a_mod", al_at(st, 1n), usePre);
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
    const kr = xalStT21aChkKnegs(al_at(st, 2n), leanBin, tmpDir, resMap, usePre, 0n);
    const pass = (al_truthy(al_at(st, 5n)) ? (al_truthy(ok1) ? (al_truthy(ok2) ? head(kr) : null) : null) : null);
    return xalStReport(
      "t21a-newtypes-lean4",
      pass,
      (
        al_truthy(pass)
          ? ("exit=0 sorry=0 warnings=0 defuns=" + al_str(al_at(st, 3n)) + " extract_rej=" + al_str(al_at(st, 4n)) + " kernel_refuted=" + al_str(tail(kr)) + "/" + al_str(tail(kr)))
          : ("mok=" + (al_truthy(al_at(st, 5n)) ? "t" : "nil") + " ok1=" + (al_truthy(ok1) ? "t" : "nil") + " rc1=" + al_str(nth(0n, e1)) + " err1=" + nth(2n, e1) + " ok2=" + (al_truthy(ok2) ? "t" : "nil") + " rc2=" + al_str(nth(0n, e2)) + " err2=" + nth(2n, e2) + " kneg=" + (al_truthy(head(kr)) ? "ok" : al_str(tail(kr))))
      )
    );
  }
}

