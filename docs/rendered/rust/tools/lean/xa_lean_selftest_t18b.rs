// [Alien pure view (rust) | 10 fns, 0 structs | 2 effectful]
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

/// Shared Store prelude: effect-parameterized trait with pure Mem and impure Disk (!fs) impls.
// local
fn xal_st_t18b_store() -> String {
    concat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n", "(struct Mem (v i64))\n", "(struct Disk (v i64))\n", "(impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "(impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n")
}

/// Shared Source prelude for dyn fail-closed tests.
// local
fn xal_st_t18b_source() -> String {
    concat("(trait (Source s !e) (read-key ((x s) (k str)) -> i64 !e))\n", "(struct Mem (v i64))\n", "(struct Disk (v i64))\n", "(impl (Source Mem) (def read-key ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "(impl (Source Disk !fs) (def read-key ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n")
}

/// Wave-T18B whole-file positive program: pure effect-trait instances, :where generic, parameterized impl,
/// associated types, supertrait default method, and unreached effectful shell using Disk + dyn.
// local
fn xal_st_t18b_pos_src() -> String {
    concat(xal_st_t18b_store(), "(struct (Cached s) (inner s))\n", "(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n", "  (def store-get ((x (Cached s)) (k str)) -> i64 !e (+ 1 (store-get (Cached-inner x) k))))\n", "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n", "(trait (Store2 s !e) :super (Store s !e)\n", "  (def store-twice ((x s) (k str)) -> i64 !e (+ (store-get x k) (store-get x k))))\n", "(impl (Store2 Mem))\n", "(trait (Seq s !e) (:type Elem) (seq-head ((xs s)) -> Elem !e))\n", "(struct MemSeq (xs (list i64)))\n", "(struct DiskSeq (v i64))\n", "(impl (Seq MemSeq) (:type Elem i64) (def seq-head ((xs MemSeq)) -> i64 (len (MemSeq-xs xs))))\n", "(impl (Seq DiskSeq !fs) (:type Elem i64) (def seq-head ((xs DiskSeq)) -> i64 !fs (progn (read-file \"x\") 0)))\n", "(def (first-i64 c !e :where (Seq c !e) (= (Elem c) i64)) ((xs c)) -> i64 !e (seq-head xs))\n", "(def demo1 ((m Mem)) -> i64 (ensures (>= result 0)) (store-get m \"k\"))\n", "(def demo2 ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n", "(def demo3 ((c (Cached Mem))) -> i64 (ensures (>= result 1)) (store-get c \"k\"))\n", "(def demo4 ((m Mem)) -> i64 (ensures (>= result 0)) (store-twice m \"k\"))\n", "(def demo5 ((m MemSeq)) -> i64 (ensures (>= result 0)) (first-i64 m))\n", "(def io-shell ((d Disk) (xs (list (dyn (Store !fs))))) -> i64 !fs (progn (store-get d \"k\") (pack-dyn (Store !fs) d) 0))\n")
}

/// Module-scoped positive program with effect-parameterized trait, pure+impure impls, and :where generic.
// local
fn xal_st_t18b_mod_pos_src() -> String {
    concat("(module st (export Store store-get Mem make-Mem Mem-v Disk make-Disk lookup)\n", "  (trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n", "  (struct Mem (v i64))\n", "  (struct Disk (v i64))\n", "  (impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n", "  (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n", "  (def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k)))\n", "(import st)\n", "(def demo ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n")
}

/// Shared program for `--roots` positive (pure-ok) and negative (io-bad, dyn-bad) reachability tests.
// local
fn xal_st_t18b_roots_src() -> String {
    concat(xal_st_t18b_store(), "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n", "(def pure-ok ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n", "(def io-bad ((d Disk)) -> i64 !fs (lookup d \"k\"))\n", "(def dyn-bad ((d (dyn (Store !fs)))) -> i64 !fs 0)\n")
}

/// Extraction-time negatives `(vec roots source expected-substr)`: every one must fail with the exact diagnostic.
// local
fn xal_st_t18b_extract_negs() -> Val {
    let st = xal_st_t18b_store();
    let src = xal_st_t18b_source();
    let rsrc = xal_st_t18b_roots_src();
    vec![
        vec![
            None,
            concat(st, "(def bad ((d Disk)) -> i64 (store-get d \"k\"))"),
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ],
        vec![
            None,
            concat(st, "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))", " (def bad ((d Disk)) -> i64 (lookup d \"k\"))"),
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ],
        vec![
            None,
            concat(st, "(struct (Cached s) (inner s))", " (impl (s !e :where (Store s !e)) (Store (Cached s) !e)", "   (def store-get ((x (Cached s)) (k str)) -> i64 !e (store-get (Cached-inner x) k)))", " (def bad ((c (Cached Disk))) -> i64 (store-get c \"k\"))"),
            "Trait error: instance store for (cached disk) is effectful (!fs) and cannot be extracted"
        ],
        vec![
            vec!["io-bad"],
            rsrc,
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ],
        vec![
            None,
            concat("(trait (Log s !e) (emit ((x s)) -> i64 (!io !e)))", " (struct Mem (v i64))", " (impl (Log Mem) (def emit ((x Mem)) -> i64 !io (progn (print (Mem-v x)) 1)))", " (def bad ((m Mem)) -> i64 (emit m))"),
            "Trait error: instance log for mem is effectful (!io) and cannot be extracted"
        ],
        vec![
            None,
            concat(src, "(def bad ((d (dyn Source))) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
        ],
        vec![
            None,
            concat(src, "(def bad ((xs (list (dyn (Source !fs))))) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
        ],
        vec![
            None,
            concat(src, "(def bad ((d Disk)) -> any (pack-dyn (Source !fs) d))"),
            "Unmodelled dyn value: (dyn source) packs disk, whose method read-key is impure"
        ],
        vec![
            None,
            concat(src, "(def bad (m) (pack-dyn (Source !fs) m))"),
            "Unmodelled dyn pack site: cannot determine the concrete type packed at (pack-dyn (source !fs) ...) in defun bad"
        ],
        vec![
            None,
            concat(src, "(type DynSrc (dyn Source)) (def bad ((d DynSrc)) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program"
        ],
        vec![
            None,
            "(trait (Show s) (shw ((x s)) -> i64)) (struct Pt (x i64)) (impl (Show Pt) (def shw ((x Pt)) -> i64 (Pt-x x))) (def bad ((d (dyn Show))) -> i64 0)",
            "Unmodelled dyn value: (dyn show) has no pack site in the verified program (needed by defun bad)"
        ],
        vec![
            vec!["dyn-bad"],
            rsrc,
            "Unmodelled dyn value: (dyn store) has no pack site in the verified program (needed by defun dyn-bad)"
        ],
        vec![
            None,
            concat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Bad (v i64))", " (def io-helper ((n i64)) -> i64 !io (print n) n)", " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (io-helper (Bad-v x))))", " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
            "io-helper"
        ],
        vec![
            None,
            concat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Bad (v i64))", " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (progn (print (Bad-v x)) 1)))", " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
            "purity violation"
        ],
        vec![
            None,
            concat("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))", " (struct Disk (v i64))", " (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))", " (def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))"),
            "Verification target pure-only has zero checked instances"
        ],
        vec![
            None,
            "(trait (Bad s !io) (m ((x s)) -> i64 !io))",
            "Trait error: invalid effect parameter !io in the header of trait bad"
        ],
        vec![
            None,
            "(trait (Bad s (!e Show)) (m ((x s)) -> i64 !e))",
            "Trait error: effect parameter !e of trait bad cannot carry trait constraints"
        ],
        vec![
            None,
            "(trait (Bad s !e) (m ((x s)) -> i64 !z))",
            "Trait error: undeclared effect variable !z in method m of trait bad"
        ],
        vec![
            None,
            "(trait (Unused s !e) (m ((x s)) -> i64))",
            "Trait error: effect parameter !e of trait unused is not used by any method"
        ],
        vec![
            None,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem !e) (def m ((x Mem)) -> i64 !e 1))",
            "Impl error: concrete impl of trait store for mem cannot use effect variable !e"
        ],
        vec![
            None,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem) (def m ((x Mem)) -> i64 !io 1))",
            "Impl error: method m of trait store for mem declares effects that differ from the trait"
        ],
        vec![
            None,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct (Wrap s) (x s)) (impl (s !e) (Store (Wrap s) !e) (def m ((x (Wrap s))) -> i64 !e 1))",
            "Impl error: effect parameter !e of impl of trait store is not determined by a :where constraint"
        ],
        vec![
            None,
            concat(st, "(def (bad (a Store)) ((s a)) -> i64 (store-get s \"k\"))"),
            "Type error: constraint (a store) in bad must give the effect arguments of trait store"
        ],
        vec![
            None,
            concat("(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64))", " (impl (Store Mem) (def m ((x Mem)) -> i64 1))", " (impl (Store Mem !io) (def m ((x Mem)) -> i64 !io 2))"),
            "Impl error: overlapping impls of trait store"
        ],
        vec![
            None,
            concat(st, "(def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))", " (def bad ((d Disk)) -> i64 (pure-only d \"k\"))"),
            "Type error: impl store for disk has effects !fs incompatible with !pure required by pure-only (covariant effect parameter !e)"
        ]
    ]
}

/// Verify every extraction negative fails with its expected substring; returns `(cons ok detail-or-count)`.
// local
fn xal_st_t18b_chk_negs(cases: Val, n: i64) -> Val {
    if cases.is_none() {
        cons(true, n)
    } else {
        let c = head(cases);
        let roots = al_at(c, 0);
        let src = al_at(c, 1);
        let want = al_at(c, 2);
        let pr = xal_parse_lisp(src);
        if head(pr).is_none() {
            cons(None, concat("parse failed on negative: ", tail(pr)))
        } else {
            let (ok, msg, _dc, _lc) = xal_translate_program_roots(tail(pr), "T18bNeg", None, roots);
            if al_truthy(&(ok)) {
                cons(None, concat("accepted negative case: ", src))
            } else if (!(al_truthy(&(xal_str_contains_p(msg, want))))) {
                cons(None, concat("wrong diagnostic (", msg, ") expected (", want, ")"))
            } else {
                xal_st_t18b_chk_negs(tail(cases), al_wrap((n + 1)))
            }
        }
    }
}

/// Kernel-refuted negative source: false ensures contract over a pure effect-trait call must be refuted by Lean 4.
// local
fn xal_st_t18b_kneg_src() -> String {
    concat(xal_st_t18b_store(), "(def bad ((m Mem)) -> i64 (ensures (>= result 5)) (store-get m \"k\"))\n")
}

/// Prepare Wave-T18B live Lean 4 jobs: whole-file positive, --roots positive, module positive, and kernel negative.
// !caps: !fs
pub fn xal_st_prep_t18b(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let nr = xal_st_t18b_chk_negs(xal_st_t18b_extract_negs(), 0);
    if head(nr).is_none() {
        vec![sym("done"), None, concat("T18B negative extraction failed: ", tail(nr))]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let p1 = xal_parse_lisp(xal_st_t18b_pos_src());
        let p2 = xal_parse_lisp(xal_st_t18b_roots_src());
        let p3 = xal_parse_lisp(xal_st_t18b_mod_pos_src());
        let p4 = xal_parse_lisp(xal_st_t18b_kneg_src());
        if (head(p1).is_none() || head(p2).is_none() || head(p3).is_none() || head(p4).is_none()) {
            vec![sym("done"), None, "T18B positive/kneg source failed to parse"]
        } else {
            let (ok1, c1, dc1, _lc1) = xal_translate_program_opts(tail(p1), "T18bTest", use_pre);
            let (ok2, c2, _dc2, _lc2) = xal_translate_program_roots(tail(p2), "T18bRootsTest", use_pre, vec!["pure-ok"]);
            let (ok3, c3, _dc3, _lc3) = xal_translate_program_opts(tail(p3), "T18bModTest", use_pre);
            let (ok4, c4, _dc4, _lc4) = xal_translate_program_opts(tail(p4), "T18bKNeg", use_pre);
            if ok1.is_none() {
                vec![sym("done"), None, concat("T18B whole-file positive failed to extract: ", c1)]
            } else if ok2.is_none() {
                vec![sym("done"), None, concat("T18B --roots positive failed to extract: ", c2)]
            } else if ok3.is_none() {
                vec![sym("done"), None, concat("T18B module positive failed to extract: ", c3)]
            } else if ok4.is_none() {
                vec![sym("done"), None, concat("T18B kernel negative failed to extract: ", c4)]
            } else {
                let f1 = concat(tmp_dir, "/t18b_pos.lean");
                let f2 = concat(tmp_dir, "/t18b_roots.lean");
                let f3 = concat(tmp_dir, "/t18b_mod.lean");
                let f4 = concat(tmp_dir, "/t18b_kneg.lean");
                let has_model = if (!(al_truthy(&(xal_str_contains_p(c1, "sorry"))))) {
                    if (!(al_truthy(&(xal_str_contains_p(c2, "sorry"))))) {
                        if (!(al_truthy(&(xal_str_contains_p(c3, "sorry"))))) {
                            if al_truthy(&(xal_str_contains_p(c1, "theorem demo1_spec"))) {
                                if al_truthy(&(xal_str_contains_p(c1, "theorem demo2_spec"))) {
                                    if al_truthy(&(xal_str_contains_p(c1, "theorem demo3_spec"))) {
                                        if al_truthy(&(xal_str_contains_p(c1, "theorem demo4_spec"))) {
                                            if al_truthy(&(xal_str_contains_p(c1, "theorem demo5_spec"))) {
                                                if al_truthy(&(xal_str_contains_p(c2, "theorem pure_ok_spec"))) {
                                                    xal_str_contains_p(c3, "theorem demo_spec")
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
                        }
                    } else {
                        None
                    }
                } else {
                    None
                };
                write_file(f1, c1);
                write_file(f2, c2);
                write_file(f3, c3);
                write_file(f4, c4);
                vec![
                    sym("run"),
                    vec![vec!["t18b_pos", f1], vec!["t18b_roots", f2], vec!["t18b_mod", f3], vec!["t18b_kneg", f4]],
                    vec![f1, f2, f3, f4, dc1, tail(nr), has_model]
                ]
            }
        }
    }
}

/// Check live Lean 4.36.0 results for the Wave-T18B suite (0 sorry, 0 sorryAx, 0 warnings, kernel negative refuted).
// !caps: (!io !exec)
pub fn xal_st_finish_t18b(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("t18b-eff-traits-dyn-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("t18b-eff-traits-dyn-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let e1 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_pos", al_at(st, 0), use_pre);
        let e2 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_roots", al_at(st, 1), use_pre);
        let e3 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_mod", al_at(st, 2), use_pre);
        let e4 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18b_kneg", al_at(st, 3), use_pre);
        let ok1 = if (nth(0, e1) == 0) {
            if al_truthy(&(xal_st_no_sorry_ax_p(nth(1, e1), nth(2, e1)))) {
                xal_st_no_warn_p(nth(1, e1), nth(2, e1))
            } else {
                None
            }
        } else {
            None
        };
        let ok2 = if (nth(0, e2) == 0) {
            if al_truthy(&(xal_st_no_sorry_ax_p(nth(1, e2), nth(2, e2)))) {
                xal_st_no_warn_p(nth(1, e2), nth(2, e2))
            } else {
                None
            }
        } else {
            None
        };
        let ok3 = if (nth(0, e3) == 0) {
            if al_truthy(&(xal_st_no_sorry_ax_p(nth(1, e3), nth(2, e3)))) {
                xal_st_no_warn_p(nth(1, e3), nth(2, e3))
            } else {
                None
            }
        } else {
            None
        };
        let k4_out = concat(nth(1, e4), "\n", nth(2, e4));
        let ok4 = (if (!(nth(0, e4) == 0)) { xal_str_contains_p(k4_out, "unsolved goals") } else { None });
        let pass = if al_truthy(&(al_at(st, 6))) {
            if al_truthy(&(ok1)) {
                (if al_truthy(&(ok2)) { (if al_truthy(&(ok3)) { ok4 } else { None }) } else { None })
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report(
            "t18b-eff-traits-dyn-lean4",
            pass,
            if al_truthy(&(pass)) {
                concat("exit=0 sorry=0 warnings=0 defuns=", (al_at(st, 4)).to_string(), " rejected=", (al_at(st, 5)).to_string(), " roots_ok=t mod_ok=t kernel_refuted=1/1")
            } else {
                concat("has_model=", (if al_truthy(&(al_at(st, 6))) { "t" } else { "nil" }), " ok1=", (if al_truthy(&(ok1)) { "t" } else { "nil" }), " rc1=", (nth(0, e1)).to_string(), " err1=", nth(2, e1), " ok2=", (if al_truthy(&(ok2)) { "t" } else { "nil" }), " rc2=", (nth(0, e2)).to_string(), " err2=", nth(2, e2), " ok3=", (if al_truthy(&(ok3)) { "t" } else { "nil" }), " rc3=", (nth(0, e3)).to_string(), " err3=", nth(2, e3), " ok4=", (if al_truthy(&(ok4)) { "t" } else { "nil" }), " rc4=", (nth(0, e4)).to_string())
            }
        )
    }
}

