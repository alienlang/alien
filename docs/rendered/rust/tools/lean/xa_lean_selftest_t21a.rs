// [Alien pure view (rust) | 16 fns, 0 structs | 5 effectful]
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

/// Positive Wave-T21A program covering i64, f64, str, custom field, generic, phantom, chained, refined,
/// nested struct field with refined newtype, carrier form, and traits on nominal newtypes.
// local
fn xal_st_t21a_pos_src() -> String {
    concat("(newtype UserId i64)\n", "(newtype OrderId i64)\n", "(newtype Meters f64)\n", "(newtype Price f64 amount)\n", "(newtype Name str)\n", "(newtype (Tagged a) a)\n", "(struct User (u i64))\n", "(newtype (Id a) i64)\n", "(newtype A i64)\n", "(newtype B A)\n", "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(struct Server (port Port))\n", "(struct Pt (x i64))\n", "(newtype Wrap Pt)\n", "(newtype Flag bool)\n", "(data Ep (Tcp (p Port)) (Udp (n i64)))\n", "(struct carid (val (__xa_ntbase i64)))\n", "(struct carport (val (__xa_ntbase i64) (and (>= val 1) (<= val 65535))))\n", "(trait (Tag a) (tag-num ((x a)) -> i64))\n", "(impl (Tag UserId) (def tag-num ((x UserId)) -> i64 (userid-val x)))\n", "(impl (Tag OrderId) (def tag-num ((x OrderId)) -> i64 (+ (orderid-val x) 1)))\n", "(def rt-uid ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n", "(def upd-uid ((u UserId) (y i64)) -> i64 (ensures (= result y)) (userid-val (userid-with-val u y)))\n", "(def id-m ((m Meters)) -> Meters (make-meters (meters-val m)))\n", "(def id-pr ((p Price)) -> Price (price-with-amount p (price-amount p)))\n", "(def name-len ((n Name)) -> i64 (ensures (= result (len (name-val n)))) (len (name-val n)))\n", "(def rt-tag ((x i64)) -> i64 (ensures (= result x)) (tagged-val (make-tagged x)))\n", "(def mk-ph ((x i64)) -> (Id User) (make-id x))\n", "(def rt-ph ((x i64)) -> i64 (ensures (= result x)) (id-val (mk-ph x)))\n", "(def rt-chain ((x i64)) -> i64 (ensures (= result x)) (a-val (b-val (make-b (make-a x)))))\n", "(def rt-car ((x i64)) -> i64 (ensures (= result x)) (carid-val (make-carid x)))\n", "(def ok-carport ((p Carport)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (carport-val p))\n", "(def use-port ((p Port)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val p))\n", "(def ok-80 () -> i64 (ensures (= result 80)) (port-val (make-port 80)))\n", "(def mk-srv ((x i64)) -> Server (requires (and (>= x 1) (<= x 65535))) (make-Server (make-port x)))\n", "(def srv-port ((s Server)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (port-val (Server-port s)))\n", "(def mk-ep ((p Port)) -> Ep (Tcp p))\n", "(def ep-ok ((e Ep)) -> (i64 (>= result 1)) (match e ((Tcp p) (port-val p)) ((Udp n) 1)))\n", "(def tag-u ((u UserId)) -> i64 (ensures (= result (userid-val u))) (tag-num u))\n", "(def tag-o ((o OrderId)) -> i64 (ensures (= result (+ (orderid-val o) 1))) (tag-num o))\n", "(def eq-uid ((u UserId) (v UserId)) -> bool (ensures (equal result (= (userid-val u) (userid-val v)))) (= u v))\n", "(def same-uid ((u UserId)) -> UserId (ensures (= result u)) u)\n", "(def eq-mk ((x i64) (y i64)) -> bool (ensures (equal result (= x y))) (= (make-userid x) (make-userid y)))\n", "(def eq-name ((a Name) (b Name)) -> bool (ensures (equal result (equal (name-val a) (name-val b)))) (equal a b))\n", "(def eq-port ((p Port) (q Port)) -> bool (ensures (equal result (= (port-val p) (port-val q)))) (= p q))\n", "(def uid-p-ok ((u UserId)) -> bool (ensures (eq result t)) (userid-p u))\n", "(def opt-uid ((u (? UserId))) -> i64 (ensures (>= result 0)) (if (null u) 0 (let ((v (userid-val u))) (if (>= v 0) v 0))))\n", "(def mk-opt-uid ((x i64)) -> (? UserId) (ensures (if (null result) (< x 0) (= (userid-val result) x)))\n", "  (if (< x 0) nil (make-userid x)))\n", "(def use-opt-uid ((x i64)) -> i64 (ensures (>= result 0)) (opt-uid (make-userid x)))\n", "(def eq-b ((x B) (y B)) -> bool (ensures (equal result (= (a-val (b-val x)) (a-val (b-val y))))) (= x y))\n", "(def opt-port ((p (? Port))) -> i64 (ensures (>= result 1)) (if (null p) 1 (port-val p)))\n", "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n", "(def uid-p-req ((x i64)) -> bool (requires (> x 0)) (ensures (eq result t)) (userid-p (req-uid x)))\n")
}

/// Kernel-rejected Wave-T24 paper cut A negatives: false claims over newtype `=` (chains included), `<n>-p` (whose
/// operand keeps its callee `requires`), `(? N)` and `(? Port)` invariants, and an unguarded `make-port` under a
/// nullable return or inside an equality.
// local
fn xal_st_t24_knegs() -> Val {
    let nts = "(newtype UserId i64)\n(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n";
    vec![
        vec![
            "t24_kneg_eq",
            "T24KNegEq",
            concat(nts, "(def bad ((u UserId) (v UserId)) -> bool (ensures (eq result t)) (= u v))\n")
        ],
        vec![
            "t24_kneg_eq_mk",
            "T24KNegEqMk",
            concat(nts, "(def bad ((x i64) (y i64)) -> bool (ensures (eq result t)) (= (make-userid x) (make-userid y)))\n")
        ],
        vec![
            "t24_kneg_pred",
            "T24KNegPred",
            concat(nts, "(def bad ((u UserId)) -> bool (ensures (not result)) (userid-p u))\n")
        ],
        vec![
            "t24_kneg_opt",
            "T24KNegOpt",
            concat(nts, "(def bad ((u (? UserId))) -> i64 (ensures (>= result 1)) (if (null u) 0 (userid-val u)))\n")
        ],
        vec![
            "t24_kneg_opt_port",
            "T24KNegOptPort",
            concat(nts, "(def bad ((x i64)) -> (? Port) (if (< x 0) nil (make-port x)))\n")
        ],
        vec![
            "t24_kneg_eq_port",
            "T24KNegEqPort",
            concat(nts, "(def bad ((x i64)) -> bool (= (make-port x) (make-port 5)))\n")
        ],
        vec![
            "t24_kneg_pred_req",
            "T24KNegPredReq",
            concat(nts, "(def req-uid ((x i64)) -> UserId (requires (> x 0)) (make-userid x))\n", "(def bad ((x i64)) -> bool (ensures (eq result t)) (userid-p (req-uid x)))\n")
        ],
        vec![
            "t24_kneg_opt_port_inv",
            "T24KNegOptPortInv",
            concat(nts, "(def bad ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 (port-val p)))\n")
        ],
        vec![
            "t24_kneg_chain_eq",
            "T24KNegChainEq",
            concat(nts, "(newtype A UserId)\n(def bad ((x A) (y A)) -> bool (ensures (eq result t)) (= x y))\n")
        ]
    ]
}

/// Module-scoped newtype positive program (carrier form inside a module, affine `&Buf` and plain-base `&Ids` borrows).
// local
fn xal_st_t21a_mod_src() -> String {
    concat("(module acct (export UserId make-userid userid-val Port make-port port-val)\n", "  (newtype UserId i64)\n", "  (struct port (val (__xa_ntbase (i64 p (and (>= p 1) (<= p 65535)))))))\n", "(import acct)\n", "(newtype Buf !i64-vec)\n", "(def peek-buf ((b &Buf)) -> i64 (ensures (>= result 0)) (i64-vec-len (buf-val b)))\n", "(newtype Ids i64-vec)\n", "(def peek-ids ((m &Ids)) -> i64 (ensures (>= result 0)) (i64-vec-len (ids-val m)))\n", "(def ok-mod ((x i64)) -> i64 (ensures (= result x)) (userid-val (make-userid x)))\n", "(def ok-mport ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n")
}

/// Kernel-rejected negative 1: `(make-port 0)` violates refined newtype obligation.
// local
fn xal_st_t21a_kneg_zero() -> String {
    concat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(def bad () -> Port (make-port 0))\n")
}

/// Kernel-rejected negative 2: passing an unrefined i64 into `make-port` without proving range.
// local
fn xal_st_t21a_kneg_unref() -> String {
    concat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def bad ((x i64)) -> i64 (ensures (>= result 1)) (use-port (make-port x)))\n")
}

/// Kernel-rejected negative 3 (`t21_neg_nt_refine_forge_any`): untyped `any` (`AVal`) law claiming `port-val`
/// always satisfies `>= 1` must be refuted by the Lean kernel (on the erased AVal path, `port_val (AVal.int 0) = AVal.int 0`).
// local
fn xal_st_t21a_kneg_forge_any() -> String {
    concat("(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(law forge-any (x) (>= (port-val x) 1) t)\n")
}

/// Kernel-rejected negative 4 (C1): struct-based and bool-based newtype predicates MUST NOT prove constant `t` on `AVal`.
// local
fn xal_st_t21a_kneg_wrap_p() -> String {
    concat("(struct Pt (x i64))\n", "(newtype Wrap Pt)\n", "(law bad-wrap (x) (wrap-p x) t)\n")
}

/// Kernel-rejected negative 5 (C1): bool-based newtype predicate uses `aIsBoolMember`, never constant `aTrue`.
// local
fn xal_st_t21a_kneg_flag_p() -> String {
    concat("(newtype Flag bool)\n", "(law bad-flag (x) (flag-p x) t)\n")
}

/// Extraction-rejected negatives `(vec source expected-substr)`: forge-through-any in defs, `->>` bad head, diagnostics.
// local
fn xal_st_t21a_extract_negs() -> Val {
    let port = "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n";
    vec![
        vec![
            concat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge ((x any)) -> i64 (ensures (>= result 1)) (use-port x))\n"),
            "cannot extract contract for forge"
        ],
        vec![
            concat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge ((x any)) -> i64 (use-port x))\n"),
            "untyped function 'forge' calls or references 'use-port'"
        ],
        vec![
            concat(port, "(def use-port ((p Port)) -> i64 (ensures (>= result 1)) (port-val p))\n", "(def forge (x) (use-port x))\n"),
            "untyped function 'forge' calls or references 'use-port'"
        ],
        vec!["(def bad ((x i64)) -> i64 (->> x newtype))\n", "Invalid ->> step"],
        vec!["(newtype or i64)\n", "newtype: invalid type name"],
        vec!["(newtype (Box tuple) (list tuple))\n", "newtype: invalid type parameter"],
        vec!["(newtype (Bad a a) a)\n", "newtype: duplicate type parameter"],
        vec!["(newtype Bad !nil)\n", "newtype: invalid base type"],
        vec!["(newtype Bad i64 p)\n", "newtype: invalid field name"],
        vec!["(newtype Bad i64 _)\n", "newtype: invalid field name"],
        vec!["(newtype A B) (newtype B A)\n", "newtype: cyclic newtype definition"],
        vec!["(newtype (Buf N) (vec i64 N))\n", "newtype: length parameter"],
        vec![
            concat("(struct Pt (x i64)) (newtype Wrap Pt)\n", "(def f ((x (or Wrap str))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
            "cannot extract contract for f"
        ],
        vec![
            concat("(struct Pt (x i64)) (newtype Wrap Pt)\n", "(def f ((x (? Wrap))) -> bool (ensures (eq result t)) (wrap-p x))\n"),
            "cannot extract contract for f"
        ],
        vec![
            concat("(newtype Flag bool)\n", "(def f ((a Flag)) -> bool (ensures (eq result t)) (if (equal a (make-flag nil)) t (equal a (make-flag t))))\n"),
            "cannot extract contract for f"
        ]
    ]
}

/// Checks every extraction-time negative case, returning `(cons ok count-or-detail)`.
// local
fn xal_st_t21a_chk_negs(cases: Val, n: i64) -> Val {
    if cases.is_none() {
        cons(true, n)
    } else {
        let c = head(cases);
        let src = al_at(c, 0);
        let want = al_at(c, 1);
        let pr = xal_parse_lisp(src);
        if head(pr).is_none() {
            cons(None, concat("parse failed on negative: ", tail(pr)))
        } else {
            let (ok, msg, _dc, _lc) = xal_translate_program_opts(tail(pr), "T21aNeg", None);
            if al_truthy(&(ok)) {
                cons(None, concat("accepted negative case: ", src))
            } else if (!(al_truthy(&(xal_str_contains_p(msg, want))))) {
                cons(None, concat("wrong diagnostic (", msg, ") expected (", want, ")"))
            } else {
                xal_st_t21a_chk_negs(tail(cases), al_wrap((n + 1)))
            }
        }
    }
}

/// Verifies structural properties of extracted positive Lean code: typed `structure` without proof field,
/// erased untyped `AVal` path (no `AVal.rawStruct` / `__struct_userid` / `__struct_port`), and 0 `sorry`.
// local
fn xal_st_t21a_model_ok_p(c1: String, c2: String) -> bool {
    if (!(al_truthy(&(xal_str_contains_p(c1, "sorry"))))) {
        if (!(al_truthy(&(xal_str_contains_p(c2, "sorry"))))) {
            if al_truthy(&(xal_str_contains_p(c1, "structure Userid where\n  val : Int"))) {
                if al_truthy(&(xal_str_contains_p(c1, "structure Port where\n  val : Int"))) {
                    if al_truthy(&(xal_str_contains_p(c1, "structure Meters where\n  val : Float"))) {
                        if al_truthy(&(xal_str_contains_p(c1, "structure Name where\n  val : List UInt8"))) {
                            if al_truthy(&(xal_str_contains_p(c1, "structure Id (a : Type) where\n  val : Int"))) {
                                if (!(al_truthy(&(xal_str_contains_p(c1, "__struct_userid"))))) {
                                    if (!(al_truthy(&(xal_str_contains_p(c1, "__struct_port"))))) {
                                        if (!(al_truthy(&(xal_str_contains_p(c1, "__struct_meters"))))) {
                                            if (!(al_truthy(&(xal_str_contains_p(c1, "AVal.rawStruct 0 \"__struct_userid\""))))) {
                                                if al_truthy(&(xal_str_contains_p(
                                                        c1,
                                                        "def wrap_p (v : AVal) : AVal := if (aIsRawStruct 0 \"__struct_pt\" 1) v then aTrue else AVal.nil"
                                                    ))) {
                                                    if al_truthy(&(xal_str_contains_p(
                                                            c1,
                                                            "def flag_p (v : AVal) : AVal := if aIsBoolMember v then aTrue else AVal.nil"
                                                        ))) {
                                                        if al_truthy(&(xal_str_contains_p(c1, "theorem rt_uid_spec"))) {
                                                            if al_truthy(&(xal_str_contains_p(c1, "theorem use_port_spec"))) {
                                                                if al_truthy(&(xal_str_contains_p(c1, "theorem srv_port_spec"))) {
                                                                    if al_truthy(&(xal_str_contains_p(c1, "theorem ep_ok_spec"))) {
                                                                        if al_truthy(&(xal_str_contains_p(c1, "theorem tag_u_spec"))) {
                                                                            if al_truthy(&(xal_str_contains_p(c1, "theorem eq_uid_spec"))) {
                                                                                if al_truthy(&(xal_str_contains_p(c1, "theorem eq_name_spec"))) {
                                                                                    if al_truthy(&(xal_str_contains_p(c1, "theorem uid_p_ok_spec"))) {
                                                                                        if al_truthy(&(xal_str_contains_p(c1, "theorem opt_uid_spec"))) {
                                                                                            if al_truthy(&(xal_str_contains_p(c1, "theorem mk_opt_uid_spec"))) {
                                                                                                if al_truthy(&(xal_str_contains_p(c1, "theorem eq_b_spec"))) {
                                                                                                    if al_truthy(&(xal_str_contains_p(c1, "theorem opt_port_spec"))) {
                                                                                                        if al_truthy(&(xal_str_contains_p(c1, "theorem uid_p_req_spec"))) {
                                                                                                            if al_truthy(&(xal_str_contains_p(c2, "theorem ok_mod_spec"))) {
                                                                                                                if al_truthy(&(xal_str_contains_p(c2, "theorem ok_mport_spec"))) {
                                                                                                                    if al_truthy(&(xal_str_contains_p(c2, "theorem peek_buf_spec"))) {
                                                                                                                        xal_str_contains_p(c2, "theorem peek_ids_spec")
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
}

/// Extracts and writes one kernel-negative `.lean` file, returning `(cons t (list key path))` or `(cons nil err)`.
// local
// !caps: !fs
fn xal_st_t21a_prep_kneg(key: String, mod_name: String, src: String, tmp_dir: String, use_pre: Val) -> Val {
    let pr = xal_parse_lisp(src);
    if head(pr).is_none() {
        cons(None, concat("T21A ", key, " failed to parse"))
    } else {
        let (ok, code, _dc, _lc) = xal_translate_program_opts(tail(pr), mod_name, use_pre);
        if ok.is_none() {
            cons(None, concat("T21A ", key, " failed to extract: ", code))
        } else {
            let fp = concat(tmp_dir, "/", key, ".lean");
            write_file(fp, code);
            cons(true, vec![key, fp])
        }
    }
}

/// Extracts and writes a list of `(list key mod-name src)` kernel negatives, returning `(cons t jobs)` or `(cons nil err)`.
// local
// !caps: !fs
fn xal_st_t21a_prep_knegs(specs: Val, tmp_dir: String, use_pre: Val, acc: Val) -> Val {
    if specs.is_none() {
        cons(true, reverse(acc))
    } else {
        let sp = head(specs);
        let r = xal_st_t21a_prep_kneg(nth(0, sp), nth(1, sp), nth(2, sp), tmp_dir, use_pre);
        if head(r).is_none() {
            r
        } else {
            xal_st_t21a_prep_knegs(tail(specs), tmp_dir, use_pre, cons(tail(r), acc))
        }
    }
}

/// Checks that every kernel-negative job failed under Lean 4 (`unsolved goals`, or an unprovable `requires` auto-param),
/// returning `(cons ok count-or-detail)`.
// local
// !caps: (!io !exec)
fn xal_st_t21a_chk_knegs(jobs: Val, lean_bin: Val, tmp_dir: Val, res_map: Val, use_pre: Val, n: i64) -> Val {
    if jobs.is_none() {
        cons(true, n)
    } else {
        let j = head(jobs);
        let e = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, nth(0, j), nth(1, j), use_pre);
        let out = concat(nth(1, e), "\n", nth(2, e));
        if ((!(nth(0, e) == 0)) &&
            (al_truthy(&(xal_str_contains_p(out, "unsolved goals"))) ||
                al_truthy(&(xal_str_contains_p(out, "could not synthesize default value"))))) {
            xal_st_t21a_chk_knegs(tail(jobs), lean_bin, tmp_dir, res_map, use_pre, al_wrap((n + 1)))
        } else {
            cons(None, concat(nth(0, j), " rc=", (nth(0, e)).to_string(), " out=", out))
        }
    }
}

/// Prepares Wave-T21A live Lean 4 jobs: whole-file positive, module positive, and 14 kernel-refuted negatives.
// !caps: !fs
pub fn xal_st_prep_t21a(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let nr = xal_st_t21a_chk_negs(xal_st_t21a_extract_negs(), 0);
    if head(nr).is_none() {
        vec![sym("done"), None, concat("T21A negative extraction failed: ", tail(nr))]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let p1 = xal_parse_lisp(xal_st_t21a_pos_src());
        let p2 = xal_parse_lisp(xal_st_t21a_mod_src());
        if (head(p1).is_none() || head(p2).is_none()) {
            vec![sym("done"), None, "T21A positive source failed to parse"]
        } else {
            let (ok1, c1, dc1, _lc1) = xal_translate_program_opts(tail(p1), "T21aPos", use_pre);
            let (ok2, c2, _dc2, _lc2) = xal_translate_program_opts(tail(p2), "T21aMod", use_pre);
            if ok1.is_none() {
                vec![sym("done"), None, concat("T21A positive failed to extract: ", c1)]
            } else if ok2.is_none() {
                vec![sym("done"), None, concat("T21A module positive failed to extract: ", c2)]
            } else {
                let kr = xal_st_t21a_prep_knegs(cons(
                    vec!["t21a_kneg_zero", "T21aKNegZero", xal_st_t21a_kneg_zero()],
                    cons(
                        vec!["t21a_kneg_unref", "T21aKNegUnref", xal_st_t21a_kneg_unref()],
                        cons(
                            vec!["t21a_kneg_forge_any", "T21aKNegForgeAny", xal_st_t21a_kneg_forge_any()],
                            cons(
                                vec!["t21a_kneg_wrap_p", "T21aKNegWrapP", xal_st_t21a_kneg_wrap_p()],
                                cons(vec!["t21a_kneg_flag_p", "T21aKNegFlagP", xal_st_t21a_kneg_flag_p()], xal_st_t24_knegs())
                            )
                        )
                    )
                ), tmp_dir, use_pre, None);
                if head(kr).is_none() {
                    vec![sym("done"), None, tail(kr)]
                } else {
                    let f1 = concat(tmp_dir, "/t21a_pos.lean");
                    let f2 = concat(tmp_dir, "/t21a_mod.lean");
                    let mok = xal_st_t21a_model_ok_p(c1, c2);
                    write_file(f1, c1);
                    write_file(f2, c2);
                    vec![
                        sym("run"),
                        cons(vec!["t21a_pos", f1], cons(vec!["t21a_mod", f2], tail(kr))),
                        vec![f1, f2, tail(kr), dc1, tail(nr), mok]
                    ]
                }
            }
        }
    }
}

/// Verifies live Lean 4.36.0 results for Wave-T21A (0 sorry, 0 sorryAx, 0 warnings, 14/14 kernel negatives refuted).
// !caps: (!io !exec)
pub fn xal_st_finish_t21a(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("t21a-newtypes-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("t21a-newtypes-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let e1 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21a_pos", al_at(st, 0), use_pre);
        let e2 = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21a_mod", al_at(st, 1), use_pre);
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
        let kr = xal_st_t21a_chk_knegs(al_at(st, 2), lean_bin, tmp_dir, res_map, use_pre, 0);
        let pass = if al_truthy(&(al_at(st, 5))) {
            (if al_truthy(&(ok1)) { (if al_truthy(&(ok2)) { head(kr) } else { None }) } else { None })
        } else {
            None
        };
        xal_st_report(
            "t21a-newtypes-lean4",
            pass,
            if al_truthy(&(pass)) {
                concat("exit=0 sorry=0 warnings=0 defuns=", (al_at(st, 3)).to_string(), " extract_rej=", (al_at(st, 4)).to_string(), " kernel_refuted=", tail(kr).to_string(), "/", tail(kr).to_string())
            } else {
                concat("mok=", (if al_truthy(&(al_at(st, 5))) { "t" } else { "nil" }), " ok1=", (if al_truthy(&(ok1)) { "t" } else { "nil" }), " rc1=", (nth(0, e1)).to_string(), " err1=", nth(2, e1), " ok2=", (if al_truthy(&(ok2)) { "t" } else { "nil" }), " rc2=", (nth(0, e2)).to_string(), " err2=", nth(2, e2), " kneg=", (if al_truthy(&(head(kr))) { "ok" } else { tail(kr).to_string() }))
            }
        )
    }
}

