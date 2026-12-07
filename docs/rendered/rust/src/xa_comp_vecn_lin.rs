// [Alien pure view (rust) | 81 fns, 0 structs | 0 effectful]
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

/// Identifies the compound slot; atomic counts and type parameter terms are unchanged.
pub fn xa_vlin_p(x: Val) -> Val {
    (pairp(x) && (head(x) == "lin"))
}

/// Gives every variable an identity independent of its diagnostic spelling.
pub fn xa_vlin_key(v: Val) -> Val {
    if al_truthy(&(xa_vecn_len_var_p(v))) {
        let k = xa_gtyp_uv_key(nth(1, v));
        concat((if numberp(k) { "un:" } else { "us:" }), k.to_string())
    } else if al_truthy(&(xa_vecn_len_rigid_p(v))) {
        concat("r:", xa_std_format_sexp(nth(1, v)))
    } else {
        concat("s:", v)
    }
}

/// Expands a valid slot into its constant and coefficient list for bounded arithmetic.
pub fn xa_vlin_parts(x: Val) -> Val {
    if al_truthy(&(xa_vlin_p(x))) {
        tail(x)
    } else if al_truthy(&(xa_vecn_int_lit_p(x))) {
        vec![x, None]
    } else if (stringp(x) || al_truthy(&(xa_vecn_len_var_p(x))) || al_truthy(&(xa_vecn_len_rigid_p(x)))) {
        vec![0, vec![cons(x, 1)]]
    } else {
        None
    }
}

/// Checks signed bounds without negating an arbitrary input first.
pub fn xa_vlin_in_bound_p(x: Val, lim: Val) -> Val {
    (if al_truthy(&(xa_vecn_int_lit_p(x))) { ((x >= (0 - lim)) && (x <= lim)) } else { None })
}

/// Adds signed coefficients by identity and drops zero terms immediately; `vk` is `v`'s identity key, computed once
/// per insertion by the caller rather than on every step of the sorted walk.
pub fn xa_vlin_insert(v: Val, vk: Val, c: Val, ts: Val, acc: Val) -> Val {
    if (c == 0) {
        cons(true, xa_append_fast(reverse(acc), ts))
    } else if ts.is_none() {
        cons(true, reverse(cons(cons(v, c), acc)))
    } else {
        let e = head(ts);
        let ek = xa_vlin_key(head(e));
        if al_truthy(&(xa_rec_str_lt(vk, ek))) {
            cons(true, xa_append_fast(reverse(cons(cons(v, c), acc)), ts))
        } else if al_truthy(&(xa_rec_str_lt(ek, vk))) {
            xa_vlin_insert(v, vk, c, tail(ts), cons(e, acc))
        } else {
            let n = (c + tail(e));
            if (xa_vlin_in_bound_p(n, 1073741824)).is_none() {
                None
            } else if (n == 0) {
                cons(true, xa_append_fast(reverse(acc), tail(ts)))
            } else {
                cons(true, xa_append_fast(reverse(cons(cons(v, n), acc)), tail(ts)))
            }
        }
    }
}

/// Merges a bounded list of terms; a tagged result distinguishes cancellation from overflow.
pub fn xa_vlin_insert_all(xs: Val, ts: Val) -> Val {
    if xs.is_none() {
        cons(true, ts)
    } else {
        let v = head(head(xs));
        let c = tail(head(xs));
        let r = if al_truthy(&(xa_vlin_in_bound_p(c, 1073741824))) {
            xa_vlin_insert(v, xa_vlin_key(v), c, ts, None)
        } else {
            None
        };
        if r.is_none() {
            None
        } else {
            xa_vlin_insert_all(tail(xs), tail(r))
        }
    }
}

/// Checks the canonical coefficient budget after cancellations have been folded.
pub fn xa_vlin_coeffs_in_bound_p(ts: Val, lim: Val) -> Val {
    if ts.is_none() {
        true
    } else if al_truthy(&(xa_vlin_in_bound_p(tail(head(ts)), lim))) {
        xa_vlin_coeffs_in_bound_p(tail(ts), lim)
    } else {
        None
    }
}

/// Collapses a canonical coefficient list to an atomic slot whenever possible.
pub fn xa_vlin_collapse(c: Val, ts: Val) -> Val {
    if ts.is_none() {
        c
    } else if ((c == 0) && tail(ts).is_none() && (tail(head(ts)) == 1)) {
        head(head(ts))
    } else {
        vec!["lin", c, ts]
    }
}

/// Canonicalizes a sum, widening rather than returning an over-budget inferred slot.
pub fn xa_vlin_pack(c: Val, terms: Val) -> Val {
    if (al_truthy(&(xa_vlin_in_bound_p(c, 1048576))) && (xa_list_len(terms) <= 16)) {
        let r = xa_vlin_insert_all(terms, None);
        if (al_truthy(&(r)) && al_truthy(&(xa_vlin_coeffs_in_bound_p(tail(r), 1048576)))) {
            xa_vlin_collapse(c, tail(r))
        } else {
            None
        }
    } else {
        None
    }
}

/// Scales already bounded work terms; no unchecked wide multiplication can reach the compiler.
pub fn xa_vlin_scale_terms(ts: Val, k: Val, acc: Val) -> Val {
    if ts.is_none() {
        cons(true, reverse(acc))
    } else {
        let n = (k * tail(head(ts)));
        if al_truthy(&(xa_vlin_in_bound_p(n, 1073741824))) {
            xa_vlin_scale_terms(tail(ts), k, (if (n == 0) { acc } else { cons(cons(head(head(ts)), n), acc) }))
        } else {
            None
        }
    }
}

/// Combines work forms before imposing the final canonical scale limit.
pub fn xa_vlin_work_add(a: Val, b: Val) -> Val {
    if (al_truthy(&(a)) && al_truthy(&(b))) {
        let c = (head(a) + head(b));
        let r = xa_vlin_insert_all(nth(1, b), nth(1, a));
        if (al_truthy(&(r)) &&
            al_truthy(&(xa_vlin_in_bound_p(c, 1073741824))) &&
            (xa_list_len(tail(r)) <= 16)) {
            vec![c, tail(r)]
        } else {
            None
        }
    } else {
        None
    }
}

/// Scales a work form within the intermediate limit, not the final declaration limit.
pub fn xa_vlin_work_scale(a: Val, k: Val) -> Val {
    if (al_truthy(&(a)) && al_truthy(&(xa_vlin_in_bound_p(k, 1073741824)))) {
        let c = (head(a) * k);
        let r = xa_vlin_scale_terms(nth(1, a), k, None);
        if (al_truthy(&(r)) && al_truthy(&(xa_vlin_in_bound_p(c, 1073741824)))) {
            vec![c, tail(r)]
        } else {
            None
        }
    } else {
        None
    }
}

/// Reifies a work result only when it is small enough to remain a static slot.
pub fn xa_vlin_work_slot(w: Val) -> Val {
    if (al_truthy(&(w)) &&
        al_truthy(&(xa_vlin_in_bound_p(head(w), 1048576))) &&
        al_truthy(&(xa_vlin_coeffs_in_bound_p(nth(1, w), 1048576)))) {
        xa_vlin_collapse(head(w), nth(1, w))
    } else {
        None
    }
}

/// Computes a bounded affine sum for length inference.
pub fn xa_vlin_add(a: Val, b: Val) -> Val {
    xa_vlin_work_slot(xa_vlin_work_add(xa_vlin_parts(a), xa_vlin_parts(b)))
}

/// Computes a bounded affine difference for inference and entailment.
pub fn xa_vlin_sub(a: Val, b: Val) -> Val {
    xa_vlin_work_slot(xa_vlin_work_add(xa_vlin_parts(a), xa_vlin_work_scale(xa_vlin_parts(b), -1)))
}

/// Computes a bounded affine multiple for length inference.
pub fn xa_vlin_scale(a: Val, k: Val) -> Val {
    xa_vlin_work_slot(xa_vlin_work_scale(xa_vlin_parts(a), k))
}

/// C7 keeps budget failures identical across the parser and canonicalizer.
pub fn xa_vlin_budget_error(expr: Val) -> Val {
    panic!("{}", concat("Type error: length ", concat(xa_std_format_sexp(expr), " exceeds the length budget")));
}

/// Names a negative literal or folded constant in a C1 diagnostic.
pub fn xa_vlin_negative_error(n: Val) -> Val {
    panic!("{}", concat("Type error: length ", concat(n.to_string(), " is negative")));
}

/// Scans operand nodes and source variable names, even variables that later cancel.
pub fn xa_vlin_scan(pending: Val, count: Val, names: Val, expr: Val, signed: Val) -> Val {
    if pending.is_none() {
        let ks = xa_avl_keys_stk(vec![names], None);
        if (xa_list_len(ks) > 8) {
            xa_vlin_budget_error(expr)
        } else {
            ks
        }
    } else if ((count >= 32) || (tail(head(pending)) > 8)) {
        xa_vlin_budget_error(expr)
    } else {
        let node = head(head(pending));
        let depth = tail(head(pending));
        let r = tail(pending);
        let nm = xa_vecn_len_sym_name(node);
        if (pairp(node) && al_truthy(&(xa_proper_list_p(node)))) {
            xa_vlin_scan(xa_vlin_push_nodes(tail(node), (depth + 1), r), (count + 1), names, expr, signed)
        } else if (al_truthy(&(xa_vecn_int_lit_p(node))) && (!al_truthy(&(signed))) && (node < 0)) {
            xa_vlin_negative_error(node)
        } else {
            xa_vlin_scan(r, (count + 1), (if al_truthy(&(nm)) { xa_avl_put(nm, true, names) } else { names }), expr, signed)
        }
    }
}

/// Adds the operands of one application to the bounded parser worklist.
pub fn xa_vlin_push_nodes(xs: Val, depth: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_vlin_push_nodes(tail(xs), depth, cons(cons(head(xs), depth), acc))
    }
}

/// Normalizes a subexpression while preserving the larger intermediate limit.
pub fn xa_vlin_parse_work(x: Val, expr: Val, signed: Val) -> Val {
    let nm = xa_vecn_len_sym_name(x);
    if al_truthy(&(xa_vlin_in_bound_p(x, 1048576))) {
        vec![x, None]
    } else if al_truthy(&(xa_vecn_int_lit_p(x))) {
        xa_vlin_budget_error(expr)
    } else if al_truthy(&(nm)) {
        vec![0, vec![cons(nm, 1)]]
    } else if (pairp(x) && al_truthy(&(xa_proper_list_p(x)))) {
        xa_vlin_parse_op(x, expr, signed)
    } else {
        panic!("{}", concat("Type error: ", concat(xa_std_format_sexp(x), " is not a length operator; lengths use +, - and * by an integer literal")));
    }
}

/// Reduces a variadic sum after syntactic arity has been checked.
pub fn xa_vlin_parse_sum(xs: Val, w: Val, expr: Val, signed: Val) -> Val {
    if (xs.is_none() || w.is_none()) {
        w
    } else {
        xa_vlin_parse_sum(tail(xs), xa_vlin_work_add(w, xa_vlin_parse_work(head(xs), expr, signed)), expr, signed)
    }
}

/// Enforces the only three operations permitted in a vector length expression.
pub fn xa_vlin_parse_op(x: Val, expr: Val, signed: Val) -> Val {
    let op = head(x).to_string();
    let xs = tail(x);
    let n = xa_list_len(xs);
    if (op == "+") {
        if ((n >= 2) && (n <= 8)) {
            xa_vlin_parse_sum(xs, vec![0, None], expr, signed)
        } else {
            xa_vlin_budget_error(expr)
        }
    } else if (op == "-") {
        if (n == 2) {
            xa_vlin_work_add(xa_vlin_parse_work(head(xs), expr, signed), xa_vlin_work_scale(xa_vlin_parse_work(nth(1, xs), expr, signed), -1))
        } else {
            xa_vlin_budget_error(expr)
        }
    } else if (op == "*") {
        if (!(n == 2)) {
            xa_vlin_budget_error(expr)
        } else if al_truthy(&(xa_vlin_in_bound_p(head(xs), 1048576))) {
            xa_vlin_work_scale(xa_vlin_parse_work(nth(1, xs), expr, signed), head(xs))
        } else if al_truthy(&(xa_vlin_in_bound_p(nth(1, xs), 1048576))) {
            xa_vlin_work_scale(xa_vlin_parse_work(head(xs), expr, signed), nth(1, xs))
        } else if (al_truthy(&(xa_vecn_int_lit_p(head(xs)))) || al_truthy(&(xa_vecn_int_lit_p(nth(1, xs))))) {
            xa_vlin_budget_error(expr)
        } else {
            panic!("{}", concat("Type error: nonlinear length ", concat(xa_std_format_sexp(x), ": a length may multiply a variable only by a non-negative integer literal")));
        }
    } else {
        panic!("{}", concat("Type error: ", concat(op, " is not a length operator; lengths use +, - and * by an integer literal")));
    }
}

/// Parses a declaration and retains its original variables for declaration and role checks.
pub fn xa_vlin_parse_data(expr: Val, signed: Val) -> Val {
    let names = xa_vlin_scan(vec![cons(expr, 1)], 0, None, expr, signed);
    let slot = xa_vlin_work_slot(xa_vlin_parse_work(expr, expr, signed));
    if slot.is_none() {
        xa_vlin_budget_error(expr)
    } else if ((!al_truthy(&(signed))) && numberp(slot) && (slot < 0)) {
        xa_vlin_negative_error(slot)
    } else {
        vec![slot, names]
    }
}

/// Normalizes a surface length with the declaration grammar and work budget.
pub fn xa_vlin_parse(expr: Val) -> Val {
    head(xa_vlin_parse_data(expr, None))
}

/// Prints the stable name of a term; flexible ids without a source name stay anonymous.
pub fn xa_vlin_name(v: Val) -> Val {
    if stringp(v) {
        v
    } else if (al_truthy(&(xa_vecn_len_rigid_p(v))) && stringp(nth(1, v))) {
        nth(1, v)
    } else {
        "_"
    }
}

/// Builds a sum of at most eight operands per node via right-associated chunks of seven.
pub fn xa_vlin_sum_tail(xs: Val, n: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (n == 0) {
        reverse(cons(xa_vlin_sum_tree(xs), acc))
    } else {
        xa_vlin_sum_tail(tail(xs), (n - 1), cons(head(xs), acc))
    }
}

/// Gives zero and singleton sums their atomic spelling.
pub fn xa_vlin_sum_tree(xs: Val) -> Val {
    if xs.is_none() {
        0
    } else if tail(xs).is_none() {
        head(xs)
    } else if (xa_list_len(xs) <= 8) {
        cons(sym("+"), xs)
    } else {
        cons(sym("+"), xa_vlin_sum_tail(xs, 7, None))
    }
}

/// Generates one of the signed, positive or negated-negative term lists.
pub fn xa_vlin_print_terms(ts: Val, sign: Val, acc: Val) -> Val {
    if ts.is_none() {
        reverse(acc)
    } else {
        let it = head(ts);
        let c = tail(it);
        let v = string_to_symbol(xa_vlin_name(head(it)));
        let k = (if (sign == -1) { (0 - c) } else { c });
        xa_vlin_print_terms(tail(ts), sign, if ((sign == 0) || (k > 0)) {
            cons((if (k == 1) { v } else { vec![sym("*"), k, v] }), acc)
        } else {
            acc
        })
    }
}

/// Separates negative terms so all surface literals and multipliers stay non-negative.
pub fn xa_vlin_user_tree(x: Val) -> Val {
    let w = xa_vlin_parts(x);
    let c = head(w);
    let ts = nth(1, w);
    let ps = xa_vlin_print_terms(ts, 1, (if (c > 0) { vec![c] } else { None }));
    let ns = xa_vlin_print_terms(ts, -1, (if (c < 0) { vec![(0 - c)] } else { None }));
    if ns.is_none() {
        xa_vlin_sum_tree(ps)
    } else {
        vec![sym("-"), xa_vlin_sum_tree(ps), xa_vlin_sum_tree(ns)]
    }
}

/// Produces parser-valid diagnostic and XIF text without exposing the descriptor format.
pub fn xa_vlin_fmt_user(x: Val) -> Val {
    xa_std_format_sexp(xa_vlin_user_tree(x))
}

/// Encodes a canonical slot using the uppercase prefix unreachable by lowercase names.
pub fn xa_vlin_desc_suffix(x: Val) -> Val {
    let c = nth(1, x);
    let ts = nth(2, x);
    let xs = xa_vlin_print_terms(ts, 0, (if (c == 0) { None } else { vec![c] }));
    concat("#L:", xa_std_format_sexp(xa_vlin_sum_tree(xs)))
}

/// Detects the compound encoding without confusing it with a bar-quoted length name.
pub fn xa_vlin_desc_suffix_p(s: Val) -> Val {
    if stringp(s) {
        (if (s.len() >= 3) { string_eq_at(s, 0, "#L:") } else { None })
    } else {
        None
    }
}

/// Reads only a compound descriptor's suffix, never source text supplied by a user.
pub fn xa_vlin_desc_parse(s: Val) -> Val {
    if al_truthy(&(xa_vlin_desc_suffix_p(s))) {
        head(xa_vlin_parse_data(head(xa_std_parse_lisp((&s[3..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))), true))
    } else {
        None
    }
}

/// Recognizes a sum whose constant and every coefficient are non-negative.
pub fn xa_vlin_work_nonneg_p(w: Val) -> Val {
    if al_truthy(&(w)) {
        (if (head(w) >= 0) { xa_vlin_terms_nonneg_p(nth(1, w)) } else { None })
    } else {
        None
    }
}

/// Tests positivity over length variables, all of which denote non-negative integers.
pub fn xa_vlin_terms_nonneg_p(ts: Val) -> Val {
    if ts.is_none() {
        true
    } else if (tail(head(ts)) > 0) {
        xa_vlin_terms_nonneg_p(tail(ts))
    } else {
        None
    }
}

/// Tests a length for non-negativity without any other signature hypothesis.
pub fn xa_vlin_nonneg_syn_p(x: Val) -> Val {
    xa_vlin_work_nonneg_p(xa_vlin_parts(x))
}

/// Uses one signature fact at a time, avoiding optimistic combinations of inequalities.
pub fn xa_vlin_nonneg_facts(w: Val, fs: Val) -> Val {
    if fs.is_none() {
        None
    } else if al_truthy(&(xa_vlin_work_nonneg_p(xa_vlin_work_add(w, xa_vlin_work_scale(xa_vlin_parts(head(fs)), -1))))) {
        true
    } else {
        xa_vlin_nonneg_facts(w, tail(fs))
    }
}

/// Entails non-negativity from the orthant or one already established signature fact.
pub fn xa_vlin_nonneg_p(x: Val, facts: Val) -> Val {
    let w = xa_vlin_parts(x);
    al_or(xa_vlin_work_nonneg_p(w), || xa_vlin_nonneg_facts(w, facts))
}

/// Rejects a compound length anywhere inside a record field before record metadata is normalized.
pub fn xa_vlin_check_record_fields(pending: Val) -> Val {
    if pending.is_none() {
        true
    } else {
        let x = head(pending);
        let r = tail(pending);
        let p = xa_vecn_parse(x);
        if (al_truthy(&(p)) && pairp(nth(2, p))) {
            panic!("{}", concat("Type error: record field length ", concat(xa_std_format_sexp(nth(2, p)), " must be a length variable or a literal")));
        } else if pairp(x) {
            xa_vlin_check_record_fields(cons(head(x), cons(tail(x), r)))
        } else {
            xa_vlin_check_record_fields(r)
        }
    }
}

/// Validates every source variable, including one cancelled by canonicalization.
pub fn xa_vlin_check_names(ns: Val, typ: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    if ns.is_none() {
        true
    } else if al_truthy(&(xa_vecn_len_declared_p(head(ns), stbl, isstypes, tpset, allow_alltp))) {
        xa_vlin_check_names(tail(ns), typ, stbl, isstypes, tpset, allow_alltp)
    } else {
        panic!("{}", concat("Type error: undeclared length parameter ", concat(head(ns), concat(" in ", xa_std_format_sexp(typ)))));
    }
}

/// Encodes the normalized surface length with the old encodings for atomic results.
pub fn xa_vlin_norm_len(expr: Val, typ: Val, stbl: Val, isstypes: Val, tpset: Val, allow_alltp: Val) -> Val {
    let parsed = xa_vlin_parse_data(expr, None);
    let x = head(parsed);
    let _ = xa_vlin_check_names(nth(1, parsed), typ, stbl, isstypes, tpset, allow_alltp);
    if al_truthy(&(xa_vlin_p(x))) {
        xa_vlin_desc_suffix(x)
    } else if stringp(x) {
        xa_vecn_sym_suffix(x)
    } else {
        x
    }
}

/// Pushes all names of a compound length into the existing type-parameter role scan.
pub fn xa_vlin_role_items(names: Val, rem: Val) -> Val {
    if names.is_none() {
        rem
    } else {
        xa_vlin_role_items(tail(names), cons(cons(string_to_symbol(head(names)), true), rem))
    }
}

/// Converts a canonical surface name to the enclosing unifier's rigid or flexible identity.
pub fn xa_vlin_raw_name(nm: Val, rawt: Val, tmap: Val, st0: Val) -> Val {
    let hit = xa_avl_get(nm, tmap);
    if al_truthy(&(hit)) {
        tail(hit)
    } else if al_truthy(&(xa_sb_has_p(nm, xa_sb_get_val(" ?all_tparams", st0)))) {
        vec!["tp", nm]
    } else {
        panic!("{}", concat("Type error: undeclared length parameter ", concat(nm, concat(" in ", xa_std_format_sexp(rawt)))));
    }
}

/// Maps each declared coefficient onto a unifier term before sorting by identity again.
pub fn xa_vlin_raw_terms(ts: Val, rawt: Val, tmap: Val, st0: Val, acc: Val) -> Val {
    if ts.is_none() {
        acc
    } else {
        let it = head(ts);
        xa_vlin_raw_terms(tail(ts), rawt, tmap, st0, cons(cons(xa_vlin_raw_name(head(it), rawt, tmap, st0), tail(it)), acc))
    }
}

/// Normalizes a raw length in the generic checker and looks up all its source names.
pub fn xa_vlin_raw_len(expr: Val, rawt: Val, tmap: Val, st0: Val) -> Val {
    let parsed = xa_vlin_parse_data(expr, None);
    let x = head(parsed);
    if al_truthy(&(xa_vlin_p(x))) {
        xa_vlin_pack(nth(1, x), xa_vlin_raw_terms(nth(2, x), rawt, tmap, st0, None))
    } else if stringp(x) {
        xa_vlin_raw_name(x, rawt, tmap, st0)
    } else {
        x
    }
}

/// Recovers a compound slot from a normalized vector kind, looking through nullability.
pub fn xa_vlin_ptype_lin(pt: Val) -> Val {
    xa_vlin_desc_parse(xa_vecn_desc_suffix(
        if al_truthy(&(xa_vecn_ptype_opt_p(pt))) {
            (&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            pt
        }
    ))
}

/// Recognizes normalized unions, including nullable unions represented as a pair.
pub fn xa_vlin_ptype_union_p(pt: Val) -> Val {
    al_or(xa_air_l_ty_or_p(pt), || xa_air_l_ty_opt_p(pt))
}

/// Collects normalized compound members from a type with runtime union dispatch.
pub fn xa_vlin_union_slots(members: Val, acc: Val) -> Val {
    if members.is_none() {
        reverse(acc)
    } else {
        let x = xa_vlin_ptype_lin(head(members));
        xa_vlin_union_slots(tail(members), (if al_truthy(&(x)) { cons(x, acc) } else { acc }))
    }
}

/// Lists all vector lengths directly guarded by a normalized parameter or return type.
pub fn xa_vlin_ptype_slots(pt: Val) -> Val {
    let x = xa_vlin_ptype_lin(pt);
    if al_truthy(&(x)) {
        vec![x]
    } else if al_truthy(&(xa_vlin_ptype_union_p(pt))) {
        xa_vlin_union_slots(tail(xa_air_l_ty_flatten(pt)), None)
    } else {
        None
    }
}

/// Marks union occurrences as conditional so they cannot anchor an unrelated comparison.
pub fn xa_vlin_union_occs(slots: Val, p: Val, acc: Val) -> Val {
    if slots.is_none() {
        acc
    } else {
        xa_vlin_union_occs(tail(slots), p, cons(vec![p, head(slots), true, sym("union")], acc))
    }
}

/// Validates all variables before dead function elimination, with the declared type in diagnostics.
pub fn xa_vlin_chk_anchored(slots: Val, tbl: Val, raw: Val) -> Val {
    if slots.is_none() {
        true
    } else {
        let _ = xa_vlin_chk_anchor_names(nth(2, head(slots)), tbl, raw);
        xa_vlin_chk_anchored(tail(slots), tbl, raw)
    }
}

/// Verifies each variable in one signature length has a guaranteed-present anchor.
pub fn xa_vlin_chk_anchor_names(terms: Val, tbl: Val, raw: Val) -> Val {
    if terms.is_none() {
        true
    } else {
        let v = head(head(terms));
        if al_truthy(&(xa_avl_get(v, tbl))) {
            xa_vlin_chk_anchor_names(tail(terms), tbl, raw)
        } else {
            panic!("{}", concat("Type error: length parameter ", concat(v, concat(" in ", concat(xa_std_format_sexp(raw), concat(" has no guaranteed-present anchor; give some non-nullable parameter the length ", v))))));
        }
    }
}

/// Walks the parameter list with raw syntax for any missing-anchor diagnostic.
pub fn xa_vlin_chk_param_anchors(pts: Val, rawpts: Val, tbl: Val) -> Val {
    if pts.is_none() {
        true
    } else {
        let _ = xa_vlin_chk_anchored(xa_vlin_ptype_slots(head(pts)), tbl, (if al_truthy(&(rawpts)) { head(rawpts) } else { head(pts) }));
        xa_vlin_chk_param_anchors(tail(pts), (if al_truthy(&(rawpts)) { tail(rawpts) } else { None }), tbl)
    }
}

/// Checks the complete declared signature even if a private function is never called.
pub fn xa_vlin_check_signature(params: Val, pts: Val, rtype: Val, rawpts: Val, rawret: Val) -> Val {
    let rl = xa_vlin_ptype_slots(rtype);
    if (al_truthy(&(rl)) || al_truthy(&(xa_vlin_params_p(pts)))) {
        let rp = xa_air_l_cmod_rev_param_types(params, pts, None, None);
        let tbl = xa_vlin_anchor_map(params, pts, xa_vecn_prefix_occs(head(rp), tail(rp), None));
        let _ = xa_vlin_chk_param_anchors(pts, rawpts, tbl);
        let rn = xa_vecn_ptype_sym(rtype);
        if al_truthy(&(rn)) {
            xa_vlin_chk_anchor_names(vec![cons(rn, 1)], tbl, rawret)
        } else {
            xa_vlin_chk_anchored(rl, tbl, rawret)
        }
    } else {
        true
    }
}

/// Distinguishes direct record fields from nested reads that cannot introduce an anchor.
pub fn xa_vlin_direct_p(exp: Val, param: Val) -> Val {
    (
        (exp == param) ||
        (pairp(exp) && (al_eq(head(exp), sym("__xa_b_map-get")) && (nth(1, exp) == param)))
    )
}

/// Collects the leftmost guaranteed atomic anchor for each name.
pub fn xa_vlin_atomic_anchors(occs: Val, p: Val, tbl: Val) -> Val {
    if occs.is_none() {
        tbl
    } else {
        let o = head(occs);
        let v = nth(1, o);
        let e = nth(0, o);
        xa_vlin_atomic_anchors(tail(occs), p, if (stringp(v) &&
                (nth(2, o)).is_none() &&
                al_truthy(&(xa_vlin_direct_p(e, p))) &&
                (xa_avl_get(v, tbl)).is_none()) {
            xa_avl_put(v, vec![vec![sym("__xa_b_len"), e], None, None], tbl)
        } else {
            tbl
        })
    }
}

/// Counts occurrences in the other parameters, excluding the potential self-anchor.
pub fn xa_vlin_mentioned_p(v: Val, occs: Val) -> Val {
    if occs.is_none() {
        None
    } else {
        let x = nth(1, head(occs));
        if (v == x) {
            true
        } else {
            al_or(
                (if al_truthy(&(xa_vlin_p(x))) { assoc(v, nth(2, x)) } else { None }),
                || xa_vlin_mentioned_p(v, tail(occs))
            )
        }
    }
}

/// Installs a self-anchor only for a sole positive multiple of a single name.
pub fn xa_vlin_self_anchor(o: Val, os: Val, tbl: Val) -> Val {
    let x = nth(1, o);
    let ts = (if al_truthy(&(xa_vlin_p(x))) { nth(2, x) } else { None });
    if (pairp(ts) &&
        tail(ts).is_none() &&
        (nth(2, o)).is_none() &&
        (tail(head(ts)) > 0) &&
        (xa_avl_get(head(head(ts)), tbl)).is_none() &&
        (xa_vlin_mentioned_p(head(head(ts)), os)).is_none()) {
        let v = head(head(ts));
        let k = tail(head(ts));
        let c = nth(1, x);
        let p = nth(0, o);
        let n = vec![sym("__xa_b_len"), p];
        let d = vec![sym("__xa_b_fx-"), n, c];
        let g = vec![sym("__xa_b_fx>="), n, c];
        let test = if (k == 1) {
            g
        } else {
            vec![sym("and"), g, vec![sym("__xa_b_fx="), vec![sym("__xa_b_fxmod"), d, k], 0]]
        };
        let value = (if (k == 1) { d } else { vec![sym("__xa_b_fx/"), d, k] });
        xa_avl_put(v, vec![value, p, test], tbl)
    } else {
        tbl
    }
}

/// Scans the full signature for required atomic anchors before considering self-anchors.
pub fn xa_vlin_anchor_atoms(params: Val, pts: Val, tbl: Val) -> Val {
    if (params.is_none() || pts.is_none()) {
        tbl
    } else {
        xa_vlin_anchor_atoms(tail(params), tail(pts), xa_vlin_atomic_anchors(xa_vecn_occs_of(head(params), head(pts)), head(params), tbl))
    }
}

/// Looks for self-anchors in source order and excludes every other signature occurrence.
pub fn xa_vlin_anchor_selves(os: Val, before: Val, tbl: Val) -> Val {
    if os.is_none() {
        tbl
    } else {
        let o = head(os);
        let tbl1 = if al_truthy(&(xa_vlin_p(nth(1, o)))) {
            xa_vlin_self_anchor(o, xa_append_fast(before, tail(os)), tbl)
        } else {
            tbl
        };
        xa_vlin_anchor_selves(tail(os), cons(o, before), tbl1)
    }
}

/// Maps each established length name to (value, self-anchor parameter, prerequisite guard).
pub fn xa_vlin_anchor_map(params: Val, pts: Val, os: Val) -> Val {
    xa_vlin_anchor_selves(os, None, xa_vlin_anchor_atoms(params, pts, None))
}

/// Reports C3 rather than letting any nullable or missing parameter fabricate a length.
pub fn xa_vlin_anchor_value(v: Val, tbl: Val, x: Val) -> Val {
    let entry = xa_avl_get(v, tbl);
    if al_truthy(&(entry)) {
        nth(1, entry)
    } else {
        panic!("{}", concat("Type error: length parameter ", concat(v, concat(" in ", concat(xa_vlin_fmt_user(x), concat(" has no guaranteed-present anchor; give some non-nullable parameter the length ", v))))));
    }
}

/// Expands each product with exact integer arithmetic, never wrapping fixnum multiplication.
pub fn xa_vlin_guard_terms(ts: Val, tbl: Val, x: Val, acc: Val) -> Val {
    if ts.is_none() {
        reverse(acc)
    } else {
        let it = head(ts);
        let v = xa_vlin_anchor_value(head(it), tbl, x);
        let k = tail(it);
        xa_vlin_guard_terms(tail(ts), tbl, x, cons((if (k == 1) { v } else { vec![sym("__xa_b_*"), k, v] }), acc))
    }
}

/// Builds binary exact addition so the lowering can recognize every runtime relation.
pub fn xa_vlin_guard_sum(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_vlin_guard_sum(tail(xs), (if (acc == 0) { head(xs) } else { vec![sym("__xa_b_+"), acc, head(xs)] }))
    }
}

/// Substitutes the established anchors into a canonical runtime length relation.
pub fn xa_vlin_guard_expr(x: Val, tbl: Val) -> Val {
    let w = xa_vlin_parts(x);
    xa_vlin_guard_sum(xa_vlin_guard_terms(nth(1, w), tbl, x, None), head(w))
}

/// Finds the prerequisite of a self-anchor, if this occurrence introduced one.
pub fn xa_vlin_self_guard(o: Val, tbl: Val) -> Val {
    let x = nth(1, o);
    let ts = (if al_truthy(&(xa_vlin_p(x))) { nth(2, x) } else { None });
    let ent = (if (al_truthy(&(ts)) && tail(ts).is_none()) { xa_avl_get(head(head(ts)), tbl) } else { None });
    if (al_truthy(&(ent)) && (nth(2, ent) == nth(0, o))) {
        nth(3, ent)
    } else {
        None
    }
}

/// Keeps bounds comparisons behind their vector kind and any nullable presence check.
pub fn xa_vlin_param_relation(o: Val, tbl: Val) -> Val {
    let p = nth(0, o);
    let x = nth(1, o);
    let e = xa_vlin_guard_expr(x, tbl);
    let eqg = vec![sym("__xa_b_="), vec![sym("__xa_b_len"), p], e];
    let g = (if al_truthy(&(nth(2, o))) { vec![sym("or"), vec![sym("__xa_b_null"), p], eqg] } else { eqg });
    if al_truthy(&(xa_vlin_nonneg_syn_p(x))) {
        g
    } else {
        vec![sym("and"), vec![sym("__xa_b_>="), e, 0], g]
    }
}

/// Adds return-only non-negativity after validating that all its variables are anchored.
pub fn xa_vlin_return_pre(x: Val, tbl: Val) -> Val {
    if x.is_none() {
        None
    } else {
        let e = xa_vlin_guard_expr(x, tbl);
        if al_truthy(&(xa_vlin_nonneg_syn_p(x))) {
            None
        } else {
            vec![sym("__xa_b_>="), e, 0]
        }
    }
}

/// Accumulates the two phases separately so source parameter order cannot affect anchors.
pub fn xa_vlin_param_guards(os: Val, tbl: Val, as_: Val, rs: Val) -> Val {
    if os.is_none() {
        cons(reverse(as_), reverse(rs))
    } else {
        let o = head(os);
        let x = nth(1, o);
        let s = xa_vlin_self_guard(o, tbl);
        if al_truthy(&(s)) {
            xa_vlin_param_guards(tail(os), tbl, cons(s, as_), rs)
        } else if al_eq(xa_nth_safe(3, o), sym("union")) {
            xa_vlin_param_guards(tail(os), tbl, as_, rs)
        } else if al_truthy(&(xa_vlin_p(x))) {
            xa_vlin_param_guards(tail(os), tbl, as_, cons(xa_vlin_param_relation(o, tbl), rs))
        } else {
            xa_vlin_param_guards(tail(os), tbl, as_, rs)
        }
    }
}

/// Wraps a phase's checks around the body without evaluating it on failure.
pub fn xa_vlin_wrap_check(gs: Val, body: Val) -> Val {
    let g = xa_vecn_conj_list(gs);
    if g.is_none() {
        body
    } else {
        vec![vec![sym("if"), g, xa_air_l_cmod_body_expr(body), vec![sym("__xa_b_error"), "Runtime type error\n"]]]
    }
}

/// Tests whether any normalized parameter type carries a compound length.
pub fn xa_vlin_params_p(pts: Val) -> Val {
    if al_truthy(&(pts)) {
        al_or(xa_vlin_ptype_slots(head(pts)), || xa_vlin_params_p(tail(pts)))
    } else {
        None
    }
}

/// Guards a union alternative's kind before reading a vector length for that alternative.
pub fn xa_vlin_union_guards(p: Val, ms: Val, tbl: Val, captures: Val, cmod: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        let m = head(ms);
        let x = xa_vlin_ptype_lin(m);
        let g = xa_air_l_cmod_member_guard_expr(p, m, cmod);
        if g.is_none() {
            vec![true]
        } else {
            let e = (if x.is_none() { None } else { (if al_truthy(&(captures)) { tail(xa_avl_get(xa_vlin_desc_suffix(x), captures)) } else { xa_vlin_guard_expr(x, tbl) }) });
            let h = if e.is_none() {
                g
            } else {
                vec![sym("and"), g, vec![sym("__xa_b_="), vec![sym("__xa_b_len"), p], e]]
            };
            xa_vlin_union_guards(p, tail(ms), tbl, captures, cmod, cons(h, acc))
        }
    }
}

/// Retains nullable short-circuiting and the normal union member order.
pub fn xa_vlin_union_guard(p: Val, pt: Val, tbl: Val, captures: Val, cmod: Val) -> Val {
    let fl = xa_air_l_ty_flatten(pt);
    let gs = xa_vlin_union_guards(p, tail(fl), tbl, captures, cmod, None);
    cons(sym("or"), (if al_truthy(&(head(fl))) { cons(vec![sym("__xa_b_null"), p], gs) } else { gs }))
}

/// Builds the entry checks for compound lengths nested in guarded union alternatives.
pub fn xa_vlin_union_param_guards(ps: Val, pts: Val, tbl: Val, cmod: Val, acc: Val) -> Val {
    if (ps.is_none() || pts.is_none()) {
        reverse(acc)
    } else {
        let pt = head(pts);
        let xs = (if al_truthy(&(xa_vlin_ptype_union_p(pt))) { xa_vlin_ptype_slots(pt) } else { None });
        xa_vlin_union_param_guards(tail(ps), tail(pts), tbl, cmod, if al_truthy(&(xs)) {
            cons(
                xa_vlin_union_guard(head(ps), pt, tbl, None, cmod),
                xa_append_fast(reverse(xa_vlin_return_pres(xs, tbl, None)), acc)
            )
        } else {
            acc
        })
    }
}

/// Builds a non-negative precondition for each required return length.
pub fn xa_vlin_return_pres(xs: Val, tbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let g = xa_vlin_return_pre(head(xs), tbl);
        xa_vlin_return_pres(tail(xs), tbl, (if al_truthy(&(g)) { cons(g, acc) } else { acc }))
    }
}

/// Wraps a whole mixed signature in kind, anchor and relational checks, in that order.
pub fn xa_vlin_wrap_param_guards(rparams: Val, rptypes: Val, body: Val, cmod: Val, rtype: Val) -> Val {
    let rl = xa_vlin_ptype_slots(rtype);
    if (!(al_truthy(&(rl)) || al_truthy(&(xa_vlin_params_p(rptypes))))) {
        xa_air_l_cmod_wrap_param_guards_rev(rparams, rptypes, body, cmod)
    } else {
        let ps = reverse(rparams);
        let pts = reverse(rptypes);
        let os = xa_vecn_prefix_occs(rparams, rptypes, None);
        let tbl = xa_vlin_anchor_map(ps, pts, os);
        let phases = xa_vlin_param_guards(os, tbl, None, None);
        let unions = xa_vlin_union_param_guards(ps, pts, tbl, cmod, None);
        let relations = xa_append_fast(tail(phases), xa_append_fast(unions, xa_vlin_return_pres(rl, tbl, None)));
        xa_air_l_cmod_wrap_param_guards_rev(
            rparams,
            rptypes,
            xa_vlin_wrap_check(head(phases), xa_vlin_wrap_check(relations, body)),
            cmod
        )
    }
}

/// Snapshots the expected lengths once before any union-returning body can rebind its arguments.
pub fn xa_vlin_union_captures(xs: Val, tbl: Val, gid: Val, bindings: Val, captures: Val) -> Val {
    if xs.is_none() {
        cons(reverse(bindings), captures)
    } else {
        let x = head(xs);
        let key = xa_vlin_desc_suffix(x);
        let sym_2 = string_to_symbol(concat("__xa_vlin_expected_", gid.to_string()));
        xa_vlin_union_captures(tail(xs), tbl, (gid + 1), cons(vec![sym_2, xa_vlin_guard_expr(x, tbl)], bindings), xa_avl_put(key, sym_2, captures))
    }
}

/// Enforces a compound length on the chosen return alternative, keeping the value single-evaluated.
pub fn xa_vlin_wrap_ret_union(body: Val, rtype: Val, params: Val, pts: Val, cmod: Val) -> Val {
    let xs = (if al_truthy(&(xa_vlin_ptype_union_p(rtype))) { xa_vlin_ptype_slots(rtype) } else { None });
    if xs.is_none() {
        body
    } else {
        let rp = xa_air_l_cmod_rev_param_types(params, pts, None, None);
        let tbl = xa_vlin_anchor_map(params, pts, xa_vecn_prefix_occs(head(rp), tail(rp), None));
        let lns = xa_vlin_union_captures(xs, tbl, 0, None, None);
        let guard = xa_vlin_union_guard(sym("__air_ret"), rtype, tbl, tail(lns), cmod);
        vec![
            vec![
                sym("let"),
                head(lns),
                vec![
                    sym("let"),
                    vec![vec![sym("__air_ret"), xa_air_l_cmod_body_expr(body)]],
                    vec![sym("if"), guard, sym("__air_ret"), vec![sym("__xa_b_error"), "Runtime type error\n"]]
                ]
            ]
        ]
    }
}

/// Finds the expected return length even when its atomic name was introduced by a self-anchor.
pub fn xa_vlin_ret_expected(rtype: Val, params: Val, pts: Val) -> Val {
    let rl = xa_vlin_ptype_lin(rtype);
    let rn = xa_vecn_ptype_sym(rtype);
    if (al_truthy(&(rl)) || (al_truthy(&(rn)) && al_truthy(&(xa_vlin_params_p(pts))))) {
        let rp = xa_air_l_cmod_rev_param_types(params, pts, None, None);
        let tbl = xa_vlin_anchor_map(params, pts, xa_vecn_prefix_occs(head(rp), tail(rp), None));
        let ent = (if al_truthy(&(rn)) { xa_avl_get(rn, tbl) } else { None });
        if al_truthy(&(rl)) {
            xa_vlin_guard_expr(rl, tbl)
        } else if al_truthy(&(ent)) {
            nth(1, ent)
        } else {
            None
        }
    } else {
        None
    }
}

/// Captures the expected return length before the body could rebind an input parameter.
pub fn xa_vlin_wrap_ret_expected(body: Val, rtype: Val, expected: Val) -> Val {
    let pt = if al_truthy(&(xa_vecn_ptype_opt_p(rtype))) {
        (&rtype[4..rtype.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        rtype
    };
    let kind = xa_typ_vecn_kind(pt);
    let kguard = if (kind == "vec") {
        vec![sym("__xa_plain_vec_p"), sym("__air_ret")]
    } else {
        vec![string_to_symbol(concat("__xa_b_", concat(kind, "p"))), sym("__air_ret")]
    };
    let g0 = vec![
        sym("and"),
        kguard,
        vec![sym("__xa_b_="), vec![sym("__xa_b_len"), sym("__air_ret")], sym("__xa_vlin_expected")]
    ];
    let g = if al_truthy(&(xa_vecn_ptype_opt_p(rtype))) {
        vec![sym("or"), vec![sym("__xa_b_null"), sym("__air_ret")], g0]
    } else {
        g0
    };
    vec![
        vec![
            sym("let"),
            vec![vec![sym("__xa_vlin_expected"), expected]],
            vec![
                sym("let"),
                vec![vec![sym("__air_ret"), xa_air_l_cmod_body_expr(body)]],
                vec![sym("if"), g, sym("__air_ret"), vec![sym("__xa_b_error"), "Runtime type error\n"]]
            ]
        ]
    ]
}

