// [Alien pure view (rust) | 46 fns, 0 structs | 0 effectful]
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

/// Recognize a singleton symbol literal in type position (the reader delivers `'ok` as `(quote ok)`),
/// the type whose only inhabitant is that symbol; `'nil` and `'t` stay literals, never types.
pub fn xar_t12_sym_lit_p(ty: Val) -> bool {
    if pairp(ty) {
        if al_truthy(&(xar_proper_list_p(ty))) {
            (
                pairp(tail(ty)) &&
                (
                    tail(tail(ty)).is_none() &&
                    (
                        symbolp(head(ty)) &&
                        (
                            (!head(ty).is_none()) &&
                            (
                                (!(al_eq(head(ty), true))) &&
                                (
                                    (head(ty).to_string() == "quote") &&
                                    (symbolp(head(tail(ty))) && ((!head(tail(ty)).is_none()) && (!(al_eq(head(tail(ty)), true)))))
                                )
                            )
                        )
                    )
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Case-normalized member name of a singleton symbol literal, since Alien symbols are
/// case-insensitive and every target spells the member in one canonical casing.
pub fn xar_t12_sym_lit_name(ty: Val) -> String {
    string_downcase(head(tail(ty)).to_string())
}

/// Walk a flattened union's alternatives, giving up as soon as one is not a singleton symbol literal
/// so a mixed union such as `(or 'ok str)` still renders member by member.
// local
fn xar_t12_sym_names_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(xs) && al_truthy(&(xar_t12_sym_lit_p(head(xs))))) {
        xar_t12_sym_names_loop(tail(xs), cons(xar_t12_sym_lit_name(head(xs)), acc))
    } else {
        None
    }
}

/// Member names of a closed union whose every alternative is a singleton, nil otherwise.
pub fn xar_t12_sym_union_names(xs: Val) -> Val {
    if al_truthy(&(xar_proper_list_p(xs))) {
        xar_t12_sym_names_loop(xs, None)
    } else {
        None
    }
}

/// Join member names back into their Alien spelling (`'get | 'post`) for the targets that keep the
/// closed member list in a provenance comment.
// local
fn xar_t12_sym_tick_join(names: Val, acc: Val) -> Val {
    if names.is_none() {
        string_join(reverse(acc), " | ")
    } else {
        xar_t12_sym_tick_join(tail(names), cons(concat("'", head(names)), acc))
    }
}

/// `/* 'get | 'post */` provenance comment appended by Rust, Go and C++20, sanitized against block-comment breakout.
pub fn xar_t12_sym_cmt(names: Val) -> String {
    concat(" /* ", xar_cpp_sanitize_comment(xar_t12_sym_tick_join(names, None), true), " */")
}

/// Join member names as double-quoted string literals, the shape Python `Literal[...]` and the
/// TypeScript/JavaScript literal unions both need.
// local
fn xar_t12_sym_quoted_join(names: Val, sep: String, acc: Val) -> Val {
    if names.is_none() {
        string_join(reverse(acc), sep)
    } else {
        xar_t12_sym_quoted_join(tail(names), sep, cons(xar_escape_str(head(names)), acc))
    }
}

/// Render a closed singleton union for Python (`Literal[...]`), TypeScript and JavaScript (literal
/// string unions, matching how both already spell `sym`) or Rust (`Symbol` plus the member comment).
pub fn xar_t12_sym_union_str(names: Val, lang: String) -> String {
    if (lang == "py") {
        concat("Literal[", xar_t12_sym_quoted_join(names, ", ", None), "]")
    } else if (lang == "ts") {
        xar_t12_sym_quoted_join(names, " | ", None)
    } else if (lang == "js") {
        if tail(names).is_none() {
            xar_t12_sym_quoted_join(names, " | ", None)
        } else {
            concat("(", xar_t12_sym_quoted_join(names, " | ", None), ")")
        }
    } else {
        concat("Symbol", xar_t12_sym_cmt(names))
    }
}

/// Go and C++20 both model an Alien symbol as `AlSym`, so a closed singleton union keeps that type
/// and carries its member list in a comment.
pub fn xar_t12_sym_union_alsym(names: Val) -> String {
    concat("AlSym", xar_t12_sym_cmt(names))
}

/// Erlang is the one target whose type language carries singleton symbols natively: a closed union of
/// singletons is an atom union in its `-type` / `-spec`.
pub fn xar_t12_sym_union_erl(names: Val, kw: Val, acc: Val) -> String {
    if names.is_none() {
        string_join(reverse(acc), " | ")
    } else {
        xar_t12_sym_union_erl(tail(names), kw, cons(xar_erl_atom_ident(head(names), kw), acc))
    }
}

/// Recognize a declared header length variable in a vector annotation's length slot: a bare symbol
/// the enclosing generic header introduced, as opposed to today's integer literal length.
pub fn xar_t12_len_var_p(x: Val, stbl: Val, tpset: Val) -> bool {
    if symbolp(x) {
        if (!x.is_none()) {
            if (!(al_eq(x, true))) {
                {
                    let nm = string_downcase(x.to_string());
                    if ((!tpset.is_none()) && tpset.contains_key(nm)) {
                        true
                    } else {
                        xar_all_tparams_has_p(nm, stbl)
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

/// Symbolic or compound linear length of `(vec T L)` / `(pvec T L)`, or "" when none.
pub fn xar_t12_vec_tail_len_sym(args: Val, stbl: Val, tpset: Val) -> String {
    if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        let slot = head(tail(args));
        if al_truthy(&(xar_t12_len_var_p(slot, stbl, tpset))) {
            slot.to_string()
        } else if al_truthy(&(xar_t21_compound_len_p(slot, stbl, tpset))) {
            xar_t21_len_raw_str(slot)
        } else {
            ""
        }
    } else {
        ""
    }
}

/// Symbolic or compound linear length of a packed `(f64-vec L)`-style annotation, or "" when none.
pub fn xar_t12_prim_vec_len_sym(args: Val, stbl: Val, tpset: Val) -> String {
    if (pairp(args) && tail(args).is_none()) {
        let slot = head(args);
        if al_truthy(&(xar_t12_len_var_p(slot, stbl, tpset))) {
            slot.to_string()
        } else if al_truthy(&(xar_t21_compound_len_p(slot, stbl, tpset))) {
            xar_t21_len_raw_str(slot)
        } else {
            ""
        }
    } else {
        ""
    }
}

/// `/* len=N */` provenance comment for a symbolic length, sanitized against block-comment breakout.
pub fn xar_t12_len_cmt_s(s: String) -> String {
    concat(" /* len=", xar_cpp_sanitize_comment(s, true), " */")
}

/// Comment spelling of a symbolic or compound vector length, pascal-casing variable identifiers while keeping compound forms intact.
pub fn xar_t12_len_ident(s: String, kw: Val) -> String {
    xar_t21_len_ident(s, kw)
}

/// Python, JavaScript, TypeScript and Rust spelling of a vector whose length is a header length
/// variable: erasable everywhere, so only the provenance tag each target can carry survives.
pub fn xar_t12_sym_len_str(base: String, elem: String, ts_arr: String, slen: String, lang: String, packed: bool) -> String {
    let unsized_ = (if al_truthy(&(packed)) { base } else { concat("Vec<", elem, ">") });
    if (lang == "py") {
        concat("Annotated[", (if al_truthy(&(packed)) { base } else { concat("list[", elem, "]") }), ", ", xar_escape_str(slen), "]")
    } else if (lang == "js") {
        if al_truthy(&(packed)) {
            base
        } else {
            concat("Array<", elem, ">")
        }
    } else if (lang == "ts") {
        concat((if al_truthy(&(packed)) { base } else { ts_arr }), xar_t12_len_cmt_s(slen))
    } else {
        concat(unsized_, xar_t12_len_cmt_s(slen))
    }
}

/// Signature forms of a declaration (its parameter list and any `-> R`), the only places a length
/// variable may be used, so a same-named body local can never be mistaken for one.
// local
fn xar_t12_sig_forms(form: Val) -> Val {
    if (!(pairp(tail(form)) && pairp(tail(tail(form))))) {
        None
    } else {
        let params = head(tail(tail(form)));
        let rest = tail(tail(tail(form)));
        let has_ret = (pairp(rest) && (symbolp(head(rest)) && (al_eq(head(rest), sym("->")) && pairp(tail(rest)))));
        if al_truthy(&(has_ret)) {
            vec![params, head(tail(rest))]
        } else {
            vec![params]
        }
    }
}

/// Split a form into its length slot (nil when it is not a length-indexed vector) and the subforms
/// still to walk, so `(f64-vec N)` and `(f64-vec (+ M N))` never file length variables as ordinary type uses.
// local
fn xar_t12_split_len_slot(f: Val) -> Val {
    let (_isb, hn) = xar_strip_bang(string_downcase(head(f).to_string()));
    let args = tail(f);
    if (al_truthy(&(xar_prim_vec_head_p(hn))) &&
        pairp(args) &&
        tail(args).is_none() &&
        (symbolp(head(args)) || al_truthy(&(xar_t21_len_shape_p(head(args)))))) {
        (head(args), None)
    } else if (((hn == "vec") || (hn == "pvec")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        tail(tail(args)).is_none() &&
        (symbolp(head(tail(args))) || al_truthy(&(xar_t21_len_shape_p(head(tail(args))))))) {
        (head(tail(args)), vec![head(args)])
    } else {
        (None, f)
    }
}

/// Collect the lowercased symbols a signature uses as a vector length and the ones it uses anywhere
/// else, the two sets that separate a length variable from an ordinary type variable.
// local
fn xar_t12_scan_loop(stk: Val, lens: Val, others: Val) -> Val {
    if stk.is_none() {
        (lens, others)
    } else {
        let f = head(stk);
        let rem = tail(stk);
        if (symbolp(f) && (!f.is_none()) && (!(al_eq(f, true)))) {
            xar_t12_scan_loop(rem, lens, map_put(others, string_downcase(f.to_string()), true))
        } else if (!(pairp(f) &&
            al_truthy(&(xar_proper_list_p(f))) &&
            symbolp(head(f)) &&
            (!head(f).is_none()) &&
            (!(al_eq(head(f), true))))) {
            xar_t12_scan_loop((if pairp(f) { xar_push_list_rev(f, rem) } else { rem }), lens, others)
        } else {
            let (lslot, subs) = xar_t12_split_len_slot(f);
            xar_t12_scan_loop(xar_push_list_rev(subs, rem), (if lslot.is_none() { lens } else { (if symbolp(lslot) { map_put(lens, string_downcase(lslot.to_string()), true) } else { xar_t21_collect_len_vars(lslot, lens) }) }), others)
        }
    }
}

/// Keep the header parameters that occur only in length slots, in declaration order.
// local
fn xar_t12_pick_len_tps(tps: Val, lens: Val, others: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else if (lens.contains_key(head(tps)) && (!others.contains_key(head(tps)))) {
        xar_t12_pick_len_tps(tail(tps), lens, others, cons(head(tps), acc))
    } else {
        xar_t12_pick_len_tps(tail(tps), lens, others, acc)
    }
}

/// Drop a declaration's length variables from the generic parameter list a target renders.
pub fn xar_t12_strip_len_tps(tps: Val, lens: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else if al_truthy(&(xar_str_in_list_p(head(tps), lens))) {
        xar_t12_strip_len_tps(tail(tps), lens, acc)
    } else {
        xar_t12_strip_len_tps(tail(tps), lens, cons(head(tps), acc))
    }
}

/// Length variables of a declaration: the value type parameters it uses only as a vector length, an
/// erasable annotation Rust and Go could never infer at a call site if it stayed a generic parameter.
pub fn xar_t12_len_tparams(form: Val, tps: Val) -> Val {
    if tps.is_none() {
        None
    } else {
        let (lens, others) = xar_t12_scan_loop(xar_t12_sig_forms(form), HashMap::new(), HashMap::new());
        xar_t12_pick_len_tps(tps, lens, others, None)
    }
}

/// Re-admit erased length variables to the scoped type-parameter set, so `(f64-vec N)` still resolves
/// its length while no target declares `N` as a generic parameter.
// local
fn xar_t12_tpset_lens_loop(lens: Val, m: Val) -> Val {
    if lens.is_none() {
        m
    } else {
        xar_t12_tpset_lens_loop(tail(lens), (if m.contains_key(head(lens)) { m } else { map_put(m, head(lens), head(lens)) }))
    }
}

/// Scoped type-parameter set extended with a declaration's erased length variables.
pub fn xar_t12_tpset_with_lens(tpset: Val, lens: Val) -> Val {
    if lens.is_none() {
        tpset
    } else {
        xar_t12_tpset_lens_loop(lens, (if tpset.is_none() { HashMap::new() } else { tpset }))
    }
}

/// Atomic bases a refinement may constrain: the primitive types that take no type arguments.
pub fn xar_t12_atomic_base_p(nm: String) -> bool {
    (
        (nm == "i64") ||
        (
            (nm == "int") ||
            (
                (nm == "fixnum") ||
                (
                    (nm == "num") ||
                    (
                        (nm == "number") ||
                        (
                            (nm == "f64") ||
                            (
                                (nm == "float") ||
                                (
                                    (nm == "bool") ||
                                    (
                                        (nm == "boolean") ||
                                        (
                                            (nm == "str") ||
                                            (
                                                (nm == "string") ||
                                                ((nm == "sym") || ((nm == "symbol") || ((nm == "slice") || ((nm == "any") || (nm == "val")))))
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

/// A refinement base names a non-parameterized type: an atomic type, a 0-arity user type, or another
/// refinement alias.
pub fn xar_t12_refine_base_ok_p(nm: String, stbl: Val, mod_ctx: Val) -> bool {
    al_or(xar_t12_atomic_base_p(nm), || xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx))
}

/// Every element of a list is a pair: the shape that tells a refinement's predicates apart from the
/// length of `(vec T N)` and from a parameterized constructor's type arguments.
// local
fn xar_t12_all_pairs_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && pairp(head(xs))) {
        xar_t12_all_pairs_p(tail(xs))
    } else {
        None
    }
}

/// Recognize a refinement type expression `(Base b p1 p2 ...)`: at least three elements, a fresh
/// symbol binder, and pair predicates over it read as an implicit conjunction.
pub fn xar_t12_refine_p(ty: Val, stbl: Val, mod_ctx: Val) -> bool {
    if pairp(ty) {
        if al_truthy(&(xar_proper_list_p(ty))) {
            if (xar_proper_list_len(ty) >= 3) {
                if symbolp(head(ty)) {
                    if (!head(ty).is_none()) {
                        if (!(al_eq(head(ty), true))) {
                            if symbolp(head(tail(ty))) {
                                if (!head(tail(ty)).is_none()) {
                                    if (!(al_eq(head(tail(ty)), true))) {
                                        if al_truthy(&(xar_t12_all_pairs_p(tail(tail(ty))))) {
                                            xar_t12_refine_base_ok_p(string_downcase(head(ty).to_string()), stbl, mod_ctx)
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

/// Base type a refinement constrains, the type every target actually represents.
pub fn xar_t12_refine_base(ty: Val) -> Val {
    head(ty)
}

/// Print one predicate back in Alien spelling, so each target's refinement note reads identically and
/// needs no target expression renderer.
pub fn xar_t12_sexp_str(x: Val) -> String {
    if x.is_none() {
        "nil"
    } else if al_eq(x, true) {
        "t"
    } else if stringp(x) {
        xar_escape_str(x)
    } else if symbolp(x) {
        x.to_string()
    } else if pairp(x) {
        concat("(", xar_t12_sexp_items(x, None), ")")
    } else {
        x.to_string()
    }
}

/// Print the elements of a (possibly dotted) predicate list separated by single spaces.
pub fn xar_t12_sexp_items(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        string_join(reverse(acc), " ")
    } else if pairp(xs) {
        xar_t12_sexp_items(tail(xs), cons(xar_t12_sexp_str(head(xs)), acc))
    } else {
        string_join(reverse(cons(concat(". ", xar_t12_sexp_str(xs)), acc)), " ")
    }
}

/// Join a refinement's predicates with commas, the implicit conjunction spelled out.
// local
fn xar_t12_preds_join(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_t12_preds_join(tail(xs), cons(xar_t12_sexp_str(head(xs)), acc))
    }
}

/// Human-readable refinement note (`refine p: (>= p 1), (<= p 65535)`) every target carries in the
/// form its syntax allows.
pub fn xar_t12_refine_note(ty: Val) -> String {
    concat("refine ", head(tail(ty)).to_string(), ": ", xar_t12_preds_join(tail(tail(ty)), None))
}

/// Attach a refinement note to its rendered base type: a Python `Annotated` tag, a block comment for
/// TypeScript, Rust, Go and C++20, and the bare base for JavaScript (its types live inside JSDoc,
/// which a nested block comment would close) and Erlang (which has no block comment at all).
pub fn xar_t12_refine_decorate(base: String, note: String, lang: String) -> String {
    if (lang == "py") {
        concat("Annotated[", base, ", ", xar_escape_str(note), "]")
    } else if ((lang == "js") || (lang == "erl")) {
        base
    } else {
        concat(base, " /* ", xar_cpp_sanitize_comment(note, true), " */")
    }
}

/// Render a closed union for Python, JavaScript, TypeScript or Rust: an all-singleton union becomes
/// the target's own literal union, anything else keeps the existing member-by-member spelling.
pub fn xar_t12_or_str(args: Val, lang: String, kw: Val, env: Val, stbl: Val) -> String {
    let mems = xar_flatten_or_args(args);
    let sn = xar_t12_sym_union_names(mems);
    if (!sn.is_none()) {
        xar_t12_sym_union_str(sn, lang)
    } else {
        let ts = xar_dedup_strs(xar_render_type_list_in(mems, lang, kw, env, stbl, None));
        if ts.is_none() {
            xar_render_type_in(sym("any"), lang, kw, env, stbl)
        } else if tail(ts).is_none() {
            head(ts)
        } else if (lang == "py") {
            string_join(ts, " | ")
        } else if (lang == "js") {
            concat("(", string_join(ts, " | "), ")")
        } else if (lang == "ts") {
            string_join(ts, " | ")
        } else {
            concat("AlienVal<(", string_join(ts, ", "), ")>")
        }
    }
}

/// Value a non-exhaustive `case` chain falls back to: Rust's `None` cannot stand in for the arms' own
/// type, so a Rust chain ends in a diverging `unreachable!()` the way the Go view already panics.
pub fn xar_t12_case_fallback(lang: String) -> String {
    if (lang == "rust") {
        "unreachable!(\"non-exhaustive case\")"
    } else {
        xar_lit_nil(lang)
    }
}

/// Record which typing names a Python view must import for one annotation: `Literal` for a singleton
/// symbol union, `Annotated` for a refinement.
// local
fn xar_t12_ty_flags(ty: Val, stbl: Val, mod_ctx: Val, has_sym: Val, has_ref: Val) -> Val {
    if al_truthy(&(xar_t12_sym_lit_p(ty))) {
        (true, has_ref)
    } else if al_truthy(&(xar_t12_refine_p(ty, stbl, mod_ctx))) {
        (has_sym, true)
    } else if (pairp(ty) && al_truthy(&(xar_proper_list_p(ty)))) {
        xar_t12_ty_flags_list(tail(ty), stbl, mod_ctx, has_sym, has_ref)
    } else {
        (has_sym, has_ref)
    }
}

/// Fold the typing-import scan across a type expression's arguments.
pub fn xar_t12_ty_flags_list(tys: Val, stbl: Val, mod_ctx: Val, has_sym: Val, has_ref: Val) -> Val {
    if (!pairp(tys)) {
        (has_sym, has_ref)
    } else {
        let (s1, r1) = xar_t12_ty_flags(head(tys), stbl, mod_ctx, has_sym, has_ref);
        xar_t12_ty_flags_list(tail(tys), stbl, mod_ctx, s1, r1)
    }
}

/// Annotated type positions of one declaration (parameter and field types, `-> R`, alias targets),
/// the only places Wave-T12 types may appear, so a quoted value never triggers a typing import.
// local
fn xar_t12_decl_tys(f: Val, acc: Val) -> Val {
    let hn = string_downcase(head(f).to_string());
    if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
        xar_t12_item_tys(xar_t12_sig_forms(f), acc)
    } else if ((hn == "struct") || (hn == "defstruct")) {
        if pairp(tail(tail(f))) {
            xar_t12_item_tys(tail(tail(f)), acc)
        } else {
            acc
        }
    } else if (hn == "data") {
        xar_t12_variant_tys(tail(tail(f)), acc)
    } else if ((hn == "lambda") || (hn == "bind")) {
        if pairp(tail(f)) {
            xar_t12_item_tys(vec![head(tail(f))], acc)
        } else {
            acc
        }
    } else if (hn == "type") {
        if (pairp(tail(f)) && pairp(tail(tail(f)))) {
            cons(head(tail(tail(f))), acc)
        } else {
            acc
        }
    } else {
        acc
    }
}

/// Harvest the annotated type of each `(name Type)` item, descending one level into parameter and
/// field lists while leaving a bare `(x)` or untyped binder alone.
pub fn xar_t12_item_tys(items: Val, acc: Val) -> Val {
    if (!pairp(items)) {
        acc
    } else if (pairp(head(items)) && al_truthy(&(xar_proper_list_p(head(items))))) {
        xar_t12_item_tys(tail(items), xar_t12_item_tys(head(items), acc))
    } else if (pairp(head(items)) && symbolp(head(head(items)))) {
        xar_t12_item_tys(tail(items), acc)
    } else {
        xar_t12_item_tys(tail(items), cons(head(items), acc))
    }
}

/// Harvest every `data` variant's field types.
pub fn xar_t12_variant_tys(vars: Val, acc: Val) -> Val {
    if (!pairp(vars)) {
        acc
    } else {
        xar_t12_variant_tys(tail(vars), if (pairp(head(vars)) && pairp(tail(head(vars)))) {
            xar_t12_item_tys(tail(head(vars)), acc)
        } else {
            acc
        })
    }
}

/// Walk every form for Wave-T12 annotations, so the Python view imports `Literal` and `Annotated`
/// exactly when a singleton union or a refinement needs the name.
// local
fn xar_t12_flags_loop(stk: Val, stbl: Val, has_sym: Val, has_ref: Val) -> Val {
    if (!pairp(stk)) {
        (has_sym, has_ref)
    } else {
        let f = head(stk);
        let rem = tail(stk);
        if (!pairp(f)) {
            xar_t12_flags_loop(rem, stbl, has_sym, has_ref)
        } else {
            let tys = if (symbolp(head(f)) && (!head(f).is_none()) && (!(al_eq(head(f), true)))) {
                xar_t12_decl_tys(f, None)
            } else {
                None
            };
            let (s1, r1) = xar_t12_ty_flags_list(tys, stbl, HashMap::new(), has_sym, has_ref);
            xar_t12_flags_loop(xar_push_list_rev(f, rem), stbl, s1, r1)
        }
    }
}

/// Flag a program that annotates a singleton symbol union or a refinement anywhere, the two
/// Wave-T12 shapes whose Python spelling needs a `typing` import.
pub fn xar_t12_prescan_flags(forms: Val, stbl: Val) -> Val {
    let (has_sym, has_ref) = xar_t12_flags_loop(vec![forms], stbl, None, None);
    let s1 = (if al_truthy(&(has_sym)) { map_put(stbl, "__has_sym_lit", true) } else { stbl });
    if al_truthy(&(has_ref)) {
        map_put(s1, "__has_refine", true)
    } else {
        s1
    }
}

/// True when any field in `fields` has a different lowercase key than `klow` that sanitizes to the same `kstem`.
pub fn xar_t15_kstem_coll_p(fields: Val, klow: String, kstem: String, kw: Val) -> bool {
    if (!pairp(fields)) {
        None
    } else if al_truthy(&({
        let k2 = head(head(fields)).to_string();
        (
            (!(string_downcase(k2) == klow)) &&
            (xar_pascal_ident(
                (&k2[1..k2.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                kw
            ) == kstem)
        )
    })) {
        true
    } else {
        xar_t15_kstem_coll_p(tail(fields), klow, kstem, kw)
    }
}

/// Bind `match` pattern variables into `st`, using ADT variant field types when known and shadowing outer bindings.
pub fn xar_t15_match_pat_st(pat: Val, st: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (!(al_eq(pat, true)))) {
        let low = string_downcase(pat.to_string());
        if ((low == "_") || (low == "else")) {
            st
        } else {
            xar_t15_var(st, pat, None)
        }
    } else if (pairp(pat) && symbolp(head(pat)) && (!head(pat).is_none())) {
        let sig = xar_t15_find(st.get("registry"), "sig/", head(pat), st.get("scope"), st.get("imports"));
        xar_t15_match_pat_fields(tail(pat), (if al_truthy(&(sig)) { head(tail(sig)) } else { None }), st)
    } else {
        st
    }
}

/// Bind constructor pattern field variables to their variant field types (or nil when untyped/nested).
// local
fn xar_t15_match_pat_fields(ps: Val, ftys: Val, st: Val) -> Val {
    if (!pairp(ps)) {
        st
    } else {
        let p = head(ps);
        let ft = (if pairp(ftys) { head(ftys) } else { None });
        xar_t15_match_pat_fields(tail(ps), (if pairp(ftys) { tail(ftys) } else { None }), if (symbolp(p) &&
                (!p.is_none()) &&
                (!(al_eq(p, true))) &&
                (!(string_downcase(p.to_string()) == "_"))) {
            xar_t15_var(st, p, ft)
        } else {
            xar_t15_match_pat_st(p, st)
        })
    }
}

