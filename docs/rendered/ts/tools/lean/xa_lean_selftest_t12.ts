// [Alien pure view (ts) | 5 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

/**
 * The Wave-T12 positive program: every construct the SPEC requires proven, including its
 * headline closed-singleton-symbol-union `case` and the untouched literal length index.
 */
// local
function xalStT12PosSrc(): unknown {
  return ("(type Method (or 'get 'post 'put 'delete))\n" + "(def code ((m Method)) -> i64 (ensures (>= result 200))\n" + "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n" + "(type Ok 'ok)\n" + "(def okid ((x Ok)) -> Ok x)\n" + "(def mixed ((x (or 'ok str))) -> i64 0)\n" + "(def catchall ((m Method)) -> i64 (ensures (>= result 0)) (case m ((get) 1) (t 0)))\n" + "(def pairkeys ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get post) 1) (t 2)))\n" + "(type Port (i64 pv (and (>= pv 1) (<= pv 65535))))\n" + "(type Port2 (i64 pv (>= pv 1) (<= pv 65535)))\n" + "(type PrivPort (Port2 q (<= q 1023)))\n" + "(type NonEmptyStr (str s (> (string-length s) 0)))\n" + "(type NonNeg (i64 n (>= n 0)))\n" + "(def clamp1 ((x Port)) -> Port x)\n" + "(def clamp2 ((x Port2)) -> Port2 x)\n" + "(def privok ((x PrivPort)) -> Port2 x)\n" + "(struct Endpoint (host NonEmptyStr) (port Port2))\n" + "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n" + "(data Bounds (Range (lo NonNeg) (hi NonNeg)))\n" + "(def mkep ((h NonEmptyStr) (p Port2)) -> Endpoint (make-Endpoint h p))\n" + "(def epport ((e Endpoint)) -> Port2 (Endpoint-port e))\n" + "(def epdown ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))\n" + "(def mkiv ((h NonNeg)) -> Interval (make-Interval 0 h))\n" + "(def ivhi ((v Interval)) -> i64 (ensures (>= result 0)) (Interval-hi v))\n" + "(def setport ((e Endpoint) (p Port2)) -> Endpoint (Endpoint-with-port e p))\n" + "(def mkb ((a NonNeg) (b NonNeg)) -> Bounds (Range a b))\n" + "(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64))\n" + "  -> int (requires (and (>= i 0) (< i (i64-vec-len a))))\n" + "  (ensures (= result (i64-vec-ref b i))) (i64-vec-ref b i))\n" + "(def (copyv N) ((a (i64-vec N))) -> (i64-vec N) a)\n" + "(def (u8at N) ((a (u8-vec N)) (b (u8-vec N)) (i i64)) -> i64\n" + "  (requires (and (>= i 0) (< i (u8-vec-len a)))) (ensures (>= result 0)) (u8-vec-ref b i))\n" + "(def (fok N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 (ensures (= result 0)) 0)\n" + "(def (f32ok N) ((a (f32-vec N))) -> i64 (ensures (= result 0)) 0)\n" + "(type P (i64 p (>= p 1)))\n" + "(def pid1 ((x P)) -> i64 (ensures (>= result 1)) x)\n" + "(module t12m (export R pid2)\n" + "  (type R (i64 r (>= r 1)))\n" + "  (def pid2 ((x R)) -> i64 (ensures (>= result 1)) x))\n" + "(type MixAl (or 'ok str))\n" + "(def mixal ((x MixAl)) -> i64 (fx+ 1 2))\n" + "(type Meth2 Method)\n" + "(def code2 ((m Meth2)) -> i64 (ensures (>= result 200)) (case m ((get) 200) (t 200)))\n" + "(type MyI i64)\n" + "(struct Boxed (hi (MyI h (>= h 0))))\n" + "(def mkboxed ((h NonNeg)) -> Boxed (make-Boxed h))\n" + "(def litv ((a (i64-vec 4)) (i i64)) -> i64 (requires (and (>= i 0) (< i 4))) (i64-vec-ref a i))\n" + "(def callsym () -> Ok (okid 'ok))\n" + "(def calllit ((y i64)) -> i64 (ensures (>= result 200)) (code 'post))\n" + "(def callbr ((y i64)) -> i64 (ensures (>= result 200)) (code (if (fx> y 0) 'get 'delete)))\n" + "(type M3 (or 'get 'post 'put))\n" + "(def fnarrow1 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))\n" + "(def fnarrow2 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq 'get x) 0 (case x ((post) 2) ((put) 3))))\n" + "(def fnarrow3 ((x M3)) -> i64 (ensures (>= result 0)) (if (equal x 'get) 0 (case x ((post) 2) ((put) 3))))\n" + "(def fnarrow4 ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq x 'get)) (case x ((post) 2) ((put) 3)) 0))\n" + "(def fnarrow5 ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))\n" + "(def optp1 ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))\n" + "(def optp2 ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))\n" + "(type Q2 (i64 p (<= p 10)))\n" + "(def pqsum ((x P) (y Q2)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))\n" + "(type PSub (P p (<= p 10)))\n" + "(def psub1 ((x PSub)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)\n" + "(def (idveci N) ((v (vec i64 N))) -> (vec i64 N) v)\n" + "(def (idveca a N) ((v (vec a N))) -> (vec a N) v)\n" + "(def (pickveca a N) ((x (vec a N)) (y (vec a N))) -> (vec a N) y)\n" + "(def (idi32 N) ((v (i32-vec N))) -> (i32-vec N) v)\n" + "(def (idu8 N) ((v (u8-vec N))) -> (u8-vec N) v)\n" + "(def main () -> i64 (ensures (>= result 200)) (calllit 1))\n");
}

/**
 * Wave-T12 programs that must FAIL CLOSED at extraction: a construct the model cannot discharge
 * is rejected with a clear message, never accepted vacuously.
 */
// local
function xalStT12ExtractNegs(): unknown {
  return [
    "(type Method (or 'get 'post 'put)) (def code ((m Method)) -> i64 (case m ((get) 200) ((post) 201)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((geet) 201) (t 0)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((get) 201) (t 0)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get post) 200) ((post) 201) (t 0)))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m (('get) 200) ((post) 201) (t 0)))",
    "(def code ((m sym)) -> i64 (case m ((get) 200) ((post) 201)))",
    "(type Method (or 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
    "(type Method (or 'get 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
    "(type Bad 'nil)",
    "(type Bad 't)",
    "(type Bad '(a b))",
    "(type Bad '\"s\")",
    "(type Bad '3)",
    "(def f ((v (vec 'ok))) -> i64 0)",
    "(def f ((v (map str 'ok))) -> i64 0)",
    "(def f ((v (? 'ok))) -> i64 0)",
    "(def f ((v (list 'ok))) -> i64 0)",
    "(def copyv ((a (i64-vec N))) -> i64 0)",
    "(def (f N) ((a (vec N N))) -> i64 0)",
    "(def (f N) ((a (f64-vec N))) -> (i64-vec N) a)",
    "(def (f N) ((a i64)) -> (i64-vec N) a)",
    "(def (f N) ((a (i64-vec (i64-vec N)))) -> i64 0)",
    "(def (g N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (h M) ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (g p q))",
    "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M N2) ((p (i64-vec M)) (q (i64-vec N2))) -> i64 (g p q))",
    "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def h ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (g p q))",
    "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M) ((p (i64-vec 4)) (q (i64-vec M))) -> i64 (g p q))",
    "(def f ((x (or 'ok str))) -> i64 (ensures (>= result 0)) (case x ((ok) 1)))",
    "(type NonNeg (i64 n (>= n 0))) (struct Iv (hi NonNeg)) (def bad ((v (vec Iv))) -> i64 (ensures (>= result 0)) (Iv-hi (vec-ref v 0)))",
    "(type Port (i64 p (>= p 1))) (struct Iv (hi (Port p (< p 99)))) (def mk ((x i64)) -> Iv (requires (and (>= x 1) (< x 99))) (make-Iv x))",
    "(type Port (i64 p))",
    "(type A (B b (> b 0))) (type B (A a (> a 0))) (def f ((x A)) -> i64 x)",
    "(type P (P p (> p 0))) (def f ((x P)) -> i64 x)",
    "(struct Ep (host str) (port (i64 p (>= p 1)))) (def bad ((e Ep)) -> any (vec-set e 1 99))",
    "(data Bn (Range (lo (i64 p (>= p 0))) (hi i64))) (def bad ((e Bn)) -> any (vec-set e 1 99))",
    "(type NonNeg (i64 n (>= n 0))) (struct Iv (lo NonNeg)) (def bad ((x i64)) -> Iv (let ((y 1)) (make-Iv y)))",
    "(type Q (i64 p (< p x))) (def bogus ((x Q)) -> i64 (ensures (= result 999)) 0)",
    "(type A2 (i64 p (< p q))) (type B2 (A2 q (> q 0))) (def bogus ((x B2)) -> i64 (ensures (= result 999)) 0)",
    "(type Q (i64 p (> p lo))) (def f ((lo Q)) -> i64 (ensures (= result 999)) 0)",
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def forge ((n NonNeg)) -> Bounds (let ((n -999)) (Range n n)))",
    "(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge2 ((p Prt)) -> i64 (let ((p 0)) (Ep-port (make-Ep \"ok\" p))))",
    "(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge3 ((e Ep) (p Prt)) -> i64 (let ((p 0)) (Ep-port (Ep-with-port e p))))",
    "(def (bad1 N) ((a (f64-vec N))) -> (f64-vec N) a)",
    "(def (bad2 N) ((a (f64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
    "(def (bad3 N) ((a (i64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
    "(def (bad4 N M) ((a (f64-vec N)) (b (f64-vec M))) -> (f64-vec N) b)",
    "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (badc M K) ((p (f64-vec M)) (q (f64-vec K))) -> i64 (let ((x p) (y q)) (dot x y)))",
    "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def badc2 ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (let ((x p) (y q)) (dot x y)))",
    "(def (dotm N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def badc3 ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (dotm p q))",
    "(type Method (or 'get 'post)) (def f1 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((geet) 201) ((post) 202))))",
    "(type Method (or 'get 'post)) (def f2 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((get) 201) ((post) 202))))",
    "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2))",
    "(def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2))",
    "(def (h N) ((a (i64-vec N))) -> N a)",
    "(def f ((x (or 'get 'get))) -> i64 0)",
    "(def f ((x (or 'ok 'ok str))) -> i64 0)",
    "(struct S (m (or 'get 'get)))",
    "(def f ((x (or 'get 'GET))) -> i64 0)",
    "(def f ((v (vec (or 'get 'post)))) -> i64 0)",
    "(def f ((v (? (or 'get 'post)))) -> i64 0)",
    "(def f ((v (map str (or 'get 'post)))) -> i64 0)",
    "(def f ((x (or (or 'get 'post) 'put))) -> i64 0)",
    "(def f ((x (or (or 'get 'post) 'get))) -> i64 0)",
    "(def f ((x (i64 p (> p 0)))) -> i64 (ensures (> result 0)) x)",
    "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
    "(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
    "(type P (P p (> p 0)))",
    "(type Prt (i64 pv (>= pv 1))) (struct Ep (port Prt)) (def bad ((e Ep)) -> any (put e 0 99))",
    "(def (oobx N) ((a (i64-vec N)) (i i64)) -> int (requires (>= i 0)) (i64-vec-ref a i))",
    "(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
    "(def badoptbool ((x i64)) -> (? bool) (ensures (not (null result))) (> x 5))"
  ];
}

/** Wave-T12 programs that must extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel. */
// local
function xalStT12KernelNegs(): unknown {
  return [
    "(type Method (or 'get 'post 'put 'delete)) (def code ((m Method)) -> i64 (ensures (>= result 205)) (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))",
    "(type Ok 'ok) (def bad ((x Ok)) -> i64 (ensures (= result 1)) 0)",
    "(type Method (or 'get 'post)) (def bad ((m Method)) -> i64 (ensures (>= result 2)) (case m ((get) 1) (t 3)))",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (def bad ((x Port2)) -> i64 (ensures (>= result 2)) x)",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type PrivPort (Port2 q (<= q 1023))) (def bad ((x PrivPort)) -> i64 (ensures (<= result 1022)) x)",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad () -> Endpoint (make-Endpoint \"ok\" 0))",
    "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def bad () -> Interval (make-Interval 0 -1))",
    "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def bad () -> Bounds (Range 0 -1))",
    "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad ((e Endpoint)) -> Endpoint (Endpoint-with-port e 0))",
    "(def (oob N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len a)))) (ensures (= result 0)) (i64-vec-ref b i))",
    "(def (cpv N) ((a (i64-vec N)) (b (i64-vec N))) -> (i64-vec N) (ensures (= (i64-vec-len result) 7)) b)",
    "(def (cpv2 N) ((a (i64-vec N))) -> (i64-vec N) (ensures (> (i64-vec-len result) (i64-vec-len a))) a)",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code 'delete))",
    "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code (if (fx> y 0) 'get 'delete)))",
    "(type Ok 'ok) (def okid ((x Ok)) -> Ok x) (def bad () -> Ok (okid 'nope))",
    "(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (ensures (>= result 3)) (if (eq x 'get) 3 (case x ((post) 2) ((put) 3))))",
    "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def badop ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 p))",
    "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bador ((x i64)) -> (? Port) x)",
    "(def (badvec N M) ((a (vec i64 N)) (b (vec i64 M))) -> (vec i64 N) b)",
    "(def (badi32 N M) ((a (i32-vec N)) (b (i32-vec M))) -> (i32-vec N) b)",
    "(def (badu8 N M) ((a (u8-vec N)) (b (u8-vec M))) -> (u8-vec N) b)"
  ];
}

/**
 * Prepares the Wave-T12 suite: the positive file, the fail-closed rejections, and the programs
 * whose deliberately false contracts the live kernel must refute.
 */
// local
/** @caps !fs */
function xalStPrepT12(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  const negs = xalStT12ExtractNegs();
  const allRej = xalStAllRejectedP(negs);
  const rejCnt = xalProperListLen(negs);
  const pres = xalParseLisp(xalStT12PosSrc());
  if ((allRej === null)) {
    return [sym("done"), null, "T12 negative extraction case was not rejected"];
  } else if ((head(pres) === null)) {
    return [sym("done"), null, tail(pres)];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "T12TypesTest", usePre);
    if ((ok === null)) {
      return [sym("done"), null, ("T12 positive suite failed to extract: " + leanCode)];
    } else {
      const p = (tmpDir + "/t12_types.lean");
      const thms = xalStCountOcc(leanCode, "\ntheorem ", 0n, 0n);
      const hasModel = (
        al_truthy(xalStrContainsP(leanCode, "theorem code_spec"))
          ? (
            al_truthy(xalStrContainsP(leanCode, "__xal_var_m = (AVal.sym \"delete\")"))
              ? (
                al_truthy(xalStrContainsP(leanCode, "__xal_var_m = (AVal.sym \"put\")"))
                  ? (
                    al_truthy(xalStrContainsP(leanCode, "theorem okid_spec"))
                      ? (
                        al_truthy(xalStrContainsP(leanCode, "theorem catchall_spec"))
                          ? (
                            al_truthy(xalStrContainsP(leanCode, "theorem pairkeys_spec"))
                              ? (
                                al_truthy(xalStrContainsP(leanCode, "theorem clamp1_spec"))
                                  ? (
                                    al_truthy(xalStrContainsP(leanCode, "theorem clamp2_spec"))
                                      ? (
                                        al_truthy(xalStrContainsP(leanCode, "theorem privok_spec"))
                                          ? (
                                            al_truthy(xalStrContainsP(leanCode, "theorem mkep_spec"))
                                              ? (
                                                al_truthy(xalStrContainsP(leanCode, "theorem epport_spec"))
                                                  ? (
                                                    al_truthy(xalStrContainsP(leanCode, "theorem epdown_spec"))
                                                      ? (
                                                        al_truthy(xalStrContainsP(leanCode, "theorem mkiv_spec"))
                                                          ? (
                                                            al_truthy(xalStrContainsP(leanCode, "theorem ivhi_spec"))
                                                              ? (
                                                                al_truthy(xalStrContainsP(leanCode, "theorem setport_spec"))
                                                                  ? (
                                                                    al_truthy(xalStrContainsP(leanCode, "theorem mkb_spec"))
                                                                      ? (
                                                                        al_truthy(xalStrContainsP(leanCode, "theorem at2_spec"))
                                                                          ? (
                                                                            al_truthy(xalStrContainsP(leanCode, "theorem pid1_spec"))
                                                                              ? (
                                                                                al_truthy(xalStrContainsP(leanCode, "theorem t12m_pid2_spec"))
                                                                                  ? (
                                                                                    al_truthy(xalStrContainsP(leanCode, "def mixal "))
                                                                                      ? (
                                                                                        al_truthy(xalStrContainsP(leanCode, "theorem code2_spec"))
                                                                                          ? (
                                                                                            al_truthy(xalStrContainsP(leanCode, "theorem mkboxed_spec"))
                                                                                              ? (
                                                                                                al_truthy(xalStrContainsP(leanCode, "theorem copyv_spec"))
                                                                                                  ? (
                                                                                                    al_truthy(xalStrContainsP(leanCode, "theorem u8at_spec"))
                                                                                                      ? (
                                                                                                        al_truthy(xalStrContainsP(leanCode, "theorem fok_spec"))
                                                                                                          ? (
                                                                                                            al_truthy(xalStrContainsP(leanCode, "theorem f32ok_spec"))
                                                                                                              ? (
                                                                                                                al_truthy(xalStrContainsP(leanCode, "theorem callsym_spec"))
                                                                                                                  ? (
                                                                                                                    al_truthy(xalStrContainsP(leanCode, "theorem calllit_spec"))
                                                                                                                      ? (
                                                                                                                        al_truthy(xalStrContainsP(leanCode, "theorem callbr_spec"))
                                                                                                                          ? (
                                                                                                                            al_truthy(xalStrContainsP(leanCode, "theorem main_spec"))
                                                                                                                              ? (
                                                                                                                                al_truthy(xalStrContainsP(leanCode, "(okid_typed (AVal.sym \"ok\"))"))
                                                                                                                                  ? (
                                                                                                                                    al_truthy(xalStrContainsP(leanCode, "(code_typed (AVal.sym \"post\"))"))
                                                                                                                                      ? xalStrContainsP(leanCode, "def litv_typed")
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
                  )
                  : null
              )
              : null
          )
          : null
      );
      const noFalseKey = al_bool((!(al_truthy(xalStrContainsP(leanCode, "inductive Method")))));
      const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(leanCode, "sorry")))));
      const nr = (() => {
        writeFile(p, leanCode);
        return xalStPrepNegBatches(xalStT12KernelNegs(), tmpDir, "T12Neg", 0n, null, null);
      })();
      return [
        sym("run"),
        cons(["t12_types", p], head(nr)),
        [p, dcnt, rejCnt, noSorrySrc, hasModel, thms, tail(nr), noFalseKey]
      ];
    }
  }
}

/**
 * Checks the live Lean 4.36.0 results for the Wave-T12 suite: singleton symbol unions, polymorphic
 * length-indexed vectors and refinement invariants proved with 0 sorry and 0 warnings, every
 * fail-closed case rejected at extraction, and every false contract refuted by the kernel.
 */
// local
/** @caps (!io !exec) */
function xalStFinishT12(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("t12-symunion-vlen-refine-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("t12-symunion-vlen-refine-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const p = al_at(st, 0n);
    const dcnt = al_at(st, 1n);
    const rejCnt = al_at(st, 2n);
    const noSorrySrc = al_at(st, 3n);
    const hasModel = al_at(st, 4n);
    const thms = al_at(st, 5n);
    const nkeys = al_at(st, 6n);
    const noFalseKey = al_at(st, 7n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "t12_types", p, usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const kernOk = xalStTaNegsRefutedP(leanBin, tmpDir, resMap, nkeys, usePre);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(noSorrySrc)
            ? (
              al_truthy(noSorryAx)
                ? (
                  al_truthy(noWarn)
                    ? (al_truthy(hasModel) ? (al_truthy(noFalseKey) ? kernOk : null) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xalStReport(
      "t12-symunion-vlen-refine-lean4",
      pass,
      (
        al_truthy(pass)
          ? ("exit=0 sorry=0 warnings=0 theorems=" + al_str(thms) + " defuns=" + al_str(dcnt) + " rejected=" + al_str(rejCnt) + " kernel_refuted=" + al_str(xalProperListLen(xalStT12KernelNegs())))
          : ("rc=" + al_str(rc) + " warn_ok=" + (al_truthy(noWarn) ? "t" : "nil") + " has_model=" + (al_truthy(hasModel) ? "t" : "nil") + " no_false_key=" + (al_truthy(noFalseKey) ? "t" : "nil") + " kernel_refuted=" + (al_truthy(kernOk) ? "t" : "nil") + " err=" + err + " out=" + out)
      )
    );
  }
}

