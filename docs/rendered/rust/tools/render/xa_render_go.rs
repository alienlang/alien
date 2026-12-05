// [Alien pure view (rust) | 150 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Builtin dispatch `cond` shared by the Go, Erlang and C++20 shards: a row `(helper arity name...)` becomes
/// `((and <hn names> <n arity>) (call-fn pre suf call-args...))`, any other clause passes through unchanged.
// macro
pub fn xar_cge_m_cond(hn: Val, n: Val, call: Val, clauses: Val) -> Val {
    let row_p = (|c| {
        (stringp(head(c)) || (pairp(head(c)) && stringp(head(head(c)))))
    });
    let eqs = (|self_, ns, acc| {
        if ns.is_none() {
            reverse(acc)
        } else {
            self_(self_, tail(ns), cons(vec![sym("equal"), hn, head(ns)], acc))
        }
    });
    let expand = (|c| {
        if (!al_truthy(&(row_p(c)))) {
            c
        } else {
            let h = head(c);
            let k = head(tail(c));
            let ts = eqs(eqs, tail(tail(c)), None);
            let nt = (if tail(ts).is_none() { head(ts) } else { cons(sym("or"), ts) });
            let ar = (if numberp(k) { vec![sym("fx="), n, k] } else { vec![sym("fx>="), n, head(tail(k))] });
            let pre = (if stringp(h) { concat(h, "(") } else { head(h) });
            let suf = (if stringp(h) { ")" } else { head(tail(h)) });
            vec![vec![sym("and"), nt, ar], cons(head(call), cons(pre, cons(suf, tail(call))))]
        }
    });
    let walk = (|self_, cs, acc| {
        if cs.is_none() {
            reverse(acc)
        } else {
            self_(self_, tail(cs), cons(expand(head(cs)), acc))
        }
    });
    cons(sym("cond"), walk(walk, clauses, None))
}

/// Define each wrapped form twice, once per Go and C++20 backend: `xar-L-` symbols become `xar-go-` / `xar-cpp-`
/// and `(xar-L-pick go-form cpp-form)` keeps only the backend's own form, so identical helpers live once.
// macro
pub fn xar_cge_m_twin(forms: Val) -> Val {
    let walk = (|self_, x, lang, idx| {
        if (symbolp(x) && (!x.is_none())) {
            let s = x.to_string();
            if ((s.len() > 6) && al_truthy(&(string_eq_at(string_downcase(s), 0, "xar-l-")))) {
                string_to_symbol(concat("xar-", lang, "-", (&s[6..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            } else {
                x
            }
        } else if pairp(x) {
            if al_eq(head(x), sym("xar-l-pick")) {
                self_(self_, (if (idx == 0) { head(tail(x)) } else { head(tail(tail(x))) }), lang, idx)
            } else {
                cons(self_(self_, head(x), lang, idx), self_(self_, tail(x), lang, idx))
            }
        } else {
            x
        }
    });
    let each = (|self_, fs, acc| {
        if fs.is_none() {
            reverse(acc)
        } else {
            self_(self_, tail(fs), cons(walk(walk, head(fs), "cpp", 1), cons(walk(walk, head(fs), "go", 0), acc)))
        }
    });
    cons(sym("progn"), each(each, forms, None))
}

/// Selective prelude builder shared by the Go, Erlang and C++20 shards: each `(keys snippet...)` entry emits its
/// concatenated snippet only when the `used` set has one of `keys` (a string or a list of strings).
// macro
pub fn xar_cge_m_prelude(used: Val, entries: Val) -> Val {
    let has_any = (|self_, ks, acc| {
        if ks.is_none() {
            reverse(acc)
        } else {
            self_(self_, tail(ks), cons(vec![sym("has"), used, head(ks)], acc))
        }
    });
    let entry = (|e| {
        let ks = (if stringp(head(e)) { vec![head(e)] } else { head(e) });
        let ts = has_any(has_any, ks, None);
        let test = (if tail(ts).is_none() { head(ts) } else { cons(sym("or"), ts) });
        let body = (if tail(tail(e)).is_none() { head(tail(e)) } else { cons(sym("cat"), tail(e)) });
        vec![sym("if"), test, body, ""]
    });
    let walk = (|self_, es, acc| {
        if es.is_none() {
            reverse(acc)
        } else {
            self_(self_, tail(es), cons(entry(head(es)), acc))
        }
    });
    cons(sym("cat"), walk(walk, entries, None))
}

/// Flush the pending unescaped run `s[seg..i)` onto the reversed escape-loop accumulator (shared by Go, Erlang and C++20).
// local
fn xar_cge_flush(s: Val, seg: Val, i: Val, acc: Val) -> Val {
    if (i > seg) {
        cons((&s[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
    } else {
        acc
    }
}

/// Build tab indentation strings in 4-tab chunks for Go nesting depths beyond the fast-path cache.
pub fn xar_go_tabs_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        bytes_concat(acc)
    } else if (n >= 4) {
        xar_go_tabs_loop(al_wrap((n - 4)), cons("\t\t\t\t", acc))
    } else {
        xar_go_tabs_loop(al_wrap((n - 1)), cons("\t", acc))
    }
}

/// Return gofmt-style tab indentation for a Go nesting level, fast-pathing depths 0..6.
pub fn xar_go_indent(lvl: Val) -> Val {
    match lvl {
        0 => {
            ""
        }
        1 => {
            "\t"
        }
        2 => {
            "\t\t"
        }
        3 => {
            "\t\t\t"
        }
        4 => {
            "\t\t\t\t"
        }
        5 => {
            "\t\t\t\t\t"
        }
        6 => {
            "\t\t\t\t\t\t"
        }
        _ => {
            xar_go_tabs_loop(lvl, None)
        }
    }
}

/// Format a byte as a two-digit Go `\xNN` escape for ASCII control bytes or invalid UTF-8 sequences.
pub fn xar_go_hex_byte(cc: Val) -> Val {
    concat("\\x", xar_hex_nibble(((cc >> 4) & 15)), xar_hex_nibble((cc & 15)))
}

/// Go double-quoted string literal: valid UTF-8 passes verbatim, ASCII ctrl/quote/backslash
/// and any non-UTF-8 raw byte are escaped as \n/\r/\t/\"/\\/\xNN (100% lossless in Go).
pub fn xar_go_escape_str_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(cons("\"", reverse(cons("\"", xar_cge_flush(s, seg, i, acc)))))
    } else {
        let cc = al_at(s, i);
        if (cc < 128) {
            if ((cc == 34) || (cc == 92) || (cc < 32) || (cc == 127)) {
                xar_go_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_go_esc_ascii(cc), xar_cge_flush(s, seg, i, acc)))
            } else {
                xar_go_escape_str_loop(s, al_wrap((i + 1)), n, seg, acc)
            }
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_go_escape_str_loop(s, al_wrap((i + k)), n, seg, acc)
            } else {
                xar_go_escape_str_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons(xar_go_hex_byte(cc), xar_cge_flush(s, seg, i, acc)))
            }
        }
    }
}

/// Wrap a byte string in a lossless Go double-quoted literal, preserving valid UTF-8 and escaping raw bytes.
pub fn xar_go_escape_str(s: Val) -> Val {
    xar_go_escape_str_loop(s, 0, s.len(), 0, None)
}

/// Ensure final Go source has zero raw NUL bytes and zero invalid UTF-8 bytes anywhere
/// (including comments/docblocks/annotations).
pub fn xar_go_fix_utf8_loop(s: Val, i: Val, n: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(
            reverse(
                if (n > seg) {
                    cons((&s[seg..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                }
            )
        )
    } else {
        let cc = al_at(s, i);
        if (cc == 0) {
            xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", xar_cge_flush(s, seg, i, acc)))
        } else if (cc < 128) {
            xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, seg, acc)
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_go_fix_utf8_loop(s, al_wrap((i + k)), n, seg, acc)
            } else {
                xar_go_fix_utf8_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), cons("?", xar_cge_flush(s, seg, i, acc)))
            }
        }
    }
}

/// Replace NUL and invalid UTF-8 bytes in rendered Go output with `?` so `gofmt` accepts comments and annotations.
pub fn xar_go_fix_utf8(s: Val) -> Val {
    xar_go_fix_utf8_loop(s, 0, s.len(), 0, None)
}

/// Return the set of Go reserved keywords that mangled identifiers must avoid colliding with.
pub fn xar_go_kw_map() -> HashMap<Val, Val> {
    xar_list_to_set(
        vec![
            "break",
            "case",
            "chan",
            "const",
            "continue",
            "default",
            "defer",
            "else",
            "fallthrough",
            "for",
            "func",
            "go",
            "goto",
            "if",
            "import",
            "interface",
            "map",
            "package",
            "range",
            "return",
            "select",
            "struct",
            "switch",
            "type",
            "var"
        ]
    )
}

/// List all `al*` runtime helper functions that the selective Go prelude can emit on demand.
pub fn xar_go_helper_names() -> XarStrlist {
    vec![
        "alSym",
        "alTruthy",
        "alAnd",
        "alOr",
        "alEq",
        "alEqual",
        "alDiv",
        "alMod",
        "alWrap",
        "alShl",
        "alShr",
        "alAt",
        "alVecRef",
        "alVecGetOr",
        "alVecFromList",
        "alVecSum",
        "alLen",
        "alSub",
        "alInt",
        "alStr",
        "alCat",
        "alCons",
        "alHead",
        "alListHeadOr",
        "alTail",
        "alIsPair",
        "alIsVec",
        "alList",
        "alGet",
        "alMapGetOr",
        "alPut",
        "alHas",
        "alDel",
        "alApply",
        "alAssert",
        "alBigInt",
        "alNaN",
        "alInf",
        "alCatchReturn",
        "alReturnVal",
        "alFuture",
        "alForce",
        "alRecv",
        "alRecvTimeout",
        "alQuasiquote",
        "alUnquote",
        "alUnquoteSplice",
        "alValues"
    ]
}

/// Return Go predeclared types, constants, builtins, and renderer helpers that user definitions must not shadow.
pub fn xar_go_internal_names() -> XarStrset {
    xar_list_to_set(
        xar_append_fast(
            vec![
                "AlSym",
                "AlPid",
                "AlPair",
                "any",
                "bool",
                "byte",
                "comparable",
                "complex64",
                "complex128",
                "error",
                "float32",
                "float64",
                "int",
                "int8",
                "int16",
                "int32",
                "int64",
                "rune",
                "string",
                "uint",
                "uint8",
                "uint16",
                "uint32",
                "uint64",
                "uintptr",
                "true",
                "false",
                "iota",
                "nil",
                "append",
                "cap",
                "clear",
                "close",
                "complex",
                "copy",
                "delete",
                "imag",
                "len",
                "make",
                "max",
                "min",
                "new",
                "panic",
                "print",
                "println",
                "real",
                "recover"
            ],
            xar_go_helper_names()
        )
    )
}

/// Map Lisp punctuation (`?`, `!`, `+`, `/`, etc.) to readable camelCase tokens for Go identifiers.
pub fn xar_go_san_special(cc: Val) -> Val {
    match cc {
        63 => {
            "P"
        }
        33 => {
            "Bang"
        }
        35 => {
            "Hash"
        }
        43 => {
            "Plus"
        }
        42 => {
            "Star"
        }
        47 => {
            "Div"
        }
        60 => {
            "Lt"
        }
        62 => {
            "Gt"
        }
        61 => {
            "Eq"
        }
        46 => {
            "Dot"
        }
        58 => {
            "_"
        }
        _ => {
            "_"
        }
    }
}

/// Convert raw Alien symbol bytes into lowerCamelCase Go identifier chunks, translating `->` to `to`/`To`.
pub fn xar_go_san_loop(s: Val, i: Val, n: Val, cap_next: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            let tok = (if acc.is_none() { "to" } else { "To" });
            xar_go_san_loop(s, al_wrap((i + 2)), n, true, cons(tok, acc))
        } else if (cc == 45) {
            xar_go_san_loop(s, al_wrap((i + 1)), n, (!acc.is_none()), (if acc.is_none() { cons("_", acc) } else { acc }))
        } else if al_truthy(&(xar_is_alnum_or_under(cc))) {
            let ch = if (al_truthy(&(cap_next)) && (cc >= 97) && (cc <= 122)) {
                xar_cap_cc(cc)
            } else {
                bytes_byte(cc)
            };
            xar_go_san_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        } else {
            xar_go_san_loop(s, al_wrap((i + 1)), n, None, cons(xar_go_san_special(cc), acc))
        }
    }
}

/// Ensure a Go identifier is non-empty, not underscore-only, does not start with a digit, and appends `_` on keyword collisions.
pub fn xar_go_fix_head(s: Val, kw: Val) -> Val {
    let s1 = (if ((s.len() == 0) || al_truthy(&(xar_go_all_under_p(s, 0, s.len())))) { "v_" } else { s });
    let c0 = al_at(s1, 0);
    let s2 = (if ((c0 >= 48) && (c0 <= 57)) { concat("_", s1) } else { s1 });
    if kw.contains_key(s2) {
        concat(s2, "_")
    } else {
        s2
    }
}

/// Compute the base lowerCamelCase Go identifier for a raw symbol, preserving qualified `mod/member` paths when valid.
pub fn xar_go_sanitize_ident_base(raw: Val, kw: Val) -> Val {
    if (raw == "_") {
        "_"
    } else {
        let n = raw.len();
        let sl = if ((raw == "/") || (raw == "fx/") || (raw == "f64/") || (bytes_find_byte(raw, 0, 47) < 0)) {
            -1
        } else {
            xar_last_slash_loop(raw, 0, n, -1)
        };
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < n) &&
            al_truthy(&(xar_qual_prefix_ok(
                raw,
                (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                kw
            )))) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            concat(xar_go_fmt_mod_path(pfx, kw), ".", xar_go_sanitize_ident(mem, kw))
        } else {
            xar_go_fix_head(xar_go_san_loop(raw, 0, n, None, None), kw)
        }
    }
}

/// Uppercase an ASCII leading lowercase letter so Go struct fields are exported.
pub fn xar_go_ucfirst(s: Val) -> Val {
    if (s.len() == 0) {
        "_"
    } else {
        let c0 = al_at(s, 0);
        if ((c0 >= 97) && (c0 <= 122)) {
            concat(bytes_byte(al_wrap((c0 - 32))), (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            s
        }
    }
}

/// Format an Alien struct or ADT variant field name as an exported PascalCase Go field identifier.
pub fn xar_go_field_name(raw: Val, kw: Val) -> Val {
    let base = xar_go_sanitize_ident(raw, kw);
    if (base == "_") {
        "_"
    } else {
        xar_go_fix_head(xar_go_ucfirst(base), kw)
    }
}

/// Collect user-defined function and macro names across top-level and module forms to guard Go predeclared/helper names.
pub fn xar_go_user_defs_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_go_user_defs_loop(rest, acc)
        } else if ((al_eq(head(f), sym("def")) ||
                al_eq(head(f), sym("defun")) ||
                al_eq(head(f), sym("def-")) ||
                al_eq(head(f), sym("defun-local"))) &&
            pairp(tail(f)) &&
            al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_go_user_defs_loop(rest, map_put(acc, fraw, true))
        } else if (al_eq(head(f), sym("defmacro")) && pairp(tail(f)) && symbolp(head(tail(f)))) {
            xar_go_user_defs_loop(rest, map_put(acc, head(tail(f)).to_string(), true))
        } else if (al_eq(head(f), sym("module")) && pairp(tail(f))) {
            xar_go_user_defs_loop(xar_append_fast(tail(tail(f)), rest), acc)
        } else {
            xar_go_user_defs_loop(rest, acc)
        }
    }
}

/// Build the per-program Go keyword, `scache`, and injective mangling map preventing symbol, builtin, and helper collisions.
pub fn xar_go_build_mangle(forms: Val, stbl: Val) -> Val {
    let kw00 = map_put(xar_go_kw_map(), "qm-on", true);
    let kw0 = xar_top_slash_marks(stbl, xar_merge_map(kw00, xar_qual_mods_loop(forms, HashMap::new())));
    let names = xar_collect_syms(forms, None, HashMap::new(), None);
    let udefs = xar_go_user_defs_loop(forms, HashMap::new());
    let inames = xar_go_internal_names();
    let res0 = map_put(xar_list_to_set(xar_go_helper_names()), "_", true);
    let taken0 = xar_mark_internal(map_keys(inames), res0);
    let kw1 = xar_mangle_marks_pfx(map_keys(inames), "int: ", kw0);
    let (bases, bmap) = xar_go_mangle_bases_and_map(names, kw0, HashMap::new(), HashMap::new());
    let (taken, ov, scache) = xar_go_mangle_assign2(names, kw0, bases, bmap, taken0, HashMap::new(), HashMap::new(), udefs);
    map_put(xar_mangle_marks(map_keys(taken), xar_merge_map(kw1, ov)), sym("scache"), scache)
}

/// Detect when a file consists of a single top-level `(module ...)` form so its name can drive the Go `package` clause.
pub fn xar_go_detect_sole_mod(forms: Val) -> Val {
    if (pairp(forms) &&
        tail(forms).is_none() &&
        pairp(head(forms)) &&
        symbolp(head(head(forms))) &&
        (head(head(forms)).to_string() == "module") &&
        pairp(tail(head(forms))) &&
        symbolp(head(tail(head(forms))))) {
        string_downcase(head(tail(head(forms))).to_string())
    } else {
        None
    }
}

/// Return the final segment of a dot-split module name list.
pub fn xar_go_last_dot_seg(segs: Val) -> Val {
    if tail(segs).is_none() {
        head(segs)
    } else {
        xar_go_last_dot_seg(tail(segs))
    }
}

/// Filter a module segment down to lowercase ASCII letters, digits, and underscores for a valid Go package name.
pub fn xar_go_pkg_clean_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc >= 97) && (cc <= 122)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        } else if ((cc >= 65) && (cc <= 90)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(al_wrap((cc + 32))), acc))
        } else if ((cc >= 48) && (cc <= 57)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        } else if ((cc == 95) || (cc == 45)) {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, cons("_", acc))
        } else {
            xar_go_pkg_clean_loop(s, al_wrap((i + 1)), n, acc)
        }
    }
}

/// Derive a valid Go `package` identifier from a sole top-level module, defaulting to `alien` when absent or invalid.
pub fn xar_go_pkg_name(sole_mod: Val, kw: Val) -> Val {
    if sole_mod.is_none() {
        "alien"
    } else {
        let segs = xar_split_dot_loop(sole_mod, 0, sole_mod.len(), 0, None);
        let last = xar_go_last_dot_seg(segs);
        let clean = xar_go_pkg_clean_loop(last, 0, last.len(), None);
        if ((clean.len() == 0) ||
            (clean == "_") ||
            ((al_at(clean, 0) >= 48) && (al_at(clean, 0) <= 57)) ||
            kw.contains_key(clean)) {
            "alien"
        } else {
            clean
        }
    }
}

/// Check whether a module name is the file's sole top-level module so its declarations omit redundant prefixes.
pub fn xar_go_sole_mod_p(mlow: Val, stbl: Val) -> Val {
    ((!mlow.is_none()) && ((!stbl.is_none()) && (mlow == stbl.get("__go_sole_mod"))))
}

/// Join sanitized dot-separated module segments with `_` for flattened multi-module Go function prefixes.
pub fn xar_go_mod_flat_segs(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        string_join(reverse(acc), "_")
    } else {
        xar_go_mod_flat_segs(tail(segs), kw, cons(xar_go_sanitize_ident(head(segs), kw), acc))
    }
}

/// Compute the flattened lowercase module prefix placed before `__` for Go functions outside a sole module.
pub fn xar_go_mod_flat_pfx(mlow: Val, kw: Val) -> Val {
    xar_go_mod_flat_segs(xar_split_dot_loop(mlow, 0, mlow.len(), 0, None), kw, None)
}

/// Concatenate PascalCase segments of a module path for flattened Go type prefixes.
pub fn xar_go_mod_pascal_segs(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_go_mod_pascal_segs(tail(segs), kw, cons(xar_go_pascal_ident(head(segs), kw), acc))
    }
}

/// Compute the flattened PascalCase module prefix placed before `__` for Go structs and ADTs outside a sole module.
pub fn xar_go_mod_pascal_pfx(mlow: Val, kw: Val) -> Val {
    xar_go_mod_pascal_segs(xar_split_dot_loop(mlow, 0, mlow.len(), 0, None), kw, None)
}

/// Resolve a type or ADT variant name to its Go PascalCase identifier, applying module prefixes and scanned source casing.
pub fn xar_go_lookup_pascal(raw: Val, env: Val, stbl: Val, kw: Val) -> Val {
    let (tmod, mem) = xar_resolve_mod_sym(raw, true, env, stbl);
    if (!tmod.is_none()) {
        let qlow = concat(tmod, "/", string_downcase(mem));
        let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", qlow)) });
        let mbase = (if hit.is_none() { xar_pascal_loop(mem, 0, mem.len(), true, None) } else { hit });
        if al_truthy(&(xar_go_sole_mod_p(tmod, stbl))) {
            xar_go_fix_head(mbase, kw)
        } else {
            xar_go_fix_head(concat(xar_go_mod_pascal_pfx(tmod, kw), "__", mbase), kw)
        }
    } else {
        let n = raw.len();
        let sl = if ((raw == "/") || (raw == "fx/") || (raw == "f64/")) {
            -1
        } else {
            xar_last_slash_loop(raw, 0, n, -1)
        };
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < n) &&
            al_truthy(&(xar_qual_prefix_ok(
                raw,
                (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                kw
            ))) &&
            (!(al_truthy(&(xar_top_type_p(raw, stbl)))))) {
            let pfx = (&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem_2 = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let low = string_downcase(raw);
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
            let mbase = (if hit.is_none() { xar_pascal_loop(mem_2, 0, mem_2.len(), true, None) } else { hit });
            concat(xar_go_fmt_mod_path(pfx, kw), ".", xar_go_fix_head(mbase, kw))
        } else {
            let low = string_downcase(raw);
            let hit = (if stbl.is_none() { None } else { stbl.get(concat("__pascal_", low)) });
            let base = (if hit.is_none() { xar_pascal_loop(raw, 0, raw.len(), true, None) } else { hit });
            xar_go_fix_head(base, kw)
        }
    }
}

/// Resolve a symbol reference in Go by checking local bindings, module-qualified targets, and injective mangling in order.
pub fn xar_go_env_lookup(raw: Val, env: Val, stbl: Val) -> Val {
    let hit = xar_env_rmap(env).get(raw);
    if al_truthy(&(hit)) {
        hit
    } else {
        let kw = xar_env_kw(env);
        let (tmod, mem) = xar_resolve_mod_sym(raw, None, env, stbl);
        if (!tmod.is_none()) {
            if al_truthy(&(xar_go_sole_mod_p(tmod, stbl))) {
                xar_go_sanitize_ident(mem, kw)
            } else {
                xar_go_fix_head(concat(xar_go_mod_flat_pfx(tmod, kw), "__", xar_go_sanitize_ident(mem, kw)), kw)
            }
        } else {
            xar_go_sanitize_ident(raw, kw)
        }
    }
}

/// Record flattened Go function names inside a `(module ...)` body as used identifiers so locals never shadow them.
pub fn xar_go_collect_mod_flat_defs(forms: Val, kw: Val, mlow: Val, stbl: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xar_proper_list_len(f) >= 3) &&
            (((al_eq(head(f), sym("defun")) ||
                        al_eq(head(f), sym("defun-local")) ||
                        al_eq(head(f), sym("def")) ||
                        al_eq(head(f), sym("def-"))) &&
                    al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base_fn = xar_go_sanitize_ident(fraw, kw);
            let flat_fn = if al_truthy(&(xar_go_sole_mod_p(mlow, stbl))) {
                base_fn
            } else {
                xar_go_fix_head(concat(xar_go_mod_flat_pfx(mlow, kw), "__", base_fn), kw)
            };
            xar_go_collect_mod_flat_defs(rem, kw, mlow, stbl, map_put(used, flat_fn, true))
        } else {
            xar_go_collect_mod_flat_defs(rem, kw, mlow, stbl, used)
        }
    }
}

/// Pre-register top-level and nested module function names in the Go used-identifier set before rendering bodies.
pub fn xar_go_collect_top_defs(forms: Val, kw: Val, curmod: Val, stbl: Val, used: Val) -> Val {
    if forms.is_none() {
        used
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_go_collect_top_defs(rem, kw, curmod, stbl, used)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((flen >= 3) &&
                ((((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) &&
                        al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                    ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let base_fn = xar_go_sanitize_ident(fraw, kw);
                let u1 = map_put(used, base_fn, true);
                let u2 = if ((!curmod.is_none()) && (!(al_truthy(&(xar_go_sole_mod_p(curmod, stbl)))))) {
                    map_put(u1, xar_go_fix_head(concat(xar_go_mod_flat_pfx(curmod, kw), "__", base_fn), kw), true)
                } else {
                    u1
                };
                xar_go_collect_top_defs(rem, kw, curmod, stbl, u2)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let u1 = xar_go_collect_mod_flat_defs(tail(tail(f)), kw, mlow, stbl, used);
                xar_go_collect_top_defs(rem, kw, curmod, stbl, u1)
            } else {
                xar_go_collect_top_defs(rem, kw, curmod, stbl, used)
            }
        }
    }
}

/// Populate the Go lexical rename map with top-level function and macro bindings for calls within the current scope.
pub fn xar_go_seed_def_names(forms: Val, rmap: Val, kw: Val, curmod: Val, stbl: Val) -> Val {
    if forms.is_none() {
        rmap
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (xar_proper_list_len(f) >= 3) &&
            (((al_eq(head(f), sym("def")) ||
                        al_eq(head(f), sym("defun")) ||
                        al_eq(head(f), sym("def-")) ||
                        al_eq(head(f), sym("defun-local"))) &&
                    al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                (al_eq(head(f), sym("defmacro")) && symbolp(head(tail(f)))))) {
            let (_fsym, raw, _tps) = xar_split_fn_hdr(head(tail(f)));
            let base = xar_go_sanitize_ident(raw, kw);
            let nm = if ((!curmod.is_none()) && (!(al_truthy(&(xar_go_sole_mod_p(curmod, stbl)))))) {
                xar_go_fix_head(concat(xar_go_mod_flat_pfx(curmod, kw), "__", base), kw)
            } else {
                base
            };
            xar_go_seed_def_names(tail(forms), map_put(rmap, raw, nm), kw, curmod, stbl)
        } else {
            xar_go_seed_def_names(tail(forms), rmap, kw, curmod, stbl)
        }
    }
}

/// Seed a Go scope environment with top-level definition names and used-identifier reservations before rendering.
pub fn xar_go_env_seed_top_defs(forms0: Val, env: Val, stbl: Val) -> Val {
    let forms = xar_expand_impl_forms_in(forms0, env, stbl, None);
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let u1 = xar_go_collect_top_defs(forms, kw, cm, stbl, xar_env_used(env));
    let rm = xar_go_seed_def_names(forms, xar_env_rmap(env), kw, cm, stbl);
    vec![rm, u1, kw, cm, xar_env_aliases(env), xar_env_unqual(env)]
}

/// Translate an Alien gradual type (primitives, slices, maps, pairs, closed unions, typed actor
/// handles, funcs, generic ADTs) into Go type syntax.
pub fn xar_go_render_type_tp(ty0: Val, kw: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    let ty = xar_canon_or_nil_ty(ty0);
    let eff_tp = xar_eff_tpset(tpset, stbl);
    if symbolp(ty) {
        let (isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        let raw_sym = if al_truthy(&(isb)) {
            (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ty.to_string()
        };
        if ((!eff_tp.is_none()) && eff_tp.contains_key(nm)) {
            let hit = eff_tp.get(nm);
            if stringp(hit) {
                hit
            } else {
                xar_go_pascal_ident(nm, kw)
            }
        } else if al_truthy(&(xar_str_eq2(nm, "i64", "fixnum"))) {
            "int64"
        } else if (nm == "int") {
            xar_t11_int_name(stbl, "go")
        } else if al_truthy(&(xar_str_eq2(nm, "num", "number"))) {
            "any"
        } else if al_truthy(&(xar_str_eq2(nm, "f64", "float"))) {
            "float64"
        } else if al_truthy(&(xar_str_eq2(nm, "bool", "boolean"))) {
            "bool"
        } else if ((nm == "str") || (nm == "string") || (nm == "slice")) {
            "string"
        } else if al_truthy(&(xar_str_eq2(nm, "sym", "symbol"))) {
            "AlSym"
        } else if (nm == "f64-vec") {
            "[]float64"
        } else if (nm == "i64-vec") {
            "[]int64"
        } else if (nm == "f32-vec") {
            "[]float32"
        } else if (nm == "i32-vec") {
            "[]int32"
        } else if (nm == "u8-vec") {
            "[]uint8"
        } else if (nm == "pid") {
            "AlPid[any]"
        } else if ((nm == "any") || (nm == "val") || (nm == "t")) {
            "any"
        } else if ((nm == "list") || (nm == "vec") || (nm == "vector") || (nm == "pvec")) {
            "[]any"
        } else if (nm == "map") {
            "map[any]any"
        } else if (nm == "pair") {
            "AlPair"
        } else if (nm == "tuple") {
            "[]any"
        } else if (nm == "future") {
            "any"
        } else {
            xar_go_lookup_pascal(raw_sym, env, stbl, kw)
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = xar_strip_eff_type_args(tail(ty), hn, stbl, xar_env_to_mod_ctx(env));
        if (hn == "?") {
            let inner = (if pairp(args) { xar_go_render_type_tp(head(args), kw, env, stbl, tpset) } else { "any" });
            if ((inner == "any") ||
                ((inner.len() >= 4) &&
                    ((&inner[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "any ")) ||
                ((inner.len() > 0) && (al_at(inner, 0) == 42))) {
                inner
            } else {
                concat("*", inner)
            }
        } else if (hn == "tuple") {
            "[]any"
        } else if (hn == "future") {
            "any"
        } else if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            let elem = (if pairp(args) { xar_go_render_type_tp(head(args), kw, env, stbl, tpset) } else { "any" });
            let vlen = (if (hn == "list") { -1 } else { xar_vec_tail_len(args) });
            if (vlen < 0) {
                concat("[]", elem)
            } else if al_truthy(&(xar_str_contains_p(elem, "/* len="))) {
                concat("[]", xar_len_cmt(vlen), " ", elem)
            } else {
                concat("[]", elem, xar_len_cmt(vlen))
            }
        } else if al_truthy(&(xar_prim_vec_head_p(hn))) {
            let vlen = xar_prim_vec_len(args);
            if (vlen < 0) {
                xar_go_render_type_tp(head(ty), kw, env, stbl, tpset)
            } else {
                concat("[]", xar_go_prim_vec_elem(hn), xar_len_cmt(vlen))
            }
        } else if (hn == "map") {
            let kt = (if pairp(args) { xar_go_render_type_tp(head(args), kw, env, stbl, tpset) } else { "any" });
            let vt = if (pairp(args) && pairp(tail(args))) {
                xar_go_render_type_tp(head(tail(args)), kw, env, stbl, tpset)
            } else {
                "any"
            };
            concat("map[", kt, "]", vt)
        } else if (hn == "pair") {
            let at = (if pairp(args) { xar_go_render_type_tp(head(args), kw, env, stbl, tpset) } else { "any" });
            let bt = if (pairp(args) && pairp(tail(args))) {
                xar_go_render_type_tp(head(tail(args)), kw, env, stbl, tpset)
            } else {
                "any"
            };
            concat("struct{ Head ", at, "; Tail ", bt, " }")
        } else if (hn == "values") {
            if (pairp(args) && tail(args).is_none()) {
                xar_go_render_type_tp(head(args), kw, env, stbl, tpset)
            } else {
                "[]any"
            }
        } else if al_truthy(&(xar_str_eq2(hn, "fn", "function"))) {
            let ps = if (pairp(args) && al_truthy(&(xar_proper_list_p(head(args))))) {
                xar_go_render_type_list(head(args), kw, env, stbl, tpset, None)
            } else {
                None
            };
            let rt = if (pairp(args) && pairp(tail(args))) {
                xar_go_render_ret_type_tp(head(tail(args)), kw, env, stbl, tpset)
            } else {
                "any"
            };
            if (rt.len() == 0) {
                concat("func(", string_join(ps, ", "), ")")
            } else {
                concat("func(", string_join(ps, ", "), ") ", rt)
            }
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_go_render_type_tp(head(args), kw, env, stbl, tpset)
            } else {
                "any"
            }
        } else if (hn == "or") {
            let ts = xar_dedup_strs(
                xar_strip_blk_cmts_list(
                    xar_go_render_type_list(xar_flatten_or_args(args), kw, env, stbl, tpset, None),
                    None
                )
            );
            if ts.is_none() {
                "any"
            } else if tail(ts).is_none() {
                head(ts)
            } else {
                concat("any /* ", string_join(ts, " | "), " */")
            }
        } else if (hn == "pid") {
            if pairp(args) {
                concat("AlPid[", xar_go_render_type_tp(head(args), kw, env, stbl, tpset), "]")
            } else {
                "AlPid[any]"
            }
        } else {
            let cname = xar_go_lookup_pascal(head(ty).to_string(), env, stbl, kw);
            let ts = xar_go_render_type_list(args, kw, env, stbl, eff_tp, None);
            if ts.is_none() {
                cname
            } else {
                concat(cname, "[", string_join(ts, ", "), "]")
            }
        }
    } else {
        "any"
    }
}

/// Format a Go function return type, mapping `(values ...)` annotations to native Go multi-return tuple syntax.
pub fn xar_go_render_ret_type_tp(ty: Val, kw: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    if (pairp(ty) && symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == "values")) {
        let ts = xar_go_render_type_list(tail(ty), kw, env, stbl, tpset, None);
        let n = xar_proper_list_len(ts);
        if (n == 0) {
            "any"
        } else if (n == 1) {
            head(ts)
        } else {
            concat("(", string_join(ts, ", "), ")")
        }
    } else {
        xar_go_render_type_tp(ty, kw, env, stbl, tpset)
    }
}

/// Build a parenthesized Go multi-return tuple type of `any` slots for unannotated multi-value functions.
pub fn xar_go_any_tuple(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        concat("(", string_join(acc, ", "), ")")
    } else {
        xar_go_any_tuple(al_wrap((n - 1)), cons("any", acc))
    }
}

/// Detect tail (values e1 e2 ...) arity for unannotated functions so Go emits multi-return.
pub fn xar_go_expr_values_arity(e: Val) -> Val {
    if (!(pairp(e) && symbolp(head(e)))) {
        0
    } else {
        let hn = head(e).to_string();
        let args = tail(e);
        if (hn == "values") {
            let k = xar_proper_list_len(args);
            if (k >= 2) {
                k
            } else {
                0
            }
        } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
            if (pairp(args) && pairp(tail(args))) {
                xar_go_body_values_arity(tail(args))
            } else {
                0
            }
        } else if ((hn == "mv-let") || (hn == "bind")) {
            if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                xar_go_body_values_arity(tail(tail(args)))
            } else {
                0
            }
        } else if ((hn == "progn") || (hn == "with-arena")) {
            xar_go_body_values_arity(args)
        } else if ((hn == "if") && (xar_proper_list_len(args) >= 2)) {
            let a1 = xar_go_expr_values_arity(head(tail(args)));
            if (a1 >= 2) {
                a1
            } else if pairp(tail(tail(args))) {
                xar_go_expr_values_arity(head(tail(tail(args))))
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// Render an integer literal for Go, wrapping values outside signed 64-bit range in `alBigInt("...")`.
pub fn xar_go_int_lit(q: Val) -> Val {
    if ((q > 9223372036854775807) || (q < -9223372036854775808)) {
        concat("alBigInt(\"", q.to_string(), "\")")
    } else {
        q.to_string()
    }
}

/// Dispatch numeric literals to the Go integer or floating-point literal renderer.
pub fn xar_go_num_lit(x: Val) -> Val {
    if f64p(x) {
        xar_go_f64_lit(x)
    } else {
        xar_go_int_lit(x)
    }
}

/// Render a quoted list as a Go `[]any{...}` slice literal, falling back to `alCons` chains for dotted tails.
pub fn xar_go_render_quote_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xar_fmt_delim("[]any{", "}", reverse(acc), "\t", true, 96)
    } else if (pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit"))))) {
        xar_go_render_quote_list(tail(xs), cons(xar_go_render_quote(head(xs)), acc))
    } else {
        xar_go_fold_cons(acc, xar_go_render_quote(xs))
    }
}

/// Render a quasiquoted list via `alList(...)` or `alCons` chains while threading quasiquote nesting depth.
pub fn xar_go_render_qq_list(xs: Val, env: Val, stbl: Val, depth: Val, acc: Val) -> Val {
    if xs.is_none() {
        concat("alList(", string_join(reverse(acc), ", "), ")")
    } else if pairp(xs) {
        xar_go_render_qq_list(tail(xs), env, stbl, depth, cons(xar_go_render_qq(head(xs), env, stbl, depth), acc))
    } else {
        xar_go_fold_cons(acc, xar_go_render_qq(xs, env, stbl, depth))
    }
}

/// Parenthesize a Go subexpression when needed so unary operators or calls bind safely.
pub fn xar_go_wrap_recv(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        "nil"
    } else {
        let c0 = al_at(s, 0);
        let c1 = al_at(s, -1);
        if ((c0 == 45) ||
            (al_truthy(&(xar_str_contains_p(s, " "))) &&
                (!((c0 == 40) && (c1 == 41))) &&
                (!((c0 == 91) && (c1 == 93))))) {
            concat("(", s, ")")
        } else {
            s
        }
    }
}

/// Render an expression in Go boolean context using native `!`/`&&`/`||` and wrapping non-booleans in `alTruthy(...)`.
pub fn xar_go_render_cond(expr: Val, env: Val, stbl: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if ((!al_truthy(&(local))) && (hn == "not") && (n == 1)) {
        concat("(!", xar_go_wrap_recv(xar_go_render_cond(head(args), env, stbl)), ")")
    } else if ((!al_truthy(&(local))) && al_truthy(&(xar_str_eq2(hn, "and", "or"))) && (n >= 2)) {
        xar_fmt_bin_chain(
            xar_go_render_cond_list(args, env, stbl, None),
            (if (hn == "and") { "&&" } else { "||" }),
            "\t",
            96
        )
    } else {
        let s = xar_go_render_expr(expr, env, stbl);
        if al_truthy(&(xar_static_bool_p(expr, env))) {
            s
        } else {
            concat("alTruthy(", s, ")")
        }
    }
}

/// Render value-producing `and`/`or` in Go, using native `&&`/`||` when statically boolean and lazy `alAnd`/`alOr` thunks otherwise.
pub fn xar_go_render_andor(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if (hn == "and") {
            "true"
        } else {
            "nil"
        }
    } else if (n == 1) {
        xar_go_render_expr(head(args), env, stbl)
    } else if al_truthy(&(xar_all_static_bool_p(args, env))) {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        xar_fmt_bin_chain(vals, (if (hn == "and") { "&&" } else { "||" }), "\t", 96)
    } else {
        let first_s = xar_go_render_expr(head(args), env, stbl);
        let rest_s = xar_go_render_andor(hn, tail(args), env, stbl);
        let fn_ = (if (hn == "and") { "alAnd" } else { "alOr" });
        let inline = concat(fn_, "(", first_s, ", func() any { return ", rest_s, " })");
        if ((inline.len() <= 96) && (string_find(inline, "\n", 0) < 0)) {
            inline
        } else {
            concat(fn_, "(\n\t", xar_indent_cont(first_s, "\t"), ",\n\tfunc() any {\n\t\treturn ", xar_indent_cont(rest_s, "\t\t"), "\n\t},\n)")
        }
    }
}

/// Map Alien arithmetic, bitwise, and comparison primitives to their corresponding Go infix operator tokens.
pub fn xar_go_infix_op(hn: Val) -> Val {
    if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
        "+"
    } else if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
        "-"
    } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
        "*"
    } else if (hn == "f64/") {
        "/"
    } else if (hn == "fxand") {
        "&"
    } else if (hn == "fxor") {
        "|"
    } else if (hn == "fxxor") {
        "^"
    } else if (hn == "fxshl") {
        "<<"
    } else if (hn == "fxshr") {
        ">>"
    } else if ((hn == "<") || (hn == "fx<") || (hn == "f64<")) {
        "<"
    } else if ((hn == "<=") || (hn == "fx<=") || (hn == "f64<=")) {
        "<="
    } else if ((hn == ">") || (hn == "fx>") || (hn == "f64>")) {
        ">"
    } else if ((hn == ">=") || (hn == "fx>=") || (hn == "f64>=")) {
        ">="
    } else if ((hn == "=") || (hn == "fx=") || (hn == "f64=")) {
        "=="
    } else {
        None
    }
}

/// Check whether a Go infix operator is a comparison requiring chained `&&` expansion for 3+ operands.
pub fn xar_go_cmp_op_p(op: Val) -> Val {
    ((op == "<") || ((op == "<=") || ((op == ">") || ((op == ">=") || (op == "==")))))
}

/// Render an Alien infix call in Go, handling 0-ary identities, unary negation, and variadic comparison chains.
pub fn xar_go_render_infix_raw(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let op = xar_go_infix_op(hn);
    let n = xar_proper_list_len(args);
    if (n == 0) {
        if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
            "0"
        } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
            "1"
        } else {
            concat(xar_go_sanitize_ident(hn, xar_env_kw(env)), "()")
        }
    } else if (n == 1) {
        let a0 = xar_go_render_expr(head(args), env, stbl);
        if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
            concat("(-", xar_go_wrap_recv(a0), ")")
        } else if ((hn == "+") ||
            (hn == "fx+") ||
            (hn == "f64+") ||
            (hn == "*") ||
            (hn == "fx*") ||
            (hn == "f64*")) {
            a0
        } else {
            concat(xar_go_sanitize_ident(hn, xar_env_kw(env)), "(", a0, ")")
        }
    } else if (al_truthy(&(xar_go_cmp_op_p(op))) && (n >= 3)) {
        xar_go_render_cmp_chain(op, xar_go_render_expr_list(args, env, stbl, None), None)
    } else if (al_truthy(&(xar_str_eq2(hn, "fxshl", "fxshr"))) && (n == 2)) {
        let a0 = xar_go_render_expr(head(args), env, stbl);
        let a1 = xar_go_render_expr(head(tail(args)), env, stbl);
        let fn_ = (if (hn == "fxshl") { "alShl" } else { "alShr" });
        concat(fn_, "(", a0, ", ", a1, ")")
    } else {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        concat("(", string_join(vals, concat(" ", op, " ")), ")")
    }
}

/// Render a Go infix expression, wrapping fixnum arithmetic ops in `alWrap(...)` to preserve 61-bit wrap semantics.
pub fn xar_go_render_infix(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let s = xar_go_render_infix_raw(hn, args, env, stbl);
    if (al_truthy(&(xar_fx_wrap_op_p(hn))) && (xar_proper_list_len(args) >= 1)) {
        concat("alWrap(", s, ")")
    } else {
        s
    }
}

/// Pair alternating key/value Go expressions into `k: v` entries for a Go map literal.
pub fn xar_go_render_map_pairs(vals: XarStrlist, acc: XarStrlist) -> XarStrlist {
    if vals.is_none() {
        reverse(acc)
    } else {
        let k = head(vals);
        let v = al_list_head_or(tail(vals), "nil");
        let rem = (if pairp(tail(vals)) { tail(tail(vals)) } else { None });
        xar_go_render_map_pairs(rem, cons(concat(k, ": ", v), acc))
    }
}

/// Render `(map k1 v1 ...)` as a Go `map[any]any{...}` composite literal.
pub fn xar_go_render_map_expr(args: Val, env: Val, stbl: Val) -> Val {
    if args.is_none() {
        "map[any]any{}"
    } else {
        let vals = xar_go_render_expr_list(args, env, stbl, None);
        let pairs = xar_go_render_map_pairs(vals, None);
        xar_fmt_delim("map[any]any{", "}", pairs, "\t", true, 96)
    }
}

/// Format struct or ADT variant constructor arguments as exported `Field: val` Go composite-literal entries.
pub fn xar_go_struct_lit_fields(fnames: Val, vals: Val, kw: Val, acc: Val) -> Val {
    if (fnames.is_none() || vals.is_none()) {
        string_join(reverse(acc), ", ")
    } else {
        let fnm = xar_go_field_name(head(fnames).to_string(), kw);
        xar_go_struct_lit_fields(tail(fnames), tail(vals), kw, cons(concat(fnm, ": ", head(vals)), acc))
    }
}

/// Render an ADT variant constructor call as a Go composite struct literal, applying any multi-variant
/// rename and expected generic type-argument instantiation (e.g. `GBoxVariant[int64]`).
pub fn xar_go_render_adt_lit_ty(hn: Val, args: Val, env: Val, stbl: Val, exp_ty: Val) -> Val {
    let (ak, bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
    let kw = xar_env_kw(env);
    let vname0 = xar_go_adt_vname(hn, env, stbl, kw);
    let adt_tname = if ((!ak.is_none()) && (!stbl.is_none())) {
        stbl.get(concat("__go_vgeneric_", ak))
    } else {
        None
    };
    let targs = if (!adt_tname.is_none()) {
        xar_go_extract_targs(exp_ty, adt_tname)
    } else {
        xar_go_extract_targs(exp_ty, vname0)
    };
    let vname = concat(vname0, targs);
    let fnames = (if bk.is_none() { None } else { stbl.get(bk) });
    let vals = xar_go_render_expr_list(args, env, stbl, None);
    let vn = xar_proper_list_len(vals);
    let fn_ = xar_proper_list_len(fnames);
    if (vn == 0) {
        concat(vname, "{}")
    } else if (vn == fn_) {
        concat(vname, "{", xar_go_struct_lit_fields(fnames, vals, kw, None), "}")
    } else {
        concat(vname, "{", string_join(vals, ", "), "}")
    }
}

/// Render function call arguments in Go while passing expected parameter types to direct generic ADT
/// constructor calls and bare zero-field ADT constructors so Go structs receive their type instantiation.
pub fn xar_go_render_call_args(xs: Val, ptys: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(xs) {
        let a = head(xs);
        let et = (if pairp(ptys) { head(ptys) } else { None });
        let rem_pt = (if (pairp(ptys) && pairp(tail(ptys))) { tail(ptys) } else { ptys });
        let s = (if ((!et.is_none()) &&
            pairp(a) &&
            symbolp(head(a)) &&
            al_truthy(&(xar_adt_ctor_head_p(head(a).to_string(), env, stbl)))) { xar_go_render_adt_lit_ty(head(a).to_string(), tail(a), env, stbl, xar_go_render_type(et, xar_env_kw(env), env, stbl)) } else { (if ((!et.is_none()) &&
            symbolp(a) &&
            xar_env_rmap(env).get(a.to_string()).is_none() &&
            al_truthy(&(xar_adt_zero_field_in_p(a, env, stbl)))) { xar_go_render_adt_lit_ty(a.to_string(), None, env, stbl, xar_go_render_type(et, xar_env_kw(env), env, stbl)) } else { xar_go_render_expr(a, env, stbl) }) });
        xar_go_render_call_args(tail(xs), rem_pt, env, stbl, cons(s, acc))
    } else {
        reverse(cons(xar_go_render_expr(xs, env, stbl), acc))
    }
}

/// Wrap a statement-oriented Alien form in an immediately invoked Go `func() any { ... }()` expression,
/// clearing any enclosing concrete return type so nested ADT literals are not mis-instantiated.
pub fn xar_go_render_iife(expr: Val, env: Val, stbl: Val) -> Val {
    let stbl_any = (if stbl.is_none() { None } else { map_put(stbl, "__go_cur_ret_ty", None) });
    let bstr = xar_go_render_stmts(vec![expr], "ret", 1, env, stbl_any, None, None);
    concat("func() any {\n", bstr, "}()")
}

/// Render a `(lambda ((x T) y) [-> RetType] body...)` form as a Go anonymous `func(...) RetType { ... }` literal.
pub fn xar_go_render_lambda_expr(params: Val, rest: Val, env: Val, stbl: Val) -> Val {
    let (has_ret, raw_ret, body) = xar_split_defun_body(rest);
    let (pnames, ptypes, has_rest, _preqs, _uniqs, env2) = xar_go_bind_params(params, None, env, stbl);
    let (ret_ty_expr, _hrp, _rpred) = if al_truthy(&(has_ret)) {
    xar_split_ret_refinement_tp(raw_ret, stbl, xar_eff_tpset(None, stbl), xar_env_to_mod_ctx(env))
} else {
    (None, None, None)
};
    let kw = xar_env_kw(env);
    let pstr = xar_go_fmt_params(pnames, ptypes, has_rest, None);
    let multi_ret = (if al_truthy(&(has_ret)) { xar_go_multi_ret_ty_p(ret_ty_expr) } else { None });
    let ret_ann = if al_truthy(&(has_ret)) {
        xar_go_render_ret_type_tp(ret_ty_expr, kw, env2, stbl, None)
    } else {
        "any"
    };
    let ret_mode = (if ((ret_ann == "any") || (ret_ann.len() == 0)) { "ret" } else { "ret-typed" });
    let stbl_body = (if stbl.is_none() { None } else { (if ((ret_mode == "ret-typed") && (!al_truthy(&(multi_ret)))) { map_put(stbl, "__go_cur_ret_ty", ret_ann) } else { map_put(stbl, "__go_cur_ret_ty", None) }) });
    let ret_sp = (if (ret_ann.len() == 0) { "" } else { concat(" ", ret_ann) });
    let b1 = (if body.is_none() { vec![None] } else { body });
    let bstr = xar_go_render_stmts(b1, ret_mode, 1, env2, stbl_body, multi_ret, None);
    concat("func(", pstr, ")", ret_sp, " {\n", bstr, "}")
}

/// Render a Go expression in tail return position, propagating the enclosing function's concrete
/// return type into direct and zero-field generic ADT constructors when present, and rendering a
/// value-position `and`/`or` in boolean context when the function returns `bool` (the lazy
/// `alAnd`/`alOr` thunks yield `any`, which Go will not return as a `bool`).
pub fn xar_go_render_ret_expr(expr: Val, env: Val, stbl: Val) -> Val {
    let rty = (if stbl.is_none() { None } else { stbl.get("__go_cur_ret_ty") });
    if (stringp(rty) &&
        (rty.len() > 0) &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        al_truthy(&(xar_adt_ctor_head_p(head(expr).to_string(), env, stbl)))) {
        xar_go_render_adt_lit_ty(head(expr).to_string(), tail(expr), env, stbl, rty)
    } else if (stringp(rty) &&
        (rty.len() > 0) &&
        symbolp(expr) &&
        xar_env_rmap(env).get(expr.to_string()).is_none() &&
        al_truthy(&(xar_adt_zero_field_in_p(expr, env, stbl)))) {
        xar_go_render_adt_lit_ty(expr.to_string(), None, env, stbl, rty)
    } else if ((rty == "bool") &&
        pairp(expr) &&
        symbolp(head(expr)) &&
        al_truthy(&(xar_str_eq2(head(expr).to_string(), "and", "or"))) &&
        xar_env_rmap(env).get(head(expr).to_string()).is_none() &&
        al_truthy(&(xar_proper_list_p(tail(expr)))) &&
        (xar_proper_list_len(tail(expr)) >= 2) &&
        (!(al_truthy(&(xar_all_static_bool_p(tail(expr), env)))))) {
        xar_go_render_cond(expr, env, stbl)
    } else {
        xar_go_render_expr(expr, env, stbl)
    }
}

/// Render a user function call in Go, passing any prescanned parameter types so direct generic ADT
/// constructor arguments receive their expected Go type instantiation.
pub fn xar_go_render_user_call(hn: Val, args: Val, env: Val, stbl: Val) -> Val {
    let fn_ = xar_go_env_lookup(hn, env, stbl);
    let cm = xar_env_curmod(env);
    let low = string_downcase(hn);
    let ptys = if stbl.is_none() {
        None
    } else {
        {
            let h1 = (if cm.is_none() { None } else { stbl.get(concat("__go_fn_ptys_", cm, "/", low)) });
            if (!h1.is_none()) {
                h1
            } else {
                stbl.get(concat("__go_fn_ptys_", low))
            }
        }
    };
    let vals = if ptys.is_none() {
        xar_go_render_expr_list(args, env, stbl, None)
    } else {
        xar_go_render_call_args(args, ptys, env, stbl, None)
    };
    xar_fmt_delim(concat(fn_, "("), ")", vals, "\t", true, 96)
}

/// Dispatch symbol-headed call expressions to Go special forms, runtime helpers, ADT constructors, or ordinary function calls.
pub fn xar_go_render_builtin_expr(expr: Val, env: Val, stbl: Val) -> Val {
    let hd = head(expr);
    let args = tail(expr);
    let hn = hd.to_string();
    let n = xar_proper_list_len(args);
    xar_cge_m_cond(hn, n, xar_go_m_call(args, env, stbl), ((!al_truthy(&(xar_go_special_head_p(hn)))) && (!xar_env_rmap(env).get(hn).is_none()))(xar_go_render_user_call(hn, args, env, stbl)), (hn == "quote")((if pairp(args) { xar_go_render_quote(head(args)) } else { "nil" })), (hn == "quasiquote")(
        if pairp(args) {
            concat("alQuasiquote(", xar_go_render_qq(head(args), env, stbl, 1), ")")
        } else {
            "nil"
        }
    ), "alUnquote"(1, "unquote"), "alUnquoteSplice"(1, "unquote-splicing"), (hn == "->>")(xar_go_render_expr(xar_desugar_thread(args, env), env, stbl)), (hn == "__xa_vec_lit")(xar_fmt_delim("[]any{", "}", xar_go_render_expr_list(args, env, stbl, None), "\t", true, 96)), (xar_str_eq2(hn, "and", "or"))(xar_go_render_andor(hn, args, env, stbl)), "alEq"(2, "eq"), "alEqual"(2, "equal"), (if al_truthy(&(xar_str_eq2(hn, "/", "fx/"))) { (n >= 2) } else { None })(
        {
            let vals = xar_go_render_expr_list(args, env, stbl, None);
            let folded = xar_render_helper_fold("alDiv", tail(vals), head(vals));
            if (hn == "fx/") {
                concat("alWrap(", folded, ")")
            } else {
                folded
            }
        }
    ), (if al_truthy(&(xar_str_eq2(hn, "mod", "fxmod"))) { (n >= 2) } else { None })(
        {
            let vals = xar_go_render_expr_list(args, env, stbl, None);
            xar_render_helper_fold("alMod", tail(vals), head(vals))
        }
    ), xar_go_infix_op(hn)(xar_go_render_infix(hn, args, env, stbl)), ((hn == "not") && (n == 1))(xar_go_render_cond(expr, env, stbl)), ("("(" == nil)"))(1, "null"), ((hn == "if") && (n >= 2))(
        {
            let c = xar_go_render_cond(head(args), env, stbl);
            let th = xar_go_render_expr(head(tail(args)), env, stbl);
            let el = (if (n >= 3) { xar_go_render_expr(head(tail(tail(args))), env, stbl) } else { "nil" });
            if (al_truthy(&(xar_str_contains_p(c, "\n"))) ||
                al_truthy(&(xar_str_contains_p(th, "\n"))) ||
                al_truthy(&(xar_str_contains_p(el, "\n")))) {
                xar_go_render_iife(expr, env, stbl)
            } else {
                concat("func() any { if ", c, " { return ", th, " }; return ", el, " }()")
            }
        }
    ), "alAt"(2, "at", "char-code-at", "byte"), "alVecRef"(2, "vec-ref", "i64-vec-ref", "f64-vec-ref", "f32-vec-ref", "i32-vec-ref", "u8-vec-ref"), "alVecFromList"(
        1,
        "i64-vec-from-list",
        "f64-vec-from-list",
        "f32-vec-from-list",
        "i32-vec-from-list",
        "u8-vec-from-list"
    ), "alVecSum"(1, "i64-vec-sum", "f64-vec-sum", "f32-vec-sum", "i32-vec-sum", "u8-vec-sum"), "alGet"(2, "map-get", "get"), "alMapGetOr"(3, "map-get-or", "get-or"), "alVecGetOr"(3, "vec-get-or", "pvec-get-or"), "alListHeadOr"(2, "list-head-or"), "alHas"(2, "map-has", "has"), "alPut"(3, "map-put", "put"), "alDel"(2, "map-del", "del"), "alSub"(3, "slice", "substring", "sub"), "alLen"(
        1,
        "string-length",
        "vec-len",
        "map-len",
        "length",
        "slice-len",
        "i64-vec-len",
        "f64-vec-len",
        "f32-vec-len",
        "i32-vec-len",
        "u8-vec-len",
        "len"
    ), (xar_str_eq2(hn, "string-append", "cat"))(
        {
            let vals = xar_go_render_expr_list(args, env, stbl, None);
            if vals.is_none() {
                "\"\""
            } else if tail(vals).is_none() {
                head(vals)
            } else {
                concat("alCat(", string_join(vals, ", "), ")")
            }
        }
    ), "alStr"(1, "str"), "alSym"(1, "string-to-symbol", "sym"), "alInt"(1, "int"), "alCons"(2, "cons"), "alHead"(1, "car"), "alTail"(1, "cdr"), "alHead(alTail("("))")(1, "cadr"), "alTail(alTail("("))")(1, "cddr"), ((hn == "list") && (n == 0))("nil"), (xar_str_eq2(hn, "list", "vec"))(xar_fmt_delim("[]any{", "}", xar_go_render_expr_list(args, env, stbl, None), "\t", true, 96)), ((hn == "make-map") && (n == 0))("map[any]any{}"), (hn == "map")(xar_go_render_map_expr(args, env, stbl)), ((hn == "funcall") && (n >= 1))(
        {
            let f = xar_go_wrap_recv(xar_go_render_expr(head(args), env, stbl));
            let rest_vals = xar_go_render_expr_list(tail(args), env, stbl, None);
            concat(f, "(", string_join(rest_vals, ", "), ")")
        }
    ), "alApply"(2, "apply"), ((hn == "future") && (n >= 1))(
        {
            let bstr = xar_go_render_stmts(args, "ret", 1, env, stbl, None, None);
            concat("alFuture(func() any {\n", bstr, "})")
        }
    ), "alForce"(1, "force"), (hn == "values")(
        {
            let vals = xar_go_render_expr_list(args, env, stbl, None);
            if vals.is_none() {
                "nil"
            } else if tail(vals).is_none() {
                head(vals)
            } else {
                concat("alValues(", string_join(vals, ", "), ")")
            }
        }
    ), (hn == "lambda")(
        if pairp(args) {
            xar_go_render_lambda_expr(head(args), tail(args), env, stbl)
        } else {
            xar_go_render_lambda_expr(None, None, env, stbl)
        }
    ), (hn == "catch-return")(
        {
            let bstr = xar_go_render_stmts((if args.is_none() { vec![None] } else { args }), "ret", 1, env, stbl, None, None);
            concat("alCatchReturn(func() any {\n", bstr, "})")
        }
    ), (hn == "return-val")(concat("alReturnVal(", (if args.is_none() { "nil" } else { xar_go_render_expr(head(args), env, stbl) }), ")")), (hn == "error")(
        {
            let vals = xar_go_render_expr_list(args, env, stbl, None);
            concat("func() any { panic(", al_list_head_or(vals, "\"error\""), ") }()")
        }
    ), (
        (hn == "let") ||
        (
            (hn == "par-let") ||
            (
                (hn == "let*") ||
                (
                    (hn == "mv-let") ||
                    (
                        (hn == "bind") ||
                        (
                            (hn == "progn") ||
                            (
                                (hn == "with-arena") ||
                                (
                                    (hn == "cond") ||
                                    (
                                        (hn == "case") ||
                                        ((hn == "match") || ((hn == "recv-match") || ((hn == "setq") || (hn == "while"))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )(xar_go_render_iife(expr, env, stbl)), (xar_adt_ctor_head_p(hn, env, stbl))(xar_go_render_adt_lit(hn, args, env, stbl)), t(xar_go_render_user_call(hn, args, env, stbl)))
}

/// Render any Alien expression in value position to a Go expression string, handling atoms, zero-field ADTs, vectors, and calls.
pub fn xar_go_render_expr(expr: Val, env: Val, stbl: Val) -> Val {
    if expr.is_none() {
        "nil"
    } else if (al_eq(expr, true) && xar_env_rmap(env).get("t").is_none()) {
        "true"
    } else if numberp(expr) {
        xar_go_int_lit(expr)
    } else if f64p(expr) {
        xar_go_f64_lit(expr)
    } else if stringp(expr) {
        xar_go_escape_str(expr)
    } else if symbolp(expr) {
        if (xar_env_rmap(env).get(expr.to_string()).is_none() &&
            al_truthy(&(xar_adt_zero_field_in_p(expr, env, stbl)))) {
            concat(xar_go_adt_vname(expr.to_string(), env, stbl, xar_env_kw(env)), "{}")
        } else {
            xar_go_env_lookup(expr.to_string(), env, stbl)
        }
    } else if vecp(expr) {
        xar_fmt_delim(
            "[]any{",
            "}",
            xar_go_render_expr_list(xar_vec_to_list(expr), env, stbl, None),
            "\t",
            true,
            96
        )
    } else if pairp(expr) {
        let hd = head(expr);
        if symbolp(hd) {
            xar_go_render_builtin_expr(expr, env, stbl)
        } else {
            let fn_ = xar_go_wrap_recv(xar_go_render_expr(hd, env, stbl));
            let vals = xar_go_render_expr_list(tail(expr), env, stbl, None);
            xar_fmt_delim(concat(fn_, "("), ")", vals, "\t", true, 96)
        }
    } else {
        "nil"
    }
}

/// Compile a fixed-length `(list ...)` match pattern into nested Go `alIsPair`/`alHead`/`alTail` checks ending in `== nil`.
pub fn xar_go_pat_list(pats: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pats.is_none() {
        concat("(", scrut, " == nil)")
    } else {
        let c0 = xar_go_pat_cond(head(pats), concat("alHead(", scrut, ")"), env, stbl);
        let c1 = xar_go_pat_list(tail(pats), concat("alTail(", scrut, ")"), env, stbl);
        let parts = if (c0 == "true") {
            vec![concat("alIsPair(", scrut, ")"), c1]
        } else {
            vec![concat("alIsPair(", scrut, ")"), c0, c1]
        };
        xar_fmt_bin_chain(parts, "&&", "\t", 96)
    }
}

/// Compile a `(vec ...)` match pattern into a Go `alIsVec` + length check conjoined with indexed element predicates.
pub fn xar_go_pat_vec(pats: Val, idx: Val, n: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        let hdr = concat("alIsVec(", scrut, ") && (alLen(", scrut, ") == ", n.to_string(), ")");
        concat("(", string_join(cons(hdr, reverse(acc)), " && "), ")")
    } else {
        xar_go_pat_vec(tail(pats), al_wrap((idx + 1)), n, scrut, env, stbl, cons(
            xar_go_pat_cond(head(pats), concat("alAt(", scrut, ", ", idx.to_string(), ")"), env, stbl),
            acc
        ))
    }
}

/// Compile struct or ADT pattern sub-patterns into Go field predicates, using direct field selection
/// when the scrutinee already has the concrete struct type and type assertions otherwise.
pub fn xar_go_pat_struct_fields(sname: Val, direct: Val, wrap_any: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let f = xar_go_field_name(head(fields).to_string(), xar_go_stbl_kw(stbl));
        let facc = (if al_truthy(&(direct)) { concat(scrut, ".", f) } else { (if al_truthy(&(wrap_any)) { concat("any(", scrut, ").(", sname, ").", f) } else { concat(scrut, ".(", sname, ").", f) }) });
        let sub = xar_go_pat_cond(head(args), facc, env, stbl);
        xar_go_pat_struct_fields(sname, direct, wrap_any, tail(fields), tail(args), scrut, env, stbl, (if (sub == "true") { acc } else { cons(sub, acc) }))
    }
}

/// Compile a struct or ADT variant pattern into a zero-import Go type-assertion check (or direct match
/// when the scrutinee already holds a 1-variant concrete struct) conjoined with field predicates.
pub fn xar_go_pat_struct(hn: Val, fields: Val, args: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_go_stbl_kw(stbl);
    let sname = xar_go_pat_struct_name(hn, scrut, env, stbl, kw);
    let is_single = xar_go_single_adt_p(hn, env, stbl);
    let direct = (if al_truthy(&(is_single)) { xar_go_scrut_is_struct_p(scrut, sname, stbl) } else { None });
    let hdr = (if al_truthy(&(direct)) { "true" } else { (if al_truthy(&(is_single)) { concat("func() bool { _, ok := any(", scrut, ").(", sname, "); return ok }()") } else { concat("func() bool { _, ok := ", scrut, ".(", sname, "); return ok }()") }) });
    let subs = xar_go_pat_struct_fields(sname, direct, is_single, fields, args, scrut, env, stbl, None);
    if subs.is_none() {
        hdr
    } else if al_truthy(&(direct)) {
        if tail(subs).is_none() {
            head(subs)
        } else {
            concat("(", string_join(subs, " && "), ")")
        }
    } else {
        concat("(", string_join(cons(hdr, subs), " && "), ")")
    }
}

/// Compile a quoted literal pattern into a Go `==` test for scalars/symbols or `alEqual` for compound values.
pub fn xar_go_pat_quote_eq(q: Val, scrut: Val) -> Val {
    if q.is_none() {
        concat("(", scrut, " == nil)")
    } else if al_eq(q, true) {
        concat("(", scrut, " == true)")
    } else if (numberp(q) || al_truthy(&(xar_finite_f64_p(q))) || stringp(q) || symbolp(q)) {
        concat("(", scrut, " == ", xar_go_render_quote(q), ")")
    } else {
        concat("alEqual(", scrut, ", ", xar_go_render_quote(q), ")")
    }
}

/// Compile a single Alien `match` pattern into a Go boolean predicate expression over the scrutinee.
pub fn xar_go_pat_cond(pat: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    if pat.is_none() {
        concat("(", scrut, " == nil)")
    } else if al_eq(pat, true) {
        concat("(", scrut, " == true)")
    } else if numberp(pat) {
        concat("(", scrut, " == ", xar_go_int_lit(pat), ")")
    } else if f64p(pat) {
        if al_truthy(&(xar_finite_f64_p(pat))) {
            concat("(", scrut, " == ", xar_go_f64_lit(pat), ")")
        } else {
            concat("alEqual(", scrut, ", ", xar_go_f64_lit(pat), ")")
        }
    } else if stringp(pat) {
        concat("(", scrut, " == ", xar_go_escape_str(pat), ")")
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "nil") {
            concat("(", scrut, " == nil)")
        } else if (nm == "t") {
            concat("(", scrut, " == true)")
        } else if al_truthy(&(xar_adt_zero_field_in_p(pat, env, stbl))) {
            xar_go_pat_struct(nm, None, None, scrut, env, stbl)
        } else {
            "true"
        }
    } else if (!pairp(pat)) {
        "true"
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        xar_go_pat_quote_eq(head(tail(pat)), scrut)
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        concat("alEqual(", scrut, ", ", xar_go_render_quote(pat), ")")
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if (hn == "or") {
            xar_go_pat_or(args, scrut, env, stbl, None)
        } else if (hn == "cons") {
            if (xar_proper_list_len(args) == 2) {
                concat("(alIsPair(", scrut, ") && ", xar_go_pat_cond(head(args), concat("alHead(", scrut, ")"), env, stbl), " && ", xar_go_pat_cond(head(tail(args)), concat("alTail(", scrut, ")"), env, stbl), ")")
            } else {
                "false"
            }
        } else if (hn == "list") {
            xar_go_pat_list(args, scrut, env, stbl)
        } else if (hn == "vec") {
            xar_go_pat_vec(args, 0, xar_proper_list_len(args), scrut, env, stbl, None)
        } else if al_truthy(&(xar_stbl_has_in_p(hn, env, stbl))) {
            xar_go_pat_struct(hn, xar_stbl_get_fields_in(hn, env, stbl), args, scrut, env, stbl)
        } else {
            "false"
        }
    } else {
        "false"
    }
}

/// Collect pattern variable bindings from a `(vec ...)` pattern using indexed `alAt(scrut, i)` accessors.
pub fn xar_go_pat_collect_vec_binds(pats: Val, idx: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if pats.is_none() {
        acc
    } else {
        xar_go_pat_collect_vec_binds(tail(pats), al_wrap((idx + 1)), access, env, stbl, xar_go_pat_collect_binds(head(pats), concat("alAt(", access, ", ", idx.to_string(), ")"), env, stbl, acc))
    }
}

/// Collect pattern variable bindings from struct or ADT pattern fields via Go field selectors.
pub fn xar_go_pat_collect_struct_binds(sname: Val, direct: Val, wrap_any: Val, fields: Val, args: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        acc
    } else {
        let f = xar_go_field_name(head(fields).to_string(), xar_go_stbl_kw(stbl));
        let facc = (if al_truthy(&(direct)) { concat(access, ".", f) } else { (if al_truthy(&(wrap_any)) { concat("any(", access, ").(", sname, ").", f) } else { concat(access, ".(", sname, ").", f) }) });
        xar_go_pat_collect_struct_binds(sname, direct, wrap_any, tail(fields), tail(args), access, env, stbl, xar_go_pat_collect_binds(head(args), facc, env, stbl, acc))
    }
}

/// Walk a `match` pattern and accumulate `(var . access-expr)` pairs for every non-wildcard pattern variable.
pub fn xar_go_pat_collect_binds(pat: Val, access: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (pat.is_none() || al_eq(pat, true) || numberp(pat) || f64p(pat) || stringp(pat)) {
        acc
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if ((nm == "_") ||
            (nm == "nil") ||
            (nm == "t") ||
            al_truthy(&(xar_adt_zero_field_in_p(pat, env, stbl)))) {
            acc
        } else {
            cons(cons(pat, access), acc)
        }
    } else if (!pairp(pat)) {
        acc
    } else if (symbolp(head(pat)) &&
        (al_eq(head(pat), sym("quote")) ||
            al_eq(head(pat), sym("__xa_vec_lit")) ||
            al_eq(head(pat), sym("or")))) {
        acc
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if ((hn == "cons") && (xar_proper_list_len(args) == 2)) {
            xar_go_pat_collect_binds(head(tail(args)), concat("alTail(", access, ")"), env, stbl, xar_go_pat_collect_binds(head(args), concat("alHead(", access, ")"), env, stbl, acc))
        } else if (hn == "list") {
            xar_go_pat_collect_list_binds(args, access, env, stbl, acc)
        } else if (hn == "vec") {
            xar_go_pat_collect_vec_binds(args, 0, access, env, stbl, acc)
        } else if al_truthy(&(xar_stbl_has_in_p(hn, env, stbl))) {
            let sname = xar_go_pat_struct_name(hn, access, env, stbl, xar_go_stbl_kw(stbl));
            let is_single = xar_go_single_adt_p(hn, env, stbl);
            let direct = (if al_truthy(&(is_single)) { xar_go_scrut_is_struct_p(access, sname, stbl) } else { None });
            xar_go_pat_collect_struct_binds(sname, direct, is_single, xar_stbl_get_fields_in(hn, env, stbl), args, access, env, stbl, acc)
        } else {
            acc
        }
    } else {
        acc
    }
}

/// Collect struct sub-field predicates directly from a bound typed variable SV instead of repeating type assertions.
pub fn xar_go_pat_struct_fields_direct(fields: Val, args: Val, sv: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        reverse(acc)
    } else {
        let f = xar_go_field_name(head(fields).to_string(), xar_go_stbl_kw(stbl));
        let sub = xar_go_pat_cond(head(args), concat(sv, ".", f), env, stbl);
        xar_go_pat_struct_fields_direct(tail(fields), tail(args), sv, env, stbl, (if (sub == "true") { acc } else { cons(sub, acc) }))
    }
}

/// Collect pattern variable bindings directly from a bound typed variable SV instead of repeating type assertions.
pub fn xar_go_pat_collect_struct_binds_direct(fields: Val, args: Val, sv: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        acc
    } else {
        let f = xar_go_field_name(head(fields).to_string(), xar_go_stbl_kw(stbl));
        let facc = concat(sv, ".", f);
        xar_go_pat_collect_struct_binds_direct(tail(fields), tail(args), sv, env, stbl, xar_go_pat_collect_binds(head(args), facc, env, stbl, acc))
    }
}

/// Detect whether PAT is a direct struct or ADT variant pattern, returning
/// `(values t sname fields pargs is-single direct)` with generic/multi-variant resolution.
pub fn xar_go_match_struct_pat_info(pat: Val, scrut: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_go_stbl_kw(stbl);
    if (symbolp(pat) && al_truthy(&(xar_adt_zero_field_in_p(pat, env, stbl)))) {
        let hn = pat.to_string();
        let sname = xar_go_pat_struct_name(hn, scrut, env, stbl, kw);
        let is_single = xar_go_single_adt_p(hn, env, stbl);
        let direct = (if al_truthy(&(is_single)) { xar_go_scrut_is_struct_p(scrut, sname, stbl) } else { None });
        (true, sname, None, None, is_single, direct)
    } else if (pairp(pat) &&
        symbolp(head(pat)) &&
        al_truthy(&(xar_stbl_has_in_p(head(pat).to_string(), env, stbl)))) {
        let hn = head(pat).to_string();
        let sname = xar_go_pat_struct_name(hn, scrut, env, stbl, kw);
        let is_single = xar_go_single_adt_p(hn, env, stbl);
        let direct = (if al_truthy(&(is_single)) { xar_go_scrut_is_struct_p(scrut, sname, stbl) } else { None });
        (true, sname, xar_stbl_get_fields_in(hn, env, stbl), tail(pat), is_single, direct)
    } else {
        (None, None, None, None, None, None)
    }
}

/// Emit Go `:=` (or `_ =`) binding statements for collected pattern variables (with `_ = nm` so unused
/// pattern binders never fail `go vet`) and return the extended lexical scope.
pub fn xar_go_emit_pat_binds(bnds: Val, lvl: Val, env: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, bytes_concat(reverse(acc)))
    } else {
        let sym_2 = head(head(bnds));
        let aexpr = tail(head(bnds));
        let pad = xar_go_indent(lvl);
        let a2 = xar_indent_cont(aexpr, pad);
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        let line = if (nm == "_") {
            concat(pad, "_ = ", a2, "\n")
        } else {
            concat(pad, nm, " := ", a2, "\n", pad, "_ = ", nm, "\n")
        };
        xar_go_emit_pat_binds(tail(bnds), lvl, env2, cons(line, acc))
    }
}

/// Build typed local `:=` binding statements (with `_ = nm` guards against unused-var errors) for
/// a zero-arg Go `:when` guard IIFE so bound pattern fields keep their static Go types.
pub fn xar_go_guard_bind_stmts(bnds: Val, env2: Val, acc: Val) -> Val {
    if bnds.is_none() {
        string_join(reverse(acc), "; ")
    } else {
        let b = head(bnds);
        let nm = xar_go_env_lookup(head(b).to_string(), env2, None);
        let ax = tail(b);
        let stmt = (if (nm == "_") { concat("_ = ", ax) } else { concat(nm, " := ", ax, "; _ = ", nm) });
        xar_go_guard_bind_stmts(tail(bnds), env2, cons(stmt, acc))
    }
}

/// Render a `:when` match guard in Go, wrapping it in a zero-arg `func() bool { ... }()` IIFE when
/// pattern variables are in scope so Go preserves concrete inferred field types.
pub fn xar_go_render_guard_with_binds(guard: Val, bnds: Val, env2: Val, stbl: Val) -> Val {
    let gstr = xar_go_render_cond(guard, env2, stbl);
    if bnds.is_none() {
        gstr
    } else {
        concat("func() bool { ", xar_go_guard_bind_stmts(bnds, env2, None), "; return ", gstr, " }()")
    }
}

/// Emit a fallback return statement for empty/non-exhaustive Go value paths (`return nil` for `any`,
/// `panic("non-exhaustive")` for concrete typed functions where `nil` is not assignable).
pub fn xar_go_emit_nil_fallback(mode: Val, lvl: Val, multi_ret: Val) -> Val {
    if (mode == "void") {
        ""
    } else if (mode == "ret-typed") {
        concat(xar_go_indent(lvl), "panic(\"non-exhaustive\")\n")
    } else {
        xar_go_emit_ret_str("nil", mode, lvl, multi_ret)
    }
}

/// Render a Go match-arm body at depth `blvl` after the `pre` bindings, nesting it under `if <guard>`
/// when the clause carries a `:when` guard.
// local
fn xar_go_guarded_body(pre: Val, has_g: Val, guard: Val, body: Val, mode: Val, blvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    if al_truthy(&(has_g)) {
        let padk = xar_go_indent(blvl);
        let gstr = xar_indent_cont(xar_go_render_cond(guard, env, stbl), padk);
        let bstr = xar_go_render_stmts(body, mode, al_wrap((blvl + 1)), env, stbl, multi_ret, None);
        concat(pre, padk, "if ", gstr, " {\n", bstr, padk, "}\n")
    } else {
        concat(pre, xar_go_render_stmts(body, mode, blvl, env, stbl, multi_ret, None))
    }
}

/// Emit Go `if`/`else if` arms for expanded alternatives of a guarded `(or ...)` pattern in return
/// mode, negating prior alternative predicates before falling through to remaining clauses.
pub fn xar_go_render_ret_match_or_guarded(scrut: Val, alts: Val, guard: Val, body: Val, rem: Val, mode: Val, lvl: Val, env: Val, stbl: Val, first: Val, is_adt: Val, multi_ret: Val, prev_conds: Val, acc: Val) -> Val {
    if alts.is_none() {
        let acc2 = (if al_truthy(&(first)) { acc } else { cons(concat(xar_go_indent(lvl), "}\n"), acc) });
        xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, acc2)
    } else {
        let pat = head(alts);
        let is_wild = if al_eq(pat, sym("_")) {
            true
        } else {
            (if al_truthy(&(is_adt)) { al_eq(pat, true) } else { None })
        };
        let cond_base = (if al_truthy(&(is_wild)) { "true" } else { xar_go_pat_cond(pat, scrut, env, stbl) });
        let base_true = (cond_base == "true");
        let pad = xar_go_indent(lvl);
        let bnds = if al_truthy(&(is_wild)) {
            None
        } else {
            reverse(xar_go_pat_collect_binds(pat, scrut, env, stbl, None))
        };
        let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
        let gstr = xar_go_render_guard_with_binds(guard, bnds, env2, stbl);
        let c1 = (if al_truthy(&(base_true)) { gstr } else { concat(cond_base, " && ", gstr) });
        let cond_s = xar_indent_cont(xar_prepend_prev_negs(prev_conds, c1, "go"), pad);
        let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret, None);
        let hdr = concat(pad, (if al_truthy(&(first)) { "if " } else { "} else if " }), cond_s, " {\n");
        xar_go_render_ret_match_or_guarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, None, is_adt, multi_ret, cons(cond_base, prev_conds), cons(bstr, cons(bnd_s, cons(hdr, acc))))
    }
}

/// Emit sequential return-mode Go `if` blocks for Alien `match` clauses using native `if v, ok := scrut.(T); ok`
/// checks, concrete 1-variant direct struct access, and `(or ...)` binding expansion.
pub fn xar_go_render_ret_match_clauses(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_adt: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        bytes_concat(reverse(cons(xar_go_emit_nil_fallback(mode, lvl, multi_ret), acc)))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            if al_truthy(&(xar_pat_has_or_binds_in_p(pat, env, stbl))) {
                let alts = xar_pat_expand_ors_in(pat, env, stbl);
                if al_truthy(&(has_g)) {
                    xar_go_render_ret_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, true, is_adt, multi_ret, None, acc)
                } else {
                    xar_go_render_ret_match_clauses(scrut, xar_or_plain_clauses(alts, body, rem), mode, lvl, env, stbl, is_adt, multi_ret, acc)
                }
            } else {
                let is_wild = if al_eq(pat, sym("_")) {
                    true
                } else {
                    (if al_truthy(&(is_adt)) { al_eq(pat, true) } else { None })
                };
                let pad = xar_go_indent(lvl);
                let pad1 = xar_go_indent(al_wrap((lvl + 1)));
                let (is_sp, sname, fields, pargs, is_single, direct) = if al_truthy(&(is_wild)) {
    (None, None, None, None, None, None)
} else {
    xar_go_match_struct_pat_info(pat, scrut, env, stbl)
};
                if al_truthy(&(is_sp)) {
                    if al_truthy(&(direct)) {
                        let sub_conds = xar_go_pat_struct_fields_direct(fields, pargs, scrut, env, stbl, None);
                        let bnds = reverse(xar_go_pat_collect_struct_binds_direct(fields, pargs, scrut, env, stbl, None));
                        if (sub_conds.is_none() && (!al_truthy(&(has_g)))) {
                            let (env2, bs0) = xar_go_emit_pat_binds(bnds, lvl, env, None);
                            let b0 = xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, None);
                            bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                        } else if sub_conds.is_none() {
                            let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
                            let gstr = xar_indent_cont(xar_go_render_cond(guard, env2, stbl), pad1);
                            let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl, multi_ret, None);
                            let blk = concat(pad, "{\n", bnd_s, pad1, "if ", gstr, " {\n", bstr, pad1, "}\n", pad, "}\n");
                            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                        } else {
                            let sub_c = if tail(sub_conds).is_none() {
                                head(sub_conds)
                            } else {
                                xar_fmt_bin_chain(sub_conds, "&&", "\t", 92)
                            };
                            let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
                            let inner = xar_go_guarded_body(bnd_s, has_g, guard, body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret);
                            let blk = concat(pad, "if ", xar_indent_cont(sub_c, pad), " {\n", inner, pad, "}\n");
                            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                        }
                    } else {
                        let assert_expr = if al_truthy(&(is_single)) {
                            concat("any(", scrut, ").(", sname, ")")
                        } else {
                            concat(scrut, ".(", sname, ")")
                        };
                        let (sv, env_s) = xar_go_env_alloc(sym("__xar_v"), env);
                        let sub_conds = xar_go_pat_struct_fields_direct(fields, pargs, sv, env, stbl, None);
                        let bnds = reverse(xar_go_pat_collect_struct_binds_direct(fields, pargs, sv, env, stbl, None));
                        if (sub_conds.is_none() && bnds.is_none()) {
                            let inner = xar_go_guarded_body("", has_g, guard, body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret);
                            let blk = concat(pad, "if _, ok := ", assert_expr, "; ok {\n", inner, pad, "}\n");
                            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                        } else if sub_conds.is_none() {
                            let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env_s, None);
                            let inner = xar_go_guarded_body(bnd_s, has_g, guard, body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret);
                            let blk = concat(pad, "if ", sv, ", ok := ", assert_expr, "; ok {\n", inner, pad, "}\n");
                            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                        } else {
                            let sub_c = if tail(sub_conds).is_none() {
                                head(sub_conds)
                            } else {
                                xar_fmt_bin_chain(sub_conds, "&&", "\t", 92)
                            };
                            let sv_used = (if (!bnds.is_none()) { true } else { xar_str_contains_p(sub_c, sv) });
                            let sv_lhs = (if al_truthy(&(sv_used)) { sv } else { "_" });
                            let pad2 = xar_go_indent(al_wrap((lvl + 2)));
                            let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 2)), env_s, None);
                            let inner2 = xar_go_guarded_body(bnd_s, has_g, guard, body, mode, al_wrap((lvl + 2)), env2, stbl, multi_ret);
                            let blk = concat(pad, "if ", sv_lhs, ", ok := ", assert_expr, "; ok {\n", pad1, "if ", xar_indent_cont(sub_c, pad1), " {\n", inner2, pad1, "}\n", pad, "}\n");
                            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                        }
                    }
                } else {
                    let cond_base = (if al_truthy(&(is_wild)) { "true" } else { xar_go_pat_cond(pat, scrut, env, stbl) });
                    let base_true = (cond_base == "true");
                    let is_else = (if (!al_truthy(&(has_g))) { base_true } else { None });
                    let bnds = if al_truthy(&(is_wild)) {
                        None
                    } else {
                        reverse(xar_go_pat_collect_binds(pat, scrut, env, stbl, None))
                    };
                    if al_truthy(&(is_else)) {
                        let (env2, bs0) = xar_go_emit_pat_binds(bnds, lvl, env, None);
                        let b0 = xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, None);
                        bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                    } else if (al_truthy(&(base_true)) && al_truthy(&(has_g))) {
                        if bnds.is_none() {
                            let gstr = xar_indent_cont(xar_go_render_cond(guard, env, stbl), pad);
                            let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                            let blk = concat(pad, "if ", gstr, " {\n", bstr, pad, "}\n");
                            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                        } else {
                            let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
                            let gstr = xar_indent_cont(xar_go_render_cond(guard, env2, stbl), pad1);
                            let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 2)), env2, stbl, multi_ret, None);
                            let blk = concat(pad, "{\n", bnd_s, pad1, "if ", gstr, " {\n", bstr, pad1, "}\n", pad, "}\n");
                            xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                        }
                    } else {
                        let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
                        let inner = xar_go_guarded_body(bnd_s, has_g, guard, body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret);
                        let blk = concat(pad, "if ", xar_indent_cont(cond_base, pad), " {\n", inner, pad, "}\n");
                        xar_go_render_ret_match_clauses(scrut, rem, mode, lvl, env, stbl, is_adt, multi_ret, cons(blk, acc))
                    }
                }
            }
        }
    }
}

/// Emit Go `if`/`else if` arms for expanded alternatives of a guarded `(or ...)` pattern that binds
/// variables in void/if-chain mode, negating prior alternative predicates so the first match owns the guard.
pub fn xar_go_render_match_or_guarded(scrut: Val, alts: Val, guard: Val, body: Val, rem: Val, mode: Val, lvl: Val, env: Val, stbl: Val, first: Val, is_adt: Val, multi_ret: Val, prev_conds: Val, acc: Val) -> Val {
    if alts.is_none() {
        xar_go_render_match_clauses(scrut, rem, mode, lvl, env, stbl, first, is_adt, multi_ret, acc)
    } else {
        let pat = head(alts);
        let is_wild = if al_eq(pat, sym("_")) {
            true
        } else {
            (if al_truthy(&(is_adt)) { al_eq(pat, true) } else { None })
        };
        let cond_base = (if al_truthy(&(is_wild)) { "true" } else { xar_go_pat_cond(pat, scrut, env, stbl) });
        let base_true = (cond_base == "true");
        let pad = xar_go_indent(lvl);
        let bnds = if al_truthy(&(is_wild)) {
            None
        } else {
            reverse(xar_go_pat_collect_binds(pat, scrut, env, stbl, None))
        };
        let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
        let gstr = xar_go_render_guard_with_binds(guard, bnds, env2, stbl);
        let c1 = (if al_truthy(&(base_true)) { gstr } else { concat(cond_base, " && ", gstr) });
        let cond_s = xar_indent_cont(xar_prepend_prev_negs(prev_conds, c1, "go"), pad);
        let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret, None);
        let hdr = concat(pad, (if al_truthy(&(first)) { "if " } else { "} else if " }), cond_s, " {\n");
        xar_go_render_match_or_guarded(scrut, tail(alts), guard, body, rem, mode, lvl, env, stbl, None, is_adt, multi_ret, cons(cond_base, prev_conds), cons(bstr, cons(bnd_s, cons(hdr, acc))))
    }
}

/// Emit an `if` / `else if` / `else` chain (or sequential `if` blocks in return mode) for Alien `match`
/// clauses with pattern predicates, bindings, `(or ...)` binding expansion, and `:when` guards.
pub fn xar_go_render_match_clauses(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, first: Val, is_adt: Val, multi_ret: Val, acc: Val) -> Val {
    if (al_truthy(&(first)) && acc.is_none() && (!(mode == "void"))) {
        xar_go_render_ret_match_clauses(scrut, clauses, mode, lvl, env, stbl, is_adt, multi_ret, None)
    } else if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_go_indent(lvl);
            let ret_nil = if al_truthy(&(first)) {
                xar_go_emit_nil_fallback(mode, lvl, multi_ret)
            } else {
                concat(pad, "} else {\n", xar_go_emit_nil_fallback(mode, al_wrap((lvl + 1)), multi_ret), pad, "}\n")
            };
            bytes_concat(reverse(cons(ret_nil, acc)))
        } else {
            let cls = (if (!al_truthy(&(first))) { cons(concat(xar_go_indent(lvl), "}\n"), acc) } else { acc });
            bytes_concat(reverse(cls))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_go_render_match_clauses(scrut, rem, mode, lvl, env, stbl, first, is_adt, multi_ret, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            if al_truthy(&(xar_pat_has_or_binds_in_p(pat, env, stbl))) {
                let alts = xar_pat_expand_ors_in(pat, env, stbl);
                if al_truthy(&(has_g)) {
                    xar_go_render_match_or_guarded(scrut, alts, guard, body, rem, mode, lvl, env, stbl, first, is_adt, multi_ret, None, acc)
                } else {
                    xar_go_render_match_clauses(scrut, xar_or_plain_clauses(alts, body, rem), mode, lvl, env, stbl, first, is_adt, multi_ret, acc)
                }
            } else {
                let is_wild = if al_eq(pat, sym("_")) {
                    true
                } else {
                    (if al_truthy(&(is_adt)) { al_eq(pat, true) } else { None })
                };
                let cond_base = (if al_truthy(&(is_wild)) { "true" } else { xar_go_pat_cond(pat, scrut, env, stbl) });
                let base_true = (cond_base == "true");
                let is_else = (if (!al_truthy(&(has_g))) { base_true } else { None });
                let pad = xar_go_indent(lvl);
                let bnds = if al_truthy(&(is_wild)) {
                    None
                } else {
                    reverse(xar_go_pat_collect_binds(pat, scrut, env, stbl, None))
                };
                let (env2, bnd_s) = xar_go_emit_pat_binds(bnds, al_wrap((lvl + 1)), env, None);
                let gstr = if al_truthy(&(has_g)) {
                    xar_go_render_guard_with_binds(guard, bnds, env2, stbl)
                } else {
                    None
                };
                let cond_s = (if (!al_truthy(&(has_g))) { cond_base } else { (if al_truthy(&(base_true)) { gstr } else { xar_fmt_bin_chain(vec![cond_base, gstr], "&&", "\t", 92) }) });
                let cond_i = xar_indent_cont(cond_s, pad);
                let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env2, stbl, multi_ret, None);
                if (al_truthy(&(first)) && al_truthy(&(is_else))) {
                    let (_e, bs0) = xar_go_emit_pat_binds(bnds, lvl, env, None);
                    let b0 = xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, None);
                    bytes_concat(reverse(cons(b0, cons(bs0, acc))))
                } else {
                    let hdr = (if al_truthy(&(first)) { concat(pad, "if ", cond_i, " {\n") } else { (if al_truthy(&(is_else)) { concat(pad, "} else {\n") } else { concat(pad, "} else if ", cond_i, " {\n") }) });
                    if al_truthy(&(is_else)) {
                        bytes_concat(reverse(cons(concat(pad, "}\n"), cons(bstr, cons(bnd_s, cons(hdr, acc))))))
                    } else {
                        xar_go_render_match_clauses(scrut, rem, mode, lvl, env, stbl, None, is_adt, multi_ret, cons(bstr, cons(bnd_s, cons(hdr, acc))))
                    }
                }
            }
        }
    }
}

/// True when S is a simple call expression safe as a bare void Go statement (no leading parens/ops).
pub fn xar_go_call_stmt_p(s: Val) -> Val {
    let n = s.len();
    if (n >= 3) {
        if (al_at(s, al_wrap((n - 1))) == 41) {
            if al_truthy(&({
                    let c0 = al_at(s, 0);
                    (((c0 >= 97) && (c0 <= 122)) || (((c0 >= 65) && (c0 <= 90)) || (c0 == 95)))
                })) {
                {
                    let p = string_find(s, "(", 0);
                    (
                        (p > 0) &&
                        (!(al_truthy(&(xar_str_contains_p((&s[0..p] /* approximate: byte-string sub, panics off a UTF-8 boundary */), " ")))))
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
}

/// Emit a rendered Go expression as a `return` statement in return mode or a bare call / `_ =` statement in void mode.
pub fn xar_go_emit_ret_str(s: Val, mode: Val, lvl: Val, _multi_ret: Val) -> Val {
    let pad = xar_go_indent(lvl);
    let s2 = xar_indent_cont(s, pad);
    if (mode == "void") {
        if al_truthy(&(xar_go_call_stmt_p(s))) {
            concat(pad, s2, "\n")
        } else {
            concat(pad, "_ = ", s2, "\n")
        }
    } else {
        concat(pad, "return ", s2, "\n")
    }
}

/// Emit a fallback return statement for empty return-mode blocks, or empty text in void mode.
pub fn xar_go_emit_pass(mode: Val, lvl: Val, multi_ret: Val) -> Val {
    xar_go_emit_nil_fallback(mode, lvl, multi_ret)
}

/// Format a single Go local binding as `_ =`, typed `var`, or short `:=` declaration with optional `// !unique` marker.
pub fn xar_go_emit_let_line(nm: Val, rstr: Val, ty_s: Val, is_u: Val, pad: Val) -> Val {
    let r2 = xar_indent_cont(rstr, pad);
    let ucmt = (if al_truthy(&(is_u)) { " // !unique" } else { "" });
    if (nm == "_") {
        concat(pad, "_ = ", r2, ucmt, "\n")
    } else if (!ty_s.is_none()) {
        concat(pad, "var ", nm, " ", ty_s, " = ", r2, ucmt, "\n")
    } else {
        concat(pad, nm, " := ", r2, ucmt, "\n")
    }
}

/// Evaluate parallel `let`/`par-let` RHS expressions in the outer scope before allocating fresh Go names for the LHS bindings.
pub fn xar_go_let_prep_loop(bnds: Val, outer_env: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let rstr = xar_go_render_expr(rhs, outer_env, stbl);
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        let ty_s = if al_truthy(&(has_ty)) {
            xar_go_render_type(ty, xar_env_kw(env), outer_env, stbl)
        } else {
            None
        };
        let is_u = (if al_truthy(&(has_ty)) { xar_ty_is_unique_p(ty) } else { None });
        xar_go_let_prep_loop(tail(bnds), outer_env, env2, stbl, cons(vec![nm, rstr, ty_s, is_u], acc))
    }
}

/// Emit prepared `let`/`par-let` variable declarations at the requested Go indentation level.
pub fn xar_go_emit_let_bnds(pbnds: Val, lvl: Val, acc: Val) -> Val {
    if pbnds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let b = head(pbnds);
        let line = xar_go_emit_let_line(al_at(b, 0), al_at(b, 1), al_at(b, 2), al_at(b, 3), xar_go_indent(lvl));
        xar_go_emit_let_bnds(tail(pbnds), lvl, cons(line, acc))
    }
}

/// Emit sequential `let*` bindings in Go, extending the lexical scope after each binding so later RHS forms see earlier names.
pub fn xar_go_letstar_emit_loop(bnds: Val, lvl: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (env, bytes_concat(reverse(acc)))
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let rstr = xar_go_render_expr(rhs, env, stbl);
        let (sym_2, has_ty, ty) = xar_split_let_lhs(lhs);
        let ty_s = (if al_truthy(&(has_ty)) { xar_go_render_type(ty, xar_env_kw(env), env, stbl) } else { None });
        let is_u = (if al_truthy(&(has_ty)) { xar_ty_is_unique_p(ty) } else { None });
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        let line = xar_go_emit_let_line(nm, rstr, ty_s, is_u, xar_go_indent(lvl));
        xar_go_letstar_emit_loop(tail(bnds), lvl, env2, stbl, cons(line, acc))
    }
}

/// Allocate Go target variable names for `mv-let`/`bind` and track whether at least one non-blank variable requires `:=`.
pub fn xar_go_mvlet_bind_loop(vars: Val, env: Val, acc: Val, has_nonwild: Val) -> Val {
    if vars.is_none() {
        (reverse(acc), env, has_nonwild)
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(vars));
        let (nm, env2) = xar_go_env_alloc_wild(sym_2, env);
        xar_go_mvlet_bind_loop(tail(vars), env2, cons(nm, acc), (if al_truthy(&(has_nonwild)) { has_nonwild } else { (!(nm == "_")) }))
    }
}

/// Emit a Go multi-value destructuring assignment for `mv-let`/`bind`, unpacking direct `(values ...)` producers cleanly.
pub fn xar_go_emit_mvlet(vars: Val, prod: Val, lvl: Val, env: Val, stbl: Val) -> Val {
    let pad = xar_go_indent(lvl);
    if (vars.is_none() || (!al_truthy(&(xar_proper_list_p(vars))))) {
        (env, xar_go_emit_ret_str(xar_go_render_expr(prod, env, stbl), "void", lvl, None))
    } else {
        let (nms, env2, has_nw) = xar_go_mvlet_bind_loop(vars, env, None, None);
        let op = (if al_truthy(&(has_nw)) { " := " } else { " = " });
        let rhs = if (pairp(prod) &&
                symbolp(head(prod)) &&
                al_eq(head(prod), sym("values")) &&
                (xar_proper_list_len(tail(prod)) == xar_proper_list_len(nms))) {
            string_join(xar_go_render_expr_list(tail(prod), env, stbl, None), ", ")
        } else {
            xar_go_render_expr(prod, env, stbl)
        };
        (env2, concat(pad, string_join(nms, ", "), op, rhs, "\n"))
    }
}

/// Render nested `(if ...)` trees as flat Go `if` / `else if` / `else` chains, omitting empty `else` blocks in void mode.
pub fn xar_go_render_if_chain(tst: Val, thn: Val, els: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_first: Val, multi_ret: Val, acc: Val) -> Val {
    let pad = xar_go_indent(lvl);
    let cstr = xar_indent_cont(xar_go_render_cond(tst, env, stbl), pad);
    let hdr = concat(pad, (if al_truthy(&(is_first)) { "if " } else { "} else if " }), cstr, " {\n");
    let thn_s = xar_go_render_stmts(vec![thn], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
    let acc1 = cons(thn_s, cons(hdr, acc));
    if (pairp(els) &&
        symbolp(head(els)) &&
        al_eq(head(els), sym("if")) &&
        (xar_proper_list_len(tail(els)) >= 2)) {
        let ea = tail(els);
        let et = head(ea);
        let eth = head(tail(ea));
        let eel = (if pairp(tail(tail(ea))) { head(tail(tail(ea))) } else { None });
        xar_go_render_if_chain(et, eth, eel, mode, lvl, env, stbl, None, multi_ret, acc1)
    } else if (els.is_none() && (mode == "void")) {
        bytes_concat(reverse(cons(concat(pad, "}\n"), acc1)))
    } else if (els.is_none() && (mode == "ret-typed")) {
        let ehdr = concat(pad, "} else {\n");
        bytes_concat(
            reverse(
                cons(
                    concat(pad, "}\n"),
                    cons(xar_go_emit_nil_fallback(mode, al_wrap((lvl + 1)), multi_ret), cons(ehdr, acc1))
                )
            )
        )
    } else {
        let ehdr = concat(pad, "} else {\n");
        let els_s = xar_go_render_stmts(vec![els], mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
        bytes_concat(reverse(cons(concat(pad, "}\n"), cons(els_s, cons(ehdr, acc1)))))
    }
}

/// Render `(cond ...)` clauses as Go `if` / `else if` / `else` statements, preserving single-eval test-only clauses.
pub fn xar_go_render_cond_chain(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, is_first: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        if (!(mode == "void")) {
            let pad = xar_go_indent(lvl);
            let tail_2 = if al_truthy(&(is_first)) {
                xar_go_emit_nil_fallback(mode, lvl, multi_ret)
            } else {
                concat(pad, "} else {\n", xar_go_emit_nil_fallback(mode, al_wrap((lvl + 1)), multi_ret), pad, "}\n")
            };
            bytes_concat(reverse(cons(tail_2, acc)))
        } else if al_truthy(&(is_first)) {
            bytes_concat(reverse(acc))
        } else {
            bytes_concat(reverse(cons(concat(xar_go_indent(lvl), "}\n"), acc)))
        }
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_go_render_cond_chain(rem, mode, lvl, env, stbl, is_first, multi_ret, acc)
        } else {
            let tst = head(cl);
            let no_body = tail(cl).is_none();
            let body = (if al_truthy(&(no_body)) { vec![tst] } else { tail(cl) });
            let is_else = (
                (al_eq(tst, true) && xar_env_rmap(env).get("t").is_none()) ||
                (pairp(tst) && (al_eq(head(tst), sym("quote")) && al_eq(head(tail(tst)), true)))
            );
            let pad = xar_go_indent(lvl);
            if al_truthy(&(is_else)) {
                if al_truthy(&(is_first)) {
                    bytes_concat(reverse(cons(xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, None), acc)))
                } else {
                    let hdr = concat(pad, "} else {\n");
                    let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                    bytes_concat(reverse(cons(concat(pad, "}\n"), cons(bstr, cons(hdr, acc)))))
                }
            } else if al_truthy(&(no_body)) {
                let (cv, env2) = xar_go_env_alloc(sym("__xar_cond"), env);
                let tstr = xar_indent_cont(xar_go_render_expr(tst, env, stbl), pad);
                let hdr = concat(pad, (if al_truthy(&(is_first)) { "if " } else { "} else if " }), cv, " := ", tstr, "; alTruthy(", cv, ") {\n");
                let bstr = xar_go_emit_ret_str(cv, mode, al_wrap((lvl + 1)), multi_ret);
                xar_go_render_cond_chain(rem, mode, lvl, env2, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            } else {
                let cstr = xar_indent_cont(xar_go_render_cond(tst, env, stbl), pad);
                let hdr = concat(pad, (if al_truthy(&(is_first)) { "if " } else { "} else if " }), cstr, " {\n");
                let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                xar_go_render_cond_chain(rem, mode, lvl, env, stbl, None, multi_ret, cons(bstr, cons(hdr, acc)))
            }
        }
    }
}

/// Render a list of `(case ...)` datum keys as comma-separated Go `case` literal expressions.
pub fn xar_go_switch_keys_list(ks: Val, acc: Val) -> Val {
    if (!pairp(ks)) {
        string_join(reverse(acc), ", ")
    } else {
        xar_go_switch_keys_list(tail(ks), cons(xar_go_render_quote(head(ks)), acc))
    }
}

/// Emit Go `switch` `case`/`default` arms, dropping unreachable clauses after the first `t`/`else` default and filling missing returns.
pub fn xar_go_render_switch_clauses(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, has_def: Val, multi_ret: Val, acc: Val) -> Val {
    if clauses.is_none() {
        let acc2 = if ((!al_truthy(&(has_def))) && (!(mode == "void"))) {
            cons(
                concat(xar_go_indent(lvl), "default:\n", xar_go_emit_nil_fallback(mode, al_wrap((lvl + 1)), multi_ret)),
                acc
            )
        } else {
            acc
        };
        bytes_concat(reverse(acc2))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_go_render_switch_clauses(rem, mode, lvl, env, stbl, has_def, multi_ret, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let is_else = xar_case_default_p(kpat);
            let pad = xar_go_indent(lvl);
            let keys = (if al_truthy(&(is_else)) { None } else { xar_case_keys(kpat) });
            if ((!al_truthy(&(is_else))) && keys.is_none()) {
                xar_go_render_switch_clauses(rem, mode, lvl, env, stbl, has_def, multi_ret, acc)
            } else if (al_truthy(&(is_else)) && al_truthy(&(has_def))) {
                xar_go_render_switch_clauses(None, mode, lvl, env, stbl, has_def, multi_ret, acc)
            } else {
                let lbl = if al_truthy(&(is_else)) {
                    concat(pad, "default:\n")
                } else {
                    concat(pad, "case ", xar_go_switch_keys_list(keys, None), ":\n")
                };
                let bstr = xar_go_render_stmts(body, mode, al_wrap((lvl + 1)), env, stbl, multi_ret, None);
                xar_go_render_switch_clauses((if al_truthy(&(is_else)) { None } else { rem }), mode, lvl, env, stbl, (if al_truthy(&(has_def)) { has_def } else { is_else }), multi_ret, cons(bstr, cons(lbl, acc)))
            }
        }
    }
}

/// Render `(case ...)` as a Go `switch`, binding the key to a local variable first so composite literals cannot collide with `{`.
pub fn xar_go_render_case_stmt(key: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let pad = xar_go_indent(lvl);
    let kstr = xar_indent_cont(xar_go_render_expr(key, env, stbl), pad);
    let (kv, env2) = xar_go_env_alloc(sym("__xar_case_k"), env);
    concat(pad, kv, " := ", kstr, "\n", pad, "switch ", kv, " {\n", xar_go_render_switch_clauses(clauses, mode, lvl, env2, stbl, None, multi_ret, None), pad, "}\n")
}

/// Render `(match ...)` in Go by binding the scrutinee once (widening direct ADT constructor
/// literals to `any` so Go type assertions stay valid), propagating any known local struct type,
/// and emitting the clause `if`/`else if` chain.
pub fn xar_go_render_match_stmt(scrut: Val, clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let pad = xar_go_indent(lvl);
    let sstr = xar_indent_cont(xar_go_render_expr(scrut, env, stbl), pad);
    let is_adt = xar_match_adt_in_p(clauses, env, stbl);
    let is_adt_lit = al_or(
        if pairp(scrut) {
            if symbolp(head(scrut)) {
                xar_adt_ctor_head_p(head(scrut).to_string(), env, stbl)
            } else {
                None
            }
        } else {
            None
        },
        || if symbolp(scrut) {
            if xar_env_rmap(env).get(scrut.to_string()).is_none() {
                xar_adt_zero_field_in_p(scrut, env, stbl)
            } else {
                None
            }
        } else {
            None
        }
    );
    let (mv, env2) = xar_go_env_alloc(sym("__xar_m"), env);
    let slt = if (symbolp(scrut) && (!stbl.is_none())) {
        stbl.get(concat("__go_ltype_", sstr))
    } else {
        None
    };
    let stbl2 = (if stringp(slt) { map_put(stbl, concat("__go_ltype_", mv), slt) } else { stbl });
    let mstr = xar_go_render_match_clauses(mv, clauses, mode, lvl, env2, stbl2, true, is_adt, multi_ret, None);
    let bind_s = (if (!(al_truthy(&(xar_str_contains_p(mstr, mv))))) { concat(pad, "_ = ", sstr, "\n") } else { (if al_truthy(&(is_adt_lit)) { concat(pad, "var ", mv, " any = ", sstr, "\n") } else { concat(pad, mv, " := ", sstr, "\n") }) });
    concat(bind_s, mstr)
}

/// Render `(recv-match ...)` in Go using `alRecv()` or `alRecvTimeout(...)` with timeout and message-matching branches.
pub fn xar_go_render_recv_match_stmt(clauses: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(clauses, None);
    let pad = xar_go_indent(lvl);
    let is_adt = xar_match_adt_in_p(pcls, env, stbl);
    if (!al_truthy(&(has_after))) {
        let (mv, env2) = xar_go_env_alloc(sym("__xar_msg"), env);
        concat(pad, mv, " := alRecv() // recv-match\n", if pcls.is_none() {
            xar_go_emit_pass(mode, lvl, multi_ret)
        } else {
            xar_go_render_match_clauses(mv, pcls, mode, lvl, env2, stbl, true, is_adt, multi_ret, None)
        })
    } else {
        let (msgv, env1) = xar_go_env_alloc(sym("__xar_msg"), env);
        let (mv, env2) = xar_go_env_alloc(sym("__xar_m"), env1);
        let tstr = xar_go_render_expr(to_e, env, stbl);
        let pad1 = xar_go_indent(al_wrap((lvl + 1)));
        let astr = xar_go_render_stmts(abody, mode, al_wrap((lvl + 1)), env1, stbl, multi_ret, None);
        let mstr = if pcls.is_none() {
            xar_go_emit_pass(mode, al_wrap((lvl + 1)), multi_ret)
        } else {
            xar_go_render_match_clauses(mv, pcls, mode, al_wrap((lvl + 1)), env2, stbl, true, is_adt, multi_ret, None)
        };
        concat(pad, msgv, " := alRecvTimeout(", tstr, ") // recv-match\n", pad, "if ", msgv, " == nil {\n", astr, pad, "} else {\n", (if pcls.is_none() { "" } else { concat(pad1, mv, " := alAt(", msgv, ", 1)\n") }), mstr, pad, "}\n")
    }
}

/// Render a sequence of Alien body forms into Go statements in either `ret` or `void` mode, wrapping
/// non-tail binding blocks in `{ ... }` so sequential `let`/`let*` bindings never redeclare Go locals.
pub fn xar_go_render_stmts(stmts: Val, mode: Val, lvl: Val, env: Val, stbl: Val, multi_ret: Val, acc: Val) -> Val {
    if stmts.is_none() {
        bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
    } else {
        let cur = head(stmts);
        let rem = tail(stmts);
        if pairp(rem) {
            let s1 = if al_truthy(&(xar_stmt_needs_block_p(cur, true))) {
                {
                    let pad = xar_go_indent(lvl);
                    concat(pad, "{\n", xar_go_render_stmts(vec![cur], "void", al_wrap((lvl + 1)), env, stbl, None, None), pad, "}\n")
                }
            } else {
                xar_go_render_stmts(vec![cur], "void", lvl, env, stbl, None, None)
            };
            xar_go_render_stmts(rem, mode, lvl, env, stbl, multi_ret, cons(s1, acc))
        } else if (pairp(cur) && symbolp(head(cur))) {
            let hn = head(cur).to_string();
            let args = tail(cur);
            if (hn == "progn") {
                if args.is_none() {
                    bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
                } else {
                    xar_go_render_stmts(args, mode, lvl, env, stbl, multi_ret, acc)
                }
            } else if (hn == "with-arena") {
                let pad = xar_go_indent(lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                bytes_concat(
                    reverse(
                        cons(
                            concat(pad, "// with-arena\n", xar_go_render_stmts(cbody, mode, lvl, env, stbl, multi_ret, None)),
                            acc
                        )
                    )
                )
            } else if (al_truthy(&(xar_str_eq2(hn, "let", "par-let"))) && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                let is_par = (hn == "par-let");
                let pad = xar_go_indent(lvl);
                if (!al_truthy(&(xar_proper_list_p(bnds)))) {
                    xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                } else {
                    let (pbnds, env2) = xar_go_let_prep_loop(bnds, env, env, stbl, None);
                    let cmt = (if al_truthy(&(is_par)) { concat(pad, "// par-let\n") } else { "" });
                    let bstr = concat(cmt, xar_go_emit_let_bnds(pbnds, lvl, None));
                    xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
                }
            } else if ((hn == "let*") && pairp(args)) {
                let bnds = head(args);
                let body = (if tail(args).is_none() { vec![None] } else { tail(args) });
                if (!al_truthy(&(xar_proper_list_p(bnds)))) {
                    xar_go_render_stmts(body, mode, lvl, env, stbl, multi_ret, acc)
                } else {
                    let (env2, bstr) = xar_go_letstar_emit_loop(bnds, lvl, env, stbl, None);
                    xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
                }
            } else if (al_truthy(&(xar_str_eq2(hn, "mv-let", "bind"))) && pairp(args) && pairp(tail(args))) {
                let vars = head(args);
                let prod = head(tail(args));
                let body = (if tail(tail(args)).is_none() { vec![None] } else { tail(tail(args)) });
                let (env2, bstr) = xar_go_emit_mvlet(vars, prod, lvl, env, stbl);
                xar_go_render_stmts(body, mode, lvl, env2, stbl, multi_ret, cons(bstr, acc))
            } else if (hn == "if") {
                let n = xar_proper_list_len(args);
                if (n < 2) {
                    bytes_concat(reverse(cons(xar_go_emit_pass(mode, lvl, multi_ret), acc)))
                } else {
                    let tst = head(args);
                    let thn = head(tail(args));
                    let els = (if (n >= 3) { head(tail(tail(args))) } else { None });
                    let s = xar_go_render_if_chain(tst, thn, els, mode, lvl, env, stbl, true, multi_ret, None);
                    bytes_concat(reverse(cons(s, acc)))
                }
            } else if (hn == "cond") {
                bytes_concat(reverse(cons(xar_go_render_cond_chain(args, mode, lvl, env, stbl, true, multi_ret, None), acc)))
            } else if (hn == "->>") {
                xar_go_render_stmts(vec![xar_desugar_thread(args, env)], mode, lvl, env, stbl, multi_ret, acc)
            } else if ((hn == "case") && pairp(args)) {
                bytes_concat(reverse(cons(xar_go_render_case_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            } else if ((hn == "match") && pairp(args)) {
                bytes_concat(reverse(cons(xar_go_render_match_stmt(head(args), tail(args), mode, lvl, env, stbl, multi_ret), acc)))
            } else if ((hn == "recv-match") && pairp(args)) {
                bytes_concat(reverse(cons(xar_go_render_recv_match_stmt(args, mode, lvl, env, stbl, multi_ret), acc)))
            } else if (hn == "error") {
                let pad = xar_go_indent(lvl);
                let vals = xar_go_render_expr_list(args, env, stbl, None);
                let arg_s = al_list_head_or(vals, "\"error\"");
                bytes_concat(reverse(cons(concat(pad, "panic(", arg_s, ")\n"), acc)))
            } else if ((hn == "setq") && (xar_proper_list_len(args) == 2) && symbolp(head(args))) {
                let pad = xar_go_indent(lvl);
                let vnm = xar_go_env_lookup(head(args).to_string(), env, stbl);
                let val = xar_indent_cont(xar_go_render_expr(head(tail(args)), env, stbl), pad);
                let asgn = concat(pad, vnm, " = ", val, "\n");
                let tail_2 = (if (mode == "void") { "" } else { concat(pad, "return ", vnm, "\n") });
                bytes_concat(reverse(cons(concat(asgn, tail_2), acc)))
            } else if ((hn == "while") && pairp(args)) {
                let pad = xar_go_indent(lvl);
                let cstr = xar_indent_cont(xar_go_render_cond(head(args), env, stbl), pad);
                let bstr = xar_go_render_stmts(tail(args), "void", al_wrap((lvl + 1)), env, stbl, None, None);
                let loop_s = concat(pad, "for ", cstr, " {\n", bstr, pad, "}\n");
                let tail_2 = (if (mode == "void") { "" } else { xar_go_emit_ret_str("nil", mode, lvl, multi_ret) });
                bytes_concat(reverse(cons(concat(loop_s, tail_2), acc)))
            } else if (hn == "catch-return") {
                let pad = xar_go_indent(lvl);
                let cbody = (if args.is_none() { vec![None] } else { args });
                let stbl_any = (if stbl.is_none() { None } else { map_put(stbl, "__go_cur_ret_ty", None) });
                let bstr = xar_go_render_stmts(cbody, "ret", al_wrap((lvl + 1)), env, stbl_any, None, None);
                let call = concat("alCatchReturn(func() any {\n", bstr, pad, "})");
                bytes_concat(reverse(cons(xar_go_emit_ret_str(call, mode, lvl, multi_ret), acc)))
            } else if (hn == "return-val") {
                let pad = xar_go_indent(lvl);
                let vstr = if args.is_none() {
                    "nil"
                } else {
                    xar_indent_cont(xar_go_render_expr(head(args), env, stbl), pad)
                };
                bytes_concat(reverse(cons(concat(pad, "alReturnVal(", vstr, ")\n"), acc)))
            } else if (hn == "values") {
                let vals = xar_go_render_expr_list(args, env, stbl, None);
                let n = xar_proper_list_len(vals);
                let pad = xar_go_indent(lvl);
                if (mode == "void") {
                    bytes_concat(reverse(cons(concat(pad, "_ = alValues(", xar_indent_cont(string_join(vals, ", "), pad), ")\n"), acc)))
                } else if (n == 0) {
                    bytes_concat(reverse(cons(concat(pad, "return nil\n"), acc)))
                } else if (n == 1) {
                    bytes_concat(reverse(cons(concat(pad, "return ", xar_indent_cont(head(vals), pad), "\n"), acc)))
                } else if al_truthy(&(multi_ret)) {
                    bytes_concat(reverse(cons(concat(pad, "return ", xar_indent_cont(string_join(vals, ", "), pad), "\n"), acc)))
                } else {
                    bytes_concat(reverse(cons(concat(pad, "return alValues(", xar_indent_cont(string_join(vals, ", "), pad), ")\n"), acc)))
                }
            } else {
                let estr = if (mode == "void") {
                    xar_go_render_expr(cur, env, stbl)
                } else {
                    xar_go_render_ret_expr(cur, env, stbl)
                };
                bytes_concat(reverse(cons(xar_go_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
            }
        } else {
            let estr = if (mode == "void") {
                xar_go_render_expr(cur, env, stbl)
            } else {
                xar_go_render_ret_expr(cur, env, stbl)
            };
            bytes_concat(reverse(cons(xar_go_emit_ret_str(estr, mode, lvl, multi_ret), acc)))
        }
    }
}

/// Record rendered Go parameter types in the function-local symbol table so `match` can recognize
/// concrete 1-variant struct scrutinees.
pub fn xar_go_record_param_types(pnames: Val, ptypes: Val, stbl: Val) -> Val {
    if (pnames.is_none() || ptypes.is_none()) {
        stbl
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        xar_go_record_param_types(tail(pnames), tail(ptypes), if (stringp(ty) && (!(ty == "any"))) {
            map_put(stbl, concat("__go_ltype_", nm), ty)
        } else {
            stbl
        })
    }
}

/// Format bound parameter names and Go types into a parameter list, emitting `...T` for variadic `&rest` parameters.
pub fn xar_go_fmt_params(pnames: Val, ptypes: Val, has_rest: Val, acc: Val) -> Val {
    if pnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        let nm = head(pnames);
        let ty = head(ptypes);
        let is_last = tail(pnames).is_none();
        let entry = if (al_truthy(&(has_rest)) && al_truthy(&(is_last))) {
            concat(nm, " ...", ty)
        } else {
            concat(nm, " ", ty)
        };
        xar_go_fmt_params(tail(pnames), tail(ptypes), has_rest, cons(entry, acc))
    }
}

/// Render a top-level or module `def`/`defun`/`def-`/`defmacro` as a Go `func` (with optional generic type params) or `var` constant.
pub fn xar_go_render_defun_env(form: Val, kind_tag: Val, env0: Val, stbl: Val) -> Val {
    let (_fn_sym, fn_raw, tparams0) = xar_split_fn_hdr(head(tail(form)));
    let (tparams, evars) = xar_partition_tparams(tparams0);
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_env_kw(env0);
    let cm = xar_env_curmod(env0);
    let base_fn = xar_go_sanitize_ident(fn_raw, kw);
    let fn_name = if ((!cm.is_none()) && (!(al_truthy(&(xar_go_sole_mod_p(cm, stbl)))))) {
        xar_go_fix_head(concat(xar_go_mod_flat_pfx(cm, kw), "__", base_fn), kw)
    } else {
        base_fn
    };
    let mod_ctx = xar_env_to_mod_ctx(env0);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let bounds = xar_tparam_bounds(tparams, xar_hdr_constraints(head(tail(form))), None);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let req_note = if al_truthy(&(xar_any_bounds_p(bounds))) {
        concat("// requires: ", xar_sanitize_comment(xar_bounds_note(tvars, bounds, stbl, kw, None), None), " (checked by Alien; Go reaches impls through the trait forwarders)\n")
    } else {
        ""
    };
    let evset = (if evars.is_none() { None } else { xar_tparam_strs_to_set(evars, HashMap::new()) });
    let stbl_tp = xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset);
    if (!(params.is_none() || pairp(params) || symbolp(params))) {
        concat("var ", fn_name, " = ", xar_go_render_expr(params, env0, stbl), "\n\n")
    } else {
        let (has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body) = xar_split_defun_parts_ev(rest, evset);
        let (ret_ty_expr, has_rpred, rpred) = if al_truthy(&(has_ret)) {
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
} else {
    (None, None, None)
};
        let (pnames, ptypes, has_rest, param_reqs, uniq_ps, env1) = xar_go_bind_params(params, (kind_tag == "macro"), env0, stbl_tp);
        let stbl_fn = xar_go_record_param_types(pnames, ptypes, stbl_tp);
        let reqs = xar_append_fast(param_reqs, reqs0);
        let ens = (if al_truthy(&(has_rpred)) { cons(rpred, ens0) } else { ens0 });
        let inferred_mv = (if al_truthy(&(has_ret)) { 0 } else { xar_go_body_values_arity(body) });
        let multi_ret = al_or(
            (if al_truthy(&(has_ret)) { xar_go_multi_ret_ty_p(ret_ty_expr) } else { None }),
            || (inferred_mv >= 2)
        );
        let ret_ann = (if al_truthy(&(has_ret)) { xar_go_render_ret_type_tp(ret_ty_expr, kw, env1, stbl_fn, tpset) } else { (if (inferred_mv >= 2) { xar_go_any_tuple(inferred_mv, None) } else { "any" }) });
        let ret_mode = (if ((ret_ann == "any") || (ret_ann.len() == 0)) { "ret" } else { "ret-typed" });
        let stbl_body = if ((ret_mode == "ret-typed") && (!al_truthy(&(multi_ret)))) {
            map_put(stbl_fn, "__go_cur_ret_ty", ret_ann)
        } else {
            map_put(stbl_fn, "__go_cur_ret_ty", None)
        };
        let ret_sp = (if (ret_ann.len() == 0) { "" } else { concat(" ", ret_ann) });
        let uniq_all = if (al_truthy(&(has_ret)) && al_truthy(&(xar_ty_is_unique_p(ret_ty_expr)))) {
            xar_append_fast(uniq_ps, vec![concat("-> ", ret_ty_expr.to_string())])
        } else {
            uniq_ps
        };
        let cap_s = (if al_truthy(&(has_cap)) { xar_fmt_cap_spec(cap_spec) } else { (if (!evars.is_none()) { string_join(evars, " ") } else { None }) });
        let kind_cmt = (if (kind_tag == "local") { "// local\n" } else { (if (kind_tag == "macro") { "// macro\n" } else { "" }) });
        let cap_cmt = if cap_s.is_none() {
            ""
        } else {
            concat("// !caps: ", xar_sanitize_comment(cap_s, None), "\n")
        };
        let uniq_cmt = if uniq_all.is_none() {
            ""
        } else {
            concat("// !unique: ", xar_sanitize_comment(string_join(uniq_all, ", "), None), "\n")
        };
        let dec_s = xar_go_render_contract_comments(decs, "decreases", env1, stbl_fn, None);
        let req_s = xar_go_render_contract_asserts(reqs, "requires", env1, stbl_fn, None);
        let pstr = xar_go_fmt_params(pnames, ptypes, has_rest, None);
        let bstr = (if ens.is_none() { xar_go_render_stmts(body, ret_mode, 1, env1, stbl_body, multi_ret, None) } else { (if al_truthy(&(multi_ret)) { concat(xar_go_render_contract_comments(ens, "ensures", env1, stbl_fn, None), xar_go_render_stmts(body, ret_mode, 1, env1, stbl_body, multi_ret, None)) } else { {
            let (res_nm, env_ens) = xar_go_env_alloc(sym("result"), env1);
            let res_bind = if (tail(body).is_none() && (!al_truthy(&(xar_go_compound_form_p(head(body)))))) {
                concat("\t", res_nm, " := ", xar_go_render_ret_expr(head(body), env1, stbl_body), "\n")
            } else {
                concat("\t", res_nm, " := func()", ret_sp, " {\n", xar_go_render_stmts(body, ret_mode, 2, env1, stbl_body, None, None), "\t}()\n")
            };
            concat(res_bind, xar_go_render_contract_asserts(ens, "ensures", env_ens, stbl_fn, None), "\treturn ", res_nm, "\n")
        } }) });
        concat(kind_cmt, req_note, cap_cmt, uniq_cmt, "func ", fn_name, tdecl, "(", pstr, ")", ret_sp, " {\n", dec_s, req_s, bstr, "}\n\n")
    }
}

/// Convert generic type parameter names to PascalCase Go type parameter identifiers.
pub fn xar_go_pascal_tparams(tparams: Val, kw: Val, acc: Val) -> Val {
    if tparams.is_none() {
        reverse(acc)
    } else {
        xar_go_pascal_tparams(tail(tparams), kw, cons(xar_go_pascal_ident(head(tparams), kw), acc))
    }
}

/// Format Go generic type parameter declarations as `[T any, U any]` when non-empty.
pub fn xar_go_fmt_tparams_decl(tvars: Val, acc: Val) -> Val {
    if tvars.is_none() {
        if acc.is_none() {
            ""
        } else {
            concat("[", string_join(reverse(acc), ", "), "]")
        }
    } else {
        xar_go_fmt_tparams_decl(tail(tvars), cons(concat(head(tvars), " any"), acc))
    }
}

/// Exported Go name of a trait resolved in `env`, prefixing non-sole inline modules (`M__Ord`)
/// and honoring the declaration's own casing.
pub fn xar_go_trait_name_in(traw: String, env: Val, stbl: Val, kw: Val) -> String {
    let tkey = xar_resolve_trait_key_env(traw, env, stbl);
    let tmod = xar_key_mod(tkey);
    let tbase = xar_key_base(tkey);
    let pbase = xar_go_pascal_ident(al_map_get_or(stbl, concat("__trait_pascal_", tkey), tbase), kw);
    if ((!tmod.is_none()) && (!(al_truthy(&(xar_go_sole_mod_p(tmod, stbl)))))) {
        xar_go_fix_head(concat(xar_go_mod_pascal_pfx(tmod, kw), "__", pbase), kw)
    } else {
        pbase
    }
}

/// Exported Go name of a trait without module scope.
pub fn xar_go_trait_name(traw: String, stbl: Val, kw: Val) -> String {
    xar_go_trait_name_in(traw, None, stbl, kw)
}

/// Format the `name Type` parameters of a Go trait method or generated forwarder.
pub fn xar_go_sig_params(params: Val, env: Val, stbl: Val, kw: Val, tpset: Val, acc: XarStrlist) -> String {
    if (!pairp(params)) {
        string_join(reverse(acc), ", ")
    } else {
        let (psym, has_ty, ty) = xar_split_typed_item(head(params));
        xar_go_sig_params(tail(params), env, stbl, kw, tpset, cons(
            concat(xar_go_sanitize_ident(psym.to_string(), kw), " ", (if al_truthy(&(has_ty)) { xar_go_render_type_tp(ty, kw, env, stbl, tpset) } else { "any" })),
            acc
        ))
    }
}

/// Argument list of a generated Go forwarder, the parameter names in declaration order.
pub fn xar_go_sig_args(params: Val, kw: Val, acc: XarStrlist) -> String {
    if (!pairp(params)) {
        string_join(reverse(acc), ", ")
    } else {
        let (psym, _ht, _ty) = xar_split_typed_item(head(params));
        xar_go_sig_args(tail(params), kw, cons(xar_go_sanitize_ident(psym.to_string(), kw), acc))
    }
}

/// Emit the method set of a Go trait interface.
pub fn xar_go_trait_methods(ms: Val, env: Val, stbl: Val, kw: Val, tpset: Val, acc: XarStrlist) -> String {
    if ms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let (mraw, params, has_ret, ret) = xar_trait_method_parts(head(ms));
        xar_go_trait_methods(tail(ms), env, stbl, kw, tpset, cons(
            concat("\t", xar_go_sanitize_ident(mraw, kw), "(", xar_go_sig_params(params, env, stbl, kw, tpset, None), ") ", if al_truthy(&(has_ret)) {
                xar_go_render_ret_type_tp(ret, kw, env, stbl, tpset)
            } else {
                "any"
            }, "\n"),
            acc
        ))
    }
}

/// Render a Wave-T9C trait as a Go constraint interface embedding its supertraits, plus the defaults
/// struct its impls embed.
pub fn xar_go_render_trait_env(f: Val, env: Val, stbl: Val) -> Val {
    let (traw, tyvar) = xar_trait_hdr(f);
    let kw = xar_env_kw(env);
    let tname = xar_go_trait_name_in(traw, env, stbl, kw);
    let tv = (if (tyvar == "") { "" } else { xar_go_pascal_ident(tyvar, kw) });
    let tpset = (if (tyvar == "") { None } else { map_put(HashMap::new(), tyvar, tv) });
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let body = xar_go_trait_methods(xar_trait_methods(f), env, stbl_tp, kw, tpset, None);
    let sups = xar_map_list(
        xar_trait_super_raws(f),
        (|r| {
            concat("\t", xar_go_trait_name_in(r, env, stbl, kw), (if (tv == "") { "" } else { concat("[", tv, "]") }), "\n")
        })
    );
    concat("// ", xar_sanitize_comment(xar_trait_note(tname), None), "\n", "type ", tname, (if (tv == "") { "" } else { concat("[", tv, " any]") }), " interface {\n", bytes_concat(sups), body, "}\n\n", xar_go_trait_defaults(f, tname, tv, env, stbl_tp, kw, tpset))
}

/// Go spelling of the reference a trait's defaults struct makes to one default's shared function,
/// resolved through the scope like any call so a module-homed function gets its flattened name.
pub fn xar_go_default_ref(tf: Val, mlow: String, env: Val, stbl: Val, kw: Val) -> String {
    xar_go_render_expr(xar_trait_default_ref(tf, mlow), env, stbl)
}

/// Collision-free Go name of the struct carrying a trait's default methods (`OrdDefaults`).
pub fn xar_go_defaults_name(tname: String, stbl: Val) -> String {
    xar_t11_fresh(concat(tname, "Defaults"), stbl)
}

/// Emit a trait's Go default-method helper: an empty generic struct whose methods forward to the
/// shared default functions, which every impl struct embeds so an omitted method is promoted from it.
pub fn xar_go_trait_defaults(f: Val, tname: String, tv: String, env: Val, stbl: Val, kw: Val, tpset: Val) -> String {
    let ds = xar_filter(
        xar_trait_defaults(f),
        (|d| {
            (!(al_truthy(&(xar_default_mono_p(f, d)))))
        })
    );
    if ds.is_none() {
        ""
    } else {
        let (traw, _tyv) = xar_trait_hdr(f);
        let dn = xar_go_defaults_name(tname, stbl);
        let recv = (if (tv == "") { dn } else { concat(dn, "[", tv, "]") });
        let tlow = string_downcase(traw);
        concat("// ", dn, " supplies ", tname, "'s default methods: an impl struct embeds it and inherits each method it omits.\n", "type ", dn, (if (tv == "") { "" } else { concat("[", tv, " any]") }), " struct{}\n\n", bytes_concat(
            xar_map_list(
                ds,
                (|d| {
                    let (params, has_ret, ret, _body) = xar_default_parts(d);
                    concat("func (", recv, ") ", xar_go_sanitize_ident(head(tail(d)).to_string(), kw), "(", xar_go_sig_params(params, env, stbl, kw, tpset, None), ") ", if al_truthy(&(has_ret)) {
                        xar_go_render_ret_type_tp(ret, kw, env, stbl, tpset)
                    } else {
                        "any"
                    }, " {\n", "\treturn ", xar_go_default_ref(f, string_downcase(head(tail(d)).to_string()), env, stbl, kw), "(", xar_go_sig_args(params, kw, None), ")\n}\n\n")
                })
            )
        ))
    }
}

/// Resolve a per-impl or forwarder function name in Go for module `mod`, applying the flattened
/// inline-module prefix when `mod` is non-nil and not the sole package module.
pub fn xar_go_mod_fn_name_for(raw: String, mod_: Val, stbl: Val, kw: Val) -> String {
    let base = xar_go_sanitize_ident(raw, kw);
    if ((!mod_.is_none()) && (!(al_truthy(&(xar_go_sole_mod_p(mod_, stbl)))))) {
        xar_go_fix_head(concat(xar_go_mod_flat_pfx(mod_, kw), "__", base), kw)
    } else {
        base
    }
}

/// Resolve a per-impl function name in Go using the active scope's enclosing module.
pub fn xar_go_mod_fn_name(raw: String, env: Val, stbl: Val, kw: Val) -> String {
    xar_go_mod_fn_name_for(raw, xar_env_curmod(env), stbl, kw)
}

/// Emit the Go dictionary methods of one impl, each forwarding to the per-impl function that carries
/// the rendered body (instantiated explicitly with a parameterized impl's type parameters).
pub fn xar_go_impl_methods(ds: Val, recv: String, base: String, env: Val, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let d = head(ds);
        let mlow = string_downcase(xar_impl_member_name(d));
        let lb = string_find(recv, "[", 0);
        let fn_ = concat(xar_go_mod_fn_name(concat(base, "-", mlow), env, stbl, kw), if (lb < 0) {
            ""
        } else {
            (&recv[lb..recv.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        });
        let (params, has_ret, ret) = xar_def_sig_parts(d);
        xar_go_impl_methods(tail(ds), recv, base, env, stbl, kw, cons(
            concat("func (", recv, ") ", xar_go_sanitize_ident(mlow, kw), "(", xar_go_sig_params(params, env, stbl, kw, None, None), ") ", (if al_truthy(&(has_ret)) { xar_go_render_ret_type(ret, kw, env, stbl) } else { "any" }), " {\n", "\treturn ", fn_, "(", xar_go_sig_args(params, kw, None), ")\n}\n\n"),
            acc
        ))
    }
}

/// Format the `x any, y any` parameter list a Go forwarder declares: one forwarder spans every impl
/// of the method, so its parameters stay dynamically typed and each clause asserts its own types.
pub fn xar_go_any_params(params: Val, kw: Val, acc: XarStrlist) -> String {
    if (!pairp(params)) {
        string_join(reverse(acc), ", ")
    } else {
        let (psym, _ht, _ty) = xar_split_typed_item(head(params));
        xar_go_any_params(tail(params), kw, cons(concat(xar_go_sanitize_ident(psym.to_string(), kw), " any"), acc))
    }
}

/// Format one impl clause's arguments using the forwarder's own parameter names `fnames`, asserting
/// each argument to the type that impl declares so impls with different parameter names stay valid.
pub fn xar_go_assert_args(fnames: XarStrlist, params: Val, env: Val, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    if (fnames.is_none() || (!pairp(params))) {
        string_join(reverse(acc), ", ")
    } else {
        let (_psym, has_ty, ty) = xar_split_typed_item(head(params));
        let nm = head(fnames);
        xar_go_assert_args(tail(fnames), tail(params), env, stbl, kw, cons(
            if al_truthy(&(has_ty)) {
                concat(nm, ".(", xar_go_render_type(ty, kw, env, stbl), ")")
            } else {
                nm
            },
            acc
        ))
    }
}

/// Emit one type-asserted `if` clause per impl record in a Go multi-impl forwarder, resolving each
/// impl's helper function and target type in that impl's own module scope, adding a `len(...)` check
/// for a length-indexed vector impl, instantiating a parameterized impl's function at `any` explicitly
/// (Go cannot infer it through a generic interface ADT), and leaving the last impl unguarded.
pub fn xar_go_forwarder_clauses(recs: Val, tkey: String, mlow: String, fnames: XarStrlist, vn: String, env: Val, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    if recs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let rec = head(recs);
        let f = xar_impl_rec_form(rec);
        let imod = xar_impl_rec_mod(rec);
        let ienv = xar_impl_rec_env(rec, env);
        let (_traw, ty) = xar_impl_hdr(f);
        let last = tail(recs).is_none();
        let d = head(xar_filter(
            xar_impl_members(f),
            (|m| {
                (string_downcase(xar_impl_member_name(m)) == mlow)
            })
        ));
        let cs = xar_impl_cons(f);
        let fn_ = concat(xar_go_mod_fn_name_for(concat(xar_impl_base_raw_in(tkey, imod, ty), "-", mlow), imod, stbl, kw), if cs.is_none() {
            ""
        } else {
            concat("[", string_join(
                xar_map_list(
                    cs,
                    (|_c| {
                        "any"
                    })
                ),
                ", "
            ), "]")
        });
        let stbl_a = xar_go_any_tparams_stbl(f, stbl);
        let gty = xar_go_render_type(ty, kw, ienv, stbl_a);
        let vlen = xar_ty_sized_len(ty);
        let lchk = (if (vlen >= 0) { concat(" && len(", vn, ".(", gty, ")) == ", vlen.to_string()) } else { "" });
        let (params, _hr, _rt) = xar_def_sig_parts(d);
        let call = concat(fn_, "(", xar_go_assert_args(fnames, params, ienv, stbl_a, kw, None), ")");
        xar_go_forwarder_clauses(tail(recs), tkey, mlow, fnames, vn, env, stbl, kw, cons(
            if al_truthy(&(last)) {
                concat("\treturn ", call, "\n")
            } else {
                concat("\tif _, ok := ", vn, ".(", gty, "); ok", lchk, " {\n", "\t\treturn ", call, "\n\t}\n")
            },
            acc
        ))
    }
}

/// Symbol table spelling a parameterized impl's type parameters as `any`, the element type a Go
/// forwarder asserts (`x.([]any)`) since a type switch cannot name a generic instantiation.
pub fn xar_go_any_tparams_stbl(impl_: Val, stbl: Val) -> Val {
    let cs = xar_impl_cons(impl_);
    if cs.is_none() {
        stbl
    } else {
        xar_stbl_with_tpset(
            stbl,
            xar_go_impl_tpset(cs, xar_map_list(
                cs,
                (|_c| {
                    "any"
                })
            ), HashMap::new())
        )
    }
}

/// Check whether every impl record in `recs` renders the same Go return type for `mlow`; return that
/// common type, or `"any"` when impls disagree (such as a method returning the trait's type parameter `a`).
pub fn xar_go_common_ret_type(recs: Val, mlow: String, cur: String, env: Val, stbl: Val, kw: Val) -> String {
    if recs.is_none() {
        cur
    } else {
        let rec = head(recs);
        let f = xar_impl_rec_form(rec);
        let ienv = xar_impl_rec_env(rec, env);
        let d = head(xar_filter(
            xar_impl_members(f),
            (|m| {
                (string_downcase(xar_impl_member_name(m)) == mlow)
            })
        ));
        let (_p, has_ret, ret) = xar_def_sig_parts(d);
        let rty = if al_truthy(&(has_ret)) {
            xar_go_render_ret_type(ret, kw, ienv, xar_go_any_tparams_stbl(f, stbl))
        } else {
            "any"
        };
        if (cur == "") {
            xar_go_common_ret_type(tail(recs), mlow, rty, env, stbl, kw)
        } else if (xar_strip_blk_cmts(cur) == xar_strip_blk_cmts(rty)) {
            xar_go_common_ret_type(tail(recs), mlow, cur, env, stbl, kw)
        } else {
            "any"
        }
    }
}

/// Emit the Go monomorphic forwarders of a trait: one package-level function per method (prefixed with
/// the trait's declaring module when non-sole), forwarding to the single impl or asserting types across several.
pub fn xar_go_trait_forwarders(mlows: Val, tkey: String, tf: Val, recs: Val, env: Val, stbl: Val, kw: Val, acc: XarStrlist) -> String {
    if mlows.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let mlow = head(mlows);
        let tmod = xar_key_mod(tkey);
        let defs = xar_filter(
            recs,
            (|r| {
                xar_impl_has_member_p(xar_impl_rec_form(r), mlow)
            })
        );
        let skip = (defs.is_none() || (!(al_truthy(&(xar_trait_owns_method_p(tkey, mlow, stbl))))));
        xar_go_trait_forwarders(tail(mlows), tkey, tf, recs, env, stbl, kw, if al_truthy(&(skip)) {
            acc
        } else {
            {
                let r0 = head(defs);
                let f0 = xar_impl_rec_form(r0);
                let d = head(xar_filter(
                    xar_impl_members(f0),
                    (|m| {
                        (string_downcase(xar_impl_member_name(m)) == mlow)
                    })
                ));
                let (params, _has_ret, _ret) = xar_def_sig_parts(d);
                let didx = xar_trait_dispatch_idx(mlow, tf);
                let names = xar_map_list(
                    xar_param_syms(params, None),
                    (|ps| {
                        xar_go_sanitize_ident(ps.to_string(), kw)
                    })
                );
                let vn = (if ((didx < 0) || (didx >= xar_proper_list_len(names))) { "" } else { nth(didx, names) });
                let ordered = (if tail(defs).is_none() { defs } else { (if (vn == "") { vec![r0] } else { defs }) });
                let ret_s = xar_go_common_ret_type(ordered, mlow, "", env, stbl, kw);
                let fwd_nm = xar_go_mod_fn_name_for(mlow, tmod, stbl, kw);
                cons(
                    concat("// ", xar_sanitize_comment(
                        concat("Alien resolves trait method ", mlow, " statically; this view forwards to the impls."),
                        None
                    ), "\n", "func ", fwd_nm, "(", xar_go_any_params(params, kw, None), ") ", ret_s, " {\n", xar_go_forwarder_clauses(ordered, tkey, mlow, names, vn, env, stbl, kw, None), "}\n\n"),
                    acc
                )
            }
        })
    }
}

/// Flatten an impl target type into a Go label resolved in `env`/`stbl`, qualifying non-sole module
/// types (`m-pt` -> `MPt`, `n-pt` -> `NPt`) so Go impl dict types never collide across modules.
pub fn xar_go_impl_ty_label(ty: Val, env: Val, stbl: Val) -> String {
    if symbolp(ty) {
        let raw = ty.to_string();
        if (env.is_none() || stbl.is_none()) {
            string_downcase(raw)
        } else {
            let (tmod, mem) = xar_resolve_mod_sym(raw, true, env, stbl);
            if tmod.is_none() {
                string_downcase(raw)
            } else if al_truthy(&(xar_go_sole_mod_p(tmod, stbl))) {
                string_downcase(mem)
            } else {
                concat(xar_slash_to_dash(tmod), "-", string_downcase(mem))
            }
        }
    } else if ty.is_none() {
        "nil"
    } else if pairp(ty) {
        string_join(
            xar_map_list(
                ty,
                (|x| {
                    xar_go_impl_ty_label(x, env, stbl)
                })
            ),
            "-"
        )
    } else {
        string_downcase(ty.to_string())
    }
}

/// Render a Wave-T9C impl in Go: the per-impl functions, a dictionary type (generic for a parameterized
/// impl, embedding supertrait impls and inherited defaults) carrying the trait methods and prefixed by
/// the trait's and target type's modules when non-sole, a compile-time conformance check (concrete
/// impls of declared traits), and the monomorphic forwarders.
pub fn xar_go_render_impl_env(f: Val, env: Val, stbl: Val) -> Val {
    let (traw, ty) = xar_impl_hdr(f);
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let tkey = xar_resolve_trait_key_env(traw, env, stbl);
    let tname = xar_go_trait_name_in(traw, env, stbl, kw);
    let base = xar_impl_base_raw_in(tkey, cm, ty);
    let cs = xar_impl_cons(f);
    let tvars = xar_map_list(
        cs,
        (|c| {
            xar_go_pascal_ident(string_downcase(head(c).to_string()), kw)
        })
    );
    let tpset = xar_go_impl_tpset(cs, tvars, HashMap::new());
    let stbl_ip = (if cs.is_none() { stbl } else { xar_stbl_with_tpset(stbl, tpset) });
    let recv0 = xar_go_impl_recv_in(f, env, stbl, kw);
    let recv = (if tvars.is_none() { recv0 } else { concat(recv0, "[", string_join(tvars, ", "), "]") });
    let ds = xar_filter(
        xar_impl_members(f),
        (|d| {
            if (!(al_truthy(&(xar_impl_member_stub_p(f, d))))) {
                true
            } else {
                xar_str_in_list_p(string_downcase(xar_impl_member_name(d)), xar_impl_mono_stub_lows(f))
            }
        })
    );
    let bodies = xar_go_render_impl_bodies(xar_impl_renamed_members_in(f, tkey, cm), env, stbl, None);
    let tf = xar_trait_form_of(tkey, stbl);
    let recs = xar_trait_impl_recs(tkey, stbl);
    let gen = if tf.is_none() {
        None
    } else {
        {
            let (_tr, tyv) = xar_trait_hdr(tf);
            (!(tyv == ""))
        }
    };
    let tystr = xar_go_render_type(ty, kw, env, stbl_ip);
    let embeds = if tf.is_none() {
        None
    } else {
        xar_go_impl_embeds(f, tf, ty, tystr, gen, tpset, env, stbl, kw)
    };
    let conf = if (tf.is_none() || (!cs.is_none())) {
        ""
    } else {
        concat("var _ ", tname, (if al_truthy(&(gen)) { concat("[", tystr, "]") } else { "" }), " = ", recv0, "{}\n\n")
    };
    let fwd = if al_truthy(&(xar_impl_is_last_rec_p(f, cm, recs))) {
        xar_go_trait_forwarders(xar_trait_method_lows(tf, xar_trait_impls(tkey, stbl)), tkey, tf, recs, env, stbl, kw, None)
    } else {
        ""
    };
    concat(bodies, "// ", xar_sanitize_comment(concat("Alien impl (", tname, " ", xar_ty_expr_label(ty), ")"), None), "\n", "type ", recv0, if tvars.is_none() {
        ""
    } else {
        concat("[", string_join(
            xar_map_list(
                tvars,
                (|v| {
                    concat(v, " any")
                })
            ),
            ", "
        ), "]")
    }, if embeds.is_none() {
        " struct{}\n\n"
    } else {
        concat(" struct {\n", bytes_concat(
            xar_map_list(
                embeds,
                (|e| {
                    concat("\t", e, "\n")
                })
            )
        ), "}\n\n")
    }, xar_go_impl_methods(ds, recv, base, env, stbl_ip, kw, None), conf, fwd)
}

/// Map each lowercased parameterized-impl type parameter to its Go name.
// local
fn xar_go_impl_tpset(cs: Val, tvars: Val, m: Val) -> Val {
    if (cs.is_none() || tvars.is_none()) {
        m
    } else {
        xar_go_impl_tpset(tail(cs), tail(tvars), map_put(m, string_downcase(head(head(cs)).to_string()), head(tvars)))
    }
}

/// Fields a Go impl struct embeds: the same type's impl structs of every supertrait (so the struct
/// satisfies the embedded interfaces) and the trait's defaults struct when the impl inherits a default.
pub fn xar_go_impl_embeds(f: Val, tf: Val, ty: Val, tystr: String, gen: Val, tpset: Val, env: Val, stbl: Val, kw: Val) -> Val {
    let lab = xar_ty_expr_label(ty);
    let sup_recs = xar_go_super_impl_recs(xar_trait_super_raws(tf), lab, env, stbl, None);
    let sup_fields = xar_map_list(
        sup_recs,
        (|r| {
            let i = xar_impl_rec_form(r);
            let ienv = xar_impl_rec_env(r, env);
            let cs = xar_impl_cons(i);
            concat(xar_go_impl_recv_in(i, ienv, stbl, kw), if cs.is_none() {
                ""
            } else {
                concat("[", string_join(
                    xar_map_list(
                        cs,
                        (|c| {
                            let v = string_downcase(head(c).to_string());
                            al_map_get_or(tpset, v, xar_go_pascal_ident(v, kw))
                        })
                    ),
                    ", "
                ), "]")
            })
        })
    );
    let dflt = if (xar_proper_list_len(xar_impl_default_stub_lows(f)) == xar_proper_list_len(xar_impl_mono_stub_lows(f))) {
        None
    } else {
        {
            let (traw, _tv) = xar_trait_hdr(tf);
            vec![concat(xar_go_defaults_name(xar_go_trait_name_in(traw, env, stbl, kw), stbl), (if al_truthy(&(gen)) { concat("[", tystr, "]") } else { "" }))]
        }
    };
    xar_append_fast(sup_fields, dflt)
}

/// For each supertrait, the impl record of it for the same type (matched by type label) resolved in
/// `env`, when one exists, so a module-scoped supertrait's impl is found under its canonical key.
// local
fn xar_go_super_impl_recs(raws: Val, lab: String, env: Val, stbl: Val, acc: Val) -> Val {
    if raws.is_none() {
        reverse(acc)
    } else {
        let hit = head(xar_filter(
            xar_trait_impl_recs(xar_resolve_trait_key_env(head(raws), env, stbl), stbl),
            (|r| {
                let (_t, ity) = xar_impl_hdr(xar_impl_rec_form(r));
                (xar_ty_expr_label(ity) == lab)
            })
        ));
        xar_go_super_impl_recs(tail(raws), lab, env, stbl, (if hit.is_none() { acc } else { cons(hit, acc) }))
    }
}

/// Collision-free Go name of an impl's dictionary struct resolved in `env` (`OrdI64`, `M__OrdPt`),
/// qualifying a non-sole module's trait and target type so dict types never collide across modules.
pub fn xar_go_impl_recv_in(impl_: Val, env: Val, stbl: Val, kw: Val) -> String {
    let (traw, ty) = xar_impl_hdr(impl_);
    xar_t11_fresh(
        xar_go_fix_head(concat(xar_go_trait_name_in(traw, env, stbl, kw), xar_go_pascal_ident(xar_go_impl_ty_label(ty, env, stbl), kw)), kw),
        stbl
    )
}

/// Collision-free Go name of an impl's dictionary struct without module scope.
pub fn xar_go_impl_recv(impl_: Val, stbl: Val, kw: Val) -> String {
    xar_go_impl_recv_in(impl_, None, stbl, kw)
}

/// Render the per-impl member functions of an impl with the ordinary Go function renderer.
pub fn xar_go_render_impl_bodies(ds: Val, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_go_render_impl_bodies(tail(ds), env, stbl, cons(xar_go_render_defun_env(head(ds), "pub", env, stbl), acc))
    }
}

/// Format Go generic type argument applications as `[T, U]` when non-empty.
pub fn xar_go_fmt_tparams_use(tvars: Val) -> Val {
    if tvars.is_none() {
        ""
    } else {
        concat("[", string_join(tvars, ", "), "]")
    }
}

/// Prepare deduplicated exported Go field names, constructor param names, and field types, adding `*` on direct self-recursive fields.
pub fn xar_go_prep_struct_fields(fields: Val, env: Val, stbl: Val, kw: Val, slow: Val, tpset: Val, acc_fn: Val, acc_pn: Val, acc_t: Val, seen_f: Val) -> Val {
    if fields.is_none() {
        (reverse(acc_fn), reverse(acc_pn), reverse(acc_t))
    } else {
        let (fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        let fbase = xar_go_field_name(fsym.to_string(), kw);
        let fnm = (if seen_f.contains_key(fbase) { xar_mangle_fresh(fbase, 2, seen_f, seen_f) } else { fbase });
        let pnm = xar_go_sanitize_ident(fsym.to_string(), kw);
        let fty0 = (if al_truthy(&(has_ty)) { xar_go_render_type_tp(ty, kw, env, stbl, tpset) } else { "any" });
        let is_self = if al_truthy(&(has_ty)) {
            (
                (!slow.is_none()) &&
                (
                    (symbolp(ty) && (string_downcase(ty.to_string()) == slow)) ||
                    (pairp(ty) && (symbolp(head(ty)) && (string_downcase(head(ty).to_string()) == slow)))
                )
            )
        } else {
            None
        };
        let fty = (if al_truthy(&(is_self)) { concat("*", fty0) } else { fty0 });
        xar_go_prep_struct_fields(tail(fields), env, stbl, kw, slow, tpset, cons(fnm, acc_fn), cons(pnm, acc_pn), cons(fty, acc_t), map_put(seen_f, fnm, true))
    }
}

/// Format Go struct field declarations as tab-indented `Field Type` lines.
pub fn xar_go_struct_field_lines(fnames: Val, ftypes: Val, acc: Val) -> Val {
    if fnames.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_go_struct_field_lines(tail(fnames), tail(ftypes), cons(concat("\t", head(fnames), " ", head(ftypes), "\n"), acc))
    }
}

/// Format struct literal field initializers as comma-separated `Field: param` pairs for Go constructors.
pub fn xar_go_ctor_inits(fnames: Val, pnames: Val, acc: Val) -> Val {
    if fnames.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_go_ctor_inits(tail(fnames), tail(pnames), cons(concat(head(fnames), ": ", head(pnames)), acc))
    }
}

/// Render `(struct ...)` / `(defstruct ...)` as a Go `type ... struct` declaration plus a `make*` constructor unless user-defined.
pub fn xar_go_render_defstruct_env(form: Val, env: Val, stbl: Val) -> Val {
    let (_ssym, sname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cm = xar_env_curmod(env);
    let slow = string_downcase(sname_raw);
    let cname = xar_go_lookup_pascal(sname_raw, env, stbl, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let tuse = xar_go_fmt_tparams_use(tvars);
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
    let fields = xar_struct_fields_ctx(
        form,
        stbl_tp,
        (if tpset.is_none() { HashMap::new() } else { tpset }),
        xar_env_to_mod_ctx(env)
    );
    let (fnames, pnames, ftypes) = xar_go_prep_struct_fields(fields, env, stbl_tp, kw, slow, tpset, None, None, None, HashMap::new());
    let tdef = if fnames.is_none() {
        concat("type ", cname, tdecl, " struct{}\n\n")
    } else {
        concat("type ", cname, tdecl, " struct {\n", xar_go_struct_field_lines(fnames, ftypes, None), "}\n\n")
    };
    let make_raw = concat("make-", sname_raw);
    let user_has_make = (!xar_env_rmap(env).get(make_raw).is_none());
    let make_base = xar_go_sanitize_ident(make_raw, kw);
    let make_fn = if ((!cm.is_none()) && (!(al_truthy(&(xar_go_sole_mod_p(cm, stbl)))))) {
        xar_go_fix_head(concat(xar_go_mod_flat_pfx(cm, kw), "__", make_base), kw)
    } else {
        make_base
    };
    let ctor = if al_truthy(&(user_has_make)) {
        ""
    } else {
        concat("func ", make_fn, tdecl, "(", xar_go_ctor_params(pnames, ftypes, None), ") ", cname, tuse, " {\n", "\treturn ", cname, tuse, "{", xar_go_ctor_inits(fnames, pnames, None), "}\n", "}\n\n")
    };
    concat(tdef, ctor)
}

/// Render each `(data ...)` ADT variant as a Go struct type, omitting the marker method for 1-variant
/// same-name ADTs and disambiguating any colliding variant struct name in multi-variant ADTs.
pub fn xar_go_render_data_variants(variants: Val, env: Val, tname: Val, tvars: Val, tpset: Val, stbl: Val, kw: Val, omit_iface: Val, acc: Val) -> Val {
    if variants.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let v = head(variants);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vname0 = xar_go_lookup_pascal(vraw, env, stbl, kw);
        let vname = if ((!al_truthy(&(omit_iface))) && (vname0 == tname)) {
            concat(vname0, "Variant")
        } else {
            vname0
        };
        let fields = (if pairp(v) { tail(v) } else { None });
        let tdecl = xar_go_fmt_tparams_decl(tvars, None);
        let tuse = xar_go_fmt_tparams_use(tvars);
        let marker = concat("is", tname, "()");
        let (fnames, _pnames, ftypes) = xar_go_prep_struct_fields(fields, env, stbl, kw, None, tpset, None, None, None, HashMap::new());
        let mdef = if al_truthy(&(omit_iface)) {
            ""
        } else {
            concat("func (", vname, tuse, ") ", marker, " {}\n\n")
        };
        let vdef = if fnames.is_none() {
            concat("type ", vname, tdecl, " struct{}\n\n", mdef)
        } else {
            concat("type ", vname, tdecl, " struct {\n", xar_go_struct_field_lines(fnames, ftypes, None), "}\n\n", mdef)
        };
        xar_go_render_data_variants(tail(variants), env, tname, tvars, tpset, stbl, kw, omit_iface, cons(vdef, acc))
    }
}

/// Render an algebraic `(data ...)` type as a Go sealed marker interface followed by concrete variant
/// struct types, or directly as a concrete struct when a single variant shares the ADT's exact name.
pub fn xar_go_render_data_env(form: Val, env: Val, stbl: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let tname = xar_go_lookup_pascal(tname_raw, env, stbl, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let vs = tail(tail(form));
    let single_same = if pairp(vs) {
        if tail(vs).is_none() {
            {
                let v0 = head(vs);
                let vraw = (if pairp(v0) { head(v0).to_string() } else { v0.to_string() });
                (xar_go_lookup_pascal(vraw, env, stbl, kw) == tname)
            }
        } else {
            None
        }
    } else {
        None
    };
    let iface = if al_truthy(&(single_same)) {
        ""
    } else {
        concat("type ", tname, tdecl, " interface {\n\tis", tname, "()\n}\n\n")
    };
    let vdefs = xar_go_render_data_variants(vs, env, tname, tvars, tpset, stbl_tp, kw, single_same, None);
    concat(iface, vdefs)
}

/// Render a `(type Alias Target)` or generic `(type (Alias tp1 ...) Target)` declaration as a Go type alias.
pub fn xar_go_render_type_alias_env(form: Val, env: Val, stbl: Val) -> Val {
    let (_tsym, tname_raw, tparams) = xar_split_type_hdr(head(tail(form)));
    let kw = xar_env_kw(env);
    let cname = xar_go_lookup_pascal(tname_raw, env, stbl, kw);
    let (tvars, tpset) = xar_disambig_tparams(tparams, kw, true);
    let tdecl = xar_go_fmt_tparams_decl(tvars, None);
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams);
    let rhs = xar_go_render_type_tp(head(tail(tail(form))), kw, env, stbl_tp, tpset);
    concat("type ", cname, tdecl, " = ", rhs, "\n\n")
}

/// Render external `(import ...)` forms as Go comments while eliding imports of inline modules defined in the same file.
pub fn xar_go_render_import(args: Val, stbl: Val) -> Val {
    if (args.is_none() || (!symbolp(head(args)))) {
        ""
    } else {
        let mraw = head(args).to_string();
        let mlow = string_downcase(mraw);
        if al_truthy(&(xar_inline_mod_p(mlow, stbl))) {
            ""
        } else {
            let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(args), None, None, None, None);
            let ap = (if al_truthy(&(has_al)) { concat(" as ", alias.to_string()) } else { "" });
            let op = if (al_truthy(&(has_on)) && al_truthy(&(xar_proper_list_p(onlys)))) {
                concat(" (", string_join(xar_export_names(onlys, None), ", "), ")")
            } else {
                ""
            };
            concat("// import ", xar_sanitize_comment(concat(mraw, ap, op), None), "\n\n")
        }
    }
}

/// Render a `(module ...)` block in Go by seeding a module-scoped environment and emitting its comment header and flattened body.
pub fn xar_go_render_module_env(form: Val, env: Val, stbl: Val, annotate: Val, docmap: Val, doc_pfx: Val) -> Val {
    let mname = head(tail(form)).to_string();
    let mlow = string_downcase(mname);
    let body = tail(tail(form));
    let menv0 = xar_env_with_mod(
        xar_env_with_used(xar_go_env_empty(stbl), xar_env_used(env)),
        mlow,
        HashMap::new(),
        HashMap::new()
    );
    let menv = xar_go_env_seed_top_defs(body, menv0, stbl);
    let bstr = xar_go_render_top_loop(body, stbl, annotate, menv, docmap, doc_pfx, 0, None);
    concat("// module ", xar_sanitize_comment(mname, None), "\n\n", bstr)
}

/// Dispatch a top-level or module form to its Go renderer, wrapping bare expressions in `func init()` blocks.
pub fn xar_go_render_top_form(f: Val, env: Val, stbl: Val, annotate: Val, docmap: Val, doc_pfx: Val, idx: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = head(f).to_string();
        let flen = xar_proper_list_len(f);
        if ((flen >= 3) &&
            ((((hn == "defun") || (hn == "defun-local") || (hn == "def") || (hn == "def-")) &&
                    al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                ((hn == "defmacro") && symbolp(head(tail(f)))))) {
            let ktag = (if al_truthy(&(xar_str_eq2(hn, "defun-local", "def-"))) { "local" } else { (if (hn == "defmacro") { "macro" } else { "pub" }) });
            xar_go_render_defun_env(f, ktag, env, stbl)
        } else if (al_truthy(&(xar_str_eq2(hn, "defstruct", "struct"))) &&
            (flen >= 2) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_go_render_defstruct_env(f, env, stbl)
        } else if ((hn == "data") &&
            (flen >= 2) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_go_render_data_env(f, env, stbl)
        } else if ((hn == "type") &&
            (flen >= 3) &&
            (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
            xar_go_render_type_alias_env(f, env, stbl)
        } else if ((hn == "defvar") && (flen >= 2) && symbolp(head(tail(f)))) {
            let vnm = xar_go_sanitize_ident(head(tail(f)).to_string(), xar_env_kw(env));
            let vval = (if (flen >= 3) { xar_go_render_expr(head(tail(tail(f))), env, stbl) } else { "nil" });
            concat("var ", vnm, " = ", vval, "\n\n")
        } else if (hn == "export") {
            concat("// export: ", xar_sanitize_comment(string_join(xar_export_names(tail(f), None), ", "), None), "\n\n")
        } else if (hn == "extern-c") {
            xar_render_extern_c(f, env, "go")
        } else if (hn == "export-c") {
            xar_render_export_c(f, env, "go")
        } else if (hn == "import") {
            xar_go_render_import(tail(f), stbl)
        } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
            let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
            xar_go_render_module_env(f, env, stbl, annotate, docmap, cpfx)
        } else if al_truthy(&(xar_trait_form_p(f))) {
            xar_go_render_trait_env(f, env, stbl)
        } else if al_truthy(&(xar_impl_form_p(f))) {
            xar_go_render_impl_env(f, env, stbl)
        } else {
            concat("func init() {\n", xar_go_render_stmts(vec![f], "void", 1, env, stbl, None, None), "}\n\n")
        }
    } else {
        concat("func init() {\n", xar_go_render_stmts(vec![f], "void", 1, env, stbl, None, None), "}\n\n")
    }
}

/// Walk top-level or module forms in order, applying imports to the scope and prepending positional docblocks and optional `--annotate` lines.
pub fn xar_go_render_top_loop(forms: Val, stbl: Val, annotate: Val, env: Val, docmap: Val, doc_pfx: Val, idx: Val, acc: Val) -> Val {
    if forms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let f = head(forms);
        let is_imp = (pairp(f) && (symbolp(head(f)) && (head(f).to_string() == "import")));
        let env2 = (if al_truthy(&(is_imp)) { xar_go_env_apply_import(env, f, stbl) } else { env });
        let code = xar_go_render_top_form(f, env, stbl, annotate, docmap, doc_pfx, idx);
        if (al_truthy(&(is_imp)) && (code.len() == 0)) {
            xar_go_render_top_loop(tail(forms), stbl, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), acc)
        } else {
            let ann = (if al_truthy(&(annotate)) { xar_annotate_line(f, "go") } else { "" });
            let doc = xar_render_docblock_for(f, docmap, doc_pfx, idx, "go");
            xar_go_render_top_loop(tail(forms), stbl, annotate, env2, docmap, doc_pfx, al_wrap((idx + 1)), cons(code, cons(doc, cons(ann, acc))))
        }
    }
}

/// Emit Go source definitions for only the `Al*` types and `al*` runtime helper functions present in the used set.
pub fn xar_go_prelude_code(used: Val) -> Val {
    xar_cge_m_prelude(used, "AlSym"("alSym")("type AlSym string\n\n"), "AlPid"("type AlPid[M any] any\n\n"), ("AlPair"("alCons", "alHead", "alTail", "alIsPair"))("type AlPair struct {\n\tHead any\n\tTail any\n}\n\n"), "alSym"("func alSym(s string) AlSym { return AlSym(s) }\n"), "alTruthy"("func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, \"\", [] are true)\n"), "alAnd"("func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }\n"), "alOr"("func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }\n"), "alEq"(
        "func alEq(a, b any) (eq bool) {\n",
        "\tswitch a.(type) {\n",
        "\tcase []any, map[any]any:\n",
        "\t\treturn false\n",
        "\t}\n",
        "\tdefer func() {\n",
        "\t\tif recover() != nil {\n",
        "\t\t\teq = false\n",
        "\t\t}\n",
        "\t}()\n",
        "\treturn a == b\n",
        "}\n"
    ), "alEqual"(
        "func alEqual(a, b any) bool { // structural equality\n",
        "\tswitch x := a.(type) {\n",
        "\tcase []any:\n",
        "\t\ty, ok := b.([]any)\n",
        "\t\tif !ok || len(x) != len(y) {\n",
        "\t\t\treturn false\n",
        "\t\t}\n",
        "\t\tfor i := range x {\n",
        "\t\t\tif !alEqual(x[i], y[i]) {\n",
        "\t\t\t\treturn false\n",
        "\t\t\t}\n",
        "\t\t}\n",
        "\t\treturn true\n",
        "\tcase map[any]any:\n",
        "\t\ty, ok := b.(map[any]any)\n",
        "\t\tif !ok || len(x) != len(y) {\n",
        "\t\t\treturn false\n",
        "\t\t}\n",
        "\t\tfor k, v := range x {\n",
        "\t\t\tyv, exists := y[k]\n",
        "\t\t\tif !exists || !alEqual(v, yv) {\n",
        "\t\t\t\treturn false\n",
        "\t\t\t}\n",
        "\t\t}\n",
        "\t\treturn true\n",
        "\tdefault:\n",
        "\t\treturn alEq(a, b)\n",
        "\t}\n",
        "}\n"
    ), "alDiv"("func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored\n"), "alMod"("func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored\n"), "alWrap"("func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap\n"), "alShl"("func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }\n"), "alShr"("func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }\n"), "alAt"(
        "func alAt(v any, i int64) any {\n",
        "\tswitch x := v.(type) {\n",
        "\tcase string:\n",
        "\t\tif i < 0 { i += int64(len(x)) }\n",
        "\t\treturn int64(x[i])\n",
        "\tcase []any:\n",
        "\t\tif i < 0 { i += int64(len(x)) }\n",
        "\t\treturn x[i]\n",
        "\tcase []float64:\n",
        "\t\tif i < 0 { i += int64(len(x)) }\n",
        "\t\treturn x[i]\n",
        "\tcase []int64:\n",
        "\t\tif i < 0 { i += int64(len(x)) }\n",
        "\t\treturn x[i]\n",
        "\tcase []float32:\n",
        "\t\tif i < 0 { i += int64(len(x)) }\n",
        "\t\treturn float64(x[i])\n",
        "\tcase []int32:\n",
        "\t\tif i < 0 { i += int64(len(x)) }\n",
        "\t\treturn int64(x[i])\n",
        "\tcase []uint8:\n",
        "\t\tif i < 0 { i += int64(len(x)) }\n",
        "\t\treturn int64(x[i])\n",
        "\tdefault:\n",
        "\t\treturn nil\n",
        "\t}\n",
        "}\n"
    ), "alVecRef"("func alVecRef(v any, i int64) any { return alAt(v, i) }\n"), "alVecFromList"(
        "func alVecFromList(xs any) []any {\n",
        "\tif s, ok := xs.([]any); ok {\n",
        "\t\tout := make([]any, len(s))\n",
        "\t\tcopy(out, s)\n",
        "\t\treturn out\n",
        "\t}\n",
        "\tvar out []any\n",
        "\tfor p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {\n",
        "\t\tout = append(out, p.Head)\n",
        "\t\txs = p.Tail\n",
        "\t}\n",
        "\treturn out\n",
        "}\n"
    ), "alVecSum"(
        "func alVecSum(v any) any {\n",
        "\tswitch xs := v.(type) {\n",
        "\tcase []float64:\n",
        "\t\tvar s float64\n",
        "\t\tfor _, x := range xs {\n",
        "\t\t\ts += x\n",
        "\t\t}\n",
        "\t\treturn s\n",
        "\tcase []float32:\n",
        "\t\tvar s float64\n",
        "\t\tfor _, x := range xs {\n",
        "\t\t\ts += float64(x)\n",
        "\t\t}\n",
        "\t\treturn s\n",
        "\tcase []int64:\n",
        "\t\tvar s int64\n",
        "\t\tfor _, x := range xs {\n",
        "\t\t\ts += x\n",
        "\t\t}\n",
        "\t\treturn s\n",
        "\tcase []int32:\n",
        "\t\tvar s int64\n",
        "\t\tfor _, x := range xs {\n",
        "\t\t\ts += int64(x)\n",
        "\t\t}\n",
        "\t\treturn s\n",
        "\tcase []uint8:\n",
        "\t\tvar s int64\n",
        "\t\tfor _, x := range xs {\n",
        "\t\t\ts += int64(x)\n",
        "\t\t}\n",
        "\t\treturn s\n",
        "\tcase []any:\n",
        "\t\tvar sf float64\n",
        "\t\tvar si int64\n",
        "\t\tisF := false\n",
        "\t\tfor _, e := range xs {\n",
        "\t\t\tswitch n := e.(type) {\n",
        "\t\t\tcase float64:\n",
        "\t\t\t\tif !isF {\n",
        "\t\t\t\t\tsf = float64(si)\n",
        "\t\t\t\t\tisF = true\n",
        "\t\t\t\t}\n",
        "\t\t\t\tsf += n\n",
        "\t\t\tcase int64:\n",
        "\t\t\t\tif isF {\n",
        "\t\t\t\t\tsf += float64(n)\n",
        "\t\t\t\t} else {\n",
        "\t\t\t\t\tsi += n\n",
        "\t\t\t\t}\n",
        "\t\t\tcase int:\n",
        "\t\t\t\tif isF {\n",
        "\t\t\t\t\tsf += float64(n)\n",
        "\t\t\t\t} else {\n",
        "\t\t\t\t\tsi += int64(n)\n",
        "\t\t\t\t}\n",
        "\t\t\t}\n",
        "\t\t}\n",
        "\t\tif isF {\n",
        "\t\t\treturn sf\n",
        "\t\t}\n",
        "\t\treturn si\n",
        "\tdefault:\n",
        "\t\treturn int64(0)\n",
        "\t}\n",
        "}\n"
    ), "alVecGetOr"(
        "func alVecGetOr(v any, i any, d any) any {\n",
        "\txs, ok := v.([]any)\n",
        "\tif !ok {\n",
        "\t\tpanic(\"vec-get-or: expected vec\")\n",
        "\t}\n",
        "\tvar idx int64\n",
        "\tswitch iv := i.(type) {\n",
        "\tcase int64:\n",
        "\t\tidx = iv\n",
        "\tcase int:\n",
        "\t\tidx = int64(iv)\n",
        "\tdefault:\n",
        "\t\tpanic(\"vec-get-or: expected integer index\")\n",
        "\t}\n",
        "\tif idx < 0 {\n",
        "\t\tidx += int64(len(xs))\n",
        "\t}\n",
        "\tif idx < 0 || idx >= int64(len(xs)) {\n",
        "\t\treturn d\n",
        "\t}\n",
        "\treturn xs[idx]\n",
        "}\n"
    ), "alLen"(
        "func alLen(v any) int64 {\n",
        "\tswitch x := v.(type) {\n",
        "\tcase string:\n",
        "\t\treturn int64(len(x))\n",
        "\tcase []any:\n",
        "\t\treturn int64(len(x))\n",
        "\tcase []float64:\n",
        "\t\treturn int64(len(x))\n",
        "\tcase []int64:\n",
        "\t\treturn int64(len(x))\n",
        "\tcase []float32:\n",
        "\t\treturn int64(len(x))\n",
        "\tcase []int32:\n",
        "\t\treturn int64(len(x))\n",
        "\tcase []uint8:\n",
        "\t\treturn int64(len(x))\n",
        "\tcase map[any]any:\n",
        "\t\treturn int64(len(x))\n",
        "\tdefault:\n",
        "\t\treturn 0\n",
        "\t}\n",
        "}\n"
    ), "alSub"(
        "func alSub(s any, i, j int64) any {\n",
        "\tswitch x := s.(type) {\n",
        "\tcase string:\n",
        "\t\treturn x[i:j]\n",
        "\tcase []any:\n",
        "\t\treturn x[i:j]\n",
        "\tdefault:\n",
        "\t\treturn nil\n",
        "\t}\n",
        "}\n"
    ), "alInt"(
        "func alInt(x any) int64 {\n",
        "\tswitch v := x.(type) {\n",
        "\tcase int64:\n",
        "\t\treturn v\n",
        "\tcase float64:\n",
        "\t\treturn int64(v)\n",
        "\tdefault:\n",
        "\t\treturn 0\n",
        "\t}\n",
        "}\n"
    ), "alStr"("func alStr(x any) string { if s, ok := x.(string); ok { return s }; return \"\" }\n"), "alCat"("func alCat(parts ...any) string { out := \"\"; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }\n"), "alCons"("func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }\n"), "alHead"("func alHead(x any) any { return x.(AlPair).Head }\n"), "alListHeadOr"(
        "func alListHeadOr(xs any, d any) any {\n",
        "\tif xs == nil {\n",
        "\t\treturn d\n",
        "\t}\n",
        "\tswitch v := xs.(type) {\n",
        "\tcase AlPair:\n",
        "\t\treturn v.Head\n",
        "\tcase []any:\n",
        "\t\tif len(v) == 0 {\n",
        "\t\t\treturn d\n",
        "\t\t}\n",
        "\t\treturn v[0]\n",
        "\tdefault:\n",
        "\t\tpanic(\"list-head-or: expected list\")\n",
        "\t}\n",
        "}\n"
    ), "alTail"("func alTail(x any) any { return x.(AlPair).Tail }\n"), "alIsPair"("func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }\n"), "alIsVec"("func alIsVec(x any) bool { _, ok := x.([]any); return ok }\n"), "alList"("func alList(xs ...any) []any { return xs }\n"), "alGet"("func alGet(m map[any]any, k any) any { return m[k] }\n"), "alMapGetOr"(
        "func alMapGetOr(m any, k any, d any) any {\n",
        "\tmp, ok := m.(map[any]any)\n",
        "\tif !ok {\n",
        "\t\tpanic(\"map-get-or: expected map\")\n",
        "\t}\n",
        "\tif v, found := mp[k]; found {\n",
        "\t\treturn v\n",
        "\t}\n",
        "\treturn d\n",
        "}\n"
    ), "alPut"(
        "func alPut(m any, k, v any) any {\n",
        "\tif mp, ok := m.(map[any]any); ok {\n",
        "\t\tout := make(map[any]any, len(mp)+1)\n",
        "\t\tfor mk, mv := range mp { out[mk] = mv }\n",
        "\t\tout[k] = v\n",
        "\t\treturn out\n",
        "\t}\n",
        "\treturn m\n",
        "}\n"
    ), "alHas"("func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }\n"), "alDel"(
        "func alDel(m map[any]any, k any) map[any]any {\n",
        "\tout := make(map[any]any, len(m))\n",
        "\tfor mk, mv := range m { if mk != k { out[mk] = mv } }\n",
        "\treturn out\n",
        "}\n"
    ), "alApply"("func alApply(fn any, args any) any { _ = args; return fn }\n"), "alAssert"("func alAssert(ok bool, kind string) { if !ok { panic(kind + \" contract failed\") } }\n"), "alBigInt"("func alBigInt(s string) any { panic(\"Alien integer literal \" + s + \" exceeds the Go view's 64-bit range\") }\n"), "alNaN"("func alNaN() float64 { var z float64; return z / z }\n"), "alInf"("func alInf(sign float64) float64 { var z float64; return sign / z }\n"), "alCatchReturn"(
        "func alCatchReturn(fn func() any) (res any) {\n",
        "\tdefer func() {\n",
        "\t\tif r := recover(); r != nil {\n",
        "\t\t\tres = r\n",
        "\t\t}\n",
        "\t}()\n",
        "\treturn fn()\n",
        "}\n"
    ), "alReturnVal"("func alReturnVal(v any) any { panic(v) }\n"), "alFuture"("func alFuture(fn func() any) chan any { ch := make(chan any, 1); go func() { ch <- fn() }(); return ch }\n"), "alForce"("func alForce(ch chan any) any { return <-ch }\n"), "alRecv"("func alRecv() any { return nil }\n"), "alRecvTimeout"("func alRecvTimeout(ms int64) any { _ = ms; return nil }\n"), "alQuasiquote"("func alQuasiquote(x any) any { return x }\n"), "alUnquote"("func alUnquote(x any) any { return x }\n"), "alUnquoteSplice"("func alUnquoteSplice(x any) any { return x }\n"), "alValues"("func alValues(xs ...any) []any { return xs }\n"))
}

/// Scan rendered Go body text for referenced helpers and types, closing transitive dependencies before emitting the zero-import prelude.
pub fn xar_go_render_prelude(body: Val) -> Val {
    let names = xar_helpers_used_loop(xar_go_helper_names(), body, None);
    let u0 = xar_list_to_set(names);
    let u1 = if (u0.contains_key("alAnd") || u0.contains_key("alOr")) {
        map_put(u0, "alTruthy", true)
    } else {
        u0
    };
    let u2 = (if u1.contains_key("alVecRef") { map_put(u1, "alAt", true) } else { u1 });
    let u2b = (if u2.contains_key("alEqual") { map_put(u2, "alEq", true) } else { u2 });
    let u3 = if al_truthy(&(xar_str_contains_p(body, "AlSym"))) {
        map_put(u2b, "AlSym", true)
    } else {
        u2b
    };
    let u4 = (if al_truthy(&(xar_str_contains_p(body, "AlPid"))) { map_put(u3, "AlPid", true) } else { u3 });
    let u5 = if (al_truthy(&(xar_str_contains_p(body, "AlPair"))) ||
            u4.contains_key("alListHeadOr") ||
            u4.contains_key("alVecFromList")) {
        map_put(u4, "AlPair", true)
    } else {
        u4
    };
    if (map_keys(u5).len() == 0) {
        ""
    } else {
        concat("// Alien semantics helpers used below\n", xar_go_prelude_code(u5), "\n")
    }
}

/// Emit the Go view summary header comment, optional effect list, and `package <name>` declaration.
pub fn xar_go_render_banner(stats: Val, pkg_name: Val) -> Val {
    let df = al_at(stats, 0);
    let st = al_at(stats, 1);
    let ef = al_at(stats, 2);
    let head_2 = concat("// [Alien pure view (go) | ", df.to_string(), " fns, ", st.to_string(), " structs | ", ef.to_string(), " effectful]\n");
    let eff = xar_format_effects(stats);
    let eff_line = (if eff.is_none() { "" } else { concat("// effects: ", eff, "\n") });
    concat(head_2, eff_line, "package ", pkg_name, "\n\n")
}

/// Extract raw parameter type annotations (or nil for untyped params) from a Go function parameter list.
pub fn xar_go_extract_param_tys(ps: Val, stbl: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        reverse(acc)
    } else if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
        if pairp(tail(ps)) {
            let (_sym, has_ty, ty, _hp, _pred) = xar_split_typed_param(head(tail(ps)));
            reverse(cons((if al_truthy(&(has_ty)) { xar_rest_elem_ty(ty, None, stbl) } else { None }), acc))
        } else {
            reverse(acc)
        }
    } else {
        let (_sym, has_ty, ty, _hp, _pred) = xar_split_typed_param(head(ps));
        xar_go_extract_param_tys(tail(ps), stbl, cons((if al_truthy(&(has_ty)) { ty } else { None }), acc))
    }
}

/// Record Go generic-ADT parent links and colliding multi-variant `<Name>Variant` renames for every
/// variant of a `(data ...)` declaration in `stbl`.
pub fn xar_go_prescan_data_variants(vs: Val, mod_pfx: Val, tlow: Val, tname: Val, is_multi: Val, is_gen: Val, menv: Val, kw: Val, stbl: Val) -> Val {
    if (!pairp(vs)) {
        stbl
    } else {
        let v = head(vs);
        let vraw = (if pairp(v) { head(v).to_string() } else { v.to_string() });
        let vlow = string_downcase(vraw);
        let vkey = (if mod_pfx.is_none() { vlow } else { concat(mod_pfx, "/", vlow) });
        let vname = xar_go_lookup_pascal(vraw, menv, stbl, kw);
        let same = ((tlow == vlow) || (tname == vname));
        let s1 = (if (al_truthy(&(same)) && (!al_truthy(&(is_multi)))) { map_put(stbl, concat("__go_single___adt_", vkey), true) } else { (if (al_truthy(&(same)) && al_truthy(&(is_multi))) { map_put(stbl, concat("__go_vrename___adt_", vkey), concat(vname, "Variant")) } else { stbl }) });
        let s2 = if al_truthy(&(is_gen)) {
            map_put(s1, concat("__go_vgeneric___adt_", vkey), tname)
        } else {
            s1
        };
        xar_go_prescan_data_variants(tail(vs), mod_pfx, tlow, tname, is_multi, is_gen, menv, kw, s2)
    }
}

/// Prescan Go single-variant and multi-variant same-name ADTs, generic ADT variant links, and function
/// parameter type lists into `stbl` so constructors and matches emit `go vet`-clean Go code.
pub fn xar_go_prescan_extras(forms: Val, mod_pfx: Val, kw: Val, stbl: Val) -> Val {
    if forms.is_none() {
        stbl
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_go_prescan_extras(rem, mod_pfx, kw, stbl)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mpfx = string_downcase(head(tail(f)).to_string());
                let s1 = xar_go_prescan_extras(tail(tail(f)), mpfx, kw, stbl);
                xar_go_prescan_extras(rem, mod_pfx, kw, s1)
            } else if ((hn == "data") &&
                (flen >= 3) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, tps) = xar_split_type_hdr(head(tail(f)));
                let vs = tail(tail(f));
                let tlow = string_downcase(traw);
                let menv = xar_env_with_mod(xar_go_env_empty(stbl), mod_pfx, HashMap::new(), HashMap::new());
                let tname = xar_go_lookup_pascal(traw, menv, stbl, kw);
                let is_multi = (pairp(vs) && pairp(tail(vs)));
                let is_gen = (!tps.is_none());
                let s1 = xar_go_prescan_data_variants(vs, mod_pfx, tlow, tname, is_multi, is_gen, menv, kw, stbl);
                xar_go_prescan_extras(rem, mod_pfx, kw, s1)
            } else if ((flen >= 3) &&
                ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) {
                let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let params = head(tail(tail(f)));
                let ptys = (if pairp(params) { xar_go_extract_param_tys(params, stbl, None) } else { None });
                let flow = string_downcase(fraw);
                let fkey = (if mod_pfx.is_none() { flow } else { concat(mod_pfx, "/", flow) });
                let s1 = (if ptys.is_none() { stbl } else { map_put(stbl, concat("__go_fn_ptys_", fkey), ptys) });
                xar_go_prescan_extras(rem, mod_pfx, kw, s1)
            } else {
                xar_go_prescan_extras(rem, mod_pfx, kw, stbl)
            }
        }
    }
}

/// Full Go rendering pipeline combining the Wave-T11 preparation, prescan, injective mangling, sole-module package
/// detection, selective prelude, the checked exact-numeric preamble, and UTF-8 sanitization.
pub fn xar_render_go_program_full(forms0: Val, annotate: Val, cases: Val, docs: Val) -> Val {
    let r = {
        let (forms, info) = xar_t11_prepare(forms0, "go");
        let stats = xar_prescan_with_cases(forms, cases);
        let kw = xar_go_build_mangle(forms, al_at(stats, 7));
        let sole_mod = xar_go_detect_sole_mod(forms);
        let pkg_name = xar_go_pkg_name(sole_mod, kw);
        let stbl0 = xar_t11_stbl(xar_fix_pascal_collisions(map_put(al_at(stats, 7), "__kw_go", kw)), info, "go");
        let stbl1 = (if sole_mod.is_none() { stbl0 } else { map_put(stbl0, "__go_sole_mod", sole_mod) });
        let stbl = xar_go_prescan_extras(forms, None, kw, stbl1);
        let banner = xar_go_render_banner(stats, pkg_name);
        let env0 = xar_go_env_seed_top_defs(forms, xar_go_env_empty(stbl), stbl);
        let body = xar_go_render_top_loop(forms, stbl, annotate, env0, docs, "t:", 0, None);
        let prelude = xar_go_render_prelude(body);
        let numpre = xar_t11_num_prelude("go", stbl);
        let out = xar_go_fix_utf8((if (body.len() == 0) { banner } else { concat(banner, prelude, numpre, body) }));
        vec![out, al_at(stats, 0), al_at(stats, 1), al_at(stats, 2), xar_count_lines(out)]
    };
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Render parsed Alien forms to Go without raw-source docblocks.
pub fn xar_render_go_program(forms: Val, annotate: Val, cases: Val) -> Val {
    xar_render_go_program_full(forms, annotate, cases, HashMap::new())
}

/// Render an Alien file to Go using raw source text to preserve declaration casing and `;;` docblocks.
pub fn xar_render_go_program_src(src: Val, forms: Val, annotate: Val) -> Val {
    xar_render_go_program_full(forms, annotate, xar_scan_decl_cases(src), xar_scan_docblocks(src))
}

pub fn al_toplevel() {
    xar_cge_m_twin(def(
        xar_l_esc_ascii,
        cc(),
        {
            match cc {
                10 => {
                    "\\n"
                }
                13 => {
                    "\\r"
                }
                9 => {
                    "\\t"
                }
                34 => {
                    "\\\""
                }
                92 => {
                    "\\\\"
                }
                _ => {
                    (xar_l_pick(xar_l_hex_byte, xar_l_oct_byte))(cc)
                }
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_all_under_p,
        s(i, n),
        (if (i >= n) { true } else { (if (al_at(s, i) == 95) { xar_l_all_under_p(s, al_wrap((i + 1)), n) } else { None }) })
    ));
    xar_cge_m_twin(def(
        xar_l_fmt_mod_segs,
        segs(kw, acc),
        if segs.is_none() {
            reverse(acc)
        } else {
            xar_l_fmt_mod_segs(tail(segs), kw, cons(xar_l_sanitize_ident(head(segs), kw), acc))
        }
    ));
    xar_cge_m_twin(def(
        xar_l_fmt_mod_path,
        modraw(kw),
        {
            let segs = xar_split_dot_loop(modraw, 0, modraw.len(), 0, None);
            let fsegs = xar_l_fmt_mod_segs(segs, kw, None);
            string_join(fsegs, xar_l_pick(".", "::"))
        }
    ));
    xar_cge_m_twin(def(
        xar_l_sanitize_ident,
        raw(kw),
        if (raw == "_") {
            "_"
        } else {
            {
                let sc = kw.get(sym("scache"));
                let hit = (if sc.is_none() { None } else { sc.get(raw) });
                if (!hit.is_none()) {
                    hit
                } else {
                    let mg = kw.get(concat("mg: ", raw));
                    if (!mg.is_none()) {
                        mg
                    } else {
                        xar_l_sanitize_ident_base(raw, kw)
                    }
                }
            }
        }
    ), def(
        xar_l_pascal_ident,
        raw(kw),
        {
            let base = xar_pascal_loop(raw, 0, raw.len(), true, None);
            xar_l_fix_head(base, kw)
        }
    ));
    xar_cge_m_twin(def(
        xar_l_mangle_bases_and_map,
        names(kw, bases, bmap),
        if names.is_none() {
            (bases, bmap)
        } else {
            {
                let raw = head(names);
                let b = xar_l_sanitize_ident_base(raw, kw);
                xar_l_mangle_bases_and_map(tail(names), kw, map_put(bases, b, true), map_put(bmap, raw, b))
            }
        }
    ), def(
        xar_l_mangle_assign2,
        names(kw, bases, bmap, taken, ov, scache, udefs),
        if names.is_none() {
            (taken, ov, scache)
        } else {
            {
                let raw = head(names);
                let b = bmap.get(raw);
                let owner_ok = ((taken.get(b) == sym("internal")) && udefs.get(raw).is_none());
                let cacheable = (bytes_find_byte(raw, 0, 47) < 0);
                if ((raw == "_") || (!taken.contains_key(b)) || al_truthy(&(owner_ok))) {
                    xar_l_mangle_assign2(
                        tail(names),
                        kw,
                        bases,
                        bmap,
                        map_put(taken, b, raw),
                        ov,
                        (if al_truthy(&(cacheable)) { map_put(scache, raw, b) } else { scache }),
                        udefs
                    )
                } else {
                    let cand = xar_mangle_fresh(b, 2, taken, bases);
                    xar_l_mangle_assign2(
                        tail(names),
                        kw,
                        bases,
                        bmap,
                        map_put(taken, cand, raw),
                        map_put(ov, concat("mg: ", raw), cand),
                        (if al_truthy(&(cacheable)) { map_put(scache, raw, cand) } else { scache }),
                        udefs
                    )
                }
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_stbl_kw,
        stbl(),
        {
            let k = (if stbl.is_none() { None } else { stbl.get(xar_l_pick("__kw_go", "__kw_cpp")) });
            if k.is_none() {
                xar_l_kw_map()
            } else {
                k
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_env_empty,
        stbl(),
        vec![HashMap::new(), HashMap::new(), xar_l_stbl_kw(stbl), None, HashMap::new(), HashMap::new()]
    ));
    xar_cge_m_twin(def(
        xar_l_env_alloc,
        raw_sym(env),
        {
            let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { xar_l_pick("_v", "v_") });
            let kw = xar_env_kw(env);
            let base = xar_l_sanitize_ident(raw, kw);
            let rmap = xar_env_rmap(env);
            let used = xar_env_used(env);
            let need_fresh = (used.contains_key(base) || kw.contains_key(concat("int: ", base)));
            let chosen = (if al_truthy(&(need_fresh)) { xar_env_fresh_loop(base, 2, used, kw) } else { base });
            let nrmap = map_put(rmap, raw, chosen);
            let nused = map_put(used, chosen, true);
            (chosen, vec![nrmap, nused, kw, xar_env_curmod(env), xar_env_aliases(env), xar_env_unqual(env)])
        }
    ));
    xar_cge_m_twin(def(
        xar_l_env_alloc_wild,
        raw_sym(env),
        {
            let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_" });
            if (raw == "_") {
                ("_", env)
            } else {
                xar_l_env_alloc(raw_sym, env)
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_add_used_idents,
        ks(kw, used),
        if ks.is_none() {
            used
        } else {
            xar_l_add_used_idents(tail(ks), kw, map_put(used, xar_l_sanitize_ident(head(ks), kw), true))
        }
    ), def(
        xar_l_env_apply_import,
        env(f, stbl),
        if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
            env
        } else {
            {
                let tm = string_downcase(head(tail(f)).to_string());
                let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
                let apfx = (if al_truthy(&(has_al)) { string_downcase(alias.to_string()) } else { tm });
                let al0 = xar_env_aliases(env);
                let al1 = map_put((if al0.is_none() { HashMap::new() } else { al0 }), apfx, tm);
                let uq0 = {
                    let m = xar_env_unqual(env);
                    if m.is_none() {
                        HashMap::new()
                    } else {
                        m
                    }
                };
                let uq1 = (if (al_truthy(&(has_on)) && al_truthy(&(xar_proper_list_p(onlys)))) { xar_env_add_only(uq0, tm, onlys) } else { (if al_truthy(&(has_al)) { uq0 } else { {
                    let exp_all = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exp_all_", tm)) });
                    let exps = (if stbl.is_none() { None } else { stbl.get(concat("__mod_exps_", tm)) });
                    if ((!al_truthy(&(exp_all))) && (!exps.is_none())) {
                        xar_env_add_keys(uq0, tm, map_keys(exps))
                    } else {
                        let defs = (if stbl.is_none() { None } else { stbl.get(concat("__mod_defs_", tm)) });
                        if defs.is_none() {
                            uq0
                        } else {
                            xar_env_add_keys(uq0, tm, map_keys(defs))
                        }
                    }
                } }) });
                let kw = xar_env_kw(env);
                let u1 = xar_l_add_used_idents(map_keys(uq1), kw, xar_env_used(env));
                let u2 = map_put(u1, xar_l_sanitize_ident(apfx, kw), true);
                xar_env_with_mod(xar_env_with_used(env, u2), xar_env_curmod(env), al1, uq1)
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_render_type_list,
        tys(kw, env, stbl, tpset, acc),
        if tys.is_none() {
            reverse(acc)
        } else {
            xar_l_render_type_list(
                tail(tys),
                kw,
                env,
                stbl,
                tpset,
                cons(xar_l_render_type_tp(head(tys), kw, env, stbl, tpset), acc)
            )
        }
    ));
    xar_cge_m_twin(def(xar_l_render_type, ty(kw, env, stbl), xar_l_render_type_tp(ty, kw, env, stbl, None)));
    xar_cge_m_twin(def(xar_l_render_ret_type, ty(kw, env, stbl), xar_l_render_ret_type_tp(ty, kw, env, stbl, None)), def(
        xar_l_multi_ret_ty_p,
        ty(),
        (
            pairp(ty) &&
            (
                symbolp(head(ty)) &&
                ((string_downcase(head(ty).to_string()) == "values") && (xar_proper_list_len(tail(ty)) >= 2))
            )
        )
    ));
    xar_cge_m_twin(def(
        xar_l_body_values_arity,
        body(),
        (if body.is_none() { 0 } else { (if tail(body).is_none() { xar_l_expr_values_arity(head(body)) } else { xar_l_body_values_arity(tail(body)) }) })
    ));
    xar_cge_m_twin(def(
        xar_l_f64_lit,
        x(),
        {
            let t0 = x.to_string();
            if (!(x == x)) {
                xar_l_pick("alNaN()", "al_nan()")
            } else if (t0 == "inf") {
                xar_l_pick("alInf(1)", "al_inf(1.0)")
            } else if (t0 == "-inf") {
                xar_l_pick("alInf(-1)", "al_inf(-1.0)")
            } else {
                t0
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_fold_cons,
        ritems(tail_str),
        if ritems.is_none() {
            tail_str
        } else {
            xar_l_fold_cons(
                tail(ritems),
                concat(xar_l_pick("alCons(", "al_cons("), head(ritems), ", ", tail_str, ")")
            )
        }
    ));
    xar_cge_m_twin(def(
        xar_l_render_quote,
        q(),
        (if q.is_none() { xar_l_pick("nil", "nullptr") } else { (if al_eq(q, true) { "true" } else { (if numberp(q) { xar_l_int_lit(q) } else { (if f64p(q) { xar_l_f64_lit(q) } else { (if stringp(q) { xar_l_escape_str(q) } else { (if symbolp(q) { concat(xar_l_pick("alSym(", "al_sym("), xar_l_escape_str(q.to_string()), ")") } else { (if vecp(q) { xar_l_render_quote_list(xar_vec_to_list(q), None) } else { (if pairp(q) { if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            xar_l_render_quote_list(tail(q), None)
        } else {
            xar_l_render_quote_list(q, None)
        } } else { xar_l_escape_str(format_sexp(q)) }) }) }) }) }) }) }) })
    ));
    xar_cge_m_twin(def(
        xar_l_render_qq,
        q(env, stbl, depth),
        (if q.is_none() { xar_l_pick("nil", "nullptr") } else { (if al_eq(q, true) { "true" } else { (if numberp(q) { xar_l_int_lit(q) } else { (if f64p(q) { xar_l_f64_lit(q) } else { (if stringp(q) { xar_l_escape_str(q) } else { (if symbolp(q) { concat(xar_l_pick("alSym(", "al_sym("), xar_l_escape_str(q.to_string()), ")") } else { (if vecp(q) { xar_l_render_qq_list(xar_vec_to_list(q), env, stbl, depth, None) } else { (if pairp(q) { (if (symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q))) { if (depth == 1) {
            concat(xar_l_pick("alUnquote(", "al_unquote("), xar_l_render_expr(head(tail(q)), env, stbl), ")")
        } else {
            concat(xar_l_pick("alList(alSym(\"unquote\"), ", "sexp(al_sym(\"unquote\"), "), xar_l_render_qq(head(tail(q)), env, stbl, al_wrap((depth - 1))), ")")
        } } else { (if (symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q))) { if (depth == 1) {
            concat(xar_l_pick("alUnquoteSplice(", "al_unquote_splice("), xar_l_render_expr(head(tail(q)), env, stbl), ")")
        } else {
            concat(xar_l_pick("alList(alSym(\"unquote-splicing\"), ", "sexp(al_sym(\"unquote-splicing\"), "), xar_l_render_qq(head(tail(q)), env, stbl, al_wrap((depth - 1))), ")")
        } } else { (if (symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q))) { concat(xar_l_pick("alList(alSym(\"quasiquote\"), ", "sexp(al_sym(\"quasiquote\"), "), xar_l_render_qq(head(tail(q)), env, stbl, al_wrap((depth + 1))), ")") } else { (if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) { xar_l_render_qq_list(tail(q), env, stbl, depth, None) } else { xar_l_render_qq_list(q, env, stbl, depth, None) }) }) }) }) } else { xar_l_escape_str(format_sexp(q)) }) }) }) }) }) }) }) })
    ));
    xar_cge_m_twin(def(
        xar_l_render_cond_list,
        xs(env, stbl, acc),
        if xs.is_none() {
            reverse(acc)
        } else {
            xar_l_render_cond_list(tail(xs), env, stbl, cons(xar_l_render_cond(head(xs), env, stbl), acc))
        }
    ));
    xar_cge_m_twin(def(
        xar_l_render_cmp_chain,
        op(vals, acc),
        if (vals.is_none() || tail(vals).is_none()) {
            concat("(", string_join(reverse(acc), " && "), ")")
        } else {
            xar_l_render_cmp_chain(
                op,
                tail(vals),
                cons(concat("(", head(vals), " ", op, " ", head(tail(vals)), ")"), acc)
            )
        }
    ));
    xar_cge_m_twin(def(
        xar_l_render_expr_list,
        xs(env, stbl, acc),
        (if xs.is_none() { reverse(acc) } else { (if pairp(xs) { xar_l_render_expr_list(tail(xs), env, stbl, cons(xar_l_render_expr(head(xs), env, stbl), acc)) } else { reverse(cons(xar_l_render_expr(xs, env, stbl), acc)) }) })
    ));
    xar_cge_m_twin(def(
        xar_l_adt_vname,
        hn(env, stbl, kw),
        {
            let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
            let ren = if ((!ak.is_none()) && (!stbl.is_none())) {
                stbl.get(concat(xar_l_pick("__go_vrename_", "__cpp_vrename_"), ak))
            } else {
                None
            };
            if stringp(ren) {
                ren
            } else {
                xar_l_lookup_pascal(hn, env, stbl, kw)
            }
        }
    ), def(
        xar_l_extract_targs,
        ty_str(adt_name),
        if (stringp(ty_str) &&
                stringp(adt_name) &&
                (ty_str.len() > adt_name.len()) &&
                al_truthy(&(string_eq_at(ty_str, 0, concat(adt_name, xar_l_pick("[", "<")))))) {
            (&ty_str[adt_name.len()..ty_str.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ""
        }
    ));
    xar_cge_m_twin(def(xar_l_render_adt_lit, hn(args, env, stbl), xar_l_render_adt_lit_ty(hn, args, env, stbl, None)));
    xar_cge_m_twin(def(
        xar_l_special_head_p,
        hn(),
        al_or(
            xar_special_head_p(hn),
            || (
                (hn == "quasiquote") ||
                (
                    (hn == "unquote") ||
                    (
                        (hn == "unquote-splicing") ||
                        ((hn == "catch-return") || ((hn == "return-val") || (hn == "values")))
                    )
                )
            )
        )
    ), def(
        xar_l_compound_form_p,
        e(),
        if pairp(e) {
            if symbolp(head(e)) {
                {
                    let hn = head(e).to_string();
                    (
                        (hn == "let") ||
                        (
                            (hn == "par-let") ||
                            (
                                (hn == "let*") ||
                                (
                                    (hn == "mv-let") ||
                                    (
                                        (hn == "bind") ||
                                        (
                                            (hn == "progn") ||
                                            (
                                                (hn == "with-arena") ||
                                                (
                                                    (hn == "if") ||
                                                    (
                                                        (hn == "cond") ||
                                                        (
                                                            (hn == "case") ||
                                                            (
                                                                (hn == "match") ||
                                                                (
                                                                    (hn == "recv-match") ||
                                                                    (
                                                                        (hn == "error") ||
                                                                        (
                                                                            (hn == "catch-return") ||
                                                                            ((hn == "return-val") || ((hn == "setq") || ((hn == "while") || (hn == "->>"))))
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
    ));
    xar_cge_m_twin(def_(
        xar_l_m_call,
        pre(suf, args, env, stbl),
        concat(pre, string_join(xar_l_render_expr_list(args, env, stbl, None), ", "), suf)
    ));
    xar_cge_m_twin(def(
        xar_l_pat_or,
        pats(scrut, env, stbl, acc),
        if pats.is_none() {
            (if acc.is_none() { "false" } else { concat("(", string_join(reverse(acc), " || "), ")") })
        } else {
            xar_l_pat_or(tail(pats), scrut, env, stbl, cons(xar_l_pat_cond(head(pats), scrut, env, stbl), acc))
        }
    ));
    xar_cge_m_twin(def(
        xar_l_scrut_is_struct_p,
        scrut(sname, stbl),
        if stbl.is_none() {
            None
        } else {
            {
                let lt = stbl.get(concat(xar_l_pick("__go_ltype_", "__cpp_ltype_"), scrut));
                if stringp(lt) {
                    if (lt == sname) {
                        true
                    } else {
                        if (lt.len() > sname.len()) {
                            string_eq_at(lt, 0, concat(sname, xar_l_pick("[", "<")))
                        } else {
                            None
                        }
                    }
                } else {
                    None
                }
            }
        }
    ), def(
        xar_l_single_adt_p,
        hn(env, stbl),
        {
            let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
            (
                (!ak.is_none()) &&
                (
                    (!stbl.is_none()) &&
                    stbl.contains_key(concat(xar_l_pick("__go_single_", "__cpp_single_"), ak))
                )
            )
        }
    ));
    xar_cge_m_twin(def(
        xar_l_pat_struct_name,
        hn(scrut, env, stbl, kw),
        {
            let vname0 = xar_l_adt_vname(hn, env, stbl, kw);
            let (ak, _bk, _m, _tm) = xar_resolve_adt_var(hn, env, stbl);
            let adt_tname = if ((!ak.is_none()) && (!stbl.is_none())) {
                stbl.get(concat(xar_l_pick("__go_vgeneric_", "__cpp_vgeneric_"), ak))
            } else {
                None
            };
            let lt = if stbl.is_none() {
                None
            } else {
                stbl.get(concat(xar_l_pick("__go_ltype_", "__cpp_ltype_"), scrut))
            };
            let targs = if ((!adt_tname.is_none()) && stringp(lt)) {
                (xar_l_pick(xar_l_extract_targs, xar_l_extract_targs_any))(lt, adt_tname)
            } else {
                ""
            };
            concat(vname0, targs)
        }
    ));
    xar_cge_m_twin(def(
        xar_l_pat_collect_list_binds,
        pats(access, env, stbl, acc),
        if pats.is_none() {
            acc
        } else {
            xar_l_pat_collect_list_binds(
                tail(pats),
                concat(xar_l_pick("alTail(", "al_tail("), access, ")"),
                env,
                stbl,
                xar_l_pat_collect_binds(
                    head(pats),
                    concat(xar_l_pick("alHead(", "al_head("), access, ")"),
                    env,
                    stbl,
                    acc
                )
            )
        }
    ));
    xar_cge_m_twin(def(
        xar_l_bind_params_loop,
        ps(is_macro, env, stbl, acc_n, acc_t, acc_p, acc_u),
        {
            let kw = xar_env_kw(env);
            if ps.is_none() {
                (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
            } else if (pairp(ps) && symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
                if pairp(tail(ps)) {
                    let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(tail(ps)));
                    let (nm, env2) = xar_l_env_alloc_wild(sym_2, env);
                    let tys = if al_truthy(&(has_ty)) {
                        xar_l_render_type(xar_rest_elem_ty(ty, env, stbl), kw, env, stbl)
                    } else {
                        xar_l_pick("any", "AlVal")
                    };
                    let nacc_p = (if al_truthy(&(has_pred)) { cons(pred, acc_p) } else { acc_p });
                    (reverse(cons(nm, acc_n)), reverse(cons(tys, acc_t)), true, reverse(nacc_p), reverse(acc_u), env2)
                } else {
                    (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
                }
            } else if pairp(ps) {
                let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
                let (nm, env2) = xar_l_env_alloc_wild(sym_2, env);
                let tys = if al_truthy(&(has_ty)) {
                    (xar_l_pick(xar_l_render_type, xar_l_render_param_type))(ty, kw, env, stbl)
                } else {
                    xar_l_pick("any", "auto")
                };
                let nacc_p = (if al_truthy(&(has_pred)) { cons(pred, acc_p) } else { acc_p });
                let nacc_u = if (al_truthy(&(has_ty)) && al_truthy(&(xar_ty_is_unique_p(ty)))) {
                    cons(concat(nm, ": ", ty.to_string()), acc_u)
                } else {
                    acc_u
                };
                xar_l_bind_params_loop(
                    tail(ps),
                    is_macro,
                    env2,
                    stbl,
                    cons(nm, acc_n),
                    cons(tys, acc_t),
                    nacc_p,
                    nacc_u
                )
            } else if symbolp(ps) {
                let (nm, env2) = xar_l_env_alloc_wild(ps, env);
                (reverse(cons(nm, acc_n)), reverse(cons(xar_l_pick("any", "auto"), acc_t)), is_macro, reverse(acc_p), reverse(acc_u), env2)
            } else {
                (reverse(acc_n), reverse(acc_t), None, reverse(acc_p), reverse(acc_u), env)
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_bind_params,
        params(is_macro, env0, stbl),
        {
            let top_used = xar_env_used(env0);
            let param_env0 = xar_env_with_used(env0, HashMap::new());
            let (pnames, ptypes, has_rest, preqs, uniq_ps, env1_raw) = xar_l_bind_params_loop(params, is_macro, param_env0, stbl, None, None, None, None);
            let env1 = xar_env_with_used(env1_raw, xar_merge_used_loop(map_keys(xar_env_used(env1_raw)), top_used));
            (pnames, ptypes, has_rest, preqs, uniq_ps, env1)
        }
    ));
    xar_cge_m_twin(def(
        xar_l_render_contract_asserts,
        exprs(kind, env, stbl, acc),
        if exprs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            {
                let es = xar_l_render_cond(head(exprs), env, stbl);
                let line = concat(xar_l_pick("\talAssert(", "  al_assert("), es, ", \"", kind, xar_l_pick("\")\n", "\");\n"));
                xar_l_render_contract_asserts(tail(exprs), kind, env, stbl, cons(line, acc))
            }
        }
    ), def(
        xar_l_render_contract_comments,
        exprs(kind, env, stbl, acc),
        if exprs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            {
                let es = (xar_l_pick(xar_sanitize_comment, xar_l_sanitize_comment))(
                    xar_l_render_expr(head(exprs), env, stbl),
                    None
                );
                let line = concat(xar_l_pick("\t// ", "  // "), kind, ": ", es, "\n");
                xar_l_render_contract_comments(tail(exprs), kind, env, stbl, cons(line, acc))
            }
        }
    ));
    xar_cge_m_twin(def(
        xar_l_ctor_params,
        pnames(ftypes, acc),
        if pnames.is_none() {
            string_join(reverse(acc), ", ")
        } else {
            xar_l_ctor_params(
                tail(pnames),
                tail(ftypes),
                cons(
                    xar_l_pick(concat(head(pnames), " ", head(ftypes)), concat(head(ftypes), " ", head(pnames))),
                    acc
                )
            )
        }
    ));
}

