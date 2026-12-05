// [Alien pure view (rust) | 187 fns, 0 structs | 0 effectful]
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

/// Erlang reserved keywords (OTP 27+, including maybe/else)
pub fn xar_erl_kw() -> HashMap<Val, Val> {
    xar_list_to_set(
        vec![
            "after",
            "and",
            "andalso",
            "band",
            "begin",
            "bnot",
            "bor",
            "bsl",
            "bsr",
            "bxor",
            "case",
            "catch",
            "cond",
            "div",
            "end",
            "fun",
            "if",
            "let",
            "not",
            "of",
            "or",
            "orelse",
            "receive",
            "rem",
            "try",
            "when",
            "xor",
            "maybe",
            "else"
        ]
    )
}

/// Auto-imported Erlang BIFs that user-defined top-level functions must not shadow
pub fn xar_erl_bifs() -> Val {
    xar_list_to_set(
        vec![
            "abs",
            "apply",
            "atom_to_binary",
            "atom_to_list",
            "binary_part",
            "binary_to_atom",
            "binary_to_existing_atom",
            "binary_to_float",
            "binary_to_integer",
            "binary_to_list",
            "binary_to_term",
            "bit_size",
            "bitstring_to_list",
            "byte_size",
            "ceil",
            "date",
            "demonitor",
            "element",
            "erase",
            "error",
            "exit",
            "float",
            "float_to_binary",
            "float_to_list",
            "floor",
            "garbage_collect",
            "get",
            "get_keys",
            "group_leader",
            "halt",
            "hd",
            "integer_to_binary",
            "integer_to_list",
            "iolist_size",
            "iolist_to_binary",
            "is_alive",
            "is_atom",
            "is_binary",
            "is_bitstring",
            "is_boolean",
            "is_float",
            "is_function",
            "is_integer",
            "is_list",
            "is_map",
            "is_map_key",
            "is_number",
            "is_pid",
            "is_port",
            "is_process_alive",
            "is_record",
            "is_reference",
            "is_tuple",
            "length",
            "link",
            "list_to_atom",
            "list_to_binary",
            "list_to_bitstring",
            "list_to_existing_atom",
            "list_to_float",
            "list_to_integer",
            "list_to_pid",
            "list_to_port",
            "list_to_ref",
            "list_to_tuple",
            "make_ref",
            "map_get",
            "map_size",
            "max",
            "min",
            "monitor",
            "monitor_node",
            "node",
            "nodes",
            "now",
            "open_port",
            "pid_to_list",
            "port_close",
            "port_command",
            "port_connect",
            "port_control",
            "pre_loaded",
            "process_flag",
            "process_info",
            "processes",
            "purge_module",
            "put",
            "register",
            "registered",
            "round",
            "self",
            "setelement",
            "size",
            "spawn",
            "spawn_link",
            "spawn_monitor",
            "spawn_opt",
            "split_binary",
            "statistics",
            "term_to_binary",
            "throw",
            "time",
            "tl",
            "trunc",
            "tuple_size",
            "tuple_to_list",
            "unlink",
            "unregister",
            "whereis"
        ]
    )
}

/// Reserved helper names emitted by this renderer
pub fn xar_erl_helper_names() -> Val {
    vec![
        "al_truthy",
        "al_assert",
        "al_div",
        "al_mod",
        "al_wrap",
        "al_equal",
        "al_eq",
        "al_vec",
        "al_at",
        "al_map_get_or",
        "al_vec_get_or",
        "al_list_head_or",
        "al_try_parse_lisp",
        "al_put",
        "al_len",
        "al_sub",
        "al_nth",
        "al_cons",
        "al_car",
        "al_cdr",
        "al_str",
        "al_int",
        "al_f64",
        "al_sym",
        "al_vec_sum",
        "al_apply",
        "al_future",
        "al_force",
        "al_try",
        "al_while",
        "al_pairp",
        "al_null",
        "al_vecp",
        "al_futurep",
        "al_toplevel"
    ]
}

/// Check whether an ASCII byte is a lowercase letter `a`..`z` for Erlang atom/variable classification.
pub fn xar_erl_is_lower(cc: Val) -> Val {
    ((cc >= 97) && (cc <= 122))
}

/// Check whether an ASCII byte is an uppercase letter `A`..`Z` for Erlang variable classification.
pub fn xar_erl_is_upper(cc: Val) -> Val {
    ((cc >= 65) && (cc <= 90))
}

/// Check whether an ASCII byte is an ASCII digit `0`..`9`.
pub fn xar_erl_is_digit(cc: Val) -> Val {
    ((cc >= 48) && (cc <= 57))
}

/// Lowercase an ASCII uppercase byte and return it as a 1-byte string for Erlang atom sanitization.
pub fn xar_erl_low_cc(cc: Val) -> Val {
    if al_truthy(&(xar_erl_is_upper(cc))) {
        bytes_byte(al_wrap((cc + 32)))
    } else {
        bytes_byte(cc)
    }
}

/// Format a byte as an Erlang `\x{NN}` escape for control characters or non-UTF-8 raw bytes.
pub fn xar_erl_hex_esc(cc: Val) -> Val {
    concat("\\x{", xar_hex_nibble(((cc >> 4) & 15)), xar_hex_nibble((cc & 15)), "}")
}

/// Valid Erlang string / single-quoted atom escaper (handles UTF-8 and raw bytes)
pub fn xar_erl_escape_quoted_loop(s: Val, i: Val, n: Val, qcc: Val, seg: Val, acc: Val) -> Val {
    if (i >= n) {
        let acc2 = xar_cge_flush(s, seg, i, acc);
        let qstr = bytes_byte(qcc);
        bytes_concat(cons(qstr, reverse(cons(qstr, acc2))))
    } else {
        let cc = al_at(s, i);
        if ((cc == qcc) || (cc == 92) || (cc < 32) || (cc == 127)) {
            let acc2 = xar_cge_flush(s, seg, i, acc);
            let rep = (if (cc == 10) { "\\n" } else { (if (cc == 13) { "\\r" } else { (if (cc == 9) { "\\t" } else { (if (cc == 92) { "\\\\" } else { (if (cc == 34) { "\\\"" } else { (if (cc == 39) { "\\'" } else { xar_erl_hex_esc(cc) }) }) }) }) }) });
            xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, al_wrap((i + 1)), cons(rep, acc2))
        } else if (cc >= 128) {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_erl_escape_quoted_loop(s, al_wrap((i + k)), n, qcc, seg, acc)
            } else {
                xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, al_wrap((i + 1)), cons(xar_erl_hex_esc(cc), xar_cge_flush(s, seg, i, acc)))
            }
        } else {
            xar_erl_escape_quoted_loop(s, al_wrap((i + 1)), n, qcc, seg, acc)
        }
    }
}

/// Wrap a byte string as a double-quoted Erlang string literal with lossless UTF-8 and raw-byte escaping.
pub fn xar_erl_escape_str(s: Val) -> Val {
    xar_erl_escape_quoted_loop(s, 0, s.len(), 34, 0, None)
}

/// Wrap a raw symbol string as a single-quoted Erlang atom literal with lossless escaping.
pub fn xar_erl_escape_atom_q(s: Val) -> Val {
    xar_erl_escape_quoted_loop(s, 0, s.len(), 39, 0, None)
}

/// Check if raw string is a valid bare unquoted Erlang atom
pub fn xar_erl_bare_atom_chars_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let cc = al_at(s, i);
        if (al_truthy(&(xar_erl_is_lower(cc))) || al_truthy(&(xar_erl_is_digit(cc))) || (cc == 95)) {
            xar_erl_bare_atom_chars_p(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Check whether a raw string is a valid unquoted Erlang atom that does not collide with Erlang keywords.
pub fn xar_erl_bare_atom_p(s: Val, kw: Val) -> Val {
    let n = s.len();
    if (n > 0) {
        if al_truthy(&(xar_erl_is_lower(al_at(s, 0)))) {
            (if al_truthy(&(xar_erl_bare_atom_chars_p(s, 1, n))) { (!kw.contains_key(s)) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Compute a deterministic 32-bit FNV-1a hash of byte string `s` using 61-bit fixnum arithmetic.
pub fn xar_fnv1a_loop(s: Val, i: Val, n: Val, h: Val) -> Val {
    if (i >= n) {
        h
    } else {
        xar_fnv1a_loop(s, al_wrap((i + 1)), n, (al_wrap(((h ^ al_at(s, i)) * 16777619)) & 4294967295))
    }
}

/// Format a 32-bit FNV-1a hash as 8 lowercase hexadecimal digits for deterministic long-atom suffixes.
pub fn xar_hash_hex8(s: Val) -> Val {
    let h = xar_fnv1a_loop(s, 0, s.len(), 2166136261);
    concat(xar_hex_nibble(((h >> 28) & 15)), xar_hex_nibble(((h >> 24) & 15)), xar_hex_nibble(((h >> 20) & 15)), xar_hex_nibble(((h >> 16) & 15)), xar_hex_nibble(((h >> 12) & 15)), xar_hex_nibble(((h >> 8) & 15)), xar_hex_nibble(((h >> 4) & 15)), xar_hex_nibble((h & 15)))
}

/// Step back from `lim` past UTF-8 continuation bytes so slicing `s` at the returned offset never splits
/// a valid multi-byte UTF-8 sequence.
pub fn xar_utf8_safe_cut(s: Val, lim: Val) -> Val {
    if (lim <= 0) {
        0
    } else {
        let b = al_at(s, lim);
        if ((b >= 128) && (b <= 191)) {
            xar_utf8_safe_cut(s, al_wrap((lim - 1)))
        } else {
            lim
        }
    }
}

/// Measure the BEAM UTF-8 byte length of an escaped Erlang atom (valid UTF-8 sequences keep their
/// byte length; ill-formed bytes `>= 128` escape to `\x{XX}` which occupies 2 UTF-8 bytes in BEAM).
pub fn xar_erl_atom_utf8_len(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let cc = al_at(s, i);
        if (cc < 128) {
            xar_erl_atom_utf8_len(s, al_wrap((i + 1)), n, al_wrap((acc + 1)))
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                xar_erl_atom_utf8_len(s, al_wrap((i + k)), n, al_wrap((acc + k)))
            } else {
                xar_erl_atom_utf8_len(s, al_wrap((i + 1)), n, al_wrap((acc + 2)))
            }
        }
    }
}

/// Find the largest raw byte prefix offset of `s` whose BEAM UTF-8 atom length does not exceed `lim`,
/// never splitting a valid multi-byte UTF-8 sequence.
pub fn xar_erl_atom_utf8_cut(s: Val, i: Val, n: Val, lim: Val, acc: Val) -> Val {
    if (i >= n) {
        i
    } else {
        let cc = al_at(s, i);
        if (cc < 128) {
            if (al_wrap((acc + 1)) > lim) {
                i
            } else {
                xar_erl_atom_utf8_cut(s, al_wrap((i + 1)), n, lim, al_wrap((acc + 1)))
            }
        } else {
            let k = xar_utf8_seq_len(s, i, n);
            if (k > 0) {
                if (al_wrap((acc + k)) > lim) {
                    i
                } else {
                    xar_erl_atom_utf8_cut(s, al_wrap((i + k)), n, lim, al_wrap((acc + k)))
                }
            } else if (al_wrap((acc + 2)) > lim) {
                i
            } else {
                xar_erl_atom_utf8_cut(s, al_wrap((i + 1)), n, lim, al_wrap((acc + 2)))
            }
        }
    }
}

/// Cap an Erlang atom or identifier string to `max-len` BEAM UTF-8 bytes (below BEAM's 255-byte hard
/// limit) by keeping a sequence-safe prefix plus a deterministic `_h<8hex>` suffix.
pub fn xar_erl_cap_atom(s: Val, max_len: Val) -> Val {
    let n = s.len();
    if (xar_erl_atom_utf8_len(s, 0, n, 0) <= max_len) {
        s
    } else {
        let cut = xar_erl_atom_utf8_cut(s, 0, n, al_wrap((max_len - 10)), 0);
        concat((&s[0..cut] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "_h", xar_hash_hex8(s))
    }
}

/// Render an Alien symbol as a bare Erlang atom when valid, or a single-quoted Erlang atom otherwise,
/// capping BEAM UTF-8 atom length safely below BEAM's 255-byte limit.
pub fn xar_erl_atom_lit(raw: Val, kw: Val) -> Val {
    let r = xar_erl_cap_atom(raw, 240);
    if al_truthy(&(xar_erl_bare_atom_p(r, kw))) {
        r
    } else {
        xar_erl_escape_atom_q(r)
    }
}

/// Sanitize raw Alien identifier to lowercase unquoted Erlang atom base
pub fn xar_erl_san_atom_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            xar_erl_san_atom_loop(s, al_wrap((i + 2)), n, cons("_to_", acc))
        } else if (cc == 45) {
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons("_", acc))
        } else if (al_truthy(&(xar_erl_is_lower(cc))) || al_truthy(&(xar_erl_is_digit(cc))) || (cc == 95)) {
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(cc), acc))
        } else if al_truthy(&(xar_erl_is_upper(cc))) {
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(xar_erl_low_cc(cc), acc))
        } else {
            let tok = xar_san_special(cc, None, (!acc.is_none()));
            xar_erl_san_atom_loop(s, al_wrap((i + 1)), n, cons(tok, acc))
        }
    }
}

/// Ensure a sanitized Erlang atom starts with a lowercase letter (prefixing `a_`), stays safely below
/// BEAM's 255-char atom cap, and avoids Erlang keywords by appending `_`.
pub fn xar_erl_fix_atom_head(s: Val, kw: Val) -> Val {
    let s1 = (if (s.len() == 0) { "a_sym" } else { s });
    let c0 = al_at(s1, 0);
    let s2 = (if al_truthy(&(xar_erl_is_lower(c0))) { s1 } else { concat("a_", s1) });
    let s3 = xar_erl_cap_atom(s2, 220);
    if kw.contains_key(s3) {
        concat(s3, "_")
    } else {
        s3
    }
}

/// Compute the base lowercase unquoted Erlang atom name for an Alien identifier, mapping `_` to `a_wild`.
pub fn xar_erl_san_atom_base(raw: Val, kw: Val) -> Val {
    if (raw == "_") {
        "a_wild"
    } else {
        xar_erl_fix_atom_head(xar_erl_san_atom_loop(raw, 0, raw.len(), None), kw)
    }
}

/// Sanitize and `_`-join dot-separated module path segments into a single lowercase Erlang atom.
pub fn xar_erl_mod_segs_loop(segs: Val, kw: Val, acc: Val) -> Val {
    if segs.is_none() {
        xar_erl_fix_atom_head(string_join(reverse(acc), "_"), kw)
    } else {
        xar_erl_mod_segs_loop(tail(segs), kw, cons(xar_erl_san_atom_base(head(segs), kw), acc))
    }
}

/// Convert a dotted Alien module name into a valid unquoted Erlang module atom.
pub fn xar_erl_mod_atom(mraw: Val, kw: Val) -> Val {
    let segs = xar_split_dot_loop(mraw, 0, mraw.len(), 0, None);
    xar_erl_mod_segs_loop(segs, kw, None)
}

/// Precompute base Erlang atom identifiers and a raw-to-base map in one pass so collision assignment avoids re-sanitizing symbols.
pub fn xar_erl_mangle_bases_and_map(names: Val, kw: Val, bases: Val, bmap: Val) -> Val {
    if names.is_none() {
        (bases, bmap)
    } else {
        let raw = head(names);
        let b = xar_erl_san_atom_base(raw, kw);
        xar_erl_mangle_bases_and_map(tail(names), kw, map_put(bases, b, true), map_put(bmap, raw, b))
    }
}

/// Assign unique Erlang atom identifiers across all symbols while populating the `scache` memo table.
pub fn xar_erl_mangle_assign2(names: Val, kw: Val, bases: Val, bmap: Val, taken: Val, ov: Val, scache: Val, udefs: Val) -> Val {
    if names.is_none() {
        (taken, ov, scache)
    } else {
        let raw = head(names);
        let b = bmap.get(raw);
        let hit = taken.get(b);
        let bif_ok = ((hit == sym("bif")) && udefs.get(raw).is_none());
        if ((raw == "_") || hit.is_none() || al_truthy(&(bif_ok))) {
            xar_erl_mangle_assign2(tail(names), kw, bases, bmap, map_put(taken, b, raw), ov, map_put(scache, raw, b), udefs)
        } else {
            let cand = xar_mangle_fresh(b, 2, taken, bases);
            xar_erl_mangle_assign2(tail(names), kw, bases, bmap, map_put(taken, cand, raw), map_put(ov, concat("mg: ", raw), cand), map_put(scache, raw, cand), udefs)
        }
    }
}

/// Seed the Erlang mangling table with auto-imported BIF names marked `'bif` so only user-defined functions of the same name get suffixed.
pub fn xar_erl_mark_bifs(ks: Val, taken: Val) -> Val {
    if ks.is_none() {
        taken
    } else {
        xar_erl_mark_bifs(tail(ks), map_put(taken, head(ks), sym("bif")))
    }
}

/// Collect user-defined function, macro, and `defvar` names across top-level and module forms to protect Erlang BIFs and helpers.
pub fn xar_erl_collect_all_udefs(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let f = head(stk);
        let rest = tail(stk);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_collect_all_udefs(rest, acc)
        } else if ((al_eq(head(f), sym("def")) ||
                al_eq(head(f), sym("defun")) ||
                al_eq(head(f), sym("def-")) ||
                al_eq(head(f), sym("defun-local"))) &&
            pairp(tail(f)) &&
            al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) {
            let (_fsym, fraw, _tps) = xar_split_fn_hdr(head(tail(f)));
            xar_erl_collect_all_udefs(rest, map_put(acc, fraw, true))
        } else if ((al_eq(head(f), sym("defmacro")) || al_eq(head(f), sym("defvar"))) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f)))) {
            xar_erl_collect_all_udefs(rest, map_put(acc, head(tail(f)).to_string(), true))
        } else if (al_eq(head(f), sym("module")) && pairp(tail(f))) {
            xar_erl_collect_all_udefs(xar_append_fast(tail(tail(f)), rest), acc)
        } else {
            xar_erl_collect_all_udefs(rest, acc)
        }
    }
}

/// Build the per-program Erlang keyword, `scache`, and injective atom mangling map preventing symbol, BIF, and `al_*` helper collisions.
pub fn xar_erl_build_mangle(forms: Val, stbl: Val) -> Val {
    let kw00 = map_put(xar_erl_kw(), "qm-on", true);
    let kw0 = xar_top_slash_marks(stbl, xar_merge_map(kw00, xar_qual_mods_loop(forms, HashMap::new())));
    let names = xar_collect_syms(forms, None, HashMap::new(), None);
    let udefs = xar_erl_collect_all_udefs(forms, HashMap::new());
    let bifs = xar_erl_bifs();
    let taken0 = xar_erl_mark_bifs(map_keys(bifs), xar_list_to_set(xar_erl_helper_names()));
    let (bases, bmap) = xar_erl_mangle_bases_and_map(names, kw0, HashMap::new(), HashMap::new());
    let (taken, ov, scache) = xar_erl_mangle_assign2(names, kw0, bases, bmap, taken0, HashMap::new(), HashMap::new(), udefs);
    map_put(xar_mangle_marks(map_keys(taken), xar_merge_map(kw0, ov)), sym("scache"), scache)
}

/// Look up the injective mangled Erlang atom via `scache` fast path, `mg:` override, or base atom sanitization.
pub fn xar_erl_atom_ident(raw: Val, kw: Val) -> Val {
    let sc = kw.get(sym("scache"));
    let shit = (if sc.is_none() { None } else { sc.get(raw) });
    if (!shit.is_none()) {
        shit
    } else {
        let hit = kw.get(concat("mg: ", raw));
        if (!hit.is_none()) {
            hit
        } else {
            xar_erl_san_atom_base(raw, kw)
        }
    }
}

/// Sanitize Alien variable name to valid Erlang variable ([A-Z_][A-Za-z0-9_]*)
pub fn xar_erl_var_loop(s: Val, i: Val, n: Val, cap_next: Val, acc: Val) -> Val {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let cc = al_at(s, i);
        if ((cc == 45) && (al_wrap((i + 1)) < n) && (al_at(s, al_wrap((i + 1))) == 62)) {
            xar_erl_var_loop(s, al_wrap((i + 2)), n, true, cons("To", acc))
        } else if ((cc == 45) || (cc == 95)) {
            xar_erl_var_loop(s, al_wrap((i + 1)), n, true, acc)
        } else if (al_truthy(&(xar_erl_is_lower(cc))) ||
            al_truthy(&(xar_erl_is_upper(cc))) ||
            al_truthy(&(xar_erl_is_digit(cc)))) {
            let ch = if (al_truthy(&(cap_next)) && al_truthy(&(xar_erl_is_lower(cc)))) {
                xar_cap_cc(cc)
            } else {
                bytes_byte(cc)
            };
            xar_erl_var_loop(s, al_wrap((i + 1)), n, None, cons(ch, acc))
        } else {
            let tok = xar_san_special(cc, true, (!acc.is_none()));
            xar_erl_var_loop(s, al_wrap((i + 1)), n, true, cons(tok, acc))
        }
    }
}

/// Convert an Alien variable name into a valid Erlang variable base matching `[A-Z_][A-Za-z0-9_]*`,
/// capping length safely below BEAM's 255-char limit.
pub fn xar_erl_var_base(raw: Val) -> Val {
    let res = (if (raw == "_") { "_" } else { (if (raw.len() == 0) { "V" } else { (if (al_at(raw, 0) == 95) { {
        let rest = xar_erl_var_loop(raw, 1, raw.len(), true, None);
        if (rest.len() == 0) {
            "_V"
        } else {
            concat("_", rest)
        }
    } } else { {
        let b = xar_erl_var_loop(raw, 0, raw.len(), true, None);
        if (b.len() == 0) {
            "V"
        } else if al_truthy(&(xar_erl_is_upper(al_at(b, 0)))) {
            b
        } else if al_truthy(&(xar_erl_is_lower(al_at(b, 0)))) {
            concat(xar_cap_cc(al_at(b, 0)), (&b[1..b.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            concat("V", b)
        }
    } }) }) });
    if (res.len() > 220) {
        xar_erl_cap_atom(res, 220)
    } else {
        res
    }
}

/// Erlang env: (vec rmap used kw curmod aliases unqual funs vars)
pub fn xar_erl_env_make(rmap: Val, used: Val, kw: Val, curmod: Val, aliases: Val, unqual: Val, funs: Val, vars: Val) -> Val {
    vec![rmap, used, kw, curmod, aliases, unqual, funs, vars]
}

/// Read the local variable rename map slot from an Erlang renderer environment vector.
pub fn xar_erl_env_rmap(e: Val) -> Val {
    al_at(e, 0)
}

/// Read the set of already-allocated Erlang variable names from an Erlang environment vector.
pub fn xar_erl_env_used(e: Val) -> Val {
    al_at(e, 1)
}

/// Read the keyword and injective mangling map slot from an Erlang environment vector.
pub fn xar_erl_env_kw(e: Val) -> Val {
    al_at(e, 2)
}

/// Read the enclosing lowercase module name (or nil at top level) from an Erlang environment vector.
pub fn xar_erl_env_curmod(e: Val) -> Val {
    al_at(e, 3)
}

/// Read the imported module alias map slot from an Erlang environment vector.
pub fn xar_erl_env_aliases(e: Val) -> Val {
    al_at(e, 4)
}

/// Read the unqualified-import lookup map slot from an Erlang environment vector.
pub fn xar_erl_env_unqual(e: Val) -> Val {
    al_at(e, 5)
}

/// Read the prescanned function name/arity table slot from an Erlang environment vector.
pub fn xar_erl_env_funs(e: Val) -> Val {
    al_at(e, 6)
}

/// Read the prescanned zero-arity `defvar` thunk table slot from an Erlang environment vector.
pub fn xar_erl_env_vars(e: Val) -> Val {
    al_at(e, 7)
}

/// Return a copy of an Erlang environment with an updated set of allocated variable names, reusing `e` when unchanged.
pub fn xar_erl_env_with_used(e: Val, used: Val) -> Val {
    if al_eq(xar_erl_env_used(e), used) {
        e
    } else {
        xar_erl_env_make(xar_erl_env_rmap(e), used, xar_erl_env_kw(e), xar_erl_env_curmod(e), xar_erl_env_aliases(e), xar_erl_env_unqual(e), xar_erl_env_funs(e), xar_erl_env_vars(e))
    }
}

/// Return a copy of an Erlang environment with updated current module, import aliases, and unqualified imports.
pub fn xar_erl_env_with_mod(e: Val, curmod: Val, aliases: Val, unqual: Val) -> Val {
    xar_erl_env_make(xar_erl_env_rmap(e), xar_erl_env_used(e), xar_erl_env_kw(e), curmod, aliases, unqual, xar_erl_env_funs(e), xar_erl_env_vars(e))
}

/// Probe `Base_1`, `Base_2`, ... until finding an unused Erlang variable name to preserve single-assignment semantics.
pub fn xar_erl_fresh_var_loop(base: Val, k: Val, used: Val) -> Val {
    let cand = concat(base, "_", k.to_string());
    if used.contains_key(cand) {
        xar_erl_fresh_var_loop(base, al_wrap((k + 1)), used)
    } else {
        cand
    }
}

/// Allocate a fresh single-assignment Erlang variable for a binding (keeping `_` blank) and record it in the scope.
pub fn xar_erl_alloc_var(raw_sym: Val, env: Val) -> Val {
    let raw = (if symbolp(raw_sym) { raw_sym.to_string() } else { "_v" });
    if (raw == "_") {
        ("_", env)
    } else {
        let base = xar_erl_var_base(raw);
        let used = xar_erl_env_used(env);
        let chosen = (if used.contains_key(base) { xar_erl_fresh_var_loop(base, 1, used) } else { base });
        let nrmap = map_put(xar_erl_env_rmap(env), raw, chosen);
        let nused = map_put(used, chosen, true);
        (chosen, xar_erl_env_make(nrmap, nused, xar_erl_env_kw(env), xar_erl_env_curmod(env), xar_erl_env_aliases(env), xar_erl_env_unqual(env), xar_erl_env_funs(env), xar_erl_env_vars(env)))
    }
}

/// Allocate a fresh synthetic Erlang temporary variable (e.g. `AlCond_1`, `Result_1`) and mark it used.
pub fn xar_erl_fresh_tmp(pfx: Val, env: Val) -> Val {
    let used = xar_erl_env_used(env);
    let chosen = xar_erl_fresh_var_loop(pfx, 1, used);
    (chosen, xar_erl_env_with_used(env, map_put(used, chosen, true)))
}

/// Float literal normalizer (Erlang requires digits on both sides of '.', no NaN/Inf literals)
pub fn xar_erl_find_char_loop(s: Val, i: Val, n: Val, cc: Val) -> Val {
    if (i >= n) {
        -1
    } else if (al_at(s, i) == cc) {
        i
    } else {
        xar_erl_find_char_loop(s, al_wrap((i + 1)), n, cc)
    }
}

/// Normalize numeric string syntax to satisfy Erlang's strict float grammar requiring digits on both sides of `.`.
pub fn xar_erl_fix_float_str(s: Val) -> Val {
    let n = s.len();
    let dot = xar_erl_find_char_loop(s, 0, n, 46);
    let el = xar_erl_find_char_loop(s, 0, n, 101);
    let eu = xar_erl_find_char_loop(s, 0, n, 69);
    let epos = (if (el >= 0) { el } else { eu });
    if ((dot < 0) && (epos >= 0)) {
        concat((&s[0..epos] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ".0", (&s[epos..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (dot < 0) {
        concat(s, ".0")
    } else if (dot == 0) {
        concat("0", s)
    } else if ((dot == 1) && (al_at(s, 0) == 45)) {
        concat("-0", (&s[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (al_wrap((dot + 1)) == n) {
        concat(s, "0")
    } else if ((epos >= 0) && (al_wrap((dot + 1)) == epos)) {
        concat((&s[0..al_wrap((dot + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "0", (&s[epos..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// Render an f64 literal for Erlang, mapping NaN and +/-Inf to atoms (`al_nan`, `al_inf`, `al_neg_inf`) since BEAM rejects non-finite floats.
pub fn xar_erl_f64_lit(x: Val) -> Val {
    let t0 = x.to_string();
    if (!(x == x)) {
        "al_nan"
    } else if (t0 == "inf") {
        "al_inf"
    } else if (t0 == "-inf") {
        "al_neg_inf"
    } else {
        xar_erl_fix_float_str(t0)
    }
}

/// Dispatch numeric literals to Erlang's float normalizer or exact arbitrary-precision integer printing.
pub fn xar_erl_num_lit(x: Val) -> Val {
    if f64p(x) {
        xar_erl_f64_lit(x)
    } else {
        x.to_string()
    }
}

/// Render a compacted single-line `% Alien: (...)` source annotation comment for `--annotate` mode.
pub fn xar_erl_annotate_line(form: Val) -> Val {
    if al_truthy(&(xar_t11_synth_def_p(form))) {
        ""
    } else {
        let raw = format_sexp(xar_t11_src_view(form));
        let cmp = xar_compact_str_loop(raw, 0, raw.len(), 0, None, None);
        concat("% Alien: ", cmp, "\n")
    }
}

/// Verify whether a file contains exactly one top-level `(module ...)` form and no sibling top-level forms.
pub fn xar_erl_detect_single_mod_loop(forms: Val, found: Val) -> Val {
    if forms.is_none() {
        found
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            al_eq(head(f), sym("module")) &&
            pairp(tail(f)) &&
            symbolp(head(tail(f))) &&
            found.is_none()) {
            xar_erl_detect_single_mod_loop(tail(forms), string_downcase(head(tail(f)).to_string()))
        } else {
            None
        }
    }
}

/// Return the lowercased name of the sole top-level `(module ...)` form, or nil if the file has multiple/other top-level forms.
pub fn xar_erl_single_mod(forms: Val) -> Val {
    xar_erl_detect_single_mod_loop(forms, None)
}

/// Check whether a module name is the file's sole top-level module so its definitions omit redundant `mod__` prefixes.
pub fn xar_erl_is_single_mod_p(mlow: Val, stbl: Val) -> Val {
    ((!mlow.is_none()) && ((!stbl.is_none()) && (stbl.get("__erl_single_mod") == mlow)))
}

/// Compute a function or record's Erlang atom name, prefixing `mod__` when multiple modules share one Erlang module.
pub fn xar_erl_flat_fn_name(raw: Val, curmod: Val, kw: Val, stbl: Val) -> Val {
    let base = xar_erl_atom_ident(raw, kw);
    if (curmod.is_none() || al_truthy(&(xar_erl_is_single_mod_p(curmod, stbl)))) {
        base
    } else {
        xar_erl_fix_atom_head(concat(xar_erl_mod_atom(curmod, kw), "__", base), kw)
    }
}

/// Compute a function's Erlang arity from its parameter list, skipping the `&rest` marker itself so a
/// variadic tail counts as the single list argument callers pack it into.
pub fn xar_erl_count_params_loop(ps: Val, is_macro: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else if pairp(ps) {
        if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
            xar_erl_count_params_loop(tail(ps), is_macro, acc)
        } else {
            xar_erl_count_params_loop(tail(ps), is_macro, al_wrap((acc + 1)))
        }
    } else if symbolp(ps) {
        al_wrap((acc + 1))
    } else {
        acc
    }
}

/// Return the number of fixed leading parameters of a variadic function or `defmacro`, or -1 when the
/// parameter list is fixed-arity. A dotted tail `(a . xs)` counts as variadic only for `defmacro`, so
/// ordinary dotted-tail functions keep the same shape Python, JS, TS, Rust, and Go give them.
pub fn xar_fn_fixed_arity(ps: Val, allow_dot: Val, acc: Val) -> Val {
    if ps.is_none() {
        -1
    } else if pairp(ps) {
        if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
            if pairp(tail(ps)) {
                acc
            } else {
                -1
            }
        } else {
            xar_fn_fixed_arity(tail(ps), allow_dot, al_wrap((acc + 1)))
        }
    } else if symbolp(ps) {
        if al_truthy(&(allow_dot)) {
            acc
        } else {
            -1
        }
    } else {
        -1
    }
}

/// Bind function or lambda parameters to fresh Erlang variables while collecting `-spec` types,
/// refinement predicates, and `!unique` notes (skipping the `&rest` marker itself).
pub fn xar_erl_bind_params_ex(ps: Val, is_macro: Val, env: Val, stbl: Val, acc_n: Val, acc_t: Val, acc_p: Val, acc_u: Val) -> Val {
    if ps.is_none() {
        (reverse(acc_n), reverse(acc_t), reverse(acc_p), reverse(acc_u), env)
    } else if pairp(ps) {
        if (symbolp(head(ps)) && (string_downcase(head(ps).to_string()) == "&rest")) {
            xar_erl_bind_params_ex(tail(ps), is_macro, env, stbl, acc_n, acc_t, acc_p, acc_u)
        } else {
            let (sym_2, has_ty, ty, has_pred, pred) = xar_split_typed_param(head(ps));
            let (nm, env2) = xar_erl_alloc_var(sym_2, env);
            let tys = (if al_truthy(&(has_ty)) { xar_erl_render_type(ty, env, stbl, None) } else { None });
            let nacc_p = (if al_truthy(&(has_pred)) { cons(pred, acc_p) } else { acc_p });
            let nacc_u = if (al_truthy(&(has_ty)) && al_truthy(&(xar_ty_is_unique_p(ty)))) {
                cons(concat(nm, ": ", ty.to_string()), acc_u)
            } else {
                acc_u
            };
            xar_erl_bind_params_ex(tail(ps), is_macro, env2, stbl, cons(nm, acc_n), cons(tys, acc_t), nacc_p, nacc_u)
        }
    } else if symbolp(ps) {
        let (nm, env2) = xar_erl_alloc_var(ps, env);
        (reverse(cons(nm, acc_n)), reverse(cons(None, acc_t)), reverse(acc_p), reverse(acc_u), env2)
    } else {
        (reverse(acc_n), reverse(acc_t), reverse(acc_p), reverse(acc_u), env)
    }
}

/// Render a list of Alien type expressions into Erlang `-type`/`-spec` syntax strings.
pub fn xar_erl_render_type_list(tys: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if tys.is_none() {
        reverse(acc)
    } else {
        xar_erl_render_type_list(tail(tys), env, stbl, tpset, cons(xar_erl_render_type(head(tys), env, stbl, tpset), acc))
    }
}

/// Resolve a user type reference in Erlang across module-qualified, module-local, and imported scopes,
/// returning `(values rendered-name is-remote)`.
pub fn xar_erl_resolve_type_atom(raw: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let low = string_downcase(raw);
    let cm = xar_erl_env_curmod(env);
    if ((!cm.is_none()) && al_truthy(&(xar_mod_has_type_p(cm, low, stbl)))) {
        (xar_erl_flat_fn_name(raw, cm, kw, stbl), None)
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
            let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let al = xar_erl_env_aliases(env);
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            if al_truthy(&(xar_inline_mod_p(tm, stbl))) {
                (xar_erl_flat_fn_name(mem, tm, kw, stbl), None)
            } else {
                (concat(xar_erl_mod_atom(tm, kw), ":", xar_erl_atom_ident(mem, kw)), true)
            }
        } else if al_truthy(&({
            let uq = xar_erl_env_unqual(env);
            let tm = (if uq.is_none() { None } else { uq.get(low) });
            if (!tm.is_none()) {
                if al_truthy(&(xar_inline_mod_p(tm, stbl))) {
                    xar_mod_has_type_p(tm, low, stbl)
                } else {
                    None
                }
            } else {
                None
            }
        })) {
            (xar_erl_flat_fn_name(raw, xar_erl_env_unqual(env).get(low), kw, stbl), None)
        } else {
            (xar_erl_atom_ident(low, kw), None)
        }
    }
}

/// Convert a type parameter name to a valid Erlang type variable, mapping bare `_` to `_V` so `erlc` never rejects `-type t(_)`.
pub fn xar_erl_tvar_name(tp: Val) -> Val {
    let v = xar_erl_var_base(tp);
    if (v == "_") {
        "_V"
    } else {
        v
    }
}

/// Translate an Alien gradual type expression into idiomatic Erlang Dialyzer type syntax (`integer()`, `list(...)`, `fun(...)`, etc.).
pub fn xar_erl_render_type(ty0: Val, env: Val, stbl: Val, tpset: Val) -> Val {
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
            xar_erl_tvar_name(nm)
        } else if ((nm == "i64") || (nm == "int") || (nm == "fixnum")) {
            "integer()"
        } else if al_truthy(&(xar_str_eq2(nm, "num", "number"))) {
            "number()"
        } else if al_truthy(&(xar_str_eq2(nm, "f64", "float"))) {
            "float()"
        } else if al_truthy(&(xar_str_eq2(nm, "bool", "boolean"))) {
            "boolean()"
        } else if ((nm == "str") || (nm == "string") || (nm == "slice")) {
            "string()"
        } else if al_truthy(&(xar_str_eq2(nm, "sym", "symbol"))) {
            "atom()"
        } else if (nm == "pid") {
            "pid()"
        } else if ((nm == "any") || (nm == "val") || (nm == "t")) {
            "any()"
        } else if ((nm == "f64-vec") || (nm == "f32-vec")) {
            "list(float())"
        } else if ((nm == "i64-vec") || (nm == "i32-vec") || (nm == "u8-vec")) {
            "list(integer())"
        } else if ((nm == "list") || (nm == "vec") || (nm == "vector") || (nm == "pvec")) {
            "list()"
        } else if (nm == "map") {
            "map()"
        } else if (nm == "pair") {
            "{any(), any()}"
        } else if (nm == "tuple") {
            "tuple()"
        } else if (nm == "future") {
            "any()"
        } else {
            let (tatom, _rem) = xar_erl_resolve_type_atom(raw_sym, env, stbl);
            concat(tatom, "()")
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = xar_strip_eff_type_args(tail(ty), hn, stbl, xar_env_to_mod_ctx(env));
        let raw_hd = if al_truthy(&(isb)) {
            (&head(ty).to_string()[1..head(ty).to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            head(ty).to_string()
        };
        if (hn == "?") {
            let el = (if pairp(args) { xar_erl_render_type(head(args), env, stbl, eff_tp) } else { "any()" });
            concat(el, " | nil")
        } else if (hn == "tuple") {
            let ts = xar_erl_render_type_list(args, env, stbl, eff_tp, None);
            concat("{", string_join(ts, ", "), "}")
        } else if (hn == "future") {
            "any()"
        } else if ((hn == "list") || (hn == "vec") || (hn == "pvec")) {
            let el = (if pairp(args) { xar_erl_render_type(head(args), env, stbl, eff_tp) } else { "any()" });
            concat("list(", el, ")")
        } else if al_truthy(&(xar_prim_vec_head_p(hn))) {
            if (xar_prim_vec_len(args) < 0) {
                xar_erl_render_type(head(ty), env, stbl, eff_tp)
            } else {
                concat("list(", xar_erl_prim_vec_elem(hn), ")")
            }
        } else if (hn == "map") {
            let kt = (if pairp(args) { xar_erl_render_type(head(args), env, stbl, eff_tp) } else { "any()" });
            let vt = if (pairp(args) && pairp(tail(args))) {
                xar_erl_render_type(head(tail(args)), env, stbl, eff_tp)
            } else {
                "any()"
            };
            concat("#{", kt, " => ", vt, "}")
        } else if (hn == "pair") {
            let at = (if pairp(args) { xar_erl_render_type(head(args), env, stbl, eff_tp) } else { "any()" });
            let bt = if (pairp(args) && pairp(tail(args))) {
                xar_erl_render_type(head(tail(args)), env, stbl, eff_tp)
            } else {
                "any()"
            };
            concat("{", at, ", ", bt, "}")
        } else if (hn == "values") {
            let ts = xar_erl_render_type_list(args, env, stbl, eff_tp, None);
            if ts.is_none() {
                "{}"
            } else if tail(ts).is_none() {
                head(ts)
            } else {
                concat("{", string_join(ts, ", "), "}")
            }
        } else if al_truthy(&(xar_str_eq2(hn, "fn", "function"))) {
            let ps = if (pairp(args) && al_truthy(&(xar_proper_list_p(head(args))))) {
                xar_erl_render_type_list(head(args), env, stbl, eff_tp, None)
            } else {
                None
            };
            let rt = if (pairp(args) && pairp(tail(args))) {
                xar_erl_render_type(head(tail(args)), env, stbl, eff_tp)
            } else {
                "any()"
            };
            concat("fun((", string_join(ps, ", "), ") -> ", rt, ")")
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_erl_render_type(head(args), env, stbl, eff_tp)
            } else {
                "any()"
            }
        } else if (hn == "or") {
            let ts = xar_dedup_strs(xar_erl_render_type_list(xar_flatten_or_args(args), env, stbl, eff_tp, None));
            if ts.is_none() {
                "any()"
            } else {
                string_join(ts, " | ")
            }
        } else if (hn == "pid") {
            "pid()"
        } else {
            let (tatom, _rem) = xar_erl_resolve_type_atom(raw_hd, env, stbl);
            let ts = xar_erl_render_type_list(args, env, stbl, eff_tp, None);
            concat(tatom, "(", string_join(ts, ", "), ")")
        }
    } else {
        "any()"
    }
}

/// Prescan all top-level and module declarations to build function arity tables, `defvar` thunk tables, and the deduplicated `-export([...])` list.
pub fn xar_erl_collect_funs_loop(forms: Val, curmod: Val, mod_ctx: Val, kw: Val, stbl: Val, funs: Val, vars: Val, exps: Val, exp_seen: Val) -> Val {
    if forms.is_none() {
        (funs, vars, reverse(exps))
    } else {
        let f = head(forms);
        let rem = tail(forms);
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_collect_funs_loop(rem, curmod, mod_ctx, kw, stbl, funs, vars, exps, exp_seen)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if (hn == "import") {
                xar_erl_collect_funs_loop(rem, curmod, xar_mod_ctx_apply_import(mod_ctx, f, stbl), kw, stbl, funs, vars, exps, exp_seen)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let (f1, v1, e1) = xar_erl_collect_funs_loop(tail(tail(f)), mlow, xar_mod_ctx_empty(mlow), kw, stbl, funs, vars, None, exp_seen);
                let exps2 = xar_rev_append(e1, exps);
                let seen2 = xar_erl_add_seen_list(e1, exp_seen);
                xar_erl_collect_funs_loop(rem, curmod, mod_ctx, kw, stbl, f1, v1, exps2, seen2)
            } else if al_truthy(&(xar_impl_form_p(f))) {
                let (traw, _ty) = xar_impl_hdr(f);
                let tkey = xar_resolve_trait_key_ctx(traw, mod_ctx, stbl);
                let tmod = xar_key_mod(tkey);
                let (mems, fwds) = xar_impl_expansion_parts_in(f, tkey, curmod, stbl);
                let (f1, v1, e1) = xar_erl_collect_funs_loop(mems, curmod, mod_ctx, kw, stbl, funs, vars, None, exp_seen);
                let exps1 = xar_rev_append(e1, exps);
                let seen1 = xar_erl_add_seen_list(e1, exp_seen);
                if fwds.is_none() {
                    xar_erl_collect_funs_loop(rem, curmod, mod_ctx, kw, stbl, f1, v1, exps1, seen1)
                } else {
                    let (f2, v2, e2) = xar_erl_collect_funs_loop(fwds, tmod, xar_mod_ctx_empty(tmod), kw, stbl, f1, v1, None, seen1);
                    xar_erl_collect_funs_loop(rem, curmod, mod_ctx, kw, stbl, f2, v2, xar_rev_append(e2, exps1), xar_erl_add_seen_list(e2, seen1))
                }
            } else if ((flen >= 3) &&
                ((((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                        al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                    ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let (_fsym, raw, _tps) = xar_split_fn_hdr(head(tail(f)));
                let low = string_downcase(raw);
                let is_mac = (hn == "defmacro");
                let plist = head(tail(tail(f)));
                let arity = xar_erl_count_params_loop(plist, is_mac, 0);
                let fix_k = xar_fn_fixed_arity(plist, is_mac, 0);
                let ename = xar_erl_flat_fn_name(raw, curmod, kw, stbl);
                let key = (if curmod.is_none() { low } else { concat(curmod, "/", low) });
                let ea_key = concat(ename, "/", arity.to_string());
                let funs0 = map_put(map_put(funs, key, cons(ename, arity)), concat("__def_", ea_key), true);
                let funs1 = (if (fix_k >= 0) { map_put(funs0, concat("__var_macro_", key), fix_k) } else { funs0 });
                let is_pub = xar_str_eq2(hn, "def", "defun");
                let add_exp = (if al_truthy(&(is_pub)) { (!exp_seen.contains_key(ea_key)) } else { None });
                xar_erl_collect_funs_loop(rem, curmod, mod_ctx, kw, stbl, funs1, vars, (if al_truthy(&(add_exp)) { cons(ea_key, exps) } else { exps }), (if al_truthy(&(add_exp)) { map_put(exp_seen, ea_key, true) } else { exp_seen }))
            } else if ((hn == "defvar") && (flen >= 2) && symbolp(head(tail(f)))) {
                let raw = head(tail(f)).to_string();
                let low = string_downcase(raw);
                let ename = xar_erl_flat_fn_name(raw, curmod, kw, stbl);
                let key = (if curmod.is_none() { low } else { concat(curmod, "/", low) });
                let ea_key = concat(ename, "/0");
                let funs1 = map_put(funs, concat("__def_", ea_key), true);
                let vars1 = map_put(vars, key, ename);
                xar_erl_collect_funs_loop(rem, curmod, mod_ctx, kw, stbl, funs1, vars1, exps, exp_seen)
            } else {
                xar_erl_collect_funs_loop(rem, curmod, mod_ctx, kw, stbl, funs, vars, exps, exp_seen)
            }
        }
    }
}

/// Insert a list of exported `name/arity` keys into the export deduplication map.
pub fn xar_erl_add_seen_list(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xar_erl_add_seen_list(tail(xs), map_put(m, head(xs), true))
    }
}

/// Resolve a symbol call target to an Erlang local function, flattened inline-module function, or remote `mod:fn` call.
pub fn xar_erl_resolve_call_target(raw: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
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
        )))) {
        let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let mem = (&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let al = xar_erl_env_aliases(env);
        let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
        if al_truthy(&(xar_inline_mod_p(tm, stbl))) {
            xar_erl_flat_fn_name(mem, tm, kw, stbl)
        } else {
            concat(xar_erl_mod_atom(tm, kw), ":", xar_erl_atom_ident(mem, kw))
        }
    } else {
        let low = string_downcase(raw);
        let cm = xar_erl_env_curmod(env);
        if ((!cm.is_none()) &&
            (al_truthy(&(xar_mod_has_def_p(cm, low, stbl))) ||
                xar_erl_env_funs(env).contains_key(concat(cm, "/", low)))) {
            xar_erl_flat_fn_name(raw, cm, kw, stbl)
        } else if al_truthy(&({
            let uq = xar_erl_env_unqual(env);
            if (!uq.is_none()) {
                (if (!uq.get(low).is_none()) { xar_inline_mod_p(uq.get(low), stbl) } else { None })
            } else {
                None
            }
        })) {
            xar_erl_flat_fn_name(raw, xar_erl_env_unqual(env).get(low), kw, stbl)
        } else {
            xar_erl_atom_ident(raw, kw)
        }
    }
}

/// Look up a function's prescanned `(erlang-name . arity)` pair so bare function-value references emit `fun name/arity`.
pub fn xar_erl_lookup_fun_entry(raw: Val, env: Val, stbl: Val) -> Val {
    let funs = xar_erl_env_funs(env);
    let kw = xar_erl_env_kw(env);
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
        )))) {
        let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let meml = string_downcase((&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let al = xar_erl_env_aliases(env);
        let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
        funs.get(concat(tm, "/", meml))
    } else {
        let low = string_downcase(raw);
        let cm = xar_erl_env_curmod(env);
        let hit_cm = (if cm.is_none() { None } else { funs.get(concat(cm, "/", low)) });
        if (!hit_cm.is_none()) {
            hit_cm
        } else {
            let uq = xar_erl_env_unqual(env);
            let tm = (if uq.is_none() { None } else { uq.get(low) });
            let hit_uq = (if tm.is_none() { None } else { funs.get(concat(tm, "/", low)) });
            if (!hit_uq.is_none()) {
                hit_uq
            } else {
                funs.get(low)
            }
        }
    }
}

/// Look up the fixed leading parameter count of a variadic function or `defmacro` (`&rest` or dotted
/// tail) in scope, returning nil for fixed-arity callees.
pub fn xar_erl_lookup_var_macro(raw: Val, env: Val, stbl: Val) -> Val {
    let funs = xar_erl_env_funs(env);
    let kw = xar_erl_env_kw(env);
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
        )))) {
        let pfx = string_downcase((&raw[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let meml = string_downcase((&raw[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let al = xar_erl_env_aliases(env);
        let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
        funs.get(concat("__var_macro_", tm, "/", meml))
    } else {
        let low = string_downcase(raw);
        let cm = xar_erl_env_curmod(env);
        let hit_cm = (if cm.is_none() { None } else { funs.get(concat("__var_macro_", cm, "/", low)) });
        if (!hit_cm.is_none()) {
            hit_cm
        } else {
            let uq = xar_erl_env_unqual(env);
            let tm = (if uq.is_none() { None } else { uq.get(low) });
            let hit_uq = (if tm.is_none() { None } else { funs.get(concat("__var_macro_", tm, "/", low)) });
            if (!hit_uq.is_none()) {
                hit_uq
            } else {
                funs.get(concat("__var_macro_", low))
            }
        }
    }
}

/// Split rendered call arguments into `k` fixed leading arguments (padding with `nil` if short) plus
/// one Erlang list packing all remaining variadic arguments for a `&rest` macro call.
pub fn xar_erl_pack_var_args(avals: Val, k: Val, acc: Val) -> Val {
    if (k <= 0) {
        reverse(cons(concat("[", string_join(avals, ", "), "]"), acc))
    } else if avals.is_none() {
        xar_erl_pack_var_args(None, al_wrap((k - 1)), cons("nil", acc))
    } else {
        xar_erl_pack_var_args(tail(avals), al_wrap((k - 1)), cons(head(avals), acc))
    }
}

/// Pack an Erlang call's trailing arguments into one list after `k` fixed leading arguments, leaving
/// a fixed-arity callee and an under-applied call untouched.
pub fn xar_erl_pack_rest_args(avals: Val, k: Val) -> Val {
    if ((k < 0) || (xar_proper_list_len(avals) < k)) {
        avals
    } else {
        xar_erl_pack_var_args(avals, k, None)
    }
}

/// Look up a `defvar` binding in scope so value references emit a zero-arity thunk call `var()`.
pub fn xar_erl_lookup_var_def(raw: Val, env: Val) -> Val {
    let vars = xar_erl_env_vars(env);
    let low = string_downcase(raw);
    let cm = xar_erl_env_curmod(env);
    let hit_cm = (if cm.is_none() { None } else { vars.get(concat(cm, "/", low)) });
    if (!hit_cm.is_none()) {
        hit_cm
    } else {
        vars.get(low)
    }
}

/// Resolve ADT variant tag atom (clean idiomatic lowercase atom: None -> none, WorkResult -> work_result)
pub fn xar_erl_adt_tag(vmem: Val, kw: Val) -> Val {
    xar_erl_atom_ident(vmem, kw)
}

/// Resolve struct record name atom, keeping a top-level name whose own text contains a slash
/// (`|S/a|` -> `s_div_a`) intact instead of reading it as a `module/member` record.
pub fn xar_erl_struct_rec_name(raw: Val, env: Val, stbl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let key = xar_stbl_resolve_key(raw, env, stbl);
    if key.is_none() {
        xar_erl_atom_ident(raw, kw)
    } else {
        let sl = xar_last_slash_loop(key, 0, key.len(), -1);
        if ((sl > 0) &&
            (al_wrap((sl + 1)) < key.len()) &&
            al_truthy(&(xar_mod_has_type_p(
                (&key[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&key[al_wrap((sl + 1))..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                stbl
            )))) {
            let tm = (&key[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let mem = (&key[al_wrap((sl + 1))..key.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            xar_erl_flat_fn_name(mem, tm, kw, stbl)
        } else {
            xar_erl_atom_ident((if (string_downcase(raw) == key) { raw } else { key }), kw)
        }
    }
}

/// Render a quoted list as an Erlang `[...]` list literal, using `[... | Tail]` syntax on improper/dotted tails.
pub fn xar_erl_quote_list(xs: Val, kw: Val, acc: Val) -> Val {
    if xs.is_none() {
        xar_fmt_delim("[", "]", reverse(acc), "    ", None, 100)
    } else if (pairp(xs) && (!(symbolp(head(xs)) && al_eq(head(xs), sym("__xa_vec_lit"))))) {
        xar_erl_quote_list(tail(xs), kw, cons(xar_erl_render_quote(head(xs), kw), acc))
    } else {
        let tail_s = xar_erl_render_quote(xs, kw);
        concat("[", string_join(reverse(acc), ", "), " | ", tail_s, "]")
    }
}

/// Render quoted Alien data into Erlang literals (`nil`, `true`, atoms, strings, `{al_vec, [...]}` tuples, or lists).
pub fn xar_erl_render_quote(q: Val, kw: Val) -> Val {
    if q.is_none() {
        "nil"
    } else if al_eq(q, true) {
        "true"
    } else if numberp(q) {
        q.to_string()
    } else if f64p(q) {
        xar_erl_f64_lit(q)
    } else if stringp(q) {
        xar_erl_escape_str(q)
    } else if symbolp(q) {
        xar_erl_atom_lit(q.to_string(), kw)
    } else if vecp(q) {
        concat("{al_vec, ", xar_erl_quote_list(xar_vec_to_list(q), kw, None), "}")
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            concat("{al_vec, ", xar_erl_quote_list(tail(q), kw, None), "}")
        } else {
            xar_erl_quote_list(q, kw, None)
        }
    } else {
        xar_erl_escape_str(format_sexp(q))
    }
}

/// Quasiquote renderer: tracks nesting depth so (unquote x) and (unquote-splicing xs) evaluate only at depth 1.
pub fn xar_erl_qq_list_has_splice_p(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if (pairp(head(xs)) && symbolp(head(head(xs))) && al_eq(head(head(xs)), sym("unquote-splicing"))) {
        true
    } else {
        xar_erl_qq_list_has_splice_p(tail(xs))
    }
}

/// Render a splice-free quasiquoted list as an Erlang `[...]` (or `[... | Tail]`) list expression while
/// threading quasiquote nesting depth.
pub fn xar_erl_qq_plain_list(xs: Val, env: Val, stbl: Val, depth: Val, acc: Val) -> Val {
    if xs.is_none() {
        (concat("[", string_join(reverse(acc), ", "), "]"), xar_erl_env_used(env))
    } else if pairp(xs) {
        let (s, u1) = xar_erl_render_qq_depth(head(xs), env, stbl, depth);
        xar_erl_qq_plain_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, depth, cons(s, acc))
    } else {
        let (ts, u1) = xar_erl_render_qq_depth(xs, env, stbl, depth);
        (concat("[", string_join(reverse(acc), ", "), " | ", ts, "]"), u1)
    }
}

/// Render a depth-1 quasiquoted list containing `unquote-splicing` by concatenating singleton lists and
/// spliced subexpressions with `++`.
pub fn xar_erl_qq_splice_parts(xs: Val, env: Val, stbl: Val, depth: Val, acc: Val) -> Val {
    if xs.is_none() {
        (concat("(", string_join(reverse(acc), " ++ "), ")"), xar_erl_env_used(env))
    } else if pairp(xs) {
        let it = head(xs);
        if ((depth == 1) &&
            pairp(it) &&
            symbolp(head(it)) &&
            al_eq(head(it), sym("unquote-splicing")) &&
            pairp(tail(it))) {
            let (s, u1) = xar_erl_expr(head(tail(it)), env, stbl, None, 0);
            xar_erl_qq_splice_parts(tail(xs), xar_erl_env_with_used(env, u1), stbl, depth, cons(s, acc))
        } else {
            let (s, u1) = xar_erl_render_qq_depth(it, env, stbl, depth);
            xar_erl_qq_splice_parts(tail(xs), xar_erl_env_with_used(env, u1), stbl, depth, cons(concat("[", s, "]"), acc))
        }
    } else {
        let (ts, u1) = xar_erl_render_qq_depth(xs, env, stbl, depth);
        (concat("(", string_join(reverse(cons(ts, acc)), " ++ "), ")"), u1)
    }
}

/// Render a quasiquoted template into Erlang expressions while tracking nesting depth so nested
/// quasiquotes emit `[quasiquote, ...]` / `[unquote, ...]` data rather than undefined calls.
pub fn xar_erl_render_qq_depth(q: Val, env: Val, stbl: Val, depth: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let u = xar_erl_env_used(env);
    if q.is_none() {
        ("nil", u)
    } else if al_eq(q, true) {
        ("true", u)
    } else if numberp(q) {
        (q.to_string(), u)
    } else if f64p(q) {
        (xar_erl_f64_lit(q), u)
    } else if stringp(q) {
        (xar_erl_escape_str(q), u)
    } else if symbolp(q) {
        (xar_erl_atom_lit(q.to_string(), kw), u)
    } else if vecp(q) {
        let (ls, u1) = xar_erl_qq_plain_list(xar_vec_to_list(q), env, stbl, depth, None);
        (concat("al_vec(", ls, ")"), u1)
    } else if pairp(q) {
        if (symbolp(head(q)) && al_eq(head(q), sym("unquote")) && pairp(tail(q))) {
            if (depth == 1) {
                xar_erl_expr(head(tail(q)), env, stbl, None, 0)
            } else {
                let (inner, u1) = xar_erl_render_qq_depth(head(tail(q)), env, stbl, al_wrap((depth - 1)));
                (concat("[unquote, ", inner, "]"), u1)
            }
        } else if (symbolp(head(q)) && al_eq(head(q), sym("unquote-splicing")) && pairp(tail(q))) {
            if (depth == 1) {
                xar_erl_expr(head(tail(q)), env, stbl, None, 0)
            } else {
                let (inner, u1) = xar_erl_render_qq_depth(head(tail(q)), env, stbl, al_wrap((depth - 1)));
                (concat("['unquote-splicing', ", inner, "]"), u1)
            }
        } else if (symbolp(head(q)) && al_eq(head(q), sym("quasiquote")) && pairp(tail(q))) {
            let (inner, u1) = xar_erl_render_qq_depth(head(tail(q)), env, stbl, al_wrap((depth + 1)));
            (concat("[quasiquote, ", inner, "]"), u1)
        } else if (symbolp(head(q)) && al_eq(head(q), sym("__xa_vec_lit"))) {
            let (ls, u1) = xar_erl_qq_plain_list(tail(q), env, stbl, depth, None);
            (concat("al_vec(", ls, ")"), u1)
        } else if ((depth == 1) && al_truthy(&(xar_erl_qq_list_has_splice_p(q)))) {
            xar_erl_qq_splice_parts(q, env, stbl, depth, None)
        } else {
            xar_erl_qq_plain_list(q, env, stbl, depth, None)
        }
    } else {
        (xar_erl_escape_str(format_sexp(q)), u)
    }
}

/// Render a top-level quasiquoted template (starting at nesting depth 1) into Erlang expressions.
pub fn xar_erl_render_qq(q: Val, env: Val, stbl: Val) -> Val {
    xar_erl_render_qq_depth(q, env, stbl, 1)
}

/// Zero-allocation check whether an Alien head name is guaranteed to evaluate to an Erlang boolean.
// local
fn xar_erl_bool_head_p(hn: String) -> bool {
    if (hn.len() == 0) {
        None
    } else {
        match al_at(hn, 0) {
            60 => {
                ((hn == "<") || (hn == "<="))
            }
            62 => {
                ((hn == ">") || (hn == ">="))
            }
            61 => {
                (hn == "=")
            }
            102 => {
                (
                    (hn == "fx<") ||
                    (
                        (hn == "fx<=") ||
                        (
                            (hn == "fx>") ||
                            (
                                (hn == "fx>=") ||
                                (
                                    (hn == "fx=") ||
                                    (
                                        (hn == "f64<") ||
                                        (
                                            (hn == "f64>") ||
                                            (
                                                (hn == "f64<=") ||
                                                (
                                                    (hn == "f64>=") ||
                                                    (
                                                        (hn == "f64=") ||
                                                        ((hn == "f64p") || ((hn == "futurep") || ((hn == "f64-vecp") || (hn == "f32-vecp"))))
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
            101 => {
                ((hn == "eq") || (hn == "equal"))
            }
            110 => {
                ((hn == "null") || ((hn == "not") || (hn == "numberp")))
            }
            112 => {
                ((hn == "pairp") || (hn == "pidp"))
            }
            115 => {
                ((hn == "symbolp") || (hn == "stringp"))
            }
            118 => {
                (hn == "vecp")
            }
            109 => {
                ((hn == "mapp") || (hn == "map-has"))
            }
            104 => {
                (hn == "has")
            }
            105 => {
                ((hn == "i64-vecp") || (hn == "i32-vecp"))
            }
            117 => {
                (hn == "u8-vecp")
            }
            _ => {
                None
            }
        }
    }
}

/// Determine whether an expression statically produces an Erlang boolean so `al_truthy(...)` wrapping can be omitted.
pub fn xar_erl_static_bool_p(expr: Val, env: Val) -> Val {
    if al_eq(expr, true) {
        xar_erl_env_rmap(env).get("t").is_none()
    } else if (!pairp(expr)) {
        None
    } else if (!symbolp(head(expr))) {
        None
    } else {
        let hn = head(expr).to_string();
        if (!xar_erl_env_rmap(env).get(hn).is_none()) {
            None
        } else if al_truthy(&(xar_str_eq2(hn, "and", "or"))) {
            if al_truthy(&(xar_proper_list_p(tail(expr)))) {
                xar_erl_all_static_bool_p(tail(expr), env)
            } else {
                None
            }
        } else {
            xar_erl_bool_head_p(hn)
        }
    }
}

/// Check that every operand in an `and`/`or` argument list is statically boolean so Erlang `andalso`/`orelse` suffices.
pub fn xar_erl_all_static_bool_p(xs: Val, env: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xar_erl_static_bool_p(head(xs), env))) {
        xar_erl_all_static_bool_p(tail(xs), env)
    } else {
        None
    }
}

/// Zero-allocation check whether an Alien operator lowers to a legal Erlang `when` guard expression in value position.
// local
fn xar_erl_guard_op_p(hn: String) -> bool {
    if (hn.len() == 0) {
        None
    } else {
        match al_at(hn, 0) {
            60 => {
                ((hn == "<") || (hn == "<="))
            }
            62 => {
                ((hn == ">") || (hn == ">="))
            }
            61 => {
                (hn == "=")
            }
            43 => {
                (hn == "+")
            }
            45 => {
                (hn == "-")
            }
            42 => {
                (hn == "*")
            }
            101 => {
                ((hn == "eq") || (hn == "equal"))
            }
            102 => {
                (
                    (hn == "fx<") ||
                    (
                        (hn == "fx<=") ||
                        (
                            (hn == "fx>") ||
                            (
                                (hn == "fx>=") ||
                                (
                                    (hn == "fx=") ||
                                    (
                                        (hn == "f64<") ||
                                        (
                                            (hn == "f64>") ||
                                            (
                                                (hn == "f64<=") ||
                                                ((hn == "f64>=") || ((hn == "f64=") || ((hn == "f64+") || ((hn == "f64-") || (hn == "f64*")))))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            }
            _ => {
                None
            }
        }
    }
}

/// Zero-allocation check whether a unary predicate head maps directly to a 1-arg Erlang guard BIF.
// local
fn xar_erl_guard_unary_pred_p(hn: String) -> bool {
    (
        (hn == "numberp") ||
        (
            (hn == "f64p") ||
            ((hn == "symbolp") || ((hn == "mapp") || ((hn == "pidp") || (hn == "stringp"))))
        )
    )
}

/// Recursively verify that every argument to a candidate Erlang guard operation is itself guard-safe
/// under the requested boolean-vs-value guard context.
pub fn xar_erl_guard_args_safe_in_p(xs: Val, env: Val, bool_ctx: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if al_truthy(&(xar_erl_guard_safe_in_p(head(xs), env, bool_ctx))) {
            xar_erl_guard_args_safe_in_p(tail(xs), env, bool_ctx)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether an expression is safe in an Erlang `when` guard under `bool-ctx` (`t` for top-level
/// boolean guard position where `not`/`and`/`or` lower directly; `nil` for value position).
pub fn xar_erl_guard_safe_in_p(expr: Val, env: Val, bool_ctx: Val) -> Val {
    if (expr.is_none() || al_eq(expr, true) || numberp(expr) || f64p(expr) || stringp(expr)) {
        true
    } else if symbolp(expr) {
        (!xar_erl_env_rmap(env).get(expr.to_string()).is_none())
    } else if (pairp(expr) && symbolp(head(expr))) {
        let hn = head(expr).to_string();
        let args = tail(expr);
        if (hn == "quote") {
            true
        } else if (!xar_erl_env_rmap(env).get(hn).is_none()) {
            None
        } else if (hn == "not") {
            if al_truthy(&(bool_ctx)) {
                if (xar_proper_list_len(args) == 1) {
                    xar_erl_guard_safe_in_p(head(args), env, true)
                } else {
                    None
                }
            } else {
                None
            }
        } else if al_truthy(&(xar_str_eq2(hn, "and", "or"))) {
            if al_truthy(&(bool_ctx)) {
                if al_truthy(&(xar_proper_list_p(args))) {
                    xar_erl_guard_args_safe_in_p(args, env, true)
                } else {
                    None
                }
            } else {
                None
            }
        } else if ((hn == "null") || (hn == "pairp") || (hn == "vecp")) {
            if (xar_proper_list_len(args) == 1) {
                if al_truthy(&(xar_atom_expr_p(head(args)))) {
                    xar_erl_guard_safe_in_p(head(args), env, None)
                } else {
                    None
                }
            } else {
                None
            }
        } else if al_truthy(&(xar_erl_guard_unary_pred_p(hn))) {
            if (xar_proper_list_len(args) == 1) {
                xar_erl_guard_safe_in_p(head(args), env, None)
            } else {
                None
            }
        } else if (al_truthy(&(xar_erl_guard_op_p(hn))) && al_truthy(&(xar_proper_list_p(args)))) {
            xar_erl_guard_args_safe_in_p(args, env, None)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether a `:when` guard expression can be emitted directly in an Erlang `when` clause without
/// violating BEAM guard restrictions.
pub fn xar_erl_guard_safe_p(expr: Val, env: Val) -> Val {
    xar_erl_guard_safe_in_p(expr, env, true)
}

/// Render a boolean condition expression (always evaluates to true/false)
pub fn xar_erl_cond_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let (s, u1) = xar_erl_cond(head(xs), env, stbl);
        xar_erl_cond_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    }
}

/// Render an expression in Erlang boolean context using `not`/`andalso`/`orelse` and wrapping non-booleans in `al_truthy(...)`.
pub fn xar_erl_cond(expr: Val, env: Val, stbl: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_erl_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if ((!al_truthy(&(local))) && (hn == "not") && (n == 1)) {
        let (s, u1) = xar_erl_cond(head(args), env, stbl);
        (concat("(not ", s, ")"), u1)
    } else if ((!al_truthy(&(local))) && al_truthy(&(xar_str_eq2(hn, "and", "or"))) && (n >= 2)) {
        let (parts, u1) = xar_erl_cond_list(args, env, stbl, None);
        let op = (if (hn == "and") { "andalso" } else { "orelse" });
        (xar_fmt_bin_chain(parts, op, "    ", 96), u1)
    } else {
        let (s, u1) = xar_erl_expr(expr, env, stbl, None, 0);
        if al_truthy(&(xar_erl_static_bool_p(expr, env))) {
            (s, u1)
        } else {
            (concat("al_truthy(", s, ")"), u1)
        }
    }
}

/// Render each operand of an `and`/`or` guard list in BEAM-legal Erlang `when` guard context.
pub fn xar_erl_guard_expr_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let (s, u1) = xar_erl_guard_expr(head(xs), env, stbl);
        xar_erl_guard_expr_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    }
}

/// Render a guard-safe expression in Erlang `when` context without ever calling local `al_truthy(...)`,
/// using inline `((X =/= nil) andalso (X =/= false))` for non-statically-boolean subexpressions.
pub fn xar_erl_guard_expr(expr: Val, env: Val, stbl: Val) -> Val {
    let hn = (if (pairp(expr) && symbolp(head(expr))) { head(expr).to_string() } else { "" });
    let local = (!xar_erl_env_rmap(env).get(hn).is_none());
    let args = (if pairp(expr) { tail(expr) } else { None });
    let n = xar_proper_list_len(args);
    if ((!al_truthy(&(local))) && (hn == "not") && (n == 1)) {
        let (s, u1) = xar_erl_guard_expr(head(args), env, stbl);
        (concat("(not ", s, ")"), u1)
    } else if ((!al_truthy(&(local))) && (hn == "and") && (n == 0)) {
        ("true", xar_erl_env_used(env))
    } else if ((!al_truthy(&(local))) && (hn == "or") && (n == 0)) {
        ("false", xar_erl_env_used(env))
    } else if ((!al_truthy(&(local))) && al_truthy(&(xar_str_eq2(hn, "and", "or"))) && (n == 1)) {
        xar_erl_guard_expr(head(args), env, stbl)
    } else if ((!al_truthy(&(local))) && al_truthy(&(xar_str_eq2(hn, "and", "or"))) && (n >= 2)) {
        let (parts, u1) = xar_erl_guard_expr_list(args, env, stbl, None);
        let op = (if (hn == "and") { " andalso " } else { " orelse " });
        (concat("(", string_join(parts, op), ")"), u1)
    } else {
        let (s, u1) = xar_erl_expr(expr, env, stbl, None, 0);
        if al_truthy(&(xar_erl_static_bool_p(expr, env))) {
            (s, u1)
        } else {
            (concat("((", s, " =/= nil) andalso (", s, " =/= false))"), u1)
        }
    }
}

/// Compute the Cartesian expansion of a pattern argument list so nested `(or ...)` patterns flatten into separate Erlang clauses.
pub fn xar_erl_pat_expand_list(pats: Val, acc: Val) -> Val {
    if pats.is_none() {
        vec![reverse(acc)]
    } else {
        let alts = xar_erl_expand_or_pat(head(pats));
        xar_erl_pat_expand_list_alts(alts, tail(pats), acc, None)
    }
}

/// Helper folding each alternative of a head sub-pattern across the expanded tails of the remaining pattern arguments.
pub fn xar_erl_pat_expand_list_alts(alts: Val, rem: Val, acc: Val, out: Val) -> Val {
    if alts.is_none() {
        out
    } else {
        let sub = xar_erl_pat_expand_list(rem, cons(head(alts), acc));
        xar_erl_pat_expand_list_alts(tail(alts), rem, acc, xar_append_fast(out, sub))
    }
}

/// Flatten all branches of an `(or p1 p2 ...)` pattern into a single list of expanded alternative patterns.
pub fn xar_erl_expand_or_list(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xar_erl_expand_or_list(tail(xs), xar_append_fast(acc, xar_erl_expand_or_pat(head(xs))))
    }
}

/// Expand any `(or ...)` sub-patterns inside an Alien pattern into a list of concrete patterns Erlang `case`/`receive` accepts.
pub fn xar_erl_expand_or_pat(pat: Val) -> Val {
    if (!pairp(pat)) {
        vec![pat]
    } else if (symbolp(head(pat)) &&
        (al_eq(head(pat), sym("quote")) || al_eq(head(pat), sym("__xa_vec_lit")))) {
        vec![pat]
    } else if (symbolp(head(pat)) &&
        al_eq(head(pat), sym("or")) &&
        al_truthy(&(xar_proper_list_p(tail(pat))))) {
        if tail(pat).is_none() {
            vec![sym("_")]
        } else {
            xar_erl_expand_or_list(tail(pat), None)
        }
    } else if (symbolp(head(pat)) && al_truthy(&(xar_proper_list_p(tail(pat))))) {
        let arg_lists = xar_erl_pat_expand_list(tail(pat), None);
        xar_erl_prepend_head(head(pat), arg_lists, None)
    } else {
        vec![pat]
    }
}

/// Re-attach a constructor head symbol to each expanded argument tuple produced by `(or ...)` pattern expansion.
pub fn xar_erl_prepend_head(hd: Val, arg_lists: Val, acc: Val) -> Val {
    if arg_lists.is_none() {
        reverse(acc)
    } else {
        xar_erl_prepend_head(hd, tail(arg_lists), cons(cons(hd, head(arg_lists)), acc))
    }
}

/// Render a sequence of sub-patterns into Erlang patterns while threading pattern-local variable bindings for non-linear checks.
pub fn xar_erl_pat_list(pats: Val, env: Val, stbl: Val, is_adt: Val, pvars: Val, acc: Val) -> Val {
    if pats.is_none() {
        (reverse(acc), env, pvars)
    } else {
        let (ps, env1, pv1) = xar_erl_render_pat(head(pats), env, stbl, is_adt, pvars);
        xar_erl_pat_list(tail(pats), env1, stbl, is_adt, pv1, cons(ps, acc))
    }
}

/// Render struct pattern fields as Erlang `#rec{field = Pat}` matches, omitting wildcard `_` slots.
pub fn xar_erl_pat_struct_fields(fields: Val, args: Val, env: Val, stbl: Val, is_adt: Val, pvars: Val, kw: Val, acc: Val) -> Val {
    if (fields.is_none() || args.is_none()) {
        (reverse(acc), env, pvars)
    } else {
        let fname = xar_erl_atom_ident(head(fields).to_string(), kw);
        let apat = head(args);
        if (symbolp(apat) && (apat.to_string() == "_")) {
            xar_erl_pat_struct_fields(tail(fields), tail(args), env, stbl, is_adt, pvars, kw, acc)
        } else {
            let (ps, env1, pv1) = xar_erl_render_pat(apat, env, stbl, is_adt, pvars);
            xar_erl_pat_struct_fields(tail(fields), tail(args), env1, stbl, is_adt, pv1, kw, cons(concat(fname, " = ", ps), acc))
        }
    }
}

/// Render an Alien pattern (literals, variables, cons/list/vec, ADT tagged tuples, or `#record{}`) into native Erlang pattern syntax.
pub fn xar_erl_render_pat(pat: Val, env: Val, stbl: Val, is_adt: Val, pvars: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    if pat.is_none() {
        ("nil", env, pvars)
    } else if al_eq(pat, true) {
        ((if al_truthy(&(is_adt)) { "_" } else { "true" }), env, pvars)
    } else if numberp(pat) {
        (pat.to_string(), env, pvars)
    } else if f64p(pat) {
        (xar_erl_f64_lit(pat), env, pvars)
    } else if stringp(pat) {
        (xar_erl_escape_str(pat), env, pvars)
    } else if symbolp(pat) {
        let nm = pat.to_string();
        if (nm == "_") {
            ("_", env, pvars)
        } else if (nm == "nil") {
            ("nil", env, pvars)
        } else if (nm == "t") {
            ((if al_truthy(&(is_adt)) { "_" } else { "true" }), env, pvars)
        } else if al_truthy(&(xar_adt_zero_field_in_p(pat, env, stbl))) {
            let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(nm, env, stbl);
            (concat("{", xar_erl_adt_tag(vmem, kw), "}"), env, pvars)
        } else if (!pvars.get(nm).is_none()) {
            (pvars.get(nm), env, pvars)
        } else {
            let (vnm, env1) = xar_erl_alloc_var(pat, env);
            (vnm, env1, map_put(pvars, nm, vnm))
        }
    } else if (!pairp(pat)) {
        ("_", env, pvars)
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("quote"))) {
        (xar_erl_render_quote((if pairp(tail(pat)) { head(tail(pat)) } else { None }), kw), env, pvars)
    } else if (symbolp(head(pat)) && al_eq(head(pat), sym("__xa_vec_lit"))) {
        let (els, env1, pv1) = xar_erl_pat_list(tail(pat), env, stbl, is_adt, pvars, None);
        (concat("{al_vec, [", string_join(els, ", "), "]}"), env1, pv1)
    } else if symbolp(head(pat)) {
        let hn = head(pat).to_string();
        let args = tail(pat);
        if ((hn == "cons") && (xar_proper_list_len(args) == 2)) {
            let (hs, env1, pv1) = xar_erl_render_pat(head(args), env, stbl, is_adt, pvars);
            let (ts, env2, pv2) = xar_erl_render_pat(head(tail(args)), env1, stbl, is_adt, pv1);
            (concat("[", hs, " | ", ts, "]"), env2, pv2)
        } else if (hn == "list") {
            let (els, env1, pv1) = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None);
            (concat("[", string_join(els, ", "), "]"), env1, pv1)
        } else if (hn == "vec") {
            let (els, env1, pv1) = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None);
            (concat("{al_vec, [", string_join(els, ", "), "]}"), env1, pv1)
        } else if al_truthy(&(xar_adt_ctor_head_p(hn, env, stbl))) {
            let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(hn, env, stbl);
            let (els, env1, pv1) = xar_erl_pat_list(args, env, stbl, is_adt, pvars, None);
            let tag = xar_erl_adt_tag(vmem, kw);
            if els.is_none() {
                (concat("{", tag, "}"), env1, pv1)
            } else {
                (concat("{", tag, ", ", string_join(els, ", "), "}"), env1, pv1)
            }
        } else if al_truthy(&(xar_stbl_has_in_p(hn, env, stbl))) {
            let rname = xar_erl_struct_rec_name(hn, env, stbl);
            let fields = xar_stbl_get_fields_in(hn, env, stbl);
            let (fls, env1, pv1) = xar_erl_pat_struct_fields(fields, args, env, stbl, is_adt, pvars, kw, None);
            (concat("#", rname, "{", string_join(fls, ", "), "}"), env1, pv1)
        } else {
            ("_", env, pvars)
        }
    } else {
        ("_", env, pvars)
    }
}

/// Render a list of argument expressions into Erlang expression strings while threading the used-variable set.
pub fn xar_erl_expr_list(xs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else if pairp(xs) {
        let (s, u1) = xar_erl_expr(head(xs), env, stbl, None, 0);
        xar_erl_expr_list(tail(xs), xar_erl_env_with_used(env, u1), stbl, cons(s, acc))
    } else {
        let (s, u1) = xar_erl_expr(xs, env, stbl, None, 0);
        (reverse(cons(s, acc)), u1)
    }
}

/// Left-fold rendered operands with an Erlang binary infix operator, parenthesizing each step to preserve Lisp precedence.
pub fn xar_erl_fold_bin(op: Val, vals: Val, acc: Val) -> Val {
    if vals.is_none() {
        acc
    } else {
        xar_erl_fold_bin(op, tail(vals), concat("(", acc, " ", op, " ", head(vals), ")"))
    }
}

/// Expand 2+ comparison operands into pairwise Erlang `andalso`-chained comparisons.
pub fn xar_erl_fold_cmp(op: Val, vals: Val, acc: Val) -> Val {
    if (vals.is_none() || tail(vals).is_none()) {
        if acc.is_none() {
            "true"
        } else if tail(acc).is_none() {
            head(acc)
        } else {
            concat("(", string_join(reverse(acc), " andalso "), ")")
        }
    } else {
        xar_erl_fold_cmp(op, tail(vals), cons(concat("(", head(vals), " ", op, " ", head(tail(vals)), ")"), acc))
    }
}

/// Map Alien arithmetic and bitwise primitives to Erlang infix operators (`+`, `-`, `*`, `/`, `band`, `bor`, `bxor`, `bsl`, `bsr`).
pub fn xar_erl_infix_op(hn: Val) -> Val {
    if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
        "+"
    } else if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
        "-"
    } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
        "*"
    } else if (hn == "f64/") {
        "/"
    } else if (hn == "fxand") {
        "band"
    } else if (hn == "fxor") {
        "bor"
    } else if (hn == "fxxor") {
        "bxor"
    } else if (hn == "fxshl") {
        "bsl"
    } else if (hn == "fxshr") {
        "bsr"
    } else {
        None
    }
}

/// Map Alien ordering and equality primitives to Erlang comparison operators (`<`, `=<`, `>`, `>=`, `==`, `=:=`).
pub fn xar_erl_cmp_op(hn: Val) -> Val {
    if ((hn == "<") || (hn == "fx<") || (hn == "f64<")) {
        "<"
    } else if ((hn == "<=") || (hn == "fx<=") || (hn == "f64<=")) {
        "=<"
    } else if ((hn == ">") || (hn == "fx>") || (hn == "f64>")) {
        ">"
    } else if ((hn == ">=") || (hn == "fx>=") || (hn == "f64>=")) {
        ">="
    } else if ((hn == "=") || (hn == "f64=")) {
        "=="
    } else if ((hn == "fx=") || (hn == "eq") || (hn == "equal")) {
        "=:="
    } else {
        None
    }
}

/// Render sequence of expressions (progn / body). If in-seq is nil and >1 expr, wrap in begin..end.
pub fn xar_erl_render_seq_items(exprs: Val, env: Val, stbl: Val, lvl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let is_last = tail(exprs).is_none();
        let (s, u1) = xar_erl_expr(head(exprs), env, stbl, is_last, lvl);
        xar_erl_render_seq_items(tail(exprs), xar_erl_env_with_used(env, u1), stbl, lvl, cons(s, acc))
    }
}

/// Render a sequence of expressions as comma-separated Erlang statements, wrapping multi-expression bodies in `begin ... end` when needed.
pub fn xar_erl_render_body(exprs: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let pad = xar_indent(lvl);
    if exprs.is_none() {
        ("nil", xar_erl_env_used(env))
    } else if tail(exprs).is_none() {
        xar_erl_expr(head(exprs), env, stbl, in_seq, lvl)
    } else {
        let (items, u1) = xar_erl_render_seq_items(exprs, env, stbl, (if al_truthy(&(in_seq)) { lvl } else { al_wrap((lvl + 1)) }), None);
        let sep = concat(",\n", xar_indent((if al_truthy(&(in_seq)) { lvl } else { al_wrap((lvl + 1)) })));
        if al_truthy(&(in_seq)) {
            (string_join(items, sep), u1)
        } else {
            (concat("begin\n", xar_indent(al_wrap((lvl + 1))), string_join(items, sep), "\n", pad, "end"), u1)
        }
    }
}

/// let / par-let (parallel RHS evaluation in outer-env, fresh LHS vars)
pub fn xar_erl_let_prep(bnds: Val, outer_env: Val, bind_env: Val, stbl: Val, lvl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), bind_env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (rstr, u1) = xar_erl_expr(rhs, xar_erl_env_with_used(outer_env, xar_erl_env_used(bind_env)), stbl, None, lvl);
        let benv1 = xar_erl_env_with_used(bind_env, u1);
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let (nm, benv2) = xar_erl_alloc_var(sym_2, benv1);
        xar_erl_let_prep(tail(bnds), outer_env, benv2, stbl, lvl, cons(concat(nm, " = ", rstr), acc))
    }
}

/// Render `(let ...)` / `(par-let ...)` in Erlang by evaluating RHS forms in the outer scope before binding fresh LHS variables.
pub fn xar_erl_render_let(bnds: Val, body: Val, is_par: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    if (bnds.is_none() || (!al_truthy(&(xar_proper_list_p(bnds))))) {
        xar_erl_render_body(body, env, stbl, in_seq, lvl)
    } else {
        let ilvl = (if al_truthy(&(in_seq)) { lvl } else { al_wrap((lvl + 1)) });
        let (assigns, env2) = xar_erl_let_prep(bnds, env, env, stbl, ilvl, None);
        let (bstr, u2) = xar_erl_render_body(body, env2, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let sep = concat(",\n", pad);
        let cmt = (if al_truthy(&(is_par)) { concat("% par-let\n", pad) } else { "" });
        let seq = concat(cmt, string_join(assigns, sep), sep, bstr);
        if al_truthy(&(in_seq)) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    }
}

/// let* (sequential bindings)
pub fn xar_erl_letstar_loop(bnds: Val, env: Val, stbl: Val, lvl: Val, acc: Val) -> Val {
    if bnds.is_none() {
        (reverse(acc), env)
    } else {
        let b = head(bnds);
        let lhs = (if pairp(b) { head(b) } else { b });
        let rhs = (if (pairp(b) && pairp(tail(b))) { head(tail(b)) } else { None });
        let (rstr, u1) = xar_erl_expr(rhs, env, stbl, None, lvl);
        let env1 = xar_erl_env_with_used(env, u1);
        let (sym_2, _ht, _ty) = xar_split_let_lhs(lhs);
        let (nm, env2) = xar_erl_alloc_var(sym_2, env1);
        xar_erl_letstar_loop(tail(bnds), env2, stbl, lvl, cons(concat(nm, " = ", rstr), acc))
    }
}

/// Render sequential `(let* ...)` bindings in Erlang, wrapping in `begin ... end` when outside a statement sequence.
pub fn xar_erl_render_letstar(bnds: Val, body: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    if (bnds.is_none() || (!al_truthy(&(xar_proper_list_p(bnds))))) {
        xar_erl_render_body(body, env, stbl, in_seq, lvl)
    } else {
        let ilvl = (if al_truthy(&(in_seq)) { lvl } else { al_wrap((lvl + 1)) });
        let (assigns, env2) = xar_erl_letstar_loop(bnds, env, stbl, ilvl, None);
        let (bstr, u2) = xar_erl_render_body(body, env2, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let sep = concat(",\n", pad);
        let seq = concat(string_join(assigns, sep), sep, bstr);
        if al_truthy(&(in_seq)) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    }
}

/// bind / mv-let (multiple values via {values, A, B, ...})
pub fn xar_erl_bind_vars_loop(vars: Val, env: Val, acc: Val) -> Val {
    if vars.is_none() {
        (reverse(acc), env)
    } else {
        let (sym_2, _ht, _ty) = xar_split_let_lhs(head(vars));
        let (nm, env1) = xar_erl_alloc_var(sym_2, env);
        xar_erl_bind_vars_loop(tail(vars), env1, cons(nm, acc))
    }
}

/// Render `(mv-let ...)` / `(bind ...)` in Erlang by pattern-matching single results or `{values, ...}` tuples.
pub fn xar_erl_render_mvlet(vars: Val, prod: Val, body: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let ilvl = (if al_truthy(&(in_seq)) { lvl } else { al_wrap((lvl + 1)) });
    let (pstr, u1) = xar_erl_expr(prod, env, stbl, None, ilvl);
    let env1 = xar_erl_env_with_used(env, u1);
    if (vars.is_none() || (!al_truthy(&(xar_proper_list_p(vars))))) {
        let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let seq = concat("_ = ", pstr, ",\n", pad, bstr);
        if al_truthy(&(in_seq)) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    } else {
        let (vnames, env2) = xar_erl_bind_vars_loop(vars, env1, None);
        let (bstr, u2) = xar_erl_render_body(body, env2, stbl, true, ilvl);
        let pad = xar_indent(ilvl);
        let lhs = if tail(vnames).is_none() {
            head(vnames)
        } else {
            concat("{values, ", string_join(vnames, ", "), "}")
        };
        let seq = concat(lhs, " = ", pstr, ",\n", pad, bstr);
        if al_truthy(&(in_seq)) {
            (seq, u2)
        } else {
            (concat("begin\n", pad, seq, "\n", xar_indent(lvl), "end"), u2)
        }
    }
}

/// if / cond (using case ... of true -> ...; false -> ... end so ANY expression is valid!)
pub fn xar_erl_fmt_branch(cpad: Val, head_2: Val, bstr: Val, blvl: Val) -> Val {
    if al_truthy(&(xar_str_contains_p(bstr, "\n"))) {
        concat(cpad, head_2, " ->\n", xar_indent(blvl), bstr)
    } else {
        concat(cpad, head_2, " -> ", bstr)
    }
}

/// Render `(if ...)` as an Erlang `case <cond> of true -> ...; false -> ... end` so arbitrary expressions work in test position.
pub fn xar_erl_render_if(tst: Val, thn: Val, els: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (cstr, u1) = xar_erl_cond(tst, env, stbl);
    let env1 = xar_erl_env_with_used(env, u1);
    let clvl = al_wrap((lvl + 1));
    let blvl = al_wrap((lvl + 2));
    let pad = xar_indent(lvl);
    let cpad = xar_indent(al_wrap((lvl + 1)));
    let (tstr, u2) = xar_erl_expr(thn, env1, stbl, true, blvl);
    let (estr, u3) = xar_erl_expr(els, xar_erl_env_with_used(env1, u2), stbl, true, blvl);
    (concat("case ", xar_indent_cont(cstr, pad), " of\n", xar_erl_fmt_branch(cpad, "true", tstr, blvl), ";\n", xar_erl_fmt_branch(cpad, "false", estr, blvl), "\n", pad, "end"), u3)
}

/// Render `(cond ...)` clauses as nested Erlang `case` expressions, preserving single-eval test-only clauses and `t`/`else` defaults.
pub fn xar_erl_render_cond_loop(clauses: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    if clauses.is_none() {
        ("nil", xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_cond_loop(rem, env, stbl, lvl)
        } else {
            let test = head(cl);
            let body = tail(cl);
            if ((al_eq(test, true) && xar_erl_env_rmap(env).get("t").is_none()) ||
                (al_eq(test, sym("else")) && xar_erl_env_rmap(env).get("else").is_none()) ||
                (pairp(test) && al_eq(head(test), sym("quote")) && al_eq(head(tail(test)), true))) {
                if body.is_none() {
                    ("true", xar_erl_env_used(env))
                } else {
                    xar_erl_render_body(body, env, stbl, true, lvl)
                }
            } else if body.is_none() {
                let (ts, u1) = xar_erl_expr(test, env, stbl, None, 0);
                let (vnm, env1) = xar_erl_fresh_tmp("AlCond", xar_erl_env_with_used(env, u1));
                let (rest_s, u2) = xar_erl_render_cond_loop(rem, env1, stbl, al_wrap((lvl + 1)));
                let pad = xar_indent(lvl);
                let cpad = xar_indent(al_wrap((lvl + 1)));
                (concat("case ", ts, " of\n", cpad, vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, ";\n", cpad, "_ -> ", rest_s, "\n", pad, "end"), u2)
            } else {
                let (cstr, u1) = xar_erl_cond(test, env, stbl);
                let env1 = xar_erl_env_with_used(env, u1);
                let clvl = al_wrap((lvl + 1));
                let pad = xar_indent(lvl);
                let cpad = xar_indent(al_wrap((lvl + 1)));
                let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, clvl);
                let (rest_s, u3) = xar_erl_render_cond_loop(rem, xar_erl_env_with_used(env1, u2), stbl, clvl);
                (concat("case ", xar_indent_cont(cstr, pad), " of\n", cpad, "true -> ", bstr, ";\n", cpad, "false -> ", rest_s, "\n", pad, "end"), u3)
            }
        }
    }
}

/// Format an Erlang delimited list or argument list (never emitting a trailing comma) aligned to indent LVL.
pub fn xar_erl_fmt_delim(open: String, close: String, items: XarStrlist, lvl: i64, limit: i64) -> String {
    xar_indent_cont(xar_fmt_delim(open, close, items, "    ", None, limit), xar_indent(lvl))
}

/// and / or in value position (preserves Alien deciding-operand semantics)
pub fn xar_erl_render_andor(hn: Val, args: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let n = xar_proper_list_len(args);
    let pad = xar_indent(lvl);
    let cpad = xar_indent(al_wrap((lvl + 1)));
    let bpad = xar_indent(al_wrap((lvl + 2)));
    if (n == 0) {
        ((if (hn == "and") { "true" } else { "nil" }), xar_erl_env_used(env))
    } else if (n == 1) {
        xar_erl_expr(head(args), env, stbl, None, lvl)
    } else if al_truthy(&(xar_erl_all_static_bool_p(args, env))) {
        let (parts, u1) = xar_erl_expr_list(args, env, stbl, None);
        let op = (if (hn == "and") { "andalso" } else { "orelse" });
        (xar_indent_cont(xar_fmt_bin_chain(parts, op, "    ", 96), pad), u1)
    } else if (hn == "and") {
        let (cstr, u1) = xar_erl_cond(head(args), env, stbl);
        let (rstr, u2) = xar_erl_render_andor(hn, tail(args), xar_erl_env_with_used(env, u1), stbl, al_wrap((lvl + 2)));
        let inline = concat("case ", cstr, " of true -> ", rstr, "; false -> nil end");
        if ((inline.len() <= 96) && (string_find(inline, "\n", 0) < 0)) {
            (inline, u2)
        } else {
            (concat("case ", xar_indent_cont(cstr, pad), " of\n", cpad, "true ->\n", bpad, rstr, ";\n", cpad, "false -> nil\n", pad, "end"), u2)
        }
    } else {
        let (fstr, u1) = xar_erl_expr(head(args), env, stbl, None, lvl);
        let (vnm, env1) = xar_erl_fresh_tmp("AlOr", xar_erl_env_with_used(env, u1));
        let (rstr, u2) = xar_erl_render_andor(hn, tail(args), env1, stbl, al_wrap((lvl + 2)));
        let inline = concat("case ", fstr, " of ", vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, "; _ -> ", rstr, " end");
        if ((inline.len() <= 96) && (string_find(inline, "\n", 0) < 0)) {
            (inline, u2)
        } else {
            (concat("case ", fstr, " of\n", cpad, vnm, " when ", vnm, " =/= nil, ", vnm, " =/= false -> ", vnm, ";\n", cpad, "_ ->\n", bpad, rstr, "\n", pad, "end"), u2)
        }
    }
}

/// case (Alien multi-key equality dispatch)
pub fn xar_erl_case_guard_list(vnm: Val, keys: Val, kw: Val, acc: Val) -> Val {
    if (!pairp(keys)) {
        string_join(reverse(acc), "; ")
    } else {
        xar_erl_case_guard_list(vnm, tail(keys), kw, cons(concat(vnm, " =:= ", xar_erl_render_quote(head(keys), kw)), acc))
    }
}

/// Render `(case ...)` datum arms into Erlang `case` clauses, using `when V =:= ...` guards for multi-key clauses and stopping at defaults.
pub fn xar_erl_render_case_clauses(clauses: Val, env: Val, stbl: Val, lvl: Val, has_def: Val, acc: Val) -> Val {
    if (clauses.is_none() || al_truthy(&(has_def))) {
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let final_acc = (if al_truthy(&(has_def)) { acc } else { cons(concat(cpad, "_ -> nil"), acc) });
        (reverse(final_acc), xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_case_clauses(rem, env, stbl, lvl, has_def, acc)
        } else {
            let kpat = head(cl);
            let body = (if tail(cl).is_none() { vec![None] } else { tail(cl) });
            let cpad = xar_indent(al_wrap((lvl + 1)));
            let kw = xar_erl_env_kw(env);
            if al_truthy(&(xar_case_default_p(kpat))) {
                let (bstr, u1) = xar_erl_render_body(body, env, stbl, true, al_wrap((lvl + 1)));
                xar_erl_render_case_clauses(None, xar_erl_env_with_used(env, u1), stbl, lvl, true, cons(concat(cpad, "_ -> ", bstr), acc))
            } else if xar_case_keys(kpat).is_none() {
                xar_erl_render_case_clauses(rem, env, stbl, lvl, None, acc)
            } else {
                let keys = xar_case_keys(kpat);
                if tail(keys).is_none() {
                    let klit = xar_erl_render_quote(head(keys), kw);
                    let (bstr, u1) = xar_erl_render_body(body, env, stbl, true, al_wrap((lvl + 1)));
                    xar_erl_render_case_clauses(rem, xar_erl_env_with_used(env, u1), stbl, lvl, None, cons(concat(cpad, klit, " -> ", bstr), acc))
                } else {
                    let (vnm, env1) = xar_erl_fresh_tmp("AlCase", env);
                    let grd = xar_erl_case_guard_list(vnm, keys, kw, None);
                    let (bstr, u1) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
                    xar_erl_render_case_clauses(rem, xar_erl_env_with_used(env1, u1), stbl, lvl, None, cons(concat(cpad, vnm, " when ", grd, " -> ", bstr), acc))
                }
            }
        }
    }
}

/// Render `(case ...)` as an Erlang `case <scrut> of ... end` expression, falling back to `nil` when clauses are empty.
pub fn xar_erl_render_case(scrut: Val, clauses: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (sstr, u1) = xar_erl_expr(scrut, env, stbl, None, 0);
    let env1 = xar_erl_env_with_used(env, u1);
    let pad = xar_indent(lvl);
    if clauses.is_none() {
        (concat("begin _ = ", sstr, ", nil end"), u1)
    } else {
        let (cls, u2) = xar_erl_render_case_clauses(clauses, env1, stbl, lvl, None, None);
        (concat("case ", sstr, " of\n", string_join(cls, ";\n"), "\n", pad, "end"), u2)
    }
}

/// match (Alien structural/ADT pattern matching with :when guards and or-patterns)
pub fn xar_erl_pat_is_wild_p(pat: Val, env: Val, stbl: Val, is_adt: Val) -> Val {
    if al_eq(pat, sym("_")) {
        true
    } else if al_eq(pat, sym("else")) {
        true
    } else if (al_truthy(&(is_adt)) && al_eq(pat, true)) {
        true
    } else if symbolp(pat) {
        let nm = pat.to_string();
        (
            (!(nm == "nil")) &&
            ((!(nm == "t")) && (!(al_truthy(&(xar_adt_zero_field_in_p(pat, env, stbl))))))
        )
    } else {
        None
    }
}

/// Emit Erlang `case` clauses for each expanded pattern alternative, placing guard-safe `:when` tests in `when` and user-call guards in body fallbacks.
pub fn xar_erl_render_match_alts(alts: Val, has_g: Val, guard: Val, body: Val, rem_clauses: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, acc: Val) -> Val {
    if alts.is_none() {
        (acc, xar_erl_env_used(env))
    } else {
        let pat = head(alts);
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let (pstr, env1, _pv) = xar_erl_render_pat(pat, env, stbl, is_adt, HashMap::new());
        if (!al_truthy(&(has_g))) {
            let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u2), stbl, is_adt, lvl, cons(concat(cpad, pstr, " -> ", bstr), acc))
        } else if al_truthy(&(xar_erl_guard_safe_p(guard, env1))) {
            let (gstr, u2) = xar_erl_guard_expr(guard, env1, stbl);
            let (bstr, u3) = xar_erl_render_body(body, xar_erl_env_with_used(env1, u2), stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u3), stbl, is_adt, lvl, cons(concat(cpad, pstr, " when ", gstr, " -> ", bstr), acc))
        } else {
            let (gstr, u2) = xar_erl_cond(guard, env1, stbl);
            let env2 = xar_erl_env_with_used(env1, u2);
            let (bstr, u3) = xar_erl_render_body(body, env2, stbl, true, al_wrap((lvl + 2)));
            let (vnm, env3) = xar_erl_fresh_tmp("AlVal", xar_erl_env_with_used(env, u3));
            let (fstr, u4) = if rem_clauses.is_none() {
    ("nil", xar_erl_env_used(env3))
} else {
    xar_erl_render_match_on_var(vnm, rem_clauses, env3, stbl, is_adt, al_wrap((lvl + 2)))
};
            let pbind = (if (pstr == "_") { vnm } else { concat(pstr, " = ", vnm) });
            let bpad = xar_indent(al_wrap((lvl + 2)));
            let cl_s = concat(cpad, pbind, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end");
            xar_erl_render_match_alts(tail(alts), has_g, guard, body, rem_clauses, xar_erl_env_with_used(env, u4), stbl, is_adt, lvl, cons(cl_s, acc))
        }
    }
}

/// Walk `(match ...)` clauses expanding `(or ...)` patterns, stopping after an unguarded wildcard, and appending `_ -> nil` if non-exhaustive.
pub fn xar_erl_render_match_clauses(clauses: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, has_wild: Val, acc: Val) -> Val {
    if (clauses.is_none() || al_truthy(&(has_wild))) {
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let final_acc = (if al_truthy(&(has_wild)) { acc } else { cons(concat(cpad, "_ -> nil"), acc) });
        (reverse(final_acc), xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_match_clauses(rem, env, stbl, is_adt, lvl, has_wild, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            let alts = xar_erl_expand_or_pat(pat);
            let wild_now = (if (!al_truthy(&(has_g))) { xar_erl_pat_is_wild_p(pat, env, stbl, is_adt) } else { None });
            let (acc1, u1) = xar_erl_render_match_alts(alts, has_g, guard, body, rem, env, stbl, is_adt, lvl, acc);
            xar_erl_render_match_clauses((if al_truthy(&(wild_now)) { None } else { rem }), xar_erl_env_with_used(env, u1), stbl, is_adt, lvl, wild_now, acc1)
        }
    }
}

/// Emit a fallback `case Var of ... end` over remaining match clauses when a non-guard-safe `:when` predicate evaluates false.
pub fn xar_erl_render_match_on_var(vnm: Val, clauses: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val) -> Val {
    let pad = xar_indent(lvl);
    let (cls, u1) = xar_erl_render_match_clauses(clauses, env, stbl, is_adt, lvl, None, None);
    (concat("case ", vnm, " of\n", string_join(cls, ";\n"), "\n", pad, "end"), u1)
}

/// Render `(match ...)` as a native Erlang `case` expression with ADT-aware pattern matching and `:when` guards.
pub fn xar_erl_render_match(scrut: Val, clauses: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (sstr, u1) = xar_erl_expr(scrut, env, stbl, None, 0);
    let env1 = xar_erl_env_with_used(env, u1);
    let pad = xar_indent(lvl);
    if clauses.is_none() {
        (concat("begin _ = ", sstr, ", nil end"), u1)
    } else {
        let is_adt = xar_match_adt_in_p(clauses, env1, stbl);
        let (cls, u2) = xar_erl_render_match_clauses(clauses, env1, stbl, is_adt, lvl, None, None);
        (concat("case ", sstr, " of\n", string_join(cls, ";\n"), "\n", pad, "end"), u2)
    }
}

/// recv-match -> native Erlang `receive ... after ... end`!
pub fn xar_erl_find_wild_clause(clauses: Val, env: Val, stbl: Val, is_adt: Val) -> Val {
    if clauses.is_none() {
        None
    } else {
        let cl = head(clauses);
        if pairp(cl) {
            let (pat, has_g, _g, raw_body) = xar_split_match_clause(cl);
            if ((!al_truthy(&(has_g))) && al_truthy(&(xar_erl_pat_is_wild_p(pat, env, stbl, is_adt)))) {
                if raw_body.is_none() {
                    vec![None]
                } else {
                    raw_body
                }
            } else {
                xar_erl_find_wild_clause(tail(clauses), env, stbl, is_adt)
            }
        } else {
            xar_erl_find_wild_clause(tail(clauses), env, stbl, is_adt)
        }
    }
}

/// Emit Erlang `receive` clauses for expanded `recv-match` patterns, falling back to a body check when a `:when` guard calls user functions.
pub fn xar_erl_render_recv_alts(alts: Val, has_g: Val, guard: Val, body: Val, wild_body: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, acc: Val) -> Val {
    if alts.is_none() {
        (acc, xar_erl_env_used(env))
    } else {
        let pat = head(alts);
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let (pstr, env1, _pv) = xar_erl_render_pat(pat, env, stbl, is_adt, HashMap::new());
        if (!al_truthy(&(has_g))) {
            let (bstr, u2) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u2), stbl, is_adt, lvl, cons(concat(cpad, pstr, " -> ", bstr), acc))
        } else if al_truthy(&(xar_erl_guard_safe_p(guard, env1))) {
            let (gstr, u2) = xar_erl_guard_expr(guard, env1, stbl);
            let (bstr, u3) = xar_erl_render_body(body, xar_erl_env_with_used(env1, u2), stbl, true, al_wrap((lvl + 1)));
            xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u3), stbl, is_adt, lvl, cons(concat(cpad, pstr, " when ", gstr, " -> ", bstr), acc))
        } else {
            let (gstr, u2) = xar_erl_cond(guard, env1, stbl);
            let env2 = xar_erl_env_with_used(env1, u2);
            let (bstr, u3) = xar_erl_render_body(body, env2, stbl, true, al_wrap((lvl + 2)));
            let (fstr, u4) = if (!wild_body.is_none()) {
    xar_erl_render_body(wild_body, xar_erl_env_with_used(env, u3), stbl, true, al_wrap((lvl + 2)))
} else {
    ("error(invalid_message)", u3)
};
            let bpad = xar_indent(al_wrap((lvl + 2)));
            let cl_s = concat(cpad, pstr, " ->\n", bpad, "case ", gstr, " of\n", bpad, "    true -> ", bstr, ";\n", bpad, "    false -> ", fstr, "\n", bpad, "end");
            xar_erl_render_recv_alts(tail(alts), has_g, guard, body, wild_body, xar_erl_env_with_used(env, u4), stbl, is_adt, lvl, cons(cl_s, acc))
        }
    }
}

/// Walk `recv-match` pattern clauses, expanding `(or ...)` patterns and rendering each into Erlang `receive` arms.
pub fn xar_erl_render_recv_clauses(clauses: Val, wild_body: Val, env: Val, stbl: Val, is_adt: Val, lvl: Val, acc: Val) -> Val {
    if clauses.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let cl = head(clauses);
        let rem = tail(clauses);
        if (!pairp(cl)) {
            xar_erl_render_recv_clauses(rem, wild_body, env, stbl, is_adt, lvl, acc)
        } else {
            let (pat, has_g, guard, raw_body) = xar_split_match_clause(cl);
            let body = (if raw_body.is_none() { vec![None] } else { raw_body });
            let alts = xar_erl_expand_or_pat(pat);
            let (acc1, u1) = xar_erl_render_recv_alts(alts, has_g, guard, body, wild_body, env, stbl, is_adt, lvl, acc);
            xar_erl_render_recv_clauses(rem, wild_body, xar_erl_env_with_used(env, u1), stbl, is_adt, lvl, acc1)
        }
    }
}

/// Render `(recv-match ...)` as a native Erlang `receive ... [after Timeout -> ...] end` block.
pub fn xar_erl_render_recv_match(args: Val, env: Val, stbl: Val, lvl: Val) -> Val {
    let (pcls, has_after, to_e, abody) = xar_split_recv_clauses(args, None);
    if (pcls.is_none() && (!al_truthy(&(has_after)))) {
        ("nil", xar_erl_env_used(env))
    } else {
        let is_adt = xar_match_adt_in_p(pcls, env, stbl);
        let wild_body = xar_erl_find_wild_clause(pcls, env, stbl, is_adt);
        let pad = xar_indent(lvl);
        let cpad = xar_indent(al_wrap((lvl + 1)));
        let (cls, u1) = xar_erl_render_recv_clauses(pcls, wild_body, env, stbl, is_adt, lvl, None);
        let env1 = xar_erl_env_with_used(env, u1);
        let pstr = (if cls.is_none() { "" } else { concat("\n", string_join(cls, ";\n")) });
        if (!al_truthy(&(has_after))) {
            (concat("receive", pstr, "\n", pad, "end"), u1)
        } else {
            let (tstr, u2) = xar_erl_expr(to_e, env1, stbl, None, 0);
            let (astr, u3) = xar_erl_render_body(abody, xar_erl_env_with_used(env1, u2), stbl, true, al_wrap((lvl + 1)));
            (concat("receive", pstr, "\n", pad, "after ", tstr, " ->\n", cpad, astr, "\n", pad, "end"), u3)
        }
    }
}

/// Pair alternating key/value expressions into `K => V` entries for an Erlang `#{...}` map literal.
pub fn xar_erl_map_pairs(vals: XarStrlist, acc: XarStrlist) -> XarStrlist {
    if vals.is_none() {
        reverse(acc)
    } else {
        let k = head(vals);
        let v = al_list_head_or(tail(vals), "nil");
        let rem = (if pairp(tail(vals)) { tail(tail(vals)) } else { None });
        xar_erl_map_pairs(rem, cons(concat(k, " => ", v), acc))
    }
}

/// Render `(spawn fn [args])` as an Erlang `spawn(fun() -> ... end)` expression, unboxing literal `(list ...)` arg lists directly.
pub fn xar_erl_render_spawn(args: Val, env: Val, stbl: Val) -> Val {
    let n = xar_proper_list_len(args);
    if (n == 0) {
        ("spawn(fun() -> nil end)", xar_erl_env_used(env))
    } else if (n == 1) {
        let fn_e = head(args);
        if (symbolp(fn_e) && xar_erl_env_rmap(env).get(fn_e.to_string()).is_none()) {
            (concat("spawn(fun() -> ", xar_erl_resolve_call_target(fn_e.to_string(), env, stbl), "() end)"), xar_erl_env_used(env))
        } else {
            let (fs, u1) = xar_erl_expr(fn_e, env, stbl, None, 0);
            (concat("spawn(fun() -> (", fs, ")() end)"), u1)
        }
    } else {
        let fn_e = head(args);
        let alst = head(tail(args));
        if (pairp(alst) &&
            symbolp(head(alst)) &&
            al_eq(head(alst), sym("list")) &&
            al_truthy(&(xar_proper_list_p(tail(alst))))) {
            let (avals, u1) = xar_erl_expr_list(tail(alst), env, stbl, None);
            if (symbolp(fn_e) && xar_erl_env_rmap(env).get(fn_e.to_string()).is_none()) {
                (concat("spawn(fun() -> ", xar_erl_resolve_call_target(fn_e.to_string(), env, stbl), "(", string_join(avals, ", "), ") end)"), u1)
            } else {
                let (fs, u2) = xar_erl_expr(fn_e, xar_erl_env_with_used(env, u1), stbl, None, 0);
                (concat("spawn(fun() -> (", fs, ")(", string_join(avals, ", "), ") end)"), u2)
            }
        } else {
            let (fs, u1) = xar_erl_expr(fn_e, env, stbl, None, 0);
            let (as_, u2) = xar_erl_expr(alst, xar_erl_env_with_used(env, u1), stbl, None, 0);
            (concat("spawn(fun() -> al_apply(", fs, ", ", as_, ") end)"), u2)
        }
    }
}

/// Render any Alien expression to Erlang syntax (atoms, vars, zero-field ADTs, `defvar` thunks, `fun f/n` refs, higher-order calls) threading used vars.
pub fn xar_erl_expr(expr: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    let u = xar_erl_env_used(env);
    if expr.is_none() {
        ("nil", u)
    } else if (al_eq(expr, true) && xar_erl_env_rmap(env).get("t").is_none()) {
        ("true", u)
    } else if numberp(expr) {
        (expr.to_string(), u)
    } else if f64p(expr) {
        (xar_erl_f64_lit(expr), u)
    } else if stringp(expr) {
        (xar_erl_escape_str(expr), u)
    } else if symbolp(expr) {
        let raw = expr.to_string();
        let lhit = xar_erl_env_rmap(env).get(raw);
        if (!lhit.is_none()) {
            (lhit, u)
        } else if (raw == "nil") {
            ("nil", u)
        } else if (raw == "t") {
            ("true", u)
        } else if al_truthy(&(xar_adt_zero_field_in_p(expr, env, stbl))) {
            let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(raw, env, stbl);
            (concat("{", xar_erl_adt_tag(vmem, kw), "}"), u)
        } else if (!(xar_erl_lookup_var_def(raw, env)).is_none()) {
            (concat(xar_erl_lookup_var_def(raw, env), "()"), u)
        } else if (!(xar_erl_lookup_fun_entry(raw, env, stbl)).is_none()) {
            let fe = xar_erl_lookup_fun_entry(raw, env, stbl);
            (concat("fun ", head(fe), "/", tail(fe).to_string()), u)
        } else {
            (xar_erl_atom_lit(raw, kw), u)
        }
    } else if (!pairp(expr)) {
        (xar_erl_escape_str(format_sexp(expr)), u)
    } else if (!symbolp(head(expr))) {
        let (fs, u1) = xar_erl_expr(head(expr), env, stbl, None, 0);
        let (avals, u2) = xar_erl_expr_list(tail(expr), xar_erl_env_with_used(env, u1), stbl, None);
        (concat("(", fs, ")(", string_join(avals, ", "), ")"), u2)
    } else {
        xar_erl_call_expr(expr, env, stbl, in_seq, lvl)
    }
}

/// Render one `xar-cge-m-cond` dispatch row as `pre` + comma-joined Erlang arguments + `suf`, threading used vars.
// local
fn xar_erl_m_call(pre: Val, suf: Val, args: Val, env: Val, stbl: Val) -> Val {
    let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
    (concat(pre, string_join(avals, ", "), suf), u1)
}

/// Dispatch symbol-headed call expressions to Erlang special forms, actors, arithmetic, type predicates, collections, ADTs, or function calls.
pub fn xar_erl_call_expr(expr: Val, env: Val, stbl: Val, in_seq: Val, lvl: Val) -> Val {
    let hd = head(expr);
    let args = tail(expr);
    let hn = hd.to_string();
    let n = xar_proper_list_len(args);
    let kw = xar_erl_env_kw(env);
    let u = xar_erl_env_used(env);
    let lhit = xar_erl_env_rmap(env).get(hn);
    xar_cge_m_cond(
        hn,
        n,
        xar_erl_m_call(args, env, stbl),
        ((!al_truthy(&(xar_special_head_p(hn)))) && (!lhit.is_none()))(
            {
                let (avals0, u1) = xar_erl_expr_list(args, env, stbl, None);
                let avals = xar_erl_pack_rest_args(avals0, xar_lamvar_call_k(hd, stbl));
                (concat(lhit, "(", string_join(avals, ", "), ")"), u1)
            }
        ),
        (hn == "quote")(
            (if pairp(args) {
                xar_indent_cont(xar_erl_render_quote(head(args), kw), xar_indent(lvl))
            } else {
                "nil"
            }, u)
        ),
        (hn == "quasiquote")((if pairp(args) { xar_erl_render_qq(head(args), env, stbl) } else { ("nil", u) })),
        (hn == "__xa_vec_lit")(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                (xar_erl_fmt_delim("al_vec([", "])", avals, lvl, 100), u1)
            }
        ),
        (hn == "->>")(xar_erl_expr(xar_desugar_thread(args, env), env, stbl, in_seq, lvl)),
        (hn == "if")(
            if (n < 2) {
                ("nil", u)
            } else {
                xar_erl_render_if(head(args), head(tail(args)), (if (n >= 3) { head(tail(tail(args))) } else { None }), env, stbl, lvl)
            }
        ),
        (hn == "cond")(xar_erl_render_cond_loop(args, env, stbl, lvl)),
        (xar_str_eq2(hn, "and", "or"))(xar_erl_render_andor(hn, args, env, stbl, lvl)),
        ((hn == "not") && (n == 1))(
            {
                let (s, u1) = xar_erl_cond(head(args), env, stbl);
                (concat("(not ", s, ")"), u1)
            }
        ),
        (xar_str_eq2(hn, "let", "par-let"))(
            if (!pairp(args)) {
                ("nil", u)
            } else {
                xar_erl_render_let(head(args), (if tail(args).is_none() { vec![None] } else { tail(args) }), (hn == "par-let"), env, stbl, in_seq, lvl)
            }
        ),
        (hn == "let*")(
            if (!pairp(args)) {
                ("nil", u)
            } else {
                xar_erl_render_letstar(head(args), (if tail(args).is_none() { vec![None] } else { tail(args) }), env, stbl, in_seq, lvl)
            }
        ),
        (xar_str_eq2(hn, "bind", "mv-let"))(
            if (n < 2) {
                ("nil", u)
            } else {
                xar_erl_render_mvlet(head(args), head(tail(args)), (if tail(tail(args)).is_none() { vec![None] } else { tail(tail(args)) }), env, stbl, in_seq, lvl)
            }
        ),
        (hn == "progn")(xar_erl_render_body(args, env, stbl, in_seq, lvl)),
        (hn == "with-arena")(
            {
                let ilvl = (if al_truthy(&(in_seq)) { lvl } else { al_wrap((lvl + 1)) });
                let (bstr, u1) = xar_erl_render_body(args, env, stbl, true, ilvl);
                if al_truthy(&(in_seq)) {
                    (concat("% with-arena\n", xar_indent(ilvl), bstr), u1)
                } else {
                    (concat("begin\n", xar_indent(ilvl), "% with-arena\n", xar_indent(ilvl), bstr, "\n", xar_indent(lvl), "end"), u1)
                }
            }
        ),
        (hn == "case")(
            if (!pairp(args)) {
                ("nil", u)
            } else {
                xar_erl_render_case(head(args), tail(args), env, stbl, lvl)
            }
        ),
        (hn == "match")(
            if (!pairp(args)) {
                ("nil", u)
            } else {
                xar_erl_render_match(head(args), tail(args), env, stbl, lvl)
            }
        ),
        "self"(0, "self"),
        (hn == "spawn")(xar_erl_render_spawn(args, env, stbl)),
        ("erlang:monitor(process, ")(")")(1, "monitor"),
        "erlang:demonitor"(1, "demonitor"),
        ((hn == "send") && (n == 2))(
            {
                let (p, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let (m, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
                (concat("(", p, " ! ", m, ")"), u2)
            }
        ),
        ((hn == "recv") && (n == 0))(
            {
                let (mv, env1) = xar_erl_fresh_tmp("AlMsg", env);
                (concat("receive ", mv, " -> ", mv, " end"), xar_erl_env_used(env1))
            }
        ),
        ((hn == "recv-timeout") && (n == 1))(
            {
                let (ms, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let (mv, env1) = xar_erl_fresh_tmp("AlMsg", xar_erl_env_with_used(env, u1));
                (concat("receive ", mv, " -> ", mv, " after ", ms, " -> nil end"), xar_erl_env_used(env1))
            }
        ),
        (hn == "recv-match")(xar_erl_render_recv_match(args, env, stbl, lvl)),
        (hn == "lambda")(
            {
                let params = (if pairp(args) { head(args) } else { None });
                let rest = (if (pairp(args) && pairp(tail(args))) { tail(args) } else { vec![None] });
                let (_has_ret, _ret_ty, body) = xar_split_defun_body(rest);
                let (pnames, _pt, _pr, _pu, env1) = xar_erl_bind_params_ex(params, None, env, stbl, None, None, None, None);
                let (bstr, u1) = xar_erl_render_body(body, env1, stbl, true, al_wrap((lvl + 1)));
                (concat("fun(", string_join(pnames, ", "), ") -> ", bstr, " end"), u1)
            }
        ),
        ((hn == "funcall") && (n >= 1))(
            {
                let (fs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let (avals0, u2) = xar_erl_expr_list(tail(args), xar_erl_env_with_used(env, u1), stbl, None);
                let fcall = if (symbolp(head(args)) && (!xar_erl_env_rmap(env).get(head(args).to_string()).is_none())) {
                    fs
                } else {
                    concat("(", fs, ")")
                };
                let avals = xar_erl_pack_rest_args(avals0, xar_lamvar_call_k(head(args), stbl));
                (concat(fcall, "(", string_join(avals, ", "), ")"), u2)
            }
        ),
        "al_apply"(2, "apply"),
        (hn == "values")(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                if avals.is_none() {
                    ("{values}", u1)
                } else if tail(avals).is_none() {
                    (head(avals), u1)
                } else {
                    (concat("{values, ", string_join(avals, ", "), "}"), u1)
                }
            }
        ),
        (hn == "error")(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                if avals.is_none() {
                    ("error(alien_error)", u1)
                } else if tail(avals).is_none() {
                    (concat("error(", head(avals), ")"), u1)
                } else {
                    (concat("error({", string_join(avals, ", "), "})"), u1)
                }
            }
        ),
        (hn == "catch-return")(
            {
                let cbody = (if args.is_none() { vec![None] } else { args });
                let (bstr, u1) = xar_erl_render_body(cbody, env, stbl, true, al_wrap((lvl + 1)));
                let (rv, env1) = xar_erl_fresh_tmp("AlRv", xar_erl_env_with_used(env, u1));
                let pad = xar_indent(lvl);
                let cpad = xar_indent(al_wrap((lvl + 1)));
                (concat("try\n", cpad, bstr, "\n", pad, "catch\n", cpad, "throw:{al_return, ", rv, "} -> ", rv, "\n", pad, "end"), xar_erl_env_used(env1))
            }
        ),
        (hn == "return-val")(
            {
                let (vstr, u1) = (if args.is_none() { ("nil", u) } else { xar_erl_expr(head(args), env, stbl, None, 0) });
                (concat("throw({al_return, ", vstr, "})"), u1)
            }
        ),
        ((hn == "future") && (n >= 1))(
            {
                let (bstr, u1) = xar_erl_render_body(args, env, stbl, true, al_wrap((lvl + 1)));
                (concat("al_future(fun() -> ", bstr, " end)"), u1)
            }
        ),
        "al_force"(1, "force"),
        ((hn == "futurep") && (n == 1))(
            {
                let (xs, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                if al_truthy(&(xar_atom_expr_p(head(args)))) {
                    (concat("(is_tuple(", xs, ") andalso element(1, ", xs, ") =:= al_future)"), u1)
                } else {
                    (concat("al_futurep(", xs, ")"), u1)
                }
            }
        ),
        "al_try"(1, "xa-try"),
        ((hn == "setq") && ((n == 2) && symbolp(head(args))))(
            {
                let katom = xar_erl_atom_lit(head(args).to_string(), kw);
                let (vs, u1) = xar_erl_expr(head(tail(args)), env, stbl, None, 0);
                let (tv, env1) = xar_erl_fresh_tmp("AlSet", xar_erl_env_with_used(env, u1));
                (concat("begin ", tv, " = ", vs, ", _ = put(", katom, ", ", tv, "), ", tv, " end"), xar_erl_env_used(env1))
            }
        ),
        ((hn == "while") && (n >= 1))(
            {
                let (cs, u1) = xar_erl_cond(head(args), env, stbl);
                let (bs, u2) = xar_erl_render_body((if tail(args).is_none() { vec![None] } else { tail(args) }), xar_erl_env_with_used(env, u1), stbl, true, al_wrap((lvl + 1)));
                (concat("al_while(fun() -> ", cs, " end, fun() -> ", bs, " end)"), u2)
            }
        ),
        (if al_truthy(&(xar_str_eq2(hn, "/", "fx/"))) { (n >= 2) } else { None })(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                let res = xar_render_helper_fold("al_div", tail(avals), head(avals));
                ((if (hn == "fx/") { concat("al_wrap(", res, ")") } else { res }), u1)
            }
        ),
        (if al_truthy(&(xar_str_eq2(hn, "mod", "fxmod"))) { (n >= 2) } else { None })(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                (xar_render_helper_fold("al_mod", tail(avals), head(avals)), u1)
            }
        ),
        (!xar_erl_infix_op(hn).is_none())(
            {
                let op = xar_erl_infix_op(hn);
                let wrap = xar_fx_wrap_op_p(hn);
                if (n == 0) {
                    if ((hn == "+") || (hn == "fx+") || (hn == "f64+")) {
                        ("0", u)
                    } else if ((hn == "*") || (hn == "fx*") || (hn == "f64*")) {
                        ("1", u)
                    } else {
                        ("0", u)
                    }
                } else if (n == 1) {
                    let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                    if ((hn == "-") || (hn == "fx-") || (hn == "f64-")) {
                        let r = concat("(-", xar_wrap_recv(a0), ")");
                        ((if al_truthy(&(wrap)) { concat("al_wrap(", r, ")") } else { r }), u1)
                    } else {
                        (a0, u1)
                    }
                } else if (al_truthy(&(xar_str_eq2(hn, "fxshl", "fxshr"))) && (n == 2)) {
                    let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                    let a1_ast = head(tail(args));
                    let (a1, u2) = xar_erl_expr(a1_ast, xar_erl_env_with_used(env, u1), stbl, None, 0);
                    let rhs = if (numberp(a1_ast) && (a1_ast >= 0) && (a1_ast <= 63)) {
                        a1
                    } else {
                        concat("(", a1, " band 63)")
                    };
                    let r = concat("(", a0, " ", op, " ", rhs, ")");
                    ((if al_truthy(&(wrap)) { concat("al_wrap(", r, ")") } else { r }), u2)
                } else {
                    let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                    let r = xar_erl_fold_bin(op, tail(avals), head(avals));
                    ((if al_truthy(&(wrap)) { concat("al_wrap(", r, ")") } else { r }), u1)
                }
            }
        ),
        (!xar_erl_cmp_op(hn).is_none())(
            {
                let op = xar_erl_cmp_op(hn);
                if (n < 2) {
                    ("true", u)
                } else {
                    let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                    (xar_erl_fold_cmp(op, avals, None), u1)
                }
            }
        ),
        ((hn == "null") && (n == 1))(
            {
                let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                if al_truthy(&(xar_atom_expr_p(head(args)))) {
                    (concat("(", a0, " =:= nil orelse ", a0, " =:= [])"), u1)
                } else {
                    (concat("al_null(", a0, ")"), u1)
                }
            }
        ),
        ((hn == "pairp") && (n == 1))(
            {
                let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                if al_truthy(&(xar_atom_expr_p(head(args)))) {
                    (concat("(is_list(", a0, ") andalso ", a0, " =/= [])"), u1)
                } else {
                    (concat("al_pairp(", a0, ")"), u1)
                }
            }
        ),
        "is_number"(1, "numberp"),
        "is_float"(1, "f64p"),
        "is_atom"(1, "symbolp"),
        "is_list"(1, "stringp"),
        "is_map"(1, "mapp"),
        "is_pid"(1, "pidp"),
        "al_vecp"(1, "pvecp"),
        (
            (
                (hn == "vecp") ||
                (
                    (hn == "i64-vecp") ||
                    ((hn == "f64-vecp") || ((hn == "f32-vecp") || ((hn == "i32-vecp") || (hn == "u8-vecp"))))
                )
            ) &&
            (n == 1)
        )(
            {
                let (a0, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                if al_truthy(&(xar_atom_expr_p(head(args)))) {
                    (concat("(is_tuple(", a0, ") andalso element(1, ", a0, ") =:= al_vec)"), u1)
                } else {
                    (concat("al_vecp(", a0, ")"), u1)
                }
            }
        ),
        ((hn == "cons") && (n == 2))(
            {
                let (h, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let tl_ast = head(tail(args));
                if (tl_ast.is_none() ||
                    (pairp(tl_ast) &&
                        symbolp(head(tl_ast)) &&
                        al_eq(head(tl_ast), sym("quote")) &&
                        head(tail(tl_ast)).is_none())) {
                    (concat("[", h, "]"), u1)
                } else if (pairp(tl_ast) &&
                    symbolp(head(tl_ast)) &&
                    al_truthy(&(xar_str_eq2(head(tl_ast).to_string(), "list", "cons")))) {
                    let (tl, u2) = xar_erl_expr(tl_ast, xar_erl_env_with_used(env, u1), stbl, None, 0);
                    (concat("[", h, " | ", tl, "]"), u2)
                } else {
                    let (tl, u2) = xar_erl_expr(tl_ast, xar_erl_env_with_used(env, u1), stbl, None, 0);
                    (concat("al_cons(", h, ", ", tl, ")"), u2)
                }
            }
        ),
        "al_car"(1, "car"),
        "al_cdr"(1, "cdr"),
        "al_car(al_cdr("("))")(1, "cadr"),
        "al_cdr(al_cdr("("))")(1, "cddr"),
        (hn == "list")(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                (xar_erl_fmt_delim("[", "]", avals, lvl, 100), u1)
            }
        ),
        (hn == "vec")(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                (xar_erl_fmt_delim("al_vec([", "])", avals, lvl, 100), u1)
            }
        ),
        "al_nth"(2, "nth"),
        "lists:reverse"(1, "reverse"),
        ((hn == "append") && (n == 2))(
            {
                let (a, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let (b, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
                (concat("(", a, " ++ ", b, ")"), u2)
            }
        ),
        ((hn == "make-map") && (n == 0))(("#{}", u)),
        (hn == "map")(
            if args.is_none() {
                ("#{}", u)
            } else {
                {
                    let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                    (concat("#{", string_join(xar_erl_map_pairs(avals, None), ", "), "}"), u1)
                }
            }
        ),
        (if al_truthy(&(xar_str_eq2(hn, "map-get", "get"))) { (n == 2) } else { None })(
            {
                let (m, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let (k, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
                (concat("maps:get(", k, ", ", m, ", nil)"), u2)
            }
        ),
        "al_map_get_or"(3, "map-get-or", "get-or"),
        "al_vec_get_or"(3, "vec-get-or", "pvec-get-or"),
        "al_list_head_or"(2, "list-head-or"),
        "al_try_parse_lisp"(1, "try-parse-lisp"),
        (if al_truthy(&(xar_str_eq2(hn, "map-has", "has"))) { (n == 2) } else { None })(
            {
                let (m, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let (k, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
                (concat("maps:is_key(", k, ", ", m, ")"), u2)
            }
        ),
        ((hn == "map-put") && (n == 3))(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                (concat("maps:put(", head(tail(avals)), ", ", head(tail(tail(avals))), ", ", head(avals), ")"), u1)
            }
        ),
        "al_put"(3, "put"),
        (if al_truthy(&(xar_str_eq2(hn, "map-del", "del"))) { (n == 2) } else { None })(
            {
                let (m, u1) = xar_erl_expr(head(args), env, stbl, None, 0);
                let (k, u2) = xar_erl_expr(head(tail(args)), xar_erl_env_with_used(env, u1), stbl, None, 0);
                (concat("maps:remove(", k, ", ", m, ")"), u2)
            }
        ),
        "maps:keys"(1, "map-keys"),
        (xar_str_eq2(hn, "string-append", "cat"))(
            {
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                if avals.is_none() {
                    ("\"\"", u1)
                } else if tail(avals).is_none() {
                    (head(avals), u1)
                } else {
                    (concat("(", string_join(avals, " ++ "), ")"), u1)
                }
            }
        ),
        "al_str"(1, "str"),
        "al_int"(1, "int"),
        ((hn == "f64") && (n == 1))(
            {
                let a0_ast = head(args);
                if (numberp(a0_ast) && (a0_ast >= -9223372036854775808) && (a0_ast <= 9223372036854775807)) {
                    (concat(a0_ast.to_string(), ".0"), u)
                } else {
                    let (a0, u1) = xar_erl_expr(a0_ast, env, stbl, None, 0);
                    (concat("al_f64(", a0, ")"), u1)
                }
            }
        ),
        "trunc"(1, "f64->int"),
        "al_str"(1, "f64->str"),
        "al_sym"(1, "string-to-symbol", "sym"),
        "string:lowercase"(1, "string-downcase"),
        "al_len"(
            1,
            "string-length",
            "vec-len",
            "pvec-len",
            "map-len",
            "length",
            "slice-len",
            "i64-vec-len",
            "f64-vec-len",
            "f32-vec-len",
            "i32-vec-len",
            "u8-vec-len",
            "len"
        ),
        "al_at"(
            2,
            "at",
            "vec-ref",
            "pvec-ref",
            "char-code-at",
            "byte",
            "i64-vec-ref",
            "f64-vec-ref",
            "f32-vec-ref",
            "i32-vec-ref",
            "u8-vec-ref"
        ),
        "al_sub"(3, "sub", "slice", "substring"),
        "al_vec"(
            1,
            "i64-vec-from-list",
            "f64-vec-from-list",
            "f32-vec-from-list",
            "i32-vec-from-list",
            "u8-vec-from-list"
        ),
        "al_vec(lists:duplicate("("))")(2, "i64-vec-make", "f32-vec-make", "i32-vec-make", "u8-vec-make"),
        "al_vec_sum"(1, "i64-vec-sum", "f64-vec-sum", "f32-vec-sum", "i32-vec-sum", "u8-vec-sum"),
        (xar_adt_ctor_head_p(hn, env, stbl))(
            {
                let (_ak, _bk, vmem, _tm) = xar_resolve_adt_var(hn, env, stbl);
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                let tag = xar_erl_adt_tag(vmem, kw);
                if avals.is_none() {
                    (concat("{", tag, "}"), u1)
                } else {
                    (concat("{", tag, ", ", string_join(avals, ", "), "}"), u1)
                }
            }
        ),
        t(
            {
                let target = xar_erl_resolve_call_target(hn, env, stbl);
                let vk = xar_erl_lookup_var_macro(hn, env, stbl);
                let (avals, u1) = xar_erl_expr_list(args, env, stbl, None);
                let fvals = (if vk.is_none() { avals } else { xar_erl_pack_var_args(avals, vk, None) });
                (xar_erl_fmt_delim(concat(target, "("), ")", fvals, lvl, 100), u1)
            }
        )
    )
}

/// Render `requires` or `ensures` contract predicates as indented `al_assert(..., kind)` Erlang expressions.
pub fn xar_erl_render_asserts(exprs: Val, kind: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if exprs.is_none() {
        (reverse(acc), xar_erl_env_used(env))
    } else {
        let (cs, u1) = xar_erl_cond(head(exprs), env, stbl);
        xar_erl_render_asserts(tail(exprs), kind, xar_erl_env_with_used(env, u1), stbl, cons(concat("    al_assert(", cs, ", \"", kind, "\")"), acc))
    }
}

/// Render termination `(decreases ...)` measures as indented `% decreases:` comments inside Erlang function bodies.
pub fn xar_erl_render_decreases(decs: Val, env: Val, stbl: Val, acc: Val) -> Val {
    if decs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let (es, _u) = xar_erl_expr(head(decs), env, stbl, None, 0);
        xar_erl_render_decreases(tail(decs), env, stbl, cons(concat("    % decreases: ", xar_sanitize_comment(es, None), "\n"), acc))
    }
}

/// Format parameter type annotations into a comma-separated Erlang `-spec` argument list, defaulting untyped slots to `any()`.
pub fn xar_erl_fmt_spec_params(ptypes: Val, acc: Val) -> Val {
    if ptypes.is_none() {
        string_join(reverse(acc), ", ")
    } else {
        xar_erl_fmt_spec_params(tail(ptypes), cons((if head(ptypes).is_none() { "any()" } else { head(ptypes) }), acc))
    }
}

/// Check whether at least one parameter carries a type annotation so `-spec` comments are emitted only when typed.
pub fn xar_erl_has_any_type_p(ptypes: Val) -> Val {
    if ptypes.is_none() {
        None
    } else if (!head(ptypes).is_none()) {
        true
    } else {
        xar_erl_has_any_type_p(tail(ptypes))
    }
}

/// Render a `def`/`defun`/`def-`/`defmacro` as an Erlang function clause with docblocks, `-spec` comments, contracts, and `Result` postcondition checks.
pub fn xar_erl_render_defun(form: Val, is_local: Val, is_macro: Val, env0: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (_fn_sym, raw_fn, tparams0) = xar_split_fn_hdr(head(tail(form)));
    let (tparams, evars) = xar_partition_tparams(tparams0);
    let params = head(tail(tail(form)));
    let rest = tail(tail(tail(form)));
    let kw = xar_erl_env_kw(env0);
    let cm = xar_erl_env_curmod(env0);
    let fn_name = xar_erl_flat_fn_name(raw_fn, cm, kw, stbl);
    let mod_ctx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), cm, xar_erl_env_aliases(env0), xar_erl_env_unqual(env0)));
    let tpset = (if tparams.is_none() { None } else { xar_tparam_strs_to_set(tparams, HashMap::new()) });
    let evset = (if evars.is_none() { None } else { xar_tparam_strs_to_set(evars, HashMap::new()) });
    let stbl_tp = xar_stbl_with_evset(xar_stbl_with_tpset(stbl, tpset), evset);
    let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(form) } else { "" });
    let (has_ret, raw_ret, has_cap, cap_spec, reqs0, ens0, decs, body) = xar_split_defun_parts_ev(rest, evset);
    let (ret_ty_expr, has_rpred, rpred) = if al_truthy(&(has_ret)) {
    xar_split_ret_refinement_tp(raw_ret, stbl_tp, tpset, mod_ctx)
} else {
    (None, None, None)
};
    let fn_env0 = xar_erl_env_make(HashMap::new(), HashMap::new(), kw, cm, xar_erl_env_aliases(env0), xar_erl_env_unqual(env0), xar_erl_env_funs(env0), xar_erl_env_vars(env0));
    let (pnames, ptypes, param_reqs, uniq_ps, env1) = xar_erl_bind_params_ex(params, is_macro, fn_env0, stbl_tp, None, None, None, None);
    let reqs = xar_append_fast(param_reqs, reqs0);
    let ens = (if al_truthy(&(has_rpred)) { cons(rpred, ens0) } else { ens0 });
    let ret_ty = if al_truthy(&(has_ret)) {
        xar_erl_render_type(ret_ty_expr, env1, stbl_tp, tpset)
    } else {
        None
    };
    let uniq_all = if (al_truthy(&(has_ret)) && al_truthy(&(xar_ty_is_unique_p(ret_ty_expr)))) {
        xar_append_fast(uniq_ps, vec![concat("-> ", ret_ty_expr.to_string())])
    } else {
        uniq_ps
    };
    let spec_cmt = if (al_truthy(&(has_ret)) || al_truthy(&(xar_erl_has_any_type_p(ptypes)))) {
        concat("% -spec ", fn_name, "(", xar_erl_fmt_spec_params(ptypes, None), ") -> ", (if al_truthy(&(has_ret)) { ret_ty } else { "any()" }), ".\n")
    } else {
        ""
    };
    let bounds = xar_tparam_bounds(tparams, xar_hdr_constraints(head(tail(form))), None);
    let benv = vec![HashMap::new(), HashMap::new(), kw, cm, xar_erl_env_aliases(env0), xar_erl_env_unqual(env0)];
    let req_cmt = if al_truthy(&(xar_any_bounds_p(bounds))) {
        concat("% requires: ", xar_sanitize_comment(
            xar_bounds_note_in(xar_pascal_tparams(tparams, kw, None), bounds, benv, stbl, kw, "py", None),
            None
        ), "\n")
    } else {
        ""
    };
    let loc_cmt = (if al_truthy(&(is_macro)) { "% @macro\n" } else { (if al_truthy(&(is_local)) { "% local\n" } else { "" }) });
    let cap_s = (if al_truthy(&(has_cap)) { xar_fmt_cap_spec(cap_spec) } else { (if (!evars.is_none()) { string_join(evars, " ") } else { None }) });
    let cap_cmt = if cap_s.is_none() {
        ""
    } else {
        concat("% !caps: ", xar_sanitize_comment(cap_s, None), "\n")
    };
    let uniq_cmt = if uniq_all.is_none() {
        ""
    } else {
        concat("% !unique: ", xar_sanitize_comment(string_join(uniq_all, ", "), None), "\n")
    };
    let dec_s = xar_erl_render_decreases(decs, env1, stbl_tp, None);
    let (req_lines, u1) = xar_erl_render_asserts(reqs, "requires", env1, stbl_tp, None);
    let env2 = xar_erl_env_with_used(env1, u1);
    let req_pfx = (if req_lines.is_none() { "" } else { concat(string_join(req_lines, ",\n"), ",\n") });
    if ens.is_none() {
        let (bstr, _u2) = xar_erl_render_body(body, env2, stbl_tp, true, 1);
        concat(ann, doc, loc_cmt, cap_cmt, uniq_cmt, req_cmt, spec_cmt, fn_name, "(", string_join(pnames, ", "), ") ->\n", dec_s, req_pfx, "    ", bstr, ".\n\n")
    } else {
        let (rvar, env3) = xar_erl_fresh_tmp("Result", env2);
        let (bstr, u2) = xar_erl_render_body(body, env3, stbl_tp, None, 1);
        let ens_env = xar_erl_env_make(map_put(xar_erl_env_rmap(env3), "result", rvar), u2, kw, cm, xar_erl_env_aliases(env3), xar_erl_env_unqual(env3), xar_erl_env_funs(env3), xar_erl_env_vars(env3));
        let (ens_lines, _u3) = xar_erl_render_asserts(ens, "ensures", ens_env, stbl_tp, None);
        concat(ann, doc, loc_cmt, cap_cmt, uniq_cmt, req_cmt, spec_cmt, fn_name, "(", string_join(pnames, ", "), ") ->\n", dec_s, req_pfx, "    ", rvar, " = ", bstr, ",\n", string_join(ens_lines, ",\n"), ",\n", "    ", rvar, ".\n\n")
    }
}

/// Struct -> -record(name, {f1, f2}). + non-colliding make_/p/getter/with_ helpers
/// Collect `(raw-field-str . mangled-field-atom)` pairs so getters/updaters derive names from raw
/// Alien field spellings while record patterns match the mangled Erlang field atoms.
pub fn xar_erl_struct_field_pairs(fields: Val, kw: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let (fsym, _ht, _ty) = xar_split_typed_item(head(fields));
        let raw = fsym.to_string();
        xar_erl_struct_field_pairs(tail(fields), kw, cons(cons(raw, xar_erl_atom_ident(raw, kw)), acc))
    }
}

/// Extract the mangled Erlang field atom list from `(raw . atom)` struct field pairs.
pub fn xar_erl_pair_cdrs(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xar_erl_pair_cdrs(tail(ps), cons(tail(head(ps)), acc))
    }
}

/// Build deduplicated Erlang constructor variable names and `field = Var` record initializer pairs from
/// a struct's field atoms so distinct fields like `a-1` and `a1` never collide in the head pattern.
pub fn xar_erl_struct_ctor_args(fatoms: Val, used: Val, acc_v: Val, acc_p: Val) -> Val {
    if fatoms.is_none() {
        (reverse(acc_v), reverse(acc_p))
    } else {
        let fa = head(fatoms);
        let base = xar_erl_var_base(fa);
        let vn = (if used.contains_key(base) { xar_erl_fresh_var_loop(base, 1, used) } else { base });
        xar_erl_struct_ctor_args(tail(fatoms), map_put(used, vn, true), cons(vn, acc_v), cons(concat(fa, " = ", vn), acc_p))
    }
}

/// Emit non-colliding per-field record getter and functional-update (`with_`) helper functions for an
/// Erlang `-record`, deriving function names from raw Alien field names and threading `seen`.
pub fn xar_erl_struct_field_helpers(rname: Val, sraw: Val, curmod: Val, fentries: Val, kw: Val, stbl: Val, seen: Val, acc: Val) -> Val {
    if fentries.is_none() {
        (bytes_concat(reverse(acc)), seen)
    } else {
        let fraw = head(head(fentries));
        let fa = tail(head(fentries));
        let gfn = xar_erl_flat_fn_name(concat(sraw, "-", fraw), curmod, kw, stbl);
        let wfn = xar_erl_flat_fn_name(concat(sraw, "-with-", fraw), curmod, kw, stbl);
        let gkey = concat("__def_", gfn, "/1");
        let wkey = concat("__def_", wfn, "/2");
        let has_g = seen.contains_key(gkey);
        let gline = (if al_truthy(&(has_g)) { "" } else { concat(gfn, "(#", rname, "{", fa, " = Val}) -> Val.\n") });
        let seen1 = (if al_truthy(&(has_g)) { seen } else { map_put(seen, gkey, true) });
        let has_w = seen1.contains_key(wkey);
        let wline = if al_truthy(&(has_w)) {
            ""
        } else {
            concat(wfn, "(Rec, Val) -> Rec#", rname, "{", fa, " = Val}.\n")
        };
        let seen2 = (if al_truthy(&(has_w)) { seen1 } else { map_put(seen1, wkey, true) });
        xar_erl_struct_field_helpers(rname, sraw, curmod, tail(fentries), kw, stbl, seen2, cons(concat(gline, wline), acc))
    }
}

/// Render `(struct ...)` / `(defstruct ...)` as an Erlang `-record(...)` declaration plus non-colliding
/// `make_*`, `*_p`, getter, and updater helpers (giving a field named `p` priority over `s_p/1` as in Alien).
pub fn xar_erl_render_struct(form: Val, env: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (_ssym, sname_raw, tparams0) = xar_split_type_hdr(head(tail(form)));
    let (tparams, _evs) = xar_partition_tparams(tparams0);
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let rname = xar_erl_flat_fn_name(sname_raw, cm, kw, stbl);
    let mod_ctx = xar_env_to_mod_ctx(xar_env_with_mod(xar_env_empty("py"), cm, xar_erl_env_aliases(env), xar_erl_env_unqual(env)));
    let tpset = xar_tparam_strs_to_set(tparams, HashMap::new());
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams0);
    let fields = xar_struct_fields_ctx(form, stbl_tp, tpset, mod_ctx);
    let fentries = xar_erl_struct_field_pairs(fields, kw, None);
    let fatoms = xar_erl_pair_cdrs(fentries, None);
    let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(form) } else { "" });
    let rec_decl = concat(ann, doc, "-record(", rname, ", {", string_join(fatoms, ", "), "}).\n\n");
    let funs = xar_erl_env_funs(env);
    let nfields = xar_proper_list_len(fatoms);
    let mk_fn = xar_erl_flat_fn_name(concat("make-", sname_raw), cm, kw, stbl);
    let p_fn = xar_erl_flat_fn_name(concat(sname_raw, "-p"), cm, kw, stbl);
    let mk_key = concat("__def_", mk_fn, "/", nfields.to_string());
    let p_key = concat("__def_", p_fn, "/1");
    let (vargs, fpairs) = xar_erl_struct_ctor_args(fatoms, HashMap::new(), None, None);
    let has_mk = funs.contains_key(mk_key);
    let mk_line = if al_truthy(&(has_mk)) {
        ""
    } else {
        concat(mk_fn, "(", string_join(vargs, ", "), ") -> #", rname, "{", string_join(fpairs, ", "), "}.\n")
    };
    let seen1 = (if al_truthy(&(has_mk)) { funs } else { map_put(funs, mk_key, true) });
    let (flines, seen2) = xar_erl_struct_field_helpers(rname, sname_raw, cm, fentries, kw, stbl, seen1, None);
    let has_p = seen2.contains_key(p_key);
    let p_line = (if al_truthy(&(has_p)) { "" } else { concat(p_fn, "(X) -> is_record(X, ", rname, ").\n") });
    let seen3 = (if al_truthy(&(has_p)) { seen2 } else { map_put(seen2, p_key, true) });
    let hblock = concat(mk_line, p_line, flines);
    (rec_decl, (if (hblock.len() == 0) { "" } else { concat(hblock, "\n") }), seen3)
}

/// Data ADT -> tagged tuple -type comment/spec
pub fn xar_erl_data_var_type(v: Val, env: Val, stbl: Val, tpset: Val) -> Val {
    let kw = xar_erl_env_kw(env);
    if symbolp(v) {
        concat("{", xar_erl_adt_tag(v.to_string(), kw), "}")
    } else {
        let vraw = head(v).to_string();
        let tag = xar_erl_adt_tag(vraw, kw);
        let ftys = xar_erl_data_field_types(tail(v), env, stbl, tpset, None);
        if ftys.is_none() {
            concat("{", tag, "}")
        } else {
            concat("{", tag, ", ", string_join(ftys, ", "), "}")
        }
    }
}

/// Render the field types of an ADT variant into Erlang Dialyzer type strings, defaulting untyped fields to `any()`.
pub fn xar_erl_data_field_types(fields: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if fields.is_none() {
        reverse(acc)
    } else {
        let (_fsym, has_ty, ty) = xar_split_typed_item(head(fields));
        xar_erl_data_field_types(tail(fields), env, stbl, tpset, cons((if al_truthy(&(has_ty)) { xar_erl_render_type(ty, env, stbl, tpset) } else { "any()" }), acc))
    }
}

/// Render all variants of a `(data ...)` sum type into `{tag, ...}` Erlang tagged-tuple type expressions.
pub fn xar_erl_data_variants_types(vs: Val, env: Val, stbl: Val, tpset: Val, acc: Val) -> Val {
    if vs.is_none() {
        reverse(acc)
    } else {
        xar_erl_data_variants_types(tail(vs), env, stbl, tpset, cons(xar_erl_data_var_type(head(vs), env, stbl, tpset), acc))
    }
}

/// Convert generic type parameter names into Erlang capitalized type variables for `%% -type` comments.
pub fn xar_erl_tparams_vars(tps: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        xar_erl_tparams_vars(tail(tps), cons(xar_erl_tvar_name(head(tps)), acc))
    }
}

/// Render an algebraic `(data ...)` type as a `%% -type name(Params) :: {tag, ...} | ...` tagged-tuple specification comment.
pub fn xar_erl_render_data(form: Val, env: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (_tsym, tname_raw, tparams0) = xar_split_type_hdr(head(tail(form)));
    let (tparams, _evs) = xar_partition_tparams(tparams0);
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let tatom = xar_erl_flat_fn_name(tname_raw, cm, kw, stbl);
    let tpset = xar_tparam_strs_to_set(tparams, HashMap::new());
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams0);
    let tvars = xar_erl_tparams_vars(tparams, None);
    let vstrs = xar_erl_data_variants_types(tail(tail(form)), env, stbl_tp, tpset, None);
    let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(form) } else { "" });
    let rhs = (if vstrs.is_none() { "none()" } else { string_join(vstrs, " | ") });
    concat(ann, doc, "%% -type ", tatom, "(", string_join(tvars, ", "), ") :: ", rhs, ".\n\n")
}

/// Recognize Alien primitive/container names that translate directly to built-in Erlang Dialyzer types.
pub fn xar_erl_prim_type_p(nm: Val) -> Val {
    (
        (nm == "i64") ||
        (
            (nm == "int") ||
            (
                (nm == "fixnum") ||
                (
                    (nm == "num") ||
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
                                            (
                                                (nm == "slice") ||
                                                (
                                                    (nm == "sym") ||
                                                    (
                                                        (nm == "symbol") ||
                                                        (
                                                            (nm == "pid") ||
                                                            (
                                                                (nm == "any") ||
                                                                (
                                                                    (nm == "val") ||
                                                                    (
                                                                        (nm == "t") ||
                                                                        (
                                                                            (nm == "f64-vec") ||
                                                                            (
                                                                                (nm == "f32-vec") ||
                                                                                (
                                                                                    (nm == "i64-vec") ||
                                                                                    (
                                                                                        (nm == "i32-vec") ||
                                                                                        (
                                                                                            (nm == "u8-vec") ||
                                                                                            (
                                                                                                (nm == "list") ||
                                                                                                (
                                                                                                    (nm == "vec") ||
                                                                                                    (
                                                                                                        (nm == "vector") ||
                                                                                                        ((nm == "pvec") || ((nm == "map") || ((nm == "pair") || ((nm == "tuple") || (nm == "future")))))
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
                        )
                    )
                )
            )
        )
    )
}

/// Return the set of built-in Erlang `name/arity` type keys that must not be redefined by user `-type` attributes.
pub fn xar_erl_builtin_type_set() -> Val {
    xar_list_to_set(
        vec![
            "integer/0",
            "string/0",
            "list/0",
            "list/1",
            "map/0",
            "boolean/0",
            "term/0",
            "number/0",
            "node/0",
            "timeout/0",
            "byte/0",
            "char/0",
            "any/0",
            "none/0",
            "tuple/0",
            "atom/0",
            "float/0",
            "binary/0",
            "bitstring/0",
            "pid/0",
            "port/0",
            "reference/0",
            "function/0",
            "fun/0",
            "iolist/0",
            "iodata/0",
            "module/0",
            "mfa/0",
            "arity/0",
            "identifier/0",
            "no_return/0",
            "pos_integer/0",
            "neg_integer/0",
            "non_neg_integer/0",
            "nonempty_list/0",
            "nonempty_list/1",
            "maybe_improper_list/0",
            "maybe_improper_list/2",
            "nonempty_improper_list/2",
            "nonempty_maybe_improper_list/0",
            "nonempty_maybe_improper_list/2",
            "nonempty_string/0",
            "nonempty_binary/0",
            "nonempty_bitstring/0",
            "nil/0",
            "dynamic/0"
        ]
    )
}

/// Check whether a list of type parameter names contains duplicate Erlang variable spellings.
pub fn xar_erl_tparams_dup_p(tps: Val, seen: Val) -> Val {
    if tps.is_none() {
        None
    } else {
        let v = xar_erl_tvar_name(head(tps));
        if seen.contains_key(v) {
            true
        } else {
            xar_erl_tparams_dup_p(tail(tps), map_put(seen, v, true))
        }
    }
}

/// Check whether a lowercased type parameter occurs anywhere inside a proper list of Alien type expressions.
pub fn xar_erl_tvar_used_list_p(tp: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if pairp(xs) {
        if al_truthy(&(xar_erl_tvar_used_p(tp, head(xs)))) {
            true
        } else {
            xar_erl_tvar_used_list_p(tp, tail(xs))
        }
    } else {
        None
    }
}

/// Check whether a lowercased type parameter is actually emitted by `xar-erl-render-type` for `ty`, matching its exact arity rules so unused Erlang `-type` params get `_`-prefixed.
pub fn xar_erl_tvar_used_p(tp: Val, ty: Val) -> Val {
    if symbolp(ty) {
        let (_isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        (nm == tp)
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (_isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        if ((hn == "list") || (hn == "vec") || (hn == "pvec") || (hn == "?")) {
            (if pairp(args) { xar_erl_tvar_used_p(tp, head(args)) } else { None })
        } else if al_truthy(&(xar_str_eq2(hn, "map", "pair"))) {
            al_or(
                (if pairp(args) { xar_erl_tvar_used_p(tp, head(args)) } else { None }),
                || if pairp(args) {
                    (if pairp(tail(args)) { xar_erl_tvar_used_p(tp, head(tail(args))) } else { None })
                } else {
                    None
                }
            )
        } else if al_truthy(&(xar_str_eq2(hn, "values", "tuple"))) {
            (if al_truthy(&(xar_proper_list_p(args))) { xar_erl_tvar_used_list_p(tp, args) } else { None })
        } else if (hn == "future") {
            None
        } else if al_truthy(&(xar_str_eq2(hn, "fn", "function"))) {
            al_or(
                if pairp(args) {
                    if al_truthy(&(xar_proper_list_p(head(args)))) {
                        xar_erl_tvar_used_list_p(tp, head(args))
                    } else {
                        None
                    }
                } else {
                    None
                },
                || if pairp(args) {
                    (if pairp(tail(args)) { xar_erl_tvar_used_p(tp, head(tail(args))) } else { None })
                } else {
                    None
                }
            )
        } else if (hn == "struct") {
            if pairp(args) {
                (if tail(args).is_none() { xar_erl_tvar_used_p(tp, head(args)) } else { None })
            } else {
                None
            }
        } else if (hn == "or") {
            (if al_truthy(&(xar_proper_list_p(args))) { xar_erl_tvar_used_list_p(tp, args) } else { None })
        } else if (hn == "pid") {
            None
        } else {
            (if al_truthy(&(xar_proper_list_p(args))) { xar_erl_tvar_used_list_p(tp, args) } else { None })
        }
    } else {
        None
    }
}

/// Format generic type parameters for an Erlang `-type` header, mapping bare `_` to `_V` and prefixing `_` on parameters unused in the RHS so `erlc` accepts them.
pub fn xar_erl_alias_tparams_vars(tps: Val, ty: Val, acc: Val) -> Val {
    if tps.is_none() {
        reverse(acc)
    } else {
        let tp = head(tps);
        let v0 = xar_erl_tvar_name(tp);
        let v = if (al_truthy(&(xar_erl_tvar_used_p(tp, ty))) || ((v0.len() > 0) && (al_at(v0, 0) == 95))) {
            v0
        } else {
            concat("_", v0)
        };
        xar_erl_alias_tparams_vars(tail(tps), ty, cons(v, acc))
    }
}

/// Validate that every type expression in a list is safe to emit inside a real Erlang `-type` attribute.
pub fn xar_erl_type_safe_list_p(xs: Val, env: Val, stbl: Val, tpset: Val, safe_set: Val) -> Val {
    if xs.is_none() {
        true
    } else if pairp(xs) {
        if al_truthy(&(xar_erl_type_safe_p(head(xs), env, stbl, tpset, safe_set))) {
            xar_erl_type_safe_list_p(tail(xs), env, stbl, tpset, safe_set)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether an Alien type expression references only built-in Erlang types, scoped type vars, and declared safe `-type` aliases.
pub fn xar_erl_type_safe_p(ty: Val, env: Val, stbl: Val, tpset: Val, safe_set: Val) -> Val {
    if symbolp(ty) {
        let (isb, nm) = xar_strip_bang(string_downcase(ty.to_string()));
        let raw_sym = if al_truthy(&(isb)) {
            (&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            ty.to_string()
        };
        if ((!tpset.is_none()) && tpset.contains_key(nm)) {
            true
        } else if al_truthy(&(xar_erl_prim_type_p(nm))) {
            true
        } else {
            let (tatom, is_rem) = xar_erl_resolve_type_atom(raw_sym, env, stbl);
            ((!al_truthy(&(is_rem))) && safe_set.contains_key(concat(tatom, "/0")))
        }
    } else if (pairp(ty) && symbolp(head(ty))) {
        let (isb, hn) = xar_strip_bang(string_downcase(head(ty).to_string()));
        let args = tail(ty);
        let raw_hd = if al_truthy(&(isb)) {
            (&head(ty).to_string()[1..head(ty).to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            head(ty).to_string()
        };
        if ((hn == "list") || (hn == "vec") || (hn == "pvec") || (hn == "?")) {
            if pairp(args) {
                xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set)
            } else {
                true
            }
        } else if al_truthy(&(xar_str_eq2(hn, "map", "pair"))) {
            if al_truthy(&((if pairp(args) { xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set) } else { true }))) {
                if (pairp(args) && pairp(tail(args))) {
                    xar_erl_type_safe_p(head(tail(args)), env, stbl, tpset, safe_set)
                } else {
                    true
                }
            } else {
                None
            }
        } else if al_truthy(&(xar_str_eq2(hn, "values", "tuple"))) {
            if al_truthy(&(xar_proper_list_p(args))) {
                xar_erl_type_safe_list_p(args, env, stbl, tpset, safe_set)
            } else {
                None
            }
        } else if (hn == "future") {
            true
        } else if al_truthy(&(xar_str_eq2(hn, "fn", "function"))) {
            if al_truthy(&(if (pairp(args) && al_truthy(&(xar_proper_list_p(head(args))))) {
                    xar_erl_type_safe_list_p(head(args), env, stbl, tpset, safe_set)
                } else {
                    true
                })) {
                if (pairp(args) && pairp(tail(args))) {
                    xar_erl_type_safe_p(head(tail(args)), env, stbl, tpset, safe_set)
                } else {
                    true
                }
            } else {
                None
            }
        } else if (hn == "struct") {
            if (pairp(args) && tail(args).is_none()) {
                xar_erl_type_safe_p(head(args), env, stbl, tpset, safe_set)
            } else {
                true
            }
        } else if (hn == "or") {
            if al_truthy(&(xar_proper_list_p(args))) {
                xar_erl_type_safe_list_p(args, env, stbl, tpset, safe_set)
            } else {
                None
            }
        } else if (hn == "pid") {
            true
        } else if al_truthy(&(xar_prim_vec_head_p(hn))) {
            (xar_prim_vec_len(args) >= 0)
        } else {
            let (tatom, is_rem) = xar_erl_resolve_type_atom(raw_hd, env, stbl);
            let vargs = xar_strip_eff_type_args(args, string_downcase(head(ty).to_string()), stbl, xar_env_to_mod_ctx(env));
            let n = xar_proper_list_len(vargs);
            if (!al_truthy(&(is_rem))) {
                if (n >= 0) {
                    if safe_set.contains_key(concat(tatom, "/", n.to_string())) {
                        xar_erl_type_safe_list_p(vargs, env, stbl, tpset, safe_set)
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
        true
    }
}

/// Collect all `(type ...)` alias declarations across top-level and module forms, skipping duplicates and built-in Erlang type keys.
pub fn xar_erl_collect_type_aliases_loop(forms: Val, env: Val, stbl: Val, pos_pfx: Val, idx: Val, builtins: Val, seen: Val, acc: Val) -> Val {
    if forms.is_none() {
        (reverse(acc), seen)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let nidx = al_wrap((idx + 1));
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            if (hn == "import") {
                xar_erl_collect_type_aliases_loop(rem, xar_erl_env_apply_import(env, f, stbl), stbl, pos_pfx, nidx, builtins, seen, acc)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mlow = string_downcase(head(tail(f)).to_string());
                let cpfx = if (pos_pfx == "t:") {
                    concat("m:", idx.to_string(), ":")
                } else {
                    concat(pos_pfx, idx.to_string(), ":")
                };
                let menv = xar_erl_env_with_mod(env, mlow, HashMap::new(), HashMap::new());
                let (sub_entries, seen1) = xar_erl_collect_type_aliases_loop(tail(tail(f)), menv, stbl, cpfx, 0, builtins, seen, None);
                xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen1, xar_rev_append(sub_entries, acc))
            } else if ((hn == "type") &&
                (flen >= 3) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (_tsym, traw, tparams0) = xar_split_type_hdr(head(tail(f)));
                let (tparams, _evs) = xar_partition_tparams(tparams0);
                let kw = xar_erl_env_kw(env);
                let cm = xar_erl_env_curmod(env);
                let tatom = xar_erl_flat_fn_name(traw, cm, kw, stbl);
                let arity = xar_proper_list_len(tparams);
                let ta_key = concat(tatom, "/", arity.to_string());
                let pos_key = concat(pos_pfx, idx.to_string());
                let dup_tp = xar_erl_tparams_dup_p(tparams, HashMap::new());
                if (al_truthy(&(dup_tp)) || seen.contains_key(ta_key) || builtins.contains_key(ta_key)) {
                    xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
                } else {
                    xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, map_put(seen, ta_key, true), cons(vec![ta_key, pos_key, tparams, head(tail(tail(f))), env, tparams0], acc))
                }
            } else {
                xar_erl_collect_type_aliases_loop(rem, env, stbl, pos_pfx, nidx, builtins, seen, acc)
            }
        }
    }
}

/// Run one filtering pass over collected Erlang type aliases, retaining only those whose RHS is `erlc`-safe under `safe-set`.
pub fn xar_erl_filter_safe_once(entries: Val, stbl: Val, safe_set: Val, next_set: Val, dropped: Val) -> Val {
    if entries.is_none() {
        (next_set, dropped)
    } else {
        let e = head(entries);
        let ta_key = al_at(e, 0);
        let tparams = al_at(e, 2);
        let target = al_at(e, 3);
        let eenv = al_at(e, 4);
        let tparams0 = (if (e.len() > 5) { al_at(e, 5) } else { tparams });
        if (!safe_set.contains_key(ta_key)) {
            xar_erl_filter_safe_once(tail(entries), stbl, safe_set, next_set, dropped)
        } else {
            let tpset = (if tparams.is_none() { None } else { xar_tparam_strs_to_set(tparams, HashMap::new()) });
            let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams0);
            if al_truthy(&(xar_erl_type_safe_p(target, eenv, stbl_tp, tpset, safe_set))) {
                xar_erl_filter_safe_once(tail(entries), stbl, safe_set, map_put(next_set, ta_key, true), dropped)
            } else {
                xar_erl_filter_safe_once(tail(entries), stbl, safe_set, next_set, true)
            }
        }
    }
}

/// Compute the greatest fixed point of mutually `erlc`-safe Erlang `-type` aliases.
pub fn xar_erl_compute_safe_types(entries: Val, stbl: Val, safe_set: Val) -> Val {
    let (next_set, dropped) = xar_erl_filter_safe_once(entries, stbl, safe_set, HashMap::new(), None);
    if al_truthy(&(dropped)) {
        xar_erl_compute_safe_types(entries, stbl, next_set)
    } else {
        next_set
    }
}

/// Extract positional keys and ordered `atom/arity` export entries for all `erlc`-safe Erlang type aliases.
pub fn xar_erl_finalize_safe_types(entries: Val, safe_set: Val, safe_pos: Val, exp_acc: Val) -> Val {
    if entries.is_none() {
        (safe_pos, reverse(exp_acc))
    } else {
        let e = head(entries);
        let ta_key = al_at(e, 0);
        let pos_key = al_at(e, 1);
        if safe_set.contains_key(ta_key) {
            xar_erl_finalize_safe_types(tail(entries), safe_set, map_put(safe_pos, pos_key, true), cons(ta_key, exp_acc))
        } else {
            xar_erl_finalize_safe_types(tail(entries), safe_set, safe_pos, exp_acc)
        }
    }
}

/// Render a `(type Alias Target)` or `(type (Alias tp1 ...) Target)` form as a real Erlang `-type` attribute when `erlc`-safe, or a `%% -type` comment otherwise.
pub fn xar_erl_render_type_alias(form: Val, env: Val, stbl: Val, doc: Val, annotate: Val, pos_key: Val) -> Val {
    let (_tsym, tname_raw, tparams0) = xar_split_type_hdr(head(tail(form)));
    let (tparams, _evs) = xar_partition_tparams(tparams0);
    let target_ty = head(tail(tail(form)));
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let tatom = xar_erl_flat_fn_name(tname_raw, cm, kw, stbl);
    let tpset = (if tparams.is_none() { None } else { xar_tparam_strs_to_set(tparams, HashMap::new()) });
    let stbl_tp = xar_stbl_with_hdr_params(stbl, tpset, tparams0);
    let tvars = xar_erl_alias_tparams_vars(tparams, target_ty, None);
    let rhs = xar_erl_render_type(target_ty, env, stbl_tp, tpset);
    let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(form) } else { "" });
    let spos = (if stbl.is_none() { None } else { stbl.get("__erl_safe_pos") });
    let pfx = (if ((!spos.is_none()) && spos.contains_key(pos_key)) { "-type " } else { "%% -type " });
    concat(ann, doc, pfx, tatom, "(", string_join(tvars, ", "), ") :: ", rhs, ".\n\n")
}

/// Apply (import ...) to Erlang env
pub fn xar_erl_env_apply_import(env: Val, f: Val, stbl: Val) -> Val {
    if (!(pairp(tail(f)) && symbolp(head(tail(f))))) {
        env
    } else {
        let tm = string_downcase(head(tail(f)).to_string());
        let (has_al, alias, has_on, onlys) = xar_parse_import_opts(tail(tail(f)), None, None, None, None);
        let apfx = (if al_truthy(&(has_al)) { string_downcase(alias.to_string()) } else { tm });
        let al1 = map_put(xar_erl_env_aliases(env), apfx, tm);
        let uq0 = xar_erl_env_unqual(env);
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
        xar_erl_env_with_mod(env, xar_erl_env_curmod(env), al1, uq1)
    }
}

/// Top-level walk collecting records, type specs, functions, and stray expressions with positional docblocks and recursive `pos-pfx` keys.
pub fn xar_erl_render_forms_loop(forms: Val, env: Val, stbl: Val, docs: Val, doc_pfx: Val, pos_pfx: Val, idx: Val, annotate: Val, rec_acc: Val, type_acc: Val, fn_acc: Val, top_acc: Val) -> Val {
    if forms.is_none() {
        (rec_acc, type_acc, fn_acc, top_acc)
    } else {
        let f = head(forms);
        let rem = tail(forms);
        let nidx = al_wrap((idx + 1));
        if (!(pairp(f) && symbolp(head(f)))) {
            xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, cons(f, top_acc))
        } else {
            let hn = head(f).to_string();
            let flen = xar_proper_list_len(f);
            let doc = xar_render_docblock_for(f, docs, doc_pfx, idx, "erl");
            if ((flen >= 3) &&
                ((((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                        al_truthy(&(xar_fn_hdr_p(head(tail(f)))))) ||
                    ((hn == "defmacro") && symbolp(head(tail(f)))))) {
                let code = xar_erl_render_defun(f, xar_str_eq2(hn, "def-", "defun-local"), (hn == "defmacro"), env, stbl, doc, annotate);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            } else if (al_truthy(&(xar_str_eq2(hn, "struct", "defstruct"))) &&
                (flen >= 2) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let (rdecl, hcode, funs2) = xar_erl_render_struct(f, env, stbl, doc, annotate);
                let env2 = xar_erl_env_make(xar_erl_env_rmap(env), xar_erl_env_used(env), xar_erl_env_kw(env), xar_erl_env_curmod(env), xar_erl_env_aliases(env), xar_erl_env_unqual(env), funs2, xar_erl_env_vars(env));
                xar_erl_render_forms_loop(rem, env2, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, cons(rdecl, rec_acc), type_acc, (if (hcode.len() == 0) { fn_acc } else { cons(hcode, fn_acc) }), top_acc)
            } else if ((hn == "data") &&
                (flen >= 2) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let tdecl = xar_erl_render_data(f, env, stbl, doc, annotate);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, cons(tdecl, type_acc), fn_acc, top_acc)
            } else if ((hn == "type") &&
                (flen >= 3) &&
                (symbolp(head(tail(f))) || (pairp(head(tail(f))) && symbolp(head(head(tail(f))))))) {
                let tdecl = xar_erl_render_type_alias(f, env, stbl, doc, annotate, concat(pos_pfx, idx.to_string()));
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, cons(tdecl, type_acc), fn_acc, top_acc)
            } else if ((hn == "defvar") && (flen >= 2) && symbolp(head(tail(f)))) {
                let raw = head(tail(f)).to_string();
                let kw = xar_erl_env_kw(env);
                let cm = xar_erl_env_curmod(env);
                let vfn = xar_erl_flat_fn_name(raw, cm, kw, stbl);
                let init = (if (flen >= 3) { head(tail(tail(f))) } else { None });
                let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(f) } else { "" });
                let (istr, _u) = xar_erl_expr(init, env, stbl, true, 1);
                let code = concat(ann, vfn, "() ->\n    ", istr, ".\n\n");
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            } else if al_truthy(&(xar_trait_form_p(f))) {
                let tdecl = xar_erl_render_trait(f, env, stbl, doc, annotate);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, cons(tdecl, type_acc), fn_acc, top_acc)
            } else if al_truthy(&(xar_impl_form_p(f))) {
                let code = xar_erl_render_impl(f, env, stbl, doc, annotate);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            } else if (hn == "export") {
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, top_acc)
            } else if (hn == "extern-c") {
                let code = concat(doc, xar_render_extern_c(f, xar_env_empty_s("erl", stbl), "erl"));
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            } else if (hn == "export-c") {
                let code = concat(doc, xar_render_export_c(f, xar_env_empty_s("erl", stbl), "erl"));
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, cons(code, fn_acc), top_acc)
            } else if (hn == "import") {
                let env2 = xar_erl_env_apply_import(env, f, stbl);
                xar_erl_render_forms_loop(rem, env2, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, top_acc)
            } else if ((hn == "module") && (flen >= 2) && symbolp(head(tail(f)))) {
                let mraw = head(tail(f)).to_string();
                let mlow = string_downcase(mraw);
                let cpfx = (if (doc_pfx == "t:") { concat("m:", idx.to_string(), ":") } else { "" });
                let pcpfx = if (pos_pfx == "t:") {
                    concat("m:", idx.to_string(), ":")
                } else {
                    concat(pos_pfx, idx.to_string(), ":")
                };
                let mhdr = concat(doc, "% module ", xar_sanitize_comment(mraw, None), "\n\n");
                let menv = xar_erl_env_with_mod(env, mlow, HashMap::new(), HashMap::new());
                let (r1, t1, f1, top1) = xar_erl_render_forms_loop(tail(tail(f)), menv, stbl, docs, cpfx, pcpfx, 0, annotate, rec_acc, type_acc, cons(mhdr, fn_acc), top_acc);
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, r1, t1, f1, top1)
            } else {
                xar_erl_render_forms_loop(rem, env, stbl, docs, doc_pfx, pos_pfx, nidx, annotate, rec_acc, type_acc, fn_acc, cons(f, top_acc))
            }
        }
    }
}

/// Scan rendered Erlang code for referenced `al_*` helpers and close transitive helper dependencies (`al_assert` -> `al_truthy`, `al_f64` -> `al_int`).
pub fn xar_erl_helpers_used(body: Val) -> Val {
    let u0 = xar_list_to_set(xar_helpers_used_loop(xar_erl_helper_names(), body, None));
    let u1 = (if u0.contains_key("al_assert") { map_put(u0, "al_truthy", true) } else { u0 });
    let u2 = (if u1.contains_key("al_f64") { map_put(u1, "al_int", true) } else { u1 });
    u2
}

/// Emit minimal Erlang definitions for only the `al_*` Alien semantics helper functions referenced in the rendered module.
pub fn xar_erl_render_helpers(body: Val) -> Val {
    let used = xar_erl_helpers_used(body);
    if map_keys(used).is_none() {
        ""
    } else {
        concat("%% Alien semantics helpers\n\n", xar_cge_m_prelude(
            used,
            "al_truthy"(
                "al_truthy(nil) -> false;\n",
                "al_truthy(false) -> false;\n",
                "al_truthy(_) -> true.\n\n"
            ),
            "al_assert"(
                "al_assert(Cond, Kind) ->\n",
                "    case al_truthy(Cond) of\n",
                "        true -> ok;\n",
                "        false -> erlang:error({contract_failed, Kind})\n",
                "    end.\n\n"
            ),
            "al_div"(
                "al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n",
                "    Q = A div B,\n",
                "    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of\n",
                "        true -> Q - 1;\n",
                "        false -> Q\n",
                "    end;\n",
                "al_div(A, B) when is_float(A), is_float(B) ->\n",
                "    A / B.\n\n"
            ),
            "al_mod"(
                "al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->\n",
                "    M = A rem B,\n",
                "    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of\n",
                "        true -> M + B;\n",
                "        false -> M\n",
                "    end.\n\n"
            ),
            "al_wrap"(
                "al_wrap(X) when is_integer(X) ->\n",
                "    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).\n\n"
            ),
            "al_equal"("al_equal(A, B) -> A =:= B.\n\n"),
            "al_eq"("al_eq(A, B) -> A =:= B.\n\n"),
            "al_vec"("al_vec(Xs) -> {al_vec, Xs}.\n\n"),
            "al_at"(
                "al_at(nil, _) -> nil;\n",
                "al_at({al_vec, L}, I) ->\n",
                "    Len = length(L),\n",
                "    K = case I < 0 of true -> Len + I; false -> I end,\n",
                "    lists:nth(K + 1, L);\n",
                "al_at(L, I) when is_list(L) ->\n",
                "    Len = length(L),\n",
                "    K = case I < 0 of true -> Len + I; false -> I end,\n",
                "    lists:nth(K + 1, L).\n\n"
            ),
            "al_map_get_or"(
                "al_map_get_or(M, K, D) when is_map(M) ->\n",
                "    case maps:find(K, M) of\n",
                "        {ok, V} -> V;\n",
                "        error -> D\n",
                "    end;\n",
                "al_map_get_or(_, _, _) -> erlang:error(badarg).\n\n"
            ),
            "al_vec_get_or"(
                "al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->\n",
                "    Len = length(L),\n",
                "    K = case I < 0 of true -> Len + I; false -> I end,\n",
                "    case K >= 0 andalso K < Len of\n",
                "        true -> lists:nth(K + 1, L);\n",
                "        false -> D\n",
                "    end;\n",
                "al_vec_get_or(_, _, _) -> erlang:error(badarg).\n\n"
            ),
            "al_list_head_or"(
                "al_list_head_or(nil, D) -> D;\n",
                "al_list_head_or([], D) -> D;\n",
                "al_list_head_or([H | _], _) -> H;\n",
                "al_list_head_or(_, _) -> erlang:error(badarg).\n\n"
            ),
            "al_try_parse_lisp"(
                "al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);\n",
                "al_try_parse_lisp(_) -> erlang:error(badarg).\n\n"
            ),
            "al_put"(
                "al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);\n",
                "al_put({al_vec, L}, I, V) ->\n",
                "    Len = length(L),\n",
                "    K = case I < 0 of true -> Len + I; false -> I end,\n",
                "    {Prefix, [_ | Suffix]} = lists:split(K, L),\n",
                "    {al_vec, Prefix ++ [V | Suffix]}.\n\n"
            ),
            "al_len"(
                "al_len(nil) -> 0;\n",
                "al_len({al_vec, L}) -> length(L);\n",
                "al_len(M) when is_map(M) -> map_size(M);\n",
                "al_len(L) when is_list(L) -> length(L);\n",
                "al_len(B) when is_binary(B) -> byte_size(B).\n\n"
            ),
            "al_sub"(
                "al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};\n",
                "al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).\n\n"
            ),
            "al_nth"(
                "al_nth(I, L) when is_list(L), I >= 0 ->\n",
                "    case I < length(L) of\n",
                "        true -> lists:nth(I + 1, L);\n",
                "        false -> nil\n",
                "    end;\n",
                "al_nth(_, _) -> nil.\n\n"
            ),
            "al_cons"("al_cons(H, nil) -> [H];\n", "al_cons(H, T) -> [H | T].\n\n"),
            "al_car"("al_car([H | _]) -> H;\n", "al_car(_) -> nil.\n\n"),
            "al_cdr"("al_cdr([_ | T]) -> T;\n", "al_cdr(_) -> nil.\n\n"),
            "al_str"(
                "al_str(X) when is_integer(X) -> integer_to_list(X);\n",
                "al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);\n",
                "al_str(X) when is_atom(X) -> atom_to_list(X);\n",
                "al_str(X) when is_list(X) -> X;\n",
                "al_str(X) -> lists:flatten(io_lib:format(\"~p\", [X])).\n\n"
            ),
            "al_int"(
                "al_int(X) when is_integer(X) -> X;\n",
                "al_int(X) when is_float(X) -> trunc(X);\n",
                "al_int(S) when is_list(S) ->\n",
                "    case string:to_integer(string:trim(S, leading)) of\n",
                "        {N, _} when is_integer(N) -> N;\n",
                "        _ -> 0\n",
                "    end.\n\n"
            ),
            "al_f64"(
                "al_f64(X) when is_float(X) -> X;\n",
                "al_f64(X) when is_integer(X) ->\n",
                "    try float(X)\n",
                "    catch\n",
                "        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;\n",
                "        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end\n",
                "    end;\n",
                "al_f64(S) when is_list(S) ->\n",
                "    case string:to_float(S) of\n",
                "        {F, _} when is_float(F) -> F;\n",
                "        _ -> al_f64(al_int(S))\n",
                "    end.\n\n"
            ),
            "al_sym"("al_sym(S) when is_list(S) -> list_to_atom(S);\n", "al_sym(A) when is_atom(A) -> A.\n\n"),
            "al_vec_sum"(
                "al_vec_sum({al_vec, L}) -> lists:sum(L);\n",
                "al_vec_sum(L) when is_list(L) -> lists:sum(L).\n\n"
            ),
            "al_apply"("al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).\n\n"),
            "al_future"(
                "al_future(Thunk) ->\n",
                "    Ref = make_ref(),\n",
                "    Parent = self(),\n",
                "    spawn(fun() -> Parent ! {Ref, Thunk()} end),\n",
                "    {al_future, Ref}.\n\n"
            ),
            "al_force"("al_force({al_future, Ref}) ->\n", "    receive {Ref, Val} -> Val end.\n\n"),
            "al_try"(
                "al_try(Thunk) ->\n",
                "    try {al_vec, [ok, Thunk()]}\n",
                "    catch _:Reason -> {al_vec, [err, Reason]}\n",
                "    end.\n\n"
            ),
            "al_while"(
                "al_while(Cond, Body) ->\n",
                "    case Cond() of\n",
                "        true -> Body(), al_while(Cond, Body);\n",
                "        false -> nil\n",
                "    end.\n\n"
            ),
            "al_pairp"("al_pairp([_ | _]) -> true;\n", "al_pairp(_) -> false.\n\n"),
            "al_null"("al_null(nil) -> true;\n", "al_null([]) -> true;\n", "al_null(_) -> false.\n\n"),
            "al_vecp"("al_vecp({al_vec, _}) -> true;\n", "al_vecp(_) -> false.\n\n"),
            "al_futurep"("al_futurep({al_future, _}) -> true;\n", "al_futurep(_) -> false.\n\n")
        ))
    }
}

/// Render the parameter types of a trait method header for an Erlang callback comment.
pub fn xar_erl_trait_ptys(params: Val, env: Val, stbl: Val, tpset: Val, acc: XarStrlist) -> String {
    if (!pairp(params)) {
        string_join(reverse(acc), ", ")
    } else {
        let (_ps, has_ty, ty) = xar_split_typed_item(head(params));
        xar_erl_trait_ptys(tail(params), env, stbl, tpset, cons((if al_truthy(&(has_ty)) { xar_erl_render_type(ty, env, stbl, tpset) } else { "any()" }), acc))
    }
}

/// Emit one `-callback` comment per trait method, the Erlang reading of the contract each impl meets.
pub fn xar_erl_trait_callbacks(ms: Val, env: Val, stbl: Val, kw: Val, tpset: Val, acc: XarStrlist) -> String {
    if ms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let (mraw, params, has_ret, ret) = xar_trait_method_parts(head(ms));
        xar_erl_trait_callbacks(tail(ms), env, stbl, kw, tpset, cons(
            concat("% -callback ", xar_erl_flat_fn_name(mraw, xar_erl_env_curmod(env), kw, stbl), "(", xar_erl_trait_ptys(params, env, stbl, tpset, None), ") -> ", (if al_truthy(&(has_ret)) { xar_erl_render_type(ret, env, stbl, tpset) } else { "any()" }), ".\n"),
            acc
        ))
    }
}

/// Render a Wave-T9C trait in Erlang: a commented callback block with supertrait and default notes,
/// since the dispatch itself is resolved before any Erlang code exists.
pub fn xar_erl_render_trait(f: Val, env: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (traw, tyvar) = xar_trait_hdr(f);
    let kw = xar_erl_env_kw(env);
    let cm = xar_erl_env_curmod(env);
    let tkey = xar_resolve_trait_key_raw(traw, cm, xar_erl_env_aliases(env), xar_erl_env_unqual(env), stbl);
    let tbase = al_map_get_or(stbl, concat("__trait_pascal_", tkey), xar_key_base(tkey));
    let tname = if ((!cm.is_none()) && (!(al_truthy(&(xar_erl_is_single_mod_p(cm, stbl)))))) {
        concat(xar_erl_mod_atom(cm, kw), "__", tbase)
    } else {
        tbase
    };
    let tpset = (if (tyvar == "") { None } else { xar_tparam_strs_to_set(vec![tyvar], HashMap::new()) });
    let stbl_tp = xar_stbl_with_tpset(stbl, tpset);
    let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(f) } else { "" });
    concat(doc, ann, "% ", xar_sanitize_comment(xar_trait_note(tname), None), "\n", xar_erl_trait_supers_note(f, tname, stbl), xar_erl_trait_callbacks(xar_trait_methods(f), env, stbl_tp, kw, tpset, None), xar_erl_trait_defaults_note(f, kw, stbl), "\n")
}

/// Comment recording a trait's supertraits: every impl of the trait also implements each of them.
pub fn xar_erl_trait_supers_note(f: Val, tname: String, stbl: Val) -> String {
    let sups = xar_map_list(
        xar_trait_super_raws(f),
        (|r| {
            al_map_get_or(stbl, concat("__trait_pascal_", string_downcase(r)), r)
        })
    );
    if sups.is_none() {
        ""
    } else {
        concat("% Supertraits: ", string_join(sups, ", "), " (every ", tname, " impl also implements each).\n")
    }
}

/// Comment marking a trait's default methods as optional callbacks and naming the shared default
/// function an impl that omits one falls back to.
pub fn xar_erl_trait_defaults_note(f: Val, kw: Val, stbl: Val) -> String {
    let ds = xar_trait_defaults(f);
    if ds.is_none() {
        ""
    } else {
        let (traw, _tv) = xar_trait_hdr(f);
        let tlow = string_downcase(traw);
        let arity = (|d| {
            (xar_proper_list_len(xar_strip_rest_marker(head(tail(tail(d))), None))).to_string()
        });
        let opts = xar_map_list(
            ds,
            (|d| {
                concat(xar_erl_flat_fn_name(head(tail(d)).to_string(), None, kw, stbl), "/", arity(d))
            })
        );
        let dfl = xar_map_list(
            ds,
            (|d| {
                concat(xar_erl_flat_fn_name((xar_trait_default_ref(f, string_downcase(head(tail(d)).to_string()))).to_string(), None, kw, stbl), "/", arity(d))
            })
        );
        concat("% -optional_callbacks([", string_join(opts, ", "), "]).\n", "% Defaults: an impl omitting a method falls back to ", string_join(dfl, ", "), ".\n")
    }
}

/// Append an Erlang first-element guard on `{al_vec, L}` containers so `(vec i64 4)` and
/// `(f64-vec 4)` stay disjoint regardless of impl declaration order.
pub fn xar_erl_vec_elem_guard(base: String, vn: String, elem: String) -> String {
    if (elem == "f64") {
        concat(base, ", (element(2, ", vn, ") =:= [] orelse is_float(hd(element(2, ", vn, "))))")
    } else if (elem == "i64") {
        concat(base, ", (element(2, ", vn, ") =:= [] orelse is_integer(hd(element(2, ", vn, "))))")
    } else if (elem == "bool") {
        concat(base, ", (element(2, ", vn, ") =:= [] orelse is_boolean(hd(element(2, ", vn, "))) orelse hd(element(2, ", vn, ")) =:= nil)")
    } else if (elem == "str") {
        concat(base, ", (element(2, ", vn, ") =:= [] orelse is_list(hd(element(2, ", vn, "))))")
    } else {
        base
    }
}

/// Resolve a concrete impl type head label (`point`, `color`, `m/color`) to its canonical struct or
/// ADT key in `stbl` using Erlang's module scope, aliases, and unqualified imports.
pub fn xar_erl_impl_resolve_tkey(tlab: String, env: Val, stbl: Val) -> Val {
    if (stbl.is_none() || (tlab.len() == 0)) {
        None
    } else {
        let n = tlab.len();
        let sl = xar_last_slash_loop(tlab, 0, n, -1);
        if ((sl > 0) && (al_wrap((sl + 1)) < n)) {
            let pfx = string_downcase((&tlab[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let meml = string_downcase((&tlab[al_wrap((sl + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let al = (if env.is_none() { None } else { xar_erl_env_aliases(env) });
            let tm = (if al.is_none() { pfx } else { al_map_get_or(al, pfx, pfx) });
            let qk = concat(tm, "/", meml);
            if (stbl.contains_key(concat("__is_struct_", qk)) || stbl.contains_key(concat("__adt_vraws_", qk))) {
                qk
            } else {
                None
            }
        } else {
            let cm = (if env.is_none() { None } else { xar_erl_env_curmod(env) });
            let uq = (if env.is_none() { None } else { xar_erl_env_unqual(env) });
            let tm = (if uq.is_none() { None } else { uq.get(tlab) });
            let ck = (if cm.is_none() { None } else { concat(cm, "/", tlab) });
            let uk = (if tm.is_none() { None } else { concat(tm, "/", tlab) });
            if ((!ck.is_none()) &&
                (stbl.contains_key(concat("__is_struct_", ck)) || stbl.contains_key(concat("__adt_vraws_", ck)))) {
                ck
            } else if ((!uk.is_none()) &&
                (stbl.contains_key(concat("__is_struct_", uk)) || stbl.contains_key(concat("__adt_vraws_", uk)))) {
                uk
            } else if (stbl.contains_key(concat("__is_struct_", tlab)) ||
                stbl.contains_key(concat("__adt_vraws_", tlab))) {
                tlab
            } else {
                None
            }
        }
    }
}

/// Build `element(1, X) =:= <tag>` disjuncts for every variant of an Erlang ADT tuple guard.
pub fn xar_erl_adt_tag_checks(vraws: Val, vn: String, kw: Val, acc: Val) -> Val {
    if (!pairp(vraws)) {
        reverse(acc)
    } else {
        let tag = xar_erl_adt_tag(head(vraws), kw);
        xar_erl_adt_tag_checks(tail(vraws), vn, kw, cons(concat("element(1, ", vn, ") =:= ", tag), acc))
    }
}

/// Compute the Erlang record atom for a resolved struct key (`point` or `m/point`).
pub fn xar_erl_struct_key_atom(tkey: String, kw: Val, stbl: Val) -> String {
    let sl = xar_last_slash_loop(tkey, 0, tkey.len(), -1);
    if ((sl > 0) &&
        (al_wrap((sl + 1)) < tkey.len()) &&
        al_truthy(&(xar_mod_has_type_p(
            (&tkey[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            (&tkey[al_wrap((sl + 1))..tkey.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            stbl
        )))) {
        xar_erl_flat_fn_name((&tkey[al_wrap((sl + 1))..tkey.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&tkey[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), kw, stbl)
    } else {
        xar_erl_flat_fn_name(tkey, None, kw, stbl)
    }
}

/// Erlang guard testing one impl's concrete type (including primitives, nil-inclusive booleans,
/// non-boolean symbols, structs, ADTs, `{al_vec, L}` vectors, and length-indexed vectors), or `""`
/// when the type has no cheap guard and becomes the catch-all.
pub fn xar_erl_type_guard(ty: Val, vn: String, env: Val, stbl: Val) -> String {
    let tlab = xar_ty_head_label(ty);
    let vlen = xar_ty_sized_len(ty);
    let elem = xar_ty_elem_head(ty);
    let kw = (if env.is_none() { None } else { xar_erl_env_kw(env) });
    let tkey = xar_erl_impl_resolve_tkey(tlab, env, stbl);
    let vraws = (if tkey.is_none() { None } else { stbl.get(concat("__adt_vraws_", tkey)) });
    let is_struct = ((!tkey.is_none()) && stbl.contains_key(concat("__is_struct_", tkey)));
    if al_truthy(&(xar_str_eq2(tlab, "i64", "int"))) {
        concat("is_integer(", vn, ")")
    } else if al_truthy(&(xar_str_eq2(tlab, "num", "number"))) {
        concat("is_number(", vn, ")")
    } else if (tlab == "f64") {
        concat("is_float(", vn, ")")
    } else if (tlab == "bool") {
        concat("(is_boolean(", vn, ") orelse ", vn, " =:= nil)")
    } else if ((tlab == "f64-vec") || (tlab == "f32-vec")) {
        let base = concat("is_tuple(", vn, "), tuple_size(", vn, ") =:= 2, element(1, ", vn, ") =:= al_vec, is_list(element(2, ", vn, "))");
        let lchk = (if (vlen >= 0) { concat(", length(element(2, ", vn, ")) =:= ", vlen.to_string()) } else { "" });
        xar_erl_vec_elem_guard(concat(base, lchk), vn, "f64")
    } else if ((tlab == "i64-vec") || (tlab == "i32-vec") || (tlab == "u8-vec")) {
        let base = concat("is_tuple(", vn, "), tuple_size(", vn, ") =:= 2, element(1, ", vn, ") =:= al_vec, is_list(element(2, ", vn, "))");
        let lchk = (if (vlen >= 0) { concat(", length(element(2, ", vn, ")) =:= ", vlen.to_string()) } else { "" });
        xar_erl_vec_elem_guard(concat(base, lchk), vn, "i64")
    } else if ((tlab == "vec") || (tlab == "pvec")) {
        let base = concat("is_tuple(", vn, "), tuple_size(", vn, ") =:= 2, element(1, ", vn, ") =:= al_vec, is_list(element(2, ", vn, "))");
        let lchk = (if (vlen >= 0) { concat(", length(element(2, ", vn, ")) =:= ", vlen.to_string()) } else { "" });
        xar_erl_vec_elem_guard(concat(base, lchk), vn, elem)
    } else if ((tlab == "str") || (tlab == "list")) {
        concat("is_list(", vn, ")")
    } else if (tlab == "sym") {
        concat("is_atom(", vn, ") andalso not is_boolean(", vn, ") andalso ", vn, " =/= nil")
    } else if (tlab == "map") {
        concat("is_map(", vn, ")")
    } else if al_truthy(&(is_struct)) {
        let rname = xar_erl_struct_key_atom(tkey, kw, stbl);
        concat("is_tuple(", vn, "), tuple_size(", vn, ") >= 1, element(1, ", vn, ") =:= ", rname)
    } else if (!vraws.is_none()) {
        let chks = xar_erl_adt_tag_checks(vraws, vn, kw, None);
        if chks.is_none() {
            ""
        } else if tail(chks).is_none() {
            concat("is_tuple(", vn, "), tuple_size(", vn, ") >= 1, ", head(chks))
        } else {
            concat("is_tuple(", vn, "), tuple_size(", vn, ") >= 1, (", string_join(chks, " orelse "), ")")
        }
    } else {
        ""
    }
}

/// Split Erlang impl records into those with a guard and those without, resolving each impl's target
/// type in its own module scope so the unguarded catch-all lands last.
pub fn xar_erl_split_guarded(recs: Val, vn: String, env: Val, stbl: Val, acc_g: Val, acc_u: Val) -> Val {
    if recs.is_none() {
        (reverse(acc_g), reverse(acc_u))
    } else {
        let rec = head(recs);
        let ienv = xar_erl_env_with_mod(env, xar_impl_rec_mod(rec), xar_impl_rec_al(rec), xar_impl_rec_uq(rec));
        let (_tr, ty) = xar_impl_hdr(xar_impl_rec_form(rec));
        if ((xar_erl_type_guard(ty, vn, ienv, stbl)).len() == 0) {
            xar_erl_split_guarded(tail(recs), vn, env, stbl, acc_g, cons(rec, acc_u))
        } else {
            xar_erl_split_guarded(tail(recs), vn, env, stbl, cons(rec, acc_g), acc_u)
        }
    }
}

/// Order Erlang dispatch impl records: every guarded clause first (a `num` impl after the `int`/`i64`/`f64`
/// impls it subsumes), then the single catch-all clause.
pub fn xar_erl_order_impls(recs: Val, vn: String, env: Val, stbl: Val) -> Val {
    let (g, u) = xar_erl_split_guarded(recs, vn, env, stbl, None, None);
    let g2 = xar_num_impls_last(
        g,
        (|r| {
            let (_tr, ty) = xar_impl_hdr(xar_impl_rec_form(r));
            xar_ty_head_label(ty)
        })
    );
    if u.is_none() {
        g2
    } else {
        xar_append_fast(g2, vec![head(u)])
    }
}

/// Erlang variable names of a parameter list, the arguments a dispatch clause threads through.
pub fn xar_erl_param_vars(params: Val, acc: XarStrlist) -> XarStrlist {
    if (!pairp(params)) {
        reverse(acc)
    } else {
        let (psym, _ht, _ty) = xar_split_typed_item(head(params));
        xar_erl_param_vars(tail(params), cons(xar_erl_var_base(psym.to_string()), acc))
    }
}

/// Emit the guarded clauses of an Erlang trait-method dispatcher, resolving each impl record's guard
/// and helper function in that impl's own module scope.
pub fn xar_erl_dispatch_clauses(nm: String, tkey: String, mlow: String, recs: Val, vars: XarStrlist, vn: String, env: Val, kw: Val, stbl: Val, acc: XarStrlist) -> String {
    if recs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let rec = head(recs);
        let f = xar_impl_rec_form(rec);
        let imod = xar_impl_rec_mod(rec);
        let ienv = xar_erl_env_with_mod(env, imod, xar_impl_rec_al(rec), xar_impl_rec_uq(rec));
        let (_traw, ty) = xar_impl_hdr(f);
        let last = tail(recs).is_none();
        let g = (if al_truthy(&(last)) { "" } else { xar_erl_type_guard(ty, vn, ienv, stbl) });
        let call = concat(xar_erl_flat_fn_name(concat(xar_impl_base_raw_in(tkey, imod, ty), "-", mlow), imod, kw, stbl), "(", string_join(vars, ", "), ")");
        let head_2 = concat(nm, "(", string_join(vars, ", "), ")", (if (g.len() == 0) { "" } else { concat(" when ", g) }), " ->\n    ", call, (if al_truthy(&(last)) { ".\n\n" } else { ";\n" }));
        xar_erl_dispatch_clauses(nm, tkey, mlow, tail(recs), vars, vn, env, kw, stbl, cons(head_2, acc))
    }
}

/// Render the Erlang dispatchers of a trait's multi-impl methods under the trait's declaring module.
pub fn xar_erl_trait_dispatchers(mlows: Val, tkey: String, recs: Val, env: Val, stbl: Val, acc: XarStrlist) -> String {
    if mlows.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let mlow = head(mlows);
        let tmod = xar_key_mod(tkey);
        let kw = xar_erl_env_kw(env);
        let defs = xar_filter(
            recs,
            (|r| {
                xar_impl_has_member_p(xar_impl_rec_form(r), mlow)
            })
        );
        xar_erl_trait_dispatchers(tail(mlows), tkey, recs, env, stbl, if (defs.is_none() ||
                tail(defs).is_none() ||
                (!(al_truthy(&(xar_trait_owns_method_p(tkey, mlow, stbl)))))) {
            acc
        } else {
            {
                let d = head(xar_filter(
                    xar_impl_members(xar_impl_rec_form(head(defs))),
                    (|m| {
                        (string_downcase(xar_impl_member_name(m)) == mlow)
                    })
                ));
                let (params, _hr, _rt) = xar_def_sig_parts(d);
                let vars = xar_erl_param_vars(params, None);
                let didx = xar_trait_dispatch_idx(mlow, xar_trait_form_of(tkey, stbl));
                let vn = (if ((didx < 0) || (didx >= xar_proper_list_len(vars))) { "" } else { nth(didx, vars) });
                let ordered = (if (vn == "") { vec![head(defs)] } else { xar_erl_order_impls(defs, vn, env, stbl) });
                cons(
                    concat("% ", xar_sanitize_comment(
                        concat("Alien resolves trait method ", mlow, " statically; this view dispatches on the implementing argument."),
                        None
                    ), "\n", xar_erl_dispatch_clauses(xar_erl_flat_fn_name(mlow, tmod, kw, stbl), tkey, mlow, ordered, vars, (if (vn == "") { (if vars.is_none() { "X" } else { head(vars) }) } else { vn }), env, kw, stbl, None)),
                    acc
                )
            }
        })
    }
}

/// Render every definition one impl expands to with the ordinary Erlang function renderer.
pub fn xar_erl_render_impl_defs(ds: Val, env: Val, stbl: Val, annotate: Val, acc: XarStrlist) -> String {
    if ds.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xar_erl_render_impl_defs(tail(ds), env, stbl, annotate, cons(
            xar_erl_render_defun(head(ds), None, None, env, stbl, "", if al_truthy(&(annotate)) {
                (!(al_truthy(&(xar_erl_stub_def_p(head(ds), stbl)))))
            } else {
                None
            }),
            acc
        ))
    }
}

/// True when an expanded impl member is a synthesized default stub (named after one of its impl's
/// inherited defaults), which `--annotate` must not present as user source.
pub fn xar_erl_stub_def_p(d: Val, stbl: Val) -> bool {
    let nm = string_downcase(xar_impl_member_name(d));
    al_map_get_or((if stbl.is_none() { HashMap::new() } else { stbl }), concat("__stub_def_", nm), None)
}

/// Render a Wave-T9C impl in Erlang: the per-impl functions in their own module plus, at the trait's
/// last impl, the monomorphic forwarders under the trait's declaring module.
pub fn xar_erl_render_impl(f: Val, env: Val, stbl: Val, doc: Val, annotate: Val) -> Val {
    let (traw, ty) = xar_impl_hdr(f);
    let cm = xar_erl_env_curmod(env);
    let kw = xar_erl_env_kw(env);
    let tkey = xar_resolve_trait_key_raw(traw, cm, xar_erl_env_aliases(env), xar_erl_env_unqual(env), stbl);
    let tmod = xar_key_mod(tkey);
    let tbase = al_map_get_or(stbl, concat("__trait_pascal_", tkey), xar_key_base(tkey));
    let tname = if ((!tmod.is_none()) && (!(al_truthy(&(xar_erl_is_single_mod_p(tmod, stbl)))))) {
        concat(xar_erl_mod_atom(tmod, kw), "__", tbase)
    } else {
        tbase
    };
    let recs = xar_trait_impl_recs(tkey, stbl);
    let impls = xar_trait_impls(tkey, stbl);
    let is_last = xar_impl_is_last_rec_p(f, cm, recs);
    let ann = (if al_truthy(&(annotate)) { xar_erl_annotate_line(f) } else { "" });
    let mems = xar_impl_renamed_members_in(f, tkey, cm);
    let fwds = (if al_truthy(&(is_last)) { xar_trait_forwarder_defs(tkey, stbl) } else { None });
    let fwd_env = xar_erl_env_with_mod(env, tmod, xar_erl_env_aliases(env), xar_erl_env_unqual(env));
    let disp = if al_truthy(&(is_last)) {
        xar_erl_trait_dispatchers(xar_trait_method_lows(xar_trait_form_of(tkey, stbl), impls), tkey, recs, env, stbl, None)
    } else {
        ""
    };
    concat(doc, ann, "% ", xar_sanitize_comment(concat("Alien impl (", tname, " ", xar_ty_expr_label(ty), ")"), None), "\n", xar_erl_render_impl_defs(mems, env, stbl, annotate, None), xar_erl_render_impl_defs(fwds, fwd_env, stbl, annotate, None), disp)
}

/// Full Erlang rendering pipeline combining the Wave-T11 preparation, prescan, injective mangling,
/// single-module naming, records, functions, `al_toplevel/0`, and selective (and checked `num`) helpers.
pub fn xar_render_erl_program_docs(forms0: Val, annotate: Val, cases: Val, docs: Val) -> Val {
    let r = {
        let (forms, info) = xar_t11_prepare(forms0, "erl");
        let stats = xar_prescan_with_cases(forms, cases);
        let df = al_at(stats, 0);
        let st = al_at(stats, 1);
        let ef = al_at(stats, 2);
        let kw = xar_erl_build_mangle(forms, al_at(stats, 7));
        let smod = xar_erl_single_mod(forms);
        let stbl0 = map_put(al_at(stats, 7), "__kw_erl", kw);
        let stbl = (if smod.is_none() { stbl0 } else { map_put(stbl0, "__erl_single_mod", smod) });
        let mod_name = (if smod.is_none() { "alien_mod" } else { xar_erl_mod_atom(smod, kw) });
        let eff = xar_format_effects(stats);
        let banner = concat("% [Alien pure view (erlang) | ", df.to_string(), " fns, ", st.to_string(), " structs | ", ef.to_string(), " effectful]\n", (if eff.is_none() { "" } else { concat("% effects: ", eff, "\n") }));
        let (funs, vars, exps) = xar_erl_collect_funs_loop(forms, None, xar_mod_ctx_empty(None), kw, stbl, HashMap::new(), HashMap::new(), None, HashMap::new());
        let env0 = xar_erl_env_make(HashMap::new(), HashMap::new(), kw, None, HashMap::new(), HashMap::new(), funs, vars);
        let (ta_entries, ta_seen) = xar_erl_collect_type_aliases_loop(forms, env0, stbl, "t:", 0, xar_erl_builtin_type_set(), HashMap::new(), None);
        let safe_keys = xar_erl_compute_safe_types(ta_entries, stbl, ta_seen);
        let (safe_pos, exp_types) = xar_erl_finalize_safe_types(ta_entries, safe_keys, HashMap::new(), None);
        let stbl2 = map_put(stbl, "__erl_safe_pos", safe_pos);
        let (rec_acc, type_acc, fn_acc, top_acc) = xar_erl_render_forms_loop(forms, env0, stbl2, docs, "t:", "t:", 0, annotate, None, None, None, None);
        let top_exprs = reverse(top_acc);
        let top_fn = if top_exprs.is_none() {
            ""
        } else {
            {
                let (tb, _u) = xar_erl_render_body(top_exprs, env0, stbl2, true, 1);
                concat("al_toplevel() ->\n    ", tb, ".\n\n")
            }
        };
        let exps_all = (if top_exprs.is_none() { exps } else { xar_append_fast(exps, vec!["al_toplevel/0"]) });
        let exp_type_line = if exp_types.is_none() {
            ""
        } else {
            concat("-export_type([", string_join(exp_types, ", "), "]).\n")
        };
        let mod_hdr = concat("-module(", mod_name, ").\n", if exps_all.is_none() {
            "-export([]).\n"
        } else {
            concat("-export([", string_join(exps_all, ", "), "]).\n")
        }, exp_type_line, "\n");
        let rec_str = bytes_concat(reverse(rec_acc));
        let type_str = bytes_concat(reverse(type_acc));
        let fn_str = concat(bytes_concat(reverse(fn_acc)), top_fn);
        let helper_str = concat(xar_erl_render_helpers(fn_str), xar_t11_erl_num_helpers(info));
        let out = xar_go_fix_utf8(concat(banner, mod_hdr, rec_str, type_str, fn_str, helper_str));
        vec![out, df, st, ef, xar_count_lines(out)]
    };
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Render parsed Alien forms to Erlang without raw-source docblocks.
pub fn xar_render_erl_program(forms: Val, annotate: Val, cases: Val) -> Val {
    xar_render_erl_program_docs(forms, annotate, cases, HashMap::new())
}

