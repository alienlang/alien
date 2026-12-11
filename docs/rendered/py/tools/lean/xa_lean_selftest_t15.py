# [Alien pure view (python) | 19 fns, 0 structs | 6 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# The Wave-T15 positive program: records with required, nullable and optional keys (the refined `Config` shape is
# declared for its predicates; refined fields at a def boundary fail closed in alien-lean), an open record,
# a two-parameter trait with a return-only parameter, an associated type through a parameterized impl, and
# constrained generics with an equality constraint.
# local
def xal_st_t15_pos_src() -> str:
    return ("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))\n" + "(type Opn (record (:host str) &open))\n" + "(type Cfg (record (:host str) (:port i64) (:tls (? bool)) (:timeout :opt i64)))\n" + "(def endpoint ((c Cfg)) -> str (get c ':host))\n" + "(def portof ((c Cfg)) -> i64 (get c ':port))\n" + "(def tmo ((c Cfg)) -> any (get-or c ':timeout 5000))\n" + "(def has-tmo ((c Cfg)) -> bool (has c ':timeout))\n" + "(def secure ((c Cfg)) -> Cfg (put c ':port 443))\n" + "(def drop-tmo ((c Cfg)) -> Cfg (del c ':timeout))\n" + "(def mk ((c Cfg)) -> Cfg c)\n" + "(def via ((c Cfg)) -> str (let (((d Cfg) (mk c))) (get (put d ':port 1) ':host)))\n" + "(def opn-host ((o Opn)) -> str (get o ':host))\n" + "(trait (Convert a b) (convert ((x a)) -> b))\n" + "(impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))\n" + "(impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))\n" + "(def demo1 () -> bool (let (((s bool) (convert 42))) s))\n" + "(def demo2 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n" + "(def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x))\n" + "(def demo3 () -> bool (to2 5))\n" + "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))\n" + "(impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))\n" + "(impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))\n" + "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))\n" + "(def demo4 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n" + "(trait (Ord2 a) (cmp2 ((x a) (y a)) -> i64))\n" + "(impl (Ord2 i64) (def cmp2 ((x i64) (y i64)) -> i64 (- x y)))\n" + "(def (refret-ok (a Ord2)) ((x a) (y a)) -> (a (>= (cmp2 result x) 0)) x)\n" + "(def demo5 () -> i64 (refret-ok 3 1))\n" + "(trait (Seq2 c) (:type Elem2) (seq2-at ((xs c) (i i64)) -> (Elem2 c)))\n" + "(struct Box2 (v i64))\n" + "(impl (Seq2 Box2) (:type Elem2 i64) (def seq2-at ((b Box2) (i i64)) -> i64 7))\n" + "(def (t18a-rec-ok c :where (Seq2 c)) ((xs c) (m (map sym str))) -> (Elem2 c) (match m ((record (:path (: p str)) &open) (seq2-at xs (len p))) (_ (seq2-at xs 0))))\n" + "(def (t18a-ty-ok c :where (Seq2 c)) ((xs c) (v any)) -> (Elem2 c) (match v ((: s str) (seq2-at xs (len s))) (_ (seq2-at xs 0))))\n" + "(def (t18a-ifm-ok c :where (Seq2 c)) ((xs c) (m (map sym i64))) -> (Elem2 c) (if-match (record (:a x) &open) m (seq2-at xs x) (seq2-at xs 0)))\n")

# Wave-T15 programs every one of which must be REJECTED at extraction (each fail-closed path).
# local
def xal_st_t15_extract_negs():
    cfg = "(type Config (record (:host str) (:port i64) (:timeout :opt i64)))"
    cv = ("(trait (Convert a b) (convert ((x a)) -> b))" + " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))")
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
    ]

# Lean name of a record shape predicate from the program's record alias (`aIsRec_<h>`, or with `ref` the refined
# boundary guard `aIsRecRef_<h>`).
# local
def xal_st_t15_pred_name(alias: str, ref: bool, forms) -> str:
    aliases = xal_t15_collect_aliases(forms, {})
    ra = xal_t15_reg_aliases(map_keys(aliases), xal_t15_rctx({}, {}, {}, {}, aliases, None))
    sn = al_map_get_or(al_at(al_at(ra, 2), 0), alias, "")
    return (("aIsRecRef_" if al_truthy(ref) else "aIsRec_") + al_sub(sn, al_len(xal_t15_rec_pfx()), al_len(sn)))

# Lean map literal text over `(key . value-text)` entries.
# local
def xal_st_t15_lmap(kvs) -> str:
    return ("(AVal.map [" + xal_join(xal_st_t15_lmap_items(kvs, None), ", ") + "])")

# Entries of xal-st-t15-lmap.
# local
def xal_st_t15_lmap_items(kvs, acc):
    if (kvs is None):
        return reverse(acc)
    else:
        return xal_st_t15_lmap_items(tail(kvs), cons(("(AVal.sym \"" + head(head(kvs)) + "\", " + tail(head(kvs)) + ")"), acc))

# A valid Config value (host, port, tls; timeout absent).
# local
def xal_st_t15_good_cfg() -> str:
    return xal_st_t15_lmap([
        cons(":host", "AVal.str ([104] : List UInt8)"),
        cons(":port", "AVal.int 8080"),
        cons(":tls", "AVal.nil")
    ])

# Positive theorems appended to the extracted program: the shape and refined predicates accept a valid value, an
# absent optional key is modelled as absent, and `get-or` propagates a trapping default even for a present key.
# local
def xal_st_t15_pos_thms(rec: str, ref: str, opn: str) -> str:
    return ("theorem t15_rec_ok : " + rec + " " + xal_st_t15_good_cfg() + " = true := by simp\n" + "theorem t15_ref_ok : " + ref + " " + xal_st_t15_good_cfg() + " = true := by simp\n" + "theorem t15_rec_opt_present : " + rec + " " + xal_st_t15_lmap([
        cons(":host", "AVal.str ([104] : List UInt8)"),
        cons(":port", "AVal.int 1"),
        cons(":tls", "AVal.nil"),
        cons(":timeout", "AVal.int 5")
    ]) + " = true := by simp\n" + "theorem t15_open_extra_ok : " + opn + " " + xal_st_t15_lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":x", "AVal.int 1")]) + " = true := by simp\n" + "theorem t15_getor_trap : aMapGetOr " + xal_st_t15_lmap([cons(":a", "AVal.int 1")]) + " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.err \"trap\" := by simp\n" + "theorem t15_getor_present : aMapGetOr " + xal_st_t15_lmap([cons(":a", "AVal.int 1")]) + " (AVal.sym \":a\") (AVal.int 7) = AVal.int 1 := by simp\n" + "theorem t15_nodup_dup : aMapNoDup " + xal_st_t15_lmap([cons(":a", "AVal.int 1"), cons(":a", "AVal.int 2")]) + " = false := by simp\n" + "theorem t15_rec_missing_false : " + rec + " " + xal_st_t15_lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":tls", "AVal.nil")]) + " = false := by simp\n" + "theorem t15_ref_zero_false : " + ref + " " + xal_st_t15_lmap([
        cons(":host", "AVal.str ([104] : List UInt8)"),
        cons(":port", "AVal.int 0"),
        cons(":tls", "AVal.nil")
    ]) + " = false := by simp\n" + "theorem t15_open_dup_false : " + opn + " " + xal_st_t15_lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":host", "AVal.int 2")]) + " = false := by simp\n")

# Kernel negatives: each false theorem appended to the extracted program must be refuted.
# local
def xal_st_t15_neg_thms(rec: str, ref: str, opn: str) -> list[str]:
    return [
        ("theorem t15_neg_trap : aMapGetOr " + xal_st_t15_lmap([cons(":a", "AVal.int 1")]) + " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.int 1 := by simp"),
        ("theorem t15_neg_ref : " + ref + " " + xal_st_t15_lmap([
            cons(":host", "AVal.str ([104] : List UInt8)"),
            cons(":port", "AVal.int 0"),
            cons(":tls", "AVal.nil")
        ]) + " = true := by simp"),
        ("theorem t15_neg_missing : " + rec + " " + xal_st_t15_lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":tls", "AVal.nil")]) + " = true := by simp"),
        ("theorem t15_neg_extra : " + rec + " " + xal_st_t15_lmap([
            cons(":host", "AVal.str ([104] : List UInt8)"),
            cons(":port", "AVal.int 1"),
            cons(":tls", "AVal.nil"),
            cons(":x", "AVal.int 2")
        ]) + " = true := by simp"),
        ("theorem t15_neg_kind : " + rec + " " + xal_st_t15_lmap([
            cons(":host", "AVal.str ([104] : List UInt8)"),
            cons(":port", "AVal.str ([56, 48] : List UInt8)"),
            cons(":tls", "AVal.nil")
        ]) + " = true := by simp"),
        ("theorem t15_neg_dupkey : " + opn + " " + xal_st_t15_lmap([cons(":host", "AVal.str ([104] : List UInt8)"), cons(":host", "AVal.int 2")]) + " = true := by simp")
    ]

# Insert theorem text before the namespace's closing `end <mod>` line.
# local
def xal_st_t15_insert(code: str, mod: str, thms: str) -> str:
    tail_2 = ("end " + mod + "\n")
    if ((al_len(code) >= al_len(tail_2)) and
        al_equal(al_sub(code, al_wrap((al_len(code) - al_len(tail_2))), al_len(code)), tail_2)):
        return (al_sub(code, 0, al_wrap((al_len(code) - al_len(tail_2)))) + thms + "\n" + tail_2)
    else:
        return (code + "\n" + thms + "\n")

# Write each negative as its own Lean file; returns the job list and the `(key . path)` pairs.
# local
# !caps: !fs
def xal_st_t15_write_negs(negs, code: str, tmp_dir: str, i: int, jobs, keys):
    if (negs is None):
        return cons(reverse(jobs), reverse(keys))
    else:
        key = ("t15_neg_" + str(i))
        p = (tmp_dir + "/" + key + ".lean")
        write_file(p, xal_st_t15_insert(code, "T15Test", head(negs)))
        return xal_st_t15_write_negs(tail(negs), code, tmp_dir, al_wrap((i + 1)), cons([key, p], jobs), cons(cons(key, p), keys))

# The module-scoped Wave-T15 positive program (OM6): multi-parameter and associated-type traits, parameterized and
# concrete impls, a module-internal :where generic, an index-mapped :super default method in an importing module,
# an impl of an imported trait binding `q/Elem` through an alias, and top-level :where generics over `sq/Elem`.
# local
def xal_st_t15_mod_pos_src() -> str:
    return ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))\n" + "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h))))\n" + "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool)))\n" + "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s)))\n" + "(import cv)\n" + "(import sq)\n" + "(import bj)\n" + "(import m2)\n" + "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n" + "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))\n" + "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n" + "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0))\n" + "(def demo4 () -> bool (back 3 t))\n" + "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))\n")

# Shared module prelude of the module negatives: an associated type declared, bound and exported in a module.
# local
def xal_st_t15_msq() -> str:
    return ("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))")

# Module-scoped Wave-T15 programs every one of which must be REJECTED at extraction: flattening accepts nothing
# the flat passes refuse, and module visibility still applies to traits and associated types.
# local
def xal_st_t15_mod_extract_negs():
    s = xal_st_t15_msq()
    cv = ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))" + " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))))")
    return [
        (cv + " (import cv) (def demo () -> any (convert 42))"),
        (s + " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"),
        (s + " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"),
        ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"),
        ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" + " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"),
        "(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))",
        "(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))",
        "(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))"
    ]

# Module-scoped programs that extract but carry a false `ensures`: the live kernel must refute each spec theorem.
# local
def xal_st_t15_mod_kernel_negs():
    s = xal_st_t15_msq()
    return [
        (s + " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))" + " (def f () -> i64 (ensures (= result 4)) (g 3))"),
        ("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))" + " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))" + " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)" + " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 9)) (g n t))"),
        (s + " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 7))" + " (def z ((s str)) -> i64 (ensures (= result 8)) (seq-len s))) (import m2)")
    ]

# Extracts each module kernel negative to its own Lean file; returns `(cons ok-or-error (cons jobs keys))`.
# local
# !caps: !fs
def xal_st_t15_write_mod_negs(srcs, tmp_dir: str, use_pre, i: int, jobs, keys):
    if (srcs is None):
        return cons(True, cons(reverse(jobs), reverse(keys)))
    else:
        pr = xal_parse_lisp(head(srcs))
        if (head(pr) is None):
            return cons(tail(pr), None)
        else:
            ok, code, _dc, _lc = xal_translate_program_opts(tail(pr), "T15ModNeg", use_pre)
            if (ok is None):
                return cons(("T15 module kernel negative failed to extract: " + code), None)
            else:
                key = ("t15_mneg_" + str(i))
                p = (tmp_dir + "/" + key + ".lean")
                write_file(p, code)
                return xal_st_t15_write_mod_negs(tail(srcs), tmp_dir, use_pre, al_wrap((i + 1)), cons([key, p], jobs), cons(cons(key, p), keys))

# Prepares the module-scoped part of the suite: `(vec err jobs path has-model neg-keys)` with `err` nil on success.
# local
# !caps: !fs
def xal_st_t15_prep_mods(tmp_dir: str, use_pre):
    pres = xal_parse_lisp(xal_st_t15_mod_pos_src())
    if (xal_st_all_rejected_p(xal_st_t15_mod_extract_negs()) is None):
        return ["T15 module negative extraction case was not rejected"]
    elif (head(pres) is None):
        return [tail(pres)]
    else:
        ok, code, _dc, _lc = xal_translate_program_opts(tail(pres), "T15ModTest", use_pre)
        if (ok is None):
            return [("T15 module positive failed to extract: " + code)]
        else:
            p = (tmp_dir + "/t15_mods.lean")
            has_model = (
                (
                    (
                        (
                            xal_str_contains_p(code, "def __xt15_impl_sqz2fseq_str_sqz2fseqz2dlen")
                            if al_truthy(xal_str_contains_p(code, "theorem m2_z_spec"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(code, "theorem demo2_spec"))
                        else None
                    )
                    if al_truthy(xal_str_contains_p(code, "theorem demo1_spec"))
                    else None
                )
                if (not al_truthy(xal_str_contains_p(code, "sorry")))
                else None
            )
            nr = (write_file(p, code), xal_st_t15_write_mod_negs(xal_st_t15_mod_kernel_negs(), tmp_dir, use_pre, 0, None, None))[-1]
            if (not al_eq(head(nr), True)):
                return [head(nr)]
            else:
                return [None, cons(["t15_mods", p], head(tail(nr))), p, has_model, tail(tail(nr))]

# Prepares the Wave-T15 suite: the positive file (extracted program plus positive theorems), the extraction-time
# rejections, and one file per kernel negative.
# !caps: !fs
def xal_st_prep_t15(lean_bin, tmp_dir, use_pre):
    negs = xal_st_t15_extract_negs()
    all_rej = xal_st_all_rejected_p(negs)
    pres = xal_parse_lisp(xal_st_t15_pos_src())
    if (all_rej is None):
        return [sym("done"), None, "T15 negative extraction case was not rejected"]
    elif (head(pres) is None):
        return [sym("done"), None, tail(pres)]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        ok, lean_code, dcnt, _lcnt = xal_translate_program_opts(tail(pres), "T15Test", use_pre)
        if (ok is None):
            return [sym("done"), None, ("T15 positive suite failed to extract: " + lean_code)]
        else:
            forms = tail(pres)
            rec = xal_st_t15_pred_name("config", None, forms)
            ref = xal_st_t15_pred_name("config", True, forms)
            opn = xal_st_t15_pred_name("opn", None, forms)
            p = (tmp_dir + "/t15_types.lean")
            full = xal_st_t15_insert(lean_code, "T15Test", xal_st_t15_pos_thms(rec, ref, opn))
            has_model = (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xal_str_contains_p(lean_code, "theorem demo4_spec")
                                        if al_truthy(xal_str_contains_p(lean_code, "def sum_seq__xt15_z28listz20i64z29"))
                                        else None
                                    )
                                    if al_truthy(xal_str_contains_p(lean_code, "def __xt15_impl_seq_z28listz20i64z29_seqz2dlen"))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(lean_code, "def __xt15_impl_convert_i64__bool_convert"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(lean_code, ("def " + ref + " (v : AVal) : Bool")))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(
                            lean_code,
                            "decide (aMapLenN v = 3 + (if aMapHasB v (AVal.sym \":timeout\") then 1 else 0))"
                        ))
                        else None
                    )
                    if al_truthy(xal_str_contains_p(lean_code, "aMapNoDup v"))
                    else None
                )
                if al_truthy(xal_str_contains_p(lean_code, ("def " + rec + " (v : AVal) : Bool")))
                else None
            )
            no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(full, "sorry"))))
            nr = (write_file(p, full), xal_st_t15_write_negs(xal_st_t15_neg_thms(rec, ref, opn), lean_code, tmp_dir, 0, None, None))[-1]
            mp = xal_st_t15_prep_mods(tmp_dir, use_pre)
            if (not (al_at(mp, 0) is None)):
                return [sym("done"), None, al_at(mp, 0)]
            else:
                return [
                    sym("run"),
                    cons(["t15_types", p], xal_append_fast(head(nr), al_at(mp, 1))),
                    [p, dcnt, xal_proper_list_len(negs), no_sorry_src, has_model, tail(nr), mp]
                ]

# True when every kernel negative was refuted: non-zero exit with `simp` reducing the false claim to an unsolved
# `False` goal, never a crash, an unknown name or a missing result.
# local
# !caps: !exec
def xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, keys, use_pre):
    if (keys is None):
        return True
    else:
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, head(head(keys)), tail(head(keys)), use_pre)
        both = (nth(1, ex) + "\n" + nth(2, ex))
        return (
            (
                (
                    xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, tail(keys), use_pre)
                    if al_truthy(xal_str_contains_p(both, "⊢ False"))
                    else None
                )
                if al_truthy(xal_str_contains_p(both, "unsolved goals"))
                else None
            )
            if (not al_num_eq(nth(0, ex), 0))
            else None
        )

# Checks the live Lean results for the Wave-T15 suite.
# !caps: (!io !exec)
def xal_st_finish_t15(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("t15-traits-records-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("t15-traits-records-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t15_types", al_at(st, 0), use_pre)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        no_warn = xal_st_no_warn_p(out, err)
        kern_ok = xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(st, 5), use_pre)
        mp = al_at(st, 6)
        mex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t15_mods", al_at(mp, 2), use_pre)
        mods_ok = (
            (
                (
                    (
                        xal_st_t15_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(mp, 4), use_pre)
                        if al_truthy(xal_st_no_warn_p(nth(1, mex), nth(2, mex)))
                        else None
                    )
                    if al_truthy(xal_st_no_sorry_ax_p(nth(1, mex), nth(2, mex)))
                    else None
                )
                if al_truthy(al_at(mp, 3))
                else None
            )
            if al_num_eq(nth(0, mex), 0)
            else None
        )
        pass_ = (
            (
                (
                    (
                        ((mods_ok if al_truthy(kern_ok) else None) if al_truthy(al_at(st, 4)) else None)
                        if al_truthy(no_warn)
                        else None
                    )
                    if al_truthy(no_sorry_ax)
                    else None
                )
                if al_truthy(al_at(st, 3))
                else None
            )
            if al_num_eq(nth(0, ex), 0)
            else None
        )
        return xal_st_report(
            "t15-traits-records-lean4",
            pass_,
            (
                ("exit=0 sorry=0 warnings=0 defuns=" + str(al_at(st, 1)) + " rejected=" + str(al_at(st, 2)) + " kernel_refuted=" + str(xal_proper_list_len(al_at(st, 5))) + " positive_theorems=10" + " module_rejected=" + str(xal_proper_list_len(xal_st_t15_mod_extract_negs())) + " module_kernel_refuted=" + str(xal_proper_list_len(al_at(mp, 4))))
                if al_truthy(pass_)
                else ("rc=" + str(nth(0, ex)) + " warn_ok=" + ("t" if al_truthy(no_warn) else "nil") + " has_model=" + ("t" if al_truthy(al_at(st, 4)) else "nil") + " kernel_refuted=" + ("t" if al_truthy(kern_ok) else "nil") + " mods_ok=" + ("t" if al_truthy(mods_ok) else "nil") + " mods_rc=" + str(nth(0, mex)) + " mods_err=" + nth(2, mex) + " err=" + err + " out=" + out)
            )
        )

