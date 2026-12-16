// [Alien pure view (rust) | 56 fns, 0 structs | 0 effectful]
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

/// Surface parse node cap per linear length expression (Wave-T21 Section 4.2).
pub fn xan_t21c_max_nodes() -> Val {
    32
}

/// Surface parse nesting depth cap per linear length expression.
pub fn xan_t21c_max_depth() -> Val {
    8
}

/// Distinct length variable cap per linear length expression.
pub fn xan_t21c_max_vars() -> Val {
    8
}

/// Surface literal and final canonical coefficient bound ([-1048576, 1048576]).
pub fn xan_t21c_max_lit() -> Val {
    1048576
}

/// Intermediate exact arithmetic work bound ([-2^30, 2^30]).
pub fn xan_t21c_max_work() -> Val {
    1073741824
}

/// True when a type-position length expression is a compound list rather than an atom.
pub fn xan_t21c_lin_shape_p(x: Val) -> Val {
    if pairp(x) {
        if al_truthy(&(xan_proper_list_p(x))) {
            (symbolp(head(x)) && ((!head(x).is_none()) && (!(al_eq(head(x), true)))))
        } else {
            None
        }
    } else {
        None
    }
}

/// Build a C10 fail-closed diagnostic for an unmodelled linear-length obligation.
pub fn xan_t21c_c10(ctx: Val, reason: Val) -> Val {
    cons(None, concat("Unmodelled length obligation in ", ctx, ": ", reason))
}

/// Test whether an exact integer lies within the symmetric bound [-lim, lim].
// local
fn xan_t21c_in_bound_p(v: Val, lim: Val) -> Val {
    ((v >= (0 - lim)) && (v <= lim))
}

/// Compare two symbols by their lowercased string names for canonical term ordering.
// local
fn xan_t21c_sym_lt_p(a: Val, b: Val) -> Val {
    let sa = string_downcase(a.to_string());
    let sb = string_downcase(b.to_string());
    xan_str_lt_loop(sa, sb, 0, sa.len(), sb.len())
}

/// Merge two sorted (sym . coeff) term lists with exact addition, checking intermediate bounds.
// local
fn xan_t21c_merge_terms(as_: Val, bs: Val, acc: Val) -> Val {
    if (as_.is_none() && bs.is_none()) {
        cons(true, reverse(acc))
    } else if as_.is_none() {
        cons(true, xan_rev_append(acc, bs))
    } else if bs.is_none() {
        cons(true, xan_rev_append(acc, as_))
    } else {
        let a = head(as_);
        let b = head(bs);
        let va = head(a);
        let vb = head(b);
        if al_eq(va, vb) {
            let c = (tail(a) + tail(b));
            if (!(al_truthy(&(xan_t21c_in_bound_p(c, xan_t21c_max_work()))))) {
                cons(None, "budget")
            } else {
                xan_t21c_merge_terms(tail(as_), tail(bs), (if (c == 0) { acc } else { cons(cons(va, c), acc) }))
            }
        } else if al_truthy(&(xan_t21c_sym_lt_p(va, vb))) {
            xan_t21c_merge_terms(tail(as_), bs, cons(a, acc))
        } else {
            xan_t21c_merge_terms(as_, tail(bs), cons(b, acc))
        }
    }
}

/// Scale every coefficient in a term list by a non-negative integer k, checking intermediate bounds.
// local
fn xan_t21c_scale_terms(ts: Val, k: Val, acc: Val) -> Val {
    if ts.is_none() {
        cons(true, reverse(acc))
    } else if (k == 0) {
        cons(true, None)
    } else {
        let c = (tail(head(ts)) * k);
        if (!(al_truthy(&(xan_t21c_in_bound_p(c, xan_t21c_max_work()))))) {
            cons(None, "budget")
        } else {
            xan_t21c_scale_terms(tail(ts), k, cons(cons(head(head(ts)), c), acc))
        }
    }
}

/// Negate every coefficient in a term list, checking intermediate bounds.
// local
fn xan_t21c_neg_terms(ts: Val, acc: Val) -> Val {
    if ts.is_none() {
        cons(true, reverse(acc))
    } else {
        let c = (0 - tail(head(ts)));
        if (!(al_truthy(&(xan_t21c_in_bound_p(c, xan_t21c_max_work()))))) {
            cons(None, "budget")
        } else {
            xan_t21c_neg_terms(tail(ts), cons(cons(head(head(ts)), c), acc))
        }
    }
}

/// Add two canonical linear forms (c0 . terms), enforcing the intermediate work and variable caps.
// local
fn xan_t21c_lin_add(l1: Val, l2: Val) -> Val {
    let c0 = (head(l1) + head(l2));
    if (!(al_truthy(&(xan_t21c_in_bound_p(c0, xan_t21c_max_work()))))) {
        cons(None, "budget")
    } else {
        xan_let_ok(
            (ts(xan_t21c_merge_terms(tail(l1), tail(l2), None)))(),
            if (xan_proper_list_len(ts) > xan_t21c_max_vars()) {
                cons(None, "budget")
            } else {
                cons(true, cons(c0, ts))
            }
        )
    }
}

/// Subtract canonical linear form l2 from l1 within intermediate work and variable caps.
// local
fn xan_t21c_lin_sub(l1: Val, l2: Val) -> Val {
    let c0 = (0 - head(l2));
    if (!(al_truthy(&(xan_t21c_in_bound_p(c0, xan_t21c_max_work()))))) {
        cons(None, "budget")
    } else {
        xan_let_ok((nts(xan_t21c_neg_terms(tail(l2), None)))(), xan_t21c_lin_add(l1, cons(c0, nts)))
    }
}

/// Scale a canonical linear form by non-negative integer k within intermediate work bounds.
// local
fn xan_t21c_lin_scale(l: Val, k: Val) -> Val {
    let c0 = (head(l) * k);
    if (!(al_truthy(&(xan_t21c_in_bound_p(c0, xan_t21c_max_work()))))) {
        cons(None, "budget")
    } else {
        xan_let_ok((ts(xan_t21c_scale_terms(tail(l), k, None)))(), cons(true, cons(c0, ts)))
    }
}

/// Verify final canonical constant and every coefficient lie in [-1048576, 1048576].
// local
fn xan_t21c_canon_bounds_ok_p(ts: Val) -> Val {
    if ts.is_none() {
        true
    } else if (!(al_truthy(&(xan_t21c_in_bound_p(tail(head(ts)), xan_t21c_max_lit()))))) {
        None
    } else {
        xan_t21c_canon_bounds_ok_p(tail(ts))
    }
}

/// Parse a list of + operands and accumulate their canonical sum and AST node count.
// local
fn xan_t21c_parse_sum(args: Val, tp_set: Val, depth: Val, nodes: Val, acc: Val, root: Val) -> Val {
    if args.is_none() {
        cons(true, cons(acc, nodes))
    } else {
        xan_let_ok(
            (r(xan_t21c_parse_rec(head(args), tp_set, depth, nodes, root)))(),
            {
                let sr = xan_t21c_lin_add(acc, head(r));
                if head(sr).is_none() {
                    cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
                } else {
                    xan_t21c_parse_sum(tail(args), tp_set, depth, tail(r), tail(sr), root)
                }
            }
        )
    }
}

/// Parse a (* a b) length expression: one operand must be a non-negative literal in budget.
// local
fn xan_t21c_parse_mul(a: Val, b: Val, tp_set: Val, depth: Val, nodes: Val, root: Val) -> Val {
    let a_lit = (numberp(a) && (!f64p(a)));
    let b_lit = (numberp(b) && (!f64p(b)));
    if ((!al_truthy(&(a_lit))) && (!al_truthy(&(b_lit)))) {
        cons(
            None,
            concat("Type error: nonlinear length ", root.to_string(), ": a length may multiply a variable only by a non-negative integer literal")
        )
    } else if (al_truthy(&(a_lit)) && (a < 0)) {
        cons(
            None,
            concat("Type error: nonlinear length ", root.to_string(), ": a length may multiply a variable only by a non-negative integer literal")
        )
    } else if (al_truthy(&(b_lit)) && (b < 0)) {
        cons(
            None,
            concat("Type error: nonlinear length ", root.to_string(), ": a length may multiply a variable only by a non-negative integer literal")
        )
    } else if ((al_truthy(&(a_lit)) && (a > xan_t21c_max_lit())) ||
        (al_truthy(&(b_lit)) && (b > xan_t21c_max_lit()))) {
        cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
    } else if al_truthy(&(a_lit)) {
        xan_let_ok(
            (r(xan_t21c_parse_rec(b, tp_set, depth, al_wrap((nodes + 1)), root)))(),
            {
                let sr = xan_t21c_lin_scale(head(r), a);
                if head(sr).is_none() {
                    cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
                } else {
                    cons(true, cons(tail(sr), tail(r)))
                }
            }
        )
    } else {
        xan_let_ok(
            (r(xan_t21c_parse_rec(a, tp_set, depth, al_wrap((nodes + 1)), root)))(),
            {
                let sr = xan_t21c_lin_scale(head(r), b);
                if head(sr).is_none() {
                    cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
                } else {
                    cons(true, cons(tail(sr), tail(r)))
                }
            }
        )
    }
}

/// Recursively parse and fold one length expression under node and depth budgets.
// local
fn xan_t21c_parse_rec(e: Val, tp_set: Val, depth: Val, nodes: Val, root: Val) -> Val {
    let n1 = al_wrap((nodes + 1));
    if ((depth > xan_t21c_max_depth()) || (n1 > xan_t21c_max_nodes())) {
        cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
    } else if f64p(e) {
        cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
    } else if numberp(e) {
        if (e < 0) {
            cons(None, concat("Type error: length ", e.to_string(), " is negative"))
        } else if (e > xan_t21c_max_lit()) {
            cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
        } else {
            cons(true, cons(cons(e, None), n1))
        }
    } else if al_truthy(&(xan_name_sym_p(e))) {
        if ((!tp_set.is_none()) && tp_set.contains_key(e)) {
            cons(true, cons(cons(0, vec![cons(e, 1)]), n1))
        } else {
            cons(None, concat("Type error: undeclared length parameter ", e.to_string()))
        }
    } else if (!(pairp(e) &&
        al_truthy(&(xan_proper_list_p(e))) &&
        symbolp(head(e)) &&
        (!head(e).is_none()) &&
        (!(al_eq(head(e), true))))) {
        cons(None, concat("Type error: invalid length expression ", e.to_string()))
    } else {
        let op = head(e);
        let args = tail(e);
        let argc = xan_proper_list_len(args);
        let d1 = al_wrap((depth + 1));
        if al_eq(op, sym("+")) {
            if ((argc < 2) || (argc > 8)) {
                cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
            } else {
                xan_t21c_parse_sum(args, tp_set, d1, n1, cons(0, None), root)
            }
        } else if al_eq(op, sym("-")) {
            if (!(argc == 2)) {
                cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
            } else {
                xan_let_ok(
                    (r1(xan_t21c_parse_rec(nth(0, args), tp_set, d1, n1, root)))(r2(xan_t21c_parse_rec(nth(1, args), tp_set, d1, tail(r1), root))),
                    {
                        let sr = xan_t21c_lin_sub(head(r1), head(r2));
                        if head(sr).is_none() {
                            cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
                        } else {
                            cons(true, cons(tail(sr), tail(r2)))
                        }
                    }
                )
            }
        } else if al_eq(op, sym("*")) {
            if (!(argc == 2)) {
                cons(None, concat("Type error: length ", root.to_string(), " exceeds the length budget"))
            } else {
                xan_t21c_parse_mul(nth(0, args), nth(1, args), tp_set, d1, n1, root)
            }
        } else {
            cons(
                None,
                concat("Type error: ", op.to_string(), " is not a length operator; lengths use +, - and * by an integer literal")
            )
        }
    }
}

/// Parse and canonicalize a surface length expression, checking final bounds and negative constants.
pub fn xan_t21c_parse_lin(expr: Val, tp_set: Val) -> Val {
    xan_let_ok(
        (r(xan_t21c_parse_rec(expr, tp_set, 0, 0, expr)))(),
        {
            let lin = head(r);
            let c0 = head(lin);
            let ts = tail(lin);
            if ((!(al_truthy(&(xan_t21c_in_bound_p(c0, xan_t21c_max_lit()))))) ||
                (!al_truthy(&(xan_t21c_canon_bounds_ok_p(ts)))) ||
                (xan_proper_list_len(ts) > xan_t21c_max_vars())) {
                cons(None, concat("Type error: length ", expr.to_string(), " exceeds the length budget"))
            } else if (ts.is_none() && (c0 < 0)) {
                cons(None, concat("Type error: length ", expr.to_string(), " is negative"))
            } else {
                cons(true, lin)
            }
        }
    )
}

/// True when x is a valid compound linear length slot under tp-set (admitted by xan-t12-tylen-slot-p).
pub fn xan_t21c_lin_slot_p(x: Val, tp_set: Val) -> Val {
    if al_truthy(&(xan_t21c_lin_shape_p(x))) {
        (!((head(xan_t21c_parse_lin(x, tp_set))).is_none()))
    } else {
        None
    }
}

/// Diagnose a malformed length slot inside a vector type expression, or nil when not a bad length.
pub fn xan_t21c_diagnose_bad_vec_len(ty: Val, tp_set: Val) -> Val {
    let ix = xan_t12_tylen_index(ty);
    if ix.is_none() {
        None
    } else if (al_truthy(&(xan_t21c_lin_shape_p(ix))) ||
        (numberp(ix) && (!f64p(ix)) && ((ix < 0) || (ix > xan_t21c_max_lit())))) {
        let r = xan_t21c_parse_lin(ix, tp_set);
        if head(r).is_none() {
            tail(r)
        } else {
            None
        }
    } else {
        None
    }
}

/// Collect every bound variable symbol referenced by a vector type's length slot (atomic or compound).
pub fn xan_t21c_type_len_vars(ty: Val, tp_set: Val, acc: Val) -> Val {
    let ix = xan_t12_tylen_index(ty);
    if ix.is_none() {
        acc
    } else if (al_truthy(&(xan_name_sym_p(ix))) && (!tp_set.is_none()) && tp_set.contains_key(ix)) {
        if al_truthy(&(member(ix, acc))) {
            acc
        } else {
            cons(ix, acc)
        }
    } else if al_truthy(&(xan_t21c_lin_shape_p(ix))) {
        let r = xan_t21c_parse_lin(ix, tp_set);
        if head(r).is_none() {
            acc
        } else {
            xan_t21c_collect_term_vars(tail(tail(r)), acc)
        }
    } else {
        acc
    }
}

/// Push variable names from a canonical linear term list onto acc without duplicates.
// local
fn xan_t21c_collect_term_vars(ts: Val, acc: Val) -> Val {
    if ts.is_none() {
        acc
    } else {
        let v = head(head(ts));
        xan_t21c_collect_term_vars(tail(ts), (if al_truthy(&(member(v, acc))) { acc } else { cons(v, acc) }))
    }
}

/// True when any parameter or return type carries a compound length expression.
pub fn xan_t21c_sig_has_compound_p(types: Val, ret_ty: Val) -> Val {
    if pairp(types) {
        if al_truthy(&(xan_t21c_lin_shape_p(xan_t12_tylen_index(head(types))))) {
            true
        } else {
            xan_t21c_sig_has_compound_p(tail(types), ret_ty)
        }
    } else {
        xan_t21c_lin_shape_p(xan_t12_tylen_index(ret_ty))
    }
}

/// True when canonical form c0 + sum(ci * vi) is syntactically non-negative (c0 >= 0 and all ci >= 0).
// local
fn xan_t21c_nonneg_syn_p(lin: Val) -> Val {
    (if (head(lin) >= 0) { xan_t21c_coeffs_nonneg_p(tail(lin)) } else { None })
}

/// Check that every coefficient in a canonical term list is non-negative.
// local
fn xan_t21c_coeffs_nonneg_p(ts: Val) -> Val {
    if ts.is_none() {
        true
    } else if (tail(head(ts)) < 0) {
        None
    } else {
        xan_t21c_coeffs_nonneg_p(tail(ts))
    }
}

/// Build a positive Alien arithmetic term for (v . c) with c > 0 using anchor-expr.
// local
fn xan_t21c_pos_term_expr(c: Val, aexpr: Val) -> Val {
    if (c == 1) {
        aexpr
    } else {
        vec![sym("*"), c, aexpr]
    }
}

/// Partition canonical terms into positive and negated-negative Alien arithmetic operand lists.
// local
fn xan_t21c_split_expr_terms(ts: Val, amap: Val, pos: Val, neg: Val) -> Val {
    if ts.is_none() {
        cons(reverse(pos), reverse(neg))
    } else {
        let v = head(head(ts));
        let c = tail(head(ts));
        let ae = al_at(amap.get(v), 2);
        if (c > 0) {
            xan_t21c_split_expr_terms(tail(ts), amap, cons(xan_t21c_pos_term_expr(c, ae), pos), neg)
        } else {
            xan_t21c_split_expr_terms(tail(ts), amap, pos, cons(xan_t21c_pos_term_expr((0 - c), ae), neg))
        }
    }
}

/// Fold a non-empty list of Alien terms into binary + expressions.
// local
fn xan_t21c_fold_plus(xs: Val) -> Val {
    if xs.is_none() {
        0
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        vec![sym("+"), head(xs), xan_t21c_fold_plus(tail(xs))]
    }
}

/// Instantiate a canonical linear length expression over the parameter anchor map as an Alien term.
// local
fn xan_t21c_subst_lin(lin: Val, amap: Val) -> Val {
    let c0 = head(lin);
    let sp = xan_t21c_split_expr_terms(tail(lin), amap, None, None);
    let pos0 = head(sp);
    let neg0 = tail(sp);
    let pos = (if (c0 > 0) { cons(c0, pos0) } else { pos0 });
    let neg = (if (c0 < 0) { cons((0 - c0), neg0) } else { neg0 });
    if (pos.is_none() && neg.is_none()) {
        0
    } else if neg.is_none() {
        xan_t21c_fold_plus(pos)
    } else if pos.is_none() {
        vec![sym("-"), 0, xan_t21c_fold_plus(neg)]
    } else {
        vec![sym("-"), xan_t21c_fold_plus(pos), xan_t21c_fold_plus(neg)]
    }
}

/// Parse every parameter's length slot into entries (vec pname fam op lin is-compound).
// local
fn xan_t21c_collect_param_lens(names: Val, types: Val, tp_set: Val, acc: Val) -> Val {
    if (names.is_none() || types.is_none()) {
        cons(true, reverse(acc))
    } else {
        let ty = head(types);
        let ix = xan_t12_tylen_index(ty);
        if ix.is_none() {
            xan_t21c_collect_param_lens(tail(names), tail(types), tp_set, acc)
        } else {
            xan_let_ok(
                (lin(xan_t21c_parse_lin(ix, tp_set)))(),
                {
                    let fam = xan_unbang_type_str(head(ty));
                    let op = xan_t12_tylen_op(ty);
                    xan_t21c_collect_param_lens(tail(names), tail(types), tp_set, cons(vec![head(names), fam, op, lin, xan_t21c_lin_shape_p(ix)], acc))
                }
            )
        }
    }
}

/// Count how many parameter length entries mention variable v.
// local
fn xan_t21c_count_var_params(pents: Val, v: Val, n: Val) -> Val {
    if pents.is_none() {
        n
    } else {
        let has_v = (!((assoc(v, tail(al_at(head(pents), 3)))).is_none()));
        xan_t21c_count_var_params(tail(pents), v, (if al_truthy(&(has_v)) { al_wrap((n + 1)) } else { n }))
    }
}

/// Find leftmost atomic parameter (c0=0, terms=((v . 1))) for v, preferring modelled families.
// local
fn xan_t21c_find_atomic_anchor(pents: Val, v: Val, want_modelled: Val) -> Val {
    if pents.is_none() {
        None
    } else {
        let e = head(pents);
        let op = al_at(e, 2);
        let lin = al_at(e, 3);
        let ts = tail(lin);
        let is_atom = (
            (head(lin) == 0) &&
            (pairp(ts) && (tail(ts).is_none() && (al_eq(head(head(ts)), v) && (tail(head(ts)) == 1))))
        );
        if (al_truthy(&(is_atom)) && ((!al_truthy(&(want_modelled))) || (!op.is_none()))) {
            e
        } else {
            xan_t21c_find_atomic_anchor(tail(pents), v, want_modelled)
        }
    }
}

/// Find a unique self-anchor parameter for v: terms=((v . k)) with k >= 1 and v in no other param.
// local
fn xan_t21c_find_self_anchor(pents: Val, v: Val) -> Val {
    if (!(xan_t21c_count_var_params(pents, v, 0) == 1)) {
        None
    } else {
        xan_t21c_find_self_anchor_loop(pents, v)
    }
}

/// Scan parameter entries for the unique single-variable linear entry mentioning v.
// local
fn xan_t21c_find_self_anchor_loop(pents: Val, v: Val) -> Val {
    if pents.is_none() {
        None
    } else {
        let e = head(pents);
        let ts = tail(al_at(e, 3));
        if (pairp(ts) && tail(ts).is_none() && al_eq(head(head(ts)), v) && (tail(head(ts)) > 0)) {
            e
        } else {
            xan_t21c_find_self_anchor_loop(tail(pents), v)
        }
    }
}

/// Resolve the anchor for one length variable v, returning (cons t (cons anchor-entry extra-reqs)) or C10.
// local
fn xan_t21c_resolve_one_anchor(v: Val, pents: Val, ctx: Val) -> Val {
    let mod_at = xan_t21c_find_atomic_anchor(pents, v, true);
    if (!mod_at.is_none()) {
        cons(
            true,
            cons(vec![sym("atomic"), al_at(mod_at, 0), vec![al_at(mod_at, 2), al_at(mod_at, 0)]], None)
        )
    } else {
        let flt_at = xan_t21c_find_atomic_anchor(pents, v, None);
        if (!flt_at.is_none()) {
            cons(true, cons(vec![sym("float"), al_at(flt_at, 0), None], None))
        } else {
            let sa = xan_t21c_find_self_anchor(pents, v);
            if sa.is_none() {
                xan_t21c_c10(ctx, concat("length variable ", v.to_string(), " has no modelled anchor parameter"))
            } else {
                let pname = al_at(sa, 0);
                let op = al_at(sa, 2);
                let lin = al_at(sa, 3);
                let c0 = head(lin);
                let k = tail(head(tail(lin)));
                if (k > 1) {
                    xan_t21c_c10(ctx, concat("self-anchor for ", v.to_string(), " requires divisibility by ", k.to_string()))
                } else if op.is_none() {
                    xan_t21c_c10(ctx, concat("self-anchor for ", v.to_string(), " depends on an unmodelled float lane"))
                } else {
                    let lt = vec![op, pname];
                    let aexpr = (if (c0 == 0) { lt } else { (if (c0 > 0) { vec![sym("-"), lt, c0] } else { vec![sym("+"), lt, (0 - c0)] }) });
                    let req = (if (c0 > 0) { vec![vec![sym(">="), lt, c0]] } else { None });
                    cons(true, cons(vec![sym("self"), pname, aexpr], req))
                }
            }
        }
    }
}

/// Resolve anchors for all length variables in a signature, accumulating self-anchor non-negativity reqs.
// local
fn xan_t21c_build_anchors(lvs: Val, pents: Val, ctx: Val, amap: Val, reqs: Val) -> Val {
    if lvs.is_none() {
        cons(true, cons(amap, reverse(reqs)))
    } else {
        xan_let_ok(
            (r(xan_t21c_resolve_one_anchor(head(lvs), pents, ctx)))(),
            xan_t21c_build_anchors(tail(lvs), pents, ctx, map_put(amap, head(lvs), head(r)), xan_rev_append(tail(r), reqs))
        )
    }
}

/// Verify no variable in a canonical term list relies on an unmodelled float-lane anchor.
// local
fn xan_t21c_check_no_float_anchor(ts: Val, amap: Val, ctx: Val) -> Val {
    if ts.is_none() {
        cons(true, None)
    } else {
        let v = head(head(ts));
        let a = amap.get(v);
        if (a.is_none() || al_eq(al_at(a, 0), sym("float"))) {
            xan_t21c_c10(ctx, concat("length variable ", v.to_string(), " depends on an unmodelled float-lane anchor"))
        } else {
            xan_t21c_check_no_float_anchor(tail(ts), amap, ctx)
        }
    }
}

/// True when parameter entry e is already used as the atomic or self anchor for its sole variable.
// local
fn xan_t21c_is_anchor_param_p(e: Val, amap: Val) -> Val {
    let ts = tail(al_at(e, 3));
    let v = (if (pairp(ts) && tail(ts).is_none()) { head(head(ts)) } else { None });
    let a = (if v.is_none() { None } else { amap.get(v) });
    ((!a.is_none()) && al_eq(al_at(a, 1), al_at(e, 0)))
}

/// Emit implicit linear entry preconditions for every parameter length entry, failing closed on float lanes.
// local
fn xan_t21c_emit_param_facts(pents: Val, amap: Val, ctx: Val, acc: Val) -> Val {
    if pents.is_none() {
        cons(true, reverse(acc))
    } else {
        let e = head(pents);
        let pname = al_at(e, 0);
        let fam = al_at(e, 1);
        let op = al_at(e, 2);
        let lin = al_at(e, 3);
        let is_cmp = al_at(e, 4);
        if op.is_none() {
            if al_truthy(&(is_cmp)) {
                xan_t21c_c10(ctx, concat("compound length on unmodelled float lane ", fam))
            } else {
                xan_t21c_emit_param_facts(tail(pents), amap, ctx, acc)
            }
        } else if (tail(lin).is_none() && (!al_truthy(&(is_cmp)))) {
            xan_t21c_emit_param_facts(tail(pents), amap, ctx, acc)
        } else {
            xan_let_ok(
                (_f(xan_t21c_check_no_float_anchor(tail(lin), amap, ctx)))(),
                {
                    let expr = xan_t21c_subst_lin(lin, amap);
                    let acc1 = if al_truthy(&(xan_t21c_is_anchor_param_p(e, amap))) {
                        acc
                    } else {
                        cons(vec![sym("="), vec![op, pname], expr], acc)
                    };
                    let acc2 = if (al_truthy(&(xan_t21c_nonneg_syn_p(lin))) || al_truthy(&(xan_t21c_is_anchor_param_p(e, amap)))) {
                        acc1
                    } else {
                        cons(vec![sym(">="), expr, 0], acc1)
                    };
                    xan_t21c_emit_param_facts(tail(pents), amap, ctx, acc2)
                }
            )
        }
    }
}

/// Emit implicit return length obligation and any return-only L >= 0 entry guard.
// local
fn xan_t21c_emit_ret_facts(ret_ty: Val, tp_set: Val, amap: Val, ctx: Val) -> Val {
    let ix = xan_t12_tylen_index(ret_ty);
    if ix.is_none() {
        cons(true, cons(None, None))
    } else {
        xan_let_ok(
            (lin(xan_t21c_parse_lin(ix, tp_set)))(),
            {
                let fam = xan_unbang_type_str(head(ret_ty));
                let op = xan_t12_tylen_op(ret_ty);
                let is_cmp = xan_t21c_lin_shape_p(ix);
                if op.is_none() {
                    xan_t21c_c10(ctx, concat("return length on unmodelled float lane ", fam))
                } else if (tail(lin).is_none() && (!al_truthy(&(is_cmp)))) {
                    cons(true, cons(None, None))
                } else {
                    xan_let_ok(
                        (_f(xan_t21c_check_no_float_anchor(tail(lin), amap, ctx)))(),
                        {
                            let expr = xan_t21c_subst_lin(lin, amap);
                            let req = (if al_truthy(&(xan_t21c_nonneg_syn_p(lin))) { None } else { vec![vec![sym(">="), expr, 0]] });
                            let ens = vec![vec![sym("="), vec![op, sym("result")], expr]];
                            cons(true, cons(req, ens))
                        }
                    )
                }
            }
        )
    }
}

/// Whole-signature Pillar C length-fact builder called when a signature has any compound length.
pub fn xan_t21c_vlen_sig_facts(names: Val, types: Val, ret_ty: Val, tps: Val, tp_set: Val, ctx: Val) -> Val {
    let all_tys = (if ret_ty.is_none() { types } else { append(types, vec![ret_ty]) });
    let bad = (if tps.is_none() { None } else { xan_t12_vlen_tvar_conflict(all_tys, tps, tp_set) });
    if (!bad.is_none()) {
        cons(
            None,
            concat("Type parameter '", bad.to_string(), "' of ", ctx, " is used as both a vector length index and an element type")
        )
    } else {
        xan_let_ok(
            (pents(xan_t21c_collect_param_lens(names, types, tp_set, None)))(),
            {
                let lvs = xan_t12_len_tvars(all_tys, tp_set, None);
                xan_let_ok(
                    (ar(xan_t21c_build_anchors(lvs, pents, ctx, HashMap::new(), None)))(
                        preqs(xan_t21c_emit_param_facts(pents, head(ar), ctx, None)),
                        rres(xan_t21c_emit_ret_facts(ret_ty, tp_set, head(ar), ctx))
                    ),
                    cons(true, cons(xan_append_fast(tail(ar), xan_append_fast(preqs, head(rres))), tail(rres)))
                )
            }
        )
    }
}

/// True when op is one of the six Wave-T21 Pillar C vector builtins.
pub fn xan_t21c_vecx_op_p(op: Val) -> Val {
    (
        al_eq(op, sym("vec-append")) ||
        (
            al_eq(op, sym("vec-push")) ||
            (
                al_eq(op, sym("vec-sub")) ||
                (al_eq(op, sym("vec-take")) || (al_eq(op, sym("vec-drop")) || al_eq(op, sym("vec-tail"))))
            )
        )
    )
}

/// Classify a symbolic vector kind into (vec fam cap res-k elem-k ref-k st1) or an error/C10 pair.
/// Unparameterized `'vec` may promote to `(vec T)` when `check-empty` proves `len(vid) == 0`, or when the caller proves
/// the sliced result length is 0 (so zero unchecked elements can enter `(vec T)`).
// local
fn xan_t21c_vec_fam(vid: Val, k: Val, st: Val, exp_k: Val, op: Val, check_empty: Val) -> Val {
    if al_eq(k, sym("i64vec")) {
        cons(true, vec![sym("i64vec"), xan_i64vec_cap(), sym("i64vec"), sym("int"), None, st])
    } else if al_eq(k, sym("i32vec")) {
        cons(true, vec![sym("i32vec"), xan_i32vec_cap(), sym("i32vec"), sym("int"), None, st])
    } else if al_eq(k, sym("u8vec")) {
        cons(true, vec![sym("u8vec"), xan_u8vec_cap(), sym("u8vec"), sym("int"), None, st])
    } else if al_eq(k, sym("f32vec")) {
        cons(true, vec![sym("f32vec"), xan_f32vec_cap(), sym("f32vec"), sym("float"), None, st])
    } else if al_eq(k, sym("f64vec")) {
        xan_t21c_c10(op.to_string(), "f64-vec is an unmodelled float lane")
    } else if (pairp(k) && al_eq(head(k), sym("vec"))) {
        cons(true, vec![sym("vec"), 33554432, k, tail(k), xan_t18_ref_container_elem_ref(k), st])
    } else if (al_truthy(&(xan_tuple_kind_p(k))) &&
        pairp(tail(k)) &&
        al_truthy(&(xan_all_kinds_equal_p(tail(k))))) {
        let ek = head(tail(k));
        cons(true, vec![sym("vec"), 33554432, cons(sym("vec"), ek), ek, None, st])
    } else if (al_eq(k, sym("vec")) && pairp(exp_k) && al_eq(head(exp_k), sym("vec"))) {
        if al_truthy(&(check_empty)) {
            let lr = xan_st_vlen(st, vid);
            let pr = xan_vc_prove_le(
                tail(lr),
                xan_lin_var(head(lr)),
                concat(op.to_string(), " requires empty vec to promote unparameterized vec")
            );
            if al_truthy(&(head(pr))) {
                cons(
                    true,
                    vec![sym("vec"), 33554432, exp_k, tail(exp_k), xan_t18_ref_container_elem_ref(exp_k), tail(pr)]
                )
            } else {
                cons(
                    None,
                    concat(op.to_string(), " cannot promote non-empty unparameterized vec to ", exp_k.to_string())
                )
            }
        } else {
            cons(
                true,
                vec![sym("vec"), 33554432, exp_k, tail(exp_k), xan_t18_ref_container_elem_ref(exp_k), st]
            )
        }
    } else {
        cons(None, concat(op.to_string(), " requires a modelled vector family, got ", k.to_string()))
    }
}

/// Prove that a slice of an unparameterized `'vec` has result length 0 before promoting it to `(vec T)`.
// local
fn xan_t21c_check_unparam_empty_res(op: Val, vk: Val, exp_k: Val, st: Val, res_len_lin: Val) -> Val {
    if al_eq(vk, sym("vec")) {
        let pr = xan_vc_prove_le(
            st,
            res_len_lin,
            concat(op.to_string(), " requires empty result to promote unparameterized vec")
        );
        if al_truthy(&(head(pr))) {
            pr
        } else {
            cons(
                None,
                concat(op.to_string(), " cannot promote non-empty unparameterized vec to ", exp_k.to_string())
            )
        }
    } else {
        cons(true, st)
    }
}

/// Intern the vector length of vid, pinning fixed tuple lengths when needed.
// local
fn xan_t21c_vlen_of(st: Val, vid: Val, k: Val) -> Val {
    xan_st_vlen(
        (if al_truthy(&(xan_tuple_kind_p(k))) { xan_st_assume_tuple_len(st, vid, k) } else { st }),
        vid
    )
}

/// Evaluate (vec-append a b) on one branch: check family/element match and sum <= max-len, then add length law.
// local
fn xan_t21c_append_one(a_id: Val, b_id: Val, ka: Val, kb: Val, st: Val, exp_k: Val) -> Val {
    xan_let_ok(
        (fa(xan_t21c_vec_fam(a_id, ka, st, exp_k, sym("vec-append"), true)))(fb(xan_t21c_vec_fam(b_id, kb, al_at(fa, 5), exp_k, sym("vec-append"), true))),
        (if (!(al_eq(al_at(fa, 0), al_at(fb, 0)))) { cons(
            None,
            concat("vec-append family mismatch: ", (al_at(fa, 0)).to_string(), " vs ", (al_at(fb, 0)).to_string())
        ) } else { (if (al_eq(al_at(fa, 0), sym("vec")) && (!(al_at(fa, 2) == al_at(fb, 2)))) { cons(
            None,
            concat("vec-append element type mismatch: ", (al_at(fa, 3)).to_string(), " vs ", (al_at(fb, 3)).to_string())
        ) } else { {
            let cap = al_at(fa, 1);
            let rk = al_at(fa, 2);
            let la = xan_t21c_vlen_of(al_at(fb, 5), a_id, ka);
            let lb = xan_t21c_vlen_of(tail(la), b_id, kb);
            let sum_le = xan_lin_add(xan_lin_add(xan_lin_var(head(la)), xan_lin_var(head(lb))), xan_lin_const((0 - cap)));
            xan_let_ok(
                (r1(
                    xan_vc_prove_le(
                        tail(lb),
                        sum_le,
                        concat("vec-append result length <= max-len (", cap.to_string(), ")")
                    )
                ))(),
                {
                    let ar = xan_st_app(
                        r1,
                        concat("vapp:", (al_at(fa, 0)).to_string()),
                        cons(sym("vapp"), al_at(fa, 0)),
                        vec![a_id, b_id],
                        rk
                    );
                    let nid = head(ar);
                    let nlr = xan_st_vlen(tail(ar), nid);
                    let s2 = xan_st_add_eq_int(
                        tail(nlr),
                        xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_add(xan_lin_var(head(la)), xan_lin_var(head(lb))))
                    );
                    cons(true, vec![nid, rk, s2])
                }
            )
        } }) })
    )
}

/// True when a symbolic kind is an exact or fixnum integer ('int or 'exint).
// local
fn xan_t21c_int_k_p(k: Val) -> Val {
    (al_eq(k, sym("int")) || al_eq(k, sym("exint")))
}

/// Prove element conversion / range obligation for (vec-push v x) across all modelled families.
// local
fn xan_t21c_push_elem_vc(st: Val, fam: Val, ek: Val, ref_k: Val, x_id: Val, xk: Val, genv: Val) -> Val {
    if al_eq(fam, sym("i64vec")) {
        if (!al_truthy(&(xan_t21c_int_k_p(xk)))) {
            cons(None, concat("vec-push i64-vec element must be int, got ", xk.to_string()))
        } else {
            xan_vc_prove_range(st, x_id, xan_i64_raw_min(), xan_i64_raw_max(), "vec-push i64-vec element i64")
        }
    } else if al_eq(fam, sym("i32vec")) {
        if (!al_truthy(&(xan_t21c_int_k_p(xk)))) {
            cons(None, concat("vec-push i32-vec element must be int, got ", xk.to_string()))
        } else {
            xan_vc_prove_range(st, x_id, xan_i32_min(), xan_i32_max(), "vec-push i32-vec element i32")
        }
    } else if al_eq(fam, sym("u8vec")) {
        if (!al_truthy(&(xan_t21c_int_k_p(xk)))) {
            cons(None, concat("vec-push u8-vec element must be int, got ", xk.to_string()))
        } else {
            xan_vc_prove_range(st, x_id, 0, 255, "vec-push u8-vec element u8")
        }
    } else if al_eq(fam, sym("f32vec")) {
        if (al_eq(xk, sym("float")) || al_truthy(&(xan_t21c_int_k_p(xk)))) {
            cons(true, st)
        } else {
            cons(None, concat("vec-push f32-vec element must be float or int, got ", xk.to_string()))
        }
    } else if (!ref_k.is_none()) {
        xan_t18_prove_elem_ref(ref_k, x_id, xk, st, genv, "vec-push element")
    } else if (!(al_truthy(&(xan_kind_guard_compat_p(xk, ek, true))))) {
        cons(
            None,
            concat("vec-push element type mismatch: expected ", ek.to_string(), ", got ", xk.to_string())
        )
    } else if (al_truthy(&(xan_t21c_int_k_p(xk))) &&
        (al_eq(ek, sym("int")) || al_truthy(&(xan_kind_opt_or_union_has_int_p(ek))))) {
        xan_vc_prove_range(st, x_id, xan_fx_min(), xan_fx_max(), "vec-push i64 fix61")
    } else {
        cons(true, st)
    }
}

/// Evaluate (vec-push v x) on one branch: prove len(v)+1 <= max-len and element range before len = len(v)+1.
// local
fn xan_t21c_push_one(v_id: Val, x_id: Val, vk: Val, xk: Val, st: Val, exp_k: Val, genv: Val) -> Val {
    xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, sym("vec-push"), true)))(),
        {
            let fam = al_at(fv, 0);
            let cap = al_at(fv, 1);
            let rk = al_at(fv, 2);
            let ek = al_at(fv, 3);
            let ref_k = al_at(fv, 4);
            let lv = xan_t21c_vlen_of(al_at(fv, 5), v_id, vk);
            let sz_le = xan_lin_add(xan_lin_var(head(lv)), xan_lin_const((1 - cap)));
            xan_let_ok(
                (r1(
                    xan_vc_prove_le(
                        tail(lv),
                        sz_le,
                        concat("vec-push result length <= max-len (", cap.to_string(), ")")
                    )
                ))(r2(xan_t21c_push_elem_vc(r1, fam, ek, ref_k, x_id, xk, genv))),
                {
                    let r2b = (if al_eq(fam, sym("vec")) { xan_t18_mark_utd_elem(r2, x_id, xk) } else { r2 });
                    let ar = xan_st_app(r2b, concat("vpush:", fam.to_string()), cons(sym("vpush"), fam), vec![v_id, x_id], rk);
                    let nid = head(ar);
                    let nlr = xan_st_vlen(tail(ar), nid);
                    let s3 = xan_st_add_eq_int(
                        tail(nlr),
                        xan_lin_sub(xan_lin_var(head(nlr)), xan_lin_add(xan_lin_var(head(lv)), xan_lin_const(1)))
                    );
                    cons(true, vec![nid, rk, s3])
                }
            )
        }
    )
}

/// Evaluate (vec-sub v lo hi) on one branch: prove 0 <= lo <= hi <= len(v) before len = hi - lo.
// local
fn xan_t21c_sub_one(v_id: Val, lo_id: Val, hi_id: Val, vk: Val, lok: Val, hik: Val, st: Val, exp_k: Val) -> Val {
    xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, sym("vec-sub"), None)))(),
        if (!(al_truthy(&(xan_t21c_int_k_p(lok))) && al_truthy(&(xan_t21c_int_k_p(hik))))) {
            cons(None, concat("vec-sub requires int bounds, got ", lok.to_string(), " and ", hik.to_string()))
        } else {
            {
                let fam = al_at(fv, 0);
                let rk = al_at(fv, 2);
                let lv = xan_t21c_vlen_of(al_at(fv, 5), v_id, vk);
                let lid = head(lv);
                let res_len = xan_lin_diff(hi_id, lo_id);
                xan_let_ok(
                    (r1(xan_vc_prove_le(tail(lv), xan_lin_var_c(lo_id, -1), "vec-sub lo >= 0")))(
                        r2(xan_vc_prove_le(r1, xan_lin_diff(lo_id, hi_id), "vec-sub lo <= hi")),
                        r3(xan_vc_prove_le(r2, xan_lin_diff(hi_id, lid), "vec-sub hi <= len")),
                        r4(xan_t21c_check_unparam_empty_res(sym("vec-sub"), vk, exp_k, r3, res_len))
                    ),
                    {
                        let ar = xan_st_app(
                            r4,
                            concat("vsub:", fam.to_string()),
                            cons(sym("vsub"), fam),
                            vec![v_id, lo_id, hi_id],
                            rk
                        );
                        let nid = head(ar);
                        let nlr = xan_st_vlen(tail(ar), nid);
                        let s4 = xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), res_len));
                        cons(true, vec![nid, rk, s4])
                    }
                )
            }
        }
    )
}

/// Evaluate (vec-take v k) or (vec-drop v k) on one branch: prove 0 <= k <= len(v) before length law.
// local
fn xan_t21c_takedrop_one(op: Val, v_id: Val, k_id: Val, vk: Val, kk: Val, st: Val, exp_k: Val) -> Val {
    xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, op, None)))(),
        if (!al_truthy(&(xan_t21c_int_k_p(kk)))) {
            cons(None, concat(op.to_string(), " requires int count, got ", kk.to_string()))
        } else {
            {
                let fam = al_at(fv, 0);
                let rk = al_at(fv, 2);
                let lv = xan_t21c_vlen_of(al_at(fv, 5), v_id, vk);
                let lid = head(lv);
                let len_rhs = (if al_eq(op, sym("vec-take")) { xan_lin_var(k_id) } else { xan_lin_diff(lid, k_id) });
                xan_let_ok(
                    (r1(xan_vc_prove_le(tail(lv), xan_lin_var_c(k_id, -1), concat(op.to_string(), " k >= 0"))))(
                        r2(xan_vc_prove_le(r1, xan_lin_diff(k_id, lid), concat(op.to_string(), " k <= len"))),
                        r3(xan_t21c_check_unparam_empty_res(op, vk, exp_k, r2, len_rhs))
                    ),
                    {
                        let ar = xan_st_app(r3, concat(op.to_string(), ":", fam.to_string()), cons(op, fam), vec![v_id, k_id], rk);
                        let nid = head(ar);
                        let nlr = xan_st_vlen(tail(ar), nid);
                        let s3 = xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), len_rhs));
                        cons(true, vec![nid, rk, s3])
                    }
                )
            }
        }
    )
}

/// Evaluate (vec-tail v) on one branch: prove 1 <= len(v) before len = len(v) - 1.
// local
fn xan_t21c_tail_one(v_id: Val, vk: Val, st: Val, exp_k: Val) -> Val {
    xan_let_ok(
        (fv(xan_t21c_vec_fam(v_id, vk, st, exp_k, sym("vec-tail"), None)))(),
        {
            let fam = al_at(fv, 0);
            let rk = al_at(fv, 2);
            let lv = xan_t21c_vlen_of(al_at(fv, 5), v_id, vk);
            let lid = head(lv);
            let res_len = xan_lin_add(xan_lin_var(lid), xan_lin_const(-1));
            xan_let_ok(
                (r1(
                    xan_vc_prove_le(
                        tail(lv),
                        xan_lin_add(xan_lin_var_c(lid, -1), xan_lin_const(1)),
                        "vec-tail len >= 1"
                    )
                ))(r2(xan_t21c_check_unparam_empty_res(sym("vec-tail"), vk, exp_k, r1, res_len))),
                {
                    let ar = xan_st_app(r2, concat("vtail:", fam.to_string()), cons(sym("vtail"), fam), vec![v_id], rk);
                    let nid = head(ar);
                    let nlr = xan_st_vlen(tail(ar), nid);
                    let s2 = xan_st_add_eq_int(tail(nlr), xan_lin_sub(xan_lin_var(head(nlr)), res_len));
                    cons(true, vec![nid, rk, s2])
                }
            )
        }
    )
}

/// Evaluate one Pillar C vector builtin across all argument branches.
// local
fn xan_t21c_eval_brs(op: Val, brs: Val, exp_k: Val, genv: Val, acc: Val) -> Val {
    if brs.is_none() {
        cons(true, reverse(acc))
    } else {
        let b = head(brs);
        let ids = al_at(b, 0);
        let ks = al_at(b, 1);
        let st = al_at(b, 2);
        let res = (if al_eq(op, sym("vec-append")) { xan_t21c_append_one(nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, exp_k) } else { (if al_eq(op, sym("vec-push")) { xan_t21c_push_one(nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, exp_k, genv) } else { (if al_eq(op, sym("vec-sub")) { xan_t21c_sub_one(nth(0, ids), nth(1, ids), nth(2, ids), nth(0, ks), nth(1, ks), nth(2, ks), st, exp_k) } else { (if (al_eq(op, sym("vec-take")) || al_eq(op, sym("vec-drop"))) { xan_t21c_takedrop_one(op, nth(0, ids), nth(1, ids), nth(0, ks), nth(1, ks), st, exp_k) } else { xan_t21c_tail_one(nth(0, ids), nth(0, ks), st, exp_k) }) }) }) });
        if head(res).is_none() {
            res
        } else {
            xan_t21c_eval_brs(op, tail(brs), exp_k, genv, cons(tail(res), acc))
        }
    }
}

/// Entry point invoked from xan-vc-eval-app-b for vec-append, vec-push, vec-sub, vec-take, vec-drop, vec-tail.
pub fn xan_t21c_eval_vecx(hd: Val, args: Val, alen: Val, env: Val, st: Val, genv: Val, exp_k: Val) -> Val {
    let vec_exp = (if (pairp(exp_k) && al_eq(head(exp_k), sym("vec"))) { exp_k } else { None });
    if al_eq(hd, sym("vec-append")) {
        if (!(alen == 2)) {
            cons(None, "vec-append requires 2 args")
        } else {
            xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, vec![vec_exp, vec_exp], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
        }
    } else if al_eq(hd, sym("vec-push")) {
        if (!(alen == 2)) {
            cons(None, "vec-push requires 2 args")
        } else {
            let ref_k = (if vec_exp.is_none() { None } else { xan_t18_ref_container_elem_ref(vec_exp) });
            let elem_exp = (if (!ref_k.is_none()) { xan_t12_ref_k_base(ref_k) } else { (if (!vec_exp.is_none()) { tail(vec_exp) } else { None }) });
            xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, vec![vec_exp, elem_exp], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
        }
    } else if al_eq(hd, sym("vec-sub")) {
        if (!(alen == 3)) {
            cons(None, "vec-sub requires 3 args")
        } else {
            xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, vec![vec_exp, sym("int"), sym("int")], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
        }
    } else if (al_eq(hd, sym("vec-take")) || al_eq(hd, sym("vec-drop"))) {
        if (!(alen == 2)) {
            cons(None, concat(hd.to_string(), " requires 2 args"))
        } else {
            xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, vec![vec_exp, sym("int")], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
        }
    } else if al_eq(hd, sym("vec-tail")) {
        if (!(alen == 1)) {
            cons(None, "vec-tail requires 1 arg")
        } else {
            xan_let_ok(
                (ar(xan_vc_eval_args_typed(args, vec![vec_exp], env, st, genv)))(),
                xan_t21c_eval_brs(hd, ar, exp_k, genv, None)
            )
        }
    } else {
        cons(None, concat("Unsupported vector op: ", hd.to_string()))
    }
}

