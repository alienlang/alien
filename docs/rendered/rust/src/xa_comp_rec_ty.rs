// [Alien pure view (rust) | 133 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True for a reserved record term name (`" rec:<shape>"`).
pub fn xa_gtrec_name_p(nm: Val) -> Val {
    if stringp(nm) {
        (if (nm.len() >= 6) { string_eq_at(nm, 0, " rec:") } else { None })
    } else {
        None
    }
}

/// True for a record term `("g" " rec:<shape>" args)`.
pub fn xa_gtrec_term_p(t0: Val) -> Val {
    if pairp(t0) {
        if (head(t0) == "g") {
            (if pairp(tail(t0)) { xa_gtrec_name_p(nth(1, t0)) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Mode leaf of a record built from an annotation (rigid: unknown keys are errors).
pub fn xa_gtrec_rigid() -> Val {
    " rec-rigid"
}

/// Mode leaf of a record inferred from a literal (growable by `put`).
pub fn xa_gtrec_lit() -> Val {
    " rec-lit"
}

/// Appends the `:<len>:<key>:<r|o>` segment of every sorted field to the shape string `acc`.
pub fn xa_gtrec_shape_loop(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        acc
    } else {
        let k = head(head(fields));
        xa_gtrec_shape_loop(tail(fields), concat(acc, concat(":", concat(k.len().to_string(), concat(":", concat(k, xa_gtrec_req_tag(nth(1, head(fields)))))))))
    }
}

/// Shape tag of a field's requiredness: `:r` required, `:h` required only by `has` narrowing (still deletable),
/// `:o` optional.
pub fn xa_gtrec_req_tag(rq: Val) -> Val {
    if al_eq(rq, sym("has")) {
        ":h"
    } else if al_truthy(&(rq)) {
        ":r"
    } else {
        ":o"
    }
}

/// Injective shape name of a record: open flag, then each sorted key length-prefixed with its requiredness.
pub fn xa_gtrec_shape(fields: Val, open_p: Val) -> Val {
    xa_gtrec_shape_loop(fields, concat(" rec:", (if al_truthy(&(open_p)) { "o" } else { "c" })))
}

/// Field types of a field list, in order.
pub fn xa_gtrec_field_types(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        xa_gtrec_field_types(tail(fields), cons(nth(2, head(fields)), acc))
    }
}

/// Builds a record term from sorted fields `((key req type) ...)`, the open flag, the row (nil when none) and
/// the mode leaf. A row variable makes the record open.
pub fn xa_gtrec_mk(fields: Val, open_p: Val, row: Val, mode: Val) -> Val {
    vec![
        "g",
        xa_gtrec_shape(fields, (if al_truthy(&(open_p)) { open_p } else { (!row.is_none()) })),
        xa_append_fast(
            xa_gtrec_field_types(fields, None),
            vec![(if row.is_none() { " rec-nil" } else { row }), mode]
        )
    ]
}

/// Parses the `:<len>:<key>:<r|o>` segments of a shape name from index `i` into `((key req) ...)`.
pub fn xa_gtrec_shape_fields(nm: Val, i: Val, acc: Val) -> Val {
    if (i >= nm.len()) {
        reverse(acc)
    } else {
        let j = string_find(nm, ":", (i + 1));
        let kl = xa_parse_uint_str(
            (&nm[(i + 1)..j] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            0,
            0
        );
        let k = (&nm[(j + 1)..(j + (1 + kl))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let rq = al_at(nm, (j + (2 + kl)));
        xa_gtrec_shape_fields(nm, (j + (3 + kl)), cons(vec![k, (if (rq == 114) { true } else { (if (rq == 104) { sym("has") } else { None }) })], acc))
    }
}

/// Zips parsed `(key req)` pairs with their argument types into fields; returns `(fields . rest-args)`.
pub fn xa_gtrec_zip(krs: Val, args: Val, acc: Val) -> Val {
    if krs.is_none() {
        cons(reverse(acc), args)
    } else {
        xa_gtrec_zip(tail(krs), tail(args), cons(vec![head(head(krs)), nth(1, head(krs)), head(args)], acc))
    }
}

/// Unflattened view `(fields open-p row mode)` of a record term (`row` nil when the slot holds `" rec-nil"`).
pub fn xa_gtrec_view(t0: Val) -> Val {
    let nm = nth(1, t0);
    let z = xa_gtrec_zip(xa_gtrec_shape_fields(nm, 6, None), nth(2, t0), None);
    let rest = tail(z);
    let row = (if pairp(rest) { head(rest) } else { None });
    let mode = (if (pairp(rest) && pairp(tail(rest))) { nth(1, rest) } else { xa_gtrec_rigid() });
    vec![head(z), (al_at(nm, 5) == 111), (if (row == " rec-nil") { None } else { row }), mode]
}

/// Display name of a row variable term for diagnostics.
pub fn xa_gtrec_row_name(row: Val) -> Val {
    if (pairp(row) && (head(row) == "tp")) {
        (nth(1, row)).to_string()
    } else {
        "r"
    }
}

/// Inserts field `f` into sorted fields `xs`, raising the row-label clash when the key is already present.
pub fn xa_gtrec_merge_one(f: Val, xs: Val, pre: Val, row: Val) -> Val {
    if xs.is_none() {
        xa_rev_prepend(pre, vec![f])
    } else if (head(f) == head(head(xs))) {
        panic!("{}", concat("Type error: row ", concat(xa_gtrec_row_name(row), concat(" already lacks key ", head(f)))));
    } else if al_truthy(&(xa_rec_str_lt(head(f), head(head(xs))))) {
        xa_rev_prepend(pre, cons(f, xs))
    } else {
        xa_gtrec_merge_one(f, tail(xs), cons(head(xs), pre), row)
    }
}

/// Merges the fields a bound row contributes into the outer fields (duplicate labels rejected).
pub fn xa_gtrec_merge_fields(fields: Val, extra: Val, row: Val) -> Val {
    if extra.is_none() {
        fields
    } else {
        xa_gtrec_merge_fields(xa_gtrec_merge_one(head(extra), fields, None, row), tail(extra), row)
    }
}

/// Flattening worker: follows bound rows, merging their fields, until an unbound row variable, a rigid row, an
/// anonymous open tail (`any`), or the end of a closed record.
pub fn xa_gtrec_flat_loop(fields: Val, open_p: Val, row: Val, mode: Val, subst: Val, n: Val) -> Val {
    if row.is_none() {
        vec![fields, open_p, None, mode]
    } else {
        let d = xa_gtyp_deref(row, subst);
        if (n > 64) {
            panic!("{}", "Type error: record row chain exceeds the type size budget");
        } else if al_truthy(&(xa_gtrec_term_p(d))) {
            let v = xa_gtrec_view(d);
            xa_gtrec_flat_loop(xa_gtrec_merge_fields(fields, nth(0, v), row), nth(1, v), nth(2, v), mode, subst, (n + 1))
        } else if (d.is_none() || stringp(d)) {
            vec![fields, true, None, mode]
        } else {
            vec![fields, true, d, mode]
        }
    }
}

/// Flattened view `(fields open-p row mode)` of a record term under `subst`: bound rows are merged in, so `row` is
/// nil (closed or anonymous open) or an unbound / rigid row variable.
pub fn xa_gtrec_flat(t0: Val, subst: Val) -> Val {
    let v = xa_gtrec_view(t0);
    xa_gtrec_flat_loop(nth(0, v), nth(1, v), nth(2, v), nth(3, v), subst, 0)
}

/// Fields of a flattened view.
pub fn xa_gtrec_f_fields(fv: Val) -> Val {
    nth(0, fv)
}

/// True when a flattened view is open (an anonymous tail or a row variable).
pub fn xa_gtrec_f_open(fv: Val) -> Val {
    al_or(nth(1, fv), || (!(nth(2, fv)).is_none()))
}

/// Row variable of a flattened view, or nil.
pub fn xa_gtrec_f_row(fv: Val) -> Val {
    nth(2, fv)
}

/// True when a flattened view comes from an annotation (rigid mode).
pub fn xa_gtrec_f_rigid_p(fv: Val) -> Val {
    (!(nth(3, fv) == " rec-lit"))
}

/// Rebuilds a term from a flattened view.
pub fn xa_gtrec_of_flat(fv: Val) -> Val {
    xa_gtrec_mk(nth(0, fv), nth(1, fv), nth(2, fv), nth(3, fv))
}

/// Normalizes a resolved record term (every row already substituted) into one flat term, so `xa-gtyp-resolve-eval`
/// never leaves a record nested in another's row slot; any other term is returned unchanged.
pub fn xa_gtrec_resolved_fix(t0: Val) -> Val {
    if (al_truthy(&(xa_gtrec_term_p(t0))) && al_truthy(&(xa_gtrec_term_p(nth(2, xa_gtrec_view(t0)))))) {
        xa_gtrec_of_flat(xa_gtrec_flat(t0, None))
    } else {
        t0
    }
}

/// Field of key `k` in sorted fields, or nil.
pub fn xa_gtrec_field(fields: Val, k: Val) -> Val {
    if fields.is_none() {
        None
    } else if (head(head(fields)) == k) {
        head(fields)
    } else {
        xa_gtrec_field(tail(fields), k)
    }
}

/// Fields with the entry of key `k` replaced (or inserted) by `(k req tp)`.
pub fn xa_gtrec_field_put(fields: Val, k: Val, req: Val, tp: Val, pre: Val) -> Val {
    if fields.is_none() {
        xa_rev_prepend(pre, vec![vec![k, req, tp]])
    } else if (head(head(fields)) == k) {
        xa_rev_prepend(pre, cons(vec![k, req, tp], tail(fields)))
    } else if al_truthy(&(xa_rec_str_lt(k, head(head(fields))))) {
        xa_rev_prepend(pre, cons(vec![k, req, tp], fields))
    } else {
        xa_gtrec_field_put(tail(fields), k, req, tp, cons(head(fields), pre))
    }
}

/// Fields without key `k`.
pub fn xa_gtrec_field_del(fields: Val, k: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else if (head(head(fields)) == k) {
        xa_rev_prepend(acc, tail(fields))
    } else {
        xa_gtrec_field_del(tail(fields), k, cons(head(fields), acc))
    }
}

/// Row term of a raw row variable name: its binding in `tmap` (an instantiated variable at a call site, a skolem in
/// its own body, `xa-gtyp-lr-get`), else a rigid `("tp" r)` when it is a declared type parameter, else nil (anonymous).
pub fn xa_gtrec_raw_row(rv: Val, tmap: Val, st0: Val) -> Val {
    if rv.is_none() {
        None
    } else {
        let hit = xa_gtyp_lr_get(rv, tmap);
        if (!hit.is_none()) {
            tail(hit)
        } else if al_truthy(&(xa_sb_has_p(rv, xa_sb_get_val(" ?all_tparams", st0)))) {
            vec!["tp", rv]
        } else {
            None
        }
    }
}

/// Starts evaluating a raw record annotation: parses it, then evaluates each field type through the raw
/// evaluator's frame kind 11 (`xa-gtrec-raw-cont`), building `("g" " rec:<shape>" ...)` in rigid mode.
pub fn xa_gtrec_raw_start(rawt: Val, tmap: Val, st0: Val, kstk: Val) -> Val {
    let pr = xa_rec_parse(rawt);
    let fields = xa_rec_p_fields(pr);
    let row = xa_gtrec_raw_row(xa_rec_p_row(pr), tmap, st0);
    let open_p = xa_rec_p_open(pr);
    if fields.is_none() {
        xa_gtyp_raw_cont(xa_gtrec_mk(None, open_p, row, xa_gtrec_rigid()), tmap, st0, kstk)
    } else {
        xa_gtyp_raw_eval(
            nth(2, head(fields)),
            tmap,
            st0,
            cons(vec![11, fields, None, tail(fields), open_p, row], kstk)
        )
    }
}

/// Frame kind 11 of `xa-gtyp-raw-cont`: records the evaluated type of the current field and either evaluates the
/// next field type or assembles the record term.
pub fn xa_gtrec_raw_cont(val: Val, tmap: Val, st0: Val, fr: Val, rem: Val) -> Val {
    let done = cons(val, nth(2, fr));
    let todo = nth(3, fr);
    if todo.is_none() {
        xa_gtyp_raw_cont(
            xa_gtrec_mk(xa_gtrec_zip_types(nth(1, fr), reverse(done), None), nth(4, fr), nth(5, fr), xa_gtrec_rigid()),
            tmap,
            st0,
            rem
        )
    } else {
        xa_gtyp_raw_eval(
            nth(2, head(todo)),
            tmap,
            st0,
            cons(vec![11, nth(1, fr), done, tail(todo), nth(4, fr), nth(5, fr)], rem)
        )
    }
}

/// Pairs parsed raw fields `(key req rawT)` with their evaluated types.
pub fn xa_gtrec_zip_types(fields: Val, ts: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        xa_gtrec_zip_types(tail(fields), tail(ts), cons(vec![head(head(fields)), nth(1, head(fields)), head(ts)], acc))
    }
}

/// Generic term of a record mono code (`"rec:<canon>"`), for signatures the checker reads from the mono table.
pub fn xa_gtrec_from_code(c: Val) -> Val {
    xa_gtyp_raw_eval(xa_rec_code_tree(c), None, None, None)
}

/// Walks two sorted field lists (actual `as`, expected `es`) into `(ok pairs extra-actual missing-expected)`;
/// `ok` turns nil when an expected required key is only optional in the actual.
pub fn xa_gtrec_cmp(as_: Val, es: Val, ok: Val, pairs: Val, extra: Val, missing: Val) -> Val {
    if (as_.is_none() && es.is_none()) {
        vec![ok, pairs, reverse(extra), reverse(missing)]
    } else if (es.is_none() ||
        ((!as_.is_none()) && al_truthy(&(xa_rec_str_lt(head(head(as_)), head(head(es))))))) {
        xa_gtrec_cmp(tail(as_), es, ok, pairs, cons(head(as_), extra), missing)
    } else if (as_.is_none() || al_truthy(&(xa_rec_str_lt(head(head(es)), head(head(as_)))))) {
        xa_gtrec_cmp(as_, tail(es), ok, pairs, extra, cons(head(es), missing))
    } else {
        let a = head(as_);
        let e = head(es);
        xa_gtrec_cmp(tail(as_), tail(es), (if al_truthy(&(ok)) { (if (nth(1, e)).is_none() { true } else { nth(1, a) }) } else { None }), cons(cons(nth(2, a), nth(2, e)), pairs), extra, missing)
    }
}

/// True when every field of `fs` is optional.
pub fn xa_gtrec_all_opt_p(fs: Val) -> Val {
    if fs.is_none() {
        true
    } else if al_truthy(&(nth(1, head(fs)))) {
        None
    } else {
        xa_gtrec_all_opt_p(tail(fs))
    }
}

/// Pushes every `(actual . expected)` pair onto the unifier worklist.
pub fn xa_gtrec_push_pairs(ps: Val, rem: Val) -> Val {
    if ps.is_none() {
        rem
    } else {
        xa_gtrec_push_pairs(tail(ps), cons(head(ps), rem))
    }
}

/// True when unbound row variable `rv` occurs in the actual's field types or row.
pub fn xa_gtrec_row_occurs_p(rv: Val, fa: Val, subst: Val) -> Val {
    if pairp(rv) {
        if (head(rv) == "uv") {
            xa_gtyp_occurs_p(
                nth(1, rv),
                cons(
                    (if xa_gtrec_f_row(fa).is_none() { " rec-nil" } else { xa_gtrec_f_row(fa) }),
                    xa_gtrec_field_types(xa_gtrec_f_fields(fa), None)
                ),
                subst
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Record-against-record subtyping (Section 4.3): width rules for closed / open / row-polymorphic expected
/// records, optional-key rules, row binding (a rigid row absorbs no label), then covariant field pairs. An extra
/// actual field owing a negative effect claim is never forgotten: neither an anonymous `&open` tail nor a row
/// variable (whose generic body may widen it to a map) may absorb it, so the tail of every open record owes none.
pub fn xa_gtrec_unify_rr(fa: Val, fe: Val, rem: Val, subst: Val, n: Val) -> Val {
    let c = xa_gtrec_cmp(xa_gtrec_f_fields(fa), xa_gtrec_f_fields(fe), true, None, None, None);
    let extra = nth(2, c);
    let missing = nth(3, c);
    let a_open = xa_gtrec_f_open(fa);
    let erow = xa_gtrec_f_row(fe);
    let arow = xa_gtrec_f_row(fa);
    if (nth(0, c)).is_none() {
        cons(None, subst)
    } else if xa_gtrec_all_opt_p(missing).is_none() {
        cons(None, subst)
    } else if ((!missing.is_none()) && al_truthy(&(a_open))) {
        cons(None, subst)
    } else if (xa_gtrec_f_open(fe).is_none() && (al_truthy(&(a_open)) || (!extra.is_none()))) {
        cons(None, subst)
    } else if al_truthy(&(xa_gtrec_neg_claim_p(extra, subst))) {
        cons(None, subst)
    } else if erow.is_none() {
        xa_gtyp_unify_loop_n(xa_gtrec_push_pairs(nth(1, c), rem), subst, n)
    } else if (head(erow) == "uv") {
        if al_truthy(&(xa_gtrec_row_occurs_p(erow, fa, subst))) {
            cons(None, subst)
        } else {
            xa_gtyp_unify_loop_n(
                xa_gtrec_push_pairs(nth(1, c), rem),
                xa_avl_put(xa_gtyp_uv_key(nth(1, erow)), xa_gtrec_mk(extra, nth(1, fa), arow, nth(3, fa)), subst),
                n
            )
        }
    } else if (extra.is_none() && (!arow.is_none()) && (xa_gtyp_deref(arow, subst) == erow)) {
        xa_gtyp_unify_loop_n(xa_gtrec_push_pairs(nth(1, c), rem), subst, n)
    } else {
        cons(None, subst)
    }
}

/// True when some field type of a record makes a NEGATIVE effect claim, which widening to a map would erase.
pub fn xa_gtrec_neg_claim_p(fields: Val, subst: Val) -> Val {
    if fields.is_none() {
        None
    } else if al_truthy(&(xa_gtyp_eff_claim_neg_p(nth(2, head(fields)), subst))) {
        true
    } else {
        xa_gtrec_neg_claim_p(tail(fields), subst)
    }
}

/// Common type of all field types when they are equal, else nil (gradual `any`); the value type a closed record
/// binds an open `(map K V)` value variable to.
pub fn xa_gtrec_common_type(fields: Val, subst: Val, acc: Val) -> Val {
    if fields.is_none() {
        acc
    } else if al_eq(acc, sym("none")) {
        xa_gtrec_common_type(tail(fields), subst, xa_gtyp_resolve_eval(nth(2, head(fields)), subst, None))
    } else if (xa_gtyp_resolve_eval(nth(2, head(fields)), subst, None) == acc) {
        xa_gtrec_common_type(tail(fields), subst, acc)
    } else {
        None
    }
}

/// Pushes `(field-type . v)` for every field.
pub fn xa_gtrec_push_to_one(fields: Val, v: Val, rem: Val) -> Val {
    if fields.is_none() {
        rem
    } else {
        xa_gtrec_push_to_one(tail(fields), v, cons(cons(nth(2, head(fields)), v), rem))
    }
}

/// True when a type is unknown or an unbound unification variable.
pub fn xa_gtrec_open_or_any_p(d: Val) -> Val {
    (d.is_none() || (pairp(d) && (head(d) == "uv")))
}

/// Record actual against a non-record expected type: widening to bare `map` (and `any`), to `(map K V)` for closed
/// records (`sym <: K`, fields `<: V`), to `(map any any)` only for open ones, never when a field makes a negative
/// effect claim.
pub fn xa_gtrec_unify_rm(t1: Val, t2: Val, rem: Val, subst: Val, n: Val) -> Val {
    let fa = xa_gtrec_flat(t1, subst);
    let fs = xa_gtrec_f_fields(fa);
    if al_truthy(&(xa_gtrec_neg_claim_p(fs, subst))) {
        cons(None, subst)
    } else if (t2 == "map") {
        xa_gtyp_unify_loop_n(rem, subst, n)
    } else if (pairp(t2) &&
        ((head(t2) == "g") || (head(t2) == "m")) &&
        (nth(1, t2) == "map") &&
        (xa_list_len(nth(2, t2)) == 2)) {
        let dk = xa_gtyp_deref(nth(0, nth(2, t2)), subst);
        let dv = xa_gtyp_deref(nth(1, nth(2, t2)), subst);
        if al_truthy(&(xa_gtrec_f_open(fa))) {
            if (al_truthy(&(xa_gtrec_open_or_any_p(dk))) && al_truthy(&(xa_gtrec_open_or_any_p(dv)))) {
                xa_gtyp_unify_loop_n(cons(cons(None, dk), cons(cons(None, dv), rem)), subst, n)
            } else {
                cons(None, subst)
            }
        } else if (pairp(dv) && (head(dv) == "uv")) {
            let ct = xa_gtrec_common_type(fs, subst, sym("none"));
            xa_gtyp_unify_loop_n(
                cons(cons("sym", dk), rem),
                xa_avl_put(xa_gtyp_uv_key(nth(1, dv)), (if al_eq(ct, sym("none")) { None } else { ct }), subst),
                n
            )
        } else {
            xa_gtyp_unify_loop_n(cons(cons("sym", dk), xa_gtrec_push_to_one(fs, dv, rem)), subst, n)
        }
    } else {
        cons(None, subst)
    }
}

/// True for an empty inferred map builder `("m" "map" (uv uv))` (a fresh `(make-map)`), which is exactly the
/// closed empty record.
pub fn xa_gtrec_empty_builder_p(t1: Val, subst: Val) -> Val {
    if pairp(t1) {
        if (head(t1) == "m") {
            if (nth(1, t1) == "map") {
                if (xa_list_len(nth(2, t1)) == 2) {
                    if al_truthy(&(xa_gtrec_open_or_any_p(xa_gtyp_deref(nth(0, nth(2, t1)), subst)))) {
                        xa_gtrec_open_or_any_p(xa_gtyp_deref(nth(1, nth(2, t1)), subst))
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

/// Non-record actual against an expected record nested inside a type: an empty builder is the closed empty record;
/// anything else (a bare or typed map) proves no key and is rejected. A bare `map` is accepted only at a top-level
/// guarded boundary (`xa-gtrec-map-boundary-p`, from `xa-gtyp-unify-one`).
pub fn xa_gtrec_unify_mr(t1: Val, t2: Val, rem: Val, subst: Val, n: Val) -> Val {
    if al_truthy(&(xa_gtrec_empty_builder_p(t1, subst))) {
        xa_gtrec_unify_rr(vec![None, None, None, " rec-lit"], xa_gtrec_flat(t2, subst), rem, subst, n)
    } else {
        cons(None, subst)
    }
}

/// Entry of `xa-gtyp-unify-loop-n` when either side is a record (`t1` actual, `t2` expected, both dereferenced).
pub fn xa_gtrec_unify(t1: Val, t2: Val, rem: Val, subst: Val, n: Val) -> Val {
    if (al_truthy(&(xa_gtrec_term_p(t1))) && al_truthy(&(xa_gtrec_term_p(t2)))) {
        xa_gtrec_unify_rr(xa_gtrec_flat(t1, subst), xa_gtrec_flat(t2, subst), rem, subst, n)
    } else if al_truthy(&(xa_gtrec_term_p(t1))) {
        xa_gtrec_unify_rm(t1, t2, rem, subst, n)
    } else {
        xa_gtrec_unify_mr(t1, t2, rem, subst, n)
    }
}

/// Key-paired children of two record terms for the any-against-claim walk (`xa-gtyp-any-claim-push`): records of
/// different shapes pair field types by key, never by position, and share their row slots.
pub fn xa_gtrec_claim_pairs(a: Val, b: Val, rem: Val) -> Val {
    let va = xa_gtrec_view(a);
    let vb = xa_gtrec_view(b);
    let c = xa_gtrec_cmp(nth(0, va), nth(0, vb), true, None, None, None);
    let rows = if ((!(nth(2, va)).is_none()) && (!(nth(2, vb)).is_none())) {
        cons(cons(nth(2, va), nth(2, vb)), rem)
    } else {
        rem
    };
    xa_gtrec_push_pairs(nth(1, c), rows)
}

/// Invariant (`(pid ...)`) equality of two records: same keys, requiredness and openness, identical row, field
/// types compared pairwise; returns the extended worklist or `'fail`. The mode leaf is ignored, so a literal record
/// meets the same declared record.
pub fn xa_gtrec_inv_eq_push(a: Val, b: Val, subst: Val, rem: Val) -> Val {
    let fa = xa_gtrec_flat(a, subst);
    let fb = xa_gtrec_flat(b, subst);
    let c = xa_gtrec_cmp(xa_gtrec_f_fields(fa), xa_gtrec_f_fields(fb), true, None, None, None);
    let ra = xa_gtrec_f_row(fa);
    let rb = xa_gtrec_f_row(fb);
    if (al_truthy(&(nth(0, c))) &&
        (nth(2, c)).is_none() &&
        (nth(3, c)).is_none() &&
        (xa_gtrec_f_open(fa) == xa_gtrec_f_open(fb)) &&
        al_truthy(&(xa_gtrec_req_eq_p(xa_gtrec_f_fields(fa), xa_gtrec_f_fields(fb)))) &&
        ((ra == rb) || (pairp(ra) && (head(ra) == "uv")) || (pairp(rb) && (head(rb) == "uv")))) {
        xa_gtrec_push_pairs(nth(1, c), rem)
    } else {
        sym("fail")
    }
}

/// True when two key-equal sorted field lists agree on requiredness.
pub fn xa_gtrec_req_eq_p(as_: Val, bs: Val) -> Val {
    if (as_.is_none() || bs.is_none()) {
        true
    } else if (!((nth(1, head(as_))).is_none() == (nth(1, head(bs))).is_none())) {
        None
    } else {
        xa_gtrec_req_eq_p(tail(as_), tail(bs))
    }
}

/// Explicit-stack test that a type holds a record somewhere an unchecked value would forge it: a record with a
/// named row (at any depth, even directly at a guarded boundary), or any record nested inside a container (whose
/// shallow guard never checks elements, length-indexed vectors included) or returned by a function type (a `functionp`
/// guard never checks results). `(? record)` at the top keeps the boundary guard and is allowed, and a `(pid M)` holds
/// no message value (its senders are checked), so it is not a container here.
pub fn xa_gtrec_cast_bad_loop(stk: Val, subst: Val, n: Val) -> Val {
    if (stk.is_none() || (n > 4096)) {
        None
    } else {
        let t0 = xa_gtyp_deref(head(head(stk)), subst);
        let inside = tail(head(stk));
        let rem = tail(stk);
        if al_truthy(&(xa_gtrec_term_p(t0))) {
            let fv = xa_gtrec_flat(t0, subst);
            if (al_truthy(&(inside)) ||
                al_truthy(&(xa_gtrec_row_var_p(nth(2, xa_gtrec_view(t0))))) ||
                (!xa_gtrec_f_row(fv).is_none())) {
                true
            } else {
                xa_gtrec_cast_bad_loop(xa_gtrec_push_inside(xa_gtrec_field_types(xa_gtrec_f_fields(fv), None), None, rem), subst, (n + 1))
            }
        } else if (pairp(t0) && (head(t0) == "?")) {
            xa_gtrec_cast_bad_loop(cons(cons(nth(1, t0), inside), rem), subst, (n + 1))
        } else if (pairp(t0) && (head(t0) == "g") && (nth(1, t0) == "pid")) {
            xa_gtrec_cast_bad_loop(rem, subst, (n + 1))
        } else if (pairp(t0) && (head(t0) == "vn")) {
            xa_gtrec_cast_bad_loop(cons(cons(nth(2, t0), true), rem), subst, (n + 1))
        } else if (pairp(t0) && (head(t0) == "fn")) {
            xa_gtrec_cast_bad_loop(cons(cons(nth(2, t0), true), rem), subst, (n + 1))
        } else if (pairp(t0) && ((head(t0) == "g") || (head(t0) == "m") || (head(t0) == "h"))) {
            xa_gtrec_cast_bad_loop(xa_gtrec_push_inside((if (head(t0) == "h") { xa_gtyp_het_elems(t0) } else { nth(2, t0) }), true, rem), subst, (n + 1))
        } else if (pairp(t0) && ((head(t0) == "or") || (head(t0) == "values"))) {
            xa_gtrec_cast_bad_loop(xa_gtrec_push_inside(nth(1, t0), inside, rem), subst, (n + 1))
        } else {
            xa_gtrec_cast_bad_loop(rem, subst, (n + 1))
        }
    }
}

/// True when a record's row slot holds a row variable term (instantiated or rigid), whatever it is bound to: the
/// cast checks run after an unknown actual already bound open variables to `any`.
pub fn xa_gtrec_row_var_p(row: Val) -> Val {
    (pairp(row) && ((head(row) == "uv") || (head(row) == "tp")))
}

/// Pushes each type of `xs` with the inside-container flag.
pub fn xa_gtrec_push_inside(xs: Val, inside: Val, rem: Val) -> Val {
    if pairp(xs).is_none() {
        rem
    } else {
        xa_gtrec_push_inside(tail(xs), inside, cons(cons(head(xs), inside), rem))
    }
}

/// True when no unknown value may be cast to `t2` even at a guarded boundary (a named row, or a record nested in
/// a container); joined into `xa-gtyp-eff-cast-bad-p`.
pub fn xa_gtrec_cast_bad_p(t2: Val, subst: Val) -> Val {
    xa_gtrec_cast_bad_loop(vec![cons(t2, None)], subst, 0)
}

/// True when a declared type holds a record at the top (directly, nullable, or as a union member), the binder
/// positions that reject an implicit cast.
pub fn xa_gtrec_top_rec_p(declt: Val, subst: Val) -> Val {
    xa_gtrec_top_any_p(vec![declt], subst, sym("rec"), 0)
}

/// Explicit-stack test that some member of the types in `stk`, looking through `?` and `or`, is a record (`what`
/// `'rec`) or an unchecked map-like actual (`'unchecked`: unknown, bare `map`, or a typed/inferred map).
pub fn xa_gtrec_top_any_p(stk: Val, subst: Val, what: Val, n: Val) -> Val {
    if (stk.is_none() || (n > 256)) {
        None
    } else {
        let d = xa_gtyp_deref(head(stk), subst);
        if (al_eq(what, sym("rec")) && al_truthy(&(xa_gtrec_term_p(d)))) {
            true
        } else if (al_eq(what, sym("unchecked")) &&
            (d.is_none() ||
                (d == "map") ||
                (pairp(d) && ((head(d) == "g") || (head(d) == "m")) && (nth(1, d) == "map")))) {
            true
        } else if (pairp(d) && (head(d) == "?")) {
            xa_gtrec_top_any_p(cons(nth(1, d), tail(stk)), subst, what, (n + 1))
        } else if al_truthy(&(xa_gtyp_or_p(d))) {
            xa_gtrec_top_any_p(xa_append_fast(nth(1, d), tail(stk)), subst, what, (n + 1))
        } else {
            xa_gtrec_top_any_p(tail(stk), subst, what, (n + 1))
        }
    }
}

/// True when a bare `map` (or `(? map)`) actual meets a record (or `(? record)`) at a top-level guarded boundary
/// (parameter, return or struct field): the runtime predicate checks it, so the gradual cast is allowed there.
pub fn xa_gtrec_map_boundary_p(t1: Val, t2: Val, subst: Val) -> Val {
    let d1 = xa_gtyp_deref(t1, subst);
    let d2 = xa_gtyp_deref(t2, subst);
    if ((d1 == "map") ||
            (pairp(d1) && (head(d1) == "?") && (xa_gtyp_deref(nth(1, d1), subst) == "map"))) {
        if al_truthy(&(al_or(
                xa_gtrec_term_p(d2),
                || if pairp(d2) {
                    (if (head(d2) == "?") { xa_gtrec_term_p(xa_gtyp_deref(nth(1, d2), subst)) } else { None })
                } else {
                    None
                }
            ))) {
            (xa_gtyp_eff_cast_bad_p(d2, subst)).is_none()
        } else {
            None
        }
    } else {
        None
    }
}

/// True for an actual a record binder cannot accept without a runtime guard: unknown, a bare `map`, or a typed or
/// inferred non-record map, also as a nullable or union member.
pub fn xa_gtrec_uncheck_actual_p(cval: Val, subst: Val) -> Val {
    if (xa_gtyp_deref(cval, subst)).is_none() {
        true
    } else {
        xa_gtrec_top_any_p(vec![cval], subst, sym("unchecked"), 0)
    }
}

/// Rejects an implicit cast of an unchecked value into a record at an unguarded binder (`let`, `bind`, `setq`):
/// only parameters, returns and struct fields carry the runtime guard a cast needs.
pub fn xa_gtrec_chk_binder_cast(cval: Val, declt: Val, subst: Val, what: Val) -> Val {
    if (al_truthy(&(xa_gtrec_top_rec_p(declt, subst))) &&
        al_truthy(&(xa_gtrec_uncheck_actual_p(cval, subst)))) {
        panic!("{}", concat("Type error: cannot cast an untyped value into (record ...) at a ", concat(what, "; pass it through a typed function parameter")));
    } else {
        true
    }
}

/// Joins the fields of two closed records: union of keys, a key on one side only (or optional on either) optional,
/// field types joined. Returns `(fields . dyn)`.
pub fn xa_gtrec_join_closed(as_: Val, bs: Val, dyn_: Val, strict_p: Val, acc: Val) -> Val {
    if (as_.is_none() && bs.is_none()) {
        cons(reverse(acc), dyn_)
    } else if (bs.is_none() ||
        ((!as_.is_none()) && al_truthy(&(xa_rec_str_lt(head(head(as_)), head(head(bs))))))) {
        xa_gtrec_join_closed(tail(as_), bs, dyn_, strict_p, cons(vec![head(head(as_)), None, nth(2, head(as_))], acc))
    } else if (as_.is_none() || al_truthy(&(xa_rec_str_lt(head(head(bs)), head(head(as_)))))) {
        xa_gtrec_join_closed(as_, tail(bs), dyn_, strict_p, cons(vec![head(head(bs)), None, nth(2, head(bs))], acc))
    } else {
        let jr = xa_gtyp_join2_strict(nth(2, head(as_)), nth(2, head(bs)), dyn_, strict_p);
        xa_gtrec_join_closed(tail(as_), tail(bs), tail(jr), strict_p, cons(
            vec![
                head(head(as_)),
                (if (al_truthy(&(nth(1, head(as_)))) && al_truthy(&(nth(1, head(bs))))) { true } else { None }),
                head(jr)
            ],
            acc
        ))
    }
}

/// Joins the common explicit keys of two records with an open side (keys on one side only drop into the open tail).
pub fn xa_gtrec_join_common(as_: Val, bs: Val, dyn_: Val, strict_p: Val, acc: Val) -> Val {
    if (as_.is_none() || bs.is_none()) {
        cons(reverse(acc), dyn_)
    } else if al_truthy(&(xa_rec_str_lt(head(head(as_)), head(head(bs))))) {
        xa_gtrec_join_common(tail(as_), bs, dyn_, strict_p, acc)
    } else if al_truthy(&(xa_rec_str_lt(head(head(bs)), head(head(as_))))) {
        xa_gtrec_join_common(as_, tail(bs), dyn_, strict_p, acc)
    } else {
        let jr = xa_gtyp_join2_strict(nth(2, head(as_)), nth(2, head(bs)), dyn_, strict_p);
        xa_gtrec_join_common(tail(as_), tail(bs), tail(jr), strict_p, cons(
            vec![
                head(head(as_)),
                (if (al_truthy(&(nth(1, head(as_)))) && al_truthy(&(nth(1, head(bs))))) { true } else { None }),
                head(jr)
            ],
            acc
        ))
    }
}

/// Join of two records (Section 4.3): closed with closed over the union of keys; with an open side over the common
/// keys, keeping a row only when both rows are the same variable and no key was dropped (a dropped key would let the
/// shared row later claim it at another type). Mode is rigid iff both are rigid. Never fails.
pub fn xa_gtrec_join_rr(d1: Val, d2: Val, dyn_: Val, strict_p: Val) -> Val {
    let f1 = xa_gtrec_flat(d1, head(dyn_));
    let f2 = xa_gtrec_flat(d2, head(dyn_));
    let mode = if (al_truthy(&(xa_gtrec_f_rigid_p(f1))) && al_truthy(&(xa_gtrec_f_rigid_p(f2)))) {
        xa_gtrec_rigid()
    } else {
        xa_gtrec_lit()
    };
    if (xa_gtrec_f_open(f1).is_none() && xa_gtrec_f_open(f2).is_none()) {
        let jr = xa_gtrec_join_closed(xa_gtrec_f_fields(f1), xa_gtrec_f_fields(f2), dyn_, strict_p, None);
        cons(xa_gtrec_mk(head(jr), None, None, mode), tail(jr))
    } else {
        let jr = xa_gtrec_join_common(xa_gtrec_f_fields(f1), xa_gtrec_f_fields(f2), dyn_, strict_p, None);
        let r1 = xa_gtrec_f_row(f1);
        let nj = xa_list_len(head(jr));
        let row = if ((!r1.is_none()) &&
                (r1 == xa_gtrec_f_row(f2)) &&
                (nj == xa_list_len(xa_gtrec_f_fields(f1))) &&
                (nj == xa_list_len(xa_gtrec_f_fields(f2)))) {
            r1
        } else {
            None
        };
        cons(xa_gtrec_mk(head(jr), true, row, mode), tail(jr))
    }
}

/// Join of a record with any other type: two records join structurally; a record with a map widens to bare `map`;
/// with a closed union it joins into the union (as does a record whose fields make a negative effect claim, which
/// widening would erase); anything else is gradual `any`, exactly as the map literal a record
/// literal replaces joined before Wave-T15 (so `(if c 'streamed (map ':streamed t))` keeps compiling).
pub fn xa_gtrec_join(d1: Val, d2: Val, dyn_: Val, strict_p: Val) -> Val {
    if (al_truthy(&(xa_gtrec_term_p(d1))) && al_truthy(&(xa_gtrec_term_p(d2)))) {
        xa_gtrec_join_rr(d1, d2, dyn_, strict_p)
    } else if al_truthy(&(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(xa_gtrec_flat((if al_truthy(&(xa_gtrec_term_p(d1))) { d1 } else { d2 }), head(dyn_))), head(dyn_)))) {
        cons(xa_gtyp_mk_or_in(vec![d1, d2], head(dyn_)), dyn_)
    } else if ((d1 == "map") || (d2 == "map")) {
        cons("map", dyn_)
    } else if ((pairp(d1) && ((head(d1) == "g") || (head(d1) == "m")) && (nth(1, d1) == "map")) ||
        (pairp(d2) && ((head(d2) == "g") || (head(d2) == "m")) && (nth(1, d2) == "map"))) {
        cons("map", dyn_)
    } else if (al_truthy(&(xa_gtyp_or_p(d1))) || al_truthy(&(xa_gtyp_or_p(d2)))) {
        cons(xa_gtyp_mk_or_in(vec![d1, d2], head(dyn_)), dyn_)
    } else {
        cons(None, dyn_)
    }
}

/// Record operation a (builtin-resolved) call name denotes, or nil.
pub fn xa_gtrec_op_name(hn: Val) -> Val {
    if al_truthy(&(xa_str_in(hn, "get", "map-get"))) {
        "get"
    } else if al_truthy(&(xa_str_in(hn, "get-or", "map-get-or"))) {
        "get-or"
    } else if al_truthy(&(xa_str_in(hn, "has", "map-has"))) {
        "has"
    } else if al_truthy(&(xa_str_in(hn, "put", "map-put"))) {
        "put"
    } else if al_truthy(&(xa_str_in(hn, "del", "map-del"))) {
        "del"
    } else if al_truthy(&(xa_str_in(hn, "len", "map-len"))) {
        "len"
    } else if (hn == "map-keys") {
        "keys"
    } else if (hn == "map-merge") {
        "merge"
    } else {
        None
    }
}

/// Arity each record operation takes.
pub fn xa_gtrec_op_arity(op: Val) -> Val {
    if al_truthy(&(xa_str_in(op, "get", "has", "del", "merge"))) {
        2
    } else if al_truthy(&(xa_str_in(op, "get-or", "put"))) {
        3
    } else {
        1
    }
}

/// Keyword name a key's type pins (`"sym::host"` -> `":host"`), else nil.
pub fn xa_gtrec_key_lit(kt: Val, subst: Val) -> Val {
    let d = xa_gtyp_deref(kt, subst);
    if (al_truthy(&(xa_sym_lit_p(d))) &&
        (xa_sym_lit_name(d).len() > 1) &&
        (al_at(xa_sym_lit_name(d), 0) == 58)) {
        xa_sym_lit_name(d)
    } else {
        None
    }
}

/// True for an empty map literal `(make-map)` / `(map)` (unshadowed spelling), the start of a literal chain.
pub fn xa_gtrec_empty_map_expr_p(e: Val) -> Val {
    if pairp(e) {
        if tail(e).is_none() {
            if symbolp(head(e)) {
                xa_str_in(xa_bi_name(head(e).to_string()), "make-map", "map")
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

/// True when a call is a record operation site: a record operation of the right arity whose map argument is a
/// record, or the first `put` of a keyword-key literal chain. `user-p` marks a user definition of the name.
pub fn xa_gtrec_op_site_p(hn: Val, argc: Val, args_orig: Val, arg_vals: Val, user_p: Val, subst: Val) -> Val {
    let op = xa_gtrec_op_name(xa_bi_name(hn));
    if (!op.is_none()) {
        if user_p.is_none() {
            if (argc == xa_gtrec_op_arity(op)) {
                al_or(
                    xa_gtrec_term_p(xa_gtyp_deref(head(arg_vals), subst)),
                    || al_or(
                        (if (op == "merge") { xa_gtrec_term_p(xa_gtyp_deref(nth(1, arg_vals), subst)) } else { None }),
                        || if (op == "put") {
                            if pairp(args_orig) {
                                if al_truthy(&(xa_gtrec_empty_map_expr_p(head(args_orig)))) {
                                    (!(xa_gtrec_key_lit(nth(1, arg_vals), subst)).is_none())
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    )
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

/// Raises a record diagnostic inside function `fn`.
pub fn xa_gtrec_err(state: Val, msg: Val) -> Val {
    panic!("{}", concat("Type error in ", concat(state[0], concat(": ", msg))));
}

/// `record has no key :k (declared keys: ...)`.
pub fn xa_gtrec_no_key(state: Val, k: Val, fields: Val) -> Val {
    xa_gtrec_err(state, concat("record has no key ", concat(k, concat(" (declared keys: ", concat(xa_rec_join_keys(xa_rec_field_keys(fields, None), ""), ")")))))
}

/// Value type of a field read: the field type, nullable when the key is optional.
pub fn xa_gtrec_read_type(f: Val) -> Val {
    if al_truthy(&(nth(1, f))) {
        nth(2, f)
    } else {
        xa_gtyp_mk_opt(nth(2, f))
    }
}

/// Join of every field's read type plus `acc` (`'none` when nothing joined yet); returns `(type . dyn)`.
pub fn xa_gtrec_join_all(fields: Val, acc: Val, dyn_: Val, strict_p: Val) -> Val {
    if fields.is_none() {
        cons((if al_eq(acc, sym("none")) { "nil" } else { acc }), dyn_)
    } else if al_eq(acc, sym("none")) {
        xa_gtrec_join_all(tail(fields), nth(2, head(fields)), dyn_, strict_p)
    } else {
        let jr = xa_gtyp_join2_strict(acc, nth(2, head(fields)), dyn_, strict_p);
        xa_gtrec_join_all(tail(fields), head(jr), tail(jr), strict_p)
    }
}

/// Keyword names of a closed union of keyword singletons (`(or ':a ':b)`), else nil.
pub fn xa_gtrec_key_union(kt: Val, subst: Val) -> Val {
    let d = xa_gtyp_deref(kt, subst);
    let ms = xa_sym_members_gen(d);
    if (al_truthy(&(xa_gtyp_or_p(d))) && pairp(ms)) {
        xa_gtrec_lit_names(ms, None)
    } else {
        None
    }
}

/// Names of singleton members.
pub fn xa_gtrec_lit_names(ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        xa_gtrec_lit_names(tail(ms), cons(xa_sym_lit_name(head(ms)), acc))
    }
}

/// `get` over a union of keys: the join of the named fields' read types; an undeclared member is an error on a
/// rigid record and contributes `nil` on a literal one.
pub fn xa_gtrec_get_union(ks: Val, fv: Val, acc: Val, state: Val, dyn_: Val) -> Val {
    if ks.is_none() {
        cons((if al_eq(acc, sym("none")) { "nil" } else { acc }), dyn_)
    } else {
        let f = xa_gtrec_field(xa_gtrec_f_fields(fv), head(ks));
        let tp = (if (!f.is_none()) { xa_gtrec_read_type(f) } else { (if al_truthy(&(xa_gtrec_f_rigid_p(fv))) { xa_gtrec_no_key(state, head(ks), xa_gtrec_f_fields(fv)) } else { "nil" }) });
        let jr = if al_eq(acc, sym("none")) {
            cons(tp, dyn_)
        } else {
            xa_gtyp_join2_strict(acc, tp, dyn_, true)
        };
        xa_gtrec_get_union(tail(ks), fv, head(jr), state, tail(jr))
    }
}

/// Types `(get r k)` (Section 4.4).
pub fn xa_gtrec_op_get(fv: Val, kt: Val, state: Val, dyn_: Val) -> Val {
    let k = xa_gtrec_key_lit(kt, head(dyn_));
    let ks = (if k.is_none() { xa_gtrec_key_union(kt, head(dyn_)) } else { None });
    let fs = xa_gtrec_f_fields(fv);
    if (!k.is_none()) {
        let f = xa_gtrec_field(fs, k);
        if (!f.is_none()) {
            cons(xa_gtrec_read_type(f), dyn_)
        } else if al_truthy(&(xa_gtrec_f_rigid_p(fv))) {
            xa_gtrec_no_key(state, k, fs)
        } else {
            cons("nil", dyn_)
        }
    } else if (!ks.is_none()) {
        xa_gtrec_get_union(ks, fv, sym("none"), state, dyn_)
    } else if (al_truthy(&(xa_gtrec_f_open(fv))) && al_truthy(&(state[10]))) {
        xa_gtrec_err(state, "dynamic-key read of an open record is any, rejected under --strict-types")
    } else if al_truthy(&(xa_gtrec_f_open(fv))) {
        cons(None, dyn_)
    } else {
        let jr = xa_gtrec_join_all(fs, sym("none"), dyn_, state[10]);
        cons(xa_gtyp_mk_opt(head(jr)), tail(jr))
    }
}

/// Checks that a value of type `vt` fits field type `ft`, returning the updated dyn or nil. `put` and `get-or` carry
/// no runtime guard, so an unchecked value never fits a record-typed field, and an unknown one never fits a type
/// making an effect claim, a named row or a record inside a container (`xa-gtyp-eff-cast-bad-p`).
pub fn xa_gtrec_fits(vt: Val, ft: Val, dyn_: Val) -> Val {
    let d = xa_gtyp_deref(vt, head(dyn_));
    if (d == "__err__") {
        dyn_
    } else if (al_truthy(&(xa_gtrec_top_rec_p(ft, head(dyn_)))) &&
        al_truthy(&(xa_gtrec_uncheck_actual_p(vt, head(dyn_))))) {
        None
    } else if d.is_none() {
        if al_truthy(&(xa_gtyp_eff_cast_bad_p(ft, head(dyn_)))) {
            None
        } else {
            dyn_
        }
    } else {
        let ur = xa_gtyp_compat_one(vt, ft, dyn_);
        if al_truthy(&(head(ur))) {
            tail(ur)
        } else {
            None
        }
    }
}

/// Types `(get-or r k d)` (Section 4.4): presence-based, the default must fit the field's type on a declared record;
/// on an inferred literal record (pre-Wave-T15 map code such as a `'not-found` sentinel) the two types join.
pub fn xa_gtrec_op_get_or(fv: Val, kt: Val, dt: Val, state: Val, dyn_: Val) -> Val {
    let k = xa_gtrec_key_lit(kt, head(dyn_));
    let fs = xa_gtrec_f_fields(fv);
    let dd = xa_gtyp_deref(dt, head(dyn_));
    let sp = state[10];
    if (k.is_none() && al_truthy(&(xa_gtrec_f_open(fv))) && al_truthy(&(sp))) {
        xa_gtrec_err(state, "dynamic-key read of an open record is any, rejected under --strict-types")
    } else if k.is_none() {
        if al_truthy(&(xa_gtrec_f_open(fv))) {
            cons(None, dyn_)
        } else {
            xa_gtrec_join_all(fs, dt, dyn_, sp)
        }
    } else if (xa_gtrec_field(fs, k)).is_none() {
        if al_truthy(&(xa_gtrec_f_rigid_p(fv))) {
            xa_gtrec_no_key(state, k, fs)
        } else {
            cons(dt, dyn_)
        }
    } else {
        let f = xa_gtrec_field(fs, k);
        let ft = nth(2, f);
        let fit = (if (dd == "nil") { dyn_ } else { xa_gtrec_fits(dt, ft, dyn_) });
        if ((nth(1, f)).is_none() && al_truthy(&(xa_gtyp_ja_wash_p(dt, ft, head(dyn_))))) {
            xa_gtyp_join2_strict(xa_gtrec_read_type(f), dt, dyn_, sp)
        } else if (fit.is_none() &&
            xa_gtrec_f_rigid_p(fv).is_none() &&
            (xa_gtyp_eff_cast_bad_p(ft, head(dyn_))).is_none()) {
            xa_gtyp_join2_strict(xa_gtrec_read_type(f), dt, dyn_, sp)
        } else if fit.is_none() {
            xa_gtrec_err(state, concat("default for record key ", concat(k, concat(" expects ", concat(xa_gtyp_fmt_eval(ft, head(dyn_), None), concat(", got ", xa_gtyp_fmt_eval(dt, head(dyn_), None)))))))
        } else if ((dd == "nil") && (nth(1, f)).is_none()) {
            cons(xa_gtyp_mk_opt(ft), fit)
        } else {
            cons(ft, fit)
        }
    }
}

/// `record key :k expects T, got V`.
pub fn xa_gtrec_bad_val(state: Val, k: Val, ft: Val, vt: Val, subst: Val) -> Val {
    xa_gtrec_err(state, concat("record key ", concat(k, concat(" expects ", concat(xa_gtyp_fmt_eval(ft, subst, None), concat(", got ", xa_gtyp_fmt_eval(vt, subst, None)))))))
}

/// Checks `put` of value type `vt` into every named key of a rigid record (a literal or a union key).
pub fn xa_gtrec_put_rigid_keys(ks: Val, fv: Val, vt: Val, state: Val, dyn_: Val) -> Val {
    if ks.is_none() {
        dyn_
    } else {
        let f = xa_gtrec_field(xa_gtrec_f_fields(fv), head(ks));
        if f.is_none() {
            xa_gtrec_no_key(state, head(ks), xa_gtrec_f_fields(fv))
        } else {
            let d1 = xa_gtrec_fits(vt, nth(2, f), dyn_);
            if d1.is_none() {
                xa_gtrec_bad_val(state, head(ks), nth(2, f), vt, head(dyn_))
            } else {
                xa_gtrec_put_rigid_keys(tail(ks), fv, vt, state, d1)
            }
        }
    }
}

/// Map type a literal record widens to once a non-literal key is written: `(map (K join sym) (V join fields))`.
pub fn xa_gtrec_widen_map(fs: Val, kt: Val, vt: Val, dyn_: Val, strict_p: Val) -> Val {
    if al_truthy(&(xa_gtrec_neg_claim_p(fs, head(dyn_)))) {
        panic!("{}", "Type error: a record whose fields make a negative effect claim cannot widen to a map");
    } else {
        let jk = xa_gtyp_join2_strict(kt, "sym", dyn_, strict_p);
        let jv = if al_eq(vt, sym("none")) {
            xa_gtrec_join_all(fs, sym("none"), tail(jk), strict_p)
        } else {
            xa_gtrec_join_all(fs, vt, tail(jk), strict_p)
        };
        cons(vec!["g", "map", vec![head(jk), head(jv)]], tail(jv))
    }
}

/// Types `(put r k v)` (Section 4.4): rigid records keep their type and check the value; literal records grow or
/// replace the field; a non-literal key widens a literal record to a map.
pub fn xa_gtrec_op_put(t0: Val, fv: Val, kt: Val, vt: Val, state: Val, dyn_: Val) -> Val {
    let k = xa_gtrec_key_lit(kt, head(dyn_));
    let ks = (if k.is_none() { xa_gtrec_key_union(kt, head(dyn_)) } else { vec![k] });
    let pv = xa_gtyp_primary_type(vt, head(dyn_));
    if al_truthy(&(xa_gtrec_f_rigid_p(fv))) {
        if ks.is_none() {
            xa_gtrec_err(state, concat("put on a record needs a declared key, got ", xa_gtyp_fmt_eval(kt, head(dyn_), None)))
        } else {
            cons(xa_gtyp_resolve_eval(t0, head(dyn_), None), xa_gtrec_put_rigid_keys(ks, fv, pv, state, dyn_))
        }
    } else if (!k.is_none()) {
        cons(
            xa_gtrec_mk(xa_gtrec_field_put(xa_gtrec_f_fields(fv), k, true, pv, None), nth(1, fv), nth(2, fv), nth(3, fv)),
            dyn_
        )
    } else {
        xa_gtrec_widen_map(xa_gtrec_f_fields(fv), kt, pv, dyn_, state[10])
    }
}

/// Types `(del r k)` (Section 4.4): a rigid record may drop only an optional declared key; a literal record removes
/// the field functionally.
pub fn xa_gtrec_op_del(t0: Val, fv: Val, kt: Val, state: Val, dyn_: Val) -> Val {
    let k = xa_gtrec_key_lit(kt, head(dyn_));
    let fs = xa_gtrec_f_fields(fv);
    let f = (if k.is_none() { None } else { xa_gtrec_field(fs, k) });
    if (k.is_none() && al_truthy(&(xa_gtrec_f_rigid_p(fv)))) {
        xa_gtrec_err(state, concat("del on a record needs a declared key, got ", xa_gtyp_fmt_eval(kt, head(dyn_), None)))
    } else if k.is_none() {
        xa_gtrec_widen_map(fs, kt, sym("none"), dyn_, state[10])
    } else if (f.is_none() && al_truthy(&(xa_gtrec_f_rigid_p(fv)))) {
        xa_gtrec_no_key(state, k, fs)
    } else if f.is_none() {
        cons(t0, dyn_)
    } else if (al_truthy(&(xa_gtrec_f_rigid_p(fv))) && al_eq(nth(1, f), sym("has"))) {
        cons(
            xa_gtrec_mk(xa_gtrec_field_put(fs, k, None, nth(2, f), None), nth(1, fv), nth(2, fv), nth(3, fv)),
            dyn_
        )
    } else if al_truthy(&(xa_gtrec_f_rigid_p(fv))) {
        if al_truthy(&(nth(1, f))) {
            xa_gtrec_err(state, concat("cannot delete required record key ", k))
        } else {
            cons(xa_gtyp_resolve_eval(t0, head(dyn_), None), dyn_)
        }
    } else {
        cons(xa_gtrec_mk(xa_gtrec_field_del(fs, k, None), nth(1, fv), nth(2, fv), nth(3, fv)), dyn_)
    }
}

/// Singleton key types of a field list.
pub fn xa_gtrec_key_types(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        xa_gtrec_key_types(tail(fields), cons(xa_sym_mk(head(head(fields))), acc))
    }
}

/// Types `(map-keys r)`: a closed record lists the closed union of its keys (marked inferred for a literal record,
/// so the Wave-T12 open-dispatch rule applies under a catch-all); an open record lists `any`.
pub fn xa_gtrec_op_keys(fv: Val, dyn_: Val) -> Val {
    if al_truthy(&(xa_gtrec_f_open(fv))) {
        cons(vec!["g", "list", vec![None]], dyn_)
    } else if xa_gtrec_f_fields(fv).is_none() {
        cons("nil", dyn_)
    } else {
        cons(
            vec![
                "g",
                "list",
                vec![
                    xa_gtyp_mk_or_k(
                        xa_gtrec_key_types(xa_gtrec_f_fields(fv), None),
                        (if al_truthy(&(xa_gtrec_f_rigid_p(fv))) { None } else { sym("inf") })
                    )
                ]
            ],
            dyn_
        )
    }
}

/// Merges two closed records' fields (Section 4.4): a key in one side keeps that side's field; in both with a
/// required right field takes the right field; with an optional right field joins both value types and is
/// required iff it is required in either input.
pub fn xa_gtrec_merge_closed(as_: Val, bs: Val, dyn_: Val, acc: Val) -> Val {
    if (as_.is_none() && bs.is_none()) {
        cons(reverse(acc), dyn_)
    } else if (bs.is_none() ||
        ((!as_.is_none()) && al_truthy(&(xa_rec_str_lt(head(head(as_)), head(head(bs))))))) {
        xa_gtrec_merge_closed(tail(as_), bs, dyn_, cons(head(as_), acc))
    } else if (as_.is_none() || al_truthy(&(xa_rec_str_lt(head(head(bs)), head(head(as_)))))) {
        xa_gtrec_merge_closed(as_, tail(bs), dyn_, cons(head(bs), acc))
    } else if al_truthy(&(nth(1, head(bs)))) {
        xa_gtrec_merge_closed(tail(as_), tail(bs), dyn_, cons(head(bs), acc))
    } else {
        let jr = xa_gtyp_join2_strict(nth(2, head(as_)), nth(2, head(bs)), dyn_, true);
        xa_gtrec_merge_closed(tail(as_), tail(bs), tail(jr), cons(vec![head(head(as_)), nth(1, head(as_)), head(jr)], acc))
    }
}

/// Types `(map-merge r1 r2)`: two closed records merge per key; anything else widens to `map`.
pub fn xa_gtrec_op_merge(t1: Val, t2: Val, dyn_: Val) -> Val {
    let d1 = xa_gtyp_deref(t1, head(dyn_));
    let d2 = xa_gtyp_deref(t2, head(dyn_));
    if (al_truthy(&(xa_gtrec_term_p(d1))) &&
        al_truthy(&(xa_gtrec_term_p(d2))) &&
        (xa_gtrec_f_open(xa_gtrec_flat(d1, head(dyn_)))).is_none() &&
        (xa_gtrec_f_open(xa_gtrec_flat(d2, head(dyn_)))).is_none()) {
        let f1 = xa_gtrec_flat(d1, head(dyn_));
        let f2 = xa_gtrec_flat(d2, head(dyn_));
        let mr = xa_gtrec_merge_closed(xa_gtrec_f_fields(f1), xa_gtrec_f_fields(f2), dyn_, None);
        cons(
            xa_gtrec_mk(head(mr), None, None, if (al_truthy(&(xa_gtrec_f_rigid_p(f1))) && al_truthy(&(xa_gtrec_f_rigid_p(f2)))) {
                xa_gtrec_rigid()
            } else {
                xa_gtrec_lit()
            }),
            tail(mr)
        )
    } else {
        xa_gtrec_merge_widen(d1, d2, dyn_)
    }
}

/// `map-merge` result that widens to `map`; a record operand whose fields make a negative effect claim refuses.
pub fn xa_gtrec_merge_widen(d1: Val, d2: Val, dyn_: Val) -> Val {
    if ((al_truthy(&(xa_gtrec_term_p(d1))) &&
            al_truthy(&(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(xa_gtrec_flat(d1, head(dyn_))), head(dyn_))))) ||
        (al_truthy(&(xa_gtrec_term_p(d2))) &&
            al_truthy(&(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(xa_gtrec_flat(d2, head(dyn_))), head(dyn_)))))) {
        panic!("{}", "Type error: a record whose fields make a negative effect claim cannot widen to a map");
    } else {
        cons("map", dyn_)
    }
}

/// Type a unification variable binds to for actual `t1`: a closed literal record (inferred from `(map ':k v ...)`)
/// widens to `(map sym V)` like the map literal it replaces, so generic code over keyword maps (`(pick (map ':a 1)
/// (map ':b 2))`, a fold accumulator) keeps typing as before Wave-T15; declared records and negative claims stay.
pub fn xa_gtrec_bind_widen(t1: Val, subst: Val) -> Val {
    if xa_gtrec_term_p(t1).is_none() {
        t1
    } else {
        let fv = xa_gtrec_flat(t1, subst);
        if (al_truthy(&(xa_gtrec_f_rigid_p(fv))) ||
            al_truthy(&(xa_gtrec_f_open(fv))) ||
            al_truthy(&(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(fv), subst)))) {
            t1
        } else {
            let ct = xa_gtrec_common_type(xa_gtrec_f_fields(fv), subst, sym("none"));
            vec!["g", "map", vec!["sym", (if al_eq(ct, sym("none")) { None } else { ct })]]
        }
    }
}

/// Types a record operation site (`xa-gtrec-op-site-p`); returns `(type . dyn)`. The first `put` of a literal
/// chain `(map ':k v ...)` starts a closed literal record.
pub fn xa_gtrec_op(hn: Val, args_orig: Val, arg_vals: Val, state: Val, dyn_: Val) -> Val {
    let op = xa_gtrec_op_name(xa_bi_name(hn));
    let t0 = xa_gtyp_deref(head(arg_vals), head(dyn_));
    if (op == "merge") {
        xa_gtrec_op_merge(nth(0, arg_vals), nth(1, arg_vals), dyn_)
    } else if ((op == "put") && xa_gtrec_term_p(t0).is_none()) {
        cons(
            xa_gtrec_mk(vec![
                vec![
                    xa_gtrec_key_lit(nth(1, arg_vals), head(dyn_)),
                    true,
                    xa_gtyp_primary_type(nth(2, arg_vals), head(dyn_))
                ]
            ], None, None, xa_gtrec_lit()),
            dyn_
        )
    } else {
        let fv = xa_gtrec_flat(t0, head(dyn_));
        if (op == "get") {
            xa_gtrec_op_get(fv, nth(1, arg_vals), state, dyn_)
        } else if (op == "get-or") {
            xa_gtrec_op_get_or(fv, nth(1, arg_vals), nth(2, arg_vals), state, dyn_)
        } else if (op == "has") {
            cons("bool", dyn_)
        } else if (op == "put") {
            xa_gtrec_op_put(t0, fv, nth(1, arg_vals), nth(2, arg_vals), state, dyn_)
        } else if (op == "del") {
            xa_gtrec_op_del(t0, fv, nth(1, arg_vals), state, dyn_)
        } else if (op == "len") {
            cons("i64", dyn_)
        } else {
            xa_gtrec_op_keys(fv, dyn_)
        }
    }
}

/// `has` narrowing (Section 4.4.1): in the true branch of `(has r ':k)` on a local record `r`, an optional `:k`
/// becomes required (tagged `'has`, so `del` may still drop it). Returns the narrowed type, or nil when nothing narrows.
pub fn xa_gtrec_narrow_has(cur: Val, k: Val, subst: Val) -> Val {
    let d = xa_gtyp_deref(cur, subst);
    if xa_gtrec_term_p(d).is_none() {
        None
    } else {
        let fv = xa_gtrec_flat(d, subst);
        let f = xa_gtrec_field(xa_gtrec_f_fields(fv), k);
        if (f.is_none() || al_truthy(&(nth(1, f)))) {
            None
        } else {
            xa_gtrec_mk(xa_gtrec_field_put(xa_gtrec_f_fields(fv), k, sym("has"), nth(2, f), None), nth(1, fv), nth(2, fv), nth(3, fv))
        }
    }
}

/// Formats the fields of a record for diagnostics (`(:host str) (:timeout :opt i64)`).
pub fn xa_gtrec_fmt_fields(fields: Val, subst: Val, acc: Val) -> Val {
    if fields.is_none() {
        acc
    } else {
        let f = head(fields);
        let s = concat("(", concat(head(f), concat((if al_truthy(&(nth(1, f))) { " " } else { " :opt " }), concat(xa_gtyp_fmt_eval(nth(2, f), subst, None), ")"))));
        xa_gtrec_fmt_fields(tail(fields), subst, (if (acc == "") { s } else { concat(acc, concat(" ", s)) }))
    }
}

/// Surface spelling of a record term (`(record (:host str) (:port i64) &open)`).
pub fn xa_gtrec_fmt(t0: Val, subst: Val) -> Val {
    let fv = xa_gtrec_flat(t0, subst);
    let body = xa_gtrec_fmt_fields(xa_gtrec_f_fields(fv), subst, "");
    let tail_2 = (if (!xa_gtrec_f_row(fv).is_none()) { concat("&open ", xa_gtrec_row_name(xa_gtrec_f_row(fv))) } else { (if al_truthy(&(xa_gtrec_f_open(fv))) { "&open" } else { "" }) });
    concat("(record", concat((if (body == "") { "" } else { concat(" ", body) }), concat((if (tail_2 == "") { "" } else { concat(" ", tail_2) }), ")")))
}

/// First field type mismatch between paired actual/expected field types, as a `record key :k expects ...` message.
pub fn xa_gtrec_why_pairs(as_: Val, es: Val, subst: Val) -> Val {
    if (as_.is_none() || es.is_none()) {
        None
    } else if al_truthy(&(xa_rec_str_lt(head(head(as_)), head(head(es))))) {
        xa_gtrec_why_pairs(tail(as_), es, subst)
    } else if al_truthy(&(xa_rec_str_lt(head(head(es)), head(head(as_))))) {
        xa_gtrec_why_pairs(as_, tail(es), subst)
    } else if (head(xa_gtyp_unify_loop(vec![cons(nth(2, head(as_)), nth(2, head(es)))], subst))).is_none() {
        al_or(
            xa_gtrec_why(nth(2, head(as_)), nth(2, head(es)), subst),
            || concat("record key ", concat(head(head(es)), concat(" expects ", concat(xa_gtyp_fmt_eval(nth(2, head(es)), subst, None), concat(", got ", xa_gtyp_fmt_eval(nth(2, head(as_)), subst, None))))))
        )
    } else {
        xa_gtrec_why_pairs(tail(as_), tail(es), subst)
    }
}

/// First required expected field missing from the actual, or an optional one an open actual cannot rule out.
pub fn xa_gtrec_why_missing(missing: Val, a_open: Val) -> Val {
    if missing.is_none() {
        None
    } else if al_truthy(&(nth(1, head(missing)))) {
        concat("record is missing required key ", head(head(missing)))
    } else if al_truthy(&(a_open)) {
        concat("open record may hold key ", concat(head(head(missing)), " at another type"))
    } else {
        xa_gtrec_why_missing(tail(missing), a_open)
    }
}

/// First expected required key that is only optional in the actual.
pub fn xa_gtrec_why_optreq(as_: Val, es: Val) -> Val {
    if (as_.is_none() || es.is_none()) {
        None
    } else if al_truthy(&(xa_rec_str_lt(head(head(as_)), head(head(es))))) {
        xa_gtrec_why_optreq(tail(as_), es)
    } else if al_truthy(&(xa_rec_str_lt(head(head(es)), head(head(as_))))) {
        xa_gtrec_why_optreq(as_, tail(es))
    } else if (al_truthy(&(nth(1, head(es)))) && (nth(1, head(as_))).is_none()) {
        concat("optional record key ", concat(head(head(as_)), concat(" cannot satisfy required key ", head(head(es)))))
    } else {
        xa_gtrec_why_optreq(tail(as_), tail(es))
    }
}

/// Explanation of why actual record `fa` does not fit expected record `fe`, or nil.
pub fn xa_gtrec_why_rr(fa: Val, fe: Val, subst: Val) -> Val {
    let c = xa_gtrec_cmp(xa_gtrec_f_fields(fa), xa_gtrec_f_fields(fe), true, None, None, None);
    let a_open = xa_gtrec_f_open(fa);
    al_or(
        xa_gtrec_why_optreq(xa_gtrec_f_fields(fa), xa_gtrec_f_fields(fe)),
        || al_or(
            xa_gtrec_why_missing(nth(3, c), a_open),
            || al_or(
                if (xa_gtrec_f_open(fe).is_none() && pairp(nth(2, c))) {
                    concat("closed record does not accept key ", head(head(nth(2, c))))
                } else {
                    None
                },
                || al_or(
                    if (xa_gtrec_f_open(fe).is_none() && al_truthy(&(a_open))) {
                        concat("open record ", concat(xa_gtrec_fmt(xa_gtrec_of_flat(fa), subst), " does not fit a closed record"))
                    } else {
                        None
                    },
                    || al_or(
                        if (pairp(xa_gtrec_f_row(fe)) && (head(xa_gtrec_f_row(fe)) == "tp") && pairp(nth(2, c))) {
                            concat("row ", concat(xa_gtrec_row_name(xa_gtrec_f_row(fe)), concat(" is rigid and absorbs no key; got ", head(head(nth(2, c))))))
                        } else {
                            None
                        },
                        || al_or(
                            xa_gtrec_why_neg_extra(nth(2, c), subst),
                            || xa_gtrec_why_pairs(xa_gtrec_f_fields(fa), xa_gtrec_f_fields(fe), subst)
                        )
                    )
                )
            )
        )
    )
}

/// First extra actual field owing a negative effect claim, which an open expected record or row would forget.
pub fn xa_gtrec_why_neg_extra(extra: Val, subst: Val) -> Val {
    if extra.is_none() {
        None
    } else if al_truthy(&(xa_gtyp_eff_claim_neg_p(nth(2, head(extra)), subst))) {
        concat("record key ", concat(head(head(extra)), " carries a negative effect claim and cannot be forgotten by an open record or row"))
    } else {
        xa_gtrec_why_neg_extra(tail(extra), subst)
    }
}

/// Explanation of a record-related mismatch between an actual and an expected type (or nil when neither side is a
/// record): missing / extra / optional keys, wrong field types, and maps that prove no record key.
pub fn xa_gtrec_why(ta: Val, te: Val, subst: Val) -> Val {
    let a = xa_gtyp_deref(ta, subst);
    let e = xa_gtyp_deref(te, subst);
    if (pairp(e) && (head(e) == "?") && al_truthy(&(xa_gtrec_term_p(xa_gtyp_deref(nth(1, e), subst))))) {
        xa_gtrec_why(a, nth(1, e), subst)
    } else if (al_truthy(&(xa_gtrec_term_p(a))) && al_truthy(&(xa_gtrec_term_p(e)))) {
        xa_gtrec_why_rr(xa_gtrec_flat(a, subst), xa_gtrec_flat(e, subst), subst)
    } else if (al_truthy(&(xa_gtrec_term_p(e))) &&
        pairp(a) &&
        ((head(a) == "g") || (head(a) == "m")) &&
        (nth(1, a) == "map")) {
        concat(xa_gtyp_fmt_eval(a, subst, None), concat(" does not prove the keys of ", xa_gtrec_fmt(e, subst)))
    } else if (al_truthy(&(xa_gtrec_term_p(a))) &&
        al_truthy(&(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(xa_gtrec_flat(a, subst)), subst)))) {
        concat("record ", concat(xa_gtrec_fmt(a, subst), " carries a negative effect claim and cannot widen to a map"))
    } else {
        None
    }
}

/// Raises the precise record mismatch message for an actual/expected pair when one applies (prefixed by the
/// checker's usual `Type error in <fn>:`), else returns nil so the caller raises its generic mismatch.
pub fn xa_gtrec_raise_why(state: Val, ta: Val, te: Val, subst: Val) -> Val {
    let w = xa_gtrec_why(ta, te, subst);
    if w.is_none() {
        None
    } else {
        xa_gtrec_err(state, w)
    }
}

/// Rebinds local `vnm` to its `has`-narrowed record type in `env` (unchanged when nothing narrows).
pub fn xa_gtrec_narrow_has_env(vnm: Val, k: Val, env: Val, dyn_: Val) -> Val {
    let hit = xa_avl_get(vnm, head(env));
    if hit.is_none() {
        env
    } else {
        let nt = xa_gtrec_narrow_has(tail(hit), k, head(dyn_));
        if nt.is_none() {
            env
        } else {
            xa_gtyp_env_put(vnm, nt, env)
        }
    }
}

/// True when `fs` does not statically rule out a tag-5 PTW packed-vector / strbuf container.
// local
fn xa_air_ptw_param_facts_ok_p(fs: Val) -> Val {
    if fs.is_none() {
        true
    } else {
        let f = head(fs);
        if ((f.to_string() == "fix") || (f.to_string() == "non-ptr")) {
            None
        } else if (pairp(f) && (head(f).to_string() == "tag") && pairp(tail(f)) && (!(nth(1, f) == 5))) {
            None
        } else if (pairp(f) && (head(f).to_string() == "kind") && pairp(tail(f))) {
            let k = (nth(1, f)).to_string();
            if ((k == "f64-vec") ||
                (k == "f32-vec") ||
                (k == "i64-vec") ||
                (k == "i32-vec") ||
                (k == "u8-vec") ||
                (k == "strbuf")) {
                xa_air_ptw_param_facts_ok_p(tail(fs))
            } else {
                None
            }
        } else {
            xa_air_ptw_param_facts_ok_p(tail(fs))
        }
    }
}

/// Multi-param PTW helpers shared with `xa_comp_rec.aln`.
pub fn xa_air_ptw_pick_params(params: Val, idx: Val, limit: Val, acc: Val) -> Val {
    if (params.is_none() || (limit <= 0)) {
        reverse(acc)
    } else {
        let p = head(params);
        if ((xa_air_v_param_type(p).to_string() == "val") &&
            al_truthy(&(xa_air_ptw_param_facts_ok_p(xa_air_v_param_facts(p))))) {
            xa_air_ptw_pick_params(tail(params), al_wrap((idx + 1)), al_wrap((limit - 1)), cons(cons(idx, xa_air_v_param_name(p)), acc))
        } else {
            xa_air_ptw_pick_params(tail(params), al_wrap((idx + 1)), limit, acc)
        }
    }
}

pub fn xa_air_ptw_seed_est(plist: Val, sk: Val, acc: Val) -> Val {
    if plist.is_none() {
        acc
    } else {
        xa_air_ptw_seed_est(tail(plist), sk, map_put(acc, tail(head(plist)), sk))
    }
}

// local
fn xa_air_ptw_local_xfer(insts: Val, i: Val, n: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_pwf_op(ins);
        let args = xa_air_inst_args(ins);
        let dst = xa_air_pwf_dst(ins);
        if ((op == "l.copy") || (op == "h.refine")) {
            let v = (if pairp(args) { xa_air_pwf_var(head(args)) } else { None });
            let vk = (if v.is_none() { None } else { st.get(v) });
            let st1 = (if dst.is_none() { st } else { (if vk.is_none() { xa_air_pwf_kill(st, dst) } else { map_put(st, dst, vk) }) });
            xa_air_ptw_local_xfer(insts, al_wrap((i + 1)), n, st1)
        } else if ((op == "call.rt") && al_truthy(&(xa_air_ptw_fbip_rt_p(xa_air_v_callee_name(args))))) {
            let fk = xa_air_pwf_rt_kind(xa_air_v_callee_name(args));
            let v = (if (pairp(args) && pairp(tail(args))) { xa_air_pwf_var(nth(1, args)) } else { None });
            let st1 = if ((!v.is_none()) && al_eq(st.get(v), fk) && (!dst.is_none())) {
                map_put(st, dst, fk)
            } else {
                xa_air_ptw_kill_dsts(xa_air_inst_dsts(ins), st)
            };
            xa_air_ptw_local_xfer(insts, al_wrap((i + 1)), n, st1)
        } else {
            xa_air_ptw_local_xfer(insts, al_wrap((i + 1)), n, xa_air_ptw_kill_dsts(xa_air_inst_dsts(ins), st))
        }
    }
}

// local
fn xa_air_ptw_local_pass(rpo: Val, blocks: Val, preds: Val, deadf: Val, exits: Val, entry_st: Val, strict_p: Val) -> Val {
    if rpo.is_none() {
        exits
    } else {
        let b = head(rpo);
        if deadf.contains_key(b) {
            xa_air_ptw_local_pass(tail(rpo), blocks, preds, deadf, exits, entry_st, strict_p)
        } else {
            let blk = al_vec_ref(blocks, b);
            let es = preds.get(b);
            let bps = xa_air_blk_params(blk);
            let st0 = (if ((b == 0) && es.is_none()) { entry_st } else { (if (b == 0) { tail(xa_air_ptw_join_edges(es, exits, bps, entry_st, HashMap::new(), None, strict_p, deadf)) } else { {
                let jr = xa_air_ptw_join_edges(es, exits, bps, HashMap::new(), HashMap::new(), true, strict_p, deadf);
                xa_air_ptw_merge_params(map_keys(tail(jr)), tail(jr), xa_air_ptw_kill_params(bps, head(jr)))
            } }) });
            let insts = xa_air_blk_insts(blk);
            let st1 = xa_air_ptw_local_xfer(insts, 0, xa_air_v_ninsts(insts), st0);
            xa_air_ptw_local_pass(tail(rpo), blocks, preds, deadf, map_put(exits, b, st1), entry_st, strict_p)
        }
    }
}

// local
fn xa_air_ptw_local_fp(rpo: Val, blocks: Val, preds: Val, deadf: Val, est: Val, exits: Val, prev: Val, rounds: Val) -> Val {
    if (rounds <= 0) {
        None
    } else {
        let nex = xa_air_ptw_local_pass(rpo, blocks, preds, deadf, exits, est, (!prev.is_none()));
        if ((!prev.is_none()) && (nex == prev)) {
            nex
        } else {
            xa_air_ptw_local_fp(rpo, blocks, preds, deadf, est, nex, nex, al_wrap((rounds - 1)))
        }
    }
}

pub fn xa_air_ptw_local_sites_ok_p(rpo: Val, blocks: Val, preds: Val, deadf: Val, sites: Val, plist: Val, sk: Val) -> Val {
    let est = xa_air_ptw_seed_est(plist, sk, HashMap::new());
    let ex = xa_air_ptw_local_fp(rpo, blocks, preds, deadf, est, HashMap::new(), None, 8);
    (if (!ex.is_none()) { xa_air_ptw_sites_ok_p(sites, ex) } else { None })
}

/// Emit chained `(tag==5, subtag==sub, rt_w1d_vec_writable)` guard blocks for each `(pidx . _)` in `plist`.
pub fn xa_air_ptw_wrap_checks(plist: Val, k: Val, bid: Val, wvs: Val, sub: Val, fbref: Val, acc: Val) -> Val {
    if plist.is_none() {
        reverse(acc)
    } else {
        let vp = nth(head(head(plist)), wvs);
        let ks = (if (k == 0) { "" } else { concat("_", k.to_string()) });
        let nxt = if tail(plist).is_none() {
            "ptw_go"
        } else {
            concat("ptw_tg_", (al_wrap((k + 1))).to_string())
        };
        let v_vb = concat("ptw_vb", ks);
        let v_t = concat("ptw_t", ks);
        let v_tc = concat("ptw_tc", ks);
        let v_h = concat("ptw_h", ks);
        let v_st = concat("ptw_st", ks);
        let v_hc = concat("ptw_hc", ks);
        let v_ob = concat("ptw_ob", ks);
        let v_ow = concat("ptw_ow", ks);
        let v_oc = concat("ptw_oc", ks);
        let b_tg = xa_air_mk_blk(
            bid,
            concat("ptw_tg", ks),
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(vec![vec![v_vb, "i64"]], "l.val.bits", vec![vp], None, None, None),
                    xa_air_mk_inst(
                        vec![vec![v_t, "i64"]],
                        "l.and",
                        vec![vec![sym("var"), v_vb], vec![sym("imm-i"), 7]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_tc, "b1"]],
                        "l.eq",
                        vec![vec![sym("var"), v_t], vec![sym("imm-i"), 5]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), v_tc], vec![sym("blk-ref"), concat("ptw_hd", ks), None], fbref],
                None,
                None
            ),
            None
        );
        let b_hd = xa_air_mk_blk(
            al_wrap((bid + 1)),
            concat("ptw_hd", ks),
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(
                        vec![vec![v_h, "i64"]],
                        "l.load",
                        vec![vec![sym("imm-type"), "i64"], vp, vec![sym("imm-i"), -5]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_st, "i64"]],
                        "l.and",
                        vec![vec![sym("var"), v_h], vec![sym("imm-i"), 248]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_hc, "b1"]],
                        "l.eq",
                        vec![vec![sym("var"), v_st], vec![sym("imm-i"), sub]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), v_hc], vec![sym("blk-ref"), concat("ptw_ow", ks), None], fbref],
                None,
                None
            ),
            None
        );
        let b_ow = xa_air_mk_blk(
            al_wrap((bid + 2)),
            concat("ptw_ow", ks),
            None,
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_inst(
                        vec![vec![v_ob, "i64"]],
                        "l.sub",
                        vec![vec![sym("var"), v_vb], vec![sym("imm-i"), 5]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_ow, "i64"]],
                        "call.rt",
                        vec![vec![sym("imm-sym"), "rt_w1d_vec_writable"], vec![sym("var"), v_ob]],
                        None,
                        None,
                        None
                    ),
                    xa_air_mk_inst(
                        vec![vec![v_oc, "b1"]],
                        "l.ne",
                        vec![vec![sym("var"), v_ow], vec![sym("imm-i"), 0]],
                        None,
                        None,
                        None
                    )
                ]
            ),
            xa_air_mk_term(
                "br",
                vec![vec![sym("var"), v_oc], vec![sym("blk-ref"), nxt, None], fbref],
                None,
                None
            ),
            None
        );
        xa_air_ptw_wrap_checks(tail(plist), al_wrap((k + 1)), al_wrap((bid + 3)), wvs, sub, fbref, cons(b_ow, cons(b_hd, cons(b_tg, acc))))
    }
}

/// True when any callee in `cs` is an external tailcall or reaches a candidate already in `ext-tc`.
// local
fn xa_air_ptw_has_ext_tc_p(cs: Val, cands: Val, ro_fns: Val, ext_tc: Val) -> Val {
    if cs.is_none() {
        None
    } else {
        let c = head(cs);
        let tag = head(c);
        let cn = head(tail(c));
        if (ext_tc.contains_key(cn) ||
            (al_eq(tag, sym("tc")) && (!cands.contains_key(cn)) && (!ro_fns.contains_key(cn)))) {
            true
        } else {
            xa_air_ptw_has_ext_tc_p(tail(cs), cands, ro_fns, ext_tc)
        }
    }
}

/// One fixpoint pass marking candidates in `ks` that can exit via an external `tailcall`.
// local
fn xa_air_ptw_ext_tc_step(ks: Val, cands: Val, ro_fns: Val, ext_tc: Val, chg: Val) -> Val {
    if ks.is_none() {
        cons(ext_tc, chg)
    } else {
        let nm = head(ks);
        if ext_tc.contains_key(nm) {
            xa_air_ptw_ext_tc_step(tail(ks), cands, ro_fns, ext_tc, chg)
        } else {
            let r = cands.get(nm);
            if al_truthy(&(xa_air_ptw_has_ext_tc_p(r[5], cands, ro_fns, ext_tc))) {
                xa_air_ptw_ext_tc_step(tail(ks), cands, ro_fns, map_put(ext_tc, nm, true), true)
            } else {
                xa_air_ptw_ext_tc_step(tail(ks), cands, ro_fns, ext_tc, chg)
            }
        }
    }
}

/// Compute the closed set of candidates in `cands` that may transitively exit via an external `tailcall` (fails closed).
pub fn xa_air_ptw_ext_tc_set(cands: Val, ro_fns: Val, ext_tc: Val, rounds: Val) -> Val {
    if (rounds <= 0) {
        cands
    } else {
        let pr = xa_air_ptw_ext_tc_step(map_keys(cands), cands, ro_fns, ext_tc, None);
        if al_truthy(&(tail(pr))) {
            xa_air_ptw_ext_tc_set(cands, ro_fns, head(pr), al_wrap((rounds - 1)))
        } else {
            head(pr)
        }
    }
}

/// Collect all parameter and instruction destination names in `blocks` into map `taken` for fresh SSA naming.
// local
fn xa_air_brs_taken_insts(insts: Val, i: i64, n: i64, taken: Val) -> Val {
    if (i >= n) {
        taken
    } else {
        let ds = xa_air_inst_dsts(xa_air_v_inst_at(insts, i));
        xa_air_brs_taken_insts(insts, al_wrap((i + 1)), n, (if pairp(ds) { xa_air_brs_taken_params(ds, taken) } else { taken }))
    }
}

/// Collect all block parameter and instruction destination names across `blocks[i..nb-1]`.
// local
fn xa_air_brs_taken_blks(blocks: Val, i: i64, nb: i64, taken: Val) -> Val {
    if (i >= nb) {
        taken
    } else {
        let blk = al_vec_ref(blocks, i);
        let t1 = xa_air_brs_taken_params(xa_air_blk_params(blk), taken);
        let insts = xa_air_blk_insts(blk);
        xa_air_brs_taken_blks(blocks, al_wrap((i + 1)), nb, xa_air_brs_taken_insts(insts, 0, xa_air_v_ninsts(insts), t1))
    }
}

/// Insert block parameter names into `taken`.
// local
fn xa_air_brs_taken_params(ps: Val, taken: Val) -> Val {
    if ps.is_none() {
        taken
    } else {
        xa_air_brs_taken_params(tail(ps), map_put(taken, xa_air_v_dst_name(head(ps)), true))
    }
}

/// Build a map from block name to block vector for `blocks[i..nb-1]`.
// local
fn xa_air_brs_blk_map(blocks: Val, i: i64, nb: i64, m: Val) -> Val {
    if (i >= nb) {
        m
    } else {
        let blk = al_vec_ref(blocks, i);
        xa_air_brs_blk_map(blocks, al_wrap((i + 1)), nb, map_put(m, xa_air_blk_name(blk), blk))
    }
}

/// Pick a fresh SSA name `brc_<k>` not in `taken`: returns `(name k1 taken1)`.
// local
fn xa_air_brs_fresh(k: i64, taken: Val) -> Val {
    let nm = concat("brc_", number_to_string(k));
    if taken.contains_key(nm) {
        xa_air_brs_fresh(al_wrap((k + 1)), taken)
    } else {
        vec![nm, al_wrap((k + 1)), map_put(taken, nm, true)]
    }
}

/// True when `op` is a valid typed operand for an `l.select` arm of type `ty` (`val` or `i64`).
// local
fn xa_air_brs_arm_ok_p(op: Val, ty: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    if al_eq(tag, sym("var")) {
        true
    } else if (ty == "i64") {
        al_eq(tag, sym("imm-i"))
    } else if (ty == "val") {
        (al_eq(tag, sym("imm-nil")) || al_eq(tag, sym("imm-t")))
    } else {
        None
    }
}

/// True when `ins` is a pure zero-effect scalar `h.const` (`(i N)`, `nil`, or `t`) safe to hoist into a dominating `br`.
// local
fn xa_air_brs_simple_const_p(ins: Val) -> Val {
    let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    let dsts = xa_air_inst_dsts(ins);
    let args = xa_air_inst_args(ins);
    if (op == "h.const") {
        if xa_air_inst_attrs(ins).is_none() {
            if pairp(dsts) {
                if tail(dsts).is_none() {
                    if pairp(args) {
                        if tail(args).is_none() {
                            {
                                let tag = xa_air_v_op_tag(head(args));
                                (al_eq(tag, sym("imm-i")) || (al_eq(tag, sym("imm-nil")) || al_eq(tag, sym("imm-t"))))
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

/// Replace occurrences of `(var old-nm)` with `(var new-nm)` across jump argument list `args`.
// local
fn xa_air_brs_subst_args(args: Val, old_nm: Val, new_nm: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        xa_air_brs_subst_args(tail(args), old_nm, new_nm, cons(
            if (al_truthy(&(xa_air_opt_licm_var_p(a))) && (xa_air_v_op_arg1(a) == old_nm)) {
                vec![sym("var"), new_nm]
            } else {
                a
            },
            acc
        ))
    }
}

/// Count occurrences of `(var nm)` inside operand list `ops` (Stage-0 tail-only worklist).
// local
fn xa_air_brs_count_in_ops(ops: Val, nm: Val, acc: i64) -> i64 {
    if ops.is_none() {
        acc
    } else {
        let a = head(ops);
        let t0 = xa_air_v_op_tag(a);
        if (al_eq(t0, sym("var")) && (xa_air_v_op_arg1(a) == nm)) {
            xa_air_brs_count_in_ops(tail(ops), nm, al_wrap((acc + 1)))
        } else if al_eq(t0, sym("blk-ref")) {
            xa_air_brs_count_in_ops(xa_append_fast(nth(2, a), tail(ops)), nm, acc)
        } else if al_eq(t0, sym("sw-arm")) {
            xa_air_brs_count_in_ops(cons(nth(2, a), tail(ops)), nm, acc)
        } else {
            xa_air_brs_count_in_ops(tail(ops), nm, acc)
        }
    }
}

/// Accumulate total SSA variable use counts across operand list `ops` into `uses-m` (Stage-0 tail-only worklist).
// local
fn xa_air_brs_add_uses_ops(ops: Val, uses_m: Val) -> Val {
    if ops.is_none() {
        uses_m
    } else {
        let a = head(ops);
        let t0 = xa_air_v_op_tag(a);
        if al_eq(t0, sym("var")) {
            let nm = xa_air_v_op_arg1(a);
            let c = uses_m.get(nm);
            xa_air_brs_add_uses_ops(tail(ops), map_put(uses_m, nm, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
        } else if al_eq(t0, sym("blk-ref")) {
            xa_air_brs_add_uses_ops(xa_append_fast(nth(2, a), tail(ops)), uses_m)
        } else if al_eq(t0, sym("sw-arm")) {
            xa_air_brs_add_uses_ops(cons(nth(2, a), tail(ops)), uses_m)
        } else {
            xa_air_brs_add_uses_ops(tail(ops), uses_m)
        }
    }
}

/// Accumulate SSA variable uses across instructions `insts[i..n-1]`.
// local
fn xa_air_brs_add_uses_insts(insts: Val, i: i64, n: i64, uses_m: Val) -> Val {
    if (i >= n) {
        uses_m
    } else {
        xa_air_brs_add_uses_insts(insts, al_wrap((i + 1)), n, xa_air_brs_add_uses_ops(xa_air_inst_args(xa_air_v_inst_at(insts, i)), uses_m))
    }
}

/// Build a function-wide map from SSA variable name to total use count across `blocks[i..nb-1]`.
// local
fn xa_air_brs_count_uses_blks(blocks: Val, i: i64, nb: i64, uses_m: Val) -> Val {
    if (i >= nb) {
        uses_m
    } else {
        let blk = al_vec_ref(blocks, i);
        let insts = xa_air_blk_insts(blk);
        let u1 = xa_air_brs_add_uses_insts(insts, 0, xa_air_v_ninsts(insts), uses_m);
        let tm = xa_air_blk_term(blk);
        xa_air_brs_count_uses_blks(blocks, al_wrap((i + 1)), nb, (if tm.is_none() { u1 } else { xa_air_brs_add_uses_ops(xa_air_term_args(tm), u1) }))
    }
}

/// Resolve branch target `bref` through at most one 0-param non-handler empty or 1-const `(jump J ...)` block,
/// refusing to bypass any 1-const block whose defined SSA value is referenced outside its own jump args.
/// Returns `(target-name hoisted-insts jump-args k1 taken1)`.
// local
fn xa_air_brs_resolve_arm(bref: Val, blk_name: Val, bmap: Val, uses_m: Val, k: i64, taken: Val) -> Val {
    let tgt = nth(1, bref);
    let args = nth(2, bref);
    let b = (if (args.is_none() && (!(tgt == blk_name))) { bmap.get(tgt) } else { None });
    let tm = (if b.is_none() { None } else { xa_air_blk_term(b) });
    let tas = (if tm.is_none() { None } else { xa_air_term_args(tm) });
    if ((!b.is_none()) &&
        xa_air_blk_params(b).is_none() &&
        (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(b), "handler"))))) &&
        (!tm.is_none()) &&
        (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "jump") &&
        pairp(tas) &&
        tail(tas).is_none() &&
        pairp(head(tas)) &&
        al_eq(head(head(tas)), sym("blk-ref")) &&
        (!(nth(1, head(tas)) == tgt)) &&
        (!(nth(1, head(tas)) == blk_name))) {
        let jref = head(tas);
        let jnm = nth(1, jref);
        let jargs = nth(2, jref);
        let insts = xa_air_blk_insts(b);
        let ni = xa_air_v_ninsts(insts);
        if (ni == 0) {
            vec![jnm, None, jargs, k, taken]
        } else if ((ni == 1) && al_truthy(&(xa_air_brs_simple_const_p(xa_air_v_inst_at(insts, 0))))) {
            let ins0 = xa_air_v_inst_at(insts, 0);
            let d0 = head(xa_air_inst_dsts(ins0));
            let old_nm = xa_air_v_dst_name(d0);
            let tot_u = {
                let u = uses_m.get(old_nm);
                if u.is_none() {
                    0
                } else {
                    u
                }
            };
            let j_u = xa_air_brs_count_in_ops(jargs, old_nm, 0);
            if (!(tot_u == j_u)) {
                vec![tgt, None, args, k, taken]
            } else {
                let fr = xa_air_brs_fresh(k, taken);
                let nm = nth(0, fr);
                let cins = xa_air_mk_inst(
                    vec![cons(nm, tail(d0))],
                    "h.const",
                    xa_air_inst_args(ins0),
                    xa_air_inst_facts(ins0),
                    xa_air_inst_src(ins0),
                    None
                );
                let nargs = xa_air_brs_subst_args(jargs, old_nm, nm, None);
                vec![jnm, vec![cins], nargs, nth(1, fr), nth(2, fr)]
            }
        } else {
            vec![tgt, None, args, k, taken]
        }
    } else {
        vec![tgt, None, args, k, taken]
    }
}

/// True when `fs` is a single `fix` fact list (`'(fix)` or `'("fix")`).
// local
fn xa_air_brs_fix_only_p(fs: Val) -> Val {
    (pairp(fs) && (tail(fs).is_none() && (head(fs).to_string() == "fix")))
}

/// True when `op` is a `var` in `fix-m` (freshly hoisted `h.const (i N)` with `fix` fact).
// local
fn xa_air_brs_is_fix_op_p(op: Val, fix_m: Val) -> Val {
    if al_truthy(&(xa_air_opt_licm_var_p(op))) {
        fix_m.contains_key(xa_air_v_op_arg1(op))
    } else {
        None
    }
}

/// Record hoisted `(h.const (i N))` var names into `fix-m` so `l.select` safely preserves `(facts fix)`.
// local
fn xa_air_brs_mark_fix(cinsts: Val, fix_m: Val) -> Val {
    if cinsts.is_none() {
        fix_m
    } else {
        let ins = head(cinsts);
        let a0 = head(xa_air_inst_args(ins));
        let nm = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
        xa_air_brs_mark_fix(tail(cinsts), if (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
                al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "fix")))) {
            map_put(fix_m, nm, true)
        } else {
            fix_m
        })
    }
}

/// Match `(tps, targs, fargs)` of a same-target `br cond (T targs) (T fargs)` into `(sels rargs k taken)` or nil.
// local
fn xa_air_brs_match(cond_op: Val, tps: Val, targs: Val, fargs: Val, ndiff: i64, k: i64, taken: Val, fix_m: Val, sels: Val, rargs: Val) -> Val {
    if (tps.is_none() && targs.is_none() && fargs.is_none()) {
        vec![reverse(sels), reverse(rargs), k, taken]
    } else if (tps.is_none() || targs.is_none() || fargs.is_none()) {
        None
    } else if (head(targs) == head(fargs)) {
        xa_air_brs_match(cond_op, tail(tps), tail(targs), tail(fargs), ndiff, k, taken, fix_m, sels, cons(head(targs), rargs))
    } else if (ndiff >= 2) {
        None
    } else {
        let p = head(tps);
        let ty = xa_air_opt_licm_opstr(nth(1, p));
        let pfs = (if (xa_list_len(p) >= 3) { nth(2, p) } else { None });
        let ta = head(targs);
        let fa = head(fargs);
        let both_fix = if (ty == "val") {
            if al_truthy(&(xa_air_brs_is_fix_op_p(ta, fix_m))) {
                xa_air_brs_is_fix_op_p(fa, fix_m)
            } else {
                None
            }
        } else {
            None
        };
        let facts_ok = if pfs.is_none() {
            true
        } else {
            (if al_truthy(&(both_fix)) { xa_air_brs_fix_only_p(pfs) } else { None })
        };
        if (al_truthy(&(facts_ok)) &&
            ((ty == "val") || (ty == "i64")) &&
            al_truthy(&(xa_air_brs_arm_ok_p(ta, ty))) &&
            al_truthy(&(xa_air_brs_arm_ok_p(fa, ty)))) {
            let fr = xa_air_brs_fresh(k, taken);
            let nm = nth(0, fr);
            let sfs = (if al_truthy(&(both_fix)) { vec!["fix"] } else { None });
            let ins = xa_air_mk_inst(vec![vec![nm, ty]], "l.select", vec![cond_op, ta, fa], sfs, None, None);
            xa_air_brs_match(cond_op, tail(tps), tail(targs), tail(fargs), al_wrap((ndiff + 1)), nth(1, fr), nth(2, fr), fix_m, cons(ins, sels), cons(vec![sym("var"), nm], rargs))
        } else {
            None
        }
    }
}

/// Append a small list of `h.const`/`l.select` instructions onto `insts` (vector).
// local
fn xa_air_brs_append_insts(insts: Val, extra: Val) -> Val {
    if extra.is_none() {
        insts
    } else {
        let n = xa_air_v_ninsts(insts);
        let lst = xa_air_brs_insts_to_list(insts, 0, n, None);
        xa_air_list_to_vec(xa_append_fast(lst, extra))
    }
}

/// Convert instruction vector `insts[i..n-1]` into a list.
// local
fn xa_air_brs_insts_to_list(insts: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_air_brs_insts_to_list(insts, al_wrap((i + 1)), n, cons(xa_air_v_inst_at(insts, i), acc))
    }
}

/// Rewrite same-target and 1-const-diamond `(br c T E)` blocks in `blocks[i..nb-1]` to `l.select` + `(jump (J r...))`.
/// Same-target `(br c T T)` folds directly to `T` without bypassing `T` (preserving SSA defs inside `T`).
// local
fn xa_air_brs_rewrite_blks(blocks: Val, i: i64, nb: i64, bmap: Val, uses_m: Val, k: i64, taken: Val, acc: Val, changed: Val) -> Val {
    if (i >= nb) {
        cons(changed, xa_air_list_to_vec(reverse(acc)))
    } else {
        let blk = al_vec_ref(blocks, i);
        let bnm = xa_air_blk_name(blk);
        let term = xa_air_blk_term(blk);
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        let is_br = if (!term.is_none()) {
            if (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "br") {
                if (xa_list_len(targs) == 3) {
                    if al_truthy(&(xa_air_opt_licm_var_p(nth(0, targs)))) {
                        (
                            pairp(nth(1, targs)) &&
                            (
                                al_eq(head(nth(1, targs)), sym("blk-ref")) &&
                                (pairp(nth(2, targs)) && al_eq(head(nth(2, targs)), sym("blk-ref")))
                            )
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
        };
        let raw_same = (if al_truthy(&(is_br)) { (nth(1, nth(1, targs)) == nth(1, nth(2, targs))) } else { None });
        let r1 = (if (!al_truthy(&(is_br))) { None } else { (if al_truthy(&(raw_same)) { vec![nth(1, nth(1, targs)), None, nth(2, nth(1, targs)), k, taken] } else { xa_air_brs_resolve_arm(nth(1, targs), bnm, bmap, uses_m, k, taken) }) });
        let r2 = (if (!al_truthy(&(is_br))) { None } else { (if al_truthy(&(raw_same)) { vec![nth(1, nth(2, targs)), None, nth(2, nth(2, targs)), k, taken] } else { xa_air_brs_resolve_arm(nth(2, targs), bnm, bmap, uses_m, nth(3, r1), nth(4, r1)) }) });
        let same_j = if al_truthy(&(is_br)) {
            ((nth(0, r1) == nth(0, r2)) && (!(nth(0, r1) == bnm)))
        } else {
            None
        };
        let tblk = (if al_truthy(&(same_j)) { bmap.get(nth(0, r1)) } else { None });
        let tblk_ok = (
            (!tblk.is_none()) &&
            (!(al_truthy(&(xa_air_opt_tags_has_p(xa_air_blk_attrs(tblk), "handler")))))
        );
        let fix_m = if (!al_truthy(&(tblk_ok))) {
            HashMap::new()
        } else {
            xa_air_brs_mark_fix(nth(1, r2), xa_air_brs_mark_fix(nth(1, r1), HashMap::new()))
        };
        let m = if (!al_truthy(&(tblk_ok))) {
            None
        } else {
            xa_air_brs_match(nth(0, targs), xa_air_blk_params(tblk), nth(2, r1), nth(2, r2), 0, nth(3, r2), nth(4, r2), fix_m, None, None)
        };
        if m.is_none() {
            xa_air_brs_rewrite_blks(blocks, al_wrap((i + 1)), nb, bmap, uses_m, k, taken, cons(blk, acc), changed)
        } else {
            let extra = xa_append_fast(nth(1, r1), xa_append_fast(nth(1, r2), nth(0, m)));
            let ninsts = xa_air_brs_append_insts(xa_air_blk_insts(blk), extra);
            let nterm = xa_air_opt_loop_jump(vec![sym("blk-ref"), nth(0, r1), nth(1, m)]);
            let nblk = xa_air_mk_blk(xa_air_blk_id(blk), bnm, xa_air_blk_params(blk), ninsts, nterm, xa_air_blk_attrs(blk));
            xa_air_brs_rewrite_blks(blocks, al_wrap((i + 1)), nb, bmap, uses_m, nth(2, m), nth(3, m), cons(nblk, acc), true)
        }
    }
}

/// Fast O(nb) zero-allocation pre-check: true iff `blocks[i..nb-1]` contains at least one `br` terminator.
// local
fn xa_air_brs_has_br_p(blocks: Val, i: i64, nb: i64) -> bool {
    if (i >= nb) {
        None
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blocks, i));
        if ((!tm.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(tm)) == "br")) {
            true
        } else {
            xa_air_brs_has_br_p(blocks, al_wrap((i + 1)), nb)
        }
    }
}

/// Bounded fixpoint driver collapsing cascading same-target and 1-const-diamond branches to `l.select` + `jump`.
// local
fn xa_air_opt_br_select_loop(fn_: Val, rem: i64, any_chg: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    if ((rem <= 0) || (nb < 2) || (!(al_truthy(&(xa_air_brs_has_br_p(blocks, 0, nb)))))) {
        cons(any_chg, fn_)
    } else {
        let bmap = xa_air_brs_blk_map(blocks, 0, nb, HashMap::new());
        let uses_m = xa_air_brs_count_uses_blks(blocks, 0, nb, HashMap::new());
        let taken = xa_air_brs_taken_blks(blocks, 0, nb, xa_air_brs_taken_params(xa_air_fn_params(fn_), HashMap::new()));
        let res = xa_air_brs_rewrite_blks(blocks, 0, nb, bmap, uses_m, 0, taken, None, None);
        if al_truthy(&(head(res))) {
            xa_air_opt_br_select_loop(xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(fn_, tail(res))), al_wrap((rem - 1)), true)
        } else {
            cons(any_chg, fn_)
        }
    }
}

/// Same-target and 1-const-diamond `br` -> `l.select` + `jump` if-conversion so `cmp + l.select` fuses to `cmovcc`/`csel`/`select`.
pub fn xa_air_opt_br_select_fn(fn_: Val) -> Val {
    let r1 = xa_air_opt_br_select_loop(fn_, 6, None);
    if (!al_truthy(&(head(r1)))) {
        tail(r1)
    } else {
        tail(xa_air_opt_br_select_loop(xa_air_opt_l_fn_core(tail(r1)), 2, None))
    }
}

/// Regression test for `xa-air-opt-br-select-fn` 1-const-diamond if-conversion, `(facts fix)` preservation,
/// and SSA dominance preservation on same-target `(br c arm arm)` where `arm` defines a value used in `join`.
pub fn xa_air_opt_st_r1_brs_check() -> Val {
    let src = concat("(air-module r1_brs_st\n", "  (func f_brs ((b i64)) -> (val)\n", "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c thn els))\n", "    (block thn () (= (v1 val) (h.const (i 1000)) (facts fix)) (jump join v1))\n", "    (block els () (= (v2 val) (h.const (i 1800)) (facts fix)) (jump join v2))\n", "    (block join ((r val (fix))) (ret r)))\n", "  (func f_brs_dom ((b i64)) -> (val)\n", "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c arm arm))\n", "    (block arm () (= (x val) (h.const (i 1000)) (facts fix)) (jump join))\n", "    (block join () (ret x))))\n");
    let pr = xa_air_parse_str(src);
    let m0 = (if al_truthy(&(xa_air_err_p(pr))) { None } else { tail(pr) });
    let fn0 = (if m0.is_none() { None } else { xa_air_opt_st_find_fn(m0, "f_brs") });
    let fn1 = (if fn0.is_none() { None } else { xa_air_opt_br_select_fn(fn0) });
    let fd0 = (if m0.is_none() { None } else { xa_air_opt_st_find_fn(m0, "f_brs_dom") });
    let fd1 = (if fd0.is_none() { None } else { xa_air_opt_br_select_fn(fd0) });
    let m1 = if (fn1.is_none() || fd1.is_none()) {
        None
    } else {
        xa_air_mk_mod(xa_air_mod_name(m0), xa_air_mod_data(m0), vec![fn1, fd1], xa_air_mod_attrs(m0))
    };
    xa_air_opt_st_check(
        if (!m1.is_none()) {
            if al_truthy(&(head(xa_air_verify_mod_opts(m1, true)))) {
                (
                    (xa_air_opt_st_count_op(fn1, "l.select") == 1) &&
                    ((xa_air_fn_blocks(fn1).len() == 1) && (xa_air_opt_st_count_op(fd1, "h.const") == 1))
                )
            } else {
                None
            }
        } else {
            None
        },
        "r1-brs-const-diamond-fix"
    )
}

