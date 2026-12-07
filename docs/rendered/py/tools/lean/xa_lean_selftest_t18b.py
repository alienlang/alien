# [Alien pure view (python) | 10 fns, 0 structs | 2 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Shared Store prelude: effect-parameterized trait with pure Mem and impure Disk (!fs) impls.
# local
def xal_st_t18b_store() -> str:
    return ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n" + "(struct Mem (v i64))\n" + "(struct Disk (v i64))\n" + "(impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" + "(impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n")

# Shared Source prelude for dyn fail-closed tests.
# local
def xal_st_t18b_source() -> str:
    return ("(trait (Source s !e) (read-key ((x s) (k str)) -> i64 !e))\n" + "(struct Mem (v i64))\n" + "(struct Disk (v i64))\n" + "(impl (Source Mem) (def read-key ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" + "(impl (Source Disk !fs) (def read-key ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n")

# Wave-T18B whole-file positive program: pure effect-trait instances, :where generic, parameterized impl,
# associated types, supertrait default method, and unreached effectful shell using Disk + dyn.
# local
def xal_st_t18b_pos_src() -> str:
    return (xal_st_t18b_store() + "(struct (Cached s) (inner s))\n" + "(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n" + "  (def store-get ((x (Cached s)) (k str)) -> i64 !e (+ 1 (store-get (Cached-inner x) k))))\n" + "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n" + "(trait (Store2 s !e) :super (Store s !e)\n" + "  (def store-twice ((x s) (k str)) -> i64 !e (+ (store-get x k) (store-get x k))))\n" + "(impl (Store2 Mem))\n" + "(trait (Seq s !e) (:type Elem) (seq-head ((xs s)) -> Elem !e))\n" + "(struct MemSeq (xs (list i64)))\n" + "(struct DiskSeq (v i64))\n" + "(impl (Seq MemSeq) (:type Elem i64) (def seq-head ((xs MemSeq)) -> i64 (len (MemSeq-xs xs))))\n" + "(impl (Seq DiskSeq !fs) (:type Elem i64) (def seq-head ((xs DiskSeq)) -> i64 !fs (progn (read-file \"x\") 0)))\n" + "(def (first-i64 c !e :where (Seq c !e) (= (Elem c) i64)) ((xs c)) -> i64 !e (seq-head xs))\n" + "(def demo1 ((m Mem)) -> i64 (ensures (>= result 0)) (store-get m \"k\"))\n" + "(def demo2 ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n" + "(def demo3 ((c (Cached Mem))) -> i64 (ensures (>= result 1)) (store-get c \"k\"))\n" + "(def demo4 ((m Mem)) -> i64 (ensures (>= result 0)) (store-twice m \"k\"))\n" + "(def demo5 ((m MemSeq)) -> i64 (ensures (>= result 0)) (first-i64 m))\n" + "(def io-shell ((d Disk) (xs (list (dyn (Store !fs))))) -> i64 !fs (progn (store-get d \"k\") (pack-dyn (Store !fs) d) 0))\n")

# Module-scoped positive program with effect-parameterized trait, pure+impure impls, and :where generic.
# local
def xal_st_t18b_mod_pos_src() -> str:
    return ("(module st (export Store store-get Mem make-Mem Mem-v Disk make-Disk lookup)\n" + "  (trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n" + "  (struct Mem (v i64))\n" + "  (struct Disk (v i64))\n" + "  (impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" + "  (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n" + "  (def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k)))\n" + "(import st)\n" + "(def demo ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n")

# Shared program for `--roots` positive (pure-ok) and negative (io-bad, dyn-bad) reachability tests.
# local
def xal_st_t18b_roots_src() -> str:
    return (xal_st_t18b_store() + "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n" + "(def pure-ok ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n" + "(def io-bad ((d Disk)) -> i64 !fs (lookup d \"k\"))\n" + "(def dyn-bad ((d (dyn (Store !fs)))) -> i64 !fs 0)\n")

# Extraction-time negatives `(vec roots source expected-substr)`: every one must fail with the exact diagnostic.
# local
def xal_st_t18b_extract_negs():
    st = xal_st_t18b_store()
    src = xal_st_t18b_source()
    rsrc = xal_st_t18b_roots_src()
    return [
        [
            None,
            (st + "(def bad ((d Disk)) -> i64 (store-get d \"k\"))"),
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ],
        [
            None,
            (st + "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))" + " (def bad ((d Disk)) -> i64 (lookup d \"k\"))"),
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ],
        [
            None,
            (st + "(struct (Cached s) (inner s))" + " (impl (s !e :where (Store s !e)) (Store (Cached s) !e)" + "   (def store-get ((x (Cached s)) (k str)) -> i64 !e (store-get (Cached-inner x) k)))" + " (def bad ((c (Cached Disk))) -> i64 (store-get c \"k\"))"),
            "Trait error: instance store for (cached disk) is effectful (!fs) and cannot be extracted"
        ],
        [
            ["io-bad"],
            rsrc,
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ],
        [
            None,
            ("(trait (Log s !e) (emit ((x s)) -> i64 (!io !e)))" + " (struct Mem (v i64))" + " (impl (Log Mem) (def emit ((x Mem)) -> i64 !io (progn (print (Mem-v x)) 1)))" + " (def bad ((m Mem)) -> i64 (emit m))"),
            "Trait error: instance log for mem is effectful (!io) and cannot be extracted"
        ],
        [
            None,
            (src + "(def bad ((d (dyn Source))) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
        ],
        [
            None,
            (src + "(def bad ((xs (list (dyn (Source !fs))))) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
        ],
        [
            None,
            (src + "(def bad ((d Disk)) -> any (pack-dyn (Source !fs) d))"),
            "Unmodelled dyn value: (dyn source) packs disk, whose method read-key is impure"
        ],
        [
            None,
            (src + "(def bad (m) (pack-dyn (Source !fs) m))"),
            "Unmodelled dyn pack site: cannot determine the concrete type packed at (pack-dyn (source !fs) ...) in defun bad"
        ],
        [
            None,
            (src + "(type DynSrc (dyn Source)) (def bad ((d DynSrc)) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program"
        ],
        [
            None,
            "(trait (Show s) (shw ((x s)) -> i64)) (struct Pt (x i64)) (impl (Show Pt) (def shw ((x Pt)) -> i64 (Pt-x x))) (def bad ((d (dyn Show))) -> i64 0)",
            "Unmodelled dyn value: (dyn show) has no pack site in the verified program (needed by defun bad)"
        ],
        [
            ["dyn-bad"],
            rsrc,
            "Unmodelled dyn value: (dyn store) has no pack site in the verified program (needed by defun dyn-bad)"
        ],
        [
            None,
            ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" + " (struct Bad (v i64))" + " (def io-helper ((n i64)) -> i64 !io (print n) n)" + " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (io-helper (Bad-v x))))" + " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
            "io-helper"
        ],
        [
            None,
            ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" + " (struct Bad (v i64))" + " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (progn (print (Bad-v x)) 1)))" + " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
            "purity violation"
        ],
        [
            None,
            ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" + " (struct Disk (v i64))" + " (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))" + " (def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))"),
            "Verification target pure-only has zero checked instances"
        ],
        [
            None,
            "(trait (Bad s !io) (m ((x s)) -> i64 !io))",
            "Trait error: invalid effect parameter !io in the header of trait bad"
        ],
        [
            None,
            "(trait (Bad s (!e Show)) (m ((x s)) -> i64 !e))",
            "Trait error: effect parameter !e of trait bad cannot carry trait constraints"
        ],
        [
            None,
            "(trait (Bad s !e) (m ((x s)) -> i64 !z))",
            "Trait error: undeclared effect variable !z in method m of trait bad"
        ],
        [
            None,
            "(trait (Unused s !e) (m ((x s)) -> i64))",
            "Trait error: effect parameter !e of trait unused is not used by any method"
        ],
        [
            None,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem !e) (def m ((x Mem)) -> i64 !e 1))",
            "Impl error: concrete impl of trait store for mem cannot use effect variable !e"
        ],
        [
            None,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem) (def m ((x Mem)) -> i64 !io 1))",
            "Impl error: method m of trait store for mem declares effects that differ from the trait"
        ],
        [
            None,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct (Wrap s) (x s)) (impl (s !e) (Store (Wrap s) !e) (def m ((x (Wrap s))) -> i64 !e 1))",
            "Impl error: effect parameter !e of impl of trait store is not determined by a :where constraint"
        ],
        [
            None,
            (st + "(def (bad (a Store)) ((s a)) -> i64 (store-get s \"k\"))"),
            "Type error: constraint (a store) in bad must give the effect arguments of trait store"
        ],
        [
            None,
            ("(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64))" + " (impl (Store Mem) (def m ((x Mem)) -> i64 1))" + " (impl (Store Mem !io) (def m ((x Mem)) -> i64 !io 2))"),
            "Impl error: overlapping impls of trait store"
        ],
        [
            None,
            (st + "(def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))" + " (def bad ((d Disk)) -> i64 (pure-only d \"k\"))"),
            "Type error: impl store for disk has effects !fs incompatible with !pure required by pure-only (covariant effect parameter !e)"
        ]
    ]

# Verify every extraction negative fails with its expected substring; returns `(cons ok detail-or-count)`.
# local
def xal_st_t18b_chk_negs(cases, n: int):
    if (cases is None):
        return cons(True, n)
    else:
        c = head(cases)
        roots = al_at(c, 0)
        src = al_at(c, 1)
        want = al_at(c, 2)
        pr = xal_parse_lisp(src)
        if (head(pr) is None):
            return cons(None, ("parse failed on negative: " + tail(pr)))
        else:
            ok, msg, _dc, _lc = xal_translate_program_roots(tail(pr), "T18bNeg", None, roots)
            if al_truthy(ok):
                return cons(None, ("accepted negative case: " + src))
            elif (not al_truthy(xal_str_contains_p(msg, want))):
                return cons(None, ("wrong diagnostic (" + msg + ") expected (" + want + ")"))
            else:
                return xal_st_t18b_chk_negs(tail(cases), al_wrap((n + 1)))

# Kernel-refuted negative source: false ensures contract over a pure effect-trait call must be refuted by Lean 4.
# local
def xal_st_t18b_kneg_src() -> str:
    return (xal_st_t18b_store() + "(def bad ((m Mem)) -> i64 (ensures (>= result 5)) (store-get m \"k\"))\n")

# Prepare Wave-T18B live Lean 4 jobs: whole-file positive, --roots positive, module positive, and kernel negative.
# !caps: !fs
def xal_st_prep_t18b(lean_bin, tmp_dir, use_pre):
    nr = xal_st_t18b_chk_negs(xal_st_t18b_extract_negs(), 0)
    if (head(nr) is None):
        return [sym("done"), None, ("T18B negative extraction failed: " + tail(nr))]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        p1 = xal_parse_lisp(xal_st_t18b_pos_src())
        p2 = xal_parse_lisp(xal_st_t18b_roots_src())
        p3 = xal_parse_lisp(xal_st_t18b_mod_pos_src())
        p4 = xal_parse_lisp(xal_st_t18b_kneg_src())
        if ((head(p1) is None) or (head(p2) is None) or (head(p3) is None) or (head(p4) is None)):
            return [sym("done"), None, "T18B positive/kneg source failed to parse"]
        else:
            ok1, c1, dc1, _lc1 = xal_translate_program_opts(tail(p1), "T18bTest", use_pre)
            ok2, c2, _dc2, _lc2 = xal_translate_program_roots(tail(p2), "T18bRootsTest", use_pre, ["pure-ok"])
            ok3, c3, _dc3, _lc3 = xal_translate_program_opts(tail(p3), "T18bModTest", use_pre)
            ok4, c4, _dc4, _lc4 = xal_translate_program_opts(tail(p4), "T18bKNeg", use_pre)
            if (ok1 is None):
                return [sym("done"), None, ("T18B whole-file positive failed to extract: " + c1)]
            elif (ok2 is None):
                return [sym("done"), None, ("T18B --roots positive failed to extract: " + c2)]
            elif (ok3 is None):
                return [sym("done"), None, ("T18B module positive failed to extract: " + c3)]
            elif (ok4 is None):
                return [sym("done"), None, ("T18B kernel negative failed to extract: " + c4)]
            else:
                f1 = (tmp_dir + "/t18b_pos.lean")
                f2 = (tmp_dir + "/t18b_roots.lean")
                f3 = (tmp_dir + "/t18b_mod.lean")
                f4 = (tmp_dir + "/t18b_kneg.lean")
                has_model = (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    xal_str_contains_p(c3, "theorem demo_spec")
                                                    if al_truthy(xal_str_contains_p(c2, "theorem pure_ok_spec"))
                                                    else None
                                                )
                                                if al_truthy(xal_str_contains_p(c1, "theorem demo5_spec"))
                                                else None
                                            )
                                            if al_truthy(xal_str_contains_p(c1, "theorem demo4_spec"))
                                            else None
                                        )
                                        if al_truthy(xal_str_contains_p(c1, "theorem demo3_spec"))
                                        else None
                                    )
                                    if al_truthy(xal_str_contains_p(c1, "theorem demo2_spec"))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(c1, "theorem demo1_spec"))
                                else None
                            )
                            if (not al_truthy(xal_str_contains_p(c3, "sorry")))
                            else None
                        )
                        if (not al_truthy(xal_str_contains_p(c2, "sorry")))
                        else None
                    )
                    if (not al_truthy(xal_str_contains_p(c1, "sorry")))
                    else None
                )
                write_file(f1, c1)
                write_file(f2, c2)
                write_file(f3, c3)
                write_file(f4, c4)
                return [
                    sym("run"),
                    [["t18b_pos", f1], ["t18b_roots", f2], ["t18b_mod", f3], ["t18b_kneg", f4]],
                    [f1, f2, f3, f4, dc1, tail(nr), has_model]
                ]

# Check live Lean 4.36.0 results for the Wave-T18B suite (0 sorry, 0 sorryAx, 0 warnings, kernel negative refuted).
# !caps: (!io !exec)
def xal_st_finish_t18b(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("t18b-eff-traits-dyn-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("t18b-eff-traits-dyn-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        e1 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_pos", al_at(st, 0), use_pre)
        e2 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_roots", al_at(st, 1), use_pre)
        e3 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_mod", al_at(st, 2), use_pre)
        e4 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_kneg", al_at(st, 3), use_pre)
        ok1 = (
            (
                xal_st_no_warn_p(nth(1, e1), nth(2, e1))
                if al_truthy(xal_st_no_sorry_ax_p(nth(1, e1), nth(2, e1)))
                else None
            )
            if al_num_eq(nth(0, e1), 0)
            else None
        )
        ok2 = (
            (
                xal_st_no_warn_p(nth(1, e2), nth(2, e2))
                if al_truthy(xal_st_no_sorry_ax_p(nth(1, e2), nth(2, e2)))
                else None
            )
            if al_num_eq(nth(0, e2), 0)
            else None
        )
        ok3 = (
            (
                xal_st_no_warn_p(nth(1, e3), nth(2, e3))
                if al_truthy(xal_st_no_sorry_ax_p(nth(1, e3), nth(2, e3)))
                else None
            )
            if al_num_eq(nth(0, e3), 0)
            else None
        )
        k4_out = (nth(1, e4) + "\n" + nth(2, e4))
        ok4 = (xal_str_contains_p(k4_out, "unsolved goals") if (not al_num_eq(nth(0, e4), 0)) else None)
        pass_ = (
            (((ok4 if al_truthy(ok3) else None) if al_truthy(ok2) else None) if al_truthy(ok1) else None)
            if al_truthy(al_at(st, 6))
            else None
        )
        return xal_st_report(
            "t18b-eff-traits-dyn-lean4",
            pass_,
            (
                ("exit=0 sorry=0 warnings=0 defuns=" + str(al_at(st, 4)) + " rejected=" + str(al_at(st, 5)) + " roots_ok=t mod_ok=t kernel_refuted=1/1")
                if al_truthy(pass_)
                else ("has_model=" + ("t" if al_truthy(al_at(st, 6)) else "nil") + " ok1=" + ("t" if al_truthy(ok1) else "nil") + " rc1=" + str(nth(0, e1)) + " err1=" + nth(2, e1) + " ok2=" + ("t" if al_truthy(ok2) else "nil") + " rc2=" + str(nth(0, e2)) + " err2=" + nth(2, e2) + " ok3=" + ("t" if al_truthy(ok3) else "nil") + " rc3=" + str(nth(0, e3)) + " err3=" + nth(2, e3) + " ok4=" + ("t" if al_truthy(ok4) else "nil") + " rc4=" + str(nth(0, e4)))
            )
        )

