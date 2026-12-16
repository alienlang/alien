// [Alien pure view (rust) | 52 fns, 0 structs | 0 effectful]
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

/// Converts a validated Alien-S leaf, struct, or field name into its readable Lean 4 definition identifier.
pub fn xal_as_fn_ident(raw: String) -> String {
    let r = xal_as_lean_def_ident(raw);
    if al_truthy(&(head(r))) {
        tail(r)
    } else {
        xal_lean_ident(raw)
    }
}

/// Returns the 2-character lowercase hex escape `_xHH_` for byte `b` in 0..255.
// local
fn xal_as_hex_escape(b: i64) -> String {
    let hex = "0123456789abcdef";
    let hi = ((b >> 4) & 15);
    let lo = (b & 15);
    concat("_x", (&hex[hi..al_wrap((hi + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&hex[lo..al_wrap((lo + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "_")
}

/// Tail-recursively encodes each byte of `s` with a prefix-free injective code (`_` -> `_u`, `-` -> `_d`, other -> `_xHH_`).
// local
fn xal_as_var_encode_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let c = al_at(s, i);
        if (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57))) {
            xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons((&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        } else if (c == 95) {
            xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons("_u", acc))
        } else if (c == 45) {
            xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons("_d", acc))
        } else {
            xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons(xal_as_hex_escape(c), acc))
        }
    }
}

/// Injectively encodes an Alien-S parameter or local name under the `v_` prefix, disjoint from `t_*`, keywords, and prelude symbols.
pub fn xal_as_var_base(raw: String) -> String {
    concat("v_", xal_as_var_encode_loop(raw, 0, raw.len(), None))
}

/// Returns true if ASCII byte `c` can appear inside a Lean 4 identifier token.
// local
fn xal_as_ident_byte_p(c: i64) -> bool {
    (
        ((c >= 65) && (c <= 90)) ||
        (((c >= 97) && (c <= 122)) || (((c >= 48) && (c <= 57)) || ((c == 95) || (c == 39))))
    )
}

/// Scans Lean source string `src` outside double-quoted strings for whole-token occurrence of identifier `nm`.
// local
fn xal_as_ident_used_loop(nm: String, nlen: i64, src: String, slen: i64, i: i64, in_str: bool) -> bool {
    if (i >= slen) {
        None
    } else {
        let c = al_at(src, i);
        if al_truthy(&(in_str)) {
            if (c == 92) {
                xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 2)), true)
            } else if (c == 34) {
                xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), None)
            } else {
                xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), true)
            }
        } else if (c == 34) {
            xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), true)
        } else if ((al_wrap((i + nlen)) <= slen) &&
            al_truthy(&(string_eq_at(src, i, nm))) &&
            ((i == 0) || (!(al_truthy(&(xal_as_ident_byte_p(al_at(src, al_wrap((i - 1))))))))) &&
            ((al_wrap((i + nlen)) == slen) ||
                (!(al_truthy(&(xal_as_ident_byte_p(al_at(src, al_wrap((i + nlen)))))))))) {
            true
        } else {
            xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), None)
        }
    }
}

/// Returns true when Lean identifier `nm` is referenced outside string literals in `src`.
pub fn xal_as_ident_used_p(nm: String, src: String) -> bool {
    if ((nm.len() == 0) || (nm == "_")) {
        None
    } else {
        xal_as_ident_used_loop(nm, nm.len(), src, src.len(), 0, None)
    }
}

/// Returns `nm` if used in `body`, else `"_"` so `lean -DwarningAsError=true` emits zero unused-variable warnings.
pub fn xal_as_blank_unused(nm: String, body: String) -> String {
    if al_truthy(&(xal_as_ident_used_p(nm, body))) {
        nm
    } else {
        "_"
    }
}

/// Formats a right-nested Lean type tuple from a list of type strings (`Unit` when empty).
pub fn xal_as_tuple_type(tys: Vec<String>) -> String {
    if tys.is_none() {
        "Unit"
    } else if tail(tys).is_none() {
        head(tys)
    } else {
        concat(head(tys), " × (", xal_as_tuple_type(tail(tys)), ")")
    }
}

/// Formats a right-nested Lean value or pattern tuple from a list of element strings (`()` when empty).
pub fn xal_as_tuple_val(vs: Vec<String>) -> String {
    if vs.is_none() {
        "()"
    } else if tail(vs).is_none() {
        head(vs)
    } else {
        concat("(", head(vs), ", ", xal_as_tuple_val(tail(vs)), ")")
    }
}

/// Formats a right-nested Lean pattern tuple blanking any variable unused in `body`.
pub fn xal_as_tuple_pat(vs: Vec<String>, body: String) -> String {
    if vs.is_none() {
        "_"
    } else if tail(vs).is_none() {
        xal_as_blank_unused(head(vs), body)
    } else {
        concat("(", xal_as_blank_unused(head(vs), body), ", ", xal_as_tuple_pat(tail(vs), body), ")")
    }
}

/// Maps `mslots` `(slot-key . 'slice|'io)` to their Lean type strings.
pub fn xal_as_mslots_types(mslots: Vec<(String, Symbol)>, acc: Vec<String>) -> Vec<String> {
    if mslots.is_none() {
        reverse(acc)
    } else {
        xal_as_mslots_types(tail(mslots), cons((if al_eq(tail(head(mslots)), sym("io")) { "IoEnv σ" } else { "Slice" }), acc))
    }
}

/// Packs current live Lean variable names for `mslots` from `live` map into a `MutState` tuple expression.
pub fn xal_as_pack_ms(mslots: Vec<(String, Symbol)>, live: HashMap<String, String>) -> String {
    xal_as_tuple_val(xal_as_live_vars(mslots, live, None))
}

/// Collects current live Lean variable names for `mslots` in slot order.
pub fn xal_as_live_vars(mslots: Vec<(String, Symbol)>, live: HashMap<String, String>, acc: Vec<String>) -> Vec<String> {
    if mslots.is_none() {
        reverse(acc)
    } else {
        xal_as_live_vars(tail(mslots), live, cons(live.get(head(head(mslots))), acc))
    }
}

/// Allocates a fresh SSA temporary strictly under the disjoint `t_<n>` prefix, returning `(cons fresh-name est')`.
pub fn xal_as_fresh_var(_pfx: String, est: Vec<Val>) -> (String, Vec<Val>) {
    let id = al_at(est, 0);
    let nm = concat("t_", id.to_string());
    cons(
        nm,
        vec![
            al_wrap((id + 1)),
            al_at(est, 1),
            al_at(est, 2),
            al_at(est, 3),
            al_at(est, 4),
            al_at(est, 5),
            al_at(est, 6)
        ]
    )
}

/// Allocates a fresh lexical variable id `lid`, returning `(cons lid est')`.
pub fn xal_as_fresh_lid(est: Vec<Val>) -> (i64, Vec<Val>) {
    let lid = al_at(est, 1);
    cons(
        lid,
        vec![
            al_at(est, 0),
            al_wrap((lid + 1)),
            al_at(est, 2),
            al_at(est, 3),
            al_at(est, 4),
            al_at(est, 5),
            al_at(est, 6)
        ]
    )
}

/// Updates `est`'s `live` map for one mutable state slot `key -> new-var`.
pub fn xal_as_set_live(est: Vec<Val>, key: String, v: String) -> Vec<Val> {
    vec![
        al_at(est, 0),
        al_at(est, 1),
        al_at(est, 2),
        al_at(est, 3),
        map_put(al_at(est, 4), key, v),
        al_at(est, 5),
        al_at(est, 6)
    ]
}

/// Replaces `est`'s `live` map completely.
pub fn xal_as_replace_live(est: Vec<Val>, nlive: HashMap<String, String>) -> Vec<Val> {
    vec![
        al_at(est, 0),
        al_at(est, 1),
        al_at(est, 2),
        al_at(est, 3),
        nlive,
        al_at(est, 5),
        al_at(est, 6)
    ]
}

/// Replaces `est`'s `scope` map while keeping all updated `vals`, `live`, counters, and `loop-defs`.
pub fn xal_as_replace_scope(est: Vec<Val>, nscope: HashMap<String, i64>) -> Vec<Val> {
    vec![
        al_at(est, 0),
        al_at(est, 1),
        nscope,
        al_at(est, 3),
        al_at(est, 4),
        al_at(est, 5),
        al_at(est, 6)
    ]
}

/// Updates `est`'s `vals` map for lexical id `lid -> new-var`.
pub fn xal_as_set_val(est: Vec<Val>, lid: i64, v: String) -> Vec<Val> {
    vec![
        al_at(est, 0),
        al_at(est, 1),
        al_at(est, 2),
        map_put(al_at(est, 3), lid, v),
        al_at(est, 4),
        al_at(est, 5),
        al_at(est, 6)
    ]
}

/// Binds a new lexical scalar variable `src-nm -> (fresh lid -> lv)` in `est`.
pub fn xal_as_bind_scalar(est: Vec<Val>, src_nm: String, lv: String) -> Vec<Val> {
    let r = xal_as_fresh_lid(est);
    let lid = head(r);
    let e1 = tail(r);
    vec![
        al_at(e1, 0),
        al_at(e1, 1),
        map_put(al_at(e1, 2), src_nm, lid),
        map_put(al_at(e1, 3), lid, lv),
        al_at(e1, 4),
        al_at(e1, 5),
        al_at(e1, 6)
    ]
}

/// Allocates fresh Lean variable names for every slot in `slots`, returning `(vec vars-list new-live est')`.
pub fn xal_as_fresh_slots(slots: Vec<(String, Symbol)>, live: HashMap<String, String>, est: Vec<Val>, acc: Vec<String>) -> Vec<Val> {
    if slots.is_none() {
        vec![reverse(acc), live, est]
    } else {
        let sl = head(slots);
        let k = head(sl);
        let pfx = (if al_eq(tail(sl), sym("io")) { "io" } else { xal_as_var_base(k) });
        let fv = xal_as_fresh_var(pfx, est);
        xal_as_fresh_slots(tail(slots), map_put(live, k, head(fv)), tail(fv), cons(head(fv), acc))
    }
}

/// Advances index `i` past a maximal contiguous run of Lean identifier bytes in `src`.
// local
fn xal_as_scan_ident_end(src: String, slen: i64, i: i64) -> i64 {
    if ((i < slen) && al_truthy(&(xal_as_ident_byte_p(al_at(src, i))))) {
        xal_as_scan_ident_end(src, slen, al_wrap((i + 1)))
    } else {
        i
    }
}

/// Collects all whole-token Lean identifiers occurring outside double-quoted strings in `src` into `acc`.
// local
fn xal_as_collect_idents_loop(src: String, slen: i64, i: i64, in_str: bool, acc: HashMap<String, bool>) -> HashMap<String, bool> {
    if (i >= slen) {
        acc
    } else {
        let c = al_at(src, i);
        if al_truthy(&(in_str)) {
            if (c == 92) {
                xal_as_collect_idents_loop(src, slen, al_wrap((i + 2)), true, acc)
            } else if (c == 34) {
                xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), None, acc)
            } else {
                xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), true, acc)
            }
        } else if (c == 34) {
            xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), true, acc)
        } else if al_truthy(&(xal_as_ident_byte_p(c))) {
            let j = xal_as_scan_ident_end(src, slen, al_wrap((i + 1)));
            let tok = (&src[i..j] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let acc2 = (if acc.contains_key(tok) { acc } else { map_put(acc, tok, true) });
            xal_as_collect_idents_loop(src, slen, j, None, acc2)
        } else {
            xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), None, acc)
        }
    }
}

/// Returns `nm` when present in `used`, else `"_"` to suppress unused-variable warnings.
// local
fn xal_as_blank_from_set(nm: String, used: HashMap<String, bool>) -> String {
    if ((nm.len() > 0) && (!(nm == "_")) && used.contains_key(nm)) {
        nm
    } else {
        "_"
    }
}

/// Appends `n` closing parentheses onto `sb`.
// local
// !unique: sb: !strbuf, -> !strbuf
fn xal_as_push_rparens(sb: Strbuf, n: i64) -> Strbuf {
    if (n <= 0) {
        sb
    } else {
        xal_as_push_rparens(strbuf_push_byte_bang(sb, 41), al_wrap((n - 1)))
    }
}

/// Tail-recursively formats a right-nested Lean tuple pattern into `sb`, blanking names absent from `used`.
// local
// !unique: sb: !strbuf
fn xal_as_tuple_pat_sb(vs: Vec<String>, used: HashMap<String, bool>, opens: i64, sb: Strbuf) -> String {
    if tail(vs).is_none() {
        let sb1: Strbuf = strbuf_push_str_bang(sb, xal_as_blank_from_set(head(vs), used)); // !unique
        let sb2: Strbuf = xal_as_push_rparens(sb1, opens); // !unique
        strbuf_to_str(sb2)
    } else {
        let sb1: Strbuf = strbuf_push_byte_bang(sb, 40); // !unique
        let sb2: Strbuf = strbuf_push_str_bang(sb1, xal_as_blank_from_set(head(vs), used)); // !unique
        let sb3: Strbuf = strbuf_push_str_bang(sb2, ", "); // !unique
        xal_as_tuple_pat_sb(tail(vs), used, al_wrap((opens + 1)), sb3)
    }
}

/// Formats a right-nested Lean pattern tuple blanking any variable absent from `used`.
// local
fn xal_as_tuple_pat_set(vs: Vec<String>, used: HashMap<String, bool>) -> String {
    if vs.is_none() {
        "_"
    } else if tail(vs).is_none() {
        xal_as_blank_from_set(head(vs), used)
    } else {
        xal_as_tuple_pat_sb(vs, used, 0, strbuf_new(64))
    }
}

/// Appends `n` ASCII space bytes onto `sb` in 64-byte chunks.
// local
// !unique: sb: !strbuf, -> !strbuf
fn xal_as_push_spaces(sb: Strbuf, n: i64) -> Strbuf {
    let sp64 = "                                                                ";
    if (n <= 0) {
        sb
    } else if (n >= 64) {
        xal_as_push_spaces(strbuf_push_str_bang(sb, sp64), al_wrap((n - 64)))
    } else {
        strbuf_push_slice_bang(sb, sp64, 0, n)
    }
}

/// Tail-recursively appends `s[i..n)` into `sb`, inserting `sp` spaces after every internal newline.
// local
// !unique: sb: !strbuf, -> !strbuf
fn xal_as_push_indented_loop(sb: Strbuf, s: String, i: i64, n: i64, sp: i64) -> Strbuf {
    let hit = bytes_find_byte(s, i, 10);
    if ((hit < 0) || (al_wrap((hit + 1)) == n)) {
        strbuf_push_slice_bang(sb, s, i, n)
    } else {
        let sb1: Strbuf = strbuf_push_slice_bang(sb, s, i, al_wrap((hit + 1))); // !unique
        let sb2: Strbuf = xal_as_push_spaces(sb1, sp); // !unique
        xal_as_push_indented_loop(sb2, s, al_wrap((hit + 1)), n, sp)
    }
}

/// Appends `s` into `sb` with `sp` leading spaces on its first line and after every internal newline.
// local
// !unique: sb: !strbuf, -> !strbuf
fn xal_as_push_indented(sb: Strbuf, s: String, sp: i64) -> Strbuf {
    if (sp <= 0) {
        strbuf_push_str_bang(sb, s)
    } else {
        xal_as_push_indented_loop(xal_as_push_spaces(sb, sp), s, 0, s.len(), sp)
    }
}

/// Tail-recursively appends `s[i..n)` into `sb`, inserting `pad` after every internal newline.
// local
// !unique: sb: !strbuf
fn xal_as_indent_sb(sb: Strbuf, s: String, i: i64, n: i64, pad: String) -> String {
    let hit = bytes_find_byte(s, i, 10);
    if ((hit < 0) || (al_wrap((hit + 1)) == n)) {
        strbuf_to_str(strbuf_push_slice_bang(sb, s, i, n))
    } else {
        let sb1: Strbuf = strbuf_push_slice_bang(sb, s, i, al_wrap((hit + 1))); // !unique
        let sb2: Strbuf = strbuf_push_str_bang(sb1, pad); // !unique
        xal_as_indent_sb(sb2, s, al_wrap((hit + 1)), n, pad)
    }
}

/// Formats an indented block by prefixing `pad` to every line of `s`.
pub fn xal_as_indent(s: String, pad: String) -> String {
    let n = s.len();
    xal_as_indent_sb(strbuf_push_str_bang(strbuf_new(al_wrap((n + pad.len()))), pad), s, 0, n, pad)
}

/// Builds `(cons header-str adds-indent-p)` for one step against the live `used` identifier set, or `(cons "" nil)` for unknown tags.
// local
fn xal_as_step_header(st: Vec<Val>, used: HashMap<String, bool>) -> (String, bool) {
    let tag = al_at(st, 0);
    if al_eq(tag, sym("let-val")) {
        cons(
            concat("let ", xal_as_blank_from_set(al_at(st, 1), used), " : ", al_at(st, 2), " := ", al_at(st, 3), "\n"),
            None
        )
    } else if al_eq(tag, sym("let-tuple")) {
        cons(concat("let ", xal_as_tuple_pat_set(al_at(st, 1), used), " := ", al_at(st, 2), "\n"), None)
    } else if al_eq(tag, sym("opt-val")) {
        cons(
            concat("match ", al_at(st, 2), " with\n", "| none => SRes.trap ", al_at(st, 3), "\n", "| some ", xal_as_blank_from_set(al_at(st, 1), used), " =>\n"),
            true
        )
    } else if al_eq(tag, sym("opt-pair")) {
        cons(
            concat("match ", al_at(st, 3), " with\n", "| none => SRes.trap ", al_at(st, 4), "\n", "| some (", xal_as_blank_from_set(al_at(st, 1), used), ", ", xal_as_blank_from_set(al_at(st, 2), used), ") =>\n"),
            true
        )
    } else if al_eq(tag, sym("sres-sub")) {
        cons(
            concat("match ", al_at(st, 3), " with\n", "| SRes.trap ms_t => SRes.trap ms_t\n", "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n", "| SRes.ok ", xal_as_blank_from_set(al_at(st, 1), used), " ", xal_as_tuple_pat_set(al_at(st, 2), used), " =>\n"),
            true
        )
    } else if al_eq(tag, sym("sres-call")) {
        cons(
            concat("match ", al_at(st, 1), " with\n", "| SRes.trap ", al_at(st, 3), " => SRes.trap ", al_at(st, 4), "\n", "| SRes.outOfFuel ", al_at(st, 5), " => SRes.outOfFuel ", al_at(st, 6), "\n", "| SRes.ok ", xal_as_blank_from_set(al_at(st, 2), used), " ", xal_as_tuple_pat_set(al_at(st, 7), used), " =>\n"),
            true
        )
    } else {
        cons("", None)
    }
}

/// Resolves innermost-first `steps` into outermost-first `(header . adds-indent-p)` items while accumulating used identifiers.
// local
fn xal_as_resolve_steps(steps: Vec<Vec<Val>>, used: HashMap<String, bool>, acc: Vec<(String, bool)>) -> Vec<(String, bool)> {
    if steps.is_none() {
        acc
    } else {
        let item = xal_as_step_header(head(steps), used);
        let hdr = head(item);
        if (hdr.len() == 0) {
            xal_as_resolve_steps(tail(steps), used, acc)
        } else {
            xal_as_resolve_steps(tail(steps), xal_as_collect_idents_loop(hdr, hdr.len(), 0, None, used), cons(item, acc))
        }
    }
}

/// Emits outermost-first step headers and final `body` into `sb` directly at each line's exact indentation depth.
// local
// !unique: sb: !strbuf
fn xal_as_emit_steps_sb(items: Vec<(String, bool)>, depth: i64, body: String, sb: Strbuf) -> String {
    if items.is_none() {
        if (body.len() == 0) {
            strbuf_to_str(sb)
        } else {
            strbuf_to_str(xal_as_push_indented(sb, body, al_wrap((depth * 2))))
        }
    } else {
        let it = head(items);
        let sb1: Strbuf = xal_as_push_indented(sb, head(it), al_wrap((depth * 2))); // !unique
        let nd = (if al_truthy(&(tail(it))) { al_wrap((depth + 1)) } else { depth });
        xal_as_emit_steps_sb(tail(items), nd, body, sb1)
    }
}

/// Wraps accumulated expression steps (stored innermost-first in `steps`) around continuation `body`.
pub fn xal_as_wrap_steps(steps: Vec<Vec<Val>>, body: String) -> String {
    if steps.is_none() {
        body
    } else {
        let used = xal_as_collect_idents_loop(body, body.len(), 0, None, HashMap::new());
        let items = xal_as_resolve_steps(steps, used, None);
        if items.is_none() {
            body
        } else {
            xal_as_emit_steps_sb(items, 0, body, strbuf_new(al_wrap((body.len() + 256))))
        }
    }
}

/// Returns true when an expression has zero traps, zero MutState reads/writes, and zero calls (pure Lean term).
pub fn xal_as_expr_pure_p(x: Val) -> bool {
    if (numberp(x) || symbolp(x)) {
        true
    } else if (!(pairp(x) && al_truthy(&(xal_proper_list_p(x))) && symbolp(head(x)))) {
        None
    } else {
        let op = head(x);
        if (al_eq(op, sym("len")) || al_eq(op, sym("sizeof")) || al_eq(op, sym("offsetof"))) {
            true
        } else if (al_eq(op, sym("+")) ||
            al_eq(op, sym("-")) ||
            al_eq(op, sym("*")) ||
            al_eq(op, sym("umulh")) ||
            al_eq(op, sym("mulh")) ||
            al_eq(op, sym("bit-and")) ||
            al_eq(op, sym("bit-or")) ||
            al_eq(op, sym("bit-xor")) ||
            al_eq(op, sym("shl")) ||
            al_eq(op, sym("shr")) ||
            al_eq(op, sym("sar")) ||
            al_eq(op, sym("=")) ||
            al_eq(op, sym("!=")) ||
            al_eq(op, sym("<")) ||
            al_eq(op, sym("<=")) ||
            al_eq(op, sym(">")) ||
            al_eq(op, sym(">=")) ||
            al_eq(op, sym("u<")) ||
            al_eq(op, sym("u<=")) ||
            al_eq(op, sym("u>")) ||
            al_eq(op, sym("u>=")) ||
            al_eq(op, sym("ctz")) ||
            al_eq(op, sym("clz")) ||
            al_eq(op, sym("popcnt")) ||
            al_eq(op, sym("popcnt-swar")) ||
            al_eq(op, sym("bswap64")) ||
            al_eq(op, sym("neg")) ||
            al_eq(op, sym("bit-not")) ||
            al_eq(op, sym("and")) ||
            al_eq(op, sym("or")) ||
            al_eq(op, sym("not")) ||
            al_eq(op, sym("if"))) {
            xal_list_all_p(xal_as_expr_pure_p, tail(x))
        } else {
            None
        }
    }
}

/// Resolves the current Lean variable name for slice parameter `snm` (live snapshot if mutable, else ro param).
pub fn xal_as_slice_cur_var(snm: String, ectx: Vec<Val>, est: Vec<Val>) -> String {
    let live = al_at(est, 4);
    if live.contains_key(snm) {
        live.get(snm)
    } else {
        (al_at(ectx, 8)).get(snm)
    }
}

/// Emits a signed 64-bit integer literal (fixnum or BigInt in -2^63..2^63-1) as `sWord <n>`.
pub fn xal_as_emit_lit(n: Val) -> String {
    if (n < 0) {
        concat("(sWord (", n.to_string(), "))")
    } else {
        concat("(sWord ", n.to_string(), ")")
    }
}

/// Emits a binary ALU, shift, or comparison expression over already-emitted Lean operand strings `a` and `b`.
// local
fn xal_as_fmt_binop(op: Symbol, a: String, b: String) -> String {
    if al_eq(op, sym("+")) {
        concat("(", a, " + ", b, ")")
    } else if al_eq(op, sym("-")) {
        concat("(", a, " - ", b, ")")
    } else if al_eq(op, sym("*")) {
        concat("(", a, " * ", b, ")")
    } else if al_eq(op, sym("umulh")) {
        concat("(sUmulh ", a, " ", b, ")")
    } else if al_eq(op, sym("mulh")) {
        concat("(sMulh ", a, " ", b, ")")
    } else if al_eq(op, sym("bit-and")) {
        concat("(", a, " &&& ", b, ")")
    } else if al_eq(op, sym("bit-or")) {
        concat("(", a, " ||| ", b, ")")
    } else if al_eq(op, sym("bit-xor")) {
        concat("(", a, " ^^^ ", b, ")")
    } else if al_eq(op, sym("shl")) {
        concat("(sShl ", a, " ", b, ")")
    } else if al_eq(op, sym("shr")) {
        concat("(sShr ", a, " ", b, ")")
    } else if al_eq(op, sym("sar")) {
        concat("(sSar ", a, " ", b, ")")
    } else if al_eq(op, sym("=")) {
        concat("(", a, " == ", b, ")")
    } else if al_eq(op, sym("!=")) {
        concat("(", a, " != ", b, ")")
    } else if al_eq(op, sym("<")) {
        concat("(BitVec.slt ", a, " ", b, ")")
    } else if al_eq(op, sym("<=")) {
        concat("(BitVec.sle ", a, " ", b, ")")
    } else if al_eq(op, sym(">")) {
        concat("(BitVec.slt ", b, " ", a, ")")
    } else if al_eq(op, sym(">=")) {
        concat("(BitVec.sle ", b, " ", a, ")")
    } else if al_eq(op, sym("u<")) {
        concat("(BitVec.ult ", a, " ", b, ")")
    } else if al_eq(op, sym("u<=")) {
        concat("(BitVec.ule ", a, " ", b, ")")
    } else if al_eq(op, sym("u>")) {
        concat("(BitVec.ult ", b, " ", a, ")")
    } else if al_eq(op, sym("u>=")) {
        concat("(BitVec.ule ", b, " ", a, ")")
    } else {
        concat("(", a, " + ", b, ")")
    }
}

/// Emits a unary ALU expression over already-emitted Lean operand string `a`.
// local
fn xal_as_fmt_unop(op: Symbol, a: String) -> String {
    if al_eq(op, sym("ctz")) {
        concat("(sCtz ", a, ")")
    } else if al_eq(op, sym("clz")) {
        concat("(sClz ", a, ")")
    } else if al_eq(op, sym("popcnt")) {
        concat("(sPopcnt ", a, ")")
    } else if al_eq(op, sym("popcnt-swar")) {
        concat("(sPopcntSwar ", a, ")")
    } else if al_eq(op, sym("bswap64")) {
        concat("(sBswap64 ", a, ")")
    } else if al_eq(op, sym("neg")) {
        concat("(-", a, ")")
    } else if al_eq(op, sym("bit-not")) {
        concat("(~~~", a, ")")
    } else {
        a
    }
}

/// Emits a pure short-circuit `and` / `or` list directly as Lean `&&` / `||`.
// local
fn xal_as_emit_pure_logic(op: Symbol, xs: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>) -> String {
    let sep = (if al_eq(op, sym("and")) { " && " } else { " || " });
    let parts = xal_as_emit_pure_list(xs, ectx, est, None);
    if tail(parts).is_none() {
        head(parts)
    } else {
        concat("(", xal_join(parts, sep), ")")
    }
}

/// Emits a list of guaranteed-pure expressions into Lean strings.
// local
fn xal_as_emit_pure_list(xs: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, acc: Vec<String>) -> Vec<String> {
    if xs.is_none() {
        reverse(acc)
    } else {
        let r = xal_as_emit_expr(head(xs), ectx, est, None);
        xal_as_emit_pure_list(tail(xs), ectx, est, cons(al_at(r, 0), acc))
    }
}

/// Emits an effectful or trapping `and`/`or` chain as an `SRes Bool MutState` expression preserving LHS mutations.
// local
fn xal_as_emit_logic_sres(op: Symbol, xs: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>) -> (String, Vec<Val>) {
    let r = xal_as_emit_expr(head(xs), ectx, est, None);
    let v = al_at(r, 0);
    let e1 = al_at(r, 1);
    let st1 = al_at(r, 2);
    let ms1 = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
    if tail(xs).is_none() {
        cons(xal_as_wrap_steps(st1, concat("SRes.ok ", v, " ", ms1)), e1)
    } else {
        let rest_r = xal_as_emit_logic_sres(op, tail(xs), ectx, e1);
        let rest_s = head(rest_r);
        let e2 = tail(rest_r);
        let branch = if al_eq(op, sym("and")) {
            concat("if !(", v, ") then\n  SRes.ok false ", ms1, "\nelse\n", xal_as_indent(rest_s, "  "))
        } else {
            concat("if ", v, " then\n  SRes.ok true ", ms1, "\nelse\n", xal_as_indent(rest_s, "  "))
        };
        cons(xal_as_wrap_steps(st1, branch), e2)
    }
}

/// Emits an effectful or trapping expression-position `(if c a b)` as `SRes Word MutState`.
// local
fn xal_as_emit_if_expr_sres(c: Val, a: Val, b: Val, ectx: Vec<Val>, est: Vec<Val>) -> (String, Vec<Val>) {
    let rc = xal_as_emit_expr(c, ectx, est, None);
    let cv = al_at(rc, 0);
    let e1 = al_at(rc, 1);
    let stc = al_at(rc, 2);
    let ra = xal_as_emit_expr(a, ectx, e1, None);
    let ea = al_at(ra, 1);
    let sa = xal_as_wrap_steps(al_at(ra, 2), concat("SRes.ok ", al_at(ra, 0), " ", xal_as_pack_ms(al_at(ectx, 5), al_at(ea, 4))));
    let e1b = vec![
        al_at(ea, 0),
        al_at(ea, 1),
        al_at(e1, 2),
        al_at(e1, 3),
        al_at(e1, 4),
        al_at(ea, 5),
        al_at(ea, 6)
    ];
    let rb = xal_as_emit_expr(b, ectx, e1b, None);
    let eb = al_at(rb, 1);
    let sb = xal_as_wrap_steps(al_at(rb, 2), concat("SRes.ok ", al_at(rb, 0), " ", xal_as_pack_ms(al_at(ectx, 5), al_at(eb, 4))));
    let body = concat("if ", cv, " then\n", xal_as_indent(sa, "  "), "\nelse\n", xal_as_indent(sb, "  "));
    cons(xal_as_wrap_steps(stc, body), eb)
}

/// Emits a `call-leaf` argument list left-to-right, evaluating scalar args and resolving live slice snapshots.
// local
fn xal_as_emit_call_args(args: Vec<Val>, cparams: Vec<Vec<Val>>, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>, a_strs: Vec<String>, sl_map: HashMap<String, String>) -> Vec<Val> {
    if args.is_none() {
        vec![reverse(a_strs), sl_map, est, steps]
    } else {
        let a = head(args);
        let cp = head(cparams);
        let pnm = al_at(cp, 0);
        let pk = al_at(cp, 1);
        if al_eq(pk, sym("i64")) {
            let r = xal_as_emit_expr(a, ectx, est, steps);
            xal_as_emit_call_args(tail(args), tail(cparams), ectx, al_at(r, 1), al_at(r, 2), cons(al_at(r, 0), a_strs), sl_map)
        } else {
            let snm = symbol_to_string(a);
            let svar = xal_as_slice_cur_var(snm, ectx, est);
            xal_as_emit_call_args(tail(args), tail(cparams), ectx, est, steps, cons(svar, a_strs), map_put(sl_map, pnm, snm))
        }
    }
}

/// Maps callee MutState slots to caller slot keys `(caller-key . 'slice|'io)` for exact 3-way writeback.
// local
fn xal_as_map_callee_slots(cms: Vec<(String, Symbol)>, sl_map: HashMap<String, String>, acc: Vec<(String, Symbol)>) -> Vec<(String, Symbol)> {
    if cms.is_none() {
        reverse(acc)
    } else {
        let sl = head(cms);
        let k = head(sl);
        let kind = tail(sl);
        let ck = (if al_eq(kind, sym("io")) { "io" } else { sl_map.get(k) });
        xal_as_map_callee_slots(tail(cms), sl_map, cons(cons(ck, kind), acc))
    }
}

/// Emits `(call-leaf callee arg...)` with exact `mut->ro` snapshot passing and 3-way `ok`/`trap`/`outOfFuel` writeback.
// local
fn xal_as_emit_call_leaf(x: Vec<Val>, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> Vec<Val> {
    let cnm = symbol_to_string(nth(1, x));
    let cal = (al_at(ectx, 2)).get(cnm);
    let cparams = al_at(cal, 1);
    let cio = al_at(cal, 4);
    let cms = al_at(cal, 6);
    let ar = xal_as_emit_call_args(tail(tail(x)), cparams, ectx, est, steps, None, HashMap::new());
    let a_strs = al_at(ar, 0);
    let sl_map = al_at(ar, 1);
    let e1 = al_at(ar, 2);
    let st1 = al_at(ar, 3);
    let live_before = al_at(e1, 4);
    let full_args = if al_truthy(&(cio)) {
        xal_append_fast(a_strs, vec!["oracle", live_before.get("io")])
    } else {
        a_strs
    };
    let cal_ref = concat(al_at(ectx, 9), ".", xal_as_fn_ident(cnm));
    let call_expr = (if full_args.is_none() { cal_ref } else { concat(cal_ref, " ", xal_join(full_args, " ")) });
    let mapped = xal_as_map_callee_slots(cms, sl_map, None);
    let rv = xal_as_fresh_var("rv", e1);
    let tr = xal_as_fresh_slots(mapped, live_before, tail(rv), None);
    let of = xal_as_fresh_slots(mapped, live_before, al_at(tr, 2), None);
    let ok = xal_as_fresh_slots(mapped, live_before, al_at(of, 2), None);
    let tpat = (if (al_at(tr, 0)).is_none() { "_" } else { xal_as_tuple_val(al_at(tr, 0)) });
    let tms = xal_as_pack_ms(al_at(ectx, 5), al_at(tr, 1));
    let opat = (if (al_at(of, 0)).is_none() { "_" } else { xal_as_tuple_val(al_at(of, 0)) });
    let oms = xal_as_pack_ms(al_at(ectx, 5), al_at(of, 1));
    let e2 = xal_as_replace_live(al_at(ok, 2), al_at(ok, 1));
    let step = vec![sym("sres-call"), call_expr, head(rv), tpat, tms, opat, oms, al_at(ok, 0)];
    vec![head(rv), e2, cons(step, st1)]
}

/// Emits a single-value ISA expression (`a64-mrs`, `x64-in8/16/32`, `x64-rdmsr`, `x64-rdtsc`) stepping `IoEnv`.
// local
fn xal_as_emit_isa_expr(x: Vec<Val>, op: Symbol, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> Vec<Val> {
    let r_op = (if al_eq(op, sym("a64-mrs")) { {
        let si = xal_as_sysreg_info(symbol_to_string(nth(1, x)));
        let sr = (if si.is_none() { "" } else { head(si) });
        vec![concat("(IoOp.a64Mrs \"", sr, "\")"), est, steps]
    } } else { (if al_eq(op, sym("x64-rdtsc")) { vec!["IoOp.x64Rdtsc", est, steps] } else { {
        let ra = xal_as_emit_expr(nth(1, x), ectx, est, steps);
        let av = al_at(ra, 0);
        let ops = (if al_eq(op, sym("x64-in8")) { concat("(IoOp.x64In 1 ", av, ")") } else { (if al_eq(op, sym("x64-in16")) { concat("(IoOp.x64In 2 ", av, ")") } else { (if al_eq(op, sym("x64-in32")) { concat("(IoOp.x64In 4 ", av, ")") } else { concat("(IoOp.x64Rdmsr ", av, ")") }) }) });
        vec![ops, al_at(ra, 1), al_at(ra, 2)]
    } }) });
    let e1 = al_at(r_op, 1);
    let st1 = al_at(r_op, 2);
    let io_cur = (al_at(e1, 4)).get("io");
    let rv = xal_as_fresh_var("isa", e1);
    let nio = xal_as_fresh_var("io", tail(rv));
    let e2 = xal_as_set_live(tail(nio), "io", head(nio));
    let rhs = concat("sIsaWord oracle ", al_at(r_op, 0), " ", io_cur);
    let step = vec![sym("let-tuple"), vec![head(rv), head(nio)], rhs];
    vec![head(rv), e2, cons(step, st1)]
}

/// Emits RAM/struct/MMIO/atomic load or RMW expressions, threading MutState left-to-right.
// local
fn xal_as_emit_mem_expr(x: Vec<Val>, op: Symbol, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> Vec<Val> {
    if al_eq(op, sym("len")) {
        vec![concat(xal_as_slice_cur_var(symbol_to_string(nth(1, x)), ectx, est), ".len"), est, steps]
    } else if (al_eq(op, sym("at")) ||
        al_eq(op, sym("at-unchecked")) ||
        al_eq(op, sym("load-u16")) ||
        al_eq(op, sym("load-u32")) ||
        al_eq(op, sym("load-u64"))) {
        let w = (if (al_eq(op, sym("at")) || al_eq(op, sym("at-unchecked"))) { 1 } else { (if al_eq(op, sym("load-u16")) { 2 } else { (if al_eq(op, sym("load-u32")) { 4 } else { 8 }) }) });
        let snm = symbol_to_string(nth(1, x));
        let ri = xal_as_emit_expr(nth(2, x), ectx, est, steps);
        let e1 = al_at(ri, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let rv = xal_as_fresh_var("ld", e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let step = vec![
            sym("opt-val"),
            head(rv),
            concat("Slice.load ", w.to_string(), " ", svar, " ", al_at(ri, 0)),
            ms
        ];
        vec![head(rv), tail(rv), cons(step, al_at(ri, 2))]
    } else if al_eq(op, sym("field-get")) {
        let srec = (al_at(ectx, 1)).get(symbol_to_string(nth(1, x)));
        let frec = (al_at(srec, 5)).get(symbol_to_string(nth(2, x)));
        let snm = symbol_to_string(nth(3, x));
        let ri = xal_as_emit_expr(nth(4, x), ectx, est, steps);
        let e1 = al_at(ri, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let rv = xal_as_fresh_var("fld", e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let expr = concat("Slice.fieldLoad ", (al_at(frec, 1)).to_string(), " ", (al_at(frec, 2)).to_string(), " ", svar, " ", al_at(ri, 0));
        let step = vec![sym("opt-val"), head(rv), expr, ms];
        vec![head(rv), tail(rv), cons(step, al_at(ri, 2))]
    } else if (al_eq(op, sym("mmio-load-u8")) ||
        al_eq(op, sym("mmio-load-u16")) ||
        al_eq(op, sym("mmio-load-u32")) ||
        al_eq(op, sym("mmio-load-u64"))) {
        let w = (if al_eq(op, sym("mmio-load-u8")) { 1 } else { (if al_eq(op, sym("mmio-load-u16")) { 2 } else { (if al_eq(op, sym("mmio-load-u32")) { 4 } else { 8 }) }) });
        let snm = symbol_to_string(nth(1, x));
        let ri = xal_as_emit_expr(nth(2, x), ectx, est, steps);
        let e1 = al_at(ri, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let rv = xal_as_fresh_var("mv", e1);
        if (al_at(ectx, 3) == "trace") {
            let nio = xal_as_fresh_var("io", tail(rv));
            let io_cur = (al_at(e1, 4)).get("io");
            let expr = concat("Slice.mmioLoad ", w.to_string(), " oracle ", svar, " ", al_at(ri, 0), " ", io_cur);
            let e2 = xal_as_set_live(tail(nio), "io", head(nio));
            let step = vec![sym("opt-pair"), head(rv), head(nio), expr, ms];
            vec![head(rv), e2, cons(step, al_at(ri, 2))]
        } else {
            let step = vec![
                sym("opt-val"),
                head(rv),
                concat("Slice.mmioLoadRam ", w.to_string(), " ", svar, " ", al_at(ri, 0)),
                ms
            ];
            vec![head(rv), tail(rv), cons(step, al_at(ri, 2))]
        }
    } else if al_eq(op, sym("atomic-load-acq-u64")) {
        let snm = symbol_to_string(nth(1, x));
        let ri = xal_as_emit_expr(nth(2, x), ectx, est, steps);
        let e1 = al_at(ri, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let rv = xal_as_fresh_var("al", e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let step = vec![sym("opt-val"), head(rv), concat("Slice.atomicLoadAcq ", svar, " ", al_at(ri, 0)), ms];
        vec![head(rv), tail(rv), cons(step, al_at(ri, 2))]
    } else if al_eq(op, sym("atomic-xadd-u64!")) {
        let snm = symbol_to_string(nth(1, x));
        let ri = xal_as_emit_expr(nth(2, x), ectx, est, steps);
        let rd = xal_as_emit_expr(nth(3, x), ectx, al_at(ri, 1), al_at(ri, 2));
        let e1 = al_at(rd, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let rv = xal_as_fresh_var("ax", e1);
        let ns = xal_as_fresh_var(xal_as_var_base(snm), tail(rv));
        let e2 = xal_as_set_live(tail(ns), snm, head(ns));
        let step = vec![
            sym("opt-pair"),
            head(rv),
            head(ns),
            concat("Slice.atomicXadd ", svar, " ", al_at(ri, 0), " ", al_at(rd, 0)),
            ms
        ];
        vec![head(rv), e2, cons(step, al_at(rd, 2))]
    } else {
        let snm = symbol_to_string(nth(1, x));
        let ri = xal_as_emit_expr(nth(2, x), ectx, est, steps);
        let re = xal_as_emit_expr(nth(3, x), ectx, al_at(ri, 1), al_at(ri, 2));
        let rd = xal_as_emit_expr(nth(4, x), ectx, al_at(re, 1), al_at(re, 2));
        let e1 = al_at(rd, 1);
        let svar = xal_as_slice_cur_var(snm, ectx, e1);
        let ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4));
        let rv = xal_as_fresh_var("ac", e1);
        let ns = xal_as_fresh_var(xal_as_var_base(snm), tail(rv));
        let e2 = xal_as_set_live(tail(ns), snm, head(ns));
        let expr = concat("Slice.atomicCas ", svar, " ", al_at(ri, 0), " ", al_at(re, 0), " ", al_at(rd, 0));
        let step = vec![sym("opt-pair"), head(rv), head(ns), expr, ms];
        vec![head(rv), e2, cons(step, al_at(rd, 2))]
    }
}

/// Emits any Typed Alien-S expression left-to-right, returning `(vec val-str est' steps-rev)`.
pub fn xal_as_emit_expr(x: Val, ectx: Vec<Val>, est: Vec<Val>, steps: Vec<Vec<Val>>) -> Vec<Val> {
    if numberp(x) {
        vec![xal_as_emit_lit(x), est, steps]
    } else if symbolp(x) {
        let lid = (al_at(est, 2)).get(symbol_to_string(x));
        vec![(al_at(est, 3)).get(lid), est, steps]
    } else {
        let op = head(x);
        if (al_eq(op, sym("and")) || al_eq(op, sym("or"))) {
            if al_truthy(&(xal_as_expr_pure_p(x))) {
                vec![xal_as_emit_pure_logic(op, tail(x), ectx, est), est, steps]
            } else {
                let sr = xal_as_emit_logic_sres(op, tail(x), ectx, est);
                let rv = xal_as_fresh_var("b", tail(sr));
                let fs = xal_as_fresh_slots(al_at(ectx, 5), al_at(tail(rv), 4), tail(rv), None);
                let e2 = xal_as_replace_live(al_at(fs, 2), al_at(fs, 1));
                let step = vec![sym("sres-sub"), head(rv), al_at(fs, 0), concat("(", head(sr), ")")];
                vec![head(rv), e2, cons(step, steps)]
            }
        } else if al_eq(op, sym("not")) {
            let r = xal_as_emit_expr(nth(1, x), ectx, est, steps);
            vec![concat("(!(", al_at(r, 0), "))"), al_at(r, 1), al_at(r, 2)]
        } else if al_eq(op, sym("if")) {
            if al_truthy(&(xal_as_expr_pure_p(x))) {
                let rc = xal_as_emit_expr(nth(1, x), ectx, est, None);
                let ra = xal_as_emit_expr(nth(2, x), ectx, est, None);
                let rb = xal_as_emit_expr(nth(3, x), ectx, est, None);
                vec![concat("(if ", al_at(rc, 0), " then ", al_at(ra, 0), " else ", al_at(rb, 0), ")"), est, steps]
            } else {
                let sr = xal_as_emit_if_expr_sres(nth(1, x), nth(2, x), nth(3, x), ectx, est);
                let rv = xal_as_fresh_var("iv", tail(sr));
                let fs = xal_as_fresh_slots(al_at(ectx, 5), al_at(tail(rv), 4), tail(rv), None);
                let e2 = xal_as_replace_live(al_at(fs, 2), al_at(fs, 1));
                let step = vec![sym("sres-sub"), head(rv), al_at(fs, 0), concat("(", head(sr), ")")];
                vec![head(rv), e2, cons(step, steps)]
            }
        } else if (al_eq(op, sym("+")) ||
            al_eq(op, sym("-")) ||
            al_eq(op, sym("*")) ||
            al_eq(op, sym("umulh")) ||
            al_eq(op, sym("mulh")) ||
            al_eq(op, sym("bit-and")) ||
            al_eq(op, sym("bit-or")) ||
            al_eq(op, sym("bit-xor")) ||
            al_eq(op, sym("shl")) ||
            al_eq(op, sym("shr")) ||
            al_eq(op, sym("sar")) ||
            al_eq(op, sym("=")) ||
            al_eq(op, sym("!=")) ||
            al_eq(op, sym("<")) ||
            al_eq(op, sym("<=")) ||
            al_eq(op, sym(">")) ||
            al_eq(op, sym(">=")) ||
            al_eq(op, sym("u<")) ||
            al_eq(op, sym("u<=")) ||
            al_eq(op, sym("u>")) ||
            al_eq(op, sym("u>="))) {
            let r1 = xal_as_emit_expr(nth(1, x), ectx, est, steps);
            let r2 = xal_as_emit_expr(nth(2, x), ectx, al_at(r1, 1), al_at(r1, 2));
            vec![xal_as_fmt_binop(op, al_at(r1, 0), al_at(r2, 0)), al_at(r2, 1), al_at(r2, 2)]
        } else if (al_eq(op, sym("ctz")) ||
            al_eq(op, sym("clz")) ||
            al_eq(op, sym("popcnt")) ||
            al_eq(op, sym("popcnt-swar")) ||
            al_eq(op, sym("bswap64")) ||
            al_eq(op, sym("neg")) ||
            al_eq(op, sym("bit-not"))) {
            let r1 = xal_as_emit_expr(nth(1, x), ectx, est, steps);
            vec![xal_as_fmt_unop(op, al_at(r1, 0)), al_at(r1, 1), al_at(r1, 2)]
        } else if al_eq(op, sym("sizeof")) {
            vec![xal_as_emit_lit(al_at((al_at(ectx, 1)).get(symbol_to_string(nth(1, x))), 1)), est, steps]
        } else if al_eq(op, sym("offsetof")) {
            let srec = (al_at(ectx, 1)).get(symbol_to_string(nth(1, x)));
            let frec = (al_at(srec, 5)).get(symbol_to_string(nth(2, x)));
            vec![xal_as_emit_lit(al_at(frec, 1)), est, steps]
        } else if al_eq(op, sym("call-leaf")) {
            xal_as_emit_call_leaf(x, ectx, est, steps)
        } else if (!xal_as_isa_info(op).is_none()) {
            xal_as_emit_isa_expr(x, op, ectx, est, steps)
        } else {
            xal_as_emit_mem_expr(x, op, ectx, est, steps)
        }
    }
}

