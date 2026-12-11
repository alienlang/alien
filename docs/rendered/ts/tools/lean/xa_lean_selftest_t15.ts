// [Alien pure view (ts) | 19 fns, 0 structs | 6 effectful]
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * The Wave-T15 positive program: records with required, nullable and optional keys (the refined `Config` shape is
 * declared for its predicates; refined fields at a def boundary fail closed in alien-lean), an open record,
 * a two-parameter trait with a return-only parameter, an associated type through a parameterized impl, and
 * constrained generics with an equality constraint.
 */
// local
function xalStT15PosSrc(): string {
  return ("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))\n" + "(type Opn (record (:host str) &open))\n" + "(type Cfg (record (:host str) (:port i64) (:tls (? bool)) (:timeout :opt i64)))\n" + "(def endpoint ((c Cfg)) -> str (get c ':host))\n" + "(def portof ((c Cfg)) -> i64 (get c ':port))\n" + "(def tmo ((c Cfg)) -> any (get-or c ':timeout 5000))\n" + "(def has-tmo ((c Cfg)) -> bool (has c ':timeout))\n" + "(def secure ((c Cfg)) -> Cfg (put c ':port 443))\n" + "(def drop-tmo ((c Cfg)) -> Cfg (del c ':timeout))\n" + "(def mk ((c Cfg)) -> Cfg c)\n" + "(def via ((c Cfg)) -> str (let (((d Cfg) (mk c))) (get (put d ':port 1) ':host)))\n" + "(def opn-host ((o Opn)) -> str (get o ':host))\n" + "(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))\n" + "(impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))\n" + "(def demo1 () -> bool (let (((s bool) (convert 42))) s))\n" + "(def demo2 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n" + "(def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x))\n" + "(def demo3 () -> bool (to2 5))\n" + "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))\n" + "(impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))\n" + "(impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))\n" + "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))\n" + "(def demo4 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n" + "(trait (Ord2 a) (cmp2 ((x a) (y a)) -> i64))\n" + "(impl (Ord2 i64) (def cmp2 ((x i64) (y i64)) -> i64 (- x y)))\n" + "(def (refret-ok (a Ord2)) ((x a) (y a)) -> (a (>= (cmp2 result x) 0)) x)\n" + "(def demo5 () -> i64 (refret-ok 3 1))\n" + "(trait (Seq2 c) (:type Elem2) (seq2-at ((xs c) (i i64)) -> (Elem2 c)))\n" + "(struct Box2 (v i64))\n" + "(impl (Seq2 Box2) (:type Elem2 i64) (def seq2-at ((b Box2) (i i64)) -> i64 7))\n" + "(def (t18a-rec-ok c :where (Seq2 c)) ((xs c) (m (map sym str))) -> (Elem2 c) (match m ((record (:path (: p str)) &open) (seq2-at xs (len p))) (_ (seq2-at xs 0))))\n" + "(def (t18a-ty-ok c :where (Seq2 c)) ((xs c) (v any)) -> (Elem2 c) (match v ((: s str) (seq2-at xs (len s))) (_ (seq2-at xs 0))))\n" + "(def (t18a-ifm-ok c :where (Seq2 c)) ((xs c) (m (map sym i64))) -> (Elem2 c) (if-match (record (:a x) &open) m (seq2-at xs x) (seq2-at xs 0)))\n");
}

/** Wave-T15 programs every one of which must be REJECTED at extraction (each fail-closed path). */
// local
function xalStT15ExtractNegs(): unknown {
  const cfg = "(type Config (record (:host str) (:port i64) (:timeout :opt i64)))";
  const cv = ("(trait (Convert a b) (convert ((x a)) -> b))" + " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))");
  return [
    (cfg + " (def g ((c Config) (k sym)) -> any (get c k))"),
    (cfg + " (def g ((c Config)) -> any (get c ':prot))"),
    (cfg + " (def g ((c Config)) -> Config (put c ':prot 1))"),
    (cfg + " (def g ((c Config)) -> Config (del c ':host))"),
    (cfg + " (def g ((c Config)) -> any (map-keys c))"),
    (cfg + " (def g ((f (fn () any))) -> any (let (((c Config) (funcall f))) (get c ':host)))"),
    (cfg + " (def g ((x any)) -> any (let (((c Config) x)) (get c ':host)))"),
    (cfg + " (def g () -> Config (map ':host \"h\"))"),
    (cfg + " (def g () -> Config (map ':host \"h\" ':port 1 ':x 2))"),
    "(def g ((o (record (:a i64) &open))) -> any (get o ':b))",
    "(def g ((o (record (:a i64) &open))) -> i64 (len o))",
    "(def g ((c (record (:a i64) (:a i64)))) -> i64 1)",
    "(def g ((c (record (a i64)))) -> i64 1)",
    "(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)",
    "(type P (i64 p (> p 0))) (def g ((c (record (:a (list P))))) -> i64 1)",
    "(def g ((c (record (:a i64) &open r))) -> i64 1)",
    "(def g ((c (record (:a (fn (i64) i64))))) -> i64 1)",
    "(trait (| c| a) (f ((x a)) -> a))",
    (cv + " (def demo () -> any (convert 42))"),
    (cv + " (trait (D a b) (dd ((x a)) -> b)) (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"),
    "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))",
    "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))",
    "(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))",
    "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))",
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))" + " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))" + " (def u ((xs (list bool))) -> i64 (sum-seq xs))"),
    "(def f ((x |__xal_rec_00 x|)) -> i64 1)",
    "(def f ((x |__xal_recref_00|)) -> i64 1)",
    "(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def use-o ((o Outer)) -> i64 1)",
    (cfg + " (def g ((c Config)) -> Config (del (put c ':port 443) ':host))"),
    "(type Opn (record (:host str) &open)) (def g ((o Opn)) -> i64 (len (put o ':host \"x\")))",
    (cfg + " (def id ((x any)) -> any x) (def g ((x any)) -> str (let (((c Config) (id x))) (get c ':host)))"),
    "(trait (T a b) (def m ((x a) (y b)) -> i64 0)) (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 999)) (def demo () -> i64 (m 1 t))",
    "(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1)) (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2))",
    ("(trait (T1 a b) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (foo ((x a) (y b)) -> i64))" + " (impl (T1 i64 bool) (def foo ((x i64) (y bool)) -> i64 1)) (impl (T2 i64 bool) (def foo ((x i64) (y bool)) -> i64 2))"),
    ("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))" + " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))" + " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"),
    ("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))" + " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"),
    ("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))" + " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"),
    ("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))" + " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"),
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" + " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" + " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"),
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" + " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" + " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"),
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" + " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" + " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"),
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" + " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" + " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0))" + " (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"),
    ("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))" + " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))" + " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"),
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" + " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))" + " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" + " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))" + " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" + " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))" + " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)")
  ];
}

/**
 * Lean name of a record shape predicate from the program's record alias (`aIsRec_<h>`, or with `ref` the refined
 * boundary guard `aIsRecRef_<h>`).
 */
// local
function xalStT15PredName(alias: string, ref: boolean, forms: unknown): string {
  const aliases = xalT15CollectAliases(forms, new Map());
  const ra = xalT15RegAliases(
    mapKeys(aliases),
    xalT15Rctx(new Map(), new Map(), new Map(), new Map(), aliases, null)
  );
  const sn = al_map_get_or(al_at(al_at(ra, 2n), 0n), alias, "");
  return ((al_truthy(ref) ? "aIsRecRef_" : "aIsRec_") + al_sub(sn, al_len(xalT15RecPfx()), al_len(sn)));
}

/** Lean map literal text over `(key . value-text)` entries. */
// local
function xalStT15Lmap(kvs: unknown): string {
  return ("(AVal.map [" + xalJoin(xalStT15LmapItems(kvs, null), ", ") + "])");
}

/** Entries of xal-st-t15-lmap. */
// local
function xalStT15LmapItems(kvs: unknown, acc: unknown): unknown {
  if ((kvs === null)) {
    return reverse(acc);
  } else {
    return xalStT15LmapItems(tail(kvs), cons(("(AVal.sym \"" + head(head(kvs)) + "\", " + tail(head(kvs)) + ")"), acc));
  }
}

/** A valid Config value (host, port, tls; timeout absent). */
// local
function xalStT15GoodCfg(): string {
  return xalStT15Lmap([
    cons(":host", "AVal.str ([104] : List UInt8)"),
    cons(":port", "AVal.int 8080"),
    cons(":tls", "AVal.nil")
  ]);
}

/**
 * Positive theorems appended to the extracted program: the shape and refined predicates accept a valid value, an
 * absent optional key is modelled as absent, and `get-or` propagates a trapping default even for a present key.
 */
// local
function xalStT15PosThms(rec: string, ref: string, opn: string): string {
  return ("theorem t15_rec_ok : " + rec + " " + xalStT15GoodCfg() + " = true := by simp\n" + "theorem t15_ref_ok : " + ref + " " + xalStT15GoodCfg() + " = true := by simp\n" + "theorem t15_rec_opt_present : " + rec + " " + xalStT15Lmap([
    cons(":host", "AVal.str ([104] : List UInt8)"),
    cons(":port", "AVal.int 1"),
    cons(":tls", "AVal.nil"),
    cons(":timeout", "AVal.int 5")
  ]) + " = true := by simp\n" + "theorem t15_open_extra_ok : " + opn + " " + xalStT15Lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":x", "AVal.int 1")]) + " = true := by simp\n" + "theorem t15_getor_trap : aMapGetOr " + xalStT15Lmap([cons(":a", "AVal.int 1")]) + " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.err \"trap\" := by simp\n" + "theorem t15_getor_present : aMapGetOr " + xalStT15Lmap([cons(":a", "AVal.int 1")]) + " (AVal.sym \":a\") (AVal.int 7) = AVal.int 1 := by simp\n" + "theorem t15_nodup_dup : aMapNoDup " + xalStT15Lmap([cons(":a", "AVal.int 1"), cons(":a", "AVal.int 2")]) + " = false := by simp\n" + "theorem t15_rec_missing_false : " + rec + " " + xalStT15Lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":tls", "AVal.nil")]) + " = false := by simp\n" + "theorem t15_ref_zero_false : " + ref + " " + xalStT15Lmap([
    cons(":host", "AVal.str ([104] : List UInt8)"),
    cons(":port", "AVal.int 0"),
    cons(":tls", "AVal.nil")
  ]) + " = false := by simp\n" + "theorem t15_open_dup_false : " + opn + " " + xalStT15Lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":host", "AVal.int 2")]) + " = false := by simp\n");
}

/** Kernel negatives: each false theorem appended to the extracted program must be refuted. */
// local
function xalStT15NegThms(rec: string, ref: string, opn: string): readonly string[] {
  return [
    ("theorem t15_neg_trap : aMapGetOr " + xalStT15Lmap([cons(":a", "AVal.int 1")]) + " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.int 1 := by simp"),
    ("theorem t15_neg_ref : " + ref + " " + xalStT15Lmap([
      cons(":host", "AVal.str ([104] : List UInt8)"),
      cons(":port", "AVal.int 0"),
      cons(":tls", "AVal.nil")
    ]) + " = true := by simp"),
    ("theorem t15_neg_missing : " + rec + " " + xalStT15Lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":tls", "AVal.nil")]) + " = true := by simp"),
    ("theorem t15_neg_extra : " + rec + " " + xalStT15Lmap([
      cons(":host", "AVal.str ([104] : List UInt8)"),
      cons(":port", "AVal.int 1"),
      cons(":tls", "AVal.nil"),
      cons(":x", "AVal.int 2")
    ]) + " = true := by simp"),
    ("theorem t15_neg_kind : " + rec + " " + xalStT15Lmap([
      cons(":host", "AVal.str ([104] : List UInt8)"),
      cons(":port", "AVal.str ([56, 48] : List UInt8)"),
      cons(":tls", "AVal.nil")
    ]) + " = true := by simp"),
    ("theorem t15_neg_dupkey : " + opn + " " + xalStT15Lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":host", "AVal.int 2")]) + " = true := by simp")
  ];
}

/** Insert theorem text before the namespace's closing `end <mod>` line. */
// local
function xalStT15Insert(code: string, mod: string, thms: string): string {
  const tail_2 = ("end " + mod + "\n");
  if (((al_len(code) >= al_len(tail_2)) &&
    al_equal(al_sub(code, al_wrap((al_len(code) - al_len(tail_2))), al_len(code)), tail_2))) {
    return (al_sub(code, 0n, al_wrap((al_len(code) - al_len(tail_2)))) + thms + "\n" + tail_2);
  } else {
    return (code + "\n" + thms + "\n");
  }
}

/** Write each negative as its own Lean file; returns the job list and the `(key . path)` pairs. */
// local
/** @caps !fs */
function xalStT15WriteNegs(negs: unknown, code: string, tmpDir: string, i: bigint, jobs: unknown, keys: unknown): unknown {
  if ((negs === null)) {
    return cons(reverse(jobs), reverse(keys));
  } else {
    const key = ("t15_neg_" + al_str(i));
    const p = (tmpDir + "/" + key + ".lean");
    writeFile(p, xalStT15Insert(code, "T15Test", head(negs)));
    return xalStT15WriteNegs(tail(negs), code, tmpDir, al_wrap((i + 1n)), cons([key, p], jobs), cons(cons(key, p), keys));
  }
}

/**
 * The module-scoped Wave-T15 positive program (OM6): multi-parameter and associated-type traits, parameterized and
 * concrete impls, a module-internal :where generic, an index-mapped :super default method in an importing module,
 * an impl of an imported trait binding `q/Elem` through an alias, and top-level :where generics over `sq/Elem`.
 */
// local
function xalStT15ModPosSrc(): string {
  return ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))\n" + "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h))))\n" + "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool)))\n" + "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s)))\n" + "(import cv)\n" + "(import sq)\n" + "(import bj)\n" + "(import m2)\n" + "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n" + "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))\n" + "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n" + "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0))\n" + "(def demo4 () -> bool (back 3 t))\n" + "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))\n");
}

/** Shared module prelude of the module negatives: an associated type declared, bound and exported in a module. */
// local
function xalStT15Msq(): string {
  return ("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))");
}

/**
 * Module-scoped Wave-T15 programs every one of which must be REJECTED at extraction: flattening accepts nothing
 * the flat passes refuse, and module visibility still applies to traits and associated types.
 */
// local
function xalStT15ModExtractNegs(): unknown {
  const s = xalStT15Msq();
  const cv = ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))" + " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))))");
  return [
    (cv + " (import cv) (def demo () -> any (convert 42))"),
    (s + " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"),
    (s + " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"),
    ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"),
    ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"),
    "(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))",
    "(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))",
    "(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))"
  ];
}

/** Module-scoped programs that extract but carry a false `ensures`: the live kernel must refute each spec theorem. */
// local
function xalStT15ModKernelNegs(): unknown {
  const s = xalStT15Msq();
  return [
    (s + " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))" + " (def f () -> i64 (ensures (= result 4)) (g 3))"),
    ("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))" + " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))" + " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)" + " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 9)) (g n t))"),
    (s + " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 7))" + " (def z ((s str)) -> i64 (ensures (= result 8)) (seq-len s))) (import m2)")
  ];
}

/** Extracts each module kernel negative to its own Lean file; returns `(cons ok-or-error (cons jobs keys))`. */
// local
/** @caps !fs */
function xalStT15WriteModNegs(srcs: unknown, tmpDir: string, usePre: unknown, i: bigint, jobs: unknown, keys: unknown): unknown {
  if ((srcs === null)) {
    return cons(true, cons(reverse(jobs), reverse(keys)));
  } else {
    const pr = xalParseLisp(head(srcs));
    if ((head(pr) === null)) {
      return cons(tail(pr), null);
    } else {
      const [ok, code, _dc, _lc] = xalTranslateProgramOpts(tail(pr), "T15ModNeg", usePre);
      if ((ok === null)) {
        return cons(("T15 module kernel negative failed to extract: " + code), null);
      } else {
        const key = ("t15_mneg_" + al_str(i));
        const p = (tmpDir + "/" + key + ".lean");
        writeFile(p, code);
        return xalStT15WriteModNegs(tail(srcs), tmpDir, usePre, al_wrap((i + 1n)), cons([key, p], jobs), cons(cons(key, p), keys));
      }
    }
  }
}

/** Prepares the module-scoped part of the suite: `(vec err jobs path has-model neg-keys)` with `err` nil on success. */
// local
/** @caps !fs */
function xalStT15PrepMods(tmpDir: string, usePre: unknown): unknown {
  const pres = xalParseLisp(xalStT15ModPosSrc());
  if ((xalStAllRejectedP(xalStT15ModExtractNegs()) === null)) {
    return ["T15 module negative extraction case was not rejected"];
  } else if ((head(pres) === null)) {
    return [tail(pres)];
  } else {
    const [ok, code, _dc, _lc] = xalTranslateProgramOpts(tail(pres), "T15ModTest", usePre);
    if ((ok === null)) {
      return [("T15 module positive failed to extract: " + code)];
    } else {
      const p = (tmpDir + "/t15_mods.lean");
      const hasModel = (
        (!(al_truthy(xalStrContainsP(code, "sorry"))))
          ? (
            al_truthy(xalStrContainsP(code, "theorem demo1_spec"))
              ? (
                al_truthy(xalStrContainsP(code, "theorem demo2_spec"))
                  ? (
                    al_truthy(xalStrContainsP(code, "theorem m2_z_spec"))
                      ? xalStrContainsP(code, "def __xt15_impl_sqz2fseq_str_sqz2fseqz2dlen")
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      const nr = (() => {
        writeFile(p, code);
        return xalStT15WriteModNegs(xalStT15ModKernelNegs(), tmpDir, usePre, 0n, null, null);
      })();
      if ((!(al_eq(head(nr), true)))) {
        return [head(nr)];
      } else {
        return [null, cons(["t15_mods", p], head(tail(nr))), p, hasModel, tail(tail(nr))];
      }
    }
  }
}

/**
 * Prepares the Wave-T15 suite: the positive file (extracted program plus positive theorems), the extraction-time
 * rejections, and one file per kernel negative.
 */
/** @caps !fs */
export function xalStPrepT15(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  const negs = xalStT15ExtractNegs();
  const allRej = xalStAllRejectedP(negs);
  const pres = xalParseLisp(xalStT15PosSrc());
  if ((allRej === null)) {
    return [sym("done"), null, "T15 negative extraction case was not rejected"];
  } else if ((head(pres) === null)) {
    return [sym("done"), null, tail(pres)];
  } else if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const [ok, leanCode, dcnt, _lcnt] = xalTranslateProgramOpts(tail(pres), "T15Test", usePre);
    if ((ok === null)) {
      return [sym("done"), null, ("T15 positive suite failed to extract: " + leanCode)];
    } else {
      const forms = tail(pres);
      const rec = xalStT15PredName("config", null, forms);
      const ref = xalStT15PredName("config", true, forms);
      const opn = xalStT15PredName("opn", null, forms);
      const p = (tmpDir + "/t15_types.lean");
      const full = xalStT15Insert(leanCode, "T15Test", xalStT15PosThms(rec, ref, opn));
      const hasModel = (
        al_truthy(xalStrContainsP(leanCode, ("def " + rec + " (v : AVal) : Bool")))
          ? (
            al_truthy(xalStrContainsP(leanCode, "aMapNoDup v"))
              ? (
                al_truthy(xalStrContainsP(
                  leanCode,
                  "decide (aMapLenN v = 3 + (if aMapHasB v (AVal.sym \":timeout\") then 1 else 0))"
                ))
                  ? (
                    al_truthy(xalStrContainsP(leanCode, ("def " + ref + " (v : AVal) : Bool")))
                      ? (
                        al_truthy(xalStrContainsP(leanCode, "def __xt15_impl_convert_i64__bool_convert"))
                          ? (
                            al_truthy(xalStrContainsP(leanCode, "def __xt15_impl_seq_z28listz20i64z29_seqz2dlen"))
                              ? (
                                al_truthy(xalStrContainsP(leanCode, "def sum_seq__xt15_z28listz20i64z29"))
                                  ? xalStrContainsP(leanCode, "theorem demo4_spec")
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
      const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(full, "sorry")))));
      const nr = (() => {
        writeFile(p, full);
        return xalStT15WriteNegs(xalStT15NegThms(rec, ref, opn), leanCode, tmpDir, 0n, null, null);
      })();
      const mp = xalStT15PrepMods(tmpDir, usePre);
      if ((!(al_at(mp, 0n) === null))) {
        return [sym("done"), null, al_at(mp, 0n)];
      } else {
        return [
          sym("run"),
          cons(["t15_types", p], xalAppendFast(head(nr), al_at(mp, 1n))),
          [p, dcnt, xalProperListLen(negs), noSorrySrc, hasModel, tail(nr), mp]
        ];
      }
    }
  }
}

/**
 * True when every kernel negative was refuted: non-zero exit with `simp` reducing the false claim to an unsolved
 * `False` goal, never a crash, an unknown name or a missing result.
 */
// local
/** @caps !exec */
function xalStT15NegsRefutedP(leanBin: unknown, tmpDir: unknown, resMap: unknown, keys: unknown, usePre: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else {
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, head(head(keys)), tail(head(keys)), usePre);
    const both = (nth(1n, ex) + "\n" + nth(2n, ex));
    return (
      (!(nth(0n, ex) === 0n))
        ? (
          al_truthy(xalStrContainsP(both, "unsolved goals"))
            ? (
              al_truthy(xalStrContainsP(both, "⊢ False"))
                ? xalStT15NegsRefutedP(leanBin, tmpDir, resMap, tail(keys), usePre)
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Checks the live Lean results for the Wave-T15 suite. */
/** @caps (!io !exec) */
export function xalStFinishT15(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("t15-traits-records-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("t15-traits-records-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "t15_types", al_at(st, 0n), usePre);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const kernOk = xalStT15NegsRefutedP(leanBin, tmpDir, resMap, al_at(st, 5n), usePre);
    const mp = al_at(st, 6n);
    const mex = xalStGetLeanRes(leanBin, tmpDir, resMap, "t15_mods", al_at(mp, 2n), usePre);
    const modsOk = (
      (nth(0n, mex) === 0n)
        ? (
          al_truthy(al_at(mp, 3n))
            ? (
              al_truthy(xalStNoSorryAxP(nth(1n, mex), nth(2n, mex)))
                ? (
                  al_truthy(xalStNoWarnP(nth(1n, mex), nth(2n, mex)))
                    ? xalStT15NegsRefutedP(leanBin, tmpDir, resMap, al_at(mp, 4n), usePre)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    const pass = (
      (nth(0n, ex) === 0n)
        ? (
          al_truthy(al_at(st, 3n))
            ? (
              al_truthy(noSorryAx)
                ? (
                  al_truthy(noWarn)
                    ? (al_truthy(al_at(st, 4n)) ? (al_truthy(kernOk) ? modsOk : null) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xalStReport(
      "t15-traits-records-lean4",
      pass,
      (
        al_truthy(pass)
          ? ("exit=0 sorry=0 warnings=0 defuns=" + al_str(al_at(st, 1n)) + " rejected=" + al_str(al_at(st, 2n)) + " kernel_refuted=" + al_str(xalProperListLen(al_at(st, 5n))) + " positive_theorems=10" + " module_rejected=" + al_str(xalProperListLen(xalStT15ModExtractNegs())) + " module_kernel_refuted=" + al_str(xalProperListLen(al_at(mp, 4n))))
          : ("rc=" + al_str(nth(0n, ex)) + " warn_ok=" + (al_truthy(noWarn) ? "t" : "nil") + " has_model=" + (al_truthy(al_at(st, 4n)) ? "t" : "nil") + " kernel_refuted=" + (al_truthy(kernOk) ? "t" : "nil") + " mods_ok=" + (al_truthy(modsOk) ? "t" : "nil") + " mods_rc=" + al_str(nth(0n, mex)) + " mods_err=" + nth(2n, mex) + " err=" + err + " out=" + out)
      )
    );
  }
}

