// [Alien pure view (rust) | 208 fns, 0 structs | 0 effectful]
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

/// Lowercased head name of a record type form (`"record"`, `"!record"` or the Wave-T18 borrow `"&record"`), else nil, so callers can test a raw
/// annotation without parsing it.
pub fn xa_rec_head_name(typ: Val) -> Val {
    if (pairp(typ) && symbolp(head(typ)) && (!head(typ).is_none())) {
        let s = string_downcase(head(typ).to_string());
        if ((s == "record") || (s == "!record") || (s == "&record")) {
            s
        } else {
            None
        }
    } else {
        None
    }
}

/// True when a raw type annotation is a `(record ...)`, `(!record ...)` or `(&record ...)` form.
pub fn xa_rec_type_p(typ: Val) -> Val {
    (!xa_rec_head_name(typ).is_none())
}

/// True when a raw type annotation is the unique (FBIP) record form `(!record ...)`.
pub fn xa_rec_unique_p(typ: Val) -> Val {
    (xa_rec_head_name(typ) == "!record")
}

/// True for every byte a record key may carry: printable, and none of the reader's delimiters, so a key always
/// survives the canonical `format-sexp` round trip unchanged.
pub fn xa_rec_key_byte_ok_p(c: Val) -> Val {
    (
        (c > 32) &&
        (
            (c < 127) &&
            (
                (!(c == 40)) &&
                (
                    (!(c == 41)) &&
                    (
                        (!(c == 124)) &&
                        ((!(c == 34)) && ((!(c == 39)) && ((!(c == 59)) && ((!(c == 96)) && (!(c == 92))))))
                    )
                )
            )
        )
    )
}

/// Scans the bytes of a key name from index `i`, failing on the first byte `xa-rec-key-byte-ok-p` rejects.
pub fn xa_rec_key_chars_ok_p(s: Val, i: Val) -> Val {
    if (i >= s.len()) {
        true
    } else if al_truthy(&(xa_rec_key_byte_ok_p(al_at(s, i)))) {
        xa_rec_key_chars_ok_p(s, (i + 1))
    } else {
        None
    }
}

/// Print name of a keyword symbol usable as a record key (`:host`), else nil. The reader already folded the
/// case, so the name is the exact runtime key.
pub fn xa_rec_kw_name(x: Val) -> Val {
    if (symbolp(x) && (!x.is_none()) && (!(al_eq(x, true)))) {
        let s = x.to_string();
        if ((s.len() >= 2) && (al_at(s, 0) == 58) && al_truthy(&(xa_rec_key_chars_ok_p(s, 1)))) {
            s
        } else {
            None
        }
    } else {
        None
    }
}

/// True when symbol `x` is spelled `nm` (case-insensitively), used for the `&open` and `:opt` markers.
pub fn xa_rec_sym_is_p(x: Val, nm: Val) -> Val {
    (symbolp(x) && ((!x.is_none()) && (string_downcase(x.to_string()) == nm)))
}

/// Byte-wise lexicographic `<` on strings, the canonical field order (no string comparison builtin exists in
/// Stage-0).
pub fn xa_rec_str_lt(a: Val, b: Val) -> Val {
    xa_rec_str_lt_at(a, b, 0)
}

/// Worker of `xa-rec-str-lt` comparing from byte `i`.
pub fn xa_rec_str_lt_at(a: Val, b: Val, i: Val) -> Val {
    if (i >= b.len()) {
        None
    } else if (i >= a.len()) {
        true
    } else if (al_at(a, i) < al_at(b, i)) {
        true
    } else if (al_at(a, i) > al_at(b, i)) {
        None
    } else {
        xa_rec_str_lt_at(a, b, (i + 1))
    }
}

/// Inserts field `f` (`(key req rawT)`) into the key-sorted field list `xs`, rebuilding the prefix in `pre`.
pub fn xa_rec_insert_field(f: Val, xs: Val, pre: Val) -> Val {
    if xs.is_none() {
        xa_rev_prepend(pre, vec![f])
    } else if al_truthy(&(xa_rec_str_lt(head(f), head(head(xs))))) {
        xa_rev_prepend(pre, cons(f, xs))
    } else {
        xa_rec_insert_field(f, tail(xs), cons(head(xs), pre))
    }
}

/// Raises the malformed-field diagnostic of Section 4.8 for record field item `it`.
pub fn xa_rec_malformed(it: Val) -> Val {
    panic!("{}", concat("Type error: malformed record field ", concat(format_sexp(it), ", expected (:key T) or (:key :opt T)")));
}

/// Parses one field item into `(key req rawT)`, rejecting malformed shapes and non-keyword keys.
pub fn xa_rec_parse_field(it: Val) -> Val {
    if (pairp(it).is_none() || xa_proper_list_p(it).is_none()) {
        xa_rec_malformed(it)
    } else {
        let n = xa_list_len(it);
        let k = head(it);
        if ((!(n == 2)) && (!((n == 3) && al_truthy(&(xa_rec_sym_is_p(nth(1, it), ":opt")))))) {
            xa_rec_malformed(it)
        } else if xa_rec_kw_name(k).is_none() {
            panic!("{}", concat("Type error: record key must be a keyword symbol, got ", format_sexp(k)));
        } else if (n == 2) {
            vec![xa_rec_kw_name(k), true, nth(1, it)]
        } else {
            vec![xa_rec_kw_name(k), None, nth(2, it)]
        }
    }
}

/// Validates the tail after `&open`: nothing, or one plain row-variable symbol, and nothing after it.
pub fn xa_rec_parse_open_tail(rest: Val) -> Val {
    if rest.is_none() {
        None
    } else if (tail(rest).is_none() &&
        symbolp(head(rest)) &&
        (!head(rest).is_none()) &&
        (!(al_eq(head(rest), true))) &&
        xa_rec_kw_name(head(rest)).is_none() &&
        (head(rest).to_string().len() > 0) &&
        (!(al_at(head(rest).to_string(), 0) == 38)) &&
        (!(al_at(head(rest).to_string(), 0) == 33))) {
        string_downcase(head(rest).to_string())
    } else {
        panic!("{}", "Type error: &open must end a record type");
    }
}

/// Adds field `f` to the key-descending field list `rfs`: one `cons` when its key follows every key so far (the
/// canonical, already sorted order every record code is printed in), else an insertion at its place.
pub fn xa_rec_push_field(f: Val, rfs: Val) -> Val {
    if (rfs.is_none() || al_truthy(&(xa_rec_str_lt(head(head(rfs)), head(f))))) {
        cons(f, rfs)
    } else {
        reverse(xa_rec_insert_field(f, reverse(rfs), None))
    }
}

/// Walks the items of a record form into sorted fields, rejecting duplicate keys and a misplaced `&open`;
/// returns `(fields open-p rowvar)`. `rfs` holds the fields in descending key order, so a canonical record code
/// parses in one pass instead of an insertion per field.
pub fn xa_rec_parse_items(items: Val, rfs: Val, seen: Val) -> Val {
    if items.is_none() {
        vec![reverse(rfs), None, None]
    } else if pairp(items).is_none() {
        panic!("{}", "Type error: malformed record type");
    } else if al_truthy(&(xa_rec_sym_is_p(head(items), "&open"))) {
        vec![reverse(rfs), true, xa_rec_parse_open_tail(tail(items))]
    } else {
        let f = xa_rec_parse_field(head(items));
        let k = head(f);
        if (!(xa_sb_has_p(k, seen)).is_none()) {
            panic!("{}", concat("Type error: duplicate record key ", k));
        } else {
            xa_rec_parse_items(tail(items), xa_rec_push_field(f, rfs), xa_avl_put(k, true, seen))
        }
    }
}

/// Parses a record type form into `(fields open-p rowvar unique-p)`; `fields` is sorted by key and each field is
/// `(key required-p raw-type)`.
pub fn xa_rec_parse(typ: Val) -> Val {
    let r = xa_rec_parse_items(tail(typ), None, None);
    vec![nth(0, r), nth(1, r), nth(2, r), xa_rec_unique_p(typ)]
}

/// Field list of a parsed record.
pub fn xa_rec_p_fields(pr: Val) -> Val {
    nth(0, pr)
}

/// Open flag of a parsed record.
pub fn xa_rec_p_open(pr: Val) -> Val {
    nth(1, pr)
}

/// Row variable name (lowercase) of a parsed record, or nil.
pub fn xa_rec_p_row(pr: Val) -> Val {
    nth(2, pr)
}

/// Maximum record nesting depth (Section 4.1).
pub fn xa_rec_depth_lim() -> Val {
    16
}

/// Raises the nesting-depth diagnostic once `depth` exceeds the limit.
pub fn xa_rec_chk_depth(depth: Val) -> Val {
    if (depth > xa_rec_depth_lim()) {
        panic!("{}", "Type error: record type nests deeper than 16 levels");
    } else {
        true
    }
}

/// Key names of a field list, in order.
pub fn xa_rec_field_keys(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        xa_rec_field_keys(tail(fields), cons(head(head(fields)), acc))
    }
}

/// Joins key names with `", "` for diagnostics (`:host, :port`).
pub fn xa_rec_join_keys(ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else if (acc == "") {
        xa_rec_join_keys(tail(ks), head(ks))
    } else {
        xa_rec_join_keys(tail(ks), concat(acc, concat(", ", head(ks))))
    }
}

/// Lowercased symbol of `x` (nil and `t` kept), the spelling every declaration table is keyed by.
pub fn xa_rec_low_sym(x: Val) -> Val {
    if x.is_none() {
        None
    } else if al_eq(x, true) {
        true
    } else {
        string_to_symbol(string_downcase(x.to_string()))
    }
}

/// True when a lowercase type name is a type parameter in the normalization context `tpctx`
/// (`(stbl isstypes tpset allow_alltp)`), so the canonical form erases it to `any`.
pub fn xa_rec_tparam_p(low: Val, tpctx: Val) -> Val {
    if (!tpctx.is_none()) {
        if ((!(nth(2, tpctx)).is_none()) && (!(xa_sb_has_p(low, nth(2, tpctx))).is_none())) {
            true
        } else {
            if al_truthy(&(nth(3, tpctx))) {
                xa_all_tparams_type_p(low, nth(0, tpctx), nth(1, tpctx))
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Canonical form of a type symbol: lowercased, a type parameter erased to `any`.
pub fn xa_rec_canon_sym(x: Val, tpctx: Val) -> Val {
    if (x.is_none() || al_eq(x, true)) {
        x
    } else {
        let low = string_downcase(x.to_string());
        if al_truthy(&(xa_rec_tparam_p(low, tpctx))) {
            sym("any")
        } else {
            string_to_symbol(low)
        }
    }
}

/// Canonical form of any type expression: records canonicalized (sorted fields, row erased to `&open`),
/// symbols lowercased, `(struct X)` unwrapped, quoted singletons kept, other applications mapped.
pub fn xa_rec_canon(typ: Val, tpctx: Val, depth: Val) -> Val {
    if al_truthy(&(xa_rec_type_p(typ))) {
        xa_rec_canon_rec(typ, tpctx, (depth + 1))
    } else if symbolp(typ) {
        xa_rec_canon_sym(typ, tpctx)
    } else if (pairp(typ) &&
        symbolp(head(typ)) &&
        al_truthy(&(xa_rec_sym_is_p(head(typ), "quote"))) &&
        pairp(tail(typ))) {
        vec![sym("quote"), xa_rec_low_sym(nth(1, typ))]
    } else if (pairp(typ) &&
        al_truthy(&(xa_rec_sym_is_p(head(typ), "struct"))) &&
        pairp(tail(typ)) &&
        symbolp(nth(1, typ))) {
        xa_rec_canon_sym(nth(1, typ), tpctx)
    } else if (!xa_vecn_parse(typ).is_none()) {
        let pr = xa_vecn_parse(typ);
        if (nth(0, pr) == "vec") {
            vec![
                xa_rec_low_sym(head(typ)),
                head(xa_rec_canon_list(vec![nth(1, pr)], tpctx, depth, None)),
                xa_rec_low_sym_or(nth(2, pr))
            ]
        } else {
            vec![xa_rec_low_sym(head(typ)), xa_rec_low_sym_or(nth(2, pr))]
        }
    } else if (pairp(typ) && al_truthy(&(xa_proper_list_p(typ)))) {
        xa_rec_canon_list(typ, tpctx, depth, None)
    } else {
        typ
    }
}

/// A length argument kept verbatim (lowercased when it is a symbolic length parameter, never erased: the shared
/// length guard needs its name).
pub fn xa_rec_low_sym_or(x: Val) -> Val {
    if symbolp(x) {
        xa_rec_low_sym(x)
    } else {
        x
    }
}

/// Maps `xa-rec-canon` over the elements of a type application.
pub fn xa_rec_canon_list(xs: Val, tpctx: Val, depth: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_rec_canon_list(tail(xs), tpctx, depth, cons(xa_rec_canon(head(xs), tpctx, depth), acc))
    }
}

/// Canonical field entries `(:k T)` / `(:k :opt T)` of a sorted field list.
pub fn xa_rec_canon_fields(fields: Val, tpctx: Val, depth: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let f = head(fields);
        let k = string_to_symbol(head(f));
        let ct = xa_rec_canon(nth(2, f), tpctx, depth);
        xa_rec_canon_fields(tail(fields), tpctx, depth, cons((if al_truthy(&(nth(1, f))) { vec![k, ct] } else { vec![k, sym(":opt"), ct] }), acc))
    }
}

/// Canonical form of one record type at nesting `depth`: `(record <sorted fields> [&open])`, uniqueness dropped
/// (ownership is tracked separately) and the row variable erased.
pub fn xa_rec_canon_rec(typ: Val, tpctx: Val, depth: Val) -> Val {
    let _d = xa_rec_chk_depth(depth);
    let pr = xa_rec_parse(typ);
    let fs = xa_rec_canon_fields(xa_rec_p_fields(pr), tpctx, depth, None);
    cons(
        sym("record"),
        (if al_truthy(&(xa_rec_p_open(pr))) { xa_append_fast(fs, vec![sym("&open")]) } else { fs })
    )
}

/// Mono code `"rec:<canon>"` of a record type under normalization context `tpctx`.
pub fn xa_rec_code(typ: Val, tpctx: Val) -> Val {
    concat("rec:", format_sexp(xa_rec_canon_rec(typ, tpctx, 1)))
}

/// True for a mono code naming a record (`"rec:<canon>"`).
pub fn xa_typ_rec_code_p(c: Val) -> Val {
    if stringp(c) {
        (if (c.len() >= 4) { string_eq_at(c, 0, "rec:") } else { None })
    } else {
        None
    }
}

/// True for mono codes every map operation accepts: plain `"map"` and any record code (records are maps).
pub fn xa_typ_map_like_p(c: Val) -> Val {
    (if (c == "map") { true } else { xa_typ_rec_code_p(c) })
}

/// Canonical text of a record code (the part after `"rec:"`).
pub fn xa_rec_code_canon(c: Val) -> Val {
    (&c[4..c.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// True for a byte that ends a canonical token.
pub fn xa_rec_rd_delim_p(c: Val) -> Val {
    ((c == 32) || ((c == 40) || ((c == 41) || ((c == 10) || (c == 9)))))
}

/// Index just past the token starting at `i` (a `|...|` token runs to its closing bar).
pub fn xa_rec_rd_tok_end(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        n
    } else if al_truthy(&(xa_rec_rd_delim_p(al_at(s, i)))) {
        i
    } else {
        xa_rec_rd_tok_end(s, (i + 1), n)
    }
}

/// Index just past the closing `|` of a barred symbol whose opening bar is at `i - 1`.
pub fn xa_rec_rd_bar_end(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        n
    } else if (al_at(s, i) == 124) {
        (i + 1)
    } else {
        xa_rec_rd_bar_end(s, (i + 1), n)
    }
}

/// True when token text is an optionally signed decimal integer.
pub fn xa_rec_rd_int_p(tk: Val, i: Val) -> Val {
    if (i >= tk.len()) {
        (i > (if (al_at(tk, 0) == 45) { 1 } else { 0 }))
    } else if ((i == 0) && (al_at(tk, 0) == 45)) {
        xa_rec_rd_int_p(tk, 1)
    } else if ((al_at(tk, i) >= 48) && (al_at(tk, i) <= 57)) {
        xa_rec_rd_int_p(tk, (i + 1))
    } else {
        None
    }
}

/// Datum of one canonical token: an integer, `nil`, `t`, or a symbol.
pub fn xa_rec_rd_atom(tk: Val) -> Val {
    if (tk == "nil") {
        None
    } else if (tk == "t") {
        true
    } else if al_truthy(&(xa_rec_rd_int_p(tk, 0))) {
        if (al_at(tk, 0) == 45) {
            (0 - xa_parse_uint_str(
                (&tk[1..tk.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                0,
                0
            ))
        } else {
            xa_parse_uint_str(tk, 0, 0)
        }
    } else {
        string_to_symbol(tk)
    }
}

/// Reads the token at `i` into `(datum . next-index)`, handling `|...|` symbols.
pub fn xa_rec_rd_token(s: Val, i: Val, n: Val) -> Val {
    if (al_at(s, i) == 124) {
        let e = xa_rec_rd_bar_end(s, (i + 1), n);
        cons(
            string_to_symbol((&s[(i + 1)..(e - 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            e
        )
    } else {
        let e = xa_rec_rd_tok_end(s, i, n);
        cons(xa_rec_rd_atom((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), e)
    }
}

/// Explicit-stack reader of a canonical type string printed by `format-sexp` (lists, symbols, integers and
/// `'sym` singletons): `cur` is the reversed current list and `stk` the enclosing ones.
pub fn xa_rec_rd_loop(s: Val, i: Val, n: Val, cur: Val, stk: Val) -> Val {
    if (i >= n) {
        head(cur)
    } else if al_truthy(&(xa_rec_rd_delim_p(al_at(s, i)))) {
        if (al_at(s, i) == 40) {
            xa_rec_rd_loop(s, (i + 1), n, None, cons(cur, stk))
        } else if (al_at(s, i) == 41) {
            xa_rec_rd_loop(s, (i + 1), n, cons(reverse(cur), head(stk)), tail(stk))
        } else {
            xa_rec_rd_loop(s, (i + 1), n, cur, stk)
        }
    } else if (al_at(s, i) == 39) {
        let tr = xa_rec_rd_token(s, (i + 1), n);
        xa_rec_rd_loop(s, tail(tr), n, cons(vec![sym("quote"), head(tr)], cur), stk)
    } else {
        let tr = xa_rec_rd_token(s, i, n);
        xa_rec_rd_loop(s, tail(tr), n, cons(head(tr), cur), stk)
    }
}

/// Canonical record tree `(record ...)` of a record mono code.
pub fn xa_rec_code_tree(c: Val) -> Val {
    let s = xa_rec_code_canon(c);
    xa_rec_rd_loop(s, 0, s.len(), None, None)
}

/// Mono code of a canonical field type: records become their own `"rec:"` code, everything else normalizes
/// through `xa-norm-type-in` without a declaration table (canonical types carry no aliases or parameters).
pub fn xa_rec_field_code(ct: Val) -> Val {
    xa_norm_type_in(ct, None, None, xa_rec_len_names(vec![ct], None), None)
}

/// Set of the symbolic length names a canonical type mentions (every length slot of a length-indexed vector),
/// declared for `xa-norm-type-in` so a field's `(f64-vec n)` keeps its shared-length descriptor.
pub fn xa_rec_len_names(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else if pairp(head(stk)).is_none() {
        xa_rec_len_names(tail(stk), acc)
    } else {
        let x = head(stk);
        let pr = xa_vecn_parse(x);
        let nm = (if pr.is_none() { None } else { xa_vecn_len_sym_name(nth(2, pr)) });
        xa_rec_len_names(xa_rev_prepend_safe(x, tail(stk)), (if nm.is_none() { acc } else { xa_avl_put(nm, true, acc) }))
    }
}

/// FNV-1a 32-bit hash of string `s` from byte `i`, in pure fixnum arithmetic (no runtime hash builtin is
/// involved, so cold bootstrap is unaffected).
pub fn xa_rec_fnv32_loop(s: Val, i: Val, h: Val) -> Val {
    if (i >= s.len()) {
        h
    } else {
        xa_rec_fnv32_loop(s, (i + 1), (((h ^ al_at(s, i)) * 16777619) & 4294967295))
    }
}

/// FNV-1a 32 of `s`.
pub fn xa_rec_fnv32(s: Val) -> Val {
    xa_rec_fnv32_loop(s, 0, 2166136261)
}

/// Lowercase hex digit of nibble `d`.
pub fn xa_rec_hex_digit(d: Val) -> Val {
    if (d < 10) {
        d.to_string()
    } else {
        (&"abcdef"[(d - 10)..(d - 9)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Eight lowercase hex digits of a 32-bit value.
pub fn xa_rec_hex8(h: Val, i: Val, acc: Val) -> Val {
    if (i >= 8) {
        acc
    } else {
        xa_rec_hex8((h >> 4), (i + 1), concat(xa_rec_hex_digit((h & 15)), acc))
    }
}

/// Default unit-local predicate name `__xa_recg_<8 hex FNV-1a of canon>` of a record code.
pub fn xa_rec_default_pred_name(c: Val) -> Val {
    concat("__xa_recg_", xa_rec_hex8(xa_rec_fnv32(xa_rec_code_canon(c)), 0, ""))
}

/// Predicate name of record code `c` in this unit: the collision-resolved name `xa-rec-cmod-add-preds` recorded in
/// the struct-type table, else the default name.
pub fn xa_rec_pred_name(c: Val, cmod: Val) -> Val {
    let tt = (if cmod.is_none() { None } else { xa_cmod_typtbl(cmod) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    let hit = (if st.is_none() { None } else { xa_sb_get_val(concat(" ?recg:", c), st) });
    if stringp(hit) {
        hit
    } else {
        xa_rec_default_pred_name(c)
    }
}

/// Guard of one field value bound to `__air_rv`, or nil when the field type carries no runtime check. Mode
/// `'inline` (lambda guards, built before module lowering) expands nested records inline; mode `'cmod` calls the
/// unit's predicates for nested records.
pub fn xa_rec_field_guard(fc: Val, mode: Val, ctx: Val) -> Val {
    if ((fc == 0) || fc.is_none() || (fc == "bool")) {
        None
    } else if al_eq(mode, sym("inline")) {
        xa_inline_type_guard_core(sym("__air_rv"), fc, ctx)
    } else {
        al_or(
            xa_air_l_cmod_struct_guard_expr(sym("__air_rv"), fc, ctx),
            || xa_air_l_cmod_member_guard_expr(sym("__air_rv"), fc, ctx)
        )
    }
}

/// `(let ((__air_rv (__xa_b_map-get v 'k))) g)`: reads field `k` once for its value guard.
pub fn xa_rec_field_read(v: Val, qk: Val, g: Val) -> Val {
    vec![sym("let"), vec![vec![sym("__air_rv"), vec![sym("__xa_b_map-get"), v, qk]]], g]
}

/// Builds the conjuncts of a record guard over `v` for the sorted canonical fields, then the closed-record
/// exactness test; `nreq` counts required keys and `opts` collects optional quoted keys.
pub fn xa_rec_guard_fields(fields: Val, v: Val, mode: Val, ctx: Val, acc: Val, nreq: Val, opts: Val, open_p: Val) -> Val {
    if fields.is_none() {
        reverse((if al_truthy(&(open_p)) { acc } else { cons(xa_rec_exact_guard(v, nreq, opts), acc) }))
    } else {
        let f = head(fields);
        let qk = vec![sym("quote"), string_to_symbol(head(f))];
        let req = nth(1, f);
        let fc = xa_rec_field_code(nth(2, f));
        let g = xa_rec_field_guard(fc, mode, ctx);
        if al_truthy(&(req)) {
            xa_rec_guard_fields(tail(fields), v, mode, ctx, (if g.is_none() { cons(vec![sym("__xa_b_map-has"), v, qk], acc) } else { (if al_truthy(&(xa_rec_nonnil_code_p(fc))) { cons(xa_rec_field_read(v, qk, g), acc) } else { cons(xa_rec_field_read(v, qk, g), cons(vec![sym("__xa_b_map-has"), v, qk], acc)) }) }), (nreq + 1), opts, open_p)
        } else {
            xa_rec_guard_fields(tail(fields), v, mode, ctx, if g.is_none() {
                acc
            } else {
                cons(vec![sym("if"), vec![sym("__xa_b_map-has"), v, qk], xa_rec_field_read(v, qk, g), true], acc)
            }, nreq, cons(qk, opts), open_p)
        }
    }
}

/// True for a field type code whose runtime guard rejects `nil` (so a missing key, which `map-get` reads as `nil`, fails
/// it): the non-nullable primitive kinds, records, and the plain-vector shapes (structs, tuples, `pvec`, length-indexed
/// vectors), each of whose checks starts with a kind test `nil` never passes. `sym`, `list`, `bool`, `any`, symbol
/// literals, `opt:` codes and unions may accept `nil` and keep their separate `map-has` presence test.
pub fn xa_rec_nonnil_code_p(fc: Val) -> Val {
    if (fc == 1) {
        true
    } else if (!stringp(fc)) {
        None
    } else if al_truthy(&(xa_typ_rec_code_p(fc))) {
        true
    } else if (((fc.len() >= 7) && al_truthy(&(string_eq_at(fc, 0, "struct:")))) ||
        ((fc.len() >= 4) && al_truthy(&(string_eq_at(fc, 0, "tup:")))) ||
        (fc == "pvec")) {
        true
    } else if (!xa_air_l_vn_spec(fc).is_none()) {
        true
    } else {
        xa_air_l_cmod_in_str_list_p(
            fc,
            vec![
                "i64",
                "int",
                "integer",
                "num",
                "number",
                "f64",
                "str",
                "pair",
                "fn",
                "vec",
                "map",
                "slice",
                "strbuf",
                "ext-bytes",
                "pid",
                "future",
                "i64-vec",
                "f64-vec",
                "f32-vec",
                "i32-vec",
                "u8-vec"
            ]
        )
    }
}

/// Exactness conjunct of a closed record: the map holds exactly the required keys plus the present optional ones.
pub fn xa_rec_exact_guard(v: Val, nreq: Val, opts: Val) -> Val {
    vec![sym("__xa_b_fx="), vec![sym("__xa_b_map-len"), v], xa_rec_exact_count(v, nreq, opts)]
}

/// Expected `map-len` expression: `nreq` plus one for every present optional key.
pub fn xa_rec_exact_count(v: Val, acc: Val, opts: Val) -> Val {
    if opts.is_none() {
        acc
    } else {
        xa_rec_exact_count(v, vec![sym("__xa_b_fx+"), acc, vec![sym("if"), vec![sym("__xa_b_map-has"), v, head(opts)], 1, 0]], tail(opts))
    }
}

/// Mono-pass type of `(get r ':k)` on a record-coded `r`: the field's code when it is a required singleton symbol
/// or closed symbol union (what Wave-T12 exhaustive `case` reads), else `0`. Other field codes are not trusted
/// here, since `-O2` reads mono types and an unguarded binder could hold an unvalidated map under
/// `--no-typecheck`; symbol types enable no unchecked operation.
pub fn xa_rec_mono_get(c: Val, k: Val) -> Val {
    if xa_typ_rec_code_p(c).is_none() {
        0
    } else {
        let f = xa_rec_field_of(xa_rec_code_fields(c), k);
        if (f.is_none() || (nth(1, f)).is_none()) {
            0
        } else {
            let fc = xa_rec_field_code(nth(2, f));
            if xa_sym_members_mono(fc).is_none() {
                0
            } else {
                fc
            }
        }
    }
}

/// Field of key `k` in a parsed field list, or nil.
pub fn xa_rec_field_of(fields: Val, k: Val) -> Val {
    if fields.is_none() {
        None
    } else if (head(head(fields)) == k) {
        head(fields)
    } else {
        xa_rec_field_of(tail(fields), k)
    }
}

/// Parsed record `(fields open-p rowvar unique-p)` of a record code: one canonical read and one in-order field pass
/// (xa-rec-push-field), shared by the field, open-flag and guard readers below.
pub fn xa_rec_code_parse(c: Val) -> Val {
    xa_rec_parse(xa_rec_code_tree(c))
}

/// Parsed field list `((key req canonT) ...)` of a record code (already sorted canonically).
pub fn xa_rec_code_fields(c: Val) -> Val {
    xa_rec_p_fields(xa_rec_code_parse(c))
}

/// Open flag of a record code.
pub fn xa_rec_code_open_p(c: Val) -> Val {
    xa_rec_p_open(xa_rec_code_parse(c))
}

/// Runtime guard AST of record code `c` over variable `v` (Section 4.6): `mapp`, each required key present with
/// a valid value, each present optional key valid, and exactness for closed records. Only shadow-proof
/// `__xa_b_*` aliases and the reserved `__air_rv` temporary are referenced.
pub fn xa_rec_guard_ast(v: Val, c: Val, mode: Val, ctx: Val) -> Val {
    let pr = xa_rec_code_parse(c);
    cons(
        sym("and"),
        cons(
            vec![sym("__xa_b_mapp"), v],
            xa_rec_guard_fields(xa_rec_p_fields(pr), v, mode, ctx, None, 0, None, xa_rec_p_open(pr))
        )
    )
}

/// Parameter or field guard of record code `c` in a lowered unit: one call to the unit's predicate.
pub fn xa_rec_pred_call(v: Val, c: Val, cmod: Val) -> Val {
    vec![string_to_symbol(xa_rec_pred_name(c, cmod)), v]
}

/// Pushes every record code reachable inside a mono code (`"rec:"`, `"opt:rec:"`, unions, nullable descriptors)
/// onto worklist `stk`.
pub fn xa_rec_codes_push(c: Val, stk: Val) -> Val {
    if al_truthy(&(xa_typ_rec_code_p(c))) {
        cons(c, stk)
    } else if (stringp(c) && (c.len() >= 8) && al_truthy(&(string_eq_at(c, 0, "opt:rec:")))) {
        cons((&c[4..c.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), stk)
    } else if (pairp(c) && (al_eq(head(c), sym("or")) || al_eq(head(c), sym("or-inf")))) {
        if al_truthy(&(xa_proper_list_p(tail(c)))) {
            xa_rec_codes_push_list(tail(c), stk)
        } else {
            stk
        }
    } else if (pairp(c) && al_eq(head(c), sym("opt"))) {
        let d = tail(c);
        if (pairp(d) && tail(d).is_none() && (!symbolp(head(d)))) {
            xa_rec_codes_push(head(d), stk)
        } else {
            xa_rec_codes_push(d, stk)
        }
    } else {
        stk
    }
}

/// `xa-rec-codes-push` over a list of mono codes.
pub fn xa_rec_codes_push_list(cs: Val, stk: Val) -> Val {
    if cs.is_none() {
        stk
    } else {
        xa_rec_codes_push_list(tail(cs), xa_rec_codes_push(head(cs), stk))
    }
}

/// Pushes the record codes of every field type of record code `c`.
pub fn xa_rec_codes_push_fields(fields: Val, stk: Val) -> Val {
    if fields.is_none() {
        stk
    } else {
        xa_rec_codes_push_fields(tail(fields), xa_rec_codes_push(xa_rec_field_code(nth(2, head(fields))), stk))
    }
}

/// Closes a worklist of record codes under nested field records, returning the distinct codes in a set.
pub fn xa_rec_codes_close(stk: Val, seen: Val) -> Val {
    if stk.is_none() {
        seen
    } else if (!(xa_sb_has_p(head(stk), seen)).is_none()) {
        xa_rec_codes_close(tail(stk), seen)
    } else {
        xa_rec_codes_close(xa_rec_codes_push_fields(xa_rec_code_fields(head(stk)), tail(stk)), xa_avl_put(head(stk), true, seen))
    }
}

/// Pushes the record codes of every signature `(ptypes . rtype)` of the named functions.
pub fn xa_rec_sig_codes(names: Val, ft: Val, stk: Val) -> Val {
    if names.is_none() {
        stk
    } else {
        let hit = xa_sb_get_val(head(names), ft);
        xa_rec_sig_codes(tail(names), ft, if pairp(hit) {
            xa_rec_codes_push(tail(hit), if al_truthy(&(xa_proper_list_p(head(hit)))) {
                xa_rec_codes_push_list(head(hit), stk)
            } else {
                stk
            })
        } else {
            stk
        })
    }
}

/// Inserts string `s` into sorted list `xs`.
pub fn xa_rec_insert_str(s: Val, xs: Val, pre: Val) -> Val {
    if xs.is_none() {
        xa_rev_prepend(pre, vec![s])
    } else if al_truthy(&(xa_rec_str_lt(s, head(xs)))) {
        xa_rev_prepend(pre, cons(s, xs))
    } else {
        xa_rec_insert_str(s, tail(xs), cons(head(xs), pre))
    }
}

/// Sorts a list of strings.
pub fn xa_rec_sort_strs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_rec_sort_strs(tail(xs), xa_rec_insert_str(head(xs), acc, None))
    }
}

/// Assigns unit-local predicate names to sorted codes: the default FNV name, with a `_2`, `_3` ... suffix when an
/// earlier code (in sorted order) already took it. Returns `(name-table . names-in-order)`.
pub fn xa_rec_assign_names(codes: Val, used: Val, st: Val, acc: Val) -> Val {
    if codes.is_none() {
        cons(st, reverse(acc))
    } else {
        let base = xa_rec_default_pred_name(head(codes));
        let nm = xa_rec_unique_name(base, used, 2);
        xa_rec_assign_names(tail(codes), xa_avl_put(nm, true, used), xa_sb_put(concat(" ?recg:", head(codes)), nm, st), cons(nm, acc))
    }
}

/// First of `base`, `base_2`, `base_3` ... not yet in `used`.
pub fn xa_rec_unique_name(base: Val, used: Val, i: Val) -> Val {
    let nm = (if (i == 2) { base } else { concat(base, concat("_", (i - 1).to_string())) });
    if (xa_sb_has_p(nm, used)).is_none() {
        nm
    } else {
        xa_rec_unique_name(base, used, (i + 1))
    }
}

/// Builds the predicate function records `(id arity (v) (guard))` of the codes, keyed by name into `funs`.
pub fn xa_rec_pred_frecs(codes: Val, names: Val, cmod: Val, funs: Val, locs: Val) -> Val {
    if codes.is_none() {
        cons(funs, locs)
    } else {
        let frec = vec![0, 1, vec![sym("v")], vec![xa_rec_guard_ast(sym("v"), head(codes), sym("cmod"), cmod)]];
        xa_rec_pred_frecs(tail(codes), tail(names), cmod, xa_sb_put(head(names), frec, funs), xa_sb_put(head(names), true, locs))
    }
}

/// Adds one pure, unit-local predicate definition `__xa_recg_<h>` per distinct record code reachable from the
/// unit's function signatures (struct constructors included), so record parameter, return and nested field
/// guards are single calls. Predicates take one untyped parameter, carry no capability and are never exported.
pub fn xa_rec_cmod_add_preds(cmod: Val) -> Val {
    let tt = xa_cmod_typtbl(cmod);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let names = xa_cmod_xcmfunord(cmod);
    let stk = (if ft.is_none() { None } else { xa_rec_sig_codes(names, ft, None) });
    if stk.is_none() {
        cmod
    } else {
        let set_2 = xa_rec_codes_close(stk, None);
        let codes = xa_rec_sort_strs(map_keys(set_2), None);
        let st0 = (if tt.is_none() { HashMap::new() } else { head(tail(tt)) });
        let an = xa_rec_assign_names(codes, None, (if st0.is_none() { HashMap::new() } else { st0 }), None);
        let cmod1 = xa_cmod_set_typtbl(cmod, vec![ft, head(an)]);
        let fr = xa_rec_pred_frecs(codes, tail(an), cmod1, xa_cmod_xcmfuns(cmod1), xa_cmod_xcmlocals(cmod1));
        let v = tail(tail(tail(cmod1)));
        xa_cmod_with_v(
            cmod1,
            map_put(map_put(map_put(v, 0, head(fr)), 1, xa_append_fast(names, tail(an))), 15, tail(fr))
        )
    }
}

/// Symbolic-length occurrences `(expr name nullable)` of the fields of record code `pt` read from `base` (Wave-T12
/// shared lengths across parameters and record fields). Nested records are walked with an explicit worklist; a
/// field below an optional key or a nullable record is read nil-tolerantly and is itself nullable.
pub fn xa_rec_len_occs(base: Val, pt: Val) -> Val {
    if al_truthy(&(xa_typ_rec_code_p(pt))) {
        xa_rec_len_occs_loop(vec![vec![xa_rec_code_fields(pt), base, None]], None)
    } else if (stringp(pt) && (pt.len() >= 8) && al_truthy(&(string_eq_at(pt, 0, "opt:rec:")))) {
        xa_rec_len_occs_loop(vec![
            vec![
                xa_rec_code_fields((&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                base,
                true
            ]
        ], None)
    } else {
        None
    }
}

/// Worker of `xa-rec-len-occs` over `(fields base ancestor-optional)` items.
pub fn xa_rec_len_occs_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        reverse(acc)
    } else if (nth(0, head(stk))).is_none() {
        xa_rec_len_occs_loop(tail(stk), acc)
    } else {
        let it = head(stk);
        let f = head(nth(0, it));
        let base = nth(1, it);
        let anc = nth(2, it);
        let qk = vec![sym("quote"), string_to_symbol(head(f))];
        let rd = if al_truthy(&(anc)) {
            vec![sym("if"), vec![sym("__xa_b_null"), base], None, vec![sym("__xa_b_map-get"), base, qk]]
        } else {
            vec![sym("__xa_b_map-get"), base, qk]
        };
        let fc = xa_rec_field_code(nth(2, f));
        let opt = if al_truthy(&(anc)) {
            anc
        } else {
            if (nth(1, f)).is_none() {
                true
            } else {
                if stringp(fc) {
                    (if (fc.len() >= 4) { string_eq_at(fc, 0, "opt:") } else { None })
                } else {
                    None
                }
            }
        };
        let rest = cons(vec![tail(nth(0, it)), base, anc], tail(stk));
        let nm = xa_vecn_ptype_sym(fc);
        if (!nm.is_none()) {
            xa_rec_len_occs_loop(rest, cons(vec![rd, nm, opt], acc))
        } else if al_truthy(&(xa_typ_rec_code_p(fc))) {
            xa_rec_len_occs_loop(cons(vec![xa_rec_code_fields(fc), rd, opt], rest), acc)
        } else if (stringp(fc) && (fc.len() >= 8) && al_truthy(&(string_eq_at(fc, 0, "opt:rec:")))) {
            xa_rec_len_occs_loop(cons(
                vec![
                    xa_rec_code_fields((&fc[4..fc.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                    rd,
                    true
                ],
                rest
            ), acc)
        } else {
            xa_rec_len_occs_loop(rest, acc)
        }
    }
}

/// Pushes a record form's items onto the vecn role-scan worklist: field types as value types, the row variable after
/// `&open` tagged `'row`, so one signature cannot use a header name both as a row variable and as a type.
pub fn xa_rec_roles_push(items: Val, rem: Val) -> Val {
    if pairp(items).is_none() {
        rem
    } else if (symbolp(head(items)) &&
        (!head(items).is_none()) &&
        (string_downcase(head(items).to_string()) == "&open")) {
        if (pairp(tail(items)) && symbolp(head(tail(items)))) {
            cons(cons(head(tail(items)), sym("row")), rem)
        } else {
            rem
        }
    } else if (pairp(head(items)) && al_truthy(&(xa_proper_list_p(head(items)))) && pairp(tail(head(items)))) {
        xa_rec_roles_push(tail(items), cons(cons(xa_rec_list_last(head(items)), None), rem))
    } else {
        xa_rec_roles_push(tail(items), rem)
    }
}

/// Last element of a non-empty proper list.
pub fn xa_rec_list_last(xs: Val) -> Val {
    if tail(xs).is_none() {
        head(xs)
    } else {
        xa_rec_list_last(tail(xs))
    }
}

/// Raises when a header name is used both as a row variable (`" row:<n>"` entries of the role scan) and as a value
/// type or a vector length in one signature.
pub fn xa_rec_chk_row_roles(keys: Val, lens: Val, vals: Val, fname: Val) -> Val {
    if keys.is_none() {
        true
    } else if ((head(keys).len() >= 5) && al_truthy(&(string_eq_at(head(keys), 0, " row:")))) {
        let nm = (&head(keys)[5..head(keys).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (al_truthy(&(xa_sb_has_p(nm, vals))) || al_truthy(&(xa_sb_has_p(nm, lens)))) {
            panic!("{}", concat("Type error in ", concat(fname.to_string(), concat(": ", concat(nm, " cannot be both a row variable and a type")))));
        } else {
            xa_rec_chk_row_roles(tail(keys), lens, vals, fname)
        }
    } else {
        xa_rec_chk_row_roles(tail(keys), lens, vals, fname)
    }
}

/// Bounded scan for a `record` / `!record` head anywhere in the forms, the fast-path gate of the record hooks
/// (like `xa-ta-has-alias-p` for aliases); past the node budget it answers t, which only costs speed.
pub fn xa_rec_forms_use_p(forms: Val) -> Val {
    xa_rec_forms_use_loop(vec![forms], 0)
}

/// Worker of `xa-rec-forms-use-p`.
pub fn xa_rec_forms_use_loop(stk: Val, n: Val) -> Val {
    if stk.is_none() {
        None
    } else if (n > 2000000) {
        true
    } else {
        let x = head(stk);
        if (symbolp(x) && (!x.is_none())) {
            if al_truthy(&(xa_str_in(string_downcase(x.to_string()), "record", "!record", "&record"))) {
                true
            } else {
                xa_rec_forms_use_loop(tail(stk), (n + 1))
            }
        } else if pairp(x) {
            xa_rec_forms_use_loop(cons(head(x), cons(tail(x), tail(stk))), (n + 1))
        } else {
            xa_rec_forms_use_loop(tail(stk), (n + 1))
        }
    }
}

/// True for a quoted keyword literal `':k`, the only key spelling record literal inference accepts.
pub fn xa_rec_kw_lit_p(x: Val) -> Val {
    if pairp(x) {
        if al_truthy(&(xa_rec_sym_is_p(head(x), "quote"))) {
            (pairp(tail(x)) && (tail(tail(x)).is_none() && (!(xa_rec_kw_name(nth(1, x))).is_none())))
        } else {
            None
        }
    } else {
        None
    }
}

/// True for an expanded keyword-key map literal step `(map-put m ':k v)` (the reader expands `(map ':k v ...)` into
/// a `map-put` chain), so the pre-scans route the unit through the generic checker that infers literal records.
pub fn xa_rec_kw_put_p(hn: Val, args: Val) -> Val {
    if (hn == "map-put") {
        if pairp(args) {
            (if pairp(tail(args)) { xa_rec_kw_lit_p(nth(1, args)) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Rejects a declared type name that starts with a space: `|...|` symbols can spell one, and names starting with
/// `" rec"` are reserved for the checker's record encoding.
pub fn xa_rec_chk_decl_name(nm: Val) -> Val {
    if (stringp(nm) && (nm.len() > 0) && (al_at(nm, 0) == 32)) {
        panic!("{}", concat("Type error: type name |", concat(nm, "| is reserved: names may not start with a space")));
    } else {
        true
    }
}

/// Raw field types of a record form, in canonical order (used by the surface walkers).
pub fn xa_rec_raw_field_types(typ: Val) -> Val {
    xa_rec_raw_field_types_loop(xa_rec_p_fields(xa_rec_parse(typ)), None)
}

/// Worker of `xa-rec-raw-field-types`.
pub fn xa_rec_raw_field_types_loop(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        xa_rec_raw_field_types_loop(tail(fields), cons(nth(2, head(fields)), acc))
    }
}

/// Interface spelling of a raw type: every record form inside it gets its fields sorted by key (row variable and
/// field spellings kept), so reordering a record's fields in the source leaves the export interface text unchanged.
pub fn xa_rec_sort_raw(typ: Val) -> Val {
    if al_truthy(&(xa_rec_type_p(typ))) {
        let pr = xa_rec_parse(typ);
        cons(
            head(typ),
            xa_append_fast(
                xa_rec_sort_raw_fields(xa_rec_p_fields(pr), None),
                (if (!xa_rec_p_row(pr).is_none()) { vec![sym("&open"), string_to_symbol(xa_rec_p_row(pr))] } else { (if al_truthy(&(xa_rec_p_open(pr))) { vec![sym("&open")] } else { None }) })
            )
        )
    } else if (pairp(typ) &&
        al_truthy(&(xa_proper_list_p(typ))) &&
        (!(al_truthy(&(xa_rec_sym_is_p(head(typ), "quote")))))) {
        xa_rec_sort_raw_list(typ, None)
    } else {
        typ
    }
}

/// Maps `xa-rec-sort-raw` over a type application.
pub fn xa_rec_sort_raw_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_rec_sort_raw_list(tail(xs), cons(xa_rec_sort_raw(head(xs)), acc))
    }
}

/// Sorted raw field entries of a parsed record.
pub fn xa_rec_sort_raw_fields(fields: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let f = head(fields);
        let k = string_to_symbol(head(f));
        let rt = xa_rec_sort_raw(nth(2, f));
        xa_rec_sort_raw_fields(tail(fields), cons((if al_truthy(&(nth(1, f))) { vec![k, rt] } else { vec![k, sym(":opt"), rt] }), acc))
    }
}

/// Interface parameter list with record types in sorted spelling (`xa-rec-sort-raw`); markers kept verbatim.
pub fn xa_rec_sort_raw_params(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else if pairp(ps).is_none() {
        xa_rev_prepend(acc, ps)
    } else if (pairp(head(ps)) && pairp(tail(head(ps)))) {
        xa_rec_sort_raw_params(tail(ps), cons(cons(head(head(ps)), cons(xa_rec_sort_raw(nth(1, head(ps))), tail(tail(head(ps))))), acc))
    } else {
        xa_rec_sort_raw_params(tail(ps), cons(head(ps), acc))
    }
}

/// Collects the unit's record-valued aliases `(type Name (record ...))` (and plain aliases of them) into a table
/// name -> record form, so the refinement desugar can read a parameter typed `Config` as its record. A
/// parameterized alias `(type (Cfg a) T)` records `(" ?palias" params T)`, instantiated at each `(Cfg X)` use.
pub fn xa_rec_collect_aliases(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "type") &&
            al_truthy(&(xa_proper_list_p(f))) &&
            (xa_list_len(f) == 3)) {
            xa_rec_collect_aliases(tail(forms), xa_rec_alias_entry(nth(1, f), nth(2, f), acc))
        } else {
            xa_rec_collect_aliases(tail(forms), acc)
        }
    }
}

/// Adds one `type` declaration (header `hdr`, target `tgt`) to the record alias table when it can denote a
/// record: a plain alias of a record form or a name, or a parameterized alias of a record form, name or application.
pub fn xa_rec_alias_entry(hdr: Val, tgt: Val, acc: Val) -> Val {
    if (symbolp(hdr) &&
        (!hdr.is_none()) &&
        (al_truthy(&(xa_rec_type_p(tgt))) || (symbolp(tgt) && (!tgt.is_none())))) {
        xa_avl_put(string_downcase(hdr.to_string()), tgt, acc)
    } else if (pairp(hdr) &&
        al_truthy(&(xa_proper_list_p(hdr))) &&
        symbolp(head(hdr)) &&
        (!head(hdr).is_none()) &&
        pairp(tail(hdr)) &&
        (al_truthy(&(xa_rec_type_p(tgt))) ||
            (symbolp(tgt) && (!tgt.is_none())) ||
            (pairp(tgt) && al_truthy(&(xa_proper_list_p(tgt)))))) {
        xa_avl_put(
            string_downcase(head(hdr).to_string()),
            vec![" ?palias", xa_rec_hdr_params(tail(hdr), None), tgt],
            acc
        )
    } else {
        acc
    }
}

/// Lowercased parameter names of a parameterized alias header (a constrained `(a Trait)` parameter by its name).
pub fn xa_rec_hdr_params(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else if (pairp(head(ps)) && symbolp(head(head(ps)))) {
        xa_rec_hdr_params(tail(ps), cons(string_downcase(head(head(ps)).to_string()), acc))
    } else if symbolp(head(ps)) {
        xa_rec_hdr_params(tail(ps), cons(string_downcase(head(ps).to_string()), acc))
    } else {
        xa_rec_hdr_params(tail(ps), cons("", acc))
    }
}

/// Record form a raw annotation denotes for refinement purposes: the form itself, or the target of a
/// record-valued alias; nil otherwise.
pub fn xa_rec_refine_target(rawt: Val, ratab: Val) -> Val {
    xa_rec_refine_target_loop(rawt, ratab, 0)
}

/// Follows plain alias chains (`(type Cfg2 Cfg1)`) and parameterized alias applications (`(Cfg str)`, its
/// parameters substituted) up to 16 hops to the record form they name, else nil.
pub fn xa_rec_refine_target_loop(x: Val, ratab: Val, n: Val) -> Val {
    if al_truthy(&(xa_rec_type_p(x))) {
        x
    } else if (ratab.is_none() || (n >= 16)) {
        None
    } else if (symbolp(x) && (!x.is_none())) {
        let e = xa_sb_get_val(string_downcase(x.to_string()), ratab);
        if al_truthy(&(xa_rec_palias_p(e))) {
            None
        } else {
            xa_rec_refine_target_loop(e, ratab, (n + 1))
        }
    } else if (pairp(x) && al_truthy(&(xa_proper_list_p(x))) && symbolp(head(x)) && (!head(x).is_none())) {
        xa_rec_refine_target_loop(xa_rec_palias_app(xa_sb_get_val(string_downcase(head(x).to_string()), ratab), tail(x)), ratab, (n + 1))
    } else {
        None
    }
}

/// True for a parameterized alias entry of the record alias table.
pub fn xa_rec_palias_p(e: Val) -> Val {
    (pairp(e) && (head(e) == " ?palias"))
}

/// Body of parameterized alias entry `e` instantiated with type arguments `args`, or nil when `e` is no such
/// entry or the arity differs.
pub fn xa_rec_palias_app(e: Val, args: Val) -> Val {
    if (al_truthy(&(xa_rec_palias_p(e))) && (xa_list_len(nth(1, e)) == xa_list_len(args))) {
        xa_rec_psubst(nth(2, e), xa_rec_zip_env(nth(1, e), args, None))
    } else {
        None
    }
}

/// Lookup table parameter name -> type argument.
pub fn xa_rec_zip_env(ps: Val, args: Val, acc: Val) -> Val {
    if (ps.is_none() || args.is_none()) {
        acc
    } else {
        xa_rec_zip_env(tail(ps), tail(args), xa_avl_put(head(ps), head(args), acc))
    }
}

/// Raw type `x` with every parameter symbol bound in `env` replaced by its argument (a row name after `&open`
/// stays verbatim, so the record form always parses).
pub fn xa_rec_psubst(x: Val, env: Val) -> Val {
    if (symbolp(x) &&
        (!x.is_none()) &&
        (!(al_eq(x, true))) &&
        (!(xa_sb_has_p(string_downcase(x.to_string()), env)).is_none())) {
        xa_sb_get_val(string_downcase(x.to_string()), env)
    } else if (pairp(x) && al_truthy(&(xa_proper_list_p(x)))) {
        xa_rec_psubst_list(x, env, None)
    } else {
        x
    }
}

/// Maps `xa-rec-psubst` over the elements of a raw type application.
pub fn xa_rec_psubst_list(xs: Val, env: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_rec_sym_is_p(head(xs), "&open"))) {
        xa_rev_prepend(acc, xs)
    } else {
        xa_rec_psubst_list(tail(xs), env, cons(xa_rec_psubst(head(xs), env), acc))
    }
}

/// Base spelling of a raw type for the record refinement lowering: an inline refinement `(i64 p (> p 0))` on a
/// record field (at any record depth, also under `(? ...)`) is replaced by its base, its predicate going to the
/// synthesized contract; every other type is kept verbatim.
pub fn xa_rec_strip_ref(typ: Val, tnames: Val, tpset: Val) -> Val {
    let uw = xa_ref_unwrap_opt(typ, 0);
    if (tail(uw) == 0) {
        xa_rec_strip_ref_core(typ, tnames, tpset)
    } else {
        xa_ref_rewrap_opt(xa_rec_strip_ref_core(head(uw), tnames, tpset), tail(uw))
    }
}

/// `xa-rec-strip-ref` of a type with its `(? ...)` wrappers already peeled.
pub fn xa_rec_strip_ref_core(typ: Val, tnames: Val, tpset: Val) -> Val {
    if al_truthy(&(xa_rec_type_p(typ))) {
        cons(head(typ), xa_rec_strip_ref_items(tail(typ), tnames, tpset, None))
    } else if (!(xa_ref_ctr_parts(typ, tnames)).is_none()) {
        xa_ref_ctr_strip(typ, tnames, tpset)
    } else if (xa_ref_spec_kind(typ, tnames, tpset) == 2) {
        head(typ)
    } else {
        typ
    }
}

/// Strips the field types of a record form's items (`(:k T)`, `(:k :opt T)`), keeping `&open` and its row.
pub fn xa_rec_strip_ref_items(items: Val, tnames: Val, tpset: Val, acc: Val) -> Val {
    if pairp(items).is_none() {
        xa_rev_prepend(acc, items)
    } else if al_truthy(&(xa_rec_sym_is_p(head(items), "&open"))) {
        xa_rev_prepend(acc, items)
    } else if (pairp(head(items)) &&
        al_truthy(&(xa_proper_list_p(head(items)))) &&
        (xa_list_len(head(items)) == 2)) {
        xa_rec_strip_ref_items(tail(items), tnames, tpset, cons(vec![head(head(items)), xa_rec_strip_ref(nth(1, head(items)), tnames, tpset)], acc))
    } else if (pairp(head(items)) &&
        al_truthy(&(xa_proper_list_p(head(items)))) &&
        (xa_list_len(head(items)) == 3)) {
        xa_rec_strip_ref_items(tail(items), tnames, tpset, cons(
            vec![head(head(items)), nth(1, head(items)), xa_rec_strip_ref(nth(2, head(items)), tnames, tpset)],
            acc
        ))
    } else {
        xa_rec_strip_ref_items(tail(items), tnames, tpset, cons(head(items), acc))
    }
}

/// Fresh local naming a field read below value `to`: distinct from every enclosing one (it extends `to`'s own
/// name), so a nested `null` / `has` test narrows a variable, never a `map-get` expression.
pub fn xa_rec_rf_var(to: Val) -> Val {
    if (symbolp(to) && (!to.is_none()) && al_truthy(&(xa_ref_prefix_p(to.to_string(), "__xa_rf")))) {
        string_to_symbol(concat(to.to_string(), "_"))
    } else {
        string_to_symbol("__xa_rf")
    }
}

/// Conjoins the field predicates of a record over local `to`. Each field is read with the shadow-proof
/// `__xa_b_map-get` into a fresh `let` local the field predicate tests; an optional field only checks when its
/// key is present (`(or (not (__xa_b_map-has to ...)) pred)`, which narrows `to`), so an absent field never traps.
pub fn xa_rec_refine_fields(fields: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val, ratab: Val, depth: Val, acc: Val) -> Val {
    if fields.is_none() {
        acc
    } else {
        let f = head(fields);
        let qk = vec![sym("quote"), string_to_symbol(head(f))];
        let v = xa_rec_rf_var(to);
        let p0 = xa_rec_refine_one(nth(2, f), v, rtab, tnames, tpset, ctx, ratab, depth);
        let p = if p0.is_none() {
            None
        } else {
            vec![sym("let"), vec![vec![v, vec![sym("__xa_b_map-get"), to, qk]]], p0]
        };
        let gp = (if p.is_none() { None } else { (if al_truthy(&(nth(1, f))) { p } else { vec![sym("or"), vec![sym("__xa_b_not"), vec![sym("__xa_b_map-has"), to, qk]], p] }) });
        xa_rec_refine_fields(tail(fields), to, rtab, tnames, tpset, ctx, ratab, depth, xa_ref_conj(acc, gp))
    }
}

/// Predicate a field type contributes over `to`: a nested record recurses (bounded by the depth limit), any
/// other type goes through the ordinary refinement split `xa-ref-type-pred`.
pub fn xa_rec_refine_one(ftype: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val, ratab: Val, depth: Val) -> Val {
    let rt = xa_rec_refine_target(ftype, ratab);
    if (!rt.is_none()) {
        let _d = xa_rec_chk_depth((depth + 1));
        xa_rec_refine_fields(xa_rec_p_fields(xa_rec_parse(rt)), to, rtab, tnames, tpset, ctx, ratab, (depth + 1), None)
    } else {
        let r = xa_ref_type_pred(ftype, to, rtab, tnames, tpset, ctx);
        if r.is_none() {
            None
        } else {
            tail(r)
        }
    }
}

/// Binder contract of a record-typed parameter or return (`(base . pred)`), or nil when no field is refined (or the
/// name is a generic type parameter of `tpset`, which shadows a record alias of the same spelling);
/// the base type keeps its spelling with inline field refinements stripped (`xa-rec-strip-ref`), and alias
/// expansion reduces refined field aliases to their base later.
pub fn xa_rec_refine_pred(rawt: Val, to: Val, rtab: Val, tnames: Val, tpset: Val, ctx: Val, ratab: Val) -> Val {
    let rt = xa_ref_recal_tgt(rawt, ratab, tpset);
    if rt.is_none() {
        None
    } else {
        let p = xa_rec_refine_fields(xa_rec_p_fields(xa_rec_parse(rt)), to, rtab, tnames, tpset, ctx, ratab, 1, None);
        if p.is_none() {
            None
        } else {
            cons(xa_rec_strip_ref(rawt, tnames, tpset), p)
        }
    }
}

/// True when a record type (directly, under `(? ...)`, or nested in a field) has a field type that may be an
/// inline refinement spec (a list of 3+ items), so the refinement desugar's shallow scan runs on its unit.
pub fn xa_rec_ref_scan_p(typ: Val) -> Val {
    xa_rec_ref_scan_loop(vec![typ], 0)
}

/// Worklist worker of `xa-rec-ref-scan-p`, bounded by a node budget.
pub fn xa_rec_ref_scan_loop(stk: Val, n: Val) -> Val {
    if (stk.is_none() || (n > 4096)) {
        None
    } else {
        let x = head(stk);
        if al_truthy(&(xa_rec_type_p(x))) {
            xa_rec_ref_scan_loop(xa_rec_ref_scan_items(tail(x), tail(stk)), (n + 1))
        } else if (pairp(x) &&
            al_truthy(&(xa_proper_list_p(x))) &&
            (xa_list_len(x) == 2) &&
            al_truthy(&(xa_rec_sym_is_p(head(x), "?")))) {
            xa_rec_ref_scan_loop(cons(nth(1, x), tail(stk)), (n + 1))
        } else if ((n > 0) && al_truthy(&(xa_ref_spec_maybe_p(x)))) {
            true
        } else {
            xa_rec_ref_scan_loop(tail(stk), (n + 1))
        }
    }
}

/// Pushes the field type of every `(:k T)` / `(:k :opt T)` item of a record form onto `stk`.
pub fn xa_rec_ref_scan_items(items: Val, stk: Val) -> Val {
    if pairp(items).is_none() {
        stk
    } else if (pairp(head(items)) &&
        al_truthy(&(xa_proper_list_p(head(items)))) &&
        (xa_list_len(head(items)) >= 2)) {
        xa_rec_ref_scan_items(tail(items), cons(head(reverse(head(items))), stk))
    } else {
        xa_rec_ref_scan_items(tail(items), stk)
    }
}

/// Body-wrapping guard `g` of record-typed parameter `p` prefixed by an inline `mapp` test: the predicate call proves
/// nothing to AIR lowering, while the `mapp` conjunct refines `p` to kind `map` for the whole guarded body, so every
/// `get`/`put` on the parameter takes the inline HAMT path. Any other guard is returned unchanged.
pub fn xa_rec_param_guard_refine(p: Val, pt: Val, g: Val) -> Val {
    if ((!g.is_none()) && al_truthy(&(xa_typ_rec_code_p(pt)))) {
        vec![sym("and"), vec![sym("__xa_b_mapp"), p], g]
    } else {
        g
    }
}

/// True for a closed-world record kind (see `xa-air-l-cw-*`): `(M "<canon>")` for a value that passed, or provably
/// satisfies, the record predicate of canonical text `canon`, or `(L (key . kind) ...)` for a map built by a literal
/// `(map)` / keyword `map-put` chain holding exactly those distinct keys. Both are maps; a guard is never `L`.
pub fn xa_rec_cw_k_p(k: Val) -> Val {
    (pairp(k) && (al_eq(head(k), sym("m")) || al_eq(head(k), sym("l"))))
}

/// Closed-world kind every value passing the record field guard of field type code `fc` has (mirroring
/// `xa-rec-field-guard`): `'any` when the field has no guard, the AIR kind of a primitive guard, `(M canon)` for a
/// nested record, `(O . k)` for a nullable one, and `'none` (never provable) for every other code. `num`/`number` stay
/// `'none`: a user `Num`/`Number` struct, ADT or alias may shadow them, and the field guard then checks that type.
pub fn xa_rec_cw_fkind(fc: Val) -> Val {
    if (stringp(fc) && (fc.len() >= 5) && al_truthy(&(string_eq_at(fc, 0, "opt:")))) {
        let ik = xa_rec_cw_fkind_nonopt(xa_air_l_strip_opt_pfx(fc));
        if (al_eq(ik, sym("any")) || al_eq(ik, sym("none")) || (ik == "list")) {
            ik
        } else {
            cons(sym("o"), ik)
        }
    } else {
        xa_rec_cw_fkind_nonopt(fc)
    }
}

/// `xa-rec-cw-fkind` of a code without an `opt:` prefix.
pub fn xa_rec_cw_fkind_nonopt(fc: Val) -> Val {
    if ((fc == 0) || fc.is_none() || (fc == "bool")) {
        sym("any")
    } else if (fc == 1) {
        "fix"
    } else if al_truthy(&(xa_typ_rec_code_p(fc))) {
        vec![sym("m"), xa_rec_code_canon(fc)]
    } else if (!stringp(fc)) {
        sym("none")
    } else if al_truthy(&(xa_air_l_cmod_in_str_list_p(
        fc,
        vec![
            "i64",
            "int",
            "integer",
            "f64",
            "str",
            "sym",
            "pair",
            "list",
            "map",
            "fn",
            "i64-vec",
            "f64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec"
        ]
    ))) {
        xa_air_l_guard_kind_sym(fc)
    } else {
        sym("none")
    }
}

/// Closed-world field table `(open-p (key required-p fkind) ...)` of a record's canonical text.
pub fn xa_rec_cw_fields(canon: Val) -> Val {
    let pr = xa_rec_code_parse(concat("rec:", canon));
    cons(xa_rec_p_open(pr), xa_rec_cw_fields_loop(xa_rec_p_fields(pr), None))
}

/// Worker of `xa-rec-cw-fields` over parsed `(key req canonT)` fields.
pub fn xa_rec_cw_fields_loop(fs: Val, acc: Val) -> Val {
    if fs.is_none() {
        reverse(acc)
    } else {
        let f = head(fs);
        xa_rec_cw_fields_loop(tail(fs), cons(vec![head(f), nth(1, f), xa_rec_cw_fkind(xa_rec_field_code(nth(2, f)))], acc))
    }
}

/// True when a value of kind `vk` passes a field guard of closed-world kind `fk`.
pub fn xa_rec_cw_val_ok_p(vk: Val, fk: Val) -> Val {
    if al_eq(fk, sym("any")) {
        true
    } else if al_eq(fk, sym("none")) {
        None
    } else {
        xa_air_l_cw_sat_p(vk, fk)
    }
}

/// Entry `(key . kind)` of key `k` in a literal kind's entry list, else nil.
pub fn xa_rec_cw_ent(k: Val, ents: Val) -> Val {
    if ents.is_none() {
        None
    } else if (head(head(ents)) == k) {
        head(ents)
    } else {
        xa_rec_cw_ent(k, tail(ents))
    }
}

/// Field `(key req fkind)` of key `k` in a closed-world field list, else nil.
pub fn xa_rec_cw_field(k: Val, fs: Val) -> Val {
    if fs.is_none() {
        None
    } else if (head(head(fs)) == k) {
        head(fs)
    } else {
        xa_rec_cw_field(k, tail(fs))
    }
}

/// True when the literal entries `ents` satisfy every field of `fs`: a required field present, and each present field's
/// value kind passing its guard.
pub fn xa_rec_cw_lit_fields_ok_p(fs: Val, ents: Val) -> Val {
    if fs.is_none() {
        true
    } else {
        let f = head(fs);
        let hit = xa_rec_cw_ent(head(f), ents);
        if hit.is_none() {
            if al_truthy(&(nth(1, f))) {
                None
            } else {
                xa_rec_cw_lit_fields_ok_p(tail(fs), ents)
            }
        } else if al_truthy(&(xa_rec_cw_val_ok_p(tail(hit), nth(2, f)))) {
            xa_rec_cw_lit_fields_ok_p(tail(fs), ents)
        } else {
            None
        }
    }
}

/// True when every literal key is a declared field (the exactness a closed record's predicate checks).
pub fn xa_rec_cw_lit_keys_in_p(ents: Val, fs: Val) -> Val {
    if ents.is_none() {
        true
    } else if (xa_rec_cw_field(head(head(ents)), fs)).is_none() {
        None
    } else {
        xa_rec_cw_lit_keys_in_p(tail(ents), fs)
    }
}

/// True when every map of literal kind `lk` passes the record predicate of `canon`.
pub fn xa_rec_cw_lit_sat_p(lk: Val, canon: Val) -> Val {
    let tb = xa_rec_cw_fields(canon);
    if al_truthy(&(xa_rec_cw_lit_fields_ok_p(tail(tb), tail(lk)))) {
        al_or(head(tb), || xa_rec_cw_lit_keys_in_p(tail(lk), tail(tb)))
    } else {
        None
    }
}

/// True when every value of kind `k` passes record guard kind `g` (`(M canon)`): the same canonical record, or a literal
/// satisfying it. Distinct canonical texts are never related, so any other shape keeps its guard.
pub fn xa_rec_cw_sat_p(k: Val, g: Val) -> Val {
    if (k == g) {
        true
    } else if (!(al_eq(head(g), sym("m")))) {
        None
    } else if (pairp(k) && al_eq(head(k), sym("l"))) {
        xa_rec_cw_lit_sat_p(k, nth(1, g))
    } else {
        None
    }
}

/// Upper bound of two closed-world kinds at least one of which is a record kind: a literal joins the record it
/// satisfies, and every other mix widens to plain `map` (joined on with the other side).
pub fn xa_rec_cw_join_any(a: Val, b: Val) -> Val {
    if (!al_truthy(&(xa_rec_cw_k_p(b)))) {
        xa_air_l_cw_join_nonopt("map", b)
    } else if (!al_truthy(&(xa_rec_cw_k_p(a)))) {
        xa_air_l_cw_join_nonopt(a, "map")
    } else if (a == b) {
        a
    } else if (al_eq(head(a), sym("m")) &&
        al_eq(head(b), sym("l")) &&
        al_truthy(&(xa_rec_cw_lit_sat_p(b, nth(1, a))))) {
        a
    } else if (al_eq(head(b), sym("m")) &&
        al_eq(head(a), sym("l")) &&
        al_truthy(&(xa_rec_cw_lit_sat_p(a, nth(1, b))))) {
        b
    } else {
        "map"
    }
}

/// Keyword name of a quoted keyword literal argument AST (`':k` -> `":k"`), else nil.
pub fn xa_rec_cw_qkey(x: Val) -> Val {
    if al_truthy(&(xa_rec_kw_lit_p(x))) {
        xa_rec_kw_name(nth(1, x))
    } else {
        None
    }
}

/// Closed-world frame of a builtin call: `(rput key bn)` for `put`/`map-put` with a quoted keyword key, `(rget key bn)`
/// for a 2-argument `get`/`map-get` with one, `(rlit keys)` for a keyword-keyed `map` literal (or the empty
/// `(make-map)` its sugar expands from), else `(bi bn argc)`.
pub fn xa_rec_cw_bi_frame(bn: Val, args: Val, argc: Val) -> Val {
    if ((argc == 3) &&
        ((bn == "put") || (bn == "map-put")) &&
        (!(xa_rec_cw_qkey(nth(1, args))).is_none())) {
        vec![sym("rput"), xa_rec_cw_qkey(nth(1, args)), bn]
    } else if ((argc == 2) &&
        ((bn == "get") || (bn == "map-get")) &&
        (!(xa_rec_cw_qkey(nth(1, args))).is_none())) {
        vec![sym("rget"), xa_rec_cw_qkey(nth(1, args)), bn]
    } else if ((argc == 0) && (bn == "make-map")) {
        vec![sym("rlit"), None]
    } else if ((bn == "map") && (!(al_eq(xa_rec_cw_lit_keys(args, None), sym("bad"))))) {
        vec![sym("rlit"), xa_rec_cw_lit_keys(args, None)]
    } else {
        let vf = xa_vlin_sv_cw_frame(bn, args, argc);
        if vf.is_none() {
            vec![sym("bi"), bn, argc]
        } else {
            vf
        }
    }
}

/// Keys of a `(map ':k1 v1 ...)` literal's argument ASTs in order, or `'bad` unless every key is a quoted keyword and
/// the arguments pair up.
pub fn xa_rec_cw_lit_keys(args: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else if ((!pairp(args)) || (!pairp(tail(args))) || xa_rec_cw_qkey(head(args)).is_none()) {
        sym("bad")
    } else {
        xa_rec_cw_lit_keys(tail(tail(args)), cons(xa_rec_cw_qkey(head(args)), acc))
    }
}

/// Literal kind of the entries `keys` with value kinds at the odd positions of `kinds` (push order), inserted in order
/// like the `map-put` chain the literal lowers to, so a repeated key keeps its last value.
pub fn xa_rec_cw_lit_kind(keys: Val, kinds: Val, ents: Val) -> Val {
    if (keys.is_none() || (!pairp(kinds)) || (!pairp(tail(kinds)))) {
        cons(sym("l"), ents)
    } else {
        xa_rec_cw_lit_kind(tail(keys), tail(tail(kinds)), xa_append_fast(
            xa_rec_cw_drop_ent(head(keys), ents, None),
            vec![cons(head(keys), xa_air_l_cw_k1(nth(1, kinds)))]
        ))
    }
}

/// Kind of a keyword `put` of a value of kind `kv` under key `k` into a map of kind `k0`: a record stays itself when the
/// value passes the field's guard (or the key is an extra key of an open record), a literal records the entry, and
/// anything else takes the builtin's own result kind.
pub fn xa_rec_cw_put_kind(k: Val, bn: Val, ks: Val, ctx: Val) -> Val {
    let k0 = head(ks);
    let kv = nth(2, ks);
    if al_eq(k0, sym("bot")) {
        sym("bot")
    } else if (pairp(k0) && al_eq(head(k0), sym("m"))) {
        let tb = xa_rec_cw_fields_memo(nth(1, k0), ctx);
        let f = xa_rec_cw_field(k, tail(tb));
        if f.is_none() {
            if al_truthy(&(head(tb))) {
                k0
            } else {
                "map"
            }
        } else if al_truthy(&(xa_rec_cw_val_ok_p(kv, nth(2, f)))) {
            k0
        } else {
            "map"
        }
    } else if (pairp(k0) && al_eq(head(k0), sym("l"))) {
        cons(sym("l"), xa_append_fast(xa_rec_cw_drop_ent(k, tail(k0), None), vec![cons(k, kv)]))
    } else {
        xa_air_l_cw_bi_kind(bn, 3, ks)
    }
}

/// Literal entries without key `k`.
pub fn xa_rec_cw_drop_ent(k: Val, ents: Val, acc: Val) -> Val {
    if ents.is_none() {
        reverse(acc)
    } else if (head(head(ents)) == k) {
        xa_rec_cw_drop_ent(k, tail(ents), acc)
    } else {
        xa_rec_cw_drop_ent(k, tail(ents), cons(head(ents), acc))
    }
}

/// Kind of a keyword `get` of key `k` from a map of kind `k0`: a required record field's guard kind (nullable for an
/// optional field), a literal entry's kind (`nil` when absent), else the builtin's own result kind.
pub fn xa_rec_cw_get_kind(k: Val, bn: Val, ks: Val, ctx: Val) -> Val {
    let k0 = head(ks);
    if al_eq(k0, sym("bot")) {
        sym("bot")
    } else if (pairp(k0) && al_eq(head(k0), sym("m"))) {
        let f = xa_rec_cw_field(k, tail(xa_rec_cw_fields_memo(nth(1, k0), ctx)));
        if (f.is_none() || al_eq(nth(2, f), sym("any")) || al_eq(nth(2, f), sym("none"))) {
            sym("none")
        } else if al_truthy(&(nth(1, f))) {
            nth(2, f)
        } else {
            xa_air_l_cw_join("nil", nth(2, f))
        }
    } else if (pairp(k0) && al_eq(head(k0), sym("l"))) {
        let e = xa_rec_cw_ent(k, tail(k0));
        if e.is_none() {
            "nil"
        } else {
            tail(e)
        }
    } else {
        xa_air_l_cw_bi_kind(bn, 2, ks)
    }
}

/// Run one closed-world record frame (`rput`, `rget`, `rlit`) over kind stack `vs`, returning `(new-stack . ctx)` (the
/// context's field-table memo slot 9 is filled for the record a `put`/`get` reads).
pub fn xa_rec_cw_step(fr: Val, vs: Val, ctx: Val) -> Val {
    if al_eq(head(fr), sym("vop")) {
        xa_vlin_sv_cw_step(fr, vs, ctx)
    } else if al_eq(head(fr), sym("rlit")) {
        let pr = xa_air_l_cw_take(vs, al_wrap((2 * xa_list_len(nth(1, fr)))), None);
        cons(cons(xa_rec_cw_lit_kind(nth(1, fr), head(pr), None), tail(pr)), ctx)
    } else {
        let put_p = al_eq(head(fr), sym("rput"));
        let pr = xa_air_l_cw_take(vs, (if al_truthy(&(put_p)) { 3 } else { 2 }), None);
        let ks = xa_air_l_cw_k1_all(head(pr), None);
        let k0 = head(ks);
        let ctx1 = if (pairp(k0) && al_eq(head(k0), sym("m"))) {
            xa_rec_cw_memo_fill(nth(1, k0), ctx)
        } else {
            ctx
        };
        cons(
            cons(
                if al_truthy(&(put_p)) {
                    xa_rec_cw_put_kind(nth(1, fr), nth(2, fr), ks, ctx1)
                } else {
                    xa_rec_cw_get_kind(nth(1, fr), nth(2, fr), ks, ctx1)
                },
                tail(pr)
            ),
            ctx1
        )
    }
}

/// Closed-world field table of `canon` from the context memo (slot 9), parsing it when absent.
pub fn xa_rec_cw_fields_memo(canon: Val, ctx: Val) -> Val {
    let hit = xa_sb_get_val(canon, ctx[9]);
    if hit.is_none() {
        xa_rec_cw_fields(canon)
    } else {
        hit
    }
}

/// Context with `canon`'s closed-world field table memoized in slot 9 (field tables are never nil).
pub fn xa_rec_cw_memo_fill(canon: Val, ctx: Val) -> Val {
    if al_truthy(&(xa_sb_has_p(canon, ctx[9]))) {
        ctx
    } else {
        xa_air_l_cw_ctx_set(ctx, 9, xa_sb_put(canon, xa_rec_cw_fields(canon), ctx[9]))
    }
}

/// Struct kind of a raw struct constructor `(__xa_raw_{f64,i64}_struct 'tag f1 ... fn)`: its `n` fields and tag are
/// exactly what the struct guard checks (the plain raw kind when the tag is not a symbol).
pub fn xa_air_l_cw_raw_ctor_kind(f64_p: Val, args: Val, argc: Val) -> Val {
    let tg = (if pairp(args) { xa_air_l_unwrap_tag_sym(head(args)) } else { None });
    if (symbolp(tg) && (!tg.is_none()) && (argc >= 2)) {
        vec![
            sym("s"),
            (if al_truthy(&(f64_p)) { sym("raw-f64-struct") } else { sym("raw-i64-struct") }),
            al_wrap((argc - 1)),
            symbol_to_string(tg)
        ]
    } else if al_truthy(&(f64_p)) {
        "raw-f64-struct"
    } else {
        "raw-i64-struct"
    }
}

/// Struct/tuple kind of a builtin `(vec x0 ...)` call: boxed struct when `x0` is a quoted non-nil symbol, ADT tag range
/// with exact length when `x0` is a fixnum literal, else plain tuple `(S tup argc)`.
pub fn xa_air_l_cw_vec_lit_kind(args: Val, argc: Val) -> Val {
    let a0 = (if pairp(args) { head(args) } else { None });
    if (argc < 1) {
        vec![sym("s"), sym("tup"), 0]
    } else if (pairp(a0) &&
        al_truthy(&(xa_air_proper_list_p(a0))) &&
        (xa_list_len(a0) == 2) &&
        al_truthy(&(xa_air_l_sym_eq(head(a0), "quote"))) &&
        symbolp(nth(1, a0)) &&
        (!(nth(1, a0)).is_none())) {
        vec![sym("s"), sym("struct"), al_wrap((argc - 1)), symbol_to_string(nth(1, a0))]
    } else if (numberp(a0) && (!f64p(a0)) && al_truthy(&(xa_air_l_fixnum_fits(a0)))) {
        vec![sym("r"), a0, a0, argc]
    } else {
        vec![sym("s"), sym("tup"), argc]
    }
}

/// The kind a verified plain-vector hypothesis assumes: a plain boxed vector of unknown length.
pub fn xa_cwh_plain_kind() -> Val {
    vec![sym("s"), sym("tup"), None]
}

/// True when every value of closed-world kind `k` is a plain tag-5 boxed vector (subtag 104): a plain vector or tuple,
/// a boxed struct, a `pvec` root, or an ADT value (`(R lo hi ...)`, which also types a vector literal whose first
/// element is a fixnum).
pub fn xa_cwh_plain_k_p(k: Val) -> Val {
    (
        pairp(k) &&
        (
            pairp(tail(k)) &&
            (
                al_eq(head(k), sym("r")) ||
                (
                    al_eq(head(k), sym("s")) &&
                    (
                        al_eq(nth(1, k), sym("tup")) ||
                        (al_eq(nth(1, k), sym("struct")) || al_eq(nth(1, k), sym("pvec")))
                    )
                )
            )
        )
    )
}

/// True when an argument of kind `k` satisfies hypothesis `h` (`'bot`, a value that never arrives, satisfies all).
pub fn xa_cwh_sat_p(k: Val, h: Val) -> Val {
    if al_eq(k, sym("bot")) {
        true
    } else if al_truthy(&(xa_cwh_plain_k_p(h))) {
        xa_cwh_plain_k_p(k)
    } else {
        xa_air_l_cw_sat_p(k, h)
    }
}

/// Hypothesis-eligible helpers: non-entry `def-` definitions that are neither hook names nor explicitly exported,
/// mapped to their def records (a name defined twice maps to `'dup` and is never eligible). A unit record predicate
/// `__xa_recg_*` never is: synthesized guards call it before their parameter's guard kind holds, which the walk (binding
/// each parameter to its guard kind throughout the body) would otherwise count as a proof.
pub fn xa_cwh_elig(defs: Val, locals: Val, exports: Val, tfn: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        xa_cwh_elig(tail(defs), locals, exports, tfn, (if (!(stringp(nm) && al_truthy(&(xa_sb_get_val(nm, locals))))) { acc } else { (if al_truthy(&(xa_sb_has_p(nm, acc))) { xa_sb_put(nm, sym("dup"), acc) } else { (if ((!(nth(5, d)).is_none()) ||
            (nm == tfn) ||
            al_truthy(&(xa_air_l_cw_hook_name_p(nm))) ||
            al_truthy(&(xa_sb_has_p(nm, exports))) ||
            al_truthy(&(string_eq_at(nm, 0, "__xa_recg_")))) { acc } else { xa_sb_put(nm, d, acc) }) }) }))
    }
}

/// True when `nm` is a hypothesis-eligible helper of the closed-world context `ctx`.
pub fn xa_cwh_elig_p(nm: Val, ctx: Val) -> Val {
    let eh = ctx[10];
    (pairp(eh) && pairp(xa_sb_get_val(nm, head(eh))))
}

/// Guard kinds of `nm`'s parameters with each hypothesis of `nm` in force taking its slot's place.
pub fn xa_cwh_guards(nm: Val, gs: Val, ctx: Val) -> Val {
    let eh = ctx[10];
    let hs = (if pairp(eh) { xa_sb_get_val(nm, tail(eh)) } else { None });
    if hs.is_none() {
        gs
    } else {
        xa_cwh_zip_guards(hs, gs, None)
    }
}

/// Worker of `xa-cwh-guards`: a hypothesis wins over the guard kind of its slot.
pub fn xa_cwh_zip_guards(hs: Val, gs: Val, acc: Val) -> Val {
    if ((!pairp(hs)) && (!pairp(gs))) {
        reverse(acc)
    } else {
        xa_cwh_zip_guards((if pairp(hs) { tail(hs) } else { None }), (if pairp(gs) { tail(gs) } else { None }), cons(
            (if (pairp(hs) && (!head(hs).is_none())) { head(hs) } else { (if pairp(gs) { head(gs) } else { None }) }),
            acc
        ))
    }
}

/// Track one direct call of eligible helper `nm` with argument kinds `kinds` in context slot 11.
pub fn xa_cwh_note(nm: Val, kinds: Val, ctx: Val) -> Val {
    let eh = ctx[10];
    if ((!pairp(eh)) || (!(pairp(xa_sb_get_val(nm, head(eh)))))) {
        ctx
    } else {
        let tr = ctx[11];
        let old = xa_sb_get_val(nm, tr);
        let n = xa_list_len(nth(1, xa_sb_get_val(nm, head(eh))));
        xa_air_l_cw_ctx_set(
            ctx,
            11,
            xa_sb_put(
                nm,
                xa_cwh_merge(xa_air_l_nth_or_nil(old, 0), xa_air_l_nth_or_nil(old, 1), xa_air_l_nth_or_nil(old, 2), old.is_none(), kinds, xa_sb_get_val(nm, tail(eh)), n, None, None, None),
                tr
            )
        )
    }
}

/// Per-parameter call tracking `(recs plains oks)`: the record kind every call passing one passed (`'mix` for two
/// different ones), whether some call passed a plain vector, and whether every call satisfied the slot's hypothesis.
pub fn xa_cwh_merge(rs: Val, ps: Val, oks: Val, fresh: Val, ks: Val, hs: Val, n: Val, racc: Val, pacc: Val, oacc: Val) -> Val {
    if (n <= 0) {
        vec![reverse(racc), reverse(pacc), reverse(oacc)]
    } else {
        let k = (if pairp(ks) { xa_air_l_cw_k1(head(ks)) } else { sym("none") });
        let r0 = (if pairp(rs) { head(rs) } else { None });
        let h = (if pairp(hs) { head(hs) } else { None });
        let r1 = (if (!al_truthy(&(xa_rec_cw_k_p(k)))) { r0 } else { (if (r0.is_none() || (r0 == k)) { k } else { sym("mix") }) });
        let p1 = if ((pairp(ps) && al_truthy(&(head(ps)))) || al_truthy(&(xa_cwh_plain_k_p(k)))) {
            true
        } else {
            None
        };
        let o1 = if ((al_truthy(&(fresh)) || (pairp(oks) && al_truthy(&(head(oks))))) &&
                (h.is_none() || al_truthy(&(xa_cwh_sat_p(k, h))))) {
            true
        } else {
            None
        };
        xa_cwh_merge((if pairp(rs) { tail(rs) } else { None }), (if pairp(ps) { tail(ps) } else { None }), (if pairp(oks) { tail(oks) } else { None }), fresh, (if pairp(ks) { tail(ks) } else { None }), (if pairp(hs) { tail(hs) } else { None }), al_wrap((n - 1)), cons(r1, racc), cons(p1, pacc), cons(o1, oacc))
    }
}

/// One closed-world walk under hypotheses `hyps`, returning `(list sr ctx1 logs)` so `xa-cwh-solve` can reuse the base
/// pass's converged return kinds, caller graph, and logs for incremental hypothesis iterations.
// local
fn xa_cwh_pass_raw(defs: Val, sqs: Val, ir: Val, cands: Val, fn_sigs: Val, elig: Val, hyps: Val) -> Val {
    let names = tail(ir);
    let bottoms = xa_air_l_cw_bot_kinds(names, HashMap::new());
    let eh = cons(elig, hyps);
    let ctx0 = vec![
        cands,
        fn_sigs,
        HashMap::new(),
        HashMap::new(),
        bottoms,
        HashMap::new(),
        None,
        None,
        HashMap::new(),
        HashMap::new(),
        eh,
        HashMap::new(),
        HashMap::new()
    ];
    let fx = xa_air_l_cw_fix(
        names,
        bottoms,
        head(ir),
        ctx0,
        al_wrap((al_wrap((8 * xa_list_len(names))) + 64)),
        HashMap::new()
    );
    let ctx1 = head(fx);
    let sctx = vec![
        cands,
        fn_sigs,
        xa_air_l_cw_init_proofs(map_keys(cands), cands, HashMap::new()),
        HashMap::new(),
        ctx1[4],
        HashMap::new(),
        None,
        None,
        ctx1[8],
        ctx1[9],
        eh,
        HashMap::new(),
        HashMap::new()
    ];
    let sr = if tail(fx).is_none() {
        xa_air_l_cw_scan_defs(defs, sqs, sctx, HashMap::new())
    } else {
        xa_air_l_cw_scan_logged(defs, sqs, head(ir), tail(fx), sctx, HashMap::new())
    };
    vec![sr, ctx1, tail(fx)]
}

/// One closed-world walk under hypotheses `hyps` (the return-kind fixpoint, then the final scan), returning its
/// `(ctx . body-kinds)`; `ir` is xa-air-l-cw-infer-defs of `defs`.
pub fn xa_cwh_pass(defs: Val, sqs: Val, ir: Val, cands: Val, fn_sigs: Val, elig: Val, hyps: Val) -> Val {
    nth(0, xa_cwh_pass_raw(defs, sqs, ir, cands, fn_sigs, elig, hyps))
}

/// Seeds the backward BFS queue and seen set with every hypothesis target in `dm`, then runs `xa-cwh-aff-bfs`.
// local
// !unique: seen: !map
fn xa_cwh_aff_seed(ks: Val, callers: Val, dm: Val, wl: Val, seen: HashMap<Val, Val>) -> Val {
    if ks.is_none() {
        xa_cwh_aff_bfs(wl, None, callers, dm, seen, wl)
    } else {
        let nm = head(ks);
        if (al_truthy(&(xa_sb_has_p(nm, dm))) && (!seen.contains_key(nm))) {
            xa_cwh_aff_seed(tail(ks), callers, dm, cons(nm, wl), map_put(seen, nm, true))
        } else {
            xa_cwh_aff_seed(tail(ks), callers, dm, wl, seen)
        }
    }
}

/// Backward BFS over caller graph `callers`: collects every inferred def in `dm` that is in `hyps` or transitively calls
/// one, returning `(aff-list . aff-set)`.
// local
// !unique: seen: !map
fn xa_cwh_aff_bfs(wl: Val, cs_rem: Val, callers: Val, dm: Val, seen: HashMap<Val, Val>, acc: Val) -> Val {
    if pairp(cs_rem) {
        let c = head(cs_rem);
        if (al_truthy(&(xa_sb_has_p(c, dm))) && (!seen.contains_key(c))) {
            xa_cwh_aff_bfs(cons(c, wl), tail(cs_rem), callers, dm, map_put(seen, c, true), cons(c, acc))
        } else {
            xa_cwh_aff_bfs(wl, tail(cs_rem), callers, dm, seen, acc)
        }
    } else if wl.is_none() {
        cons(acc, seen)
    } else {
        let nm = head(wl);
        let cs = xa_sb_get_val(nm, callers);
        xa_cwh_aff_bfs(tail(wl), (if cs.is_none() { None } else { map_keys(cs) }), callers, dm, seen, acc)
    }
}

/// Resets return kinds of affected defs `xs` to `'bot` while leaving all unaffected entries of `rk` intact.
// local
fn xa_cwh_reset_rk(xs: Val, rk: Val) -> Val {
    if xs.is_none() {
        rk
    } else {
        xa_cwh_reset_rk(tail(xs), xa_sb_put(head(xs), sym("bot"), rk))
    }
}

/// Incremental closed-world walk under `hyps`: re-runs `xa-air-l-cw-fix` only on the backward-reachable affected subset
/// from `hyps` (reusing `base`'s converged return kinds, caller graph, memo caches, and logs for all unaffected defs).
// local
fn xa_cwh_pass_inc(defs: Val, sqs: Val, ir: Val, cands: Val, fn_sigs: Val, elig: Val, hyps: Val, base: Val) -> Val {
    let logs0 = nth(2, base);
    if logs0.is_none() {
        xa_cwh_pass(defs, sqs, ir, cands, fn_sigs, elig, hyps)
    } else {
        let dm = head(ir);
        let names = tail(ir);
        let ctx_b = nth(1, base);
        let rk0 = ctx_b[4];
        let callers0 = ctx_b[5];
        let bcache0 = ctx_b[8];
        let rcache0 = ctx_b[9];
        let aff = xa_cwh_aff_seed(map_keys(hyps), callers0, dm, None, HashMap::new());
        let aff_list = head(aff);
        let aff_set = tail(aff);
        let eh = cons(elig, hyps);
        if aff_list.is_none() {
            let sctx = vec![
                cands,
                fn_sigs,
                xa_air_l_cw_init_proofs(map_keys(cands), cands, HashMap::new()),
                HashMap::new(),
                rk0,
                HashMap::new(),
                None,
                None,
                bcache0,
                rcache0,
                eh,
                HashMap::new(),
                HashMap::new()
            ];
            xa_air_l_cw_scan_logged(defs, sqs, dm, logs0, sctx, HashMap::new())
        } else {
            let rk_seed = xa_cwh_reset_rk(aff_list, rk0);
            let ctx0 = vec![
                cands,
                fn_sigs,
                HashMap::new(),
                HashMap::new(),
                rk_seed,
                callers0,
                None,
                None,
                bcache0,
                rcache0,
                eh,
                HashMap::new(),
                HashMap::new()
            ];
            let fx = xa_air_l_cw_fix(
                aff_list,
                aff_set,
                dm,
                ctx0,
                al_wrap((al_wrap((8 * xa_list_len(names))) + 64)),
                logs0
            );
            let ctx1 = head(fx);
            let sctx = vec![
                cands,
                fn_sigs,
                xa_air_l_cw_init_proofs(map_keys(cands), cands, HashMap::new()),
                HashMap::new(),
                ctx1[4],
                HashMap::new(),
                None,
                None,
                ctx1[8],
                ctx1[9],
                eh,
                HashMap::new(),
                HashMap::new()
            ];
            if tail(fx).is_none() {
                xa_air_l_cw_scan_defs(defs, sqs, sctx, HashMap::new())
            } else {
                xa_air_l_cw_scan_logged(defs, sqs, dm, tail(fx), sctx, HashMap::new())
            }
        }
    }
}

/// Closed-world analysis with verified parameter kind hypotheses: the walk without hypotheses when no helper seeds one,
/// else the first walk under which every remaining hypothesis holds (at most 5 rounds, then none).
pub fn xa_cwh_solve(defs: Val, sqs: Val, cands: Val, fn_sigs: Val, elig: Val) -> Val {
    let ir = xa_air_l_cw_infer_defs(defs, sqs, HashMap::new(), None);
    let b0 = xa_cwh_pass_raw(defs, sqs, ir, cands, fn_sigs, elig, HashMap::new());
    let sr0 = nth(0, b0);
    let seeds = xa_cwh_seeds(defs, sqs, elig, head(sr0), HashMap::new());
    if (seeds.len() == 0) {
        sr0
    } else {
        xa_cwh_iter_inc(defs, sqs, ir, cands, fn_sigs, elig, seeds, sr0, b0, 0)
    }
}

/// Incremental re-walk under `hyps` until no hypothesis fails; `sr0`/`b0` hold the base walk without hypotheses.
// local
fn xa_cwh_iter_inc(defs: Val, sqs: Val, ir: Val, cands: Val, fn_sigs: Val, elig: Val, hyps: Val, sr0: Val, b0: Val, round: Val) -> Val {
    let sr = xa_cwh_pass_inc(defs, sqs, ir, cands, fn_sigs, elig, hyps, b0);
    let pr = xa_cwh_prune(map_keys(hyps), hyps, head(sr)[11], head(sr)[3], None);
    if (!al_truthy(&(tail(pr)))) {
        sr
    } else if ((round >= 4) || (head(pr).len() == 0)) {
        sr0
    } else {
        xa_cwh_iter_inc(defs, sqs, ir, cands, fn_sigs, elig, head(pr), sr0, b0, al_wrap((round + 1)))
    }
}

/// Hypotheses without the ones a call failed (all of a helper that escaped or was never called); `(hyps . changed)`.
pub fn xa_cwh_prune(names: Val, hyps: Val, tr: Val, esc: Val, changed: Val) -> Val {
    if names.is_none() {
        cons(hyps, changed)
    } else {
        let nm = head(names);
        let te = xa_sb_get_val(nm, tr);
        let hs = xa_sb_get_val(nm, hyps);
        let nhs = if (te.is_none() || al_truthy(&(xa_sb_has_p(nm, esc)))) {
            None
        } else {
            xa_cwh_keep(hs, nth(2, te), None)
        };
        if (nhs == hs) {
            xa_cwh_prune(tail(names), hyps, tr, esc, changed)
        } else if al_truthy(&(xa_air_l_has_nonnil_p(nhs))) {
            xa_cwh_prune(tail(names), xa_sb_put(nm, nhs, hyps), tr, esc, true)
        } else {
            xa_cwh_prune(tail(names), map_del(hyps, nm), tr, esc, true)
        }
    }
}

/// Hypotheses `hs` with each slot every call did not satisfy (`oks`) cleared.
pub fn xa_cwh_keep(hs: Val, oks: Val, acc: Val) -> Val {
    if (!pairp(hs)) {
        reverse(acc)
    } else {
        xa_cwh_keep(tail(hs), (if pairp(oks) { tail(oks) } else { None }), cons(
            (if ((!head(hs).is_none()) && pairp(oks) && al_truthy(&(head(oks)))) { head(hs) } else { None }),
            acc
        ))
    }
}

/// Seed hypotheses from the tracking of a walk without them: per eligible, non-escaped helper, its parameters' seeds. A
/// plain-vector seed needs a single-form, setq-free, self-tail loop body: the shape whose entry guards the self-tail
/// bypass (xa-air-l-s1-plan) skips on every iteration.
pub fn xa_cwh_seeds(defs: Val, sqs: Val, elig: Val, ctx: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let nm = nth(0, d);
        let te = if (stringp(nm) && al_eq(xa_sb_get_val(nm, elig), d) && (!(al_truthy(&(xa_sb_has_p(nm, ctx[3])))))) {
            xa_sb_get_val(nm, ctx[11])
        } else {
            None
        };
        let body = nth(4, d);
        let sq = head(sqs);
        let loop_p = if pairp(te) {
            if pairp(body) {
                if tail(body).is_none() {
                    if (sq.is_none() || (sq.len() == 0)) {
                        if al_truthy(&(xa_air_l_cw_tail_self_p(nm, body))) {
                            xa_air_l_s1_mentions_p(vec![head(body)], string_to_symbol(nm))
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
        let hs = if te.is_none() {
            None
        } else {
            xa_cwh_seed_params(nth(9, d), xa_air_l_cw_guards(d), nth(0, te), nth(1, te), sq, loop_p, None)
        };
        xa_cwh_seeds(tail(defs), tail(sqs), elig, ctx, (if al_truthy(&(xa_air_l_has_nonnil_p(hs))) { xa_sb_put(nm, hs, acc) } else { acc }))
    }
}

/// Per-parameter seeds: the record kind every record-passing call agreed on, for an unguarded or `map`-guarded
/// parameter, or the plain-vector kind for an unguarded or `vec`-guarded loop parameter some call passes one; never a
/// parameter the body reassigns (`sq`).
pub fn xa_cwh_seed_params(rnames: Val, gs: Val, rs: Val, ps: Val, sq: Val, loop_p: Val, acc: Val) -> Val {
    if (!pairp(rnames)) {
        reverse(acc)
    } else {
        let pn = head(rnames);
        let g = (if pairp(gs) { head(gs) } else { None });
        let r = (if pairp(rs) { head(rs) } else { None });
        let h = (if ((!stringp(pn)) || ((!sq.is_none()) && al_truthy(&(xa_sb_has_p(pn, sq))))) { None } else { (if ((g.is_none() || (g == "map")) && al_truthy(&(xa_rec_cw_k_p(r)))) { r } else { (if (g == "list") { "plist" } else { (if (al_truthy(&(loop_p)) && pairp(ps) && al_truthy(&(head(ps))) && (g.is_none() || (g == "vec"))) { xa_cwh_plain_kind() } else { None }) }) }) });
        xa_cwh_seed_params(tail(rnames), (if pairp(gs) { tail(gs) } else { None }), (if pairp(rs) { tail(rs) } else { None }), (if pairp(ps) { tail(ps) } else { None }), sq, loop_p, cons(h, acc))
    }
}

/// Apply verified hypotheses (`eh`, context slot 10) to the rewritten definitions: a `(kind map)` fact on each record
/// parameter, and a never-failing `__xa_plain_vec_p` guard around the body for each plain-vector one.
pub fn xa_cwh_apply_defs(defs: Val, sqs: Val, eh: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        let hs = (if (pairp(eh) && stringp(nth(0, d))) { xa_sb_get_val(nth(0, d), tail(eh)) } else { None });
        xa_cwh_apply_defs(tail(defs), tail(sqs), eh, cons(
            if hs.is_none() {
                d
            } else {
                xa_dws_def_keep(
                    d,
                    cons(
                        nth(0, d),
                        cons(
                            xa_cwh_map_facts(nth(1, d), hs, None),
                            cons(
                                nth(2, d),
                                cons(nth(3, d), cons(xa_cwh_wrap_plain(nth(4, d), nth(9, d), hs), xa_air_l_def_tail(d, 5)))
                            )
                        )
                    )
                )
            },
            acc
        ))
    }
}

/// Parameter specs with `(kind map)` added to each parameter holding a verified record hypothesis.
pub fn xa_cwh_map_facts(ps: Val, hs: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        reverse(acc)
    } else {
        let p = head(ps);
        let f0 = (if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) { nth(2, p) } else { None });
        let mf = vec!["kind", "map"];
        let rec_p = if pairp(hs) {
            if al_truthy(&(xa_rec_cw_k_p(head(hs)))) {
                (pairp(p) && (pairp(tail(p)) && (!(al_truthy(&(xa_air_h2l_bce_mem_fact_p(mf, f0)))))))
            } else {
                None
            }
        } else {
            None
        };
        xa_cwh_map_facts(tail(ps), (if pairp(hs) { tail(hs) } else { None }), cons((if al_truthy(&(rec_p)) { vec![nth(0, p), nth(1, p), cons(mf, f0)] } else { p }), acc))
    }
}

/// Single-form body wrapped in one `(if (__xa_plain_vec_p p) ... (__xa_b_error ...))` guard per plain-vector parameter,
/// the synthesized guard shape xa-air-l-s1-plan peels.
pub fn xa_cwh_wrap_plain(body: Val, rnames: Val, hs: Val) -> Val {
    if ((!pairp(body)) || (!tail(body).is_none())) {
        body
    } else {
        vec![xa_cwh_wrap_plain_loop(head(body), rnames, hs)]
    }
}

/// Worker of `xa-cwh-wrap-plain`.
pub fn xa_cwh_wrap_plain_loop(core: Val, rnames: Val, hs: Val) -> Val {
    if ((!pairp(rnames)) || (!pairp(hs))) {
        core
    } else {
        xa_cwh_wrap_plain_loop(if (al_truthy(&(xa_cwh_plain_k_p(head(hs)))) && stringp(head(rnames))) {
            vec![
                sym("if"),
                vec![sym("__xa_plain_vec_p"), string_to_symbol(head(rnames))],
                core,
                vec![sym("__xa_b_error"), "Runtime type error\n"]
            ]
        } else {
            core
        }, tail(rnames), tail(hs))
    }
}

// local
fn xa_air_ptw_kind_ok_p(k: Val) -> Val {
    (
        al_eq(k, sym("i64")) ||
        (
            al_eq(k, sym("f64")) ||
            (al_eq(k, sym("i32")) || (al_eq(k, sym("f32")) || al_eq(k, sym("u8"))))
        )
    )
}

// local
fn xa_air_ptw_trap_rt_p(rtn: Val) -> Val {
    if stringp(rtn) {
        al_or(
            string_eq_at(rtn, 0, "rt_err_"),
            || al_or(
                string_eq_at(rtn, 0, "rt_prim_oob"),
                || al_or(string_eq_at(rtn, 0, "rt_w1d_err_"), || (rtn == "rt_sb_stack_err"))
            )
        )
    } else {
        None
    }
}

// local
fn xa_air_ptw_fbip_rt_p(rtn: Val) -> Val {
    let k = xa_air_pwf_rt_kind(rtn);
    (if (!k.is_none()) { xa_air_ptw_kind_ok_p(k) } else { None })
}

/// True when every site in `sites` has an allowed packed-vector kind (rejects strbuf).
// local
fn xa_air_ptw_sites_kind_ok_p(sites: Val) -> Val {
    if sites.is_none() {
        true
    } else if (!(al_truthy(&(xa_air_ptw_kind_ok_p(nth(5, head(sites))))))) {
        None
    } else {
        xa_air_ptw_sites_kind_ok_p(tail(sites))
    }
}

/// True when any key in `ks` begins with `"ptw_"` (avoids block/SSA name collisions).
// local
fn xa_air_ptw_has_pfx_p(ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if (stringp(head(ks)) && al_truthy(&(string_eq_at(head(ks), 0, "ptw_")))) {
        true
    } else {
        xa_air_ptw_has_pfx_p(tail(ks))
    }
}

/// Scan instructions of one block for strict no-alloc/no-GC/no-sandbox eligibility; returns (ok . callees).
// local
fn xa_air_ptw_scan_insts(insts: Val, i: Val, n: Val, callees: Val) -> Val {
    if (i >= n) {
        cons(true, callees)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_pwf_op(ins);
        let args = xa_air_inst_args(ins);
        if al_truthy(&(xa_air_pwf_safe_inst_p(ins))) {
            xa_air_ptw_scan_insts(insts, al_wrap((i + 1)), n, callees)
        } else if (op == "call.rt") {
            let rtn = xa_air_v_callee_name(args);
            if (al_truthy(&(xa_air_ptw_trap_rt_p(rtn))) || al_truthy(&(xa_air_ptw_fbip_rt_p(rtn)))) {
                xa_air_ptw_scan_insts(insts, al_wrap((i + 1)), n, callees)
            } else {
                cons(None, None)
            }
        } else if ((op == "call") &&
            pairp(args) &&
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_inst_attrs(ins), "wproof")))))) {
            xa_air_ptw_scan_insts(insts, al_wrap((i + 1)), n, cons(cons(xa_air_v_op_arg1(head(args)).to_string(), tail(args)), callees))
        } else {
            cons(None, None)
        }
    }
}

/// Scan all blocks of fn for no-alloc/no-GC eligibility; returns (ok . callees).
// local
fn xa_air_ptw_scan_blks(blocks: Val, b: Val, nb: Val, callees: Val) -> Val {
    if (b >= nb) {
        cons(true, callees)
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) {
            cons(None, None)
        } else {
            let ir = xa_air_ptw_scan_insts(insts, 0, xa_air_v_ninsts(insts), callees);
            if (!al_truthy(&(head(ir)))) {
                cons(None, None)
            } else if ((top == "jump") || (top == "br") || (top == "switch") || (top == "ret") || (top == "trap")) {
                xa_air_ptw_scan_blks(blocks, al_wrap((b + 1)), nb, tail(ir))
            } else if ((top == "tailcall") &&
                pairp(targs) &&
                al_eq(xa_air_v_op_tag(head(targs)), sym("imm-sym")) &&
                (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_term_attrs(term), "wproof")))))) {
                xa_air_ptw_scan_blks(blocks, al_wrap((b + 1)), nb, cons(cons(xa_air_v_op_arg1(head(targs)).to_string(), tail(targs)), tail(ir)))
            } else {
                cons(None, None)
            }
        }
    }
}

// local
fn xa_air_ptw_has_loop_p(blocks: Val, b: Val, nb: Val) -> Val {
    if (b >= nb) {
        None
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(blocks, b)), "loop-header"))) {
        true
    } else {
        xa_air_ptw_has_loop_p(blocks, al_wrap((b + 1)), nb)
    }
}

// local
fn xa_air_ptw_pick_param(params: Val, idx: Val) -> Val {
    if params.is_none() {
        None
    } else {
        let p = head(params);
        if (xa_air_v_param_type(p).to_string() == "val") {
            cons(idx, xa_air_v_param_name(p))
        } else {
            xa_air_ptw_pick_param(tail(params), al_wrap((idx + 1)))
        }
    }
}

// local
fn xa_air_ptw_sites_kind(sites: Val, k: Val) -> Val {
    if sites.is_none() {
        k
    } else {
        let sk = nth(5, head(sites));
        if k.is_none() {
            xa_air_ptw_sites_kind(tail(sites), sk)
        } else if al_eq(k, sk) {
            xa_air_ptw_sites_kind(tail(sites), k)
        } else {
            sym("mix")
        }
    }
}

// local
fn xa_air_ptw_all_names(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        xa_air_ptw_all_names(tail(fns), map_put(acc, xa_air_fn_name(head(fns)), true))
    }
}

/// Analyze one function into candidate record `#(fn pidx pname kind sites callees blkidx rr preds)` or nil.
// local
fn xa_air_ptw_analyze_fn(fn_: Val, all_names: Val) -> Val {
    let fname = xa_air_fn_name(fn_);
    let flen = fname.len();
    let attrs = xa_air_fn_attrs(fn_);
    let blocks = xa_air_fn_blocks(fn_);
    let nb = (if vecp(blocks) { blocks.len() } else { 0 });
    let elig = if (nb >= 2) {
        if al_truthy(&(xa_air_v_has_attr_p(attrs, "loop-opt"))) {
            (
                (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "entry"))))) &&
                (
                    (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "acr-preempt"))))) &&
                    (
                        (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "wproof-calls"))))) &&
                        (
                            (!(al_truthy(&(xa_air_v_has_attr_p(attrs, "ffi-export"))))) &&
                            (
                                (!((flen >= 5) && al_truthy(&(string_eq_at(fname, al_wrap((flen - 5)), "__pwf"))))) &&
                                (
                                    (!(all_names.contains_key(concat(fname, "__pwf")))) &&
                                    (
                                        (!al_truthy(&(xa_air_ptw_has_pfx_p(map_keys(xa_air_fn_blkidx(fn_)))))) &&
                                        (
                                            (!al_truthy(&(xa_air_ptw_has_pfx_p(map_keys(xa_air_fn_valtbl(fn_)))))) &&
                                            (!(al_truthy(&(xa_air_pwf_entry_loop_p(blocks, 0, nb, xa_air_blk_name(blocks[0]))))))
                                        )
                                    )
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
    };
    if (!al_truthy(&(elig))) {
        None
    } else {
        let pp = xa_air_ptw_pick_param(xa_air_blk_params(blocks[0]), 0);
        if pp.is_none() {
            None
        } else {
            let blkidx = xa_air_fn_blkidx(fn_);
            let cfg = xa_air_pwf_cfg(blocks, 0, nb, blkidx, HashMap::new(), HashMap::new());
            let preds = head(cfg);
            let defs = xa_air_pwf_defs(blocks, 0, nb, None, 0, HashMap::new());
            let uses = xa_air_pwf_uses(blocks, 0, nb, HashMap::new());
            let sites = xa_air_pwf_sites(blocks, 0, nb, preds, defs, uses, blkidx, None);
            if (!al_truthy(&(xa_air_ptw_sites_kind_ok_p(sites)))) {
                None
            } else {
                let sk = xa_air_ptw_sites_kind(sites, None);
                if al_eq(sk, sym("mix")) {
                    None
                } else {
                    let sr = xa_air_ptw_scan_blks(blocks, 0, nb, None);
                    if (!al_truthy(&(head(sr)))) {
                        None
                    } else {
                        let rr = xa_air_opt_blks_rpo(blocks, blkidx);
                        vec![fn_, head(pp), tail(pp), sk, sites, tail(sr), blkidx, rr, preds]
                    }
                }
            }
        }
    }
}

// local
fn xa_air_ptw_collect(fns: Val, all_names: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let r = xa_air_ptw_analyze_fn(head(fns), all_names);
        xa_air_ptw_collect(tail(fns), all_names, (if r.is_none() { acc } else { map_put(acc, xa_air_fn_name(head(fns)), r) }))
    }
}

// local
fn xa_air_ptw_prop_kind_callees(cs: Val, cands: Val, k: Val) -> Val {
    if cs.is_none() {
        k
    } else {
        let cn = head(head(cs));
        let cr = cands.get(cn);
        let ck = (if cr.is_none() { None } else { cr[3] });
        if ck.is_none() {
            xa_air_ptw_prop_kind_callees(tail(cs), cands, k)
        } else if k.is_none() {
            xa_air_ptw_prop_kind_callees(tail(cs), cands, ck)
        } else if al_eq(k, ck) {
            xa_air_ptw_prop_kind_callees(tail(cs), cands, k)
        } else {
            sym("mix")
        }
    }
}

// local
fn xa_air_ptw_prop_kinds_step(ks: Val, cands: Val, chg: Val) -> Val {
    if ks.is_none() {
        cons(cands, chg)
    } else {
        let nm = head(ks);
        let r = cands.get(nm);
        let k0 = r[3];
        if (!k0.is_none()) {
            xa_air_ptw_prop_kinds_step(tail(ks), cands, chg)
        } else {
            let nk = xa_air_ptw_prop_kind_callees(r[5], cands, None);
            if ((!nk.is_none()) && (!(al_eq(nk, sym("mix"))))) {
                xa_air_ptw_prop_kinds_step(tail(ks), map_put(cands, nm, vec![r[0], r[1], r[2], nk, r[4], r[5], r[6], r[7], r[8]]), true)
            } else {
                xa_air_ptw_prop_kinds_step(tail(ks), cands, chg)
            }
        }
    }
}

// local
fn xa_air_ptw_prop_kinds(cands: Val, rounds: Val) -> Val {
    if (rounds <= 0) {
        cands
    } else {
        let pr = xa_air_ptw_prop_kinds_step(map_keys(cands), cands, None);
        if al_truthy(&(tail(pr))) {
            xa_air_ptw_prop_kinds(head(pr), al_wrap((rounds - 1)))
        } else {
            head(pr)
        }
    }
}

// local
fn xa_air_ptw_callees_in_p(cs: Val, cands: Val) -> Val {
    if cs.is_none() {
        true
    } else if (!cands.contains_key(head(head(cs)))) {
        None
    } else {
        xa_air_ptw_callees_in_p(tail(cs), cands)
    }
}

// local
fn xa_air_ptw_prune_callees(ks: Val, cands: Val, chg: Val) -> Val {
    if ks.is_none() {
        cons(cands, chg)
    } else {
        let nm = head(ks);
        let r = cands.get(nm);
        if ((!r[3].is_none()) && al_truthy(&(xa_air_ptw_callees_in_p(r[5], cands)))) {
            xa_air_ptw_prune_callees(tail(ks), cands, chg)
        } else {
            xa_air_ptw_prune_callees(tail(ks), map_del(cands, nm), true)
        }
    }
}

// local
fn xa_air_ptw_xfer_insts(insts: Val, i: Val, n: Val, st: Val, cands: Val, retp: Val) -> Val {
    if (i >= n) {
        cons(true, st)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_pwf_op(ins);
        let args = xa_air_inst_args(ins);
        let dst = xa_air_pwf_dst(ins);
        if ((op == "l.copy") || (op == "h.refine")) {
            let v = (if pairp(args) { xa_air_pwf_var(head(args)) } else { None });
            let vk = (if v.is_none() { None } else { st.get(v) });
            let st1 = (if dst.is_none() { st } else { (if vk.is_none() { xa_air_pwf_kill(st, dst) } else { map_put(st, dst, vk) }) });
            xa_air_ptw_xfer_insts(insts, al_wrap((i + 1)), n, st1, cands, retp)
        } else if (op == "call") {
            let cn = xa_air_v_op_arg1(head(args)).to_string();
            let cr = cands.get(cn);
            let ca = (if cr.is_none() { None } else { nth(cr[1], tail(args)) });
            let cv = (if ca.is_none() { None } else { xa_air_pwf_var(ca) });
            let ok = ((!cr.is_none()) && ((!cv.is_none()) && al_eq(st.get(cv), cr[3])));
            if (!al_truthy(&(ok))) {
                cons(None, st)
            } else {
                let rk = retp.get(cn);
                let st1 = (if dst.is_none() { st } else { (if rk.is_none() { xa_air_pwf_kill(st, dst) } else { map_put(st, dst, rk) }) });
                xa_air_ptw_xfer_insts(insts, al_wrap((i + 1)), n, st1, cands, retp)
            }
        } else if ((op == "call.rt") && al_truthy(&(xa_air_ptw_fbip_rt_p(xa_air_v_callee_name(args))))) {
            let fk = xa_air_pwf_rt_kind(xa_air_v_callee_name(args));
            let v = (if (pairp(args) && pairp(tail(args))) { xa_air_pwf_var(nth(1, args)) } else { None });
            let ok = ((!v.is_none()) && al_eq(st.get(v), fk));
            if (!al_truthy(&(ok))) {
                cons(None, st)
            } else {
                let st1 = (if dst.is_none() { st } else { map_put(st, dst, fk) });
                xa_air_ptw_xfer_insts(insts, al_wrap((i + 1)), n, st1, cands, retp)
            }
        } else {
            xa_air_ptw_xfer_insts(insts, al_wrap((i + 1)), n, xa_air_pwf_kill(st, dst), cands, retp)
        }
    }
}

// local
fn xa_air_ptw_meet_two(ks: Val, m1: Val, m2: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let v1 = m1.get(k);
        xa_air_ptw_meet_two(tail(ks), m1, m2, (if al_eq(v1, m2.get(k)) { map_put(acc, k, v1) } else { acc }))
    }
}

// local
fn xa_air_ptw_join_edges(es: Val, exits: Val, params: Val, pacc: Val, st_acc: Val, first_p: Val, strict_p: Val) -> Val {
    if es.is_none() {
        cons(st_acc, pacc)
    } else {
        let e = head(es);
        let pst0 = exits.get(nth(0, e));
        if (pst0.is_none() && (!al_truthy(&(strict_p)))) {
            xa_air_ptw_join_edges(tail(es), exits, params, pacc, st_acc, first_p, strict_p)
        } else {
            let pst = (if pst0.is_none() { HashMap::new() } else { pst0 });
            let nst = if al_truthy(&(first_p)) {
                pst
            } else {
                xa_air_ptw_meet_two(map_keys(st_acc), st_acc, pst, HashMap::new())
            };
            let eargs = nth(2, e);
            let np = xa_air_ptw_join_pargs(params, eargs, pst, pacc, first_p, 0);
            xa_air_ptw_join_edges(tail(es), exits, params, np, nst, None, strict_p)
        }
    }
}

// local
fn xa_air_ptw_join_pargs(params: Val, eargs: Val, pst: Val, pacc: Val, first_p: Val, idx: Val) -> Val {
    if (params.is_none() || eargs.is_none()) {
        pacc
    } else {
        let pn = xa_air_v_param_name(head(params));
        let av = xa_air_pwf_var(head(eargs));
        let ak = (if av.is_none() { None } else { pst.get(av) });
        let np = (if al_truthy(&(first_p)) { (if ak.is_none() { pacc } else { map_put(pacc, pn, ak) }) } else { (if al_eq(pacc.get(pn), ak) { pacc } else { xa_air_pwf_kill(pacc, pn) }) });
        xa_air_ptw_join_pargs(tail(params), tail(eargs), pst, np, first_p, al_wrap((idx + 1)))
    }
}

// local
fn xa_air_ptw_merge_params(ks: Val, pm: Val, st: Val) -> Val {
    if ks.is_none() {
        st
    } else {
        xa_air_ptw_merge_params(tail(ks), pm, map_put(st, head(ks), pm.get(head(ks))))
    }
}

// local
fn xa_air_ptw_walk_pass(rpo: Val, blocks: Val, preds: Val, cands: Val, retp: Val, exits: Val, entry_st: Val, strict_p: Val, ok_p: Val, ret_k: Val, ret_seen: Val) -> Val {
    if (rpo.is_none() || (!al_truthy(&(ok_p)))) {
        vec![ok_p, exits, ret_k, ret_seen]
    } else {
        let b = head(rpo);
        let blk = al_vec_ref(blocks, b);
        let es = preds.get(b);
        let st0 = if (b == 0) {
            entry_st
        } else {
            {
                let jr = xa_air_ptw_join_edges(es, exits, xa_air_blk_params(blk), HashMap::new(), HashMap::new(), true, strict_p);
                xa_air_ptw_merge_params(map_keys(tail(jr)), tail(jr), head(jr))
            }
        };
        let insts = xa_air_blk_insts(blk);
        let xr = xa_air_ptw_xfer_insts(insts, 0, xa_air_v_ninsts(insts), st0, cands, retp);
        if (!al_truthy(&(head(xr)))) {
            vec![None, exits, None, None]
        } else {
            let st1 = tail(xr);
            let term = xa_air_blk_term(blk);
            let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
            let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
            if (top == "tailcall") {
                let cn = xa_air_v_op_arg1(head(targs)).to_string();
                let cr = cands.get(cn);
                let ca = (if cr.is_none() { None } else { nth(cr[1], tail(targs)) });
                let cv = (if ca.is_none() { None } else { xa_air_pwf_var(ca) });
                let tok = ((!cr.is_none()) && ((!cv.is_none()) && al_eq(st1.get(cv), cr[3])));
                let rk = (if al_truthy(&(tok)) { retp.get(cn) } else { None });
                let nrk = (if (!al_truthy(&(ret_seen))) { rk } else { (if al_eq(ret_k, rk) { ret_k } else { None }) });
                xa_air_ptw_walk_pass(tail(rpo), blocks, preds, cands, retp, map_put(exits, b, st1), entry_st, strict_p, tok, nrk, true)
            } else if (top == "ret") {
                let rv = (if (pairp(targs) && tail(targs).is_none()) { xa_air_pwf_var(head(targs)) } else { None });
                let rk = (if rv.is_none() { None } else { st1.get(rv) });
                let nrk = (if (!al_truthy(&(ret_seen))) { rk } else { (if al_eq(ret_k, rk) { ret_k } else { None }) });
                xa_air_ptw_walk_pass(tail(rpo), blocks, preds, cands, retp, map_put(exits, b, st1), entry_st, strict_p, true, nrk, true)
            } else {
                xa_air_ptw_walk_pass(tail(rpo), blocks, preds, cands, retp, map_put(exits, b, st1), entry_st, strict_p, true, ret_k, ret_seen)
            }
        }
    }
}

// local
fn xa_air_ptw_sites_ok_p(sites: Val, exits: Val) -> Val {
    if sites.is_none() {
        true
    } else {
        let s = head(sites);
        let st = exits.get(nth(0, s));
        if ((!st.is_none()) && al_eq(st.get(nth(4, s)), nth(5, s))) {
            xa_air_ptw_sites_ok_p(tail(sites), exits)
        } else {
            None
        }
    }
}

/// Iterate RPO dataflow until exit maps stabilize (fail-closed if round cap 16 is exhausted).
// local
fn xa_air_ptw_verify_fp(rpo: Val, blocks: Val, preds: Val, sites: Val, cands: Val, retp: Val, est: Val, exits: Val, prev_exits: Val, rounds: Val) -> Val {
    if (rounds <= 0) {
        cons(None, None)
    } else {
        let pr = xa_air_ptw_walk_pass(rpo, blocks, preds, cands, retp, exits, est, (!prev_exits.is_none()), true, None, None);
        if (!(al_truthy(&(nth(0, pr))))) {
            cons(None, None)
        } else {
            let nex = nth(1, pr);
            if ((!prev_exits.is_none()) && (nex == prev_exits)) {
                if al_truthy(&(xa_air_ptw_sites_ok_p(sites, nex))) {
                    cons(true, nth(2, pr))
                } else {
                    cons(None, None)
                }
            } else {
                xa_air_ptw_verify_fp(rpo, blocks, preds, sites, cands, retp, est, nex, nex, al_wrap((rounds - 1)))
            }
        }
    }
}

// local
fn xa_air_ptw_verify_rec(rec: Val, cands: Val, retp: Val) -> Val {
    let fn_ = rec[0];
    let blocks = xa_air_fn_blocks(fn_);
    let rpo = head(rec[7]);
    let preds = rec[8];
    let sites = rec[4];
    let est = map_put(HashMap::new(), rec[2], rec[3]);
    xa_air_ptw_verify_fp(rpo, blocks, preds, sites, cands, retp, est, HashMap::new(), None, 16)
}

/// Synchronous GFP step: every candidate is verified against the same frozen (cands, retp) snapshot.
// local
fn xa_air_ptw_gfp_step(ks: Val, cands: Val, retp: Val, ncands: Val, nretp: Val, chg: Val) -> Val {
    if ks.is_none() {
        vec![ncands, nretp, chg]
    } else {
        let nm = head(ks);
        let r = cands.get(nm);
        let vr = xa_air_ptw_verify_rec(r, cands, retp);
        if (!al_truthy(&(head(vr)))) {
            xa_air_ptw_gfp_step(tail(ks), cands, retp, map_del(ncands, nm), xa_air_pwf_kill(nretp, nm), true)
        } else {
            let old_rk = retp.get(nm);
            let new_rk = tail(vr);
            let rk_chg = (!(al_eq(old_rk, new_rk)));
            let nr2 = (if new_rk.is_none() { xa_air_pwf_kill(nretp, nm) } else { map_put(nretp, nm, new_rk) });
            xa_air_ptw_gfp_step(tail(ks), cands, retp, ncands, nr2, (if al_truthy(&(chg)) { chg } else { rk_chg }))
        }
    }
}

// local
fn xa_air_ptw_init_retp(ks: Val, cands: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let nm = head(ks);
        let r = cands.get(nm);
        let rets = xa_air_fn_rets(r[0]);
        xa_air_ptw_init_retp(tail(ks), cands, if (pairp(rets) && tail(rets).is_none() && (head(rets).to_string() == "val")) {
            map_put(acc, nm, r[3])
        } else {
            acc
        })
    }
}

/// Fail-closed greatest fixpoint: returns `(map)` if round cap is hit without convergence.
// local
fn xa_air_ptw_gfp(cands: Val, retp: Val, rounds: Val) -> Val {
    if (cands.len() == 0) {
        cands
    } else if (rounds <= 0) {
        HashMap::new()
    } else {
        let p0 = xa_air_ptw_prune_callees(map_keys(cands), cands, None);
        let c1 = head(p0);
        let st = xa_air_ptw_gfp_step(map_keys(c1), c1, retp, c1, retp, tail(p0));
        if al_truthy(&(nth(2, st))) {
            xa_air_ptw_gfp(nth(0, st), nth(1, st), al_wrap((rounds - 1)))
        } else {
            nth(0, st)
        }
    }
}

// local
fn xa_air_ptw_called_set(ks: Val, cands: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_air_ptw_called_set(tail(ks), cands, xa_air_ptw_add_cs(cands.get(head(ks))[5], acc))
    }
}

// local
fn xa_air_ptw_add_cs(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        xa_air_ptw_add_cs(tail(cs), map_put(acc, head(head(cs)), true))
    }
}

// local
fn xa_air_ptw_select_twins(ks: Val, cands: Val, called: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let nm = head(ks);
        let r = cands.get(nm);
        let fn_ = r[0];
        let blks = xa_air_fn_blocks(fn_);
        let worth = if called.contains_key(nm) {
            true
        } else {
            (if pairp(r[5]) { true } else { xa_air_ptw_has_loop_p(blks, 0, blks.len()) })
        };
        xa_air_ptw_select_twins(tail(ks), cands, called, (if al_truthy(&(worth)) { map_put(acc, nm, r) } else { acc }))
    }
}

// local
fn xa_air_ptw_retarget_insts(insts: Val, i: Val, n: Val, twins: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_pwf_op(ins);
        let args = xa_air_inst_args(ins);
        let nins = if ((op == "call") &&
                pairp(args) &&
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) &&
                twins.contains_key(xa_air_v_op_arg1(head(args)).to_string())) {
            xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                "call",
                cons(vec![sym("imm-sym"), concat(xa_air_v_op_arg1(head(args)).to_string(), "__pwf")], tail(args)),
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            )
        } else {
            ins
        };
        xa_air_ptw_retarget_insts(insts, al_wrap((i + 1)), n, twins, cons(nins, acc))
    }
}

// local
fn xa_air_ptw_retarget_blks(blocks: Val, b: Val, nb: Val, twins: Val, acc: Val) -> Val {
    if (b >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let blk = al_vec_ref(blocks, b);
        let insts = xa_air_blk_insts(blk);
        let ninsts = xa_air_ptw_retarget_insts(insts, 0, xa_air_v_ninsts(insts), twins, None);
        let term = xa_air_blk_term(blk);
        let top = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        let targs = (if term.is_none() { None } else { xa_air_term_args(term) });
        let nterm = if ((top == "tailcall") &&
                pairp(targs) &&
                al_eq(xa_air_v_op_tag(head(targs)), sym("imm-sym")) &&
                twins.contains_key(xa_air_v_op_arg1(head(targs)).to_string())) {
            xa_air_mk_term(
                "tailcall",
                cons(vec![sym("imm-sym"), concat(xa_air_v_op_arg1(head(targs)).to_string(), "__pwf")], tail(targs)),
                xa_air_term_src(term),
                xa_air_term_attrs(term)
            )
        } else {
            term
        };
        xa_air_ptw_retarget_blks(blocks, al_wrap((b + 1)), nb, twins, cons(
            xa_air_mk_blk(b, xa_air_blk_name(blk), xa_air_blk_params(blk), ninsts, nterm, xa_air_blk_attrs(blk)),
            acc
        ))
    }
}

// local
fn xa_air_ptw_all_decs(sites: Val, acc: Val) -> Val {
    if sites.is_none() {
        acc
    } else {
        xa_air_ptw_all_decs(tail(sites), cons(cons(head(sites), true), acc))
    }
}

// local
fn xa_air_ptw_twin_attrs(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else {
        let a = head(attrs);
        xa_air_ptw_twin_attrs(tail(attrs), (if (a == "entry") { acc } else { cons(a, acc) }))
    }
}

// local
fn xa_air_ptw_build_twin(rec: Val, twins: Val) -> Val {
    let fn_ = rec[0];
    let blocks0 = xa_air_fn_blocks(fn_);
    let nb = blocks0.len();
    let sites = rec[4];
    let uses = xa_air_pwf_uses(blocks0, 0, nb, HashMap::new());
    let bv1 = if sites.is_none() {
        blocks0
    } else {
        {
            let decs = xa_air_ptw_all_decs(sites, None);
            let sr = xa_air_pwf_rw_sites(
                decs,
                blocks0,
                uses,
                vec![0, None, xa_air_fn_valtbl(fn_), xa_air_fn_blkidx(fn_), HashMap::new()],
                HashMap::new(),
                None,
                nb
            );
            xa_air_pwf_assemble(blocks0, 0, nb, nth(1, sr), nth(2, sr), None)
        }
    };
    let bv2 = xa_air_ptw_retarget_blks(bv1, 0, bv1.len(), twins, None);
    let tfn0 = xa_air_mk_fn(
        concat(xa_air_fn_name(fn_), "__pwf"),
        xa_air_fn_params(fn_),
        xa_air_fn_rets(fn_),
        xa_air_fn_effects(fn_),
        xa_air_fn_caps(fn_),
        bv2,
        HashMap::new(),
        None,
        HashMap::new(),
        xa_air_ptw_twin_attrs(xa_air_fn_attrs(fn_), None)
    );
    xa_air_opt_l_cfg_dce(xa_air_opt_kb_fn(xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(tfn0, bv2))))
}

// local
fn xa_air_ptw_param_vars(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_air_ptw_param_vars(tail(ps), cons(vec![sym("var"), xa_air_v_param_name(head(ps))], acc))
    }
}

// local
fn xa_air_ptw_shift_blks(blocks: Val, i: Val, nb: Val, off: Val, acc: Val) -> Val {
    if (i >= nb) {
        reverse(acc)
    } else {
        let b = al_vec_ref(blocks, i);
        xa_air_ptw_shift_blks(blocks, al_wrap((i + 1)), nb, off, cons(
            xa_air_mk_blk(
                al_wrap((i + off)),
                xa_air_blk_name(b),
                (if (i == 0) { None } else { xa_air_blk_params(b) }),
                xa_air_blk_insts(b),
                xa_air_blk_term(b),
                xa_air_blk_attrs(b)
            ),
            acc
        ))
    }
}

// local
fn xa_air_ptw_wrap_orig(rec: Val) -> Val {
    let fn_ = rec[0];
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let b0 = blocks[0];
    let b0n = xa_air_blk_name(b0);
    let wps = xa_air_blk_params(b0);
    let wvs = xa_air_ptw_param_vars(wps, None);
    let vp = nth(rec[1], wvs);
    let sub = xa_air_pwf_subtag(rec[3]);
    let fbref = vec![sym("blk-ref"), b0n, None];
    let b_sb = xa_air_mk_blk(
        0,
        "ptw_sb",
        wps,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec!["ptw_sbv", "i64"]],
                    "l.tc.load",
                    vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec!["ptw_sbc", "b1"]],
                    "l.ne",
                    vec![vec![sym("var"), "ptw_sbv"], vec![sym("imm-i"), 2]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), "ptw_sbc"], vec![sym("blk-ref"), "ptw_tg", None], fbref],
            None,
            None
        ),
        None
    );
    let b_tg = xa_air_mk_blk(
        1,
        "ptw_tg",
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(vec![vec!["ptw_vb", "i64"]], "l.val.bits", vec![vp], None, None, None),
                xa_air_mk_inst(
                    vec![vec!["ptw_t", "i64"]],
                    "l.and",
                    vec![vec![sym("var"), "ptw_vb"], vec![sym("imm-i"), 7]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec!["ptw_tc", "b1"]],
                    "l.eq",
                    vec![vec![sym("var"), "ptw_t"], vec![sym("imm-i"), 5]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), "ptw_tc"], vec![sym("blk-ref"), "ptw_hd", None], fbref],
            None,
            None
        ),
        None
    );
    let b_hd = xa_air_mk_blk(
        2,
        "ptw_hd",
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec!["ptw_h", "i64"]],
                    "l.load",
                    vec![vec![sym("imm-type"), "i64"], vp, vec![sym("imm-i"), -5]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec!["ptw_st", "i64"]],
                    "l.and",
                    vec![vec![sym("var"), "ptw_h"], vec![sym("imm-i"), 248]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec!["ptw_hc", "b1"]],
                    "l.eq",
                    vec![vec![sym("var"), "ptw_st"], vec![sym("imm-i"), sub]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), "ptw_hc"], vec![sym("blk-ref"), "ptw_ow", None], fbref],
            None,
            None
        ),
        None
    );
    let b_ow = xa_air_mk_blk(
        3,
        "ptw_ow",
        None,
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec!["ptw_ob", "i64"]],
                    "l.sub",
                    vec![vec![sym("var"), "ptw_vb"], vec![sym("imm-i"), 5]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec!["ptw_ow", "i64"]],
                    "call.rt",
                    vec![vec![sym("imm-sym"), "rt_w1d_vec_writable"], vec![sym("var"), "ptw_ob"]],
                    None,
                    None,
                    None
                ),
                xa_air_mk_inst(
                    vec![vec!["ptw_oc", "b1"]],
                    "l.ne",
                    vec![vec![sym("var"), "ptw_ow"], vec![sym("imm-i"), 0]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            "br",
            vec![vec![sym("var"), "ptw_oc"], vec![sym("blk-ref"), "ptw_go", None], fbref],
            None,
            None
        ),
        None
    );
    let b_go = xa_air_mk_blk(
        4,
        "ptw_go",
        None,
        xa_air_list_to_vec(None),
        xa_air_mk_term(
            "tailcall",
            cons(vec![sym("imm-sym"), concat(xa_air_fn_name(fn_), "__pwf")], wvs),
            None,
            None
        ),
        None
    );
    let nblks = xa_air_list_to_vec(xa_append_fast(vec![b_sb, b_tg, b_hd, b_ow, b_go], xa_air_ptw_shift_blks(blocks, 0, nb, 5, None)));
    xa_air_opt_rebuild_fn(fn_, nblks)
}

// local
fn xa_air_ptw_apply_fns(fns: Val, twins: Val, acc: Val, extra: Val) -> Val {
    if fns.is_none() {
        xa_append_fast(reverse(acc), reverse(extra))
    } else {
        let fn_ = head(fns);
        let r = twins.get(xa_air_fn_name(fn_));
        if r.is_none() {
            xa_air_ptw_apply_fns(tail(fns), twins, cons(fn_, acc), extra)
        } else {
            xa_air_ptw_apply_fns(tail(fns), twins, cons(xa_air_ptw_wrap_orig(r), acc), cons(xa_air_ptw_build_twin(r, twins), extra))
        }
    }
}

pub fn xa_air_opt_l_fn_post(fn_: Val) -> Val {
    xa_air_wproof_l_check(xa_air_opt_lv_id_tramp_fn(xa_air_opt_pwf_fn(fn_)))
}

pub fn xa_air_opt_l_fns_pre_loop(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_l_fns_pre_loop(tail(fns), cons(xa_air_opt_l_fn_pre(head(fns)), acc))
    }
}

pub fn xa_air_ptw_post_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_ptw_post_fns(tail(fns), cons(xa_air_opt_l_fn_post(head(fns)), acc))
    }
}

/// Module-wide Proven-Writable Fast Twin pass on finalized AIR-L functions.
pub fn xa_air_ptw_mod_pass(fns: Val, mod_data: Val) -> Val {
    let all_names = xa_air_ptw_all_names(fns, HashMap::new());
    let c0 = xa_air_ptw_collect(fns, all_names, HashMap::new());
    if (c0.len() == 0) {
        fns
    } else {
        let c1 = xa_air_ptw_prop_kinds(c0, 6);
        let retp0 = xa_air_ptw_init_retp(map_keys(c1), c1, HashMap::new());
        let conv = xa_air_ptw_gfp(c1, retp0, 12);
        let called = xa_air_ptw_called_set(map_keys(conv), conv, HashMap::new());
        let twins = xa_air_ptw_select_twins(map_keys(conv), conv, called, HashMap::new());
        if (twins.len() == 0) {
            fns
        } else {
            xa_air_ptw_apply_fns(fns, twins, None, None)
        }
    }
}

