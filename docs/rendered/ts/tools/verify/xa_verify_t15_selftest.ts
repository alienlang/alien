// [Alien pure view (ts) | 14 fns, 0 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

/** Shared trait prelude: a two-parameter trait with two concrete impls in both directions. */
// local
function xanStT15Conv(): string {
  return ("(trait (Convert a b) (convert ((x a)) -> b))" + " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))" + " (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))");
}

/** Shared associated-type prelude: a parameterized impl over lists and a concrete impl, each binding Elem. */
// local
function xanStT15Seq(): string {
  return ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem)))" + " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs))" + " (def seq-nil ((xs (list a))) -> (? a) nil))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil))");
}

/** Shared record prelude: a refined port, a closed record with required, nullable and optional keys. */
// local
function xanStT15Cfg(): string {
  return ("(type Port (i64 p (and (>= p 1) (<= p 65535))))" + " (type Config (record (:host i64) (:port Port) (:tls (? bool)) (:timeout :opt i64)))");
}

/** Wave-T15 positives: every program must verify. */
// local
function xanStT15Good(): unknown {
  const c = xanStT15Conv();
  const s = xanStT15Seq();
  const r = xanStT15Cfg();
  return [
    (c + " (def demo () -> bool (let (((s bool) (convert 42))) s))"),
    (c + " (trait (Show a) (shw ((x a)) -> i64)) (impl (Show i64) (def shw ((x i64)) -> i64 x))" + " (def demo ((x i64)) -> bool (if (> (shw x) 0) (convert x) nil))"),
    (c + " (def demo ((b bool)) -> i64 (ensures (>= result 0)) (convert b))"),
    (c + " (def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x)) (def demo () -> bool (to2 5))"),
    (c + " (def demo () -> bool (convert 7))"),
    (c + " (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z)))" + " (impl (Bij i64 bool)) (def u () -> bool (back 3 t))"),
    (s + " (def u ((xs (list i64))) -> i64 (ensures (>= result 0)) (seq-len xs))"),
    (s + " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))" + " (def u ((xs (list i64))) -> i64 (sum-seq xs))"),
    (s + " (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h)))" + " (def u ((xs (list i64))) -> i64 (first-or xs 0))"),
    ("(trait (Sz a) (sz ((x a)) -> i64)) (impl (Sz i64) (def sz ((x i64)) -> i64 1))" + " (def (g a :where (Sz a)) ((x a)) -> i64 (sz x)) (def u () -> i64 (g 3))"),
    (r + " (def h ((c Config)) -> i64 (get c ':host))"),
    (r + " (def p ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port))"),
    (r + " (def tm ((c Config)) -> i64 (get-or c ':timeout 5000))"),
    (r + " (def tm ((c Config)) -> bool (has c ':timeout))"),
    (r + " (def s ((c Config)) -> Config (put c ':port 443))"),
    (r + " (def s ((c Config)) -> Config (put c ':timeout 9))"),
    (r + " (def s ((c Config)) -> Config (del c ':timeout))"),
    (r + " (def n ((c Config)) -> i64 (ensures (>= result 3)) (len c))"),
    (r + " (def mk () -> Config (map ':host 1 ':port 8080 ':tls nil))" + " (def u () -> i64 (ensures (= result 8080)) (get (mk) ':port))"),
    ("(type A (record (:x i64) (:y i64))) (type B (record (:y i64)))" + " (def m ((a A) (b B)) -> A (map-merge a b))"),
    ("(type In (record (:z i64))) (type Out (record (:i In)))" + " (def z ((o Out)) -> In (get o ':i))")
  ];
}

/** Wave-T15 negatives: each must be rejected, and for the expected reason (`(source . message-substring)`). */
// local
function xanStT15Bad(): unknown {
  const c = xanStT15Conv();
  const s = xanStT15Seq();
  const r = xanStT15Cfg();
  return [
    cons((c + " (def demo () -> any (convert 42))"), "cannot determine type parameter b"),
    cons((c + " (def demo () -> i64 (convert \"s\"))"), "do not implement trait convert"),
    cons(
      (c + " (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def ok ((x a) (y b)) -> bool t)) (impl (Bij i64 str))"),
      "required by the impl of bij"
    ),
    cons(
      "(trait (D a b) (def dd ((x a) (y b)) -> i64 1))",
      "default method dd of trait d has zero checked instances"
    ),
    cons(
      ("(type Flags (record (:flag :opt bool))) (def ub ((f Flags)) -> i64 (requires (has f ':flag))" + " (requires (null (get f ':flag))) (ensures (= result 1)) (if (null (get-or f ':flag t)) 0 1))"),
      "could not prove ensures in ub"
    ),
    cons(
      "(type Cfg (record (:timeout :opt i64))) (def bad-put ((c Cfg)) -> Cfg (put c ':timeout nil))",
      "Type mismatch in let binding __xan_ov"
    ),
    cons(
      "(type Cfg (record (:timeout :opt i64))) (def bad-lit () -> Cfg (map ':timeout nil))",
      "Type mismatch in let binding __xan_ov"
    ),
    cons(
      ("(type R (record (:x i64))) (def bad-bind () -> i64 (ensures (= result 10)) (let (((r R) (map ':x 10)))" + " (bind (get y) (values (lambda (m k) 999) 1) (get r ':x))))"),
      "record value passed to get"
    ),
    cons(
      ("(trait (T a b) (def m ((x a) (y b)) -> i64 (ensures (= result 999)) 0))" + " (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 (ensures (= result 999)) 999)) (def demo () -> i64 (m 1 t))"),
      "default method m of trait t has zero checked instances"
    ),
    cons(
      "(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def mk () -> Outer (map ':in (map ':port 0)))",
      "record with refined fields nested in record field :in"
    ),
    cons(
      ("(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1))" + " (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2)) (def demo ((x I)) -> i64 (ensures (= result 2)) (cv x t))"),
      "names a type alias"
    ),
    cons(
      ("(trait (T1 a b) (:type Elem) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (:type Elem) (foo ((x a) (y b)) -> i64))" + " (impl (T1 i64 bool) (:type Elem i64) (def foo ((x i64) (y bool)) -> i64 1))" + " (impl (T2 i64 bool) (:type Elem bool) (def foo ((x i64) (y bool)) -> i64 2)) (def demo () -> i64 (foo 1 t))"),
      "method foo is declared by traits t1 and t2"
    ),
    cons(
      ("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))" + " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))" + " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"),
      "do not implement trait wrap"
    ),
    cons(
      "(type Cfg (record (:host i64))) (def del-missing ((c Cfg)) -> Cfg (del c ':nonexistent))",
      "record has no key :nonexistent to delete"
    ),
    cons("(trait (C a b) (f ((x a)) -> i64))", "does not mention type parameter b"),
    cons("(trait (C a a) (f ((x a)) -> a))", "declares type parameter a twice"),
    cons("(trait (C a :b) (f ((x a)) -> a))", "keyword :b is not a type parameter"),
    cons(
      "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))",
      "overlapping impls of trait c"
    ),
    cons(
      "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (a b) (C a b) (def f ((x a) (y b)) -> i64 1))",
      "must anchor at least one position"
    ),
    cons(
      "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (a) (C (pair a a) i64) (def f ((x (pair a a)) (y i64)) -> i64 1))",
      "occurs twice in the target"
    ),
    cons(
      "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1))",
      "expects 2 type arguments, got 1"
    ),
    cons(
      (c + " (trait (D a b) (dd ((x a)) -> b)) (def (ok1 a b :where (Convert a b)) ((x a)) -> b (convert x))" + " (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"),
      "zero has zero checked instances"
    ),
    cons(
      "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (a) (Seq (vec a)) (:type Elem a) (def n ((xs (vec a))) -> i64 0))",
      "has zero checked instances"
    ),
    cons(
      "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))",
      "does not bind associated type elem"
    ),
    cons(
      "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem bool) (:type Foo i64) (def n ((xs i64)) -> i64 0))",
      "foo is not an associated type"
    ),
    cons(
      "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))",
      "Unmodelled associated type binding"
    ),
    cons(
      (s + " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))" + " (def u ((xs (list bool))) -> i64 (sum-seq xs))"),
      "is bool, but sum-seq requires i64"
    ),
    cons(
      (s + " (def (g c :where (Seq c)) ((e (Elem c))) -> i64 1)"),
      "type parameter c of g is not determined"
    ),
    cons(
      (s + " (trait (Sz a) (sz ((x a)) -> i64)) (def (g c :where (Sz c)) ((xs c) (e (Elem c))) -> i64 1)"),
      "requires a (seq c) constraint"
    ),
    cons((c + " (def (g a :where) ((x a)) -> i64 1)"), ":where needs at least one constraint"),
    cons("(trait (| c| a) (f ((x a)) -> a))", "names may not start with a space"),
    cons("(trait (C a) (:type | e|) (f ((x a)) -> a))", "names may not start with a space"),
    cons((r + " (def g ((c Config)) -> any (get c ':prot))"), "record has no key :prot"),
    cons(
      (r + " (def g ((c Config)) -> Config (del c ':host))"),
      "cannot delete required record key :host"
    ),
    cons((r + " (def g ((c Config) (k sym)) -> any (get c k))"), "dynamic key"),
    cons((r + " (def g () -> Config (map ':host 1 ':tls nil))"), "missing required key :port"),
    cons(
      (r + " (def g () -> Config (map ':host 1 ':port 80 ':tls nil ':x 1))"),
      "closed record does not accept key :x"
    ),
    cons("(def g ((c (record (:a i64) (:a i64)))) -> i64 1)", "duplicate record key :a"),
    cons("(def g ((c (record (a i64)))) -> i64 1)", "record key must be a keyword symbol"),
    cons("(def g ((c (record (:a)))) -> i64 1)", "malformed record field"),
    cons("(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)", "nested inside a container"),
    cons(
      "(type Port (i64 p (> p 0))) (def g ((c (record (:a (list Port))))) -> i64 1)",
      "Wave-T12 type nested inside record field"
    ),
    cons((r + " (def g ((f (fn () any))) -> any (get (funcall f) ':host))"), "closure result"),
    cons(
      "(def g ((x any)) -> i64 (let (((c (record (:a i64))) x)) (get c ':a)))",
      "cannot cast an untyped value"
    ),
    cons((r + " (def g ((c Config)) -> any (print c))"), "record value passed to print"),
    cons(
      "(def g ((c (record (:a i64) &open))) -> any (get c ':b))",
      "undeclared key :b of an open record"
    ),
    cons("(def g ((c (record (:a i64) &open r))) -> i64 1)", "row variable"),
    cons(
      (r + " (def g ((c Config)) -> i64 (ensures (>= result 1)) (get (put c ':port 0) ':port))"),
      "could not prove"
    ),
    cons((r + " (def g ((c Config)) -> Config (put c ':port 0))"), "could not prove"),
    cons(
      ("(type A (record (:x i64) (:y :opt i64))) (type B (record (:y :opt bool)))" + " (def m ((a A) (b B)) -> A (map-merge a b))"),
      "map-merge joins key :y at two types"
    ),
    cons("(type D (record (:z i64) &open)) (def g ((d D)) -> i64 (len d))", "len of an open record"),
    cons(
      "(def __xan_rec_x () -> i64 (let ((c 1)) c)) (def g ((c (record (:a i64)))) -> i64 1)",
      "Reserved verifier name"
    ),
    cons(
      "(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))",
      "a structural record type cannot be an impl target"
    )
  ];
}

/** Shared module prelude (OM6): the two-parameter trait declared and exported inside a module. */
// local
function xanStT15Mcv(): string {
  return ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))" + " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))" + " (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))");
}

/** Shared module prelude (OM6): an associated type declared, bound and exported inside a module. */
// local
function xanStT15Msq(): string {
  return ("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))");
}

/** Module-scoped Wave-T15 positives (OM6): flattened exactly as the compiler does, each verifies as its flat twin. */
// local
function xanStT15ModGood(): unknown {
  const c = xanStT15Mcv();
  const s = xanStT15Msq();
  return [
    ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))) " + "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h)))) " + "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool))) " + "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s))) " + "(import cv) " + "(import sq) " + "(import bj) " + "(import m2) " + "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b)) " + "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs)) " + "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs)) " + "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0)) " + "(def demo4 () -> bool (back 3 t)) " + "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))"),
    (c + " (import cv :as k) (def (to2 a b :where (k/Convert a b)) ((x a)) -> b (k/convert x)) (def demo () -> bool (to2 5))"),
    (s + " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))" + " (def f () -> i64 (ensures (= result 1)) (g 3))"),
    ("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))" + " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))" + " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)" + " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 5)) (g n t))"),
    ("(module w (export Show shw Wrap wrp) (trait (Show a) (shw ((x a)) -> i64)) (impl (Show i64) (def shw ((x i64)) -> i64 x))" + " (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42)))" + " (import w) (def demo ((n i64)) -> i64 (ensures (= result 42)) (wrp n))"),
    ("(module cv (export Conv conv) (trait (Conv a b) (conv ((x a)) -> b)) (impl (a) (Conv (list a) i64) (def conv ((x (list a))) -> i64 (len x)))" + " (impl (Conv i64 bool) (def conv ((x i64)) -> bool (> x 0)))) (import cv) (def f ((xs (list bool))) -> i64 (ensures (>= result 0)) (conv xs))"),
    ("(module u (export one) (def one () -> i64 1)) (import u) (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))" + " (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 (one))) (def (g c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (hd xs))" + " (def f () -> i64 (ensures (= result 1)) (g 5))")
  ];
}

/**
 * Module-scoped Wave-T15 negatives (OM6): flattening accepts nothing the flat passes would refuse, and module
 * visibility still applies to traits and associated types (`(source . message-substring)`).
 */
// local
function xanStT15ModBad(): unknown {
  const c = xanStT15Mcv();
  const s = xanStT15Msq();
  return [
    cons(
      (c + " (import cv) (def demo ((b bool)) -> i64 (ensures (>= result 2)) (convert b))"),
      "could not prove ensures in demo"
    ),
    cons(
      (c + " (import cv) (def demo () -> any (convert 42))"),
      "cannot determine type parameter b of trait cv__convert"
    ),
    cons(
      (s + " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))" + " (def f () -> i64 (ensures (= result 4)) (g 3))"),
      "could not prove ensures in f"
    ),
    cons(
      (s + " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"),
      "g has zero checked instances"
    ),
    cons(
      (s + " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"),
      "does not bind associated type sq__elem"
    ),
    cons(
      (s + " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 (len xs)))" + " (def z ((s str)) -> i64 (ensures (>= result 1)) (seq-len s))) (import m2)"),
      "could not prove ensures in m2__z"
    ),
    cons(
      ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"),
      "'seq' is not exported by module sq"
    ),
    cons(
      ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"),
      "'elem' is not exported by module sq"
    ),
    cons(
      "(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))",
      "method m__f of trait m__c does not mention type parameter b"
    ),
    cons(
      "(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))",
      "trait m__c expects 2 type arguments, got 1"
    ),
    cons(
      "(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))",
      "malformed associated type in module m"
    )
  ];
}

/** Every negative is rejected with a message containing its expected substring; returns `(cons ok count-or-detail)`. */
// local
/** @caps (!try) */
function xanStT15AllBad(cases: unknown, n: bigint): unknown {
  if ((cases === null)) {
    return cons(true, n);
  } else {
    const r = xanVerifySource(head(head(cases)));
    if (al_truthy(head(r))) {
      return cons(null, ("accepted: " + head(head(cases))));
    } else if ((!(al_truthy(xanStrContainsP(tail(r), tail(head(cases))))))) {
      return cons(null, ("wrong reason (" + tail(r) + ") for: " + head(head(cases))));
    } else {
      return xanStT15AllBad(tail(cases), al_wrap((n + 1n)));
    }
  }
}

/** Every positive verifies; returns `(cons ok count-or-detail)`. */
// local
/** @caps (!try) */
function xanStT15AllGood(srcs: unknown, n: bigint): unknown {
  if ((srcs === null)) {
    return cons(true, n);
  } else {
    const r = xanVerifySource(head(srcs));
    if (al_truthy(head(r))) {
      return xanStT15AllGood(tail(srcs), al_wrap((n + 1n)));
    } else {
      return cons(null, (tail(r) + " in: " + head(srcs)));
    }
  }
}

/** T9C abstract-body soundness positives for Wave-T15 generics and binderless refined caller-TV returns. */
// local
function xanStT15T9cGood(): unknown {
  const cv = "(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))";
  const sq = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))";
  const ord = "(trait (Ord a) (cmp ((x a) (y a)) -> i64)) (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 (if (> x y) 1 0))))";
  return [
    (cv + " (def (ok a :where (Convert a i64)) ((x a)) -> i64 (convert x)) (def f () -> i64 (ok 7))"),
    (sq + " (def (ok1 c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0)) (def f ((b Box)) -> i64 (ok1 b))"),
    (sq + " (def (ok2 c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f ((b Box)) -> i64 (ok2 b))"),
    (ord + " (def (k (a Ord)) ((x a) (y a)) -> (a (>= 0 0)) y) (def f () -> i64 (k 1 2))"),
    (ord + " (def (k (a Ord)) ((x a) (y a)) -> (a (>= (cmp result x) 0)) x) (def f () -> i64 (k 1 2))"),
    (sq + " (def (ok3 c :where (Seq c)) ((xs c) (m (map sym str))) -> (Elem c) (match m ((record (:path (: p str)) &open) (seq-at xs (len p))) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    (sq + " (def (ok4 c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: s str) (seq-at xs (len s))) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    (sq + " (def (ok5 c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m (seq-at xs x) (seq-at xs 0))) (def main () -> i64 0)"),
    (sq + " (type R (record (:a i64) (:b i64))) (def (ok6 c :where (Seq c)) ((xs c) (r R)) -> (Elem c) (match r ((record (:a x) (:b y)) (seq-at xs x)))) (def main () -> i64 0)")
  ];
}

/**
 * T9C abstract-body soundness negatives for multi-parameter and associated-type Wave-T15 generics, plus native byte
 * scans whose fixed i64 result is returned as the type variable (rejected by the audit, not by a later instance).
 */
// local
function xanStT15T9cBad(): unknown {
  const cv = "(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))";
  const sh = "(trait (Sh a) (shw ((x a)) -> str)) (impl (Sh i64) (def shw ((x i64)) -> str \"i\"))";
  const sq = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))";
  const sq7 = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))";
  return [
    cons(
      (cv + " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"),
      "Trait error: return in constrained generic bad expected i64, got a"
    ),
    cons(
      (cv + " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"),
      "Trait error: return in constrained generic bad expected i64, got b"
    ),
    cons(
      (cv + " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"),
      "Trait error: return in constrained generic bad expected b, got a"
    ),
    cons(
      (cv + " (def (bad a :where (Convert a i64)) ((x a)) -> (i64 (>= result 0)) x) (def f () -> i64 (bad 7))"),
      "Trait error: return in constrained generic bad expected i64, got a"
    ),
    cons(
      (sq + " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"),
      "Trait error: return in constrained generic bad expected i64, got __xat_at_elem_c"
    ),
    cons(
      (sq + " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"),
      "Trait error: call argument in constrained generic bad expected i64, got __xat_at_elem_c"
    ),
    cons(
      (sq + " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"),
      "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"
    ),
    cons(
      (sq + " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0)) (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"),
      "Trait error: return in constrained generic bad expected i64, got __xat_at_elem_c"
    ),
    cons(
      (sq + " (def (bad c d :where (Seq c) (Seq d)) ((xs c) (ys d)) -> (Elem d) (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7) (make-Box 8)))"),
      "Trait error: return in constrained generic bad expected __xat_at_elem_d, got __xat_at_elem_c"
    ),
    cons(
      ("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))" + " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))" + " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"),
      "Trait error: call argument in constrained generic bad expected b, got a"
    ),
    cons(
      (sq7 + " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
      "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"
    ),
    cons(
      (sq7 + " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
      "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"
    ),
    cons(
      (sq7 + " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)"),
      "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"
    ),
    cons(
      (sh + " (def (bad (a Sh)) ((x a) (s str)) -> a (bytes-find-byte s 0 60)) (def f () -> i64 (bad 1 \"<\"))"),
      "Trait error: return in constrained generic bad expected a, got i64"
    ),
    cons(
      (sh + " (def (bad (a Sh)) ((x a) (s str)) -> a (bytes-find-html-special s 0)) (def f () -> i64 (bad 1 \"<\"))"),
      "Trait error: return in constrained generic bad expected a, got i64"
    )
  ];
}

/**
 * Wave-T15 suite: positives verify, negatives fail for their own reason, counted proofs ran, and the equivalence
 * checker never certifies an unsound literal-get fold.
 */
/** @caps (!io !try) */
export function xanStT15TraitsRecords(): unknown {
  const gr = xanStT15AllGood(xanAppendFast(xanStT15Good(), xanAppendFast(xanStT15ModGood(), xanStT15T9cGood())), 0n);
  const br = xanStT15AllBad(xanAppendFast(xanStT15Bad(), xanAppendFast(xanStT15ModBad(), xanStT15T9cBad())), 0n);
  const cnt = xanVerifySource((xanStT15Cfg() + " (def p ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port))"));
  const cnt2 = xanVerifySource((xanStT15Conv() + " (def demo ((b bool)) -> i64 (ensures (>= result 0)) (convert b))"));
  const eqb = xanVerifyOptEquiv(
    "(def f ((x any)) -> any (get (map ':a 1 ':b (car x)) ':a))",
    "(def f ((x any)) -> any 1)"
  );
  const ok = (
    al_truthy(head(gr))
      ? (
        al_truthy(head(br))
          ? (al_truthy(head(cnt)) ? (al_truthy(head(cnt2)) ? al_bool((head(eqb) === null)) : null) : null)
          : null
      )
      : null
  );
  const ok15 = xanStReport(
    "t15-traits-records",
    ok,
    ((!al_truthy(head(gr))) ? ("positive suite failed: " + al_str(tail(gr))) : ((!al_truthy(head(br))) ? ("negative suite failed: " + al_str(tail(br))) : ((!al_truthy(head(cnt))) ? ("counted record positive failed: " + al_str(tail(cnt))) : ((!al_truthy(head(cnt2))) ? ("counted trait positive failed: " + al_str(tail(cnt2))) : (al_truthy(head(eqb)) ? "an unsound literal-get fold was certified as equivalent" : ("positive=" + al_str(tail(gr)) + " rejected=" + al_str(tail(br)) + "/" + al_str(tail(br)) + " record_vcs=" + al_str(al_at(tail(cnt), 3n)) + " record_kernel_certs=" + al_str(al_at(tail(cnt), 4n)) + " trait_vcs=" + al_str(al_at(tail(cnt2), 3n)) + " trait_kernel_certs=" + al_str(al_at(tail(cnt2), 4n)) + " equiv_unsound_rejected=1/1"))))))
  );
  return (al_truthy(ok15) ? xanStT18bEffTraitsDyn() : null);
}

