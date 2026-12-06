// [Alien pure view (rust) | 684 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Builds a list of `n` `0` (`any`) gradual-type tags.
pub fn xa_typ_mk_zeros(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_typ_mk_zeros((n - 1), cons(0, acc))
    }
}

/// Returns the tail (result-producing) expression of a `progn`/`let`/clause body list.
pub fn xa_typ_last_expr(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        xa_typ_last_expr(tail(xs))
    }
}

/// Lattice join of two gradual types: ignores unreachable `"__err__"` branches and widens mismatches to `0` (`any`).
pub fn xa_typ_join2(acc: Val, val: Val) -> Val {
    if (val == "__err__") {
        acc
    } else if (val == 0) {
        0
    } else if acc.is_none() {
        val
    } else if (acc == val) {
        acc
    } else {
        0
    }
}

/// Tests whether a mono-pass descriptor is one of the four numeric scalars (`1` is `i64`).
pub fn xa_typ_num_base_mono_p(d: Val) -> Val {
    ((d == 1) || ((d == "int") || ((d == "num") || (d == "f64"))))
}

/// Mono-pass result type of a 2-argument `+`/`-`/`*`/`/`: keeps the legacy `f64 x f64 -> f64` and
/// `otherwise gradual` rules untouched, and adds the exact lattice once an `int` or `num` operand appears
/// (`i64 x int -> int`, `int x f64 -> num`, `num x anything-numeric -> num`), so an inexact result never
/// reaches an `i64`, `int` or `f64` slot unchecked.
pub fn xa_typ_num_res_mono(a: Val, b: Val) -> Val {
    if ((a == "f64") && (b == "f64")) {
        "f64"
    } else if (if al_truthy(&(xa_typ_num_base_mono_p(a))) { xa_typ_num_base_mono_p(b) } else { None }).is_none() {
        0
    } else if ((xa_str_in(a, "int", "num")).is_none() && (xa_str_in(b, "int", "num")).is_none()) {
        0
    } else if (((a == 1) || (a == "int")) && ((b == 1) || (b == "int"))) {
        "int"
    } else {
        "num"
    }
}

/// Mono descriptor of an integer literal in Pass A, matching the generic checker's `xa-gtyp-int-lit-type`: a
/// 61-bit fixnum is `i64` (`1`); a BigInt still inside the signed 64-bit range stays gradual (`0`), because raw
/// `i64` struct fields, `i64-vec` slots and the 64-bit builtins legitimately take one (the `allowbig` codegen
/// path); anything wider is the exact `int`, whose `"int"` runtime guards AIR lowering now emits.
pub fn xa_typ_int_lit_type(x: Val) -> Val {
    if al_truthy(&(xa_fixnum_fits(x))) {
        1
    } else if ((x >= -9223372036854775808) && (x <= 9223372036854775807)) {
        0
    } else {
        "int"
    }
}

pub fn xa_typ_quote_type(qv: Val) -> Val {
    if qv.is_none() {
        0
    } else if al_eq(qv, true) {
        "bool"
    } else if f64p(qv) {
        "f64"
    } else if numberp(qv) {
        xa_typ_int_lit_type(qv)
    } else if stringp(qv) {
        "str"
    } else if symbolp(qv) {
        "sym"
    } else if pairp(qv) {
        if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
            "vec"
        } else {
            "pair"
        }
    } else if vecp(qv) {
        "vec"
    } else {
        0
    }
}

/// Queues short-circuit operands that must have the selected truth value.
pub fn xa_typ_f64_push_tests(tests: Val, truth: Val, stk: Val) -> Val {
    if pairp(tests) {
        xa_typ_f64_push_tests(tail(tests), truth, cons(cons(head(tests), truth), stk))
    } else {
        stk
    }
}

/// Names the scalar type a 1-argument numeric predicate proves about its argument, or `nil` for every other
/// builtin: `f64p` proves `f64`, `integerp` proves the exact `int`, and `fixnump` proves the 61-bit `i64`.
pub fn xa_typ_scalar_pred_target(name: Val) -> Val {
    if (name == "f64p") {
        "f64"
    } else if (name == "integerp") {
        "int"
    } else if (name == "fixnump") {
        "i64"
    } else {
        None
    }
}

/// Collects `(local . proved-scalar-type)` facts from unshadowed `f64p` / `integerp` / `fixnump` calls along a test path.
pub fn xa_typ_f64_test_vars(stk: Val, env: Val, funs: Val, mset: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let test = head(head(stk));
        let truth = tail(head(stk));
        let rem = tail(stk);
        if (pairp(test) && symbolp(head(test))) {
            let hn = head(test).to_string();
            let args = tail(test);
            if ((al_truthy(&(truth)) && (hn == "and")) || (truth.is_none() && (hn == "or"))) {
                xa_typ_f64_test_vars(xa_typ_f64_push_tests(args, truth, rem), env, funs, mset, acc)
            } else if (pairp(args) && tail(args).is_none()) {
                let name = xa_bi_name(hn);
                let isnot = (name == "not");
                let tgt = if (al_truthy(&(truth)) && symbolp(head(args))) {
                    xa_typ_scalar_pred_target(name)
                } else {
                    None
                };
                if (!(al_truthy(&(isnot)) || al_truthy(&(tgt)))) {
                    xa_typ_f64_test_vars(rem, env, funs, mset, acc)
                } else if ((!al_truthy(&(xa_bi_alias_p(hn)))) &&
                    (al_truthy(&(xa_sb_has_p(hn, env))) || al_truthy(&(xa_sb_has_p(hn, funs))))) {
                    xa_typ_f64_test_vars(rem, env, funs, mset, acc)
                } else if al_truthy(&(isnot)) {
                    xa_typ_f64_test_vars(cons(cons(head(args), truth.is_none()), rem), env, funs, mset, acc)
                } else {
                    let vn = head(args).to_string();
                    xa_typ_f64_test_vars(rem, env, funs, mset, if (al_truthy(&(xa_sb_has_p(vn, env))) && (xa_sb_has_p(vn, mset)).is_none()) {
                        cons(cons(vn, tgt), acc)
                    } else {
                        acc
                    })
                }
            } else {
                xa_typ_f64_test_vars(rem, env, funs, mset, acc)
            }
        } else {
            xa_typ_f64_test_vars(rem, env, funs, mset, acc)
        }
    }
}

/// Refined mono descriptor a local of current type `tp` takes once a scalar predicate proving `tgt` holds,
/// or `'dead` when no value of `tp` can satisfy the predicate (making the branch unreachable). `fixnump` and
/// `integerp` accept any numeric or gradual current type, and both keep the narrower side of the lattice.
/// A compound `(or ...)` / `(opt ...)` descriptor is refined, never killed: `(or int str)` under `integerp`
/// narrows to its integer member exactly as `(or f64 str)` under `f64p` narrows to `f64`.
pub fn xa_typ_pred_refine_one(tp: Val, tgt: Val) -> Val {
    if (tgt == "f64") {
        if ((tp == 1) ||
            (stringp(tp) &&
                (!(al_truthy(&(xa_str_in(tp, "f64", "opt:f64", "float", "any", "__err__", "num", "opt:num"))))))) {
            sym("dead")
        } else {
            "f64"
        }
    } else if (tgt == "int") {
        if (tp == 1) {
            1
        } else if (tp.is_none() || (tp == 0)) {
            "int"
        } else if stringp(tp).is_none() {
            "int"
        } else if al_truthy(&(xa_str_in(tp, "int", "num", "opt:int", "opt:num", "any", "__err__"))) {
            "int"
        } else {
            sym("dead")
        }
    } else {
        if (tp == 1) {
            1
        } else if (tp.is_none() || (tp == 0)) {
            1
        } else if stringp(tp).is_none() {
            1
        } else if al_truthy(&(xa_str_in(tp, "int", "num", "opt:int", "opt:num", "any", "__err__"))) {
            1
        } else {
            sym("dead")
        }
    }
}

/// Refines immutable locals through `(local . proved-type)` facts and returns nil when one of them makes the
/// path unreachable.
pub fn xa_typ_f64_refine(vars: Val, env: Val) -> Val {
    if vars.is_none() {
        cons(true, env)
    } else {
        let vn = head(head(vars));
        let tgt = tail(head(vars));
        let nt = xa_typ_pred_refine_one(xa_sb_get_val(vn, env), tgt);
        if al_eq(nt, sym("dead")) {
            None
        } else {
            xa_typ_f64_refine(tail(vars), xa_avl_put(vn, nt, env))
        }
    }
}

/// Extracts `(vnm . struct-name)` from a `match`-generated boxed or raw struct predicate expression, or `nil`.
pub fn xa_struct_match_test_pair(test: Val) -> Val {
    if (pairp(test) &&
        symbolp(head(test)) &&
        ((head(test).to_string() == "__xa_raw_f64_struct_p") ||
            (head(test).to_string() == "__xa_raw_i64_struct_p")) &&
        (xa_list_len(tail(test)) == 3) &&
        symbolp(nth(1, test))) {
        let qtag = nth(3, test);
        if (pairp(qtag) && (head(qtag) == sym("quote")) && pairp(tail(qtag)) && symbolp(nth(1, qtag))) {
            let qs = (nth(1, qtag)).to_string();
            if ((qs.len() >= 10) &&
                ((&qs[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__struct_")) {
                cons(
                    (nth(1, test)).to_string(),
                    (&qs[9..qs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                )
            } else {
                None
            }
        } else {
            None
        }
    } else if (pairp(test) &&
        symbolp(head(test)) &&
        (head(test).to_string() == "and") &&
        (xa_list_len(tail(test)) == 2)) {
        let p1 = nth(1, test);
        let p2 = nth(2, test);
        if (pairp(p1) &&
            symbolp(head(p1)) &&
            ((head(p1).to_string() == "__xa_plain_vec_p") || (head(p1).to_string() == "__xa_b_vecp")) &&
            (xa_list_len(tail(p1)) == 1) &&
            symbolp(nth(1, p1)) &&
            pairp(p2) &&
            symbolp(head(p2)) &&
            (head(p2).to_string() == "and") &&
            (xa_list_len(tail(p2)) == 2)) {
            let p2b = nth(2, p2);
            if (pairp(p2b) &&
                symbolp(head(p2b)) &&
                (head(p2b).to_string() == "__xa_b_eq") &&
                (xa_list_len(tail(p2b)) == 2)) {
                let qtag = nth(2, p2b);
                if (pairp(qtag) && (head(qtag) == sym("quote")) && pairp(tail(qtag)) && symbolp(nth(1, qtag))) {
                    let qs = (nth(1, qtag)).to_string();
                    if ((qs.len() >= 10) &&
                        ((&qs[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__struct_")) {
                        cons(
                            (nth(1, p1)).to_string(),
                            (&qs[9..qs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        )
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

/// Tests whether a `match`-generated struct predicate is statically guaranteed true in mono env `env`.
pub fn xa_typ_struct_match_always_true_p(test: Val, env: Val, state: Val) -> Val {
    let pr = xa_struct_match_test_pair(test);
    if pr.is_none() {
        None
    } else {
        let vnm = head(pr);
        let sn = tail(pr);
        let hit = (if al_truthy(&(xa_sb_has_p(vnm, nth(3, state)))) { None } else { xa_avl_get(vnm, env) });
        ((!hit.is_none()) && (tail(hit) == concat("struct:", sn)))
    }
}

/// Applies float facts to the selected branch of a test, pruning unreachable `else` branches of `match` struct checks.
pub fn xa_typ_f64_test_env(test: Val, truth: Val, env: Val, state: Val) -> Val {
    if (truth.is_none() && al_truthy(&(xa_typ_struct_match_always_true_p(test, env, state)))) {
        None
    } else {
        xa_typ_f64_refine(xa_typ_f64_test_vars(vec![cons(test, truth)], env, nth(5, state), nth(3, state), None), env)
    }
}

/// Looks up a variable's gradual type in the local type environment, defaulting to `0` (`any`).
pub fn xa_typ_env_get(nm: Val, env: Val) -> Val {
    let hit = xa_avl_get(nm, env);
    if hit.is_none() {
        0
    } else {
        tail(hit)
    }
}

/// Binds formal parameters to their declared gradual types in the local type environment (shadowing extras to `0`).
pub fn xa_typ_env_bind_params(params: Val, ptypes: Val, env: Val) -> Val {
    if params.is_none() {
        env
    } else if ptypes.is_none() {
        xa_typ_env_shadow(params, env)
    } else {
        xa_typ_env_bind_params(tail(params), tail(ptypes), xa_avl_put(head(params).to_string(), head(ptypes), env))
    }
}

/// Refines dynamic locals without replacing type parameters or unresolved unification variables.
pub fn xa_gtyp_f64_refine(vars: Val, env: Val, subst: Val) -> Val {
    if vars.is_none() {
        cons(true, env)
    } else {
        let vn = head(head(vars));
        let tgt = tail(head(vars));
        let tp = xa_gtyp_deref(xa_sb_get_val(vn, head(env)), subst);
        if (!(tgt == "f64")) {
            xa_gtyp_f64_refine(tail(vars), env, subst)
        } else if (pairp(tp) && (head(tp) == "?")) {
            let in_ = xa_gtyp_deref(nth(1, tp), subst);
            if (pairp(in_) && (head(in_) == "tp")) {
                xa_gtyp_f64_refine(tail(vars), env, subst)
            } else if (in_.is_none() || (in_ == "f64") || (in_ == "float") || (pairp(in_) && (head(in_) == "uv"))) {
                xa_gtyp_f64_refine(tail(vars), xa_gtyp_env_put(vn, "f64", env), subst)
            } else {
                None
            }
        } else if pairp(tp) {
            if ((head(tp) == "g") || (head(tp) == "fn") || (head(tp) == "h") || (head(tp) == "values")) {
                None
            } else {
                xa_gtyp_f64_refine(tail(vars), env, subst)
            }
        } else if (tp.is_none() ||
            (tp == 0) ||
            al_truthy(&(xa_str_in(tp, "f64", "float", "any", "__err__", "num")))) {
            xa_gtyp_f64_refine(tail(vars), xa_gtyp_env_put(vn, "f64", env), subst)
        } else {
            None
        }
    }
}

/// Tests whether a `match`-generated boxed or raw struct predicate is statically guaranteed true because `v` already holds non-nullable `struct:<name>`.
pub fn xa_gtyp_struct_match_always_true_p(test: Val, env: Val, state: Val, subst: Val) -> Val {
    let pr = xa_struct_match_test_pair(test);
    if pr.is_none() {
        None
    } else {
        let vnm = head(pr);
        let sn = tail(pr);
        let hit = (if al_truthy(&(xa_sb_has_p(vnm, state[4]))) { None } else { xa_avl_get(vnm, head(env)) });
        let cur = (if hit.is_none() { None } else { xa_gtyp_deref(tail(hit), subst) });
        ((cur == concat("struct:", sn)) || (pairp(cur) && ((head(cur) == "g") && (nth(1, cur) == sn))))
    }
}

/// Applies float facts after resolving any substitutions already established by the test, and prunes
/// unreachable `else` branches of `match`-generated struct checks when the scrutinee already has that struct type.
pub fn xa_gtyp_f64_test_env(test: Val, truth: Val, env: Val, state: Val, subst: Val) -> Val {
    if (truth.is_none() && al_truthy(&(xa_gtyp_struct_match_always_true_p(test, env, state, subst)))) {
        None
    } else {
        xa_gtyp_f64_refine(xa_typ_f64_test_vars(vec![cons(test, truth)], head(env), state[1], state[4], None), env, subst)
    }
}

/// Shadows a list of newly bound variable names (bare or typed pairs) to `0` (`any`) in the gradual type environment.
pub fn xa_typ_env_shadow(syms: Val, env: Val) -> Val {
    if syms.is_none() {
        env
    } else {
        let nm = xa_chk_binder_name(head(syms));
        xa_typ_env_shadow(tail(syms), (if nm.is_none() { env } else { xa_avl_put(nm.to_string(), 0, env) }))
    }
}

/// Explicit-stack scan collecting `__xa_setq`-mutated variable names so the type inferencer widens them to `0` (`any`).
pub fn xa_typ_scan_mset_loop(stk: Val, mset: Val) -> Val {
    if stk.is_none() {
        mset
    } else {
        let expr = head(stk);
        let rem = tail(stk);
        if pairp(expr).is_none() {
            xa_typ_scan_mset_loop(rem, mset)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_typ_scan_mset_loop(xa_rev_prepend(expr, rem), mset)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_typ_scan_mset_loop(rem, mset)
                } else if (hn == "__xa_setq") {
                    let nmset = if (pairp(args) && symbolp(head(args))) {
                        xa_avl_put(head(args).to_string(), true, mset)
                    } else {
                        mset
                    };
                    xa_typ_scan_mset_loop((if pairp(tail(args)) { cons(nth(1, args), rem) } else { rem }), nmset)
                } else if ((hn == "let") || (hn == "let*")) {
                    xa_typ_scan_mset_loop(xa_rev_prepend(tail(args), xa_push_mc_rhss(head(args), rem)), mset)
                } else if (hn == "mv-let") {
                    xa_typ_scan_mset_loop(xa_rev_prepend(tail(args), rem), mset)
                } else if (hn == "lambda") {
                    xa_typ_scan_mset_loop(xa_rev_prepend(nth(4, xa_parse_lambda_hdr(args)), rem), mset)
                } else if (hn == "case") {
                    xa_typ_scan_mset_loop(cons(head(args), xa_ref_scan_push_case(tail(args), rem)), mset)
                } else if (hn == "cond") {
                    xa_typ_scan_mset_loop(xa_leaf_cond_push(args, rem), mset)
                } else {
                    xa_typ_scan_mset_loop(xa_rev_prepend(args, rem), mset)
                }
            }
        }
    }
}

/// Recognizes a `cond` catch-all that codegen also treats as unconditional: `t` unless a local `t` is in scope, or
/// `else`/`otherwise` unless bound as a local or a module function (the `xa-air-l-kw-free-p` rule).
pub fn xa_typ_cond_catch_all_p(test: Val, lex: Val, funs: Val) -> Val {
    if (test.is_none() || symbolp(test).is_none()) {
        None
    } else if (test == true) {
        (xa_avl_get("t", lex)).is_none()
    } else {
        let nm = test.to_string();
        (
            ((nm == "else") || (nm == "otherwise")) &&
            ((xa_avl_get(nm, lex)).is_none() && (xa_sb_has_p(nm, funs)).is_none())
        )
    }
}

/// Tests whether a mono gradual type never holds `nil` at runtime (fixnum, `f64`, string, symbol, slice, pid, packed
/// vector, `vec`, `pvec`, `map`, `pair`, function, future, tuple or struct/ADT); `any`, `bool`, `list` and `opt:*` may.
pub fn xa_typ_never_nil_p(tp: Val) -> Val {
    if (tp == 1) {
        true
    } else if al_truthy(&(xa_norm_or_desc_p(tp))) {
        xa_typ_never_nil_all_p(tail(tp))
    } else if stringp(tp).is_none() {
        None
    } else if (al_truthy(&(xa_typ_is_struct_p(tp))) ||
        al_truthy(&(xa_typ_is_tup_p(tp))) ||
        al_truthy(&(xa_typ_is_vecn_p(tp)))) {
        true
    } else {
        xa_str_in(
            tp,
            "f64",
            "str",
            "sym",
            "slice",
            "strbuf",
            "pid",
            "vec",
            "pvec",
            "map",
            "pair",
            "fn",
            "future",
            "i64-vec",
            "f64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec"
        )
    }
}

/// Tests whether every member of a closed-union descriptor never holds `nil` at runtime.
pub fn xa_typ_never_nil_all_p(ms: Val) -> Val {
    if ms.is_none() {
        true
    } else if al_truthy(&(xa_typ_never_nil_p(head(ms)))) {
        xa_typ_never_nil_all_p(tail(ms))
    } else {
        None
    }
}

/// Recognizes a `cond` test naming an unmutated local whose mono type never holds `nil`, so the clause always runs;
/// with `defer` (checking only) an `opt:*` local also qualifies under `?has_gen`, as `xa-gtyp-check-mod` then checks
/// its flow-narrowed fallthrough precisely.
pub fn xa_typ_cond_local_never_nil_p(test: Val, env: Val, state: Val, defer: Val) -> Val {
    if (test.is_none() || symbolp(test).is_none()) {
        None
    } else {
        let nm = test.to_string();
        let hit = xa_avl_get(nm, env);
        let stypes = nth(2, state);
        if (!hit.is_none()) {
            if (xa_sb_has_p(nm, nth(3, state))).is_none() {
                al_or(
                    xa_typ_never_nil_p(tail(hit)),
                    || if al_truthy(&(defer)) {
                        if al_truthy(&(xa_typ_is_opt_p(tail(hit)))) {
                            (if (!stypes.is_none()) { xa_sb_has_p(" ?has_gen", stypes) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                )
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Collects reachable `cond` arm tails when no path can fall through the last clause: a catch-all ends the scan, while
/// a never-`nil` local test (`exh`) closes the fallthrough and later arms still join.
pub fn xa_typ_cond_exprs(cls: Val, env: Val, state: Val, acc: Val, exh: Val) -> Val {
    if cls.is_none() {
        if al_truthy(&(exh)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            let test = head(cl);
            let branch = xa_typ_f64_test_env(test, true, env, state);
            let next = xa_typ_f64_test_env(test, None, env, state);
            let nacc = if al_truthy(&(branch)) {
                cons(cons(xa_typ_last_expr(tail(cl)), tail(branch)), acc)
            } else {
                acc
            };
            if (next.is_none() || al_truthy(&(xa_typ_cond_catch_all_p(test, env, nth(5, state))))) {
                reverse(nacc)
            } else {
                xa_typ_cond_exprs(tail(cls), tail(next), state, nacc, (if al_truthy(&(exh)) { exh } else { xa_typ_cond_local_never_nil_p(test, env, state, None) }))
            }
        }
    }
}

/// Extracts tail expressions of all `case` branches when an `else`/`t` default arm is present.
pub fn xa_typ_case_exprs(cls: Val, hasdef: Val, acc: Val) -> Val {
    if cls.is_none() {
        if al_truthy(&(hasdef)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            let isdef = (if al_truthy(&(hasdef)) { hasdef } else { xa_case_is_def_head_p(head(cl)) });
            xa_typ_case_exprs(tail(cls), isdef, cons(xa_typ_last_expr(tail(cl)), acc))
        }
    }
}

/// Looks up a struct's 1-based field type directly in the `stypes` table, defaulting to `0`.
pub fn xa_typ_st_field(sname: Val, idx: Val, stypes: Val) -> Val {
    if stypes.is_none() {
        0
    } else {
        let rec = xa_sb_get_val(sname, stypes);
        if rec.is_none() {
            0
        } else if ((idx < 1) || (idx > head(rec))) {
            0
        } else {
            nth((idx - 1), tail(rec))
        }
    }
}

/// Checks whether `(quote __struct_<name>)` names a declared struct matching `hn`'s layout (`vec` vs raw f64/i64),
/// returning `(list st ftypes)` or `nil`.
pub fn xa_typ_vec_struct_spec(hn: Val, args: Val, stypes: Val) -> Val {
    if (pairp(args) &&
        pairp(head(args)) &&
        symbolp(head(head(args))) &&
        (head(head(args)).to_string() == "quote") &&
        pairp(tail(head(args))) &&
        tail(tail(head(args))).is_none() &&
        symbolp(nth(1, head(args)))) {
        let qs = string_downcase((nth(1, head(args))).to_string());
        if (qs == "__pvec") {
            if ((hn == "vec") && (xa_list_len(args) == 5)) {
                vec!["pvec", vec![0, 0, 0, 0]]
            } else {
                None
            }
        } else if ((qs.len() >= 10) &&
            ((&qs[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__struct_")) {
            let st = concat("struct:", (&qs[9..qs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let rec = xa_sb_get_val(st, stypes);
            if ((!rec.is_none()) && (head(rec) >= 0) && (xa_list_len(tail(args)) == head(rec))) {
                let ftypes = tail(rec);
                let isgen = xa_typ_stypes_generic_p(st, stypes);
                let israwf64 = (if isgen.is_none() { xa_typ_all_f64_fields_p(ftypes) } else { None });
                let israwi64 = if israwf64.is_none() {
                    (if isgen.is_none() { xa_typ_all_i64_fields_p(ftypes) } else { None })
                } else {
                    None
                };
                let repok = (if (hn == "vec") { (israwf64.is_none() && israwi64.is_none()) } else { (if (hn == "__xa_raw_f64_struct") { israwf64 } else { israwi64 }) });
                if al_truthy(&(repok)) {
                    vec![st, ftypes]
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

/// Checks whether `(vec <tagk> ...)` names a declared ADT variant with matching arity, returning `(list dstr ftypes)` or `nil`.
pub fn xa_typ_vec_adt_spec(hn: Val, args: Val, stypes: Val) -> Val {
    if ((hn == "vec") && pairp(args) && numberp(head(args))) {
        let tagk = head(args);
        let dstr = xa_sb_get_val(concat("datatag:", tagk.to_string()), stypes);
        if dstr.is_none() {
            None
        } else {
            let tname = (&dstr[7..dstr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let dhit = xa_sb_get_val(concat("data:", tname), stypes);
            if dhit.is_none() {
                None
            } else {
                let base = head(dhit);
                let vmeta = nth(1, dhit);
                let idx = (tagk - base);
                if ((idx >= 0) && (idx < xa_list_len(vmeta))) {
                    let ftypes = nth(3, nth(idx, vmeta));
                    if (xa_list_len(tail(args)) == xa_list_len(ftypes)) {
                        vec![dstr, ftypes]
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    } else {
        None
    }
}

/// Gives the generated nullary constructor's singleton literal its declared ADT type without retyping user literals.
pub fn xa_typ_nullary_adt_literal(args: Val, fn_: Val, stypes: Val) -> Val {
    if (pairp(args) && tail(args).is_none() && numberp(head(args)) && (!f64p(head(args)))) {
        let tag = head(args);
        let spec = xa_typ_vec_adt_spec("vec", args, stypes);
        if spec.is_none() {
            None
        } else {
            let ty = head(spec);
            let rec = xa_sb_get_val(
                concat("data:", (&ty[7..ty.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                stypes
            );
            let variant = nth((tag - head(rec)), nth(1, rec));
            if (fn_ == head(variant).to_string()) {
                ty
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Advances explicit-stack field-type validation for a candidate struct/ADT `(vec tag ...)` constructor call.
pub fn xa_typ_vec_chk_step(st: Val, fb: Val, es: Val, fts: Val, env: Val, kstk: Val, state: Val) -> Val {
    if es.is_none() {
        xa_typ_cont(st, kstk, state)
    } else {
        let ft = head(fts);
        if (ft.is_none() || (ft == 0) || (ft == "bool")) {
            xa_typ_vec_chk_step(st, fb, tail(es), tail(fts), env, kstk, state)
        } else {
            xa_typ_eval(head(es), env, cons(vec![12, st, fb, tail(es), tail(fts), env, ft], kstk), state)
        }
    }
}

/// Types `(vec tag ...)` and raw struct constructors as `"struct:<name>"` or `"pvec"` only when arity, layout,
/// and every element statically fit the declared fields; otherwise falls back to `"vec"` (or `0` for raw ops).
pub fn xa_typ_eval_vec(hn: Val, args: Val, env: Val, kstk: Val, state: Val) -> Val {
    let stypes = nth(2, state);
    let fb = (if (hn == "vec") { "vec" } else { 0 });
    let sp0 = xa_typ_vec_struct_spec(hn, args, stypes);
    let sp = (if (!sp0.is_none()) { sp0 } else { xa_typ_vec_adt_spec(hn, args, stypes) });
    if sp.is_none() {
        xa_typ_cont(fb, kstk, state)
    } else {
        xa_typ_vec_chk_step(nth(0, sp), fb, tail(args), nth(1, sp), env, kstk, state)
    }
}

/// Looks up a struct or ADT record in `stypes`, normalizing bare names with the `"struct:"` prefix.
pub fn xa_typ_stypes_rec(sname: Val, stypes: Val) -> Val {
    if stypes.is_none() {
        None
    } else {
        let hit = xa_sb_get_val(sname, stypes);
        if (!hit.is_none()) {
            hit
        } else if ((sname.len() >= 7) &&
            ((&sname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) {
            None
        } else {
            xa_sb_get_val(concat("struct:", string_downcase(sname)), stypes)
        }
    }
}

/// Infers the result type of `vec-set`/`put` on a struct: preserves `"struct:<name>"` only if the updated
/// slot's value matches; an ADT target always widens to `"vec"` (its variant, hence field types, is unknown).
pub fn xa_typ_vecset_struct(val: Val, args: Val, env: Val, rem: Val, state: Val) -> Val {
    let rec = xa_typ_stypes_rec(val, nth(2, state));
    if rec.is_none() {
        xa_typ_cont(val, rem, state)
    } else if (head(rec) < 0) {
        xa_typ_cont("vec", rem, state)
    } else {
        let nf = head(rec);
        let ftypes = tail(rec);
        let isgen = xa_typ_stypes_generic_p(val, nth(2, state));
        let israwf64 = if isgen.is_none() {
            if (nf >= 1) {
                (if (nf <= 6) { xa_typ_all_f64_fields_p(ftypes) } else { None })
            } else {
                None
            }
        } else {
            None
        };
        let israwi64 = if al_truthy(&(israwf64)) {
            None
        } else {
            if isgen.is_none() {
                if (nf >= 1) {
                    (if (nf <= 6) { xa_typ_all_i64_fields_p(ftypes) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        };
        if ((xa_list_len(args) == 3) &&
            numberp(nth(1, args)) &&
            (nth(1, args) >= 1) &&
            (nth(1, args) <= nf)) {
            let exp = (if al_truthy(&(israwf64)) { "f64" } else { (if al_truthy(&(israwi64)) { 1 } else { nth((nth(1, args) - 1), ftypes) }) });
            if (exp.is_none() || (exp == 0)) {
                xa_typ_cont(val, rem, state)
            } else {
                xa_typ_eval(nth(2, args), env, cons(vec![13, val, exp], rem), state)
            }
        } else {
            xa_typ_cont("vec", rem, state)
        }
    }
}

/// Detects whether a function body is a single `__xa_raw_i64_ref` accessor (which may return arbitrary i64,
/// not guaranteed 61-bit fixnum).
pub fn xa_typ_body_is_raw_i64_ref_p(body: Val) -> Val {
    if (pairp(body) && tail(body).is_none()) {
        let e = head(body);
        (pairp(e) && (symbolp(head(e)) && (head(e).to_string() == "__xa_raw_i64_ref")))
    } else {
        None
    }
}

/// Detects whether a function body is a raw-i64 struct constructor or single-field `vec-set` updater.
pub fn xa_typ_body_is_raw_i64_ctor_p(body: Val) -> Val {
    if (pairp(body) && tail(body).is_none()) {
        let e = head(body);
        if (pairp(e) && symbolp(head(e))) {
            let hn = head(e).to_string();
            if (hn == "__xa_raw_i64_struct") {
                true
            } else if (hn == "vec-set") {
                (
                    (xa_list_len(tail(e)) == 3) &&
                    (symbolp(nth(1, e)) && (numberp(nth(2, e)) && symbolp(nth(3, e))))
                )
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

/// Verifies that `fname` was originally a pre-`-O2` generated raw-i64 field accessor (not a user wrapper expanded by `-O2`).
pub fn xa_typ_stypes_has_ri64_ref_p(fname: Val, body: Val, stypes: Val) -> Val {
    if xa_typ_body_is_raw_i64_ref_p(body).is_none() {
        None
    } else if ((!stypes.is_none()) && al_truthy(&(xa_sb_has_p(" ?ri64_tracked", stypes)))) {
        (!(xa_sb_get_val(concat(" ?ri64ref:", fname), stypes)).is_none())
    } else {
        true
    }
}

/// Verifies that `fname` was originally a pre-`-O2` generated raw-i64 constructor/updater (not a user wrapper expanded by `-O2`).
pub fn xa_typ_stypes_has_ri64_ctor_p(fname: Val, body: Val, stypes: Val) -> Val {
    if xa_typ_body_is_raw_i64_ctor_p(body).is_none() {
        None
    } else if ((!stypes.is_none()) && al_truthy(&(xa_sb_has_p(" ?ri64_tracked", stypes)))) {
        (!(xa_sb_get_val(concat(" ?ri64ctor:", fname), stypes)).is_none())
    } else {
        true
    }
}

/// Checks whether a function name is a genuine raw-i64 struct field accessor via `xa-typ-stypes-has-ri64-ref-p`.
pub fn xa_typ_fn_is_raw_i64_p(hn: Val, funs: Val, stypes: Val) -> Val {
    let frec = xa_sb_get_val(hn, funs);
    if frec.is_none() {
        None
    } else {
        xa_typ_stypes_has_ri64_ref_p(hn, nth(3, frec), stypes)
    }
}

/// Returns a struct field's gradual type. Under sound/inference modes (`(nth 4 state)` non-nil), only
/// unforgeable raw-f64 structs guarantee their field type (`"f64"`); boxed and raw-i64 structs widen to `0`.
pub fn xa_typ_st_field_for(sname: Val, idx: Val, state: Val) -> Val {
    let ft = xa_typ_st_field(sname, idx, nth(2, state));
    if (nth(4, state)).is_none() {
        ft
    } else {
        let rec = xa_typ_stypes_rec(sname, nth(2, state));
        if ((!rec.is_none()) &&
            (xa_typ_stypes_generic_p(sname, nth(2, state))).is_none() &&
            (head(rec) >= 1) &&
            (head(rec) <= 6) &&
            al_truthy(&(xa_typ_all_f64_fields_p(tail(rec)))) &&
            (ft == "f64")) {
            "f64"
        } else {
            0
        }
    }
}

/// Looks up a callee's gradual return type (widening raw-i64 accessors in infer/sound mode and treating
/// direct self-calls as `"__err__"` bottom in return-inference mode).
pub fn xa_typ_eval_fn_ret(hn: Val, kstk: Val, state: Val) -> Val {
    let fhit = xa_sb_get_val(hn, nth(1, state));
    let rt = (if fhit.is_none() { 0 } else { tail(fhit) });
    if (!(rt == 0)) {
        if ((!(nth(4, state)).is_none()) &&
            (rt == 1) &&
            al_truthy(&(xa_typ_fn_is_raw_i64_p(hn, nth(5, state), nth(2, state))))) {
            xa_typ_cont(0, kstk, state)
        } else {
            xa_typ_cont(rt, kstk, state)
        }
    } else if (al_eq(nth(4, state), true) && (hn == head(state))) {
        xa_typ_cont("__err__", kstk, state)
    } else {
        xa_typ_cont(0, kstk, state)
    }
}

/// Type-inference call dispatcher handling internal parallel ops, shadowing locals, struct/ADT constructors,
/// `vec-ref`/`at`/`put`, and builtins.
pub fn xa_typ_eval_call(hn0: Val, args: Val, env: Val, kstk: Val, state: Val) -> Val {
    if ((hn0 == "__xa_par_vec") || (hn0 == "__xa_par_run")) {
        xa_typ_cont("vec", kstk, state)
    } else if (hn0 == "__xa_par_ref") {
        xa_typ_cont(0, kstk, state)
    } else if (hn0 == "__xa_future") {
        xa_typ_cont("future", kstk, state)
    } else if (!(xa_sb_has_p(hn0, env)).is_none()) {
        xa_typ_cont(0, kstk, state)
    } else if al_truthy(&(xa_sb_has_p(hn0, nth(5, state)))) {
        let fhit = xa_sb_get_val(hn0, nth(1, state));
        let rt = (if fhit.is_none() { 0 } else { tail(fhit) });
        if ((rt == 0) &&
            (nth(4, state)).is_none() &&
            al_truthy(&(xa_pub_std_name_p(hn0))) &&
            (xa_sb_get_val(concat(" ?user_std:", hn0), nth(2, state))).is_none()) {
            let bt = xa_typ_builtin_ret(hn0, xa_list_len(args));
            if (!(bt == 0)) {
                xa_typ_cont(bt, kstk, state)
            } else {
                xa_typ_eval_fn_ret(hn0, kstk, state)
            }
        } else {
            xa_typ_eval_fn_ret(hn0, kstk, state)
        }
    } else {
        let hn = xa_bi_name(hn0);
        let argc = xa_list_len(args);
        if ((hn == "error") || (hn == "__xa_contract_fail")) {
            xa_typ_cont("__err__", kstk, state)
        } else if (hn == "not") {
            xa_typ_cont("bool", kstk, state)
        } else if (hn == "cons") {
            xa_typ_cont((if (argc == 2) { "pair" } else { 0 }), kstk, state)
        } else if (hn == "list") {
            xa_typ_cont((if (argc > 0) { "list" } else { 0 }), kstk, state)
        } else if ((hn == "vec") || (hn == "__xa_raw_f64_struct") || (hn == "__xa_raw_i64_struct")) {
            xa_typ_eval_vec(hn, args, env, kstk, state)
        } else if (hn == "__xa_raw_f64_ref") {
            xa_typ_cont("f64", kstk, state)
        } else if (hn == "__xa_raw_i64_ref") {
            xa_typ_cont(0, kstk, state)
        } else if ((hn == "__xa_plain_vec_p") ||
            (hn == "__xa_raw_f64_struct_p") ||
            (hn == "__xa_raw_i64_struct_p")) {
            xa_typ_cont("bool", kstk, state)
        } else if (hn == "vec-set") {
            if (argc >= 1) {
                xa_typ_eval(head(args), env, cons(vec![5, args, env], kstk), state)
            } else {
                xa_typ_cont("vec", kstk, state)
            }
        } else if (hn == "vec-ref") {
            if ((argc == 2) && numberp(nth(1, args)) && (nth(1, args) >= 1)) {
                xa_typ_eval(head(args), env, cons(vec![4, nth(1, args)], kstk), state)
            } else {
                xa_typ_cont(0, kstk, state)
            }
        } else if ((hn == "at") && (argc == 2)) {
            xa_typ_eval(head(args), env, cons(vec![6, nth(1, args)], kstk), state)
        } else if ((hn == "put") && (argc == 3)) {
            xa_typ_eval(head(args), env, cons(vec![7, args, env], kstk), state)
        } else if ((hn == "int") && (argc == 1)) {
            xa_typ_eval(head(args), env, cons(vec![8], kstk), state)
        } else if ((argc == 2) && ((hn == "+") || (hn == "-") || (hn == "*") || (hn == "/"))) {
            xa_typ_eval(head(args), env, cons(vec![9, nth(1, args), env], kstk), state)
        } else {
            let bt = xa_typ_builtin_ret(hn, argc);
            if (!(bt == 0)) {
                xa_typ_cont(bt, kstk, state)
            } else {
                xa_typ_eval_fn_ret(hn0, kstk, state)
            }
        }
    }
}

/// Lowercase numeric-tower name the `(quote <T>)` tag of a typed `let`/`let*` binder declares, or nil for every
/// other tag. Only `int` and `num` are read here, and only when the module declares no struct or ADT shadowing
/// that name: they are the two annotations the generic pass reads back wider than a literal initializer's own
/// `i64` or `f64`, so Pass A must honour them or the two passes disagree about the binding's type.
pub fn xa_typ_ann_num_name(tag: Val, state: Val) -> Val {
    if (pairp(tag) &&
        symbolp(head(tag)) &&
        (head(tag).to_string() == "quote") &&
        pairp(tail(tag)) &&
        tail(tail(tag)).is_none() &&
        symbolp(nth(1, tag)) &&
        (!(nth(1, tag)).is_none())) {
        let s = string_downcase((nth(1, tag)).to_string());
        if (!(xa_typ_stypes_rec(s, nth(2, state))).is_none()) {
            None
        } else if (s == "int") {
            "int"
        } else if ((s == "num") || (s == "number")) {
            "num"
        } else {
            None
        }
    } else {
        None
    }
}

/// Widens a typed binder's initializer type to the `int` or `num` the binder declares, leaving every other
/// inferred type exactly as it was: `(let (((x int) 5)) x)` infers `int`, not the literal's `i64`.
pub fn xa_typ_ann_widen(d: Val, val: Val) -> Val {
    if (d == "int") {
        if ((val == 1) || (val == "int")) {
            "int"
        } else {
            val
        }
    } else if (d == "num") {
        if ((val == 1) || (stringp(val) && al_truthy(&(xa_str_in(val, "int", "num", "f64", "float"))))) {
            "num"
        } else {
            val
        }
    } else {
        val
    }
}

/// Type-inference step for `let`/`let*`, threading inferred initializer types into the body environment.
pub fn xa_typ_eval_let(isstar: Val, args: Val, env: Val, kstk: Val, state: Val) -> Val {
    let bnds = head(args);
    let body = tail(args);
    if body.is_none() {
        xa_typ_cont(0, kstk, state)
    } else {
        let lastb = xa_typ_last_expr(body);
        if bnds.is_none() {
            xa_typ_eval(lastb, env, kstk, state)
        } else {
            let b0 = head(bnds);
            let v0 = xa_mac_bnd_var(b0).to_string();
            let fr = if al_truthy(&(isstar)) {
                vec![2, v0, tail(bnds), lastb, env]
            } else {
                vec![1, v0, tail(bnds), lastb, env, env]
            };
            xa_typ_eval(nth(1, b0), env, cons(fr, kstk), state)
        }
    }
}

/// Core explicit-stack gradual type inferencer computing the static type of an expression under `env` and `state`.
pub fn xa_typ_eval(expr: Val, env: Val, kstk: Val, state: Val) -> Val {
    if expr.is_none() {
        xa_typ_cont("nil", kstk, state)
    } else if f64p(expr) {
        xa_typ_cont("f64", kstk, state)
    } else if numberp(expr) {
        xa_typ_cont(xa_typ_int_lit_type(expr), kstk, state)
    } else if stringp(expr) {
        xa_typ_cont("str", kstk, state)
    } else if symbolp(expr) {
        let nm = expr.to_string();
        let hit = xa_avl_get(nm, env);
        if hit.is_none().is_none() {
            xa_typ_cont(tail(hit), kstk, state)
        } else if (nm == "t") {
            xa_typ_cont("bool", kstk, state)
        } else {
            xa_typ_cont(0, kstk, state)
        }
    } else if pairp(expr).is_none() {
        xa_typ_cont(0, kstk, state)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_typ_cont(0, kstk, state)
        } else {
            let hn = hd.to_string();
            if (hn == "quote") {
                xa_typ_cont(xa_typ_quote_type(head(args)), kstk, state)
            } else if (hn == "__xa_vec_lit") {
                xa_typ_cont(al_or(xa_typ_nullary_adt_literal(args, nth(0, state), nth(2, state)), || "vec"), kstk, state)
            } else if ((hn == "progn") || (hn == "with-arena")) {
                if args.is_none() {
                    xa_typ_cont(0, kstk, state)
                } else {
                    xa_typ_eval(xa_typ_last_expr(args), env, kstk, state)
                }
            } else if (hn == "__xa_uniq") {
                if (pairp(tail(args)) && pairp(tail(tail(args))) && al_truthy(&(xa_cc_copy_tag_p(nth(2, args))))) {
                    xa_typ_eval(nth(1, nth(2, args)), env, kstk, state)
                } else if pairp(tail(args)) {
                    let d = (if pairp(tail(tail(args))) { xa_typ_ann_num_name(nth(2, args), state) } else { None });
                    xa_typ_eval(nth(1, args), env, (if d.is_none() { kstk } else { cons(vec![14, d], kstk) }), state)
                } else {
                    xa_typ_cont(0, kstk, state)
                }
            } else if (hn == "let") {
                xa_typ_eval_let(None, args, env, kstk, state)
            } else if (hn == "let*") {
                xa_typ_eval_let(true, args, env, kstk, state)
            } else if (hn == "mv-let") {
                let body = tail(tail(args));
                if body.is_none() {
                    xa_typ_cont(0, kstk, state)
                } else {
                    xa_typ_eval(xa_typ_last_expr(body), xa_typ_env_shadow(head(args), env), kstk, state)
                }
            } else if (hn == "lambda") {
                xa_typ_cont("fn", kstk, state)
            } else if (hn == "__xa_setq") {
                if pairp(tail(args)) {
                    xa_typ_eval(nth(1, args), env, kstk, state)
                } else {
                    xa_typ_cont(0, kstk, state)
                }
            } else if (hn == "if") {
                if (xa_list_len(args) == 3) {
                    let yes = xa_typ_f64_test_env(head(args), true, env, state);
                    let no = xa_typ_f64_test_env(head(args), None, env, state);
                    if yes.is_none() {
                        if al_truthy(&(no)) {
                            xa_typ_eval(nth(2, args), tail(no), kstk, state)
                        } else {
                            xa_typ_cont("__err__", kstk, state)
                        }
                    } else if no.is_none() {
                        xa_typ_eval(nth(1, args), tail(yes), kstk, state)
                    } else {
                        xa_typ_eval(nth(1, args), tail(yes), cons(vec![0, None, vec![nth(2, args)], tail(no)], kstk), state)
                    }
                } else {
                    xa_typ_cont(0, kstk, state)
                }
            } else if (hn == "cond") {
                let es = xa_typ_cond_exprs(args, env, state, None, None);
                if es.is_none() {
                    xa_typ_cont(0, kstk, state)
                } else {
                    xa_typ_eval(head(head(es)), tail(head(es)), cons(vec![11, None, tail(es)], kstk), state)
                }
            } else if (hn == "case") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_typ_cont(0, kstk, state)
                } else {
                    let es = xa_typ_case_exprs(tail(args), None, None);
                    if es.is_none() {
                        xa_typ_cont(0, kstk, state)
                    } else {
                        xa_typ_eval(head(es), env, cons(vec![0, None, tail(es), env], kstk), state)
                    }
                }
            } else if (hn == "and") {
                if args.is_none() {
                    xa_typ_cont("bool", kstk, state)
                } else {
                    xa_typ_eval(xa_typ_last_expr(args), env, cons(vec![3], kstk), state)
                }
            } else if (hn == "or") {
                if args.is_none() {
                    xa_typ_cont(0, kstk, state)
                } else {
                    xa_typ_eval(head(args), env, cons(vec![0, None, tail(args), env], kstk), state)
                }
            } else if ((hn == "__xa_while") || (hn == "catch-return") || (hn == "return-val")) {
                xa_typ_cont(0, kstk, state)
            } else if (hn == "values") {
                if args.is_none() {
                    xa_typ_cont("nil", kstk, state)
                } else {
                    xa_typ_cont(0, kstk, state)
                }
            } else {
                xa_typ_eval_call(hn, args, env, kstk, state)
            }
        }
    }
}

/// Continuation machine for `xa-typ-eval` handling branch joins, `let`/`let*` bindings, struct
/// indexing/updates, `int`, and `+`/`-`/`*`/`/` f64 propagation.
pub fn xa_typ_cont(val: Val, kstk: Val, state: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let nacc = xa_typ_join2(nth(1, fr), val);
            let todo = nth(2, fr);
            if (nacc == 0) {
                xa_typ_cont(0, rem, state)
            } else if todo.is_none() {
                xa_typ_cont((if nacc.is_none() { 0 } else { nacc }), rem, state)
            } else {
                xa_typ_eval(head(todo), nth(3, fr), cons(vec![0, nacc, tail(todo), nth(3, fr)], rem), state)
            }
        } else if (kind == 11) {
            let joined = xa_typ_join2(nth(1, fr), val);
            let todo = nth(2, fr);
            if ((joined == 0) || todo.is_none()) {
                xa_typ_cont(joined, rem, state)
            } else {
                xa_typ_eval(head(head(todo)), tail(head(todo)), cons(vec![11, joined, tail(todo)], rem), state)
            }
        } else if (kind == 1) {
            let vn = nth(1, fr);
            let btodo = nth(2, fr);
            let lastb = nth(3, fr);
            let oenv = nth(4, fr);
            let cenv = nth(5, fr);
            let btyp = (if ((val == "__err__") || (!(xa_sb_has_p(vn, nth(3, state))).is_none())) { 0 } else { val });
            let nenv = xa_avl_put(vn, btyp, cenv);
            if btodo.is_none() {
                xa_typ_eval(lastb, nenv, rem, state)
            } else {
                let bn = head(btodo);
                let nvn = xa_mac_bnd_var(bn).to_string();
                xa_typ_eval(nth(1, bn), oenv, cons(vec![1, nvn, tail(btodo), lastb, oenv, nenv], rem), state)
            }
        } else if (kind == 2) {
            let vn = nth(1, fr);
            let btodo = nth(2, fr);
            let lastb = nth(3, fr);
            let cenv = nth(4, fr);
            let btyp = (if ((val == "__err__") || (!(xa_sb_has_p(vn, nth(3, state))).is_none())) { 0 } else { val });
            let nenv = xa_avl_put(vn, btyp, cenv);
            if btodo.is_none() {
                xa_typ_eval(lastb, nenv, rem, state)
            } else {
                let bn = head(btodo);
                let nvn = xa_mac_bnd_var(bn).to_string();
                xa_typ_eval(nth(1, bn), nenv, cons(vec![2, nvn, tail(btodo), lastb, nenv], rem), state)
            }
        } else if (kind == 3) {
            xa_typ_cont((if (val == "bool") { "bool" } else { 0 }), rem, state)
        } else if (kind == 4) {
            if al_truthy(&(xa_typ_is_struct_p(val))) {
                xa_typ_cont(xa_typ_st_field_for(val, nth(1, fr), state), rem, state)
            } else {
                xa_typ_cont(0, rem, state)
            }
        } else if (kind == 5) {
            if al_truthy(&(xa_typ_is_struct_p(val))) {
                xa_typ_vecset_struct(val, nth(1, fr), nth(2, fr), rem, state)
            } else {
                xa_typ_cont("vec", rem, state)
            }
        } else if (kind == 6) {
            if ((val == "str") || (val == "slice") || (val == "i32-vec") || (val == "u8-vec")) {
                xa_typ_cont(1, rem, state)
            } else if ((val == "f64-vec") || (val == "f32-vec")) {
                xa_typ_cont("f64", rem, state)
            } else {
                let arg1 = nth(1, fr);
                if (al_truthy(&(xa_typ_is_struct_p(val))) && numberp(arg1) && (arg1 >= 1)) {
                    xa_typ_cont(xa_typ_st_field_for(val, arg1, state), rem, state)
                } else {
                    xa_typ_cont(0, rem, state)
                }
            }
        } else if (kind == 7) {
            if ((val == "map") ||
                (val == "vec") ||
                (val == "i64-vec") ||
                (val == "f64-vec") ||
                (val == "f32-vec") ||
                (val == "i32-vec") ||
                (val == "u8-vec")) {
                xa_typ_cont(val, rem, state)
            } else if al_truthy(&(xa_typ_is_struct_p(val))) {
                xa_typ_vecset_struct(val, nth(1, fr), nth(2, fr), rem, state)
            } else {
                xa_typ_cont(0, rem, state)
            }
        } else if (kind == 8) {
            xa_typ_cont((if (val == 1) { 1 } else { (if ((val == "int") || (val == "num")) { "int" } else { 0 }) }), rem, state)
        } else if (kind == 9) {
            if al_truthy(&(xa_typ_num_base_mono_p(val))) {
                xa_typ_eval(nth(1, fr), nth(2, fr), cons(vec![10, val], rem), state)
            } else {
                xa_typ_cont(0, rem, state)
            }
        } else if (kind == 10) {
            xa_typ_cont(xa_typ_num_res_mono(nth(1, fr), val), rem, state)
        } else if (kind == 12) {
            if (val == nth(6, fr)) {
                xa_typ_vec_chk_step(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), rem, state)
            } else {
                xa_typ_cont(nth(2, fr), rem, state)
            }
        } else if (kind == 13) {
            if (val == "__err__") {
                xa_typ_cont("__err__", rem, state)
            } else {
                xa_typ_cont((if (val == nth(2, fr)) { nth(1, fr) } else { "vec" }), rem, state)
            }
        } else if (kind == 14) {
            xa_typ_cont(xa_typ_ann_widen(nth(1, fr), val), rem, state)
        } else {
            xa_typ_cont(0, rem, state)
        }
    }
}

/// Evaluates `xa-typ-eval` and maps unreachable `"__err__"` bottom results back to `0` (`any`).
pub fn xa_typ_infer_val(expr: Val, env: Val, state: Val) -> Val {
    let r = xa_typ_eval(expr, env, None, state);
    if (r == "__err__") {
        0
    } else {
        r
    }
}

/// Merges declared `i64` parameter types with inferred fixparam flags so codegen treats either as proven fixnum.
pub fn xa_typ_merge_fp_flags(ptypes: Val, pflags: Val, acc: Val) -> Val {
    if ptypes.is_none() {
        reverse(acc)
    } else {
        let pt = head(ptypes);
        let pf = (if pflags.is_none() { 0 } else { head(pflags) });
        let nf = (if ((pt == 1) || (pf == 1)) { 1 } else { 0 });
        xa_typ_merge_fp_flags(tail(ptypes), (if pflags.is_none() { None } else { tail(pflags) }), cons(nf, acc))
    }
}

/// Checks whether a fixparam flag list contains at least one proven fixnum (`1`) parameter.
pub fn xa_typ_has_one_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == 1) {
        true
    } else {
        xa_typ_has_one_p(tail(xs))
    }
}

/// Refines untyped (`0`) parameter slots in `ftypes` to `1` (`i64`) whenever inter-procedural fixparam
/// inference proved them fixnum.
pub fn xa_typ_enrich_ptypes(ptypes: Val, pflags: Val, acc: Val) -> Val {
    if ptypes.is_none() {
        reverse(acc)
    } else {
        let pt = head(ptypes);
        let pf = (if pflags.is_none() { 0 } else { head(pflags) });
        let nt = (if ((pt == 0) && (pf == 1)) { 1 } else { pt });
        xa_typ_enrich_ptypes(tail(ptypes), (if pflags.is_none() { None } else { tail(pflags) }), cons(nt, acc))
    }
}

/// Converts a fixparam flag list (`1`/`0`) into a gradual parameter-type list for functions lacking explicit
/// annotations.
pub fn xa_typ_flags_to_ptypes(pflags: Val, acc: Val) -> Val {
    if pflags.is_none() {
        reverse(acc)
    } else {
        xa_typ_flags_to_ptypes(tail(pflags), cons((if (head(pflags) == 1) { 1 } else { 0 }), acc))
    }
}

/// Synchronizes `ftypes` and `xcmfixparams` bidirectionally across all functions so declared `i64` params
/// and inferred fixparams reinforce each other.
pub fn xa_typ_sync_fix_loop(names: Val, funs: Val, ftypes: Val, fixp: Val) -> Val {
    if names.is_none() {
        cons(ftypes, fixp)
    } else {
        let fn_ = head(names);
        let fhit = xa_sb_get_val(fn_, ftypes);
        let pflags = xa_sb_get_val(fn_, fixp);
        if (!fhit.is_none()) {
            let ptypes = head(fhit);
            let ret = tail(fhit);
            let mflags = xa_typ_merge_fp_flags(ptypes, pflags, None);
            let nfixp = (if al_truthy(&(xa_typ_has_one_p(mflags))) { xa_sb_put(fn_, mflags, fixp) } else { fixp });
            let eptypes = (if pflags.is_none() { ptypes } else { xa_typ_enrich_ptypes(ptypes, pflags, None) });
            let nftypes = (if pflags.is_none() { ftypes } else { xa_sb_put(fn_, cons(eptypes, ret), ftypes) });
            xa_typ_sync_fix_loop(tail(names), funs, nftypes, nfixp)
        } else if (!pflags.is_none()) {
            if al_truthy(&(xa_typ_has_one_p(pflags))) {
                let nptypes = xa_typ_flags_to_ptypes(pflags, None);
                xa_typ_sync_fix_loop(tail(names), funs, xa_sb_put(fn_, cons(nptypes, 0), ftypes), fixp)
            } else {
                xa_typ_sync_fix_loop(tail(names), funs, ftypes, fixp)
            }
        } else {
            xa_typ_sync_fix_loop(tail(names), funs, ftypes, fixp)
        }
    }
}

/// Reuse mutability facts across the gradual passes, generic inference, and bottom-flag probes.
pub fn xa_typ_build_msets(names: Val, funs: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fn_ = head(names);
        let body = nth(3, funs.get(fn_));
        let ms = (if body.is_none() { None } else { xa_typ_scan_mset_loop(body, None) });
        xa_typ_build_msets(tail(names), funs, (if ms.is_none() { acc } else { map_put(acc, fn_, ms) }))
    }
}

/// Runs one inter-procedural gradual return-type inference pass over functions whose return type is still `0` (`any`).
pub fn xa_typ_infer_round(names: Val, funs: Val, ftypes: Val, stypes: Val, msets: Val) -> Val {
    if names.is_none() {
        ftypes
    } else {
        let fn_ = head(names);
        let fhit = xa_sb_get_val(fn_, ftypes);
        let ptypes = (if fhit.is_none() { None } else { head(fhit) });
        let ret = (if fhit.is_none() { 0 } else { tail(fhit) });
        if (!(ret == 0)) {
            xa_typ_infer_round(tail(names), funs, ftypes, stypes, msets)
        } else {
            let frec = xa_sb_get_val(fn_, funs);
            let params = nth(2, frec);
            let body = nth(3, frec);
            if body.is_none() {
                xa_typ_infer_round(tail(names), funs, ftypes, stypes, msets)
            } else {
                let mset = msets.get(fn_);
                let env0 = xa_typ_env_bind_params(params, ptypes, None);
                let state = vec![fn_, ftypes, stypes, mset, true, funs];
                let inf = xa_typ_infer_val(xa_typ_last_expr(body), env0, state);
                if ((inf == 0) || (inf == "nil")) {
                    xa_typ_infer_round(tail(names), funs, ftypes, stypes, msets)
                } else {
                    let nptypes = (if ptypes.is_none() { xa_typ_mk_zeros(xa_list_len(params), None) } else { ptypes });
                    xa_typ_infer_round(tail(names), funs, xa_sb_put(fn_, cons(nptypes, inf), ftypes), stypes, msets)
                }
            }
        }
    }
}

/// Expected argument-type table for `f32-vec`, `i32-vec`, and `u8-vec` builtins indexed by call arity and
/// argument position.
pub fn xa_typ_builtin_vec3_arg(hn: Val, argc: Val, idx: Val) -> Val {
    if (((argc == 1) && al_truthy(&(xa_str_in(hn, "f32-vec-len", "f32-vec-sum")))) ||
        ((argc == 2) && al_truthy(&(xa_str_in(hn, "f32-vec-dot", "f32-vec-add"))))) {
        "f32-vec"
    } else if ((argc == 2) && (hn == "f32-vec-scale")) {
        if (idx == 0) {
            "f32-vec"
        } else {
            0
        }
    } else if (((argc == 2) && (hn == "f32-vec-ref")) || ((argc == 3) && (hn == "f32-vec-set"))) {
        if (idx == 0) {
            "f32-vec"
        } else if (idx == 1) {
            1
        } else {
            0
        }
    } else if ((argc == 2) && (hn == "f32-vec-make")) {
        if (idx == 0) {
            1
        } else {
            0
        }
    } else if (((argc == 1) && al_truthy(&(xa_str_in(hn, "i32-vec-len", "i32-vec-sum")))) ||
        ((argc == 2) && al_truthy(&(xa_str_in(hn, "i32-vec-add", "i32-vec-dot"))))) {
        "i32-vec"
    } else if (((argc == 2) && (hn == "i32-vec-ref")) || ((argc == 3) && (hn == "i32-vec-set"))) {
        if (idx == 0) {
            "i32-vec"
        } else {
            1
        }
    } else if ((argc == 2) && (hn == "i32-vec-make")) {
        1
    } else if ((argc == 1) && al_truthy(&(xa_str_in(hn, "u8-vec-len", "u8-vec-sum")))) {
        "u8-vec"
    } else if (((argc == 2) && (hn == "u8-vec-ref")) ||
        ((argc == 3) && al_truthy(&(xa_str_in(hn, "u8-vec-set", "u8-vec-find"))))) {
        if (idx == 0) {
            "u8-vec"
        } else {
            1
        }
    } else if ((argc == 2) && (hn == "u8-vec-make")) {
        1
    } else if ((argc == 3) && (hn == "u8-vec-copy-str")) {
        if (idx == 0) {
            "u8-vec"
        } else if (idx == 1) {
            1
        } else {
            "str"
        }
    } else {
        None
    }
}

/// Recognize the arity of each strbuf append for typing and ownership transfer.
pub fn xa_strbuf_update_p(hn: Val, argc: Val) -> Val {
    al_or(
        if (argc == 2) {
            xa_str_in(hn, "strbuf-push-byte!", "strbuf-push-str!", "strbuf-push-i64!")
        } else {
            None
        },
        || if (argc == (if (hn == "strbuf-push-backref!") { 3 } else { 4 })) {
            xa_str_in(hn, "strbuf-push-slice!", "strbuf-push-backref!")
        } else {
            None
        }
    )
}

/// Filters builtin signatures by initial byte before checking arity and argument position.
pub fn xa_typ_builtin_arg_type(hn: Val, argc: Val, idx: Val) -> Val {
    if (hn.len() == 0) {
        0
    } else {
        match al_at(hn, 0) {
            102 => {
                if (((hn == "fx-") && ((argc == 1) || (argc == 2))) ||
                    ((argc == 2) &&
                        al_truthy(&(xa_str_in(
                            hn,
                            "fx+",
                            "fx*",
                            "fx/",
                            "fxmod",
                            "fx<",
                            "fx>",
                            "fx<=",
                            "fx>=",
                            "fx=",
                            "fxand",
                            "fxor",
                            "fxxor",
                            "fxshl",
                            "fxshr"
                        ))))) {
                    1
                } else if (((argc == 1) && al_truthy(&(xa_str_in(hn, "f64sqrt", "f64->int", "f64->str")))) ||
                    ((argc == 2) &&
                        al_truthy(&(xa_str_in(hn, "f64+", "f64-", "f64*", "f64/", "f64<", "f64>", "f64="))))) {
                    "f64"
                } else if (((argc == 1) && al_truthy(&(xa_str_in(hn, "f64-vec-len", "f64-vec-sum")))) ||
                    ((argc == 2) && al_truthy(&(xa_str_in(hn, "f64-vec-dot", "f64-vec-add", "f64-vec-mul"))))) {
                    "f64-vec"
                } else if ((argc == 2) && (hn == "f64-vec-scale")) {
                    if (idx == 0) {
                        "f64-vec"
                    } else {
                        "f64"
                    }
                } else if ((argc == 3) && (hn == "f64-vec-set")) {
                    if (idx == 0) {
                        "f64-vec"
                    } else if (idx == 1) {
                        1
                    } else {
                        0
                    }
                } else if ((argc == 2) && (hn == "f64-vec-ref")) {
                    if (idx == 0) {
                        "f64-vec"
                    } else {
                        1
                    }
                } else if ((argc == 1) && (hn == "force")) {
                    "future"
                } else {
                    let ty = xa_typ_builtin_vec3_arg(hn, argc, idx);
                    if ty.is_none() {
                        0
                    } else {
                        ty
                    }
                }
            }
            105 => {
                if ((argc == 2) && (hn == "i64-vec-make")) {
                    1
                } else if ((argc == 1) && al_truthy(&(xa_str_in(hn, "i64-vec-len", "i64-vec-sum")))) {
                    "i64-vec"
                } else if (((argc == 2) && (hn == "i64-vec-ref")) || ((argc == 3) && (hn == "i64-vec-set"))) {
                    if (idx == 0) {
                        "i64-vec"
                    } else {
                        1
                    }
                } else {
                    let ty = xa_typ_builtin_vec3_arg(hn, argc, idx);
                    if ty.is_none() {
                        0
                    } else {
                        ty
                    }
                }
            }
            117 => {
                let ty = xa_typ_builtin_vec3_arg(hn, argc, idx);
                if ty.is_none() {
                    0
                } else {
                    ty
                }
            }
            98 | 99 | 104 | 110 | 115 | 116 => {
                if ((argc == 1) && (hn == "strbuf-new")) {
                    1
                } else if ((argc == 1) && al_truthy(&(xa_str_in(hn, "strbuf-to-str", "strbuf-len", "strbuf-clear!")))) {
                    "strbuf"
                } else if al_truthy(&(xa_strbuf_update_p(hn, argc))) {
                    if (idx == 0) {
                        "strbuf"
                    } else if (hn == "strbuf-push-i64!") {
                        0
                    } else if ((idx == 1) && al_truthy(&(xa_str_in(hn, "strbuf-push-str!", "strbuf-push-slice!")))) {
                        "str"
                    } else {
                        1
                    }
                } else if (((argc == 4) && (hn == "bytes-find-byte-in")) ||
                    ((argc == 3) && al_truthy(&(xa_str_in(hn, "bytes-find-json-special", "bytes-skip-json-ws"))))) {
                    if (idx == 0) {
                        "str"
                    } else {
                        1
                    }
                } else if ((argc == 3) && (hn == "bytes-span-eq")) {
                    if (idx == 1) {
                        1
                    } else {
                        "str"
                    }
                } else if (al_truthy(&(xa_str_in(hn, "string-append", "cat"))) ||
                    ((argc == 2) && (hn == "hmac-sha256")) ||
                    ((argc == 1) &&
                        al_truthy(&(xa_str_in(hn, "string-length", "string-downcase", "string-to-symbol", "sha256", "try-parse-lisp"))))) {
                    "str"
                } else if (((argc == 2) && al_truthy(&(xa_str_in(hn, "string-ref", "char-code-at", "byte")))) ||
                    ((argc == 3) && al_truthy(&(xa_str_in(hn, "substring", "sub"))))) {
                    if (idx == 0) {
                        "str"
                    } else {
                        1
                    }
                } else if ((argc == 1) && (hn == "symbol-to-string")) {
                    "sym"
                } else if ((argc == 1) && (hn == "number-to-string")) {
                    "int"
                } else if ((argc == 2) && (idx == 0) && (hn == "send")) {
                    "pid"
                } else if ((argc == 2) && (idx == 0) && (hn == "has")) {
                    "map"
                } else {
                    0
                }
            }
            100 | 103 | 109 => {
                if ((argc == 1) && (hn == "monitor")) {
                    "pid"
                } else if ((argc == 2) && (hn == "mod")) {
                    "int"
                } else if (((argc == 1) && al_truthy(&(xa_str_in(hn, "map-len", "map-keys")))) ||
                    ((argc == 2) &&
                        ((hn == "map-merge") ||
                            ((idx == 0) && al_truthy(&(xa_str_in(hn, "map-get", "get", "map-has", "map-del", "del")))))) ||
                    ((argc == 3) && (idx == 0) && al_truthy(&(xa_str_in(hn, "map-put", "map-get-or", "get-or"))))) {
                    "map"
                } else {
                    0
                }
            }
            112 => {
                if (((argc == 1) && (hn == "pvec-len")) ||
                    ((argc == 2) && (idx == 0) && al_truthy(&(xa_str_in(hn, "pvec-ref", "pvec-push")))) ||
                    ((argc == 3) && (idx == 0) && al_truthy(&(xa_str_in(hn, "pvec-set", "pvec-get-or"))))) {
                    "pvec"
                } else if (((argc == 2) && (idx == 1) && (hn == "pvec-ref")) ||
                    ((argc == 3) && (idx == 1) && al_truthy(&(xa_str_in(hn, "pvec-set", "pvec-get-or"))))) {
                    1
                } else if ((argc == 2) && (idx == 1) && (hn == "pmap-vec")) {
                    "vec"
                } else {
                    0
                }
            }
            118 => {
                if ((argc == 3) && (hn == "vec-get-or")) {
                    if (idx == 0) {
                        "vec"
                    } else if (idx == 1) {
                        1
                    } else {
                        0
                    }
                } else {
                    0
                }
            }
            97 => {
                if ((argc == 2) && (idx == 1) && (hn == "at")) {
                    1
                } else {
                    0
                }
            }
            _ => {
                0
            }
        }
    }
}

/// Pushes a sequence of body expressions onto the bidirectional typecheck stack, passing `exp` only to the
/// final tail expression.
pub fn xa_typ_chk_push_seq(exprs: Val, env: Val, exp: Val, stk: Val) -> Val {
    if exprs.is_none() {
        stk
    } else if tail(exprs).is_none() {
        cons(vec![head(exprs), env, exp], stk)
    } else {
        xa_typ_chk_push_seq(tail(exprs), env, exp, cons(vec![head(exprs), env, 0], stk))
    }
}

/// Checks `let` initializers in outer scope and extends the type environment with inferred types of unmutated bindings.
pub fn xa_typ_chk_let_bnds(bnds: Val, oenv: Val, cenv: Val, state: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(cenv, stk)
    } else {
        let b = head(bnds);
        let vn = xa_mac_bnd_var(b).to_string();
        let rhs = nth(1, b);
        let tb = xa_typ_infer_val(rhs, oenv, state);
        let tbind = (if (xa_sb_has_p(vn, nth(3, state))).is_none() { tb } else { 0 });
        xa_typ_chk_let_bnds(tail(bnds), oenv, xa_avl_put(vn, tbind, cenv), state, cons(vec![rhs, oenv, 0], stk))
    }
}

/// Checks `let*` initializers sequentially while threading each unmutated binding's inferred type into
/// subsequent bindings.
pub fn xa_typ_chk_letstar_bnds(bnds: Val, cenv: Val, state: Val, stk: Val) -> Val {
    if bnds.is_none() {
        cons(cenv, stk)
    } else {
        let b = head(bnds);
        let vn = xa_mac_bnd_var(b).to_string();
        let rhs = nth(1, b);
        let tb = xa_typ_infer_val(rhs, cenv, state);
        let tbind = (if (xa_sb_has_p(vn, nth(3, state))).is_none() { tb } else { 0 });
        xa_typ_chk_letstar_bnds(tail(bnds), xa_avl_put(vn, tbind, cenv), state, cons(vec![rhs, cenv, 0], stk))
    }
}

/// Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
/// test's mono type minus `opt:` must be compatible with `exp`; a `nil`-typed test never takes the clause.
pub fn xa_typ_chk_test_only(test: Val, env: Val, exp: Val, state: Val) -> Val {
    if (exp == 0) {
        true
    } else {
        let tr = if al_truthy(&(xa_typ_cond_catch_all_p(test, env, nth(5, state)))) {
            "bool"
        } else {
            xa_typ_eval(test, env, None, state)
        };
        let vt = (if al_truthy(&(xa_typ_is_opt_p(tr))) { xa_typ_opt_inner(tr) } else { tr });
        if ((tr == "nil") || (tr == "__err__")) {
            true
        } else if al_truthy(&(xa_typ_compat_p(vt, exp))) {
            true
        } else {
            panic!("{}", concat("Type error in ", concat(head(state), concat(": return expected ", concat(xa_typ_name(exp), concat(", got ", xa_typ_name(vt)))))));
        }
    }
}

/// Checks each reachable `cond` test and body with facts from preceding tests and its own guard, stopping after a
/// catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
pub fn xa_typ_chk_cond_cls(cls: Val, env: Val, exp: Val, stk: Val, state: Val, exh: Val) -> Val {
    if cls.is_none() {
        if (al_truthy(&(exh)) || (exp == 0)) {
            stk
        } else {
            cons(vec![None, env, exp], stk)
        }
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_typ_chk_cond_cls(tail(cls), env, exp, stk, state, exh)
        } else {
            let test = head(cl);
            let test_stk = cons(vec![test, env, 0], stk);
            let branch = xa_typ_f64_test_env(test, true, env, state);
            let next = xa_typ_f64_test_env(test, None, env, state);
            let body_stk = if al_truthy(&(branch)) {
                if tail(cl).is_none() {
                    {
                        let _ok = xa_typ_chk_test_only(test, env, exp, state);
                        test_stk
                    }
                } else {
                    xa_typ_chk_push_seq(tail(cl), tail(branch), exp, test_stk)
                }
            } else {
                test_stk
            };
            if (next.is_none() || al_truthy(&(xa_typ_cond_catch_all_p(test, env, nth(5, state))))) {
                body_stk
            } else {
                xa_typ_chk_cond_cls(tail(cls), tail(next), exp, body_stk, state, (if al_truthy(&(exh)) { exh } else { xa_typ_cond_local_never_nil_p(test, env, state, true) }))
            }
        }
    }
}

/// Pushes all `case` clause body sequences checked against `exp` onto the typecheck stack,
/// checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
pub fn xa_typ_chk_case_cls(cls: Val, hasdef: Val, env: Val, exp: Val, stk: Val) -> Val {
    if cls.is_none() {
        if (al_truthy(&(hasdef)) || (exp == 0)) {
            stk
        } else {
            cons(vec![None, env, exp], stk)
        }
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_typ_chk_case_cls(tail(cls), hasdef, env, exp, stk)
        } else {
            let nd = if al_truthy(&(hasdef)) {
                hasdef
            } else {
                (if pairp(tail(cl)) { xa_case_is_def_head_p(head(cl)) } else { None })
            };
            let s1 = if tail(cl).is_none() {
                (if (exp == 0) { stk } else { cons(vec![None, env, exp], stk) })
            } else {
                xa_typ_chk_push_seq(tail(cl), env, exp, stk)
            };
            xa_typ_chk_case_cls(tail(cls), nd, env, exp, s1)
        }
    }
}

/// Pushes a list of expressions onto the typecheck stack with unconstrained (`0`) expected return type.
pub fn xa_typ_chk_push_all0(exprs: Val, env: Val, stk: Val) -> Val {
    if exprs.is_none() {
        stk
    } else {
        xa_typ_chk_push_all0(tail(exprs), env, cons(vec![head(exprs), env, 0], stk))
    }
}

/// Defers an `opt:*` mismatch against a nil-accepting target to `xa-gtyp-check-mod-lim` when `?has_gen` is set,
/// because flow-sensitive nullable narrowing runs in `xa-gtyp-check-mod-lim` rather than the legacy mono pass.
pub fn xa_typ_opt_defer_p(ta: Val, exp: Val, stypes: Val) -> Val {
    if al_truthy(&(xa_typ_opt_like_p(ta))) {
        if al_truthy(&(al_or(xa_typ_opt_like_p(exp), || ((exp == "nil") || ((exp == "bool") || (exp == "list")))))) {
            (if (!stypes.is_none()) { xa_sb_has_p(" ?has_gen", stypes) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Recognizes both nullable runtime descriptor forms: the `"opt:<inner>"` string and the `(opt . inner)` pair.
pub fn xa_typ_opt_like_p(tp: Val) -> Val {
    al_or(xa_typ_is_opt_p(tp), || (pairp(tp) && al_eq(head(tp), sym("opt"))))
}

/// Verifies every call argument's inferred gradual type is compatible with the callee's declared parameter type.
pub fn xa_typ_chk_fn_args(hn: Val, args: Val, ptypes: Val, env: Val, state: Val) -> Val {
    if (args.is_none() || ptypes.is_none()) {
        true
    } else {
        let tk = head(ptypes);
        if (tk == 0) {
            xa_typ_chk_fn_args(hn, tail(args), tail(ptypes), env, state)
        } else {
            let ta = xa_typ_infer_val(head(args), env, state);
            if (al_truthy(&(xa_typ_compat_p(ta, tk))) ||
                al_truthy(&(xa_typ_opt_defer_p(ta, tk, nth(2, state))))) {
                xa_typ_chk_fn_args(hn, tail(args), tail(ptypes), env, state)
            } else {
                panic!("{}", concat("Type error in ", concat(head(state), concat(": argument to ", concat(hn, concat(" expected ", concat(xa_typ_name(tk), concat(", got ", xa_typ_name(ta)))))))));
            }
        }
    }
}

/// Tests whether a non-generic gradual type is statically known to be non-numeric (unwrapping `opt:` for coarse legacy checking).
pub fn xa_typ_non_num_p(ta0: Val) -> Val {
    let ta = (if al_truthy(&(xa_typ_is_opt_p(ta0))) { xa_typ_opt_inner(ta0) } else { ta0 });
    if al_truthy(&(xa_norm_or_desc_p(ta))) {
        xa_typ_non_num_all_p(tail(ta))
    } else if (pairp(ta) && al_eq(head(ta), sym("opt"))) {
        xa_typ_non_num_p(tail(ta))
    } else {
        (
            (!(ta == 0)) &&
            (
                (!(ta == 1)) &&
                ((!(ta == "int")) && ((!(ta == "num")) && ((!(ta == "f64")) && (!(ta == "__err__")))))
            )
        )
    }
}

/// Tests whether EVERY member of a closed-union descriptor is non-numeric. The legacy mono pass stays
/// permissive on a union that still has a numeric member, because flow-sensitive narrowing
/// (`(if (numberp x) (+ x 1) 0)`) is proved by `xa-gtyp-check-mod-lim`, which rejects the un-narrowed call.
pub fn xa_typ_non_num_all_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if xa_typ_non_num_p(head(ms)).is_none() {
        None
    } else if tail(ms).is_none() {
        true
    } else {
        xa_typ_non_num_all_p(tail(ms))
    }
}

pub fn xa_typ_non_pair_p(ta0: Val) -> Val {
    let ta = (if al_truthy(&(xa_typ_is_opt_p(ta0))) { xa_typ_opt_inner(ta0) } else { ta0 });
    if al_truthy(&(xa_norm_or_desc_p(ta))) {
        xa_typ_non_pair_all_p(tail(ta))
    } else if (pairp(ta) && al_eq(head(ta), sym("opt"))) {
        xa_typ_non_pair_p(tail(ta))
    } else {
        (
            (!(ta == 0)) &&
            ((!(ta == "__err__")) && ((!(ta == "nil")) && ((!(ta == "pair")) && (!(ta == "list")))))
        )
    }
}

/// Tests whether EVERY member of a closed-union descriptor is a non-pair type. The legacy mono pass stays
/// permissive on a union that still has a pair/list member; `xa-gtyp-check-mod-lim` rejects the
/// un-narrowed `car` / `cdr` call and accepts the `pairp`-narrowed one.
pub fn xa_typ_non_pair_all_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if xa_typ_non_pair_p(head(ms)).is_none() {
        None
    } else if tail(ms).is_none() {
        true
    } else {
        xa_typ_non_pair_all_p(tail(ms))
    }
}

/// Strips one or more leading `"opt:"` prefixes from a mono-pass type string, mapping `"i64"` back to `1`.
pub fn xa_typ_unwrap_opt_str(t0: Val) -> Val {
    if (stringp(t0) &&
        (t0.len() >= 5) &&
        ((&t0[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
        let inner = (&t0[4..t0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (inner == "i64") {
            1
        } else {
            xa_typ_unwrap_opt_str(inner)
        }
    } else {
        t0
    }
}

/// Unwraps `"opt:..."` on a non-mutated local variable in the else branch of an unshadowed `(null v)` / `(__xa_b_null v)` test.
pub fn xa_typ_null_else_env(test: Val, env: Val, state: Val) -> Val {
    if (pairp(test) &&
        symbolp(head(test)) &&
        pairp(tail(test)) &&
        tail(tail(test)).is_none() &&
        symbolp(nth(1, test))) {
        let rhn = head(test).to_string();
        let bn = xa_bi_name(rhn);
        let unshad = al_or(
            xa_bi_alias_p(rhn),
            || ((xa_sb_has_p(rhn, env)).is_none() && (xa_sb_has_p(rhn, nth(5, state))).is_none())
        );
        if ((bn == "null") && al_truthy(&(unshad))) {
            let vn = (nth(1, test)).to_string();
            let mset = nth(4, state);
            let cur = (if al_truthy(&(xa_sb_has_p(vn, mset))) { 0 } else { xa_typ_env_get(vn, env) });
            if (stringp(cur) &&
                (cur.len() >= 5) &&
                ((&cur[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
                xa_avl_put(vn, xa_typ_unwrap_opt_str(cur), env)
            } else {
                env
            }
        } else {
            env
        }
    } else {
        env
    }
}

/// Refines local variable types to `"pair"` inside truthy branches guarded by unshadowed `(pairp v)` (including `and` conjunctions).
pub fn xa_typ_pairp_env_loop(stk: Val, env: Val, state: Val) -> Val {
    if stk.is_none() {
        env
    } else {
        let c = head(stk);
        let rem = tail(stk);
        if (pairp(c) && symbolp(head(c)) && (head(c).to_string() == "and")) {
            xa_typ_pairp_env_loop(xa_rev_prepend(tail(c), rem), env, state)
        } else if (pairp(c) &&
            symbolp(head(c)) &&
            (xa_bi_name(head(c).to_string()) == "pairp") &&
            pairp(tail(c)) &&
            tail(tail(c)).is_none() &&
            symbolp(nth(1, c))) {
            let rhn = head(c).to_string();
            let unshad = al_or(
                xa_bi_alias_p(rhn),
                || ((xa_sb_has_p(rhn, env)).is_none() && (xa_sb_has_p(rhn, nth(5, state))).is_none())
            );
            let vn = (nth(1, c)).to_string();
            let mset = nth(4, state);
            let cur = xa_typ_env_get(vn, env);
            xa_typ_pairp_env_loop(rem, if (unshad.is_none() || al_truthy(&(xa_sb_has_p(vn, mset))) || (cur == "pair") || (cur == "list")) {
                env
            } else {
                xa_avl_put(vn, "pair", env)
            }, state)
        } else {
            xa_typ_pairp_env_loop(rem, env, state)
        }
    }
}

/// Verifies every builtin call argument's inferred gradual type matches `xa-typ-bi-argk` (allowing
/// `"bool"` for `symbol-to-string` and rejecting known non-numeric / non-pair arguments).
pub fn xa_typ_chk_bi_args(hn: Val, argc: Val, args: Val, idx: Val, env: Val, state: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let tk = xa_typ_bi_argk(hn, argc, args, idx, env, state);
        if (!(tk == 0)) {
            let ta = xa_typ_infer_val(head(args), env, state);
            let ok = if ((hn == "symbol-to-string") && (argc == 1)) {
                al_or(xa_typ_compat_p(ta, "sym"), || xa_typ_compat_p(ta, "bool"))
            } else {
                xa_typ_compat_p(ta, tk)
            };
            if al_truthy(&(ok)) {
                xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)
            } else {
                panic!("{}", concat("Type error in ", concat(head(state), concat(": argument to ", concat(hn, concat(" expected ", concat(xa_typ_name(tk), concat(", got ", xa_typ_name(ta)))))))));
            }
        } else if al_truthy(&(xa_str_in(hn, "+", "-", "*", "/", "<", "<=", ">", ">="))) {
            let ta = xa_typ_infer_val(head(args), env, state);
            if al_truthy(&(xa_typ_non_num_p(ta))) {
                panic!("{}", concat("Type error in ", concat(head(state), concat(": argument to ", concat(hn, concat(" expected numeric, got ", xa_typ_name(ta)))))));
            } else {
                xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)
            }
        } else if (((hn == "car") || (hn == "cdr")) && (argc == 1) && (!numberp(head(args)))) {
            let ta = xa_typ_infer_val(head(args), env, state);
            if al_truthy(&(xa_typ_non_pair_p(ta))) {
                panic!("{}", concat("Type error in ", concat(head(state), concat(": argument to ", concat(hn, concat(" expected pair/list, got ", xa_typ_name(ta)))))));
            } else {
                xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)
            }
        } else {
            xa_typ_chk_bi_args(hn, argc, tail(args), (idx + 1), env, state)
        }
    }
}

/// Verifies an expression's inferred gradual type is compatible with its expected return type `exp`
/// (skipping `"__err__"` and deferring `opt:*` narrowing mismatches to `xa-gtyp-check-mod-lim`).
pub fn xa_typ_chk_ret(expr: Val, env: Val, exp: Val, state: Val) -> Val {
    if (exp == 0) {
        true
    } else {
        let tr = xa_typ_eval(expr, env, None, state);
        if (tr == "__err__") {
            true
        } else if al_truthy(&(xa_typ_compat_p(tr, exp))) {
            true
        } else if al_truthy(&(xa_typ_opt_defer_p(tr, exp, nth(2, state)))) {
            true
        } else {
            panic!("{}", concat("Type error in ", concat(head(state), concat(": return expected ", concat(xa_typ_name(exp), concat(", got ", xa_typ_name(tr)))))));
        }
    }
}

/// Bidirectional call-site checker validating return compatibility, callee/builtin argument types, and
/// recursively checking arguments.
pub fn xa_typ_chk_call(hn: Val, args: Val, expr: Val, env: Val, exp: Val, rem: Val, state: Val) -> Val {
    let ok1 = (if (exp == 0) { true } else { xa_typ_chk_ret(expr, env, exp, state) });
    let ok2 = if (xa_sb_has_p(hn, env)).is_none() {
        {
            let fhit = xa_sb_get_val(hn, nth(1, state));
            if (!fhit.is_none()) {
                let ptypes = head(fhit);
                if ((xa_list_len(args) == xa_list_len(ptypes)) &&
                    (if al_truthy(&(xa_rest_any_p(nth(2, state)))) {
                        xa_sb_get(concat(" ?rest:", hn), nth(2, state))
                    } else {
                        None
                    }).is_none()) {
                    xa_typ_chk_fn_args(hn, args, ptypes, env, state)
                } else {
                    true
                }
            } else if (xa_sb_has_p(hn, nth(5, state))).is_none() {
                xa_typ_chk_bi_args(xa_bi_name(hn), xa_list_len(args), args, 0, env, state)
            } else {
                true
            }
        }
    } else {
        true
    };
    if (al_truthy(&(ok1)) && al_truthy(&(ok2))) {
        xa_typ_chk_loop(xa_typ_chk_push_all0(args, env, rem), state)
    } else {
        None
    }
}

/// Type-checks `__xa_setq` RHS compatibility against both the target variable's declared type and the
/// enclosing expected type.
pub fn xa_typ_chk_setq(args: Val, env: Val, exp: Val, rem: Val, state: Val) -> Val {
    let rhs = (if pairp(tail(args)) { nth(1, args) } else { None });
    let trhs = xa_typ_infer_val(rhs, env, state);
    let tv = if (pairp(args) && symbolp(head(args))) {
        xa_typ_env_get(head(args).to_string(), env)
    } else {
        0
    };
    if ((!(tv == 0)) && (!(al_truthy(&(xa_typ_compat_p(trhs, tv)))))) {
        panic!("{}", concat("Type error in ", concat(head(state), concat(": setq expected ", concat(xa_typ_name(tv), concat(", got ", xa_typ_name(trhs)))))));
    } else if ((!(exp == 0)) && (!(al_truthy(&(xa_typ_compat_p(trhs, exp)))))) {
        panic!("{}", concat("Type error in ", concat(head(state), concat(": return expected ", concat(xa_typ_name(exp), concat(", got ", xa_typ_name(trhs)))))));
    } else {
        xa_typ_chk_loop((if pairp(tail(args)) { cons(vec![rhs, env, 0], rem) } else { rem }), state)
    }
}

/// Checks short-circuit operands with `f64p` and `(pairp v)` refinements from preceding tests.
pub fn xa_typ_chk_short_circuit(args: Val, truth: Val, env: Val, stk: Val, state: Val) -> Val {
    if args.is_none() {
        stk
    } else {
        let test = head(args);
        let next = xa_typ_f64_test_env(test, truth, env, state);
        let s1 = cons(vec![test, env, 0], stk);
        if al_truthy(&(next)) {
            let nenv = if al_truthy(&(truth)) {
                xa_typ_pairp_env_loop(vec![test], tail(next), state)
            } else {
                tail(next)
            };
            xa_typ_chk_short_circuit(tail(args), truth, nenv, s1, state)
        } else {
            s1
        }
    }
}

/// Explicit-stack bidirectional gradual typechecker enforcing declared parameter, builtin, `setq`, and return types.
pub fn xa_typ_chk_loop(stk: Val, state: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let rem = tail(stk);
        let expr = head(item);
        let env = nth(1, item);
        let exp = nth(2, item);
        if pairp(expr).is_none() {
            if ((exp == 0) || al_truthy(&(xa_typ_chk_ret(expr, env, exp, state)))) {
                xa_typ_chk_loop(rem, state)
            } else {
                None
            }
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_typ_chk_loop(xa_typ_chk_push_all0(expr, env, rem), state)
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    if ((exp == 0) || al_truthy(&(xa_typ_chk_ret(expr, env, exp, state)))) {
                        xa_typ_chk_loop(rem, state)
                    } else {
                        None
                    }
                } else if __xar_case_k == sym("progn") || __xar_case_k == sym("with-arena") {
                    xa_typ_chk_loop(xa_typ_chk_push_seq(args, env, exp, rem), state)
                } else if __xar_case_k == sym("let") {
                    let res = xa_typ_chk_let_bnds(head(args), env, env, state, rem);
                    xa_typ_chk_loop(xa_typ_chk_push_seq(tail(args), head(res), exp, tail(res)), state)
                } else if __xar_case_k == sym("let*") {
                    let res = xa_typ_chk_letstar_bnds(head(args), env, state, rem);
                    xa_typ_chk_loop(xa_typ_chk_push_seq(tail(args), head(res), exp, tail(res)), state)
                } else if __xar_case_k == sym("mv-let") {
                    let s1 = cons(vec![nth(1, args), env, 0], rem);
                    let nenv = xa_typ_env_shadow(head(args), env);
                    xa_typ_chk_loop(xa_typ_chk_push_seq(tail(tail(args)), nenv, exp, s1), state)
                } else if __xar_case_k == sym("lambda") {
                    if al_truthy(&(xa_typ_chk_ret(expr, env, exp, state))) {
                        let lh = xa_parse_lambda_hdr(args);
                        let nenv = xa_typ_env_shadow(nth(1, lh), env);
                        xa_typ_chk_loop(xa_typ_chk_push_all0(nth(4, lh), nenv, rem), state)
                    } else {
                        None
                    }
                } else if __xar_case_k == sym("if") {
                    let yes = (if pairp(args) { xa_typ_f64_test_env(head(args), true, env, state) } else { cons(true, env) });
                    let no = (if pairp(args) { xa_typ_f64_test_env(head(args), None, env, state) } else { cons(true, env) });
                    let tenv = (if (al_truthy(&(yes)) && pairp(args)) { xa_typ_pairp_env_loop(vec![head(args)], tail(yes), state) } else { (if al_truthy(&(yes)) { tail(yes) } else { env }) });
                    let eenv = (if (al_truthy(&(no)) && pairp(args)) { xa_typ_null_else_env(head(args), tail(no), state) } else { (if al_truthy(&(no)) { tail(no) } else { env }) });
                    let s1 = if al_truthy(&(no)) {
                        cons(vec![(if pairp(tail(tail(args))) { nth(2, args) } else { None }), eenv, exp], rem)
                    } else {
                        rem
                    };
                    let s2 = if (al_truthy(&(yes)) && pairp(tail(args))) {
                        cons(vec![nth(1, args), tenv, exp], s1)
                    } else {
                        s1
                    };
                    let s3 = (if pairp(args) { cons(vec![head(args), env, 0], s2) } else { s2 });
                    xa_typ_chk_loop(s3, state)
                } else if __xar_case_k == sym("and") || __xar_case_k == sym("or") {
                    if al_truthy(&(xa_typ_chk_ret(expr, env, exp, state))) {
                        xa_typ_chk_loop(xa_typ_chk_short_circuit(args, al_eq(hd, sym("and")), env, rem, state), state)
                    } else {
                        None
                    }
                } else if __xar_case_k == sym("cond") {
                    xa_typ_chk_loop(xa_typ_chk_cond_cls(args, env, exp, rem, state, None), state)
                } else if __xar_case_k == sym("case") {
                    let s1 = (if pairp(args) { cons(vec![head(args), env, 0], rem) } else { rem });
                    let s2 = (if pairp(tail(args)) { xa_typ_chk_case_cls(tail(args), None, env, exp, s1) } else { (if (exp == 0) { s1 } else { cons(vec![None, env, exp], s1) }) });
                    xa_typ_chk_loop(s2, state)
                } else if __xar_case_k == sym("error") {
                    if ((xa_sb_has_p("error", env)).is_none() && (xa_sb_has_p("error", nth(5, state))).is_none()) {
                        xa_typ_chk_loop(xa_typ_chk_push_all0(args, env, rem), state)
                    } else {
                        xa_typ_chk_call("error", args, expr, env, exp, rem, state)
                    }
                } else {
                    let hn = hd.to_string();
                    if ((hn.len() > 0) && (al_at(hn, 0) == 95)) {
                        if (hn == "__xa_vec_lit") {
                            if al_truthy(&(xa_typ_chk_ret(expr, env, exp, state))) {
                                xa_typ_chk_loop(rem, state)
                            } else {
                                None
                            }
                        } else if (hn == "__xa_contract_fail") {
                            xa_typ_chk_loop(xa_typ_chk_push_all0(args, env, rem), state)
                        } else if (hn == "__xa_uniq") {
                            if (pairp(tail(args)) && pairp(tail(tail(args))) && al_truthy(&(xa_cc_copy_tag_p(nth(2, args))))) {
                                xa_typ_chk_loop(cons(vec![nth(1, nth(2, args)), env, exp], rem), state)
                            } else if pairp(tail(args)) {
                                xa_typ_chk_loop(cons(vec![nth(1, args), env, exp], rem), state)
                            } else {
                                xa_typ_chk_loop(rem, state)
                            }
                        } else if (hn == "__xa_setq") {
                            xa_typ_chk_setq(args, env, exp, rem, state)
                        } else {
                            xa_typ_chk_call(hn, args, expr, env, exp, rem, state)
                        }
                    } else {
                        xa_typ_chk_call(hn, args, expr, env, exp, rem, state)
                    }
                }
            }
        }
    }
}

/// Normalizes a gradual base type to the generic unifier's representation (`nil` for any,
/// `"i64"`/`"f64"`/canonical string, or `("?" inner)` for `"opt:..."`).
pub fn xa_gtyp_norm_base(t0: Val) -> Val {
    if (t0.is_none() || (t0 == 0)) {
        None
    } else if (t0 == 1) {
        "i64"
    } else if stringp(t0) {
        if (t0 == "any") {
            None
        } else if ((t0 == "i64") || (t0 == "fixnum")) {
            "i64"
        } else if (t0 == "int") {
            "int"
        } else if ((t0 == "num") || (t0 == "number")) {
            "num"
        } else if (t0 == "float") {
            "f64"
        } else if (t0 == "boolean") {
            "bool"
        } else if (t0 == "string") {
            "str"
        } else if (t0 == "symbol") {
            "sym"
        } else if (t0 == "vector") {
            "vec"
        } else if (t0 == "pvec") {
            "pvec"
        } else if (t0 == "function") {
            "fn"
        } else if al_truthy(&(xa_typ_is_vecn_p(t0))) {
            let vk = xa_typ_vecn_kind(t0);
            xa_gtyp_mk_vn(vk, (if (vk == "vec") { None } else { xa_vecn_packed_elem(vk) }), xa_typ_vecn_len(t0))
        } else if al_truthy(&(xa_typ_is_tup_p(t0))) {
            "vec"
        } else if al_truthy(&(xa_typ_is_opt_p(t0))) {
            let in_ = xa_typ_opt_inner(t0);
            xa_gtyp_mk_opt((if (in_ == 1) { "i64" } else { in_ }))
        } else {
            t0
        }
    } else if al_truthy(&(xa_norm_or_desc_p(t0))) {
        xa_gtyp_mk_or(xa_gtyp_norm_list(tail(t0), None))
    } else if (pairp(t0) && al_eq(head(t0), sym("opt")) && al_truthy(&(xa_norm_or_desc_p(tail(t0))))) {
        xa_gtyp_mk_opt(xa_gtyp_mk_or(xa_gtyp_norm_list(tail(tail(t0)), None)))
    } else {
        None
    }
}

/// Static type of an integer literal in the generic checker: a 61-bit fixnum is `i64`; a BigInt still inside
/// the signed 64-bit range stays gradual, because raw `i64` struct fields, `i64-vec` slots and the 64-bit
/// builtins legitimately take one (the `allowbig` codegen path); anything wider is the exact `int`.
pub fn xa_gtyp_int_lit_type(x: Val) -> Val {
    if al_truthy(&(xa_fixnum_fits(x))) {
        "i64"
    } else if ((x >= -9223372036854775808) && (x <= 9223372036854775807)) {
        None
    } else {
        "int"
    }
}

/// Exact-integer and numeric widening lattice shared by unification, container element positions and branch
/// joins: `i64 <: int <: num` and `f64 <: num` hold one way only, so narrowing (`int -> i64`, `num -> int`,
/// `num -> f64`) stays statically rejected and only a predicate refinement recovers the narrower type.
pub fn xa_gtyp_num_widen_ok_p(t1: Val, t2: Val) -> Val {
    if (t2 == "num") {
        xa_str_in(t1, "i64", "int", "f64", "num")
    } else if (t2 == "int") {
        xa_str_in(t1, "i64", "int")
    } else {
        None
    }
}

/// Tests whether a normalized base name is one of the four numeric scalars.
pub fn xa_gtyp_num_base_p(s: Val) -> Val {
    xa_str_in(s, "i64", "int", "f64", "num")
}

/// Least upper bound of two numeric scalar bases, or `nil` when the pair has no `int`/`num` member (keeping the
/// legacy `i64` vs `f64` join, which widens to gradual `any` rather than collapsing to `num`).
pub fn xa_gtyp_num_join_base(s1: Val, s2: Val) -> Val {
    if (if al_truthy(&(xa_gtyp_num_base_p(s1))) { xa_gtyp_num_base_p(s2) } else { None }).is_none() {
        None
    } else if ((xa_str_in(s1, "int", "num")).is_none() && (xa_str_in(s2, "int", "num")).is_none()) {
        None
    } else if (al_truthy(&(xa_str_in(s1, "i64", "int"))) && al_truthy(&(xa_str_in(s2, "i64", "int")))) {
        "int"
    } else {
        "num"
    }
}

/// Constructs a normalized nullable generic type `("?" t0)` (or `("?" t0 'inf)` when `inf` is non-nil for
/// inferred branch-join nullability), collapsing `any`, `bool`, `list`, `(list T)`, heterogeneous lists, `nil`, and nested `(? ...)`.
pub fn xa_gtyp_mk_opt_k(t0: Val, inf: Val) -> Val {
    if t0.is_none() {
        None
    } else if (t0 == "__err__") {
        "nil"
    } else if ((t0 == "bool") || (t0 == "list") || (t0 == "nil")) {
        t0
    } else if (pairp(t0) && (head(t0) == "?")) {
        if (al_truthy(&(inf)) && (!(xa_nth_safe(2, t0)).is_none())) {
            t0
        } else {
            vec!["?", nth(1, t0)]
        }
    } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "h")) && (nth(1, t0) == "list")) {
        t0
    } else {
        if al_truthy(&(inf)) {
            vec!["?", t0, sym("inf")]
        } else {
            vec!["?", t0]
        }
    }
}

/// Constructs an explicit normalized nullable generic type `("?" t0)`.
pub fn xa_gtyp_mk_opt(t0: Val) -> Val {
    xa_gtyp_mk_opt_k(t0, None)
}

/// Tail-recursive structural membership test deduplicating closed-union members.
pub fn xa_gtyp_or_member_p(m: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == m) {
        true
    } else {
        xa_gtyp_or_member_p(m, tail(xs))
    }
}

/// Adds one member to a closed-union accumulator `(reversed-members . nullable-flag)`, flattening nested
/// `("or" ...)`, extracting `"nil"` / `("?" T)` nullability, dropping bottom and duplicates; a gradual `any`
/// member poisons the whole union, recorded as the `'any` accumulator.
pub fn xa_gtyp_or_add(m: Val, acc: Val) -> Val {
    if al_eq(acc, sym("any")) {
        acc
    } else if m.is_none() {
        sym("any")
    } else if (m == "__err__") {
        acc
    } else if (m == "nil") {
        cons(head(acc), true)
    } else if (pairp(m) && (head(m) == "?")) {
        xa_gtyp_or_add(nth(1, m), cons(head(acc), true))
    } else if (pairp(m) && (head(m) == "or")) {
        xa_gtyp_or_add_list(nth(1, m), acc)
    } else if al_truthy(&(xa_gtyp_or_member_p(m, head(acc)))) {
        acc
    } else {
        cons(cons(m, head(acc)), tail(acc))
    }
}

/// Folds a member list into a closed-union accumulator.
pub fn xa_gtyp_or_add_list(ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        acc
    } else {
        xa_gtyp_or_add_list(tail(ms), xa_gtyp_or_add(head(ms), acc))
    }
}

/// Finalizes canonicalized union members into `T`, `("or" ms)`, or their nullable `("?" ...)` wrapper.
pub fn xa_gtyp_mk_or_fin(rs: Val, optp: Val) -> Val {
    if rs.is_none() {
        if al_truthy(&(optp)) {
            "nil"
        } else {
            None
        }
    } else if tail(rs).is_none() {
        if al_truthy(&(optp)) {
            xa_gtyp_mk_opt(head(rs))
        } else {
            head(rs)
        }
    } else {
        let u = vec!["or", rs];
        if al_truthy(&(optp)) {
            xa_gtyp_mk_opt(u)
        } else {
            u
        }
    }
}

/// Maximum member count of one canonical closed union; it bounds the member-by-member search the unifier
/// runs for union subtyping.
pub fn xa_gtyp_or_lim() -> Val {
    32
}

/// Constructs the canonical closed-union type of `ms`: flattened, deduplicated, `any`-absorbing, with
/// `"nil"` members hoisted into a surrounding `("?" ...)`.
pub fn xa_gtyp_mk_or(ms: Val) -> Val {
    let acc = xa_gtyp_or_add_list(ms, cons(None, None));
    if al_eq(acc, sym("any")) {
        None
    } else {
        let rs = reverse(head(acc));
        if (xa_list_len(rs) > xa_gtyp_or_lim()) {
            panic!("{}", "Type error: closed union exceeds the member type budget");
        } else {
            xa_gtyp_mk_or_fin(rs, tail(acc))
        }
    }
}

/// Tests whether `nil` is a value of some member of a closed union (`"nil"`, `"bool"`, a `list` of any
/// shape, or a nullable `(? T)` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
pub fn xa_gtyp_or_nil_ok_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if ((head(ms) == "nil") ||
        (head(ms) == "bool") ||
        (head(ms) == "list") ||
        (pairp(head(ms)) && (head(head(ms)) == "?")) ||
        (pairp(head(ms)) &&
            ((head(head(ms)) == "g") || (head(head(ms)) == "h")) &&
            (nth(1, head(ms)) == "list"))) {
        true
    } else {
        xa_gtyp_or_nil_ok_p(tail(ms))
    }
}

/// Tests whether any member of a closed union is statically known not to be a vector-like value, so an
/// un-narrowed union never reaches `vec-ref` / `vec-set`.
pub fn xa_gtyp_or_non_vec_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if al_truthy(&({
        let k = xa_gtyp_member_kind(head(ms));
        ((!k.is_none()) && (xa_str_in(k, "vec", "tuple", "struct")).is_none())
    })) {
        true
    } else {
        xa_gtyp_or_non_vec_p(tail(ms))
    }
}

/// Tests whether a dereferenced type term carries no length or index at all (`pid`, `future`, `strbuf`, a function
/// value), so `len` / `vec-len` / `at` never silently report `i64` for a value that traps at runtime.
pub fn xa_gtyp_no_len_p(t0: Val) -> Val {
    if (t0 == "pid") {
        true
    } else {
        if (t0 == "future") {
            true
        } else {
            if (t0 == "strbuf") {
                true
            } else {
                if (pairp(t0) && (head(t0) == "fn")) {
                    true
                } else {
                    if pairp(t0) {
                        if ((head(t0) == "g") || (head(t0) == "m")) {
                            xa_str_in(nth(1, t0), "pid", "future")
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Tests whether any member of a closed union carries no length or index, so an un-narrowed union never
/// reaches `len` / `at`.
pub fn xa_gtyp_or_non_len_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if al_truthy(&({
        let k = xa_gtyp_member_kind(head(ms));
        (
            (!k.is_none()) &&
            (xa_str_in(
                k,
                "str",
                "vec",
                "tuple",
                "struct",
                "map",
                "pvec",
                "list",
                "pair",
                "slice",
                "i64-vec",
                "f64-vec",
                "f32-vec",
                "i32-vec",
                "u8-vec",
                "nil"
            )).is_none()
        )
    })) {
        true
    } else {
        xa_gtyp_or_non_len_p(tail(ms))
    }
}

/// Tests whether any member of a closed union is a value the runtime `at` never indexes: besides the members
/// `xa-gtyp-or-non-len-p` rejects, a map (`at` traps; use `get`) or a persistent vector (use `pvec-ref`).
pub fn xa_gtyp_or_non_idx_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if al_truthy(&({
        let k = xa_gtyp_member_kind(head(ms));
        (
            (!k.is_none()) &&
            (xa_str_in(
                k,
                "str",
                "vec",
                "tuple",
                "struct",
                "list",
                "pair",
                "slice",
                "i64-vec",
                "f64-vec",
                "f32-vec",
                "i32-vec",
                "u8-vec",
                "nil"
            )).is_none()
        )
    })) {
        true
    } else {
        xa_gtyp_or_non_idx_p(tail(ms))
    }
}

/// Recognizes the canonical closed-union generic type term `("or" (m1 m2 ...))`.
pub fn xa_gtyp_or_p(tp: Val) -> Val {
    (pairp(tp) && ((head(tp) == "or") && pairp(nth(1, tp))))
}

/// Constructs a 3-elem `("fn" ps r)` when effect is unconstrained (`nil`) or a 4-elem `("fn" ps r eff)` otherwise.
pub fn xa_gtyp_mk_fn(fps: Val, fret: Val, eff: Val) -> Val {
    if eff.is_none() {
        vec!["fn", fps, fret]
    } else {
        vec!["fn", fps, fret, eff]
    }
}

/// Returns the optional 4th effect slot `("eff" mask evars)` of a function type term, or `nil` if unconstrained.
pub fn xa_gtyp_fn_eff(ft: Val) -> Val {
    if (pairp(ft) && (head(ft) == "fn")) {
        xa_nth_safe(3, ft)
    } else {
        None
    }
}

/// Formats a parsed effect `("eff" mask evars)` into readable surface syntax (`()`, `!io`, `!e`, `(!io !e)`).
pub fn xa_gtyp_fmt_eff_items(cs: Val, evs: Val, acc: Val) -> Val {
    if (!cs.is_none()) {
        xa_gtyp_fmt_eff_items(tail(cs), evs, cons(concat("!", head(cs)), acc))
    } else if (!evs.is_none()) {
        let ev = head(evs);
        xa_gtyp_fmt_eff_items(None, tail(evs), cons((if stringp(ev) { concat("!", ev) } else { "!e?" }), acc))
    } else {
        reverse(acc)
    }
}

/// Joins a non-empty list of formatted effect tokens with spaces inside parentheses.
pub fn xa_gtyp_fmt_eff_join(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        concat(acc, ")")
    } else {
        let sep = (if (acc.len() == 1) { "" } else { " " });
        xa_gtyp_fmt_eff_join(tail(xs), concat(acc, concat(sep, head(xs))))
    }
}

/// Pretty-prints an effect term `("eff" mask evars)` for type and capability diagnostics (formatting `nil` as `"dynamic"`).
pub fn xa_gtyp_fmt_eff(eff: Val) -> Val {
    if eff.is_none() {
        "dynamic"
    } else {
        let mask = nth(1, eff);
        let evs = nth(2, eff);
        let cs = (if (mask == 0) { None } else { xa_mask_to_caps(mask) });
        let items = xa_gtyp_fmt_eff_items(cs, evs, None);
        if items.is_none() {
            "()"
        } else if tail(items).is_none() {
            head(items)
        } else {
            xa_gtyp_fmt_eff_join(items, "(")
        }
    }
}

/// Generic-unifier term of an effect used as a type argument: a concrete capability (or `!pure`) becomes a
/// closed `("eff" mask ())`, and an effect variable resolves through `tmap` so an instantiated
/// effect-parameterized type substitutes the effect its use site supplied, else it stays rigid.
pub fn xa_gtyp_eff_term(x: Val, tmap: Val) -> Val {
    if al_truthy(&(xa_eff_list_targ_p(x))) {
        let eff = xa_parse_fn_type_eff(x, None, None);
        let _chk = xa_gtyp_chk_eff_var_names(nth(2, eff));
        xa_gtyp_subst_eff(eff, tmap)
    } else {
        let nm = xa_eff_token_name(x);
        if al_eq(nm, sym("cap")) {
            xa_parse_fn_type_eff(x, None, None)
        } else {
            let hit = xa_avl_get(concat("!", nm), tmap);
            if ((!hit.is_none()) && pairp(tail(hit)) && (head(tail(hit)) == "eff")) {
                tail(hit)
            } else {
                vec!["eff", 0, vec![nm]]
            }
        }
    }
}

/// Tests whether an effect variable token (string or `("euv" id)`) already appears in `xs`.
pub fn xa_gtyp_eff_var_mem_p(v: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (v == head(xs)) {
        true
    } else {
        xa_gtyp_eff_var_mem_p(v, tail(xs))
    }
}

/// Prepends each effect variable of `xs` not already present in `acc`, keeping substituted effect sets duplicate-free.
pub fn xa_gtyp_eff_add_uniq(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if al_truthy(&(xa_gtyp_eff_var_mem_p(head(xs), acc))) {
        xa_gtyp_eff_add_uniq(tail(xs), acc)
    } else {
        xa_gtyp_eff_add_uniq(tail(xs), cons(head(xs), acc))
    }
}

/// Substitutes effect parameters bound in `tmap` into a parsed `("eff" mask evars)` term, so a field such as
/// `(fn (A) R !e)` of `(Router !io)` is read back with `!io` instead of the formal `!e`.
pub fn xa_gtyp_subst_eff(eff: Val, tmap: Val) -> Val {
    if (eff.is_none() || tmap.is_none() || (nth(2, eff)).is_none()) {
        eff
    } else {
        xa_gtyp_subst_eff_loop(nth(2, eff), tmap, nth(1, eff), None)
    }
}

/// Tail-recursive worker of `xa-gtyp-subst-eff` folding each formal effect variable into the substituted
/// capability mask and deduplicated residual effect-variable list.
pub fn xa_gtyp_subst_eff_loop(evs: Val, tmap: Val, mask: Val, acc: Val) -> Val {
    if evs.is_none() {
        vec!["eff", mask, reverse(acc)]
    } else {
        let ev = head(evs);
        let hit = (if stringp(ev) { xa_avl_get(concat("!", ev), tmap) } else { None });
        if ((!hit.is_none()) && pairp(tail(hit)) && (head(tail(hit)) == "eff")) {
            xa_gtyp_subst_eff_loop(tail(evs), tmap, (mask | nth(1, tail(hit))), xa_gtyp_eff_add_uniq(nth(2, tail(hit)), acc))
        } else {
            xa_gtyp_subst_eff_loop(tail(evs), tmap, mask, (if al_truthy(&(xa_gtyp_eff_var_mem_p(ev, acc))) { acc } else { cons(ev, acc) }))
        }
    }
}

/// Rejects `!unique` and any other reserved word used as an effect VARIABLE. `!unique` reads as a
/// uniqueness annotation everywhere else in the surface syntax, so binding it as an effect parameter
/// would make `(Bad !unique)` mean two different things in two different passes.
pub fn xa_gtyp_chk_eff_var_name(nm: Val) -> Val {
    if (nm == "unique") {
        panic!("{}", "Type error: !unique is not a valid effect variable");
    } else {
        true
    }
}

/// Validates every effect variable name in an effect-list type argument against `xa-gtyp-chk-eff-var-name`.
pub fn xa_gtyp_chk_eff_var_names(evs: Val) -> Val {
    if evs.is_none() {
        true
    } else {
        let _c = xa_gtyp_chk_eff_var_name(head(evs));
        xa_gtyp_chk_eff_var_names(tail(evs))
    }
}

/// Raises the kind mismatch between a declared type parameter and the argument written at a use site:
/// an effect parameter (`!e`) demands an effect argument (`!io`, `!pure`, `!e2`) and a type parameter
/// demands a type, because the two live in different kinds and are substituted by different machinery.
pub fn xa_gtyp_kind_err(hs: Val, param: Val, arg: Val, want_eff: Val) -> Val {
    panic!("{}", concat("Type error: Type ", concat(hs, concat(if al_truthy(&(want_eff)) {
    " expects an effect argument for "
} else {
    " expects a type argument for "
}, concat(param, concat(", got ", arg.to_string()))))));
}

/// Checks every written type argument of a parameterized nominal type against its declared parameter's
/// kind. `params` keeps declaration order with effect parameters marked by their `!` prefix; a `nil`
/// `params` (a builtin container, or a type whose header is not recorded) admits no effect argument at all.
pub fn xa_gtyp_chk_targ_kinds(hs: Val, params: Val, args: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let p = (if pairp(params) { head(params) } else { None });
        let pstr = (if stringp(p) { p } else { "" });
        let want_eff = ((pstr.len() > 0) && (al_at(pstr, 0) == 33));
        let got = if al_truthy(&(xa_eff_list_targ_p(head(args)))) {
            sym("cap")
        } else {
            xa_eff_token_name(head(args))
        };
        if (al_truthy(&(want_eff)) && got.is_none()) {
            xa_gtyp_kind_err(hs, pstr, head(args), true)
        } else if (want_eff.is_none() && (!got.is_none())) {
            xa_gtyp_kind_err(hs, (if (pstr == "") { "this position" } else { pstr }), head(args), None)
        } else {
            xa_gtyp_chk_targ_kinds(hs, (if pairp(params) { tail(params) } else { None }), tail(args))
        }
    }
}

/// Primitive or declared type a bare type symbol names in the generic pass. A `num` or `number` the program
/// declares a struct, ADT or alias for resolves to that declaration; every other name keeps `xa-norm-sym-type`.
pub fn xa_gtyp_sym_type(low: Val, st0: Val) -> Val {
    if (al_truthy(&(xa_num_prim_name_p(low))) && al_truthy(&(xa_tdecl_any_p(low, st0)))) {
        concat("struct:", low)
    } else {
        xa_norm_sym_type(low)
    }
}

/// Explicit-stack evaluator instantiating a raw surface type expression into a generic-unifier term (`"tp"`,
/// `"uv"`, `"g"`, `"?"`, `"values"`, `"fn"`, or base string).
pub fn xa_gtyp_raw_eval(rawt: Val, tmap: Val, st0: Val, kstk: Val) -> Val {
    if (rawt.is_none() || (rawt == 0)) {
        xa_gtyp_raw_cont(None, tmap, st0, kstk)
    } else if (rawt == 1) {
        xa_gtyp_raw_cont("i64", tmap, st0, kstk)
    } else if (!xa_eff_token_name(rawt).is_none()) {
        let _evn = xa_gtyp_chk_eff_var_name(xa_eff_token_name(rawt));
        xa_gtyp_raw_cont(xa_gtyp_eff_term(rawt, tmap), tmap, st0, kstk)
    } else if al_truthy(&(xa_eff_list_targ_p(rawt))) {
        xa_gtyp_raw_cont(xa_gtyp_eff_term(rawt, tmap), tmap, st0, kstk)
    } else if (!xa_vecn_parse(rawt).is_none()) {
        let pr = xa_vecn_parse(rawt);
        let vn = xa_vecn_check_len(pr, rawt);
        let vk = nth(0, pr);
        if (vk == "vec") {
            xa_gtyp_raw_eval(nth(1, pr), tmap, st0, cons(vec![10, vk, vn], kstk))
        } else {
            xa_gtyp_raw_cont(xa_gtyp_mk_vn(vk, xa_vecn_packed_elem(vk), vn), tmap, st0, kstk)
        }
    } else if al_truthy(&(xa_type_is_unique_p(rawt))) {
        let ubase = xa_type_unique_base(rawt);
        if (pairp(rawt) && pairp(tail(rawt))) {
            let args = tail(rawt);
            xa_gtyp_raw_eval(head(args), tmap, st0, cons(vec![0, ubase, None, tail(args)], kstk))
        } else {
            xa_gtyp_raw_cont(xa_gtyp_norm_base(ubase), tmap, st0, kstk)
        }
    } else if stringp(rawt) {
        xa_gtyp_raw_cont(xa_gtyp_norm_base(rawt), tmap, st0, kstk)
    } else if symbolp(rawt) {
        let low = string_downcase(rawt.to_string());
        let thit = xa_avl_get(low, tmap);
        if (!thit.is_none()) {
            xa_gtyp_raw_cont(tail(thit), tmap, st0, kstk)
        } else {
            let alltp = xa_sb_get_val(" ?all_tparams", st0);
            if al_truthy(&(xa_sb_has_p(low, alltp))) {
                xa_gtyp_raw_cont(vec!["tp", low], tmap, st0, kstk)
            } else {
                xa_gtyp_raw_cont(xa_gtyp_norm_base(xa_gtyp_sym_type(low, st0)), tmap, st0, kstk)
            }
        }
    } else if (pairp(rawt) && symbolp(head(rawt))) {
        let hs = string_downcase(head(rawt).to_string());
        let tm = xa_sb_get_val(concat(" ?typmeta:", hs), st0);
        if ((!tm.is_none()) && (nth(0, tm) > 0)) {
            let args = tail(rawt);
            if args.is_none() {
                xa_gtyp_raw_cont(concat("struct:", hs), tmap, st0, kstk)
            } else {
                let _kc = xa_gtyp_chk_targ_kinds(hs, nth(1, tm), args);
                xa_gtyp_raw_eval(head(args), tmap, st0, cons(vec![0, hs, None, tail(args)], kstk))
            }
        } else if ((hs == "vec") ||
            (hs == "list") ||
            (hs == "pvec") ||
            (hs == "map") ||
            (hs == "pair") ||
            (hs == "tuple") ||
            (hs == "pid") ||
            (hs == "future")) {
            let args = tail(rawt);
            if args.is_none() {
                xa_gtyp_raw_cont(hs, tmap, st0, kstk)
            } else {
                let _kc = xa_gtyp_chk_targ_kinds(hs, None, args);
                xa_gtyp_raw_eval(head(args), tmap, st0, cons(vec![0, hs, None, tail(args)], kstk))
            }
        } else if (hs == "or") {
            let args = xa_or_nil_members_as_type(tail(rawt), None);
            if args.is_none() {
                xa_gtyp_raw_cont(None, tmap, st0, kstk)
            } else if tail(args).is_none() {
                xa_gtyp_raw_eval(head(args), tmap, st0, kstk)
            } else {
                xa_gtyp_raw_eval(head(args), tmap, st0, cons(vec![5, None, tail(args)], kstk))
            }
        } else if (hs == "?") {
            if pairp(tail(rawt)) {
                xa_gtyp_raw_eval(nth(1, rawt), tmap, st0, cons(vec![4], kstk))
            } else {
                xa_gtyp_raw_cont(None, tmap, st0, kstk)
            }
        } else if (hs == "fn") {
            let args = tail(rawt);
            let alen = xa_list_len(args);
            if (((alen == 2) || (alen == 3)) && al_truthy(&(xa_proper_list_p(head(args))))) {
                let fps = head(args);
                let fret = nth(1, args);
                let feff = if (alen == 3) {
                    xa_gtyp_subst_eff(xa_parse_fn_type_eff(nth(2, args), None, None), tmap)
                } else {
                    None
                };
                if fps.is_none() {
                    xa_gtyp_raw_eval(fret, tmap, st0, cons(vec![2, None, feff], kstk))
                } else {
                    xa_gtyp_raw_eval(head(fps), tmap, st0, cons(vec![1, None, tail(fps), fret, feff], kstk))
                }
            } else {
                xa_gtyp_raw_cont("fn", tmap, st0, kstk)
            }
        } else if (hs == "values") {
            let args = tail(rawt);
            if args.is_none() {
                xa_gtyp_raw_cont(None, tmap, st0, kstk)
            } else if tail(args).is_none() {
                xa_gtyp_raw_eval(head(args), tmap, st0, kstk)
            } else {
                xa_gtyp_raw_eval(head(args), tmap, st0, cons(vec![3, None, tail(args)], kstk))
            }
        } else if ((hs == "struct") && pairp(tail(rawt)) && symbolp(nth(1, rawt))) {
            xa_gtyp_raw_cont(concat("struct:", string_downcase((nth(1, rawt)).to_string())), tmap, st0, kstk)
        } else {
            let args = tail(rawt);
            if args.is_none() {
                xa_gtyp_raw_cont(concat("struct:", hs), tmap, st0, kstk)
            } else {
                xa_gtyp_raw_eval(head(args), tmap, st0, cons(vec![0, hs, None, tail(args)], kstk))
            }
        }
    } else {
        xa_gtyp_raw_cont(None, tmap, st0, kstk)
    }
}

/// Continuation step of `xa-gtyp-raw-eval` assembling `("g" ...)`, `("fn" ...)`, `("values" ...)`, and `("?" ...)` terms.
pub fn xa_gtyp_raw_cont(val: Val, tmap: Val, st0: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(2, fr));
            let todo = nth(3, fr);
            if todo.is_none() {
                xa_gtyp_raw_cont(vec!["g", nth(1, fr), reverse(ndone)], tmap, st0, rem)
            } else {
                xa_gtyp_raw_eval(head(todo), tmap, st0, cons(vec![0, nth(1, fr), ndone, tail(todo)], rem))
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_raw_eval(nth(3, fr), tmap, st0, cons(vec![2, reverse(ndone), nth(4, fr)], rem))
            } else {
                xa_gtyp_raw_eval(head(todo), tmap, st0, cons(vec![1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem))
            }
        } else if (kind == 2) {
            xa_gtyp_raw_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), tmap, st0, rem)
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_raw_cont(vec!["values", reverse(ndone), true], tmap, st0, rem)
            } else {
                xa_gtyp_raw_eval(head(todo), tmap, st0, cons(vec![3, ndone, tail(todo)], rem))
            }
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_raw_cont(xa_gtyp_mk_or(reverse(ndone)), tmap, st0, rem)
            } else {
                xa_gtyp_raw_eval(head(todo), tmap, st0, cons(vec![5, ndone, tail(todo)], rem))
            }
        } else if (kind == 10) {
            xa_gtyp_raw_cont(xa_gtyp_mk_vn(nth(1, fr), val, nth(2, fr)), tmap, st0, rem)
        } else {
            xa_gtyp_raw_cont(xa_gtyp_mk_opt(val), tmap, st0, rem)
        }
    }
}

/// Builds a rigid skolem substitution map (`tp -> ("tp" tp)`) for checking a generic function's own body.
pub fn xa_gtyp_skolem_tmap(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        xa_gtyp_skolem_tmap(tail(tps), xa_avl_put(head(tps), vec!["tp", head(tps)], acc))
    }
}

/// Instantiates a list of raw surface type expressions under a type-parameter substitution map `tmap`.
pub fn xa_gtyp_raw_list(xs: Val, tmap: Val, st0: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_raw_list(tail(xs), tmap, st0, cons(xa_gtyp_raw_eval(head(xs), tmap, st0, None), acc))
    }
}

/// Zips formal generic type-parameter names with concrete type arguments into an AVL substitution map.
pub fn xa_gtyp_bind_tmap(tps: Val, targs: Val, tmap: Val) -> Val {
    if (tps.is_none() || targs.is_none()) {
        tmap
    } else {
        xa_gtyp_bind_tmap(tail(tps), tail(targs), xa_avl_put(head(tps), head(targs), tmap))
    }
}

/// Allocates fresh unification variables `("uv" id)` for every generic type parameter referenced in a signature.
pub fn xa_gtyp_fresh_tmap_loop(stk: Val, alltp: Val, tmap: Val, gid: Val) -> Val {
    if (alltp.is_none() || stk.is_none()) {
        cons(tmap, gid)
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let low = string_downcase(x.to_string());
            if ((!(xa_sb_has_p(low, alltp)).is_none()) && (xa_sb_has_p(low, tmap)).is_none()) {
                xa_gtyp_fresh_tmap_loop(rem, alltp, xa_avl_put(low, vec!["uv", gid], tmap), (gid + 1))
            } else {
                xa_gtyp_fresh_tmap_loop(rem, alltp, tmap, gid)
            }
        } else if pairp(x) {
            xa_gtyp_fresh_tmap_loop(cons(head(x), cons(tail(x), rem)), alltp, tmap, gid)
        } else {
            xa_gtyp_fresh_tmap_loop(rem, alltp, tmap, gid)
        }
    }
}

/// Marks type parameters absent from a variant's fields as bottom, so joins can use the other variant's payload type.
pub fn xa_gtyp_variant_bottom(params: Val, used: Val, tmap: Val) -> Val {
    if params.is_none() {
        tmap
    } else {
        xa_gtyp_variant_bottom(tail(params), used, if al_truthy(&(xa_sb_has_p(head(params), used))) {
            tmap
        } else {
            xa_avl_put(head(params), "__err__", tmap)
        })
    }
}

/// Refines a variant's return type without constraining any type parameter that its fields actually use.
pub fn xa_gtyp_variant_tmap(params: Val, fields: Val, tmap: Val) -> Val {
    xa_gtyp_variant_bottom(params, head(xa_gtyp_fresh_tmap_loop(vec![fields], xa_str_list_to_avl(params, None), None, 0)), tmap)
}

/// Allocates fresh unification variables for an explicit list of generic type-parameter names.
pub fn xa_gtyp_fresh_from_list(tps: Val, tmap: Val, gid: Val) -> Val {
    if tps.is_none() {
        cons(tmap, gid)
    } else {
        let tp = head(tps);
        if (xa_sb_has_p(tp, tmap)).is_none() {
            xa_gtyp_fresh_from_list(tail(tps), xa_avl_put(tp, vec!["uv", gid], tmap), (gid + 1))
        } else {
            xa_gtyp_fresh_from_list(tail(tps), tmap, gid)
        }
    }
}

/// Extracts the ordered list of allocated unification variables corresponding to a type's formal `tps`.
pub fn xa_gtyp_uvs_from_tmap(tps: Val, tmap: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        let hit = xa_avl_get(head(tps), tmap);
        xa_gtyp_uvs_from_tmap(tail(tps), tmap, cons((if hit.is_none() { None } else { tail(hit) }), acc))
    }
}

/// Substitution key of unification variable id `id`: the fixnum itself (hashed and compared without building a
/// string), else its printed form as before.
pub fn xa_gtyp_uv_key(id: Val) -> Val {
    if (numberp(id) && (!f64p(id))) {
        id
    } else {
        id.to_string()
    }
}

/// Follows unification-variable chains without a presence pair; a stored nil still means `any`.
pub fn xa_gtyp_deref(tp: Val, subst: Val) -> Val {
    if (al_truthy(&(subst)) && pairp(tp) && (head(tp) == "uv")) {
        let key = xa_gtyp_uv_key(nth(1, tp));
        let val = subst.get(key);
        if al_truthy(&(val)) {
            xa_gtyp_deref(val, subst)
        } else if subst.contains_key(key) {
            None
        } else {
            tp
        }
    } else {
        tp
    }
}

/// Size budget (term nodes) for one resolved/unified generic type: resolution copies shared sub-terms per occurrence,
/// so `(cons v v)` chains and nested generic calls (`(dup (dup ...))`) would otherwise grow exponentially.
pub fn xa_gtyp_size_lim() -> Val {
    4096
}

/// Rejects a generic type operation whose node count `n` passed the budget with a clean compile-time error.
pub fn xa_gtyp_size_chk(n: Val, lim: Val) -> Val {
    if (n > lim) {
        panic!("{}", "Type error: inferred type exceeds the type size budget");
    } else {
        true
    }
}

/// Module-wide generic inference work budget: 200000 charged type nodes in Tier-1 sandbox compiles (a typed program
/// plus the stdlib uses about 20000-60000), else unbounded (nil).
pub fn xa_gtyp_work_lim(mod_: Val) -> Val {
    if al_truthy(&(xa_cmod_sandbox_p(mod_))) {
        200000
    } else {
        None
    }
}

/// Counts the nodes of generic type terms (dereferencing bound unification variables), stopping once past `lim`.
pub fn xa_gtyp_size_n(stk: Val, subst: Val, n: Val, lim: Val) -> Val {
    if (stk.is_none() || (n > lim)) {
        n
    } else {
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m"))) {
            let s1 = xa_rev_prepend(nth(2, t0), rem);
            let lits = xa_nth_safe(3, t0);
            let s2 = (if pairp(lits) { xa_rev_prepend(lits, s1) } else { s1 });
            xa_gtyp_size_n(s2, subst, (n + 1), lim)
        } else if (pairp(t0) && (head(t0) == "h")) {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_size_n((if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }), subst, (n + 1), lim)
        } else if (pairp(t0) && (head(t0) == "values")) {
            xa_gtyp_size_n(xa_rev_prepend(nth(1, t0), rem), subst, (n + 1), lim)
        } else if al_truthy(&(xa_gtyp_or_p(t0))) {
            xa_gtyp_size_n(xa_rev_prepend(nth(1, t0), rem), subst, (n + 1), lim)
        } else if (pairp(t0) && (head(t0) == "?")) {
            xa_gtyp_size_n(cons(nth(1, t0), rem), subst, (n + 1), lim)
        } else if (pairp(t0) && (head(t0) == "fn")) {
            xa_gtyp_size_n(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst, (n + 1), lim)
        } else if (pairp(t0) && (head(t0) == "u")) {
            xa_gtyp_size_n(cons(nth(1, t0), cons(nth(2, t0), rem)), subst, (n + 1), lim)
        } else if al_truthy(&(xa_gtyp_vn_p(t0))) {
            xa_gtyp_size_n(cons(nth(2, t0), rem), subst, (n + 1), lim)
        } else if (pairp(t0) && (head(t0) == "poly")) {
            xa_gtyp_size_n(cons(nth(2, t0), rem), subst, (n + 1), lim)
        } else {
            xa_gtyp_size_n(rem, subst, (n + 1), lim)
        }
    }
}

/// Checker state slots: fn, funs, ft2, st0, mset, grtbl, isinf, skolem map, wlim, raw-signature index,
/// `" ?strict_tc"`, precomputed monomorphic signature index, pre-normalized `ft2` index, `" ?has-user-std"`, and `" ?has-struct-data"`.
pub fn xa_gtyp_make_state(fn_: Val, funs: Val, ft2: Val, st0: Val, mset: Val, grtbl: Val, isinf: Val, sktmap: Val, wlim: Val) -> Val {
    vec![
        fn_,
        funs,
        ft2,
        st0,
        mset,
        grtbl,
        isinf,
        sktmap,
        wlim,
        xa_sb_get_val(" ?gfn-index", st0),
        ((!st0.is_none()) && (!(xa_sb_get_val(" ?strict_tc", st0)).is_none())),
        xa_sb_get_val(" ?gfn-mono", st0),
        xa_sb_get_val(" ?ft2-norm", st0),
        ((!st0.is_none()) && (!(xa_sb_get_val(" ?has-user-std", st0)).is_none())),
        ((!st0.is_none()) && (!(xa_sb_get_val(" ?has-struct-data", st0)).is_none()))
    ]
}

/// Charges a sub-expression's type size (capped by `xa-gtyp-size-lim`) to the work clock kept in the fresh-id counter
/// of `dyn` (ids only stay monotone) whenever `state` carries a budget, failing once the clock passes it.
pub fn xa_gtyp_charge(val: Val, wlim: Val, dyn_: Val) -> Val {
    let w = (tail(dyn_) + xa_gtyp_size_n(vec![val], head(dyn_), 0, xa_gtyp_size_lim()));
    if (w > wlim) {
        panic!("{}", "Type error: type inference exceeds the sandbox work budget");
    } else {
        cons(head(dyn_), w)
    }
}

/// Explicit-stack deep substitution replacing all bound unification variables inside `"g"`, `"m"`, `"h"`,
/// `"values"`, `"?"`, `"fn"`, and `"u"` types; every visited node counts toward `xa-gtyp-size-lim`.
pub fn xa_gtyp_resolve_eval(tp: Val, subst: Val, kstk: Val) -> Val {
    if (kstk.is_none() && (!pairp(tp))) {
        tp
    } else {
        xa_gtyp_resolve_ev(tp, subst, kstk, 0)
    }
}

/// Worker of `xa-gtyp-resolve-eval` threading the visited-node count `n`.
pub fn xa_gtyp_resolve_ev(tp: Val, subst: Val, kstk: Val, n: Val) -> Val {
    let d = xa_gtyp_deref(tp, subst);
    let _c = xa_gtyp_size_chk(n, xa_gtyp_size_lim());
    if (pairp(d) && ((head(d) == "g") || (head(d) == "m")) && pairp(nth(2, d))) {
        let args = nth(2, d);
        let lits = xa_nth_safe(3, d);
        xa_gtyp_resolve_ev(head(args), subst, cons(vec![0, head(d), nth(1, d), None, tail(args), lits], kstk), (n + 1))
    } else if (pairp(d) && (head(d) == "h") && pairp(xa_nth_safe(2, d))) {
        let lits = nth(2, d);
        xa_gtyp_resolve_ev(head(lits), subst, cons(vec![8, nth(1, d), None, tail(lits)], kstk), (n + 1))
    } else if (pairp(d) && (head(d) == "values") && pairp(nth(1, d))) {
        let ts = nth(1, d);
        let expl = xa_nth_safe(2, d);
        xa_gtyp_resolve_ev(head(ts), subst, cons(vec![5, None, tail(ts), expl], kstk), (n + 1))
    } else if al_truthy(&(xa_gtyp_or_p(d))) {
        let ms = nth(1, d);
        xa_gtyp_resolve_ev(head(ms), subst, cons(vec![9, None, tail(ms)], kstk), (n + 1))
    } else if (pairp(d) && (head(d) == "?")) {
        xa_gtyp_resolve_ev(nth(1, d), subst, cons(vec![6, xa_nth_safe(2, d)], kstk), (n + 1))
    } else if (pairp(d) && (head(d) == "fn")) {
        let fps = nth(1, d);
        let fret = nth(2, d);
        let feff = xa_gtyp_fn_eff(d);
        if fps.is_none() {
            xa_gtyp_resolve_ev(fret, subst, cons(vec![2, None, feff], kstk), (n + 1))
        } else {
            xa_gtyp_resolve_ev(head(fps), subst, cons(vec![1, None, tail(fps), fret, feff], kstk), (n + 1))
        }
    } else if (pairp(d) && (head(d) == "u")) {
        xa_gtyp_resolve_ev(nth(1, d), subst, cons(vec![3, nth(2, d)], kstk), (n + 1))
    } else if al_truthy(&(xa_gtyp_vn_p(d))) {
        xa_gtyp_resolve_ev(nth(2, d), subst, cons(vec![10, nth(1, d), nth(3, d), xa_nth_safe(4, d)], kstk), (n + 1))
    } else {
        xa_gtyp_resolve_cont(d, subst, kstk, (n + 1))
    }
}

/// Continuation step of `xa-gtyp-resolve-eval` rebuilding resolved `"g"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms.
pub fn xa_gtyp_resolve_cont(val: Val, subst: Val, kstk: Val, n: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(3, fr));
            let todo = nth(4, fr);
            let lits = nth(5, fr);
            if todo.is_none() {
                let rargs = reverse(ndone);
                if pairp(lits) {
                    xa_gtyp_resolve_ev(head(lits), subst, cons(vec![7, nth(1, fr), nth(2, fr), rargs, None, tail(lits)], rem), n)
                } else if (!lits.is_none()) {
                    xa_gtyp_resolve_cont(vec![nth(1, fr), nth(2, fr), rargs, lits], subst, rem, n)
                } else {
                    xa_gtyp_resolve_cont(vec![nth(1, fr), nth(2, fr), rargs], subst, rem, n)
                }
            } else {
                xa_gtyp_resolve_ev(head(todo), subst, cons(vec![0, nth(1, fr), nth(2, fr), ndone, tail(todo), lits], rem), n)
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_resolve_ev(nth(3, fr), subst, cons(vec![2, reverse(ndone), nth(4, fr)], rem), n)
            } else {
                xa_gtyp_resolve_ev(head(todo), subst, cons(vec![1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), n)
            }
        } else if (kind == 2) {
            xa_gtyp_resolve_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), subst, rem, n)
        } else if (kind == 3) {
            xa_gtyp_resolve_ev(nth(1, fr), subst, cons(vec![4, val], rem), n)
        } else if (kind == 4) {
            xa_gtyp_resolve_cont(vec!["u", nth(1, fr), val], subst, rem, n)
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            let expl = nth(3, fr);
            if todo.is_none() {
                xa_gtyp_resolve_cont(if al_truthy(&(expl)) {
                    vec!["values", reverse(ndone), true]
                } else {
                    vec!["values", reverse(ndone)]
                }, subst, rem, n)
            } else {
                xa_gtyp_resolve_ev(head(todo), subst, cons(vec![5, ndone, tail(todo), expl], rem), n)
            }
        } else if (kind == 6) {
            xa_gtyp_resolve_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), subst, rem, n)
        } else if (kind == 7) {
            let ndone = cons(val, nth(4, fr));
            let todo = nth(5, fr);
            if todo.is_none() {
                xa_gtyp_resolve_cont(vec![nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)], subst, rem, n)
            } else {
                xa_gtyp_resolve_ev(head(todo), subst, cons(vec![7, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo)], rem), n)
            }
        } else if (kind == 9) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_resolve_cont(xa_gtyp_mk_or(reverse(ndone)), subst, rem, n)
            } else {
                xa_gtyp_resolve_ev(head(todo), subst, cons(vec![9, ndone, tail(todo)], rem), n)
            }
        } else if (kind == 10) {
            xa_gtyp_resolve_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), subst, rem, n)
        } else {
            let ndone = cons(val, nth(2, fr));
            let todo = nth(3, fr);
            if todo.is_none() {
                xa_gtyp_resolve_cont(vec!["h", nth(1, fr), reverse(ndone)], subst, rem, n)
            } else {
                xa_gtyp_resolve_ev(head(todo), subst, cons(vec![8, nth(1, fr), ndone, tail(todo)], rem), n)
            }
        }
    }
}

/// Deeply resolves every type term in a list under `subst`.
pub fn xa_gtyp_resolve_list(xs: Val, subst: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_resolve_list(tail(xs), subst, cons(xa_gtyp_resolve_eval(head(xs), subst, None), acc))
    }
}

/// Explicit-stack pretty-printer formatting a generic/unifier/function/nullable/values/union type for diagnostics (bounded at 256 visited nodes).
pub fn xa_gtyp_fmt_eval(tp: Val, subst: Val, kstk: Val) -> Val {
    xa_gtyp_fmt_eval_n(tp, subst, kstk, 0)
}

/// Worker of `xa-gtyp-fmt-eval` threading visited-node budget `n`, truncating huge DAGs to `"..."` once `n > 256`.
pub fn xa_gtyp_fmt_eval_n(tp: Val, subst: Val, kstk: Val, n: Val) -> Val {
    if (n > 256) {
        xa_gtyp_fmt_cont_n("...", subst, kstk, n)
    } else {
        let d = xa_gtyp_deref(tp, subst);
        let n1 = al_wrap((n + 1));
        if d.is_none() {
            xa_gtyp_fmt_cont_n("any", subst, kstk, n1)
        } else if (d == "__het__") {
            xa_gtyp_fmt_cont_n("mixed", subst, kstk, n1)
        } else if (d == "__err__") {
            xa_gtyp_fmt_cont_n("?", subst, kstk, n1)
        } else if stringp(d) {
            xa_gtyp_fmt_cont_n(d, subst, kstk, n1)
        } else if (pairp(d) && (head(d) == "uv")) {
            xa_gtyp_fmt_cont_n("?", subst, kstk, n1)
        } else if (pairp(d) && (head(d) == "tp")) {
            xa_gtyp_fmt_cont_n(nth(1, d), subst, kstk, n1)
        } else if (pairp(d) && (head(d) == "h")) {
            xa_gtyp_fmt_cont_n(concat(nth(1, d), " (heterogeneous)"), subst, kstk, n1)
        } else if (pairp(d) && (head(d) == "values")) {
            let ts = nth(1, d);
            if pairp(ts) {
                xa_gtyp_fmt_eval_n(head(ts), subst, cons(vec![0, "values", "", tail(ts)], kstk), n1)
            } else {
                xa_gtyp_fmt_cont_n("(values)", subst, kstk, n1)
            }
        } else if al_truthy(&(xa_gtyp_or_p(d))) {
            let ms = nth(1, d);
            xa_gtyp_fmt_eval_n(head(ms), subst, cons(vec![0, "or", "", tail(ms)], kstk), n1)
        } else if (pairp(d) && (head(d) == "?")) {
            xa_gtyp_fmt_eval_n(nth(1, d), subst, cons(vec![5], kstk), n1)
        } else if (pairp(d) &&
            (head(d) == "g") &&
            (nth(1, d) == "vec") &&
            pairp(nth(2, d)) &&
            (xa_gtyp_deref(head(nth(2, d)), subst)).is_none() &&
            (!(xa_nth_safe(3, d)).is_none())) {
            xa_gtyp_fmt_cont_n("vec", subst, kstk, n1)
        } else if (pairp(d) && ((head(d) == "g") || (head(d) == "m")) && pairp(nth(2, d))) {
            let args = nth(2, d);
            xa_gtyp_fmt_eval_n(head(args), subst, cons(vec![0, nth(1, d), "", tail(args)], kstk), n1)
        } else if (pairp(d) && (head(d) == "fn")) {
            let fps = nth(1, d);
            let fret = nth(2, d);
            let feff = xa_gtyp_fn_eff(d);
            if fps.is_none() {
                xa_gtyp_fmt_eval_n(fret, subst, cons(vec![2, "", feff], kstk), n1)
            } else {
                xa_gtyp_fmt_eval_n(head(fps), subst, cons(vec![1, "", tail(fps), fret, feff], kstk), n1)
            }
        } else if (pairp(d) && (head(d) == "u")) {
            xa_gtyp_fmt_eval_n(nth(1, d), subst, cons(vec![3, nth(2, d)], kstk), n1)
        } else if (pairp(d) && (head(d) == "eff")) {
            xa_gtyp_fmt_cont_n(xa_gtyp_fmt_eff(d), subst, kstk, n1)
        } else if al_truthy(&(xa_gtyp_vn_p(d))) {
            if (nth(1, d) == "vec") {
                xa_gtyp_fmt_eval_n(nth(2, d), subst, cons(vec![6, "vec", (nth(3, d)).to_string()], kstk), n1)
            } else {
                xa_gtyp_fmt_cont_n(concat("(", concat(nth(1, d), concat(" ", concat((nth(3, d)).to_string(), ")")))), subst, kstk, n1)
            }
        } else {
            xa_gtyp_fmt_cont_n("any", subst, kstk, n1)
        }
    }
}

/// Continuation step of `xa-gtyp-fmt-eval-n` formatting `(Name Arg1 Arg2)`, `(? T)`, `(fn (A B) R [eff])`, and `(union A B)`.
pub fn xa_gtyp_fmt_cont_n(val: Val, subst: Val, kstk: Val, n: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (n > 256) {
            xa_gtyp_fmt_cont_n("...", subst, rem, n)
        } else if (kind == 0) {
            let nacc = concat(nth(2, fr), concat(" ", val));
            let todo = nth(3, fr);
            if todo.is_none() {
                xa_gtyp_fmt_cont_n(concat("(", concat(nth(1, fr), concat(nacc, ")"))), subst, rem, n)
            } else {
                xa_gtyp_fmt_eval_n(head(todo), subst, cons(vec![0, nth(1, fr), nacc, tail(todo)], rem), n)
            }
        } else if (kind == 1) {
            let cur = nth(1, fr);
            let nacc = (if (cur.len() == 0) { val } else { concat(cur, concat(" ", val)) });
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_fmt_eval_n(nth(3, fr), subst, cons(vec![2, nacc, nth(4, fr)], rem), n)
            } else {
                xa_gtyp_fmt_eval_n(head(todo), subst, cons(vec![1, nacc, tail(todo), nth(3, fr), nth(4, fr)], rem), n)
            }
        } else if (kind == 2) {
            let feff = nth(2, fr);
            if (feff.is_none() || ((nth(1, feff) == 0) && (nth(2, feff)).is_none())) {
                xa_gtyp_fmt_cont_n(concat("(fn (", concat(nth(1, fr), concat(") ", concat(val, ")")))), subst, rem, n)
            } else {
                xa_gtyp_fmt_cont_n(concat("(fn (", concat(nth(1, fr), concat(") ", concat(val, concat(" ", concat(xa_gtyp_fmt_eff(feff), ")")))))), subst, rem, n)
            }
        } else if (kind == 3) {
            xa_gtyp_fmt_eval_n(nth(1, fr), subst, cons(vec![4, val], rem), n)
        } else if (kind == 4) {
            xa_gtyp_fmt_cont_n(concat("(union ", concat(nth(1, fr), concat(" ", concat(val, ")")))), subst, rem, n)
        } else if (kind == 6) {
            xa_gtyp_fmt_cont_n(concat("(", concat(nth(1, fr), concat(" ", concat(val, concat(" ", concat(nth(2, fr), ")")))))), subst, rem, n)
        } else {
            xa_gtyp_fmt_cont_n(concat("(? ", concat(val, ")")), subst, rem, n)
        }
    }
}

/// Explicit-stack occurs check preventing cyclic/infinite unification bindings (bounded by 4x `xa-gtyp-size-lim` nodes).
pub fn xa_gtyp_occurs_p(uid: Val, stk: Val, subst: Val) -> Val {
    xa_gtyp_occurs_n(uid, stk, subst, 0)
}

/// Worker of `xa-gtyp-occurs-p` threading the visited-node count `n`.
pub fn xa_gtyp_occurs_n(uid: Val, stk: Val, subst: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        let n1 = (n + 1);
        let _c = xa_gtyp_size_chk(n1, (4 * xa_gtyp_size_lim()));
        if (pairp(t0) && (head(t0) == "uv")) {
            if (nth(1, t0) == uid) {
                true
            } else {
                xa_gtyp_occurs_n(uid, rem, subst, n1)
            }
        } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m"))) {
            let s1 = xa_rev_prepend(nth(2, t0), rem);
            let lits = xa_nth_safe(3, t0);
            let s2 = (if pairp(lits) { xa_rev_prepend(lits, s1) } else { s1 });
            xa_gtyp_occurs_n(uid, s2, subst, n1)
        } else if (pairp(t0) && (head(t0) == "h")) {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_occurs_n(uid, (if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }), subst, n1)
        } else if (pairp(t0) && (head(t0) == "values")) {
            xa_gtyp_occurs_n(uid, xa_rev_prepend(nth(1, t0), rem), subst, n1)
        } else if al_truthy(&(xa_gtyp_or_p(t0))) {
            xa_gtyp_occurs_n(uid, xa_rev_prepend(nth(1, t0), rem), subst, n1)
        } else if (pairp(t0) && (head(t0) == "?")) {
            xa_gtyp_occurs_n(uid, cons(nth(1, t0), rem), subst, n1)
        } else if (pairp(t0) && (head(t0) == "fn")) {
            xa_gtyp_occurs_n(uid, cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst, n1)
        } else if (pairp(t0) && (head(t0) == "u")) {
            xa_gtyp_occurs_n(uid, cons(nth(1, t0), cons(nth(2, t0), rem)), subst, n1)
        } else if al_truthy(&(xa_gtyp_vn_p(t0))) {
            xa_gtyp_occurs_n(uid, cons(nth(2, t0), rem), subst, n1)
        } else {
            xa_gtyp_occurs_n(uid, rem, subst, n1)
        }
    }
}

/// Zips two parallel type-argument lists onto the unification constraint stack.
pub fn xa_gtyp_push_pairs<A, B>(xs: Vec<A>, ys: Vec<B>, stk: XaCompAnaPairList<A, B>) -> XaCompAnaPairList<A, B> {
    if (xs.is_none() || ys.is_none()) {
        stk
    } else {
        xa_gtyp_push_pairs(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), stk))
    }
}

/// Tests gradual compatibility between a parameterized container `("g"|"m" ctor args)` and a bare
/// container base name (`vec`, `list`/`pair`, `map`, `pvec`, `future`, `tuple`).
pub fn xa_gtyp_gradual_compat_p(g: Val, s: String) -> bool {
    let c = nth(1, g);
    if (c == "vec") {
        (s == "vec")
    } else if (c == "tuple") {
        (s == "vec")
    } else if (c == "list") {
        ((s == "list") || (s == "pair"))
    } else if (c == "map") {
        (s == "map")
    } else if (c == "pair") {
        ((s == "pair") || (s == "list"))
    } else if (c == "pvec") {
        (s == "pvec")
    } else if (c == "future") {
        (s == "future")
    } else if (c == "pid") {
        (s == "pid")
    } else {
        None
    }
}

/// Tests gradual compatibility between a statically heterogeneous container `("h" ctor)` and a bare
/// container base string (allowing `"pair"` for `"list"`).
pub fn xa_gtyp_het_compat_str_p(h: Val, s: String) -> bool {
    let c = nth(1, h);
    ((c == s) || ((c == "list") && (s == "pair")))
}

/// Tests whether a statically heterogeneous container `("h" ctor)` may unify with a parameterized type
/// `("g" ctor args)`, permitting only unconstrained `any` (`nil`) element slots.
pub fn xa_gtyp_het_compat_g_p(h: Val, g: Val, subst: Val) -> Val {
    let hc = nth(1, h);
    let gc = nth(1, g);
    let gargs = nth(2, g);
    if ((hc == gc) && (xa_list_len(gargs) == 1)) {
        (xa_gtyp_deref(head(gargs), subst)).is_none()
    } else if ((hc == "list") && (gc == "pair") && (xa_list_len(gargs) == 2)) {
        (
            (xa_gtyp_deref(nth(0, gargs), subst)).is_none() &&
            (xa_gtyp_deref(nth(1, gargs), subst)).is_none()
        )
    } else {
        None
    }
}

/// Type of a heterogeneous `(list ...)` literal: `("h" "list" ds)` records its distinct element types `ds` so
/// the literal can still flow into a closed-union element type such as `(list (or i64 str))`. It stays the
/// element-less `("h" "list")` past `xa-gtyp-or-lim` distinct types or when an element type is not closed
/// (`xa-gtyp-het-closed-p`), so `ds` never holds a variable, skolem or function type that the instantiation,
/// generalization, erasure and effect-binding walkers would have to rewrite.
pub fn xa_gtyp_mk_het_list(ts: Val, subst: Val) -> Val {
    let ds = xa_gtyp_het_distinct(ts, subst, None, 0);
    if ds.is_none() {
        vec!["h", "list"]
    } else {
        vec!["h", "list", ds]
    }
}

/// Collects the distinct (`equal`) dereferenced element types of a heterogeneous list literal, or `nil` once
/// more than `xa-gtyp-or-lim` of them turn up or one of them is not closed.
pub fn xa_gtyp_het_distinct(ts: Val, subst: Val, acc: Val, n: Val) -> Val {
    if ts.is_none() {
        reverse(acc)
    } else {
        let d = xa_gtyp_deref(head(ts), subst);
        if al_truthy(&(xa_gtyp_or_member_p(d, acc))) {
            xa_gtyp_het_distinct(tail(ts), subst, acc, n)
        } else if (n >= xa_gtyp_or_lim()) {
            None
        } else if (xa_gtyp_het_closed_p(vec![d], subst, 0)).is_none() {
            None
        } else {
            xa_gtyp_het_distinct(tail(ts), subst, cons(d, acc), (n + 1))
        }
    }
}

/// Explicit-stack test that a type term is closed and first-order within a 64-node budget: no gradual `any`,
/// unbound unification variable, rigid skolem, generalized binding or function type (whose effects an
/// effect-polymorphic callee would have to bind) at any depth. Bound variables are followed through `subst`.
pub fn xa_gtyp_het_closed_p(stk: Val, subst: Val, n: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (n > 64) {
            None
        } else if t0.is_none() {
            None
        } else if stringp(t0) {
            if ((t0 == "fn") || (t0 == "__het__")) {
                None
            } else {
                xa_gtyp_het_closed_p(rem, subst, (n + 1))
            }
        } else if pairp(t0).is_none() {
            None
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let s1 = xa_rev_prepend(nth(2, t0), rem);
            let lits = xa_nth_safe(3, t0);
            xa_gtyp_het_closed_p((if pairp(lits) { xa_rev_prepend(lits, s1) } else { s1 }), subst, (n + 1))
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_het_closed_p((if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }), subst, (n + 1))
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_het_closed_p(xa_rev_prepend(nth(1, t0), rem), subst, (n + 1))
        } else if (head(t0) == "?") {
            xa_gtyp_het_closed_p(cons(nth(1, t0), rem), subst, (n + 1))
        } else if (head(t0) == "u") {
            xa_gtyp_het_closed_p(cons(nth(1, t0), cons(nth(2, t0), rem)), subst, (n + 1))
        } else {
            None
        }
    }
}

/// True when a heterogeneous list type records its element types. Only a literal (`xa-gtyp-mk-het-list`) or a
/// branch join of two literals records them; a type-variable binding or a container-literal element join
/// strips them (`xa-gtyp-strip-vec-tp`), so a recorded list always covers every element the value can hold.
pub fn xa_gtyp_het_list_elems_p(h: Val) -> Val {
    ((nth(1, h) == "list") && pairp(xa_nth_safe(2, h)))
}

/// Tests whether a dereferenced element type is a closed union or a nullable closed union.
pub fn xa_gtyp_or_elem_type_p(d: Val, subst: Val) -> Val {
    al_or(
        xa_gtyp_or_p(d),
        || if pairp(d) {
            (if (head(d) == "?") { xa_gtyp_or_p(xa_gtyp_deref(nth(1, d), subst)) } else { None })
        } else {
            None
        }
    )
}

/// True when a heterogeneous list literal type meets `(list E)` with a closed-union element `E`: the unifier
/// then checks every recorded element type against `E` on its own (`(list 1 "a")` into `(list (or i64 str))`).
pub fn xa_gtyp_het_or_elem_p(h: Val, g: Val, subst: Val) -> Val {
    if al_truthy(&(xa_gtyp_het_list_elems_p(h))) {
        if (nth(1, g) == "list") {
            if (xa_list_len(nth(2, g)) == 1) {
                xa_gtyp_or_elem_type_p(xa_gtyp_deref(head(nth(2, g)), subst), subst)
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

/// Branch join of two heterogeneous list types: the result records the element types of both sides, or none
/// when either side records none.
pub fn xa_gtyp_het_list_join(h1: Val, h2: Val, subst: Val) -> Val {
    if (al_truthy(&(xa_gtyp_het_list_elems_p(h1))) && al_truthy(&(xa_gtyp_het_list_elems_p(h2)))) {
        xa_gtyp_mk_het_list(xa_append_fast(nth(2, h1), nth(2, h2)), subst)
    } else {
        vec!["h", "list"]
    }
}

/// Element types a heterogeneous literal type `("h" ctor elems)` carries (one per literal slot or distinct closed
/// set from `xa-gtyp-mk-het-list`), or `nil` when it carries none (an `append` result or non-closed element).
pub fn xa_gtyp_het_elems(h: Val) -> Val {
    let es = xa_nth_safe(2, h);
    if pairp(es) {
        es
    } else {
        None
    }
}

/// Tests whether every rigid effect variable string in `evs1` appears in `evs2`.
pub fn xa_gtyp_evars_subset_p(evs1: Val, evs2: Val) -> Val {
    if evs1.is_none() {
        true
    } else if pairp(head(evs1)) {
        xa_gtyp_evars_subset_p(tail(evs1), evs2)
    } else if al_truthy(&(xa_str_in_list_p(head(evs1), evs2))) {
        xa_gtyp_evars_subset_p(tail(evs1), evs2)
    } else {
        None
    }
}

/// Tests whether an effect variable list contains an instantiated call-site effect unification variable `("euv" ...)`.
pub fn xa_gtyp_evars_has_euv_p(evs: Val) -> Val {
    if evs.is_none() {
        None
    } else if (pairp(head(evs)) && (head(head(evs)) == "euv")) {
        true
    } else {
        xa_gtyp_evars_has_euv_p(tail(evs))
    }
}

/// Sub-effecting check: returns `t` when actual effect `eff1` is permitted by expected effect `eff2`
/// (an unconstrained `nil` actual effect cannot satisfy an explicit monomorphic effect bound).
pub fn xa_gtyp_eff_sub_p(eff1: Val, eff2: Val) -> Val {
    if eff2.is_none() {
        true
    } else if al_truthy(&(xa_gtyp_evars_has_euv_p(nth(2, eff2)))) {
        true
    } else if eff1.is_none() {
        None
    } else {
        if ((nth(1, eff1) & nth(1, eff2)) == nth(1, eff1)) {
            xa_gtyp_evars_subset_p(nth(2, eff1), nth(2, eff2))
        } else {
            None
        }
    }
}

/// True when an effect record pins a DEFINITE effect (a capability set, `!pure` or a rigid effect variable) rather
/// than `!dyn`, which already admits every effect, or an instantiated call-site placeholder still to be bound.
pub fn xa_gtyp_eff_definite_p(ef: Val) -> Val {
    (
        pairp(ef) &&
        (
            (head(ef) == "eff") &&
            (((nth(1, ef) & 256) == 0) && (xa_gtyp_evars_has_euv_p(nth(2, ef))).is_none())
        )
    )
}

/// True when type `t0` (bound unification variables followed through `subst`) makes a definite effect claim in a
/// POSITIVE position: a nominal effect argument (`(Router !pure)`) or a function type's effect (`(fn (i64) i64 !e)`)
/// that is `xa-gtyp-eff-definite-p`, wherever the holder reads a value of the type (the type itself, a function's
/// effect and result, a container's elements) or receives one back through a callback (a parameter of a parameter).
/// A user nominal whose declared fields make such a claim (`xa-gtyp-nom-claim-p`) and a type parameter a generic
/// re-check marks (`xa-gtyp-tp-marked-p`) claim too. A function's own parameters are negative: they only constrain
/// what the holder passes in. Effects are erased at runtime, so no value of unknown type may be cast to such a type:
/// a `(Router !pure)` forged from `any` would let an effect-tracked call through it run its real effect uncharged.
pub fn xa_gtyp_eff_claim_p(stk: Val, subst: Val, n: Val) -> Val {
    xa_gtyp_eff_claim_pol_p(xa_gtyp_claim_push_pol(stk, true, None), subst, n)
}

/// Pushes each type of `xs` onto worklist `rem` as a `(type . positive-p)` item of polarity `pol`.
pub fn xa_gtyp_claim_push_pol(xs: Val, pol: Val, rem: Val) -> Val {
    if pairp(xs).is_none() {
        rem
    } else {
        xa_gtyp_claim_push_pol(tail(xs), pol, cons(cons(head(xs), pol), rem))
    }
}

/// Pushes each type argument of a `("g"/"m" name args)` term onto `xa-gtyp-eff-claim-pol-p`'s worklist using
/// that parameter's computed variance (`'strict` pushes both polarities, `'contra` flips `pos`).
pub fn xa_gtyp_claim_push_g(name: Val, args: Val, pos: Val, idx: Val, subst: Val, rem: Val) -> Val {
    if pairp(args).is_none() {
        rem
    } else {
        let m = xa_gtyp_inv_mode_at(name, xa_gtyp_inv_mode(name), idx, subst);
        let a = head(args);
        let rem1 = (if al_eq(m, sym("strict")) { cons(cons(a, true), cons(cons(a, None), rem)) } else { (if al_eq(m, sym("contra")) { cons(cons(a, (!al_truthy(&(pos)))), rem) } else { cons(cons(a, pos), rem) }) });
        xa_gtyp_claim_push_g(name, tail(args), pos, (idx + 1), subst, rem1)
    }
}

/// Worker of `xa-gtyp-eff-claim-p` over `(type . positive-p)` items; a function type's parameters flip polarity,
/// and parameterized containers/nominals apply each argument position's computed variance (`xa-gtyp-claim-push-g`).
pub fn xa_gtyp_eff_claim_pol_p(stk: Val, subst: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let it = head(stk);
        let t0 = xa_gtyp_deref(head(it), subst);
        let pos = tail(it);
        let rem = tail(stk);
        if (n > (4 * xa_gtyp_size_lim())) {
            true
        } else if pairp(t0).is_none() {
            if (al_truthy(&(pos)) && stringp(t0) && al_truthy(&(xa_gtyp_nom_claim_p(t0, subst)))) {
                true
            } else {
                xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))
            }
        } else if (head(t0) == "eff") {
            if (al_truthy(&(pos)) && al_truthy(&(xa_gtyp_eff_definite_p(t0)))) {
                true
            } else {
                xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))
            }
        } else if (head(t0) == "fn") {
            if (al_truthy(&(pos)) && al_truthy(&(xa_gtyp_eff_definite_p(xa_gtyp_fn_eff(t0))))) {
                true
            } else {
                xa_gtyp_eff_claim_pol_p(cons(cons(nth(2, t0), pos), xa_gtyp_claim_push_pol(nth(1, t0), (!al_truthy(&(pos))), rem)), subst, (n + 1))
            }
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            if (al_truthy(&(pos)) && al_truthy(&(xa_gtyp_nom_claim_p(t0, subst)))) {
                true
            } else {
                let lits = xa_nth_safe(3, t0);
                xa_gtyp_eff_claim_pol_p(xa_gtyp_claim_push_g(nth(1, t0), nth(2, t0), pos, 0, subst, (if pairp(lits) { xa_gtyp_claim_push_pol(lits, pos, rem) } else { rem })), subst, (n + 1))
            }
        } else if (head(t0) == "tp") {
            if (al_truthy(&(pos)) && al_truthy(&(xa_gtyp_tp_marked_p(nth(1, t0), subst)))) {
                true
            } else {
                xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))
            }
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_eff_claim_pol_p((if pairp(lits) { xa_gtyp_claim_push_pol(lits, pos, rem) } else { rem }), subst, (n + 1))
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_eff_claim_pol_p(xa_gtyp_claim_push_pol(nth(1, t0), pos, rem), subst, (n + 1))
        } else if (head(t0) == "?") {
            xa_gtyp_eff_claim_pol_p(cons(cons(nth(1, t0), pos), rem), subst, (n + 1))
        } else if (head(t0) == "u") {
            xa_gtyp_eff_claim_pol_p(cons(cons(nth(1, t0), pos), cons(cons(nth(2, t0), pos), rem)), subst, (n + 1))
        } else if (head(t0) == "vn") {
            xa_gtyp_eff_claim_pol_p(cons(cons(nth(2, t0), pos), rem), subst, (n + 1))
        } else {
            xa_gtyp_eff_claim_pol_p(rem, subst, (n + 1))
        }
    }
}

/// True when an unknown actual (`any`, or the bare `fn` / container name standing for every instance) may NOT be
/// cast to expected type `t2` because `t2` makes a definite effect claim (`xa-gtyp-eff-claim-p`).
pub fn xa_gtyp_eff_cast_bad_p(t2: Val, subst: Val) -> Val {
    if (!t2.is_none()) {
        (if (!(t2 == "__err__")) { xa_gtyp_claim_bot_p(vec![t2], subst) } else { None })
    } else {
        None
    }
}

/// True when a type in `ts` makes a definite effect claim (`xa-gtyp-eff-claim-p`) or holds a bottom slot `"__err__"` in
/// a POSITIVE position (bound unification variables followed): a bottom slot claims its values never exist, which no
/// unknown or wider value satisfies, so every guard keeping a claiming type against `any` must keep bottom out too.
pub fn xa_gtyp_claim_bot_p(ts: Val, subst: Val) -> Val {
    al_or(
        xa_gtyp_eff_claim_p(ts, subst, 0),
        || xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_pol(ts, true, None), subst, 0, None)
    )
}

/// Worker of `xa-gtyp-claim-bot-p` over `(type . positive-p)` items (a function type's parameters flip polarity, the
/// top-level bottom of an item counts only below the root), true on a positive `"__err__"` below the root.
pub fn xa_gtyp_bot_pos_loop(stk: Val, subst: Val, n: Val, seen: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let it = head(stk);
        let raw = head(it);
        let pos = tail(it);
        let mk = if (pairp(raw) && (head(raw) == "uv") && pairp(tail(raw))) {
            concat((xa_gtyp_uv_key(nth(1, raw))).to_string(), (if al_truthy(&(pos)) { "+" } else { "-" }))
        } else {
            None
        };
        let t0 = if ((!mk.is_none()) && (!(xa_sb_has_p(mk, seen)).is_none())) {
            None
        } else {
            xa_gtyp_deref(raw, subst)
        };
        let seen_2 = (if mk.is_none() { seen } else { xa_avl_put(mk, true, seen) });
        let rem = tail(stk);
        if (n > (4 * xa_gtyp_size_lim())) {
            true
        } else if pairp(t0).is_none() {
            if (al_truthy(&(pos)) && (t0 == "__err__") && (n > 0)) {
                true
            } else {
                xa_gtyp_bot_pos_loop(rem, subst, (n + 1), seen_2)
            }
        } else if (head(t0) == "fn") {
            xa_gtyp_bot_pos_loop(cons(cons(nth(2, t0), pos), xa_gtyp_claim_push_pol(nth(1, t0), (!al_truthy(&(pos))), rem)), subst, (n + 1), seen_2)
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let lits = xa_nth_safe(3, t0);
            xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_g(nth(1, t0), nth(2, t0), pos, 0, subst, (if pairp(lits) { xa_gtyp_claim_push_pol(lits, pos, rem) } else { rem })), subst, (n + 1), seen_2)
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_bot_pos_loop((if pairp(lits) { xa_gtyp_claim_push_pol(lits, pos, rem) } else { rem }), subst, (n + 1), seen_2)
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_bot_pos_loop(xa_gtyp_claim_push_pol(nth(1, t0), pos, rem), subst, (n + 1), seen_2)
        } else if (head(t0) == "?") {
            xa_gtyp_bot_pos_loop(cons(cons(nth(1, t0), pos), rem), subst, (n + 1), seen_2)
        } else if (head(t0) == "u") {
            xa_gtyp_bot_pos_loop(cons(cons(nth(1, t0), pos), cons(cons(nth(2, t0), pos), rem)), subst, (n + 1), seen_2)
        } else if (head(t0) == "vn") {
            xa_gtyp_bot_pos_loop(cons(cons(nth(2, t0), pos), rem), subst, (n + 1), seen_2)
        } else {
            xa_gtyp_bot_pos_loop(rem, subst, (n + 1), seen_2)
        }
    }
}

/// True when unification variable key `key` is RIGID in `subst`: its binding was fixed by a receiver (it flowed into a
/// type holding bottom), so its bottom slots must stay empty and are never refilled.
pub fn xa_gtyp_rigid_key_p(key: Val, subst: Val) -> Val {
    let rs = subst.get(" ?rigid");
    ((!rs.is_none()) && (!(xa_sb_has_p(key, rs)).is_none()))
}

/// `subst` with unification variable key `key` marked rigid (`xa-gtyp-rigid-key-p`).
pub fn xa_gtyp_rigid_mark(key: Val, subst: Val) -> Val {
    xa_avl_put(" ?rigid", xa_avl_put(key, true, subst.get(" ?rigid")), subst)
}

/// The binding key of the chain end of the raw term `r` when `r` is a bound, non-rigid unification variable whose binding
/// holds bottom (`xa-gtyp-has-bot-p`), else nil: such a FLEXIBLE binding only ever took values in, so a further value
/// refills its bottom slots (`xa-gtyp-bot-fill`).
pub fn xa_gtyp_flex_bot_key(r: Val, subst: Val) -> Val {
    if (pairp(r) &&
        (head(r) == "uv") &&
        pairp(tail(r)) &&
        (!(subst.get(xa_gtyp_uv_key(nth(1, r)))).is_none())) {
        let key = xa_gtyp_uv_key(nth(1, xa_gtyp_uv_chain_end(r, subst)));
        if ((xa_gtyp_rigid_key_p(key, subst)).is_none() &&
            al_truthy(&(xa_gtyp_has_bot_p(subst.get(key), subst)))) {
            key
        } else {
            None
        }
    } else {
        None
    }
}

/// True when an invariant or contravariant argument of `("g"/"m" name args)` claims in either polarity, so a branch join or bare `let` annotation must keep that contract.
pub fn xa_gtyp_eff_erase_args_bad_p(name: Val, mode: Val, args: Val, idx: Val, subst: Val) -> Val {
    if pairp(args).is_none() {
        None
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        if ((al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) &&
            al_truthy(&(xa_gtyp_eff_claim_either_p(head(args), subst)))) {
            true
        } else {
            xa_gtyp_eff_erase_args_bad_p(name, mode, tail(args), (idx + 1), subst)
        }
    }
}

/// Wrapper testing whether collapsing `t1` (`("g"/"m" name args)`) to a bare type string discards an invariant or
/// contravariant definite effect claim.
pub fn xa_gtyp_eff_erase_bad_p(t1: Val, subst: Val) -> Val {
    if pairp(t1) {
        if ((head(t1) == "g") || (head(t1) == "m")) {
            xa_gtyp_eff_erase_args_bad_p(nth(1, t1), xa_gtyp_inv_mode(nth(1, t1)), nth(2, t1), 0, subst)
        } else {
            None
        }
    } else {
        None
    }
}

/// Binds every unbound unification variable inside expected type `t2` to `any` when an unknown actual meets it,
/// as when `(g x)` passes an `any` to the open parameter of `(lambda (y) y)`, or `(pick x r)` of
/// `(def (pick A) ((xs (list A)) (d A)) -> A ...)` an `any` or bare-`list` `x`. A variable that absorbed an unknown
/// value is `any` from then on, exactly as one meeting a heterogeneous slot is: binding it later to `(Router !pure)`
/// (here through `d`) would let every value it types, the unknown one included, pass for a pure router. A variable
/// already bound is left alone, except that a flexible binding holding bottom (`xa-gtyp-flex-bot-key`) has its bottom
/// slots refilled with `any`: `(pick (None) x)` with an unknown `x` is an `(Opt any)`, never an `(Opt __err__)`.
pub fn xa_gtyp_absorb_unk_deep(t2: Val, subst: Val) -> Val {
    xa_gtyp_absorb_deep_loop(vec![t2], subst, 0)
}

/// Worker of `xa-gtyp-absorb-unk-deep` over a worklist of type terms (bounded by 4x `xa-gtyp-size-lim` nodes).
pub fn xa_gtyp_absorb_deep_loop(stk: Val, subst: Val, n: Val) -> Val {
    if stk.is_none() {
        subst
    } else {
        let _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()));
        let fk = xa_gtyp_flex_bot_key(head(stk), subst);
        let subst_2 = if fk.is_none() {
            subst
        } else {
            xa_avl_put(
                fk,
                xa_gtyp_resolve_eval(xa_gtyp_bot_fill(None, subst.get(fk), subst), subst, None),
                subst
            )
        };
        let t0 = xa_gtyp_deref(head(stk), subst_2);
        let rem = tail(stk);
        if pairp(t0).is_none() {
            xa_gtyp_absorb_deep_loop(rem, subst_2, (n + 1))
        } else if (head(t0) == "uv") {
            xa_gtyp_absorb_deep_loop(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t0)), None, subst_2), (n + 1))
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let lits = xa_nth_safe(3, t0);
            xa_gtyp_absorb_deep_loop(xa_rev_prepend(nth(2, t0), (if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem })), subst_2, (n + 1))
        } else if (head(t0) == "fn") {
            xa_gtyp_absorb_deep_loop(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst_2, (n + 1))
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_absorb_deep_loop((if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }), subst_2, (n + 1))
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_absorb_deep_loop(xa_rev_prepend(nth(1, t0), rem), subst_2, (n + 1))
        } else if (head(t0) == "?") {
            xa_gtyp_absorb_deep_loop(cons(nth(1, t0), rem), subst_2, (n + 1))
        } else if (head(t0) == "u") {
            xa_gtyp_absorb_deep_loop(cons(nth(1, t0), cons(nth(2, t0), rem)), subst_2, (n + 1))
        } else if (head(t0) == "vn") {
            xa_gtyp_absorb_deep_loop(cons(nth(2, t0), rem), subst_2, (n + 1))
        } else {
            xa_gtyp_absorb_deep_loop(rem, subst_2, (n + 1))
        }
    }
}

/// Name of the user nominal a resolved term refers to: the `"struct:<name>"` string a struct or ADT evaluates to
/// (`"data:"` / `"adt:"` too) or the head of a `("g" name args)` application; else nil.
pub fn xa_gtyp_claim_nom_name(t0: Val) -> Val {
    if stringp(t0) {
        let n = t0.len();
        if ((n > 7) && al_truthy(&(string_eq_at(t0, 0, "struct:")))) {
            (&t0[7..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else if ((n > 5) && al_truthy(&(string_eq_at(t0, 0, "data:")))) {
            (&t0[5..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else if ((n > 4) && al_truthy(&(string_eq_at(t0, 0, "adt:")))) {
            (&t0[4..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m")) && stringp(nth(1, t0))) {
        nth(1, t0)
    } else {
        None
    }
}

/// True when the user nominal `t0` names is in the effect-claim table `xa-gtyp-init-dyn` seeds into `subst` under
/// `" ?eclaims"` (`xa-gtyp-claim-noms`): one of its declared fields, such as the `r` of
/// `(struct Holder2 (r (Router !pure)))`, makes a definite effect claim no type argument of it covers.
pub fn xa_gtyp_nom_claim_p(t0: Val, subst: Val) -> Val {
    let tbl = (if subst.is_none() { None } else { subst.get(" ?eclaims") });
    if (!tbl.is_none()) {
        {
            let nm = xa_gtyp_claim_nom_name(t0);
            ((!nm.is_none()) && (!tbl.get(nm).is_none()))
        }
    } else {
        None
    }
}

/// True when rigid type parameter `nm` is marked effect-carrying in `subst` (`" ?efftp"`, seeded by `xa-gtyp-init-dyn`
/// for the generic re-check `xa-gtyp-eff-tp-recheck` runs once a call instantiates it with a claiming type).
pub fn xa_gtyp_tp_marked_p(nm: Val, subst: Val) -> Val {
    let ms = (if subst.is_none() { None } else { subst.get(" ?efftp") });
    (if (!ms.is_none()) { xa_sb_has_p(nm, ms) } else { None })
}

/// Joins two field-use variances in the lattice `'none < ('cov, 'contra) < 'inv` (`'invt`, invariant for type parameters but effect-transparent, normalizes to `'inv` at the parameter).
pub fn xa_gtyp_var_join(v1: Val, v2: Val) -> Val {
    if al_eq(v1, sym("none")) {
        v2
    } else if al_eq(v2, sym("none")) {
        v1
    } else if al_eq(v1, v2) {
        v1
    } else {
        sym("inv")
    }
}

/// Composes an enclosing polarity `outer` with a nested parameter variance `inner` (`contra * contra = cov`).
pub fn xa_gtyp_var_compose(outer: Val, inner: Val) -> Val {
    if (al_eq(outer, sym("none")) || al_eq(inner, sym("none"))) {
        sym("none")
    } else if (al_eq(outer, sym("inv")) ||
        al_eq(inner, sym("inv")) ||
        al_eq(outer, sym("invt")) ||
        al_eq(inner, sym("invt"))) {
        sym("inv")
    } else if al_eq(outer, sym("cov")) {
        inner
    } else if al_eq(inner, sym("cov")) {
        outer
    } else {
        sym("cov")
    }
}

/// Builds a list of `n` `'none` entries as the initial variance vector for a generic struct or ADT.
pub fn xa_gtyp_tvar_init_list(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_gtyp_tvar_init_list((n - 1), cons(sym("none"), acc))
    }
}

/// Collects `(name tparams raw-fields)` records for every generic `" ?typmeta:<name>"` in `st0` and seeds
/// `tbl` with all-`'none` variance lists, returning `(decls . tbl)`.
pub fn xa_gtyp_tvar_decls(keys: Val, st0: Val, decls: Val, tbl: Val) -> Val {
    if keys.is_none() {
        cons(decls, tbl)
    } else {
        let k = head(keys);
        if (stringp(k) && (k.len() > 10) && al_truthy(&(string_eq_at(k, 0, " ?typmeta:")))) {
            let tm = st0.get(k);
            let ntp = nth(0, tm);
            if (numberp(ntp) && (ntp > 0)) {
                let nm = (&k[10..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let tps = nth(1, tm);
                let raws = if al_truthy(&(xa_nth_safe(3, tm))) {
                    xa_data_vars_raw_types(nth(2, tm), None)
                } else {
                    nth(2, tm)
                };
                xa_gtyp_tvar_decls(tail(keys), st0, cons(vec![nm, tps, raws], decls), xa_avl_put(nm, xa_gtyp_tvar_init_list(xa_list_len(tps), None), tbl))
            } else {
                xa_gtyp_tvar_decls(tail(keys), st0, decls, tbl)
            }
        } else {
            xa_gtyp_tvar_decls(tail(keys), st0, decls, tbl)
        }
    }
}

/// Seeds a per-declaration parameter->variance AVL map from formal names `tps` and their current variances `vs`.
pub fn xa_gtyp_tvar_vmap_seed(tps: Val, vs: Val, acc: Val) -> Val {
    if (tps.is_none() || vs.is_none()) {
        acc
    } else {
        xa_gtyp_tvar_vmap_seed(tail(tps), tail(vs), xa_avl_put(head(tps), head(vs), acc))
    }
}

/// Reads back the ordered variance list for `tps` from `vmap`.
pub fn xa_gtyp_tvar_vmap_read(tps: Val, vmap: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        let hit = xa_avl_get(head(tps), vmap);
        xa_gtyp_tvar_vmap_read(tail(tps), vmap, cons((if hit.is_none() { sym("inv") } else { tail(hit) }), acc))
    }
}

/// Pushes each raw type expression in `xs` onto worklist `rem` with polarity `pol` (skipping `'none`).
pub fn xa_gtyp_tvar_push_pol(xs: Val, pol: Val, rem: Val) -> Val {
    if (pairp(xs).is_none() || al_eq(pol, sym("none"))) {
        rem
    } else {
        xa_gtyp_tvar_push_pol(tail(xs), pol, cons(cons(head(xs), pol), rem))
    }
}

/// Pushes arguments `args` of a user generic application using its current parameter variances `vs` composed
/// with `pol`, skipping positions whose composed variance is `'none`.
pub fn xa_gtyp_tvar_push_nom(args: Val, vs: Val, pol: Val, rem: Val) -> Val {
    if (pairp(args).is_none() || pairp(vs).is_none()) {
        rem
    } else {
        let p1 = xa_gtyp_var_compose(pol, head(vs));
        xa_gtyp_tvar_push_nom(tail(args), tail(vs), pol, (if al_eq(p1, sym("none")) { rem } else { cons(cons(head(args), p1), rem) }))
    }
}

/// Marks every parameter in `tps` as `'inv` (fail-closed fallback on worklist budget exhaustion).
pub fn xa_gtyp_tvar_all_inv(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        xa_gtyp_tvar_all_inv(tail(tps), xa_avl_put(head(tps), sym("inv"), acc))
    }
}

/// Explicit-stack walk over `(raw-type . polarity)` items updating `vmap` for one generic struct or ADT under
/// the current module variance table `tbl`. Builtin `pid` and mutable `!vec`/`!map` force `'inv`, `fn` params
/// flip polarity, immutable containers preserve polarity, and unknown nominals or budget overflow fail closed.
pub fn xa_gtyp_tvar_walk(stk: Val, tps: Val, tbl: Val, vmap: Val, n: Val) -> Val {
    if stk.is_none() {
        vmap
    } else if (n > (4 * xa_gtyp_size_lim())) {
        xa_gtyp_tvar_all_inv(tps, None)
    } else {
        let it = head(stk);
        let x = head(it);
        let pol = tail(it);
        let rem = tail(stk);
        if (x.is_none() || al_eq(pol, sym("none"))) {
            xa_gtyp_tvar_walk(rem, tps, tbl, vmap, (n + 1))
        } else if symbolp(x) {
            let low = string_downcase(x.to_string());
            let hit = xa_avl_get(low, vmap);
            xa_gtyp_tvar_walk(rem, tps, tbl, if hit.is_none() {
                vmap
            } else {
                xa_avl_put(
                    low,
                    xa_gtyp_var_join(tail(hit), (if al_eq(pol, sym("invt")) { sym("inv") } else { pol })),
                    vmap
                )
            }, (n + 1))
        } else if pairp(x).is_none() {
            xa_gtyp_tvar_walk(rem, tps, tbl, vmap, (n + 1))
        } else if al_truthy(&(xa_eff_list_targ_p(x))) {
            xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(x, pol, rem), tps, tbl, vmap, (n + 1))
        } else if (al_truthy(&(xa_proper_list_p(x))) && symbolp(head(x))) {
            let hs = string_downcase(head(x).to_string());
            let args = tail(x);
            if (hs == "fn") {
                let fps = xa_nth_safe(0, args);
                let fret = xa_nth_safe(1, args);
                let feff = xa_nth_safe(2, args);
                let r1 = if feff.is_none() {
                    rem
                } else {
                    cons(cons(feff, (if al_eq(pol, sym("invt")) { sym("cov") } else { pol })), rem)
                };
                let r2 = cons(cons(fret, pol), r1);
                let r3 = if al_truthy(&(xa_proper_list_p(fps))) {
                    xa_gtyp_tvar_push_pol(fps, xa_gtyp_var_compose(pol, sym("contra")), r2)
                } else {
                    r2
                };
                xa_gtyp_tvar_walk(r3, tps, tbl, vmap, (n + 1))
            } else if al_truthy(&(xa_str_in(hs, "pid", "!vec", "!map"))) {
                xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, sym("inv"), rem), tps, tbl, vmap, (n + 1))
            } else if al_truthy(&(xa_str_in(hs, "pair", "tuple", "future"))) {
                xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, sym("invt"), rem), tps, tbl, vmap, (n + 1))
            } else if (hs == "map") {
                xa_gtyp_tvar_walk(xa_gtyp_tvar_push_map(args, pol, rem), tps, tbl, vmap, (n + 1))
            } else if al_truthy(&(xa_str_in(hs, "vec", "list", "pvec", "?", "or", "values"))) {
                xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, pol, rem), tps, tbl, vmap, (n + 1))
            } else if (hs == "struct") {
                xa_gtyp_tvar_walk(rem, tps, tbl, vmap, (n + 1))
            } else {
                let hit = xa_avl_get(hs, tbl);
                if ((!hit.is_none()) && (xa_list_len(tail(hit)) == xa_list_len(args))) {
                    xa_gtyp_tvar_walk(xa_gtyp_tvar_push_nom(args, tail(hit), pol, rem), tps, tbl, vmap, (n + 1))
                } else {
                    xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(args, sym("inv"), rem), tps, tbl, vmap, (n + 1))
                }
            }
        } else {
            xa_gtyp_tvar_walk(cons(cons(head(x), sym("inv")), cons(cons(tail(x), sym("inv")), rem)), tps, tbl, vmap, (n + 1))
        }
    }
}

/// One fixpoint pass over all generic struct/ADT declarations `decls`, returning `(changed-p . updated-tbl)`.
pub fn xa_gtyp_tvar_pass(decls: Val, tbl: Val, changed: Val) -> Val {
    if decls.is_none() {
        cons(changed, tbl)
    } else {
        let d = head(decls);
        let nm = nth(0, d);
        let tps = nth(1, d);
        let raws = nth(2, d);
        let old = tail(xa_avl_get(nm, tbl));
        let vmap0 = xa_gtyp_tvar_vmap_seed(tps, old, None);
        let vmap1 = xa_gtyp_tvar_walk(xa_gtyp_tvar_push_pol(raws, sym("cov"), None), tps, tbl, vmap0, 0);
        let cur = xa_gtyp_tvar_vmap_read(tps, vmap1, None);
        if (cur == old) {
            xa_gtyp_tvar_pass(tail(decls), tbl, changed)
        } else {
            xa_gtyp_tvar_pass(tail(decls), xa_avl_put(nm, cur, tbl), true)
        }
    }
}

/// Iterates `xa-gtyp-tvar-pass` to a least fixpoint over the height-2 variance lattice (cycle-safe on recursive
/// and mutually recursive generic structs and ADTs).
pub fn xa_gtyp_tvar_fix(decls: Val, tbl: Val) -> Val {
    let r = xa_gtyp_tvar_pass(decls, tbl, None);
    if al_truthy(&(head(r))) {
        xa_gtyp_tvar_fix(decls, tail(r))
    } else {
        tail(r)
    }
}

/// Computes the field-use variance table (`name -> (v0 v1 ...)`) for all generic structs and ADTs in `st0`,
/// or `nil` when none exist.
pub fn xa_gtyp_tvar_noms(keys: Val, st0: Val) -> Val {
    let dt = xa_gtyp_tvar_decls(keys, st0, None, None);
    if head(dt).is_none() {
        None
    } else {
        xa_gtyp_tvar_fix(head(dt), tail(dt))
    }
}

/// Returns `st0` with its generic struct/ADT field-use variance table stored under `" ?tvar"` when non-empty.
pub fn xa_gtyp_with_tvar_noms(keys: Val, st0: Val) -> Val {
    let tbl = xa_gtyp_tvar_noms(keys, st0);
    if tbl.is_none() {
        st0
    } else {
        map_put(st0, " ?tvar", tbl)
    }
}

/// `st0` with the effect-claim table of its user nominals (`xa-gtyp-claim-noms` over its `keys`) under
/// `" ?eclaims"` when one qualifies.
pub fn xa_gtyp_with_claim_noms(keys: Val, st0: Val) -> Val {
    let tbl = xa_gtyp_claim_noms(keys, st0);
    if tbl.is_none() {
        st0
    } else {
        map_put(st0, " ?eclaims", tbl)
    }
}

/// Effect-claim table (`name -> t`) of the user nominals recorded in `st0`, or nil when none qualifies: a struct or
/// ADT whose declared field types make a definite effect claim by themselves (`xa-gtyp-eff-claim-p` with its own
/// type parameters rigid and its effect parameters standing for `!dyn`, which its type arguments cover), directly
/// or through a field of another qualifying nominal; iterated to a fixpoint over the finite set of declarations.
pub fn xa_gtyp_claim_noms(keys: Val, st0: Val) -> Val {
    let decls = xa_gtyp_claim_decls(keys, st0, None);
    let tvtbl = xa_sb_get_val(" ?tvar", st0);
    if decls.is_none() {
        None
    } else {
        xa_gtyp_claim_fix(decls, None, tvtbl)
    }
}

/// `(name . field-types)` for every user nominal recorded under `" ?typmeta:<name>"` among `keys` of `st0` (an
/// ADT's variants flattened), its field types evaluated with `xa-gtyp-claim-tmap`.
pub fn xa_gtyp_claim_decls(keys: Val, st0: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        if (stringp(k) && (k.len() > 10) && al_truthy(&(string_eq_at(k, 0, " ?typmeta:")))) {
            let tm = st0.get(k);
            let raws = if al_truthy(&(xa_nth_safe(3, tm))) {
                xa_data_vars_raw_types(nth(2, tm), None)
            } else {
                nth(2, tm)
            };
            let fts = xa_gtyp_raw_list(raws, xa_gtyp_claim_tmap(nth(1, tm), None), st0, None);
            xa_gtyp_claim_decls(tail(keys), st0, if fts.is_none() {
                acc
            } else {
                cons(
                    cons((&k[10..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), fts),
                    acc
                )
            })
        } else {
            xa_gtyp_claim_decls(tail(keys), st0, acc)
        }
    }
}

/// Type-parameter map of `xa-gtyp-claim-decls`: a type parameter stays a rigid `("tp" name)` and an effect
/// parameter `"!e"` reads as `!dyn`, so only the claims a declaration pins itself count.
pub fn xa_gtyp_claim_tmap(tps: Val, acc: Val) -> Val {
    if pairp(tps).is_none() {
        acc
    } else if (stringp(head(tps)) && (head(tps).len() > 1) && (al_at(head(tps), 0) == 33)) {
        xa_gtyp_claim_tmap(tail(tps), xa_avl_put(head(tps), vec!["eff", 256, None], acc))
    } else if stringp(head(tps)) {
        xa_gtyp_claim_tmap(tail(tps), xa_avl_put(head(tps), vec!["tp", head(tps)], acc))
    } else {
        xa_gtyp_claim_tmap(tail(tps), acc)
    }
}

/// Fixpoint of `xa-gtyp-claim-noms`: each pass moves every pending declaration whose fields claim under `tbl` into
/// it, and a pass that moves none ends the iteration, so it runs at most one pass per declaration.
pub fn xa_gtyp_claim_fix(decls: Val, tbl: Val, tvtbl: Val) -> Val {
    let r = xa_gtyp_claim_pass(decls, tbl, tvtbl, None, None);
    if al_truthy(&(nth(0, r))) {
        xa_gtyp_claim_fix(nth(2, r), nth(1, r), tvtbl)
    } else {
        tbl
    }
}

/// One pass of `xa-gtyp-claim-fix`, returning `(moved-p tbl pending)`.
pub fn xa_gtyp_claim_pass(decls: Val, tbl: Val, tvtbl: Val, moved: Val, pend: Val) -> Val {
    if decls.is_none() {
        vec![moved, tbl, pend]
    } else {
        let d = head(decls);
        let s0 = xa_avl_put(
            " ?eclaims",
            tbl,
            (if tvtbl.is_none() { None } else { xa_avl_put(" ?tvar", tvtbl, None) })
        );
        if al_truthy(&(xa_gtyp_eff_claim_p(tail(d), s0, 0))) {
            xa_gtyp_claim_pass(tail(decls), xa_avl_put(head(d), true, tbl), tvtbl, true, pend)
        } else {
            xa_gtyp_claim_pass(tail(decls), tbl, tvtbl, moved, cons(d, pend))
        }
    }
}

/// Type parameters among `tps` that a generic instantiation `tmap` binds (under `subst`) to a type making a definite
/// effect claim.
pub fn xa_gtyp_eff_tp_bound(tps: Val, tmap: Val, subst: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        let hit = xa_avl_get(head(tps), tmap);
        let hot = if (!hit.is_none()) {
            (if (!tail(hit).is_none()) { xa_gtyp_eff_claim_p(vec![tail(hit)], subst, 0) } else { None })
        } else {
            None
        };
        xa_gtyp_eff_tp_bound(tail(tps), tmap, subst, (if al_truthy(&(hot)) { cons(head(tps), acc) } else { acc }))
    }
}

/// Type parameters among `tps` through which a value can flow from the generic back to its caller, judged on the
/// generic's raw signature `ghit` (`(params . ret)`): those occurring in the result type, in a parameter of a
/// function-typed parameter, or anywhere inside a user nominal or `pid` (whose variance is not tracked). A generic
/// declaring no result type returns the type inferred for its body, `grhit` from `grtbl` (`xa-gtyp-inf-ret-tp-out-p`).
/// A parameter met only in plain argument positions such as `(xs (list A))` only receives values, so the body, which
/// sees it rigid, can never hand a forged one to code trusting its instantiation.
pub fn xa_gtyp_tp_out_filter(tps: Val, ghit: Val, grhit: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else if (ghit.is_none() ||
        al_truthy(&(xa_gtyp_raw_tp_out_p(head(tps), cons(cons(tail(ghit), sym("pos")), xa_gtyp_raw_pol_push(head(ghit), sym("neg"), None)), 0))) ||
        (tail(ghit).is_none() && al_truthy(&(xa_gtyp_inf_ret_tp_out_p(head(tps), grhit))))) {
        xa_gtyp_tp_out_filter(tail(tps), ghit, grhit, cons(head(tps), acc))
    } else {
        xa_gtyp_tp_out_filter(tail(tps), ghit, grhit, acc)
    }
}

/// True when type parameter `nm` of a generic declaring no result type can flow back through the result inferred for
/// its body, `grhit` (rigid parameters read `("tp" nm)`): it occurs there at a positive or invariant position
/// (`xa-gtyp-res-tp-out-p`), or the inferred result is missing (`any`) or widened (`xa-gtyp-widened-p`), which fails
/// closed. `(def (sneak A) ((x A) (y any)) (mv-let ((r A)) y r))` returns its rigid `A` while declaring nothing.
pub fn xa_gtyp_inf_ret_tp_out_p(nm: Val, grhit: Val) -> Val {
    if grhit.is_none() {
        true
    } else {
        al_or(xa_gtyp_widened_p(grhit), || xa_gtyp_res_tp_out_p(nm, vec![cons(grhit, sym("pos"))], 0))
    }
}

/// `xa-gtyp-raw-tp-out-p` over resolved type terms: true when the rigid parameter `("tp" nm)` occurs at a positive or
/// invariant position of the `(term . polarity)` worklist `stk`. A function type flips the polarity of its parameters,
/// the builtin immutable containers keep it, any other application (a user nominal, `pid`) is invariant, and an
/// unknown form or a budget past 4x `xa-gtyp-size-lim` answers true (fails closed). An unbound variable of an inferred
/// result is generalized at every call (`xa-gtyp-fresh-uvs-eval`), so it never carries the parameter.
pub fn xa_gtyp_res_tp_out_p(nm: Val, stk: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else if (n > (4 * xa_gtyp_size_lim())) {
        true
    } else {
        let it = head(stk);
        let x = head(it);
        let pol = tail(it);
        let rem = tail(stk);
        if pairp(x).is_none() {
            xa_gtyp_res_tp_out_p(nm, rem, (n + 1))
        } else if (head(x) == "tp") {
            if ((!(al_eq(pol, sym("neg")))) && (nth(1, x) == nm)) {
                true
            } else {
                xa_gtyp_res_tp_out_p(nm, rem, (n + 1))
            }
        } else if al_truthy(&(xa_str_in(head(x), "uv", "eff"))) {
            xa_gtyp_res_tp_out_p(nm, rem, (n + 1))
        } else if (head(x) == "fn") {
            xa_gtyp_res_tp_out_p(nm, cons(cons(nth(2, x), pol), xa_gtyp_raw_pol_push(nth(1, x), xa_gtyp_raw_pol_flip(pol), rem)), (n + 1))
        } else if ((head(x) == "g") || (head(x) == "m")) {
            let lits = xa_nth_safe(3, x);
            let p1 = if al_truthy(&(xa_str_in(nth(1, x), "list", "vec", "pvec", "pair", "tuple", "map", "future"))) {
                pol
            } else {
                sym("both")
            };
            xa_gtyp_res_tp_out_p(nm, xa_gtyp_raw_pol_push(nth(2, x), p1, (if pairp(lits) { xa_gtyp_raw_pol_push(lits, p1, rem) } else { rem })), (n + 1))
        } else if (head(x) == "h") {
            let lits = xa_nth_safe(2, x);
            xa_gtyp_res_tp_out_p(nm, (if pairp(lits) { xa_gtyp_raw_pol_push(lits, pol, rem) } else { rem }), (n + 1))
        } else if ((head(x) == "or") || (head(x) == "values")) {
            xa_gtyp_res_tp_out_p(nm, xa_gtyp_raw_pol_push(nth(1, x), pol, rem), (n + 1))
        } else if (head(x) == "?") {
            xa_gtyp_res_tp_out_p(nm, cons(cons(nth(1, x), pol), rem), (n + 1))
        } else if (head(x) == "u") {
            xa_gtyp_res_tp_out_p(nm, cons(cons(nth(1, x), pol), cons(cons(nth(2, x), pol), rem)), (n + 1))
        } else if (head(x) == "vn") {
            xa_gtyp_res_tp_out_p(nm, cons(cons(nth(2, x), pol), rem), (n + 1))
        } else {
            true
        }
    }
}

/// Pushes each raw type of `xs` with polarity `pol` (`'pos`, `'neg` or `'both`) onto `rem`.
pub fn xa_gtyp_raw_pol_push(xs: Val, pol: Val, rem: Val) -> Val {
    if pairp(xs).is_none() {
        rem
    } else {
        xa_gtyp_raw_pol_push(tail(xs), pol, cons(cons(head(xs), pol), rem))
    }
}

/// Flips a raw-type polarity across a function parameter (`'both` stays).
pub fn xa_gtyp_raw_pol_flip(pol: Val) -> Val {
    if al_eq(pol, sym("pos")) {
        sym("neg")
    } else if al_eq(pol, sym("neg")) {
        sym("pos")
    } else {
        sym("both")
    }
}

/// True when type parameter `nm` occurs at a positive or invariant position of the `(raw-type . polarity)`
/// worklist `stk`; a budget past 4x `xa-gtyp-size-lim` answers true (fails closed).
pub fn xa_gtyp_raw_tp_out_p(nm: Val, stk: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else if (n > (4 * xa_gtyp_size_lim())) {
        true
    } else {
        let it = head(stk);
        let x = head(it);
        let pol = tail(it);
        let rem = tail(stk);
        if symbolp(x) {
            if ((!x.is_none()) && (!(al_eq(pol, sym("neg")))) && (string_downcase(x.to_string()) == nm)) {
                true
            } else {
                xa_gtyp_raw_tp_out_p(nm, rem, (n + 1))
            }
        } else if (pairp(x).is_none() || xa_proper_list_p(x).is_none()) {
            xa_gtyp_raw_tp_out_p(nm, rem, (n + 1))
        } else if (symbolp(head(x)) && (string_downcase(head(x).to_string()) == "fn")) {
            let ps = xa_nth_safe(1, x);
            xa_gtyp_raw_tp_out_p(nm, cons(
                cons(xa_nth_safe(2, x), pol),
                if al_truthy(&(xa_proper_list_p(ps))) {
                    xa_gtyp_raw_pol_push(ps, xa_gtyp_raw_pol_flip(pol), rem)
                } else {
                    rem
                }
            ), (n + 1))
        } else if (symbolp(head(x)) &&
            al_truthy(&(xa_str_in(
                string_downcase(head(x).to_string()),
                "list",
                "vec",
                "pvec",
                "pair",
                "tuple",
                "?",
                "or",
                "values",
                "map",
                "future"
            )))) {
            xa_gtyp_raw_tp_out_p(nm, xa_gtyp_raw_pol_push(tail(x), pol, rem), (n + 1))
        } else {
            xa_gtyp_raw_tp_out_p(nm, xa_gtyp_raw_pol_push(x, sym("both"), rem), (n + 1))
        }
    }
}

/// True when every type-parameter name in `tps` is in AVL set `done`.
pub fn xa_gtyp_str_list_in_avl_p(tps: Val, done: Val) -> Val {
    if tps.is_none() {
        true
    } else if (done.is_none() || (xa_sb_has_p(head(tps), done)).is_none()) {
        None
    } else {
        xa_gtyp_str_list_in_avl_p(tail(tps), done)
    }
}

/// Re-runs the generic checker over the body `frec` of `fn` with the type parameters in AVL set `tpavl` marked as
/// claiming (`" ?efftp"`, seeded into the substitution by `xa-gtyp-init-dyn`), so a body casting an unknown value into
/// one of them is refused. A generic declaring no result type is checked against the result inferred for its body
/// (`grtbl`, its variables renamed apart by `xa-gtyp-fresh-uvs-eval`) unless that result is missing or widened. The set
/// is also kept as `" ?efftp-active:<fn>"`, so polymorphic recursion re-checks only when it marks a further parameter
/// (at most `|tps|` nested re-checks per function). Returns the sandbox work clock `w`, advanced by the re-check when
/// `state` has a budget.
pub fn xa_gtyp_eff_tp_recheck(fn_: Val, frec: Val, ghit: Val, tpavl: Val, state: Val, w: Val) -> Val {
    let st0a = state[3];
    let funs = state[1];
    let grtbl = state[5];
    let wlim = state[8];
    let st0 = xa_sb_put(" ?efftp", tpavl, xa_sb_put(concat(" ?efftp-active:", fn_), tpavl, st0a));
    let rawps = head(ghit);
    let fntps = xa_sb_get_val(concat(" ?gfntp:", fn_), st0);
    let sktmap = xa_gtyp_ret_only_tmap(fn_, rawps, st0, (if fntps.is_none() { None } else { xa_gtyp_skolem_tmap(fntps, None) }));
    let ptypes = xa_rest_fix_ptypes(fn_, st0, xa_gtyp_raw_list(rawps, sktmap, st0, None));
    let dyni = xa_gtyp_init_dyn(st0, wlim, w);
    let gret = (if tail(ghit).is_none() { xa_sb_get_val(fn_, grtbl) } else { None });
    let gfr = if (gret.is_none() || al_truthy(&(xa_gtyp_widened_p(gret)))) {
        None
    } else {
        xa_gtyp_fresh_uvs_eval(gret, None, None, None, tail(dyni))
    };
    let ret = (if (!tail(ghit).is_none()) { xa_gtyp_raw_eval(tail(ghit), sktmap, st0, None) } else { (if gfr.is_none() { None } else { nth(0, gfr) }) });
    let env0 = xa_gtyp_env_bind_params(nth(2, frec), ptypes, cons(None, None));
    let msets = xa_sb_get_val(" ?gtyp-msets", st0);
    let st = xa_gtyp_make_state(fn_, funs, state[2], st0, (if msets.is_none() { None } else { msets.get(fn_) }), grtbl, None, sktmap, wlim);
    let dyn0 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(nth(3, frec), env0, ret, None), st, (if gfr.is_none() { dyni } else { cons(head(dyni), nth(2, gfr)) }));
    let dyn_ = xa_gtyp_eff_tp_drain(st, dyn0);
    if wlim.is_none() {
        w
    } else {
        tail(dyn_)
    }
}

/// At an instantiation `tmap` of generic module function `hn` with type parameters `tps`, re-checks the body
/// (`xa-gtyp-eff-tp-recheck`) for the parameters a value can flow back through (`xa-gtyp-tp-out-filter`) that the
/// instantiation binds to a claiming type (`xa-gtyp-eff-tp-bound`), unless all of them are already active for `hn`. A
/// body the module does not hold, as for a generic imported from a separately compiled unit, cannot be re-checked,
/// so such an instantiation is refused (fail closed). Skipped while return types are inferred. Returns `dyn`, its
/// work clock advanced in a sandbox.
pub fn xa_gtyp_eff_tp_chk_call(hn: Val, tps: Val, tmap: Val, state: Val, dyn_: Val) -> Val {
    if (tps.is_none() || (!state[6].is_none())) {
        dyn_
    } else {
        let st0 = state[3];
        let ghit = xa_sb_get_val(concat(" ?gfn:", hn), st0);
        let grhit = (if (ghit.is_none() || (!tail(ghit).is_none())) { None } else { xa_sb_get_val(hn, state[5]) });
        let bound = if ghit.is_none() {
            None
        } else {
            xa_gtyp_eff_tp_bound(xa_gtyp_tp_out_filter(tps, ghit, grhit, None), tmap, head(dyn_), None)
        };
        let funs = state[1];
        let frec = (if funs.is_none() { None } else { funs.get(hn) });
        if bound.is_none() {
            dyn_
        } else if (frec.is_none() || (nth(3, frec)).is_none()) {
            panic!("{}", concat("Capability error in ", concat(state[0], concat(": generic ", concat(hn, concat(" is defined in a separately compiled unit, so its body cannot be re-checked for the ", "effect-carrying instantiation of its type parameters; compile the units together"))))));
        } else {
            let prev = xa_sb_get_val(concat(" ?efftp-active:", hn), st0);
            if al_truthy(&(xa_gtyp_str_list_in_avl_p(bound, prev))) {
                dyn_
            } else {
                let w = xa_gtyp_eff_tp_recheck(hn, frec, ghit, xa_str_list_to_avl(bound, prev), state, tail(dyn_));
                if state[8].is_none() {
                    dyn_
                } else {
                    cons(head(dyn_), w)
                }
            }
        }
    }
}

/// `dyn` with an instantiation `tmap` of generic `nm` (type parameters `tps`), a direct call or a first-class
/// reference, recorded under `" ?efftp-refs"` in its substitution, so `xa-gtyp-eff-tp-drain` re-checks the body
/// against the bindings the instantiation has once the enclosing body is fully unified: `(funcall sneak r1 r2)`
/// binds `A` only after the reference is typed, and an empty `(vec)` argument may be bound to `(vec (Router !pure))`
/// by a later use.
pub fn xa_gtyp_eff_tp_note_ref(nm: Val, tps: Val, tmap: Val, state: Val, dyn_: Val) -> Val {
    if (tps.is_none() || (!state[6].is_none())) {
        dyn_
    } else {
        let s0 = head(dyn_);
        let old = (if s0.is_none() { None } else { s0.get(" ?efftp-refs") });
        cons(xa_avl_put(" ?efftp-refs", cons(vec![nm, tps, tmap], old), s0), tail(dyn_))
    }
}

/// Re-checks every generic instantiation recorded in `dyn` (`xa-gtyp-eff-tp-note-ref`: direct calls and first-class
/// references) against the bindings it has at the end of the enclosing body.
pub fn xa_gtyp_eff_tp_drain(state: Val, dyn_: Val) -> Val {
    let refs = (if head(dyn_).is_none() { None } else { head(dyn_).get(" ?efftp-refs") });
    if (refs.is_none() || (!state[6].is_none())) {
        dyn_
    } else {
        xa_gtyp_eff_tp_drain_loop(refs, state, dyn_)
    }
}

/// Worker of `xa-gtyp-eff-tp-drain`.
pub fn xa_gtyp_eff_tp_drain_loop(refs: Val, state: Val, dyn_: Val) -> Val {
    if refs.is_none() {
        dyn_
    } else {
        let r = head(refs);
        xa_gtyp_eff_tp_drain_loop(tail(refs), state, xa_gtyp_eff_tp_chk_call(nth(0, r), nth(1, r), nth(2, r), state, dyn_))
    }
}

/// The recorded generic references among `refs` whose instantiation shares a variable of a `let`-polymorphic
/// binding (an unbound variable with id >= `bgid`, at any depth: `xa-gtyp-has-uv-ge-deep-p`), which
/// `xa-gtyp-bind-val-type` keeps with the binding.
pub fn xa_gtyp_eff_refs_ge(refs: Val, bgid: Val, subst: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let r = head(refs);
        xa_gtyp_eff_refs_ge(tail(refs), bgid, subst, if al_truthy(&(xa_gtyp_has_uv_ge_deep_p(xa_gtyp_tmap_vals(nth(1, r), nth(2, r), None), bgid, subst, 0))) {
            cons(r, acc)
        } else {
            acc
        })
    }
}

/// `xa-gtyp-has-uv-ge-p` over every constructor that can hold a variable, the literal element types of `"g"` and
/// `"h"` terms and the element of a length-indexed vector (`(sneak (vec x x) z)` binds `A` to `("vn" "vec" x 2)`)
/// included: true when a term of `stk` holds an unbound variable with id >= `min_gid`. A budget past 4x
/// `xa-gtyp-size-lim` nodes answers true (fails closed).
pub fn xa_gtyp_has_uv_ge_deep_p(stk: Val, min_gid: Val, subst: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (n > (4 * xa_gtyp_size_lim())) {
            true
        } else if pairp(t0).is_none() {
            xa_gtyp_has_uv_ge_deep_p(rem, min_gid, subst, (n + 1))
        } else if (head(t0) == "uv") {
            if (nth(1, t0) >= min_gid) {
                true
            } else {
                xa_gtyp_has_uv_ge_deep_p(rem, min_gid, subst, (n + 1))
            }
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let lits = xa_nth_safe(3, t0);
            xa_gtyp_has_uv_ge_deep_p(xa_rev_prepend(nth(2, t0), (if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem })), min_gid, subst, (n + 1))
        } else if (head(t0) == "fn") {
            xa_gtyp_has_uv_ge_deep_p(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), min_gid, subst, (n + 1))
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_has_uv_ge_deep_p((if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }), min_gid, subst, (n + 1))
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_has_uv_ge_deep_p(xa_rev_prepend(nth(1, t0), rem), min_gid, subst, (n + 1))
        } else if (head(t0) == "?") {
            xa_gtyp_has_uv_ge_deep_p(cons(nth(1, t0), rem), min_gid, subst, (n + 1))
        } else if (head(t0) == "u") {
            xa_gtyp_has_uv_ge_deep_p(cons(nth(1, t0), cons(nth(2, t0), rem)), min_gid, subst, (n + 1))
        } else if (head(t0) == "vn") {
            xa_gtyp_has_uv_ge_deep_p(cons(nth(2, t0), rem), min_gid, subst, (n + 1))
        } else {
            xa_gtyp_has_uv_ge_deep_p(rem, min_gid, subst, (n + 1))
        }
    }
}

/// Values of `tmap` for the names `tps`.
pub fn xa_gtyp_tmap_vals(tps: Val, tmap: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        let h = xa_avl_get(head(tps), tmap);
        xa_gtyp_tmap_vals(tail(tps), tmap, (if h.is_none() { acc } else { cons(tail(h), acc) }))
    }
}

/// Re-records the generic references `refs` a `let`-polymorphic binding kept for one use of it, renaming their
/// instantiation variables through `uvmap` to the use's fresh copies.
pub fn xa_gtyp_eff_remap_refs(refs: Val, uvmap: Val, subst: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let r = head(refs);
        let tps = nth(1, r);
        let ntmap = xa_gtyp_eff_remap_tmap(tps, nth(2, r), uvmap, subst, None);
        xa_gtyp_eff_remap_refs(tail(refs), uvmap, subst, cons(vec![nth(0, r), tps, ntmap], acc))
    }
}

/// Renames each type parameter's binding in `tmap` through `uvmap` (keys are printed variable ids) at any depth
/// (`xa-gtyp-uv-rename`): `(sneak (list x) z)` in a `let`-polymorphic lambda binds `A` to `("g" "list" (x))`, whose
/// `x` must become the use's fresh copy too, or the use's bindings never reach the re-check.
pub fn xa_gtyp_eff_remap_tmap(tps: Val, tmap: Val, uvmap: Val, subst: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        let k = head(tps);
        let h = xa_avl_get(k, tmap);
        let nv = (if h.is_none() { None } else { xa_gtyp_uv_rename(tail(h), uvmap, subst) });
        xa_gtyp_eff_remap_tmap(tail(tps), tmap, uvmap, subst, xa_avl_put(k, nv, acc))
    }
}

/// Type `t0`, resolved under `subst`, with every unbound unification variable that `uvmap` renames (keys are printed
/// variable ids) replaced by its copy wherever it occurs: the renamings are added to `subst` as bindings of the old
/// variables (`xa-gtyp-uv-ren-subst`), which `xa-gtyp-resolve-eval` then substitutes through every constructor.
pub fn xa_gtyp_uv_rename(t0: Val, uvmap: Val, subst: Val) -> Val {
    if t0.is_none() {
        None
    } else {
        xa_gtyp_resolve_eval(t0, xa_gtyp_uv_ren_subst(vec![t0], uvmap, subst, subst, 0), None)
    }
}

/// `ren` (initially `subst`) extended with a binding of each unbound variable reachable from the terms of `stk`
/// under `subst` that `uvmap` renames, to its copy (bounded by 4x `xa-gtyp-size-lim` visited nodes).
pub fn xa_gtyp_uv_ren_subst(stk: Val, uvmap: Val, subst: Val, ren: Val, n: Val) -> Val {
    if stk.is_none() {
        ren
    } else {
        let _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()));
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if pairp(t0).is_none() {
            xa_gtyp_uv_ren_subst(rem, uvmap, subst, ren, (n + 1))
        } else if (head(t0) == "uv") {
            let uh = xa_avl_get((nth(1, t0)).to_string(), uvmap);
            xa_gtyp_uv_ren_subst(rem, uvmap, subst, (if uh.is_none() { ren } else { xa_avl_put(xa_gtyp_uv_key(nth(1, t0)), tail(uh), ren) }), (n + 1))
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let lits = xa_nth_safe(3, t0);
            xa_gtyp_uv_ren_subst(xa_rev_prepend(nth(2, t0), (if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem })), uvmap, subst, ren, (n + 1))
        } else if (head(t0) == "fn") {
            xa_gtyp_uv_ren_subst(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), uvmap, subst, ren, (n + 1))
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_uv_ren_subst((if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }), uvmap, subst, ren, (n + 1))
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_uv_ren_subst(xa_rev_prepend(nth(1, t0), rem), uvmap, subst, ren, (n + 1))
        } else if (head(t0) == "?") {
            xa_gtyp_uv_ren_subst(cons(nth(1, t0), rem), uvmap, subst, ren, (n + 1))
        } else if (head(t0) == "u") {
            xa_gtyp_uv_ren_subst(cons(nth(1, t0), cons(nth(2, t0), rem)), uvmap, subst, ren, (n + 1))
        } else if (head(t0) == "vn") {
            xa_gtyp_uv_ren_subst(cons(nth(2, t0), rem), uvmap, subst, ren, (n + 1))
        } else {
            xa_gtyp_uv_ren_subst(rem, uvmap, subst, ren, (n + 1))
        }
    }
}

/// Pushes `(src . target_i)` pairs for every expected slot in `ys`, so one actual element type is checked
/// against each slot of a wider expected tuple (`(vec T N)` widening to an N-slot tuple).
pub fn xa_gtyp_push_one_to_all(src: Val, ys: Val, stk: Val) -> Val {
    if ys.is_none() {
        stk
    } else {
        xa_gtyp_push_one_to_all(src, tail(ys), cons(cons(src, head(ys)), stk))
    }
}

/// Pushes `(elem_i . target)` pairs for every element of `xs` onto constraint stack `stk` (used for tuple-to-vec checks).
pub fn xa_gtyp_push_all_to_one(xs: Val, target: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_gtyp_push_all_to_one(tail(xs), target, cons(cons(head(xs), target), stk))
    }
}

/// Recognizes a rigid type parameter proven to be a vector in the current branch.
pub fn xa_gtyp_vec_tp_p(tp: Val) -> Val {
    (pairp(tp) && ((head(tp) == "tp") && (xa_nth_safe(2, tp) == "vec")))
}

/// Tests if a type requires only the outer vector kind and makes no claim about its elements.
pub fn xa_gtyp_vec_any_p(tp: Val, subst: Val) -> Val {
    (
        (tp == "vec") ||
        (
            pairp(tp) &&
            (
                (head(tp) == "g") &&
                ((nth(1, tp) == "vec") && (xa_gtyp_deref(head(nth(2, tp)), subst)).is_none())
            )
        )
    )
}

/// Reports whether a type term contains any flow-refined rigid parameter `("tp" name "vec")` or a
/// heterogeneous list type that records its element types.
pub fn xa_gtyp_has_vec_tp_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = head(stk);
        let rem = tail(stk);
        if (!pairp(t0)) {
            xa_gtyp_has_vec_tp_p(rem)
        } else if al_truthy(&(xa_gtyp_vec_tp_p(t0))) {
            true
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let s1 = xa_rev_prepend(nth(2, t0), rem);
            let lits = xa_nth_safe(3, t0);
            let s2 = (if pairp(lits) { xa_rev_prepend(lits, s1) } else { s1 });
            xa_gtyp_has_vec_tp_p(s2)
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            if pairp(lits).is_none() {
                xa_gtyp_has_vec_tp_p(rem)
            } else if (nth(1, t0) == "list") {
                true
            } else {
                xa_gtyp_has_vec_tp_p(xa_rev_prepend(lits, rem))
            }
        } else if (head(t0) == "values") {
            xa_gtyp_has_vec_tp_p(xa_rev_prepend(nth(1, t0), rem))
        } else if (head(t0) == "or") {
            xa_gtyp_has_vec_tp_p(xa_rev_prepend(nth(1, t0), rem))
        } else if (head(t0) == "?") {
            xa_gtyp_has_vec_tp_p(cons(nth(1, t0), rem))
        } else if (head(t0) == "fn") {
            xa_gtyp_has_vec_tp_p(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)))
        } else if (head(t0) == "u") {
            xa_gtyp_has_vec_tp_p(cons(nth(1, t0), cons(nth(2, t0), rem)))
        } else if (head(t0) == "vn") {
            xa_gtyp_has_vec_tp_p(cons(nth(2, t0), rem))
        } else {
            xa_gtyp_has_vec_tp_p(rem)
        }
    }
}

/// Explicit-stack worker replacing every `("tp" name "vec")` with `("tp" name)` inside a compound type term and
/// dropping the recorded element types of heterogeneous lists, preserving `"fn"` effect annotations, `"?"` /
/// `"values"` flags, and `"g"` / `"h"` vector literal slot lists.
pub fn xa_gtyp_strip_vec_tp_ev(t0: Val, kstk: Val) -> Val {
    if (!pairp(t0)) {
        xa_gtyp_strip_vec_tp_cont(t0, kstk)
    } else if al_truthy(&(xa_gtyp_vec_tp_p(t0))) {
        xa_gtyp_strip_vec_tp_cont(vec!["tp", nth(1, t0)], kstk)
    } else if ((head(t0) == "g") || (head(t0) == "m")) {
        let as_ = nth(2, t0);
        let lits = xa_nth_safe(3, t0);
        if as_.is_none() {
            if pairp(lits) {
                xa_gtyp_strip_vec_tp_ev(head(lits), cons(vec![7, head(t0), nth(1, t0), None, None, tail(lits)], kstk))
            } else {
                xa_gtyp_strip_vec_tp_cont(t0, kstk)
            }
        } else {
            xa_gtyp_strip_vec_tp_ev(head(as_), cons(vec![0, head(t0), nth(1, t0), None, tail(as_), lits], kstk))
        }
    } else if ((head(t0) == "h") && (nth(1, t0) == "list")) {
        xa_gtyp_strip_vec_tp_cont(vec!["h", "list"], kstk)
    } else if ((head(t0) == "h") && pairp(xa_nth_safe(2, t0))) {
        let lits = nth(2, t0);
        xa_gtyp_strip_vec_tp_ev(head(lits), cons(vec![8, nth(1, t0), None, tail(lits)], kstk))
    } else if ((head(t0) == "values") && pairp(nth(1, t0))) {
        let ts = nth(1, t0);
        let expl = xa_nth_safe(2, t0);
        xa_gtyp_strip_vec_tp_ev(head(ts), cons(vec![5, None, tail(ts), expl], kstk))
    } else if al_truthy(&(xa_gtyp_or_p(t0))) {
        let ms = nth(1, t0);
        xa_gtyp_strip_vec_tp_ev(head(ms), cons(vec![9, None, tail(ms)], kstk))
    } else if (head(t0) == "?") {
        xa_gtyp_strip_vec_tp_ev(nth(1, t0), cons(vec![6, xa_nth_safe(2, t0)], kstk))
    } else if (head(t0) == "fn") {
        let ps = nth(1, t0);
        let rt = nth(2, t0);
        let feff = xa_gtyp_fn_eff(t0);
        if ps.is_none() {
            xa_gtyp_strip_vec_tp_ev(rt, cons(vec![2, None, feff], kstk))
        } else {
            xa_gtyp_strip_vec_tp_ev(head(ps), cons(vec![1, None, tail(ps), rt, feff], kstk))
        }
    } else if (head(t0) == "u") {
        xa_gtyp_strip_vec_tp_ev(nth(1, t0), cons(vec![3, nth(2, t0)], kstk))
    } else if (head(t0) == "vn") {
        xa_gtyp_strip_vec_tp_ev(nth(2, t0), cons(vec![10, nth(1, t0), nth(3, t0), xa_nth_safe(4, t0)], kstk))
    } else {
        xa_gtyp_strip_vec_tp_cont(t0, kstk)
    }
}

/// Continuation dispatcher for `xa-gtyp-strip-vec-tp-ev`.
pub fn xa_gtyp_strip_vec_tp_cont(val: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(3, fr));
            let rest = nth(4, fr);
            let lits = nth(5, fr);
            if rest.is_none() {
                let rargs = reverse(ndone);
                if pairp(lits) {
                    xa_gtyp_strip_vec_tp_ev(head(lits), cons(vec![7, nth(1, fr), nth(2, fr), rargs, None, tail(lits)], rem))
                } else if (!lits.is_none()) {
                    xa_gtyp_strip_vec_tp_cont(vec![nth(1, fr), nth(2, fr), rargs, lits], rem)
                } else {
                    xa_gtyp_strip_vec_tp_cont(vec![nth(1, fr), nth(2, fr), rargs], rem)
                }
            } else {
                xa_gtyp_strip_vec_tp_ev(head(rest), cons(vec![0, nth(1, fr), nth(2, fr), ndone, tail(rest), lits], rem))
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(1, fr));
            let rest = nth(2, fr);
            if rest.is_none() {
                xa_gtyp_strip_vec_tp_ev(nth(3, fr), cons(vec![2, reverse(ndone), nth(4, fr)], rem))
            } else {
                xa_gtyp_strip_vec_tp_ev(head(rest), cons(vec![1, ndone, tail(rest), nth(3, fr), nth(4, fr)], rem))
            }
        } else if (kind == 2) {
            xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), rem)
        } else if (kind == 3) {
            xa_gtyp_strip_vec_tp_ev(nth(1, fr), cons(vec![4, val], rem))
        } else if (kind == 4) {
            xa_gtyp_strip_vec_tp_cont(vec!["u", nth(1, fr), val], rem)
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let rest = nth(2, fr);
            let expl = nth(3, fr);
            if rest.is_none() {
                xa_gtyp_strip_vec_tp_cont(if al_truthy(&(expl)) {
                    vec!["values", reverse(ndone), true]
                } else {
                    vec!["values", reverse(ndone)]
                }, rem)
            } else {
                xa_gtyp_strip_vec_tp_ev(head(rest), cons(vec![5, ndone, tail(rest), expl], rem))
            }
        } else if (kind == 6) {
            xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), rem)
        } else if (kind == 7) {
            let ndone = cons(val, nth(4, fr));
            let rest = nth(5, fr);
            if rest.is_none() {
                xa_gtyp_strip_vec_tp_cont(vec![nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)], rem)
            } else {
                xa_gtyp_strip_vec_tp_ev(head(rest), cons(vec![7, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(rest)], rem))
            }
        } else if (kind == 9) {
            let ndone = cons(val, nth(1, fr));
            let rest = nth(2, fr);
            if rest.is_none() {
                xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_or(reverse(ndone)), rem)
            } else {
                xa_gtyp_strip_vec_tp_ev(head(rest), cons(vec![9, ndone, tail(rest)], rem))
            }
        } else if (kind == 10) {
            xa_gtyp_strip_vec_tp_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), rem)
        } else {
            let ndone = cons(val, nth(2, fr));
            let rest = nth(3, fr);
            if rest.is_none() {
                xa_gtyp_strip_vec_tp_cont(vec!["h", nth(1, fr), reverse(ndone)], rem)
            } else {
                xa_gtyp_strip_vec_tp_ev(head(rest), cons(vec![8, nth(1, fr), ndone, tail(rest)], rem))
            }
        }
    }
}

/// Strips flow-sensitive `"vec"` refinements from rigid `"tp"` parameters before storing into `subst` or containers,
/// together with the element types a heterogeneous list literal records: a type variable or container slot
/// may later hold other lists, which those element types would not cover.
pub fn xa_gtyp_strip_vec_tp(tp: Val) -> Val {
    if (!pairp(tp)) {
        tp
    } else if ((head(tp) == "h") && (nth(1, tp) == "list")) {
        if tail(tail(tp)).is_none() {
            tp
        } else {
            vec!["h", "list"]
        }
    } else if al_truthy(&(xa_gtyp_vec_tp_p(tp))) {
        vec!["tp", nth(1, tp)]
    } else if al_truthy(&(xa_gtyp_has_vec_tp_p(vec![tp]))) {
        xa_gtyp_strip_vec_tp_ev(tp, None)
    } else {
        tp
    }
}

/// Unifies a length-indexed vector term against its partner, enforcing the one-way widening of the feature:
/// `(vec T N)` flows into `(vec T)` / `vec` / an N-element tuple (and a packed `(f64-vec N)` into `f64-vec`),
/// an exactly N-element vector literal flows into `(vec T N)`, and every other pairing (reverse widening or a
/// mismatched length) is rejected so a length index is never invented or silently dropped.
pub fn xa_gtyp_unify_vn(t1: Val, t2: Val, rem: Val, subst: Val, n: Val) -> Val {
    if (al_truthy(&(xa_gtyp_vn_p(t1))) && al_truthy(&(xa_gtyp_vn_p(t2)))) {
        if ((nth(1, t1) == nth(1, t2)) && (nth(3, t1) == nth(3, t2))) {
            if al_truthy(&(xa_gtyp_cov_arg_ok_p(nth(2, t1), nth(2, t2), subst))) {
                xa_gtyp_unify_loop_n(cons(cons(nth(2, t1), nth(2, t2)), rem), subst, n)
            } else {
                cons(None, subst)
            }
        } else {
            cons(None, subst)
        }
    } else if al_truthy(&(xa_gtyp_vn_p(t1))) {
        if (t2 == nth(1, t1)) {
            xa_gtyp_unify_loop_n(rem, subst, n)
        } else if ((nth(1, t1) == "vec") &&
            pairp(t2) &&
            (head(t2) == "g") &&
            (nth(1, t2) == "vec") &&
            (xa_list_len(nth(2, t2)) == 1)) {
            if al_truthy(&(xa_gtyp_cov_arg_ok_p(nth(2, t1), head(nth(2, t2)), subst))) {
                xa_gtyp_unify_loop_n(cons(cons(nth(2, t1), head(nth(2, t2))), rem), subst, n)
            } else {
                cons(None, subst)
            }
        } else if ((nth(1, t1) == "vec") &&
            pairp(t2) &&
            (head(t2) == "g") &&
            (nth(1, t2) == "tuple") &&
            (xa_list_len(nth(2, t2)) == nth(3, t1))) {
            xa_gtyp_unify_loop_n(xa_gtyp_push_one_to_all(nth(2, t1), nth(2, t2), rem), subst, n)
        } else {
            cons(None, subst)
        }
    } else if (nth(1, t2) == "vec").is_none() {
        cons(None, subst)
    } else if (pairp(t1) &&
        (head(t1) == "h") &&
        (nth(1, t1) == "vec") &&
        (xa_list_len(xa_nth_safe(2, t1)) == nth(3, t2))) {
        xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(xa_nth_safe(2, t1), nth(2, t2), rem), subst, n)
    } else if (pairp(t1) &&
        (head(t1) == "g") &&
        (nth(1, t1) == "tuple") &&
        (xa_list_len(nth(2, t1)) == nth(3, t2))) {
        xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(nth(2, t1), nth(2, t2), rem), subst, n)
    } else if (pairp(t1) &&
        (head(t1) == "g") &&
        (nth(1, t1) == "vec") &&
        (xa_list_len(nth(2, t1)) == 1) &&
        (xa_gtyp_vec_lit_len(t1) == nth(3, t2))) {
        if al_truthy(&(xa_gtyp_cov_arg_ok_p(head(nth(2, t1)), nth(2, t2), subst))) {
            xa_gtyp_unify_loop_n(cons(cons(head(nth(2, t1)), nth(2, t2)), rem), subst, n)
        } else {
            cons(None, subst)
        }
    } else {
        cons(None, subst)
    }
}

/// Statically known element count of an inferred `(vec ...)` literal term (`'empty` marks the zero-element
/// literal), or `nil` when the term carries no literal element list.
pub fn xa_gtyp_vec_lit_len(t0: Val) -> Val {
    let lits = xa_nth_safe(3, t0);
    if pairp(lits) {
        xa_list_len(lits)
    } else if al_eq(lits, sym("empty")) {
        0
    } else {
        None
    }
}

/// Explicit-stack HM + gradual + subtyping unifier (`car` = actual, `cdr` = expected) supporting `any`, `"nil"`,
/// nullable `"?"`, `"values"`, `"tuple"`, `"future"`, `"fn"` sub-effecting, `"uv"`, `"tp"`, structs, and `"h"`.
pub fn xa_gtyp_unify_loop(stk: Val, subst: Val) -> Val {
    xa_gtyp_unify_loop_n(stk, subst, 0)
}

/// Worker of `xa-gtyp-unify-loop` threading the processed-pair count `n` (bounded by 4x `xa-gtyp-size-lim`); a uv
/// unified with a heterogeneous slot `"__het__"` binds to `any`, so the marker never escapes as a type. Gradual
/// `any`, bare `fn` and bare container names stay compatible with everything except a definite effect claim. A bound
/// uv whose binding has a bottom slot is rebound once a pair puts a type against that slot (`xa-gtyp-bot-rebind-p`), and
/// a heterogeneous vector literal type's recorded slots take in only matching slots (`xa-gtyp-unify-het-slots`).
pub fn xa_gtyp_unify_loop_n(stk: Val, subst: Val, n0: Val) -> Val {
    if stk.is_none() {
        cons(true, subst)
    } else {
        let pr = head(stk);
        let rem = tail(stk);
        let n = (n0 + 1);
        let _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()));
        let t1 = xa_gtyp_deref(head(pr), subst);
        let t2 = xa_gtyp_deref(tail(pr), subst);
        if al_eq(t1, sym("xa-gtyp-inv-recheck")) {
            if al_truthy(&(xa_gtyp_inv_args_claim_ok_p(nth(0, t2), nth(1, t2), nth(2, t2), nth(3, t2), subst))) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else {
                cons(None, subst)
            }
        } else if al_eq(t1, sym("xa-gtyp-bot-rebind")) {
            let key = xa_gtyp_uv_key(nth(1, t2));
            let nb = xa_gtyp_resolve_eval(xa_gtyp_bot_narrow(nth(2, t2), nth(3, t2), subst), subst, None);
            let s1 = xa_avl_put(key, nb, subst);
            xa_gtyp_unify_loop_n(rem, (if al_truthy(&(xa_gtyp_has_bot_p(nb, s1))) { xa_gtyp_rigid_mark(key, s1) } else { s1 }), n)
        } else if ((!(t1 == "__err__")) &&
            (!(pairp(t1) && (head(t1) == "uv"))) &&
            (!(xa_gtyp_flex_bot_key(tail(pr), subst)).is_none()) &&
            (xa_gtyp_occurs_p(nth(1, xa_gtyp_uv_chain_end(tail(pr), subst)), vec![t1], subst)).is_none()) {
            let key = xa_gtyp_flex_bot_key(tail(pr), subst);
            let nb = xa_gtyp_resolve_eval(xa_gtyp_bot_fill(t1, t2, subst), subst, None);
            xa_gtyp_unify_loop_n(cons(cons(t1, nb), rem), xa_avl_put(key, nb, subst), n)
        } else if (pairp(tail(pr)) &&
            (head(tail(pr)) == "uv") &&
            al_truthy(&(xa_gtyp_rigid_raw_p(tail(pr), subst))) &&
            al_truthy(&(xa_gtyp_bot_sink_bad_p(t1, t2, subst)))) {
            cons(None, subst)
        } else if al_truthy(&(xa_gtyp_bot_rebind_p(head(pr), t2, t1, subst))) {
            xa_gtyp_unify_loop_n(cons(cons(t1, t2), xa_gtyp_bot_rebind_push(pr, t1, t2, subst, rem)), subst, n)
        } else if al_eq(t1, sym("xa-gtyp-eff-cov")) {
            xa_gtyp_unify_eff_cov(t2, rem, subst, n)
        } else if (t1.is_none() &&
            (!t2.is_none()) &&
            (!(pairp(t2) && (head(t2) == "eff"))) &&
            al_truthy(&(xa_gtyp_eff_cast_bad_p(t2, xa_gtyp_absorb_unk_deep(tail(pr), subst))))) {
            cons(None, subst)
        } else if (t2.is_none() &&
            pairp(t1) &&
            (head(t1) == "eff") &&
            (xa_gtyp_evars_has_euv_p(nth(2, t1))).is_none()) {
            cons(None, subst)
        } else if (t2.is_none() && al_truthy(&(xa_gtyp_eff_claim_neg_p(t1, subst)))) {
            cons(None, subst)
        } else if (t1.is_none() && pairp(t2) && (!(head(t2) == "eff"))) {
            xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(tail(pr), subst), n)
        } else if ((t2 == "__err__") && pairp(t1) && (head(t1) == "uv")) {
            xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t1)), "__err__", subst), n)
        } else if (t1.is_none() || t2.is_none() || (t1 == "__err__") || (t2 == "__err__")) {
            xa_gtyp_unify_loop_n(rem, subst, n)
        } else if (pairp(t1) && (head(t1) == "uv")) {
            if (pairp(t2) && (head(t2) == "uv") && (nth(1, t1) == nth(1, t2))) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else if (t2 == "__het__") {
                xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t1)), None, subst), n)
            } else if al_truthy(&(xa_gtyp_occurs_p(nth(1, t1), vec![t2], subst))) {
                cons(None, subst)
            } else {
                let s1 = xa_avl_put(xa_gtyp_uv_key(nth(1, t1)), xa_gtyp_strip_vec_tp(t2), subst);
                xa_gtyp_unify_loop_n(rem, if al_truthy(&(xa_gtyp_has_bot_p(t2, subst))) {
                    xa_gtyp_rigid_mark(xa_gtyp_uv_key(nth(1, t1)), s1)
                } else {
                    s1
                }, n)
            }
        } else if (pairp(t2) && (head(t2) == "uv")) {
            if (t1 == "__het__") {
                xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t2)), None, subst), n)
            } else if al_truthy(&(xa_gtyp_occurs_p(nth(1, t2), vec![t1], subst))) {
                cons(None, subst)
            } else {
                xa_gtyp_unify_loop_n(rem, xa_avl_put(xa_gtyp_uv_key(nth(1, t2)), xa_gtyp_strip_vec_tp(t1), subst), n)
            }
        } else if (t1 == "nil") {
            if ((t2 == "nil") || (t2 == "bool") || (t2 == "list")) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else if (pairp(t2) && (head(t2) == "?")) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else if (pairp(t2) && ((head(t2) == "g") || (head(t2) == "h")) && (nth(1, t2) == "list")) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else if (pairp(t2) && (head(t2) == "u")) {
                xa_gtyp_unify_loop_n(cons(cons(t1, nth(1, t2)), cons(cons(t1, nth(2, t2)), rem)), subst, n)
            } else if al_truthy(&(xa_gtyp_or_p(t2))) {
                if al_truthy(&(xa_gtyp_or_nil_ok_p(nth(1, t2)))) {
                    xa_gtyp_unify_loop_n(rem, subst, n)
                } else {
                    cons(None, subst)
                }
            } else {
                cons(None, subst)
            }
        } else if (t2 == "nil") {
            cons(None, subst)
        } else if (pairp(t2) && (head(t2) == "?")) {
            if (pairp(t1) && (head(t1) == "?")) {
                xa_gtyp_unify_loop_n(cons(cons(nth(1, t1), nth(1, t2)), rem), subst, n)
            } else {
                xa_gtyp_unify_loop_n(cons(cons(t1, nth(1, t2)), rem), subst, n)
            }
        } else if (pairp(t1) && (head(t1) == "?")) {
            cons(None, subst)
        } else if al_truthy(&(xa_gtyp_or_p(t1))) {
            if al_truthy(&(xa_gtyp_or_p(t2))) {
                let r = xa_gtyp_unify_or_all(nth(1, t1), nth(1, t2), subst, n);
                if al_truthy(&(head(r))) {
                    xa_gtyp_unify_loop_n(rem, tail(r), n)
                } else {
                    cons(None, subst)
                }
            } else {
                let r = xa_gtyp_unify_or_every(nth(1, t1), t2, subst, n);
                if al_truthy(&(head(r))) {
                    xa_gtyp_unify_loop_n(rem, tail(r), n)
                } else {
                    cons(None, subst)
                }
            }
        } else if al_truthy(&(xa_gtyp_or_p(t2))) {
            let r = xa_gtyp_unify_or_some(t1, nth(1, t2), subst, n);
            if al_truthy(&(head(r))) {
                xa_gtyp_unify_loop_n(rem, tail(r), n)
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) && (head(t1) == "eff") && pairp(t2) && (head(t2) == "eff")) {
            if (al_truthy(&(xa_gtyp_eff_sub_p(t1, t2))) && al_truthy(&(xa_gtyp_eff_sub_p(t2, t1)))) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else {
                cons(None, subst)
            }
        } else if ((pairp(t1) && (head(t1) == "eff")) || (pairp(t2) && (head(t2) == "eff"))) {
            cons(None, subst)
        } else if (al_truthy(&(xa_gtyp_vn_p(t1))) || al_truthy(&(xa_gtyp_vn_p(t2)))) {
            let r = xa_gtyp_unify_vn(t1, t2, rem, subst, n);
            if al_truthy(&(head(r))) {
                r
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) && (head(t1) == "values") && pairp(t2) && (head(t2) == "values")) {
            if (xa_list_len(nth(1, t1)) == xa_list_len(nth(1, t2))) {
                xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(nth(1, t1), nth(1, t2), rem), subst, n)
            } else {
                cons(None, subst)
            }
        } else if ((pairp(t1) && (head(t1) == "values")) || (pairp(t2) && (head(t2) == "values"))) {
            cons(None, subst)
        } else if (stringp(t1) && stringp(t2)) {
            if (t1 == t2) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else if al_truthy(&(xa_gtyp_num_widen_ok_p(t1, t2))) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else if ((t1 == "vec") &&
                al_truthy(&(xa_typ_is_struct_p(t2))) &&
                al_truthy(&(xa_gtyp_nom_claim_p(t2, subst)))) {
                cons(None, subst)
            } else if ((al_truthy(&(xa_typ_is_struct_p(t1))) && (t2 == "vec")) ||
                (al_truthy(&(xa_typ_is_struct_p(t2))) && (t1 == "vec")) ||
                ((t1 == "list") && (t2 == "pair")) ||
                ((t1 == "pair") && (t2 == "list"))) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) && (head(t1) == "h") && pairp(t2) && (head(t2) == "h")) {
            if (nth(1, t1) == nth(1, t2)).is_none() {
                cons(None, subst)
            } else if al_truthy(&(xa_gtyp_het_vec_slots_p(t2))) {
                xa_gtyp_unify_het_slots(xa_nth_safe(2, t1), t2, rem, subst, n)
            } else if xa_gtyp_het_list_elems_p(t2).is_none() {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else if al_truthy(&(xa_gtyp_het_list_elems_p(t1))) {
                let r = xa_gtyp_unify_or_all(nth(2, t1), nth(2, t2), subst, n);
                if al_truthy(&(head(r))) {
                    xa_gtyp_unify_loop_n(rem, tail(r), n)
                } else {
                    cons(None, subst)
                }
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) && (head(t1) == "h") && stringp(t2)) {
            if al_truthy(&(xa_gtyp_het_compat_str_p(t1, t2))) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else {
                cons(None, subst)
            }
        } else if (stringp(t1) && pairp(t2) && (head(t2) == "h")) {
            if (xa_gtyp_het_compat_str_p(t2, t1)).is_none() {
                cons(None, subst)
            } else if al_truthy(&(xa_gtyp_het_vec_slots_p(t2))) {
                xa_gtyp_unify_het_slots(None, t2, rem, subst, n)
            } else {
                xa_gtyp_unify_loop_n(rem, subst, n)
            }
        } else if (pairp(t1) && (head(t1) == "h") && pairp(t2) && (head(t2) == "g")) {
            if ((nth(1, t1) == "vec") && (nth(1, t2) == "tuple")) {
                let lits = xa_nth_safe(2, t1);
                let es = nth(2, t2);
                if (pairp(lits) && (xa_list_len(lits) == xa_list_len(es))) {
                    xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(lits, es, rem), subst, n)
                } else {
                    cons(None, subst)
                }
            } else if al_truthy(&(xa_gtyp_het_or_elem_p(t1, t2, subst))) {
                xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(nth(2, t1), head(nth(2, t2)), rem), subst, n)
            } else if al_truthy(&(xa_gtyp_het_compat_g_p(t1, t2, subst))) {
                if pairp(xa_nth_safe(3, t2)) {
                    xa_gtyp_unify_lit_slots(xa_nth_safe(2, t1), nth(3, t2), t2, rem, subst, n)
                } else {
                    xa_gtyp_unify_loop_n(rem, subst, n)
                }
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) && (head(t1) == "g") && pairp(t2) && (head(t2) == "h")) {
            if (xa_gtyp_het_compat_g_p(t2, t1, subst)).is_none() {
                cons(None, subst)
            } else if al_truthy(&(xa_gtyp_het_vec_slots_p(t2))) {
                xa_gtyp_unify_het_slots(xa_nth_safe(3, t1), t2, rem, subst, n)
            } else {
                xa_gtyp_unify_loop_n(rem, subst, n)
            }
        } else if (pairp(t1) && ((head(t1) == "g") || (head(t1) == "m")) && stringp(t2)) {
            if al_truthy(&(xa_gtyp_gradual_compat_p(t1, t2))) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else {
                cons(None, subst)
            }
        } else if (stringp(t1) && pairp(t2) && ((head(t2) == "g") || (head(t2) == "m"))) {
            if (al_truthy(&(xa_gtyp_gradual_compat_p(t2, t1))) &&
                (xa_gtyp_eff_cast_bad_p(t2, subst)).is_none()) {
                xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) && (head(t1) == "u")) {
            xa_gtyp_unify_loop_n(cons(cons(nth(1, t1), t2), cons(cons(nth(2, t1), t2), rem)), subst, n)
        } else if (pairp(t2) && (head(t2) == "u")) {
            xa_gtyp_unify_loop_n(cons(cons(t1, nth(1, t2)), cons(cons(t1, nth(2, t2)), rem)), subst, n)
        } else if (pairp(t1) && (head(t1) == "fn") && (t2 == "fn")) {
            if al_truthy(&(xa_gtyp_eff_claim_neg_p(t1, subst))) {
                cons(None, subst)
            } else {
                xa_gtyp_unify_loop_n(rem, subst, n)
            }
        } else if ((t1 == "fn") && pairp(t2) && (head(t2) == "fn")) {
            if al_truthy(&(xa_gtyp_eff_cast_bad_p(t2, subst))) {
                cons(None, subst)
            } else {
                xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)
            }
        } else if (pairp(t1) && (head(t1) == "fn") && pairp(t2) && (head(t2) == "fn")) {
            if ((xa_list_len(nth(1, t1)) == xa_list_len(nth(1, t2))) &&
                al_truthy(&(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(t1), xa_gtyp_fn_eff(t2)))) &&
                (xa_gtyp_bot_sinks_bad_p(nth(1, t2), nth(1, t1), subst)).is_none()) {
                xa_gtyp_unify_loop_n(cons(cons(nth(2, t1), nth(2, t2)), xa_gtyp_push_pairs(nth(1, t2), nth(1, t1), rem)), subst, n)
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) && pairp(t2) && (head(t1) == "tp") && (head(t2) == "tp")) {
            if (nth(1, t1) == nth(1, t2)) {
                xa_gtyp_unify_loop_n(rem, subst, n)
            } else {
                cons(None, subst)
            }
        } else if (pairp(t1) &&
            pairp(t2) &&
            ((head(t1) == "g") || (head(t1) == "m")) &&
            ((head(t2) == "g") || (head(t2) == "m"))) {
            if ((nth(1, t1) == nth(1, t2)) && (xa_list_len(nth(2, t1)) == xa_list_len(nth(2, t2)))) {
                let mode = xa_gtyp_inv_mode(nth(1, t1));
                if al_truthy(&(xa_gtyp_inv_args_claim_ok_p(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst))) {
                    if pairp(xa_nth_safe(3, t2)) {
                        xa_gtyp_unify_lit_slots(xa_nth_safe(3, t1), nth(3, t2), t2, xa_gtyp_push_g_args(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, 0, xa_gtyp_inv_recheck_push(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, rem)), subst, n)
                    } else {
                        xa_gtyp_unify_loop_n(xa_gtyp_push_g_args(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, 0, xa_gtyp_inv_recheck_push(nth(1, t1), mode, nth(2, t1), nth(2, t2), subst, rem)), subst, n)
                    }
                } else {
                    cons(None, subst)
                }
            } else if ((nth(1, t1) == "vec") && (nth(1, t2) == "tuple")) {
                let lits = xa_nth_safe(3, t1);
                let es = nth(2, t2);
                if (pairp(lits) && (xa_list_len(lits) == xa_list_len(es))) {
                    xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(lits, es, rem), subst, n)
                } else {
                    cons(None, subst)
                }
            } else if ((nth(1, t1) == "tuple") && (nth(1, t2) == "vec") && (xa_list_len(nth(2, t2)) == 1)) {
                xa_gtyp_unify_loop_n(xa_gtyp_push_all_to_one(nth(2, t1), head(nth(2, t2)), rem), subst, n)
            } else if ((nth(1, t1) == "list") &&
                (xa_list_len(nth(2, t1)) == 1) &&
                (nth(1, t2) == "pair") &&
                (xa_list_len(nth(2, t2)) == 2)) {
                xa_gtyp_unify_loop_n(cons(cons(nth(0, nth(2, t1)), nth(0, nth(2, t2))), cons(cons(t1, nth(1, nth(2, t2))), rem)), subst, n)
            } else if ((nth(1, t2) == "list") &&
                (xa_list_len(nth(2, t2)) == 1) &&
                (nth(1, t1) == "pair") &&
                (xa_list_len(nth(2, t1)) == 2)) {
                xa_gtyp_unify_loop_n(cons(cons(nth(0, nth(2, t1)), nth(0, nth(2, t2))), cons(cons(nth(1, nth(2, t1)), t2), rem)), subst, n)
            } else {
                cons(None, subst)
            }
        } else {
            cons(None, subst)
        }
    }
}

/// Wave-T11 covariant-effect arm of `xa-gtyp-unify-loop-n`: a definite effect pair passes when the actual set is a
/// subset of the expected one, and anything else falls back to the invariant unify path.
pub fn xa_gtyp_unify_eff_cov(t2: Val, rem: Val, subst: Val, n: Val) -> Val {
    let ea = xa_gtyp_deref(head(t2), subst);
    let eb = xa_gtyp_deref(tail(t2), subst);
    if (pairp(ea) && (head(ea) == "eff") && pairp(eb) && (head(eb) == "eff")) {
        if al_truthy(&(xa_gtyp_eff_sub_p(ea, eb))) {
            xa_gtyp_unify_loop_n(rem, subst, n)
        } else {
            cons(None, subst)
        }
    } else {
        xa_gtyp_unify_loop_n(cons(cons(ea, eb), rem), subst, n)
    }
}

/// Unifies an actual vector whose literal slot types are `ls1` (nil when unknown) against the heterogeneous vector
/// literal type `t2`, whose recorded slots a tuple check reads as exact claims: equal-length slots pair up, other
/// recorded slots fail, and unknown slots pass only when no slot of `t2` makes a definite effect claim
/// (`xa-gtyp-eff-cast-bad-p`), binding `t2`'s open variables to `any` like any other unknown actual.
pub fn xa_gtyp_unify_het_slots(ls1: Val, t2: Val, rem: Val, subst: Val, n: Val) -> Val {
    if (pairp(ls1) && (xa_list_len(ls1) == xa_list_len(nth(2, t2)))) {
        xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(ls1, nth(2, t2), rem), subst, n)
    } else if pairp(ls1) {
        cons(None, subst)
    } else if al_truthy(&(xa_gtyp_eff_cast_bad_p(t2, subst))) {
        cons(None, subst)
    } else {
        xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)
    }
}

/// Unifies the recorded literal slot types `ls1` of an actual vector (nil when unknown) against the recorded slots `ls2`
/// of an expected `("g" "vec" (E) ls2)` term `t2` (exact per-slot claims a tuple check reads): equal-length slots pair
/// up, other recorded slots fail, and unknown slots pass only when no slot makes a claim (`xa-gtyp-claim-bot-p`).
pub fn xa_gtyp_unify_lit_slots(ls1: Val, ls2: Val, t2: Val, rem: Val, subst: Val, n: Val) -> Val {
    if (pairp(ls1) && (xa_list_len(ls1) == xa_list_len(ls2))) {
        xa_gtyp_unify_loop_n(xa_gtyp_push_pairs(ls1, ls2, rem), subst, n)
    } else if pairp(ls1) {
        cons(None, subst)
    } else if al_truthy(&(xa_gtyp_claim_bot_p(ls2, subst))) {
        cons(None, subst)
    } else {
        xa_gtyp_unify_loop_n(rem, xa_gtyp_absorb_unk_deep(t2, subst), n)
    }
}

/// True when the raw term `r` is a bound unification variable whose chain end is rigid (`xa-gtyp-rigid-key-p`).
pub fn xa_gtyp_rigid_raw_p(r: Val, subst: Val) -> Val {
    if (!(subst.get(xa_gtyp_uv_key(nth(1, r)))).is_none()) {
        xa_gtyp_rigid_key_p(xa_gtyp_uv_key(nth(1, xa_gtyp_uv_chain_end(r, subst))), subst)
    } else {
        None
    }
}

/// True when a value of type `a` flowing into a receiver of type `e` would put a value into one of `e`'s bottom slots:
/// a `"__err__"` receiver slot met by anything but bottom or an open variable (which binds to it), followed through
/// matching constructors, with a function's parameters flowing back the other way. Such a receiver is RIGID (a
/// function's parameter, a rigid binding): its body or users assumed the slot empty, so the value must be refused.
/// Never inside a bottom-flag probe (`" ?probe"`, `xa-gtyp-probe-body`), whose parameters are bottom by construction.
pub fn xa_gtyp_bot_sink_bad_p(a: Val, e: Val, subst: Val) -> Val {
    if (subst.get(" ?probe")).is_none() {
        xa_gtyp_bot_sink_loop(vec![cons(a, e)], subst, 0, None)
    } else {
        None
    }
}

/// True when some argument type of `as` would put a value into a bottom slot of the matching receiver type in `es`.
pub fn xa_gtyp_bot_sinks_bad_p(as_: Val, es: Val, subst: Val) -> Val {
    if (pairp(as_).is_none() || pairp(es).is_none()) {
        None
    } else if al_truthy(&(xa_gtyp_bot_sink_bad_p(head(as_), head(es), subst))) {
        true
    } else {
        xa_gtyp_bot_sinks_bad_p(tail(as_), tail(es), subst)
    }
}

/// Worker of `xa-gtyp-bot-sink-bad-p` over `(source . receiver)` pairs aligned structurally; mismatched shapes stop the
/// walk there (the unifier itself decides whether they fit).
pub fn xa_gtyp_bot_sink_loop(stk: Val, subst: Val, n: Val, seen: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let ra = head(head(stk));
        let re = tail(head(stk));
        let mk = if ((pairp(ra) && (head(ra) == "uv")) || (pairp(re) && (head(re) == "uv"))) {
            concat((if pairp(ra) { nth(1, ra) } else { ra }).to_string(), concat("|", (if pairp(re) { nth(1, re) } else { re }).to_string()))
        } else {
            None
        };
        let dup = ((!mk.is_none()) && (!(xa_sb_has_p(mk, seen)).is_none()));
        let seen_2 = (if mk.is_none() { seen } else { xa_avl_put(mk, true, seen) });
        let a = (if al_truthy(&(dup)) { None } else { xa_gtyp_deref(ra, subst) });
        let e = (if al_truthy(&(dup)) { "__ok__" } else { xa_gtyp_deref(re, subst) });
        let rem = tail(stk);
        if (n > (4 * xa_gtyp_size_lim())) {
            true
        } else if al_truthy(&(dup)) {
            xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)
        } else if (e == "__err__") {
            if ((a == "__err__") || (pairp(a) && (head(a) == "uv"))) {
                xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)
            } else {
                true
            }
        } else if (pairp(e) &&
            (a.is_none() || (stringp(a) && (!(a == "nil")) && (!(a == "__err__")))) &&
            al_truthy(&(xa_gtyp_bot_pos_loop(vec![cons(e, true)], subst, 1, None)))) {
            true
        } else if (pairp(a).is_none() || pairp(e).is_none()) {
            xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)
        } else if (head(e) == "?") {
            xa_gtyp_bot_sink_loop(cons(cons((if (head(a) == "?") { nth(1, a) } else { a }), nth(1, e)), rem), subst, (n + 1), seen_2)
        } else if (((head(a) == "g") || (head(a) == "m")) &&
            ((head(e) == "g") || (head(e) == "m")) &&
            (nth(1, a) == nth(1, e)) &&
            (xa_list_len(nth(2, a)) == xa_list_len(nth(2, e)))) {
            let la = xa_nth_safe(3, a);
            let le = xa_nth_safe(3, e);
            let r1 = if (pairp(la) && pairp(le) && (xa_list_len(la) == xa_list_len(le))) {
                xa_gtyp_push_pairs(la, le, rem)
            } else {
                rem
            };
            xa_gtyp_bot_sink_loop(xa_gtyp_push_g_args(nth(1, a), xa_gtyp_inv_mode(nth(1, a)), nth(2, a), nth(2, e), subst, 0, r1), subst, (n + 1), seen_2)
        } else if ((head(a) == "fn") && (head(e) == "fn") && (xa_list_len(nth(1, a)) == xa_list_len(nth(1, e)))) {
            xa_gtyp_bot_sink_loop(cons(cons(nth(2, a), nth(2, e)), xa_gtyp_push_pairs(nth(1, e), nth(1, a), rem)), subst, (n + 1), seen_2)
        } else if ((head(a) == "values") &&
            (head(e) == "values") &&
            (xa_list_len(nth(1, a)) == xa_list_len(nth(1, e)))) {
            xa_gtyp_bot_sink_loop(xa_gtyp_push_pairs(nth(1, a), nth(1, e), rem), subst, (n + 1), seen_2)
        } else if (al_truthy(&(xa_gtyp_vn_p(a))) && al_truthy(&(xa_gtyp_vn_p(e)))) {
            xa_gtyp_bot_sink_loop(cons(cons(nth(2, a), nth(2, e)), rem), subst, (n + 1), seen_2)
        } else if ((head(a) == "h") &&
            (head(e) == "h") &&
            pairp(xa_nth_safe(2, a)) &&
            pairp(xa_nth_safe(2, e)) &&
            (xa_list_len(nth(2, a)) == xa_list_len(nth(2, e)))) {
            xa_gtyp_bot_sink_loop(xa_gtyp_push_pairs(nth(2, a), nth(2, e), rem), subst, (n + 1), seen_2)
        } else {
            xa_gtyp_bot_sink_loop(rem, subst, (n + 1), seen_2)
        }
    }
}

/// Tries to unify actual type `t1` against each member of a closed union until one succeeds, returning
/// `(ok . subst)`; failed attempts never leak their bindings because `subst` is persistent, and the shared
/// step count `n` bounds the search.
pub fn xa_gtyp_unify_or_some(t1: Val, ms: Val, subst: Val, n: Val) -> Val {
    if ms.is_none() {
        cons(None, subst)
    } else {
        let _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()));
        let r = xa_gtyp_unify_loop_n(vec![cons(t1, head(ms))], subst, n);
        if al_truthy(&(head(r))) {
            r
        } else {
            xa_gtyp_unify_or_some(t1, tail(ms), subst, (n + 1))
        }
    }
}

/// Checks that every member of an actual closed union is accepted by some member of the expected union.
pub fn xa_gtyp_unify_or_all(ss: Val, ms: Val, subst: Val, n: Val) -> Val {
    if ss.is_none() {
        cons(true, subst)
    } else {
        let r = xa_gtyp_unify_or_some(head(ss), ms, subst, n);
        if al_truthy(&(head(r))) {
            xa_gtyp_unify_or_all(tail(ss), ms, tail(r), (n + 1))
        } else {
            cons(None, subst)
        }
    }
}

/// Upcasts a closed union to one non-union expected type: sound only when every member satisfies it.
pub fn xa_gtyp_unify_or_every(ss: Val, tk: Val, subst: Val, n: Val) -> Val {
    if ss.is_none() {
        cons(true, subst)
    } else {
        let _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()));
        let r = xa_gtyp_unify_loop_n(vec![cons(head(ss), tk)], subst, n);
        if al_truthy(&(head(r))) {
            xa_gtyp_unify_or_every(tail(ss), tk, tail(r), (n + 1))
        } else {
            cons(None, subst)
        }
    }
}

/// Tests whether every member of `as` also appears in `bs` (closed unions compare as member sets, so
/// source order never matters).
pub fn xa_gtyp_or_subset_p(as_: Val, bs: Val) -> Val {
    if as_.is_none() {
        true
    } else if al_truthy(&(xa_gtyp_or_member_p(head(as_), bs))) {
        xa_gtyp_or_subset_p(tail(as_), bs)
    } else {
        None
    }
}

/// Set equality of two closed-union member lists.
pub fn xa_gtyp_or_set_eq_p(as_: Val, bs: Val) -> Val {
    (if (xa_list_len(as_) == xa_list_len(bs)) { xa_gtyp_or_subset_p(as_, bs) } else { None })
}

/// Tests for an unbound unification variable left by `xa-gtyp-deref`: inference may still bind it to any
/// type, a closed union included.
pub fn xa_gtyp_open_uv_p(d: Val) -> Val {
    (pairp(d) && (head(d) == "uv"))
}

/// Initial `(subst . next-uid)` state for one generic-checker run in module table `st0` (the uid starts at `w` under a
/// sandbox work budget `wlim`, else at 1). `subst` starts out holding `st0` itself under `" ?st0"`, so unifier guards
/// (`xa-gtyp-eff-opaque-p`) can resolve nominal struct/ADT field types without extra threading, plus the nominal
/// effect-claim table (`" ?eclaims"`) and the type parameters a generic re-check marks (`" ?efftp"`), both read by
/// `xa-gtyp-eff-claim-p`. Unification variable ids are fixnums, so the string keys never meet a binding.
pub fn xa_gtyp_init_dyn(st0: Val, wlim: Val, w: Val) -> Val {
    let gid = (if wlim.is_none() { 1 } else { w });
    if st0.is_none() {
        cons(None, gid)
    } else {
        let cl = xa_sb_get_val(" ?eclaims", st0);
        let tv = xa_sb_get_val(" ?tvar", st0);
        let mk = xa_sb_get_val(" ?efftp", st0);
        let ec = xa_sb_get_val(" ?effcov", st0);
        let s1 = xa_avl_put(" ?st0", st0, None);
        let s2 = (if cl.is_none() { s1 } else { xa_avl_put(" ?eclaims", cl, s1) });
        let s3 = (if tv.is_none() { s2 } else { xa_avl_put(" ?tvar", tv, s2) });
        let s4 = (if ec.is_none() { s3 } else { xa_avl_put(" ?effcov", ec, s3) });
        cons((if mk.is_none() { s4 } else { xa_avl_put(" ?efftp", mk, s4) }), gid)
    }
}

/// True when the substitution `subst` of a generic-checker run (`xa-gtyp-init-dyn`) belongs to a `--strict-types`
/// compile (`" ?strict_tc"` in the module table it holds under `" ?st0"`).
pub fn xa_gtyp_subst_strict_p(subst: Val) -> Val {
    let st0 = xa_sb_get_val(" ?st0", subst);
    ((!st0.is_none()) && (!(xa_sb_get_val(" ?strict_tc", st0)).is_none()))
}

/// True when string atom `s` is a known scalar or bare container name carrying no hidden effect parameter or
/// function type (`"fn"` and `"__het__"` are excluded, and unknown atoms fail closed).
pub fn xa_gtyp_eff_opaque_atom_ok_p(s: Val) -> Val {
    al_or(
        xa_str_in(s, "i64", "f64", "f32", "i32", "u8", "bool", "str", "sym", "nil", "slice", "pid"),
        || al_or(
            xa_str_in(s, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec"),
            || xa_str_in(s, "vec", "list", "pvec", "map", "pair", "tuple", "future", "__err__")
        )
    )
}

/// Builtin generic container constructors whose type arguments alone determine effect opacity.
pub fn xa_gtyp_eff_opaque_builtin_g_p(nm: Val) -> Val {
    xa_str_in(nm, "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future")
}

/// True when a nominal type's formal parameter list `tps` declares any effect parameter (leading `!`).
pub fn xa_gtyp_tparams_has_eff_p(tps: Val) -> Val {
    if tps.is_none() {
        None
    } else if (stringp(head(tps)) && (head(tps).len() > 0) && (al_at(head(tps), 0) == 33)) {
        true
    } else {
        xa_gtyp_tparams_has_eff_p(tail(tps))
    }
}

/// Maps every non-effect formal type parameter in `tps` to the effect-free scalar `"i64"` so expanding a generic
/// nominal type's body checks only concrete types introduced by its declaration (its actual type arguments are
/// checked directly on the worklist).
pub fn xa_gtyp_eff_opaque_tmap(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        acc
    } else {
        xa_gtyp_eff_opaque_tmap(tail(tps), xa_avl_put(head(tps), "i64", acc))
    }
}

/// Resolves nominal struct/ADT `nm` through `st0`'s `" ?typmeta:"` table for `xa-gtyp-eff-opaque-p`, skipping
/// already-visited names (`seen`) to terminate on recursive declarations, failing closed on missing metadata,
/// effect-parameterized headers, or unapplied generics, and returning `(opaque . (rem . seen))`.
pub fn xa_gtyp_eff_opaque_nom_expand(nm: Val, targs: Val, has_args: Val, rem: Val, st0: Val, seen: Val) -> Val {
    if al_truthy(&(xa_sb_has_p(nm, seen))) {
        cons(None, cons(rem, seen))
    } else {
        let tm = (if st0.is_none() { None } else { xa_sb_get_val(concat(" ?typmeta:", nm), st0) });
        if tm.is_none() {
            cons(true, None)
        } else if (has_args.is_none() && (nth(0, tm) > 0)) {
            cons(true, None)
        } else if al_truthy(&(xa_gtyp_tparams_has_eff_p(nth(1, tm)))) {
            cons(true, None)
        } else if (al_truthy(&(has_args)) && (xa_list_len(targs) < nth(0, tm))) {
            cons(true, None)
        } else {
            let tmap = (if al_truthy(&(has_args)) { xa_gtyp_eff_opaque_tmap(nth(1, tm), None) } else { None });
            let rawts = (if al_truthy(&(nth(3, tm))) { xa_data_vars_raw_types(nth(2, tm), None) } else { nth(2, tm) });
            let ftys = xa_gtyp_raw_list(rawts, tmap, st0, None);
            let seen1 = xa_sb_put(nm, true, seen);
            cons(None, cons(xa_rev_prepend(ftys, rem), seen1))
        }
    }
}

/// Explicit-stack structural test whether a type term may carry an effect that runtime guards cannot see: a
/// function type (bare `"fn"` or `("fn" ...)`), an effect argument (`(Router !io)` and `(Router !pure)` share one
/// runtime layout), a type/unification variable, or a nominal `struct`/`data` type whose declared fields/payloads
/// transitively reach one (resolved via `st0` with cycle detection `seen`). Walks type-AST constructors explicitly
/// (never raw cons tails) and fails closed on unknown forms or budget exhaustion, so closed-union checking stays
/// member-order-independent and blocks monomorphic struct/ADT wrappers holding effect-parameterized values.
pub fn xa_gtyp_eff_opaque_p(stk: Val, subst: Val, st0: Val, seen: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (n > (4 * xa_gtyp_size_lim())) {
            true
        } else if t0.is_none() {
            xa_gtyp_eff_opaque_p(rem, subst, st0, seen, (n + 1))
        } else if stringp(t0) {
            if al_truthy(&(xa_gtyp_eff_opaque_atom_ok_p(t0))) {
                xa_gtyp_eff_opaque_p(rem, subst, st0, seen, (n + 1))
            } else if al_truthy(&(xa_typ_is_struct_p(t0))) {
                let er = xa_gtyp_eff_opaque_nom_expand((&t0[7..t0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None, None, rem, st0, seen);
                if al_truthy(&(head(er))) {
                    true
                } else {
                    xa_gtyp_eff_opaque_p(head(tail(er)), subst, st0, tail(tail(er)), (n + 1))
                }
            } else {
                true
            }
        } else if pairp(t0).is_none() {
            true
        } else if al_truthy(&(xa_str_in(head(t0), "eff", "tp", "uv", "fn", "poly"))) {
            true
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let nm = nth(1, t0);
            let targs = nth(2, t0);
            let lits = xa_nth_safe(3, t0);
            let s1 = xa_rev_prepend(targs, (if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }));
            if al_truthy(&(xa_gtyp_eff_opaque_builtin_g_p(nm))) {
                xa_gtyp_eff_opaque_p(s1, subst, st0, seen, (n + 1))
            } else {
                let er = xa_gtyp_eff_opaque_nom_expand(nm, targs, true, s1, st0, seen);
                if al_truthy(&(head(er))) {
                    true
                } else {
                    xa_gtyp_eff_opaque_p(head(tail(er)), subst, st0, tail(tail(er)), (n + 1))
                }
            }
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            if pairp(lits) {
                xa_gtyp_eff_opaque_p(xa_rev_prepend(lits, rem), subst, st0, seen, (n + 1))
            } else {
                true
            }
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_eff_opaque_p(xa_rev_prepend(nth(1, t0), rem), subst, st0, seen, (n + 1))
        } else if (head(t0) == "?") {
            xa_gtyp_eff_opaque_p(cons(nth(1, t0), rem), subst, st0, seen, (n + 1))
        } else if (head(t0) == "u") {
            xa_gtyp_eff_opaque_p(cons(nth(1, t0), cons(nth(2, t0), rem)), subst, st0, seen, (n + 1))
        } else if (head(t0) == "vn") {
            xa_gtyp_eff_opaque_p(cons(nth(2, t0), rem), subst, st0, seen, (n + 1))
        } else {
            true
        }
    }
}

/// Gradual `any` (the unifier's `nil`) or an earlier `__err__` against a closed union in a container argument: `any`
/// is consistent with every type, a union included, exactly as `(pair sym i64)` meets `(pair sym any)`, unless the
/// union holds an effect-opaque member (`xa-gtyp-eff-opaque-p`), which keeps the closed-union guard.
pub fn xa_gtyp_gradual_union_ok_p(da: Val, db: Val, subst: Val) -> Val {
    let st0 = xa_sb_get_val(" ?st0", subst);
    if ((da.is_none() || (da == "__err__")) && al_truthy(&(xa_gtyp_or_p(db)))) {
        (xa_gtyp_eff_opaque_p(vec![db], subst, st0, None, 0)).is_none()
    } else if ((db.is_none() || (db == "__err__")) && al_truthy(&(xa_gtyp_or_p(da)))) {
        (xa_gtyp_eff_opaque_p(vec![da], subst, st0, None, 0)).is_none()
    } else {
        None
    }
}

/// Invariance guard for a container's type argument: a closed union may only meet an identical union
/// there, because `(map (or i64 str) V)` and `(map i64 V)` must stay distinct types. An open type variable
/// is the exception: `(get m 1)` instantiates `(map K V)`, and binding `K` to the union itself keeps both
/// sides identical, so union-keyed containers reach every generic builtin and user generic. Gradual `any`
/// meets an effect-free union in either direction (`xa-gtyp-gradual-union-ok-p`).
pub fn xa_gtyp_inv_arg_ok_p(a: Val, b: Val, subst: Val) -> Val {
    let da = xa_gtyp_deref(a, subst);
    let db = xa_gtyp_deref(b, subst);
    if (al_truthy(&(xa_gtyp_open_uv_p(da))) || al_truthy(&(xa_gtyp_open_uv_p(db)))) {
        true
    } else if al_truthy(&(xa_gtyp_gradual_union_ok_p(da, db, subst))) {
        true
    } else if (al_truthy(&(xa_gtyp_or_p(da))) && al_truthy(&(xa_gtyp_or_p(db)))) {
        xa_gtyp_or_set_eq_p(nth(1, da), nth(1, db))
    } else if al_truthy(&(xa_gtyp_or_p(da))) {
        None
    } else if al_truthy(&(xa_gtyp_or_p(db))) {
        None
    } else {
        true
    }
}

/// Element-position guard for the covariant containers `(list T)`, `(vec T)`, `(pvec T)` and `(map K V)` values:
/// a narrower actual element may flow into a wider closed union or a nullable `(? T)` whose inner type accepts it,
/// an open type variable binds to an actual union element, and an effect-free union element also flows into gradual
/// `any` (`xa-gtyp-gradual-union-ok-p`), while narrowing into a smaller union or concrete non-union element stays rejected.
pub fn xa_gtyp_cov_arg_ok_p(a: Val, b: Val, subst: Val) -> Val {
    let da = xa_gtyp_deref(a, subst);
    let db = xa_gtyp_deref(b, subst);
    if al_truthy(&(xa_gtyp_gradual_union_ok_p(da, db, subst))) {
        true
    } else if (pairp(db) && (head(db) == "?")) {
        xa_gtyp_cov_arg_ok_p(da, nth(1, db), subst)
    } else if (al_truthy(&(xa_gtyp_or_p(da))) && al_truthy(&(xa_gtyp_or_p(db)))) {
        xa_gtyp_or_subset_p(nth(1, da), nth(1, db))
    } else if (al_truthy(&(xa_gtyp_or_p(da))) && xa_gtyp_open_uv_p(db).is_none()) {
        None
    } else {
        true
    }
}

/// Order-insensitive equality of two optional effect terms (`nil` or `("eff" mask evars)`), used by invariant
/// container comparison (`(pid ...)`) so `(!e1 !e2)` and `(!e2 !e1)` denote the same effect set.
pub fn xa_gtyp_eff_eq_p(e1: Val, e2: Val) -> Val {
    if (e1.is_none() && e2.is_none()) {
        true
    } else if (e1.is_none() || e2.is_none()) {
        None
    } else {
        (if al_truthy(&(xa_gtyp_eff_sub_p(e1, e2))) { xa_gtyp_eff_sub_p(e2, e1) } else { None })
    }
}

/// Explicit-stack structural equality for invariant container arguments: `(pid M)` admits exactly one `M`,
/// so every compound (`(? T)`, `(fn ...)` with its effects, `(tuple ...)`, `(vec ...)`, `(pair ...)`,
/// `(list ...)`, `(map ...)`, `(or ...)`, `(pid ...)`, `(future ...)`, structs and ADTs) is compared
/// recursively instead of unifying with a wider or nullable partner. Gradual `any`, `__err__` and unbound
/// `("uv" ...)` slots stay open so inference can still bind them.
pub fn xa_gtyp_inv_eq_loop(stk: Val, subst: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let pr = head(stk);
        let rem = tail(stk);
        let a = xa_gtyp_deref(head(pr), subst);
        let b = xa_gtyp_deref(tail(pr), subst);
        if (a.is_none() || b.is_none()) {
            xa_gtyp_inv_eq_loop(rem, subst)
        } else if ((a == "__err__") || (b == "__err__")) {
            xa_gtyp_inv_eq_loop(rem, subst)
        } else if ((pairp(a) && (head(a) == "uv")) || (pairp(b) && (head(b) == "uv"))) {
            xa_gtyp_inv_eq_loop(rem, subst)
        } else if (stringp(a) && stringp(b)) {
            if (a == b) {
                xa_gtyp_inv_eq_loop(rem, subst)
            } else {
                None
            }
        } else if (pairp(a).is_none() || pairp(b).is_none()) {
            if (a == b) {
                xa_gtyp_inv_eq_loop(rem, subst)
            } else {
                None
            }
        } else if (head(a) == head(b)).is_none() {
            None
        } else if al_truthy(&(xa_gtyp_or_p(a))) {
            if (al_truthy(&(xa_gtyp_or_p(b))) && al_truthy(&(xa_gtyp_or_set_eq_p(nth(1, a), nth(1, b))))) {
                xa_gtyp_inv_eq_loop(rem, subst)
            } else {
                None
            }
        } else if (head(a) == "?") {
            xa_gtyp_inv_eq_loop(cons(cons(nth(1, a), nth(1, b)), rem), subst)
        } else if (head(a) == "u") {
            xa_gtyp_inv_eq_loop(cons(cons(nth(1, a), nth(1, b)), cons(cons(nth(2, a), nth(2, b)), rem)), subst)
        } else if (head(a) == "tp") {
            if (nth(1, a) == nth(1, b)) {
                xa_gtyp_inv_eq_loop(rem, subst)
            } else {
                None
            }
        } else if (head(a) == "eff") {
            if al_truthy(&(xa_gtyp_eff_eq_p(a, b))) {
                xa_gtyp_inv_eq_loop(rem, subst)
            } else {
                None
            }
        } else if (head(a) == "fn") {
            if ((xa_list_len(nth(1, a)) == xa_list_len(nth(1, b))) &&
                al_truthy(&(xa_gtyp_eff_eq_p(xa_gtyp_fn_eff(a), xa_gtyp_fn_eff(b))))) {
                xa_gtyp_inv_eq_loop(xa_gtyp_push_pairs(nth(1, a), nth(1, b), cons(cons(nth(2, a), nth(2, b)), rem)), subst)
            } else {
                None
            }
        } else if (head(a) == "values") {
            if (xa_list_len(nth(1, a)) == xa_list_len(nth(1, b))) {
                xa_gtyp_inv_eq_loop(xa_gtyp_push_pairs(nth(1, a), nth(1, b), rem), subst)
            } else {
                None
            }
        } else if (head(a) == "vn") {
            if ((nth(1, a) == nth(1, b)) && (nth(3, a) == nth(3, b))) {
                xa_gtyp_inv_eq_loop(cons(cons(nth(2, a), nth(2, b)), rem), subst)
            } else {
                None
            }
        } else if ((head(a) == "g") || (head(a) == "m")) {
            if ((nth(1, a) == nth(1, b)) && (xa_list_len(nth(2, a)) == xa_list_len(nth(2, b)))) {
                xa_gtyp_inv_eq_loop(xa_gtyp_push_pairs(nth(2, a), nth(2, b), rem), subst)
            } else {
                None
            }
        } else if (a == b) {
            xa_gtyp_inv_eq_loop(rem, subst)
        } else {
            None
        }
    }
}

/// True when `tps` declares at least one effect parameter (a `"!e"` entry).
pub fn xa_gtyp_has_effparam_p(tps: Val) -> Val {
    if pairp(tps).is_none() {
        None
    } else if (stringp(head(tps)) && (head(tps).len() > 1) && (al_at(head(tps), 0) == 33)) {
        true
    } else {
        xa_gtyp_has_effparam_p(tail(tps))
    }
}

/// `(name tps raw-field-types)` for every user nominal in `st0` declaring an effect parameter, an ADT's
/// variant field types flattened, forming the input of the variance fixpoint.
pub fn xa_gtyp_effvar_decls(keys: Val, st0: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        if (stringp(k) && (k.len() > 10) && al_truthy(&(string_eq_at(k, 0, " ?typmeta:")))) {
            let tm = st0.get(k);
            xa_gtyp_effvar_decls(tail(keys), st0, if al_truthy(&(xa_gtyp_has_effparam_p(nth(1, tm)))) {
                cons(
                    vec![
                        (&k[10..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        nth(1, tm),
                        if al_truthy(&(xa_nth_safe(3, tm))) {
                            xa_data_vars_raw_types(nth(2, tm), None)
                        } else {
                            nth(2, tm)
                        }
                    ],
                    acc
                )
            } else {
                acc
            })
        } else {
            xa_gtyp_effvar_decls(tail(keys), st0, acc)
        }
    }
}

/// Flips the polarity of a stored function's parameter position; an invariant position stays invariant.
pub fn xa_gtyp_ev_flip(pol: Val) -> Val {
    if al_eq(pol, sym("pos")) {
        sym("neg")
    } else if al_eq(pol, sym("neg")) {
        sym("pos")
    } else {
        sym("inv")
    }
}

/// Pushes every member of `xs` onto the variance walk stack at polarity `pol`.
pub fn xa_gtyp_ev_push(xs: Val, pol: Val, rem: Val) -> Val {
    if pairp(xs).is_none() {
        rem
    } else {
        xa_gtyp_ev_push(tail(xs), pol, cons(cons(head(xs), pol), rem))
    }
}

/// Pushes a nominal application's type arguments at the polarity its own variance entry allows: a covariant
/// effect slot keeps `pol`, every other slot is invariant.
pub fn xa_gtyp_ev_push_nom(args: Val, flags: Val, pol: Val, rem: Val) -> Val {
    if pairp(args).is_none() {
        rem
    } else {
        xa_gtyp_ev_push_nom(tail(args), (if pairp(flags) { tail(flags) } else { None }), pol, cons(
            cons(head(args), (if (pairp(flags) && al_truthy(&(head(flags)))) { pol } else { sym("inv") })),
            rem
        ))
    }
}

/// Explicit-stack walk of one declaration's raw field types collecting, into AVL set `bad`, every effect
/// parameter occurring at a non-covariant position.
pub fn xa_gtyp_ev_scan(stk: Val, tbl: Val, bad: Val, n: Val) -> Val {
    if stk.is_none() {
        bad
    } else {
        let _c = xa_gtyp_size_chk(n, (4 * xa_gtyp_size_lim()));
        let it = head(stk);
        let x = head(it);
        let pol = tail(it);
        let rem = tail(stk);
        let n1 = (n + 1);
        if symbolp(x) {
            let sy = (if x.is_none() { "" } else { string_downcase(x.to_string()) });
            xa_gtyp_ev_scan(rem, tbl, if ((sy.len() > 1) && (al_at(sy, 0) == 33) && (al_eq(pol, sym("pos"))).is_none()) {
                xa_sb_put(sy, true, bad)
            } else {
                bad
            }, n1)
        } else if (pairp(x).is_none() || xa_proper_list_p(x).is_none()) {
            xa_gtyp_ev_scan(rem, tbl, bad, n1)
        } else if al_truthy(&(xa_eff_list_targ_p(x))) {
            xa_gtyp_ev_scan(xa_gtyp_ev_push(x, pol, rem), tbl, bad, n1)
        } else if symbolp(head(x)).is_none() {
            xa_gtyp_ev_scan(xa_gtyp_ev_push(x, sym("inv"), rem), tbl, bad, n1)
        } else {
            let hs = string_downcase(head(x).to_string());
            let hit = xa_avl_get(string_downcase(head(x).to_string()), tbl);
            if (hs == "fn") {
                let ps = xa_nth_safe(1, x);
                xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(tail(x)), pol, if al_truthy(&(xa_proper_list_p(ps))) {
                    xa_gtyp_ev_push(ps, xa_gtyp_ev_flip(pol), rem)
                } else {
                    rem
                }), tbl, bad, n1)
            } else if al_truthy(&(xa_str_in(hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "future"))) {
                xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(x), pol, rem), tbl, bad, n1)
            } else if (hs == "map") {
                xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(tail(x)), pol, xa_gtyp_ev_push(vec![xa_nth_safe(1, x)], sym("inv"), rem)), tbl, bad, n1)
            } else if (!hit.is_none()) {
                xa_gtyp_ev_scan(xa_gtyp_ev_push_nom(tail(x), tail(hit), pol, rem), tbl, bad, n1)
            } else {
                xa_gtyp_ev_scan(xa_gtyp_ev_push(tail(x), sym("inv"), rem), tbl, bad, n1)
            }
        }
    }
}

/// Variance flags for one declaration: an effect parameter is covariant (`t`) unless `bad` holds its name,
/// and every value type parameter stays invariant (`nil`).
pub fn xa_gtyp_ev_flags(tps: Val, bad: Val, acc: Val) -> Val {
    if pairp(tps).is_none() {
        reverse(acc)
    } else {
        xa_gtyp_ev_flags(tail(tps), bad, cons(
            (
                stringp(head(tps)) &&
                (
                    (head(tps).len() > 1) &&
                    ((al_at(head(tps), 0) == 33) && (xa_sb_has_p(string_downcase(head(tps)), bad)).is_none())
                )
            ),
            acc
        ))
    }
}

/// One fixpoint pass rescanning every declaration under the current table; returns `(changed . tbl)`.
pub fn xa_gtyp_ev_pass(decls: Val, tbl: Val, changed: Val) -> Val {
    if decls.is_none() {
        cons(changed, tbl)
    } else {
        let d = head(decls);
        let nm = nth(0, d);
        let nf = xa_gtyp_ev_flags(nth(1, d), xa_gtyp_ev_scan(xa_gtyp_ev_push(nth(2, d), sym("pos"), None), tbl, None, 0), None);
        let old = xa_avl_get(nm, tbl);
        if (tail(old) == nf) {
            xa_gtyp_ev_pass(tail(decls), tbl, changed)
        } else {
            xa_gtyp_ev_pass(tail(decls), xa_avl_put(nm, nf, tbl), true)
        }
    }
}

/// Greatest fixpoint of the variance table: each changing pass demotes at least one covariant effect parameter, so `rounds`
/// (one per declared effect parameter, plus the confirming pass) suffices; an exhausted budget fails closed with an empty, all-invariant table.
pub fn xa_gtyp_ev_fix(decls: Val, tbl: Val, rounds: Val) -> Val {
    if (rounds <= 0) {
        None
    } else {
        let r = xa_gtyp_ev_pass(decls, tbl, None);
        if al_truthy(&(head(r))) {
            xa_gtyp_ev_fix(decls, tail(r), al_wrap((rounds - 1)))
        } else {
            tail(r)
        }
    }
}

/// Seeds every declaration's effect parameters as covariant before the fixpoint demotes them.
pub fn xa_gtyp_ev_seed(decls: Val, tbl: Val) -> Val {
    if decls.is_none() {
        tbl
    } else {
        xa_gtyp_ev_seed(tail(decls), xa_avl_put(nth(0, head(decls)), xa_gtyp_ev_flags(nth(1, head(decls)), None, None), tbl))
    }
}

/// Effect-parameter variance table for every user nominal in `st0`, keyed by the lowercase declaration name
/// and holding one flag per declared type parameter (`t` marks a covariant effect parameter).
pub fn xa_gtyp_effvar_tbl(keys: Val, st0: Val) -> Val {
    if st0.is_none() {
        None
    } else {
        let decls = xa_gtyp_effvar_decls(keys, st0, None);
        if decls.is_none() {
            None
        } else {
            xa_gtyp_ev_fix(decls, xa_gtyp_ev_seed(decls, None), (xa_gtyp_ev_nparams(decls, 0) + 1))
        }
    }
}

/// True when type-argument position `idx` of user nominal `nm` is an effect parameter proven covariant, so a
/// narrower effect set may flow into it and two branches may union there.
pub fn xa_gtyp_eff_cov_at_p(nm: Val, idx: Val, subst: Val) -> Val {
    let tbl = xa_sb_get_val(" ?effcov", subst);
    if tbl.is_none() {
        None
    } else {
        let hit = xa_avl_get(nm, tbl);
        ((!hit.is_none()) && (!(xa_nth_safe(idx, tail(hit))).is_none()))
    }
}

/// Replaces each covariant effect argument of nominal `name` with the union of both branches' effects, so the
/// element-wise branch join widens `(Route !pure)` and `(Route !io)` to `(Route !io)`; every other position
/// keeps the value from `xs`.
pub fn xa_gtyp_join_ev_args(name: Val, xs: Val, ys: Val, idx: Val, subst: Val, acc: Val) -> Val {
    if (xs.is_none() || ys.is_none()) {
        reverse(acc)
    } else {
        let da = xa_gtyp_deref(head(xs), subst);
        let db = xa_gtyp_deref(head(ys), subst);
        xa_gtyp_join_ev_args(name, tail(xs), tail(ys), (idx + 1), subst, cons(
            if (al_truthy(&(xa_gtyp_eff_cov_at_p(name, idx, subst))) &&
                    pairp(da) &&
                    (head(da) == "eff") &&
                    pairp(db) &&
                    (head(db) == "eff")) {
                xa_gtyp_join_eff(da, db)
            } else {
                head(xs)
            },
            acc
        ))
    }
}

/// Variance of a container's type arguments: `strict` structural equality for `(pid M)` message protocols,
/// `cov` for immutable `list`/`vec`/`pvec` elements, and the closed-union guard for every other container.
pub fn xa_gtyp_inv_mode(name: Val) -> Val {
    if (name == "pid") {
        sym("strict")
    } else if ((name == "list") || (name == "vec") || (name == "pvec")) {
        sym("cov")
    } else {
        sym("inv")
    }
}

/// Variance mode of one type-argument position: `pid` `'strict`, immutable `list`/`vec`/`pvec` and a `map` value
/// `'cov`, every other builtin `'inv` (read like `'strict` by `xa-gtyp-claim-any-args-bad-p`), a user generic its
/// `" ?tvar"` variance.
pub fn xa_gtyp_inv_mode_at(name: Val, mode: Val, idx: Val, subst: Val) -> Val {
    if (name == "pid") {
        sym("strict")
    } else if al_truthy(&(xa_str_in(name, "list", "vec", "pvec"))) {
        sym("cov")
    } else if (name == "map") {
        if (idx == 1) {
            sym("cov")
        } else {
            sym("inv")
        }
    } else if al_truthy(&(xa_str_in(name, "pair", "tuple", "future"))) {
        sym("inv")
    } else {
        let tvtbl = (if subst.is_none() { None } else { xa_sb_get_val(" ?tvar", subst) });
        if tvtbl.is_none() {
            mode
        } else {
            let vs = xa_sb_get_val(name, tvtbl);
            if vs.is_none() {
                mode
            } else {
                let v = xa_nth_safe(idx, vs);
                if al_eq(v, sym("inv")) {
                    sym("strict")
                } else if al_eq(v, sym("contra")) {
                    sym("contra")
                } else if al_eq(v, sym("cov")) {
                    sym("cov")
                } else if al_eq(v, sym("none")) {
                    sym("inv")
                } else {
                    sym("strict")
                }
            }
        }
    }
}

/// Applies the variance `mode` to one container or nominal type-argument position.
pub fn xa_gtyp_inv_arg_mode_ok_p(mode: Val, a: Val, b: Val, subst: Val) -> Val {
    if al_eq(mode, sym("strict")) {
        xa_gtyp_inv_eq_loop(vec![cons(a, b)], subst)
    } else if al_eq(mode, sym("contra")) {
        xa_gtyp_cov_arg_ok_p(b, a, subst)
    } else if al_eq(mode, sym("cov")) {
        xa_gtyp_cov_arg_ok_p(a, b, subst)
    } else {
        xa_gtyp_inv_arg_ok_p(a, b, subst)
    }
}

/// Applies the container or nominal's per-position variance across two parallel type-argument lists.
pub fn xa_gtyp_inv_args_ok_p(name: Val, mode: Val, as_: Val, bs: Val, subst: Val, idx: Val) -> Val {
    if (as_.is_none() || bs.is_none()) {
        true
    } else if al_truthy(&(xa_gtyp_inv_arg_mode_ok_p(xa_gtyp_inv_mode_at(name, mode, idx, subst), head(as_), head(bs), subst))) {
        xa_gtyp_inv_args_ok_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))
    } else {
        None
    }
}

/// Tail-recursively pushes unification pairs for two matching `("g"/"m" name args)` applications honoring
/// per-position variance: `'cov`/`'inv` push `(a . b)`, `'contra` pushes `(b . a)`, and `'strict` pushes
/// both `(a . b)` and `(b . a)` so invariant positions also reject effect-claiming casts to `any`. Nominal
/// `("eff" ...)` arguments keep `(a . b)` because `xa-gtyp-unify-loop-n` already enforces exact effect equality
/// while allowing generated struct constructors (`(Sink any)` -> `(Sink !e)`) to typecheck.
pub fn xa_gtyp_push_g_args(name: Val, mode: Val, as_: Val, bs: Val, subst: Val, idx: Val, rem: Val) -> Val {
    if (as_.is_none() || bs.is_none()) {
        rem
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        let a = head(as_);
        let b = head(bs);
        let ad = xa_gtyp_deref(a, subst);
        let bd = xa_gtyp_deref(b, subst);
        let effp = ((pairp(ad) && (head(ad) == "eff")) || (pairp(bd) && (head(bd) == "eff")));
        let rem1 = (if al_truthy(&(effp)) { if al_truthy(&(xa_gtyp_eff_cov_at_p(name, idx, subst))) {
            cons(cons(sym("xa-gtyp-eff-cov"), cons(a, b)), rem)
        } else {
            cons(cons(a, b), rem)
        } } else { (if al_eq(m, sym("strict")) { cons(cons(a, b), cons(cons(b, a), rem)) } else { (if al_eq(m, sym("contra")) { cons(cons(b, a), rem) } else { cons(cons(a, b), rem) }) }) });
        xa_gtyp_push_g_args(name, mode, tail(as_), tail(bs), subst, (idx + 1), rem1)
    }
}

/// True when any position of `name` requires a post-unification variance re-check (`'strict` always, because
/// `xa-gtyp-inv-eq-loop` skips nested open variables; `'inv`/`'contra` when either top-level argument is open).
pub fn xa_gtyp_needs_recheck_p(name: Val, mode: Val, as_: Val, bs: Val, subst: Val, idx: Val) -> Val {
    if (as_.is_none() || bs.is_none()) {
        None
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        if al_eq(m, sym("strict")) {
            true
        } else if ((al_eq(m, sym("inv")) || al_eq(m, sym("contra"))) &&
            (al_truthy(&(xa_gtyp_open_uv_p(xa_gtyp_deref(head(as_), subst)))) ||
                al_truthy(&(xa_gtyp_open_uv_p(xa_gtyp_deref(head(bs), subst)))))) {
            true
        } else {
            xa_gtyp_needs_recheck_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))
        }
    }
}

/// Queues a re-check of an invariant or contravariant container/nominal's arguments under the live substitution,
/// below the argument pairs so it runs after them.
pub fn xa_gtyp_inv_recheck_push(name: Val, mode: Val, as_: Val, bs: Val, subst: Val, rem: Val) -> Val {
    if al_truthy(&(xa_gtyp_needs_recheck_p(name, mode, as_, bs, subst, 0))) {
        cons(cons(sym("xa-gtyp-inv-recheck"), vec![name, mode, as_, bs]), rem)
    } else {
        rem
    }
}

/// Tests whether any type in `ts` dereferences to an unbound unification variable.
pub fn xa_gtyp_any_open_uv_p(ts: Val, subst: Val) -> Val {
    if ts.is_none() {
        None
    } else if al_truthy(&(xa_gtyp_open_uv_p(xa_gtyp_deref(head(ts), subst)))) {
        true
    } else {
        xa_gtyp_any_open_uv_p(tail(ts), subst)
    }
}

/// True when any invariant (`'strict`) or contravariant (`'contra`) argument position of two same-head generic
/// applications disagrees structurally (or pairs gradual `any` with an effect-claiming type), excluding nominal
/// `("eff" ...)` arguments so `xa-gtyp-join-eval` keeps raising the direct invariant-effect error on them.
pub fn xa_gtyp_args_split_p(name: Val, mode: Val, as_: Val, bs: Val, subst: Val, idx: Val) -> Val {
    if (as_.is_none() || bs.is_none()) {
        None
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        let a = xa_gtyp_deref(head(as_), subst);
        let b = xa_gtyp_deref(head(bs), subst);
        let effp = (pairp(a) && ((head(a) == "eff") && (pairp(b) && (head(b) == "eff"))));
        if ((al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) &&
            effp.is_none() &&
            ((xa_gtyp_inv_eq_loop(vec![cons(a, b)], subst)).is_none() ||
                al_truthy(&(xa_gtyp_any_claim_pair_bad_p(vec![cons(a, b)], subst, 0))))) {
            true
        } else {
            xa_gtyp_args_split_p(name, mode, tail(as_), tail(bs), subst, (idx + 1))
        }
    }
}

/// True when a join meets two same-head `(pid M)` or invariant/contravariant user generic values whose
/// invariant/contravariant arguments differ. An element-wise join would widen a protocol or sink input, so
/// branch and container joins keep both as the closed union `(or d1 d2)` instead.
pub fn xa_gtyp_pid_split_p(d1: Val, d2: Val, subst: Val) -> Val {
    if pairp(d1) {
        if pairp(d2) {
            if (head(d1) == "g") {
                if (head(d2) == "g") {
                    if (nth(1, d1) == nth(1, d2)) {
                        if (xa_list_len(nth(2, d1)) == xa_list_len(nth(2, d2))) {
                            xa_gtyp_args_split_p(nth(1, d1), xa_gtyp_inv_mode(nth(1, d1)), nth(2, d1), nth(2, d2), subst, 0)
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

/// Unifies two generic type terms (`t1` actual against `t2` expected) against `(subst . next-uid)` and returns `(ok . updated-dyn)`;
/// an unknown actual fails only against a positively claiming expected type, an unknown expected type only against a negatively claiming actual, and an unknown actual binds the open expected variables to `any`.
pub fn xa_gtyp_unify_one(t1: Val, t2: Val, dyn_: Val) -> Val {
    if (t1.is_none() &&
        al_truthy(&(xa_gtyp_eff_cast_bad_p(t2, xa_gtyp_absorb_unk_deep(t2, head(dyn_)))))) {
        cons(None, dyn_)
    } else if t1.is_none() {
        cons(true, cons(xa_gtyp_absorb_unk_deep(t2, head(dyn_)), tail(dyn_)))
    } else if (t2.is_none() && al_truthy(&(xa_gtyp_eff_claim_neg_p(t1, head(dyn_))))) {
        cons(None, dyn_)
    } else if (t2.is_none() || (t1 == "__err__") || (t2 == "__err__") || (stringp(t1) && (t1 == t2))) {
        cons(true, dyn_)
    } else {
        let res = xa_gtyp_unify_loop(vec![cons(t1, t2)], head(dyn_));
        cons(head(res), cons(tail(res), tail(dyn_)))
    }
}

/// Directionally checks that actual type `ta` satisfies expected type `tk`: allows a `vecp`-refined rigid
/// parameter `("tp" a "vec")` to upcast to `"vec"`, `(vec any)`, or `(? vec)` without unifying in reverse.
pub fn xa_gtyp_compat_one(ta: Val, tk: Val, dyn_: Val) -> Val {
    let subst = head(dyn_);
    let da = xa_gtyp_deref(ta, subst);
    let dk = xa_gtyp_deref(tk, subst);
    let dk0 = (if (pairp(dk) && (head(dk) == "?")) { xa_gtyp_deref(nth(1, dk), subst) } else { dk });
    if (al_truthy(&(xa_gtyp_vec_tp_p(da))) && al_truthy(&(xa_gtyp_vec_any_p(dk0, subst)))) {
        cons(true, dyn_)
    } else {
        xa_gtyp_unify_one(ta, tk, dyn_)
    }
}

/// Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0` as written (bound
/// unification variables are not followed), visiting at most 4x `xa-gtyp-size-lim` cons cells (past that, `t`).
pub fn xa_gtyp_lit_bot_p(t0: Val) -> Val {
    xa_gtyp_lit_bot_loop(vec![t0], 0)
}

/// Worker of `xa-gtyp-lit-bot-p` walking every cons cell of the pending terms `stk`.
pub fn xa_gtyp_lit_bot_loop(stk: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else if (n > (4 * xa_gtyp_size_lim())) {
        true
    } else if pairp(head(stk)) {
        xa_gtyp_lit_bot_loop(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), (n + 1))
    } else if (head(stk) == "__err__") {
        true
    } else {
        xa_gtyp_lit_bot_loop(tail(stk), (n + 1))
    }
}

/// Explicit-stack test whether the bottom type `"__err__"` occurs anywhere in the type term `t0`, also inside the
/// bindings `subst` gives its unification variables (bounded like `xa-gtyp-lit-bot-p`).
pub fn xa_gtyp_has_bot_p(t0: Val, subst: Val) -> Val {
    xa_gtyp_has_bot_loop(vec![t0], subst, 0, None)
}

/// Worker of `xa-gtyp-has-bot-p`; a bound `("uv" id)` cell also queues the binding it dereferences to, once per variable
/// (`seen`), so a binding shared through an exponential DAG of variables is walked a single time.
pub fn xa_gtyp_has_bot_loop(stk: Val, subst: Val, n: Val, seen: Val) -> Val {
    if stk.is_none() {
        None
    } else if (n > (4 * xa_gtyp_size_lim())) {
        true
    } else if pairp(head(stk)) {
        let x = head(stk);
        let s1 = cons(head(x), cons(tail(x), tail(stk)));
        let uvp = ((head(x) == "uv") && pairp(tail(x)));
        let key = (if al_truthy(&(uvp)) { xa_gtyp_uv_key(nth(1, x)) } else { None });
        if (al_truthy(&(uvp)) && (!(xa_sb_has_p(key, seen)).is_none())) {
            xa_gtyp_has_bot_loop(tail(stk), subst, (n + 1), seen)
        } else if al_truthy(&(uvp)) {
            let d = xa_gtyp_deref(x, subst);
            xa_gtyp_has_bot_loop((if (pairp(d) && (head(d) == "uv")) { tail(stk) } else { cons(d, tail(stk)) }), subst, (n + 1), xa_avl_put(key, true, seen))
        } else {
            xa_gtyp_has_bot_loop(s1, subst, (n + 1), seen)
        }
    } else if (head(stk) == "__err__") {
        true
    } else {
        xa_gtyp_has_bot_loop(tail(stk), subst, (n + 1), seen)
    }
}

/// Bottom-filling retention for a check that accepted actual `a` into the expected or accumulated type `e`. The unifier
/// lets a bottom slot (`"__err__"`: a phantom `None` payload, a provably empty list) accept any value, so a check that
/// keeps `e` keeps it with each bottom slot replaced by `a`'s matching slot; otherwise `car`, `Some-v` and friends
/// would read a concrete (say `!io`-carrying) value back as bottom, which every type accepts. Slots `a` does not line
/// up with become gradual `any`, and function parameters keep `e`'s (contravariant) types.
pub fn xa_gtyp_bot_fill(a: Val, e: Val, subst: Val) -> Val {
    xa_gtyp_bot_fill_ev(a, e, subst, None, 0, None)
}

/// Constraint form of `xa-gtyp-bot-fill` for a value of type `e` (a bound variable's binding) that flowed into `a`: each
/// bottom slot takes `a`'s matching slot, so later values for the variable must also fit it, while slots `a` leaves
/// unknown or unaligned stay bottom, as `a` constrains nothing there.
pub fn xa_gtyp_bot_narrow(a: Val, e: Val, subst: Val) -> Val {
    xa_gtyp_bot_fill_ev(a, e, subst, None, 0, true)
}

/// Worker of `xa-gtyp-bot-fill` / `xa-gtyp-bot-narrow` (`cm`) over the continuation stack `kstk`, counting visited nodes
/// in `n`.
pub fn xa_gtyp_bot_fill_ev(a: Val, e: Val, subst: Val, kstk: Val, n: Val, cm: Val) -> Val {
    let n1 = (n + 1);
    let _c = xa_gtyp_size_chk(n1, (4 * xa_gtyp_size_lim()));
    let de = xa_gtyp_deref(e, subst);
    let d0 = xa_gtyp_deref(a, subst);
    let da = (if (d0 == "__het__") { None } else { d0 });
    if (de == "__err__") {
        xa_gtyp_bot_fill_cont((if (al_truthy(&(cm)) && da.is_none()) { "__err__" } else { da }), subst, kstk, n1, cm)
    } else if ((!pairp(de)) || (xa_gtyp_has_bot_p(de, subst)).is_none()) {
        xa_gtyp_bot_fill_cont(de, subst, kstk, n1, cm)
    } else if ((head(de) == "g") || (head(de) == "m")) {
        let args = nth(2, de);
        let dh = xa_gtyp_bot_fill_same_head(de, da, subst);
        let as_ = xa_gtyp_bot_fill_align(de, dh, subst);
        if (!pairp(args)) {
            xa_gtyp_bot_fill_cont(vec![head(de), nth(1, de), args], subst, kstk, n1, cm)
        } else if (al_truthy(&(cm)) && as_.is_none() && (!da.is_none())) {
            xa_gtyp_bot_fill_cont((if pairp(dh) { dh } else { da }), subst, kstk, n1, cm)
        } else {
            xa_gtyp_bot_fill_ev(head(as_), head(args), subst, cons(
                vec![
                    0,
                    head(de),
                    nth(1, de),
                    None,
                    tail(as_),
                    tail(args),
                    xa_nth_safe(3, de),
                    xa_gtyp_bot_fill_alits(de, dh)
                ],
                kstk
            ), n1, cm)
        }
    } else if (head(de) == "?") {
        xa_gtyp_bot_fill_ev((if (pairp(da) && (head(da) == "?")) { nth(1, da) } else { (if (da == "nil") { "__err__" } else { da }) }), nth(1, de), subst, cons(vec![1, xa_nth_safe(2, de)], kstk), n1, cm)
    } else if (head(de) == "fn") {
        xa_gtyp_bot_fill_ev(if (pairp(da) && (head(da) == "fn") && (xa_list_len(nth(1, da)) == xa_list_len(nth(1, de)))) {
            nth(2, da)
        } else {
            None
        }, nth(2, de), subst, cons(vec![2, nth(1, de), xa_gtyp_fn_eff(de)], kstk), n1, cm)
    } else if ((head(de) == "values") && pairp(nth(1, de))) {
        let ts = nth(1, de);
        let as_ = if (pairp(da) && (head(da) == "values") && (xa_list_len(nth(1, da)) == xa_list_len(nth(1, de)))) {
            nth(1, da)
        } else {
            None
        };
        xa_gtyp_bot_fill_ev(head(as_), head(ts), subst, cons(vec![3, None, tail(as_), tail(ts), xa_nth_safe(2, de)], kstk), n1, cm)
    } else if al_truthy(&(xa_gtyp_vn_p(de))) {
        xa_gtyp_bot_fill_ev((if (al_truthy(&(xa_gtyp_vn_p(da))) && (nth(1, da) == nth(1, de))) { nth(2, da) } else { (if (pairp(da) && (head(da) == "g") && (nth(1, da) == "vec") && (xa_list_len(nth(2, da)) == 1)) { head(nth(2, da)) } else { None }) }), nth(2, de), subst, cons(vec![4, nth(1, de), nth(3, de), xa_nth_safe(4, de)], kstk), n1, cm)
    } else if ((head(de) == "h") && pairp(xa_nth_safe(2, de))) {
        let ls = nth(2, de);
        let as_ = xa_gtyp_bot_fill_hlits(de, da);
        if pairp(as_) {
            xa_gtyp_bot_fill_ev(head(as_), head(ls), subst, cons(vec![5, nth(1, de), None, tail(as_), tail(ls)], kstk), n1, cm)
        } else if (al_truthy(&(cm)) && (!da.is_none())) {
            xa_gtyp_bot_fill_cont(da, subst, kstk, n1, cm)
        } else {
            xa_gtyp_bot_fill_cont((if al_truthy(&(cm)) { de } else { vec!["h", nth(1, de)] }), subst, kstk, n1, cm)
        }
    } else if (al_truthy(&(cm)) && (!da.is_none())) {
        xa_gtyp_bot_fill_cont(da, subst, kstk, n1, cm)
    } else {
        xa_gtyp_bot_fill_cont((if al_truthy(&(cm)) { de } else { None }), subst, kstk, n1, cm)
    }
}

/// Continuation step of `xa-gtyp-bot-fill-ev` rebuilding `"g"`/`"m"` (arguments, then vector literal slots, which are
/// dropped when they hold bottom and `a` has no matching slots, unless `cm`), `"?"`, `"fn"`, `"values"`, `"vn"` and `"h"`
/// terms.
pub fn xa_gtyp_bot_fill_cont(val: Val, subst: Val, kstk: Val, n: Val, cm: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(3, fr));
            let as_ = nth(4, fr);
            let es = nth(5, fr);
            let lits = nth(6, fr);
            let alits = nth(7, fr);
            if pairp(es) {
                xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons(vec![0, nth(1, fr), nth(2, fr), ndone, tail(as_), tail(es), lits, alits], rem), n, cm)
            } else if lits.is_none() {
                xa_gtyp_bot_fill_cont(vec![nth(1, fr), nth(2, fr), reverse(ndone)], subst, rem, n, cm)
            } else if ((!pairp(lits)) || (xa_gtyp_has_bot_p(lits, subst)).is_none()) {
                xa_gtyp_bot_fill_cont(vec![nth(1, fr), nth(2, fr), reverse(ndone), lits], subst, rem, n, cm)
            } else if pairp(alits) {
                xa_gtyp_bot_fill_ev(head(alits), head(lits), subst, cons(vec![6, nth(1, fr), nth(2, fr), reverse(ndone), None, tail(alits), tail(lits)], rem), n, cm)
            } else if al_truthy(&(cm)) {
                xa_gtyp_bot_fill_cont(vec![nth(1, fr), nth(2, fr), reverse(ndone), lits], subst, rem, n, cm)
            } else {
                xa_gtyp_bot_fill_cont(vec![nth(1, fr), nth(2, fr), reverse(ndone)], subst, rem, n, cm)
            }
        } else if (kind == 1) {
            xa_gtyp_bot_fill_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), subst, rem, n, cm)
        } else if (kind == 2) {
            xa_gtyp_bot_fill_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), subst, rem, n, cm)
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let as_ = nth(2, fr);
            let es = nth(3, fr);
            let expl = nth(4, fr);
            if pairp(es) {
                xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons(vec![3, ndone, tail(as_), tail(es), expl], rem), n, cm)
            } else {
                xa_gtyp_bot_fill_cont(if al_truthy(&(expl)) {
                    vec!["values", reverse(ndone), true]
                } else {
                    vec!["values", reverse(ndone)]
                }, subst, rem, n, cm)
            }
        } else if (kind == 4) {
            xa_gtyp_bot_fill_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), subst, rem, n, cm)
        } else if (kind == 5) {
            let ndone = cons(val, nth(2, fr));
            let as_ = nth(3, fr);
            let es = nth(4, fr);
            if pairp(es) {
                xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons(vec![5, nth(1, fr), ndone, tail(as_), tail(es)], rem), n, cm)
            } else {
                xa_gtyp_bot_fill_cont(vec!["h", nth(1, fr), reverse(ndone)], subst, rem, n, cm)
            }
        } else {
            let ndone = cons(val, nth(4, fr));
            let as_ = nth(5, fr);
            let es = nth(6, fr);
            if pairp(es) {
                xa_gtyp_bot_fill_ev(head(as_), head(es), subst, cons(vec![6, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(as_), tail(es)], rem), n, cm)
            } else {
                xa_gtyp_bot_fill_cont(vec![nth(1, fr), nth(2, fr), nth(3, fr), reverse(ndone)], subst, rem, n, cm)
            }
        }
    }
}

/// Slot types of actual `da` lined up with the type arguments of the `"g"`/`"m"` term `de` for `xa-gtyp-bot-fill`: the
/// same constructor's arguments, the head of a one-cell `(pair A nil)` for a list element, a list's element and the
/// list itself for a pair, or a vector literal's slots for a tuple; nil (every slot unknown) otherwise.
pub fn xa_gtyp_bot_fill_align(de: Val, da: Val, subst: Val) -> Val {
    let args = nth(2, de);
    let nm = nth(1, de);
    if (!pairp(da)) {
        None
    } else if (((head(da) == "g") || (head(da) == "m")) &&
        (nth(1, da) == nm) &&
        (xa_list_len(nth(2, da)) == xa_list_len(args))) {
        nth(2, da)
    } else if ((nm == "list") &&
        (xa_list_len(args) == 1) &&
        (head(da) == "g") &&
        (nth(1, da) == "pair") &&
        (xa_list_len(nth(2, da)) == 2) &&
        (xa_gtyp_deref(nth(1, nth(2, da)), subst) == "nil")) {
        vec![nth(0, nth(2, da))]
    } else if ((nm == "pair") &&
        (xa_list_len(args) == 2) &&
        (head(da) == "g") &&
        (nth(1, da) == "list") &&
        (xa_list_len(nth(2, da)) == 1)) {
        vec![head(nth(2, da)), da]
    } else if ((nm == "tuple") &&
        (head(da) == "g") &&
        (nth(1, da) == "vec") &&
        pairp(xa_nth_safe(3, da)) &&
        (xa_list_len(nth(3, da)) == xa_list_len(args))) {
        nth(3, da)
    } else if ((nm == "tuple") &&
        (head(da) == "h") &&
        (nth(1, da) == "vec") &&
        pairp(xa_nth_safe(2, da)) &&
        (xa_list_len(nth(2, da)) == xa_list_len(args))) {
        nth(2, da)
    } else {
        None
    }
}

/// The part of the other side `da` that lines up with the `"g"`/`"m"` term `de` in `xa-gtyp-bot-fill-ev`: the payload of a
/// nullable `(? T)`, the only closed-union member with `de`'s constructor and name (nil when none or several), or `da`.
pub fn xa_gtyp_bot_fill_same_head(de: Val, da: Val, subst: Val) -> Val {
    if (pairp(da) && (head(da) == "?")) {
        xa_gtyp_bot_fill_same_head(de, xa_gtyp_deref(nth(1, da), subst), subst)
    } else if al_truthy(&(xa_gtyp_or_p(da))) {
        xa_gtyp_bot_fill_or_member(de, nth(1, da), subst, None)
    } else {
        da
    }
}

/// The only member of the closed union `ms` sharing the constructor and name of the `"g"`/`"m"` term `de` (the one met so
/// far is `found`), else nil.
pub fn xa_gtyp_bot_fill_or_member(de: Val, ms: Val, subst: Val, found: Val) -> Val {
    if ms.is_none() {
        found
    } else {
        let m = xa_gtyp_deref(head(ms), subst);
        if (!(pairp(m) && ((head(m) == "g") || (head(m) == "m")) && (nth(1, m) == nth(1, de)))) {
            xa_gtyp_bot_fill_or_member(de, tail(ms), subst, found)
        } else if found.is_none() {
            xa_gtyp_bot_fill_or_member(de, tail(ms), subst, m)
        } else {
            None
        }
    }
}

/// Literal slot types of actual `da` lined up with the literal slot list of the `"g"`/`"m"` vector term `de`, else nil.
pub fn xa_gtyp_bot_fill_alits(de: Val, da: Val) -> Val {
    let ls = xa_nth_safe(3, de);
    if ((!pairp(ls)) || (!pairp(da))) {
        None
    } else if (((head(da) == "g") || (head(da) == "m")) &&
        pairp(xa_nth_safe(3, da)) &&
        (xa_list_len(nth(3, da)) == xa_list_len(ls))) {
        nth(3, da)
    } else if ((head(da) == "h") &&
        (nth(1, da) == nth(1, de)) &&
        pairp(xa_nth_safe(2, da)) &&
        (xa_list_len(nth(2, da)) == xa_list_len(ls))) {
        nth(2, da)
    } else {
        None
    }
}

/// Slot types of actual `da` lined up with the recorded slots of the heterogeneous vector term `de`, else nil (a
/// heterogeneous list records a set of distinct element types, which has no slots to line up).
pub fn xa_gtyp_bot_fill_hlits(de: Val, da: Val) -> Val {
    let ls = nth(2, de);
    if ((!(nth(1, de) == "vec")) || (!pairp(da))) {
        None
    } else if ((head(da) == "h") &&
        (nth(1, da) == "vec") &&
        pairp(xa_nth_safe(2, da)) &&
        (xa_list_len(nth(2, da)) == xa_list_len(ls))) {
        nth(2, da)
    } else if (((head(da) == "g") || (head(da) == "m")) &&
        (nth(1, da) == "vec") &&
        pairp(xa_nth_safe(3, da)) &&
        (xa_list_len(nth(3, da)) == xa_list_len(ls))) {
        nth(3, da)
    } else if ((head(da) == "g") && (nth(1, da) == "tuple") && (xa_list_len(nth(2, da)) == xa_list_len(ls))) {
        nth(2, da)
    } else {
        None
    }
}

/// The expected type a container update checks its value `ta` against: the element, slot, key or value type `tk` with
/// its bottom slots filled from `ta` (`xa-gtyp-bot-keep`, `any` for an unknown value), since the update keeps that
/// filled type; `tk` itself when it holds no bottom.
pub fn xa_gtyp_bot_exp(ta: Val, tk: Val, subst: Val) -> Val {
    if al_truthy(&(xa_gtyp_has_bot_p(tk, subst))) {
        xa_gtyp_bot_keep(ta, tk, subst)
    } else {
        tk
    }
}

/// The type a check keeps after accepting actual `ta` into the expected or accumulated type `tk`: `tk` resolved, with
/// its bottom slots filled from `ta` (`xa-gtyp-bot-fill`) when it has any.
pub fn xa_gtyp_bot_keep(ta: Val, tk: Val, subst: Val) -> Val {
    let rk = xa_gtyp_resolve_eval(tk, subst, None);
    if al_truthy(&(xa_gtyp_lit_bot_p(rk))) {
        xa_gtyp_resolve_eval(xa_gtyp_bot_fill(ta, rk, subst), subst, None)
    } else {
        rk
    }
}

/// Tuple slot types after `vec-set`/`put` stores a value of type `tval` at slot `ridx` (at every slot when `ridx` is
/// nil, a non-constant index): each such slot keeps its type with bottom slots filled from `tval` (`xa-gtyp-bot-keep`).
pub fn xa_gtyp_bot_keep_slots(ts: Val, tval: Val, ridx: Val, i: Val, subst: Val, acc: Val) -> Val {
    if ts.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_bot_keep_slots(tail(ts), tval, ridx, (i + 1), subst, cons(
            if (ridx.is_none() || (i == ridx)) {
                xa_gtyp_bot_keep(tval, head(ts), subst)
            } else {
                head(ts)
            },
            acc
        ))
    }
}

/// The last unification variable on the binding chain from the bound variable term `tp`: the one bound to a term that
/// is not itself a bound variable, whose binding every alias on the chain shares.
pub fn xa_gtyp_uv_chain_end(tp: Val, subst: Val) -> Val {
    let v = subst.get(xa_gtyp_uv_key(nth(1, tp)));
    if (pairp(v) &&
        (head(v) == "uv") &&
        pairp(tail(v)) &&
        (!(subst.get(xa_gtyp_uv_key(nth(1, v)))).is_none())) {
        xa_gtyp_uv_chain_end(v, subst)
    } else {
        tp
    }
}

/// True when the raw ACTUAL term `r` of a unifier pair is a bound, non-rigid unification variable whose binding `tb`
/// holds bottom (`xa-gtyp-has-bot-p`) and its values flow into a known receiver `to` (neither `any`, bottom,
/// `"__het__"` nor an open variable): the variable is then narrowed to the receiver's slot types once the pair unifies
/// (`xa-gtyp-bot-rebind-push`), so a later value cannot refill a slot a receiver already constrained.
pub fn xa_gtyp_bot_rebind_p(r: Val, to: Val, tb: Val, subst: Val) -> Val {
    if pairp(r) {
        if (head(r) == "uv") {
            if pairp(tail(r)) {
                if (!(subst.get(xa_gtyp_uv_key(nth(1, r)))).is_none()) {
                    if (xa_gtyp_rigid_raw_p(r, subst)).is_none() {
                        if (!to.is_none()) {
                            if (!(to == "__err__")) {
                                if (!(to == "__het__")) {
                                    if (!(pairp(to) && (head(to) == "uv"))) {
                                        (if (!(pairp(tb) && (head(tb) == "uv"))) { xa_gtyp_has_bot_p(tb, subst) } else { None })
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

/// Queues the `'xa-gtyp-bot-rebind` marker below a pair (it runs once the pair unified) narrowing the actual-side
/// variable of `(car pr)` to the receiver `t2` (`xa-gtyp-bot-narrow`), so `(app (None) pf (Some r))` of
/// `(def (app A) ((x A) (f (fn (A) i64)) (y A)) ...)` cannot hand an `!io` router to a `pf` typed for `!pure` ones.
pub fn xa_gtyp_bot_rebind_push(pr: Val, t1: Val, t2: Val, subst: Val, rem: Val) -> Val {
    cons(
        cons(
            sym("xa-gtyp-bot-rebind"),
            vec![sym("bot"), nth(1, xa_gtyp_uv_chain_end(head(pr), subst)), t2, t1, true]
        ),
        rem
    )
}

/// True when `h` is a heterogeneous vector literal type recording its per-slot types, which a tuple check reads as
/// exact slot claims (so an h-vec may only take in vectors whose slots satisfy them).
pub fn xa_gtyp_het_vec_slots_p(h: Val) -> Val {
    (pairp(h) && ((head(h) == "h") && ((nth(1, h) == "vec") && pairp(xa_nth_safe(2, h)))))
}

/// Joins two optional function effect annotations (`nil` if either is unconstrained, else bitwise union of caps and union of evars).
pub fn xa_gtyp_join_eff(e1: Val, e2: Val) -> Val {
    if (e1.is_none() || e2.is_none()) {
        None
    } else {
        vec!["eff", (nth(1, e1) | nth(1, e2)), xa_fncap_union_caps(nth(2, e1), nth(2, e2))]
    }
}

/// Joins `"nil"` with a dereferenced type `t0`: preserves `nil`/`bool`/`list`/`(? T)`, widens 1-element
/// `("g" "pair" (A "nil"))` to `(list A)`, and produces `(? T)` under `--strict-types` or gradual `any` otherwise.
pub fn xa_gtyp_join_nil_with(t0: Val, strict_p: Val) -> Val {
    if ((t0 == "nil") || (t0 == "bool") || (t0 == "list")) {
        t0
    } else if (pairp(t0) && (head(t0) == "?")) {
        t0
    } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "h")) && (nth(1, t0) == "list")) {
        t0
    } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "pair") && (nth(1, nth(2, t0)) == "nil")) {
        vec!["g", "list", vec![nth(0, nth(2, t0))]]
    } else if al_truthy(&(strict_p)) {
        xa_gtyp_mk_opt(t0)
    } else {
        None
    }
}

/// Reports whether parameter type `ta` is a definite subtype of `tb`, so a contravariant parameter meet can keep the
/// stricter side: a non-empty `(pair A (list A))` under `(list A)`, bare `pair` under `list`, and `T` under `(? T)`.
pub fn xa_gtyp_param_sub_p(ta: Val, tb: Val, subst: Val) -> Val {
    let da = xa_gtyp_deref(ta, subst);
    let db = xa_gtyp_deref(tb, subst);
    if (da.is_none() || db.is_none()) {
        None
    } else if (pairp(db) && (head(db) == "?")) {
        (xa_gtyp_resolve_eval(da, subst, None) == xa_gtyp_resolve_eval(nth(1, db), subst, None))
    } else if (pairp(da) &&
        (head(da) == "g") &&
        (nth(1, da) == "pair") &&
        (xa_list_len(nth(2, da)) == 2) &&
        pairp(db) &&
        (head(db) == "g") &&
        (nth(1, db) == "list") &&
        (xa_list_len(nth(2, db)) == 1)) {
        (
            (xa_gtyp_resolve_eval(nth(0, nth(2, da)), subst, None) == xa_gtyp_resolve_eval(head(nth(2, db)), subst, None)) &&
            (xa_gtyp_resolve_eval(nth(1, nth(2, da)), subst, None) == xa_gtyp_resolve_eval(db, subst, None))
        )
    } else if ((da == "pair") && (db == "list")) {
        true
    } else {
        None
    }
}

/// Contravariant meet of a `(list E)` parameter with a non-empty `(pair A B)` one, in either order, as `(type . dyn)`:
/// the pair side when it fits the list side (its head into `E` and its tail into `(list E)`, `xa-gtyp-unify-one`),
/// so every argument it admits suits both functions; nil for other shapes or when it does not fit, leaving the
/// general unification of `xa-gtyp-meet-param-list`. Keeping the pair side unchecked would let
/// `(if c f1 f2)` of `f1 ((xs (list (Router !pure))))` and `f2 ((p (pair (Router !io) (list (Router !io)))))` take an
/// `!io` router for `f1`, or a `(pair str (list str))` for a `(list i64)`.
pub fn xa_gtyp_meet_list_pair(da: Val, db: Val, dyn_: Val) -> Val {
    if al_truthy(&(xa_gtyp_list_pair_shapes_p(da, db))) {
        xa_gtyp_meet_pair_fit(db, da, dyn_)
    } else if al_truthy(&(xa_gtyp_list_pair_shapes_p(db, da))) {
        xa_gtyp_meet_pair_fit(da, db, dyn_)
    } else {
        None
    }
}

/// True when `dl` is a `("g" "list" (E))` term and `dp` a `("g" "pair" (A B))` term.
pub fn xa_gtyp_list_pair_shapes_p(dl: Val, dp: Val) -> Val {
    (
        pairp(dl) &&
        (
            (head(dl) == "g") &&
            (
                (nth(1, dl) == "list") &&
                (
                    (xa_list_len(nth(2, dl)) == 1) &&
                    (pairp(dp) && ((head(dp) == "g") && ((nth(1, dp) == "pair") && (xa_list_len(nth(2, dp)) == 2))))
                )
            )
        )
    )
}

/// `(dp . dyn)`, `dp` resolved, when the pair parameter type `dp` unifies into the list parameter type `dl`, else nil.
pub fn xa_gtyp_meet_pair_fit(dp: Val, dl: Val, dyn_: Val) -> Val {
    let ur = xa_gtyp_unify_one(dp, dl, dyn_);
    if al_truthy(&(head(ur))) {
        cons(xa_gtyp_resolve_eval(dp, head(tail(ur)), None), tail(ur))
    } else {
        None
    }
}

/// Computes the contravariant parameter meet of two function parameter lists for branch joins, returning `(params . dyn)` or `nil` when incompatible.
pub fn xa_gtyp_meet_param_list(p1: Val, p2: Val, dyn_: Val, acc: Val) -> Val {
    if p1.is_none() {
        cons(reverse(acc), dyn_)
    } else {
        let subst = head(dyn_);
        let da = xa_gtyp_deref(head(p1), subst);
        let db = xa_gtyp_deref(head(p2), subst);
        let lp = xa_gtyp_meet_list_pair(da, db, dyn_);
        if (da == db) {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn_, cons(da, acc))
        } else if da.is_none() {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn_, cons(db, acc))
        } else if db.is_none() {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn_, cons(da, acc))
        } else if al_truthy(&(xa_gtyp_param_sub_p(da, db, subst))) {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn_, cons(da, acc))
        } else if al_truthy(&(xa_gtyp_param_sub_p(db, da, subst))) {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn_, cons(db, acc))
        } else if (stringp(da) &&
            pairp(db) &&
            ((head(db) == "g") || (head(db) == "m")) &&
            al_truthy(&(xa_gtyp_gradual_compat_p(db, da)))) {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn_, cons(db, acc))
        } else if (stringp(db) &&
            pairp(da) &&
            ((head(da) == "g") || (head(da) == "m")) &&
            al_truthy(&(xa_gtyp_gradual_compat_p(da, db)))) {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn_, cons(da, acc))
        } else if (!lp.is_none()) {
            xa_gtyp_meet_param_list(tail(p1), tail(p2), tail(lp), cons(head(lp), acc))
        } else {
            let u1 = xa_gtyp_unify_one(da, db, dyn_);
            if al_truthy(&(head(u1))) {
                let dyn1 = tail(u1);
                xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn1, cons(xa_gtyp_resolve_eval(da, head(dyn1), None), acc))
            } else {
                let u2 = xa_gtyp_unify_one(db, da, dyn_);
                if al_truthy(&(head(u2))) {
                    let dyn1 = tail(u2);
                    xa_gtyp_meet_param_list(tail(p1), tail(p2), dyn1, cons(xa_gtyp_resolve_eval(db, head(dyn1), None), acc))
                } else {
                    None
                }
            }
        }
    }
}

/// Unindexed widening of a length-indexed vector term, used when a branch join cannot keep the length.
pub fn xa_gtyp_vn_wide(d: Val) -> Val {
    if (nth(1, d) == "vec") {
        vec!["g", "vec", vec![nth(2, d)]]
    } else {
        nth(1, d)
    }
}

/// Joins a length-indexed vector with another type. The join never invents an element type: equal kind,
/// element and length keep the index; a differing length keeps the element and drops the index; a differing
/// element drops to the bare vector kind (which claims nothing about elements) or to gradual `any`.
pub fn xa_gtyp_join_vn(d1: Val, d2: Val, subst: Val) -> Val {
    if (al_truthy(&(xa_gtyp_vn_p(d1))) && al_truthy(&(xa_gtyp_vn_p(d2)))) {
        if (nth(1, d1) == nth(1, d2)).is_none() {
            None
        } else if (nth(2, d1) == nth(2, d2)).is_none() {
            if (nth(1, d1) == "vec") {
                None
            } else {
                nth(1, d1)
            }
        } else if (nth(3, d1) == nth(3, d2)) {
            xa_gtyp_mk_vn_k(
                nth(1, d1),
                nth(2, d1),
                nth(3, d1),
                al_or(xa_nth_safe(4, d1), || xa_nth_safe(4, d2))
            )
        } else {
            xa_gtyp_vn_wide(d1)
        }
    } else if al_truthy(&(xa_gtyp_vn_p(d1))) {
        xa_gtyp_join_vn_one(d1, d2, subst)
    } else {
        xa_gtyp_join_vn_one(d2, d1, subst)
    }
}

/// Element term of a non-indexed vector partner (`(vec T)`), or the marker `'none` when the partner claims
/// nothing about its elements, so a join can tell "unknown element" from "different element".
pub fn xa_gtyp_join_vn_other_elem(dother: Val) -> Val {
    if (pairp(dother) &&
        (head(dother) == "g") &&
        (nth(1, dother) == "vec") &&
        (xa_list_len(nth(2, dother)) == 1)) {
        head(nth(2, dother))
    } else {
        sym("none")
    }
}

/// Joins a length-indexed vector `dv` with a non-indexed partner. A bare vector kind claims nothing at all,
/// so the gradual join keeps `dv`'s element and length as an INFERRED index (static index rejection stays
/// off, the runtime guard stays on), unless that element makes a definite effect claim (`xa-gtyp-eff-claim-p`
/// under `subst`): the bare branch's unknown elements would then pass for `(Router !pure)`, so the join drops to
/// the bare kind. A `(vec T)` partner with the same element keeps that element and drops only the length;
/// anything else falls back to the common kind, which claims nothing about elements.
pub fn xa_gtyp_join_vn_one(dv: Val, dother: Val, subst: Val) -> Val {
    let oe = xa_gtyp_join_vn_other_elem(dother);
    if ((dother == nth(1, dv)) &&
        (dother == "vec") &&
        al_truthy(&(xa_gtyp_claim_bot_p(vec![vec!["?", nth(2, dv)]], subst)))) {
        "vec"
    } else if (dother == nth(1, dv)) {
        xa_gtyp_mk_vn_k(nth(1, dv), nth(2, dv), nth(3, dv), sym("inf"))
    } else if ((nth(1, dv) == "vec") && (!(al_eq(oe, sym("none")))) && (oe == nth(2, dv))) {
        dother
    } else if ((nth(1, dv) == "vec") && pairp(dother) && (head(dother) == "g") && (nth(1, dother) == "vec")) {
        "vec"
    } else if ((nth(1, dv) == "vec") && pairp(dother) && (head(dother) == "h") && (nth(1, dother) == "vec")) {
        "vec"
    } else {
        None
    }
}

/// Drops the length index from a vector term, leaving the unindexed shape the sequence builtins match on,
/// so a term whose length was merely INFERRED (`(i64-vec-from-list (list 1 2))`) is still accepted wherever
/// its unindexed kind is; non-indexed terms pass through untouched.
pub fn xa_gtyp_vn_unindex(t0: Val) -> Val {
    if al_truthy(&(xa_gtyp_vn_p(t0))) {
        xa_gtyp_vn_wide(t0)
    } else {
        t0
    }
}

/// Explicit-stack gradual join of two types (bounded by 4x `xa-gtyp-size-lim` visited nodes): widens `(any, T)` to `any`,
/// preserves explicit `(? T)`, joins `"nil"` via `xa-gtyp-join-nil-with`, joins `"values"`, `"g"`, `"fn"` and same-length
/// heterogeneous vector literal slots element-wise, unifies `"uv"`s, rejects two differing nominal effect arguments outright
/// (invariant), splits differing `(pid M)` to a closed union (`xa-gtyp-pid-split-p`), merges heterogeneous list literal
/// element types (`xa-gtyp-het-list-join`), and otherwise keeps the side the other unifies into, bottom-filled.
pub fn xa_gtyp_join_eval(t1: Val, t2: Val, kstk: Val, dyn_: Val, n: Val, strict_p: Val) -> Val {
    let n1 = (n + 1);
    let _c = xa_gtyp_size_chk(n1, (4 * xa_gtyp_size_lim()));
    let subst = head(dyn_);
    let d1 = xa_gtyp_deref(t1, subst);
    let d2 = xa_gtyp_deref(t2, subst);
    if (d1 == "__err__") {
        xa_gtyp_join_cont(d2, kstk, dyn_, n1, strict_p)
    } else if (d2 == "__err__") {
        xa_gtyp_join_cont(d1, kstk, dyn_, n1, strict_p)
    } else if (d1.is_none() && pairp(d2) && (head(d2) == "eff")) {
        xa_gtyp_join_cont(d2, kstk, dyn_, n1, strict_p)
    } else if (d2.is_none() && pairp(d1) && (head(d1) == "eff")) {
        xa_gtyp_join_cont(d1, kstk, dyn_, n1, strict_p)
    } else if (d1.is_none() || d2.is_none()) {
        xa_gtyp_join_cont(xa_gtyp_join_any_claim(d1, d2, subst), kstk, dyn_, n1, strict_p)
    } else if (d1 == "nil") {
        xa_gtyp_join_cont(xa_gtyp_join_nil_with(d2, strict_p), kstk, dyn_, n1, strict_p)
    } else if (d2 == "nil") {
        xa_gtyp_join_cont(xa_gtyp_join_nil_with(d1, strict_p), kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) && (head(d1) == "?") && pairp(d2) && (head(d2) == "?")) {
        xa_gtyp_join_eval(nth(1, d1), nth(1, d2), cons(vec![4, (if al_truthy(&(xa_nth_safe(2, d1))) { xa_nth_safe(2, d2) } else { None })], kstk), dyn_, n1, strict_p)
    } else if (pairp(d1) && (head(d1) == "?")) {
        xa_gtyp_join_eval(nth(1, d1), d2, cons(vec![4, xa_nth_safe(2, d1)], kstk), dyn_, n1, strict_p)
    } else if (pairp(d2) && (head(d2) == "?")) {
        xa_gtyp_join_eval(d1, nth(1, d2), cons(vec![4, xa_nth_safe(2, d2)], kstk), dyn_, n1, strict_p)
    } else if (pairp(d1) && (head(d1) == "values") && pairp(d2) && (head(d2) == "values")) {
        let a1 = nth(1, d1);
        let a2 = nth(1, d2);
        let expl = ((!(xa_nth_safe(2, d1)).is_none()) || (!(xa_nth_safe(2, d2)).is_none()));
        if (a1.is_none() && a2.is_none()) {
            xa_gtyp_join_cont((if al_truthy(&(expl)) { vec!["values", None, true] } else { vec!["values", None] }), kstk, dyn_, n1, strict_p)
        } else if (pairp(a1) && (xa_list_len(a1) == xa_list_len(a2))) {
            xa_gtyp_join_eval(head(a1), head(a2), cons(vec![3, None, tail(a1), tail(a2), expl], kstk), dyn_, n1, strict_p)
        } else {
            xa_gtyp_join_cont(None, kstk, dyn_, n1, strict_p)
        }
    } else if ((pairp(d1) && (head(d1) == "values")) || (pairp(d2) && (head(d2) == "values"))) {
        xa_gtyp_join_cont(None, kstk, dyn_, n1, strict_p)
    } else if ((pairp(d1) && (head(d1) == "uv")) || (pairp(d2) && (head(d2) == "uv"))) {
        let ur = xa_gtyp_unify_one(d1, d2, dyn_);
        if al_truthy(&(head(ur))) {
            xa_gtyp_join_cont(xa_gtyp_resolve_eval(d1, head(tail(ur)), None), kstk, tail(ur), n1, strict_p)
        } else {
            xa_gtyp_join_cont(None, kstk, dyn_, n1, strict_p)
        }
    } else if (pairp(d1) && (head(d1) == "eff") && pairp(d2) && (head(d2) == "eff")) {
        if (xa_gtyp_fmt_eff(d1) == xa_gtyp_fmt_eff(d2)) {
            xa_gtyp_join_cont(d1, kstk, dyn_, n1, strict_p)
        } else {
            panic!("{}", concat("Type error: branches disagree on the invariant effect argument ", concat(xa_gtyp_fmt_eff(d1), concat(" vs ", xa_gtyp_fmt_eff(d2)))));
        }
    } else if (al_truthy(&(xa_gtyp_or_p(d1))) || al_truthy(&(xa_gtyp_or_p(d2)))) {
        xa_gtyp_join_cont(xa_gtyp_mk_or(vec![d1, d2]), kstk, dyn_, n1, strict_p)
    } else if (al_truthy(&(xa_gtyp_vn_p(d1))) || al_truthy(&(xa_gtyp_vn_p(d2)))) {
        xa_gtyp_join_cont(xa_gtyp_join_vn(d1, d2, subst), kstk, dyn_, n1, strict_p)
    } else if (stringp(d1) && stringp(d2)) {
        let s1 = xa_gtyp_norm_base(d1);
        let s2 = xa_gtyp_norm_base(d2);
        xa_gtyp_join_cont((if (s1 == s2) { s1 } else { (if (!(xa_gtyp_num_join_base(s1, s2)).is_none()) { xa_gtyp_num_join_base(s1, s2) } else { (if (((s1 == "pair") && (s2 == "list")) || ((s2 == "pair") && (s1 == "list"))) { "list" } else { (if (((s1 == "vec") && al_truthy(&(xa_typ_is_struct_p(s2)))) ||
            ((s2 == "vec") && al_truthy(&(xa_typ_is_struct_p(s1))))) { "vec" } else { None }) }) }) }), kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) && pairp(d2) && (head(d1) == "tp") && (head(d2) == "tp")) {
        xa_gtyp_join_cont((if (!(nth(1, d1) == nth(1, d2))) { None } else { (if (al_truthy(&(xa_gtyp_vec_tp_p(d1))) && al_truthy(&(xa_gtyp_vec_tp_p(d2)))) { d1 } else { vec!["tp", nth(1, d1)] }) }), kstk, dyn_, n1, strict_p)
    } else if ((al_truthy(&(xa_gtyp_vec_tp_p(d1))) && al_truthy(&(xa_gtyp_vec_any_p(d2, subst)))) ||
        (al_truthy(&(xa_gtyp_vec_tp_p(d2))) && al_truthy(&(xa_gtyp_vec_any_p(d1, subst))))) {
        xa_gtyp_join_cont("vec", kstk, dyn_, n1, strict_p)
    } else if al_truthy(&(xa_gtyp_pid_split_p(d1, d2, subst))) {
        xa_gtyp_join_cont(xa_gtyp_mk_or(vec![d1, d2]), kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) &&
        pairp(d2) &&
        (head(d1) == "g") &&
        (head(d2) == "g") &&
        (nth(1, d1) == nth(1, d2)) &&
        (xa_list_len(nth(2, d1)) == xa_list_len(nth(2, d2))) &&
        pairp(nth(2, d1))) {
        let a1 = xa_gtyp_join_ev_args(nth(1, d1), nth(2, d1), nth(2, d2), 0, subst, None);
        let a2 = xa_gtyp_join_ev_args(nth(1, d1), nth(2, d2), nth(2, d1), 0, subst, None);
        xa_gtyp_join_eval(head(a1), head(a2), cons(vec![0, nth(1, d1), None, tail(a1), tail(a2)], kstk), dyn_, n1, strict_p)
    } else if (pairp(d1) &&
        pairp(d2) &&
        (head(d1) == "g") &&
        (head(d2) == "g") &&
        (nth(1, d1) == "list") &&
        (xa_list_len(nth(2, d1)) == 1) &&
        (nth(1, d2) == "pair") &&
        (xa_list_len(nth(2, d2)) == 2)) {
        xa_gtyp_join_eval(vec!["g", "pair", vec![head(nth(2, d1)), d1]], d2, kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) &&
        pairp(d2) &&
        (head(d1) == "g") &&
        (head(d2) == "g") &&
        (nth(1, d1) == "pair") &&
        (xa_list_len(nth(2, d1)) == 2) &&
        (nth(1, d2) == "list") &&
        (xa_list_len(nth(2, d2)) == 1)) {
        xa_gtyp_join_eval(d1, vec!["g", "pair", vec![head(nth(2, d2)), d2]], kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) &&
        pairp(d2) &&
        (head(d1) == "fn") &&
        (head(d2) == "fn") &&
        (xa_list_len(nth(1, d1)) == xa_list_len(nth(1, d2)))) {
        let p1 = nth(1, d1);
        let p2 = nth(1, d2);
        let je = xa_gtyp_join_eff(xa_gtyp_fn_eff(d1), xa_gtyp_fn_eff(d2));
        let mp = xa_gtyp_meet_param_list(p1, p2, dyn_, None);
        if (!mp.is_none()) {
            xa_gtyp_join_eval(nth(2, d1), nth(2, d2), cons(vec![2, head(mp), je], kstk), tail(mp), n1, strict_p)
        } else if al_truthy(&(xa_gtyp_subst_strict_p(subst))) {
            panic!("{}", concat("Strict type error: branches join function types ", concat(xa_gtyp_fmt_eval(d1, subst, None), concat(" and ", concat(xa_gtyp_fmt_eval(d2, subst, None), " whose parameter types admit no common argument")))));
        } else {
            xa_gtyp_join_cont("fn", kstk, dyn_, n1, strict_p)
        }
    } else if (stringp(d2) &&
        pairp(d1) &&
        ((head(d1) == "g") || (head(d1) == "m")) &&
        al_truthy(&(xa_gtyp_gradual_compat_p(d1, d2)))) {
        xa_gtyp_join_cont((if al_truthy(&(xa_gtyp_eff_erase_bad_p(d1, subst))) { xa_gtyp_mk_or(vec![d1, xa_gtyp_norm_base(d2)]) } else { (if ((!strict_p.is_none()) &&
            al_eq(xa_gtyp_inv_mode(nth(1, d1)), sym("strict")) &&
            (xa_gtyp_claim_bot_p(vec![d1], subst)).is_none()) { d1 } else { xa_gtyp_norm_base(d2) }) }), kstk, dyn_, n1, strict_p)
    } else if (stringp(d1) &&
        pairp(d2) &&
        ((head(d2) == "g") || (head(d2) == "m")) &&
        al_truthy(&(xa_gtyp_gradual_compat_p(d2, d1)))) {
        xa_gtyp_join_cont((if al_truthy(&(xa_gtyp_eff_erase_bad_p(d2, subst))) { xa_gtyp_mk_or(vec![xa_gtyp_norm_base(d1), d2]) } else { (if ((!strict_p.is_none()) &&
            al_eq(xa_gtyp_inv_mode(nth(1, d2)), sym("strict")) &&
            (xa_gtyp_claim_bot_p(vec![d2], subst)).is_none()) { d2 } else { xa_gtyp_norm_base(d1) }) }), kstk, dyn_, n1, strict_p)
    } else if (stringp(d2) &&
        pairp(d1) &&
        (head(d1) == "h") &&
        al_truthy(&(xa_gtyp_het_compat_str_p(d1, d2)))) {
        xa_gtyp_join_cont(xa_gtyp_norm_base(d2), kstk, dyn_, n1, strict_p)
    } else if (stringp(d1) &&
        pairp(d2) &&
        (head(d2) == "h") &&
        al_truthy(&(xa_gtyp_het_compat_str_p(d2, d1)))) {
        xa_gtyp_join_cont(xa_gtyp_norm_base(d1), kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) &&
        pairp(d2) &&
        (head(d1) == "h") &&
        ((head(d2) == "g") || (head(d2) == "m")) &&
        al_truthy(&(xa_gtyp_het_compat_g_p(d1, d2, head(dyn_))))) {
        xa_gtyp_join_cont(d2, kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) &&
        pairp(d2) &&
        (head(d2) == "h") &&
        ((head(d1) == "g") || (head(d1) == "m")) &&
        al_truthy(&(xa_gtyp_het_compat_g_p(d2, d1, head(dyn_))))) {
        xa_gtyp_join_cont(d1, kstk, dyn_, n1, strict_p)
    } else if (pairp(d1) &&
        pairp(d2) &&
        (head(d1) == "h") &&
        (head(d2) == "h") &&
        (nth(1, d1) == "list") &&
        (nth(1, d2) == "list")) {
        xa_gtyp_join_cont(xa_gtyp_het_list_join(d1, d2, subst), kstk, dyn_, n1, strict_p)
    } else if (al_truthy(&(xa_gtyp_het_vec_slots_p(d1))) &&
        al_truthy(&(xa_gtyp_het_vec_slots_p(d2))) &&
        (xa_list_len(nth(2, d1)) == xa_list_len(nth(2, d2)))) {
        let l1 = nth(2, d1);
        let l2 = nth(2, d2);
        xa_gtyp_join_eval(head(l1), head(l2), cons(vec![5, None, tail(l1), tail(l2)], kstk), dyn_, n1, strict_p)
    } else {
        let ur = xa_gtyp_unify_one(d1, d2, dyn_);
        if al_truthy(&(head(ur))) {
            xa_gtyp_join_cont(xa_gtyp_bot_keep(d1, d2, head(tail(ur))), kstk, tail(ur), n1, strict_p)
        } else {
            let ur2 = xa_gtyp_unify_one(d2, d1, dyn_);
            if al_truthy(&(head(ur2))) {
                xa_gtyp_join_cont(xa_gtyp_bot_keep(d2, d1, head(tail(ur2))), kstk, tail(ur2), n1, strict_p)
            } else {
                xa_gtyp_join_cont(None, kstk, dyn_, n1, strict_p)
            }
        }
    }
}

/// Continuation step of `xa-gtyp-join-eval` rebuilding joined `"g"`, `"fn"`, `"values"`, heterogeneous vector and `"?"` type
/// terms while threading node count `n`.
pub fn xa_gtyp_join_cont(val: Val, kstk: Val, dyn_: Val, n: Val, strict_p: Val) -> Val {
    if kstk.is_none() {
        cons(val, dyn_)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(2, fr));
            let r1 = nth(3, fr);
            let r2 = nth(4, fr);
            if r1.is_none() {
                xa_gtyp_join_cont(vec!["g", nth(1, fr), reverse(ndone)], rem, dyn_, n, strict_p)
            } else {
                xa_gtyp_join_eval(head(r1), head(r2), cons(vec![0, nth(1, fr), ndone, tail(r1), tail(r2)], rem), dyn_, n, strict_p)
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(1, fr));
            let r1 = nth(2, fr);
            let r2 = nth(3, fr);
            if r1.is_none() {
                xa_gtyp_join_eval(nth(4, fr), nth(5, fr), cons(vec![2, reverse(ndone), nth(6, fr)], rem), dyn_, n, strict_p)
            } else {
                xa_gtyp_join_eval(head(r1), head(r2), cons(vec![1, ndone, tail(r1), tail(r2), nth(4, fr), nth(5, fr), nth(6, fr)], rem), dyn_, n, strict_p)
            }
        } else if (kind == 2) {
            xa_gtyp_join_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), rem, dyn_, n, strict_p)
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let r1 = nth(2, fr);
            let r2 = nth(3, fr);
            let expl = nth(4, fr);
            if r1.is_none() {
                xa_gtyp_join_cont(if al_truthy(&(expl)) {
                    vec!["values", reverse(ndone), true]
                } else {
                    vec!["values", reverse(ndone)]
                }, rem, dyn_, n, strict_p)
            } else {
                xa_gtyp_join_eval(head(r1), head(r2), cons(vec![3, ndone, tail(r1), tail(r2), expl], rem), dyn_, n, strict_p)
            }
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let r1 = nth(2, fr);
            let r2 = nth(3, fr);
            if r1.is_none() {
                xa_gtyp_join_cont(vec!["h", "vec", reverse(ndone)], rem, dyn_, n, strict_p)
            } else {
                xa_gtyp_join_eval(head(r1), head(r2), cons(vec![5, ndone, tail(r1), tail(r2)], rem), dyn_, n, strict_p)
            }
        } else {
            xa_gtyp_join_cont(xa_gtyp_mk_opt_k(val, nth(1, fr)), rem, dyn_, n, strict_p)
        }
    }
}

/// Joins two branch types during generic inference: ignores `"__err__"`, unifies UVs, and widens gradual mismatches.
pub fn xa_gtyp_join2(t1: Val, t2: Val, dyn_: Val) -> Val {
    xa_gtyp_join_eval(t1, t2, None, dyn_, 0, None)
}

/// Joins two branch types with explicit strictness flag `strict-p` (`t` promotes `"nil"` + `T` to `(? T)`).
pub fn xa_gtyp_join2_strict(t1: Val, t2: Val, dyn_: Val, strict_p: Val) -> Val {
    xa_gtyp_join_eval(t1, t2, None, dyn_, 0, strict_p)
}

/// Rebinds a local and replaces its variant/alias facts while advancing the binding version.
pub fn xa_gtyp_env_rebind(vn: Val, tp: Val, alias: Val, env: Val) -> Val {
    let tm = xa_avl_put(vn, tp, head(env));
    let vt0 = tail(env);
    let vkey = concat(" ?ver:", vn);
    let ver = xa_sb_get_val(vkey, vt0);
    let nver = (if (al_truthy(&(ver)) || al_truthy(&(xa_sb_has_p(vkey, vt0)))) { (ver + 1) } else { 1 });
    let vt1 = xa_avl_put(vn, None, vt0);
    cons(tm, map_put(map_put(vt1, concat(" ?al:", vn), alias), vkey, nver))
}

/// Updates a variable's generic type and invalidates variant facts or aliases from its old binding.
pub fn xa_gtyp_env_put(vn: Val, tp: Val, env: Val) -> Val {
    xa_gtyp_env_rebind(vn, tp, None, env)
}

/// Binds `vn` to `tp` and records a version-checked immutable alias to `rhs` when `rhs` is an unmutated local symbol.
pub fn xa_gtyp_env_put_alias(vn: Val, tp: Val, rhs: Val, evalenv: Val, mset: Val, cenv: Val) -> Val {
    let alias = if (symbolp(rhs) && (!rhs.is_none()) && (xa_sb_has_p(vn, mset)).is_none()) {
        {
            let rnm = rhs.to_string();
            if ((!(rnm == vn)) &&
                (xa_sb_has_p(rnm, mset)).is_none() &&
                al_truthy(&(xa_sb_has_p(rnm, head(evalenv))))) {
                let evh = xa_sb_get(concat(" ?ver:", rnm), tail(evalenv));
                cons(rnm, (if evh.is_none() { 0 } else { tail(evh) }))
            } else {
                None
            }
        }
    } else {
        None
    };
    xa_gtyp_env_rebind(vn, tp, alias, cenv)
}

/// Propagates an ADT variant refinement along version-checked immutable `let` aliases (e.g., `match` scrutinee temps).
pub fn xa_gtyp_refine_alias_chain(cur: Val, rt: Val, vfields: Val, env1: Val, vt1: Val, steps: Val) -> Val {
    let env2 = (if rt.is_none() { env1 } else { xa_avl_put(cur, rt, env1) });
    let vt2 = xa_avl_put(cur, vfields, vt1);
    let ahit = (if (steps <= 0) { None } else { xa_avl_get(concat(" ?al:", cur), vt2) });
    if (ahit.is_none() || tail(ahit).is_none()) {
        cons(env2, vt2)
    } else {
        let tgt = head(tail(ahit));
        let ever = tail(tail(ahit));
        let vh = xa_avl_get(concat(" ?ver:", tgt), vt2);
        let aver = (if vh.is_none() { 0 } else { tail(vh) });
        if (aver == ever) {
            xa_gtyp_refine_alias_chain(tgt, rt, vfields, env2, vt2, (steps - 1))
        } else {
            cons(env2, vt2)
        }
    }
}

/// Binds formal parameters to their instantiated generic types in the local generic type environment.
pub fn xa_gtyp_env_bind_params(params: Val, ptypes: Val, env: Val) -> Val {
    if params.is_none() {
        env
    } else {
        let tp = (if ptypes.is_none() { None } else { head(ptypes) });
        let rp = (if ptypes.is_none() { None } else { tail(ptypes) });
        xa_gtyp_env_bind_params(tail(params), rp, xa_gtyp_env_put(head(params).to_string(), tp, env))
    }
}

/// Tests whether union member `m` is an instance of the ADT `dstr` (`"struct:<name>"`) a variant tag belongs to.
pub fn xa_gtyp_adt_of_tag_p(m: Val, dstr: Val) -> Val {
    (
        (stringp(m) && (m == dstr)) ||
        (pairp(m) && ((head(m) == "g") && (concat("struct:", nth(1, m)) == dstr)))
    )
}

/// Tests whether a closed-union member other than the matched ADT can never pass that ADT's `match` discriminant
/// test (a vector holding the variant's tag fixnum in slot 0): non-vectors fail `vecp`, a struct keeps a header symbol
/// in slot 0, and another ADT's variants carry other tags. A plain vector or tuple may hold that fixnum and a `pvec` is
/// opaque to the test's flat-vector reads (rejected on it), so they (or a member of unknown kind) block narrowing.
pub fn xa_gtyp_adt_tag_other_safe_p(m: Val) -> Val {
    let k = xa_gtyp_member_kind(m);
    ((!k.is_none()) && (!(al_truthy(&(xa_str_in(k, "vec", "tuple", "pvec"))))))
}

/// Scans a closed union's members for the single instance of ADT `dstr`, returning it when every other member
/// is safe per `xa-gtyp-adt-tag-other-safe-p`, else nil.
pub fn xa_gtyp_adt_tag_member_loop(ms: Val, dstr: Val, subst: Val, hit: Val) -> Val {
    if ms.is_none() {
        hit
    } else {
        let m = xa_gtyp_deref(head(ms), subst);
        if al_truthy(&(xa_gtyp_adt_of_tag_p(m, dstr))) {
            if hit.is_none() {
                xa_gtyp_adt_tag_member_loop(tail(ms), dstr, subst, m)
            } else {
                None
            }
        } else if al_truthy(&(xa_gtyp_adt_tag_other_safe_p(m))) {
            xa_gtyp_adt_tag_member_loop(tail(ms), dstr, subst, hit)
        } else {
            None
        }
    }
}

/// Member of a closed-union or nullable scrutinee type `vt` that a passed discriminant test for variant tag
/// `tagk` proves the value has (`(? (Opt i64))` or `(or (Opt i64) str)` -> `(Opt i64)`), or nil when `vt`
/// is neither or the tag cannot single one member out soundly.
pub fn xa_gtyp_adt_tag_member(vt: Val, tagk: Val, st0: Val, subst: Val) -> Val {
    let dstr = xa_sb_get_val(concat("datatag:", tagk.to_string()), st0);
    let isopt = (pairp(vt) && (head(vt) == "?"));
    let inner = (if al_truthy(&(isopt)) { xa_gtyp_deref(nth(1, vt), subst) } else { vt });
    if (!stringp(dstr)) {
        None
    } else if al_truthy(&(xa_gtyp_or_p(inner))) {
        xa_gtyp_adt_tag_member_loop(nth(1, inner), dstr, subst, None)
    } else if (al_truthy(&(isopt)) && al_truthy(&(xa_gtyp_adt_of_tag_p(inner, dstr)))) {
        inner
    } else {
        None
    }
}

/// Refines a generic or concrete ADT variable's per-field types in `env` for discriminant `tagk` via `__xa_data_meta`.
/// A nullable or closed-union variable is first narrowed to the ADT member the passed tag test proves.
pub fn xa_gtyp_refine_adt_var(vnm: Val, tagk: Val, env0: Val, state: Val, dyn_: Val) -> Val {
    let vhit = xa_avl_get(vnm, head(env0));
    if vhit.is_none() {
        env0
    } else {
        let vt0 = xa_gtyp_deref(tail(vhit), head(dyn_));
        let um = xa_gtyp_adt_tag_member(vt0, tagk, state[3], head(dyn_));
        let vt = (if um.is_none() { vt0 } else { um });
        let env = (if um.is_none() { env0 } else { xa_gtyp_env_put(vnm, um, env0) });
        if ((pairp(vt) && (head(vt) == "g")) || (stringp(vt) && al_truthy(&(xa_typ_is_struct_p(vt))))) {
            let isgen = (pairp(vt) && (head(vt) == "g"));
            let tname = if al_truthy(&(isgen)) {
                nth(1, vt)
            } else {
                (&vt[7..vt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            };
            let targs = (if al_truthy(&(isgen)) { nth(2, vt) } else { None });
            let st0 = state[3];
            let dthit = xa_sb_get_val(concat("datatag:", tagk.to_string()), st0);
            if ((!dthit.is_none()) && (dthit == concat("struct:", tname))) {
                let dhit = xa_sb_get_val(concat("data:", tname), st0);
                let tm = xa_sb_get_val(concat(" ?typmeta:", tname), st0);
                if ((!dhit.is_none()) && (!tm.is_none())) {
                    let base = head(dhit);
                    let idx = (tagk - base);
                    let tparams = nth(1, tm);
                    let rawvars = nth(2, tm);
                    if ((idx >= 0) && (idx < xa_list_len(rawvars))) {
                        let rawfields = tail(nth(idx, rawvars));
                        let tmap = (if al_truthy(&(isgen)) { xa_gtyp_bind_tmap(tparams, targs, None) } else { None });
                        let vfields = xa_gtyp_raw_list(rawfields, tmap, st0, None);
                        let rt = if al_truthy(&(isgen)) {
                            {
                                let vtmap = xa_gtyp_variant_tmap(tparams, rawfields, tmap);
                                let ntargs = xa_gtyp_uvs_from_tmap(tparams, vtmap, None);
                                vec!["g", tname, ntargs]
                            }
                        } else {
                            None
                        };
                        xa_gtyp_refine_alias_chain(vnm, rt, vfields, head(env), tail(env), 16)
                    } else {
                        env
                    }
                } else {
                    env
                }
            } else {
                env
            }
        } else {
            env
        }
    }
}

/// Verifies a builtin operator symbol in a refinement guard is unshadowed (either a `__xa_b_` alias or absent
/// from lexical `env` and module `funs`).
pub fn xa_gtyp_unshadowed_bi_p(raw_hn: Val, env: Val, state: Val) -> Val {
    al_or(
        xa_bi_alias_p(raw_hn),
        || ((xa_avl_get(raw_hn, head(env))).is_none() && (xa_sb_get(raw_hn, state[1])).is_none())
    )
}

/// Extracts `(var-name . tag-int)` from an unshadowed ADT discriminant equality test `(eq|fx=|= (vec-ref v 0) k)`.
pub fn xa_gtyp_tag_eq_pair(condexpr: Val, env: Val, state: Val) -> Val {
    if (pairp(condexpr) && symbolp(head(condexpr)) && (xa_list_len(tail(condexpr)) == 2)) {
        let rhn = head(condexpr).to_string();
        let hn = xa_bi_name(rhn);
        if (((hn == "eq") || (hn == "fx=") || (hn == "=")) &&
            al_truthy(&(xa_gtyp_unshadowed_bi_p(rhn, env, state)))) {
            let a = nth(1, condexpr);
            let b = nth(2, condexpr);
            if (pairp(a) &&
                symbolp(head(a)) &&
                (xa_bi_name(head(a).to_string()) == "vec-ref") &&
                al_truthy(&(xa_gtyp_unshadowed_bi_p(head(a).to_string(), env, state))) &&
                (xa_list_len(tail(a)) == 2) &&
                symbolp(nth(1, a)) &&
                (nth(2, a) == 0) &&
                numberp(b)) {
                cons((nth(1, a)).to_string(), b)
            } else if (pairp(b) &&
                symbolp(head(b)) &&
                (xa_bi_name(head(b).to_string()) == "vec-ref") &&
                al_truthy(&(xa_gtyp_unshadowed_bi_p(head(b).to_string(), env, state))) &&
                (xa_list_len(tail(b)) == 2) &&
                symbolp(nth(1, b)) &&
                (nth(2, b) == 0) &&
                numberp(a)) {
                cons((nth(1, b)).to_string(), a)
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

/// Tests whether a type is a function type with at least one parameter (never a valid `xa-try` thunk).
pub fn xa_gtyp_fn_arity_pos_p(tp: Val, dyn_: Val) -> Val {
    let d = xa_gtyp_deref(tp, head(dyn_));
    (pairp(d) && ((head(d) == "fn") && (pairp(tail(d)) && pairp(nth(1, d)))))
}

/// A call head still names the builtin (no local binding or module function shadows it), so a type test through it
/// may narrow its argument.
pub fn xa_gtyp_builtin_head_p(hs: Val, env: Val, state: Val) -> Val {
    ((xa_sb_has_p(hs, head(env))).is_none() && (xa_sb_has_p(hs, state[1])).is_none())
}

/// Maps a canonical union member type to the runtime kind name predicate narrowing reasons about, or `nil`
/// when the member's runtime kind is not statically known (rigid type parameters, unification variables).
pub fn xa_gtyp_member_kind(m: Val) -> Val {
    if stringp(m) {
        if al_truthy(&(xa_typ_is_struct_p(m))) {
            "struct"
        } else {
            m
        }
    } else if pairp(m).is_none() {
        None
    } else if (head(m) == "fn") {
        "fn"
    } else if (head(m) == "vn") {
        nth(1, m)
    } else if ((head(m) == "g") || (head(m) == "m") || (head(m) == "h")) {
        let c = nth(1, m);
        if al_truthy(&(xa_str_in(c, "list", "vec", "pvec", "map", "pair", "future", "pid", "tuple"))) {
            c
        } else {
            "struct"
        }
    } else {
        None
    }
}

/// Tests whether 1-arg builtin predicate `bn` is GUARANTEED true for every value of runtime kind `k`; the
/// conservative gaps (`numberp` vs `f64`, `fixnump` vs a 61..64-bit `allowbig` `i64`, `symbolp` vs `bool`, `pairp`
/// vs a `list`/`pair` that may be the empty list, `vecp` vs `pvec`, `__xa_plain_vec_p` vs raw `f64`/`i64` structs)
/// are what keeps false-branch union narrowing sound.
pub fn xa_gtyp_pred_kind_must_p(bn: Val, k: Val) -> Val {
    if k.is_none() {
        None
    } else if (bn == "stringp") {
        (k == "str")
    } else if (bn == "f64p") {
        (k == "f64")
    } else if (bn == "numberp") {
        ((k == "i64") || (k == "int"))
    } else if (bn == "integerp") {
        ((k == "i64") || (k == "int"))
    } else if (bn == "symbolp") {
        (k == "sym")
    } else if (bn == "slicep") {
        (k == "slice")
    } else if (bn == "strbufp") {
        (k == "strbuf")
    } else if (bn == "pidp") {
        (k == "pid")
    } else if (bn == "pairp") {
        None
    } else if (bn == "mapp") {
        (k == "map")
    } else if (bn == "pvecp") {
        (k == "pvec")
    } else if (bn == "functionp") {
        (k == "fn")
    } else if (bn == "futurep") {
        (k == "future")
    } else if (bn == "vecp") {
        xa_str_in(k, "vec", "tuple", "struct")
    } else if (bn == "__xa_plain_vec_p") {
        xa_str_in(k, "vec", "tuple")
    } else if al_truthy(&(xa_str_in(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"))) {
        (k == (&bn[0..(bn.len() - 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        None
    }
}

/// Tests whether 1-arg builtin predicate `bn` CAN hold for some value of runtime kind `k` (unknown kinds always can).
pub fn xa_gtyp_pred_kind_may_p(bn: Val, k: Val) -> Val {
    if k.is_none() {
        true
    } else if (bn == "numberp") {
        xa_str_in(k, "i64", "int", "num", "f64")
    } else if (bn == "integerp") {
        xa_str_in(k, "i64", "int", "num")
    } else if (bn == "fixnump") {
        xa_str_in(k, "i64", "int", "num")
    } else if (bn == "f64p") {
        ((k == "f64") || (k == "num"))
    } else if (bn == "symbolp") {
        ((k == "sym") || (k == "bool"))
    } else if (bn == "pairp") {
        ((k == "pair") || (k == "list"))
    } else if ((bn == "vecp") || (bn == "__xa_plain_vec_p")) {
        xa_str_in(k, "vec", "tuple", "struct", "pvec")
    } else {
        xa_gtyp_pred_kind_must_p(bn, k)
    }
}

/// Keeps every union member whose runtime kind can satisfy `bn` (the true-branch partition).
pub fn xa_gtyp_or_filter_may(bn: Val, ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_or_filter_may(bn, tail(ms), if al_truthy(&(xa_gtyp_pred_kind_may_p(bn, xa_gtyp_member_kind(head(ms))))) {
            cons(head(ms), acc)
        } else {
            acc
        })
    }
}

/// Keeps every union member for which `bn` is not guaranteed true (the sound false-branch partition).
pub fn xa_gtyp_or_filter_keep(bn: Val, ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_or_filter_keep(bn, tail(ms), if al_truthy(&(xa_gtyp_pred_kind_must_p(bn, xa_gtyp_member_kind(head(ms))))) {
            acc
        } else {
            cons(head(ms), acc)
        })
    }
}

/// Narrows a closed-union local through a 1-arg builtin predicate, returning `(t . narrowed)` or `nil` when
/// the branch learns nothing; `isopt` re-adds `"nil"` on the false branch because no such predicate holds for `nil`.
pub fn xa_gtyp_narrow_or_pred(bn: Val, ms: Val, isopt: Val, truth: Val) -> Val {
    if al_truthy(&(truth)) {
        let sel = xa_gtyp_or_filter_may(bn, ms, None);
        if sel.is_none() {
            None
        } else {
            cons(true, xa_gtyp_mk_or(sel))
        }
    } else {
        let sel = xa_gtyp_or_filter_keep(bn, ms, None);
        if (xa_list_len(sel) == xa_list_len(ms)) {
            None
        } else if (sel.is_none() && isopt.is_none()) {
            None
        } else {
            cons(true, xa_gtyp_mk_or((if al_truthy(&(isopt)) { cons("nil", sel) } else { sel })))
        }
    }
}

/// Tests whether a union member is exactly the concrete or generic struct/ADT named `base`.
pub fn xa_gtyp_sp_member_must_p(base: Val, m: Val) -> Val {
    ((m == concat("struct:", base)) || (pairp(m) && ((head(m) == "g") && (nth(1, m) == base))))
}

/// Tests whether a union member could be the struct/ADT named `base`: an exact match, an unknown runtime
/// kind, or (for a BOXED struct only) an anonymous vector-shaped member. A boxed struct is a tagged
/// vector, so a `(vec ...)` / `(tuple ...)` member can carry the same length and tag slot and must survive
/// the true-branch partition; an unboxed raw all-`i64` / all-`f64` struct is told apart precisely at
/// runtime and keeps the sharper narrowing.
pub fn xa_gtyp_sp_member_may_p(base: Val, m: Val, boxed: Val) -> Val {
    let k = xa_gtyp_member_kind(m);
    al_or(
        xa_gtyp_sp_member_must_p(base, m),
        || (k.is_none() || ((!boxed.is_none()) && ((k == "vec") || (k == "tuple"))))
    )
}

/// Reports whether the struct/ADT named `base` is BOXED (a tagged vector) rather than an unboxed raw
/// all-`i64` / all-`f64` struct; unknown names stay boxed, the conservative answer.
pub fn xa_gtyp_struct_boxed_p(base: Val, st0: Val) -> Val {
    let srec = xa_sb_get_val(concat("struct:", base), st0);
    if (srec.is_none() || numberp(head(srec)).is_none()) {
        true
    } else {
        let isgen = (!(xa_sb_get_val(concat(" ?gstruct:", base), st0)).is_none());
        let isf64 = (if isgen.is_none() { xa_typ_all_f64_fields_p(tail(srec)) } else { None });
        let isi64 = if isgen.is_none() {
            (if isf64.is_none() { xa_typ_all_i64_fields_p(tail(srec)) } else { None })
        } else {
            None
        };
        (isf64.is_none() && isi64.is_none())
    }
}

/// True-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate.
pub fn xa_gtyp_or_filter_sp_may(base: Val, ms: Val, boxed: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_or_filter_sp_may(base, tail(ms), boxed, if al_truthy(&(xa_gtyp_sp_member_may_p(base, head(ms), boxed))) {
            cons(head(ms), acc)
        } else {
            acc
        })
    }
}

/// False-branch partition of a union under a `<Struct>-p` / `<Data>-p` predicate.
pub fn xa_gtyp_or_filter_sp_keep(base: Val, ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_or_filter_sp_keep(base, tail(ms), (if al_truthy(&(xa_gtyp_sp_member_must_p(base, head(ms)))) { acc } else { cons(head(ms), acc) }))
    }
}

/// Narrows a closed-union local through a compiler-generated struct/ADT predicate; `boxed` says whether
/// the struct is a tagged vector, which decides if anonymous vector-shaped members survive the true branch.
pub fn xa_gtyp_narrow_or_sp(base: Val, ms: Val, isopt: Val, truth: Val, boxed: Val) -> Val {
    if al_truthy(&(truth)) {
        let sel = xa_gtyp_or_filter_sp_may(base, ms, boxed, None);
        if sel.is_none() {
            None
        } else {
            cons(true, xa_gtyp_mk_or(sel))
        }
    } else {
        let sel = xa_gtyp_or_filter_sp_keep(base, ms, None);
        if (xa_list_len(sel) == xa_list_len(ms)) {
            None
        } else if (sel.is_none() && isopt.is_none()) {
            None
        } else {
            cons(true, xa_gtyp_mk_or((if al_truthy(&(isopt)) { cons("nil", sel) } else { sel })))
        }
    }
}

/// Narrows a local's generic type under a genuine `<Struct>-p` / `<Data>-p` test, covering nullable and closed-union
/// locals; `strict` additionally requires the positive narrowing to be admissible (unknown, `vec`, `__err__`, a
/// unification variable, or already that struct/ADT), as source-level `<base>-p` tests demand, while the
/// compiler-generated raw-struct tests narrow unconditionally. `boxed` marks a tagged-vector layout,
/// which an anonymous `(vec ...)` / `(tuple ...)` union member can impersonate. A struct/ADT whose declared fields
/// make a definite effect claim (`xa-gtyp-nom-claim-p` under `subst`) is never narrowed INTO: the predicate checks
/// only the tag and length, so a forged `(vec '__struct_holder2 io-router)` would pass for a pure one.
pub fn xa_gtyp_narrow_struct_type(base: Val, cur: Val, truth: Val, strict: Val, boxed: Val, subst: Val) -> Val {
    let isopt = (pairp(cur) && (head(cur) == "?"));
    let inner = (if al_truthy(&(isopt)) { nth(1, cur) } else { cur });
    if al_truthy(&(xa_gtyp_or_p(inner))) {
        xa_gtyp_narrow_or_sp(base, nth(1, inner), isopt, truth, boxed)
    } else if al_truthy(&(truth)) {
        if al_truthy(&(xa_gtyp_sp_member_must_p(base, inner))) {
            cons(true, inner)
        } else if al_truthy(&(xa_gtyp_nom_claim_p(concat("struct:", base), subst))) {
            None
        } else if (strict.is_none() ||
            inner.is_none() ||
            (inner == "vec") ||
            (inner == "__err__") ||
            (pairp(inner) && ((head(inner) == "uv") || (head(inner) == "u")))) {
            cons(true, concat("struct:", base))
        } else {
            None
        }
    } else if (al_truthy(&(isopt)) && al_truthy(&(xa_gtyp_sp_member_must_p(base, inner)))) {
        cons(true, "nil")
    } else {
        None
    }
}

/// Reports whether `inner` is unknown (`any`/`uv`/`u`/`__err__`) or already equal to `target` for safe positive narrowing.
pub fn xa_gtyp_narrow_scalar_ok_p(inner: Val, target: Val) -> Val {
    (
        inner.is_none() ||
        (
            (inner == target) ||
            ((inner == "__err__") || (pairp(inner) && ((head(inner) == "uv") || (head(inner) == "u"))))
        )
    )
}

/// Tests whether 1-arg builtin predicate `bn` is exactly the kind test of a length-indexed vector term, so
/// narrowing keeps the length index instead of collapsing to the unindexed kind.
pub fn xa_gtyp_vn_pred_match_p(bn: Val, inner: Val) -> Val {
    if al_truthy(&(xa_gtyp_vn_p(inner))) {
        ((bn == concat(nth(1, inner), "p")) || ((nth(1, inner) == "vec") && (bn == "__xa_plain_vec_p")))
    } else {
        None
    }
}

/// Names the 1-argument builtins `xa-gtyp-narrow-pred-type` actually narrows on. Every other builtin
/// (`len`, `f64-vec-len`, `vec-len`, ...) only reads its argument, so a truthy result says nothing about
/// the argument's type and must never narrow it (least of all to the bottom type `"__err__"`).
pub fn xa_gtyp_narrow_pred_bn_p(bn: Val) -> Val {
    if (bn == "strbufp") {
        true
    } else {
        al_or(
            xa_str_in(bn, "stringp", "f64p", "numberp", "integerp", "fixnump", "symbolp", "slicep", "pidp"),
            || al_or(
                xa_str_in(bn, "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp"),
                || al_or(
                    xa_str_in(bn, "pvecp", "mapp", "pairp", "functionp", "futurep"),
                    || xa_str_in(bn, "vecp", "__xa_plain_vec_p")
                )
            )
        )
    }
}

/// Narrows a local variable's type `cur` when a 1-arg builtin predicate `bn` holds (`truth=t`) or fails (`truth=nil` on `(? T)`
/// or a closed union), refining rigid `("tp" a)` to `("tp" a "vec")` under positive `vecp` (through a nullable `(? ("tp" a))`
/// too) and leaving all other rigid type parameters unchanged. A builtin that is not a type predicate narrows nothing.
pub fn xa_gtyp_narrow_pred_type(bn: Val, cur: Val, truth: Val) -> Val {
    let isopt = (pairp(cur) && (head(cur) == "?"));
    let inner = (if al_truthy(&(isopt)) { nth(1, cur) } else { cur });
    if xa_gtyp_narrow_pred_bn_p(bn).is_none() {
        None
    } else if al_truthy(&(xa_gtyp_or_p(inner))) {
        xa_gtyp_narrow_or_pred(bn, nth(1, inner), isopt, truth)
    } else if (pairp(inner) && (head(inner) == "tp")) {
        if (al_truthy(&(truth)) && (bn == "vecp")) {
            cons(true, vec!["tp", nth(1, inner), "vec"])
        } else {
            None
        }
    } else if truth.is_none() {
        if (al_truthy(&(isopt)) &&
            (((bn == "stringp") && (inner == "str")) ||
                ((bn == "f64p") && (inner == "f64")) ||
                ((bn == "numberp") && ((inner == "i64") || (inner == "int"))) ||
                ((bn == "integerp") && ((inner == "i64") || (inner == "int"))) ||
                ((bn == "fixnump") && (inner == "i64")) ||
                ((bn == "symbolp") && (inner == "sym")) ||
                ((bn == "slicep") && (inner == "slice")) ||
                ((bn == "strbufp") && (inner == "strbuf")) ||
                ((bn == "pidp") &&
                    ((inner == "pid") || (pairp(inner) && (head(inner) == "g") && (nth(1, inner) == "pid")))) ||
                al_truthy(&(xa_gtyp_vn_pred_match_p(bn, inner))) ||
                ((bn == "i64-vecp") && (inner == "i64-vec")) ||
                ((bn == "f64-vecp") && (inner == "f64-vec")) ||
                ((bn == "f32-vecp") && (inner == "f32-vec")) ||
                ((bn == "i32-vecp") && (inner == "i32-vec")) ||
                ((bn == "u8-vecp") && (inner == "u8-vec")) ||
                ((bn == "pvecp") &&
                    ((inner == "pvec") || (pairp(inner) && (head(inner) == "g") && (nth(1, inner) == "pvec")))) ||
                ((bn == "mapp") &&
                    ((inner == "map") ||
                        (pairp(inner) && ((head(inner) == "g") || (head(inner) == "m")) && (nth(1, inner) == "map")))) ||
                ((bn == "pairp") &&
                    ((inner == "pair") || (pairp(inner) && (head(inner) == "g") && (nth(1, inner) == "pair")))) ||
                ((bn == "functionp") && ((inner == "fn") || (pairp(inner) && (head(inner) == "fn")))) ||
                ((bn == "futurep") &&
                    ((inner == "future") || (pairp(inner) && (head(inner) == "g") && (nth(1, inner) == "future")))) ||
                ((bn == "vecp") &&
                    ((inner == "vec") ||
                        (stringp(inner) && al_truthy(&(xa_typ_is_struct_p(inner)))) ||
                        (pairp(inner) && (head(inner) == "h") && (nth(1, inner) == "vec")) ||
                        (pairp(inner) &&
                            (head(inner) == "g") &&
                            (!(al_truthy(&(xa_str_in(nth(1, inner), "list", "pair", "map", "pvec", "future", "pid")))))))))) {
            cons(true, "nil")
        } else {
            None
        }
    } else if al_truthy(&(xa_gtyp_vn_p(inner))) {
        if al_truthy(&(xa_gtyp_vn_pred_match_p(bn, inner))) {
            cons(true, inner)
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "stringp") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "str"))) {
            cons(true, "str")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "f64p") {
        if ((inner == "num") || al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "f64")))) {
            cons(true, "f64")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "numberp") {
        if al_truthy(&(xa_str_in(inner, "i64", "int", "num", "f64"))) {
            cons(true, inner)
        } else {
            None
        }
    } else if (bn == "integerp") {
        if (inner == "i64") {
            cons(true, "i64")
        } else if ((inner == "int") || (inner == "num")) {
            cons(true, "int")
        } else if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "int"))) {
            cons(true, "int")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "fixnump") {
        if (al_truthy(&(xa_str_in(inner, "i64", "int", "num"))) ||
            al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "i64")))) {
            cons(true, "i64")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "symbolp") {
        if ((inner == "bool") || (inner == "nil")) {
            None
        } else if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "sym"))) {
            cons(true, "sym")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "slicep") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "slice"))) {
            cons(true, "slice")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "strbufp") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "strbuf"))) {
            cons(true, "strbuf")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "pidp") {
        if (pairp(inner) && (head(inner) == "g") && (nth(1, inner) == "pid")) {
            cons(true, inner)
        } else if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "pid"))) {
            cons(true, "pid")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "i64-vecp") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "i64-vec"))) {
            cons(true, "i64-vec")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "f64-vecp") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "f64-vec"))) {
            cons(true, "f64-vec")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "f32-vecp") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "f32-vec"))) {
            cons(true, "f32-vec")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "i32-vecp") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "i32-vec"))) {
            cons(true, "i32-vec")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "u8-vecp") {
        if al_truthy(&(xa_gtyp_narrow_scalar_ok_p(inner, "u8-vec"))) {
            cons(true, "u8-vec")
        } else {
            cons(true, "__err__")
        }
    } else if (bn == "pvecp") {
        if ((inner == "pvec") || (pairp(inner) && (head(inner) == "g") && (nth(1, inner) == "pvec"))) {
            cons(true, inner)
        } else {
            cons(true, "pvec")
        }
    } else if (bn == "mapp") {
        if ((inner == "map") ||
            (pairp(inner) && ((head(inner) == "g") || (head(inner) == "m")) && (nth(1, inner) == "map"))) {
            cons(true, inner)
        } else {
            cons(true, "map")
        }
    } else if (bn == "pairp") {
        if ((inner == "pair") ||
            (inner == "list") ||
            (pairp(inner) &&
                ((head(inner) == "g") || (head(inner) == "h")) &&
                ((nth(1, inner) == "pair") || (nth(1, inner) == "list")))) {
            cons(true, inner)
        } else {
            cons(true, "pair")
        }
    } else if (bn == "functionp") {
        if ((inner == "fn") || (pairp(inner) && (head(inner) == "fn"))) {
            cons(true, inner)
        } else {
            cons(true, "fn")
        }
    } else if (bn == "futurep") {
        if ((inner == "future") || (pairp(inner) && (head(inner) == "g") && (nth(1, inner) == "future"))) {
            cons(true, inner)
        } else {
            cons(true, "future")
        }
    } else if ((bn == "vecp") || (bn == "__xa_plain_vec_p")) {
        if ((inner == "vec") ||
            (inner == "pvec") ||
            (stringp(inner) && al_truthy(&(xa_typ_is_struct_p(inner)))) ||
            (pairp(inner) && (head(inner) == "h") && (nth(1, inner) == "vec")) ||
            (pairp(inner) &&
                (head(inner) == "g") &&
                (!(al_truthy(&(xa_str_in(nth(1, inner), "list", "pair", "map", "future", "pid"))))))) {
            cons(true, inner)
        } else {
            cons(true, "vec")
        }
    } else {
        None
    }
}

/// Verifies that top-level `<base>-p` is the unmodified compiler-generated struct or ADT predicate (not a user redef).
pub fn xa_gtyp_gen_pred_p(rhn: Val, base: Val, funs: Val, st0: Val) -> Val {
    let frec = xa_sb_get_val(rhn, funs);
    if (frec.is_none() ||
        (!(nth(1, frec) == 1)) ||
        (pairp(nth(3, frec))).is_none() ||
        (!(tail(nth(3, frec))).is_none())) {
        None
    } else {
        let b0 = head(nth(3, frec));
        let srec = xa_sb_get_val(concat("struct:", base), st0);
        if ((!srec.is_none()) && numberp(head(srec)) && (head(srec) >= 0)) {
            let nf = head(srec);
            let tag = string_to_symbol(concat("__struct_", base));
            let isgen = (!(xa_sb_get_val(concat(" ?gstruct:", base), st0)).is_none());
            let isf64 = (if isgen.is_none() { xa_typ_all_f64_fields_p(tail(srec)) } else { None });
            let isi64 = if isgen.is_none() {
                (if isf64.is_none() { xa_typ_all_i64_fields_p(tail(srec)) } else { None })
            } else {
                None
            };
            if al_truthy(&(isf64)) {
                (b0 == vec![sym("__xa_raw_f64_struct_p"), sym("v"), nf, vec![sym("quote"), tag]])
            } else if al_truthy(&(isi64)) {
                (b0 == vec![sym("__xa_raw_i64_struct_p"), sym("v"), nf, vec![sym("quote"), tag]])
            } else {
                if pairp(b0) {
                    if (head(b0) == sym("and")) {
                        if (xa_list_len(tail(b0)) == 2) {
                            {
                                let p1 = nth(1, b0);
                                let p2 = nth(2, b0);
                                if pairp(p1) {
                                    if symbolp(head(p1)) {
                                        if (xa_list_len(tail(p1)) == 1) {
                                            if (nth(1, p1) == sym("v")) {
                                                if ((head(p1).to_string() == "__xa_plain_vec_p") || (xa_bi_name(head(p1).to_string()) == "vecp")) {
                                                    if pairp(p2) {
                                                        if (head(p2) == sym("and")) {
                                                            if (xa_list_len(tail(p2)) == 2) {
                                                                {
                                                                    let p2a = nth(1, p2);
                                                                    let p2b = nth(2, p2);
                                                                    (
                                                                        pairp(p2a) &&
                                                                        (
                                                                            symbolp(head(p2a)) &&
                                                                            (
                                                                                (xa_bi_name(head(p2a).to_string()) == "fx=") &&
                                                                                (
                                                                                    (xa_list_len(tail(p2a)) == 2) &&
                                                                                    (
                                                                                        (nth(2, p2a) == (nf + 1)) &&
                                                                                        (
                                                                                            pairp(nth(1, p2a)) &&
                                                                                            (
                                                                                                symbolp(head(nth(1, p2a))) &&
                                                                                                (
                                                                                                    (xa_bi_name((head(nth(1, p2a))).to_string()) == "vec-len") &&
                                                                                                    (
                                                                                                        (xa_list_len(tail(nth(1, p2a))) == 1) &&
                                                                                                        (
                                                                                                            (nth(1, nth(1, p2a)) == sym("v")) &&
                                                                                                            (
                                                                                                                pairp(p2b) &&
                                                                                                                (
                                                                                                                    symbolp(head(p2b)) &&
                                                                                                                    (
                                                                                                                        (xa_bi_name(head(p2b).to_string()) == "eq") &&
                                                                                                                        (
                                                                                                                            (xa_list_len(tail(p2b)) == 2) &&
                                                                                                                            (
                                                                                                                                (nth(2, p2b) == vec![sym("quote"), tag]) &&
                                                                                                                                (
                                                                                                                                    pairp(nth(1, p2b)) &&
                                                                                                                                    (
                                                                                                                                        symbolp(head(nth(1, p2b))) &&
                                                                                                                                        (
                                                                                                                                            (xa_bi_name((head(nth(1, p2b))).to_string()) == "vec-ref") &&
                                                                                                                                            (
                                                                                                                                                (xa_list_len(tail(nth(1, p2b))) == 2) &&
                                                                                                                                                ((nth(1, nth(1, p2b)) == sym("v")) && (nth(2, nth(1, p2b)) == 0))
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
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
        } else if ((!srec.is_none()) && numberp(head(srec)) && (head(srec) == -1) && pairp(tail(srec))) {
            let drec = tail(srec);
            let dbase = head(drec);
            let dhi = (dbase + xa_list_len(nth(1, drec)));
            (b0 == vec![
                sym("if"),
                vec![sym("vecp"), sym("x")],
                vec![
                    sym("if"),
                    vec![sym(">="), vec![sym("vec-len"), sym("x")], 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("__dt"), vec![sym("vec-ref"), sym("x"), 0]]],
                        vec![
                            sym("if"),
                            vec![sym("numberp"), sym("__dt")],
                            vec![sym("if"), vec![sym(">="), sym("__dt"), dbase], vec![sym("<"), sym("__dt"), dhi], None],
                            None
                        ]
                    ],
                    None
                ],
                None
            ])
        } else {
            None
        }
    }
}

/// Pushes every condition in `xs` paired with polarity `truth` onto narrowing worklist `stk`.
pub fn xa_gtyp_narrow_push(xs: Val, truth: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_gtyp_narrow_push(tail(xs), truth, cons(cons(head(xs), truth), stk))
    }
}

/// Polarity-aware flow-sensitive type narrowing for `if`, `cond`, `and`, `or` handling nullable vars,
/// `(null x)`, `(not c)`, builtin type predicates, genuine `<struct>-p`/`<data>-p` predicates, and ADT tags.
pub fn xa_gtyp_narrow_env_loop(stk: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if stk.is_none() {
        env
    } else {
        let it = head(stk);
        let c = head(it);
        let truth = tail(it);
        let rem = tail(stk);
        let mset = state[4];
        if (symbolp(c) && (!c.is_none())) {
            let vnm = c.to_string();
            let hit = (if al_truthy(&(xa_sb_has_p(vnm, mset))) { None } else { xa_avl_get(vnm, head(env)) });
            if hit.is_none() {
                xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
            } else {
                let cur = xa_gtyp_deref(tail(hit), head(dyn_));
                if (pairp(cur) && (head(cur) == "?")) {
                    xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, (if al_truthy(&(truth)) { nth(1, cur) } else { "nil" }), env), state, dyn_)
                } else {
                    xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                }
            }
        } else if (!(pairp(c) && symbolp(head(c)))) {
            xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
        } else {
            let hd = head(c);
            let args = tail(c);
            let __xar_case_k = hd;
            if __xar_case_k == sym("and") {
                if al_truthy(&(truth)) {
                    xa_gtyp_narrow_env_loop(xa_gtyp_narrow_push(reverse(args), true, rem), env, state, dyn_)
                } else {
                    xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                }
            } else if __xar_case_k == sym("or") {
                if truth.is_none() {
                    xa_gtyp_narrow_env_loop(xa_gtyp_narrow_push(reverse(args), None, rem), env, state, dyn_)
                } else if (pairp(args) && tail(args).is_none()) {
                    xa_gtyp_narrow_env_loop(cons(cons(head(args), true), rem), env, state, dyn_)
                } else {
                    xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                }
            } else if __xar_case_k == sym("not") {
                if (al_truthy(&(xa_gtyp_unshadowed_bi_p("not", env, state))) &&
                    pairp(args) &&
                    tail(args).is_none()) {
                    xa_gtyp_narrow_env_loop(cons(cons(head(args), (!al_truthy(&(truth)))), rem), env, state, dyn_)
                } else {
                    xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                }
            } else if __xar_case_k == sym("null") {
                if (al_truthy(&(xa_gtyp_unshadowed_bi_p("null", env, state))) &&
                    pairp(args) &&
                    tail(args).is_none() &&
                    symbolp(head(args)) &&
                    (!head(args).is_none())) {
                    let vnm = head(args).to_string();
                    let hit = (if al_truthy(&(xa_sb_has_p(vnm, mset))) { None } else { xa_avl_get(vnm, head(env)) });
                    if hit.is_none() {
                        xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                    } else {
                        let cur = xa_gtyp_deref(tail(hit), head(dyn_));
                        if (al_truthy(&(truth)) &&
                            (cur.is_none() ||
                                (cur == "nil") ||
                                (cur == "bool") ||
                                (cur == "__err__") ||
                                (pairp(cur) && ((head(cur) == "?") || (head(cur) == "uv") || (head(cur) == "u"))))) {
                            xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, "nil", env), state, dyn_)
                        } else if (truth.is_none() && pairp(cur) && (head(cur) == "?")) {
                            xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, nth(1, cur), env), state, dyn_)
                        } else {
                            xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                        }
                    }
                } else {
                    xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                }
            } else {
                let rhn = hd.to_string();
                let bn = xa_bi_name(rhn);
                if ((bn == "not") &&
                    al_truthy(&(xa_gtyp_unshadowed_bi_p(rhn, env, state))) &&
                    pairp(args) &&
                    tail(args).is_none()) {
                    xa_gtyp_narrow_env_loop(cons(cons(head(args), (!al_truthy(&(truth)))), rem), env, state, dyn_)
                } else if ((bn == "null") &&
                    al_truthy(&(xa_gtyp_unshadowed_bi_p(rhn, env, state))) &&
                    pairp(args) &&
                    tail(args).is_none() &&
                    symbolp(head(args)) &&
                    (!head(args).is_none())) {
                    let vnm = head(args).to_string();
                    let hit = (if al_truthy(&(xa_sb_has_p(vnm, mset))) { None } else { xa_avl_get(vnm, head(env)) });
                    if hit.is_none() {
                        xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                    } else {
                        let cur = xa_gtyp_deref(tail(hit), head(dyn_));
                        if (al_truthy(&(truth)) &&
                            (cur.is_none() ||
                                (cur == "nil") ||
                                (cur == "bool") ||
                                (cur == "__err__") ||
                                (pairp(cur) && ((head(cur) == "?") || (head(cur) == "uv") || (head(cur) == "u"))))) {
                            xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, "nil", env), state, dyn_)
                        } else if (truth.is_none() && pairp(cur) && (head(cur) == "?")) {
                            xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, nth(1, cur), env), state, dyn_)
                        } else {
                            xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                        }
                    }
                } else if (pairp(args) && tail(args).is_none() && symbolp(head(args)) && (!head(args).is_none())) {
                    let vnm = head(args).to_string();
                    let hit = (if al_truthy(&(xa_sb_has_p(vnm, mset))) { None } else { xa_avl_get(vnm, head(env)) });
                    if hit.is_none() {
                        xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                    } else {
                        let cur = xa_gtyp_deref(tail(hit), head(dyn_));
                        let is_std_pvecp = (
                            (rhn == "pvecp") &&
                            (
                                (xa_avl_get("pvecp", head(env))).is_none() &&
                                (state[13].is_none() || (xa_sb_get_val(" ?user_std:pvecp", state[3])).is_none())
                            )
                        );
                        let bi_res = if (al_truthy(&(xa_gtyp_unshadowed_bi_p(rhn, env, state))) || al_truthy(&(is_std_pvecp))) {
                            xa_gtyp_narrow_pred_type(bn, cur, truth)
                        } else {
                            None
                        };
                        if (!bi_res.is_none()) {
                            xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, tail(bi_res), env), state, dyn_)
                        } else {
                            let rlen = rhn.len();
                            if (al_truthy(&(state[14])) &&
                                (rlen > 2) &&
                                (al_at(rhn, al_wrap((rlen - 2))) == 45) &&
                                ((al_at(rhn, al_wrap((rlen - 1))) == 112) || (al_at(rhn, al_wrap((rlen - 1))) == 80)) &&
                                (xa_avl_get(rhn, head(env))).is_none()) {
                                let low = string_downcase(rhn);
                                let st0 = state[3];
                                let base = (&low[0..al_wrap((rlen - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                if ((al_truthy(&(xa_sb_has_p(concat("struct:", base), st0))) ||
                                        al_truthy(&(xa_sb_has_p(concat("data:", base), st0)))) &&
                                    al_truthy(&(xa_gtyp_gen_pred_p(rhn, base, state[1], st0)))) {
                                    let sres = xa_gtyp_narrow_struct_type(base, cur, truth, true, xa_gtyp_struct_boxed_p(base, st0), head(dyn_));
                                    if sres.is_none() {
                                        xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                                    } else {
                                        xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, tail(sres), env), state, dyn_)
                                    }
                                } else {
                                    xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                                }
                            } else {
                                xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                            }
                        }
                    }
                } else if ((rhn == "__xa_raw_f64_struct_p") || (rhn == "__xa_raw_i64_struct_p")) {
                    let spr = xa_struct_match_test_pair(c);
                    if (spr.is_none() || al_truthy(&(xa_sb_has_p(head(spr), mset)))) {
                        xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                    } else {
                        let vnm = head(spr);
                        let base = tail(spr);
                        let hit = xa_avl_get(vnm, head(env));
                        if hit.is_none() {
                            xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                        } else {
                            let cur = xa_gtyp_deref(tail(hit), head(dyn_));
                            let sres = xa_gtyp_narrow_struct_type(base, cur, truth, None, None, head(dyn_));
                            if sres.is_none() {
                                xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                            } else {
                                xa_gtyp_narrow_env_loop(rem, xa_gtyp_env_put(vnm, tail(sres), env), state, dyn_)
                            }
                        }
                    }
                } else if (al_truthy(&(truth)) && al_truthy(&(state[14]))) {
                    let pr = xa_gtyp_tag_eq_pair(c, env, state);
                    if pr.is_none() {
                        xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                    } else {
                        xa_gtyp_narrow_env_loop(rem, xa_gtyp_refine_adt_var(head(pr), tail(pr), env, state, dyn_), state, dyn_)
                    }
                } else {
                    xa_gtyp_narrow_env_loop(rem, env, state, dyn_)
                }
            }
        }
    }
}

/// Entry point refining `env` along the truthy branch of `condexpr`.
pub fn xa_gtyp_if_then_env(condexpr: Val, env: Val, state: Val, dyn_: Val) -> Val {
    xa_gtyp_narrow_env_loop(vec![cons(condexpr, true)], env, state, dyn_)
}

/// Entry point refining `env` along the falsy branch of `condexpr` (else-branch of `if`, subsequent `cond` arms, later `or` operands).
pub fn xa_gtyp_if_else_env(condexpr: Val, env: Val, state: Val, dyn_: Val) -> Val {
    xa_gtyp_narrow_env_loop(vec![cons(condexpr, None)], env, state, dyn_)
}

/// Refines a generic or concrete ADT scrutinee's per-field types inside a `case` arm (supporting unshadowed
/// `(vec-ref v 0)` and `match`-generated `(if _ (__xa_b_vec-ref v 0) -1)` scrutinees with non-negative tag).
pub fn xa_gtyp_case_arm_env(scrut: Val, cl: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if (pairp(head(cl)) && tail(head(cl)).is_none() && numberp(head(head(cl)))) {
        let tagk = head(head(cl));
        let is_if = (
            pairp(scrut) &&
            (symbolp(head(scrut)) && ((head(scrut).to_string() == "if") && (xa_list_len(tail(scrut)) == 3)))
        );
        let s0 = if al_truthy(&(is_if)) {
            (if ((tagk >= 0) && (nth(3, scrut) == -1)) { nth(2, scrut) } else { None })
        } else {
            scrut
        };
        let rhn = (if (pairp(s0) && symbolp(head(s0))) { head(s0).to_string() } else { "" });
        let shn = xa_bi_name(rhn);
        if ((shn == "vec-ref") &&
            al_truthy(&(xa_gtyp_unshadowed_bi_p(rhn, env, state))) &&
            (xa_list_len(tail(s0)) == 2) &&
            symbolp(nth(1, s0)) &&
            (nth(2, s0) == 0)) {
            xa_gtyp_refine_adt_var((nth(1, s0)).to_string(), tagk, env, state, dyn_)
        } else {
            env
        }
    } else {
        env
    }
}

/// True when any type-argument position `idx .. n-1` of `name` is non-covariant (`'strict`, `'inv`, or `'contra`).
pub fn xa_gtyp_has_noncov_pos_p(name: Val, mode: Val, idx: Val, n: Val, subst: Val) -> Val {
    if (idx >= n) {
        None
    } else if (!(al_eq(xa_gtyp_inv_mode_at(name, mode, idx, subst), sym("cov")))) {
        true
    } else {
        xa_gtyp_has_noncov_pos_p(name, mode, (idx + 1), n, subst)
    }
}

/// True when expected type `tk` is an invariant/contravariant container/nominal or function type whose
/// argument position may constrain a shared type variable more tightly than an earlier argument.
pub fn xa_gtyp_inv_container_p(tk: Val, subst: Val) -> Val {
    let d = xa_gtyp_deref(tk, subst);
    if (pairp(d) && ((head(d) == "g") || (head(d) == "m")) && stringp(nth(1, d))) {
        xa_gtyp_has_noncov_pos_p(nth(1, d), xa_gtyp_inv_mode(nth(1, d)), 0, xa_list_len(nth(2, d)), subst)
    } else if (pairp(d) && (head(d) == "fn")) {
        true
    } else {
        None
    }
}

/// Non-raising pass of `xa-gtyp-chk-arg-pairs`: returns `(-1 . dyn)` when every argument fits its expected
/// type (including effect-claim guards and unknown-value absorption), else `(i . dyn)` for the first failing index.
pub fn xa_gtyp_arg_pairs_fit(args: Val, exps: Val, dyn_: Val, i: Val) -> Val {
    if (args.is_none() || exps.is_none()) {
        cons(-1, dyn_)
    } else {
        let ta = head(args);
        let tk = head(exps);
        if al_truthy(&(xa_gtyp_arg_skip_p(ta, tk, dyn_))) {
            xa_gtyp_arg_pairs_fit(tail(args), tail(exps), (if ta.is_none() { cons(xa_gtyp_absorb_unk_deep(tk, head(dyn_)), tail(dyn_)) } else { dyn_ }), (i + 1))
        } else {
            let ur = xa_gtyp_compat_one(ta, tk, dyn_);
            if al_truthy(&(head(ur))) {
                xa_gtyp_arg_pairs_fit(tail(args), tail(exps), tail(ur), (i + 1))
            } else {
                cons(i, dyn_)
            }
        }
    }
}

/// Moves the 0-based element `i` of `xs` to the front while keeping all other elements in their original order.
pub fn xa_gtyp_nth_front(i: Val, xs: Val) -> Val {
    xa_gtyp_nth_front_loop(i, xs, None)
}

/// Tail-recursive worker of `xa-gtyp-nth-front`.
pub fn xa_gtyp_nth_front_loop(i: Val, xs: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        xa_rev_prepend(acc, xs)
    } else if (i <= 0) {
        cons(head(xs), xa_rev_prepend(acc, tail(xs)))
    } else {
        xa_gtyp_nth_front_loop((i - 1), tail(xs), cons(head(xs), acc))
    }
}

/// Unifies actual call argument types against expected parameter types during generic checking. Arguments unify
/// left to right; if a later invariant, contravariant, or function parameter fails to fit a variable already pinned
/// more loosely by an earlier argument (e.g. `(two-s (Sink (? i64)) (Sink i64))`), retries once from the original
/// substitution with that argument unified first, falling back to the original left-to-right diagnostic on failure.
pub fn xa_gtyp_chk_arg_pairs(hn: Val, args: Val, exps: Val, state: Val, dyn_: Val) -> Val {
    let r = xa_gtyp_arg_pairs_fit(args, exps, dyn_, 0);
    if (head(r) < 0) {
        tail(r)
    } else {
        let r2 = if ((head(r) > 0) && al_truthy(&(xa_gtyp_inv_container_p(nth(head(r), exps), head(tail(r)))))) {
            xa_gtyp_arg_pairs_fit(xa_gtyp_nth_front(head(r), args), xa_gtyp_nth_front(head(r), exps), dyn_, 0)
        } else {
            r
        };
        if (head(r2) < 0) {
            tail(r2)
        } else {
            xa_gtyp_chk_arg_pairs_raise(hn, args, exps, state, dyn_)
        }
    }
}

/// Raising left-to-right pass of `xa-gtyp-chk-arg-pairs`: raises capability errors on function sub-effect
/// mismatches and type errors on all other mismatches.
pub fn xa_gtyp_chk_arg_pairs_raise(hn: Val, args: Val, exps: Val, state: Val, dyn_: Val) -> Val {
    if (args.is_none() || exps.is_none()) {
        dyn_
    } else {
        let ta = head(args);
        let tk = head(exps);
        if al_truthy(&(xa_gtyp_arg_skip_p(ta, tk, dyn_))) {
            xa_gtyp_chk_arg_pairs_raise(hn, tail(args), tail(exps), state, (if ta.is_none() { cons(xa_gtyp_absorb_unk_deep(tk, head(dyn_)), tail(dyn_)) } else { dyn_ }))
        } else {
            let ur = xa_gtyp_compat_one(ta, tk, dyn_);
            if al_truthy(&(head(ur))) {
                xa_gtyp_chk_arg_pairs_raise(hn, tail(args), tail(exps), state, tail(ur))
            } else {
                let da = xa_gtyp_deref(ta, head(dyn_));
                let dk = xa_gtyp_deref(tk, head(dyn_));
                if (pairp(da) &&
                    (head(da) == "fn") &&
                    pairp(dk) &&
                    (head(dk) == "fn") &&
                    (xa_list_len(nth(1, da)) == xa_list_len(nth(1, dk))) &&
                    (!(al_truthy(&(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(da), xa_gtyp_fn_eff(dk))))))) {
                    panic!("{}", concat("Capability error in ", concat(state[0], concat(": function effect ", concat(xa_gtyp_fmt_eff(xa_gtyp_fn_eff(da)), concat(" exceeds expected ", xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dk))))))));
                } else {
                    panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected ", concat(xa_gtyp_fmt_eval(tk, head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(ta, head(dyn_), None)))))))));
                }
            }
        }
    }
}

/// Recognizes an unshadowed list/vector literal constructor (`(list ...)`, `(vec ...)`, a quoted proper list or
/// vector, or a `#(...)` literal). The type the checker infers for such an expression lists exactly the element
/// types it is built from, so a heterogeneous one may be checked element by element against its expected type.
pub fn xa_gtyp_lit_ctor_expr_p(e: Val, env: Val, state: Val) -> Val {
    if pairp(e) {
        if al_truthy(&(xa_proper_list_p(e))) {
            if symbolp(head(e)) {
                if (!head(e).is_none()) {
                    {
                        let hs = string_downcase(head(e).to_string());
                        if ((hs == "list") || (hs == "vec")) {
                            xa_gtyp_builtin_head_p(hs, env, state)
                        } else if (hs == "quote") {
                            if pairp(tail(e)) {
                                (if pairp(nth(1, e)) { xa_proper_list_p(nth(1, e)) } else { None })
                            } else {
                                None
                            }
                        } else if (hs == "__xa_vec_lit") {
                            true
                        } else {
                            None
                        }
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

/// Checks a heterogeneous literal's element types `es` one by one against the element type `u` of its expected
/// immutable `(list u)` / `(vec u)` container, returning `(ok . dyn)`.
pub fn xa_gtyp_lit_elems_fit(es: Val, u: Val, dyn_: Val) -> Val {
    if es.is_none() {
        cons(true, dyn_)
    } else {
        let ur = xa_gtyp_compat_one(head(es), u, dyn_);
        if al_truthy(&(head(ur))) {
            xa_gtyp_lit_elems_fit(tail(es), u, tail(ur))
        } else {
            cons(None, dyn_)
        }
    }
}

/// Accepts the list/vector literal `e`, whose inferred heterogeneous type is `ta`, as the expected `(list U)` /
/// `(vec U)` type `tk` of the same constructor when every element fits `U`, so `(list 1 "a")` is a
/// `(list (or i64 str))`. Only a literal qualifies: a bound variable's heterogeneous type may come from a join
/// that kept one branch's element types. Returns `(ok . dyn)`, `ok` nil when the rule does not apply.
pub fn xa_gtyp_lit_fit(e: Val, ta: Val, tk: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let da = xa_gtyp_deref(ta, head(dyn_));
    let dk = xa_gtyp_deref(tk, head(dyn_));
    if (pairp(da) &&
        (head(da) == "h") &&
        (!xa_gtyp_het_elems(da).is_none()) &&
        pairp(dk) &&
        (head(dk) == "g") &&
        (nth(1, da) == nth(1, dk)) &&
        ((nth(1, da) == "list") ||
            ((nth(1, da) == "vec") &&
                (!(xa_gtyp_het_distinct(xa_gtyp_het_elems(da), head(dyn_), None, 0)).is_none()))) &&
        (xa_list_len(nth(2, dk)) == 1) &&
        al_truthy(&(xa_gtyp_lit_ctor_expr_p(e, env, state)))) {
        xa_gtyp_lit_elems_fit(xa_gtyp_het_elems(da), head(nth(2, dk)), dyn_)
    } else {
        cons(None, dyn_)
    }
}

/// Replaces the type of every list/vector literal argument that `xa-gtyp-lit-fit` accepts with its expected type,
/// so the ordinary argument check that follows sees a fitting container, and gives an inline `lambda` argument a
/// provisional result variable (`xa-gtyp-lam-arg-provisional`); returns `(arg-types . dyn)`.
pub fn xa_gtyp_lit_args(exprs: Val, tas: Val, tks: Val, env: Val, state: Val, dyn_: Val, acc: Val) -> Val {
    if (pairp(exprs).is_none() || tas.is_none() || tks.is_none()) {
        cons(xa_append_fast(reverse(acc), tas), dyn_)
    } else {
        let fr = xa_gtyp_lit_fit(head(exprs), head(tas), head(tks), env, state, dyn_);
        if al_truthy(&(head(fr))) {
            xa_gtyp_lit_args(tail(exprs), tail(tas), tail(tks), env, state, tail(fr), cons(head(tks), acc))
        } else {
            let pr = xa_gtyp_lam_arg_provisional(head(exprs), head(tas), head(tks), dyn_);
            xa_gtyp_lit_args(tail(exprs), tail(tas), tail(tks), env, state, tail(pr), cons(head(pr), acc))
        }
    }
}

/// Gives an inline `lambda` argument `e` without a declared return type, whose body's type is still unknown (`nil`),
/// a fresh result variable while it meets an expected function type `tk` of its arity: `xa-gtyp-refine-lambda-args`
/// re-checks that body against the expected result right after the call's arguments unify, so the provisional `nil`
/// must not absorb the expected result's variables into `any` (`xa-gtyp-absorb-unk-deep`) the way a function value
/// of unknown result type does. Returns `(type . dyn)`.
pub fn xa_gtyp_lam_arg_provisional(e: Val, ta: Val, tk: Val, dyn_: Val) -> Val {
    let da = xa_gtyp_deref(ta, head(dyn_));
    let dk = xa_gtyp_unwrap_opt(tk, head(dyn_));
    if (pairp(e) &&
        symbolp(head(e)) &&
        (head(e).to_string() == "lambda") &&
        pairp(tail(e)) &&
        pairp(tail(tail(e))) &&
        pairp(da) &&
        (head(da) == "fn") &&
        (nth(2, da)).is_none() &&
        pairp(dk) &&
        (head(dk) == "fn") &&
        (xa_list_len(nth(1, e)) == xa_list_len(nth(1, dk))) &&
        (nth(2, xa_parse_lambda_hdr(tail(e)))).is_none()) {
        let gid = tail(dyn_);
        cons(xa_gtyp_mk_fn(nth(1, da), vec!["uv", gid], xa_gtyp_fn_eff(da)), cons(head(dyn_), (gid + 1)))
    } else {
        cons(ta, dyn_)
    }
}

/// Unifies builtin call arguments, skipping unconstrained actuals before consulting the signature table.
/// `symbol-to-string` also accepts the bool and nil singletons alongside symbols.
pub fn xa_gtyp_chk_bi_args(hn: Val, argc: Val, args: Val, idx: Val, state: Val, dyn_: Val) -> Val {
    if args.is_none() {
        dyn_
    } else {
        let ta = head(args);
        let tk = (if ta.is_none() { None } else { xa_gtyp_norm_base(xa_typ_builtin_arg_type(hn, argc, idx)) });
        if (tk.is_none() ||
            ((hn == "symbol-to-string") &&
                (argc == 1) &&
                al_truthy(&({
                    let da = xa_gtyp_deref(ta, head(dyn_));
                    ((da == "bool") || (da == "nil"))
                })))) {
            xa_gtyp_chk_bi_args(hn, argc, tail(args), (idx + 1), state, dyn_)
        } else {
            let ur = xa_gtyp_compat_one(ta, tk, dyn_);
            if al_truthy(&(head(ur))) {
                xa_gtyp_chk_bi_args(hn, argc, tail(args), (idx + 1), state, tail(ur))
            } else {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected ", concat(xa_gtyp_fmt_eval(tk, head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(ta, head(dyn_), None)))))))));
            }
        }
    }
}

/// Tests whether a dereferenced type term is any kind of list (`"list"`, `("g" "list" _)`, `("h" "list")`).
pub fn xa_gtyp_is_list_like_p(t0: Val) -> Val {
    (
        (t0 == "list") ||
        (pairp(t0) && (((head(t0) == "g") || (head(t0) == "h")) && (nth(1, t0) == "list")))
    )
}

/// Tests whether a dereferenced type term is any kind of vector (`"vec"`, `("g" "vec"|"tuple" _)`, `("h" "vec" _)`).
pub fn xa_gtyp_is_vec_like_p(t0: Val) -> Val {
    (
        (t0 == "vec") ||
        (
            (pairp(t0) && ((head(t0) == "h") && (nth(1, t0) == "vec"))) ||
            (pairp(t0) && ((head(t0) == "g") && ((nth(1, t0) == "vec") || (nth(1, t0) == "tuple"))))
        )
    )
}

/// Joins a non-empty list of element types under `dyn`, promoting `nil` + `T` to `(? T)`, widening mixed
/// list-of-lists / vec-of-vecs to `"list"` / `"vec"`, keeping typed pids of differing protocols apart as their
/// closed union, and returning `"__het__"` on unrelated concrete conflicts. A kept element type has its bottom slots
/// filled from the other (`xa-gtyp-bot-keep`), so `(list (Some r) (None))` stays `(list (Opt R))`.
pub fn xa_gtyp_join_list_loop(xs: Val, acc: Val, hasany: Val, dyn_: Val) -> Val {
    if xs.is_none() {
        cons((if al_truthy(&(hasany)) { None } else { acc }), dyn_)
    } else {
        let subst = head(dyn_);
        let d1 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(acc, subst));
        let d2 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(head(xs), subst));
        if (d2 == "__err__") {
            xa_gtyp_join_list_loop(tail(xs), d1, hasany, dyn_)
        } else if (d1 == "__err__") {
            xa_gtyp_join_list_loop(tail(xs), d2, hasany, dyn_)
        } else if d2.is_none() {
            xa_gtyp_join_list_loop(tail(xs), d1, true, dyn_)
        } else if d1.is_none() {
            xa_gtyp_join_list_loop(tail(xs), d2, true, dyn_)
        } else if ((d1 == "nil") && (d2 == "nil")) {
            xa_gtyp_join_list_loop(tail(xs), "nil", hasany, dyn_)
        } else if (d1 == "nil") {
            xa_gtyp_join_list_loop(tail(xs), xa_gtyp_mk_opt_k(d2, true), hasany, dyn_)
        } else if (d2 == "nil") {
            xa_gtyp_join_list_loop(tail(xs), xa_gtyp_mk_opt_k(d1, true), hasany, dyn_)
        } else if (((pairp(d1) && (head(d1) == "uv")) || (pairp(d2) && (head(d2) == "uv"))) && (!(d1 == d2))) {
            xa_gtyp_join_list_loop(tail(xs), d1, true, dyn_)
        } else {
            let ur = xa_gtyp_unify_one(d1, d2, dyn_);
            if al_truthy(&(head(ur))) {
                let dyn1 = tail(ur);
                xa_gtyp_join_list_loop(tail(xs), xa_gtyp_bot_keep(d1, d2, head(dyn1)), hasany, dyn1)
            } else {
                let ur2 = xa_gtyp_unify_one(d2, d1, dyn_);
                if al_truthy(&(head(ur2))) {
                    let dyn1 = tail(ur2);
                    xa_gtyp_join_list_loop(tail(xs), xa_gtyp_bot_keep(d2, d1, head(dyn1)), hasany, dyn1)
                } else if (al_truthy(&(xa_gtyp_is_list_like_p(d1))) && al_truthy(&(xa_gtyp_is_list_like_p(d2)))) {
                    xa_gtyp_join_list_loop(tail(xs), "list", hasany, dyn_)
                } else if (al_truthy(&(xa_gtyp_is_vec_like_p(d1))) && al_truthy(&(xa_gtyp_is_vec_like_p(d2)))) {
                    xa_gtyp_join_list_loop(tail(xs), "vec", hasany, dyn_)
                } else if (al_truthy(&(xa_gtyp_typed_pids_p(d1))) && al_truthy(&(xa_gtyp_typed_pids_p(d2)))) {
                    xa_gtyp_join_list_loop(tail(xs), xa_gtyp_mk_or(vec![d1, d2]), hasany, dyn_)
                } else {
                    cons("__het__", dyn_)
                }
            }
        }
    }
}

/// Tests whether a dereferenced type is a typed pid `(pid M)`, a closed union of typed pids, or a nullable one
/// (a `nil` element joined first), so a container literal mixing protocols types its elements as their union
/// instead of the gradual heterogeneous `any`.
pub fn xa_gtyp_typed_pids_p(d: Val) -> Val {
    if al_truthy(&(xa_gtyp_or_p(d))) {
        xa_gtyp_typed_pid_all_p(nth(1, d))
    } else if (pairp(d) && (head(d) == "?") && pairp(tail(d))) {
        xa_gtyp_typed_pids_p(nth(1, d))
    } else {
        (pairp(d) && ((head(d) == "g") && (nth(1, d) == "pid")))
    }
}

/// Tests whether every closed-union member is a typed pid `(pid M)`.
pub fn xa_gtyp_typed_pid_all_p(ms: Val) -> Val {
    if ms.is_none() {
        true
    } else if (pairp(head(ms)) && (head(head(ms)) == "g") && (nth(1, head(ms)) == "pid")) {
        xa_gtyp_typed_pid_all_p(tail(ms))
    } else {
        None
    }
}

/// Entry point joining element types of a container literal into a single element type, `nil`, or `"__het__"`.
pub fn xa_gtyp_join_list(xs: Val, dyn_: Val) -> Val {
    if xs.is_none() {
        cons(None, dyn_)
    } else {
        let d0 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(head(xs), head(dyn_)));
        let hasany = d0.is_none();
        xa_gtyp_join_list_loop(tail(xs), d0, hasany, dyn_)
    }
}

/// Infers the container type of an untagged `(vec ...)` call from its element types (`("g" "vec" (T) arg_vals)`
/// or `("h" "vec" arg_vals)`), preserving per-slot literal types for fixed-arity `(tuple ...)` checking.
pub fn xa_gtyp_eval_vec_elems(arg_vals: Val, dyn_: Val) -> Val {
    if arg_vals.is_none() {
        let gid = tail(dyn_);
        cons(vec!["g", "vec", vec![vec!["uv", gid]], sym("empty")], cons(head(dyn_), (gid + 1)))
    } else {
        let jr = xa_gtyp_join_list(arg_vals, dyn_);
        let jt = head(jr);
        let dyn1 = tail(jr);
        if (jt == "__het__") {
            cons(vec!["h", "vec", arg_vals], dyn1)
        } else if (jt == "__err__") {
            let gid = tail(dyn1);
            cons(vec!["g", "vec", vec![vec!["uv", gid]], arg_vals], cons(head(dyn1), (gid + 1)))
        } else if jt.is_none() {
            cons(vec!["g", "vec", vec![None], arg_vals], dyn1)
        } else {
            cons(vec!["g", "vec", vec![jt], arg_vals], dyn1)
        }
    }
}

/// Replaces any unbound unification variables `("uv" ...)` left after constructor argument unification with
/// `nil` (`any`) while preserving phantom bottom `"__err__"` slots (e.g. `None`) and concrete types.
pub fn xa_gtyp_erase_unbound_uvs(uvs: Val, subst: Val, acc: Val) -> Val {
    if uvs.is_none() {
        reverse(acc)
    } else {
        let d = xa_gtyp_deref(head(uvs), subst);
        xa_gtyp_erase_unbound_uvs(tail(uvs), subst, cons((if (pairp(d) && (head(d) == "uv")) { None } else { d }), acc))
    }
}

/// Checks element-wise whether a candidate `(vec tag ...)` argument type list statically satisfies expected
/// field types without throwing on mismatch; returns `(ok . updated-dyn)`.
pub fn xa_gtyp_vec_fields_fit_loop(vals: Val, exps: Val, dyn_: Val) -> Val {
    if vals.is_none() {
        cons(true, dyn_)
    } else {
        let subst = head(dyn_);
        let da = xa_gtyp_deref(head(vals), subst);
        let dk = xa_gtyp_deref(head(exps), subst);
        if (dk.is_none() || (dk == "bool")) {
            xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), dyn_)
        } else if (pairp(dk) && (head(dk) == "uv")) {
            if da.is_none() {
                xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), cons(xa_gtyp_absorb_unk_deep(dk, subst), tail(dyn_)))
            } else {
                let ur = xa_gtyp_unify_one(da, dk, dyn_);
                if al_truthy(&(head(ur))) {
                    xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), tail(ur))
                } else {
                    cons(None, dyn_)
                }
            }
        } else if (da.is_none() || (da == "__err__")) {
            cons(None, dyn_)
        } else if (stringp(dk) && stringp(da) && (!(dk == da))) {
            cons(None, dyn_)
        } else {
            let ur = xa_gtyp_compat_one(da, dk, dyn_);
            if al_truthy(&(head(ur))) {
                xa_gtyp_vec_fields_fit_loop(tail(vals), tail(exps), tail(ur))
            } else {
                cons(None, dyn_)
            }
        }
    }
}

/// Verifies length parity and element-wise static type fit for a candidate struct/ADT `(vec ...)` call.
pub fn xa_gtyp_vec_fields_fit_p(vals: Val, exps: Val, dyn_: Val) -> Val {
    if (!(xa_list_len(vals) == xa_list_len(exps))) {
        cons(None, dyn_)
    } else {
        xa_gtyp_vec_fields_fit_loop(vals, exps, dyn_)
    }
}

/// Infers struct/ADT/`pvec` types for `(vec tag ...)` and raw struct constructors only when arity, layout,
/// and every element statically fit declared field types; otherwise infers untagged vector element types.
pub fn xa_gtyp_eval_vec(hn: Val, args_orig: Val, arg_vals: Val, state: Val, dyn_: Val) -> Val {
    let st0 = state[3];
    let fb = (if (hn == "vec") { "vec" } else { None });
    if (pairp(args_orig) &&
        pairp(head(args_orig)) &&
        symbolp(head(head(args_orig))) &&
        (head(head(args_orig)).to_string() == "quote") &&
        pairp(tail(head(args_orig))) &&
        tail(tail(head(args_orig))).is_none() &&
        symbolp(nth(1, head(args_orig)))) {
        let qs = string_downcase((nth(1, head(args_orig))).to_string());
        if ((qs == "__pvec") && (hn == "vec") && (xa_list_len(args_orig) == 5)) {
            cons("pvec", dyn_)
        } else if ((qs.len() >= 10) &&
            ((&qs[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__struct_")) {
            let sname = (&qs[9..qs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let st = concat("struct:", sname);
            let rec = xa_sb_get_val(st, st0);
            let tm = xa_sb_get_val(concat(" ?typmeta:", sname), st0);
            if (rec.is_none() || (head(rec) < 0) || tm.is_none()) {
                if (hn == "vec") {
                    xa_gtyp_eval_vec_elems(arg_vals, dyn_)
                } else {
                    cons(None, dyn_)
                }
            } else {
                let nt = nth(0, tm);
                let isgen = (nt > 0);
                let israwf64 = (if isgen.is_none() { xa_typ_all_f64_fields_p(tail(rec)) } else { None });
                let israwi64 = if israwf64.is_none() {
                    (if isgen.is_none() { xa_typ_all_i64_fields_p(tail(rec)) } else { None })
                } else {
                    None
                };
                let repok = (if (hn == "vec") { (israwf64.is_none() && israwi64.is_none()) } else { (if (hn == "__xa_raw_f64_struct") { israwf64 } else { israwi64 }) });
                if repok.is_none() {
                    if (hn == "vec") {
                        xa_gtyp_eval_vec_elems(arg_vals, dyn_)
                    } else {
                        cons(None, dyn_)
                    }
                } else if isgen.is_none() {
                    let exps = xa_gtyp_raw_list(nth(2, tm), None, st0, None);
                    let fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn_);
                    if al_truthy(&(head(fit))) {
                        cons(st, tail(fit))
                    } else if (hn == "vec") {
                        xa_gtyp_eval_vec_elems(arg_vals, dyn_)
                    } else {
                        cons(None, dyn_)
                    }
                } else {
                    let tps = nth(1, tm);
                    let fr = xa_gtyp_fresh_from_list(tps, None, tail(dyn_));
                    let tmap1 = head(fr);
                    let dyn1 = cons(head(dyn_), tail(fr));
                    let uvs = xa_gtyp_uvs_from_tmap(tps, xa_gtyp_variant_tmap(tps, nth(2, tm), tmap1), None);
                    let exps = xa_gtyp_raw_list(nth(2, tm), tmap1, st0, None);
                    let fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn1);
                    if al_truthy(&(head(fit))) {
                        let dyn2 = tail(fit);
                        let euvs = xa_gtyp_erase_unbound_uvs(uvs, head(dyn2), None);
                        cons(xa_gtyp_resolve_eval(vec!["g", sname, euvs], head(dyn2), None), dyn2)
                    } else if (hn == "vec") {
                        xa_gtyp_eval_vec_elems(arg_vals, dyn_)
                    } else {
                        cons(None, dyn_)
                    }
                }
            }
        } else {
            if (hn == "vec") {
                xa_gtyp_eval_vec_elems(arg_vals, dyn_)
            } else {
                cons(None, dyn_)
            }
        }
    } else if ((hn == "vec") && pairp(args_orig) && numberp(head(args_orig))) {
        let tagk = head(args_orig);
        let dstr = xa_sb_get_val(concat("datatag:", tagk.to_string()), st0);
        if dstr.is_none() {
            xa_gtyp_eval_vec_elems(arg_vals, dyn_)
        } else {
            let tname = (&dstr[7..dstr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let dhit = xa_sb_get_val(concat("data:", tname), st0);
            let tm = xa_sb_get_val(concat(" ?typmeta:", tname), st0);
            if (dhit.is_none() || tm.is_none()) {
                xa_gtyp_eval_vec_elems(arg_vals, dyn_)
            } else {
                let base = head(dhit);
                let vmeta = nth(1, dhit);
                let idx = (tagk - base);
                let rawvars = nth(2, tm);
                if ((idx < 0) || (idx >= xa_list_len(vmeta)) || (idx >= xa_list_len(rawvars))) {
                    xa_gtyp_eval_vec_elems(arg_vals, dyn_)
                } else {
                    let nt = nth(0, tm);
                    if (nt <= 0) {
                        let exps = xa_gtyp_raw_list(tail(nth(idx, rawvars)), None, st0, None);
                        let fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn_);
                        if al_truthy(&(head(fit))) {
                            cons(dstr, tail(fit))
                        } else {
                            xa_gtyp_eval_vec_elems(arg_vals, dyn_)
                        }
                    } else {
                        let tps = nth(1, tm);
                        let fr = xa_gtyp_fresh_from_list(tps, None, tail(dyn_));
                        let tmap1 = head(fr);
                        let dyn1 = cons(head(dyn_), tail(fr));
                        let fields = tail(nth(idx, rawvars));
                        let uvs = xa_gtyp_uvs_from_tmap(tps, xa_gtyp_variant_tmap(tps, fields, tmap1), None);
                        let exps = xa_gtyp_raw_list(fields, tmap1, st0, None);
                        let fit = xa_gtyp_vec_fields_fit_p(tail(arg_vals), exps, dyn1);
                        if al_truthy(&(head(fit))) {
                            let dyn2 = tail(fit);
                            let euvs = xa_gtyp_erase_unbound_uvs(uvs, head(dyn2), None);
                            cons(xa_gtyp_resolve_eval(vec!["g", tname, euvs], head(dyn2), None), dyn2)
                        } else {
                            xa_gtyp_eval_vec_elems(arg_vals, dyn_)
                        }
                    }
                }
            }
        }
    } else {
        if (hn == "vec") {
            xa_gtyp_eval_vec_elems(arg_vals, dyn_)
        } else {
            cons(fb, dyn_)
        }
    }
}

/// Returns the element type (`"i64"` or `"f64"`) for `at`/`vec-ref` on primitive indexable types
/// (`str`, `slice`, and packed typed vectors), or `nil` otherwise.
pub fn xa_gtyp_eval_vecref_prim(t0: Val, dyn_: Val) -> Val {
    if (stringp(t0) &&
        ((t0 == "str") || (t0 == "slice") || (t0 == "i64-vec") || (t0 == "i32-vec") || (t0 == "u8-vec"))) {
        cons("i64", dyn_)
    } else if ((t0 == "f64-vec") || (t0 == "f32-vec")) {
        cons("f64", dyn_)
    } else {
        cons(None, dyn_)
    }
}

/// Widens an inferred map-literal builder `("m" "map" (K V))` on `put`/`map-put`, promoting `nil` + `T` to `(? T)`
/// and marking concrete mismatches as `"__het__"` so heterogeneous option maps remain valid as `map` / `(map K any)`.
pub fn xa_gtyp_put_inferred_map(margs: Val, tk: Val, tv: Val, dyn_: Val) -> Val {
    let mk = nth(0, margs);
    let mv = nth(1, margs);
    let rk = if (mk == "__het__") {
        cons("__het__", dyn_)
    } else {
        {
            let ur = xa_gtyp_unify_one(tk, mk, dyn_);
            if al_truthy(&(head(ur))) {
                cons(xa_gtyp_bot_keep(tk, mk, head(tail(ur))), tail(ur))
            } else {
                let jr = xa_gtyp_join2_strict(tk, mk, dyn_, true);
                if head(jr).is_none() {
                    cons("__het__", dyn_)
                } else {
                    jr
                }
            }
        }
    };
    let nk = head(rk);
    let dyn1 = tail(rk);
    let rv = if (mv == "__het__") {
        cons("__het__", dyn1)
    } else {
        {
            let ur = xa_gtyp_unify_one(tv, mv, dyn1);
            if al_truthy(&(head(ur))) {
                cons(xa_gtyp_bot_keep(tv, mv, head(tail(ur))), tail(ur))
            } else {
                let jr = xa_gtyp_join2_strict(tv, mv, dyn1, true);
                if head(jr).is_none() {
                    cons("__het__", dyn1)
                } else {
                    jr
                }
            }
        }
    };
    let nv = head(rv);
    let dyn2 = tail(rv);
    cons(xa_gtyp_resolve_eval(vec!["m", "map", vec![nk, nv]], head(dyn2), None), dyn2)
}

/// Tests whether a dereferenced type term is bare `"pvec"` or parameterized `("g" "pvec" ...)`.
pub fn xa_gtyp_is_pvec_type_p(t0: Val) -> Val {
    ((t0 == "pvec") || (pairp(t0) && ((head(t0) == "g") && (nth(1, t0) == "pvec"))))
}

/// Tests whether a base type string names a packed flat vector (`i64-vec`, `f64-vec`, `f32-vec`, `i32-vec`, `u8-vec`).
pub fn xa_gtyp_packed_vec_str_p(t0: Val) -> Val {
    if stringp(t0) {
        xa_str_in(t0, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec")
    } else {
        None
    }
}

/// Tests whether a base type string names a non-container scalar type rejected by `vec-set`/`put`.
pub fn xa_gtyp_scalar_str_p(t0: Val) -> Val {
    if stringp(t0) {
        xa_str_in(t0, "i64", "f64", "bool", "str", "sym", "slice", "strbuf", "pid", "fn", "future", "nil")
    } else {
        None
    }
}

/// Constant index of an indexing call on a DECLARED length-indexed vector; a length merely inferred from a
/// `*-make` call yields `nil` so such a call keeps the runtime trap its `xa-try` callers expect.
pub fn xa_gtyp_vecn_decl_idx(t0: Val, args_orig: Val) -> Val {
    if al_truthy(&(xa_gtyp_vn_inferred_p(t0))) {
        None
    } else {
        nth(1, args_orig)
    }
}

/// Rejects a compile-time constant index that provably traps on a length-indexed vector, accepting the
/// negative-from-the-end form `-N .. -1` exactly as the runtime does.
pub fn xa_gtyp_chk_vecn_idx(hn: Val, idx: Val, n: Val, state: Val) -> Val {
    if (numberp(idx) && f64p(idx).is_none() && ((idx < (0 - n)) || (idx >= n))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": index ", concat(idx.to_string(), concat(" out of bounds for ", concat(hn, concat(" on a length-", n.to_string(), " vector"))))))));
    } else {
        true
    }
}

/// Names the length-indexed vector kind a packed builtin operates on (`"f64-vec-ref"` -> `"f64-vec"`), or
/// `nil` when `hn` is not one of the packed `*-ref` / `*-set` / `*-make` operations at that arity.
pub fn xa_gtyp_packed_bi_kind(hn: Val, argc: Val) -> Val {
    let n = hn.len();
    if ((argc == 2) &&
        (n > 4) &&
        ((&hn[(n - 4)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "-ref")) {
        xa_gtyp_packed_kind_or_nil((&hn[0..(n - 4)] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((argc == 3) &&
        (n > 4) &&
        ((&hn[(n - 4)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "-set")) {
        xa_gtyp_packed_kind_or_nil((&hn[0..(n - 4)] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((argc == 2) &&
        (n > 5) &&
        ((&hn[(n - 5)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "-make")) {
        xa_gtyp_packed_kind_or_nil((&hn[0..(n - 5)] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        None
    }
}

/// Returns `k` when it names a packed flat vector kind, else `nil`.
pub fn xa_gtyp_packed_kind_or_nil(k: Val) -> Val {
    if al_truthy(&(xa_vecn_packed_kind_p(k))) {
        k
    } else {
        None
    }
}

/// Names the packed vector kind CONSTRUCTED by a 1-argument `*-from-list` builtin, which is the only way
/// `f64-vec` values are built, so `(f64-vec N)` stays an inhabitable type rather than a dead annotation.
pub fn xa_gtyp_packed_fromlist_kind(hn: Val, argc: Val) -> Val {
    let n = hn.len();
    if ((argc == 1) &&
        (n > 10) &&
        ((&hn[(n - 10)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "-from-list")) {
        xa_gtyp_packed_kind_or_nil((&hn[0..(n - 10)] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        None
    }
}

/// Names the packed vector kind of a LENGTH-PRESERVING elementwise builtin (`f64-vec-add`, `f64-vec-mul`,
/// `f64-vec-scale`, `f32-vec-add`, `f32-vec-scale`, `i32-vec-add`), whose result has exactly the length of
/// its first argument; `*-set` keeps its length through `xa-gtyp-eval-packed-vecn`'s 3-argument path.
pub fn xa_gtyp_packed_keeplen_kind(hn: Val, argc: Val) -> Val {
    if (!(argc == 2)) {
        None
    } else if al_truthy(&(xa_str_in(hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale"))) {
        "f64-vec"
    } else if al_truthy(&(xa_str_in(hn, "f32-vec-add", "f32-vec-scale"))) {
        "f32-vec"
    } else if (hn == "i32-vec-add") {
        "i32-vec"
    } else {
        None
    }
}

/// Reports whether `hn` at arity `argc` is a packed vector operation whose length-indexed behavior
/// `xa-gtyp-eval-packed-vecn` refines (`*-ref` / `*-set` / `*-make`, `*-from-list`, length-preserving ops).
pub fn xa_gtyp_packed_bi_p(hn: Val, argc: Val) -> Val {
    (
        (!(xa_gtyp_packed_bi_kind(hn, argc)).is_none()) ||
        (
            (!(xa_gtyp_packed_fromlist_kind(hn, argc)).is_none()) ||
            (!(xa_gtyp_packed_keeplen_kind(hn, argc)).is_none())
        )
    )
}

/// Length of a literal list argument (`(list e ...)`, `'(e ...)`, `nil`) written at a call site, or `nil`
/// when the argument is anything else or `list` is shadowed by a local or user definition.
pub fn xa_gtyp_lit_list_len(x: Val, env: Val, state: Val) -> Val {
    if x.is_none() {
        0
    } else if (x == vec![sym("quote"), None]) {
        0
    } else if pairp(x).is_none() {
        None
    } else if (symbolp(head(x)) && (head(x).to_string() == "quote") && (xa_list_len(tail(x)) == 1)) {
        let q = nth(1, x);
        if (pairp(q) && al_truthy(&(xa_proper_list_p(q)))) {
            xa_list_len(q)
        } else {
            None
        }
    } else if (symbolp(head(x)) &&
        al_truthy(&(xa_proper_list_p(x))) &&
        (xa_bi_name(head(x).to_string()) == "list") &&
        al_truthy(&(xa_gtyp_unshadowed_bi_p(head(x).to_string(), env, state)))) {
        xa_list_len(tail(x))
    } else {
        None
    }
}

/// Refines a packed vector builtin on a length-indexed receiver: `*-make` and `*-from-list` with a literal
/// length infer `(f64-vec N)`, an elementwise op keeps its first argument's length, `*-ref` / `*-set` reject
/// a provably out-of-range constant index, and `*-set` keeps the length in its result. Returns `nil` when no
/// length index is involved so the generic path applies.
pub fn xa_gtyp_eval_packed_vecn(hn: Val, argc: Val, args_orig: Val, arg_vals: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let vk = xa_gtyp_packed_bi_kind(hn, argc);
    if vk.is_none() {
        xa_gtyp_eval_packed_vecn_ext(hn, argc, args_orig, arg_vals, env, state, dyn_)
    } else if (argc == 2) {
        if ((&hn[(hn.len() - 5)..hn.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "-make") {
            let nlit = head(args_orig);
            let dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn_);
            if al_truthy(&(xa_vecn_len_ok_p(nlit))) {
                cons(xa_gtyp_mk_vn_k(vk, xa_vecn_packed_elem(vk), nlit, sym("inf")), dyn1)
            } else {
                cons(vk, dyn1)
            }
        } else {
            let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
            if xa_gtyp_vn_p(t0).is_none() {
                None
            } else {
                let dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn_);
                let _b = xa_gtyp_chk_vecn_idx(hn, xa_gtyp_vecn_decl_idx(t0, args_orig), nth(3, t0), state);
                cons(xa_vecn_packed_elem(vk), dyn1)
            }
        }
    } else {
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if xa_gtyp_vn_p(t0).is_none() {
            None
        } else {
            let dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn_);
            let _b = xa_gtyp_chk_vecn_idx(hn, xa_gtyp_vecn_decl_idx(t0, args_orig), nth(3, t0), state);
            cons(t0, dyn1)
        }
    }
}

/// Length-index refinement of the packed builtins outside the `*-ref` / `*-set` / `*-make` trio: a
/// `*-from-list` of a literal list of length `N` infers `(kind N)`, and an elementwise op inherits the
/// length index of its first argument. Lengths inferred here stay marked `'inf`, so they type-check as
/// `(f64-vec N)` without ever turning a runtime bounds trap into a compile-time rejection.
pub fn xa_gtyp_eval_packed_vecn_ext(hn: Val, argc: Val, args_orig: Val, arg_vals: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let fk = xa_gtyp_packed_fromlist_kind(hn, argc);
    if (!fk.is_none()) {
        let nlit = xa_gtyp_lit_list_len(head(args_orig), env, state);
        let dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn_);
        if ((!nlit.is_none()) && al_truthy(&(xa_vecn_len_ok_p(nlit)))) {
            cons(xa_gtyp_mk_vn_k(fk, xa_vecn_packed_elem(fk), nlit, sym("inf")), dyn1)
        } else {
            cons(fk, dyn1)
        }
    } else {
        let kk = xa_gtyp_packed_keeplen_kind(hn, argc);
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if (kk.is_none() || xa_gtyp_vn_p(t0).is_none() || (nth(1, t0) == kk).is_none()) {
            None
        } else {
            let dyn1 = xa_gtyp_chk_bi_args(hn, argc, arg_vals, 0, state, dyn_);
            cons(xa_gtyp_mk_vn_k(kk, xa_vecn_packed_elem(kk), nth(3, t0), sym("inf")), dyn1)
        }
    }
}

/// Explicit-stack test for effect information anywhere inside an instantiated type term: a function type
/// carrying a non-empty effect annotation, or a bare effect argument. Only such a slot needs the precise
/// closed union below; every other slot keeps the gradual `any` the checker already produced, so inference
/// elsewhere is untouched.
pub fn xa_gtyp_type_has_eff_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = head(stk);
        let rem = tail(stk);
        if pairp(t0).is_none() {
            xa_gtyp_type_has_eff_p(rem)
        } else if (head(t0) == "eff") {
            true
        } else if ((head(t0) == "fn") && al_truthy(&(xa_gtyp_eff_nonempty_p(xa_gtyp_fn_eff(t0))))) {
            true
        } else {
            xa_gtyp_type_has_eff_p(cons(head(t0), cons(tail(t0), rem)))
        }
    }
}

/// Reports whether a parsed `("eff" mask evars)` record constrains anything at all (a capability bit or an
/// effect variable); `!pure` and a missing annotation both constrain nothing.
pub fn xa_gtyp_eff_nonempty_p(ef: Val) -> Val {
    (pairp(ef) && ((!(nth(1, ef) == 0)) || pairp(nth(2, ef))))
}

/// Slot-`idx` raw field type of every ADT variant, instantiated under `tmap`; `nil` when any variant lacks
/// that slot, because then the read says nothing at all about the value.
pub fn xa_gtyp_adt_slot_types(vars: Val, idx: Val, tmap: Val, st0: Val, acc: Val) -> Val {
    if vars.is_none() {
        reverse(acc)
    } else if pairp(head(vars)).is_none() {
        None
    } else if (xa_list_len(tail(head(vars))) < idx) {
        None
    } else {
        xa_gtyp_adt_slot_types(tail(vars), idx, tmap, st0, cons(xa_gtyp_raw_eval(nth((idx - 1), tail(head(vars))), tmap, st0, None), acc))
    }
}

/// Type of `(at adt idx)` when the variant is not statically known: the closed union of that slot across
/// every variant, so a callback read out of an effect-parameterized ADT keeps its effect instead of
/// decaying to gradual `any` and smuggling the capability past the checker. Slots that carry no effect at
/// all stay `any`, exactly as before, because `match` already refines them far more precisely.
pub fn xa_gtyp_adt_slot_type(vars: Val, idx: Val, tmap: Val, st0: Val) -> Val {
    let ts = xa_gtyp_adt_slot_types(vars, idx, tmap, st0, None);
    if (ts.is_none() || xa_gtyp_type_has_eff_p(ts).is_none()) {
        None
    } else {
        xa_gtyp_mk_or(ts)
    }
}

/// Tests whether a dereferenced type can never hold a flat vector, tuple, struct or ADT value (the only values the
/// runtime `vec-len` accepts), so the call is rejected statically; unknown and rigid types stay gradual.
pub fn xa_gtyp_nonvec_known_p(t0: Val) -> Val {
    if stringp(t0) {
        (!((t0 == "vec") ||
            (t0 == "__err__") ||
            (t0 == "__het__") ||
            al_truthy(&(xa_typ_is_struct_p(t0)))))
    } else if (pairp(t0) && (head(t0) == "fn")) {
        true
    } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m"))) {
        xa_str_in(nth(1, t0), "list", "pair", "map", "pvec", "future", "pid")
    } else if (pairp(t0) && (head(t0) == "h")) {
        (!(nth(1, t0) == "vec"))
    } else if al_truthy(&(xa_gtyp_vn_p(t0))) {
        (!(nth(1, t0) == "vec"))
    } else {
        None
    }
}

/// Tests whether a dereferenced type (or a nullable type's payload) is a scalar, function, future or pid, or a closed
/// union with such a member, which the runtime `len` may reject; strings, slices, lists, maps, vectors and packed
/// vectors stay legal.
pub fn xa_gtyp_nolen_known_p(t0: Val) -> Val {
    if (pairp(t0) && (head(t0) == "?")) {
        xa_gtyp_nolen_known_p(nth(1, t0))
    } else if stringp(t0) {
        xa_str_in(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future")
    } else if (pairp(t0) && (head(t0) == "fn")) {
        true
    } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m"))) {
        xa_str_in(nth(1, t0), "future", "pid")
    } else if al_truthy(&(xa_gtyp_or_p(t0))) {
        xa_gtyp_or_non_len_p(nth(1, t0))
    } else {
        None
    }
}

/// Tests whether a dereferenced type is a scalar, function, future, pid or map, or a closed union with a member the
/// runtime `at` never indexes (see `xa-gtyp-or-non-idx-p`); strings, slices, lists, pairs, vectors and packed
/// vectors stay legal.
pub fn xa_gtyp_noidx_known_p(t0: Val) -> Val {
    if stringp(t0) {
        xa_str_in(t0, "i64", "f64", "bool", "sym", "strbuf", "pid", "fn", "future", "map")
    } else if (pairp(t0) && (head(t0) == "fn")) {
        true
    } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m"))) {
        xa_str_in(nth(1, t0), "map", "future", "pid")
    } else if al_truthy(&(xa_gtyp_or_p(t0))) {
        xa_gtyp_or_non_idx_p(nth(1, t0))
    } else {
        None
    }
}

/// Tests whether the module runs full generic checking (`--strict-types` or any parameterized annotation), where a
/// builtin argument of a statically known wrong kind is rejected instead of left to the runtime check; untyped
/// modules stay gradual even when inference derives a precise type.
pub fn xa_gtyp_gen_ctx_p(state: Val) -> Val {
    (!(xa_sb_has_p(" ?has_gen", state[3])).is_none())
}

/// Infers element/field types of `vec-ref`/`at`, handling `(tuple T1 ... TN)` constant-index bounds and slot types,
/// rejecting nullable `(? T)` and `pvec` (and non-vec targets on `vec-ref`), plus structs/ADTs/containers.
pub fn xa_gtyp_eval_vecref(hn: Val, args_orig: Val, arg_vals: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let st0 = state[3];
    let arg0 = head(args_orig);
    let idx = nth(1, args_orig);
    let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
    if (t0 == "__err__") {
        cons("__err__", dyn_)
    } else if al_truthy(&(xa_gtyp_is_pvec_type_p(t0))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" does not support pvec (use pvec-ref), got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
    } else if (pairp(t0) && (head(t0) == "?")) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected non-nullable container, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
    } else if al_truthy(&(xa_gtyp_vn_p(t0))) {
        if ((hn == "vec-ref") && (nth(1, t0) == "vec").is_none()) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-ref expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            let _b = xa_gtyp_chk_vecn_idx(hn, (if al_truthy(&(xa_gtyp_vn_inferred_p(t0))) { None } else { idx }), nth(3, t0), state);
            cons(xa_gtyp_resolve_eval(nth(2, t0), head(dyn1), None), dyn1)
        }
    } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "tuple")) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
        let ts = nth(2, t0);
        let n = xa_list_len(ts);
        if (numberp(idx) && (!f64p(idx))) {
            let ridx = (if (idx < 0) { (n + idx) } else { idx });
            if ((ridx < 0) || (ridx >= n)) {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": tuple index ", concat(idx.to_string(), concat(" out of bounds for ", concat(n.to_string(), "-tuple")))))));
            } else {
                cons(xa_gtyp_resolve_eval(nth(ridx, ts), head(dyn1), None), dyn1)
            }
        } else {
            let jr = xa_gtyp_join_list(ts, dyn1);
            if ((head(jr) == "__het__") && al_truthy(&(xa_gtyp_type_has_eff_p(ts)))) {
                cons(xa_gtyp_mk_or(xa_gtyp_resolve_list(ts, head(tail(jr)), None)), tail(jr))
            } else {
                cons((if (head(jr) == "__het__") { None } else { head(jr) }), tail(jr))
            }
        }
    } else if (pairp(t0) && (head(t0) == "g") && (xa_list_len(nth(2, t0)) == 1) && (nth(1, t0) == "vec")) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
        cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn1), None), dyn1)
    } else if (pairp(t0) && (head(t0) == "g") && (xa_list_len(nth(2, t0)) == 1) && (nth(1, t0) == "list")) {
        if (hn == "at") {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn1), None), dyn1)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-ref expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        }
    } else if (pairp(t0) && (head(t0) == "h")) {
        if ((nth(1, t0) == "vec") || ((hn == "at") && (nth(1, t0) == "list"))) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            cons(None, dyn1)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
        }
    } else if ((hn == "at") && (t0 == "nil")) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
        cons("nil", dyn1)
    } else if ((t0 == "vec") || al_truthy(&(xa_gtyp_vec_tp_p(t0)))) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
        cons(None, dyn1)
    } else if (pairp(t0) && (head(t0) == "tp")) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat((if (hn == "at") { " expected indexable, got " } else { " expected vec, got " }), xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
    } else if ((hn == "at") &&
        ((pairp(t0) && (head(t0) == "fn")) ||
            al_truthy(&(xa_gtyp_no_len_p(t0))) ||
            (al_truthy(&(xa_gtyp_or_p(t0))) && al_truthy(&(xa_gtyp_or_non_len_p(nth(1, t0))))) ||
            (al_truthy(&(xa_gtyp_noidx_known_p(t0))) && al_truthy(&(xa_gtyp_gen_ctx_p(state)))))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to at expected str, list, vec, typed vec, or slice, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
    } else if ((hn == "vec-ref") &&
        ((pairp(t0) && (head(t0) == "fn")) ||
            (pairp(t0) &&
                ((head(t0) == "g") || (head(t0) == "m")) &&
                al_truthy(&(xa_str_in(nth(1, t0), "map", "pair", "future", "pid")))) ||
            (al_truthy(&(xa_gtyp_or_p(t0))) && al_truthy(&(xa_gtyp_or_non_vec_p(nth(1, t0))))) ||
            (stringp(t0) && (!al_truthy(&(xa_typ_is_struct_p(t0))))))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-ref expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
    } else if (numberp(idx) && (idx >= 1)) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
        let vhit = if (symbolp(arg0) && (!tail(env).is_none())) {
            xa_avl_get(arg0.to_string(), tail(env))
        } else {
            None
        };
        if ((!vhit.is_none()) && (idx <= xa_list_len(tail(vhit)))) {
            cons(nth((idx - 1), tail(vhit)), dyn1)
        } else if (pairp(t0) && (head(t0) == "g")) {
            let tm = xa_sb_get_val(concat(" ?typmeta:", nth(1, t0)), st0);
            if tm.is_none() {
                cons(None, dyn1)
            } else if (nth(3, tm)).is_none() {
                let rawfields = nth(2, tm);
                if (idx <= xa_list_len(rawfields)) {
                    let tmap = xa_gtyp_bind_tmap(nth(1, tm), nth(2, t0), None);
                    cons(xa_gtyp_raw_eval(nth((idx - 1), rawfields), tmap, st0, None), dyn1)
                } else {
                    cons(None, dyn1)
                }
            } else {
                let tmap = xa_gtyp_bind_tmap(nth(1, tm), nth(2, t0), None);
                cons(xa_gtyp_adt_slot_type(nth(2, tm), idx, tmap, st0), dyn1)
            }
        } else if (stringp(t0) && al_truthy(&(xa_typ_is_struct_p(t0)))) {
            let tm = xa_sb_get_val(
                concat(" ?typmeta:", (&t0[7..t0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                st0
            );
            if ((!tm.is_none()) && (nth(3, tm)).is_none() && (idx <= xa_list_len(nth(2, tm)))) {
                cons(xa_gtyp_raw_eval(nth((idx - 1), nth(2, tm)), None, st0, None), dyn1)
            } else {
                cons(xa_gtyp_norm_base(xa_typ_st_field(t0, idx, st0)), dyn1)
            }
        } else {
            xa_gtyp_eval_vecref_prim(t0, dyn1)
        }
    } else {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
        xa_gtyp_eval_vecref_prim(t0, dyn1)
    }
}

/// Preserves a nominal struct only for a literal, in-bounds data slot and a value compatible with its field.
/// `vec any` carries no nominal type or field information, including for ADTs whose variant is unknown, and is also
/// the result when the field's type has a bottom slot (a phantom type argument) the stored value may fill.
pub fn xa_gtyp_eval_vecset_struct(hn: Val, tp: Val, name: Val, targs: Val, idx: Val, tidx: Val, tval: Val, state: Val, dyn_: Val) -> Val {
    let st0 = state[3];
    let tm = xa_sb_get_val(concat(" ?typmeta:", name), st0);
    let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![tidx], vec!["i64"], state, dyn_);
    let wide = vec!["g", "vec", vec![None]];
    if ((!tm.is_none()) &&
        (nth(3, tm)).is_none() &&
        numberp(idx) &&
        al_truthy(&(xa_fixnum_fits(idx))) &&
        (idx >= 1) &&
        (idx <= xa_list_len(nth(2, tm)))) {
        let tmap = xa_gtyp_bind_tmap(nth(1, tm), targs, None);
        let expf = xa_gtyp_raw_eval(nth((idx - 1), nth(2, tm)), tmap, st0, None);
        if ((!(xa_gtyp_deref(expf, head(dyn1))).is_none()) && (xa_gtyp_deref(tval, head(dyn1))).is_none()) {
            cons(wide, dyn1)
        } else {
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![tval], vec![expf], state, dyn1);
            cons(
                if al_truthy(&(xa_gtyp_has_bot_p(expf, head(dyn2)))) {
                    wide
                } else {
                    xa_gtyp_resolve_eval(tp, head(dyn2), None)
                },
                dyn2
            )
        }
    } else {
        cons(wide, dyn1)
    }
}

/// Explicit-stack strict-fit check for variable-index tuple updates: ensures `tval` does not rely on gradual `any` or
/// unparameterized container wildcards (`vec`, `list`, `fn`, `(vec any)`, etc.) to satisfy a more specific slot type.
pub fn xa_gtyp_slot_strict_fit_p(stk: Val, subst: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let pr = head(stk);
        let rem = tail(stk);
        let a = xa_gtyp_deref(head(pr), subst);
        let b = xa_gtyp_deref(tail(pr), subst);
        if (b.is_none() || (b == "__err__") || (a == "__err__")) {
            xa_gtyp_slot_strict_fit_p(rem, subst)
        } else if a.is_none() {
            None
        } else if (pairp(a) && (head(a) == "uv")) {
            xa_gtyp_slot_strict_fit_p(rem, subst)
        } else if (pairp(b) && (head(b) == "uv")) {
            xa_gtyp_slot_strict_fit_p(rem, subst)
        } else if (pairp(a) && (head(a) == "u")) {
            xa_gtyp_slot_strict_fit_p(cons(cons(nth(1, a), b), cons(cons(nth(2, a), b), rem)), subst)
        } else if (pairp(b) && (head(b) == "u")) {
            xa_gtyp_slot_strict_fit_p(cons(cons(a, nth(1, b)), cons(cons(a, nth(2, b)), rem)), subst)
        } else if (pairp(b) && (head(b) == "?")) {
            if (a == "nil") {
                xa_gtyp_slot_strict_fit_p(rem, subst)
            } else if (pairp(a) && (head(a) == "?")) {
                xa_gtyp_slot_strict_fit_p(cons(cons(nth(1, a), nth(1, b)), rem), subst)
            } else {
                xa_gtyp_slot_strict_fit_p(cons(cons(a, nth(1, b)), rem), subst)
            }
        } else if (pairp(a) && (head(a) == "?")) {
            None
        } else if (stringp(a) && pairp(b) && ((head(b) == "g") || (head(b) == "m") || (head(b) == "fn"))) {
            if ((a == "nil") && (head(b) == "g") && (nth(1, b) == "list")) {
                xa_gtyp_slot_strict_fit_p(rem, subst)
            } else if (al_truthy(&(xa_typ_is_struct_p(a))) &&
                (head(b) == "g") &&
                (nth(1, b) == "vec") &&
                (xa_list_len(nth(2, b)) == 1) &&
                (xa_gtyp_deref(head(nth(2, b)), subst)).is_none()) {
                xa_gtyp_slot_strict_fit_p(rem, subst)
            } else {
                None
            }
        } else if (pairp(a) && (head(a) == "h") && pairp(b) && (head(b) == "g")) {
            if ((nth(1, a) == "vec") && (nth(1, b) == "tuple")) {
                let lits = xa_nth_safe(2, a);
                let es = nth(2, b);
                if (pairp(lits) && (xa_list_len(lits) == xa_list_len(es))) {
                    xa_gtyp_slot_strict_fit_p(xa_gtyp_push_pairs(lits, es, rem), subst)
                } else {
                    None
                }
            } else if ((nth(1, a) == nth(1, b)) &&
                (xa_list_len(nth(2, b)) == 1) &&
                (xa_gtyp_deref(head(nth(2, b)), subst)).is_none()) {
                xa_gtyp_slot_strict_fit_p(rem, subst)
            } else {
                None
            }
        } else if (pairp(a) && (head(a) == "fn") && pairp(b) && (head(b) == "fn")) {
            if (xa_list_len(nth(1, a)) == xa_list_len(nth(1, b))) {
                xa_gtyp_slot_strict_fit_p(cons(cons(nth(2, a), nth(2, b)), xa_gtyp_push_pairs(nth(1, b), nth(1, a), rem)), subst)
            } else {
                None
            }
        } else if (pairp(a) &&
            pairp(b) &&
            ((head(a) == "g") || (head(a) == "m")) &&
            ((head(b) == "g") || (head(b) == "m"))) {
            if ((nth(1, a) == nth(1, b)) && (xa_list_len(nth(2, a)) == xa_list_len(nth(2, b)))) {
                xa_gtyp_slot_strict_fit_p(xa_gtyp_push_g_args(nth(1, a), xa_gtyp_inv_mode(nth(1, a)), nth(2, a), nth(2, b), subst, 0, rem), subst)
            } else if ((nth(1, a) == "vec") && (nth(1, b) == "tuple")) {
                let lits = xa_nth_safe(3, a);
                let es = nth(2, b);
                if (pairp(lits) && (xa_list_len(lits) == xa_list_len(es))) {
                    xa_gtyp_slot_strict_fit_p(xa_gtyp_push_pairs(lits, es, rem), subst)
                } else {
                    None
                }
            } else if ((nth(1, a) == "tuple") && (nth(1, b) == "vec") && (xa_list_len(nth(2, b)) == 1)) {
                xa_gtyp_slot_strict_fit_p(xa_gtyp_push_all_to_one(nth(2, a), head(nth(2, b)), rem), subst)
            } else if ((nth(1, a) == "pair") &&
                (xa_list_len(nth(2, a)) == 2) &&
                (nth(1, b) == "list") &&
                (xa_list_len(nth(2, b)) == 1)) {
                xa_gtyp_slot_strict_fit_p(cons(cons(nth(0, nth(2, a)), nth(0, nth(2, b))), cons(cons(nth(1, nth(2, a)), b), rem)), subst)
            } else {
                None
            }
        } else {
            xa_gtyp_slot_strict_fit_p(rem, subst)
        }
    }
}

/// Non-constant-index `vec-set`/`put` on a tuple: `(t . dyn')` when the value strictly fits every slot type without
/// gradual wildcard downcasting (so no slot can be silently retyped), else `(nil . dyn)` to widen to `(vec any)`.
pub fn xa_gtyp_fits_all_slots(ts: Val, tval: Val, dyn_: Val) -> Val {
    if ts.is_none() {
        cons(true, dyn_)
    } else if (xa_gtyp_slot_strict_fit_p(vec![cons(tval, head(ts))], head(dyn_))).is_none() {
        cons(None, dyn_)
    } else {
        let ur = xa_gtyp_compat_one(tval, xa_gtyp_bot_exp(tval, head(ts), head(dyn_)), dyn_);
        if al_truthy(&(head(ur))) {
            xa_gtyp_fits_all_slots(tail(ts), tval, tail(ur))
        } else {
            cons(None, dyn_)
        }
    }
}

/// Types `vec-set`/`put` updates by collection kind, checking parameterized element types and struct fields; an updated
/// element, slot, key or value type keeps its bottom slots filled from the stored value (`xa-gtyp-bot-keep`).
pub fn xa_gtyp_eval_vecset(hn: Val, args_orig: Val, arg_vals: Val, state: Val, dyn_: Val) -> Val {
    let t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
    let idx = nth(1, args_orig);
    let t1 = nth(1, arg_vals);
    let tval = nth(2, arg_vals);
    if (t0 == "__err__") {
        cons("__err__", dyn_)
    } else if al_truthy(&(xa_gtyp_is_pvec_type_p(t0))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" does not support pvec (use pvec-set), got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
    } else if (pairp(t0) && (head(t0) == "?")) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected non-nullable container, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
    } else if al_truthy(&(xa_gtyp_vn_p(t0))) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![t1], vec!["i64"], state, dyn_);
        let _b = xa_gtyp_chk_vecn_idx(hn, (if al_truthy(&(xa_gtyp_vn_inferred_p(t0))) { None } else { idx }), nth(3, t0), state);
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![tval], vec![xa_gtyp_bot_exp(tval, nth(2, t0), head(dyn1))], state, dyn1);
        if ((hn == "vec-set") && (nth(1, t0) == "vec").is_none()) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-set expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else {
            cons(
                xa_gtyp_resolve_eval(xa_gtyp_mk_vn_k(
                    nth(1, t0),
                    xa_gtyp_bot_keep(tval, nth(2, t0), head(dyn2)),
                    nth(3, t0),
                    xa_nth_safe(4, t0)
                ), head(dyn2), None),
                dyn2
            )
        }
    } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "tuple")) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![t1], vec!["i64"], state, dyn_);
        let ts = nth(2, t0);
        let n = xa_list_len(ts);
        if (numberp(idx) && (!f64p(idx))) {
            let ridx = (if (idx < 0) { (n + idx) } else { idx });
            if ((ridx < 0) || (ridx >= n)) {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": tuple index ", concat(idx.to_string(), concat(" out of bounds for ", concat(n.to_string(), "-tuple")))))));
            } else {
                let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![tval], vec![xa_gtyp_bot_exp(tval, nth(ridx, ts), head(dyn1))], state, dyn1);
                cons(
                    xa_gtyp_resolve_eval(vec!["g", "tuple", xa_gtyp_bot_keep_slots(ts, tval, ridx, 0, head(dyn2), None)], head(dyn2), None),
                    dyn2
                )
            }
        } else {
            let fr = xa_gtyp_fits_all_slots(ts, tval, dyn1);
            if al_truthy(&(head(fr))) {
                cons(
                    xa_gtyp_resolve_eval(vec!["g", "tuple", xa_gtyp_bot_keep_slots(ts, tval, None, 0, head(tail(fr)), None)], head(tail(fr)), None),
                    tail(fr)
                )
            } else {
                cons(vec!["g", "vec", vec![None]], dyn1)
            }
        }
    } else if (pairp(t0) && (head(t0) == "g") && (xa_list_len(nth(2, t0)) == 1) && (nth(1, t0) == "vec")) {
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![t1, tval], vec!["i64", xa_gtyp_bot_exp(tval, head(nth(2, t0)), head(dyn_))], state, dyn_);
        cons(vec!["g", "vec", vec![xa_gtyp_bot_keep(tval, head(nth(2, t0)), head(dyn2))]], dyn2)
    } else if ((t0 == "vec") ||
        al_truthy(&(xa_gtyp_vec_tp_p(t0))) ||
        (pairp(t0) && (head(t0) == "h") && (nth(1, t0) == "vec"))) {
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![t1], vec!["i64"], state, dyn_);
        cons((if al_truthy(&(xa_gtyp_vec_tp_p(t0))) { vec!["g", "vec", vec![None]] } else { "vec" }), dyn2)
    } else if (pairp(t0) && (head(t0) == "m") && (nth(1, t0) == "map") && (xa_list_len(nth(2, t0)) == 2)) {
        if (hn == "put") {
            xa_gtyp_put_inferred_map(nth(2, t0), t1, tval, dyn_)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-set expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        }
    } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "map") && (xa_list_len(nth(2, t0)) == 2)) {
        if (hn == "put") {
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![t1, tval], vec![
                xa_gtyp_bot_exp(t1, nth(0, nth(2, t0)), head(dyn_)),
                xa_gtyp_bot_exp(tval, nth(1, nth(2, t0)), head(dyn_))
            ], state, dyn_);
            cons(
                vec![
                    "g",
                    "map",
                    vec![
                        xa_gtyp_bot_keep(t1, nth(0, nth(2, t0)), head(dyn2)),
                        xa_gtyp_bot_keep(tval, nth(1, nth(2, t0)), head(dyn2))
                    ]
                ],
                dyn2
            )
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-set expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        }
    } else if (t0 == "map") {
        if (hn == "put") {
            cons("map", dyn_)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], ": argument to vec-set expected vec, got map")));
        }
    } else if ((t0 == "list") ||
        (t0 == "pair") ||
        (pairp(t0) && (head(t0) == "tp")) ||
        (pairp(t0) && (head(t0) == "fn")) ||
        (pairp(t0) && (head(t0) == "h") && (nth(1, t0) == "list")) ||
        (pairp(t0) &&
            (head(t0) == "g") &&
            al_truthy(&(xa_str_in(nth(1, t0), "list", "pair", "future", "pid")))) ||
        (al_truthy(&(xa_gtyp_or_p(t0))) && al_truthy(&(xa_gtyp_or_non_vec_p(nth(1, t0))))) ||
        al_truthy(&(xa_gtyp_scalar_str_p(t0)))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat((if (hn == "put") { " expected vec/map/packed-vec, got " } else { " expected vec, got " }), xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
    } else if al_truthy(&(xa_gtyp_packed_vec_str_p(t0))) {
        if (hn == "put") {
            let el = (if ((t0 == "f64-vec") || (t0 == "f32-vec")) { "f64" } else { "i64" });
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![t1, tval], vec!["i64", el], state, dyn_);
            cons(t0, dyn2)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-set expected vec, got ", t0))));
        }
    } else if (pairp(t0) && (head(t0) == "g")) {
        xa_gtyp_eval_vecset_struct(hn, t0, nth(1, t0), nth(2, t0), idx, t1, tval, state, dyn_)
    } else if al_truthy(&(xa_typ_is_struct_p(t0))) {
        xa_gtyp_eval_vecset_struct(hn, t0, (&t0[7..t0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), None, idx, t1, tval, state, dyn_)
    } else {
        cons((if (hn == "vec-set") { "vec" } else { t0 }), dyn_)
    }
}

/// Maps a non-pair, non-vector quoted atom to its static type tag (`nil` for non-fixnum bignums or unknown atoms).
pub fn xa_gtyp_quote_atom_type(x: Val) -> Val {
    if x.is_none() {
        "nil"
    } else if al_eq(x, true) {
        "bool"
    } else if f64p(x) {
        "f64"
    } else if numberp(x) {
        xa_gtyp_int_lit_type(x)
    } else if stringp(x) {
        "str"
    } else if symbolp(x) {
        "sym"
    } else {
        None
    }
}

/// Single-pass zero-frame type inference for a quoted proper list of atoms; returns `'fallback` if any element is
/// compound (`pairp`/`vecp`) or the list is improper.
pub fn xa_gtyp_quote_flat_list(cur: Val, acc: Val, hasany: Val, hds: Val) -> Val {
    if cur.is_none() {
        if (acc == "__het__") {
            if al_eq(hds, sym("bad")) {
                vec!["h", "list"]
            } else {
                vec!["h", "list", reverse(hds)]
            }
        } else if al_truthy(&(hasany)) {
            "list"
        } else {
            vec!["g", "list", vec![acc]]
        }
    } else if (!pairp(cur)) {
        sym("fallback")
    } else {
        let el = head(cur);
        if (pairp(el) || vecp(el)) {
            sym("fallback")
        } else {
            let t1 = xa_gtyp_quote_atom_type(el);
            let nhds = (if al_eq(hds, sym("bad")) { sym("bad") } else { (if t1.is_none() { sym("bad") } else { (if al_truthy(&(xa_str_in_list_p(t1, hds))) { hds } else { cons(t1, hds) }) }) });
            if al_eq(acc, sym("init")) {
                xa_gtyp_quote_flat_list(tail(cur), t1, t1.is_none(), nhds)
            } else if (acc == "__het__") {
                xa_gtyp_quote_flat_list(tail(cur), "__het__", hasany, nhds)
            } else if t1.is_none() {
                xa_gtyp_quote_flat_list(tail(cur), acc, true, nhds)
            } else if acc.is_none() {
                xa_gtyp_quote_flat_list(tail(cur), t1, true, nhds)
            } else if (acc == t1) {
                xa_gtyp_quote_flat_list(tail(cur), acc, hasany, nhds)
            } else if (acc == "nil") {
                xa_gtyp_quote_flat_list(tail(cur), xa_gtyp_mk_opt_k(t1, true), hasany, nhds)
            } else if (t1 == "nil") {
                xa_gtyp_quote_flat_list(tail(cur), xa_gtyp_mk_opt_k(acc, true), hasany, nhds)
            } else if (pairp(acc) && (head(acc) == "?") && (nth(1, acc) == t1)) {
                xa_gtyp_quote_flat_list(tail(cur), acc, hasany, nhds)
            } else {
                xa_gtyp_quote_flat_list(tail(cur), "__het__", hasany, nhds)
            }
        }
    }
}

/// Incrementally tracks distinct closed element types for heterogeneous quoted lists up to `xa-gtyp-or-lim`.
pub fn xa_gtyp_quote_add_hds(val: Val, subst: Val, hds: Val, hn: Val) -> Val {
    if al_eq(hds, sym("bad")) {
        cons(sym("bad"), hn)
    } else {
        let d = (if subst.is_none() { val } else { xa_gtyp_deref(val, subst) });
        if d.is_none() {
            cons(sym("bad"), hn)
        } else if al_truthy(&(xa_gtyp_or_member_p(d, hds))) {
            cons(hds, hn)
        } else if (hn >= xa_gtyp_or_lim()) {
            cons(sym("bad"), hn)
        } else if ((!stringp(d)) && (xa_gtyp_het_closed_p(vec![d], subst, 0)).is_none()) {
            cons(sym("bad"), hn)
        } else {
            cons(cons(d, hds), al_wrap((hn + 1)))
        }
    }
}

/// One incremental join step matching `xa-gtyp-join-list-loop` for a quoted proper list element; returns `(nacc nhasany ndyn)`.
pub fn xa_gtyp_quote_join1(acc: Val, hasany: Val, val: Val, dyn_: Val) -> Val {
    let subst = head(dyn_);
    let d2 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(val, subst));
    if al_eq(acc, sym("init")) {
        vec![d2, d2.is_none(), dyn_]
    } else if (acc == "__het__") {
        vec!["__het__", hasany, dyn_]
    } else if (d2 == "__err__") {
        vec![acc, hasany, dyn_]
    } else if (acc == "__err__") {
        vec![d2, hasany, dyn_]
    } else if d2.is_none() {
        vec![acc, true, dyn_]
    } else if acc.is_none() {
        vec![d2, true, dyn_]
    } else {
        let d1 = xa_gtyp_strip_vec_tp(xa_gtyp_deref(acc, subst));
        if ((d1 == "nil") && (d2 == "nil")) {
            vec!["nil", hasany, dyn_]
        } else if (d1 == "nil") {
            vec![xa_gtyp_mk_opt_k(d2, true), hasany, dyn_]
        } else if (d2 == "nil") {
            vec![xa_gtyp_mk_opt_k(d1, true), hasany, dyn_]
        } else if (((pairp(d1) && (head(d1) == "uv")) || (pairp(d2) && (head(d2) == "uv"))) && (!(d1 == d2))) {
            vec![d1, true, dyn_]
        } else if (d1 == d2) {
            vec![d1, hasany, dyn_]
        } else {
            let ur = xa_gtyp_unify_one(d1, d2, dyn_);
            if al_truthy(&(head(ur))) {
                let dyn1 = tail(ur);
                vec![xa_gtyp_resolve_eval(d2, head(dyn1), None), hasany, dyn1]
            } else {
                let ur2 = xa_gtyp_unify_one(d2, d1, dyn_);
                if al_truthy(&(head(ur2))) {
                    let dyn1 = tail(ur2);
                    vec![xa_gtyp_resolve_eval(d1, head(dyn1), None), hasany, dyn1]
                } else if (al_truthy(&(xa_gtyp_is_list_like_p(d1))) && al_truthy(&(xa_gtyp_is_list_like_p(d2)))) {
                    vec!["list", hasany, dyn_]
                } else if (al_truthy(&(xa_gtyp_is_vec_like_p(d1))) && al_truthy(&(xa_gtyp_is_vec_like_p(d2)))) {
                    vec!["vec", hasany, dyn_]
                } else if (al_truthy(&(xa_gtyp_typed_pids_p(d1))) && al_truthy(&(xa_gtyp_typed_pids_p(d2)))) {
                    vec![xa_gtyp_mk_or(vec![d1, d2]), hasany, dyn_]
                } else {
                    vec!["__het__", hasany, dyn_]
                }
            }
        }
    }
}

/// Explicit-stack type evaluator for quoted data literals (`'(...)`, `#(...)`, dotted pairs, atoms),
/// inferring parameterized `(list T)`/`(vec T)`/`(pair A B)` or heterogeneous `("h" C)` types with exact vector slots.
pub fn xa_gtyp_quote_eval(qv: Val, kstk: Val, dyn_: Val) -> Val {
    if qv.is_none() {
        xa_gtyp_quote_cont("nil", kstk, dyn_)
    } else if al_eq(qv, true) {
        xa_gtyp_quote_cont("bool", kstk, dyn_)
    } else if f64p(qv) {
        xa_gtyp_quote_cont("f64", kstk, dyn_)
    } else if numberp(qv) {
        xa_gtyp_quote_cont(xa_gtyp_int_lit_type(qv), kstk, dyn_)
    } else if stringp(qv) {
        xa_gtyp_quote_cont("str", kstk, dyn_)
    } else if symbolp(qv) {
        xa_gtyp_quote_cont("sym", kstk, dyn_)
    } else if pairp(qv) {
        if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
            let elems = tail(qv);
            if elems.is_none() {
                let gid = tail(dyn_);
                xa_gtyp_quote_cont(vec!["g", "vec", vec![vec!["uv", gid]], sym("empty")], kstk, cons(head(dyn_), (gid + 1)))
            } else {
                xa_gtyp_quote_eval(head(elems), cons(vec![0, "vec", None, tail(elems)], kstk), dyn_)
            }
        } else {
            let flat = xa_gtyp_quote_flat_list(qv, sym("init"), None, None);
            if (!(al_eq(flat, sym("fallback")))) {
                xa_gtyp_quote_cont(flat, kstk, dyn_)
            } else if al_truthy(&(xa_proper_list_p(qv))) {
                xa_gtyp_quote_eval(head(qv), cons(vec![3, sym("init"), None, None, 0, tail(qv)], kstk), dyn_)
            } else {
                xa_gtyp_quote_eval(head(qv), cons(vec![1, tail(qv)], kstk), dyn_)
            }
        }
    } else if vecp(qv) {
        xa_gtyp_quote_cont("vec", kstk, dyn_)
    } else {
        xa_gtyp_quote_cont(None, kstk, dyn_)
    }
}

/// Lazily tracks up to `xa-gtyp-or-lim` distinct element types of a quoted list without calling `xa-gtyp-het-closed-p`
/// until a conflict actually produces `"__het__"`.
pub fn xa_gtyp_quote_add_hds_raw(val: Val, subst: Val, hds: Val, hn: Val) -> Val {
    if al_eq(hds, sym("bad")) {
        cons(sym("bad"), hn)
    } else {
        let d = xa_gtyp_deref(val, subst);
        if d.is_none() {
            cons(sym("bad"), hn)
        } else if al_truthy(&(xa_gtyp_or_member_p(d, hds))) {
            cons(hds, hn)
        } else if (hn >= xa_gtyp_or_lim()) {
            cons(sym("bad"), hn)
        } else {
            cons(cons(d, hds), al_wrap((hn + 1)))
        }
    }
}

/// Validates every lazily collected distinct element type with `xa-gtyp-het-closed-p` once a quoted list turns `"__het__"`.
pub fn xa_gtyp_quote_close_hds(xs: Val, subst: Val) -> Val {
    if xs.is_none() {
        true
    } else if (xa_gtyp_het_closed_p(vec![head(xs)], subst, 0)).is_none() {
        None
    } else {
        xa_gtyp_quote_close_hds(tail(xs), subst)
    }
}

/// Continuation step for `xa-gtyp-quote-eval` joining quoted list/vector elements and assembling pair types.
pub fn xa_gtyp_quote_cont(val: Val, kstk: Val, dyn_: Val) -> Val {
    if kstk.is_none() {
        cons(val, dyn_)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 3) {
            let acc = nth(1, fr);
            let hasany = nth(2, fr);
            let hds = nth(3, fr);
            let hn = nth(4, fr);
            let todo = nth(5, fr);
            let sval = if (al_eq(acc, sym("init")) || (acc == "__het__") || val.is_none()) {
                None
            } else {
                xa_gtyp_strip_vec_tp(val)
            };
            if ((!sval.is_none()) && (sval == acc)) {
                let hr = if (al_eq(hds, sym("bad")) || al_truthy(&(xa_gtyp_or_member_p(val, hds)))) {
                    cons(hds, hn)
                } else {
                    xa_gtyp_quote_add_hds_raw(val, head(dyn_), hds, hn)
                };
                let nhds = head(hr);
                let nhn = tail(hr);
                if todo.is_none() {
                    xa_gtyp_quote_cont((if (acc == "__err__") { vec!["g", "list", vec![vec!["uv", tail(dyn_)]]] } else { (if (al_truthy(&(hasany)) || acc.is_none()) { "list" } else { vec!["g", "list", vec![acc]] }) }), rem, (if (acc == "__err__") { cons(head(dyn_), (tail(dyn_) + 1)) } else { dyn_ }))
                } else {
                    xa_gtyp_quote_eval(head(todo), cons(vec![3, acc, hasany, nhds, nhn, tail(todo)], rem), dyn_)
                }
            } else {
                let was_het = (acc == "__het__");
                let jr = xa_gtyp_quote_join1(acc, hasany, val, dyn_);
                let nacc = nth(0, jr);
                let nhasany = nth(1, jr);
                let dyn1 = nth(2, jr);
                let hr = if (nacc == "__het__") {
                    {
                        let h0 = if (al_truthy(&(was_het)) ||
                                al_eq(hds, sym("bad")) ||
                                al_truthy(&(xa_gtyp_quote_close_hds(hds, head(dyn1))))) {
                            hds
                        } else {
                            sym("bad")
                        };
                        xa_gtyp_quote_add_hds(val, head(dyn1), h0, hn)
                    }
                } else {
                    xa_gtyp_quote_add_hds_raw(val, head(dyn1), hds, hn)
                };
                let nhds = head(hr);
                let nhn = tail(hr);
                if ((nacc == "__het__") && al_eq(nhds, sym("bad"))) {
                    xa_gtyp_quote_cont(vec!["h", "list"], rem, dyn1)
                } else if todo.is_none() {
                    if (nacc == "__het__") {
                        xa_gtyp_quote_cont(vec!["h", "list", reverse(nhds)], rem, dyn1)
                    } else if (nacc == "__err__") {
                        let gid = tail(dyn1);
                        xa_gtyp_quote_cont(vec!["g", "list", vec![vec!["uv", gid]]], rem, cons(head(dyn1), (gid + 1)))
                    } else if (al_truthy(&(nhasany)) || nacc.is_none()) {
                        xa_gtyp_quote_cont("list", rem, dyn1)
                    } else {
                        xa_gtyp_quote_cont(vec!["g", "list", vec![nacc]], rem, dyn1)
                    }
                } else {
                    xa_gtyp_quote_eval(head(todo), cons(vec![3, nacc, nhasany, nhds, nhn, tail(todo)], rem), dyn1)
                }
            }
        } else if (kind == 0) {
            let ctor = nth(1, fr);
            let ndone = cons(val, nth(2, fr));
            let todo = nth(3, fr);
            if todo.is_none() {
                let elems = reverse(ndone);
                let jr = xa_gtyp_join_list(elems, dyn_);
                let jt = head(jr);
                let dyn1 = tail(jr);
                if (jt == "__het__") {
                    xa_gtyp_quote_cont((if (ctor == "vec") { vec!["h", ctor, elems] } else { xa_gtyp_mk_het_list(elems, head(dyn1)) }), rem, dyn1)
                } else if (jt == "__err__") {
                    let gid = tail(dyn1);
                    xa_gtyp_quote_cont(if (ctor == "vec") {
                        vec!["g", ctor, vec![vec!["uv", gid]], elems]
                    } else {
                        vec!["g", ctor, vec![vec!["uv", gid]]]
                    }, rem, cons(head(dyn1), (gid + 1)))
                } else if jt.is_none() {
                    xa_gtyp_quote_cont((if (ctor == "vec") { vec!["g", ctor, vec![None], elems] } else { ctor }), rem, dyn1)
                } else {
                    xa_gtyp_quote_cont((if (ctor == "vec") { vec!["g", ctor, vec![jt], elems] } else { vec!["g", ctor, vec![jt]] }), rem, dyn1)
                }
            } else {
                xa_gtyp_quote_eval(head(todo), cons(vec![0, ctor, ndone, tail(todo)], rem), dyn_)
            }
        } else if (kind == 1) {
            xa_gtyp_quote_eval(nth(1, fr), cons(vec![2, val], rem), dyn_)
        } else {
            xa_gtyp_quote_cont(vec!["g", "pair", vec![nth(1, fr), val]], rem, dyn_)
        }
    }
}

/// Predicate returning `t` when every element in a raw parameter type list is `nil` (unannotated).
pub fn xa_gtyp_all_nil_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!head(xs).is_none()) {
        None
    } else {
        xa_gtyp_all_nil_p(tail(xs))
    }
}

/// Tests whether a recorded `" ?gfn:"` raw signature has no declared parameter or return type annotations.
pub fn xa_gtyp_rawsig_untyped_p(ghit: Val) -> Val {
    if ghit.is_none() {
        true
    } else {
        (if tail(ghit).is_none() { xa_gtyp_all_nil_p(head(ghit)) } else { None })
    }
}

/// Erases a freshly allocated unification variable `("uv" gid)` to `nil` (`any`) when it remained unconstrained.
pub fn xa_gtyp_own_uv_or_nil(rt: Val, gid: Val) -> Val {
    if (pairp(rt) && (head(rt) == "uv") && (nth(1, rt) == gid)) {
        None
    } else {
        rt
    }
}

/// Unifies each `append` argument against `("g" "list" (elem-uv))`, returning `(nil . dyn)` on element mismatch
/// or heterogeneous list input.
pub fn xa_gtyp_eval_append_loop(xs: Val, elem_uv: Val, dyn_: Val) -> Val {
    if xs.is_none() {
        cons(true, dyn_)
    } else {
        let a0 = head(xs);
        let d0 = xa_gtyp_deref(a0, head(dyn_));
        if (pairp(d0) && (head(d0) == "h")) {
            cons(None, dyn_)
        } else {
            let ur = xa_gtyp_unify_one(a0, vec!["g", "list", vec![elem_uv]], dyn_);
            if al_truthy(&(head(ur))) {
                xa_gtyp_eval_append_loop(tail(xs), elem_uv, tail(ur))
            } else {
                cons(None, dyn_)
            }
        }
    }
}

/// Infers the result type of `(append ...)`, returning `("g" "list" (T))` when homogeneous, `"list"` if
/// unconstrained, or `("h" "list")` when operand element types conflict.
pub fn xa_gtyp_eval_append(arg_vals: Val, dyn_: Val) -> Val {
    if arg_vals.is_none() {
        cons(None, dyn_)
    } else {
        let gid = tail(dyn_);
        let uv = vec!["uv", gid];
        let dyn1 = cons(head(dyn_), (gid + 1));
        let res = xa_gtyp_eval_append_loop(arg_vals, uv, dyn1);
        if head(res).is_none() {
            cons(vec!["h", "list"], dyn_)
        } else {
            let dyn2 = tail(res);
            let rt = xa_gtyp_resolve_eval(uv, head(dyn2), None);
            if (rt.is_none() || (xa_gtyp_own_uv_or_nil(rt, gid)).is_none()) {
                cons("list", dyn2)
            } else {
                cons(vec!["g", "list", vec![rt]], dyn2)
            }
        }
    }
}

pub fn xa_gtyp_non_pair_loop(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let t0 = head(stk);
        let rem = tail(stk);
        if (t0.is_none() || (t0 == "__err__") || (t0 == "nil") || (t0 == "pair") || (t0 == "list")) {
            None
        } else if (pairp(t0) && (head(t0) == "uv")) {
            None
        } else if (pairp(t0) && (head(t0) == "?") && pairp(tail(t0))) {
            xa_gtyp_non_pair_loop(cons(nth(1, t0), rem))
        } else if (pairp(t0) && (head(t0) == "h")) {
            if ((nth(1, t0) == "list") || (nth(1, t0) == "pair")) {
                None
            } else {
                xa_gtyp_non_pair_loop(rem)
            }
        } else if (pairp(t0) && (head(t0) == "g")) {
            if ((nth(1, t0) == "list") || (nth(1, t0) == "pair")) {
                None
            } else {
                xa_gtyp_non_pair_loop(rem)
            }
        } else if (pairp(t0) && (head(t0) == "u")) {
            xa_gtyp_non_pair_loop(cons(nth(1, t0), cons(nth(2, t0), rem)))
        } else if al_truthy(&(xa_gtyp_or_p(t0))) {
            if al_truthy(&(xa_gtyp_non_pair_any_p(nth(1, t0)))) {
                true
            } else {
                xa_gtyp_non_pair_loop(rem)
            }
        } else {
            xa_gtyp_non_pair_loop(rem)
        }
    }
}

/// Tests whether any member of a closed union is statically known not to be a pair or list, so an
/// un-narrowed union never reaches `car` / `cdr`.
pub fn xa_gtyp_non_pair_any_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if al_truthy(&(xa_gtyp_non_pair_p(head(ms)))) {
        true
    } else {
        xa_gtyp_non_pair_any_p(tail(ms))
    }
}

/// Tests whether a dereferenced generic type term is statically known not to be a pair or list.
pub fn xa_gtyp_non_pair_p(t0: Val) -> Val {
    xa_gtyp_non_pair_loop(vec![t0])
}

/// Unwraps outer `("?" ...)` nullable wrappers through `subst`, returning `(inner . was-opt-p)`.
pub fn xa_gtyp_unwrap_opt_loop(t0: Val, subst: Val, optp: Val) -> Val {
    let d = xa_gtyp_deref(t0, subst);
    if (pairp(d) && (head(d) == "?") && pairp(tail(d))) {
        xa_gtyp_unwrap_opt_loop(nth(1, d), subst, true)
    } else {
        cons(d, optp)
    }
}

/// Wraps a `car`/`cdr`/`cadr`/`cddr` element type with `nil` when its pair/list receiver was nullable (`optp`).
pub fn xa_gtyp_opt_res(res: Val, optp: Val, subst: Val) -> Val {
    if al_truthy(&(optp)) {
        xa_gtyp_join_nil_with(xa_gtyp_deref(res, subst), true)
    } else {
        res
    }
}

/// Tail-recursive explicit-stack helper testing whether any branch of a union/type term is statically non-numeric.
pub fn xa_gtyp_non_num_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = head(stk);
        let rem = tail(stk);
        if (t0.is_none() ||
            (t0 == "__err__") ||
            (t0 == "i64") ||
            (t0 == "f64") ||
            (t0 == "int") ||
            (t0 == "num")) {
            xa_gtyp_non_num_loop(rem)
        } else if (pairp(t0) && (head(t0) == "uv")) {
            xa_gtyp_non_num_loop(rem)
        } else if (pairp(t0) && (head(t0) == "u")) {
            xa_gtyp_non_num_loop(cons(nth(1, t0), cons(nth(2, t0), rem)))
        } else if al_truthy(&(xa_gtyp_or_p(t0))) {
            if al_truthy(&(xa_gtyp_non_num_all_p(nth(1, t0)))) {
                true
            } else {
                xa_gtyp_non_num_loop(rem)
            }
        } else {
            true
        }
    }
}

/// Tests whether any member of a closed union is statically known to be non-numeric, so an un-narrowed
/// union never reaches an arithmetic builtin.
pub fn xa_gtyp_non_num_all_p(ms: Val) -> Val {
    if ms.is_none() {
        None
    } else if al_truthy(&(xa_gtyp_non_num_p(head(ms)))) {
        true
    } else {
        xa_gtyp_non_num_all_p(tail(ms))
    }
}

/// Tests whether a dereferenced generic type term is statically known to be non-numeric.
pub fn xa_gtyp_non_num_p(t0: Val) -> Val {
    xa_gtyp_non_num_loop(vec![t0])
}

/// Rejects any known non-numeric argument (including rigid `"tp"` vars) to `+`/`-`/`*`/`/`/`<`/`<=`/`>`/`>=`.
pub fn xa_gtyp_chk_num_args(hn: Val, args: Val, state: Val, dyn_: Val) -> Val {
    if args.is_none() {
        dyn_
    } else {
        let t0 = xa_gtyp_deref(head(args), head(dyn_));
        if al_truthy(&(xa_gtyp_non_num_p(t0))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected numeric, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))))));
        } else {
            xa_gtyp_chk_num_args(hn, tail(args), state, dyn_)
        }
    }
}

/// Least upper bound of two numeric scalar result types; `i64` and `f64` keep their legacy `f64` join (f64
/// wins on `+`/`-`/`*`/`/`), while any `int`/`num` operand mixed with `f64` widens to the exact-or-float `num`.
pub fn xa_gtyp_num_res_join(a: Val, b: Val) -> Val {
    if (a == b) {
        a
    } else if al_truthy(&(xa_gtyp_num_widen_ok_p(a, b))) {
        b
    } else if al_truthy(&(xa_gtyp_num_widen_ok_p(b, a))) {
        a
    } else if (((a == "i64") && (b == "f64")) || ((a == "f64") && (b == "i64"))) {
        "f64"
    } else {
        "num"
    }
}

/// Infers the numeric result type by folding `xa-gtyp-num-res-join` over the argument types, starting from the
/// carried accumulator (`"i64"` for an empty argument list); any non-numeric argument makes the result gradual.
pub fn xa_gtyp_num_res_type(args: Val, subst: Val, acc: Val) -> Val {
    if args.is_none() {
        acc
    } else {
        let t0 = xa_gtyp_deref(head(args), subst);
        if al_truthy(&(xa_gtyp_num_base_p(t0))) {
            xa_gtyp_num_res_type(tail(args), subst, xa_gtyp_num_res_join(acc, t0))
        } else {
            None
        }
    }
}

/// Identifies stdlib helpers with built-in polymorphic signatures, avoiding unrelated name comparisons.
pub fn xa_gtyp_std_poly_p(hn: Val) -> Val {
    if (hn.len() < 5) {
        None
    } else {
        match al_at(hn, 0) {
            112 => {
                xa_str_in(hn, "pvec-empty", "pvecp", "pvec-len", "pvec-ref", "pvec-set", "pvec-push", "pvec-get-or")
            }
            109 => {
                (hn == "map-get-or")
            }
            103 => {
                (hn == "get-or")
            }
            118 => {
                (hn == "vec-get-or")
            }
            108 => {
                (hn == "list-head-or")
            }
            116 => {
                (hn == "try-parse-lisp")
            }
            _ => {
                None
            }
        }
    }
}

/// Helper for `*-get-or` / `list-head-or`: checks whether container `t0` had a concrete element type (or was an
/// empty literal `nil` / fresh-uv container) vs a gradual `any`/bare/container-of-`any` whose return stays `any`.
pub fn xa_gtyp_getor_elem_any_p(t0: Val, uv: Val, subst0: Val, subst1: Val) -> Val {
    let d1 = xa_gtyp_deref(uv, subst1);
    (
        pairp(d1) &&
        (
            (head(d1) == "uv") &&
            (
                (nth(1, d1) == nth(1, uv)) &&
                (
                    (!(t0 == "nil")) &&
                    (!(pairp(t0) &&
                        (head(t0) == "g") &&
                        pairp(nth(2, t0)) &&
                        al_truthy(&({
                            let e0 = xa_gtyp_deref(head(nth(2, t0)), subst0);
                            (pairp(e0) && (head(e0) == "uv"))
                        }))))
                )
            )
        )
    )
}

/// Checks the fallback argument of `*-get-or` / `list-head-or` against container element type `ev`:
/// a `nil` fallback yields nullable `(? ev)` (via `xa-gtyp-join-nil-with`), while any other fallback
/// must unify with `ev` (preserving type-mismatch diagnostics), and the result keeps `ev` with its bottom slots
/// filled from the fallback (`xa-gtyp-bot-keep`), which the call returns when the element is missing.
pub fn xa_gtyp_chk_getor_def(hn: Val, tdef: Val, ev: Val, own_gid: Val, state: Val, dyn_: Val) -> Val {
    let ddef = xa_gtyp_deref(tdef, head(dyn_));
    let dev = (if ev.is_none() { None } else { xa_gtyp_deref(ev, head(dyn_)) });
    if ((ddef == "nil") && (!dev.is_none()) && (!(pairp(dev) && (head(dev) == "uv")))) {
        cons(xa_gtyp_join_nil_with(xa_gtyp_resolve_eval(dev, head(dyn_), None), true), dyn_)
    } else {
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![tdef], vec![xa_gtyp_bot_exp(tdef, ev, head(dyn_))], state, dyn_);
        let rt = (if ev.is_none() { None } else { xa_gtyp_bot_keep(tdef, ev, head(dyn2)) });
        cons((if own_gid.is_none() { rt } else { xa_gtyp_own_uv_or_nil(rt, own_gid) }), dyn2)
    }
}

/// Types an in-bounds constant-index tuple `vec-get-or` as the exact slot type `tk`: the exact-length tuple guard means
/// the default is never returned, but a non-`nil` default must still be compatible with `tk` (else a type error).
pub fn xa_gtyp_tuple_getor_slot(hn: Val, tdef: Val, tk: Val, state: Val, dyn_: Val) -> Val {
    if (xa_gtyp_deref(tdef, head(dyn_)) == "nil") {
        cons(xa_gtyp_resolve_eval(tk, head(dyn_), None), dyn_)
    } else {
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, vec![tdef], vec![tk], state, dyn_);
        cons(xa_gtyp_resolve_eval(tk, head(dyn2), None), dyn2)
    }
}

/// Polymorphic type inference and checking for embedded stdlib container helpers (`pvec-*`, `*-get-or`,
/// `list-head-or`, `try-parse-lisp`) when not shadowed by user code.
pub fn xa_gtyp_eval_std_poly(hn: Val, argc: Val, args_orig: Val, arg_vals: Val, state: Val, dyn_: Val) -> Val {
    if ((hn == "pvec-empty") && (argc == 0)) {
        let gid = tail(dyn_);
        cons(vec!["g", "pvec", vec![vec!["uv", gid]]], cons(head(dyn_), (gid + 1)))
    } else if ((hn == "pvecp") && (argc == 1)) {
        cons("bool", dyn_)
    } else if ((hn == "pvec-len") && (argc == 1)) {
        let gid = tail(dyn_);
        let uv = vec!["uv", gid];
        let __th_1 = cons(head(dyn_), (gid + 1));
        let __th_2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![vec!["g", "pvec", vec![uv]]], state, __th_1);
        cons("i64", __th_2)
    } else if ((hn == "pvec-push") && (argc == 2)) {
        let gid = tail(dyn_);
        let uv = vec!["uv", gid];
        let pexp = vec!["g", "pvec", vec![uv]];
        let dyn1 = cons(head(dyn_), (gid + 1));
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![pexp, uv], state, dyn1);
        cons(xa_gtyp_resolve_eval(pexp, head(dyn2), None), dyn2)
    } else if ((hn == "pvec-ref") && (argc == 2)) {
        let gid = tail(dyn_);
        let uv = vec!["uv", gid];
        let pexp = vec!["g", "pvec", vec![uv]];
        let dyn1 = cons(head(dyn_), (gid + 1));
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![pexp, "i64"], state, dyn1);
        let rt = xa_gtyp_resolve_eval(uv, head(dyn2), None);
        cons(xa_gtyp_own_uv_or_nil(rt, gid), dyn2)
    } else if ((hn == "pvec-set") && (argc == 3)) {
        let gid = tail(dyn_);
        let uv = vec!["uv", gid];
        let pexp = vec!["g", "pvec", vec![uv]];
        let dyn1 = cons(head(dyn_), (gid + 1));
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![pexp, "i64", uv], state, dyn1);
        cons(xa_gtyp_resolve_eval(pexp, head(dyn2), None), dyn2)
    } else if (((hn == "map-get-or") || (hn == "get-or")) && (argc == 3)) {
        let tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (pairp(tm) &&
            ((head(tm) == "m") || (head(tm) == "g")) &&
            (nth(1, tm) == "map") &&
            (xa_list_len(nth(2, tm)) == 2)) {
            let mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn_));
            let mv0 = xa_gtyp_deref(nth(1, nth(2, tm)), head(dyn_));
            let ek = (if (mk0 == "__het__") { None } else { mk0 });
            let ev = (if (mv0 == "__het__") { None } else { mv0 });
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec![ek], state, dyn_);
            xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), ev, None, state, dyn1)
        } else {
            let gid = tail(dyn_);
            let uk = vec!["uv", gid];
            let uv = vec!["uv", (gid + 1)];
            let mexp = vec!["g", "map", vec![uk, uv]];
            let dyn1 = cons(head(dyn_), (gid + 2));
            let dyn1a = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals), nth(1, arg_vals)], vec![mexp, uk], state, dyn1);
            if al_truthy(&(xa_gtyp_getor_elem_any_p(tm, uv, head(dyn_), head(dyn1a)))) {
                cons(None, dyn1a)
            } else {
                xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), uv, (gid + 1), state, dyn1a)
            }
        }
    } else if ((hn == "vec-get-or") && (argc == 3)) {
        let t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "tuple")) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            let ts = nth(2, t0);
            let n = xa_list_len(ts);
            let idx = nth(1, args_orig);
            let tdef = nth(2, arg_vals);
            if (numberp(idx) && (!f64p(idx))) {
                let ridx = (if (idx < 0) { (n + idx) } else { idx });
                if ((ridx < 0) || (ridx >= n)) {
                    cons(xa_gtyp_resolve_eval(tdef, head(dyn1), None), dyn1)
                } else {
                    xa_gtyp_tuple_getor_slot(hn, tdef, nth(ridx, ts), state, dyn1)
                }
            } else {
                cons(None, dyn1)
            }
        } else {
            let gid = tail(dyn_);
            let uv = vec!["uv", gid];
            let vexp = vec!["g", "vec", vec![uv]];
            let dyn1 = cons(head(dyn_), (gid + 1));
            let dyn1a = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals), nth(1, arg_vals)], vec![vexp, "i64"], state, dyn1);
            if al_truthy(&(xa_gtyp_getor_elem_any_p(t0, uv, head(dyn_), head(dyn1a)))) {
                cons(None, dyn1a)
            } else {
                xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), uv, gid, state, dyn1a)
            }
        }
    } else if ((hn == "pvec-get-or") && (argc == 3)) {
        let t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        let gid = tail(dyn_);
        let uv = vec!["uv", gid];
        let pexp = vec!["g", "pvec", vec![uv]];
        let dyn1 = cons(head(dyn_), (gid + 1));
        let dyn1a = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals), nth(1, arg_vals)], vec![pexp, "i64"], state, dyn1);
        if al_truthy(&(xa_gtyp_getor_elem_any_p(t0, uv, head(dyn_), head(dyn1a)))) {
            cons(None, dyn1a)
        } else {
            xa_gtyp_chk_getor_def(hn, nth(2, arg_vals), uv, gid, state, dyn1a)
        }
    } else if ((hn == "list-head-or") && (argc == 2)) {
        let t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "pair") && (xa_list_len(nth(2, t0)) == 2)) {
            xa_gtyp_chk_getor_def(hn, nth(1, arg_vals), nth(0, nth(2, t0)), None, state, dyn_)
        } else {
            let gid = tail(dyn_);
            let uv = vec!["uv", gid];
            let lexp = vec!["g", "list", vec![uv]];
            let dyn1 = cons(head(dyn_), (gid + 1));
            let dyn1a = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals)], vec![lexp], state, dyn1);
            if al_truthy(&(xa_gtyp_getor_elem_any_p(t0, uv, head(dyn_), head(dyn1a)))) {
                cons(None, dyn1a)
            } else {
                xa_gtyp_chk_getor_def(hn, nth(1, arg_vals), uv, gid, state, dyn1a)
            }
        }
    } else if ((hn == "try-parse-lisp") && (argc == 1)) {
        let dyn1 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec!["str"], state, dyn_);
        cons("vec", dyn1)
    } else {
        cons(None, dyn_)
    }
}

/// Tests whether an AST expression is a literal empty list (`nil`, `'()`, or `(list)`).
pub fn xa_gtyp_lit_nil_p(e: Val) -> Val {
    (
        e.is_none() ||
        (
            (pairp(e) && ((head(e) == sym("quote")) && (pairp(tail(e)) && (nth(1, e)).is_none()))) ||
            (pairp(e) && ((head(e) == sym("list")) && tail(e).is_none()))
        )
    )
}

/// Tests whether every member of a closed union is a pid (bare or typed), so `send` / `monitor` accept it.
pub fn xa_gtyp_all_pid_p(ms: Val) -> Val {
    if ms.is_none() {
        true
    } else if ((head(ms) == "pid") ||
        (pairp(head(ms)) && (head(head(ms)) == "g") && (nth(1, head(ms)) == "pid"))) {
        xa_gtyp_all_pid_p(tail(ms))
    } else {
        None
    }
}

/// Checks a sent message against the message type of every typed pid member of a union target.
pub fn xa_gtyp_send_or_msg(ms: Val, msg: Val, state: Val, dyn_: Val) -> Val {
    if ms.is_none() {
        dyn_
    } else if (pairp(head(ms)) &&
        (head(head(ms)) == "g") &&
        (nth(1, head(ms)) == "pid") &&
        (xa_list_len(nth(2, head(ms))) == 1)) {
        xa_gtyp_send_or_msg(tail(ms), msg, state, xa_gtyp_chk_arg_pairs("send", vec![msg], vec![head(nth(2, head(ms)))], state, dyn_))
    } else {
        xa_gtyp_send_or_msg(tail(ms), msg, state, dyn_)
    }
}

/// Polymorphic type inference and checking for built-in length, list, pair, and map primitives (`vec-len`, `len`,
/// `list`, `cons`, `car`/`cdr`/`cadr`/`cddr`, `nth`/`elt`, `reverse`, `append`, `make-map`/`map-*`); returns `nil` if unhandled.
pub fn xa_gtyp_eval_bi_poly(hn: Val, argc: Val, args_orig: Val, arg_vals: Val, state: Val, dyn_: Val) -> Val {
    if ((hn == "vec-len") && (argc == 1)) {
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if (pairp(t0) && (head(t0) == "?")) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-len expected non-nullable vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else if al_truthy(&(xa_gtyp_is_pvec_type_p(t0))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-len expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else if (al_truthy(&(xa_gtyp_no_len_p(t0))) ||
            (al_truthy(&(xa_gtyp_or_p(t0))) && al_truthy(&(xa_gtyp_or_non_vec_p(nth(1, t0)))))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-len expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else if (al_truthy(&(xa_gtyp_vec_tp_p(t0))) ||
            (t0 == "__err__") ||
            (pairp(t0) &&
                (head(t0) == "g") &&
                (!(al_truthy(&(xa_str_in(nth(1, t0), "list", "pair", "map", "pvec", "future", "pid"))))))) {
            cons("i64", dyn_)
        } else if (pairp(t0) && (head(t0) == "tp")) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec!["vec"], state, dyn_);
            cons("i64", dyn1)
        } else if (al_truthy(&(xa_gtyp_nonvec_known_p(t0))) && al_truthy(&(xa_gtyp_gen_ctx_p(state)))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to vec-len expected vec, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else {
            cons("i64", dyn_)
        }
    } else if ((hn == "len") && (argc == 1)) {
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if (al_truthy(&(xa_gtyp_no_len_p(t0))) ||
            (al_truthy(&(xa_gtyp_or_p(t0))) && al_truthy(&(xa_gtyp_or_non_len_p(nth(1, t0))))) ||
            (al_truthy(&(xa_gtyp_nolen_known_p(t0))) && al_truthy(&(xa_gtyp_gen_ctx_p(state))))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to len expected str, vec, map, slice, or list, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else {
            cons("i64", dyn_)
        }
    } else if ((hn == "force") && (argc == 1)) {
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if (t0.is_none() || (t0 == "__err__") || (t0 == "future")) {
            cons(None, dyn_)
        } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "future") && (xa_list_len(nth(2, t0)) == 1)) {
            cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn_), None), dyn_)
        } else if (pairp(t0) && (head(t0) == "uv")) {
            let gid = tail(dyn_);
            let uv = vec!["uv", gid];
            let dyn1 = cons(head(dyn_), (gid + 1));
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![vec!["g", "future", vec![uv]]], state, dyn1);
            cons(xa_gtyp_resolve_eval(uv, head(dyn2), None), dyn2)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to force expected future, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        }
    } else if ((hn == "send") && (argc == 2)) {
        let t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (t0.is_none() || (t0 == "__err__") || (t0 == "pid")) {
            cons(None, dyn_)
        } else if (pairp(t0) && (head(t0) == "uv")) {
            let gid = tail(dyn_);
            let uv = vec!["uv", gid];
            let __th_1 = cons(head(dyn_), (gid + 1));
            let __th_2 = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals)], vec![vec!["g", "pid", vec![uv]]], state, __th_1);
            let __th_3 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec![uv], state, __th_2);
            cons(None, __th_3)
        } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "pid") && (xa_list_len(nth(2, t0)) == 1)) {
            cons(None, xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec![head(nth(2, t0))], state, dyn_))
        } else if (al_truthy(&(xa_gtyp_or_p(t0))) && al_truthy(&(xa_gtyp_all_pid_p(nth(1, t0))))) {
            cons(None, xa_gtyp_send_or_msg(nth(1, t0), nth(1, arg_vals), state, dyn_))
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to send expected pid, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        }
    } else if ((hn == "monitor") && (argc == 1)) {
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if (t0.is_none() || (t0 == "__err__") || (t0 == "pid")) {
            cons(None, dyn_)
        } else if (pairp(t0) && (head(t0) == "uv")) {
            cons(None, dyn_)
        } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "pid")) {
            cons(None, dyn_)
        } else if (al_truthy(&(xa_gtyp_or_p(t0))) && al_truthy(&(xa_gtyp_all_pid_p(nth(1, t0))))) {
            cons(None, dyn_)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to monitor expected pid, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        }
    } else if (hn == "list") {
        if arg_vals.is_none() {
            cons("nil", dyn_)
        } else {
            let jr = xa_gtyp_join_list(arg_vals, dyn_);
            let jt = head(jr);
            let dyn1 = tail(jr);
            if (jt == "__het__") {
                cons(xa_gtyp_mk_het_list(arg_vals, head(dyn1)), dyn1)
            } else if (jt == "__err__") {
                let gid = tail(dyn1);
                cons(vec!["g", "list", vec![vec!["uv", gid]]], cons(head(dyn1), (gid + 1)))
            } else if jt.is_none() {
                cons("list", dyn1)
            } else {
                cons(vec!["g", "list", vec![jt]], dyn1)
            }
        }
    } else if ((hn == "cons") && (argc == 2)) {
        let ta0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        let ta = xa_gtyp_strip_vec_tp(ta0);
        let tb = xa_gtyp_deref(nth(1, arg_vals), head(dyn_));
        if (al_truthy(&(xa_gtyp_lit_nil_p(nth(1, args_orig)))) || (tb == "nil")) {
            if (ta.is_none() || (ta == "__err__")) {
                cons("pair", dyn_)
            } else {
                cons(vec!["g", "pair", vec![ta, "nil"]], dyn_)
            }
        } else if (pairp(tb) && (head(tb) == "g") && (nth(1, tb) == "list") && (xa_list_len(nth(2, tb)) == 1)) {
            let ur = xa_gtyp_compat_one(ta0, xa_gtyp_bot_exp(ta, head(nth(2, tb)), head(dyn_)), dyn_);
            if al_truthy(&(head(ur))) {
                let dyn1 = tail(ur);
                let rt = xa_gtyp_resolve_eval(tb, head(dyn1), None);
                cons(
                    if al_truthy(&(xa_gtyp_lit_bot_p(rt))) {
                        vec!["g", "list", vec![xa_gtyp_bot_keep(ta, head(nth(2, rt)), head(dyn1))]]
                    } else {
                        rt
                    },
                    dyn1
                )
            } else {
                cons(vec!["g", "pair", vec![ta, tb]], dyn_)
            }
        } else {
            cons(vec!["g", "pair", vec![ta, tb]], dyn_)
        }
    } else if ((hn == "car") && (argc == 1)) {
        let subst = head(dyn_);
        let t0 = xa_gtyp_deref(head(arg_vals), subst);
        let uw = xa_gtyp_unwrap_opt_loop(t0, subst, None);
        let base = head(uw);
        let optp = tail(uw);
        if (base == "nil") {
            cons("nil", dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "pair") &&
            (xa_list_len(nth(2, base)) == 2)) {
            cons(xa_gtyp_opt_res(nth(0, nth(2, base)), optp, subst), dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "list") &&
            (xa_list_len(nth(2, base)) == 1)) {
            cons(xa_gtyp_opt_res(nth(0, nth(2, base)), optp, subst), dyn_)
        } else if (al_truthy(&(xa_gtyp_non_pair_p(base))) &&
            ((!(xa_sb_has_p(" ?has_gen", state[3])).is_none()) ||
                (!(xa_sb_get_val(state[0], state[2])).is_none()) ||
                (!(xa_sb_get_val(concat(" ?gfn:", state[0]), state[3])).is_none()))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to car expected pair/list, got ", xa_gtyp_fmt_eval(t0, subst, None)))));
        } else {
            cons(None, dyn_)
        }
    } else if ((hn == "cdr") && (argc == 1)) {
        let subst = head(dyn_);
        let t0 = xa_gtyp_deref(head(arg_vals), subst);
        let uw = xa_gtyp_unwrap_opt_loop(t0, subst, None);
        let base = head(uw);
        let optp = tail(uw);
        if (base == "nil") {
            cons("nil", dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "pair") &&
            (xa_list_len(nth(2, base)) == 2)) {
            cons(xa_gtyp_opt_res(nth(1, nth(2, base)), optp, subst), dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "list") &&
            (xa_list_len(nth(2, base)) == 1)) {
            cons(xa_gtyp_opt_res(base, optp, subst), dyn_)
        } else if (al_truthy(&(xa_gtyp_non_pair_p(base))) &&
            ((!(xa_sb_has_p(" ?has_gen", state[3])).is_none()) ||
                (!(xa_sb_get_val(state[0], state[2])).is_none()) ||
                (!(xa_sb_get_val(concat(" ?gfn:", state[0]), state[3])).is_none()))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to cdr expected pair/list, got ", xa_gtyp_fmt_eval(t0, subst, None)))));
        } else {
            cons(None, dyn_)
        }
    } else if ((hn == "cadr") && (argc == 1)) {
        let subst = head(dyn_);
        let t0 = xa_gtyp_deref(head(arg_vals), subst);
        let uw = xa_gtyp_unwrap_opt_loop(t0, subst, None);
        let base = head(uw);
        let optp = tail(uw);
        if (base == "nil") {
            cons("nil", dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "list") &&
            (xa_list_len(nth(2, base)) == 1)) {
            cons(xa_gtyp_opt_res(nth(0, nth(2, base)), optp, subst), dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "pair") &&
            (xa_list_len(nth(2, base)) == 2)) {
            let bw = xa_gtyp_unwrap_opt_loop(nth(1, nth(2, base)), subst, optp);
            let tb = head(bw);
            let opt2 = tail(bw);
            if (tb == "nil") {
                cons("nil", dyn_)
            } else if (pairp(tb) && (head(tb) == "g") && (nth(1, tb) == "pair") && (xa_list_len(nth(2, tb)) == 2)) {
                cons(xa_gtyp_opt_res(nth(0, nth(2, tb)), opt2, subst), dyn_)
            } else if (pairp(tb) && (head(tb) == "g") && (nth(1, tb) == "list") && (xa_list_len(nth(2, tb)) == 1)) {
                cons(xa_gtyp_opt_res(nth(0, nth(2, tb)), opt2, subst), dyn_)
            } else if (al_truthy(&(xa_gtyp_non_pair_p(tb))) &&
                ((!(xa_sb_has_p(" ?has_gen", state[3])).is_none()) ||
                    (!(xa_sb_get_val(state[0], state[2])).is_none()) ||
                    (!(xa_sb_get_val(concat(" ?gfn:", state[0]), state[3])).is_none()))) {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to cadr expected pair/list, got ", xa_gtyp_fmt_eval(t0, subst, None)))));
            } else {
                cons(None, dyn_)
            }
        } else if (al_truthy(&(xa_gtyp_non_pair_p(base))) &&
            ((!(xa_sb_has_p(" ?has_gen", state[3])).is_none()) ||
                (!(xa_sb_get_val(state[0], state[2])).is_none()) ||
                (!(xa_sb_get_val(concat(" ?gfn:", state[0]), state[3])).is_none()))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to cadr expected pair/list, got ", xa_gtyp_fmt_eval(t0, subst, None)))));
        } else {
            cons(None, dyn_)
        }
    } else if ((hn == "cddr") && (argc == 1)) {
        let subst = head(dyn_);
        let t0 = xa_gtyp_deref(head(arg_vals), subst);
        let uw = xa_gtyp_unwrap_opt_loop(t0, subst, None);
        let base = head(uw);
        let optp = tail(uw);
        if (base == "nil") {
            cons("nil", dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "list") &&
            (xa_list_len(nth(2, base)) == 1)) {
            cons(xa_gtyp_opt_res(base, optp, subst), dyn_)
        } else if (pairp(base) &&
            (head(base) == "g") &&
            (nth(1, base) == "pair") &&
            (xa_list_len(nth(2, base)) == 2)) {
            let bw = xa_gtyp_unwrap_opt_loop(nth(1, nth(2, base)), subst, optp);
            let tb = head(bw);
            let opt2 = tail(bw);
            if (tb == "nil") {
                cons("nil", dyn_)
            } else if (pairp(tb) && (head(tb) == "g") && (nth(1, tb) == "pair") && (xa_list_len(nth(2, tb)) == 2)) {
                cons(xa_gtyp_opt_res(nth(1, nth(2, tb)), opt2, subst), dyn_)
            } else if (pairp(tb) && (head(tb) == "g") && (nth(1, tb) == "list") && (xa_list_len(nth(2, tb)) == 1)) {
                cons(xa_gtyp_opt_res(tb, opt2, subst), dyn_)
            } else if (al_truthy(&(xa_gtyp_non_pair_p(tb))) &&
                ((!(xa_sb_has_p(" ?has_gen", state[3])).is_none()) ||
                    (!(xa_sb_get_val(state[0], state[2])).is_none()) ||
                    (!(xa_sb_get_val(concat(" ?gfn:", state[0]), state[3])).is_none()))) {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to cddr expected pair/list, got ", xa_gtyp_fmt_eval(t0, subst, None)))));
            } else {
                cons(None, dyn_)
            }
        } else if (al_truthy(&(xa_gtyp_non_pair_p(base))) &&
            ((!(xa_sb_has_p(" ?has_gen", state[3])).is_none()) ||
                (!(xa_sb_get_val(state[0], state[2])).is_none()) ||
                (!(xa_sb_get_val(concat(" ?gfn:", state[0]), state[3])).is_none()))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to cddr expected pair/list, got ", xa_gtyp_fmt_eval(t0, subst, None)))));
        } else {
            cons(None, dyn_)
        }
    } else if ((hn == "nth") && (argc == 2)) {
        let t1 = xa_gtyp_deref(nth(1, arg_vals), head(dyn_));
        if (pairp(t1) && (head(t1) == "g") && (nth(1, t1) == "list") && (xa_list_len(nth(2, t1)) == 1)) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals)], vec!["i64"], state, dyn_);
            cons(xa_gtyp_resolve_eval(head(nth(2, t1)), head(dyn1), None), dyn1)
        } else if (pairp(t1) && (head(t1) == "g") && (nth(1, t1) == "pair") && (xa_list_len(nth(2, t1)) == 2)) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals)], vec!["i64"], state, dyn_);
            let idx = head(args_orig);
            let ta = nth(0, nth(2, t1));
            let tb = xa_gtyp_deref(nth(1, nth(2, t1)), head(dyn1));
            if (idx == 0) {
                cons(xa_gtyp_resolve_eval(ta, head(dyn1), None), dyn1)
            } else if (numberp(idx) && (!f64p(idx)) && (idx > 0)) {
                if (pairp(tb) && (head(tb) == "g") && (nth(1, tb) == "list") && (xa_list_len(nth(2, tb)) == 1)) {
                    cons(xa_gtyp_resolve_eval(head(nth(2, tb)), head(dyn1), None), dyn1)
                } else if ((idx == 1) &&
                    pairp(tb) &&
                    (head(tb) == "g") &&
                    (nth(1, tb) == "pair") &&
                    (xa_list_len(nth(2, tb)) == 2)) {
                    cons(xa_gtyp_resolve_eval(nth(0, nth(2, tb)), head(dyn1), None), dyn1)
                } else {
                    cons(None, dyn1)
                }
            } else {
                cons(None, dyn1)
            }
        } else if (t1 == "nil") {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals)], vec!["i64"], state, dyn_);
            cons("nil", dyn1)
        } else if (pairp(t1) && (head(t1) == "h") && (nth(1, t1) == "list")) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(0, arg_vals)], vec!["i64"], state, dyn_);
            cons(None, dyn1)
        } else {
            let gid = tail(dyn_);
            let uv = vec!["uv", gid];
            let dyn1 = cons(head(dyn_), (gid + 1));
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec!["i64", vec!["g", "list", vec![uv]]], state, dyn1);
            let rt = xa_gtyp_resolve_eval(uv, head(dyn2), None);
            cons(xa_gtyp_own_uv_or_nil(rt, gid), dyn2)
        }
    } else if ((hn == "elt") && (argc == 2)) {
        let t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (pairp(t0) &&
            (head(t0) == "g") &&
            (xa_list_len(nth(2, t0)) == 1) &&
            ((nth(1, t0) == "list") || (nth(1, t0) == "vec"))) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            cons(xa_gtyp_resolve_eval(head(nth(2, t0)), head(dyn1), None), dyn1)
        } else if (pairp(t0) && (head(t0) == "h") && ((nth(1, t0) == "list") || (nth(1, t0) == "vec"))) {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            cons(None, dyn1)
        } else if (t0 == "str") {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            cons("str", dyn1)
        } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "tuple")) {
            xa_gtyp_eval_vecref("at", args_orig, arg_vals, cons(None, None), state, dyn_)
        } else if (pairp(t0) && (head(t0) == "?")) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to elt expected non-nullable sequence, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else if (al_truthy(&(xa_gtyp_is_pvec_type_p(t0))) ||
            (t0 == "map") ||
            (al_truthy(&(xa_gtyp_scalar_str_p(t0))) && (!(t0 == "str")) && (!(t0 == "nil"))) ||
            (pairp(t0) && (head(t0) == "fn")) ||
            (pairp(t0) && (head(t0) == "tp") && (!al_truthy(&(xa_gtyp_vec_tp_p(t0))))) ||
            (pairp(t0) &&
                ((head(t0) == "g") || (head(t0) == "m")) &&
                ((nth(1, t0) == "map") || (nth(1, t0) == "future")))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to elt expected sequence, got ", xa_gtyp_fmt_eval(t0, head(dyn_), None)))));
        } else {
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec!["i64"], state, dyn_);
            cons(None, dyn1)
        }
    } else if ((hn == "reverse") && (argc == 1)) {
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "list") && (xa_list_len(nth(2, t0)) == 1)) {
            cons(t0, dyn_)
        } else if (pairp(t0) && (head(t0) == "h") && (nth(1, t0) == "list")) {
            cons(t0, dyn_)
        } else {
            cons(None, dyn_)
        }
    } else if (hn == "append") {
        xa_gtyp_eval_append(arg_vals, dyn_)
    } else if (((hn == "make-map") || (hn == "map")) && (argc == 0)) {
        let gid = tail(dyn_);
        cons(vec!["m", "map", vec![vec!["uv", gid], vec!["uv", (gid + 1)]]], cons(head(dyn_), (gid + 2)))
    } else if ((hn == "map-put") && (argc == 3)) {
        let tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (tm.is_none() || (tm == "map")) {
            cons("map", dyn_)
        } else if (pairp(tm) && (head(tm) == "m") && (nth(1, tm) == "map") && (xa_list_len(nth(2, tm)) == 2)) {
            xa_gtyp_put_inferred_map(nth(2, tm), nth(1, arg_vals), nth(2, arg_vals), dyn_)
        } else {
            let gid = tail(dyn_);
            let uk = vec!["uv", gid];
            let uv = vec!["uv", (gid + 1)];
            let mexp = vec!["g", "map", vec![uk, uv]];
            let dyn1 = cons(head(dyn_), (gid + 2));
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![mexp, uk, uv], state, dyn1);
            cons(xa_gtyp_resolve_eval(mexp, head(dyn2), None), dyn2)
        }
    } else if (((hn == "map-get") || (hn == "get")) && (argc == 2)) {
        let tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (pairp(tm) && (head(tm) == "m") && (nth(1, tm) == "map") && (xa_list_len(nth(2, tm)) == 2)) {
            let mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn_));
            let ek = (if (mk0 == "__het__") { None } else { mk0 });
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, tail(arg_vals), vec![ek], state, dyn_);
            cons(xa_gtyp_get_claim_val(nth(1, nth(2, tm)), head(dyn1)), dyn1)
        } else {
            let gid = tail(dyn_);
            let uk = vec!["uv", gid];
            let uv = vec!["uv", (gid + 1)];
            let mexp = vec!["g", "map", vec![uk, uv]];
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![mexp, uk], state, cons(head(dyn_), (gid + 2)));
            cons(xa_gtyp_get_claim_val(uv, head(dyn1)), dyn1)
        }
    } else if (((hn == "map-has") || (hn == "has")) && (argc == 2)) {
        let tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (pairp(tm) && (head(tm) == "m") && (nth(1, tm) == "map") && (xa_list_len(nth(2, tm)) == 2)) {
            let mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn_));
            let ek = (if (mk0 == "__het__") { None } else { mk0 });
            cons("bool", xa_gtyp_chk_arg_pairs(hn, tail(arg_vals), vec![ek], state, dyn_))
        } else {
            let gid = tail(dyn_);
            let uk = vec!["uv", gid];
            let uv = vec!["uv", (gid + 1)];
            let mexp = vec!["g", "map", vec![uk, uv]];
            let __th_1 = cons(head(dyn_), (gid + 2));
            let __th_2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![mexp, uk], state, __th_1);
            cons("bool", __th_2)
        }
    } else if (((hn == "map-del") || (hn == "del")) && (argc == 2)) {
        let tm = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        if (tm.is_none() || (tm == "map")) {
            cons("map", dyn_)
        } else if (pairp(tm) && (head(tm) == "m") && (nth(1, tm) == "map") && (xa_list_len(nth(2, tm)) == 2)) {
            let mk0 = xa_gtyp_deref(nth(0, nth(2, tm)), head(dyn_));
            let ek = (if (mk0 == "__het__") { None } else { mk0 });
            let dyn1 = xa_gtyp_chk_arg_pairs(hn, tail(arg_vals), vec![ek], state, dyn_);
            cons(xa_gtyp_resolve_eval(tm, head(dyn1), None), dyn1)
        } else {
            let gid = tail(dyn_);
            let uk = vec!["uv", gid];
            let uv = vec!["uv", (gid + 1)];
            let mexp = vec!["g", "map", vec![uk, uv]];
            let dyn1 = cons(head(dyn_), (gid + 2));
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![mexp, uk], state, dyn1);
            cons(xa_gtyp_resolve_eval(mexp, head(dyn2), None), dyn2)
        }
    } else if ((hn == "map-keys") && (argc == 1)) {
        let gid = tail(dyn_);
        let uk = vec!["uv", gid];
        let uv = vec!["uv", (gid + 1)];
        let mexp = vec!["g", "map", vec![uk, uv]];
        let dyn1 = cons(head(dyn_), (gid + 2));
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![mexp], state, dyn1);
        let rk = xa_gtyp_resolve_eval(uk, head(dyn2), None);
        if ((xa_gtyp_own_uv_or_nil(rk, gid)).is_none() || (rk == "__het__")) {
            cons("list", dyn2)
        } else {
            cons(vec!["g", "list", vec![rk]], dyn2)
        }
    } else if ((hn == "map-merge") && (argc == 2)) {
        let t0 = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
        let t1 = xa_gtyp_deref(nth(1, arg_vals), head(dyn_));
        if (t0.is_none() ||
            (t0 == "__err__") ||
            (t0 == "map") ||
            t1.is_none() ||
            (t1 == "__err__") ||
            (t1 == "map")) {
            let gid = tail(dyn_);
            let m0 = vec!["g", "map", vec![vec!["uv", gid], vec!["uv", (gid + 1)]]];
            let m1 = vec!["g", "map", vec![vec!["uv", (gid + 2)], vec!["uv", (gid + 3)]]];
            let __th_1 = cons(head(dyn_), (gid + 4));
            let __th_2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![m0, m1], state, __th_1);
            cons("map", __th_2)
        } else if (pairp(t0) &&
            (head(t0) == "m") &&
            (nth(1, t0) == "map") &&
            pairp(t1) &&
            (head(t1) == "m") &&
            (nth(1, t1) == "map")) {
            let a0 = nth(2, t0);
            let a1 = nth(2, t1);
            let jk = xa_gtyp_join2_strict(nth(0, a0), nth(0, a1), dyn_, true);
            let nk = (if head(jk).is_none() { "__het__" } else { head(jk) });
            let dyn1 = tail(jk);
            let jv = xa_gtyp_join2_strict(nth(1, a0), nth(1, a1), dyn1, true);
            let nv = (if head(jv).is_none() { "__het__" } else { head(jv) });
            let dyn2 = tail(jv);
            cons(xa_gtyp_resolve_eval(vec!["m", "map", vec![nk, nv]], head(dyn2), None), dyn2)
        } else {
            let gid = tail(dyn_);
            let uk = vec!["uv", gid];
            let uv = vec!["uv", (gid + 1)];
            let mexp = vec!["g", "map", vec![uk, uv]];
            let dyn1 = cons(head(dyn_), (gid + 2));
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![mexp, mexp], state, dyn1);
            cons(xa_gtyp_resolve_eval(mexp, head(dyn2), None), dyn2)
        }
    } else if ((hn == "map-from-pairs") && (argc == 1)) {
        let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
        if (t0.is_none() ||
            (t0 == "__err__") ||
            (t0 == "list") ||
            (pairp(t0) && (head(t0) == "h") && (nth(1, t0) == "list"))) {
            cons("map", dyn_)
        } else {
            let gid = tail(dyn_);
            let uk = vec!["uv", gid];
            let uv = vec!["uv", (gid + 1)];
            let pexp = vec!["g", "list", vec![vec!["g", "pair", vec![uk, uv]]]];
            let dyn1 = cons(head(dyn_), (gid + 2));
            let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![pexp], state, dyn1);
            let rk = xa_gtyp_resolve_eval(uk, head(dyn2), None);
            let rv = xa_gtyp_resolve_eval(uv, head(dyn2), None);
            if ((xa_gtyp_own_uv_or_nil(rk, gid)).is_none() || (xa_gtyp_own_uv_or_nil(rv, (gid + 1))).is_none()) {
                cons("map", dyn2)
            } else {
                cons(vec!["g", "map", vec![rk, rv]], dyn2)
            }
        }
    } else {
        None
    }
}

/// Normalizes a list of gradual base types into generic-unifier base terms.
pub fn xa_gtyp_norm_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_norm_list(tail(xs), cons(xa_gtyp_norm_base(head(xs)), acc))
    }
}

/// Replaces the slot at index `k` with gradual `(list any)` when the rest parameter carries no annotation.
pub fn xa_rest_fix_loop(ts: Val, k: Val, i: Val, acc: Val) -> Val {
    if ts.is_none() {
        reverse(acc)
    } else if ((i == k) && head(ts).is_none()) {
        xa_rest_fix_loop(tail(ts), k, (i + 1), cons(vec!["g", "list", vec![None]], acc))
    } else {
        xa_rest_fix_loop(tail(ts), k, (i + 1), cons(head(ts), acc))
    }
}

/// Types an unannotated `&rest xs` binder as gradual `(list any)` inside the function body, using the
/// rest index recorded at scan time (the compiled parameter list no longer carries the `&rest` marker).
pub fn xa_rest_fix_ptypes(fname: Val, st0: Val, ptypes: Val) -> Val {
    let rhit = (if al_truthy(&(xa_rest_any_p(st0))) { xa_sb_get(concat(" ?rest:", fname), st0) } else { None });
    if rhit.is_none() {
        ptypes
    } else {
        xa_rest_fix_loop(ptypes, tail(rhit), 0, None)
    }
}

/// Continuation step of `xa-gtyp-fresh-uvs-eval` rebuilding instantiated `"g"`, `"m"`, `"h"`, `"values"`, `"?"`, `"fn"`, and `"u"` terms.
pub fn xa_gtyp_fresh_uvs_cont(val: Val, tmap: Val, uvmap: Val, kstk: Val, gid: Val) -> Val {
    if kstk.is_none() {
        vec![val, uvmap, gid]
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(3, fr));
            let todo = nth(4, fr);
            if todo.is_none() {
                xa_gtyp_fresh_uvs_cont(vec![nth(1, fr), nth(2, fr), reverse(ndone)], tmap, uvmap, rem, gid)
            } else {
                xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons(vec![0, nth(1, fr), nth(2, fr), ndone, tail(todo)], rem), gid)
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_fresh_uvs_eval(nth(3, fr), tmap, uvmap, cons(vec![2, reverse(ndone), nth(4, fr)], rem), gid)
            } else {
                xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons(vec![1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), gid)
            }
        } else if (kind == 2) {
            xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), tmap, uvmap, rem, gid)
        } else if (kind == 3) {
            xa_gtyp_fresh_uvs_eval(nth(1, fr), tmap, uvmap, cons(vec![4, val], rem), gid)
        } else if (kind == 4) {
            xa_gtyp_fresh_uvs_cont(vec!["u", nth(1, fr), val], tmap, uvmap, rem, gid)
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            let expl = nth(3, fr);
            if todo.is_none() {
                xa_gtyp_fresh_uvs_cont(if al_truthy(&(expl)) {
                    vec!["values", reverse(ndone), true]
                } else {
                    vec!["values", reverse(ndone)]
                }, tmap, uvmap, rem, gid)
            } else {
                xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons(vec![5, ndone, tail(todo), expl], rem), gid)
            }
        } else if (kind == 9) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_or(reverse(ndone)), tmap, uvmap, rem, gid)
            } else {
                xa_gtyp_fresh_uvs_eval(head(todo), tmap, uvmap, cons(vec![9, ndone, tail(todo)], rem), gid)
            }
        } else if (kind == 10) {
            xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), tmap, uvmap, rem, gid)
        } else {
            xa_gtyp_fresh_uvs_cont(xa_gtyp_mk_opt(val), tmap, uvmap, rem, gid)
        }
    }
}

/// Refreshes skolem `"tp"` parameters and `"uv"` variables in an inferred generic/function/nullable/values/union type at each call site.
pub fn xa_gtyp_fresh_uvs_eval(tp: Val, tmap: Val, uvmap: Val, kstk: Val, gid: Val) -> Val {
    if (pairp(tp) && (head(tp) == "tp") && (!tmap.is_none())) {
        let th = xa_avl_get(nth(1, tp), tmap);
        xa_gtyp_fresh_uvs_cont((if th.is_none() { tp } else { tail(th) }), tmap, uvmap, kstk, gid)
    } else if (pairp(tp) && (head(tp) == "uv")) {
        let uk = (nth(1, tp)).to_string();
        let uh = xa_avl_get(uk, uvmap);
        if (!uh.is_none()) {
            xa_gtyp_fresh_uvs_cont(tail(uh), tmap, uvmap, kstk, gid)
        } else {
            let nv = vec!["uv", gid];
            xa_gtyp_fresh_uvs_cont(nv, tmap, xa_avl_put(uk, nv, uvmap), kstk, (gid + 1))
        }
    } else if (pairp(tp) && ((head(tp) == "g") || (head(tp) == "m")) && pairp(nth(2, tp))) {
        let args = nth(2, tp);
        xa_gtyp_fresh_uvs_eval(head(args), tmap, uvmap, cons(vec![0, head(tp), nth(1, tp), None, tail(args)], kstk), gid)
    } else if (pairp(tp) && (head(tp) == "values") && pairp(nth(1, tp))) {
        let ts = nth(1, tp);
        xa_gtyp_fresh_uvs_eval(head(ts), tmap, uvmap, cons(vec![5, None, tail(ts), xa_nth_safe(2, tp)], kstk), gid)
    } else if al_truthy(&(xa_gtyp_or_p(tp))) {
        let ms = nth(1, tp);
        xa_gtyp_fresh_uvs_eval(head(ms), tmap, uvmap, cons(vec![9, None, tail(ms)], kstk), gid)
    } else if (pairp(tp) && (head(tp) == "?")) {
        xa_gtyp_fresh_uvs_eval(nth(1, tp), tmap, uvmap, cons(vec![6], kstk), gid)
    } else if (pairp(tp) && (head(tp) == "fn")) {
        let fps = nth(1, tp);
        let fret = nth(2, tp);
        let feff = xa_gtyp_fn_eff(tp);
        if fps.is_none() {
            xa_gtyp_fresh_uvs_eval(fret, tmap, uvmap, cons(vec![2, None, feff], kstk), gid)
        } else {
            xa_gtyp_fresh_uvs_eval(head(fps), tmap, uvmap, cons(vec![1, None, tail(fps), fret, feff], kstk), gid)
        }
    } else if (pairp(tp) && (head(tp) == "u")) {
        xa_gtyp_fresh_uvs_eval(nth(1, tp), tmap, uvmap, cons(vec![3, nth(2, tp)], kstk), gid)
    } else if al_truthy(&(xa_gtyp_vn_p(tp))) {
        xa_gtyp_fresh_uvs_eval(nth(2, tp), tmap, uvmap, cons(vec![10, nth(1, tp), nth(3, tp), xa_nth_safe(4, tp)], kstk), gid)
    } else {
        xa_gtyp_fresh_uvs_cont(tp, tmap, uvmap, kstk, gid)
    }
}

/// Continuation step of `xa-gtyp-inst-poly-eval` rebuilding instantiated let-polymorphic terms.
pub fn xa_gtyp_inst_poly_cont(val: Val, min_gid: Val, uvmap: Val, kstk: Val, gid: Val) -> Val {
    if kstk.is_none() {
        vec![val, uvmap, gid]
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(3, fr));
            let todo = nth(4, fr);
            if todo.is_none() {
                xa_gtyp_inst_poly_cont(vec![nth(1, fr), nth(2, fr), reverse(ndone)], min_gid, uvmap, rem, gid)
            } else {
                xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons(vec![0, nth(1, fr), nth(2, fr), ndone, tail(todo)], rem), gid)
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_inst_poly_eval(nth(3, fr), min_gid, uvmap, cons(vec![2, reverse(ndone), nth(4, fr)], rem), gid)
            } else {
                xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons(vec![1, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem), gid)
            }
        } else if (kind == 2) {
            xa_gtyp_inst_poly_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), min_gid, uvmap, rem, gid)
        } else if (kind == 3) {
            xa_gtyp_inst_poly_eval(nth(1, fr), min_gid, uvmap, cons(vec![4, val], rem), gid)
        } else if (kind == 4) {
            xa_gtyp_inst_poly_cont(vec!["u", nth(1, fr), val], min_gid, uvmap, rem, gid)
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            let expl = nth(3, fr);
            if todo.is_none() {
                xa_gtyp_inst_poly_cont(if al_truthy(&(expl)) {
                    vec!["values", reverse(ndone), true]
                } else {
                    vec!["values", reverse(ndone)]
                }, min_gid, uvmap, rem, gid)
            } else {
                xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons(vec![5, ndone, tail(todo), expl], rem), gid)
            }
        } else if (kind == 9) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_inst_poly_cont(xa_gtyp_mk_or(reverse(ndone)), min_gid, uvmap, rem, gid)
            } else {
                xa_gtyp_inst_poly_eval(head(todo), min_gid, uvmap, cons(vec![9, ndone, tail(todo)], rem), gid)
            }
        } else if (kind == 10) {
            xa_gtyp_inst_poly_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), min_gid, uvmap, rem, gid)
        } else {
            xa_gtyp_inst_poly_cont(xa_gtyp_mk_opt(val), min_gid, uvmap, rem, gid)
        }
    }
}

/// Instantiates only lambda-local unification variables (`uid >= min_gid`) of a let-bound polymorphic function type.
pub fn xa_gtyp_inst_poly_eval(tp: Val, min_gid: Val, uvmap: Val, kstk: Val, gid: Val) -> Val {
    if (pairp(tp) && (head(tp) == "uv") && (nth(1, tp) >= min_gid)) {
        let uk = (nth(1, tp)).to_string();
        let uh = xa_avl_get(uk, uvmap);
        if (!uh.is_none()) {
            xa_gtyp_inst_poly_cont(tail(uh), min_gid, uvmap, kstk, gid)
        } else {
            let nv = vec!["uv", gid];
            xa_gtyp_inst_poly_cont(nv, min_gid, xa_avl_put(uk, nv, uvmap), kstk, (gid + 1))
        }
    } else if (pairp(tp) && ((head(tp) == "g") || (head(tp) == "m")) && pairp(nth(2, tp))) {
        let args = nth(2, tp);
        xa_gtyp_inst_poly_eval(head(args), min_gid, uvmap, cons(vec![0, head(tp), nth(1, tp), None, tail(args)], kstk), gid)
    } else if (pairp(tp) && (head(tp) == "values") && pairp(nth(1, tp))) {
        let ts = nth(1, tp);
        xa_gtyp_inst_poly_eval(head(ts), min_gid, uvmap, cons(vec![5, None, tail(ts), xa_nth_safe(2, tp)], kstk), gid)
    } else if al_truthy(&(xa_gtyp_or_p(tp))) {
        let ms = nth(1, tp);
        xa_gtyp_inst_poly_eval(head(ms), min_gid, uvmap, cons(vec![9, None, tail(ms)], kstk), gid)
    } else if (pairp(tp) && (head(tp) == "?")) {
        xa_gtyp_inst_poly_eval(nth(1, tp), min_gid, uvmap, cons(vec![6], kstk), gid)
    } else if (pairp(tp) && (head(tp) == "fn")) {
        let fps = nth(1, tp);
        let fret = nth(2, tp);
        let feff = xa_gtyp_fn_eff(tp);
        if fps.is_none() {
            xa_gtyp_inst_poly_eval(fret, min_gid, uvmap, cons(vec![2, None, feff], kstk), gid)
        } else {
            xa_gtyp_inst_poly_eval(head(fps), min_gid, uvmap, cons(vec![1, None, tail(fps), fret, feff], kstk), gid)
        }
    } else if (pairp(tp) && (head(tp) == "u")) {
        xa_gtyp_inst_poly_eval(nth(1, tp), min_gid, uvmap, cons(vec![3, nth(2, tp)], kstk), gid)
    } else if al_truthy(&(xa_gtyp_vn_p(tp))) {
        xa_gtyp_inst_poly_eval(nth(2, tp), min_gid, uvmap, cons(vec![10, nth(1, tp), nth(3, tp), xa_nth_safe(4, tp)], kstk), gid)
    } else {
        xa_gtyp_inst_poly_cont(tp, min_gid, uvmap, kstk, gid)
    }
}

/// Checks whether any type term in `stk` contains an unbound unification variable with `uid >= min_gid`.
pub fn xa_gtyp_has_uv_ge_p(stk: Val, min_gid: Val, subst: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (pairp(t0) && (head(t0) == "uv")) {
            if (nth(1, t0) >= min_gid) {
                true
            } else {
                xa_gtyp_has_uv_ge_p(rem, min_gid, subst)
            }
        } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m"))) {
            xa_gtyp_has_uv_ge_p(xa_rev_prepend(nth(2, t0), rem), min_gid, subst)
        } else if (pairp(t0) && (head(t0) == "values")) {
            xa_gtyp_has_uv_ge_p(xa_rev_prepend(nth(1, t0), rem), min_gid, subst)
        } else if al_truthy(&(xa_gtyp_or_p(t0))) {
            xa_gtyp_has_uv_ge_p(xa_rev_prepend(nth(1, t0), rem), min_gid, subst)
        } else if (pairp(t0) && (head(t0) == "?")) {
            xa_gtyp_has_uv_ge_p(cons(nth(1, t0), rem), min_gid, subst)
        } else if (pairp(t0) && (head(t0) == "fn")) {
            xa_gtyp_has_uv_ge_p(cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), min_gid, subst)
        } else if (pairp(t0) && (head(t0) == "u")) {
            xa_gtyp_has_uv_ge_p(cons(nth(1, t0), cons(nth(2, t0), rem)), min_gid, subst)
        } else {
            xa_gtyp_has_uv_ge_p(rem, min_gid, subst)
        }
    }
}

/// Tests whether the current function being checked has no declared parameter or return type annotations
/// and `--strict-types` is not active (gradual untyped legacy mode).
pub fn xa_gtyp_curfn_untyped_p(state: Val) -> Val {
    let fn_ = state[0];
    if state[10].is_none() {
        if (!(fn_ == "<top>")) {
            xa_gtyp_rawsig_untyped_p(xa_gtyp_raw_signature(fn_, state))
        } else {
            None
        }
    } else {
        None
    }
}

/// Widens one inferred (non-explicit) `"nil"`, `("?" T 'inf)`, or single-arg container carrying it.
pub fn xa_gtyp_widen_inf_opt_one(t0: Val) -> Val {
    if (t0 == "nil") {
        None
    } else if (pairp(t0) && (head(t0) == "?") && (!(xa_nth_safe(2, t0)).is_none())) {
        None
    } else if (pairp(t0) &&
        (head(t0) == "g") &&
        ((nth(1, t0) == "list") || (nth(1, t0) == "vec")) &&
        pairp(nth(2, t0)) &&
        al_truthy(&({
            let e0 = head(nth(2, t0));
            (pairp(e0) && ((head(e0) == "?") && (!(xa_nth_safe(2, e0)).is_none())))
        }))) {
        nth(1, t0)
    } else {
        t0
    }
}

/// Maps `xa-gtyp-widen-inf-opt-one` across every slot of an inferred `("values" ts)` list.
pub fn xa_gtyp_widen_inf_opt_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_widen_inf_opt_list(tail(xs), cons(xa_gtyp_widen_inf_opt_one(head(xs)), acc))
    }
}

/// Widens inferred (non-explicit) `"nil"`, `("?" T 'inf)`, single-arg containers carrying it, and
/// unannotated `("values" ts)` slots for unannotated gradual defs.
pub fn xa_gtyp_widen_inf_opt(t0: Val) -> Val {
    if (pairp(t0) && (head(t0) == "values") && (xa_nth_safe(2, t0)).is_none()) {
        vec!["values", xa_gtyp_widen_inf_opt_list(nth(1, t0), None)]
    } else {
        xa_gtyp_widen_inf_opt_one(t0)
    }
}

/// Generalizes an unmutated `let`/`let*`-bound `("fn" ...)` carrying local UVs (`uid >= bgid`) into `("poly" bgid fn)`,
/// widening inferred (not explicit) `("?" T 'inf)` bindings only in unannotated `let`s of completely untyped gradual defs.
pub fn xa_gtyp_bind_val_type(vn: Val, val: Val, bgid: Val, mset: Val, subst: Val, state: Val) -> Val {
    if ((val == "__err__") || (!(xa_sb_has_p(vn, mset)).is_none())) {
        None
    } else {
        let rval = xa_gtyp_resolve_eval(val, subst, None);
        if (pairp(rval) &&
            (head(rval) == "fn") &&
            al_truthy(&(xa_gtyp_has_uv_ge_p(vec![rval], bgid, subst)))) {
            let refs = (if subst.is_none() { None } else { subst.get(" ?efftp-refs") });
            let prefs = (if refs.is_none() { None } else { xa_gtyp_eff_refs_ge(refs, bgid, subst, None) });
            if prefs.is_none() {
                vec!["poly", bgid, rval]
            } else {
                vec!["poly", bgid, rval, prefs]
            }
        } else if al_truthy(&(xa_gtyp_curfn_untyped_p(state))) {
            xa_gtyp_widen_inf_opt(rval)
        } else {
            rval
        }
    }
}

/// Instantiates a `("poly" min_gid tp)` local binding on use, or returns a monomorphic binding unchanged.
pub fn xa_gtyp_env_lookup_inst(tp: Val, dyn_: Val) -> Val {
    if (pairp(tp) && (head(tp) == "poly")) {
        let ir = xa_gtyp_inst_poly_eval(nth(2, tp), nth(1, tp), None, None, tail(dyn_));
        let prefs = xa_nth_safe(3, tp);
        let s0 = head(dyn_);
        let s1 = if prefs.is_none() {
            s0
        } else {
            xa_avl_put(
                " ?efftp-refs",
                xa_gtyp_eff_remap_refs(prefs, nth(1, ir), s0, (if s0.is_none() { None } else { s0.get(" ?efftp-refs") })),
                s0
            )
        };
        cons(nth(0, ir), cons(s1, nth(2, ir)))
    } else {
        cons(tp, dyn_)
    }
}

/// Reports whether any type in `xs` derefs to a concrete/rigid type (neither `nil` nor an unbound `"uv"`).
pub fn xa_gtyp_any_concrete_p(xs: Val, subst: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let d = xa_gtyp_deref(head(xs), subst);
        if ((!d.is_none()) && (!(pairp(d) && (head(d) == "uv")))) {
            true
        } else {
            xa_gtyp_any_concrete_p(tail(xs), subst)
        }
    }
}

/// Reports whether a function type `("fn" fps fret)` carries at least one concrete/rigid parameter or return type.
pub fn xa_gtyp_fn_has_concrete_p(ft: Val, subst: Val) -> Val {
    if pairp(ft) {
        if (head(ft) == "fn") {
            xa_gtyp_any_concrete_p(cons(nth(2, ft), nth(1, ft)), subst)
        } else {
            None
        }
    } else {
        None
    }
}

/// Checks whether an `ft2` gradual signature `(ptypes . rtype)` has all-0 (completely unannotated) types.
pub fn xa_gtyp_fhit_untyped_p(fhit: Val) -> Val {
    if fhit.is_none() {
        true
    } else {
        (if (tail(fhit) == 0) { xa_gtyp_all_zero_p(head(fhit)) } else { None })
    }
}

/// Predicate returning `t` when every element in a normalized parameter type list is `0` (`any`).
pub fn xa_gtyp_all_zero_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!(head(xs) == 0)) {
        None
    } else {
        xa_gtyp_all_zero_p(tail(xs))
    }
}

/// Builds a list of `n` `nil` (`any`) parameter slots for unannotated fixed-arity user functions.
pub fn xa_gtyp_mk_nils(n: i64, acc: Vec<Val>) -> Vec<Val> {
    if (n <= 0) {
        acc
    } else {
        xa_gtyp_mk_nils((n - 1), cons(None, acc))
    }
}

/// Collects expected normalized parameter types for a fixed-arity builtin used as a first-class value.
pub fn xa_gtyp_bi_arg_types(bi: Val, arity: Val, idx: Val, acc: Val) -> Val {
    if (idx >= arity) {
        reverse(acc)
    } else {
        xa_gtyp_bi_arg_types(bi, arity, (idx + 1), cons(xa_gtyp_norm_base(xa_typ_builtin_arg_type(bi, arity, idx)), acc))
    }
}

/// Extracts the primary (first) value type when a multi-value `("values" ts ...)` appears in a single-value position.
pub fn xa_gtyp_primary_type(val: Val, subst: Val) -> Val {
    let d = xa_gtyp_deref(val, subst);
    if (pairp(d) && (head(d) == "values")) {
        if pairp(nth(1, d)) {
            head(nth(1, d))
        } else {
            "nil"
        }
    } else {
        val
    }
}

/// Fast predicate testing whether any argument type in `xs` resolves to a multi-value `("values" ...)` tuple.
pub fn xa_gtyp_primary_list_need_p(xs: Val, subst: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let x = head(xs);
        if (pairp(x) &&
            al_truthy(&({
                let d = xa_gtyp_deref(x, subst);
                (pairp(d) && (head(d) == "values"))
            }))) {
            true
        } else {
            xa_gtyp_primary_list_need_p(tail(xs), subst)
        }
    }
}

/// Applies `xa-gtyp-primary-type` to every element of a call-argument type list, reusing `xs` when none is `"values"`.
pub fn xa_gtyp_primary_list(xs: Val, subst: Val, acc: Val) -> Val {
    if (acc.is_none() && (xa_gtyp_primary_list_need_p(xs, subst)).is_none()) {
        xs
    } else {
        xa_gtyp_primary_list_loop(xs, subst, acc)
    }
}

/// Rebuilding loop for `xa-gtyp-primary-list` when at least one element resolves to `"values"`.
pub fn xa_gtyp_primary_list_loop(xs: Val, subst: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_primary_list_loop(tail(xs), subst, cons(xa_gtyp_primary_type(head(xs), subst), acc))
    }
}

/// Looks up a module or external `.xao2` function's computed capability effect `("eff" mask efdecl)` from ` ?xfglobs` (` ?xf`/` ?xc`) and ` ?fneffdecl:` in `st0`.
pub fn xa_gtyp_fn_cap_eff(nm: Val, st0: Val) -> Val {
    if st0.is_none() {
        None
    } else {
        let globs = xa_sb_get_val(" ?xfglobs", st0);
        let hit = (if globs.is_none() { None } else { xa_sb_get(concat(" ?xf ", string_downcase(nm)), globs) });
        let efdecl = if al_truthy(&(xa_sb_has_p(" ?has_fneffdecl", st0))) {
            xa_sb_get_val(concat(" ?fneffdecl:", nm), st0)
        } else {
            None
        };
        if (!hit.is_none()) {
            vec!["eff", tail(hit), efdecl]
        } else {
            let xhit = (if globs.is_none() { None } else { xa_fncap_ext_lookup(nm, globs) });
            if (!xhit.is_none()) {
                vec!["eff", tail(xhit), efdecl]
            } else if (!efdecl.is_none()) {
                vec!["eff", 0, efdecl]
            } else {
                None
            }
        }
    }
}

/// Replaces rigid effect variable names belonging to `fneff` with named `("euv" ev)` placeholders at a polymorphic call site.
pub fn xa_gtyp_inst_eff_vars(evs: Val, fneff: Val, acc: Val) -> Val {
    if evs.is_none() {
        reverse(acc)
    } else {
        let ev = head(evs);
        xa_gtyp_inst_eff_vars(tail(evs), fneff, cons(
            (if (stringp(ev) && al_truthy(&(xa_str_in_list_p(ev, fneff)))) { vec!["euv", ev] } else { ev }),
            acc
        ))
    }
}

/// Checks whether any rigid effect variable name in `evs` belongs to `fneff`.
pub fn xa_gtyp_evars_any_in_p(evs: Val, fneff: Val) -> Val {
    if evs.is_none() {
        None
    } else if (stringp(head(evs)) && al_truthy(&(xa_str_in_list_p(head(evs), fneff)))) {
        true
    } else {
        xa_gtyp_evars_any_in_p(tail(evs), fneff)
    }
}

/// Substitutes each rigid effect variable in `evs` using `emap`. A variable bound to an UNKNOWN effect stands for
/// `!dyn` (bit 256): always for `'ndyn` (an argument of unknown type met it where nothing but this checker
/// accounts for it, such as the nominal `!e` of `(Router !e)`) and, for a nominal effect argument of a TYPE
/// (`nomty`), for `'dyn` too, so an unknown effect never reads back as a definite one a later `(Router !pure)`
/// could claim. An unbound variable (no argument mentions it, or the argument was the `nil` literal) and any
/// other `'dyn` binding (whose callable the capability pass's typed-effect argument checks account for)
/// contribute nothing; when nothing else remains (`open`) the result is `nil`, the unconstrained effect.
pub fn xa_gtyp_subst_eff_vars_loop(evs: Val, fneff: Val, emap: Val, mask: Val, outevs: Val, nomty: Val, open: Val) -> Val {
    if evs.is_none() {
        if (al_truthy(&(open)) && (mask == 0) && outevs.is_none()) {
            None
        } else {
            vec!["eff", mask, outevs]
        }
    } else {
        let ev = head(evs);
        if (stringp(ev) && al_truthy(&(xa_str_in_list_p(ev, fneff)))) {
            let hit = xa_avl_get(ev, emap);
            let hv = (if hit.is_none() { None } else { tail(hit) });
            if (al_eq(hv, sym("ndyn")) || (al_truthy(&(nomty)) && al_eq(hv, sym("dyn")))) {
                xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, (mask | 256), outevs, nomty, open)
            } else if (hv.is_none() || al_eq(hv, sym("dyn"))) {
                xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, mask, outevs, nomty, true)
            } else {
                xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, (mask | nth(1, hv)), xa_fncap_union_caps(nth(2, hv), outevs), nomty, open)
            }
        } else {
            xa_gtyp_subst_eff_vars_loop(tail(evs), fneff, emap, mask, if (stringp(ev) && al_truthy(&(xa_str_in_list_p(ev, outevs)))) {
                outevs
            } else {
                cons(ev, outevs)
            }, nomty, open)
        }
    }
}

/// Drops the effect variables of `fneff` from `evs`, keeping every other entry in order.
pub fn xa_gtyp_evars_minus(evs: Val, fneff: Val, acc: Val) -> Val {
    if evs.is_none() {
        reverse(acc)
    } else if (stringp(head(evs)) && al_truthy(&(xa_str_in_list_p(head(evs), fneff)))) {
        xa_gtyp_evars_minus(tail(evs), fneff, acc)
    } else {
        xa_gtyp_evars_minus(tail(evs), fneff, cons(head(evs), acc))
    }
}

/// Rewrites one `("eff" mask evars)` record under `mode`: `'inst` (call-site placeholders), `'erase` (a
/// first-class reference, which no call instantiates), `'subst` (a call's charge via `emap`) or `'substt` (an
/// instantiated TYPE via `emap`). `nomp` marks a nominal effect argument (`!e` of `(Router !e)`) rather than a
/// function type's effect slot: erasing one, or substituting a `'dyn` binding into one, yields `!dyn` instead of
/// the unconstrained `nil`, which would let the value pass for `(Router !pure)` and charge nothing.
pub fn xa_gtyp_eff_subst_one(ef: Val, fneff: Val, emap: Val, mode: Val, nomp: Val) -> Val {
    if (ef.is_none() || fneff.is_none()) {
        ef
    } else if al_eq(mode, sym("inst")) {
        vec!["eff", nth(1, ef), xa_gtyp_inst_eff_vars(nth(2, ef), fneff, None)]
    } else if al_eq(mode, sym("erase")) {
        if (xa_gtyp_evars_any_in_p(nth(2, ef), fneff)).is_none() {
            ef
        } else if al_truthy(&(nomp)) {
            vec!["eff", (nth(1, ef) | 256), xa_gtyp_evars_minus(nth(2, ef), fneff, None)]
        } else {
            None
        }
    } else {
        if al_truthy(&(xa_gtyp_evars_any_in_p(nth(2, ef), fneff))) {
            xa_gtyp_subst_eff_vars_loop(nth(2, ef), fneff, emap, nth(1, ef), None, (if al_truthy(&(nomp)) { al_eq(mode, sym("substt")) } else { None }), None)
        } else {
            ef
        }
    }
}

/// Explicit-stack type rewriter instantiating, substituting, or erasing `fneff` effect vars anywhere in `ty`.
pub fn xa_gtyp_rw_eff_eval(ty: Val, fneff: Val, emap: Val, mode: Val, kstk: Val) -> Val {
    if (ty.is_none() || fneff.is_none() || pairp(ty).is_none()) {
        xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
    } else {
        let tg = head(ty);
        if (tg == "fn") {
            let ps = nth(1, ty);
            let rt = nth(2, ty);
            let ef = xa_gtyp_eff_subst_one(xa_gtyp_fn_eff(ty), fneff, emap, mode, None);
            if ps.is_none() {
                xa_gtyp_rw_eff_eval(rt, fneff, emap, mode, cons(vec![1, None, ef], kstk))
            } else {
                xa_gtyp_rw_eff_eval(head(ps), fneff, emap, mode, cons(vec![0, None, tail(ps), rt, ef], kstk))
            }
        } else if (tg == "?") {
            xa_gtyp_rw_eff_eval(nth(1, ty), fneff, emap, mode, cons(vec![2, xa_nth_safe(2, ty)], kstk))
        } else if (tg == "values") {
            let ts = nth(1, ty);
            let fl = xa_nth_safe(2, ty);
            if ts.is_none() {
                xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
            } else {
                xa_gtyp_rw_eff_eval(head(ts), fneff, emap, mode, cons(vec![3, None, tail(ts), fl], kstk))
            }
        } else if ((tg == "g") || (tg == "m")) {
            let args = nth(2, ty);
            let lits = xa_nth_safe(3, ty);
            if args.is_none() {
                xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
            } else {
                xa_gtyp_rw_eff_eval(head(args), fneff, emap, mode, cons(vec![4, tg, nth(1, ty), None, tail(args), lits], kstk))
            }
        } else if (tg == "or") {
            let ms = nth(1, ty);
            if pairp(ms).is_none() {
                xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
            } else {
                xa_gtyp_rw_eff_eval(head(ms), fneff, emap, mode, cons(vec![5, None, tail(ms)], kstk))
            }
        } else if (tg == "u") {
            xa_gtyp_rw_eff_eval(nth(1, ty), fneff, emap, mode, cons(vec![6, nth(2, ty)], kstk))
        } else if (tg == "eff") {
            xa_gtyp_rw_eff_cont(xa_gtyp_eff_subst_one(ty, fneff, emap, mode, true), fneff, emap, mode, kstk)
        } else if (tg == "vn") {
            xa_gtyp_rw_eff_eval(nth(2, ty), fneff, emap, mode, cons(vec![8, nth(1, ty), nth(3, ty), xa_nth_safe(4, ty)], kstk))
        } else {
            xa_gtyp_rw_eff_cont(ty, fneff, emap, mode, kstk)
        }
    }
}

/// Continuation step for `xa-gtyp-rw-eff-eval` rebuilding rewritten function, optional, values, unique, union, and container types.
pub fn xa_gtyp_rw_eff_cont(val: Val, fneff: Val, emap: Val, mode: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let k = head(fr);
        if (k == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_rw_eff_eval(nth(3, fr), fneff, emap, mode, cons(vec![1, reverse(ndone), nth(4, fr)], rem))
            } else {
                xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons(vec![0, ndone, tail(todo), nth(3, fr), nth(4, fr)], rem))
            }
        } else if (k == 1) {
            xa_gtyp_rw_eff_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), fneff, emap, mode, rem)
        } else if (k == 2) {
            let inf = nth(1, fr);
            xa_gtyp_rw_eff_cont((if inf.is_none() { vec!["?", val] } else { vec!["?", val, inf] }), fneff, emap, mode, rem)
        } else if (k == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                let fl = nth(3, fr);
                xa_gtyp_rw_eff_cont((if fl.is_none() { vec!["values", reverse(ndone)] } else { vec!["values", reverse(ndone), fl] }), fneff, emap, mode, rem)
            } else {
                xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons(vec![3, ndone, tail(todo), nth(3, fr)], rem))
            }
        } else if (k == 5) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_gtyp_rw_eff_cont(xa_gtyp_mk_or(reverse(ndone)), fneff, emap, mode, rem)
            } else {
                xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons(vec![5, ndone, tail(todo)], rem))
            }
        } else if (k == 6) {
            xa_gtyp_rw_eff_eval(nth(1, fr), fneff, emap, mode, cons(vec![7, val], rem))
        } else if (k == 7) {
            xa_gtyp_rw_eff_cont(vec!["u", nth(1, fr), val], fneff, emap, mode, rem)
        } else if (k == 8) {
            xa_gtyp_rw_eff_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), fneff, emap, mode, rem)
        } else {
            let ndone = cons(val, nth(3, fr));
            let todo = nth(4, fr);
            if todo.is_none() {
                let lits = nth(5, fr);
                xa_gtyp_rw_eff_cont(if lits.is_none() {
                    vec![nth(1, fr), nth(2, fr), reverse(ndone)]
                } else {
                    vec![nth(1, fr), nth(2, fr), reverse(ndone), lits]
                }, fneff, emap, mode, rem)
            } else {
                xa_gtyp_rw_eff_eval(head(todo), fneff, emap, mode, cons(vec![4, nth(1, fr), nth(2, fr), ndone, tail(todo), nth(5, fr)], rem))
            }
        }
    }
}

/// Applies `xa-gtyp-rw-eff-eval` to every type in `pts`.
pub fn xa_gtyp_rw_eff_list(pts: Val, fneff: Val, emap: Val, mode: Val, acc: Val) -> Val {
    if pts.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_rw_eff_list(tail(pts), fneff, emap, mode, cons(xa_gtyp_rw_eff_eval(head(pts), fneff, emap, mode, None), acc))
    }
}

/// Merges an actual effect `aef` (or `'dyn` when `nil`) into `emap` for each effect variable in `pevs` belonging to
/// `fneff`. A non-nil `invp` marks an INVARIANT occurrence (the effect argument of a nominal type such as `(Sink !e)`),
/// where a second, different actual effect is a type error rather than a bitwise union: `(Sink !pure)` and `(Sink !io)`
/// are unrelated types, so one `!e` can never stand for both.
pub fn xa_gtyp_bind_eff_evars_k(pevs: Val, aef: Val, fneff: Val, emap: Val, invp: Val) -> Val {
    if pevs.is_none() {
        emap
    } else {
        let ev = head(pevs);
        if (stringp(ev) && al_truthy(&(xa_str_in_list_p(ev, fneff)))) {
            let hit = xa_avl_get(ev, emap);
            let _ic = xa_gtyp_chk_eff_invariant(ev, hit, aef, invp);
            let nval = (if ((!hit.is_none()) && al_eq(tail(hit), sym("ndyn"))) { sym("ndyn") } else { (if aef.is_none() { sym("dyn") } else { (if hit.is_none() { aef } else { (if al_eq(tail(hit), sym("dyn")) { sym("dyn") } else { vec!["eff", (nth(1, tail(hit)) | nth(1, aef)), xa_fncap_union_caps(nth(2, aef), nth(2, tail(hit)))] }) }) }) });
            xa_gtyp_bind_eff_evars_k(tail(pevs), aef, fneff, xa_avl_put(ev, nval, emap), invp)
        } else {
            xa_gtyp_bind_eff_evars_k(tail(pevs), aef, fneff, emap, invp)
        }
    }
}

/// Rejects a second, different effect bound to the same effect variable at an invariant occurrence, comparing
/// effect sets order-insensitively and rejecting a definite non-!dyn effect paired with an unknown/dynamic one.
pub fn xa_gtyp_chk_eff_invariant(ev: Val, hit: Val, aef: Val, invp: Val) -> Val {
    if (invp.is_none() || hit.is_none() || aef.is_none()) {
        true
    } else if (al_eq(tail(hit), sym("dyn")) || al_eq(tail(hit), sym("ndyn"))) {
        if al_truthy(&(xa_gtyp_eff_definite_p(aef))) {
            panic!("{}", concat("Type error: effect argument !", concat(ev, concat(" of an invariant type is bound to both !dyn and ", xa_gtyp_fmt_eff(aef)))));
        } else {
            true
        }
    } else if (xa_gtyp_eff_eq_p(tail(hit), aef)).is_none() {
        panic!("{}", concat("Type error: effect argument !", concat(ev, concat(" of an invariant type is bound to both ", concat(xa_gtyp_fmt_eff(tail(hit)), concat(" and ", xa_gtyp_fmt_eff(aef)))))));
    } else {
        true
    }
}

/// Marks each effect variable of `fneff` in `evs` as `'ndyn` in invariant map `imap`, rejecting a conflict with an
/// already-pinned definite non-!dyn invariant effect.
pub fn xa_gtyp_bind_eff_inv_unk(evs: Val, fneff: Val, imap: Val) -> Val {
    if evs.is_none() {
        imap
    } else {
        let ev = head(evs);
        if (stringp(ev) && al_truthy(&(xa_str_in_list_p(ev, fneff)))) {
            let hit = xa_avl_get(ev, imap);
            if ((!hit.is_none()) && pairp(tail(hit)) && al_truthy(&(xa_gtyp_eff_definite_p(tail(hit))))) {
                panic!("{}", concat("Type error: effect argument !", concat(ev, concat(" of an invariant type is bound to both ", concat(xa_gtyp_fmt_eff(tail(hit)), " and !dyn")))));
            } else {
                xa_gtyp_bind_eff_inv_unk(tail(evs), fneff, xa_avl_put(ev, sym("ndyn"), imap))
            }
        } else {
            xa_gtyp_bind_eff_inv_unk(tail(evs), fneff, imap)
        }
    }
}

/// Covariant binding of effect variables, used where a wider effect still accepts a narrower actual one
/// (a callback parameter's own `(fn ... !e)` annotation).
pub fn xa_gtyp_bind_eff_evars(pevs: Val, aef: Val, fneff: Val, emap: Val) -> Val {
    xa_gtyp_bind_eff_evars_k(pevs, aef, fneff, emap, None)
}

/// Pushes parallel `(param-type . actual-type)` pairs onto a worklist `stk`.
pub fn xa_gtyp_push_type_pairs(ps: Val, as_: Val, stk: Val) -> Val {
    if (ps.is_none() || as_.is_none()) {
        stk
    } else {
        xa_gtyp_push_type_pairs(tail(ps), tail(as_), cons(cons(head(ps), head(as_)), stk))
    }
}

/// Pushes parallel `(list param-type actual-type invp)` items onto the effect-binding worklist `stk`.
pub fn xa_gtyp_push_eff_pairs(ps: Val, as_: Val, invp: Val, stk: Val) -> Val {
    if (ps.is_none() || as_.is_none()) {
        stk
    } else {
        xa_gtyp_push_eff_pairs(tail(ps), tail(as_), invp, cons(vec![head(ps), head(as_), invp], stk))
    }
}

/// Pushes `(list pt at_i invp)` for every actual type in `ats` onto `stk`.
pub fn xa_gtyp_push_eff_one_to_all(pt: Val, ats: Val, invp: Val, stk: Val) -> Val {
    if ats.is_none() {
        stk
    } else {
        xa_gtyp_push_eff_one_to_all(pt, tail(ats), invp, cons(vec![pt, head(ats), invp], stk))
    }
}

/// Pushes `(list pt_i at invp)` for every parameter type in `pts` onto `stk`.
pub fn xa_gtyp_push_eff_all_to_one(pts: Val, at: Val, invp: Val, stk: Val) -> Val {
    if pts.is_none() {
        stk
    } else {
        xa_gtyp_push_eff_all_to_one(tail(pts), at, invp, cons(vec![head(pts), at, invp], stk))
    }
}

/// Tests whether a union member has the same head shape as the actual argument type, so only the member
/// that can really be instantiated at this call site contributes effect bindings.
pub fn xa_gtyp_eff_or_shape_p(m: Val, at: Val) -> Val {
    (pairp(m) && (pairp(at) && (head(m) == head(at))))
}

/// Pushes the shape-matching members of a closed union onto the effect-binding worklist, carrying `invp`
/// so a union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still binds `!e` from the actual argument.
pub fn xa_gtyp_push_eff_or(ms: Val, at: Val, invp: Val, stk: Val) -> Val {
    if ms.is_none() {
        stk
    } else if al_truthy(&(xa_gtyp_eff_or_shape_p(head(ms), at))) {
        xa_gtyp_push_eff_or(tail(ms), at, invp, cons(vec![head(ms), at, invp], stk))
    } else {
        xa_gtyp_push_eff_or(tail(ms), at, invp, stk)
    }
}

/// Pushes the shape-matching cross product of a union parameter's members and a union ACTUAL's members, so
/// `(or (Router !e) i64)` still binds `!e` when the argument is itself the union `(or (Router !io) i64)`.
pub fn xa_gtyp_push_eff_or_ors(ms: Val, ats: Val, invp: Val, stk: Val) -> Val {
    if ats.is_none() {
        stk
    } else {
        xa_gtyp_push_eff_or_ors(ms, tail(ats), invp, xa_gtyp_push_eff_or(ms, head(ats), invp, stk))
    }
}

/// Element terms an actual vector-like type offers to one parameter element position: `(vec T)` and
/// `(vec T N)` offer their element, a heterogeneous or tuple term offers each slot, so a cross-tag
/// coercion (`(vec (fn ... !e))` from `(vec (fn ... !io) 2)`) never drops the effect binding.
pub fn xa_gtyp_eff_vec_elems(at: Val) -> Val {
    if pairp(at).is_none() {
        None
    } else if (head(at) == "vn") {
        vec![nth(2, at)]
    } else if ((head(at) == "g") && al_truthy(&(xa_str_in(nth(1, at), "vec", "tuple", "list", "pvec")))) {
        nth(2, at)
    } else if ((head(at) == "h") && al_truthy(&(xa_str_in(nth(1, at), "vec", "list")))) {
        nth(2, at)
    } else {
        None
    }
}

/// Tests whether a parameter type tag names a sequence container whose single element position accepts
/// every slot of a differently tagged actual sequence (`(list T)` from a `(pair A B)`, `(vec T)` from a tuple).
pub fn xa_gtyp_eff_seq_tag_p(nm: Val) -> Val {
    xa_str_in(nm, "vec", "list", "pvec", "tuple")
}

/// Marks every effect variable of `fneff` in `evs` as bound to an UNKNOWN effect `val` (`'dyn` or `'ndyn`, see
/// `xa-gtyp-subst-eff-vars-loop`); `'ndyn` absorbs every other binding and `'dyn` absorbs all but `'ndyn`.
pub fn xa_gtyp_bind_eff_mark(evs: Val, fneff: Val, emap: Val, val: Val) -> Val {
    if evs.is_none() {
        emap
    } else {
        let ev = head(evs);
        if (stringp(ev) && al_truthy(&(xa_str_in_list_p(ev, fneff)))) {
            let hit = xa_avl_get(ev, emap);
            xa_gtyp_bind_eff_mark(tail(evs), fneff, if ((!hit.is_none()) && al_eq(tail(hit), sym("ndyn"))) {
                emap
            } else {
                xa_avl_put(ev, val, emap)
            }, val)
        } else {
            xa_gtyp_bind_eff_mark(tail(evs), fneff, emap, val)
        }
    }
}

/// Tags every type in `pts` with invariant flag `invp`, prepending `(cons ty invp)` items onto `acc`.
pub fn xa_gtyp_tag_inv_list(pts: Val, invp: Val, acc: Val) -> Val {
    if pairp(pts).is_none() {
        acc
    } else {
        xa_gtyp_tag_inv_list(tail(pts), invp, cons(cons(head(pts), invp), acc))
    }
}

/// Tags each type argument of a `("g"/"m" name args)` term with per-position invariance (`'strict` and `'contra`
/// force `t`), prepending `(cons arg ninv)` items onto `acc`.
pub fn xa_gtyp_tag_inv_g(name: Val, mode: Val, args: Val, invp: Val, idx: Val, subst: Val, acc: Val) -> Val {
    if pairp(args).is_none() {
        acc
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        let ninv = (if al_truthy(&(invp)) { invp } else { (al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) });
        xa_gtyp_tag_inv_g(name, mode, tail(args), invp, (idx + 1), subst, cons(cons(head(args), ninv), acc))
    }
}

/// Pushes paired `("g"/"m" name args)` parameter and actual types onto `xa-gtyp-bind-eff-work`'s worklist using
/// each argument position's computed variance (`'strict` and `'contra` force `ninv = t`).
pub fn xa_gtyp_push_eff_g_pairs(name: Val, mode: Val, pts: Val, ats: Val, invp: Val, idx: Val, subst: Val, acc: Val) -> Val {
    if (pairp(pts).is_none() || pairp(ats).is_none()) {
        acc
    } else {
        let m = xa_gtyp_inv_mode_at(name, mode, idx, subst);
        let ninv = (if (invp.is_none() && al_truthy(&(xa_gtyp_eff_cov_at_p(name, idx, subst)))) { sym("cov") } else { (if (al_truthy(&(invp)) || al_eq(m, sym("strict")) || al_eq(m, sym("contra"))) { true } else { None }) });
        xa_gtyp_push_eff_g_pairs(name, mode, tail(pts), tail(ats), invp, (idx + 1), subst, cons(vec![head(pts), head(ats), ninv], acc))
    }
}

/// Splits the effect variables a worklist of `(type . invp)` items mentions into `(fnevs . nomevs)`:
/// covariant callback effect slots go to `fnevs`, while nominal effect arguments (`!e` of `(Router !e)`),
/// function parameter types, and anything nested inside an invariant (`'strict`) or contravariant (`'contra`)
/// container/nominal position go to `nomevs`.
pub fn xa_gtyp_type_evars_split(stk: Val, fnevs: Val, nomevs: Val, subst: Val) -> Val {
    if stk.is_none() {
        cons(fnevs, nomevs)
    } else {
        let it = head(stk);
        let t0 = head(it);
        let invp = tail(it);
        let rem = tail(stk);
        if pairp(t0).is_none() {
            xa_gtyp_type_evars_split(rem, fnevs, nomevs, subst)
        } else if (head(t0) == "eff") {
            xa_gtyp_type_evars_split(rem, fnevs, xa_fncap_union_caps(nth(2, t0), nomevs), subst)
        } else if (head(t0) == "fn") {
            let ef = xa_gtyp_fn_eff(t0);
            let r1 = cons(cons(nth(2, t0), invp), xa_gtyp_tag_inv_list(nth(1, t0), true, rem));
            if al_truthy(&(invp)) {
                xa_gtyp_type_evars_split(r1, fnevs, (if pairp(ef) { xa_fncap_union_caps(nth(2, ef), nomevs) } else { nomevs }), subst)
            } else {
                xa_gtyp_type_evars_split(r1, (if pairp(ef) { xa_fncap_union_caps(nth(2, ef), fnevs) } else { fnevs }), nomevs, subst)
            }
        } else if ((head(t0) == "g") || (head(t0) == "m")) {
            let lits = xa_nth_safe(3, t0);
            let nm = nth(1, t0);
            xa_gtyp_type_evars_split(xa_gtyp_tag_inv_g(nm, xa_gtyp_inv_mode(nm), nth(2, t0), invp, 0, subst, (if pairp(lits) { xa_gtyp_tag_inv_list(lits, invp, rem) } else { rem })), fnevs, nomevs, subst)
        } else if (head(t0) == "h") {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_type_evars_split((if pairp(lits) { xa_gtyp_tag_inv_list(lits, invp, rem) } else { rem }), fnevs, nomevs, subst)
        } else if ((head(t0) == "or") || (head(t0) == "values")) {
            xa_gtyp_type_evars_split(xa_gtyp_tag_inv_list(nth(1, t0), invp, rem), fnevs, nomevs, subst)
        } else if (head(t0) == "?") {
            xa_gtyp_type_evars_split(cons(cons(nth(1, t0), invp), rem), fnevs, nomevs, subst)
        } else if (head(t0) == "u") {
            xa_gtyp_type_evars_split(cons(cons(nth(1, t0), invp), cons(cons(nth(2, t0), invp), rem)), fnevs, nomevs, subst)
        } else if (head(t0) == "vn") {
            xa_gtyp_type_evars_split(cons(cons(nth(2, t0), invp), rem), fnevs, nomevs, subst)
        } else {
            xa_gtyp_type_evars_split(rem, fnevs, nomevs, subst)
        }
    }
}

/// Binds every effect variable of `fneff` mentioned in `pts` (under invariant flag `invp` and substitution `subst`)
/// to an unknown effect, updating `(emap . imap)`: covariant slots mark `'dyn` in `emap`, nominal/invariant/
/// contravariant slots mark `'ndyn` in `imap`.
pub fn xa_gtyp_bind_eff_unknown_pair(pts: Val, invp: Val, fneff: Val, subst: Val, emap: Val, imap: Val) -> Val {
    let sp = xa_gtyp_type_evars_split(xa_gtyp_tag_inv_list(pts, invp, None), None, None, subst);
    cons(
        xa_gtyp_bind_eff_mark(head(sp), fneff, emap, sym("dyn")),
        xa_gtyp_bind_eff_inv_unk(tail(sp), fneff, imap)
    )
}

/// Reconciles invariant (`imap`) and covariant (`emap`) effect bindings for every callee effect parameter:
/// each invariant binding pins the parameter's exact effect, and any covariant binding must be a sub-effect of it.
pub fn xa_gtyp_reconcile_eff_maps(fneff: Val, emap: Val, imap: Val) -> Val {
    if fneff.is_none() {
        emap
    } else {
        let ev = head(fneff);
        let ihit = xa_avl_get(ev, imap);
        let chit = xa_avl_get(ev, emap);
        if ihit.is_none() {
            xa_gtyp_reconcile_eff_maps(tail(fneff), emap, imap)
        } else if (al_eq(tail(ihit), sym("ndyn")) || al_eq(tail(ihit), sym("dyn"))) {
            let nval = if (al_eq(tail(ihit), sym("ndyn")) || ((!chit.is_none()) && al_eq(tail(chit), sym("ndyn")))) {
                sym("ndyn")
            } else {
                sym("dyn")
            };
            xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, nval, emap), imap)
        } else if chit.is_none() {
            xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, tail(ihit), emap), imap)
        } else if (al_eq(tail(chit), sym("dyn")) || al_eq(tail(chit), sym("ndyn"))) {
            if al_truthy(&(xa_gtyp_eff_definite_p(tail(ihit)))) {
                panic!("{}", concat("Type error: effect argument !", concat(ev, concat(" of an invariant type is bound to both ", concat(xa_gtyp_fmt_eff(tail(ihit)), " and !dyn")))));
            } else {
                xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, tail(ihit), emap), imap)
            }
        } else if al_truthy(&(xa_gtyp_eff_sub_p(tail(chit), tail(ihit)))) {
            xa_gtyp_reconcile_eff_maps(tail(fneff), xa_avl_put(ev, tail(ihit), emap), imap)
        } else {
            panic!("{}", concat("Type error: effect argument !", concat(ev, concat(" of an invariant type is bound to both ", concat(xa_gtyp_fmt_eff(tail(ihit)), concat(" and ", xa_gtyp_fmt_eff(tail(chit))))))));
        }
    }
}

/// Effect variables of `fneff` that no raw parameter type in `rawps` mentions: only the return type publishes
/// them, so no argument can bind them.
pub fn xa_gtyp_ret_only_evars(rawps: Val, fneff: Val) -> Val {
    if fneff.is_none() {
        None
    } else {
        xa_gtyp_evars_minus(fneff, xa_fncap_rawt_evars(rawps, None), None)
    }
}

/// The `("eff" mask nil)` record of `fn`'s own inferred capabilities when it has return-only effect variables
/// and some capability, else nil. Every callable `fn`'s body builds into its result is charged to `fn`, so those
/// capabilities bound what a callback typed with such a variable can do; a function with none keeps the variable
/// polymorphic, as the phantom effect argument of a generated constructor (`make-Phantom`) needs.
pub fn xa_gtyp_ret_only_eff(fn_: Val, rawps: Val, fneff: Val, st0: Val) -> Val {
    if (xa_gtyp_ret_only_evars(rawps, fneff)).is_none() {
        None
    } else {
        let ce = xa_gtyp_fn_cap_eff(fn_, st0);
        let m = (if pairp(ce) { nth(1, ce) } else { 0 });
        if (numberp(m) && (!(m == 0))) {
            vec!["eff", m, None]
        } else {
            None
        }
    }
}

/// Binds each effect variable of `evs` the call left unbound in `emap` to `eff`.
pub fn xa_gtyp_bind_ro_loop(evs: Val, eff: Val, emap: Val) -> Val {
    if evs.is_none() {
        emap
    } else if (!(xa_avl_get(head(evs), emap)).is_none()) {
        xa_gtyp_bind_ro_loop(tail(evs), eff, emap)
    } else {
        xa_gtyp_bind_ro_loop(tail(evs), eff, xa_avl_put(head(evs), eff, emap))
    }
}

/// Binds the return-only effect variables of a call to `hn` to `hn`'s own capabilities (`xa-gtyp-ret-only-eff`),
/// so `(specs ls)` of `(def (specs !e) ((ls (list i64))) -> (list (ChildSpec sym sym !e)) (!io !actors !e) ...)`
/// reads back as `(list (ChildSpec sym sym (!io !actors)))`, never as a polymorphic result passing for `!pure`.
pub fn xa_gtyp_bind_ret_only(hn: Val, rawps: Val, fneff: Val, st0: Val, emap: Val) -> Val {
    let eff = xa_gtyp_ret_only_eff(hn, rawps, fneff, st0);
    if eff.is_none() {
        emap
    } else {
        xa_gtyp_bind_ro_loop(xa_gtyp_ret_only_evars(rawps, fneff), eff, emap)
    }
}

/// Extends the skolem type map of `fn`'s body check so each return-only effect variable reads as `fn`'s own
/// capabilities (`xa-gtyp-ret-only-eff`), exactly what every call site binds it to.
pub fn xa_gtyp_ret_only_tmap(fn_: Val, rawps: Val, st0: Val, tmap: Val) -> Val {
    let fneff = (if st0.is_none() { None } else { xa_sb_get_val(concat(" ?gfneff:", fn_), st0) });
    let eff = xa_gtyp_ret_only_eff(fn_, rawps, fneff, st0);
    if eff.is_none() {
        tmap
    } else {
        xa_gtyp_ro_tmap_loop(xa_gtyp_ret_only_evars(rawps, fneff), eff, tmap)
    }
}

/// Maps the effect token `!ev` of each `ev` in `evs` to `eff` in `tmap`.
pub fn xa_gtyp_ro_tmap_loop(evs: Val, eff: Val, tmap: Val) -> Val {
    if evs.is_none() {
        tmap
    } else {
        xa_gtyp_ro_tmap_loop(tail(evs), eff, xa_avl_put(concat("!", head(evs)), eff, tmap))
    }
}

/// True when actual type `at` says nothing about the effects the structured parameter type `pt` carries: gradual
/// `any`, an unbound unification variable, the heterogeneous-slot marker, a heterogeneous literal that records no
/// element types, or a bare container name standing for any instance of `pt`. A `(Router !e)` parameter met by
/// such an argument cannot bind `!e`; leaving it unbound would charge nothing for the callbacks inside.
pub fn xa_gtyp_eff_at_unknown_p(pt: Val, at: Val) -> Val {
    if at.is_none() {
        true
    } else if (at == "__het__") {
        true
    } else if stringp(at) {
        (if ((head(pt) == "g") || (head(pt) == "m")) { xa_gtyp_gradual_compat_p(pt, at) } else { None })
    } else if (head(at) == "uv") {
        true
    } else if (head(at) == "h") {
        xa_gtyp_het_elems(at).is_none()
    } else {
        None
    }
}

/// Explicit-worklist matcher binding callee effect parameters `fneff` from instantiated param types and actual arg
/// types. Each worklist entry carries `(list pt at invp)` so nominal effect arguments and types nested inside a
/// strict invariant container (`(pid M)`) pin exact bindings in `imap`, while covariant callback occurrences collect
/// lower bounds in `emap` checked as sub-effects by `xa-gtyp-reconcile-eff-maps`.
pub fn xa_gtyp_bind_eff_work(stk: Val, fneff: Val, subst: Val, emap: Val, imap: Val) -> Val {
    if stk.is_none() {
        xa_gtyp_reconcile_eff_maps(fneff, emap, imap)
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let pt = nth(0, it);
        let at = xa_gtyp_deref(nth(1, it), subst);
        let invp = nth(2, it);
        if (pt.is_none() || pairp(pt).is_none() || (at == "nil") || (at == "__err__")) {
            xa_gtyp_bind_eff_work(rem, fneff, subst, emap, imap)
        } else {
            let tg = head(pt);
            if ((xa_str_in(tg, "eff", "fn", "?", "or")).is_none() &&
                al_truthy(&(xa_gtyp_eff_at_unknown_p(pt, at)))) {
                let res = xa_gtyp_bind_eff_unknown_pair(vec![pt], invp, fneff, subst, emap, imap);
                xa_gtyp_bind_eff_work(rem, fneff, subst, head(res), tail(res))
            } else if (pairp(at) && (head(at) == "u")) {
                xa_gtyp_bind_eff_work(cons(vec![pt, nth(1, at), invp], cons(vec![pt, nth(2, at), invp], rem)), fneff, subst, emap, imap)
            } else if ((!(tg == "or")) && al_truthy(&(xa_gtyp_or_p(at)))) {
                xa_gtyp_bind_eff_work(xa_gtyp_push_eff_one_to_all(pt, nth(1, at), invp, rem), fneff, subst, emap, imap)
            } else if ((!(tg == "?")) && pairp(at) && (head(at) == "?")) {
                xa_gtyp_bind_eff_work(cons(vec![pt, nth(1, at), invp], rem), fneff, subst, emap, imap)
            } else if (tg == "fn") {
                let pef = xa_gtyp_fn_eff(pt);
                let atfn = (pairp(at) && (head(at) == "fn"));
                let aef0 = (if al_truthy(&(atfn)) { xa_gtyp_fn_eff(at) } else { None });
                let aef = (if (pairp(aef0) && al_truthy(&(xa_gtyp_evars_has_euv_p(nth(2, aef0))))) { None } else { aef0 });
                let hasp = (if (!pef.is_none()) { xa_gtyp_evars_any_in_p(nth(2, pef), fneff) } else { None });
                let emap1 = if (invp.is_none() && al_truthy(&(hasp))) {
                    xa_gtyp_bind_eff_evars(nth(2, pef), aef, fneff, emap)
                } else {
                    emap
                };
                let imap1 = if ((!invp.is_none()) && al_truthy(&(hasp))) {
                    if (!aef.is_none()) {
                        xa_gtyp_bind_eff_evars_k(nth(2, pef), aef, fneff, imap, true)
                    } else {
                        xa_gtyp_bind_eff_inv_unk(nth(2, pef), fneff, imap)
                    }
                } else {
                    imap
                };
                if al_truthy(&(atfn)) {
                    xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(nth(1, pt), nth(1, at), true, cons(vec![nth(2, pt), nth(2, at), invp], rem)), fneff, subst, emap1, imap1)
                } else {
                    let r1 = xa_gtyp_bind_eff_unknown_pair(vec![nth(2, pt)], invp, fneff, subst, emap1, imap1);
                    let r2 = xa_gtyp_bind_eff_unknown_pair(nth(1, pt), true, fneff, subst, head(r1), tail(r1));
                    xa_gtyp_bind_eff_work(rem, fneff, subst, head(r2), tail(r2))
                }
            } else if (tg == "?") {
                if (pairp(at) && (head(at) == "?")) {
                    xa_gtyp_bind_eff_work(cons(vec![nth(1, pt), nth(1, at), invp], rem), fneff, subst, emap, imap)
                } else if (at == "nil") {
                    xa_gtyp_bind_eff_work(rem, fneff, subst, emap, imap)
                } else {
                    xa_gtyp_bind_eff_work(cons(vec![nth(1, pt), at, invp], rem), fneff, subst, emap, imap)
                }
            } else if (((tg == "g") || (tg == "m")) &&
                pairp(at) &&
                ((head(at) == "g") || (head(at) == "m")) &&
                (nth(1, pt) == nth(1, at))) {
                xa_gtyp_bind_eff_work(xa_gtyp_push_eff_g_pairs(nth(1, pt), xa_gtyp_inv_mode(nth(1, pt)), nth(2, pt), nth(2, at), invp, 0, subst, rem), fneff, subst, emap, imap)
            } else if ((tg == "g") &&
                (nth(1, pt) == "pair") &&
                (xa_list_len(nth(2, pt)) == 2) &&
                pairp(at) &&
                ((head(at) == "g") || (head(at) == "h")) &&
                (nth(1, at) == "list") &&
                pairp(nth(2, at))) {
                xa_gtyp_bind_eff_work(cons(
                    vec![nth(0, nth(2, pt)), head(nth(2, at)), invp],
                    cons(vec![nth(1, nth(2, pt)), at, invp], rem)
                ), fneff, subst, emap, imap)
            } else if ((tg == "g") &&
                (nth(1, pt) == "list") &&
                (xa_list_len(nth(2, pt)) == 1) &&
                pairp(at) &&
                (head(at) == "g") &&
                (nth(1, at) == "pair") &&
                (xa_list_len(nth(2, at)) == 2)) {
                xa_gtyp_bind_eff_work(cons(
                    vec![head(nth(2, pt)), nth(0, nth(2, at)), invp],
                    cons(vec![pt, nth(1, nth(2, at)), invp], rem)
                ), fneff, subst, emap, imap)
            } else if ((tg == "g") &&
                (nth(1, pt) == "tuple") &&
                pairp(nth(2, pt)) &&
                pairp(xa_gtyp_eff_vec_elems(at))) {
                let es = xa_gtyp_eff_vec_elems(at);
                xa_gtyp_bind_eff_work(if (xa_list_len(es) == xa_list_len(nth(2, pt))) {
                    xa_gtyp_push_eff_pairs(nth(2, pt), es, invp, rem)
                } else {
                    xa_gtyp_push_eff_all_to_one(nth(2, pt), head(es), invp, rem)
                }, fneff, subst, emap, imap)
            } else if ((tg == "g") &&
                al_truthy(&(xa_gtyp_eff_seq_tag_p(nth(1, pt)))) &&
                (xa_list_len(nth(2, pt)) == 1) &&
                pairp(xa_gtyp_eff_vec_elems(at))) {
                xa_gtyp_bind_eff_work(xa_gtyp_push_eff_one_to_all(head(nth(2, pt)), xa_gtyp_eff_vec_elems(at), invp, rem), fneff, subst, emap, imap)
            } else if (tg == "or") {
                let ats = (if (pairp(at) && (head(at) == "or")) { nth(1, at) } else { vec![at] });
                let sel = xa_gtyp_push_eff_or_ors(nth(1, pt), ats, invp, None);
                xa_gtyp_bind_eff_work(xa_rev_prepend(
                    (if sel.is_none() { xa_gtyp_push_eff_all_to_one(nth(1, pt), at, invp, None) } else { sel }),
                    rem
                ), fneff, subst, emap, imap)
            } else if ((tg == "values") && pairp(at) && (head(at) == "values")) {
                xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(nth(1, pt), nth(1, at), invp, rem), fneff, subst, emap, imap)
            } else if (tg == "vn") {
                let es = xa_gtyp_eff_vec_elems(at);
                xa_gtyp_bind_eff_work((if es.is_none() { rem } else { xa_gtyp_push_eff_one_to_all(nth(2, pt), es, invp, rem) }), fneff, subst, emap, imap)
            } else if ((tg == "eff") && al_eq(invp, sym("cov"))) {
                let defp = (pairp(at) && ((head(at) == "eff") && (xa_gtyp_evars_has_euv_p(nth(2, at))).is_none()));
                let inp = xa_gtyp_evars_any_in_p(nth(2, pt), fneff);
                xa_gtyp_bind_eff_work(rem, fneff, subst, if (al_truthy(&(defp)) && al_truthy(&(inp))) {
                    xa_gtyp_bind_eff_evars(nth(2, pt), at, fneff, emap)
                } else {
                    emap
                }, (if (at.is_none() || inp.is_none()) { imap } else { (if al_truthy(&(defp)) { imap } else { xa_gtyp_bind_eff_inv_unk(nth(2, pt), fneff, imap) }) }))
            } else if (tg == "eff") {
                xa_gtyp_bind_eff_work(rem, fneff, subst, emap, (if (at.is_none() || (xa_gtyp_evars_any_in_p(nth(2, pt), fneff)).is_none()) { imap } else { (if (pairp(at) && (head(at) == "eff") && (xa_gtyp_evars_has_euv_p(nth(2, at))).is_none()) { xa_gtyp_bind_eff_evars_k(nth(2, pt), at, fneff, imap, true) } else { xa_gtyp_bind_eff_inv_unk(nth(2, pt), fneff, imap) }) }))
            } else {
                let res = xa_gtyp_bind_eff_unknown_pair(vec![pt], invp, fneff, subst, emap, imap);
                xa_gtyp_bind_eff_work(rem, fneff, subst, head(res), tail(res))
            }
        }
    }
}

/// Instantiates rigid effect parameters `fneff` inside instantiated callee parameter types `iptypes` at a call site.
pub fn xa_gtyp_inst_eff_ptypes(pts: Val, fneff: Val, acc: Val) -> Val {
    xa_gtyp_rw_eff_list(pts, fneff, None, sym("inst"), acc)
}

/// Unwraps an optional `("p" min_gid inner)` poly-scheme wrapper when inspecting local function types.
pub fn xa_gtyp_unwrap_poly(vt: Val) -> Val {
    if (pairp(vt) && (head(vt) == "p")) {
        nth(2, vt)
    } else {
        vt
    }
}

/// Analyzes a callable argument executed by a higher-order form (`xa-try`, `spawn`, `pmap*`, `pfold`, `__xa_future`,
/// `__xa_par_run`, `funcall`/`apply`, or an effect-polymorphic callee) inside a lambda body, returning
/// `(list nstk nmask nevs)` or `nil` when the callee is dynamic/unknown (an `extern-c` name is never a builtin).
pub fn xa_gtyp_lam_eff_ho_arg(targ: Val, shad: Val, env: Val, state: Val, subst: Val, rem: Val, mask: Val, evs: Val) -> Val {
    if al_truthy(&(xa_fncap_is_inline_lam_p(targ))) {
        let lh = xa_parse_lambda_hdr(tail(targ));
        let nshad = xa_sym_set_add_list(nth(1, lh), shad);
        vec![xa_push_exprs_with(nshad, rem, nth(4, lh)), mask, evs]
    } else if symbolp(targ) {
        let tn = targ.to_string();
        if al_truthy(&(xa_sb_has_p(tn, shad))) {
            None
        } else if (!(xa_avl_get(tn, head(env))).is_none()) {
            let vt = xa_gtyp_deref(xa_gtyp_unwrap_poly(tail(xa_avl_get(tn, head(env)))), subst);
            if (pairp(vt) && (head(vt) == "fn") && (!xa_gtyp_fn_eff(vt).is_none())) {
                let ve = xa_gtyp_fn_eff(vt);
                if al_truthy(&(xa_gtyp_evars_has_euv_p(nth(2, ve)))) {
                    None
                } else {
                    vec![rem, (mask | nth(1, ve)), xa_fncap_union_caps(nth(2, ve), evs)]
                }
            } else {
                None
            }
        } else if al_truthy(&(xa_sb_has_p(tn, state[1]))) {
            if ((!(xa_sb_get_val(concat(" ?fneffdecl:", tn), state[3])).is_none()) ||
                (!(xa_fncap_callee_eff_params(tn, state[3])).is_none())) {
                None
            } else {
                let fe = xa_gtyp_fn_cap_eff(tn, state[3]);
                if fe.is_none() {
                    None
                } else {
                    vec![rem, (mask | nth(1, fe)), evs]
                }
            }
        } else if ((xa_extern_c_p(tn, state[3])).is_none() && (!xa_builtin_info(xa_bi_name(tn)).is_none())) {
            let bn = xa_bi_name(tn);
            let thk = xa_fncap_ho_kind(bn);
            if (!thk.is_none()) {
                None
            } else {
                let rc = xa_op_required_cap(bn);
                vec![rem, (if rc.is_none() { mask } else { (mask | xa_cap_one_mask(rc)) }), evs]
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Explicit-stack predicate testing whether a raw type mentions an effect var in `efdecl`, either on a nested
/// `(fn ... eff)` annotation or as the effect ARGUMENT of an effect-parameterized nominal type (`(Router !e)`);
/// missing the second form made every lambda that captures such a value look dynamic-effect.
pub fn xa_gtyp_rawt_has_evar_p(stk: Val, efdecl: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let t0 = head(stk);
        let rem = tail(stk);
        if (pairp(t0) && al_truthy(&(xa_proper_list_p(t0))) && symbolp(head(t0))) {
            let hs = string_downcase(head(t0).to_string());
            let as_ = tail(t0);
            if ((hs == "fn") && (xa_list_len(as_) == 3) && al_truthy(&(xa_proper_list_p(nth(0, as_))))) {
                let pe = xa_parse_fn_type_eff(nth(2, as_), None, None);
                if ((!pe.is_none()) && al_truthy(&(xa_fncap_any_in_list_p(nth(2, pe), efdecl)))) {
                    true
                } else {
                    xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), xa_rev_prepend(nth(0, as_), rem)), efdecl)
                }
            } else if ((hs == "fn") && (xa_list_len(as_) == 2) && al_truthy(&(xa_proper_list_p(nth(0, as_))))) {
                xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), xa_rev_prepend(nth(0, as_), rem)), efdecl)
            } else if al_truthy(&(xa_eff_list_targ_p(t0))) {
                xa_gtyp_rawt_has_evar_p(xa_rev_prepend(t0, rem), efdecl)
            } else {
                xa_gtyp_rawt_has_evar_p(xa_rev_prepend(as_, rem), efdecl)
            }
        } else {
            let ev = xa_eff_token_name(t0);
            if (stringp(ev) && al_truthy(&(xa_str_in_list_p(ev, efdecl)))) {
                true
            } else {
                xa_gtyp_rawt_has_evar_p(rem, efdecl)
            }
        }
    }
}

/// Verifies that every declared effect variable in `efdecl` occurs somewhere inside callee raw parameter types `rawps`.
pub fn xa_gtyp_rawps_cover_efdecl_p(efdecl: Val, rawps: Val) -> Val {
    if efdecl.is_none() {
        true
    } else if al_truthy(&(xa_gtyp_rawt_has_evar_p(rawps, vec![head(efdecl)]))) {
        xa_gtyp_rawps_cover_efdecl_p(tail(efdecl), rawps)
    } else {
        None
    }
}

/// Pushes `(rawp . elem)` pairs for every element of `xs` onto a poly-arg matching worklist `stk`.
pub fn xa_gtyp_lam_eff_push_one_to_all(rawp: Val, xs: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_gtyp_lam_eff_push_one_to_all(rawp, tail(xs), cons(cons(rawp, head(xs)), stk))
    }
}

/// Pushes all non-tail expressions of a non-empty `progn` onto `rem`, returning `(last-expr . new-rem)`.
pub fn xa_gtyp_lam_eff_push_progn(xs: Val, shad: Val, rem: Val) -> Val {
    if tail(xs).is_none() {
        cons(head(xs), rem)
    } else {
        xa_gtyp_lam_eff_push_progn(tail(xs), shad, cons(cons(head(xs), shad), rem))
    }
}

/// Explicit-stack folder extracting `(mask . evs)` contributed to `efdecl` from `(raw-param-type . var-type)` pairs for
/// local variables passed to top-level or nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-polymorphic params.
pub fn xa_gtyp_lam_eff_ty_fold(stk: Val, efdecl: Val, subst: Val, mask: Val, evs: Val) -> Val {
    if stk.is_none() {
        cons(mask, evs)
    } else {
        let pr = head(stk);
        let rem = tail(stk);
        let rawp = head(pr);
        let vt = xa_gtyp_deref(xa_gtyp_unwrap_poly(tail(pr)), subst);
        if (!(al_truthy(&(xa_gtyp_rawt_has_evar_p(vec![rawp], efdecl))))) {
            xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, mask, evs)
        } else if (pairp(vt) && (head(vt) == "u")) {
            xa_gtyp_lam_eff_ty_fold(cons(cons(rawp, nth(1, vt)), cons(cons(rawp, nth(2, vt)), rem)), efdecl, subst, mask, evs)
        } else if ((!xa_eff_token_name(rawp).is_none()) || al_truthy(&(xa_eff_list_targ_p(rawp)))) {
            if (pairp(vt) && (head(vt) == "eff") && (xa_gtyp_evars_has_euv_p(nth(2, vt))).is_none()) {
                xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, (mask | nth(1, vt)), xa_fncap_union_caps(nth(2, vt), evs))
            } else {
                None
            }
        } else if (!(pairp(rawp) && al_truthy(&(xa_proper_list_p(rawp))) && symbolp(head(rawp)))) {
            None
        } else {
            let hs0 = string_downcase(head(rawp).to_string());
            let hs = if ((hs0.len() > 1) && (al_at(hs0, 0) == 33)) {
                (&hs0[1..hs0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                hs0
            };
            let as_ = tail(rawp);
            if ((hs == "fn") && (xa_list_len(as_) == 3) && al_truthy(&(xa_proper_list_p(nth(0, as_))))) {
                if (!(pairp(vt) && (head(vt) == "fn"))) {
                    None
                } else {
                    let pe = xa_parse_fn_type_eff(nth(2, as_), None, None);
                    let has_out = (if (!pe.is_none()) { xa_fncap_any_in_list_p(nth(2, pe), efdecl) } else { None });
                    let has_in = xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), nth(0, as_)), efdecl);
                    let ve = xa_gtyp_fn_eff(vt);
                    if (al_truthy(&(has_out)) && (ve.is_none() || al_truthy(&(xa_gtyp_evars_has_euv_p(nth(2, ve)))))) {
                        None
                    } else {
                        let m1 = (if al_truthy(&(has_out)) { (mask | nth(1, ve)) } else { mask });
                        let e1 = (if al_truthy(&(has_out)) { xa_fncap_union_caps(nth(2, ve), evs) } else { evs });
                        if al_truthy(&(has_in)) {
                            if (!(xa_list_len(nth(0, as_)) == xa_list_len(nth(1, vt)))) {
                                None
                            } else {
                                xa_gtyp_lam_eff_ty_fold(cons(cons(nth(1, as_), nth(2, vt)), xa_gtyp_push_type_pairs(nth(0, as_), nth(1, vt), rem)), efdecl, subst, m1, e1)
                            }
                        } else {
                            xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, m1, e1)
                        }
                    }
                }
            } else if ((hs == "fn") && (xa_list_len(as_) == 2) && al_truthy(&(xa_proper_list_p(nth(0, as_))))) {
                if (pairp(vt) && (head(vt) == "fn") && (xa_list_len(nth(0, as_)) == xa_list_len(nth(1, vt)))) {
                    xa_gtyp_lam_eff_ty_fold(cons(cons(nth(1, as_), nth(2, vt)), xa_gtyp_push_type_pairs(nth(0, as_), nth(1, vt), rem)), efdecl, subst, mask, evs)
                } else {
                    None
                }
            } else if ((hs == "?") && (xa_list_len(as_) == 1)) {
                if (vt == "nil") {
                    xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, mask, evs)
                } else if (pairp(vt) && (head(vt) == "?")) {
                    xa_gtyp_lam_eff_ty_fold(cons(cons(head(as_), nth(1, vt)), rem), efdecl, subst, mask, evs)
                } else {
                    xa_gtyp_lam_eff_ty_fold(cons(cons(head(as_), vt), rem), efdecl, subst, mask, evs)
                }
            } else if ((hs == "list") && (xa_list_len(as_) == 1) && (vt == "nil")) {
                xa_gtyp_lam_eff_ty_fold(rem, efdecl, subst, mask, evs)
            } else if ((hs == "list") &&
                (xa_list_len(as_) == 1) &&
                pairp(vt) &&
                (head(vt) == "g") &&
                (nth(1, vt) == "pair") &&
                (xa_list_len(nth(2, vt)) == 2)) {
                xa_gtyp_lam_eff_ty_fold(cons(cons(head(as_), nth(0, nth(2, vt))), cons(cons(rawp, nth(1, nth(2, vt))), rem)), efdecl, subst, mask, evs)
            } else if ((hs == "vec") &&
                (xa_list_len(as_) == 1) &&
                pairp(vt) &&
                (head(vt) == "g") &&
                (nth(1, vt) == "tuple")) {
                xa_gtyp_lam_eff_ty_fold(xa_gtyp_lam_eff_push_one_to_all(head(as_), nth(2, vt), rem), efdecl, subst, mask, evs)
            } else if ((hs == "tuple") &&
                pairp(vt) &&
                (head(vt) == "g") &&
                (nth(1, vt) == "vec") &&
                pairp(xa_nth_safe(3, vt)) &&
                (xa_list_len(nth(3, vt)) == xa_list_len(as_))) {
                xa_gtyp_lam_eff_ty_fold(xa_gtyp_push_type_pairs(as_, nth(3, vt), rem), efdecl, subst, mask, evs)
            } else if (pairp(vt) && (head(vt) == "h") && pairp(xa_nth_safe(2, vt))) {
                if ((hs == nth(1, vt)) && (xa_list_len(as_) == 1)) {
                    xa_gtyp_lam_eff_ty_fold(xa_gtyp_lam_eff_push_one_to_all(head(as_), nth(2, vt), rem), efdecl, subst, mask, evs)
                } else if ((hs == "tuple") && (nth(1, vt) == "vec") && (xa_list_len(as_) == xa_list_len(nth(2, vt)))) {
                    xa_gtyp_lam_eff_ty_fold(xa_gtyp_push_type_pairs(as_, nth(2, vt), rem), efdecl, subst, mask, evs)
                } else {
                    None
                }
            } else if (pairp(vt) &&
                ((head(vt) == "g") || (head(vt) == "m")) &&
                (nth(1, vt) == hs) &&
                (xa_list_len(nth(2, vt)) == xa_list_len(as_))) {
                xa_gtyp_lam_eff_ty_fold(xa_gtyp_push_type_pairs(as_, nth(2, vt), rem), efdecl, subst, mask, evs)
            } else {
                None
            }
        }
    }
}

/// Explicit-stack worker matching call arguments against effect-polymorphic raw parameter types (including nested
/// `(? (fn ... !e))`, `(list (fn ... !e))`, `(vec ...)`, `(pair ...)`, `(tuple ...)`, and typed local vars).
pub fn xa_gtyp_lam_eff_poly_work(stk: Val, efdecl: Val, shad: Val, env: Val, state: Val, subst: Val, rem: Val, mask: Val, evs: Val) -> Val {
    if stk.is_none() {
        vec![rem, mask, evs]
    } else {
        let pr = head(stk);
        let srem = tail(stk);
        let rawp = head(pr);
        let arg = tail(pr);
        if (!(al_truthy(&(xa_gtyp_rawt_has_evar_p(vec![rawp], efdecl))))) {
            xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, cons(cons(arg, shad), rem), mask, evs)
        } else if (pairp(arg) &&
            al_truthy(&(xa_proper_list_p(arg))) &&
            symbolp(head(arg)) &&
            (head(arg).to_string() == "if") &&
            (xa_list_len(tail(arg)) == 3)) {
            xa_gtyp_lam_eff_poly_work(cons(cons(rawp, nth(2, arg)), cons(cons(rawp, nth(3, arg)), srem)), efdecl, shad, env, state, subst, cons(cons(nth(1, arg), shad), rem), mask, evs)
        } else if (pairp(arg) &&
            al_truthy(&(xa_proper_list_p(arg))) &&
            symbolp(head(arg)) &&
            (head(arg).to_string() == "progn") &&
            pairp(tail(arg))) {
            let pgr = xa_gtyp_lam_eff_push_progn(tail(arg), shad, rem);
            xa_gtyp_lam_eff_poly_work(cons(cons(rawp, head(pgr)), srem), efdecl, shad, env, state, subst, tail(pgr), mask, evs)
        } else if (!(pairp(rawp) && al_truthy(&(xa_proper_list_p(rawp))) && symbolp(head(rawp)))) {
            None
        } else {
            let hs0 = string_downcase(head(rawp).to_string());
            let hs = if ((hs0.len() > 1) && (al_at(hs0, 0) == 33)) {
                (&hs0[1..hs0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                hs0
            };
            let as_ = tail(rawp);
            let lhit = if (symbolp(arg) && (!arg.is_none()) && (xa_sb_has_p(arg.to_string(), shad)).is_none()) {
                xa_avl_get(arg.to_string(), head(env))
            } else {
                None
            };
            if ((hs == "fn") && (xa_list_len(as_) == 3) && al_truthy(&(xa_proper_list_p(nth(0, as_))))) {
                if al_truthy(&(xa_gtyp_rawt_has_evar_p(cons(nth(1, as_), nth(0, as_)), efdecl))) {
                    if lhit.is_none() {
                        None
                    } else {
                        let tr = xa_gtyp_lam_eff_ty_fold(vec![cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
                        if tr.is_none() {
                            None
                        } else {
                            xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                        }
                    }
                } else {
                    let r = xa_gtyp_lam_eff_ho_arg(arg, shad, env, state, subst, rem, mask, evs);
                    if r.is_none() {
                        None
                    } else {
                        xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, nth(0, r), nth(1, r), nth(2, r))
                    }
                }
            } else if ((hs == "?") && (xa_list_len(as_) == 1)) {
                if (arg.is_none() || (arg == vec![sym("quote"), None])) {
                    xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, mask, evs)
                } else if (!lhit.is_none()) {
                    let tr = xa_gtyp_lam_eff_ty_fold(vec![cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
                    if tr.is_none() {
                        None
                    } else {
                        xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                    }
                } else {
                    xa_gtyp_lam_eff_poly_work(cons(cons(head(as_), arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
                }
            } else if ((hs == "list") && (xa_list_len(as_) == 1)) {
                if (arg.is_none() || (arg == vec![sym("quote"), None])) {
                    xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, mask, evs)
                } else if (!lhit.is_none()) {
                    let tr = xa_gtyp_lam_eff_ty_fold(vec![cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
                    if tr.is_none() {
                        None
                    } else {
                        xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                    }
                } else if (pairp(arg) && al_truthy(&(xa_proper_list_p(arg))) && symbolp(head(arg))) {
                    let ahn = head(arg).to_string();
                    let abn = xa_bi_name(ahn);
                    if (al_truthy(&(xa_sb_has_p(ahn, shad))) ||
                        al_truthy(&(xa_sb_has_p(ahn, state[1]))) ||
                        (!(xa_avl_get(ahn, head(env))).is_none()) ||
                        al_truthy(&(xa_extern_c_p(ahn, state[3])))) {
                        None
                    } else if (abn == "list") {
                        xa_gtyp_lam_eff_poly_work(xa_gtyp_lam_eff_push_one_to_all(head(as_), tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
                    } else if ((abn == "cons") && (xa_list_len(tail(arg)) == 2)) {
                        xa_gtyp_lam_eff_poly_work(cons(cons(head(as_), nth(1, arg)), cons(cons(rawp, nth(2, arg)), srem)), efdecl, shad, env, state, subst, rem, mask, evs)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else if ((hs == "vec") && (xa_list_len(as_) == 1)) {
                if (!lhit.is_none()) {
                    let tr = xa_gtyp_lam_eff_ty_fold(vec![cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
                    if tr.is_none() {
                        None
                    } else {
                        xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                    }
                } else if (pairp(arg) && al_truthy(&(xa_proper_list_p(arg))) && symbolp(head(arg))) {
                    let ahn = head(arg).to_string();
                    let abn = xa_bi_name(ahn);
                    if ((xa_sb_has_p(ahn, shad)).is_none() &&
                        (xa_sb_has_p(ahn, state[1])).is_none() &&
                        (xa_avl_get(ahn, head(env))).is_none() &&
                        (xa_extern_c_p(ahn, state[3])).is_none() &&
                        (abn == "vec")) {
                        xa_gtyp_lam_eff_poly_work(xa_gtyp_lam_eff_push_one_to_all(head(as_), tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else if ((hs == "pair") && (xa_list_len(as_) == 2)) {
                if (!lhit.is_none()) {
                    let tr = xa_gtyp_lam_eff_ty_fold(vec![cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
                    if tr.is_none() {
                        None
                    } else {
                        xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                    }
                } else if (pairp(arg) &&
                    al_truthy(&(xa_proper_list_p(arg))) &&
                    symbolp(head(arg)) &&
                    (xa_list_len(tail(arg)) == 2)) {
                    let ahn = head(arg).to_string();
                    let abn = xa_bi_name(ahn);
                    if ((xa_sb_has_p(ahn, shad)).is_none() &&
                        (xa_sb_has_p(ahn, state[1])).is_none() &&
                        (xa_avl_get(ahn, head(env))).is_none() &&
                        (xa_extern_c_p(ahn, state[3])).is_none() &&
                        (abn == "cons")) {
                        xa_gtyp_lam_eff_poly_work(cons(cons(nth(0, as_), nth(1, arg)), cons(cons(nth(1, as_), nth(2, arg)), srem)), efdecl, shad, env, state, subst, rem, mask, evs)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else if (hs == "tuple") {
                if (!lhit.is_none()) {
                    let tr = xa_gtyp_lam_eff_ty_fold(vec![cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
                    if tr.is_none() {
                        None
                    } else {
                        xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                    }
                } else if (pairp(arg) &&
                    al_truthy(&(xa_proper_list_p(arg))) &&
                    symbolp(head(arg)) &&
                    (xa_list_len(tail(arg)) == xa_list_len(as_))) {
                    let ahn = head(arg).to_string();
                    let abn = xa_bi_name(ahn);
                    if ((xa_sb_has_p(ahn, shad)).is_none() &&
                        (xa_sb_has_p(ahn, state[1])).is_none() &&
                        (xa_avl_get(ahn, head(env))).is_none() &&
                        (xa_extern_c_p(ahn, state[3])).is_none() &&
                        (abn == "vec")) {
                        xa_gtyp_lam_eff_poly_work(xa_gtyp_push_type_pairs(as_, tail(arg), srem), efdecl, shad, env, state, subst, rem, mask, evs)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                if lhit.is_none() {
                    None
                } else {
                    let tr = xa_gtyp_lam_eff_ty_fold(vec![cons(rawp, tail(lhit))], efdecl, subst, mask, evs);
                    if tr.is_none() {
                        None
                    } else {
                        xa_gtyp_lam_eff_poly_work(srem, efdecl, shad, env, state, subst, rem, head(tr), tail(tr))
                    }
                }
            }
        }
    }
}

/// Analyzes positional call arguments to an effect-polymorphic callee inside `xa-gtyp-lam-eff-loop`, folding top-level
/// and nested (`?`, `list`, `vec`, `pair`, `tuple`, etc.) effect-variable args into `(mask, evs)` or returning `nil`.
pub fn xa_gtyp_lam_eff_poly_args(args: Val, rawps: Val, efdecl: Val, shad: Val, env: Val, state: Val, subst: Val, rem: Val, mask: Val, evs: Val) -> Val {
    xa_gtyp_lam_eff_poly_work(xa_gtyp_push_type_pairs(rawps, args, None), efdecl, shad, env, state, subst, rem, mask, evs)
}

/// Scans every thunk inside `(__xa_par_vec ...)` for `xa-gtyp-lam-eff-loop`, returning `nil` if any thunk is dynamic.
pub fn xa_gtyp_lam_eff_par_vec(elems: Val, shad: Val, env: Val, state: Val, subst: Val, rem: Val, mask: Val, evs: Val) -> Val {
    if elems.is_none() {
        vec![rem, mask, evs]
    } else {
        let r = xa_gtyp_lam_eff_ho_arg(head(elems), shad, env, state, subst, rem, mask, evs);
        if r.is_none() {
            None
        } else {
            xa_gtyp_lam_eff_par_vec(tail(elems), shad, env, state, subst, nth(0, r), nth(1, r), nth(2, r))
        }
    }
}

/// Explicit-stack fast scanner computing `("eff" mask evars)` of a lambda body under `env` and `state` (`nil` if dynamic/unknown).
pub fn xa_gtyp_lam_eff_loop(stk: Val, env: Val, state: Val, subst: Val, mask: Val, evs: Val) -> Val {
    if stk.is_none() {
        vec!["eff", mask, evs]
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let expr = head(it);
        let shad = tail(it);
        if pairp(expr).is_none() {
            xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                None
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                } else if (hn == "let") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    } else {
                        let bnds = head(args);
                        let s1 = xa_fncap_push_let_rhss(bnds, shad, rem);
                        let nshad = xa_sym_set_add_list(xa_o2_let_bnd_names(bnds, None), shad);
                        xa_gtyp_lam_eff_loop(xa_push_exprs_with(nshad, s1, tail(args)), env, state, subst, mask, evs)
                    }
                } else if (hn == "let*") {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                        xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    } else {
                        let lr = xa_fncap_push_letstar(head(args), shad, rem);
                        xa_gtyp_lam_eff_loop(xa_push_exprs_with(head(lr), tail(lr), tail(args)), env, state, subst, mask, evs)
                    }
                } else if ((hn == "mv-let") || (hn == "bind")) {
                    if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                        xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    } else {
                        let nshad = xa_sym_set_add_list(xa_pure_param_names(head(args), None), shad);
                        let s1 = cons(cons(nth(1, args), shad), xa_push_exprs_with(nshad, rem, tail(tail(args))));
                        xa_gtyp_lam_eff_loop(s1, env, state, subst, mask, evs)
                    }
                } else if (hn == "lambda") {
                    xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                } else if (hn == "cond") {
                    xa_gtyp_lam_eff_loop(xa_fncap_push_cond(args, shad, rem), env, state, subst, mask, evs)
                } else if (hn == "case") {
                    if pairp(args).is_none() {
                        xa_gtyp_lam_eff_loop(rem, env, state, subst, mask, evs)
                    } else {
                        xa_gtyp_lam_eff_loop(cons(cons(head(args), shad), xa_fncap_push_case(tail(args), shad, rem)), env, state, subst, mask, evs)
                    }
                } else if ((hn == "if") ||
                    (hn == "and") ||
                    (hn == "or") ||
                    (hn == "progn") ||
                    (hn == "values") ||
                    (hn == "with-arena") ||
                    (hn == "catch-return") ||
                    (hn == "return-val") ||
                    (hn == "__xa_while")) {
                    xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, mask, evs)
                } else if ((hn == "__xa_uniq") || (hn == "__xa_setq")) {
                    xa_gtyp_lam_eff_loop((if pairp(tail(args)) { cons(cons(nth(1, args), shad), rem) } else { rem }), env, state, subst, mask, evs)
                } else if al_truthy(&(xa_sb_has_p(hn, shad))) {
                    None
                } else if (!(xa_avl_get(hn, head(env))).is_none()) {
                    let vt = xa_gtyp_deref(xa_gtyp_unwrap_poly(tail(xa_avl_get(hn, head(env)))), subst);
                    if (pairp(vt) && (head(vt) == "fn") && (!xa_gtyp_fn_eff(vt).is_none())) {
                        let ve = xa_gtyp_fn_eff(vt);
                        if al_truthy(&(xa_gtyp_evars_has_euv_p(nth(2, ve)))) {
                            None
                        } else {
                            xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | nth(1, ve)), xa_fncap_union_caps(nth(2, ve), evs))
                        }
                    } else {
                        None
                    }
                } else if al_truthy(&(xa_sb_has_p(hn, state[1]))) {
                    let st0 = state[3];
                    let fe = xa_gtyp_fn_cap_eff(hn, st0);
                    let efdecl = xa_sb_get_val(concat(" ?fneffdecl:", hn), st0);
                    if fe.is_none() {
                        None
                    } else if efdecl.is_none() {
                        xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | nth(1, fe)), evs)
                    } else {
                        let ghit = xa_gtyp_raw_signature(hn, state);
                        let rawps = (if ghit.is_none() { None } else { head(ghit) });
                        if (ghit.is_none() ||
                            (!(xa_list_len(args) == xa_list_len(rawps))) ||
                            (!(al_truthy(&(xa_gtyp_rawps_cover_efdecl_p(efdecl, rawps)))))) {
                            None
                        } else {
                            let pr = xa_gtyp_lam_eff_poly_args(args, rawps, efdecl, shad, env, state, subst, rem, (mask | nth(1, fe)), evs);
                            if pr.is_none() {
                                None
                            } else {
                                xa_gtyp_lam_eff_loop(nth(0, pr), env, state, subst, nth(1, pr), nth(2, pr))
                            }
                        }
                    }
                } else if al_truthy(&(xa_extern_c_p(hn, state[3]))) {
                    xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | xa_cap_one_mask("ffi")), evs)
                } else {
                    let bn = xa_bi_name(hn);
                    let rc = xa_op_call_required_cap(bn, args);
                    let hk = xa_fncap_ho_kind(bn);
                    if (hk == 3) {
                        if pairp(args).is_none() {
                            None
                        } else {
                            let sr0 = xa_push_exprs_with(shad, rem, tail(args));
                            let r0 = xa_gtyp_lam_eff_ho_arg(head(args), shad, env, state, subst, sr0, mask, evs);
                            if r0.is_none() {
                                None
                            } else {
                                xa_gtyp_lam_eff_loop(nth(0, r0), env, state, subst, nth(1, r0), nth(2, r0))
                            }
                        }
                    } else if (!hk.is_none()) {
                        let hrc = xa_fncap_ho_req(hk);
                        let m0 = (if hrc.is_none() { mask } else { (mask | xa_cap_one_mask(hrc)) });
                        if (hk == 7) {
                            if (pairp(args) &&
                                tail(args).is_none() &&
                                pairp(head(args)) &&
                                symbolp(head(head(args))) &&
                                (head(head(args)).to_string() == "__xa_par_vec")) {
                                let pr = xa_gtyp_lam_eff_par_vec(tail(head(args)), shad, env, state, subst, rem, m0, evs);
                                if pr.is_none() {
                                    None
                                } else {
                                    xa_gtyp_lam_eff_loop(nth(0, pr), env, state, subst, nth(1, pr), nth(2, pr))
                                }
                            } else {
                                None
                            }
                        } else if (hk == 5) {
                            if (pairp(args) && pairp(tail(args))) {
                                let sr0 = xa_push_exprs_with(shad, rem, tail(tail(args)));
                                let r0 = xa_gtyp_lam_eff_ho_arg(head(args), shad, env, state, subst, sr0, m0, evs);
                                if r0.is_none() {
                                    None
                                } else {
                                    let r1 = xa_gtyp_lam_eff_ho_arg(nth(1, args), shad, env, state, subst, nth(0, r0), nth(1, r0), nth(2, r0));
                                    if r1.is_none() {
                                        None
                                    } else {
                                        xa_gtyp_lam_eff_loop(nth(0, r1), env, state, subst, nth(1, r1), nth(2, r1))
                                    }
                                }
                            } else {
                                None
                            }
                        } else {
                            if pairp(args).is_none() {
                                None
                            } else {
                                let sr0 = xa_push_exprs_with(shad, rem, tail(args));
                                let r0 = xa_gtyp_lam_eff_ho_arg(head(args), shad, env, state, subst, sr0, m0, evs);
                                if r0.is_none() {
                                    None
                                } else {
                                    xa_gtyp_lam_eff_loop(nth(0, r0), env, state, subst, nth(1, r0), nth(2, r0))
                                }
                            }
                        }
                    } else if (!rc.is_none()) {
                        xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, (mask | xa_cap_one_mask(rc)), evs)
                    } else {
                        xa_gtyp_lam_eff_loop(xa_push_exprs_with(shad, rem, args), env, state, subst, mask, evs)
                    }
                }
            }
        }
    }
}

/// Computes the static capability effect `("eff" mask evars)` of a lambda body (or `nil` if it performs dynamic calls).
pub fn xa_gtyp_lam_eff_body(body: Val, env: Val, state: Val, subst: Val) -> Val {
    xa_gtyp_lam_eff_loop(xa_push_exprs_with(None, None, body), env, state, subst, 0, None)
}

/// Validates an inline surface type annotation inside a `lambda`/`bind`/`mv-let` against `st0`, function type params, and effect vars.
pub fn xa_gtyp_validate_body_type(rawt: Val, state: Val) -> Val {
    let curfn = state[0];
    let st0 = state[3];
    let fntps = xa_sb_get_val(concat(" ?gfntp:", curfn), st0);
    let tpset = (if fntps.is_none() { None } else { xa_str_list_to_avl(fntps, None) });
    let fneff = xa_sb_get_val(concat(" ?gfneff:", curfn), st0);
    let effset = (if fneff.is_none() { None } else { xa_str_list_to_avl(fneff, None) });
    let _v1 = xa_norm_type_validate_loop(vec![cons(rawt, None)], st0, true, tpset, true);
    xa_validate_fn_type_effs(vec![rawt], effset)
}

/// `xa-gtyp-validate-body-type` for a `lambda` parameter or `bind`/`mv-let` binder, where `(values ...)` is never valid.
pub fn xa_gtyp_validate_binder_type(rawt: Val, state: Val) -> Val {
    let _vchk = xa_chk_not_values_type(rawt);
    xa_gtyp_validate_body_type(rawt, state)
}

/// Allocates parameter bindings for a `(lambda rawps ...)`: typed params use their declared types,
/// while untyped params allocate fresh UVs (or raise under `--strict-types` when `check-strict` is set).
pub fn xa_gtyp_alloc_lam_params(rawps: Val, env: Val, gid: Val, acc: Val, state: Val, check_strict: Val) -> Val {
    if rawps.is_none() {
        vec![env, reverse(acc), gid]
    } else {
        let p = head(rawps);
        let st0 = state[3];
        let strict_p = if al_truthy(&(check_strict)) {
            ((!st0.is_none()) && (!(xa_sb_get_val(" ?strict_tc", st0)).is_none()))
        } else {
            None
        };
        if al_truthy(&(xa_rest_marker_p(p))) {
            let _rok = xa_chk_rest_tail_type(tail(rawps));
            let rp = (if pairp(tail(rawps)) { head(tail(rawps)) } else { None });
            if rp.is_none() {
                vec![env, reverse(acc), gid]
            } else if pairp(rp) {
                xa_gtyp_alloc_lam_params(tail(rawps), env, gid, acc, state, check_strict)
            } else {
                let lt = vec!["g", "list", vec![None]];
                xa_gtyp_alloc_lam_params(tail(tail(rawps)), xa_gtyp_env_put(rp.to_string(), lt, env), gid, cons(lt, acc), state, check_strict)
            }
        } else if pairp(p) {
            let nm = head(p).to_string();
            let rawt = nth(1, p);
            let _v = xa_gtyp_validate_binder_type(rawt, state);
            let pt = xa_gtyp_raw_eval(rawt, state[7], st0, None);
            xa_gtyp_alloc_lam_params(tail(rawps), xa_gtyp_env_put(nm, pt, env), gid, cons(pt, acc), state, check_strict)
        } else {
            let nm = p.to_string();
            if al_truthy(&(strict_p)) {
                panic!("{}", concat("Strict type error in ", concat(state[0], concat(": untyped lambda parameter ", nm))));
            } else {
                let uv = vec!["uv", gid];
                xa_gtyp_alloc_lam_params(tail(rawps), xa_gtyp_env_put(nm, uv, env), (gid + 1), cons(uv, acc), state, check_strict)
            }
        }
    }
}

/// Binds `lambda` parameters against expected `(fn (fps...) ...)` parameter types, checking explicit annotations
/// contravariantly (`expected <: declared`) and enforcing `--strict-types` when expected param is `any`.
pub fn xa_gtyp_bind_lam_expected(rawps: Val, fps: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if (rawps.is_none() || fps.is_none()) {
        cons(env, dyn_)
    } else {
        let p = head(rawps);
        let fp = head(fps);
        let st0 = state[3];
        let strict_p = ((!st0.is_none()) && (!(xa_sb_get_val(" ?strict_tc", st0)).is_none()));
        if al_truthy(&(xa_rest_marker_p(p))) {
            xa_gtyp_bind_lam_expected(tail(rawps), fps, env, state, dyn_)
        } else if pairp(p) {
            let nm = head(p).to_string();
            let rawt = nth(1, p);
            let _v = xa_gtyp_validate_binder_type(rawt, state);
            let pt = xa_gtyp_raw_eval(rawt, state[7], st0, None);
            let ur = xa_gtyp_unify_one(fp, pt, dyn_);
            if al_truthy(&(head(ur))) {
                xa_gtyp_bind_lam_expected(tail(rawps), tail(fps), xa_gtyp_env_put(nm, pt, env), state, tail(ur))
            } else {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": lambda parameter ", concat(nm, concat(" declared ", concat(xa_gtyp_fmt_eval(pt, head(dyn_), None), concat(" incompatible with expected ", xa_gtyp_fmt_eval(fp, head(dyn_), None)))))))));
            }
        } else {
            let nm = p.to_string();
            let dfp = xa_gtyp_deref(fp, head(dyn_));
            if (al_truthy(&(strict_p)) && dfp.is_none()) {
                panic!("{}", concat("Strict type error in ", concat(state[0], concat(": untyped lambda parameter ", nm))));
            } else {
                xa_gtyp_bind_lam_expected(tail(rawps), tail(fps), xa_gtyp_env_put(nm, fp, env), state, dyn_)
            }
        }
    }
}

/// Binds `mv-let`/`bind` variables slot-by-slot against `ts` (`nil` pads extra untyped slots), validating explicit
/// annotations and unifying each annotated slot against its produced type.
pub fn xa_gtyp_bind_mvlet_slots(vars: Val, ts: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if vars.is_none() {
        cons(env, dyn_)
    } else {
        let v = head(vars);
        let nm = xa_chk_binder_name(v).to_string();
        let st = (if pairp(ts) { head(ts) } else { "nil" });
        let rts = (if pairp(ts) { tail(ts) } else { None });
        let st0 = state[3];
        if pairp(v) {
            let rawt = nth(1, v);
            let _v = xa_gtyp_validate_binder_type(rawt, state);
            let declt = xa_gtyp_raw_eval(rawt, state[7], st0, None);
            if (declt.is_none() || (st == "__err__")) {
                xa_gtyp_bind_mvlet_slots(tail(vars), rts, xa_gtyp_env_put(nm, declt, env), state, dyn_)
            } else {
                let ur = xa_gtyp_unify_one(st, declt, dyn_);
                if al_truthy(&(head(ur))) {
                    let dyn1 = tail(ur);
                    xa_gtyp_bind_mvlet_slots(tail(vars), rts, xa_gtyp_env_put(nm, xa_gtyp_resolve_eval(declt, head(dyn1), None), env), state, dyn1)
                } else {
                    panic!("{}", concat("Type error in ", concat(state[0], concat(": bind variable ", concat(nm, concat(" expected ", concat(xa_gtyp_fmt_eval(declt, head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(st, head(dyn_), None)))))))));
                }
            }
        } else {
            xa_gtyp_bind_mvlet_slots(tail(vars), rts, xa_gtyp_env_put(nm, (if (st == "__err__") { None } else { xa_gtyp_resolve_eval(st, head(dyn_), None) }), env), state, dyn_)
        }
    }
}

/// Binds `mv-let`/`bind` variables when the producer type `prod` is unknown (`any`/`"__err__"`/`"uv"`), validating
/// any explicit annotations and binding unannotated variables to `nil`. Effects are erased at runtime, so a binder
/// annotated with a definite effect claim (`(r (Router !pure))`) never accepts a producer of unknown type.
pub fn xa_gtyp_bind_mvlet_any(vars: Val, prod: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if vars.is_none() {
        cons(env, dyn_)
    } else {
        let v = head(vars);
        let nm = xa_chk_binder_name(v).to_string();
        let st0 = state[3];
        if pairp(v) {
            let rawt = nth(1, v);
            let _v = xa_gtyp_validate_binder_type(rawt, state);
            let declt = xa_gtyp_raw_eval(rawt, state[7], st0, None);
            let _c = if ((!(prod == "__err__")) && al_truthy(&(xa_gtyp_eff_cast_bad_p(declt, head(dyn_))))) {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": bind/mv-let binder ", concat(nm, concat(" expected ", concat(xa_gtyp_fmt_eval(declt, head(dyn_), None), ", got any")))))))
            } else {
                true
            };
            xa_gtyp_bind_mvlet_any(tail(vars), prod, xa_gtyp_env_put(nm, declt, env), state, dyn_)
        } else {
            xa_gtyp_bind_mvlet_any(tail(vars), prod, xa_gtyp_env_put(nm, None, env), state, dyn_)
        }
    }
}

/// Type-checks `mv-let`/`bind` binders against producer type `pt`, enforcing slot arity on typed `bind`, declared
/// `-> (values ...)`, and `--strict-types` while keeping legacy untyped nil-padding semantics intact.
pub fn xa_gtyp_bind_mvlet(vars: Val, pt: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let dpt = xa_gtyp_deref(pt, head(dyn_));
    let nvars = xa_list_len(vars);
    let has_ann = xa_pure_typed_binder_p(vars);
    let st0 = state[3];
    let strict_p = ((!st0.is_none()) && (!(xa_sb_get_val(" ?strict_tc", st0)).is_none()));
    if (pairp(dpt) && (head(dpt) == "values")) {
        let ts = nth(1, dpt);
        let nts = xa_list_len(ts);
        let expl = (!(xa_nth_safe(2, dpt)).is_none());
        if ((!(nvars == nts)) && (al_truthy(&(has_ann)) || al_truthy(&(strict_p)) || al_truthy(&(expl)))) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": bind/mv-let expected ", concat(nvars.to_string(), concat(" values, got ", nts.to_string()))))));
        } else {
            xa_gtyp_bind_mvlet_slots(vars, ts, env, state, dyn_)
        }
    } else if (dpt.is_none() || (dpt == "__err__") || (pairp(dpt) && (head(dpt) == "uv"))) {
        if ((nvars == 1) && pairp(dpt) && (head(dpt) == "uv") && pairp(head(vars))) {
            xa_gtyp_bind_mvlet_slots(vars, vec![dpt], env, state, dyn_)
        } else {
            xa_gtyp_bind_mvlet_any(vars, dpt, env, state, dyn_)
        }
    } else if (nvars == 1) {
        xa_gtyp_bind_mvlet_slots(vars, vec![dpt], env, state, dyn_)
    } else if (al_truthy(&(has_ann)) || al_truthy(&(strict_p))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": bind/mv-let expected ", concat(nvars.to_string(), concat(" values, got single value ", xa_gtyp_fmt_eval(dpt, head(dyn_), None)))))));
    } else {
        xa_gtyp_bind_mvlet_slots(vars, vec![dpt], env, state, dyn_)
    }
}

/// Looks up a raw signature without constructing a prefixed string at each call or function reference.
pub fn xa_gtyp_raw_signature(nm: Val, state: Val) -> Val {
    xa_sb_get_val(nm, state[9])
}

/// Infers a first-class function type `("fn" params ret [eff])` for a top-level function or builtin reference.
pub fn xa_gtyp_fn_ref_type(nm: Val, state: Val, dyn_: Val) -> Val {
    let funs = state[1];
    let ft2 = state[2];
    let st0 = state[3];
    let grtbl = state[5];
    let frec = xa_sb_get_val(nm, funs);
    let ghit = xa_gtyp_raw_signature(nm, state);
    let fhit = xa_sb_get_val(nm, ft2);
    let grhit0 = xa_sb_get_val(nm, grtbl);
    let grw = xa_gtyp_widened_p(grhit0);
    let grhit = (if al_truthy(&(grw)) { None } else { grhit0 });
    let feff = xa_gtyp_fn_cap_eff(nm, st0);
    if ((!ghit.is_none()) && (!al_truthy(&(xa_gtyp_rawsig_untyped_p(ghit))))) {
        let rawps = head(ghit);
        let rawret = tail(ghit);
        let fntps = xa_sb_get_val(concat(" ?gfntp:", nm), st0);
        let fneff = xa_sb_get_val(concat(" ?gfneff:", nm), st0);
        let fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn_));
        let alltp = xa_sb_get_val(" ?all_tparams", st0);
        let fr = xa_gtyp_fresh_tmap_loop(vec![rawps, rawret], alltp, head(fr0), tail(fr0));
        let tmap1 = head(fr);
        let gid1 = tail(fr);
        let subst1 = head(xa_gtyp_eff_tp_note_ref(nm, xa_gtyp_tmap_names(tmap1), tmap1, state, dyn_));
        let iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None);
        let iptypes = (if fneff.is_none() { iptypes0 } else { xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None) });
        let feff1 = if fneff.is_none() {
            feff
        } else {
            xa_gtyp_eff_subst_one(feff, fneff, None, sym("erase"), None)
        };
        if (!rawret.is_none()) {
            let iret0 = xa_gtyp_raw_eval(rawret, tmap1, st0, None);
            let iret = if fneff.is_none() {
                iret0
            } else {
                xa_gtyp_rw_eff_eval(iret0, fneff, None, sym("erase"), None)
            };
            cons(xa_gtyp_mk_fn(iptypes, iret, feff1), cons(subst1, gid1))
        } else if (!grhit.is_none()) {
            let ufr = xa_gtyp_fresh_uvs_eval(grhit, tmap1, None, None, gid1);
            let iret = if fneff.is_none() {
                nth(0, ufr)
            } else {
                xa_gtyp_rw_eff_eval(nth(0, ufr), fneff, None, sym("erase"), None)
            };
            cons(xa_gtyp_mk_fn(iptypes, iret, feff1), cons(subst1, nth(2, ufr)))
        } else if al_truthy(&(grw)) {
            cons(xa_gtyp_mk_fn(iptypes, None, feff1), cons(subst1, gid1))
        } else {
            let rbase = (if fhit.is_none() { None } else { xa_gtyp_norm_base(tail(fhit)) });
            let iret = (if al_truthy(&(xa_typ_stypes_generic_p(rbase, st0))) { None } else { rbase });
            cons(xa_gtyp_mk_fn(iptypes, iret, feff1), cons(subst1, gid1))
        }
    } else if ((!fhit.is_none()) && (!al_truthy(&(xa_gtyp_fhit_untyped_p(fhit))))) {
        let ptypes = xa_gtyp_norm_list(head(fhit), None);
        if (!grhit.is_none()) {
            let ufr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn_));
            cons(xa_gtyp_mk_fn(ptypes, nth(0, ufr), feff), cons(head(dyn_), nth(2, ufr)))
        } else if al_truthy(&(grw)) {
            cons(xa_gtyp_mk_fn(ptypes, None, feff), dyn_)
        } else {
            let rbase = xa_gtyp_norm_base(tail(fhit));
            let iret = (if al_truthy(&(xa_typ_stypes_generic_p(rbase, st0))) { None } else { rbase });
            cons(xa_gtyp_mk_fn(ptypes, iret, feff), dyn_)
        }
    } else if (!frec.is_none()) {
        if ((!grhit.is_none()) && (!(grhit == "fn"))) {
            let ptypes = xa_gtyp_mk_nils(nth(1, frec), None);
            let ufr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn_));
            cons(xa_gtyp_mk_fn(ptypes, nth(0, ufr), feff), cons(head(dyn_), nth(2, ufr)))
        } else {
            cons(xa_gtyp_mk_fn(xa_gtyp_mk_nils(nth(1, frec), None), None, feff), dyn_)
        }
    } else {
        let bi = xa_bi_name(nm);
        let binfo = xa_builtin_info(bi);
        if binfo.is_none() {
            cons(None, dyn_)
        } else if (head(binfo) < 0) {
            cons("fn", dyn_)
        } else {
            let ar = head(binfo);
            let ps = xa_gtyp_bi_arg_types(bi, ar, 0, None);
            let rt = xa_gtyp_norm_base(xa_typ_builtin_ret(bi, ar));
            let rc = xa_op_required_cap(bi);
            let beff = if (!xa_fncap_ho_kind(bi).is_none()) {
                None
            } else {
                vec!["eff", (if rc.is_none() { 0 } else { xa_cap_one_mask(rc) }), None]
            };
            cons(xa_gtyp_mk_fn(ps, rt, beff), dyn_)
        }
    }
}

/// Verifies that calling a function value with declared effect `feff` is permitted by the enclosing function's declared caps and effect vars.
pub fn xa_gtyp_chk_call_eff_allowed(callee: Val, feff: Val, state: Val) -> Val {
    let curfn = state[0];
    let st0 = state[3];
    if (feff.is_none() || st0.is_none() || (curfn == "<top>") || al_truthy(&(state[6]))) {
        true
    } else {
        let globs = xa_sb_get_val(" ?xfglobs", st0);
        let dhit = (if globs.is_none() { None } else { xa_sb_get(concat(" ?xd ", string_downcase(curfn)), globs) });
        if dhit.is_none() {
            true
        } else {
            let dmask = tail(dhit);
            if (!((dmask & 256) == 0)) {
                true
            } else {
                let efdecl = xa_sb_get_val(concat(" ?fneffdecl:", curfn), st0);
                let allowed = vec!["eff", dmask, efdecl];
                if al_truthy(&(xa_gtyp_eff_sub_p(feff, allowed))) {
                    true
                } else {
                    panic!("{}", concat("Capability error in ", concat(curfn, concat(": calling ", concat(callee, concat(" requires effect ", concat(xa_gtyp_fmt_eff(feff), concat(" not declared on ", curfn))))))));
                }
            }
        }
    }
}

/// Effect parameters of the function being checked. They are rigid inside its body, so a call through a callback
/// typed with one is charged that very variable instead of instantiating it from the call's own arguments (which
/// would let `(funcall (R2-h x) pure-router)` read `x`'s `!e` as `!pure`).
pub fn xa_gtyp_scope_evars(state: Val) -> Val {
    let st0 = state[3];
    if st0.is_none() {
        None
    } else {
        xa_sb_get_val(concat(" ?gfneff:", state[0]), st0)
    }
}

/// Checks a higher-order call (`funcall`, local fn variable, or direct expression call) against a callee type: exact
/// arity for every `("fn" ...)` term, argument types (fitting list/vector literals as direct calls do via
/// `xa-gtyp-lit-args`), effect bounds, and bidirectional checking of literal lambda arguments.
pub fn xa_gtyp_call_fn_type(callee: Val, ftype: Val, arg_vals: Val, args_orig: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let ft = xa_gtyp_deref(ftype, head(dyn_));
    if (ft.is_none() || (ft == "fn") || (ft == "__err__")) {
        let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
        cons(None, dyn_)
    } else if (pairp(ft) && (head(ft) == "fn")) {
        let fps = nth(1, ft);
        let fret = nth(2, ft);
        let feff = xa_gtyp_fn_eff(ft);
        let want = xa_list_len(fps);
        let got = xa_list_len(arg_vals);
        if (!(want == got)) {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": call to ", concat(callee, concat(" expects ", concat(want.to_string(), concat((if (want == 1) { " argument, got " } else { " arguments, got " }), got.to_string()))))))));
        } else {
            let evs = xa_gtyp_evars_minus((if feff.is_none() { None } else { nth(2, feff) }), xa_gtyp_scope_evars(state), None);
            let has_ev = pairp(evs);
            let fps1 = (if al_truthy(&(has_ev)) { xa_gtyp_inst_eff_ptypes(fps, evs, None) } else { fps });
            let la = xa_gtyp_lit_args(args_orig, arg_vals, fps1, env, state, dyn_, None);
            let dyn1 = xa_gtyp_chk_arg_pairs(callee, head(la), fps1, state, tail(la));
            let _bs = xa_gtyp_chk_bot_sinks(callee, head(la), fps1, state, dyn1);
            let _sl = xa_gtyp_chk_strict_lam_args(args_orig, fps1, state, dyn1);
            let dyn2 = xa_gtyp_refine_lambda_args(callee, args_orig, arg_vals, fps1, env, state, dyn1);
            let emap = if al_truthy(&(has_ev)) {
                xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(fps, arg_vals, None, None), evs, head(dyn2), None, None)
            } else {
                None
            };
            let feff2 = (if emap.is_none() { feff } else { xa_gtyp_eff_subst_one(feff, evs, emap, sym("subst"), None) });
            let _efok = xa_gtyp_chk_call_eff_allowed(callee, feff2, state);
            let fret2 = (if emap.is_none() { fret } else { xa_gtyp_rw_eff_eval(fret, evs, emap, sym("substt"), None) });
            cons(xa_gtyp_resolve_eval(fret2, head(dyn2), None), dyn2)
        }
    } else if (pairp(ft) && (head(ft) == "uv")) {
        let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
        let gid = tail(dyn_);
        let ruv = vec!["uv", gid];
        let dyn1 = cons(head(dyn_), (gid + 1));
        let ur = xa_gtyp_unify_one(ft, vec!["fn", arg_vals, ruv], dyn1);
        if al_truthy(&(head(ur))) {
            cons(xa_gtyp_resolve_eval(ruv, head(tail(ur)), None), tail(ur))
        } else {
            cons(None, dyn1)
        }
    } else {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": cannot call non-function ", concat(callee, concat(" of type ", xa_gtyp_fmt_eval(ft, head(dyn_), None)))))));
    }
}

/// Counts occurrences of an unbound unification variable `uid` across a worklist of type terms.
pub fn xa_gtyp_count_uv(uid: Val, stk: Val, subst: Val, cnt: Val) -> Val {
    if stk.is_none() {
        cnt
    } else {
        let t0 = xa_gtyp_deref(head(stk), subst);
        let rem = tail(stk);
        if (pairp(t0) && (head(t0) == "uv")) {
            xa_gtyp_count_uv(uid, rem, subst, (if (nth(1, t0) == uid) { (cnt + 1) } else { cnt }))
        } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m"))) {
            let s1 = xa_rev_prepend(nth(2, t0), rem);
            let lits = xa_nth_safe(3, t0);
            let s2 = (if pairp(lits) { xa_rev_prepend(lits, s1) } else { s1 });
            xa_gtyp_count_uv(uid, s2, subst, cnt)
        } else if (pairp(t0) && (head(t0) == "h")) {
            let lits = xa_nth_safe(2, t0);
            xa_gtyp_count_uv(uid, (if pairp(lits) { xa_rev_prepend(lits, rem) } else { rem }), subst, cnt)
        } else if (pairp(t0) && (head(t0) == "values")) {
            xa_gtyp_count_uv(uid, xa_rev_prepend(nth(1, t0), rem), subst, cnt)
        } else if al_truthy(&(xa_gtyp_or_p(t0))) {
            xa_gtyp_count_uv(uid, xa_rev_prepend(nth(1, t0), rem), subst, cnt)
        } else if (pairp(t0) && (head(t0) == "?")) {
            xa_gtyp_count_uv(uid, cons(nth(1, t0), rem), subst, cnt)
        } else if (pairp(t0) && (head(t0) == "u")) {
            xa_gtyp_count_uv(uid, cons(nth(1, t0), cons(nth(2, t0), rem)), subst, cnt)
        } else if (pairp(t0) && (head(t0) == "fn")) {
            xa_gtyp_count_uv(uid, cons(nth(2, t0), xa_rev_prepend(nth(1, t0), rem)), subst, cnt)
        } else if al_truthy(&(xa_gtyp_vn_p(t0))) {
            xa_gtyp_count_uv(uid, cons(nth(2, t0), rem), subst, cnt)
        } else {
            xa_gtyp_count_uv(uid, rem, subst, cnt)
        }
    }
}

/// Widens unconstrained, disconnected lambda-parameter UVs (count == 1) to `nil` (`any`) for gradual interop.
pub fn xa_gtyp_clean_orphan_uvs(puvs: Val, rparams: Val, allterms: Val, subst: Val, acc: Val) -> Val {
    if (puvs.is_none() || rparams.is_none()) {
        reverse(acc)
    } else {
        let ou = head(puvs);
        let rp = head(rparams);
        if (pairp(ou) &&
            (head(ou) == "uv") &&
            pairp(rp) &&
            (head(rp) == "uv") &&
            (nth(1, ou) == nth(1, rp)) &&
            (xa_gtyp_count_uv(nth(1, ou), allterms, subst, 0) == 1)) {
            xa_gtyp_clean_orphan_uvs(tail(puvs), tail(rparams), allterms, subst, cons(None, acc))
        } else {
            xa_gtyp_clean_orphan_uvs(tail(puvs), tail(rparams), allterms, subst, cons(rp, acc))
        }
    }
}

/// Checks whether a `(lambda ...)` expression has any unannotated parameter, returning the first such name or `nil`.
pub fn xa_gtyp_first_untyped_param(rawps: Val) -> Val {
    if rawps.is_none() {
        None
    } else if al_truthy(&(xa_rest_marker_p(head(rawps)))) {
        xa_gtyp_first_untyped_param(tail(rawps))
    } else if symbolp(head(rawps)) {
        head(rawps).to_string()
    } else {
        xa_gtyp_first_untyped_param(tail(rawps))
    }
}

/// Finds the first unannotated parameter in `rawps` whose corresponding expected type in `fps` is `any` or an unbound UV.
pub fn xa_gtyp_first_unconcrete_param(rawps: Val, fps: Val, subst: Val) -> Val {
    if rawps.is_none() {
        None
    } else if symbolp(head(rawps)) {
        let ft = (if pairp(fps) { xa_gtyp_deref(head(fps), subst) } else { None });
        if (ft.is_none() || (pairp(ft) && (head(ft) == "uv"))) {
            head(rawps).to_string()
        } else {
            xa_gtyp_first_unconcrete_param(tail(rawps), (if pairp(fps) { tail(fps) } else { None }), subst)
        }
    } else {
        xa_gtyp_first_unconcrete_param(tail(rawps), (if pairp(fps) { tail(fps) } else { None }), subst)
    }
}

/// Dereferences `t0` and strips one or more enclosing `("?" ...)` optional wrappers for bidirectional checking.
pub fn xa_gtyp_unwrap_opt(t0: Val, subst: Val) -> Val {
    let d = xa_gtyp_deref(t0, subst);
    if (pairp(d) && (head(d) == "?")) {
        xa_gtyp_unwrap_opt(nth(1, d), subst)
    } else {
        d
    }
}

/// Enforces under `--strict-types` that any inline `(lambda ...)` call argument without concrete `(fn (E ...) R)`
/// expected parameter types cannot omit explicit parameter type annotations.
pub fn xa_gtyp_chk_strict_lam_args(args_orig: Val, exps: Val, state: Val, dyn_: Val) -> Val {
    if (state[10].is_none() || args_orig.is_none()) {
        true
    } else {
        let ao = head(args_orig);
        let et = (if pairp(exps) { xa_gtyp_unwrap_opt(head(exps), head(dyn_)) } else { None });
        let rexp = (if pairp(exps) { tail(exps) } else { None });
        if (pairp(ao) && symbolp(head(ao)) && (head(ao).to_string() == "lambda") && pairp(tail(ao))) {
            let rawps = nth(1, ao);
            let bad = if (pairp(et) && (head(et) == "fn") && (xa_list_len(rawps) == xa_list_len(nth(1, et)))) {
                xa_gtyp_first_unconcrete_param(rawps, nth(1, et), head(dyn_))
            } else {
                xa_gtyp_first_untyped_param(rawps)
            };
            if (!bad.is_none()) {
                panic!("{}", concat("Strict type error in ", concat(state[0], concat(": untyped lambda parameter ", bad))));
            } else {
                xa_gtyp_chk_strict_lam_args(tail(args_orig), rexp, state, dyn_)
            }
        } else {
            xa_gtyp_chk_strict_lam_args(tail(args_orig), rexp, state, dyn_)
        }
    }
}

/// Unconditionally re-checks literal `(lambda ...)` call arguments against resolved expected parameter and return types
/// (supporting optional typed lambda params and `-> RetType`); also re-checks branch expressions with tail lambdas.
pub fn xa_gtyp_refine_lambda_args(hn: Val, args_orig: Val, arg_vals: Val, exps: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if (args_orig.is_none() || arg_vals.is_none() || exps.is_none()) {
        dyn_
    } else {
        let ao = head(args_orig);
        let et = (if pairp(ao) { xa_gtyp_unwrap_opt(head(exps), head(dyn_)) } else { None });
        if (pairp(et) &&
            (head(et) == "fn") &&
            pairp(ao) &&
            symbolp(head(ao)) &&
            (head(ao).to_string() == "lambda") &&
            pairp(tail(ao)) &&
            pairp(tail(tail(ao))) &&
            (xa_list_len(nth(1, ao)) == xa_list_len(nth(1, et)))) {
            let lh = xa_parse_lambda_hdr(tail(ao));
            let rawps = nth(0, lh);
            let hasret = nth(2, lh);
            let rawret = nth(3, lh);
            let lbody = nth(4, lh);
            let fps = xa_gtyp_resolve_list(nth(1, et), head(dyn_), None);
            let fret = xa_gtyp_deref(nth(2, et), head(dyn_));
            let br = xa_gtyp_bind_lam_expected(rawps, fps, env, state, dyn_);
            let nenv = head(br);
            let dyn0 = tail(br);
            if al_truthy(&(hasret)) {
                let _rv = xa_gtyp_validate_body_type(rawret, state);
                let declret = xa_gtyp_raw_eval(rawret, state[7], state[3], None);
                let dyn1 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, declret, None), state, dyn0);
                if fret.is_none() {
                    xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1)
                } else {
                    let ur = xa_gtyp_compat_one(declret, fret, dyn1);
                    if al_truthy(&(head(ur))) {
                        xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, tail(ur))
                    } else {
                        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected return ", concat(xa_gtyp_fmt_eval(fret, head(dyn1), None), concat(", got ", xa_gtyp_fmt_eval(declret, head(dyn1), None)))))))));
                    }
                }
            } else if ((!fret.is_none()) && (!(pairp(fret) && (head(fret) == "uv")))) {
                let dyn1 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, fret, None), state, dyn0);
                xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1)
            } else {
                let er = xa_gtyp_eval(xa_mac_mk_progn(lbody), nenv, None, state, dyn0);
                let tr = head(er);
                let dyn1 = tail(er);
                if (tr.is_none() || (tr == "__err__") || fret.is_none()) {
                    xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, if (tr.is_none() && (!fret.is_none())) {
                        cons(xa_gtyp_absorb_unk_deep(fret, head(dyn1)), tail(dyn1))
                    } else {
                        dyn1
                    })
                } else {
                    let ur = xa_gtyp_compat_one(tr, fret, dyn1);
                    if al_truthy(&(head(ur))) {
                        xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, tail(ur))
                    } else {
                        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(hn, concat(" expected return ", concat(xa_gtyp_fmt_eval(fret, head(dyn1), None), concat(", got ", xa_gtyp_fmt_eval(tr, head(dyn1), None)))))))));
                    }
                }
            }
        } else if (pairp(et) &&
            (head(et) == "fn") &&
            pairp(ao) &&
            al_truthy(&(xa_gtyp_tail_lambda_p(vec![ao]))) &&
            al_truthy(&(xa_gtyp_fn_has_concrete_p(et, head(dyn_))))) {
            let dyn1 = xa_gtyp_chk_loop(vec![vec![ao, env, xa_gtyp_resolve_eval(et, head(dyn_), None)]], state, dyn_);
            xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn1)
        } else {
            xa_gtyp_refine_lambda_args(hn, tail(args_orig), tail(arg_vals), tail(exps), env, state, dyn_)
        }
    }
}

/// Rejects a parallel worker (a `pmap`/`pmap-vec`/`pfold` callable, a `par-let` thunk or a `future` body) whose type
/// `wt` carries a definite effect other than `!pure`. Workers run on other threads with no capability at all, so an
/// effect a worker body performs, such as the instantiated `!io` of `(dispatch r x)` on an `(Router !io)`, is an
/// error rather than a charge on the enclosing function. An unknown effect is left to the capability pass.
pub fn xa_gtyp_chk_worker_pure(hn: Val, wt: Val, state: Val, dyn_: Val) -> Val {
    let ft = xa_gtyp_deref(wt, head(dyn_));
    xa_gtyp_chk_worker_eff(hn, (if (pairp(ft) && (head(ft) == "fn")) { xa_gtyp_fn_eff(ft) } else { None }), state)
}

/// `xa-gtyp-chk-worker-pure` for a worker whose static effect `ef` is already known (`nil` when unknown).
pub fn xa_gtyp_chk_worker_eff(hn: Val, ef: Val, state: Val) -> Val {
    if (pairp(ef) && (head(ef) == "eff") && ((!(nth(1, ef) == 0)) || (!(nth(2, ef)).is_none()))) {
        panic!("{}", concat("Capability error in ", concat(state[0], concat(": parallel worker of ", concat(hn, concat(" must be pure, got effect ", xa_gtyp_fmt_eff(ef)))))));
    } else {
        true
    }
}

/// Applies `xa-gtyp-chk-worker-pure` to every worker type in `wts`.
pub fn xa_gtyp_chk_workers_pure(hn: Val, wts: Val, state: Val, dyn_: Val) -> Val {
    if wts.is_none() {
        true
    } else {
        let _w = xa_gtyp_chk_worker_pure(hn, head(wts), state, dyn_);
        xa_gtyp_chk_workers_pure(hn, tail(wts), state, dyn_)
    }
}

/// `(list T)` when `(apply vec lst)` spreads a list `lst` of element type `T` into the unshadowed `vec` builtin, else
/// nil. The vector holds exactly the list's elements, so it is typed `(vec T)` rather than `any`, which a binding
/// such as `((entries (vec (Route v w !e))) (apply vec routes))` could not accept for its definite effect claim.
pub fn xa_gtyp_apply_vec_elem(args_orig: Val, arg_vals: Val, env: Val, state: Val, subst: Val) -> Val {
    if (pairp(args_orig) &&
        symbolp(head(args_orig)) &&
        (xa_bi_name(head(args_orig).to_string()) == "vec") &&
        al_truthy(&(xa_gtyp_builtin_head_p(head(args_orig).to_string(), env, state)))) {
        let lt = xa_gtyp_deref(nth(1, arg_vals), subst);
        if (pairp(lt) && (head(lt) == "g") && (nth(1, lt) == "list") && (xa_list_len(nth(2, lt)) == 1)) {
            vec![xa_gtyp_resolve_eval(head(nth(2, lt)), subst, None)]
        } else {
            None
        }
    } else {
        None
    }
}

/// Result type of `(get m k)`: `any`, as for every map lookup, except that a value type `vt` making a definite effect
/// claim (`xa-gtyp-eff-claim-p`) is kept. A missing key yields `nil`, through which no callback can run, so a lookup
/// in a typed `(map str (Router !pure))` stays usable although no value of unknown type may pass for that type.
pub fn xa_gtyp_get_claim_val(vt: Val, subst: Val) -> Val {
    let r = xa_gtyp_resolve_eval(vt, subst, None);
    if ((!r.is_none()) && al_truthy(&(xa_gtyp_eff_claim_p(vec![r], subst, 0)))) {
        r
    } else {
        None
    }
}

/// At a direct call of `hn`, a verified pure higher-order function (`" ?xsafe <hn>"` from the capability pass: its
/// dynamic calls of the parameters at those indices need no `!dyn`), refuses an argument there whose function type
/// trusts a parameter making a definite effect claim (`xa-gtyp-eff-claim-p`), such as `(r (Router !pure))` or an
/// unannotated lambda parameter inferred as one: `hn` calls it with values of unchecked type, so an `!io` router
/// could run inside that "pure" function uncharged.
pub fn xa_gtyp_chk_pure_ho_args(hn: Val, arg_vals: Val, state: Val, dyn_: Val) -> Val {
    let st0 = state[3];
    let globs = (if st0.is_none() { None } else { xa_sb_get_val(" ?xfglobs", st0) });
    let pidxs = if globs.is_none() {
        None
    } else {
        xa_sb_get_val(concat(" ?xsafe ", string_downcase(hn)), globs)
    };
    if pidxs.is_none() {
        true
    } else {
        xa_gtyp_chk_pure_ho_idxs(hn, pidxs, arg_vals, state, dyn_)
    }
}

/// Worker of `xa-gtyp-chk-pure-ho-args` over the dynamically called parameter indices `pidxs`.
pub fn xa_gtyp_chk_pure_ho_idxs(hn: Val, pidxs: Val, arg_vals: Val, state: Val, dyn_: Val) -> Val {
    if pidxs.is_none() {
        true
    } else {
        let at = xa_gtyp_deref(xa_nth_safe(head(pidxs), arg_vals), head(dyn_));
        if (pairp(at) &&
            (head(at) == "fn") &&
            al_truthy(&(xa_gtyp_eff_claim_p(nth(1, at), head(dyn_), 0)))) {
            panic!("{}", concat("Capability error in ", concat(hn, concat(": dynamic closure call requires !dyn when module has escaping effectful closures (argument ", concat((head(pidxs) + 1).to_string(), concat(" passed in ", concat(state[0], concat(" has type ", concat(xa_gtyp_fmt_eval(at, head(dyn_), None), ", whose parameter types make effect claims the dynamic call cannot check)")))))))));
        } else {
            xa_gtyp_chk_pure_ho_idxs(hn, tail(pidxs), arg_vals, state, dyn_)
        }
    }
}

/// Checks the arguments `avs` (source forms `aos`) of `(apply f a1 ... an xs)` against `f`'s parameter types `ps` as a
/// direct call would (`xa-gtyp-chk-apply-each-claim`): `apply` hands them over unchecked and its result is typed from
/// `ps` themselves, so a positional argument meets the parameter it fills, and every element the spread list `xs`
/// may hold meets each parameter it may fill (`xa-gtyp-chk-apply-rest-claims`). Returns the updated `dyn`.
pub fn xa_gtyp_chk_apply_claims(avs: Val, aos: Val, ps: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if (avs.is_none() || ps.is_none()) {
        dyn_
    } else if tail(avs).is_none() {
        xa_gtyp_chk_apply_rest_claims(xa_gtyp_deref(head(avs), head(dyn_)), (if pairp(aos) { head(aos) } else { None }), ps, env, state, dyn_)
    } else {
        xa_gtyp_chk_apply_claims(tail(avs), (if pairp(aos) { tail(aos) } else { None }), tail(ps), env, state, xa_gtyp_chk_claim_arg(head(avs), head(ps), state, dyn_))
    }
}

/// Checks one `apply` argument type `ta` (nil when unknown) against the parameter type `tk` it fills
/// (`xa-gtyp-chk-apply-each-claim`).
pub fn xa_gtyp_chk_claim_arg(ta: Val, tk: Val, state: Val, dyn_: Val) -> Val {
    xa_gtyp_chk_apply_each_claim(vec![ta], tk, state, dyn_)
}

/// `xa-gtyp-chk-apply-claims` for the spread list of type `lt` and source form `lo` against the parameters `ps` it
/// fills: `nil` fills nothing, a literal `(list e1 ... en)` fills them in order (each element typed on its own), a
/// `(pair A B)` fills one with `A` and the rest from `B`, a `(list E)` fills each with `E`, a heterogeneous list of
/// recorded element types may put any of them anywhere, and any other list holds elements of unknown type.
pub fn xa_gtyp_chk_apply_rest_claims(lt: Val, lo: Val, ps: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if (ps.is_none() || (lt == "nil")) {
        dyn_
    } else if (pairp(lo) &&
        symbolp(head(lo)) &&
        (xa_bi_name(head(lo).to_string()) == "list") &&
        al_truthy(&(xa_gtyp_builtin_head_p(head(lo).to_string(), env, state))) &&
        al_truthy(&(xa_proper_list_p(lo)))) {
        xa_gtyp_chk_apply_lit_claims(tail(lo), ps, env, state, dyn_)
    } else if (pairp(lt) && (head(lt) == "g") && (nth(1, lt) == "pair") && (xa_list_len(nth(2, lt)) == 2)) {
        let dyn1 = xa_gtyp_chk_claim_arg(nth(0, nth(2, lt)), head(ps), state, dyn_);
        xa_gtyp_chk_apply_rest_claims(xa_gtyp_deref(nth(1, nth(2, lt)), head(dyn1)), None, tail(ps), env, state, dyn1)
    } else if (pairp(lt) && (head(lt) == "g") && (nth(1, lt) == "list") && (xa_list_len(nth(2, lt)) == 1)) {
        xa_gtyp_chk_apply_same_claims(vec![head(nth(2, lt))], ps, state, dyn_)
    } else if (pairp(lt) && (head(lt) == "h") && (nth(1, lt) == "list") && pairp(xa_nth_safe(2, lt))) {
        xa_gtyp_chk_apply_same_claims(nth(2, lt), ps, state, dyn_)
    } else {
        xa_gtyp_chk_apply_same_claims(vec![None], ps, state, dyn_)
    }
}

/// Types each element form of a literal spread list in `env` and checks it against the parameter it fills.
pub fn xa_gtyp_chk_apply_lit_claims(es: Val, ps: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if (es.is_none() || ps.is_none()) {
        dyn_
    } else {
        let er = xa_gtyp_eval(head(es), env, None, state, dyn_);
        xa_gtyp_chk_apply_lit_claims(tail(es), tail(ps), env, state, xa_gtyp_chk_claim_arg(head(er), head(ps), state, tail(er)))
    }
}

/// Checks every possible spread-list element type in `ets` (nil when unknown) against every parameter in `ps`.
pub fn xa_gtyp_chk_apply_same_claims(ets: Val, ps: Val, state: Val, dyn_: Val) -> Val {
    if ps.is_none() {
        dyn_
    } else {
        xa_gtyp_chk_apply_same_claims(ets, tail(ps), state, xa_gtyp_chk_apply_each_claim(ets, head(ps), state, dyn_))
    }
}

/// Checks the possible types `ets` (nil when unknown) of the value `apply` passes to a parameter of type `tk`, as a
/// direct call checks its argument. A parameter making a definite effect claim (`xa-gtyp-eff-claim-p`) is unified with
/// each of them and raises the direct call's type error on a mismatch. Any other parameter is unified with all of them
/// in turn (`xa-gtyp-apply-soft-loop`), so its open variables, such as the `A` of `(def (id A) ((x A)) -> A x)`, are
/// bound to the types they receive: `(apply id (list r))` then types as `r` does, never as an open variable a later
/// use could claim as `(Router !pure)` while `r` is an `(Router !io)` or unknown.
pub fn xa_gtyp_chk_apply_each_claim(ets: Val, tk: Val, state: Val, dyn_: Val) -> Val {
    if (al_truthy(&(xa_gtyp_eff_claim_p(vec![tk], head(dyn_), 0))) ||
        al_truthy(&(xa_gtyp_chk_apply_sinks(ets, tk, state, dyn_)))) {
        xa_gtyp_chk_apply_hard_loop(ets, tk, state, dyn_)
    } else {
        xa_gtyp_apply_soft_loop(ets, tk, dyn_, dyn_)
    }
}

/// Rejects an `apply` value of `ets` that would fill a bottom slot of the parameter type `tk`
/// (`xa-gtyp-chk-bot-sinks`); returns nil when none does.
pub fn xa_gtyp_chk_apply_sinks(ets: Val, tk: Val, state: Val, dyn_: Val) -> Val {
    if ets.is_none() {
        None
    } else {
        let _bs = xa_gtyp_chk_bot_sinks("apply", vec![head(ets)], vec![tk], state, dyn_);
        xa_gtyp_chk_apply_sinks(tail(ets), tk, state, dyn_)
    }
}

/// Worker of `xa-gtyp-chk-apply-each-claim` for a claiming parameter type `tk`.
pub fn xa_gtyp_chk_apply_hard_loop(ets: Val, tk: Val, state: Val, dyn_: Val) -> Val {
    if ets.is_none() {
        dyn_
    } else {
        xa_gtyp_chk_apply_hard_loop(tail(ets), tk, state, xa_gtyp_chk_arg_pairs("apply", vec![head(ets)], vec![tk], state, dyn_))
    }
}

/// Worker of `xa-gtyp-chk-apply-each-claim` for a non-claiming parameter type `tk`: unifies it with each of `ets` in
/// turn (an unknown one binds its open variables to `any`, `xa-gtyp-absorb-unk-deep`). A type that does not fit, a
/// mismatch `apply` leaves to the callee's runtime guards, drops the bindings made since `dyn0` and binds the open
/// variables of `tk` to `any` instead, so no single element type stands for values of another type.
pub fn xa_gtyp_apply_soft_loop(ets: Val, tk: Val, dyn0: Val, dyn_: Val) -> Val {
    if ets.is_none() {
        dyn_
    } else {
        let ur = xa_gtyp_compat_one(head(ets), tk, dyn_);
        if al_truthy(&(head(ur))) {
            xa_gtyp_apply_soft_loop(tail(ets), tk, dyn0, tail(ur))
        } else {
            cons(xa_gtyp_absorb_unk_deep(tk, head(dyn0)), tail(dyn_))
        }
    }
}

/// Type inference and checking for higher-order builtins (`funcall`, `apply`, `pmap-vec`,
/// `pmap`, `pfold`); returns `nil` if unhandled. `apply` is routed through the same callee-type path as
/// `funcall` (checked against the callee's own parameter list, since the spread list hides the arity), so an
/// effectful callback extracted from a container still demands its capability instead of escaping unchecked;
/// its arguments meet the parameters they fill first (`xa-gtyp-chk-apply-claims`).
pub fn xa_gtyp_eval_ho_bi(hn: Val, argc: Val, args_orig: Val, arg_vals: Val, env: Val, state: Val, dyn_: Val) -> Val {
    if ((hn == "funcall") && pairp(arg_vals)) {
        let _sl0 = if pairp(args_orig) {
            xa_gtyp_chk_strict_lam_args(vec![head(args_orig)], None, state, dyn_)
        } else {
            true
        };
        xa_gtyp_call_fn_type("funcall", head(arg_vals), tail(arg_vals), (if pairp(args_orig) { tail(args_orig) } else { None }), env, state, dyn_)
    } else if ((hn == "apply") &&
        (argc == 2) &&
        (!(xa_gtyp_apply_vec_elem(args_orig, arg_vals, env, state, head(dyn_))).is_none())) {
        cons(
            vec!["g", "vec", vec![head(xa_gtyp_apply_vec_elem(args_orig, arg_vals, env, state, head(dyn_)))]],
            dyn_
        )
    } else if ((hn == "apply") &&
        pairp(arg_vals) &&
        al_truthy(&({
            let ft0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
            (pairp(ft0) && (head(ft0) == "fn"))
        }))) {
        let ft = xa_gtyp_deref(head(arg_vals), head(dyn_));
        let _sl0 = if pairp(args_orig) {
            xa_gtyp_chk_strict_lam_args(vec![head(args_orig)], None, state, dyn_)
        } else {
            true
        };
        let dyn1 = xa_gtyp_chk_apply_claims(tail(arg_vals), (if pairp(args_orig) { tail(args_orig) } else { None }), nth(1, ft), env, state, dyn_);
        xa_gtyp_call_fn_type("apply", ft, nth(1, ft), None, env, state, dyn1)
    } else if (((hn == "pmap-vec") || (hn == "pmap")) && (argc == 2)) {
        let ctor = (if (hn == "pmap-vec") { "vec" } else { "list" });
        let gid = tail(dyn_);
        let ua = vec!["uv", gid];
        let ub = vec!["uv", (gid + 1)];
        let fexp = vec!["fn", vec![ua], ub];
        let cexp = vec!["g", ctor, vec![ua]];
        let dyn1 = cons(head(dyn_), (gid + 2));
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, vec![fexp, cexp], state, dyn1);
        let _sl = xa_gtyp_chk_strict_lam_args(args_orig, vec![fexp, cexp], state, dyn2);
        let dyn3 = xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, vec![fexp, cexp], env, state, dyn2);
        let _wp = xa_gtyp_chk_worker_pure(hn, head(arg_vals), state, dyn3);
        let rb = xa_gtyp_resolve_eval(ub, head(dyn3), None);
        if (rb.is_none() || (xa_gtyp_own_uv_or_nil(rb, (gid + 1))).is_none()) {
            cons(ctor, dyn3)
        } else {
            cons(vec!["g", ctor, vec![rb]], dyn3)
        }
    } else if ((hn == "pfold") && (argc == 4)) {
        let gid = tail(dyn_);
        let ua = vec!["uv", gid];
        let ub = vec!["uv", (gid + 1)];
        let uacc = vec!["uv", (gid + 2)];
        let uret = vec!["uv", (gid + 3)];
        let fexp = vec!["fn", vec![ua], ub];
        let cexp = vec!["fn", vec![uacc, ub], uret];
        let dyn0 = cons(head(dyn_), (gid + 4));
        let txs = xa_gtyp_vn_unindex(xa_gtyp_deref(nth(3, arg_vals), head(dyn0)));
        let dyn1 = (if ((txs == "i64-vec") || (txs == "i32-vec") || (txs == "u8-vec")) { xa_gtyp_chk_arg_pairs(hn, vec!["i64"], vec![ua], state, dyn0) } else { (if ((txs == "f64-vec") || (txs == "f32-vec")) { xa_gtyp_chk_arg_pairs(hn, vec!["f64"], vec![ua], state, dyn0) } else { (if (txs.is_none() || (pairp(txs) && (head(txs) == "uv"))) { cons(xa_gtyp_absorb_unk_deep(ua, head(dyn0)), tail(dyn0)) } else { dyn0 }) }) });
        let xexp = (if ((txs == "vec") ||
            (pairp(txs) && (head(txs) == "h") && (nth(1, txs) == "vec")) ||
            (pairp(txs) && (head(txs) == "g") && ((nth(1, txs) == "vec") || (nth(1, txs) == "tuple")))) { vec!["g", "vec", vec![ua]] } else { (if ((txs == "list") ||
            (txs == "pair") ||
            (txs == "nil") ||
            (pairp(txs) && (head(txs) == "h") && (nth(1, txs) == "list")) ||
            (pairp(txs) && (head(txs) == "g") && ((nth(1, txs) == "list") || (nth(1, txs) == "pair")))) { vec!["g", "list", vec![ua]] } else { (if (al_truthy(&(xa_gtyp_packed_vec_str_p(txs))) ||
            txs.is_none() ||
            (txs == "__err__") ||
            (pairp(txs) && (head(txs) == "uv"))) { None } else { panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to pfold expected vec/list/packed-vec, got ", xa_gtyp_fmt_eval(txs, head(dyn1), None))))) }) }) });
        let exps = vec![fexp, cexp, uacc, xexp];
        let dyn2 = xa_gtyp_chk_arg_pairs(hn, arg_vals, exps, state, dyn1);
        let _sl = xa_gtyp_chk_strict_lam_args(args_orig, exps, state, dyn2);
        let dyn3 = xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, exps, env, state, dyn2);
        let _wp = xa_gtyp_chk_workers_pure(hn, vec![nth(0, arg_vals), nth(1, arg_vals)], state, dyn3);
        let tinit0 = xa_gtyp_resolve_eval(uacc, head(dyn3), None);
        let tinit = xa_gtyp_own_uv_or_nil(tinit0, (gid + 2));
        let tret0 = xa_gtyp_resolve_eval(uret, head(dyn3), None);
        let tret = xa_gtyp_own_uv_or_nil(tret0, (gid + 3));
        let dyn4 = if ((!tret.is_none()) && (!(tret == "__err__"))) {
            {
                let gid4 = tail(dyn3);
                let uret2 = vec!["uv", gid4];
                let cexp2 = vec!["fn", vec![tret, xa_gtyp_resolve_eval(ub, head(dyn3), None)], uret2];
                let c0 = nth(1, args_orig);
                let dyn4a = cons(head(dyn3), (gid4 + 1));
                if (pairp(c0) && symbolp(head(c0)) && (head(c0).to_string() == "lambda")) {
                    xa_gtyp_refine_lambda_args(hn, vec![c0], vec![nth(1, arg_vals)], vec![cexp2], env, state, dyn4a)
                } else {
                    xa_gtyp_chk_arg_pairs(hn, vec![nth(1, arg_vals)], vec![cexp2], state, dyn4a)
                }
            }
        } else {
            dyn3
        };
        if (tinit == "__err__") {
            cons(tret, dyn4)
        } else if (tret == "__err__") {
            cons(tinit, dyn4)
        } else if tinit.is_none() {
            cons((if al_truthy(&(xa_gtyp_claim_bot_p(vec![tret], head(dyn4)))) { None } else { tret }), dyn4)
        } else if tret.is_none() {
            cons((if al_truthy(&(xa_gtyp_claim_bot_p(vec![tinit], head(dyn4)))) { None } else { tinit }), dyn4)
        } else {
            let ur = xa_gtyp_unify_one(tinit, tret, dyn4);
            if al_truthy(&(head(ur))) {
                let dyn5 = tail(ur);
                cons(xa_gtyp_bot_keep(tinit, tret, head(dyn5)), dyn5)
            } else {
                let ur2 = xa_gtyp_unify_one(tret, tinit, dyn4);
                if al_truthy(&(head(ur2))) {
                    let dyn5 = tail(ur2);
                    cons(xa_gtyp_bot_keep(tret, tinit, head(dyn5)), dyn5)
                } else {
                    cons(vec!["u", tinit, tret], dyn4)
                }
            }
        }
    } else {
        None
    }
}

/// Evaluates a call site in the generic typechecker and forwards its result to the same charged continuation.
pub fn xa_gtyp_apply_call(hn: Val, args_orig: Val, arg_vals: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    let res = xa_gtyp_apply_call_val(hn, args_orig, arg_vals, env, state, dyn_);
    if (kstk.is_none() && state[8].is_none()) {
        res
    } else {
        xa_gtyp_cont(head(res), env, kstk, state, tail(res))
    }
}

/// Collects unification variable ids present in a call's instantiated parameter types `iptypes` into an AVL set.
pub fn xa_gtyp_collect_uvs_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (!pairp(x)) {
            xa_gtyp_collect_uvs_loop(rem, acc)
        } else if (head(x) == "uv") {
            xa_gtyp_collect_uvs_loop(rem, xa_avl_put((nth(1, x)).to_string(), true, acc))
        } else {
            xa_gtyp_collect_uvs_loop(cons(head(x), cons(tail(x), rem)), acc)
        }
    }
}

/// Replaces any unbound UV in `uvset` (introduced by an untyped `nil` call argument) with `nil` (`any`) in a resolved return type.
pub fn xa_gtyp_erase_uvset_eval(t0: Val, uvset: Val, kstk: Val) -> Val {
    if (!pairp(t0)) {
        xa_gtyp_erase_uvset_cont(t0, uvset, kstk)
    } else if (head(t0) == "uv") {
        xa_gtyp_erase_uvset_cont((if al_truthy(&(xa_sb_has_p((nth(1, t0)).to_string(), uvset))) { None } else { t0 }), uvset, kstk)
    } else if ((head(t0) == "g") || (head(t0) == "m")) {
        let as_ = nth(2, t0);
        if as_.is_none() {
            xa_gtyp_erase_uvset_cont(t0, uvset, kstk)
        } else {
            xa_gtyp_erase_uvset_eval(head(as_), uvset, cons(vec![0, head(t0), nth(1, t0), None, tail(as_)], kstk))
        }
    } else if (head(t0) == "fn") {
        let ps = nth(1, t0);
        let rt = nth(2, t0);
        let ef = xa_gtyp_fn_eff(t0);
        if ps.is_none() {
            xa_gtyp_erase_uvset_eval(rt, uvset, cons(vec![2, None, ef], kstk))
        } else {
            xa_gtyp_erase_uvset_eval(head(ps), uvset, cons(vec![1, None, tail(ps), rt, ef], kstk))
        }
    } else if (head(t0) == "values") {
        let ts = nth(1, t0);
        if ts.is_none() {
            xa_gtyp_erase_uvset_cont(t0, uvset, kstk)
        } else {
            xa_gtyp_erase_uvset_eval(head(ts), uvset, cons(vec![5, None, tail(ts), xa_nth_safe(2, t0)], kstk))
        }
    } else if (head(t0) == "?") {
        xa_gtyp_erase_uvset_eval(nth(1, t0), uvset, cons(vec![6], kstk))
    } else if al_truthy(&(xa_gtyp_or_p(t0))) {
        let ms = nth(1, t0);
        xa_gtyp_erase_uvset_eval(head(ms), uvset, cons(vec![9, None, tail(ms)], kstk))
    } else if (head(t0) == "u") {
        xa_gtyp_erase_uvset_eval(nth(1, t0), uvset, cons(vec![3, nth(2, t0)], kstk))
    } else if (head(t0) == "vn") {
        xa_gtyp_erase_uvset_eval(nth(2, t0), uvset, cons(vec![10, nth(1, t0), nth(3, t0), xa_nth_safe(4, t0)], kstk))
    } else {
        xa_gtyp_erase_uvset_cont(t0, uvset, kstk)
    }
}

/// Continuation dispatcher for `xa-gtyp-erase-uvset-eval`.
pub fn xa_gtyp_erase_uvset_cont(val: Val, uvset: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(3, fr));
            let rest = nth(4, fr);
            if rest.is_none() {
                xa_gtyp_erase_uvset_cont(vec![nth(1, fr), nth(2, fr), reverse(ndone)], uvset, rem)
            } else {
                xa_gtyp_erase_uvset_eval(head(rest), uvset, cons(vec![0, nth(1, fr), nth(2, fr), ndone, tail(rest)], rem))
            }
        } else if (kind == 1) {
            let ndone = cons(val, nth(1, fr));
            let rest = nth(2, fr);
            if rest.is_none() {
                xa_gtyp_erase_uvset_eval(nth(3, fr), uvset, cons(vec![2, reverse(ndone), nth(4, fr)], rem))
            } else {
                xa_gtyp_erase_uvset_eval(head(rest), uvset, cons(vec![1, ndone, tail(rest), nth(3, fr), nth(4, fr)], rem))
            }
        } else if (kind == 2) {
            xa_gtyp_erase_uvset_cont(xa_gtyp_mk_fn(nth(1, fr), val, nth(2, fr)), uvset, rem)
        } else if (kind == 3) {
            xa_gtyp_erase_uvset_eval(nth(1, fr), uvset, cons(vec![4, val], rem))
        } else if (kind == 4) {
            xa_gtyp_erase_uvset_cont(vec!["u", nth(1, fr), val], uvset, rem)
        } else if (kind == 5) {
            let ndone = cons(val, nth(1, fr));
            let rest = nth(2, fr);
            let expl = nth(3, fr);
            if rest.is_none() {
                xa_gtyp_erase_uvset_cont(if al_truthy(&(expl)) {
                    vec!["values", reverse(ndone), true]
                } else {
                    vec!["values", reverse(ndone)]
                }, uvset, rem)
            } else {
                xa_gtyp_erase_uvset_eval(head(rest), uvset, cons(vec![5, ndone, tail(rest), expl], rem))
            }
        } else if (kind == 9) {
            let ndone = cons(val, nth(1, fr));
            let rest = nth(2, fr);
            if rest.is_none() {
                xa_gtyp_erase_uvset_cont(xa_gtyp_mk_or(reverse(ndone)), uvset, rem)
            } else {
                xa_gtyp_erase_uvset_eval(head(rest), uvset, cons(vec![9, ndone, tail(rest)], rem))
            }
        } else if (kind == 10) {
            xa_gtyp_erase_uvset_cont(xa_gtyp_mk_vn_k(nth(1, fr), val, nth(2, fr), nth(3, fr)), uvset, rem)
        } else {
            xa_gtyp_erase_uvset_cont(xa_gtyp_mk_opt(val), uvset, rem)
        }
    }
}

/// Explicit-stack walk pairing an instantiated type `pt` with an actual type, classifying the occurrences of the
/// unification variable `uid` in `pt`: 0 none, 1 every occurrence meets bottom ("__err__"), 2 some may hold a value.
/// Occurrences under constructors other than `"g"` (functions, maps, unions, ...) conservatively count as values.
pub fn xa_gtyp_occ_bot_loop(stk: Val, uid: Val, subst: Val, st: Val) -> Val {
    if (stk.is_none() || (st == 2)) {
        st
    } else {
        let pt = head(head(stk));
        let at = tail(head(stk));
        let rem = tail(stk);
        if (pairp(pt) && (head(pt) == "uv")) {
            if (nth(1, pt) == uid) {
                xa_gtyp_occ_bot_loop(rem, uid, subst, (if (xa_gtyp_deref(at, subst) == "__err__") { (if (st == 0) { 1 } else { st }) } else { 2 }))
            } else {
                xa_gtyp_occ_bot_loop(rem, uid, subst, st)
            }
        } else if (pairp(pt) && (head(pt) == "?")) {
            let d = xa_gtyp_deref(at, subst);
            if ((d == "__err__") || (d == "nil")) {
                xa_gtyp_occ_bot_loop(cons(cons(nth(1, pt), "__err__"), rem), uid, subst, st)
            } else if (pairp(d) && (head(d) == "?")) {
                xa_gtyp_occ_bot_loop(cons(cons(nth(1, pt), nth(1, d)), rem), uid, subst, st)
            } else {
                xa_gtyp_occ_bot_loop(cons(cons(nth(1, pt), d), rem), uid, subst, st)
            }
        } else if (pairp(pt) && (head(pt) == "g")) {
            let d = xa_gtyp_deref(at, subst);
            let pargs = nth(2, pt);
            if (d == "__err__") {
                xa_gtyp_occ_bot_loop(xa_gtyp_push_pairs(pargs, pargs, rem), uid, subst, st)
            } else if (pairp(d) &&
                (head(d) == "g") &&
                (nth(1, d) == nth(1, pt)) &&
                (xa_list_len(nth(2, d)) == xa_list_len(pargs))) {
                xa_gtyp_occ_bot_loop(xa_gtyp_push_pairs(pargs, nth(2, d), rem), uid, subst, st)
            } else {
                xa_gtyp_occ_bot_loop(xa_gtyp_occ_unknown(pargs, rem), uid, subst, st)
            }
        } else if (pairp(pt) && al_truthy(&(xa_gtyp_occurs_p(uid, vec![pt], None)))) {
            2
        } else {
            xa_gtyp_occ_bot_loop(rem, uid, subst, st)
        }
    }
}

/// Pairs every sub-type with `nil` (an unknown actual) for `xa-gtyp-occ-bot-loop`.
pub fn xa_gtyp_occ_unknown(pts: Val, stk: Val) -> Val {
    if pts.is_none() {
        stk
    } else {
        xa_gtyp_occ_unknown(tail(pts), cons(cons(head(pts), None), stk))
    }
}

/// Lists the names in `qs` whose marker variables ("p:<q>") in a return template meet bottom at every occurrence
/// of an inferred body type.
pub fn xa_gtyp_bot_qs(qs: Val, template: Val, inf: Val, acc: Val) -> Val {
    if qs.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_bot_qs(tail(qs), template, inf, if (xa_gtyp_occ_bot_loop(vec![cons(template, inf)], concat("p:", head(qs)), None, 0) == 1) {
            cons(head(qs), acc)
        } else {
            acc
        })
    }
}

/// Maps every type parameter name of a return type to its marker variable ("uv" "p:<q>") for return templates.
pub fn xa_gtyp_marker_tmap(qs: Val, tmap: Val) -> Val {
    if qs.is_none() {
        tmap
    } else {
        xa_gtyp_marker_tmap(tail(qs), xa_avl_put(head(qs), vec!["uv", concat("p:", head(qs))], tmap))
    }
}

/// Lists the type parameter names bound in a (possibly empty) type-parameter map.
pub fn xa_gtyp_tmap_names(tmap: Val) -> Val {
    if tmap.is_none() {
        None
    } else {
        map_keys(tmap)
    }
}

/// The type-parameter names a polymorphic function's signature may use: module-wide data/struct parameters plus its
/// own explicit `(def (name tp ...) ...)` parameters.
pub fn xa_gtyp_fn_tparam_set(fn_: Val, st0: Val) -> Val {
    xa_str_list_to_avl(xa_sb_get_val(concat(" ?gfntp:", fn_), st0), xa_sb_get_val(" ?all_tparams", st0))
}

/// Probes a polymorphic body's result with selected parameters overridden to bottom, reusing its mutability facts. The
/// probe's substitution carries `" ?probe"`: it only computes bottom flags, so bottom sink checks stay off there.
pub fn xa_gtyp_probe_body(fn_: Val, funs: Val, ft2: Val, st0: Val, msets: Val, grtbl: Val, tmap: Val, wlim: Val, w: Val) -> Val {
    let frec = xa_sb_get_val(fn_, funs);
    let rawps = head(xa_sb_get_val(concat(" ?gfn:", fn_), st0));
    let body = nth(3, frec);
    let sktmap = xa_gtyp_skolem_tmap(xa_sb_get_val(concat(" ?gfntp:", fn_), st0), None);
    let ptmap = xa_gtyp_tmap_merge(xa_gtyp_tmap_names(tmap), tmap, sktmap);
    let ptypes = xa_gtyp_raw_list(rawps, ptmap, st0, None);
    let env0 = xa_gtyp_env_bind_params(nth(2, frec), ptypes, cons(None, None));
    let state = xa_gtyp_make_state(fn_, funs, ft2, st0, msets.get(fn_), grtbl, true, sktmap, wlim);
    let d0 = xa_gtyp_init_dyn(st0, wlim, w);
    let er = xa_gtyp_eval(xa_typ_last_expr(body), env0, None, state, cons(xa_avl_put(" ?probe", true, head(d0)), tail(d0)));
    cons(
        xa_gtyp_resolve_eval(head(er), head(tail(er)), None),
        (if wlim.is_none() { w } else { tail(tail(er)) })
    )
}

/// Copies the entries named in `ks` from `src` over `dst`.
pub fn xa_gtyp_tmap_merge(ks: Val, src: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        xa_gtyp_tmap_merge(tail(ks), src, xa_avl_put(head(ks), tail(xa_avl_get(head(ks), src)), dst))
    }
}

/// Keeps parameters whose result slots stay bottom when every corresponding input slot is bottom.
pub fn xa_gtyp_pres_qs(qs: Val, bot: Val, template: Val, fn_: Val, funs: Val, ft2: Val, st0: Val, msets: Val, grtbl: Val, acc: Val, wlim: Val, w: Val) -> Val {
    if qs.is_none() {
        cons(reverse(acc), w)
    } else if al_truthy(&(member(head(qs), bot))) {
        xa_gtyp_pres_qs(tail(qs), bot, template, fn_, funs, ft2, st0, msets, grtbl, cons(head(qs), acc), wlim, w)
    } else {
        let pr = xa_gtyp_probe_body(fn_, funs, ft2, st0, msets, grtbl, xa_avl_put(head(qs), "__err__", None), wlim, w);
        let inf = head(pr);
        xa_gtyp_pres_qs(tail(qs), bot, template, fn_, funs, ft2, st0, msets, grtbl, if (xa_gtyp_occ_bot_loop(vec![cons(template, inf)], concat("p:", head(qs)), None, 0) == 1) {
            cons(head(qs), acc)
        } else {
            acc
        }, wlim, tail(pr))
    }
}

/// Re-probes each function with surviving bottom flags, in order, without rewriting unchanged entries.
pub fn xa_gtyp_flags_round(cands: Val, funs: Val, ft2: Val, st0: Val, msets: Val, grtbl: Val, changed: Val, wlim: Val, w: Val) -> Val {
    if cands.is_none() {
        vec![grtbl, changed, w]
    } else {
        let c = head(cands);
        let fn_ = nth(0, c);
        let template = nth(1, c);
        let bkey = nth(3, c);
        let pkey = nth(4, c);
        let bot0 = xa_sb_get_val(bkey, grtbl);
        let pres0 = xa_sb_get_val(pkey, grtbl);
        if (bot0.is_none() && pres0.is_none()) {
            xa_gtyp_flags_round(tail(cands), funs, ft2, st0, msets, grtbl, changed, wlim, w)
        } else {
            let bp = if bot0.is_none() {
                cons(None, w)
            } else {
                xa_gtyp_probe_body(fn_, funs, ft2, st0, msets, grtbl, None, wlim, w)
            };
            let bot1 = (if bot0.is_none() { None } else { xa_gtyp_bot_qs(bot0, template, head(bp), None) });
            let pr = xa_gtyp_pres_qs(pres0, bot1, template, fn_, funs, ft2, st0, msets, grtbl, None, wlim, tail(bp));
            let pres1 = head(pr);
            let bchg = (!(bot0 == bot1));
            let pchg = (!(pres0 == pres1));
            let gr1 = (if al_truthy(&(bchg)) { xa_sb_put(bkey, bot1, grtbl) } else { grtbl });
            let gr2 = (if al_truthy(&(pchg)) { xa_sb_put(pkey, pres1, gr1) } else { gr1 });
            xa_gtyp_flags_round(tail(cands), funs, ft2, st0, msets, gr2, (if al_truthy(&(changed)) { changed } else { (if al_truthy(&(bchg)) { bchg } else { pchg }) }), wlim, tail(pr))
        }
    }
}

/// Iterates optimistic bottom flags to convergence, or drops all flags at the round cap.
pub fn xa_gtyp_flags_fix(cands: Val, funs: Val, ft2: Val, st0: Val, msets: Val, grtbl: Val, rounds: Val, wlim: Val, w: Val) -> Val {
    if (rounds > 64) {
        cons(xa_gtyp_flags_clear(cands, grtbl), w)
    } else {
        let r = xa_gtyp_flags_round(cands, funs, ft2, st0, msets, grtbl, None, wlim, w);
        if al_truthy(&(nth(1, r))) {
            xa_gtyp_flags_fix(cands, funs, ft2, st0, msets, nth(0, r), (rounds + 1), wlim, nth(2, r))
        } else {
            cons(nth(0, r), nth(2, r))
        }
    }
}

/// Drops the bottom flags of every candidate when the fixpoint fails to converge.
pub fn xa_gtyp_flags_clear(cands: Val, grtbl: Val) -> Val {
    if cands.is_none() {
        grtbl
    } else {
        let c = head(cands);
        xa_gtyp_flags_clear(tail(cands), xa_sb_put(nth(4, c), None, xa_sb_put(nth(3, c), None, grtbl)))
    }
}

/// Seeds the optimistic fixpoint: every return-template parameter starts flagged both bottom and bottom-preserving.
pub fn xa_gtyp_flags_seed(cands: Val, grtbl: Val) -> Val {
    if cands.is_none() {
        grtbl
    } else {
        let c = head(cands);
        xa_gtyp_flags_seed(tail(cands), xa_sb_put(nth(4, c), nth(2, c), xa_sb_put(nth(3, c), nth(2, c), grtbl)))
    }
}

/// Collects polymorphic return templates and their flag keys in declaration order.
pub fn xa_gtyp_flag_cands(names: Val, funs: Val, st0: Val, grtbl: Val, decl: Val, acc: Val) -> Val {
    xa_gtyp_flag_cands_idx(names, funs, st0, xa_sb_get_val(" ?gfn-index", st0), grtbl, decl, acc)
}

/// Indexed inner loop for `xa-gtyp-flag-cands` reusing `" ?gfn-index"` to avoid per-function key concatenation.
pub fn xa_gtyp_flag_cands_idx(names: Val, funs: Val, st0: Val, gidx: Val, grtbl: Val, decl: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(names);
        let ghit = (if gidx.is_none() { xa_sb_get_val(concat(" ?gfn:", fn_), st0) } else { gidx.get(fn_) });
        let rawret = (if ghit.is_none() { None } else { tail(ghit) });
        let inf = (if (al_truthy(&(decl)) || al_truthy(&(rawret))) { None } else { xa_sb_get_val(fn_, grtbl) });
        let raw = (if al_truthy(&(decl)) { rawret } else { (if al_truthy(&(inf)) { head(ghit) } else { None }) });
        if (ghit.is_none() || raw.is_none() || (nth(3, funs.get(fn_))).is_none()) {
            xa_gtyp_flag_cands_idx(tail(names), funs, st0, gidx, grtbl, decl, acc)
        } else {
            let alltp = xa_gtyp_fn_tparam_set(fn_, st0);
            let qs = xa_gtyp_tmap_names(head(xa_gtyp_fresh_tmap_loop(vec![raw], alltp, None, 0)));
            let c = if qs.is_none() {
                None
            } else {
                {
                    let tm = xa_gtyp_marker_tmap(qs, None);
                    let tpl = if al_truthy(&(decl)) {
                        xa_gtyp_raw_eval(raw, tm, st0, None)
                    } else {
                        nth(0, xa_gtyp_fresh_uvs_eval(inf, tm, None, None, 0))
                    };
                    vec![fn_, tpl, qs, concat(" ?bot:", fn_), concat(" ?pres:", fn_)]
                }
            };
            xa_gtyp_flag_cands_idx(tail(names), funs, st0, gidx, grtbl, decl, (if c.is_none() { acc } else { cons(c, acc) }))
        }
    }
}

/// Instantiates a polymorphic callee's result: a parameter whose result slots its body proves empty becomes bottom,
/// and so does a bottom-preserving parameter whose every argument slot is bottom; the rest keep their variables.
pub fn xa_gtyp_call_ret_tmap(hn: Val, tmap: Val, iptypes: Val, arg_vals: Val, subst: Val, grtbl: Val) -> Val {
    if tmap.is_none() {
        None
    } else {
        let bot = xa_sb_get_val(concat(" ?bot:", hn), grtbl);
        let pres = xa_sb_get_val(concat(" ?pres:", hn), grtbl);
        xa_gtyp_call_ret_pres(pres, iptypes, arg_vals, subst, xa_gtyp_call_ret_bot(bot, tmap))
    }
}

/// Binds every body-proven bottom parameter to "__err__".
pub fn xa_gtyp_call_ret_bot(qs: Val, tmap: Val) -> Val {
    if qs.is_none() {
        tmap
    } else {
        xa_gtyp_call_ret_bot(tail(qs), xa_avl_put(head(qs), "__err__", tmap))
    }
}

/// Binds a bottom-preserving parameter to "__err__" when its variable is still unbound and all of its argument slots
/// are bottom.
pub fn xa_gtyp_call_ret_pres(qs: Val, iptypes: Val, arg_vals: Val, subst: Val, tmap: Val) -> Val {
    if qs.is_none() {
        tmap
    } else {
        let hit = xa_avl_get(head(qs), tmap);
        let u = (if hit.is_none() { None } else { tail(hit) });
        let d = (if (pairp(u) && (head(u) == "uv")) { xa_gtyp_deref(u, subst) } else { None });
        let allbot = (
            pairp(d) &&
            (
                (head(d) == "uv") &&
                (xa_gtyp_occ_bot_loop(xa_gtyp_push_pairs(iptypes, arg_vals, None), nth(1, u), subst, 0) == 1)
            )
        );
        xa_gtyp_call_ret_pres(tail(qs), iptypes, arg_vals, subst, (if al_truthy(&(allbot)) { xa_avl_put(head(qs), "__err__", tmap) } else { tmap }))
    }
}

/// Erases the call's own unbound type variables in its result (`uvset` built from `terms`) to `any`, so a parameter
/// the arguments do not determine and the body does not prove empty never acts as bottom in a later join.
pub fn xa_gtyp_erase_call_uvs(r0: Val, terms: Val) -> Val {
    if (!pairp(r0)) {
        r0
    } else {
        let uvset = xa_gtyp_collect_uvs_loop(terms, None);
        if uvset.is_none() {
            r0
        } else {
            xa_gtyp_erase_uvset_eval(r0, uvset, None)
        }
    }
}

/// Extracts each thunk's primary return type for `__xa_par_vec` so `par-let` bindings preserve static types as a tuple.
pub fn xa_gtyp_par_vec_slots(arg_vals: Val, subst: Val, acc: Val) -> Val {
    if arg_vals.is_none() {
        vec!["g", "tuple", reverse(acc)]
    } else {
        let da = xa_gtyp_deref(head(arg_vals), subst);
        xa_gtyp_par_vec_slots(tail(arg_vals), subst, cons(
            (if (pairp(da) && (head(da) == "fn")) { xa_gtyp_primary_type(nth(2, da), subst) } else { None }),
            acc
        ))
    }
}

/// Computes optional expected argument types for `vec-set`/`put` so `--strict-types` checks untyped lambda values against concrete container slots.
pub fn xa_gtyp_vecset_strict_exps(args_orig: Val, arg_vals: Val, subst: Val) -> Val {
    let t0 = xa_gtyp_deref(nth(0, arg_vals), subst);
    if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "vec") && (xa_list_len(nth(2, t0)) == 1)) {
        vec![None, None, head(nth(2, t0))]
    } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "map") && (xa_list_len(nth(2, t0)) == 2)) {
        vec![None, nth(0, nth(2, t0)), nth(1, nth(2, t0))]
    } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "tuple")) {
        let idx = nth(1, args_orig);
        let ts = nth(2, t0);
        let n = xa_list_len(ts);
        if (numberp(idx) && (!f64p(idx))) {
            let ridx = (if (idx < 0) { (n + idx) } else { idx });
            if ((ridx >= 0) && (ridx < n)) {
                vec![None, None, nth(ridx, ts)]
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

/// True when every return type in `xs` is bottom (`"__err__"`).
pub fn xa_gtyp_gen_union_all_err_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (head(xs) == "__err__") {
        xa_gtyp_gen_union_all_err_p(tail(xs))
    } else {
        None
    }
}

/// True when any return type in `xs` is a multi-value `("values" ...)` term.
pub fn xa_gtyp_gen_union_has_vals_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (pairp(head(xs)) && (head(head(xs)) == "values")) {
        true
    } else {
        xa_gtyp_gen_union_has_vals_p(tail(xs))
    }
}

/// Joins a list of multi-value return types with `xa-gtyp-join2-strict`.
pub fn xa_gtyp_gen_union_join_vals(xs: Val, acc: Val, dyn_: Val) -> Val {
    if xs.is_none() {
        cons(acc, dyn_)
    } else {
        let jr = xa_gtyp_join2_strict(acc, head(xs), dyn_, true);
        xa_gtyp_gen_union_join_vals(tail(xs), head(jr), tail(jr))
    }
}

/// Pre-checks that every closed-union member in `ms` is concrete (not `any` or an open `uv`) and fits a fresh
/// instantiation of the 1-arg generic callee described by `spec`, without side effects on failure.
pub fn xa_gtyp_gen_union_fits_p(ms: Val, spec: Val, dyn_: Val) -> Val {
    if ms.is_none() {
        true
    } else {
        let dm = xa_gtyp_deref(head(ms), head(dyn_));
        if (dm.is_none() || (pairp(dm) && (head(dm) == "uv"))) {
            None
        } else {
            let rawps = spec[1];
            let rawret = spec[2];
            let fntps = spec[4];
            let fneff = spec[5];
            let alltp = spec[6];
            let st0 = spec[11];
            let fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn_));
            let fr = xa_gtyp_fresh_tmap_loop(vec![rawps, rawret], alltp, head(fr0), tail(fr0));
            let tmap1 = head(fr);
            let dyn1 = cons(head(dyn_), tail(fr));
            let iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None);
            let iptypes = (if fneff.is_none() { iptypes0 } else { xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None) });
            let fit = xa_gtyp_arg_pairs_fit(vec![dm], iptypes, dyn1, 0);
            if (head(fit) < 0) {
                xa_gtyp_gen_union_fits_p(tail(ms), spec, tail(fit))
            } else {
                None
            }
        }
    }
}

/// Evaluates a 1-arg generic call over every member of a closed union `ms` (already proven by
/// `xa-gtyp-gen-union-fits-p`), checking effects and generic recheck refs per member and combining all member
/// return types into a canonical closed union (or strict join for multi-value returns).
pub fn xa_gtyp_gen_union_eval(ms: Val, spec: Val, state: Val, dyn_: Val, acc: Val) -> Val {
    if ms.is_none() {
        let rets = reverse(acc);
        if rets.is_none() {
            cons(None, dyn_)
        } else if al_truthy(&(xa_gtyp_gen_union_has_vals_p(rets))) {
            xa_gtyp_gen_union_join_vals(tail(rets), head(rets), dyn_)
        } else if al_truthy(&(xa_gtyp_gen_union_all_err_p(rets))) {
            cons("__err__", dyn_)
        } else {
            cons(xa_gtyp_mk_or(rets), dyn_)
        }
    } else {
        let hn = spec[0];
        let rawps = spec[1];
        let rawret = spec[2];
        let fhit = spec[3];
        let fntps = spec[4];
        let fneff = spec[5];
        let alltp = spec[6];
        let grhit = spec[7];
        let isinf = spec[8];
        let curfn = spec[9];
        let ft2 = spec[10];
        let st0 = spec[11];
        let grtbl = spec[12];
        let dm = xa_gtyp_deref(head(ms), head(dyn_));
        let av = vec![dm];
        let fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn_));
        let fr = xa_gtyp_fresh_tmap_loop(vec![rawps, rawret], alltp, head(fr0), tail(fr0));
        let tmap1 = head(fr);
        let dyn1 = cons(head(dyn_), tail(fr));
        let iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None);
        let iptypes = (if fneff.is_none() { iptypes0 } else { xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None) });
        let dyn2a = tail(xa_gtyp_arg_pairs_fit(av, iptypes, dyn1, 0));
        let dyn2 = xa_gtyp_eff_tp_note_ref(hn, xa_gtyp_tmap_names(tmap1), tmap1, state, dyn2a);
        let emap = if fneff.is_none() {
            None
        } else {
            xa_gtyp_bind_ret_only(hn, rawps, fneff, st0, xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(iptypes0, av, None, None), fneff, head(dyn2), None, None))
        };
        let _effok = if fneff.is_none() {
            true
        } else {
            xa_gtyp_chk_call_eff_allowed(hn, xa_gtyp_eff_subst_one(xa_gtyp_fn_cap_eff(hn, st0), fneff, emap, sym("subst"), None), state)
        };
        let rr = (if (!rawret.is_none()) { {
            let rtmap = xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, av, head(dyn2), grtbl);
            let iret0 = xa_gtyp_raw_eval(rawret, rtmap, st0, None);
            let iret = if fneff.is_none() {
                iret0
            } else {
                xa_gtyp_rw_eff_eval(iret0, fneff, emap, sym("substt"), None)
            };
            let r0 = xa_gtyp_resolve_eval(iret, head(dyn2), None);
            cons(xa_gtyp_erase_call_uvs(r0, cons(iret, iptypes)), dyn2)
        } } else { (if al_truthy(&(xa_gtyp_widened_p(grhit))) { cons(None, dyn2) } else { (if (!grhit.is_none()) { {
            let rtmap = xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, av, head(dyn2), grtbl);
            let ufr = xa_gtyp_fresh_uvs_eval(grhit, rtmap, None, None, tail(dyn2));
            let dyn3 = cons(head(dyn2), nth(2, ufr));
            let iret = if fneff.is_none() {
                nth(0, ufr)
            } else {
                xa_gtyp_rw_eff_eval(nth(0, ufr), fneff, emap, sym("substt"), None)
            };
            let r0 = xa_gtyp_resolve_eval(iret, head(dyn3), None);
            cons(xa_gtyp_erase_call_uvs(r0, vec![iret]), dyn3)
        } } else { (if (al_truthy(&(isinf)) && (hn == curfn)) { cons("__err__", dyn2) } else { {
            let rbase = (if fhit.is_none() { None } else { xa_gtyp_norm_base(tail(fhit)) });
            let iret = (if al_truthy(&(xa_typ_stypes_generic_p(rbase, st0))) { None } else { rbase });
            cons(xa_gtyp_resolve_eval(iret, head(dyn2), None), dyn2)
        } }) }) }) });
        xa_gtyp_gen_union_eval(tail(ms), spec, state, tail(rr), cons(head(rr), acc))
    }
}

/// Attempts per-member checking of a 1-arg generic call on closed-union members `ms`, returning `(ret . dyn)`
/// when every member fits or `nil` to fall back to the normal raising path.
pub fn xa_gtyp_gen_union_try(ms: Val, spec: Val, state: Val, dyn_: Val) -> Val {
    if al_truthy(&(xa_gtyp_gen_union_fits_p(ms, spec, dyn_))) {
        xa_gtyp_gen_union_eval(ms, spec, state, dyn_, None)
    } else {
        None
    }
}

/// Rejects a call through a function VALUE that would put an argument value into a bottom slot of the function's
/// parameter type (`xa-gtyp-bot-sink-bad-p`): the function was checked or joined assuming that slot empty, as for the
/// `(fn ((Opt __err__)) i64)` join of `(mk (None))` and a `pf` trusting `(Opt (Router !pure))`.
pub fn xa_gtyp_chk_bot_sinks(callee: Val, args: Val, fps: Val, state: Val, dyn_: Val) -> Val {
    if (pairp(args).is_none() || pairp(fps).is_none()) {
        true
    } else if al_truthy(&(xa_gtyp_bot_sink_bad_p(head(args), head(fps), head(dyn_)))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": argument to ", concat(callee, concat(" expected ", concat(xa_gtyp_fmt_eval(head(fps), head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(head(args), head(dyn_), None)))))))));
    } else {
        xa_gtyp_chk_bot_sinks(callee, tail(args), tail(fps), state, dyn_)
    }
}

/// Core generic call-site type inference/checking handling polymorphic user functions, higher-order calls,
/// `(future T)` thunks, generic structs/ADTs, tuples, and builtins.
pub fn xa_gtyp_apply_call_val(hn: Val, args_orig: Val, arg_vals0: Val, env: Val, state: Val, dyn_: Val) -> Val {
    let arg_vals = xa_gtyp_primary_list(arg_vals0, head(dyn_), None);
    let hlen = hn.len();
    let hc0 = (if (hlen > 0) { al_at(hn, 0) } else { 0 });
    if (hlen == 0) {
        if pairp(arg_vals) {
            xa_gtyp_call_fn_type("<expr>", head(arg_vals), tail(arg_vals), (if pairp(args_orig) { tail(args_orig) } else { None }), env, state, dyn_)
        } else {
            cons(None, dyn_)
        }
    } else if ((hc0 == 95) &&
        al_truthy(&((if (hn == "__xa_par_vec") { true } else { (if (hn == "__xa_par_run") { true } else { (if (hn == "__xa_par_ref") { true } else { (if (hn == "__xa_future") { true } else { (if ((hn == "__xa_b_xa-try") &&
            pairp(arg_vals) &&
            tail(arg_vals).is_none() &&
            al_truthy(&(xa_gtyp_builtin_head_p(hn, env, state))) &&
            al_truthy(&(xa_gtyp_fn_arity_pos_p(head(arg_vals), dyn_)))) { true } else { None }) }) }) }) })))) {
        if (hn == "__xa_par_vec") {
            let _wp = xa_gtyp_chk_workers_pure("par-let", arg_vals, state, dyn_);
            cons(xa_gtyp_par_vec_slots(arg_vals, head(dyn_), None), dyn_)
        } else if (hn == "__xa_par_run") {
            cons((if pairp(arg_vals) { xa_gtyp_deref(head(arg_vals), head(dyn_)) } else { "vec" }), dyn_)
        } else if (hn == "__xa_par_ref") {
            if ((xa_list_len(arg_vals) == 2) && numberp(nth(1, args_orig)) && (!(f64p(nth(1, args_orig))))) {
                let pv = xa_gtyp_deref(nth(0, arg_vals), head(dyn_));
                let idx = nth(1, args_orig);
                if (pairp(pv) &&
                    (head(pv) == "g") &&
                    (nth(1, pv) == "tuple") &&
                    (idx >= 0) &&
                    (idx < xa_list_len(nth(2, pv)))) {
                    cons(xa_gtyp_resolve_eval(nth(idx, nth(2, pv)), head(dyn_), None), dyn_)
                } else {
                    cons(None, dyn_)
                }
            } else {
                cons(None, dyn_)
            }
        } else if (hn == "__xa_future") {
            let t0 = (if pairp(arg_vals) { xa_gtyp_deref(head(arg_vals), head(dyn_)) } else { None });
            let _wp = xa_gtyp_chk_worker_pure("future", t0, state, dyn_);
            if (pairp(t0) && (head(t0) == "fn")) {
                cons(vec!["g", "future", vec![xa_gtyp_primary_type(nth(2, t0), head(dyn_))]], dyn_)
            } else {
                cons("future", dyn_)
            }
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": xa-try expects a 0-argument thunk, got ", concat((xa_list_len(nth(1, xa_gtyp_deref(head(arg_vals), head(dyn_))))).to_string(), "-arg function")))));
        }
    } else if ((hc0 == 120) &&
        (hn == "xa-try") &&
        pairp(arg_vals) &&
        tail(arg_vals).is_none() &&
        al_truthy(&(xa_gtyp_builtin_head_p(hn, env, state))) &&
        al_truthy(&(xa_gtyp_fn_arity_pos_p(head(arg_vals), dyn_)))) {
        panic!("{}", concat("Type error in ", concat(state[0], concat(": xa-try expects a 0-argument thunk, got ", concat((xa_list_len(nth(1, xa_gtyp_deref(head(arg_vals), head(dyn_))))).to_string(), "-arg function")))));
    } else {
        let ebh = xa_avl_get(hn, head(env));
        if (!ebh.is_none()) {
            let ir = xa_gtyp_env_lookup_inst(tail(ebh), dyn_);
            xa_gtyp_call_fn_type(hn, head(ir), arg_vals, args_orig, env, state, tail(ir))
        } else {
            let argc = arg_vals.len();
            let curfn = state[0];
            let funs = state[1];
            let ft2 = state[2];
            let st0 = state[3];
            let grtbl = state[5];
            let isinf = state[6];
            let ghit = xa_gtyp_raw_signature(hn, state);
            if (al_truthy(&(xa_gtyp_std_poly_p(hn))) &&
                (state[13].is_none() || (xa_sb_get_val(concat(" ?user_std:", hn), st0)).is_none()) &&
                al_truthy(&(xa_gtyp_rawsig_untyped_p(ghit)))) {
                let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                xa_gtyp_eval_std_poly(hn, argc, args_orig, arg_vals, state, dyn_)
            } else if (al_truthy(&(ghit)) || al_truthy(&(xa_sb_has_p(hn, funs)))) {
                let grhit = xa_sb_get_val(hn, grtbl);
                let _ph = xa_gtyp_chk_pure_ho_args(hn, arg_vals, state, dyn_);
                let midx = state[11];
                let mono = (if (al_truthy(&(ghit)) && al_truthy(&(midx))) { midx.get(hn) } else { None });
                if (!mono.is_none()) {
                    if (!(argc == al_at(mono, 0))) {
                        cons(None, dyn_)
                    } else {
                        let iptypes = al_at(mono, 1);
                        let dyn2 = if al_truthy(&(al_at(mono, 5))) {
                            {
                                let _sl = if al_truthy(&(state[10])) {
                                    xa_gtyp_chk_strict_lam_args(args_orig, iptypes, state, dyn_)
                                } else {
                                    true
                                };
                                dyn_
                            }
                        } else {
                            {
                                let hasc = al_at(mono, 4);
                                let la = if al_truthy(&(hasc)) {
                                    xa_gtyp_lit_args(args_orig, arg_vals, iptypes, env, state, dyn_, None)
                                } else {
                                    cons(arg_vals, dyn_)
                                };
                                let dyn2a = xa_gtyp_chk_arg_pairs(hn, head(la), iptypes, state, tail(la));
                                let _sl = if al_truthy(&(state[10])) {
                                    xa_gtyp_chk_strict_lam_args(args_orig, iptypes, state, dyn2a)
                                } else {
                                    true
                                };
                                if al_truthy(&(hasc)) {
                                    xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, iptypes, env, state, dyn2a)
                                } else {
                                    dyn2a
                                }
                            }
                        };
                        if al_truthy(&(al_at(mono, 2))) {
                            cons(al_at(mono, 3), dyn2)
                        } else if al_truthy(&(xa_gtyp_widened_p(grhit))) {
                            cons(None, dyn2)
                        } else if (!grhit.is_none()) {
                            let ufr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn2));
                            let dyn3 = cons(head(dyn2), nth(2, ufr));
                            let r0 = xa_gtyp_resolve_eval(nth(0, ufr), head(dyn3), None);
                            cons(xa_gtyp_erase_call_uvs(r0, vec![nth(0, ufr)]), dyn3)
                        } else if (al_truthy(&(isinf)) && (hn == curfn)) {
                            cons("__err__", dyn2)
                        } else {
                            let fhit = xa_sb_get_val(hn, ft2);
                            let rbase = (if fhit.is_none() { None } else { xa_gtyp_norm_base(tail(fhit)) });
                            let iret = (if al_truthy(&(xa_typ_stypes_generic_p(rbase, st0))) { None } else { rbase });
                            cons(xa_gtyp_resolve_eval(iret, head(dyn2), None), dyn2)
                        }
                    }
                } else if ghit.is_none() {
                    let fnidx = state[12];
                    let fnent = (if fnidx.is_none() { None } else { fnidx.get(hn) });
                    let fhit = (if (!fnent.is_none()) { None } else { xa_sb_get_val(hn, ft2) });
                    let ptypes = (if (!fnent.is_none()) { al_at(fnent, 1) } else { (if fhit.is_none() { None } else { xa_gtyp_norm_list(head(fhit), None) }) });
                    let hasf = ((!fnent.is_none()) || (!fhit.is_none()));
                    let par = (if (!fnent.is_none()) { al_at(fnent, 0) } else { xa_list_len(ptypes) });
                    let _sl = if al_truthy(&(state[10])) {
                        xa_gtyp_chk_strict_lam_args(args_orig, ptypes, state, dyn_)
                    } else {
                        true
                    };
                    let dyn1 = if (al_truthy(&(hasf)) && (argc == par) && (fnent.is_none() || (al_at(fnent, 4)).is_none())) {
                        {
                            let la = if (fnent.is_none() || al_truthy(&(al_at(fnent, 3)))) {
                                xa_gtyp_lit_args(args_orig, arg_vals, ptypes, env, state, dyn_, None)
                            } else {
                                cons(arg_vals, dyn_)
                            };
                            xa_gtyp_chk_arg_pairs(hn, head(la), ptypes, state, tail(la))
                        }
                    } else {
                        dyn_
                    };
                    if al_truthy(&(xa_gtyp_widened_p(grhit))) {
                        cons(None, dyn1)
                    } else if (!grhit.is_none()) {
                        let fr = xa_gtyp_fresh_uvs_eval(grhit, None, None, None, tail(dyn1));
                        let rt = xa_gtyp_resolve_eval(nth(0, fr), head(dyn1), None);
                        cons(rt, cons(head(dyn1), nth(2, fr)))
                    } else if (al_truthy(&(isinf)) && (hn == curfn)) {
                        cons("__err__", dyn1)
                    } else if (!fnent.is_none()) {
                        cons(al_at(fnent, 2), dyn1)
                    } else {
                        let rbase = (if fhit.is_none() { None } else { xa_gtyp_norm_base(tail(fhit)) });
                        let rt = (if al_truthy(&(xa_typ_stypes_generic_p(rbase, st0))) { None } else { rbase });
                        cons(rt, dyn1)
                    }
                } else {
                    let rawps = head(ghit);
                    let rawret = tail(ghit);
                    if (!(argc == xa_list_len(rawps))) {
                        cons(None, dyn_)
                    } else {
                        let fhit = xa_sb_get_val(hn, ft2);
                        let fntps = xa_sb_get_val(concat(" ?gfntp:", hn), st0);
                        let fneff = xa_sb_get_val(concat(" ?gfneff:", hn), st0);
                        let fr0 = xa_gtyp_fresh_from_list(fntps, None, tail(dyn_));
                        let alltp = xa_sb_get_val(" ?all_tparams", st0);
                        let fr = xa_gtyp_fresh_tmap_loop(vec![rawps, rawret], alltp, head(fr0), tail(fr0));
                        let tmap1 = head(fr);
                        let dyn1 = cons(head(dyn_), tail(fr));
                        let iptypes0 = xa_gtyp_raw_list(rawps, tmap1, st0, None);
                        let iptypes = (if fneff.is_none() { iptypes0 } else { xa_gtyp_inst_eff_ptypes(iptypes0, fneff, None) });
                        let la = xa_gtyp_lit_args(args_orig, arg_vals, iptypes, env, state, dyn1, None);
                        let d0 = (if (argc == 1) { xa_gtyp_deref(head(head(la)), head(tail(la))) } else { None });
                        let ucheck = if ((argc == 1) &&
                                al_truthy(&(xa_gtyp_or_p(d0))) &&
                                pairp(nth(1, d0)) &&
                                pairp(tail(nth(1, d0))) &&
                                (xa_list_len(nth(1, d0)) <= xa_gtyp_or_lim()) &&
                                (head(xa_gtyp_arg_pairs_fit(head(la), iptypes, tail(la), 0)) >= 0)) {
                            xa_gtyp_gen_union_try(nth(1, d0), vec![hn, rawps, rawret, fhit, fntps, fneff, alltp, grhit, isinf, curfn, ft2, st0, grtbl], state, dyn_)
                        } else {
                            None
                        };
                        if (!ucheck.is_none()) {
                            ucheck
                        } else {
                            let dyn2a = xa_gtyp_chk_arg_pairs(hn, head(la), iptypes, state, tail(la));
                            let _sl = xa_gtyp_chk_strict_lam_args(args_orig, iptypes, state, dyn2a);
                            let dyn2b = xa_gtyp_refine_lambda_args(hn, args_orig, arg_vals, iptypes, env, state, dyn2a);
                            let dyn2 = xa_gtyp_eff_tp_note_ref(hn, xa_gtyp_tmap_names(tmap1), tmap1, state, dyn2b);
                            let emap = if fneff.is_none() {
                                None
                            } else {
                                xa_gtyp_bind_ret_only(hn, rawps, fneff, st0, xa_gtyp_bind_eff_work(xa_gtyp_push_eff_pairs(iptypes0, arg_vals, None, None), fneff, head(dyn2), None, None))
                            };
                            let _effok = if fneff.is_none() {
                                true
                            } else {
                                xa_gtyp_chk_call_eff_allowed(hn, xa_gtyp_eff_subst_one(xa_gtyp_fn_cap_eff(hn, st0), fneff, emap, sym("subst"), None), state)
                            };
                            if (!rawret.is_none()) {
                                let rtmap = xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, arg_vals, head(dyn2), grtbl);
                                let iret0 = xa_gtyp_raw_eval(rawret, rtmap, st0, None);
                                let iret = if fneff.is_none() {
                                    iret0
                                } else {
                                    xa_gtyp_rw_eff_eval(iret0, fneff, emap, sym("substt"), None)
                                };
                                let r0 = xa_gtyp_resolve_eval(iret, head(dyn2), None);
                                cons(xa_gtyp_erase_call_uvs(r0, cons(iret, iptypes)), dyn2)
                            } else if al_truthy(&(xa_gtyp_widened_p(grhit))) {
                                cons(None, dyn2)
                            } else if (!grhit.is_none()) {
                                let rtmap = xa_gtyp_call_ret_tmap(hn, tmap1, iptypes, arg_vals, head(dyn2), grtbl);
                                let ufr = xa_gtyp_fresh_uvs_eval(grhit, rtmap, None, None, tail(dyn2));
                                let dyn3 = cons(head(dyn2), nth(2, ufr));
                                let iret = if fneff.is_none() {
                                    nth(0, ufr)
                                } else {
                                    xa_gtyp_rw_eff_eval(nth(0, ufr), fneff, emap, sym("substt"), None)
                                };
                                let r0 = xa_gtyp_resolve_eval(iret, head(dyn3), None);
                                cons(xa_gtyp_erase_call_uvs(r0, vec![iret]), dyn3)
                            } else if (al_truthy(&(isinf)) && (hn == curfn)) {
                                cons("__err__", dyn2)
                            } else {
                                let rbase = (if fhit.is_none() { None } else { xa_gtyp_norm_base(tail(fhit)) });
                                let iret = (if al_truthy(&(xa_typ_stypes_generic_p(rbase, st0))) { None } else { rbase });
                                cons(xa_gtyp_resolve_eval(iret, head(dyn2), None), dyn2)
                            }
                        }
                    }
                }
            } else {
                let hn_2 = xa_bi_name(hn);
                let fast_bi = if (state[10].is_none() && (hn_2.len() > 0)) {
                    {
                        match al_at(hn_2, 0) {
                            98 => {
                                if ((argc == 2) && (hn_2 == "byte")) {
                                    let t0 = nth(0, arg_vals);
                                    let t1 = nth(1, arg_vals);
                                    if ((t0.is_none() || (t0 == "str")) && (t1.is_none() || (t1 == "i64"))) {
                                        "i64"
                                    } else {
                                        sym("slow")
                                    }
                                } else {
                                    sym("slow")
                                }
                            }
                            99 => {
                                if ((argc == 2) && (hn_2 == "cat")) {
                                    let t0 = nth(0, arg_vals);
                                    let t1 = nth(1, arg_vals);
                                    if ((t0.is_none() || (t0 == "str")) && (t1.is_none() || (t1 == "str"))) {
                                        "str"
                                    } else {
                                        sym("slow")
                                    }
                                } else {
                                    sym("slow")
                                }
                            }
                            101 => {
                                if ((argc == 2) && ((hn_2 == "eq") || (hn_2 == "equal"))) {
                                    "bool"
                                } else {
                                    sym("slow")
                                }
                            }
                            102 => {
                                if ((argc == 1) && (hn_2 == "f64p")) {
                                    "bool"
                                } else if ((argc == 2) && (hn_2.len() >= 3) && (al_at(hn_2, 1) == 120)) {
                                    let t0 = nth(0, arg_vals);
                                    let t1 = nth(1, arg_vals);
                                    if ((t0.is_none() || (t0 == "i64")) && (t1.is_none() || (t1 == "i64"))) {
                                        if al_truthy(&(xa_str_in(hn_2, "fx+", "fx-", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr"))) {
                                            "i64"
                                        } else if al_truthy(&(xa_str_in(hn_2, "fx=", "fx<", "fx>", "fx<=", "fx>="))) {
                                            "bool"
                                        } else {
                                            sym("slow")
                                        }
                                    } else {
                                        sym("slow")
                                    }
                                } else {
                                    sym("slow")
                                }
                            }
                            109 => {
                                if ((argc == 1) && (hn_2 == "mapp")) {
                                    "bool"
                                } else {
                                    sym("slow")
                                }
                            }
                            110 => {
                                if ((argc == 1) && ((hn_2 == "null") || (hn_2 == "not") || (hn_2 == "numberp"))) {
                                    "bool"
                                } else {
                                    sym("slow")
                                }
                            }
                            112 => {
                                if ((argc == 1) && (hn_2 == "pairp")) {
                                    "bool"
                                } else {
                                    sym("slow")
                                }
                            }
                            115 => {
                                if ((argc == 1) && (hn_2 == "str")) {
                                    "str"
                                } else if ((argc == 1) && ((hn_2 == "symbolp") || (hn_2 == "stringp"))) {
                                    "bool"
                                } else {
                                    sym("slow")
                                }
                            }
                            118 => {
                                if ((argc == 1) && (hn_2 == "vecp")) {
                                    "bool"
                                } else {
                                    sym("slow")
                                }
                            }
                            _ => {
                                sym("slow")
                            }
                        }
                    }
                } else {
                    sym("slow")
                };
                if (!(al_eq(fast_bi, sym("slow")))) {
                    cons(fast_bi, dyn_)
                } else if ((hn_2 == "error") || (hn_2 == "__xa_contract_fail")) {
                    let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                    cons("__err__", dyn_)
                } else if (hn_2 == "not") {
                    let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                    cons("bool", dyn_)
                } else if ((hn_2 == "vec") || (hn_2 == "__xa_raw_f64_struct") || (hn_2 == "__xa_raw_i64_struct")) {
                    let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                    xa_gtyp_eval_vec(hn_2, args_orig, arg_vals, state, dyn_)
                } else if (hn_2 == "__xa_raw_f64_ref") {
                    cons("f64", dyn_)
                } else if (hn_2 == "__xa_raw_i64_ref") {
                    cons("i64", dyn_)
                } else if ((hn_2 == "__xa_plain_vec_p") ||
                    (hn_2 == "__xa_raw_f64_struct_p") ||
                    (hn_2 == "__xa_raw_i64_struct_p")) {
                    cons("bool", dyn_)
                } else if (((hn_2 == "vec-ref") || (hn_2 == "at")) && (argc == 2)) {
                    let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                    let dyn1 = (if (hn_2 == "at") { xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn_) } else { dyn_ });
                    xa_gtyp_eval_vecref(hn_2, args_orig, arg_vals, env, state, dyn1)
                } else if (((hn_2 == "vec-set") || (hn_2 == "put")) && (argc == 3)) {
                    let _sl = xa_gtyp_chk_strict_lam_args(args_orig, xa_gtyp_vecset_strict_exps(args_orig, arg_vals, head(dyn_)), state, dyn_);
                    xa_gtyp_eval_vecset(hn_2, args_orig, arg_vals, state, dyn_)
                } else if ((hn_2 == "vec-make") && (argc == 2) && al_truthy(&(xa_vecn_len_ok_p(head(args_orig))))) {
                    let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                    let dyn1 = xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn_);
                    cons(xa_gtyp_mk_vn_k("vec", None, head(args_orig), sym("inf")), dyn1)
                } else if al_truthy(&(xa_gtyp_packed_bi_p(hn_2, argc))) {
                    let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                    let pres = xa_gtyp_eval_packed_vecn(hn_2, argc, args_orig, arg_vals, env, state, dyn_);
                    if (!pres.is_none()) {
                        pres
                    } else {
                        let dyn1 = xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn_);
                        cons(xa_gtyp_norm_base(xa_typ_builtin_ret(hn_2, argc)), dyn1)
                    }
                } else {
                    let hores = xa_gtyp_eval_ho_bi(hn_2, argc, args_orig, arg_vals, env, state, dyn_);
                    if (!hores.is_none()) {
                        hores
                    } else {
                        let _sl = xa_gtyp_chk_strict_lam_args(args_orig, None, state, dyn_);
                        let pres = xa_gtyp_eval_bi_poly(hn_2, argc, args_orig, arg_vals, state, dyn_);
                        if (!pres.is_none()) {
                            pres
                        } else {
                            let dyn1 = xa_gtyp_chk_bi_args(hn_2, argc, arg_vals, 0, state, dyn_);
                            if ((hn_2 == "int") && (argc == 1)) {
                                let t0 = xa_gtyp_deref(head(arg_vals), head(dyn1));
                                cons(
                                    (if ((t0 == "f64") || (t0 == "i64")) { "i64" } else { (if ((t0 == "int") || (t0 == "num")) { "int" } else { None }) }),
                                    dyn1
                                )
                            } else if al_truthy(&(xa_str_in(hn_2, "+", "-", "*", "/"))) {
                                let dyn2 = xa_gtyp_chk_num_ops(hn_2, arg_vals, state, dyn1);
                                cons((if (argc > 0) { xa_gtyp_num_res_type(arg_vals, head(dyn2), "i64") } else { "i64" }), dyn2)
                            } else if al_truthy(&(xa_str_in(hn_2, "<", "<=", ">", ">=", "="))) {
                                let dyn2 = xa_gtyp_chk_num_ops(hn_2, arg_vals, state, dyn1);
                                cons("bool", dyn2)
                            } else {
                                cons(xa_gtyp_norm_base(xa_typ_builtin_ret(hn_2, argc)), dyn1)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Builds `(arm-progn . refined-arm-env)` work items for every `case` clause using `xa-gtyp-case-arm-env`.
pub fn xa_gtyp_push_case_items(scrut: Val, cls: Val, env: Val, state: Val, dyn_: Val, acc: Val) -> Val {
    if cls.is_none() {
        reverse(acc)
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            xa_gtyp_push_case_items(scrut, tail(cls), env, state, dyn_, acc)
        } else {
            let aenv = xa_gtyp_case_arm_env(scrut, cl, env, state, dyn_);
            xa_gtyp_push_case_items(scrut, tail(cls), env, state, dyn_, cons(cons(xa_mac_mk_progn(tail(cl)), aenv), acc))
        }
    }
}

/// Checks whether a `case` form has an `else`/`t` default arm (required to avoid widening its join type to `nil`).
pub fn xa_gtyp_case_has_def_p(cls: Val, hasdef: Val) -> Val {
    if cls.is_none() {
        hasdef
    } else {
        let cl = head(cls);
        if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
            None
        } else {
            xa_gtyp_case_has_def_p(tail(cls), (if al_truthy(&(hasdef)) { hasdef } else { xa_case_is_def_head_p(head(cl)) }))
        }
    }
}

/// Tests whether a resolved generic type never holds `nil` at runtime: scalar, string, symbol, slice, pid, packed
/// vector, struct/ADT, function and non-`list` container types; `any`, `bool`, `list`, `(? T)` and variables may.
pub fn xa_gtyp_never_nil_p(tp: Val) -> Val {
    if stringp(tp) {
        al_or(
            xa_typ_is_struct_p(tp),
            || xa_str_in(
                tp,
                "i64",
                "f64",
                "str",
                "sym",
                "slice",
                "strbuf",
                "pid",
                "vec",
                "pvec",
                "map",
                "pair",
                "fn",
                "future",
                "i64-vec",
                "f64-vec",
                "f32-vec",
                "i32-vec",
                "u8-vec"
            )
        )
    } else if pairp(tp).is_none() {
        None
    } else if (head(tp) == "fn") {
        true
    } else if ((head(tp) == "g") || (head(tp) == "m")) {
        (stringp(nth(1, tp)) && (!(nth(1, tp) == "list")))
    } else if (head(tp) == "h") {
        (nth(1, tp) == "vec")
    } else if (head(tp) == "vn") {
        true
    } else if (head(tp) == "or") {
        xa_gtyp_never_nil_all_p(nth(1, tp))
    } else {
        None
    }
}

/// Tests whether every member of a closed union never holds `nil` at runtime.
pub fn xa_gtyp_never_nil_all_p(ms: Val) -> Val {
    if ms.is_none() {
        true
    } else if al_truthy(&(xa_gtyp_never_nil_p(head(ms)))) {
        xa_gtyp_never_nil_all_p(tail(ms))
    } else {
        None
    }
}

/// Recognizes a `cond` test naming an unmutated local whose flow-refined generic type never holds `nil`, so the clause
/// always runs (a nullable, `bool` or untyped local keeps the fallthrough).
pub fn xa_gtyp_cond_local_never_nil_p(test: Val, env: Val, state: Val, subst: Val) -> Val {
    if (test.is_none() || symbolp(test).is_none()) {
        None
    } else {
        let nm = test.to_string();
        let hit = xa_avl_get(nm, head(env));
        if (!hit.is_none()) {
            if (xa_sb_has_p(nm, state[4])).is_none() {
                xa_gtyp_never_nil_p(xa_gtyp_deref(tail(hit), subst))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Evaluates each reachable `cond` test before refining the environments for its body and fallthrough; `exh` records
/// that a never-`nil` local test already closed the fallthrough, and `tacc` holds pre-joined test-only clause types.
pub fn xa_gtyp_eval_cond(cls: Val, env: Val, arms: Val, tacc: Val, kstk: Val, state: Val, dyn_: Val, exh: Val) -> Val {
    if cls.is_none() {
        xa_gtyp_join_cond_arms(arms, tacc, exh, env, kstk, state, dyn_)
    } else if pairp(head(cls)) {
        xa_gtyp_eval(head(head(cls)), env, cons(vec![7, cls, env, arms, exh, tacc], kstk), state, dyn_)
    } else {
        xa_gtyp_eval_cond(tail(cls), env, arms, tacc, kstk, state, dyn_, exh)
    }
}

/// Joins the reachable `cond` bodies after the last reachable test, seeding the accumulator with pre-joined
/// test-only clause types `tacc`; a non-exhaustive `cond` falls through to `nil` (widened to `any`).
pub fn xa_gtyp_join_cond_arms(arms: Val, tacc: Val, exhaustive: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    let items = reverse(arms);
    if items.is_none() {
        xa_gtyp_cont((if (al_truthy(&(exhaustive)) && (!(tacc == "__err__"))) { tacc } else { None }), env, kstk, state, dyn_)
    } else {
        xa_gtyp_eval(head(head(items)), tail(head(items)), cons(vec![1, tacc, tail(items), exhaustive], kstk), state, dyn_)
    }
}

/// Tail-recursive helper pairing each expression in a list with its active generic type environment.
pub fn xa_gtyp_push_pairs_env_loop<A, B>(xs: Vec<A>, env: B, acc: XaCompAnaPairList<A, B>) -> XaCompAnaPairList<A, B> {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_gtyp_push_pairs_env_loop(tail(xs), env, cons(cons(head(xs), env), acc))
    }
}

/// Pairs a list of expressions with `env` for sequential generic type evaluation.
pub fn xa_gtyp_push_pairs_env<A, B>(xs: Vec<A>, env: B) -> XaCompAnaPairList<A, B> {
    xa_gtyp_push_pairs_env_loop(xs, env, None)
}

/// Pairs reachable short-circuit operands with flow-sensitive `then` (for `and`) or `else` (for `or`) refinements.
pub fn xa_gtyp_short_circuit_items(args: Val, truth: Val, env: Val, state: Val, dyn_: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let val = head(args);
        let done = cons(cons(val, env), acc);
        let next = xa_gtyp_f64_test_env(val, truth, env, state, head(dyn_));
        if al_truthy(&(next)) {
            let nenv = if al_truthy(&(truth)) {
                xa_gtyp_if_then_env(val, tail(next), state, dyn_)
            } else {
                xa_gtyp_if_else_env(val, tail(next), state, dyn_)
            };
            xa_gtyp_short_circuit_items(tail(args), truth, nenv, state, dyn_, done)
        } else {
            reverse(done)
        }
    }
}

/// Explicit-stack scan of tail positions (`if`/`cond`/`case` arms, `let`/`let*`/`progn` bodies) for a literal
/// `lambda`, so a typed `fn` let binding checks such branch lambdas bidirectionally instead of only by unification.
pub fn xa_gtyp_tail_lambda_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (pairp(e) && symbolp(head(e)) && al_truthy(&(xa_proper_list_p(e)))) {
            let hn = head(e).to_string();
            let args = tail(e);
            if (hn == "lambda") {
                true
            } else if (hn == "if") {
                xa_gtyp_tail_lambda_p((if pairp(args) { xa_rev_prepend(tail(args), rem) } else { rem }))
            } else if ((hn == "progn") || (hn == "let") || (hn == "let*")) {
                let body = (if (hn == "progn") { args } else { (if pairp(args) { tail(args) } else { None }) });
                xa_gtyp_tail_lambda_p((if pairp(body) { cons(xa_gtyp_last_elt(body), rem) } else { rem }))
            } else if ((hn == "cond") || (hn == "case")) {
                xa_gtyp_tail_lambda_p(xa_gtyp_push_clause_tails((if (hn == "case") { (if pairp(args) { tail(args) } else { None }) } else { args }), rem))
            } else if (hn == "or") {
                xa_gtyp_tail_lambda_p(xa_rev_prepend(args, rem))
            } else if (hn == "and") {
                xa_gtyp_tail_lambda_p((if pairp(args) { cons(xa_gtyp_last_elt(args), rem) } else { rem }))
            } else {
                xa_gtyp_tail_lambda_p(rem)
            }
        } else {
            xa_gtyp_tail_lambda_p(rem)
        }
    }
}

/// Returns the last element of a non-empty proper list.
pub fn xa_gtyp_last_elt(xs: Val) -> Val {
    if tail(xs).is_none() {
        head(xs)
    } else {
        xa_gtyp_last_elt(tail(xs))
    }
}

/// Pushes the final body expression of every well-formed `cond`/`case` clause onto worklist `rem`.
pub fn xa_gtyp_push_clause_tails(cls: Val, rem: Val) -> Val {
    if pairp(cls).is_none() {
        rem
    } else if (pairp(head(cls)) && al_truthy(&(xa_proper_list_p(head(cls)))) && pairp(tail(head(cls)))) {
        xa_gtyp_push_clause_tails(tail(cls), cons(xa_gtyp_last_elt(tail(head(cls))), rem))
    } else {
        xa_gtyp_push_clause_tails(tail(cls), rem)
    }
}

/// Evaluates sequence operands without propagating their final type, retaining each work charge.
pub fn xa_gtyp_eval_discard_args(args: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    if args.is_none() {
        xa_gtyp_cont(None, env, kstk, state, dyn_)
    } else {
        xa_gtyp_eval(head(args), env, cons(vec![4, xa_gtyp_push_pairs_env(tail(args), env), None, None], kstk), state, dyn_)
    }
}

/// Checks a typed uniqueness/let-annotation wrapper (including bidirectional typed-lambda, effect, and branch checks),
/// preserving parameter static types across contract snapshot wrappers.
pub fn xa_gtyp_eval_uniq(args: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    if (pairp(tail(args)) && pairp(tail(tail(args))) && al_truthy(&(xa_cc_copy_tag_p(nth(2, args))))) {
        xa_gtyp_eval(nth(1, nth(2, args)), env, kstk, state, dyn_)
    } else if (pairp(tail(args)) &&
        pairp(tail(tail(args))) &&
        pairp(nth(2, args)) &&
        (head(nth(2, args)) == sym("quote")) &&
        pairp(tail(nth(2, args)))) {
        let rawt = nth(1, nth(2, args));
        let declt = xa_gtyp_raw_eval(rawt, state[7], state[3], None);
        let rhs = nth(1, args);
        if (pairp(declt) &&
            (head(declt) == "fn") &&
            pairp(rhs) &&
            symbolp(head(rhs)) &&
            (head(rhs).to_string() == "lambda") &&
            pairp(tail(rhs))) {
            let lh = xa_parse_lambda_hdr(tail(rhs));
            let rawps = nth(0, lh);
            let hasret = nth(2, lh);
            let rawret = nth(3, lh);
            let lbody = nth(4, lh);
            let fps = nth(1, declt);
            let fret = nth(2, declt);
            let deff = xa_gtyp_fn_eff(declt);
            if (!(xa_list_len(rawps) == xa_list_len(fps))) {
                panic!("{}", concat("Type error in ", concat(state[0], concat(": let binding expected ", concat(xa_gtyp_fmt_eval(declt, head(dyn_), None), concat(", got ", concat(xa_list_len(rawps).to_string(), "-arg lambda")))))));
            } else {
                let br = xa_gtyp_bind_lam_expected(rawps, fps, env, state, dyn_);
                let nenv = head(br);
                let dyn0 = tail(br);
                let leff = xa_gtyp_lam_eff_body(lbody, nenv, state, head(dyn0));
                let _efchk = if ((!deff.is_none()) && (!(al_truthy(&(xa_gtyp_eff_sub_p(leff, deff)))))) {
                    panic!("{}", concat("Capability error in ", concat(state[0], concat(": function effect ", concat(xa_gtyp_fmt_eff(leff), concat(" exceeds expected ", xa_gtyp_fmt_eff(deff)))))))
                } else {
                    true
                };
                let dyn1 = if al_truthy(&(hasret)) {
                    {
                        let _rv = xa_gtyp_validate_body_type(rawret, state);
                        let dret = xa_gtyp_raw_eval(rawret, state[7], state[3], None);
                        let d1 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, dret, None), state, dyn0);
                        let ur = xa_gtyp_unify_one(dret, fret, d1);
                        if al_truthy(&(head(ur))) {
                            tail(ur)
                        } else {
                            panic!("{}", concat("Type error in ", concat(state[0], concat(": let binding expected return ", concat(xa_gtyp_fmt_eval(fret, head(d1), None), concat(", got ", xa_gtyp_fmt_eval(dret, head(d1), None)))))));
                        }
                    }
                } else {
                    xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, fret, None), state, dyn0)
                };
                xa_gtyp_cont(xa_gtyp_resolve_eval(declt, head(dyn1), None), env, kstk, state, dyn1)
            }
        } else if (pairp(declt) && (head(declt) == "fn") && al_truthy(&(xa_gtyp_tail_lambda_p(vec![rhs])))) {
            let dyn1 = xa_gtyp_chk_loop(vec![vec![rhs, env, declt]], state, dyn_);
            xa_gtyp_cont(xa_gtyp_resolve_eval(declt, head(dyn1), None), env, kstk, state, dyn1)
        } else if ((!declt.is_none()) &&
            pairp(rhs) &&
            symbolp(head(rhs)) &&
            (al_truthy(&(xa_str_in(head(rhs).to_string(), "if", "cond", "case", "progn", "let", "let*", "mv-let"))) ||
                ((head(rhs).to_string() == "lambda") &&
                    al_truthy(&({
                        let u = xa_gtyp_unwrap_opt(declt, head(dyn_));
                        (pairp(u) && (head(u) == "fn"))
                    }))) ||
                ((head(rhs).to_string() == "vec") &&
                    al_truthy(&({
                        let u = xa_gtyp_unwrap_opt(declt, head(dyn_));
                        (pairp(u) && ((head(u) == "g") && (nth(1, u) == "tuple")))
                    }))) ||
                ((head(rhs).to_string() == "values") && pairp(declt) && (head(declt) == "values")))) {
            let dyn1 = xa_gtyp_chk_loop(vec![vec![rhs, env, declt]], state, dyn_);
            xa_gtyp_cont(xa_gtyp_resolve_eval(declt, head(dyn1), None), env, kstk, state, dyn1)
        } else {
            xa_gtyp_eval(rhs, env, cons(vec![11, declt, env, rhs], kstk), state, dyn_)
        }
    } else if pairp(tail(args)) {
        xa_gtyp_eval(nth(1, args), env, kstk, state, dyn_)
    } else {
        xa_gtyp_cont(None, env, kstk, state, dyn_)
    }
}

/// Fast zero-frame evaluator for atomic arguments (literals and non-scheme local variables); returns `('ok . typ)` or `nil`.
pub fn xa_gtyp_try_atom_val(e: Val, lex: Val) -> Val {
    if e.is_none() {
        cons(sym("ok"), "nil")
    } else if f64p(e) {
        cons(sym("ok"), "f64")
    } else if numberp(e) {
        cons(sym("ok"), xa_gtyp_int_lit_type(e))
    } else if stringp(e) {
        cons(sym("ok"), "str")
    } else if symbolp(e) {
        let nm = e.to_string();
        let bh = xa_avl_get(nm, lex);
        if (!bh.is_none()) {
            let typ = tail(bh);
            if (pairp(typ) && (head(typ) == "poly")) {
                None
            } else {
                cons(sym("ok"), typ)
            }
        } else if al_eq(e, true) {
            cons(sym("ok"), "bool")
        } else {
            None
        }
    } else if pairp(e).is_none() {
        cons(sym("ok"), None)
    } else {
        None
    }
}

/// Explicit-stack generic type evaluator implementing bidirectional HM inference, flow-sensitive narrowing,
/// `let*` generalization, `mv-let`/`values` destructuring, `case`/`cond` joins, and lambda inference.
pub fn xa_gtyp_eval(expr: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    if expr.is_none() {
        xa_gtyp_cont("nil", env, kstk, state, dyn_)
    } else if f64p(expr) {
        xa_gtyp_cont("f64", env, kstk, state, dyn_)
    } else if numberp(expr) {
        xa_gtyp_cont(xa_gtyp_int_lit_type(expr), env, kstk, state, dyn_)
    } else if stringp(expr) {
        xa_gtyp_cont("str", env, kstk, state, dyn_)
    } else if symbolp(expr) {
        let nm = expr.to_string();
        let bh = xa_avl_get(nm, head(env));
        if (!bh.is_none()) {
            let typ = tail(bh);
            if typ.is_none() {
                xa_gtyp_cont(None, env, kstk, state, dyn_)
            } else {
                let ir = xa_gtyp_env_lookup_inst(typ, dyn_);
                xa_gtyp_cont(head(ir), env, kstk, state, tail(ir))
            }
        } else if al_eq(expr, true) {
            xa_gtyp_cont("bool", env, kstk, state, dyn_)
        } else {
            let fr = xa_gtyp_fn_ref_type(nm, state, dyn_);
            xa_gtyp_cont(head(fr), env, kstk, state, tail(fr))
        }
    } else if pairp(expr).is_none() {
        xa_gtyp_cont(None, env, kstk, state, dyn_)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_gtyp_eval(hd, env, cons(vec![0, "", expr, None, args, env], kstk), state, dyn_)
        } else {
            let __xar_case_k = hd;
            if __xar_case_k == sym("quote") {
                let qr = xa_gtyp_quote_eval(head(args), None, dyn_);
                xa_gtyp_cont(head(qr), env, kstk, state, tail(qr))
            } else if __xar_case_k == sym("progn") || __xar_case_k == sym("with-arena") {
                if args.is_none() {
                    xa_gtyp_cont(None, env, kstk, state, dyn_)
                } else if tail(args).is_none() {
                    xa_gtyp_eval(head(args), env, kstk, state, dyn_)
                } else {
                    xa_gtyp_eval(head(args), env, cons(vec![4, xa_gtyp_push_pairs_env(tail(args), env), true, None], kstk), state, dyn_)
                }
            } else if __xar_case_k == sym("let") || __xar_case_k == sym("let*") {
                let bnds = head(args);
                let body = tail(args);
                if body.is_none() {
                    xa_gtyp_cont(None, env, kstk, state, dyn_)
                } else {
                    let bprog = xa_mac_mk_progn(body);
                    if bnds.is_none() {
                        xa_gtyp_eval(bprog, env, kstk, state, dyn_)
                    } else {
                        let b0 = head(bnds);
                        let v0 = xa_mac_bnd_var(b0).to_string();
                        let r0 = nth(1, b0);
                        let bgid = tail(dyn_);
                        let fr = if al_eq(hd, sym("let*")) {
                            vec![3, v0, tail(bnds), bprog, env, bgid, r0]
                        } else {
                            vec![2, v0, tail(bnds), bprog, env, env, bgid, r0]
                        };
                        xa_gtyp_eval(r0, env, cons(fr, kstk), state, dyn_)
                    }
                }
            } else if __xar_case_k == sym("mv-let") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_gtyp_cont(None, env, kstk, state, dyn_)
                } else {
                    xa_gtyp_eval(nth(1, args), env, cons(vec![14, head(args), tail(tail(args)), env], kstk), state, dyn_)
                }
            } else if __xar_case_k == sym("lambda") {
                let lh = xa_parse_lambda_hdr(args);
                let rawps = nth(0, lh);
                let hasret = nth(2, lh);
                let rawret = nth(3, lh);
                let lbody = nth(4, lh);
                if lbody.is_none() {
                    xa_gtyp_cont(vec!["fn", xa_gtyp_mk_nils(xa_list_len(rawps), None), None], env, kstk, state, dyn_)
                } else {
                    let is_call_arg = (pairp(kstk) && ((head(kstk)[0] == 0) && ((!(head(kstk)[1] == "")) || pairp(head(kstk)[3]))));
                    let al = xa_gtyp_alloc_lam_params(rawps, env, tail(dyn_), None, state, (!al_truthy(&(is_call_arg))));
                    let nenv = nth(0, al);
                    let puvs = nth(1, al);
                    let dyn1 = cons(head(dyn_), nth(2, al));
                    let leff = xa_gtyp_lam_eff_body(lbody, nenv, state, head(dyn1));
                    if al_truthy(&(hasret)) {
                        let _rv = xa_gtyp_validate_body_type(rawret, state);
                        let declret = xa_gtyp_raw_eval(rawret, state[7], state[3], None);
                        let dyn2 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, declret, None), state, dyn1);
                        let subst2 = head(dyn2);
                        let rparams = xa_gtyp_resolve_list(puvs, subst2, None);
                        let rret = xa_gtyp_resolve_eval(declret, subst2, None);
                        let cparams = xa_gtyp_clean_orphan_uvs(puvs, rparams, cons(rret, rparams), subst2, None);
                        xa_gtyp_cont(xa_gtyp_mk_fn(cparams, rret, leff), env, kstk, state, dyn2)
                    } else {
                        xa_gtyp_eval(xa_mac_mk_progn(lbody), nenv, cons(vec![6, env, puvs, leff], kstk), state, dyn1)
                    }
                }
            } else if __xar_case_k == sym("values") {
                if args.is_none() {
                    xa_gtyp_cont(vec!["values", None], env, kstk, state, dyn_)
                } else if tail(args).is_none() {
                    xa_gtyp_eval(head(args), env, kstk, state, dyn_)
                } else {
                    xa_gtyp_eval(head(args), env, cons(vec![13, None, tail(args), env], kstk), state, dyn_)
                }
            } else if __xar_case_k == sym("future") {
                if pairp(args) {
                    let _wp = xa_gtyp_chk_worker_eff("future", xa_gtyp_lam_eff_body(vec![head(args)], env, state, head(dyn_)), state);
                    xa_gtyp_eval(head(args), env, cons(vec![15, env], kstk), state, dyn_)
                } else {
                    xa_gtyp_cont("future", env, kstk, state, dyn_)
                }
            } else if __xar_case_k == sym("if") {
                if (xa_list_len(args) == 3) {
                    xa_gtyp_eval(head(args), env, cons(vec![5, args, env, None], kstk), state, dyn_)
                } else if (xa_list_len(args) == 2) {
                    xa_gtyp_eval(head(args), env, cons(vec![5, vec![head(args), nth(1, args), None], env, true], kstk), state, dyn_)
                } else if args.is_none() {
                    xa_gtyp_cont(None, env, kstk, state, dyn_)
                } else {
                    xa_gtyp_eval(head(args), env, cons(vec![4, xa_gtyp_push_pairs_env(tail(args), env), None, None], kstk), state, dyn_)
                }
            } else if __xar_case_k == sym("cond") {
                xa_gtyp_eval_cond(args, env, None, "__err__", kstk, state, dyn_, None)
            } else if __xar_case_k == sym("case") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_gtyp_cont(None, env, kstk, state, dyn_)
                } else {
                    let scrut = head(args);
                    let hasdef = xa_gtyp_case_has_def_p(tail(args), None);
                    xa_gtyp_eval(scrut, env, cons(vec![8, scrut, tail(args), hasdef, env], kstk), state, dyn_)
                }
            } else if __xar_case_k == sym("and") {
                if args.is_none() {
                    xa_gtyp_cont("bool", env, kstk, state, dyn_)
                } else if tail(args).is_none() {
                    xa_gtyp_eval(head(args), env, cons(vec![9, env, None], kstk), state, dyn_)
                } else {
                    let items = xa_gtyp_short_circuit_items(args, true, env, state, dyn_, None);
                    xa_gtyp_eval(head(args), env, cons(vec![4, tail(items), true, vec![9, env, true]], kstk), state, dyn_)
                }
            } else if __xar_case_k == sym("or") {
                if args.is_none() {
                    xa_gtyp_cont("nil", env, kstk, state, dyn_)
                } else {
                    let items = xa_gtyp_short_circuit_items(args, None, env, state, dyn_, None);
                    xa_gtyp_eval(head(args), env, cons(vec![1, "__err__", tail(items), sym("or")], kstk), state, dyn_)
                }
            } else if __xar_case_k == sym("catch-return") || __xar_case_k == sym("return-val") {
                xa_gtyp_eval_discard_args(args, env, kstk, state, dyn_)
            } else {
                let hn = hd.to_string();
                if (hn == "__xa_vec_lit") {
                    let qr = if al_truthy(&(xa_typ_nullary_adt_literal(args, state[0], state[3]))) {
                        xa_gtyp_eval_vec("vec", args, vec!["i64"], state, dyn_)
                    } else {
                        xa_gtyp_quote_eval(expr, None, dyn_)
                    };
                    xa_gtyp_cont(head(qr), env, kstk, state, tail(qr))
                } else if (hn == "__xa_uniq") {
                    xa_gtyp_eval_uniq(args, env, kstk, state, dyn_)
                } else if (hn == "__xa_while") {
                    xa_gtyp_eval_discard_args(args, env, kstk, state, dyn_)
                } else if (hn == "__xa_setq") {
                    if pairp(tail(args)) {
                        xa_gtyp_eval(nth(1, args), env, kstk, state, dyn_)
                    } else {
                        xa_gtyp_cont(None, env, kstk, state, dyn_)
                    }
                } else if (((hn == "xa-try") || (hn == "__xa_b_xa-try")) &&
                    (xa_sb_has_p(hn, head(env))).is_none() &&
                    (xa_sb_has_p(hn, state[1])).is_none() &&
                    pairp(args) &&
                    tail(args).is_none() &&
                    pairp(head(args)) &&
                    symbolp(head(head(args))) &&
                    (head(head(args)).to_string() == "lambda")) {
                    let lps = (if pairp(tail(head(args))) { nth(1, head(args)) } else { None });
                    if pairp(lps) {
                        panic!("{}", concat("Type error in ", concat(state[0], concat(": xa-try expects a 0-argument thunk, got ", concat(xa_list_len(lps).to_string(), "-arg lambda")))));
                    } else {
                        xa_gtyp_eval(head(args), env, cons(vec![12, "vec", env], kstk), state, dyn_)
                    }
                } else if args.is_none() {
                    xa_gtyp_apply_call(hn, None, None, env, kstk, state, dyn_)
                } else if state[8].is_none() {
                    let lex = head(env);
                    let a0 = head(args);
                    let r1 = tail(args);
                    let v0 = xa_gtyp_try_atom_val(a0, lex);
                    if v0.is_none() {
                        xa_gtyp_eval(a0, env, cons(vec![0, hn, args, None, r1, env], kstk), state, dyn_)
                    } else if r1.is_none() {
                        xa_gtyp_apply_call(hn, args, vec![tail(v0)], env, kstk, state, dyn_)
                    } else {
                        let a1 = head(r1);
                        let r2 = tail(r1);
                        let v1 = xa_gtyp_try_atom_val(a1, lex);
                        if v1.is_none() {
                            xa_gtyp_eval(a1, env, cons(vec![0, hn, args, vec![tail(v0)], r2, env], kstk), state, dyn_)
                        } else if r2.is_none() {
                            xa_gtyp_apply_call(hn, args, vec![tail(v0), tail(v1)], env, kstk, state, dyn_)
                        } else {
                            let a2 = head(r2);
                            let r3 = tail(r2);
                            let v2 = xa_gtyp_try_atom_val(a2, lex);
                            if v2.is_none() {
                                xa_gtyp_eval(a2, env, cons(vec![0, hn, args, vec![tail(v1), tail(v0)], r3, env], kstk), state, dyn_)
                            } else if r3.is_none() {
                                xa_gtyp_apply_call(hn, args, vec![tail(v0), tail(v1), tail(v2)], env, kstk, state, dyn_)
                            } else {
                                xa_gtyp_eval(head(r3), env, cons(vec![0, hn, args, vec![tail(v2), tail(v1), tail(v0)], tail(r3), env], kstk), state, dyn_)
                            }
                        }
                    }
                } else {
                    xa_gtyp_eval(head(args), env, cons(vec![0, hn, args, None, tail(args), env], kstk), state, dyn_)
                }
            }
        }
    }
}

/// Continuation machine for `xa-gtyp-eval` managing call args, branch joins, `let*` scoping, `case`/`cond`
/// arms, and `setq` checks; each result type is first charged to the sandbox work clock (`xa-gtyp-charge`).
pub fn xa_gtyp_cont(val: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    let wlim = state[8];
    xa_gtyp_cont_at(val, env, kstk, state, (if wlim.is_none() { dyn_ } else { xa_gtyp_charge(val, wlim, dyn_) }))
}

/// Continuation dispatcher of `xa-gtyp-cont` once the sub-expression result has been charged to the work clock.
pub fn xa_gtyp_cont_at(val: Val, env: Val, kstk: Val, state: Val, dyn_: Val) -> Val {
    if kstk.is_none() {
        cons(val, dyn_)
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = fr[0];
        match kind {
            0 => {
                let done = fr[3];
                let todo = fr[4];
                let oenv = fr[5];
                let hn = fr[1];
                let args_orig = fr[2];
                if todo.is_none() {
                    let vals = (if done.is_none() { vec![val] } else { (if tail(done).is_none() { vec![head(done), val] } else { xa_rev_prepend(done, vec![val]) }) });
                    xa_gtyp_apply_call(hn, args_orig, vals, oenv, rem, state, dyn_)
                } else {
                    xa_gtyp_eval(head(todo), oenv, cons(vec![0, hn, args_orig, cons(val, done), tail(todo), oenv], rem), state, dyn_)
                }
            }
            1 => {
                let todo = fr[2];
                let keep = fr[3];
                let jval = if (al_eq(keep, sym("or")) && (!todo.is_none())) {
                    {
                        let dv = xa_gtyp_deref(val, head(dyn_));
                        if (dv == "nil") {
                            "__err__"
                        } else if (pairp(dv) && (head(dv) == "?")) {
                            nth(1, dv)
                        } else {
                            val
                        }
                    }
                } else {
                    val
                };
                let strict_p = al_or(state[10], || (al_eq(keep, sym("if2")) || (al_eq(keep, sym("or")) && todo.is_none())));
                let jr = xa_gtyp_join2_strict(fr[1], jval, dyn_, strict_p);
                let nacc = head(jr);
                let dyn1 = tail(jr);
                if todo.is_none() {
                    xa_gtyp_cont((if al_truthy(&(keep)) { (if nacc.is_none() { None } else { nacc }) } else { None }), env, rem, state, dyn1)
                } else {
                    let nx = head(todo);
                    xa_gtyp_eval(head(nx), tail(nx), cons(vec![1, nacc, tail(todo), keep], rem), state, dyn1)
                }
            }
            2 => {
                let vn = fr[1];
                let btodo = fr[2];
                let bprog = fr[3];
                let oenv = fr[4];
                let cenv = fr[5];
                let bgid = fr[6];
                let rhs0 = fr[7];
                let mset = state[4];
                let pval = xa_gtyp_primary_type(val, head(dyn_));
                let btyp = xa_gtyp_bind_val_type(vn, pval, bgid, mset, head(dyn_), state);
                let nenv = xa_gtyp_env_put_alias(vn, btyp, rhs0, oenv, mset, cenv);
                if btodo.is_none() {
                    xa_gtyp_eval(bprog, nenv, rem, state, dyn_)
                } else {
                    let bn = head(btodo);
                    let nvn = xa_mac_bnd_var(bn).to_string();
                    let nrhs = nth(1, bn);
                    xa_gtyp_eval(nrhs, oenv, cons(vec![2, nvn, tail(btodo), bprog, oenv, nenv, tail(dyn_), nrhs], rem), state, dyn_)
                }
            }
            3 => {
                let vn = fr[1];
                let btodo = fr[2];
                let bprog = fr[3];
                let cenv = fr[4];
                let bgid = fr[5];
                let rhs0 = fr[6];
                let mset = state[4];
                let pval = xa_gtyp_primary_type(val, head(dyn_));
                let btyp = xa_gtyp_bind_val_type(vn, pval, bgid, mset, head(dyn_), state);
                let nenv = xa_gtyp_env_put_alias(vn, btyp, rhs0, cenv, mset, cenv);
                if btodo.is_none() {
                    xa_gtyp_eval(bprog, nenv, rem, state, dyn_)
                } else {
                    let bn = head(btodo);
                    let nvn = xa_mac_bnd_var(bn).to_string();
                    let nrhs = nth(1, bn);
                    xa_gtyp_eval(nrhs, nenv, cons(vec![3, nvn, tail(btodo), bprog, nenv, tail(dyn_), nrhs], rem), state, dyn_)
                }
            }
            4 => {
                let todo = fr[1];
                let keep = fr[2];
                let after = fr[3];
                if todo.is_none() {
                    if (!after.is_none()) {
                        xa_gtyp_cont(val, env, cons(after, rem), state, dyn_)
                    } else {
                        xa_gtyp_cont((if al_truthy(&(keep)) { val } else { None }), env, rem, state, dyn_)
                    }
                } else {
                    let nx = head(todo);
                    if (tail(todo).is_none() && al_truthy(&(keep)) && after.is_none()) {
                        xa_gtyp_eval(head(nx), tail(nx), rem, state, dyn_)
                    } else {
                        xa_gtyp_eval(head(nx), tail(nx), cons(vec![4, tail(todo), keep, after], rem), state, dyn_)
                    }
                }
            }
            5 => {
                let args = fr[1];
                let oenv = fr[2];
                let snil = fr[3];
                let c0 = head(args);
                let e1 = nth(1, args);
                let e2 = nth(2, args);
                let yes = xa_gtyp_f64_test_env(c0, true, oenv, state, head(dyn_));
                let no = xa_gtyp_f64_test_env(c0, None, oenv, state, head(dyn_));
                let tenv = (if al_truthy(&(yes)) { xa_gtyp_if_then_env(c0, tail(yes), state, dyn_) } else { None });
                let eenv = (if al_truthy(&(no)) { xa_gtyp_if_else_env(c0, tail(no), state, dyn_) } else { None });
                if yes.is_none() {
                    if al_truthy(&(no)) {
                        xa_gtyp_eval(e2, eenv, rem, state, dyn_)
                    } else {
                        xa_gtyp_cont("__err__", env, rem, state, dyn_)
                    }
                } else if no.is_none() {
                    xa_gtyp_eval(e1, tenv, rem, state, dyn_)
                } else {
                    xa_gtyp_eval(e1, tenv, cons(
                        vec![1, "__err__", vec![cons(e2, eenv)], (if al_truthy(&(snil)) { sym("if2") } else { true })],
                        rem
                    ), state, dyn_)
                }
            }
            6 => {
                let oenv = fr[1];
                let puvs = fr[2];
                let leff = fr[3];
                let subst = head(dyn_);
                let rparams = xa_gtyp_resolve_list(puvs, subst, None);
                let rret = (if (val == "__err__") { None } else { xa_gtyp_resolve_eval(val, subst, None) });
                let cparams = xa_gtyp_clean_orphan_uvs(puvs, rparams, cons(rret, rparams), subst, None);
                xa_gtyp_cont(xa_gtyp_mk_fn(cparams, rret, leff), oenv, rem, state, dyn_)
            }
            7 => {
                let cls = fr[1];
                let oenv = fr[2];
                let arms = fr[3];
                let oexh = fr[4];
                let tacc = fr[5];
                let cl = head(cls);
                let test = head(cl);
                let isdef = xa_typ_cond_catch_all_p(test, head(oenv), state[1]);
                let branch = xa_gtyp_f64_test_env(test, true, oenv, state, head(dyn_));
                let next = xa_gtyp_f64_test_env(test, None, oenv, state, head(dyn_));
                let tenv = (if al_truthy(&(branch)) { xa_gtyp_if_then_env(test, tail(branch), state, dyn_) } else { None });
                let eenv = (if al_truthy(&(next)) { xa_gtyp_if_else_env(test, tail(next), state, dyn_) } else { None });
                let tonly = (if al_truthy(&(branch)) { tail(cl).is_none() } else { None });
                let narms = if (al_truthy(&(branch)) && (!al_truthy(&(tonly)))) {
                    cons(cons(xa_mac_mk_progn(tail(cl)), tenv), arms)
                } else {
                    arms
                };
                let strict_p = state[10];
                let dt = xa_gtyp_deref(xa_gtyp_primary_type(val, head(dyn_)), head(dyn_));
                let vt0 = (if al_truthy(&(isdef)) { "bool" } else { (if (pairp(dt) && (head(dt) == "?") && pairp(tail(dt))) { xa_gtyp_deref(nth(1, dt), head(dyn_)) } else { dt }) });
                let jr = if (tonly.is_none() || ((!al_truthy(&(isdef))) && (vt0 == "nil"))) {
                    cons(tacc, dyn_)
                } else {
                    xa_gtyp_join2_strict(tacc, vt0, dyn_, strict_p)
                };
                let ntacc = head(jr);
                let dyn1 = tail(jr);
                let closed = (if next.is_none() { true } else { isdef });
                let exh = if al_truthy(&(oexh)) {
                    oexh
                } else {
                    xa_gtyp_cond_local_never_nil_p(test, oenv, state, head(dyn1))
                };
                if (al_truthy(&(closed)) || tail(cls).is_none()) {
                    xa_gtyp_join_cond_arms(narms, ntacc, (if al_truthy(&(closed)) { closed } else { exh }), oenv, rem, state, dyn1)
                } else {
                    xa_gtyp_eval_cond(tail(cls), eenv, narms, ntacc, rem, state, dyn1, exh)
                }
            }
            8 => {
                let scrut = fr[1];
                let cls = fr[2];
                let hasdef = fr[3];
                let oenv = fr[4];
                let arms = xa_gtyp_push_case_items(scrut, cls, oenv, state, dyn_, None);
                if arms.is_none() {
                    xa_gtyp_cont(None, oenv, rem, state, dyn_)
                } else {
                    let a0 = head(arms);
                    xa_gtyp_eval(head(a0), tail(a0), cons(vec![1, "__err__", tail(arms), hasdef], rem), state, dyn_)
                }
            }
            10 => {
                let vnm = fr[1];
                let vexp = fr[2];
                let oenv = fr[3];
                if ((val == "__err__") || (val.is_none() && (xa_gtyp_eff_cast_bad_p(vexp, head(dyn_))).is_none())) {
                    xa_gtyp_cont(val, oenv, rem, state, dyn_)
                } else {
                    let ur = xa_gtyp_compat_one(val, vexp, dyn_);
                    if al_truthy(&(head(ur))) {
                        xa_gtyp_cont(val, oenv, rem, state, tail(ur))
                    } else {
                        panic!("{}", concat("Type error in ", concat(state[0], concat(": setq ", concat(vnm, concat(" expected ", concat(xa_gtyp_fmt_eval(vexp, head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(val, head(dyn_), None)))))))));
                    }
                }
            }
            11 => {
                let declt = fr[1];
                let oenv = fr[2];
                let cval = xa_gtyp_primary_type(val, head(dyn_));
                if declt.is_none() {
                    xa_gtyp_cont(cval, oenv, rem, state, dyn_)
                } else if (cval == "__err__") {
                    xa_gtyp_cont(declt, oenv, rem, state, dyn_)
                } else {
                    let ur0 = xa_gtyp_compat_one(cval, declt, dyn_);
                    let ur = if al_truthy(&(head(ur0))) {
                        ur0
                    } else {
                        xa_gtyp_lit_fit(fr[3], cval, declt, oenv, state, dyn_)
                    };
                    if al_truthy(&(head(ur))) {
                        let dyn1 = tail(ur);
                        xa_gtyp_cont(if (stringp(declt) && al_truthy(&(xa_gtyp_eff_erase_bad_p(cval, head(dyn1))))) {
                            xa_gtyp_resolve_eval(cval, head(dyn1), None)
                        } else {
                            xa_gtyp_resolve_eval(declt, head(dyn1), None)
                        }, oenv, rem, state, dyn1)
                    } else {
                        let da = xa_gtyp_deref(cval, head(dyn_));
                        let dk = xa_gtyp_deref(declt, head(dyn_));
                        if (pairp(da) &&
                            (head(da) == "fn") &&
                            pairp(dk) &&
                            (head(dk) == "fn") &&
                            (xa_list_len(nth(1, da)) == xa_list_len(nth(1, dk))) &&
                            (!(al_truthy(&(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(da), xa_gtyp_fn_eff(dk))))))) {
                            panic!("{}", concat("Capability error in ", concat(state[0], concat(": function effect ", concat(xa_gtyp_fmt_eff(xa_gtyp_fn_eff(da)), concat(" exceeds expected ", xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dk))))))));
                        } else {
                            panic!("{}", concat("Type error in ", concat(state[0], concat(": let binding expected ", concat(xa_gtyp_fmt_eval(declt, head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(cval, head(dyn_), None)))))));
                        }
                    }
                }
            }
            12 => {
                xa_gtyp_cont(fr[1], fr[2], rem, state, dyn_)
            }
            13 => {
                let ndone = cons(xa_gtyp_primary_type(val, head(dyn_)), fr[1]);
                let todo = fr[2];
                let oenv = fr[3];
                if todo.is_none() {
                    xa_gtyp_cont(vec!["values", reverse(ndone)], oenv, rem, state, dyn_)
                } else {
                    xa_gtyp_eval(head(todo), oenv, cons(vec![13, ndone, tail(todo), oenv], rem), state, dyn_)
                }
            }
            14 => {
                let vars = fr[1];
                let body = fr[2];
                let oenv = fr[3];
                let br = xa_gtyp_bind_mvlet(vars, val, oenv, state, dyn_);
                let nenv = head(br);
                let dyn1 = tail(br);
                if body.is_none() {
                    xa_gtyp_cont(None, oenv, rem, state, dyn1)
                } else {
                    xa_gtyp_eval(xa_mac_mk_progn(body), nenv, rem, state, dyn1)
                }
            }
            15 => {
                xa_gtyp_cont(vec!["g", "future", vec![xa_gtyp_primary_type(val, head(dyn_))]], fr[1], rem, state, dyn_)
            }
            _ => {
                let dval = xa_gtyp_deref(val, head(dyn_));
                let multi = fr[2];
                if ((dval == "bool") || (dval == "nil")) {
                    xa_gtyp_cont("bool", fr[1], rem, state, dyn_)
                } else if (al_truthy(&(multi)) && (!dval.is_none()) && (!(dval == "__err__"))) {
                    xa_gtyp_cont(xa_gtyp_mk_opt_k(dval, true), fr[1], rem, state, dyn_)
                } else {
                    xa_gtyp_cont((if al_truthy(&(multi)) { None } else { val }), fr[1], rem, state, dyn_)
                }
            }
        }
    }
}

/// Evaluates a tail expression in the generic typechecker and checks its result against the declared return type `exp`,
/// supporting `(values ...)`, `(? T)` subtyping, `(tuple ...)`, and `(fn ... eff)` sub-effecting.
pub fn xa_gtyp_chk_ret(expr: Val, env: Val, exp: Val, state: Val, dyn_: Val) -> Val {
    let er = xa_gtyp_eval(expr, env, None, state, dyn_);
    let tr = head(er);
    let dyn1 = tail(er);
    if (exp.is_none() && (xa_gtyp_eff_claim_neg_p(tr, head(dyn1))).is_none()) {
        dyn1
    } else {
        let dtr = xa_gtyp_deref(tr, head(dyn1));
        let dexp = xa_gtyp_deref(exp, head(dyn1));
        let strict_p = state[10];
        let chk_tr = if (strict_p.is_none() &&
                pairp(dtr) &&
                (head(dtr) == "values") &&
                (xa_nth_safe(2, dtr)).is_none() &&
                (!(pairp(dexp) && (head(dexp) == "values")))) {
            (if pairp(nth(1, dtr)) { head(nth(1, dtr)) } else { "nil" })
        } else {
            tr
        };
        let ur0 = xa_gtyp_compat_one(chk_tr, exp, dyn1);
        let ur = if al_truthy(&(head(ur0))) {
            ur0
        } else {
            xa_gtyp_lit_fit(expr, chk_tr, exp, env, state, dyn1)
        };
        if al_truthy(&(head(ur))) {
            tail(ur)
        } else if (pairp(dtr) &&
            (head(dtr) == "fn") &&
            pairp(dexp) &&
            (head(dexp) == "fn") &&
            (xa_list_len(nth(1, dtr)) == xa_list_len(nth(1, dexp))) &&
            (!(al_truthy(&(xa_gtyp_eff_sub_p(xa_gtyp_fn_eff(dtr), xa_gtyp_fn_eff(dexp))))))) {
            panic!("{}", concat("Capability error in ", concat(state[0], concat(": function effect ", concat(xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dtr)), concat(" exceeds expected ", xa_gtyp_fmt_eff(xa_gtyp_fn_eff(dexp))))))));
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": return expected ", concat(xa_gtyp_fmt_eval(exp, head(dyn1), None), concat(", got ", xa_gtyp_fmt_eval(tr, head(dyn1), None)))))));
        }
    }
}

/// Pushes body expressions onto the generic typecheck stack, forwarding `exp` only to the final tail expression.
pub fn xa_gtyp_chk_push_seq(exprs: Val, env: Val, exp: Val, stk: Val) -> Val {
    if exprs.is_none() {
        stk
    } else if tail(exprs).is_none() {
        cons(vec![head(exprs), env, exp], stk)
    } else {
        xa_gtyp_chk_push_seq(tail(exprs), env, exp, cons(vec![head(exprs), env, None], stk))
    }
}

/// Evaluates `let`/`let*` initializers in the generic typechecker and extends `cenv` with inferred/generalized types.
pub fn xa_gtyp_chk_let_bnds(bnds: Val, isstar: Val, oenv: Val, cenv: Val, state: Val, dyn_: Val) -> Val {
    if bnds.is_none() {
        cons(cenv, dyn_)
    } else {
        let b = head(bnds);
        let vn = xa_mac_bnd_var(b).to_string();
        let evalenv = (if al_truthy(&(isstar)) { cenv } else { oenv });
        let bgid = tail(dyn_);
        let er = xa_gtyp_eval(nth(1, b), evalenv, None, state, dyn_);
        let tb = xa_gtyp_primary_type(head(er), head(tail(er)));
        let dyn1 = tail(er);
        let tbind = xa_gtyp_bind_val_type(vn, tb, bgid, state[4], head(dyn1), state);
        xa_gtyp_chk_let_bnds(tail(bnds), isstar, oenv, xa_gtyp_env_put_alias(vn, tbind, nth(1, b), evalenv, state[4], cenv), state, dyn1)
    }
}

/// Checks the value of a reachable test-only `cond` clause, which is its truthy test (`t` for a catch-all keyword): the
/// test's generic type `tt` without a `(? T)` wrapper must fit `exp`; a `nil`-typed test never takes the clause.
pub fn xa_gtyp_chk_test_only(tt: Val, exp: Val, state: Val, dyn_: Val) -> Val {
    let dt = xa_gtyp_deref(xa_gtyp_primary_type(tt, head(dyn_)), head(dyn_));
    if (exp.is_none() || (dt == "nil") || (dt == "__err__")) {
        dyn_
    } else {
        let vt = if (pairp(dt) && (head(dt) == "?") && pairp(tail(dt))) {
            xa_gtyp_deref(nth(1, dt), head(dyn_))
        } else {
            dt
        };
        let ur = (if (vt == "nil") { cons(true, dyn_) } else { xa_gtyp_compat_one(vt, exp, dyn_) });
        if al_truthy(&(head(ur))) {
            tail(ur)
        } else {
            panic!("{}", concat("Type error in ", concat(state[0], concat(": return expected ", concat(xa_gtyp_fmt_eval(exp, head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(vt, head(dyn_), None)))))));
        }
    }
}

/// Checks reachable `cond` tests and queues bodies with flow-sensitive `then` and `else` refinements, stopping after a
/// catch-all and checking the implicit `nil` fallthrough against `exp` unless a never-`nil` local test (`exh`) closed it.
pub fn xa_gtyp_chk_cond_cls(cls: Val, env: Val, exp: Val, state: Val, dyn_: Val, stk: Val, exh: Val) -> Val {
    if cls.is_none() {
        cons(
            dyn_,
            (if (al_truthy(&(exh)) || exp.is_none()) { stk } else { cons(vec![None, env, exp], stk) })
        )
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_gtyp_chk_cond_cls(tail(cls), env, exp, state, dyn_, stk, exh)
        } else {
            let test = head(cl);
            let er = xa_gtyp_eval(test, env, None, state, dyn_);
            let dyn0 = tail(er);
            let isdef = xa_typ_cond_catch_all_p(test, head(env), state[1]);
            let branch = xa_gtyp_f64_test_env(test, true, env, state, head(dyn0));
            let next = xa_gtyp_f64_test_env(test, None, env, state, head(dyn0));
            let tenv = (if al_truthy(&(branch)) { xa_gtyp_if_then_env(test, tail(branch), state, dyn0) } else { None });
            let eenv = (if al_truthy(&(next)) { xa_gtyp_if_else_env(test, tail(next), state, dyn0) } else { None });
            let tonly = (if al_truthy(&(branch)) { tail(cl).is_none() } else { None });
            let dyn1 = if al_truthy(&(tonly)) {
                xa_gtyp_chk_test_only((if al_truthy(&(isdef)) { "bool" } else { head(er) }), exp, state, dyn0)
            } else {
                dyn0
            };
            let s1 = if (al_truthy(&(branch)) && (!al_truthy(&(tonly)))) {
                xa_gtyp_chk_push_seq(tail(cl), tenv, exp, stk)
            } else {
                stk
            };
            if (next.is_none() || al_truthy(&(isdef))) {
                cons(dyn1, s1)
            } else {
                xa_gtyp_chk_cond_cls(tail(cls), eenv, exp, state, dyn1, s1, if al_truthy(&(exh)) {
                    exh
                } else {
                    xa_gtyp_cond_local_never_nil_p(test, env, state, head(dyn1))
                })
            }
        }
    }
}

/// Pushes element-wise `(expr env expected_slot)` items onto the check stack for bidirectional `(vec ...)` vs `(tuple ...)` checks.
pub fn xa_gtyp_chk_push_tuple_elems(args: Val, es: Val, env: Val, stk: Val) -> Val {
    if (args.is_none() || es.is_none()) {
        stk
    } else {
        xa_gtyp_chk_push_tuple_elems(tail(args), tail(es), env, cons(vec![head(args), env, head(es)], stk))
    }
}

/// Queues `case` clause bodies onto the generic typecheck stack under each arm's ADT-refined environment,
/// checking implicit `nil` fallthrough against `exp` when no `else`/`t` default arm is present.
pub fn xa_gtyp_chk_case_cls(scrut: Val, cls: Val, hasdef: Val, env: Val, exp: Val, state: Val, dyn_: Val, stk: Val) -> Val {
    if cls.is_none() {
        if (al_truthy(&(hasdef)) || exp.is_none()) {
            stk
        } else {
            cons(vec![None, env, exp], stk)
        }
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_gtyp_chk_case_cls(scrut, tail(cls), hasdef, env, exp, state, dyn_, stk)
        } else {
            let nd = if al_truthy(&(hasdef)) {
                hasdef
            } else {
                (if pairp(tail(cl)) { xa_case_is_def_head_p(head(cl)) } else { None })
            };
            let aenv = xa_gtyp_case_arm_env(scrut, cl, env, state, dyn_);
            let s1 = if tail(cl).is_none() {
                (if exp.is_none() { stk } else { cons(vec![None, aenv, exp], stk) })
            } else {
                xa_gtyp_chk_push_seq(tail(cl), aenv, exp, stk)
            };
            xa_gtyp_chk_case_cls(scrut, tail(cls), nd, env, exp, state, dyn_, s1)
        }
    }
}

/// Pushes every expression in `xs` onto the generic typecheck stack with expected type `nil` (`any`).
pub fn xa_gtyp_chk_push_any_list(xs: Val, env: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_gtyp_chk_push_any_list(tail(xs), env, cons(vec![head(xs), env, None], stk))
    }
}

/// Explicit-stack bidirectional generic typechecker enforcing polymorphic argument, `let*`, `mv-let`, `lambda`,
/// `(tuple ...)`, `case`, `cond`, `if`, and return constraints.
pub fn xa_gtyp_chk_loop(stk: Val, state: Val, dyn_: Val) -> Val {
    if stk.is_none() {
        dyn_
    } else {
        let item = head(stk);
        let rem = tail(stk);
        let expr = head(item);
        let env = nth(1, item);
        let exp = nth(2, item);
        if pairp(expr).is_none() {
            if (exp.is_none() && state[8].is_none()) {
                xa_gtyp_chk_loop(rem, state, dyn_)
            } else {
                xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
            }
        } else {
            let hd = head(expr);
            let args = tail(expr);
            if symbolp(hd).is_none() {
                xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
            } else {
                let __xar_case_k = hd;
                if __xar_case_k == sym("quote") {
                    if (exp.is_none() && state[8].is_none()) {
                        xa_gtyp_chk_loop(rem, state, dyn_)
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                } else if __xar_case_k == sym("lambda") {
                    let dexp = xa_gtyp_unwrap_opt(exp, head(dyn_));
                    if (pairp(dexp) && (head(dexp) == "fn") && pairp(args)) {
                        let lh = xa_parse_lambda_hdr(args);
                        let rawps = nth(0, lh);
                        let hasret = nth(2, lh);
                        let rawret = nth(3, lh);
                        let lbody = nth(4, lh);
                        let fps = nth(1, dexp);
                        let fret = nth(2, dexp);
                        let deff = xa_gtyp_fn_eff(dexp);
                        if (!(xa_list_len(rawps) == xa_list_len(fps))) {
                            panic!("{}", concat("Type error in ", concat(state[0], concat(": return expected ", concat(xa_gtyp_fmt_eval(dexp, head(dyn_), None), concat(", got ", concat(xa_list_len(rawps).to_string(), "-arg lambda")))))));
                        } else {
                            let br = xa_gtyp_bind_lam_expected(rawps, fps, env, state, dyn_);
                            let nenv = head(br);
                            let dyn0 = tail(br);
                            let leff = xa_gtyp_lam_eff_body(lbody, nenv, state, head(dyn0));
                            let _efchk = if ((!deff.is_none()) && (!(al_truthy(&(xa_gtyp_eff_sub_p(leff, deff)))))) {
                                panic!("{}", concat("Capability error in ", concat(state[0], concat(": function effect ", concat(xa_gtyp_fmt_eff(leff), concat(" exceeds expected ", xa_gtyp_fmt_eff(deff)))))))
                            } else {
                                true
                            };
                            if al_truthy(&(hasret)) {
                                let _rv = xa_gtyp_validate_body_type(rawret, state);
                                let dret = xa_gtyp_raw_eval(rawret, state[7], state[3], None);
                                let ur = (if fret.is_none() { cons(true, dyn0) } else { xa_gtyp_unify_one(dret, fret, dyn0) });
                                if al_truthy(&(head(ur))) {
                                    xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, dret, rem), state, tail(ur))
                                } else {
                                    panic!("{}", concat("Type error in ", concat(state[0], concat(": return expected ", concat(xa_gtyp_fmt_eval(fret, head(dyn0), None), concat(", got ", xa_gtyp_fmt_eval(dret, head(dyn0), None)))))));
                                }
                            } else {
                                xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(lbody, nenv, fret, rem), state, dyn0)
                            }
                        }
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                } else if __xar_case_k == sym("vec") {
                    if (exp.is_none() &&
                        state[8].is_none() &&
                        state[10].is_none() &&
                        (xa_avl_get("vec", head(env))).is_none() &&
                        (xa_sb_get("vec", state[1])).is_none()) {
                        xa_gtyp_chk_loop(xa_gtyp_chk_push_any_list(args, env, rem), state, dyn_)
                    } else if ((!exp.is_none()) &&
                        (xa_avl_get("vec", head(env))).is_none() &&
                        (xa_sb_get("vec", state[1])).is_none() &&
                        al_truthy(&({
                            let dexp = xa_gtyp_unwrap_opt(exp, head(dyn_));
                            (pairp(dexp) && ((head(dexp) == "g") && (nth(1, dexp) == "tuple")))
                        }))) {
                        let dexp = xa_gtyp_unwrap_opt(exp, head(dyn_));
                        let es = nth(2, dexp);
                        if (xa_list_len(args) == xa_list_len(es)) {
                            xa_gtyp_chk_loop(xa_gtyp_chk_push_tuple_elems(args, es, env, rem), state, dyn_)
                        } else {
                            panic!("{}", concat("Type error in ", concat(state[0], concat(": return expected ", concat(xa_gtyp_fmt_eval(dexp, head(dyn_), None), concat(", got ", concat(xa_list_len(args).to_string(), "-element vec")))))));
                        }
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                } else if __xar_case_k == sym("list") {
                    if (exp.is_none() &&
                        state[8].is_none() &&
                        state[10].is_none() &&
                        (xa_avl_get("list", head(env))).is_none() &&
                        (xa_sb_get("list", state[1])).is_none()) {
                        xa_gtyp_chk_loop(xa_gtyp_chk_push_any_list(args, env, rem), state, dyn_)
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                } else if __xar_case_k == sym("cons") {
                    if (exp.is_none() &&
                        state[8].is_none() &&
                        state[10].is_none() &&
                        pairp(args) &&
                        pairp(tail(args)) &&
                        tail(tail(args)).is_none() &&
                        (xa_avl_get("cons", head(env))).is_none() &&
                        (xa_sb_get("cons", state[1])).is_none()) {
                        xa_gtyp_chk_loop(cons(vec![head(args), env, None], cons(vec![nth(1, args), env, None], rem)), state, dyn_)
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                } else if __xar_case_k == sym("values") {
                    if (exp.is_none() && state[8].is_none() && state[10].is_none()) {
                        xa_gtyp_chk_loop(xa_gtyp_chk_push_any_list(args, env, rem), state, dyn_)
                    } else {
                        let dexp = (if exp.is_none() { None } else { xa_gtyp_deref(exp, head(dyn_)) });
                        if (pairp(dexp) && (head(dexp) == "values") && (xa_list_len(args) == xa_list_len(nth(1, dexp)))) {
                            xa_gtyp_chk_loop(xa_gtyp_chk_push_tuple_elems(args, nth(1, dexp), env, rem), state, dyn_)
                        } else {
                            xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                        }
                    }
                } else if __xar_case_k == sym("error") {
                    if ((xa_sb_has_p("error", head(env))).is_none() && (xa_sb_get("error", state[1])).is_none()) {
                        xa_gtyp_chk_loop(rem, state, tail(xa_gtyp_eval(expr, env, None, state, dyn_)))
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                } else if __xar_case_k == sym("progn") || __xar_case_k == sym("with-arena") {
                    xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(args, env, exp, rem), state, dyn_)
                } else if __xar_case_k == sym("let") || __xar_case_k == sym("let*") {
                    let lr = xa_gtyp_chk_let_bnds(head(args), al_eq(hd, sym("let*")), env, env, state, dyn_);
                    xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(tail(args), head(lr), exp, rem), state, tail(lr))
                } else if __xar_case_k == sym("mv-let") {
                    let pr = xa_gtyp_eval(nth(1, args), env, None, state, dyn_);
                    let br = xa_gtyp_bind_mvlet(head(args), head(pr), env, state, tail(pr));
                    xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(tail(tail(args)), head(br), exp, rem), state, tail(br))
                } else if __xar_case_k == sym("if") {
                    let dyn1 = (if pairp(args) { tail(xa_gtyp_eval(head(args), env, None, state, dyn_)) } else { dyn_ });
                    let yes = if pairp(args) {
                        xa_gtyp_f64_test_env(head(args), true, env, state, head(dyn1))
                    } else {
                        cons(true, env)
                    };
                    let no = if pairp(args) {
                        xa_gtyp_f64_test_env(head(args), None, env, state, head(dyn1))
                    } else {
                        cons(true, env)
                    };
                    let tenv = (if (al_truthy(&(yes)) && pairp(args)) { xa_gtyp_if_then_env(head(args), tail(yes), state, dyn1) } else { (if al_truthy(&(yes)) { tail(yes) } else { env }) });
                    let eenv = (if (al_truthy(&(no)) && pairp(args)) { xa_gtyp_if_else_env(head(args), tail(no), state, dyn1) } else { (if al_truthy(&(no)) { tail(no) } else { env }) });
                    let s1 = if al_truthy(&(no)) {
                        cons(vec![(if pairp(tail(tail(args))) { nth(2, args) } else { None }), eenv, exp], rem)
                    } else {
                        rem
                    };
                    let s2 = if (al_truthy(&(yes)) && pairp(tail(args))) {
                        cons(vec![nth(1, args), tenv, exp], s1)
                    } else {
                        s1
                    };
                    xa_gtyp_chk_loop(s2, state, dyn1)
                } else if __xar_case_k == sym("cond") {
                    let cr = xa_gtyp_chk_cond_cls(args, env, exp, state, dyn_, rem, None);
                    xa_gtyp_chk_loop(tail(cr), state, head(cr))
                } else if __xar_case_k == sym("case") {
                    let dyn1 = (if pairp(args) { tail(xa_gtyp_eval(head(args), env, None, state, dyn_)) } else { dyn_ });
                    let s1 = (if pairp(tail(args)) { xa_gtyp_chk_case_cls(head(args), tail(args), None, env, exp, state, dyn1, rem) } else { (if exp.is_none() { rem } else { cons(vec![None, env, exp], rem) }) });
                    xa_gtyp_chk_loop(s1, state, dyn1)
                } else if __xar_case_k == sym("or") || __xar_case_k == sym("and") {
                    if (pairp(args) &&
                        (al_eq(hd, sym("or")) || tail(args).is_none()) &&
                        al_truthy(&(xa_gtyp_fn_exp_p(exp, dyn_)))) {
                        if al_eq(hd, sym("or")) {
                            xa_gtyp_chk_loop(xa_gtyp_chk_push_all(args, env, exp, rem), state, dyn_)
                        } else {
                            xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(args, env, exp, rem), state, dyn_)
                        }
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                } else {
                    let hn = hd.to_string();
                    if ((hn.len() > 0) && (al_at(hn, 0) == 95)) {
                        if (hn == "__xa_vec_lit") {
                            if (exp.is_none() && state[8].is_none()) {
                                xa_gtyp_chk_loop(rem, state, dyn_)
                            } else {
                                xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                            }
                        } else if ((hn == "__xa_contract_fail") || (hn == "__xa_b_error")) {
                            xa_gtyp_chk_loop(rem, state, tail(xa_gtyp_eval(expr, env, None, state, dyn_)))
                        } else if (hn == "__xa_uniq") {
                            if (pairp(tail(args)) && pairp(tail(tail(args)))) {
                                xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                            } else {
                                xa_gtyp_chk_loop((if pairp(tail(args)) { cons(vec![nth(1, args), env, exp], rem) } else { rem }), state, dyn_)
                            }
                        } else {
                            xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                        }
                    } else {
                        xa_gtyp_chk_loop(rem, state, xa_gtyp_chk_ret(expr, env, exp, state, dyn_))
                    }
                }
            }
        }
    }
}

/// Tests whether the expectation is a function type for bidirectional checking of short-circuit operands.
pub fn xa_gtyp_fn_exp_p(exp: Val, dyn_: Val) -> Val {
    let d = xa_gtyp_deref(exp, head(dyn_));
    (pairp(d) && (head(d) == "fn"))
}

/// Pushes `or` operands onto the check stack when expecting a function type `exp`: non-last operands may
/// produce `nil` (checked against `(? exp)`), while the final operand must satisfy `exp` directly.
pub fn xa_gtyp_chk_push_all(xs: Val, env: Val, exp: Val, rem: Val) -> Val {
    if pairp(xs).is_none() {
        rem
    } else if tail(xs).is_none() {
        cons(vec![head(xs), env, exp], rem)
    } else if head(xs).is_none() {
        xa_gtyp_chk_push_all(tail(xs), env, exp, rem)
    } else {
        xa_gtyp_chk_push_all(tail(xs), env, exp, cons(vec![head(xs), env, xa_gtyp_mk_opt(exp)], rem))
    }
}

/// Sentinel `grtbl` entry for a function whose inferred return type a later round contradicted: it reads as `any`
/// everywhere and is sticky, so polymorphic recursion can neither keep the stale round-1 type nor oscillate back to it.
pub fn xa_gtyp_widened_p(gr: Val) -> Val {
    (gr == "__any__")
}

/// Explicit-stack structural equality of two inferred types up to a consistent bijective renaming of `"uv"` variables
/// (fresh ids differ between inference rounds), used to detect the fixed point of `xa-gtyp-infer-fix`.
pub fn xa_gtyp_alpha_eq_loop(stk: Val, m1: Val, m2: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let pr = head(stk);
        let a = head(pr);
        let b = tail(pr);
        let rem = tail(stk);
        if (pairp(a) &&
            pairp(b) &&
            (head(a) == "uv") &&
            (head(b) == "uv") &&
            pairp(tail(a)) &&
            pairp(tail(b))) {
            let ka = (nth(1, a)).to_string();
            let kb = (nth(1, b)).to_string();
            let ha = xa_avl_get(ka, m1);
            let hb = xa_avl_get(kb, m2);
            if (ha.is_none() && hb.is_none()) {
                xa_gtyp_alpha_eq_loop(rem, xa_avl_put(ka, kb, m1), xa_avl_put(kb, ka, m2))
            } else if ((!ha.is_none()) && (!hb.is_none()) && (tail(ha) == kb) && (tail(hb) == ka)) {
                xa_gtyp_alpha_eq_loop(rem, m1, m2)
            } else {
                None
            }
        } else if (pairp(a) && pairp(b)) {
            xa_gtyp_alpha_eq_loop(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)), m1, m2)
        } else if (pairp(a) || pairp(b)) {
            None
        } else if (a == b) {
            xa_gtyp_alpha_eq_loop(rem, m1, m2)
        } else {
            None
        }
    }
}

/// Tests whether a function last inferred at stamp `s` (`nil`: never) read a callee entry that changed after it: some
/// callee in `cs` has a change stamp in `ctm` later than `s`.
pub fn xa_gtyp_stale_p(cs: Val, ctm: Val, s: Val) -> Val {
    if s.is_none() {
        true
    } else if cs.is_none() {
        None
    } else {
        let c = ctm.get(head(cs));
        if ((!c.is_none()) && (c > s)) {
            true
        } else {
            xa_gtyp_stale_p(tail(cs), ctm, s)
        }
    }
}

/// Runs one inter-procedural generic return-type inference pass over functions without explicit return annotations,
/// returning `(grtbl w changed clk itm ctm)`: an entry contradicted by this round (now `any`/bottom), or a self-recursive
/// function whose new type is not a fixed point of its own body (polymorphic recursion), is widened to the sticky
/// `"__any__"` sentinel; `changed` lists the names whose entry was added, altered (modulo uv renaming), or widened.
/// With a work budget `wlim` (Tier-1 sandbox) the work clock `w` carries over between functions. Each inference is
/// stamped from clock `clk` in `itm` and each entry change in `ctm`; unless `full`, a function none of whose `deps`
/// callees changed after its last stamp is skipped, since re-inferring it from identical inputs yields an alpha-equal
/// type (its own entry is settled by the self-recursion re-check), so `grtbl` and `changed` match a full round.
pub fn xa_gtyp_infer_round(names: Val, funs: Val, ft2: Val, st0: Val, has_gen: Val, msets: Val, selfs: Val, grtbl: Val, wlim: Val, w: Val, chg: Val, full: Val, deps: Val, clk: Val, itm: Val, ctm: Val) -> Val {
    if names.is_none() {
        vec![grtbl, w, chg, clk, itm, ctm]
    } else {
        let fn_ = head(names);
        let old = xa_sb_get_val(fn_, grtbl);
        if (al_truthy(&(xa_gtyp_widened_p(old))) ||
            (full.is_none() && (xa_gtyp_stale_p(deps.get(fn_), ctm, itm.get(fn_))).is_none())) {
            xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w, chg, full, deps, clk, itm, ctm)
        } else {
            let frec = funs.get(fn_);
            let params = nth(2, frec);
            let body = nth(3, frec);
            let midx = (if al_truthy(&(has_gen)) { xa_sb_get_val(" ?gfn-mono", st0) } else { None });
            let mono = (if midx.is_none() { None } else { midx.get(fn_) });
            let fnidx = (if mono.is_none() { xa_sb_get_val(" ?ft2-norm", st0) } else { None });
            let fnent = (if fnidx.is_none() { None } else { fnidx.get(fn_) });
            let sktmap = (if (!mono.is_none()) { None } else { (if has_gen.is_none() { None } else { {
                let tpidx = xa_sb_get_val(" ?gfntp-index", st0);
                let fntps = (if tpidx.is_none() { None } else { tpidx.get(fn_) });
                if fntps.is_none() {
                    None
                } else {
                    xa_gtyp_skolem_tmap(fntps, None)
                }
            } }) });
            let ptypes0 = (if (!mono.is_none()) { al_at(mono, 1) } else { (if (!fnent.is_none()) { al_at(fnent, 1) } else { {
                let gidx = (if al_truthy(&(has_gen)) { xa_sb_get_val(" ?gfn-index", st0) } else { None });
                let ghit = (if gidx.is_none() { None } else { gidx.get(fn_) });
                if ghit.is_none() {
                    let fhit = xa_sb_get_val(fn_, ft2);
                    if fhit.is_none() {
                        None
                    } else {
                        xa_gtyp_norm_list(head(fhit), None)
                    }
                } else {
                    xa_gtyp_raw_list(head(ghit), sktmap, st0, None)
                }
            } }) });
            let ptypes = xa_rest_fix_ptypes(fn_, st0, ptypes0);
            let mset = msets.get(fn_);
            let r1 = xa_gtyp_infer_one(fn_, params, body, ptypes, sktmap, funs, ft2, st0, mset, grtbl, wlim, w);
            let inf1 = head(r1);
            let good = ((!inf1.is_none()) && (!(inf1 == "__err__")));
            let fresh = if al_truthy(&(good)) {
                (old.is_none() || (xa_gtyp_alpha_eq_loop(vec![cons(old, inf1)], None, None)).is_none())
            } else {
                None
            };
            let selfr = (if al_truthy(&(fresh)) { xa_sb_has_p(fn_, selfs) } else { None });
            let r2 = if al_truthy(&(selfr)) {
                xa_gtyp_infer_one(fn_, params, body, ptypes, sktmap, funs, ft2, st0, mset, xa_sb_put(fn_, inf1, grtbl), wlim, tail(r1))
            } else {
                r1
            };
            let w1 = tail(r2);
            let inf = if (al_truthy(&(selfr)) &&
                    (xa_gtyp_alpha_eq_loop(vec![cons(inf1, head(r2))], None, None)).is_none()) {
                "__any__"
            } else {
                inf1
            };
            let itm1 = map_put(itm, fn_, clk);
            let clk1 = al_wrap((clk + 1));
            if good.is_none() {
                if old.is_none() {
                    xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w1, chg, full, deps, clk1, itm1, ctm)
                } else {
                    xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, xa_sb_put(fn_, "__any__", grtbl), wlim, w1, cons(fn_, chg), full, deps, clk1, itm1, map_put(ctm, fn_, clk))
                }
            } else if fresh.is_none() {
                xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w1, chg, full, deps, clk1, itm1, ctm)
            } else {
                xa_gtyp_infer_round(tail(names), funs, ft2, st0, has_gen, msets, selfs, xa_sb_put(fn_, inf, grtbl), wlim, w1, cons(fn_, chg), full, deps, clk1, itm1, map_put(ctm, fn_, clk))
            }
        }
    }
}

/// Evaluates one function body for return-type inference against `grtbl`, returning `(inferred-type . w)`
/// (an inferred `fn` type with no concrete part collapses to bare `"fn"`).
pub fn xa_gtyp_infer_one(fn_: Val, params: Val, body: Val, ptypes: Val, sktmap: Val, funs: Val, ft2: Val, st0: Val, mset: Val, grtbl: Val, wlim: Val, w: Val) -> Val {
    let env0 = xa_gtyp_env_bind_params(params, ptypes, cons(None, None));
    let state = xa_gtyp_make_state(fn_, funs, ft2, st0, mset, grtbl, true, sktmap, wlim);
    let er = xa_gtyp_eval(xa_typ_last_expr(body), env0, None, state, xa_gtyp_init_dyn(st0, wlim, w));
    let w1 = (if wlim.is_none() { w } else { tail(tail(er)) });
    let inf0 = xa_gtyp_resolve_eval(head(er), head(tail(er)), None);
    let inf = (if (pairp(inf0) &&
        (head(inf0) == "fn") &&
        (xa_gtyp_fn_has_concrete_p(inf0, head(tail(er)))).is_none()) { "fn" } else { (if ((inf0 == "nil") || (pairp(inf0) && (head(inf0) == "?"))) { None } else { xa_gtyp_widen_inf_opt(inf0) }) });
    cons(inf, w1)
}

/// Builds a symbol-keyed copy of `nset` mapping exact and lowercased symbols to canonical function names for fast lookup.
pub fn xa_gtyp_name_sym_set(names: Val, nset: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fn_ = head(names);
        let low = string_downcase(fn_.to_string());
        let canon = nset.get(low);
        let a1 = map_put(acc, string_to_symbol(fn_), canon);
        let a2 = (if (low == fn_) { a1 } else { map_put(a1, string_to_symbol(low), canon) });
        xa_gtyp_name_sym_set(tail(names), nset, a2)
    }
}

/// Caches non-self edges and case-insensitive self mentions in the original leaf order, using symbol-keyed O(1) lookup
/// to skip `string-downcase` on lowercase symbols.
pub fn xa_gtyp_body_callees(x: Val, stk: Val, nset: Val, nsym: Val, self_: Val, self_s: Val, self_ls: Val, seen: Val, acc: Val, selfr: Val) -> Val {
    let has_tail = pairp(x);
    let hd = (if al_truthy(&(has_tail)) { head(x) } else { x });
    let tl = (if al_truthy(&(has_tail)) { tail(x) } else { None });
    if (al_truthy(&(has_tail)) && pairp(hd)) {
        xa_gtyp_body_callees(hd, (if tl.is_none() { stk } else { cons(tl, stk) }), nset, nsym, self_, self_s, self_ls, seen, acc, selfr)
    } else if (symbolp(hd) && (!hd.is_none())) {
        if (al_eq(hd, self_s) || al_eq(hd, self_ls)) {
            if al_truthy(&(tl)) {
                xa_gtyp_body_callees(tl, stk, nset, nsym, self_, self_s, self_ls, seen, acc, true)
            } else if stk.is_none() {
                cons(true, acc)
            } else {
                xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self_, self_s, self_ls, seen, acc, true)
            }
        } else {
            let r0 = nsym.get(hd);
            if (!r0.is_none()) {
                let add = (!(al_truthy(&(xa_sb_has_p(r0, seen)))));
                let a1 = (if al_truthy(&(add)) { cons(r0, acc) } else { acc });
                let sn1 = (if al_truthy(&(add)) { xa_sb_put(r0, true, seen) } else { seen });
                if al_truthy(&(tl)) {
                    xa_gtyp_body_callees(tl, stk, nset, nsym, self_, self_s, self_ls, sn1, a1, selfr)
                } else if stk.is_none() {
                    cons(selfr, a1)
                } else {
                    xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self_, self_s, self_ls, sn1, a1, selfr)
                }
            } else {
                let s = hd.to_string();
                let slen = s.len();
                if al_truthy(&(xa_str_has_upper_p(s, 0, slen))) {
                    let k = string_downcase(s);
                    let is_self = (k == self_);
                    let r = (if (!al_truthy(&(is_self))) { nset.get(k) } else { None });
                    let add = (if al_truthy(&(r)) { (!(al_truthy(&(xa_sb_has_p(r, seen))))) } else { None });
                    let a1 = (if al_truthy(&(add)) { cons(r, acc) } else { acc });
                    let sn1 = (if al_truthy(&(add)) { xa_sb_put(r, true, seen) } else { seen });
                    let s1 = (if al_truthy(&(selfr)) { selfr } else { is_self });
                    if al_truthy(&(tl)) {
                        xa_gtyp_body_callees(tl, stk, nset, nsym, self_, self_s, self_ls, sn1, a1, s1)
                    } else if stk.is_none() {
                        cons(s1, a1)
                    } else {
                        xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self_, self_s, self_ls, sn1, a1, s1)
                    }
                } else if al_truthy(&(tl)) {
                    xa_gtyp_body_callees(tl, stk, nset, nsym, self_, self_s, self_ls, seen, acc, selfr)
                } else if stk.is_none() {
                    cons(selfr, acc)
                } else {
                    xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self_, self_s, self_ls, seen, acc, selfr)
                }
            }
        }
    } else if al_truthy(&(tl)) {
        xa_gtyp_body_callees(tl, stk, nset, nsym, self_, self_s, self_ls, seen, acc, selfr)
    } else if stk.is_none() {
        cons(selfr, acc)
    } else {
        xa_gtyp_body_callees(head(stk), tail(stk), nset, nsym, self_, self_s, self_ls, seen, acc, selfr)
    }
}

/// Keeps the original case-insensitive vertex mapping, including collisions with declared functions.
pub fn xa_gtyp_name_set(names: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_gtyp_name_set(tail(names), map_put(acc, string_downcase(head(names).to_string()), head(names)))
    }
}

/// Indexes bodies that participate in inference; declared returns and empty bodies have no inference step.
pub fn xa_gtyp_infer_names(names: Val, funs: Val, st0: Val, has_gen: Val, acc: Val) -> Val {
    xa_gtyp_infer_names_idx(names, funs, (if al_truthy(&(has_gen)) { xa_sb_get_val(" ?gfn-index", st0) } else { None }), acc)
}

/// Indexed worker for `xa-gtyp-infer-names` reading raw return annotations from `" ?gfn-index"`.
pub fn xa_gtyp_infer_names_idx(names: Val, funs: Val, gidx: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(names);
        let body = nth(3, funs.get(fn_));
        let rawret = (if gidx.is_none() { None } else { tail(gidx.get(fn_)) });
        xa_gtyp_infer_names_idx(tail(names), funs, gidx, (if (al_truthy(&(body)) && rawret.is_none()) { cons(fn_, acc) } else { acc }))
    }
}

/// Builds the forward dependency map and the self-mention set, retaining all vertices that can affect the old postorder.
/// A dependency on a declared function can still order inferred functions through its body; the reverse map is
/// rebuilt from `deps` by `xa-gtyp-rdeps-loop` only when a non-converged fixpoint needs it.
pub fn xa_gtyp_call_graph(ns: Val, nset: Val, nsym: Val, funs: Val, deps: Val, selfs: Val) -> Val {
    if ns.is_none() {
        cons(deps, selfs)
    } else {
        let fn_ = head(ns);
        let body = nth(3, funs.get(fn_));
        let low = string_downcase(fn_);
        let rel = if al_truthy(&(body)) {
            xa_gtyp_body_callees(body, None, nset, nsym, low, string_to_symbol(fn_), string_to_symbol(low), None, None, None)
        } else {
            None
        };
        let cs = (if rel.is_none() { None } else { tail(rel) });
        xa_gtyp_call_graph(tail(ns), nset, nsym, funs, (if al_truthy(&(cs)) { map_put(deps, fn_, cs) } else { deps }), if (al_truthy(&(rel)) && al_truthy(&(head(rel)))) {
            xa_sb_put(fn_, true, selfs)
        } else {
            selfs
        })
    }
}

/// Records `fn` as a caller of every callee in `cs` in the reverse call map.
pub fn xa_gtyp_add_callers(cs: Val, fn_: Val, rdeps: Val) -> Val {
    if cs.is_none() {
        rdeps
    } else {
        xa_gtyp_add_callers(tail(cs), fn_, xa_sb_put(head(cs), cons(fn_, xa_sb_get_val(head(cs), rdeps)), rdeps))
    }
}

/// Rebuilds the reverse call map from the forward `deps` of `xa-gtyp-call-graph`, visiting vertices `ns` in the same
/// order so every callee's caller list matches an eager build.
pub fn xa_gtyp_rdeps_loop(ns: Val, deps: Val, rdeps: Val) -> Val {
    if ns.is_none() {
        rdeps
    } else {
        xa_gtyp_rdeps_loop(tail(ns), deps, xa_gtyp_add_callers(deps.get(head(ns)), head(ns), rdeps))
    }
}

/// Marks the exact names to retain after touring the full dependency graph.
pub fn xa_gtyp_name_set_exact(names: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_gtyp_name_set_exact(tail(names), map_put(acc, head(names), true))
    }
}

/// Explicit-stack DFS in the original edge order, yielding only vertices with an inference step.
pub fn xa_gtyp_topo_loop(todo: Val, stk: Val, deps: Val, seen: Val, active: Val, acc: Val) -> Val {
    if pairp(stk) {
        let fr = head(stk);
        let fn_ = head(fr);
        let rem = tail(fr);
        let rest = tail(stk);
        if rem.is_none() {
            xa_gtyp_topo_loop(todo, rest, deps, seen, active, (if (active.is_none() || active.contains_key(fn_)) { cons(fn_, acc) } else { acc }))
        } else if seen.contains_key(head(rem)) {
            xa_gtyp_topo_loop(todo, cons(cons(fn_, tail(rem)), rest), deps, seen, active, acc)
        } else {
            let c = head(rem);
            xa_gtyp_topo_loop(todo, cons(cons(c, deps.get(c)), cons(cons(fn_, tail(rem)), rest)), deps, map_put(seen, c, true), active, acc)
        }
    } else if todo.is_none() {
        reverse(acc)
    } else if seen.contains_key(head(todo)) {
        xa_gtyp_topo_loop(tail(todo), stk, deps, seen, active, acc)
    } else {
        xa_gtyp_topo_loop(tail(todo), vec![cons(head(todo), deps.get(head(todo)))], deps, map_put(seen, head(todo), true), active, acc)
    }
}

/// Widens the entries changed in a non-converged last round and every inferred entry that transitively depends on
/// them (it may have been computed from their stale values) to `"__any__"`; unrelated entries keep their types.
pub fn xa_gtyp_widen_deps(work: Val, rdeps: Val, grtbl: Val, seen: Val) -> Val {
    if work.is_none() {
        grtbl
    } else if al_truthy(&(xa_sb_has_p(head(work), seen))) {
        xa_gtyp_widen_deps(tail(work), rdeps, grtbl, seen)
    } else {
        let fn_ = head(work);
        let g2 = (if (xa_sb_get_val(fn_, grtbl)).is_none() { grtbl } else { xa_sb_put(fn_, "__any__", grtbl) });
        xa_gtyp_widen_deps(xa_rev_prepend(xa_sb_get_val(fn_, rdeps), tail(work)), rdeps, g2, xa_sb_put(fn_, true, seen))
    }
}

/// Re-runs inference rounds (in call-graph postorder) from `grtbl` until a round changes nothing (a consistent fixed
/// point, so no stale round-1 type survives a later widening); after `left` more rounds without convergence the last
/// round's changes and their transitive dependents (through the reverse map of `deps` over `cgnames`) are widened.
/// Rounds re-infer only stale functions unless `full`. Returns `(grtbl . w)`.
pub fn xa_gtyp_infer_fix(names: Val, funs: Val, ft2: Val, st0: Val, has_gen: Val, msets: Val, selfs: Val, grtbl: Val, wlim: Val, w: Val, left: Val, cgnames: Val, deps: Val, chg: Val, full: Val, clk: Val, itm: Val, ctm: Val) -> Val {
    if (left <= 0) {
        cons(xa_gtyp_widen_deps(chg, xa_gtyp_rdeps_loop(cgnames, deps, None), grtbl, None), w)
    } else {
        let r = xa_gtyp_infer_round(names, funs, ft2, st0, has_gen, msets, selfs, grtbl, wlim, w, None, full, deps, clk, itm, ctm);
        if (nth(2, r)).is_none() {
            cons(nth(0, r), nth(1, r))
        } else {
            xa_gtyp_infer_fix(names, funs, ft2, st0, has_gen, msets, selfs, nth(0, r), wlim, nth(1, r), (left - 1), cgnames, deps, nth(2, r), full, nth(3, r), nth(4, r), nth(5, r))
        }
    }
}

/// True when any element in type list `ts` is a compound pair (`(g ...)`, `(fn ...)`, `(or ...)`, etc.).
pub fn xa_gtyp_list_has_pair_p(ts: Val) -> Val {
    if ts.is_none() {
        None
    } else if pairp(head(ts)) {
        true
    } else {
        xa_gtyp_list_has_pair_p(tail(ts))
    }
}

/// Runs generic bidirectional typechecking across every function in the module using inferred `grtbl` return types,
/// carrying the sandbox work clock `w` across functions when `wlim` is set; returns the final clock.
pub fn xa_gtyp_chk_defuns(names: Val, funs: Val, ft2: Val, st0: Val, has_gen: Val, msets: Val, grtbl: Val, wlim: Val, w: Val) -> Val {
    xa_gtyp_chk_defuns_idx(names, funs, ft2, st0, has_gen, (if al_truthy(&(has_gen)) { xa_sb_get_val(" ?gfn-index", st0) } else { None }), (if al_truthy(&(has_gen)) { xa_sb_get_val(" ?gfn-mono", st0) } else { None }), (if al_truthy(&(has_gen)) { xa_sb_get_val(" ?gfntp-index", st0) } else { None }), (if al_truthy(&(has_gen)) { xa_sb_get_val(" ?gfneff-index", st0) } else { None }), xa_sb_get_val(" ?ft2-norm", st0), msets, grtbl, wlim, w)
}

/// Indexed worker for `xa-gtyp-chk-defuns` reusing precomputed monomorphic and normalized signature tables.
pub fn xa_gtyp_chk_defuns_idx(names: Val, funs: Val, ft2: Val, st0: Val, has_gen: Val, gidx: Val, midx: Val, tpidx: Val, efidx: Val, fnidx: Val, msets: Val, grtbl: Val, wlim: Val, w: Val) -> Val {
    if names.is_none() {
        w
    } else {
        let fn_ = head(names);
        let frec = funs.get(fn_);
        let params = nth(2, frec);
        let body = nth(3, frec);
        if body.is_none() {
            xa_gtyp_chk_defuns_idx(tail(names), funs, ft2, st0, has_gen, gidx, midx, tpidx, efidx, fnidx, msets, grtbl, wlim, w)
        } else {
            let mono = (if midx.is_none() { None } else { midx.get(fn_) });
            let fnent = (if (mono.is_none() && (!fnidx.is_none())) { fnidx.get(fn_) } else { None });
            let ghit = (if ((!mono.is_none()) || gidx.is_none()) { None } else { gidx.get(fn_) });
            let rawps = (if ghit.is_none() { None } else { head(ghit) });
            let rawret = (if ghit.is_none() { None } else { tail(ghit) });
            let fntps = (if ((!mono.is_none()) || tpidx.is_none()) { None } else { tpidx.get(fn_) });
            let sktmap0 = (if fntps.is_none() { None } else { xa_gtyp_skolem_tmap(fntps, None) });
            let sktmap = if (mono.is_none() && (!efidx.is_none()) && efidx.contains_key(fn_)) {
                xa_gtyp_ret_only_tmap(fn_, rawps, st0, sktmap0)
            } else {
                sktmap0
            };
            let fhit = (if ((!mono.is_none()) || (!fnent.is_none())) { None } else { xa_sb_get_val(fn_, ft2) });
            let ptypes0 = (if (!mono.is_none()) { al_at(mono, 1) } else { (if (!fnent.is_none()) { al_at(fnent, 1) } else { (if ghit.is_none() { (if fhit.is_none() { None } else { xa_gtyp_norm_list(head(fhit), None) }) } else { xa_gtyp_raw_list(rawps, sktmap, st0, None) }) }) });
            let ptypes = xa_rest_fix_ptypes(fn_, st0, ptypes0);
            let ret = (if (!mono.is_none()) { if al_truthy(&(al_at(mono, 2))) {
                al_at(mono, 3)
            } else {
                {
                    let fh = xa_sb_get_val(fn_, ft2);
                    let rb = (if fh.is_none() { None } else { xa_gtyp_norm_base(tail(fh)) });
                    if (al_truthy(&(has_gen)) && al_truthy(&(xa_typ_stypes_generic_p(rb, st0)))) {
                        None
                    } else {
                        rb
                    }
                }
            } } else { (if (!fnent.is_none()) { al_at(fnent, 2) } else { (if (!rawret.is_none()) { xa_gtyp_raw_eval(rawret, sktmap, st0, None) } else { {
                let rbase = (if fhit.is_none() { None } else { xa_gtyp_norm_base(tail(fhit)) });
                if (al_truthy(&(has_gen)) && al_truthy(&(xa_typ_stypes_generic_p(rbase, st0)))) {
                    None
                } else {
                    rbase
                }
            } }) }) });
            let mset = msets.get(fn_);
            let env0 = xa_gtyp_env_bind_params(params, ptypes, cons(None, None));
            let state = xa_gtyp_make_state(fn_, funs, ft2, st0, mset, grtbl, None, sktmap, wlim);
            let dyn0 = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(body, env0, ret, None), state, xa_gtyp_init_dyn(st0, wlim, w));
            let dyn_ = xa_gtyp_eff_tp_drain(state, dyn0);
            xa_gtyp_chk_defuns_idx(tail(names), funs, ft2, st0, has_gen, gidx, midx, tpidx, efidx, fnidx, msets, grtbl, wlim, (if wlim.is_none() { w } else { tail(dyn_) }))
        }
    }
}

/// Single-pass index builder over `st0` keys collecting raw signatures, function type/effect params, `" ?user_std:"`,
/// and whether any `struct:`/`data:` entries exist.
pub fn xa_gtyp_index_all(keys: Val, st0: Val, gidx: Val, tpidx: Val, efidx: Val, has_ustd: Val, has_sd: Val) -> Val {
    if keys.is_none() {
        vec![gidx, tpidx, efidx, has_ustd, has_sd]
    } else {
        let k = head(keys);
        let n = k.len();
        if ((n >= 6) && al_truthy(&(string_eq_at(k, 0, " ?gfn:")))) {
            xa_gtyp_index_all(tail(keys), st0, map_put(gidx, (&k[6..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), st0.get(k)), tpidx, efidx, has_ustd, has_sd)
        } else if ((n >= 8) && al_truthy(&(string_eq_at(k, 0, " ?gfntp:")))) {
            xa_gtyp_index_all(tail(keys), st0, gidx, map_put(tpidx, (&k[8..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), st0.get(k)), efidx, has_ustd, has_sd)
        } else if ((n >= 9) && al_truthy(&(string_eq_at(k, 0, " ?gfneff:")))) {
            xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, map_put(efidx, (&k[9..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), st0.get(k)), has_ustd, has_sd)
        } else if (has_ustd.is_none() && (n >= 11) && al_truthy(&(string_eq_at(k, 0, " ?user_std:")))) {
            xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, efidx, true, has_sd)
        } else if (has_sd.is_none() &&
            (((n >= 7) && al_truthy(&(string_eq_at(k, 0, "struct:")))) ||
                ((n >= 5) && al_truthy(&(string_eq_at(k, 0, "data:")))))) {
            xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, efidx, has_ustd, true)
        } else {
            xa_gtyp_index_all(tail(keys), st0, gidx, tpidx, efidx, has_ustd, has_sd)
        }
    }
}

/// Precomputes evaluated monomorphic signatures `#(argc iptypes has-rawret iret has-compound all-nil-p)` for every
/// non-generic, non-effect-poly function in `gidx` so call sites and body checks skip raw-type re-evaluation.
pub fn xa_gtyp_build_mono(ks: Val, gidx: Val, tpidx: Val, efidx: Val, alltp: Val, st0: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let fn_ = head(ks);
        let ghit = gidx.get(fn_);
        let rawps = head(ghit);
        let rawret = tail(ghit);
        if ((al_truthy(&(tpidx)) && tpidx.contains_key(fn_)) ||
            (al_truthy(&(efidx)) && efidx.contains_key(fn_))) {
            xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc)
        } else if (rawret.is_none() && al_truthy(&(xa_gtyp_all_nil_p(rawps)))) {
            xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, map_put(acc, fn_, vec![xa_list_len(rawps), rawps, None, None, None, true]))
        } else if ((!alltp.is_none()) &&
            (!(head(xa_gtyp_fresh_tmap_loop(vec![rawps, rawret], alltp, None, 0))).is_none())) {
            xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc)
        } else {
            let iptypes = xa_gtyp_raw_list(rawps, None, st0, None);
            let hasret = (!rawret.is_none());
            let iret = (if al_truthy(&(hasret)) { xa_gtyp_raw_eval(rawret, None, st0, None) } else { None });
            let bigret = if al_truthy(&(hasret)) {
                (pairp(iret) && (xa_gtyp_size_n(vec![iret], None, 0, xa_gtyp_size_lim()) > xa_gtyp_size_lim()))
            } else {
                None
            };
            if al_truthy(&(bigret)) {
                xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, acc)
            } else {
                let hasc = xa_gtyp_list_has_pair_p(iptypes);
                let allnil = xa_gtyp_all_nil_p(iptypes);
                xa_gtyp_build_mono(tail(ks), gidx, tpidx, efidx, alltp, st0, map_put(acc, fn_, vec![xa_list_len(rawps), iptypes, hasret, iret, hasc, allnil]))
            }
        }
    }
}

/// Pre-normalizes `ft2` signatures not covered by `gidx` into `#(argc ptypes ret has-compound all-nil-p)`.
pub fn xa_gtyp_build_ft2_norm(ks: Val, ft2: Val, gidx: Val, has_gen: Val, st0: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let fn_ = head(ks);
        if (al_truthy(&(gidx)) && gidx.contains_key(fn_)) {
            xa_gtyp_build_ft2_norm(tail(ks), ft2, gidx, has_gen, st0, acc)
        } else {
            let fhit = ft2.get(fn_);
            let ptypes = xa_gtyp_norm_list(head(fhit), None);
            let rbase = xa_gtyp_norm_base(tail(fhit));
            let rt = if (al_truthy(&(has_gen)) && al_truthy(&(xa_typ_stypes_generic_p(rbase, st0)))) {
                None
            } else {
                rbase
            };
            let hasc = xa_gtyp_list_has_pair_p(ptypes);
            let allnil = xa_gtyp_all_nil_p(ptypes);
            xa_gtyp_build_ft2_norm(tail(ks), ft2, gidx, has_gen, st0, map_put(acc, fn_, vec![xa_list_len(ptypes), ptypes, rt, hasc, allnil]))
        }
    }
}

/// Pre-indexes raw signatures once for this checker invocation, including cross-module signatures.
pub fn xa_gtyp_index_raws(keys: Val, st0: Val, acc: Val) -> Val {
    if keys.is_none() {
        acc
    } else {
        let k = head(keys);
        let n = k.len();
        let a1 = if ((n >= 6) && al_truthy(&(string_eq_at(k, 0, " ?gfn:")))) {
            xa_sb_put(
                (&k[6..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                st0.get(k),
                acc
            )
        } else {
            acc
        };
        xa_gtyp_index_raws(tail(keys), st0, a1)
    }
}

/// Runs postorder return inference and bottom-flag discovery before checking each definition.
/// The sandbox keeps the original order of every charged inference, probe, and body check. A module with generics
/// also records its mutation sets (for generic re-checks) and its nominal effect-claim table in `st0`.
pub fn xa_gtyp_check_mod_lim(names: Val, funs: Val, tops: Val, ft2: Val, st0: Val, msets: Val, wlim: Val) -> Val {
    let has_gen = xa_sb_has_p(" ?has_gen", st0);
    let st1 = (if st0.is_none() { HashMap::new() } else { st0 });
    let keys = map_keys(st1);
    let ix = xa_gtyp_index_all(keys, st1, HashMap::new(), HashMap::new(), HashMap::new(), None, None);
    let gidx0 = nth(0, ix);
    let tpidx0 = nth(1, ix);
    let efidx0 = nth(2, ix);
    let has_ustd = nth(3, ix);
    let has_sd = nth(4, ix);
    let gidx = (if (al_truthy(&(has_gen)) && (gidx0.len() > 0)) { gidx0 } else { None });
    let tpidx = (if (al_truthy(&(has_gen)) && (tpidx0.len() > 0)) { tpidx0 } else { None });
    let efidx = (if (al_truthy(&(has_gen)) && (efidx0.len() > 0)) { efidx0 } else { None });
    let alltp = (if gidx.is_none() { None } else { xa_sb_get_val(" ?all_tparams", st1) });
    let midx = if gidx.is_none() {
        None
    } else {
        xa_gtyp_build_mono(map_keys(gidx), gidx, tpidx, efidx, alltp, st1, HashMap::new())
    };
    let fnidx = if ft2.is_none() {
        None
    } else {
        xa_gtyp_build_ft2_norm(map_keys(ft2), ft2, gidx, has_gen, st1, HashMap::new())
    };
    let st0a = map_put(map_put(map_put(map_put(map_put(map_put(map_put(st1, " ?gfn-index", gidx), " ?gfntp-index", tpidx), " ?gfneff-index", efidx), " ?gfn-mono", midx), " ?ft2-norm", fnidx), " ?has-user-std", has_ustd), " ?has-struct-data", has_sd);
    let st0b = if al_truthy(&(has_gen)) {
        xa_gtyp_with_claim_noms(keys, xa_gtyp_with_tvar_noms(keys, map_put(st0a, " ?gtyp-msets", msets)))
    } else {
        st0a
    };
    let evtbl = (if al_truthy(&(has_gen)) { xa_gtyp_effvar_tbl(keys, st0b) } else { None });
    let st0_2 = (if evtbl.is_none() { st0b } else { map_put(st0b, " ?effcov", evtbl) });
    let eligible = xa_gtyp_infer_names(names, funs, st0_2, has_gen, None);
    let c1 = if al_truthy(&(has_gen)) {
        xa_gtyp_flag_cands(names, funs, st0_2, None, true, None)
    } else {
        None
    };
    let f1 = if c1.is_none() {
        cons(None, 1)
    } else {
        xa_gtyp_flags_fix(c1, funs, ft2, st0_2, msets, xa_gtyp_flags_seed(c1, None), 0, wlim, 1)
    };
    let r3 = if eligible.is_none() {
        f1
    } else {
        xa_gtyp_infer_mod(names, eligible, funs, ft2, st0_2, has_gen, msets, wlim, f1)
    };
    let gr3 = head(r3);
    let w3 = xa_gtyp_chk_defuns(names, funs, ft2, st0_2, has_gen, msets, gr3, wlim, tail(r3));
    if tops.is_none() {
        true
    } else {
        let tmset = xa_typ_scan_mset_loop(tops, None);
        let tstate = xa_gtyp_make_state("<top>", funs, ft2, st0_2, tmset, gr3, None, None, wlim);
        let tdyn = xa_gtyp_chk_loop(xa_gtyp_chk_push_seq(tops, cons(None, None), None, None), tstate, xa_gtyp_init_dyn(st0_2, wlim, w3));
        let _dr = xa_gtyp_eff_tp_drain(tstate, tdyn);
        true
    }
}

/// Inference keeps the postorder of the full dependency graph, even through non-inferred definitions. Fixpoint rounds
/// re-infer only stale functions (see `xa-gtyp-infer-round`) except under a sandbox work budget, whose clock must
/// charge every body, or when two definitions share a case-folded name (the case-insensitive edges could then miss a
/// read entry).
pub fn xa_gtyp_infer_mod(names: Val, eligible: Val, funs: Val, ft2: Val, st0: Val, has_gen: Val, msets: Val, wlim: Val, f1: Val) -> Val {
    let nset = xa_gtyp_name_set(names, HashMap::new());
    let nsym = xa_gtyp_name_sym_set(names, nset, HashMap::new());
    let nn = names.len();
    let cg = xa_gtyp_call_graph(names, nset, nsym, funs, HashMap::new(), None);
    let deps = head(cg);
    let selfs = tail(cg);
    let full = ((!wlim.is_none()) || (!(nset.len() == nn)));
    let active = if al_eq(eligible.len(), nn) {
        None
    } else {
        xa_gtyp_name_set_exact(eligible, HashMap::new())
    };
    let inames = xa_gtyp_topo_loop(names, None, deps, HashMap::new(), active, None);
    let r1 = xa_gtyp_infer_round(inames, funs, ft2, st0, has_gen, msets, selfs, head(f1), wlim, tail(f1), None, true, deps, 0, HashMap::new(), HashMap::new());
    let gr1 = nth(0, r1);
    let ch1 = nth(2, r1);
    let r2 = if (gr1.is_none() || (wlim.is_none() && ch1.is_none())) {
        cons(gr1, nth(1, r1))
    } else {
        xa_gtyp_infer_fix(inames, funs, ft2, st0, has_gen, msets, selfs, gr1, wlim, nth(1, r1), 4, names, deps, ch1, full, nth(3, r1), nth(4, r1), nth(5, r1))
    };
    let gr2 = head(r2);
    let c2 = if (al_truthy(&(has_gen)) && al_truthy(&(gr2))) {
        xa_gtyp_flag_cands(eligible, funs, st0, gr2, None, None)
    } else {
        None
    };
    if c2.is_none() {
        r2
    } else {
        let f2 = xa_gtyp_flags_fix(c2, funs, ft2, st0, msets, xa_gtyp_flags_seed(c2, gr2), 0, wlim, tail(r2));
        let r3a = xa_gtyp_infer_round(inames, funs, ft2, st0, has_gen, msets, selfs, head(f2), wlim, tail(f2), None, true, deps, 0, HashMap::new(), HashMap::new());
        if (nth(2, r3a)).is_none() {
            cons(nth(0, r3a), nth(1, r3a))
        } else {
            xa_gtyp_infer_fix(inames, funs, ft2, st0, has_gen, msets, selfs, nth(0, r3a), wlim, nth(1, r3a), 4, names, deps, nth(2, r3a), full, nth(3, r3a), nth(4, r3a), nth(5, r3a))
        }
    }
}

/// `pmap-vec` worker entry checking gradual types on one slice of functions (`t` or `nil`, trapping on first error).
pub fn xa_typ_chk_chunk_worker(task: Val) -> Val {
    xa_typ_chk_defuns(al_at(task, 0), al_at(task, 1), al_at(task, 2), al_at(task, 3), al_at(task, 4))
}

/// Builds chunk task vector for parallel `xa-typ-chk-defuns-par`.
pub fn xa_typ_chk_mk_tasks(chunks: Val, funs: Val, ftypes: Val, stypes: Val, msets: Val, acc: Val) -> Val {
    if chunks.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_typ_chk_mk_tasks(tail(chunks), funs, ftypes, stypes, msets, cons(vec![head(chunks), funs, ftypes, stypes, msets], acc))
    }
}

/// Verifies every worker chunk in `res-vec` returned non-nil.
pub fn xa_typ_chk_all_ok_p(rv: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if (al_at(rv, i)).is_none() {
        None
    } else {
        xa_typ_chk_all_ok_p(rv, al_wrap((i + 1)), n)
    }
}

/// Runs gradual typechecking over `names`, parallelizing via `pmap-vec` only for large non-sandbox modules (>=1024 defs).
pub fn xa_typ_chk_defuns_par(names: Val, funs: Val, ftypes: Val, stypes: Val, msets: Val, sb: Val) -> Val {
    let n = xa_list_len(names);
    if (sb.is_none() && (n >= 1024)) {
        let nw = 8;
        let chunks = xa_o2_split_names_loop(names, nw, al_wrap(al_div(n, nw)), al_mod(n, nw), None);
        let tasks = xa_typ_chk_mk_tasks(chunks, funs, ftypes, stypes, msets, None);
        let rv = pmap_vec(xa_typ_chk_chunk_worker, tasks);
        xa_typ_chk_all_ok_p(rv, 0, rv.len())
    } else {
        xa_typ_chk_defuns(names, funs, ftypes, stypes, msets)
    }
}

/// Runs non-generic gradual bidirectional typechecking over all module functions against their declared signatures.
pub fn xa_typ_chk_defuns(names: Val, funs: Val, ftypes: Val, stypes: Val, msets: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let params = nth(2, frec);
        let body = nth(3, frec);
        if body.is_none() {
            xa_typ_chk_defuns(tail(names), funs, ftypes, stypes, msets)
        } else {
            let fhit = xa_sb_get_val(fn_, ftypes);
            let ptypes = (if fhit.is_none() { None } else { head(fhit) });
            let ret = (if fhit.is_none() { 0 } else { tail(fhit) });
            let mset = msets.get(fn_);
            let env0 = xa_typ_env_bind_params(params, ptypes, None);
            let state = vec![fn_, ftypes, stypes, mset, None, funs];
            if al_truthy(&(xa_typ_chk_loop(xa_typ_chk_push_seq(body, env0, ret, None), state))) {
                xa_typ_chk_defuns(tail(names), funs, ftypes, stypes, msets)
            } else {
                None
            }
        }
    }
}

/// Tests whether `stypes` holds no real type/generic/struct/data metadata, ignoring the soft `" ?has_ho"` /
/// `" ?has_ho_strong"` pre-scan flags and the `" ?rest_none"` marker `xa-rstl-lower-cmod` leaves on a module
/// without `&rest`.
pub fn xa_typ_st_has_only_ho_p(st: Val) -> Val {
    (
        st.is_none() ||
        (
            mapp(st) &&
            (st.len() == ((if st.contains_key(" ?has_ho") { 1 } else { 0 }) + ((if st.contains_key(" ?has_ho_strong") { 1 } else { 0 }) + (if st.contains_key(" ?rest_none") { 1 } else { 0 }))))
        )
    )
}

/// Fast-path check testing whether both `ftypes` and `stypes` have no type/generic metadata (ignoring HO pre-scan flags).
pub fn xa_typ_table_empty_p(tt: Val) -> Val {
    if tt.is_none() {
        true
    } else {
        (if head(tt).is_none() { xa_typ_st_has_only_ho_p(head(tail(tt))) } else { None })
    }
}

/// Parses a decimal non-negative integer string `s` starting at `idx`, returning the integer value.
pub fn xa_parse_uint_str(s: Val, idx: Val, acc: Val) -> Val {
    if (idx >= s.len()) {
        acc
    } else {
        let c = (char_code((&s[idx..(idx + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) - 48);
        if ((c >= 0) && (c <= 9)) {
            xa_parse_uint_str(s, (idx + 1), ((acc * 10) + c))
        } else {
            acc
        }
    }
}

/// Builds a shadow-proof `__xa_b_*` boolean predicate AST validating non-nullable runtime value `vsym` against `pt`
/// (matching `defun` guards on 61-bit fixnum `i64`, `pvec` invariants, plain subtag-104 tuples/boxed structs/ADTs, and raw `f64`/`i64` structs).
pub fn xa_inline_type_guard_base(vsym: Val, pt: Val, st0: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        None
    } else if al_truthy(&(xa_norm_or_desc_p(pt))) {
        xa_inline_or_guard(tail(pt), vsym, st0, None)
    } else if (pt == 1) {
        vec![
            sym("and"),
            vec![sym("__xa_b_numberp"), vsym],
            vec![sym("__xa_b_not"), vec![sym("__xa_b_f64p"), vsym]],
            vec![sym("__xa_b_>="), vsym, -1152921504606846976],
            vec![sym("__xa_b_<="), vsym, 1152921504606846975]
        ]
    } else if (pt == "f64") {
        vec![sym("__xa_b_f64p"), vsym]
    } else if (pt == "int") {
        vec![
            sym("and"),
            vec![sym("__xa_b_numberp"), vsym],
            vec![sym("__xa_b_not"), vec![sym("__xa_b_f64p"), vsym]]
        ]
    } else if (pt == "num") {
        vec![sym("or"), vec![sym("__xa_b_numberp"), vsym], vec![sym("__xa_b_f64p"), vsym]]
    } else if (pt == "str") {
        vec![sym("__xa_b_stringp"), vsym]
    } else if (pt == "sym") {
        vec![sym("__xa_b_symbolp"), vsym]
    } else if (pt == "pair") {
        vec![sym("__xa_b_pairp"), vsym]
    } else if (pt == "fn") {
        vec![sym("__xa_b_functionp"), vsym]
    } else if (pt == "list") {
        vec![sym("or"), vec![sym("__xa_b_null"), vsym], vec![sym("__xa_b_pairp"), vsym]]
    } else if (pt == "vec") {
        vec![sym("__xa_b_vecp"), vsym]
    } else if (pt == "map") {
        vec![sym("__xa_b_mapp"), vsym]
    } else if (pt == "slice") {
        vec![sym("__xa_b_slicep"), vsym]
    } else if (pt == "strbuf") {
        vec![sym("__xa_b_strbufp"), vsym]
    } else if (pt == "pid") {
        vec![sym("__xa_b_pidp"), vsym]
    } else if (pt == "future") {
        vec![sym("__xa_b_futurep"), vsym]
    } else if (pt == "i64-vec") {
        vec![sym("__xa_b_i64-vecp"), vsym]
    } else if (pt == "f64-vec") {
        vec![sym("__xa_b_f64-vecp"), vsym]
    } else if (pt == "f32-vec") {
        vec![sym("__xa_b_f32-vecp"), vsym]
    } else if (pt == "i32-vec") {
        vec![sym("__xa_b_i32-vecp"), vsym]
    } else if (pt == "u8-vec") {
        vec![sym("__xa_b_u8-vecp"), vsym]
    } else if (pt == "pvec") {
        vec![
            sym("and"),
            vec![sym("__xa_plain_vec_p"), vsym],
            vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vsym], 5],
            vec![sym("__xa_b_symbolp"), vec![sym("__xa_b_vec-ref"), vsym, 0]],
            vec![sym("__xa_b_equal"), vec![sym("__xa_b_str"), vec![sym("__xa_b_vec-ref"), vsym, 0]], "__pvec"],
            vec![
                sym("let"),
                vec![
                    vec![sym("__xa_pv_c"), vec![sym("__xa_b_vec-ref"), vsym, 1]],
                    vec![sym("__xa_pv_s"), vec![sym("__xa_b_vec-ref"), vsym, 2]],
                    vec![sym("__xa_pv_r"), vec![sym("__xa_b_vec-ref"), vsym, 3]],
                    vec![sym("__xa_pv_t"), vec![sym("__xa_b_vec-ref"), vsym, 4]]
                ],
                vec![
                    sym("and"),
                    vec![sym("__xa_b_numberp"), sym("__xa_pv_c")],
                    vec![sym("__xa_b_not"), vec![sym("__xa_b_f64p"), sym("__xa_pv_c")]],
                    vec![sym("__xa_b_>="), sym("__xa_pv_c"), 0],
                    vec![sym("__xa_b_<="), sym("__xa_pv_c"), 1152921504606846975],
                    vec![sym("__xa_b_numberp"), sym("__xa_pv_s")],
                    vec![sym("__xa_b_not"), vec![sym("__xa_b_f64p"), sym("__xa_pv_s")]],
                    vec![sym("__xa_b_>="), sym("__xa_pv_s"), 5],
                    vec![sym("__xa_b_<="), sym("__xa_pv_s"), 60],
                    vec![sym("__xa_b_fx="), vec![sym("__xa_b_fxmod"), sym("__xa_pv_s"), 5], 0],
                    vec![sym("__xa_plain_vec_p"), sym("__xa_pv_t")],
                    vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), sym("__xa_pv_t")], 32],
                    vec![
                        sym("or"),
                        vec![sym("__xa_b_null"), sym("__xa_pv_r")],
                        vec![
                            sym("and"),
                            vec![sym("__xa_plain_vec_p"), sym("__xa_pv_r")],
                            vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), sym("__xa_pv_r")], 32]
                        ]
                    ]
                ]
            ]
        ]
    } else if al_truthy(&(xa_typ_is_vecn_p(pt))) {
        let k = xa_typ_vecn_kind(pt);
        let n = xa_typ_vecn_len(pt);
        if (k == "vec") {
            vec![
                sym("and"),
                vec![sym("__xa_plain_vec_p"), vsym],
                vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vsym], n]
            ]
        } else if (k == "f64-vec") {
            vec![
                sym("and"),
                vec![sym("__xa_b_f64-vecp"), vsym],
                vec![sym("__xa_b_fx="), vec![sym("__xa_b_f64-vec-len"), vsym], n]
            ]
        } else if (k == "i64-vec") {
            vec![
                sym("and"),
                vec![sym("__xa_b_i64-vecp"), vsym],
                vec![sym("__xa_b_fx="), vec![sym("__xa_b_i64-vec-len"), vsym], n]
            ]
        } else if (k == "f32-vec") {
            vec![
                sym("and"),
                vec![sym("__xa_b_f32-vecp"), vsym],
                vec![sym("__xa_b_fx="), vec![sym("__xa_b_f32-vec-len"), vsym], n]
            ]
        } else if (k == "i32-vec") {
            vec![
                sym("and"),
                vec![sym("__xa_b_i32-vecp"), vsym],
                vec![sym("__xa_b_fx="), vec![sym("__xa_b_i32-vec-len"), vsym], n]
            ]
        } else {
            vec![
                sym("and"),
                vec![sym("__xa_b_u8-vecp"), vsym],
                vec![sym("__xa_b_fx="), vec![sym("__xa_b_u8-vec-len"), vsym], n]
            ]
        }
    } else if al_truthy(&(xa_typ_is_tup_p(pt))) {
        let n = xa_parse_uint_str((&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 0);
        vec![
            sym("and"),
            vec![sym("__xa_plain_vec_p"), vsym],
            vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vsym], n]
        ]
    } else if (stringp(pt) && al_truthy(&(xa_typ_is_struct_p(pt))) && (!st0.is_none())) {
        let srec = xa_sb_get_val(pt, st0);
        if srec.is_none() {
            None
        } else if (numberp(head(srec)) && (head(srec) >= 0)) {
            let sn = (&pt[7..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let tsym = string_to_symbol(concat("__struct_", sn));
            let tm = xa_sb_get_val(concat(" ?typmeta:", sn), st0);
            let ntp = (if tm.is_none() { 0 } else { nth(0, tm) });
            let isf64 = (if (ntp == 0) { xa_typ_all_f64_fields_p(tail(srec)) } else { None });
            let isi64 = if al_truthy(&(isf64)) {
                None
            } else {
                (if (ntp == 0) { xa_typ_all_i64_fields_p(tail(srec)) } else { None })
            };
            if al_truthy(&(isf64)) {
                vec![sym("__xa_raw_f64_struct_p"), vsym, head(srec), vec![sym("quote"), tsym]]
            } else if al_truthy(&(isi64)) {
                vec![sym("__xa_raw_i64_struct_p"), vsym, head(srec), vec![sym("quote"), tsym]]
            } else {
                vec![
                    sym("and"),
                    vec![sym("__xa_plain_vec_p"), vsym],
                    vec![sym("__xa_b_fx="), vec![sym("__xa_b_vec-len"), vsym], (head(srec) + 1)],
                    vec![sym("__xa_b_eq"), vec![sym("__xa_b_vec-ref"), vsym, 0], vec![sym("quote"), tsym]]
                ]
            }
        } else if (numberp(head(srec)) && (head(srec) == -1) && pairp(tail(srec))) {
            let drec = tail(srec);
            let base = head(drec);
            let nvars = xa_list_len(nth(1, drec));
            vec![
                sym("and"),
                vec![sym("__xa_plain_vec_p"), vsym],
                vec![sym("__xa_b_>="), vec![sym("__xa_b_vec-len"), vsym], 1],
                vec![
                    sym("let"),
                    vec![vec![sym("__xa_adt_t"), vec![sym("__xa_b_vec-ref"), vsym, 0]]],
                    vec![
                        sym("and"),
                        vec![sym("__xa_b_numberp"), sym("__xa_adt_t")],
                        vec![sym("__xa_b_not"), vec![sym("__xa_b_f64p"), sym("__xa_adt_t")]],
                        vec![sym("__xa_b_>="), sym("__xa_adt_t"), base],
                        vec![sym("__xa_b_<"), sym("__xa_adt_t"), (base + nvars)]
                    ]
                ]
            ]
        } else {
            None
        }
    } else {
        None
    }
}

/// Builds a shadow-proof `__xa_b_*` boolean predicate AST validating runtime value `vsym` against normalized type `pt`
/// (including nullable `"opt:..."` / `(opt . union)` wrappers and closed unions without direct self-recursion).
pub fn xa_inline_type_guard_core(vsym: Val, pt: Val, st0: Val) -> Val {
    if (stringp(pt) && al_truthy(&(xa_typ_is_opt_p(pt)))) {
        let ig = xa_inline_type_guard_base(vsym, xa_typ_opt_inner(pt), st0);
        if ig.is_none() {
            None
        } else {
            vec![sym("or"), vec![sym("__xa_b_null"), vsym], ig]
        }
    } else if (pairp(pt) && al_eq(head(pt), sym("opt"))) {
        let ig = xa_inline_type_guard_base(vsym, tail(pt), st0);
        if ig.is_none() {
            None
        } else {
            vec![sym("or"), vec![sym("__xa_b_null"), vsym], ig]
        }
    } else {
        xa_inline_type_guard_base(vsym, pt, st0)
    }
}

/// Builds the `(or <m1-guard> <m2-guard> ...)` runtime check of a closed union, or `nil` when any member
/// is unguardable (an unguardable member makes the whole union unconstrained).
pub fn xa_inline_or_guard(ms: Val, vsym: Val, st0: Val, acc: Val) -> Val {
    if ms.is_none() {
        if acc.is_none() {
            None
        } else {
            cons(sym("or"), reverse(acc))
        }
    } else {
        let g = xa_inline_type_guard_core(vsym, head(ms), st0);
        if g.is_none() {
            None
        } else {
            xa_inline_or_guard(tail(ms), vsym, st0, cons(g, acc))
        }
    }
}

/// Normalizes a raw surface type inside a `lambda` parameter or return annotation for runtime guard emission
/// (passing `isstypes = t` for `st0` and treating function type parameters in `tpset` as erased `0`).
pub fn xa_inline_norm_lam_type(rawt: Val, st0: Val, tpset: Val) -> Val {
    xa_norm_type_in(rawt, st0, true, tpset, true)
}

/// Builds a guard statement `(if <pred> nil (__xa_b_error msg))` for `vsym` against `rawt`, or `nil` if unconstrained.
pub fn xa_inline_type_guard_stmt(vsym: Val, rawt: Val, msg: Val, st0: Val, tpset: Val) -> Val {
    let pt = xa_inline_norm_lam_type(rawt, st0, tpset);
    let pred = xa_inline_type_guard_core(vsym, pt, st0);
    if pred.is_none() {
        None
    } else {
        vec![sym("if"), pred, None, vec![sym("__xa_b_error"), msg]]
    }
}

/// Collects inline runtime parameter guard statements for all typed parameters `(x T)` of a `lambda`.
pub fn xa_wrap_lam_param_guards(rawps: Val, st0: Val, tpset: Val, acc: Val) -> Val {
    if rawps.is_none() {
        reverse(acc)
    } else {
        let p = head(rawps);
        if (pairp(p) && pairp(tail(p))) {
            let psym = head(p);
            let rawt = nth(1, p);
            let g = xa_inline_type_guard_stmt(psym, rawt, concat("Type error: lambda parameter ", concat(psym.to_string(), " failed runtime type check")), st0, tpset);
            xa_wrap_lam_param_guards(tail(rawps), st0, tpset, (if g.is_none() { acc } else { cons(g, acc) }))
        } else {
            xa_wrap_lam_param_guards(tail(rawps), st0, tpset, acc)
        }
    }
}

/// Collects temporary symbols and inline runtime return guard statements for `(values T1 ... TN)` lambda return types.
pub fn xa_wrap_lam_mv_ret_loop(ts: Val, idx: Val, st0: Val, tpset: Val, syms: Val, guards: Val) -> Val {
    if ts.is_none() {
        cons(reverse(syms), reverse(guards))
    } else {
        let vs = string_to_symbol(concat("__xa_lr", idx.to_string()));
        let g = xa_inline_type_guard_stmt(vs, head(ts), concat("Type error: lambda return slot ", concat(idx.to_string(), " failed runtime type check")), st0, tpset);
        xa_wrap_lam_mv_ret_loop(tail(ts), (idx + 1), st0, tpset, cons(vs, syms), (if g.is_none() { guards } else { cons(g, guards) }))
    }
}

/// Maps a normalized single-value lambda return type `pt` to its O(1)-stack `rt_tail_guard` AIR kind
/// (`"any"` for unconstrained/bool/type-param, scalar/built-in kind string, or `nil` for composite guards).
pub fn xa_lam_rt_tail_guard_kind(pt: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        "any"
    } else if (pt == 1) {
        "fix"
    } else if (pt == "str") {
        "string"
    } else if (pt == "sym") {
        "symbol"
    } else if (pt == "fn") {
        "closure"
    } else if (stringp(pt) &&
        al_truthy(&(xa_str_in(
            pt,
            "f64",
            "pair",
            "list",
            "vec",
            "map",
            "slice",
            "pid",
            "future",
            "i64-vec",
            "f64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec"
        )))) {
        pt
    } else {
        None
    }
}

/// Wraps a single-value (or 1-slot `(values T)`) lambda return, selecting O(1)-stack AIR `rt_tail_guard`
/// via `(cons gk body)` for `any`/bool/type-param/scalar/built-in types and an inline guard for composite types.
pub fn xa_wrap_lam_single_ret_guard(body: Val, rawt: Val, st0: Val, tpset: Val) -> Val {
    let pt = xa_inline_norm_lam_type(rawt, st0, tpset);
    let tgk = xa_lam_rt_tail_guard_kind(pt);
    if (!tgk.is_none()) {
        cons(tgk, body)
    } else {
        let pred = xa_inline_type_guard_core(sym("__xa_lr"), pt, st0);
        if pred.is_none() {
            cons("any", body)
        } else {
            cons(
                None,
                vec![
                    vec![
                        sym("let"),
                        vec![vec![sym("__xa_lr"), xa_mac_mk_progn(body)]],
                        vec![sym("if"), pred, sym("__xa_lr"), vec![sym("__xa_b_error"), "Runtime type error\n"]]
                    ]
                ]
            )
        }
    }
}

/// Wraps a stripped `lambda` body with return-guard metadata (`(cons tail-gk body)`): single-value and
/// 1-slot `(values T)` scalar/any/bool returns use O(1)-stack `rt_tail_guard`; composite single returns and
/// guarded 2+-slot `(values ...)` use inline guards; unguarded 2+-slot `(values ...)` stays unwrapped for TCO.
pub fn xa_wrap_lam_ret_guard(body: Val, hasret: Val, rawret: Val, st0: Val, tpset: Val) -> Val {
    if (hasret.is_none() || body.is_none()) {
        cons(None, body)
    } else if (pairp(rawret) &&
        symbolp(head(rawret)) &&
        (string_downcase(head(rawret).to_string()) == "values") &&
        pairp(tail(rawret))) {
        let slots = tail(rawret);
        if tail(slots).is_none() {
            xa_wrap_lam_single_ret_guard(body, head(slots), st0, tpset)
        } else {
            let mvr = xa_wrap_lam_mv_ret_loop(slots, 0, st0, tpset, None, None);
            let syms = head(mvr);
            let guards = tail(mvr);
            if guards.is_none() {
                cons(None, body)
            } else {
                cons(
                    None,
                    vec![
                        cons(
                            sym("mv-let"),
                            cons(syms, cons(xa_mac_mk_progn(body), xa_append_fast(guards, vec![cons(sym("values"), syms)])))
                        )
                    ]
                )
            }
        }
    } else {
        xa_wrap_lam_single_ret_guard(body, rawret, st0, tpset)
    }
}

/// Explicit-stack list walker helper for `xa-strip-la-eval` removing post-typecheck let/bind/lambda annotations.
pub fn xa_strip_la_list(xs: Val, kstk: Val, st0: Val, tpset: Val) -> Val {
    if xs.is_none() {
        xa_strip_la_cont(None, kstk, st0, tpset)
    } else {
        xa_strip_la_eval(head(xs), cons(vec![0, None, tail(xs)], kstk), st0, tpset)
    }
}

/// Explicit-stack `case` clause walker helper for `xa-strip-la-eval`.
pub fn xa_strip_la_clauses(cls: Val, kstk: Val, st0: Val, tpset: Val) -> Val {
    if cls.is_none() {
        xa_strip_la_cont(None, kstk, st0, tpset)
    } else {
        let cl0 = head(cls);
        xa_strip_la_list(tail(cl0), cons(vec![4, None, tail(cls), head(cl0)], kstk), st0, tpset)
    }
}

/// Strips 3-arg `(__xa_uniq ...)` wrappers, typed `mv-let` binders, and typed `lambda` headers after type checking,
/// injecting shadow-proof `__xa_b_*` runtime parameter/return guards on typed lambdas.
pub fn xa_strip_la_eval(expr: Val, kstk: Val, st0: Val, tpset: Val) -> Val {
    if pairp(expr).is_none() {
        xa_strip_la_cont(expr, kstk, st0, tpset)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_strip_la_list(expr, kstk, st0, tpset)
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_strip_la_cont(expr, kstk, st0, tpset)
            } else if (hn == "__xa_uniq") {
                if pairp(tail(args)).is_none() {
                    xa_strip_la_cont(expr, kstk, st0, tpset)
                } else if head(args).is_none() {
                    xa_strip_la_eval(nth(1, args), kstk, st0, tpset)
                } else {
                    xa_strip_la_eval(nth(1, args), cons(vec![5, hd, head(args)], kstk), st0, tpset)
                }
            } else if ((hn == "let") || (hn == "let*")) {
                let bnds = head(args);
                let body = tail(args);
                if bnds.is_none() {
                    xa_strip_la_list(body, cons(vec![1, vec![hd, None]], kstk), st0, tpset)
                } else {
                    let b0 = head(bnds);
                    xa_strip_la_eval(nth(1, b0), cons(vec![2, hd, None, tail(bnds), body, head(b0)], kstk), st0, tpset)
                }
            } else if (hn == "cond") {
                if args.is_none() {
                    xa_strip_la_cont(expr, kstk, st0, tpset)
                } else {
                    xa_strip_la_list(head(args), cons(vec![3, None, tail(args)], cons(vec![1, vec![hd]], kstk)), st0, tpset)
                }
            } else if (hn == "case") {
                if pairp(args).is_none() {
                    xa_strip_la_cont(expr, kstk, st0, tpset)
                } else {
                    xa_strip_la_eval(head(args), cons(vec![6, hd, tail(args)], kstk), st0, tpset)
                }
            } else if (hn == "mv-let") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_strip_la_cont(expr, kstk, st0, tpset)
                } else {
                    let vnames = xa_pure_param_names(head(args), None);
                    xa_strip_la_eval(nth(1, args), cons(vec![7, hd, vnames, tail(tail(args))], kstk), st0, tpset)
                }
            } else if (hn == "lambda") {
                if pairp(args).is_none() {
                    xa_strip_la_cont(expr, kstk, st0, tpset)
                } else {
                    let lh = xa_parse_lambda_hdr(args);
                    let rawps = nth(0, lh);
                    let pnames = nth(1, lh);
                    let hasret = nth(2, lh);
                    let rawret = nth(3, lh);
                    let lbody = nth(4, lh);
                    xa_strip_la_list(lbody, cons(vec![8, hd, rawps, pnames, hasret, rawret], kstk), st0, tpset)
                }
            } else if (hn == "__xa_setq") {
                if pairp(tail(args)).is_none() {
                    xa_strip_la_cont(expr, kstk, st0, tpset)
                } else {
                    xa_strip_la_eval(nth(1, args), cons(vec![5, hd, head(args)], kstk), st0, tpset)
                }
            } else {
                xa_strip_la_list(args, cons(vec![1, vec![hd]], kstk), st0, tpset)
            }
        }
    }
}

/// Continuation step rebuilding rewritten AST forms (including guarded stripped lambdas) for `xa-strip-la-eval`.
pub fn xa_strip_la_cont(val: Val, kstk: Val, st0: Val, tpset: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_strip_la_cont(reverse(ndone), rem, st0, tpset)
            } else {
                xa_strip_la_eval(head(todo), cons(vec![0, ndone, tail(todo)], rem), st0, tpset)
            }
        } else if (kind == 1) {
            xa_strip_la_cont(xa_append_fast(nth(1, fr), val), rem, st0, tpset)
        } else if (kind == 2) {
            let hd = nth(1, fr);
            let ndone = cons(vec![nth(5, fr), val], nth(2, fr));
            let btodo = nth(3, fr);
            let body = nth(4, fr);
            if btodo.is_none() {
                xa_strip_la_list(body, cons(vec![1, vec![hd, reverse(ndone)]], rem), st0, tpset)
            } else {
                let bn = head(btodo);
                xa_strip_la_eval(nth(1, bn), cons(vec![2, hd, ndone, tail(btodo), body, head(bn)], rem), st0, tpset)
            }
        } else if (kind == 3) {
            let ndone = cons(val, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_strip_la_cont(reverse(ndone), rem, st0, tpset)
            } else {
                xa_strip_la_list(head(todo), cons(vec![3, ndone, tail(todo)], rem), st0, tpset)
            }
        } else if (kind == 4) {
            let ncl = cons(nth(3, fr), val);
            let ndone = cons(ncl, nth(1, fr));
            let todo = nth(2, fr);
            if todo.is_none() {
                xa_strip_la_cont(reverse(ndone), rem, st0, tpset)
            } else {
                let nxt = head(todo);
                xa_strip_la_list(tail(nxt), cons(vec![4, ndone, tail(todo), head(nxt)], rem), st0, tpset)
            }
        } else if (kind == 5) {
            xa_strip_la_cont(vec![nth(1, fr), nth(2, fr), val], rem, st0, tpset)
        } else if (kind == 6) {
            xa_strip_la_clauses(nth(2, fr), cons(vec![1, vec![nth(1, fr), val]], rem), st0, tpset)
        } else if (kind == 7) {
            xa_strip_la_list(nth(3, fr), cons(vec![1, vec![nth(1, fr), nth(2, fr), val]], rem), st0, tpset)
        } else {
            let hd = nth(1, fr);
            let rawps = nth(2, fr);
            let pnames = nth(3, fr);
            let hasret = nth(4, fr);
            let rawret = nth(5, fr);
            let rg = xa_wrap_lam_ret_guard(val, hasret, rawret, st0, tpset);
            let retgk = head(rg);
            let b1 = tail(rg);
            let pgs = xa_wrap_lam_param_guards(rawps, st0, tpset, None);
            let b2 = (if pgs.is_none() { b1 } else { xa_append_fast(pgs, b1) });
            let b3 = (if retgk.is_none() { b2 } else { cons(vec![sym("__xa_lam_ret"), retgk], b2) });
            xa_strip_la_cont(cons(hd, cons(pnames, b3)), rem, st0, tpset)
        }
    }
}

/// Read-only mirror of an AST rewriter's traversal: walks the current item list `xs` of `kind` (0: expressions,
/// 1: checked `let` bindings, 2: `cond` clauses, 3: `case` clauses, 4: a `case` scrutinee then its clauses) and the
/// suspended `(kind . items)` frames in `stk`, dispatching heads as `xa-strip-la-eval` (mode 0) or
/// `xa-ta-rw-expr-eval` (mode 1) does: returns t when the rewrite could rebuild a node differently (a form it rewrites,
/// a shape it normalizes, or a malformed list it rejects).
pub fn xa_rw_need_loop(kind: Val, xs: Val, stk: Val, mode: Val) -> Val {
    if xs.is_none() {
        if stk.is_none() {
            None
        } else {
            let fr = head(stk);
            xa_rw_need_loop(head(fr), tail(fr), tail(stk), mode)
        }
    } else if pairp(xs).is_none() {
        true
    } else {
        let x = head(xs);
        let rest = tail(xs);
        if (kind == 1) {
            xa_rw_need_step(head(tail(x)), 1, rest, stk, mode)
        } else if (kind == 2) {
            if x.is_none() {
                xa_rw_need_loop(2, rest, stk, mode)
            } else if pairp(x) {
                xa_rw_need_loop(0, x, xa_rw_need_push(2, rest, stk), mode)
            } else {
                true
            }
        } else if (kind == 3) {
            if pairp(x) {
                xa_rw_need_loop(0, tail(x), xa_rw_need_push(3, rest, stk), mode)
            } else {
                true
            }
        } else if (kind == 4) {
            xa_rw_need_step(x, 3, rest, stk, mode)
        } else {
            xa_rw_need_step(x, 0, rest, stk, mode)
        }
    }
}

/// Suspends the remaining items `rest` of `kind` on `stk` (an exhausted list needs no frame).
pub fn xa_rw_need_push(kind: Val, rest: Val, stk: Val) -> Val {
    if rest.is_none() {
        stk
    } else {
        cons(cons(kind, rest), stk)
    }
}

/// Examines one expression `x` for `xa-rw-need-loop`, then resumes with the remaining items `rest` of `kind`.
pub fn xa_rw_need_step(x: Val, kind: Val, rest: Val, stk: Val, mode: Val) -> Val {
    if pairp(x).is_none() {
        xa_rw_need_loop(kind, rest, stk, mode)
    } else if (mode == 0) {
        xa_strip_la_need_expr(x, kind, rest, stk)
    } else {
        xa_ta_rw_need_expr(x, kind, rest, stk)
    }
}

/// Compound-expression step of `xa-rw-need-loop` mode 0, dispatching on the head exactly as `xa-strip-la-eval` does
/// (symbols are interned case-folded, so `case` keys match its name comparisons).
pub fn xa_strip_la_need_expr(x: Val, kind: Val, rest: Val, stk: Val) -> Val {
    let hd = head(x);
    let args = tail(x);
    if symbolp(hd).is_none() {
        xa_rw_need_loop(0, x, xa_rw_need_push(kind, rest, stk), 0)
    } else {
        let __xar_case_k = hd;
        if __xar_case_k == sym("quote") {
            xa_rw_need_loop(kind, rest, stk, 0)
        } else if __xar_case_k == sym("let") || __xar_case_k == sym("let*") {
            if (pairp(args) && al_truthy(&(xa_mod_bnds_pair_list_p(head(args))))) {
                xa_rw_need_loop(1, head(args), xa_rw_need_push(0, tail(args), xa_rw_need_push(kind, rest, stk)), 0)
            } else {
                true
            }
        } else if __xar_case_k == sym("cond") {
            if args.is_none() {
                xa_rw_need_loop(kind, rest, stk, 0)
            } else {
                xa_rw_need_loop(2, args, xa_rw_need_push(kind, rest, stk), 0)
            }
        } else if __xar_case_k == sym("case") {
            if pairp(args) {
                xa_rw_need_loop(4, args, xa_rw_need_push(kind, rest, stk), 0)
            } else {
                xa_rw_need_loop(kind, rest, stk, 0)
            }
        } else if __xar_case_k == sym("mv-let") {
            if (pairp(args) && pairp(tail(args))) {
                true
            } else {
                xa_rw_need_loop(kind, rest, stk, 0)
            }
        } else if __xar_case_k == sym("lambda") {
            if pairp(args) {
                true
            } else {
                xa_rw_need_loop(kind, rest, stk, 0)
            }
        } else {
            let hn = hd.to_string();
            if (hn == "__xa_vec_lit") {
                xa_rw_need_loop(kind, rest, stk, 0)
            } else if ((hn == "__xa_uniq") || (hn == "__xa_setq")) {
                if pairp(tail(args)) {
                    true
                } else {
                    xa_rw_need_loop(kind, rest, stk, 0)
                }
            } else {
                xa_rw_need_loop(0, args, xa_rw_need_push(kind, rest, stk), 0)
            }
        }
    }
}

/// Applies `xa-strip-la-list` across all module `defun` bodies so downstream `-O2` and codegen see clean guarded ASTs;
/// a 4-slot record whose body stripping would rebuild unchanged (`xa-rw-need-loop` mode 0) is kept as is.
pub fn xa_strip_la_defuns(names: Val, funs: Val, st0: Val) -> Val {
    if names.is_none() {
        funs
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        if (frec.is_none() ||
            (nth(3, frec)).is_none() ||
            (tail(tail(tail(tail(frec)))).is_none() &&
                (xa_rw_need_loop(0, nth(3, frec), None, 0)).is_none())) {
            xa_strip_la_defuns(tail(names), funs, st0)
        } else {
            let fntps = (if st0.is_none() { None } else { xa_sb_get_val(concat(" ?gfntp:", fn_), st0) });
            let tpset = (if fntps.is_none() { None } else { xa_str_list_to_avl(fntps, None) });
            let nbody = xa_strip_la_list(nth(3, frec), None, st0, tpset);
            let nrec = vec![nth(0, frec), nth(1, frec), nth(2, frec), nbody];
            xa_strip_la_defuns(tail(names), xa_sb_put(fn_, nrec, funs), st0)
        }
    }
}

/// Strips typed-let/bind/lambda annotation wrappers from `mod` when `" ?has_let_ann"` is set, emitting lambda runtime guards.
pub fn xa_strip_let_ann_mod(mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if (st.is_none() || (xa_sb_get_val(" ?has_let_ann", st)).is_none()) {
        mod_
    } else {
        let names = if al_truthy(&(xa_sb_has_p(" ?let_ann_fns", st))) {
            xa_sb_get_val(" ?let_ann_fns", st)
        } else {
            xa_cmod_xcmfunord(mod_)
        };
        let nfuns = xa_strip_la_defuns(names, xa_cmod_xcmfuns(mod_), st);
        let ntops = {
            let ts = xa_cmod_xcmtops(mod_);
            if (ts.is_none() || (xa_rw_need_loop(0, ts, None, 0)).is_none()) {
                ts
            } else {
                xa_strip_la_list(ts, None, st, None)
            }
        };
        let v = tail(tail(tail(mod_)));
        let mod1 = xa_cmod_with_v(mod_, map_put(map_put(v, 0, nfuns), 4, ntops));
        let nst = xa_sb_put(
            " ?has_let_ann",
            None,
            (if al_truthy(&(xa_sb_has_p(" ?let_ann_fns", st))) { map_del(st, " ?let_ann_fns") } else { st })
        );
        xa_cmod_set_typtbl(mod1, vec![head(tt), nst])
    }
}

/// Explicit-stack validator enforcing `--strict-types` on one raw type expression: rejects explicit `any` and
/// bare unparameterized containers (`vec`, `list`, `map`, `pair`, `pvec`, `fn`, `future`, `tuple`, generic user types).
pub fn xa_strict_check_raw_type_loop(stk: Val, st0: Val, ctx: Val, what: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let t0 = head(stk);
        let rem = tail(stk);
        if t0.is_none() {
            xa_strict_check_raw_type_loop(rem, st0, ctx, what)
        } else if (!xa_eff_token_name(t0).is_none()) {
            xa_strict_check_raw_type_loop(rem, st0, ctx, what)
        } else if symbolp(t0) {
            let raws = string_downcase(t0.to_string());
            let low = (if al_truthy(&(xa_type_is_unique_p(t0))) { xa_type_unique_base(t0) } else { raws });
            if ((low == "any") || (low == "t")) {
                panic!("{}", concat("Strict type error in ", concat(ctx, concat(": explicit '", concat(low, concat("' is forbidden in ", what))))));
            } else if (low == "pid") {
                panic!("{}", concat("Strict type error in ", concat(ctx, concat(": bare pid requires a message type argument (pid M) in ", what))));
            } else if al_truthy(&(xa_str_in(low, "vec", "vector", "list", "map", "pair", "pvec", "fn", "function", "future", "tuple"))) {
                panic!("{}", concat("Strict type error in ", concat(ctx, concat(": unparameterized container '", concat(low, concat("' is forbidden in ", what))))));
            } else if al_truthy(&({
                let tm = (if st0.is_none() { None } else { xa_sb_get_val(concat(" ?typmeta:", low), st0) });
                ((!tm.is_none()) && (nth(0, tm) > 0))
            })) {
                panic!("{}", concat("Strict type error in ", concat(ctx, concat(": unparameterized generic type '", concat(low, concat("' is forbidden in ", what))))));
            } else {
                xa_strict_check_raw_type_loop(rem, st0, ctx, what)
            }
        } else if (pairp(t0) && symbolp(head(t0))) {
            let hs = string_downcase(head(t0).to_string());
            if (hs == "fn") {
                let args = tail(t0);
                let fps = (if pairp(args) { head(args) } else { None });
                let fret = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
                let s1 = (if al_truthy(&(xa_proper_list_p(fps))) { xa_rev_prepend(fps, rem) } else { rem });
                xa_strict_check_raw_type_loop(cons(fret, s1), st0, ctx, what)
            } else {
                xa_strict_check_raw_type_loop(if al_truthy(&(xa_proper_list_p(tail(t0)))) {
                    xa_rev_prepend(tail(t0), rem)
                } else {
                    cons(tail(t0), rem)
                }, st0, ctx, what)
            }
        } else if pairp(t0) {
            xa_strict_check_raw_type_loop(cons(head(t0), cons(tail(t0), rem)), st0, ctx, what)
        } else {
            xa_strict_check_raw_type_loop(rem, st0, ctx, what)
        }
    }
}

/// Pushes post-expansion `let`/`let*` initializer expressions onto the `--strict-types` body walk stack without
/// rejecting compiler-synthesized `__xa_*` bindings.
pub fn xa_strict_push_let_bnds(bnds: Val, rem: Val) -> Val {
    if pairp(bnds).is_none() {
        rem
    } else {
        let b = head(bnds);
        xa_strict_push_let_bnds(tail(bnds), (if (pairp(b) && pairp(tail(b))) { cons(nth(1, b), rem) } else { rem }))
    }
}

/// Pushes `case` clause bodies (skipping key datums like `quote`) onto the `--strict-types` body walk stack.
pub fn xa_strict_push_case_cls(cls: Val, rem: Val) -> Val {
    if pairp(cls).is_none() {
        rem
    } else {
        let cl = head(cls);
        xa_strict_push_case_cls(tail(cls), (if pairp(cl) { xa_rev_prepend(tail(cl), rem) } else { rem }))
    }
}

/// Pushes all `cond` clause test and body expressions onto the `--strict-types` body walk stack.
pub fn xa_strict_push_cond_cls(cls: Val, rem: Val) -> Val {
    if pairp(cls).is_none() {
        rem
    } else {
        let cl = head(cls);
        xa_strict_push_cond_cls(tail(cls), (if pairp(cl) { xa_rev_prepend(cl, rem) } else { rem }))
    }
}

/// Validates all inline surface type annotations inside `exprs` (`let`, `lambda`, `mv-let`/`bind`) under `--strict-types`.
pub fn xa_strict_check_body_loop(stk: Val, st0: Val, fn_: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if pairp(e).is_none() {
            xa_strict_check_body_loop(rem, st0, fn_)
        } else {
            let hd = head(e);
            let args = tail(e);
            if symbolp(hd).is_none() {
                xa_strict_check_body_loop(xa_rev_prepend(e, rem), st0, fn_)
            } else {
                let hn = hd.to_string();
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_strict_check_body_loop(rem, st0, fn_)
                } else if ((hn == "__xa_uniq") &&
                    pairp(tail(args)) &&
                    pairp(tail(tail(args))) &&
                    pairp(nth(2, args)) &&
                    (head(nth(2, args)) == sym("quote")) &&
                    pairp(tail(nth(2, args)))) {
                    let _ok = xa_strict_check_raw_type_loop(vec![nth(1, nth(2, args))], st0, fn_, "let binding");
                    xa_strict_check_body_loop(cons(nth(1, args), rem), st0, fn_)
                } else if ((hn == "lambda") && pairp(args)) {
                    let lh = xa_parse_lambda_hdr(args);
                    let _pk = xa_strict_check_typed_binders(nth(0, lh), st0, fn_, "lambda parameter");
                    let _rk = if al_truthy(&(nth(2, lh))) {
                        xa_strict_check_raw_type_loop(vec![nth(3, lh)], st0, fn_, "lambda return type")
                    } else {
                        true
                    };
                    xa_strict_check_body_loop(xa_rev_prepend(nth(4, lh), rem), st0, fn_)
                } else if ((hn == "mv-let") && pairp(args) && pairp(tail(args))) {
                    let _bk = xa_strict_check_typed_binders(head(args), st0, fn_, "bind variable");
                    xa_strict_check_body_loop(cons(nth(1, args), xa_rev_prepend(tail(tail(args)), rem)), st0, fn_)
                } else if (((hn == "let") || (hn == "let*")) && pairp(args)) {
                    xa_strict_check_body_loop(xa_rev_prepend(tail(args), xa_strict_push_let_bnds(head(args), rem)), st0, fn_)
                } else if ((hn == "case") && pairp(args)) {
                    xa_strict_check_body_loop(cons(head(args), xa_strict_push_case_cls(tail(args), rem)), st0, fn_)
                } else if (hn == "cond") {
                    xa_strict_check_body_loop(xa_strict_push_cond_cls(args, rem), st0, fn_)
                } else {
                    xa_strict_check_body_loop(xa_rev_prepend(args, rem), st0, fn_)
                }
            }
        }
    }
}

/// Checks every explicitly typed binder `(x T)` in a `lambda` or `mv-let` binder list under `--strict-types`.
pub fn xa_strict_check_typed_binders(bs: Val, st0: Val, fn_: Val, what: Val) -> Val {
    if pairp(bs).is_none() {
        true
    } else {
        let b = head(bs);
        if (pairp(b) && pairp(tail(b))) {
            let _ok = xa_strict_check_raw_type_loop(vec![nth(1, b)], st0, fn_, concat(what, concat(" ", head(b).to_string())));
            xa_strict_check_typed_binders(tail(bs), st0, fn_, what)
        } else {
            xa_strict_check_typed_binders(tail(bs), st0, fn_, what)
        }
    }
}

/// Checks all parameter annotations of user function `fn` under `--strict-types`.
pub fn xa_strict_check_fn_params(fn_: Val, params: Val, rawps: Val, st0: Val) -> Val {
    if params.is_none() {
        true
    } else {
        let p = head(params);
        let rt = (if pairp(rawps) { head(rawps) } else { None });
        if al_truthy(&(xa_rest_marker_p(p))) {
            xa_strict_check_fn_params(fn_, tail(params), (if pairp(rawps) { tail(rawps) } else { None }), st0)
        } else if rt.is_none() {
            panic!("{}", concat("Strict type error in ", concat(fn_, concat(": missing type annotation for parameter ", p.to_string()))));
        } else {
            let _ok = xa_strict_check_raw_type_loop(vec![rt], st0, fn_, concat("parameter ", p.to_string()));
            xa_strict_check_fn_params(fn_, tail(params), (if pairp(rawps) { tail(rawps) } else { None }), st0)
        }
    }
}

/// Checks all field type annotations of a user `struct` or `data` variant list under `--strict-types`.
pub fn xa_strict_check_fields(fts: Val, st0: Val, ctx: Val) -> Val {
    if fts.is_none() {
        true
    } else if (head(fts).is_none() || (head(fts) == 0)) {
        panic!("{}", concat("Strict type error in ", concat(ctx, ": missing field type annotation")));
    } else {
        let _ok = xa_strict_check_raw_type_loop(vec![head(fts)], st0, ctx, "field");
        xa_strict_check_fields(tail(fts), st0, ctx)
    }
}

/// Checks every variant of a user `data` declaration under `--strict-types`.
pub fn xa_strict_check_data_vars(vars: Val, st0: Val, ctx: Val) -> Val {
    if vars.is_none() {
        true
    } else {
        let v = head(vars);
        let _ok = (if pairp(v) { xa_strict_check_fields(tail(v), st0, ctx) } else { true });
        xa_strict_check_data_vars(tail(vars), st0, ctx)
    }
}

/// Checks all user `struct` and `data` definitions recorded under `" ?user_types"` for `--strict-types`.
pub fn xa_strict_check_user_types(names: Val, st0: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let nm = head(names);
        let tm = xa_sb_get_val(concat(" ?typmeta:", nm), st0);
        if tm.is_none() {
            xa_strict_check_user_types(tail(names), st0)
        } else {
            let _ok = if al_truthy(&(nth(3, tm))) {
                xa_strict_check_data_vars(nth(2, tm), st0, concat("data ", nm))
            } else {
                xa_strict_check_fields(nth(2, tm), st0, concat("struct ", nm))
            };
            xa_strict_check_user_types(tail(names), st0)
        }
    }
}

/// Checks all user `(type Name ...)` alias targets recorded under `" ?user_taliases"` for `--strict-types`.
pub fn xa_strict_check_user_taliases(aliases: Val, st0: Val) -> Val {
    if aliases.is_none() {
        true
    } else {
        let al = head(aliases);
        let _ok = xa_strict_check_raw_type_loop(vec![tail(al)], st0, concat("type ", head(al)), "alias target");
        xa_strict_check_user_taliases(tail(aliases), st0)
    }
}

/// Checks all non-stdlib, non-generated user `def`/`def-` declarations in `mod` under `--strict-types`.
pub fn xa_strict_check_defuns(names: Val, funs: Val, st0: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        let skip = (
            frec.is_none() ||
            (
                (nth(3, frec)).is_none() ||
                (
                    (
                        (fn_.len() >= 5) &&
                        ((&fn_[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
                    ) ||
                    (
                        (!(xa_sb_get_val(concat(" ?std_fn:", fn_), st0)).is_none()) ||
                        (!(xa_sb_get_val(concat(" ?genfn:", fn_), st0)).is_none())
                    )
                )
            )
        );
        if al_truthy(&(skip)) {
            xa_strict_check_defuns(tail(names), funs, st0)
        } else {
            let params = nth(2, frec);
            let body = nth(3, frec);
            let ghit = xa_sb_get_val(concat(" ?gfn:", fn_), st0);
            let rawps = (if ghit.is_none() { None } else { head(ghit) });
            let rawret = (if ghit.is_none() { None } else { tail(ghit) });
            let _pk = xa_strict_check_fn_params(fn_, params, rawps, st0);
            let _rk = if rawret.is_none() {
                panic!("{}", concat("Strict type error in ", concat(fn_, ": missing return type annotation")))
            } else {
                xa_strict_check_raw_type_loop(vec![rawret], st0, fn_, "return type")
            };
            let _bk = xa_strict_check_body_loop(body, st0, fn_);
            xa_strict_check_defuns(tail(names), funs, st0)
        }
    }
}

/// Top-level `--strict-types` structural verifier enforcing explicit parameter/return/field types and forbidding
/// `any` and bare unparameterized container types across user declarations and bodies.
pub fn xa_strict_check_mod(mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let st0 = (if tt.is_none() { None } else { head(tail(tt)) });
    let _ut = xa_strict_check_user_types((if st0.is_none() { None } else { xa_sb_get_val(" ?user_types", st0) }), st0);
    let _ua = xa_strict_check_user_taliases((if st0.is_none() { None } else { xa_sb_get_val(" ?user_taliases", st0) }), st0);
    let _ud = xa_strict_check_defuns(xa_cmod_xcmfunord(mod_), xa_cmod_xcmfuns(mod_), st0);
    let tops = xa_cmod_xcmtops(mod_);
    if tops.is_none() {
        true
    } else {
        xa_strict_check_body_loop(tops, st0, "<top-level>")
    }
}

/// Core gradual/generic type inference and checking pass with optional type-check and `$f64` ABI gates,
/// enforcing `--strict-types`, syncing fixparams, stripping let/bind/lambda annotations, and honoring `--no-typecheck`.
pub fn xa_infer_types_mod_opts(mod_: Val, do_chk: Val, do_f64abi: Val) -> Val {
    head(xa_infer_types_mod_core(mod_, do_chk, do_f64abi, None))
}

/// Runs the generic checker now, or with `defer` returns it as a deferred `(gtyp names funs tops ft2 st0 msets wlim)`
/// check: the checker only validates (it returns `t` or raises), so its verdict never changes the typed module. The
/// check keeps the pre-strip `funs`/`tops`, so `xa-strip-let-ann-mod` never changes what it sees. A sandbox work budget
/// (`wlim`) always checks inline.
pub fn xa_typ_gtyp_run_or_defer(defer: Val, names: Val, funs: Val, tops: Val, ft2: Val, st0: Val, msets: Val, wlim: Val) -> Val {
    if (al_truthy(&(defer)) && wlim.is_none()) {
        cons(true, vec![sym("gtyp"), names, funs, tops, ft2, st0, msets, wlim])
    } else {
        cons(xa_gtyp_check_mod_lim(names, funs, tops, ft2, st0, msets, wlim), None)
    }
}

/// `xa-infer-types-mod-opts` returning `(module . deferred-check)`: with `defer`, the generic checker is handed back as
/// a `(gtyp ...)` check (see `xa-typ-gtyp-run-or-defer`) for the caller to run, else the check slot is `nil`. A deferred
/// check has not run when the annotation strip raises, so a deferring caller must fall back to the canonical order.
pub fn xa_infer_types_mod_core(mod_: Val, do_chk: Val, do_f64abi: Val, defer: Val) -> Val {
    let _cf = xa_check_strict_notc_conflict(mod_);
    let strict_p = xa_cmod_strict_types_p(mod_);
    let tt0 = xa_cmod_typtbl(mod_);
    let hasexp = (if al_truthy(&(strict_p)) { strict_p } else { (!al_truthy(&(xa_typ_table_empty_p(tt0)))) });
    let st0pre = (if tt0.is_none() { None } else { head(tail(tt0)) });
    let untyped_ho = if hasexp.is_none() {
        if (!st0pre.is_none()) {
            if al_truthy(&(xa_sb_has_p(" ?has_ho_strong", st0pre))) {
                (xa_cmod_sandbox_p(mod_).is_none() && (xa_sb_has_p(" ?o2_transformed", st0pre)).is_none())
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let fixp0 = xa_cmod_xcmfixparams(mod_);
    if (hasexp.is_none() && untyped_ho.is_none() && xa_cmod_o2_p(mod_).is_none()) {
        if fixp0.is_none() {
            cons(mod_, None)
        } else {
            let names = xa_cmod_xcmfunord(mod_);
            let funs = xa_cmod_xcmfuns(mod_);
            let synced = xa_typ_sync_fix_loop(names, funs, None, fixp0);
            let v = tail(tail(tail(mod_)));
            let mod1 = xa_cmod_with_v(mod_, map_put(v, 17, tail(synced)));
            cons(xa_cmod_set_typtbl(mod1, vec![head(synced), None]), None)
        }
    } else {
        let ft0 = (if tt0.is_none() { None } else { head(tt0) });
        let st0 = (if tt0.is_none() { None } else { head(tail(tt0)) });
        let names = xa_cmod_xcmfunord(mod_);
        let funs = xa_cmod_xcmfuns(mod_);
        let synced = xa_typ_sync_fix_loop(names, funs, ft0, fixp0);
        let ft0s = head(synced);
        let notc = (!(xa_nth_safe(6, xa_cmod_cflags(mod_))).is_none());
        let _sck = if (al_truthy(&(do_chk)) &&
                al_truthy(&(strict_p)) &&
                notc.is_none() &&
                (st0.is_none() || (xa_sb_has_p(" ?o2_transformed", st0)).is_none())) {
            xa_strict_check_mod(mod_)
        } else {
            true
        };
        let run_gtyp = if al_truthy(&(do_chk)) {
            if notc.is_none() {
                if al_truthy(&(untyped_ho)) {
                    untyped_ho
                } else {
                    if al_truthy(&(hasexp)) {
                        if al_truthy(&(if al_truthy(&(strict_p)) {
                                strict_p
                            } else {
                                al_or(
                                    xa_sb_has_p(" ?has_gen", st0),
                                    || al_or(xa_sb_has_p(" ?has_ho", st0), || xa_sb_has_p(" ?has_ho_strong", st0))
                                )
                            })) {
                            (st0.is_none() || (xa_sb_has_p(" ?o2_transformed", st0)).is_none())
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        } else {
            None
        };
        let ut0 = xa_cmod_utbl(mod_);
        let msets = (if al_truthy(&(notc)) { HashMap::new() } else { (if ((!ut0.is_none()) && al_truthy(&(xa_sb_has_p(" ?saw_setq_scan", ut0)))) { {
            let sfns = xa_sb_get_val(" ?setq_fns", ut0);
            if sfns.is_none() {
                HashMap::new()
            } else {
                xa_typ_build_msets(sfns, funs, HashMap::new())
            }
        } } else { xa_typ_build_msets(names, funs, HashMap::new()) }) });
        let ft1 = (if al_truthy(&(notc)) { ft0s } else { xa_typ_infer_round(names, funs, ft0s, st0, msets) });
        let ft2 = if (al_truthy(&(notc)) || al_eq(ft1, ft0s)) {
            ft1
        } else {
            xa_typ_infer_round(names, funs, ft1, st0, msets)
        };
        let ftc0 = if (al_truthy(&(notc)) || do_chk.is_none() || al_eq(ft0s, ft0)) {
            ft2
        } else {
            {
                let fc1 = xa_typ_infer_round(names, funs, ft0, st0, msets);
                if al_eq(fc1, ft0) {
                    fc1
                } else {
                    xa_typ_infer_round(names, funs, fc1, st0, msets)
                }
            }
        };
        let ftc = (if (al_truthy(&(notc)) || do_chk.is_none()) { ft2 } else { xa_xif_merge_extft(ftc0, st0) });
        let stg0 = if al_truthy(&(run_gtyp)) {
            {
                let s1 = xa_sb_put(" ?xfglobs", xa_cmod_xcmglobs(mod_), st0);
                if al_truthy(&(strict_p)) {
                    xa_sb_put(" ?strict_tc", true, s1)
                } else {
                    s1
                }
            }
        } else {
            st0
        };
        let okc = (if (al_truthy(&(do_chk)) && al_truthy(&(hasexp)) && notc.is_none()) { if al_truthy(&(xa_typ_chk_defuns_par(names, funs, ftc, st0, msets, xa_cmod_sandbox_p(mod_)))) {
            {
                let tops = xa_cmod_xcmtops(mod_);
                let oktop = if tops.is_none() {
                    true
                } else {
                    {
                        let tmset = xa_typ_scan_mset_loop(tops, None);
                        xa_typ_chk_loop(xa_typ_chk_push_all0(tops, None, None), vec!["<top>", ftc, st0, tmset, None, funs])
                    }
                };
                if (al_truthy(&(oktop)) && al_truthy(&(run_gtyp))) {
                    xa_typ_gtyp_run_or_defer(defer, names, funs, tops, ftc, stg0, msets, xa_gtyp_work_lim(mod_))
                } else {
                    cons(oktop, None)
                }
            }
        } else {
            cons(None, None)
        } } else { (if al_truthy(&(run_gtyp)) { xa_typ_gtyp_run_or_defer(defer, names, funs, xa_cmod_xcmtops(mod_), ftc, stg0, msets, xa_gtyp_work_lim(mod_)) } else { cons(true, None) }) });
        if al_truthy(&(head(okc))) {
            let v = tail(tail(tail(mod_)));
            let mod1 = xa_cmod_with_v(mod_, map_put(v, 17, tail(synced)));
            let mod2 = xa_cmod_set_typtbl(mod1, vec![ft2, st0]);
            let mod3 = xa_strip_let_ann_mod(mod2);
            cons(
                (if (al_truthy(&(do_f64abi)) && notc.is_none()) { xa_o2_attach_f64abi(mod3) } else { mod3 }),
                tail(okc)
            )
        } else {
            cons(mod_, None)
        }
    }
}

/// Top-level gradual/generic type inference and checking pass syncing fixparams, running 2 infer rounds,
/// checking, and attaching `$f64` ABI.
pub fn xa_infer_types_mod(mod_: Val) -> Val {
    xa_infer_types_mod_opts(mod_, true, true)
}

/// Extern (sibling-module) function types recorded by the linker interface live
/// under " ?extft" in the struct table. They only feed the static type check (so
/// cross-module calls are checked like whole-program builds); they never enter
/// the fn-type table that drives code generation / calling conventions.
/// Merges sibling-module `" ?extft"` function signatures into a temporary checker `ft` map without
/// overwriting local defs.
pub fn xa_xif_merge_extft_loop(es: Val, ft: Val) -> Val {
    if es.is_none() {
        ft
    } else {
        let e = head(es);
        xa_xif_merge_extft_loop(tail(es), (if (xa_sb_get(head(e), ft)).is_none() { xa_sb_put(head(e), tail(e), ft) } else { ft }))
    }
}

/// Augments the static checker's `ft` map with cross-module extern signatures from `" ?extft"` while keeping
/// codegen `ftypes` clean.
pub fn xa_xif_merge_extft(ft: Val, st: Val) -> Val {
    let h = xa_sb_get(" ?extft", st);
    if h.is_none() {
        ft
    } else {
        xa_xif_merge_extft_loop(tail(h), ft)
    }
}

