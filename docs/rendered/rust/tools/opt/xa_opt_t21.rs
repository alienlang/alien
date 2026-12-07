// [Alien pure view (rust) | 22 fns, 0 structs | 0 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Recognize borrowed (&-prefixed) specialized typed-vector constructors eligible for a length slot.
pub fn xao_t21_bor_typed_vec_ctor_p(s: String) -> bool {
    (
        (s == "&i64-vec") ||
        ((s == "&f64-vec") || ((s == "&f32-vec") || ((s == "&i32-vec") || (s == "&u8-vec"))))
    )
}

/// Recognize any plain, unique (!), or borrowed (&) specialized packed vector constructor head.
pub fn xao_t21_any_packed_vec_ctor_p(s: String) -> bool {
    al_or(
        xao_typed_vec_ctor_p(s),
        || al_or(xao_uniq_typed_vec_ctor_p(s), || xao_t21_bor_typed_vec_ctor_p(s))
    )
}

/// Check whether an integer stays within the intermediate normalization work budget [-2^30, 2^30].
// local
fn xao_t21_work_ok_p(n: i64) -> bool {
    ((n >= -1073741824) && (n <= 1073741824))
}

/// Check whether a final canonical constant or variable coefficient stays within [-1048576, 1048576].
// local
fn xao_t21_canon_ok_p(n: i64) -> bool {
    ((n >= -1048576) && (n <= 1048576))
}

/// Check whether an atom is an exact non-negative integer literal within the surface length bound 0..1048576.
// local
fn xao_t21_lit_ok_p(x: Val) -> bool {
    (numberp(x) && ((!f64p(x)) && ((x >= 0) && (x <= 1048576))))
}

/// Check whether a list head is one of the three linear length operators (+, -, *).
// local
fn xao_t21_len_op_sym_p(hd: Val) -> bool {
    if al_truthy(&(xao_non_nil_sym_p(hd))) {
        {
            let s = string_downcase(hd.to_string());
            ((s == "+") || ((s == "-") || (s == "*")))
        }
    } else {
        None
    }
}

/// Combine two canonical variable-coefficient maps with sign `sgn` (+1 or -1), enforcing the intermediate
/// coefficient bound and the 16-term work cap; returns `(ok . map)`.
// local
fn xao_t21_merge_terms(ks: Vec<String>, m1: HashMap<String, i64>, m2: HashMap<String, i64>, sgn: i64) -> (bool, Val) {
    if ks.is_none() {
        cons((m1.len() <= 16), m1)
    } else {
        let k = head(ks);
        let v2 = m2.get(k);
        let v1 = al_map_get_or(m1, k, 0);
        let nv = (v1 + (sgn * v2));
        if (!al_truthy(&(xao_t21_work_ok_p(nv)))) {
            cons(None, None)
        } else {
            let next = (if (nv == 0) { map_del(m1, k) } else { map_put(m1, k, nv) });
            if (next.len() > 16) {
                cons(None, None)
            } else {
                xao_t21_merge_terms(tail(ks), next, m2, sgn)
            }
        }
    }
}

/// Scale every coefficient in `m` by non-negative literal `k`, enforcing the intermediate work bound.
// local
fn xao_t21_scale_terms(ks: Vec<String>, m: HashMap<String, i64>, k: i64, acc: HashMap<String, i64>) -> (bool, Val) {
    if ks.is_none() {
        cons(true, acc)
    } else {
        let nm = head(ks);
        let nv = (m.get(nm) * k);
        if (!al_truthy(&(xao_t21_work_ok_p(nv)))) {
            cons(None, None)
        } else {
            xao_t21_scale_terms(tail(ks), m, k, (if (nv == 0) { acc } else { map_put(acc, nm, nv) }))
        }
    }
}

/// Add or subtract two canonical linear terms `(vec c0 terms)` with `sgn` (+1 or -1).
// local
fn xao_t21_lin_combine(t1: Vec<Val>, t2: Vec<Val>, sgn: i64) -> Val {
    let nc0 = (al_at(t1, 0) + (sgn * al_at(t2, 0)));
    if (!al_truthy(&(xao_t21_work_ok_p(nc0)))) {
        None
    } else {
        let mr = xao_t21_merge_terms(map_keys(al_at(t2, 1)), al_at(t1, 1), al_at(t2, 1), sgn);
        if head(mr).is_none() {
            None
        } else {
            vec![nc0, tail(mr)]
        }
    }
}

/// Scale a canonical linear term `(vec c0 terms)` by a non-negative surface integer literal `k`.
// local
fn xao_t21_lin_scale(t0: Vec<Val>, k: i64) -> Val {
    let nc0 = (al_at(t0, 0) * k);
    if (!al_truthy(&(xao_t21_work_ok_p(nc0)))) {
        None
    } else if (k == 0) {
        vec![0, HashMap::new()]
    } else {
        let sr = xao_t21_scale_terms(map_keys(al_at(t0, 1)), al_at(t0, 1), k, HashMap::new());
        if head(sr).is_none() {
            None
        } else {
            vec![nc0, tail(sr)]
        }
    }
}

/// Verify every coefficient in the final canonical term lies within [-1048576, 1048576].
// local
fn xao_t21_terms_canon_ok_p(ks: Vec<String>, m: HashMap<String, i64>) -> bool {
    if ks.is_none() {
        true
    } else if al_truthy(&(xao_t21_canon_ok_p(m.get(head(ks))))) {
        xao_t21_terms_canon_ok_p(tail(ks), m)
    } else {
        None
    }
}

/// Fold the remaining operands of a `(+ l1 l2 ...)` length sum under the parse and normalization budgets.
// local
fn xao_t21_parse_plus_loop(args: Val, acc: Val, tpset: Val, subst: Val, sdepth: i64, depth: i64, nodes: i64, vars: HashMap<String, bool>) -> Val {
    if args.is_none() {
        (true, acc, nodes, vars)
    } else {
        let (ok1, t1, n1, v1) = xao_t21_parse_len(head(args), tpset, subst, sdepth, depth, nodes, vars);
        if ok1.is_none() {
            (None, None, n1, v1)
        } else {
            let comb = xao_t21_lin_combine(acc, t1, 1);
            if comb.is_none() {
                (None, None, n1, v1)
            } else {
                xao_t21_parse_plus_loop(tail(args), comb, tpset, subst, sdepth, depth, n1, v1)
            }
        }
    }
}

/// Parse and normalize a compound `(+ ...)`, `(- ...)`, or `(* ...)` length expression against Section 4.1-4.2 rules.
// local
fn xao_t21_parse_len_app(x: Val, tpset: Val, subst: Val, sdepth: i64, depth: i64, nodes: i64, vars: HashMap<String, bool>) -> Val {
    let hd = head(x);
    let args = tail(x);
    let argc = xao_proper_list_len(args);
    let op = (if al_truthy(&(xao_non_nil_sym_p(hd))) { string_downcase(hd.to_string()) } else { "" });
    let nd1 = al_wrap((depth + 1));
    if (op == "+") {
        if ((argc < 2) || (argc > 8)) {
            (None, None, nodes, vars)
        } else {
            let (ok0, t0, n0, v0) = xao_t21_parse_len(head(args), tpset, subst, sdepth, nd1, nodes, vars);
            if ok0.is_none() {
                (None, None, n0, v0)
            } else {
                xao_t21_parse_plus_loop(tail(args), t0, tpset, subst, sdepth, nd1, n0, v0)
            }
        }
    } else if (op == "-") {
        if (!(argc == 2)) {
            (None, None, nodes, vars)
        } else {
            let (ok1, t1, n1, v1) = xao_t21_parse_len(head(args), tpset, subst, sdepth, nd1, nodes, vars);
            if ok1.is_none() {
                (None, None, n1, v1)
            } else {
                let (ok2, t2, n2, v2) = xao_t21_parse_len(head(tail(args)), tpset, subst, sdepth, nd1, n1, v1);
                if ok2.is_none() {
                    (None, None, n2, v2)
                } else {
                    let comb = xao_t21_lin_combine(t1, t2, -1);
                    ((!comb.is_none()), comb, n2, v2)
                }
            }
        }
    } else if (op == "*") {
        if (!(argc == 2)) {
            (None, None, nodes, vars)
        } else {
            let a = head(args);
            let b = head(tail(args));
            if al_truthy(&(xao_t21_lit_ok_p(a))) {
                if (al_wrap((nodes + 1)) > 32) {
                    (None, None, al_wrap((nodes + 1)), vars)
                } else {
                    let (okb, tb, nb, vb) = xao_t21_parse_len(b, tpset, subst, sdepth, nd1, al_wrap((nodes + 1)), vars);
                    if okb.is_none() {
                        (None, None, nb, vb)
                    } else {
                        let sc = xao_t21_lin_scale(tb, a);
                        ((!sc.is_none()), sc, nb, vb)
                    }
                }
            } else if al_truthy(&(xao_t21_lit_ok_p(b))) {
                if (al_wrap((nodes + 1)) > 32) {
                    (None, None, al_wrap((nodes + 1)), vars)
                } else {
                    let (oka, ta, na, va) = xao_t21_parse_len(a, tpset, subst, sdepth, nd1, al_wrap((nodes + 1)), vars);
                    if oka.is_none() {
                        (None, None, na, va)
                    } else {
                        let sc = xao_t21_lin_scale(ta, b);
                        ((!sc.is_none()), sc, na, va)
                    }
                }
            } else {
                (None, None, nodes, vars)
            }
        }
    } else {
        (None, None, nodes, vars)
    }
}

/// Parse one surface length node (literal, header variable, or linear compound form), tracking node, depth and var caps.
// local
fn xao_t21_parse_len(x: Val, tpset: Val, subst: Val, sdepth: i64, depth: i64, nodes: i64, vars: HashMap<String, bool>) -> Val {
    let n1 = al_wrap((nodes + 1));
    if ((depth > 8) || (n1 > 32) || al_truthy(&(xao_fl_form_p(x)))) {
        (None, None, n1, vars)
    } else if al_truthy(&(xao_t21_lit_ok_p(x))) {
        (true, vec![x, HashMap::new()], n1, vars)
    } else if al_truthy(&(xao_non_nil_sym_p(x))) {
        let s = string_downcase(x.to_string());
        if ((!subst.is_none()) && subst.contains_key(s)) {
            if (sdepth >= 32) {
                (None, None, n1, vars)
            } else {
                let bnd = subst.get(s);
                xao_t21_parse_len(al_at(bnd, 0), tpset, al_at(bnd, 1), al_wrap((sdepth + 1)), depth, nodes, vars)
            }
        } else if ((!tpset.is_none()) && tpset.contains_key(s)) {
            let v2 = map_put(vars, s, true);
            if (v2.len() > 8) {
                (None, None, n1, v2)
            } else {
                (true, vec![0, map_put(HashMap::new(), s, 1)], n1, v2)
            }
        } else {
            (None, None, n1, vars)
        }
    } else if (pairp(x) && al_truthy(&(xao_proper_list_p(x))) && al_truthy(&(xao_non_nil_sym_p(head(x))))) {
        xao_t21_parse_len_app(x, tpset, subst, sdepth, depth, n1, vars)
    } else {
        (None, None, n1, vars)
    }
}

/// Validate a Wave-T21 linear length slot (literal, header length variable, or bounded linear arithmetic expression).
pub fn xao_t21_vec_len_ctx_p(x: Val, tpset: Val, subst: Val, depth: i64) -> bool {
    if al_truthy(&(xao_t21_lit_ok_p(x))) {
        true
    } else if (al_truthy(&(xao_non_nil_sym_p(x))) && (depth < 32)) {
        let s = string_downcase(x.to_string());
        if ((!subst.is_none()) && subst.contains_key(s)) {
            let bnd = subst.get(s);
            xao_t21_vec_len_ctx_p(al_at(bnd, 0), tpset, al_at(bnd, 1), al_wrap((depth + 1)))
        } else if ((!tpset.is_none()) && tpset.contains_key(s)) {
            true
        } else {
            None
        }
    } else if (pairp(x) && al_truthy(&(xao_proper_list_p(x))) && al_truthy(&(xao_non_nil_sym_p(head(x))))) {
        let (ok, term, _nodes, _vars) = xao_t21_parse_len(x, tpset, subst, depth, 0, 0, HashMap::new());
        if (ok.is_none() || term.is_none()) {
            None
        } else {
            let c0 = al_at(term, 0);
            let tm = al_at(term, 1);
            if al_truthy(&(xao_t21_canon_ok_p(c0))) {
                if al_truthy(&(xao_t21_terms_canon_ok_p(map_keys(tm), tm))) {
                    ((tm.len() > 0) || (c0 >= 0))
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
}

/// Position legality for a length slot: top-level, direct `(? ...)`, and `fn` slots allow compound lengths;
/// record fields (`'field`) allow only atomic lengths (C9); other nested containers allow literals only.
pub fn xao_t21_len_pos_ok_p(x: Val, intarg: Val) -> bool {
    if (intarg.is_none() || al_eq(intarg, sym("opt")) || al_eq(intarg, sym("fn"))) {
        true
    } else if al_eq(intarg, sym("field")) {
        (!pairp(x))
    } else {
        xao_t21_lit_ok_p(x)
    }
}

/// Return true when symbol `elem` occurs anywhere inside length expression `lenx` (element vs length role clash).
pub fn xao_t21_len_mentions_p(elem: Val, lenx: Val) -> bool {
    if (!al_truthy(&(xao_non_nil_sym_p(elem)))) {
        None
    } else {
        xao_t21_len_mentions_loop(vec![lenx], string_downcase(elem.to_string()), 64)
    }
}

/// Explicit-stack scan checking whether a lowercased binder name appears anywhere inside a length expression.
// local
fn xao_t21_len_mentions_loop(stk: Val, target: String, fuel: i64) -> bool {
    if (stk.is_none() || (fuel <= 0)) {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if al_truthy(&(xao_non_nil_sym_p(x))) {
            if (string_downcase(x.to_string()) == target) {
                true
            } else {
                xao_t21_len_mentions_loop(rem, target, al_wrap((fuel - 1)))
            }
        } else if (pairp(x) && al_truthy(&(xao_proper_list_p(x)))) {
            xao_t21_len_mentions_loop(xao_append_fast(tail(x), rem), target, al_wrap((fuel - 1)))
        } else {
            xao_t21_len_mentions_loop(rem, target, al_wrap((fuel - 1)))
        }
    }
}

/// Record every header binder appearing anywhere inside a (possibly compound) vector length slot into `lset`.
pub fn xao_t21_tyuse_len_note(x: Val, subst: Val, tpset: Val, lset: Val) -> Val {
    xao_t21_tyuse_len_loop(vec![x], subst, tpset, lset, 64)
}

/// Explicit-stack walk recording all length-variable occurrences inside a linear length expression.
// local
fn xao_t21_tyuse_len_loop(stk: Val, subst: Val, tpset: Val, lset: Val, fuel: i64) -> Val {
    if (stk.is_none() || (fuel <= 0)) {
        lset
    } else {
        let cur = head(stk);
        let rem = tail(stk);
        if al_truthy(&(xao_non_nil_sym_p(cur))) {
            let r = xao_tyuse_resolve(cur, subst, 0);
            if al_truthy(&(xao_non_nil_sym_p(r))) {
                xao_t21_tyuse_len_loop(rem, subst, tpset, xao_tyuse_note(string_downcase(r.to_string()), tpset, lset), al_wrap((fuel - 1)))
            } else {
                xao_t21_tyuse_len_loop(cons(r, rem), subst, tpset, lset, al_wrap((fuel - 1)))
            }
        } else if (pairp(cur) &&
            al_truthy(&(xao_proper_list_p(cur))) &&
            al_truthy(&(xao_t21_len_op_sym_p(head(cur))))) {
            xao_t21_tyuse_len_loop(xao_append_fast(tail(cur), rem), subst, tpset, lset, al_wrap((fuel - 1)))
        } else {
            xao_t21_tyuse_len_loop(rem, subst, tpset, lset, al_wrap((fuel - 1)))
        }
    }
}

/// True when `p0` looks like a compound length expression (`+`/`-`/`*`) that does not mention `result`,
/// so `-> (f64-vec (+ M N))` is never mis-split as a return refinement predicate.
pub fn xao_t21_len_head_p(p0: Val, tpset: Val, epset: Val) -> bool {
    if pairp(p0) {
        if al_truthy(&(xao_proper_list_p(p0))) {
            if al_truthy(&(xao_t21_len_op_sym_p(head(p0)))) {
                (!(al_truthy(&(xao_ret_mentions_result_with_p(p0, tpset, epset)))))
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

/// Recognize a length-slot token (literal, symbol, or `+`/`-`/`*` compound length) for union-vs-predicate disambiguation.
pub fn xao_t21_len_shape_p(x: Val) -> bool {
    al_or(
        xao_t21_lit_ok_p(x),
        || al_or(
            xao_non_nil_sym_p(x),
            || if pairp(x) {
                (if al_truthy(&(xao_proper_list_p(x))) { xao_t21_len_op_sym_p(head(x)) } else { None })
            } else {
                None
            }
        )
    )
}

