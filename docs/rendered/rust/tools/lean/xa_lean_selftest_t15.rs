// [Alien pure view (rust) | 19 fns, 0 structs | 6 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// The Wave-T15 positive program: records with required, nullable and optional keys (the refined `Config` shape is
/// declared for its predicates; refined fields at a def boundary fail closed in alien-lean), an open record,
/// a two-parameter trait with a return-only parameter, an associated type through a parameterized impl, and
/// constrained generics with an equality constraint.
// local
fn xal_st_t15_pos_src() -> String {
    concat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))\n", "(type Opn (record (:host str) &open))\n", "(type Cfg (record (:host str) (:port i64) (:tls (? bool)) (:timeout :opt i64)))\n", "(def endpoint ((c Cfg)) -> str (get c ':host))\n", "(def portof ((c Cfg)) -> i64 (get c ':port))\n", "(def tmo ((c Cfg)) -> any (get-or c ':timeout 5000))\n", "(def has-tmo ((c Cfg)) -> bool (has c ':timeout))\n", "(def secure ((c Cfg)) -> Cfg (put c ':port 443))\n", "(def drop-tmo ((c Cfg)) -> Cfg (del c ':timeout))\n", "(def mk ((c Cfg)) -> Cfg c)\n", "(def via ((c Cfg)) -> str (let (((d Cfg) (mk c))) (get (put d ':port 1) ':host)))\n", "(def opn-host ((o Opn)) -> str (get o ':host))\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))\n", "(impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))\n", "(def demo1 () -> bool (let (((s bool) (convert 42))) s))\n", "(def demo2 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n", "(def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x))\n", "(def demo3 () -> bool (to2 5))\n", "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))\n", "(impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))\n", "(impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))\n", "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))\n", "(def demo4 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n", "(trait (Ord2 a) (cmp2 ((x a) (y a)) -> i64))\n", "(impl (Ord2 i64) (def cmp2 ((x i64) (y i64)) -> i64 (- x y)))\n", "(def (refret-ok (a Ord2)) ((x a) (y a)) -> (a (>= (cmp2 result x) 0)) x)\n", "(def demo5 () -> i64 (refret-ok 3 1))\n", "(trait (Seq2 c) (:type Elem2) (seq2-at ((xs c) (i i64)) -> (Elem2 c)))\n", "(struct Box2 (v i64))\n", "(impl (Seq2 Box2) (:type Elem2 i64) (def seq2-at ((b Box2) (i i64)) -> i64 7))\n", "(def (t18a-rec-ok c :where (Seq2 c)) ((xs c) (m (map sym str))) -> (Elem2 c) (match m ((record (:path (: p str)) &open) (seq2-at xs (len p))) (_ (seq2-at xs 0))))\n", "(def (t18a-ty-ok c :where (Seq2 c)) ((xs c) (v any)) -> (Elem2 c) (match v ((: s str) (seq2-at xs (len s))) (_ (seq2-at xs 0))))\n", "(def (t18a-ifm-ok c :where (Seq2 c)) ((xs c) (m (map sym i64))) -> (Elem2 c) (if-match (record (:a x) &open) m (seq2-at xs x) (seq2-at xs 0)))\n")
}

/// Wave-T15 programs every one of which must be REJECTED at extraction (each fail-closed path).
// local
fn xal_st_t15_extract_negs() -> Val {
    let cfg = "(type Config (record (:host str) (:port i64) (:timeout :opt i64)))";
    let cv = concat("(trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))");
    vec![
        concat(cfg, " (def g ((c Config) (k sym)) -> any (get c k))"),
        concat(cfg, " (def g ((c Config)) -> any (get c ':prot))"),
        concat(cfg, " (def g ((c Config)) -> Config (put c ':prot 1))"),
        concat(cfg, " (def g ((c Config)) -> Config (del c ':host))"),
        concat(cfg, " (def g ((c Config)) -> any (map-keys c))"),
        concat(cfg, " (def g ((f (fn () any))) -> any (let (((c Config) (funcall f))) (get c ':host)))"),
        concat(cfg, " (def g ((x any)) -> any (let (((c Config) x)) (get c ':host)))"),
        concat(cfg, " (def g () -> Config (map ':host \"h\"))"),
        concat(cfg, " (def g () -> Config (map ':host \"h\" ':port 1 ':x 2))"),
        "(def g ((o (record (:a i64) &open))) -> any (get o ':b))",
        "(def g ((o (record (:a i64) &open))) -> i64 (len o))",
        "(def g ((c (record (:a i64) (:a i64)))) -> i64 1)",
        "(def g ((c (record (a i64)))) -> i64 1)",
        "(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)",
        "(type P (i64 p (> p 0))) (def g ((c (record (:a (list P))))) -> i64 1)",
        "(def g ((c (record (:a i64) &open r))) -> i64 1)",
        "(def g ((c (record (:a (fn (i64) i64))))) -> i64 1)",
        "(trait (| c| a) (f ((x a)) -> a))",
        concat(cv, " (def demo () -> any (convert 42))"),
        concat(cv, " (trait (D a b) (dd ((x a)) -> b)) (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"),
        "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))",
        "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))",
        "(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))",
        "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))",
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))", " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))", " (def u ((xs (list bool))) -> i64 (sum-seq xs))"),
        "(def f ((x |__xal_rec_00 x|)) -> i64 1)",
        "(def f ((x |__xal_recref_00|)) -> i64 1)",
        "(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def use-o ((o Outer)) -> i64 1)",
        concat(cfg, " (def g ((c Config)) -> Config (del (put c ':port 443) ':host))"),
        "(type Opn (record (:host str) &open)) (def g ((o Opn)) -> i64 (len (put o ':host \"x\")))",
        concat(cfg, " (def id ((x any)) -> any x) (def g ((x any)) -> str (let (((c Config) (id x))) (get c ':host)))"),
        "(trait (T a b) (def m ((x a) (y b)) -> i64 0)) (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 999)) (def demo () -> i64 (m 1 t))",
        "(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1)) (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2))",
        concat("(trait (T1 a b) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (foo ((x a) (y b)) -> i64))", " (impl (T1 i64 bool) (def foo ((x i64) (y bool)) -> i64 1)) (impl (T2 i64 bool) (def foo ((x i64) (y bool)) -> i64 2))"),
        concat("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))", " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))", " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"),
        concat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"),
        concat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"),
        concat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"),
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"),
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"),
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"),
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"),
        concat("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))", " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))", " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"),
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
        concat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)")
    ]
}

/// Lean name of a record shape predicate from the program's record alias (`aIsRec_<h>`, or with `ref` the refined
/// boundary guard `aIsRecRef_<h>`).
// local
fn xal_st_t15_pred_name(alias: String, ref_: bool, forms: Val) -> String {
    let aliases = xal_t15_collect_aliases(forms, HashMap::new());
    let ra = xal_t15_reg_aliases(
        map_keys(aliases),
        xal_t15_rctx(HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), aliases, None)
    );
    let sn = al_map_get_or(al_at(al_at(ra, 2), 0), alias, "");
    concat((if al_truthy(&(ref_)) { "aIsRecRef_" } else { "aIsRec_" }), (&sn[xal_t15_rec_pfx().len()..sn.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
}

/// Lean map literal text over `(key . value-text)` entries.
// local
fn xal_st_t15_lmap(kvs: Val) -> String {
    concat("(AVal.map [", xal_join(xal_st_t15_lmap_items(kvs, None), ", "), "])")
}

/// Entries of xal-st-t15-lmap.
// local
fn xal_st_t15_lmap_items(kvs: Val, acc: Val) -> Val {
    if kvs.is_none() {
        reverse(acc)
    } else {
        xal_st_t15_lmap_items(tail(kvs), cons(concat("(AVal.sym \"", head(head(kvs)), "\", ", tail(head(kvs)), ")"), acc))
    }
}

/// A valid Config value (host, port, tls; timeout absent).
// local
fn xal_st_t15_good_cfg() -> String {
    xal_st_t15_lmap(vec![
        cons(":host", "AVal.str ([104] : List UInt8)"),
        cons(":port", "AVal.int 8080"),
        cons(":tls", "AVal.nil")
    ])
}

/// Positive theorems appended to the extracted program: the shape and refined predicates accept a valid value, an
/// absent optional key is modelled as absent, and `get-or` propagates a trapping default even for a present key.
// local
fn xal_st_t15_pos_thms(rec: String, ref_: String, opn: String) -> String {
    concat("theorem t15_rec_ok : ", rec, " ", xal_st_t15_good_cfg(), " = true := by simp\n", "theorem t15_ref_ok : ", ref_, " ", xal_st_t15_good_cfg(), " = true := by simp\n", "theorem t15_rec_opt_present : ", rec, " ", xal_st_t15_lmap(vec![
        cons(":host", "AVal.str ([104] : List UInt8)"),
        cons(":port", "AVal.int 1"),
        cons(":tls", "AVal.nil"),
        cons(":timeout", "AVal.int 5")
    ]), " = true := by simp\n", "theorem t15_open_extra_ok : ", opn, " ", xal_st_t15_lmap(vec![cons(":host", "AVal.str ([104] : List UInt8)"), cons(":x", "AVal.int 1")]), " = true := by simp\n", "theorem t15_getor_trap : aMapGetOr ", xal_st_t15_lmap(vec![cons(":a", "AVal.int 1")]), " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.err \"trap\" := by simp\n", "theorem t15_getor_present : aMapGetOr ", xal_st_t15_lmap(vec![cons(":a", "AVal.int 1")]), " (AVal.sym \":a\") (AVal.int 7) = AVal.int 1 := by simp\n", "theorem t15_nodup_dup : aMapNoDup ", xal_st_t15_lmap(vec![cons(":a", "AVal.int 1"), cons(":a", "AVal.int 2")]), " = false := by simp\n", "theorem t15_rec_missing_false : ", rec, " ", xal_st_t15_lmap(vec![cons(":host", "AVal.str ([104] : List UInt8)"), cons(":tls", "AVal.nil")]), " = false := by simp\n", "theorem t15_ref_zero_false : ", ref_, " ", xal_st_t15_lmap(vec![
        cons(":host", "AVal.str ([104] : List UInt8)"),
        cons(":port", "AVal.int 0"),
        cons(":tls", "AVal.nil")
    ]), " = false := by simp\n", "theorem t15_open_dup_false : ", opn, " ", xal_st_t15_lmap(vec![cons(":host", "AVal.str ([104] : List UInt8)"), cons(":host", "AVal.int 2")]), " = false := by simp\n")
}

/// Kernel negatives: each false theorem appended to the extracted program must be refuted.
// local
fn xal_st_t15_neg_thms(rec: String, ref_: String, opn: String) -> Vec<String> {
    vec![
        concat("theorem t15_neg_trap : aMapGetOr ", xal_st_t15_lmap(vec![cons(":a", "AVal.int 1")]), " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.int 1 := by simp"),
        concat("theorem t15_neg_ref : ", ref_, " ", xal_st_t15_lmap(vec![
            cons(":host", "AVal.str ([104] : List UInt8)"),
            cons(":port", "AVal.int 0"),
            cons(":tls", "AVal.nil")
        ]), " = true := by simp"),
        concat("theorem t15_neg_missing : ", rec, " ", xal_st_t15_lmap(vec![cons(":host", "AVal.str ([104] : List UInt8)"), cons(":tls", "AVal.nil")]), " = true := by simp"),
        concat("theorem t15_neg_extra : ", rec, " ", xal_st_t15_lmap(vec![
            cons(":host", "AVal.str ([104] : List UInt8)"),
            cons(":port", "AVal.int 1"),
            cons(":tls", "AVal.nil"),
            cons(":x", "AVal.int 2")
        ]), " = true := by simp"),
        concat("theorem t15_neg_kind : ", rec, " ", xal_st_t15_lmap(vec![
            cons(":host", "AVal.str ([104] : List UInt8)"),
            cons(":port", "AVal.str ([56, 48] : List UInt8)"),
            cons(":tls", "AVal.nil")
        ]), " = true := by simp"),
        concat("theorem t15_neg_dupkey : ", opn, " ", xal_st_t15_lmap(vec![cons(":host", "AVal.str ([104] : List UInt8)"), cons(":host", "AVal.int 2")]), " = true := by simp")
    ]
}

/// Insert theorem text before the namespace's closing `end <mod>` line.
// local
fn xal_st_t15_insert(code: String, mod_: String, thms: String) -> String {
    let tail_2 = concat("end ", mod_, "\n");
    if ((code.len() >= tail_2.len()) &&
        ((&code[al_wrap((code.len() - tail_2.len()))..code.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == tail_2)) {
        concat((&code[0..al_wrap((code.len() - tail_2.len()))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), thms, "\n", tail_2)
    } else {
        concat(code, "\n", thms, "\n")
    }
}

/// Write each negative as its own Lean file; returns the job list and the `(key . path)` pairs.
// local
// !caps: !fs
fn xal_st_t15_write_negs(negs: Val, code: String, tmp_dir: String, i: i64, jobs: Val, keys: Val) -> Val {
    if negs.is_none() {
        cons(reverse(jobs), reverse(keys))
    } else {
        let key = concat("t15_neg_", i.to_string());
        let p = concat(tmp_dir, "/", key, ".lean");
        write_file(p, xal_st_t15_insert(code, "T15Test", head(negs)));
        xal_st_t15_write_negs(tail(negs), code, tmp_dir, al_wrap((i + 1)), cons(vec![key, p], jobs), cons(cons(key, p), keys))
    }
}

/// The module-scoped Wave-T15 positive program (OM6): multi-parameter and associated-type traits, parameterized and
/// concrete impls, a module-internal :where generic, an index-mapped :super default method in an importing module,
/// an impl of an imported trait binding `q/Elem` through an alias, and top-level :where generics over `sq/Elem`.
// local
fn xal_st_t15_mod_pos_src() -> String {
    concat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))\n", "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h))))\n", "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool)))\n", "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s)))\n", "(import cv)\n", "(import sq)\n", "(import bj)\n", "(import m2)\n", "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n", "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))\n", "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n", "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0))\n", "(def demo4 () -> bool (back 3 t))\n", "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))\n")
}

/// Shared module prelude of the module negatives: an associated type declared, bound and exported in a module.
// local
fn xal_st_t15_msq() -> String {
    concat("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))")
}

/// Module-scoped Wave-T15 programs every one of which must be REJECTED at extraction: flattening accepts nothing
/// the flat passes refuse, and module visibility still applies to traits and associated types.
// local
fn xal_st_t15_mod_extract_negs() -> Val {
    let s = xal_st_t15_msq();
    let cv = concat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))))");
    vec![
        concat(cv, " (import cv) (def demo () -> any (convert 42))"),
        concat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"),
        concat(s, " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"),
        concat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"),
        concat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"),
        "(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))",
        "(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))",
        "(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))"
    ]
}

/// Module-scoped programs that extract but carry a false `ensures`: the live kernel must refute each spec theorem.
// local
fn xal_st_t15_mod_kernel_negs() -> Val {
    let s = xal_st_t15_msq();
    vec![
        concat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))", " (def f () -> i64 (ensures (= result 4)) (g 3))"),
        concat("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))", " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))", " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)", " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 9)) (g n t))"),
        concat(s, " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 7))", " (def z ((s str)) -> i64 (ensures (= result 8)) (seq-len s))) (import m2)")
    ]
}

/// Extracts each module kernel negative to its own Lean file; returns `(cons ok-or-error (cons jobs keys))`.
// local
// !caps: !fs
fn xal_st_t15_write_mod_negs(srcs: Val, tmp_dir: String, use_pre: Val, i: i64, jobs: Val, keys: Val) -> Val {
    if srcs.is_none() {
        cons(true, cons(reverse(jobs), reverse(keys)))
    } else {
        let pr = xal_parse_lisp(head(srcs));
        if head(pr).is_none() {
            cons(tail(pr), None)
        } else {
            let (ok, code, _dc, _lc) = xal_translate_program_opts(tail(pr), "T15ModNeg", use_pre);
            if ok.is_none() {
                cons(concat("T15 module kernel negative failed to extract: ", code), None)
            } else {
                let key = concat("t15_mneg_", i.to_string());
                let p = concat(tmp_dir, "/", key, ".lean");
                write_file(p, code);
                xal_st_t15_write_mod_negs(tail(srcs), tmp_dir, use_pre, al_wrap((i + 1)), cons(vec![key, p], jobs), cons(cons(key, p), keys))
            }
        }
    }
}

/// Prepares the module-scoped part of the suite: `(vec err jobs path has-model neg-keys)` with `err` nil on success.
// local
// !caps: !fs
fn xal_st_t15_prep_mods(tmp_dir: String, use_pre: Val) -> Val {
    let pres = xal_parse_lisp(xal_st_t15_mod_pos_src());
    if xal_st_all_rejected_p(xal_st_t15_mod_extract_negs()).is_none() {
        vec!["T15 module negative extraction case was not rejected"]
    } else if head(pres).is_none() {
        vec![tail(pres)]
    } else {
        let (ok, code, _dc, _lc) = xal_translate_program_opts(tail(pres), "T15ModTest", use_pre);
        if ok.is_none() {
            vec![concat("T15 module positive failed to extract: ", code)]
        } else {
            let p = concat(tmp_dir, "/t15_mods.lean");
            let has_model = if (!(al_truthy(&(xal_str_contains_p(code, "sorry"))))) {
                if al_truthy(&(xal_str_contains_p(code, "theorem demo1_spec"))) {
                    if al_truthy(&(xal_str_contains_p(code, "theorem demo2_spec"))) {
                        if al_truthy(&(xal_str_contains_p(code, "theorem m2_z_spec"))) {
                            xal_str_contains_p(code, "def __xt15_impl_sqz2fseq_str_sqz2fseqz2dlen")
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let nr = {
                write_file(p, code);
                xal_st_t15_write_mod_negs(xal_st_t15_mod_kernel_negs(), tmp_dir, use_pre, 0, None, None)
            };
            if (!(al_eq(head(nr), true))) {
                vec![head(nr)]
            } else {
                vec![None, cons(vec!["t15_mods", p], head(tail(nr))), p, has_model, tail(tail(nr))]
            }
        }
    }
}

/// Prepares the Wave-T15 suite: the positive file (extracted program plus positive theorems), the extraction-time
/// rejections, and one file per kernel negative.
// !caps: !fs
pub fn xal_st_prep_t15(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let negs = xal_st_t15_extract_negs();
    let all_rej = xal_st_all_rejected_p(negs);
    let pres = xal_parse_lisp(xal_st_t15_pos_src());
    if all_rej.is_none() {
        vec![sym("done"), None, "T15 negative extraction case was not rejected"]
    } else if head(pres).is_none() {
        vec![sym("done"), None, tail(pres)]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let (ok, lean_code, dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "T15Test", use_pre);
        if ok.is_none() {
            vec![sym("done"), None, concat("T15 positive suite failed to extract: ", lean_code)]
        } else {
            let forms = tail(pres);
            let rec = xal_st_t15_pred_name("config", None, forms);
            let ref_ = xal_st_t15_pred_name("config", true, forms);
            let opn = xal_st_t15_pred_name("opn", None, forms);
            let p = concat(tmp_dir, "/t15_types.lean");
            let full = xal_st_t15_insert(lean_code, "T15Test", xal_st_t15_pos_thms(rec, ref_, opn));
            let has_model = if al_truthy(&(xal_str_contains_p(lean_code, concat("def ", rec, " (v : AVal) : Bool")))) {
                if al_truthy(&(xal_str_contains_p(lean_code, "aMapNoDup v"))) {
                    if al_truthy(&(xal_str_contains_p(
                            lean_code,
                            "decide (aMapLenN v = 3 + (if aMapHasB v (AVal.sym \":timeout\") then 1 else 0))"
                        ))) {
                        if al_truthy(&(xal_str_contains_p(lean_code, concat("def ", ref_, " (v : AVal) : Bool")))) {
                            if al_truthy(&(xal_str_contains_p(lean_code, "def __xt15_impl_convert_i64__bool_convert"))) {
                                if al_truthy(&(xal_str_contains_p(lean_code, "def __xt15_impl_seq_z28listz20i64z29_seqz2dlen"))) {
                                    if al_truthy(&(xal_str_contains_p(lean_code, "def sum_seq__xt15_z28listz20i64z29"))) {
                                        xal_str_contains_p(lean_code, "theorem demo4_spec")
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let no_sorry_src = (!(al_truthy(&(xal_str_contains_p(full, "sorry")))));
            let nr = {
                write_file(p, full);
                xal_st_t15_write_negs(xal_st_t15_neg_thms(rec, ref_, opn), lean_code, tmp_dir, 0, None, None)
            };
            let mp = xal_st_t15_prep_mods(tmp_dir, use_pre);
            if (!((al_at(mp, 0)).is_none())) {
                vec![sym("done"), None, al_at(mp, 0)]
            } else {
                vec![
                    sym("run"),
                    cons(vec!["t15_types", p], xal_append_fast(head(nr), al_at(mp, 1))),
                    vec![p, dcnt, xal_proper_list_len(negs), no_sorry_src, has_model, tail(nr), mp]
                ]
            }
        }
    }
}

/// True when every kernel negative was refuted: non-zero exit with `simp` reducing the false claim to an unsolved
/// `False` goal, never a crash, an unknown name or a missing result.
// local
// !caps: !exec
fn xal_st_t15_negs_refuted_p(lean_bin: Val, tmp_dir: Val, res_map: Val, keys: Val, use_pre: Val) -> Val {
    if keys.is_none() {
        true
    } else {
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, head(head(keys)), tail(head(keys)), use_pre);
        let both = concat(nth(1, ex), "\n", nth(2, ex));
        if (!(nth(0, ex) == 0)) {
            if al_truthy(&(xal_str_contains_p(both, "unsolved goals"))) {
                if al_truthy(&(xal_str_contains_p(both, "⊢ False"))) {
                    xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, tail(keys), use_pre)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Checks the live Lean results for the Wave-T15 suite.
// !caps: (!io !exec)
pub fn xal_st_finish_t15(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("t15-traits-records-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("t15-traits-records-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t15_types", al_at(st, 0), use_pre);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let kern_ok = xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(st, 5), use_pre);
        let mp = al_at(st, 6);
        let mex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t15_mods", al_at(mp, 2), use_pre);
        let mods_ok = if (nth(0, mex) == 0) {
            if al_truthy(&(al_at(mp, 3))) {
                if al_truthy(&(xal_st_no_sorry_ax_p(nth(1, mex), nth(2, mex)))) {
                    if al_truthy(&(xal_st_no_warn_p(nth(1, mex), nth(2, mex)))) {
                        xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(mp, 4), use_pre)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let pass = if (nth(0, ex) == 0) {
            if al_truthy(&(al_at(st, 3))) {
                if al_truthy(&(no_sorry_ax)) {
                    if al_truthy(&(no_warn)) {
                        if al_truthy(&(al_at(st, 4))) {
                            (if al_truthy(&(kern_ok)) { mods_ok } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report(
            "t15-traits-records-lean4",
            pass,
            if al_truthy(&(pass)) {
                concat("exit=0 sorry=0 warnings=0 defuns=", (al_at(st, 1)).to_string(), " rejected=", (al_at(st, 2)).to_string(), " kernel_refuted=", (xal_proper_list_len(al_at(st, 5))).to_string(), " positive_theorems=10", " module_rejected=", xal_proper_list_len(xal_st_t15_mod_extract_negs()).to_string(), " module_kernel_refuted=", (xal_proper_list_len(al_at(mp, 4))).to_string())
            } else {
                concat("rc=", (nth(0, ex)).to_string(), " warn_ok=", (if al_truthy(&(no_warn)) { "t" } else { "nil" }), " has_model=", (if al_truthy(&(al_at(st, 4))) { "t" } else { "nil" }), " kernel_refuted=", (if al_truthy(&(kern_ok)) { "t" } else { "nil" }), " mods_ok=", (if al_truthy(&(mods_ok)) { "t" } else { "nil" }), " mods_rc=", (nth(0, mex)).to_string(), " mods_err=", nth(2, mex), " err=", err, " out=", out)
            }
        )
    }
}

