// [Alien pure view (rust) | 205 fns, 0 structs | 68 effectful]
// effects: sys-exec=14, spawn=2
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
pub fn xal_mac_tolower(c: i64) -> i64 {
    if ((c >= 65) && (c <= 90)) {
        al_wrap((c + 32))
    } else {
        c
    }
}

/// Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
pub fn xal_mac_delim_p(c: i64) -> bool {
    (
        (c <= 32) ||
        (
            (c == 40) ||
            ((c == 41) || ((c == 59) || ((c == 34) || ((c == 39) || ((c == 44) || (c == 96))))))
        )
    )
}

/// Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
pub fn xal_mac_skip_cmt(s: String, i: i64, n: i64) -> i64 {
    let nl = bytes_find_byte(s, i, 10);
    if (nl < 0) {
        n
    } else {
        nl
    }
}

/// Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
pub fn xal_mac_skip_str(s: String, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else {
        let c = al_at(s, i);
        if (c == 34) {
            al_wrap((i + 1))
        } else if ((c == 92) && (al_wrap((i + 1)) < n)) {
            xal_mac_skip_str(s, al_wrap((i + 2)), n)
        } else {
            xal_mac_skip_str(s, al_wrap((i + 1)), n)
        }
    }
}

/// Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
pub fn xal_mac_match_at_p(s: String, i: i64, n: i64) -> bool {
    if (al_wrap((i + 8)) <= n) {
        if (xal_mac_tolower(al_at(s, i)) == 100) {
            if (xal_mac_tolower(al_at(s, al_wrap((i + 1)))) == 101) {
                if (xal_mac_tolower(al_at(s, al_wrap((i + 2)))) == 102) {
                    if (xal_mac_tolower(al_at(s, al_wrap((i + 3)))) == 109) {
                        if (xal_mac_tolower(al_at(s, al_wrap((i + 4)))) == 97) {
                            if (xal_mac_tolower(al_at(s, al_wrap((i + 5)))) == 99) {
                                if (xal_mac_tolower(al_at(s, al_wrap((i + 6)))) == 114) {
                                    if (xal_mac_tolower(al_at(s, al_wrap((i + 7)))) == 111) {
                                        (if (al_wrap((i + 8)) == n) { true } else { xal_mac_delim_p(al_at(s, al_wrap((i + 8)))) })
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

/// Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
pub fn xal_mac_bar_unesc(c: i64) -> i64 {
    if (c == 110) {
        10
    } else if (c == 116) {
        9
    } else if (c == 114) {
        13
    } else if (c == 34) {
        34
    } else if (c == 92) {
        92
    } else {
        c
    }
}

/// Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
pub fn xal_mac_defmacro_byte(pos: i64) -> i64 {
    if (pos == 0) {
        100
    } else if (pos == 1) {
        101
    } else if (pos == 2) {
        102
    } else if (pos == 3) {
        109
    } else if (pos == 4) {
        97
    } else if (pos == 5) {
        99
    } else if (pos == 6) {
        114
    } else if (pos == 7) {
        111
    } else {
        -1
    }
}

/// Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
pub fn xal_mac_scan_bar(s: String, idx: i64, n: i64, pos: i64, ok: bool) -> (bool, i64) {
    if (idx >= n) {
        cons(None, n)
    } else {
        let c = al_at(s, idx);
        if (c == 124) {
            cons((if al_truthy(&(ok)) { (pos == 8) } else { None }), al_wrap((idx + 1)))
        } else if (c == 92) {
            if (al_wrap((idx + 1)) >= n) {
                cons(None, n)
            } else {
                let uc = xal_mac_bar_unesc(al_at(s, al_wrap((idx + 1))));
                let nok = if al_truthy(&(ok)) {
                    ((pos < 8) && (xal_mac_tolower(uc) == xal_mac_defmacro_byte(pos)))
                } else {
                    None
                };
                xal_mac_scan_bar(s, al_wrap((idx + 2)), n, al_wrap((pos + 1)), nok)
            }
        } else {
            let nok = if al_truthy(&(ok)) {
                ((pos < 8) && (xal_mac_tolower(c) == xal_mac_defmacro_byte(pos)))
            } else {
                None
            };
            xal_mac_scan_bar(s, al_wrap((idx + 1)), n, al_wrap((pos + 1)), nok)
        }
    }
}

/// Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
pub fn xal_may_have_defmacro_loop(s: String, i: i64, n: i64, prev_delim: bool) -> bool {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if (c == 59) {
            xal_may_have_defmacro_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, true)
        } else if (c == 34) {
            xal_may_have_defmacro_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, true)
        } else if (al_truthy(&(prev_delim)) && (c == 124)) {
            let res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, true);
            if al_truthy(&(head(res))) {
                true
            } else {
                xal_may_have_defmacro_loop(s, tail(res), n, true)
            }
        } else if al_truthy(&(xal_mac_delim_p(c))) {
            xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, true)
        } else if (al_truthy(&(prev_delim)) && al_truthy(&(xal_mac_match_at_p(s, i, n)))) {
            true
        } else {
            xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, None)
        }
    }
}

/// Rule out ordinary macro-free units with native byte search before the exact lexical scan.
/// A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
// local
fn xal_may_have_defmacro_p(s: Option<String>) -> bool {
    if al_truthy(&(s)) {
        if ((bytes_find_byte(s, 0, 124) >= 0) || (string_find(string_downcase(s), "defmacro", 0) >= 0)) {
            {
                let n = s.len();
                xal_may_have_defmacro_loop(s, xal_skip_shebang(s, n), n, true)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
pub fn xal_any_has_defmacro_loop_with(fstats: Val, src_map: Val) -> Val {
    if fstats.is_none() {
        (None, None)
    } else {
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let p = al_at(fs, 1);
        let h16 = al_at(fs, 4);
        let cached = (if al_truthy(&(src_map)) { src_map.get(idx) } else { None });
        let src = (if al_truthy(&(cached)) { cached } else { xal_read_matching_source(p, h16) });
        if src.is_none() {
            (None, concat("Source changed during XAO build: ", p))
        } else if al_truthy(&(xal_may_have_defmacro_p(src))) {
            (true, None)
        } else {
            xal_any_has_defmacro_loop_with(tail(fstats), src_map)
        }
    }
}

/// Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
pub fn xal_any_has_defmacro_loop(fstats: Val) -> Val {
    xal_any_has_defmacro_loop_with(fstats, None)
}

/// Read every manifest unit source (reusing in-memory src-map when present, verified against scan-time SHA-256), returning digests and sources in order.
// !caps: (!fs-ro !try)
pub fn xal_package_unit_srcs_loop_with(fstats: XalVeclist, src_map: Val, shas_rev: XalStrlist, srcs_rev: XalStrlist) -> Val {
    if fstats.is_none() {
        (reverse(shas_rev), reverse(srcs_rev), None)
    } else {
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let p = al_at(fs, 1);
        let h16 = al_at(fs, 4);
        let cached = (if al_truthy(&(src_map)) { src_map.get(idx) } else { None });
        let src = (if al_truthy(&(cached)) { cached } else { xal_read_matching_source(p, h16) });
        if src.is_none() {
            (None, None, concat("Source changed during XAO build: ", p))
        } else {
            xal_package_unit_srcs_loop_with(tail(fstats), src_map, cons(h16, shas_rev), cons(src, srcs_rev))
        }
    }
}

/// Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
// !caps: (!fs-ro !try)
pub fn xal_package_unit_srcs_loop(fstats: XalVeclist, shas_rev: XalStrlist, srcs_rev: XalStrlist) -> Val {
    xal_package_unit_srcs_loop_with(fstats, None, shas_rev, srcs_rev)
}

/// Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
pub fn xal_prelude_macro_names_loop(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && symbolp(head(it))) {
            let tag = string_downcase(head(it).to_string());
            if ((tag == "xao-pre-item") &&
                pairp(tail(it)) &&
                pairp(tail(tail(it))) &&
                tail(tail(tail(it))).is_none()) {
                let form = nth(2, it);
                if (pairp(form) &&
                    symbolp(head(form)) &&
                    (string_downcase(head(form).to_string()) == "defmacro") &&
                    pairp(tail(form)) &&
                    symbolp(nth(1, form))) {
                    xal_prelude_macro_names_loop(tail(items), map_put(acc, string_downcase((nth(1, form)).to_string()), true))
                } else {
                    xal_prelude_macro_names_loop(tail(items), acc)
                }
            } else if ((tag == "xao-pre-alias") ||
                ((tag == "xao-pre-types") && pairp(tail(it)) && tail(tail(it)).is_none()) ||
                ((tag == "xao-pre-mods") && pairp(tail(it)) && tail(tail(it)).is_none())) {
                xal_prelude_macro_names_loop(tail(items), acc)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
// !caps: !try
pub fn xal_prelude_macro_names(pre_txt: Val) -> Val {
    let pr = xal_dup_parse(pre_txt);
    if al_truthy(&(head(pr))) {
        xal_prelude_macro_names_loop(tail(pr), HashMap::new())
    } else {
        None
    }
}

/// Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
pub fn xal_unit_needs_mexp_loop(s: Val, i: Val, n: Val, pmset: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_unit_needs_mexp_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, pmset)
        } else if (c < 32) {
            true
        } else if (c == 59) {
            xal_unit_needs_mexp_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, pmset)
        } else if (c == 34) {
            xal_unit_needs_mexp_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, pmset)
        } else if ((c == 124) || (c == 92)) {
            true
        } else if al_truthy(&(xal_prescan_delim_p(c))) {
            xal_unit_needs_mexp_loop(s, al_wrap((i + 1)), n, pmset)
        } else {
            let e = xal_prescan_atom_end(s, i, n);
            if ((e < n) &&
                ((al_at(s, e) == 124) ||
                    (al_at(s, e) == 92) ||
                    ((al_at(s, e) < 32) && (!((al_at(s, e) == 9) || (al_at(s, e) == 10) || (al_at(s, e) == 13)))))) {
                true
            } else {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let tl = tok.len();
                if ((tok == "defmacro") || (tok == "module") || (tok == "import")) {
                    true
                } else if ((tl >= 6) && al_truthy(&(string_eq_at(tok, 0, "__xam_")))) {
                    true
                } else if pmset.contains_key(tok) {
                    true
                } else {
                    xal_unit_needs_mexp_loop(s, e, n, pmset)
                }
            }
        }
    }
}

/// Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
pub fn xal_unit_needs_mexp_p(src: Val, pmset: Val) -> Val {
    if (pmset.is_none() || src.is_none()) {
        true
    } else {
        let n = src.len();
        xal_unit_needs_mexp_loop(src, xal_skip_shebang(src, n), n, pmset)
    }
}

/// Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit using narrow keys.
pub fn xal_xme_path_narrow(cache_dir: String, comp_key: String, idx: i64, src_sha: String, types_sha: String, mac_sha: String, mods_sha: String) -> String {
    xal_path_join(
        cache_dir,
        concat("xme_", xal_sha256_multi_hex(vec![comp_key, "xme6", idx.to_string(), src_sha, types_sha, mac_sha, mods_sha]), ".xme")
    )
}

/// Index `(mname exps typs nullaries macs)` entries of `(xao-pre-mods (...))` into `lowercase-mname -> formatted-entry`.
pub fn xal_index_pre_mod_entries(ents: Val, acc: Val) -> Val {
    if (!pairp(ents)) {
        acc
    } else {
        let e = head(ents);
        xal_index_pre_mod_entries(tail(ents), if (pairp(e) && stringp(head(e))) {
            map_put(acc, string_downcase(head(e)), format_sexp(e))
        } else {
            acc
        })
    }
}

/// Partition parsed macro prelude forms into `(types-sha mod-map all-mods-sha mac-items-sha)` for narrow `.xme` keys.
pub fn xal_split_prelude_parts(items: Val, types_sha: Val, mod_map: Val, all_mods_sha: Val, mac_acc: Val) -> Val {
    if (!pairp(items)) {
        vec![types_sha, mod_map, all_mods_sha, xal_sha256_multi_hex(reverse(mac_acc))]
    } else {
        let it = head(items);
        if (pairp(it) && symbolp(head(it))) {
            let tag = string_downcase(head(it).to_string());
            if ((tag == "xao-pre-types") && pairp(tail(it)) && tail(tail(it)).is_none()) {
                xal_split_prelude_parts(tail(items), xal_sha256_hex(format_sexp(it)), mod_map, all_mods_sha, mac_acc)
            } else if ((tag == "xao-pre-mods") && pairp(tail(it)) && tail(tail(it)).is_none()) {
                xal_split_prelude_parts(tail(items), types_sha, xal_index_pre_mod_entries(head(tail(it)), mod_map), xal_sha256_hex(format_sexp(it)), mac_acc)
            } else {
                xal_split_prelude_parts(tail(items), types_sha, mod_map, all_mods_sha, cons(format_sexp(it), mac_acc))
            }
        } else {
            xal_split_prelude_parts(tail(items), types_sha, mod_map, all_mods_sha, cons(format_sexp(it), mac_acc))
        }
    }
}

/// Parse `pre-txt` into its narrow-key prelude components; falls back cleanly to hashing full `pre-txt` if unparsable.
// !caps: !try
pub fn xal_split_prelude(pre_txt: String, pre_sha: String) -> Vec<Val> {
    let pr = xal_dup_parse(pre_txt);
    if al_truthy(&(head(pr))) {
        xal_split_prelude_parts(tail(pr), "", HashMap::new(), "", None)
    } else {
        vec![pre_sha, HashMap::new(), pre_sha, pre_sha]
    }
}

/// Scan a unit's source for `(module ...)`, `(import M ...)`, and `M/...` references to modules in `mod-map`.
/// Returns `(values has-mod-imp ref-set conservative-p)`.
pub fn xal_unit_mod_refs_loop(s: String, i: i64, n: i64, mod_map: HashMap<String, String>, after_lp: bool, want_imp: bool, has_mi: bool, refs: XalStrset) -> Val {
    if (i >= n) {
        (has_mi, refs, None)
    } else {
        let c = al_at(s, i);
        if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
            xal_unit_mod_refs_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, mod_map, after_lp, want_imp, has_mi, refs)
        } else if (c < 32) {
            (true, refs, true)
        } else if (c == 59) {
            xal_unit_mod_refs_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, mod_map, after_lp, want_imp, has_mi, refs)
        } else if (c == 34) {
            xal_unit_mod_refs_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, mod_map, None, None, has_mi, refs)
        } else if ((c == 124) || (c == 92)) {
            (true, refs, true)
        } else if (c == 40) {
            xal_unit_mod_refs_loop(s, al_wrap((i + 1)), n, mod_map, true, None, has_mi, refs)
        } else if al_truthy(&(xal_prescan_delim_p(c))) {
            xal_unit_mod_refs_loop(s, al_wrap((i + 1)), n, mod_map, None, None, has_mi, refs)
        } else {
            let e = xal_prescan_atom_end(s, i, n);
            if ((e < n) &&
                ((al_at(s, e) == 124) ||
                    (al_at(s, e) == 92) ||
                    ((al_at(s, e) < 32) && (!((al_at(s, e) == 9) || (al_at(s, e) == 10) || (al_at(s, e) == 13)))))) {
                (true, refs, true)
            } else {
                let tok = string_downcase((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let sl = string_find(tok, "/", 0);
                let pfx = if (sl > 0) {
                    (&tok[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    ""
                };
                let refs1 = (if al_truthy(&(want_imp)) { map_put(refs, tok, true) } else { refs });
                let refs2 = (if ((sl > 0) && mod_map.contains_key(pfx)) { map_put(refs1, pfx, true) } else { refs1 });
                let is_imp = (if al_truthy(&(after_lp)) { (tok == "import") } else { None });
                let is_mod = (if al_truthy(&(after_lp)) { (tok == "module") } else { None });
                xal_unit_mod_refs_loop(s, e, n, mod_map, None, is_imp, if al_truthy(&(has_mi)) {
                    has_mi
                } else {
                    (if al_truthy(&(is_imp)) { is_imp } else { is_mod })
                }, refs2)
            }
        }
    }
}

/// Compute narrow `(values unit-types-sha unit-mods-sha)` for one unit against `pre-parts`.
pub fn xal_unit_narrow_pre_shas(src: String, pre_parts: Vec<Val>) -> Val {
    let types_sha = al_at(pre_parts, 0);
    let mod_map = al_at(pre_parts, 1);
    let all_mods_sha = al_at(pre_parts, 2);
    let n = src.len();
    let (has_mi, refs, cons_p) = xal_unit_mod_refs_loop(src, xal_skip_shebang(src, n), n, mod_map, None, None, None, HashMap::new());
    if (!al_truthy(&(has_mi))) {
        ("", "")
    } else if al_truthy(&(cons_p)) {
        (types_sha, all_mods_sha)
    } else {
        let ks = xal_sort_str_list(map_keys(refs));
        let ms = xal_ref_mod_entries_loop(ks, mod_map, None);
        (types_sha, (if ms.is_none() { "" } else { xal_sha256_multi_hex(ms) }))
    }
}

/// Collect deterministic `"mname:entry"` strings for sorted referenced module names `ks`.
pub fn xal_ref_mod_entries_loop(ks: XalStrlist, mod_map: HashMap<String, String>, acc: XalStrlist) -> XalStrlist {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        xal_ref_mod_entries_loop(tail(ks), mod_map, cons(concat(k, ":", al_map_get_or(mod_map, k, "")), acc))
    }
}

/// Probe HMAC-authenticated .xme expanded units (keyed narrowly on imported module sigs + macro items, skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_xme_collect_loop(fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, pmset: Val, pre_path: String, pre_sha: String, pre_parts: Vec<Val>, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, queued: XalStrset, jobs_rev: XalVeclist, entries_rev: Vec<Val>) -> Val {
    if fstats.is_none() {
        (reverse(jobs_rev), reverse(entries_rev))
    } else {
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let p = al_at(fs, 1);
        let sz = al_at(fs, 2);
        let h16 = al_at(fs, 4);
        let src_sha = head(src_shas);
        let src = head(srcs);
        if (!(al_truthy(&(xal_unit_needs_mexp_p(src, pmset))))) {
            xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, pre_parts, comp_key, cache_dir, compiler_bin, secret, queued, jobs_rev, cons(cons(None, fs), entries_rev))
        } else {
            let (u_types_sha, u_mods_sha) = xal_unit_narrow_pre_shas(src, pre_parts);
            let xp = xal_xme_path_narrow(cache_dir, comp_key, idx, src_sha, u_types_sha, al_at(pre_parts, 3), u_mods_sha);
            let need = ((!queued.contains_key(xp)) && (!(al_truthy(&(xal_authentic_p(secret, xp))))));
            let queued2 = (if al_truthy(&(need)) { map_put(queued, xp, true) } else { queued });
            let jobs2 = if al_truthy(&(need)) {
                cons(
                    vec![
                        sym("mexp"),
                        compiler_bin,
                        p,
                        pre_path,
                        vec![cache_dir, idx, h16, src_sha, pre_sha, comp_key],
                        xp,
                        sz,
                        secret
                    ],
                    jobs_rev
                )
            } else {
                jobs_rev
            };
            xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, pre_parts, comp_key, cache_dir, compiler_bin, secret, queued2, jobs2, cons(cons(true, xp), entries_rev))
        }
    }
}

/// Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
/// import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
// !caps: (!fs-ro !try)
pub fn xal_xme_load_fstats(entries: Vec<Val>, secret: String, idx: i64, paths_rev: XalStrlist, fstats_rev: XalVeclist, mowners: HashMap<String, i64>, iowners: HashMap<String, i64>) -> Val {
    if entries.is_none() {
        (reverse(paths_rev), reverse(fstats_rev), mowners, iowners, None)
    } else {
        let ent = head(entries);
        if head(ent).is_none() {
            let fs = tail(ent);
            xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(al_at(fs, 1), paths_rev), cons(fs, fstats_rev), mowners, iowners)
        } else {
            let xp = tail(ent);
            let txt = xal_read_authentic(secret, xp);
            if txt.is_none() {
                (None, None, HashMap::new(), HashMap::new(), concat("Cannot read cached macro expansion: ", xp))
            } else {
                let meta = xal_parse_xme_meta(txt);
                if meta.is_none() {
                    (None, None, HashMap::new(), HashMap::new(), concat("Malformed cached macro expansion metadata: ", xp))
                } else {
                    xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(xp, paths_rev), cons(vec![idx, xp, txt.len(), 0, xal_hash16(txt)], fstats_rev), xal_put_owner(head(meta), idx, mowners), xal_put_owner(tail(meta), idx, iowners))
                }
            }
        }
    }
}

/// Compute the per-unit prelude slice cache path (`xpu_<sha256>.xpu`), mixing unit index only when `defmacro` may appear.
pub fn xal_upre_path(cache_dir: String, comp_key: String, idx: i64, src_sha: String, may_mac: bool) -> String {
    let parts = if al_truthy(&(may_mac)) {
        vec![comp_key, "xpu4", idx.to_string(), src_sha]
    } else {
        vec![comp_key, "xpu4", src_sha]
    };
    xal_path_join(cache_dir, concat("xpu_", xal_sha256_multi_hex(parts), ".xpu"))
}

/// Validate and parse one cached `(xao-unit-pre types mods has-exp self-items need-full pub-defs ext-refs)` record.
// !caps: !try
pub fn xal_parse_upre(txt: String) -> Val {
    let r = try_parse_lisp(txt);
    if (al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && (tail(al_at(r, 1))).is_none()) {
        let f = head(al_at(r, 1));
        if (pairp(f) &&
            al_truthy(&(xal_xif_proper_list_p(f))) &&
            (xal_list_len(f) == 8) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "xao-unit-pre")) {
            f
        } else {
            None
        }
    } else {
        None
    }
}

/// Clean up temporary files created by a failed or aborted `'upre` job.
// !caps: !fs
pub fn xal_cleanup_upre_tmps(job: Vec<Val>, ts: String) -> Val {
    let meta = al_at(job, 4);
    let cdir = al_at(meta, 0);
    let idx = al_at(meta, 1);
    let suffix = concat("p", idx.to_string(), "_", ts, ".aln");
    sys_unlink(xal_path_join(cdir, concat(".tmp_upresrc_", suffix)));
    sys_unlink(xal_path_join(cdir, concat(".tmp_upreout_", suffix)));
    xal_cleanup_atomic_tmps(al_at(job, 5), concat("upre", idx.to_string()), ts)
}

/// Execute a `'upre` job: verify source, run `xa-xao-unit-prelude-slice`, validate, and HMAC-cache `.xpu`.
// !caps: (!io !fs !exec)
pub fn xal_exec_upre_job_nt(job: Vec<Val>, ts: String) -> Val {
    let comp = al_at(job, 1);
    let src_path = al_at(job, 2);
    let meta = al_at(job, 4);
    let out = al_at(job, 5);
    let secret = al_at(job, 7);
    let cdir = al_at(meta, 0);
    let idx = al_at(meta, 1);
    let src_h16 = al_at(meta, 2);
    let src_sha = al_at(meta, 3);
    let source = xal_read_matching_source_notry(src_path, src_h16);
    let suffix = concat("p", idx.to_string(), "_", ts, ".aln");
    let src_tmp = xal_path_join(cdir, concat(".tmp_upresrc_", suffix));
    let out_tmp = xal_path_join(cdir, concat(".tmp_upreout_", suffix));
    if (source.is_none() || (!(xal_sha256_hex(source) == src_sha))) {
        concat("Source changed during XAO build: ", src_path)
    } else {
        bytes_write_file(source, src_tmp, 420);
        let res = sys_exec(
            vec![
                comp,
                "--call",
                "xa-xao-unit-prelude-slice",
                "--aln-file-arg",
                src_tmp,
                "--arg",
                idx.to_string(),
                "--format-program",
                "--out",
                out_tmp
            ],
            ""
        );
        let rc = head(res);
        sys_unlink(src_tmp);
        if (!(rc == 0)) {
            sys_unlink(out_tmp);
            if al_truthy(&(xal_xao6_missing_err_p(head(tail(res)), nth(2, res)))) {
                "__xal_upre_unsupported__"
            } else {
                bytes_concat(
                    vec![
                        "Compiler failed for ",
                        src_path,
                        " (prelude slice, rc=",
                        rc.to_string(),
                        "):\nstdout: ",
                        xal_tail_str(head(tail(res)), 800),
                        "\nstderr: ",
                        xal_tail_str(nth(2, res), 800)
                    ]
                )
            }
        } else {
            let st = sys_stat(out_tmp);
            if (st.is_none() || (head(st) <= 0)) {
                sys_unlink(out_tmp);
                concat("Compiler produced empty prelude slice for ", src_path)
            } else {
                let txt = read_file(out_tmp);
                sys_unlink(out_tmp);
                if xal_parse_upre(txt).is_none() {
                    concat("Compiler produced malformed prelude slice for ", src_path)
                } else if al_truthy(&(xal_atomic_write_auth_ts(secret, txt, out, 420, concat("upre", idx.to_string()), ts))) {
                    None
                } else {
                    concat("Failed writing prelude slice for ", src_path)
                }
            }
        }
    }
}

/// Probe cached per-unit `.xpu` slices and queue parallel `'upre` jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_upre_collect_loop(fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, queued: XalStrset, jobs_rev: XalVeclist, entries_rev: Vec<Val>) -> Val {
    if fstats.is_none() {
        (reverse(jobs_rev), reverse(entries_rev))
    } else {
        let fs = head(fstats);
        let idx = al_at(fs, 0);
        let p = al_at(fs, 1);
        let sz = al_at(fs, 2);
        let h16 = al_at(fs, 4);
        let src_sha = head(src_shas);
        let src = head(srcs);
        let xp = xal_upre_path(cache_dir, comp_key, idx, src_sha, xal_may_have_defmacro_p(src));
        let hit = xal_read_authentic(secret, xp);
        if al_truthy(&(hit)) {
            xal_upre_collect_loop(tail(fstats), tail(src_shas), tail(srcs), comp_key, cache_dir, compiler_bin, secret, queued, jobs_rev, cons(cons(sym("hit"), hit), entries_rev))
        } else {
            let need = (!queued.contains_key(xp));
            let queued2 = (if al_truthy(&(need)) { map_put(queued, xp, true) } else { queued });
            let jobs2 = if al_truthy(&(need)) {
                cons(
                    vec![sym("upre"), compiler_bin, p, None, vec![cache_dir, idx, h16, src_sha], xp, sz, secret],
                    jobs_rev
                )
            } else {
                jobs_rev
            };
            xal_upre_collect_loop(tail(fstats), tail(src_shas), tail(srcs), comp_key, cache_dir, compiler_bin, secret, queued2, jobs2, cons(cons(sym("miss"), xp), entries_rev))
        }
    }
}

/// Merge `(name arity)` type pairs into `tmap` (last definition wins, matching `xa-xao-prescan-types`).
pub fn xal_upre_merge_types(ts: Val, tmap: Val) -> Val {
    if (!pairp(ts)) {
        tmap
    } else {
        let e = head(ts);
        let nm = (if (pairp(e) && stringp(head(e))) { string_downcase(head(e)) } else { "" });
        xal_upre_merge_types(tail(ts), (if (nm.len() == 0) { tmap } else { map_put(tmap, nm, e) }))
    }
}

/// Convert a merged type-entry map into a deterministically sorted list of `(name arity)` pairs.
pub fn xal_upre_types_list(ks: XalStrlist, tmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else {
        xal_upre_types_list(tail(ks), tmap, cons(tmap.get(head(ks)), acc))
    }
}

/// Insert a list of lowercase symbol names into a set map.
pub fn xal_upre_put_strs(xs: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        acc
    } else {
        xal_upre_put_strs(tail(xs), (if stringp(head(xs)) { map_put(acc, string_downcase(head(xs)), true) } else { acc }))
    }
}

/// Insert qualified `mname/exp` names for each module's export list into `pub-set`.
pub fn xal_upre_put_mod_pubs(ms: Val, pub_set: Val) -> Val {
    if (!pairp(ms)) {
        pub_set
    } else {
        let e = head(ms);
        let mnm = (if (pairp(e) && stringp(head(e))) { string_downcase(head(e)) } else { "" });
        let exps = (if (pairp(e) && pairp(tail(e))) { head(tail(e)) } else { None });
        xal_upre_put_mod_pubs(tail(ms), (if (mnm.len() == 0) { pub_set } else { xal_upre_put_mod_exps(mnm, exps, pub_set) }))
    }
}

/// Insert `mnm/exp` and `@t:mnm/exp` entries for one module's export list into `pub-set`.
pub fn xal_upre_put_mod_exps(mnm: String, exps: Val, pub_set: Val) -> Val {
    if (!pairp(exps)) {
        pub_set
    } else {
        xal_upre_put_mod_exps(mnm, tail(exps), if stringp(head(exps)) {
            {
                let q = concat(mnm, "/", string_downcase(head(exps)));
                map_put(map_put(pub_set, q, true), concat("@t:", q), true)
            }
        } else {
            pub_set
        })
    }
}

/// Return true if any external macro reference in `refs` matches a public definition in `pub-set`.
pub fn xal_upre_refs_hit_pub_p(refs: XalStrlist, pub_set: Val) -> bool {
    if refs.is_none() {
        None
    } else if pub_set.contains_key(head(refs)) {
        true
    } else {
        xal_upre_refs_hit_pub_p(tail(refs), pub_set)
    }
}

/// Merge `(mname exps typs nullaries macs)` entries from one unit slice, rejecting duplicate module names.
pub fn xal_upre_merge_mods(ms: Val, seen: Val, acc_rev: Val) -> Val {
    if (!pairp(ms)) {
        (seen, acc_rev, None)
    } else {
        let e = head(ms);
        let nm = (if (pairp(e) && stringp(head(e))) { string_downcase(head(e)) } else { "" });
        if (nm.len() == 0) {
            xal_upre_merge_mods(tail(ms), seen, acc_rev)
        } else if seen.contains_key(nm) {
            (seen, acc_rev, concat("Module error: duplicate module ", nm))
        } else {
            xal_upre_merge_mods(tail(ms), map_put(seen, nm, true), cons(e, acc_rev))
        }
    }
}

/// Merge self-contained `xao-pre-item`/`xao-pre-alias` items, flagging duplicate exported macro names as `dup-p`.
pub fn xal_upre_merge_items(items: Val, mseen: Val, acc_rev: Val, dup_p: Val) -> Val {
    if (!pairp(items)) {
        (mseen, acc_rev, dup_p)
    } else {
        let it = head(items);
        let is_mac = if pairp(it) {
            if symbolp(head(it)) {
                if (string_downcase(head(it).to_string()) == "xao-pre-item") {
                    if pairp(tail(it)) {
                        if pairp(tail(tail(it))) {
                            {
                                let fm = nth(2, it);
                                (
                                    pairp(fm) &&
                                    (
                                        symbolp(head(fm)) &&
                                        (
                                            (string_downcase(head(fm).to_string()) == "defmacro") &&
                                            (pairp(tail(fm)) && symbolp(nth(1, fm)))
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
        };
        let mnm = (if al_truthy(&(is_mac)) { string_downcase((nth(1, nth(2, it))).to_string()) } else { "" });
        if (al_truthy(&(is_mac)) && mseen.contains_key(mnm)) {
            xal_upre_merge_items(tail(items), mseen, cons(it, acc_rev), true)
        } else {
            xal_upre_merge_items(tail(items), (if al_truthy(&(is_mac)) { map_put(mseen, mnm, true) } else { mseen }), cons(it, acc_rev), dup_p)
        }
    }
}

/// Format a list of S-expressions separated by newlines.
pub fn xal_format_sexp_lines(xs: Val, acc: Val) -> String {
    if xs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_format_sexp_lines(tail(xs), cons("\n", cons(format_sexp(head(xs)), acc)))
    }
}

/// Load and merge all cached `.xpu` slices; returns `(values status pre-txt err)` where status is `'priv-only`, `'empty`, `'ok`, or `'full`.
/// Falls back to `'full` whenever any unit's exported macro references a symbol publicly defined by any manifest unit.
// !caps: (!fs-ro !try)
pub fn xal_upre_load_merge(entries: Val, secret: Val, tmap: Val, mseen: Val, mods_rev: Val, macseen: Val, items_rev: Val, pub_set: Val, ext_set: Val, has_exp: Val, need_full: Val) -> Val {
    if entries.is_none() {
        let types_list = if (tmap.len() == 0) {
            None
        } else {
            xal_upre_types_list(xal_sort_str_list(map_keys(tmap)), tmap, None)
        };
        let hit_pub = xal_upre_refs_hit_pub_p(map_keys(ext_set), pub_set);
        if (al_truthy(&(need_full)) || al_truthy(&(hit_pub))) {
            (sym("full"), "", None)
        } else if (!al_truthy(&(has_exp))) {
            let i1 = (if mods_rev.is_none() { None } else { vec![vec![sym("xao-pre-mods"), reverse(mods_rev)]] });
            let i2 = (if types_list.is_none() { i1 } else { cons(vec![sym("xao-pre-types"), types_list], i1) });
            if i2.is_none() {
                (sym("empty"), "", None)
            } else {
                (sym("priv-only"), xal_format_sexp_lines(i2, None), None)
            }
        } else {
            let i0 = reverse(items_rev);
            let i1 = (if mods_rev.is_none() { i0 } else { cons(vec![sym("xao-pre-mods"), reverse(mods_rev)], i0) });
            let i2 = (if types_list.is_none() { i1 } else { cons(vec![sym("xao-pre-types"), types_list], i1) });
            (sym("ok"), xal_format_sexp_lines(i2, None), None)
        }
    } else {
        let ent = head(entries);
        let txt = (if al_eq(head(ent), sym("hit")) { tail(ent) } else { xal_read_authentic(secret, tail(ent)) });
        if txt.is_none() {
            (sym("full"), "", concat("Cannot read cached prelude slice: ", (if al_eq(head(ent), sym("hit")) { "<hit>" } else { tail(ent) })))
        } else {
            let f = xal_parse_upre(txt);
            if f.is_none() {
                (sym("full"), "", "Malformed cached prelude slice")
            } else {
                let tmap2 = xal_upre_merge_types(nth(1, f), tmap);
                let (mseen2, mods2, merr) = xal_upre_merge_mods(nth(2, f), mseen, mods_rev);
                if al_truthy(&(merr)) {
                    (sym("full"), "", merr)
                } else {
                    let (macseen2, items2, dup_p) = xal_upre_merge_items(nth(4, f), macseen, items_rev, None);
                    let pub2 = xal_upre_put_mod_pubs(nth(2, f), xal_upre_put_strs(nth(6, f), pub_set));
                    let ext2 = xal_upre_put_strs(nth(7, f), ext_set);
                    xal_upre_load_merge(tail(entries), secret, tmap2, mseen2, mods2, macseen2, items2, pub2, ext2, (if al_truthy(&(has_exp)) { has_exp } else { (!(nth(3, f)).is_none()) }), if al_truthy(&(need_full)) {
                        need_full
                    } else {
                        (if (!(nth(5, f)).is_none()) { true } else { dup_p })
                    })
                }
            }
        }
    }
}

/// When any manifest file has a defmacro, build or assemble the prelude from cached per-unit slices (falling back to
/// whole-manifest extraction only when exported macros reference manifest-defined helpers/overrides or macro generators)
/// and expand affected units in parallel (.xme).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_prepare_macro_fstats_with(user_paths: Val, fstats: Val, src_map: Val, comp_key: Val, cache_dir: Val, compiler_bin: Val, secret: Val, nw: Val) -> Val {
    let (has_mac, herr) = xal_any_has_defmacro_loop_with(fstats, src_map);
    if al_truthy(&(herr)) {
        (None, None, None, "", HashMap::new(), HashMap::new(), herr)
    } else if has_mac.is_none() {
        (user_paths, fstats, src_map, "", HashMap::new(), HashMap::new(), None)
    } else {
        let (src_shas, srcs, cerr) = xal_package_unit_srcs_loop_with(fstats, src_map, None, None);
        if al_truthy(&(cerr)) {
            (None, None, None, "", HashMap::new(), HashMap::new(), cerr)
        } else {
            let ts = sys_time_ns().to_string();
            let (ujobs, uentries) = xal_upre_collect_loop(fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, HashMap::new(), None, None);
            let uerr = xal_run_compile_jobs(ujobs, nw);
            if (al_truthy(&(uerr)) && (uerr == "__xal_upre_unsupported__")) {
                let (eff_p, eff_f, pre_txt, xme_m, xme_i, err) = xal_prepare_macro_fstats_full(user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts);
                (eff_p, eff_f, (if (pre_txt.len() == 0) { src_map } else { None }), pre_txt, xme_m, xme_i, err)
            } else if al_truthy(&(uerr)) {
                (None, None, None, "", HashMap::new(), HashMap::new(), uerr)
            } else {
                let (ust, pre_txt, merr) = xal_upre_load_merge(uentries, secret, HashMap::new(), HashMap::new(), None, HashMap::new(), None, HashMap::new(), HashMap::new(), None, None);
                if al_truthy(&(merr)) {
                    (None, None, None, "", HashMap::new(), HashMap::new(), merr)
                } else if al_eq(ust, sym("empty")) {
                    (user_paths, fstats, src_map, "", HashMap::new(), HashMap::new(), None)
                } else if (al_eq(ust, sym("ok")) || al_eq(ust, sym("priv-only"))) {
                    let (eff_p, eff_f, pt, xme_m, xme_i, err) = xal_macro_fstats_from_prelude(pre_txt, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts);
                    (eff_p, eff_f, None, pt, xme_m, xme_i, err)
                } else {
                    let (eff_p, eff_f, pt, xme_m, xme_i, err) = xal_prepare_macro_fstats_full(user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts);
                    (eff_p, eff_f, (if (pt.len() == 0) { src_map } else { None }), pt, xme_m, xme_i, err)
                }
            }
        }
    }
}

/// Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
/// extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
/// skips re-parsing every unit in a compiler process.
pub fn xal_prelude_memo_path(cache_dir: String, comp_key: String, src_shas: XalStrlist) -> String {
    xal_path_join(
        cache_dir,
        concat("xmq_", xal_sha256_multi_hex(cons(comp_key, cons("xmpq1", src_shas))), ".xmq")
    )
}

/// Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
pub fn xal_package_all_src(srcs: XalStrlist, acc: XalStrlist) -> String {
    if srcs.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_package_all_src(tail(srcs), cons("\n", cons(format_sexp(head(srcs)), acc)))
    }
}

/// Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
/// (values prelude-text nil) or (values nil error).
// !caps: (!fs !exec !try)
pub fn xal_extract_macro_prelude(srcs: XalStrlist, compiler_bin: String, cache_dir: String, ts: String) -> Val {
    let all_tmp = xal_path_join(cache_dir, concat(".tmp_mall_", ts, ".aln"));
    let pre_tmp = xal_path_join(cache_dir, concat(".tmp_mpre_out_", ts, ".aln"));
    let wr = xa_try(
        (|| {
            bytes_write_file(xal_package_all_src(srcs, None), all_tmp, 420)
        })
    );
    if (!(al_eq(al_at(wr, 0), sym("ok")))) {
        sys_unlink(all_tmp);
        (None, concat("Failed writing macro prelude input: ", al_at(wr, 1)))
    } else {
        let res = sys_exec(
            vec![
                compiler_bin,
                "--call",
                "xa-xao-macro-prelude-srcs",
                "--aln-file-arg",
                all_tmp,
                "--format-program",
                "--out",
                pre_tmp
            ],
            ""
        );
        let rc = head(res);
        sys_unlink(all_tmp);
        if (!(rc == 0)) {
            sys_unlink(pre_tmp);
            (None, bytes_concat(
                vec![
                    "Compiler failed extracting manifest macro prelude (rc=",
                    rc.to_string(),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            ))
        } else {
            let st = sys_stat(pre_tmp);
            if (st.is_none() || (head(st) < 0)) {
                sys_unlink(pre_tmp);
                (None, "Compiler produced no macro prelude output")
            } else {
                let rd = if (head(st) == 0) {
                    vec![sym("ok"), ""]
                } else {
                    xa_try(
                        (|| {
                            read_file(pre_tmp)
                        })
                    )
                };
                sys_unlink(pre_tmp);
                if (!(al_eq(al_at(rd, 0), sym("ok")))) {
                    (None, concat("Failed reading macro prelude output: ", al_at(rd, 1)))
                } else if (!(al_eq(al_at(try_parse_lisp(al_at(rd, 1)), 0), sym("ok")))) {
                    (None, "Compiler produced malformed manifest macro prelude")
                } else {
                    (al_at(rd, 1), None)
                }
            }
        }
    }
}

/// Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel, using narrow per-unit keys.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_macro_fstats_from_prelude(pre_txt: String, user_paths: XalStrlist, fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, nw: i64, ts: String) -> Val {
    if (pre_txt.len() == 0) {
        (user_paths, fstats, "", HashMap::new(), HashMap::new(), None)
    } else {
        let pre_sha = xal_sha256_multi_hex(vec![comp_key, "xmac2", pre_txt]);
        let pre_path = xal_path_join(cache_dir, concat("xmp_", pre_sha, ".xmp"));
        let existing_pre = xal_read_authentic(secret, pre_path);
        let pre_res = if ((!existing_pre.is_none()) && (existing_pre == pre_txt)) {
            vec![sym("ok"), true]
        } else {
            xa_try(
                (|| {
                    xal_atomic_write_auth_ts(secret, pre_txt, pre_path, 420, "xmp", ts)
                })
            )
        };
        if (!(al_eq(al_at(pre_res, 0), sym("ok")))) {
            xal_cleanup_atomic_tmps(pre_path, "xmp", ts);
            (None, None, "", HashMap::new(), HashMap::new(), concat("Failed writing macro prelude cache: ", pre_path, " (", al_at(pre_res, 1), ")"))
        } else if (!(al_truthy(&(al_at(pre_res, 1))))) {
            (None, None, "", HashMap::new(), HashMap::new(), concat("Failed writing macro prelude cache: ", pre_path))
        } else {
            let pmset = xal_prelude_macro_names(pre_txt);
            let pre_parts = xal_split_prelude(pre_txt, pre_sha);
            let (jobs, entries) = xal_xme_collect_loop(fstats, src_shas, srcs, pmset, pre_path, pre_sha, pre_parts, comp_key, cache_dir, compiler_bin, secret, HashMap::new(), None, None);
            let jerr = xal_run_compile_jobs(jobs, nw);
            if al_truthy(&(jerr)) {
                (None, None, "", HashMap::new(), HashMap::new(), jerr)
            } else {
                let (eff_paths, eff_fstats, xme_m, xme_i, lerr) = xal_xme_load_fstats(entries, secret, 0, None, None, HashMap::new(), HashMap::new());
                if al_truthy(&(lerr)) {
                    (None, None, "", HashMap::new(), HashMap::new(), lerr)
                } else {
                    (eff_paths, eff_fstats, pre_txt, xme_m, xme_i, None)
                }
            }
        }
    }
}

/// Fallback whole-manifest prelude extraction (used only when a unit has cross-unit macro helpers/generators).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_prepare_macro_fstats_full(user_paths: XalStrlist, fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, nw: i64, ts: String) -> Val {
    let memo_path = xal_prelude_memo_path(cache_dir, comp_key, src_shas);
    let memo = xal_read_authentic(secret, memo_path);
    if (!memo.is_none()) {
        xal_macro_fstats_from_prelude(memo, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
    } else {
        let (pre_txt, perr) = xal_extract_macro_prelude(srcs, compiler_bin, cache_dir, ts);
        if al_truthy(&(perr)) {
            (None, None, "", HashMap::new(), HashMap::new(), perr)
        } else {
            let mw = xa_try(
                (|| {
                    xal_atomic_write_auth_ts(secret, pre_txt, memo_path, 420, "xmq", ts)
                })
            );
            if (al_eq(al_at(mw, 0), sym("ok")) && al_truthy(&(al_at(mw, 1)))) {
                None;
            } else {
                xal_cleanup_atomic_tmps(memo_path, "xmq", ts);
            }
            xal_macro_fstats_from_prelude(pre_txt, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
        }
    }
}

/// When any manifest file has a defmacro, extract (or reuse per-unit slices) shared macro prelude (.xmp) and expand only
/// affected units in parallel (.xme).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_prepare_macro_fstats(user_paths: XalStrlist, fstats: XalVeclist, comp_key: String, cache_dir: String, compiler_bin: String, secret: String, nw: i64) -> Val {
    let (eff_p, eff_f, _sm, pre_txt, xme_m, xme_i, err) = xal_prepare_macro_fstats_with(user_paths, fstats, None, comp_key, cache_dir, compiler_bin, secret, nw);
    (eff_p, eff_f, pre_txt, xme_m, xme_i, err)
}

/// Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
// !caps: (!fs-ro !try)
pub fn xal_plan_user_objs(orig_paths: Val, paths: Val, hashes: Val, sizes: Val, sums: Val, idx: Val, compiler_bin: Val, compiler_key: Val, cache_dir: Val, secret: Val, gmap: Val, umap: Val, cmap: Val, mod_sig_map: Val, global_decls_h16: Val, ictx: Val, tgt_tag: Val, used_ids: Val, x2paths_rev: Val, jobs_rev: Val, uhits: Val, umisses: Val, raws_map: Val) -> Val {
    if paths.is_none() {
        vec![reverse(x2paths_rev), reverse(jobs_rev), uhits, umisses, raws_map]
    } else {
        let orig_path = head(orig_paths);
        let src_path = head(paths);
        let src_h16 = head(hashes);
        let src_sz = head(sizes);
        let sum_2 = head(sums);
        let base_id = concat("o", xal_hash8(orig_path), "_");
        let obj_id = (if used_ids.contains_key(base_id) { concat(base_id, idx.to_string(), "_") } else { base_id });
        let nused = map_put(used_ids, obj_id, true);
        let cbin = al_at(sum_2, 5);
        let pbin = al_at(sum_2, 10);
        let ibin = al_at(sum_2, 6);
        let xms = xal_xif_mods_for(idx, cbin, pbin, ibin, ictx);
        let xcbin = (if ((al_at(xms, 2)).len() == 0) { cbin } else { concat(cbin, al_at(xms, 2)) });
        let exts_raw = if (ibin.len() == 0) {
            xal_collect_externs_bin(xcbin, 0, xcbin.len(), gmap, umap, cmap, None)
        } else {
            {
                let self_sigs = xal_collect_tbin_set(al_at(sum_2, 4), 0, (al_at(sum_2, 4)).len(), HashMap::new());
                let em0: XalUniqanymap = xal_collect_externs_map(xcbin, 0, xcbin.len(), gmap, umap, cmap, HashMap::new());
                let em1 = xal_collect_import_externs(ibin, 0, ibin.len(), mod_sig_map, self_sigs, em0);
                xal_map_to_alist(map_keys(em1), em1, None)
            }
        };
        let selfrec = (al_at(ictx, 0)).get(idx);
        let exts = xal_sort_by_car_str(
            xal_xif_drop_self(
                xal_tgen_add_externs(exts_raw, al_at(xms, 3)),
                xal_xif_self_names(al_at(selfrec, 2), HashMap::new()),
                None
            )
        );
        let ext_bytes = concat(xal_format_externs(exts), xal_xif_items_with_pins(xal_xif_text_of(xms, xcbin, ictx), xal_xif_pin_for(ictx, idx)));
        let key_parts = if (global_decls_h16.len() == 0) {
            vec![compiler_key, "xif5", obj_id, src_h16, ext_bytes]
        } else {
            vec![compiler_key, "xif5", obj_id, src_h16, ext_bytes, global_decls_h16]
        };
        let key16 = xal_hash16_multi(key_parts);
        let raw_stem = xal_strip_ext(xal_path_basename(orig_path));
        let stem = xal_safe_stem(raw_stem, concat("eng", idx.to_string()));
        let x2path = xal_path_join(cache_dir, concat(stem, "_", key16, ".xao2"));
        let raw_hit = xal_read_authentic(secret, x2path);
        if al_truthy(&(raw_hit)) {
            xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), jobs_rev, al_wrap((uhits + 1)), umisses, map_put(raws_map, x2path, raw_hit))
        } else {
            let tc_mode = (if pairp(tgt_tag) { tail(tgt_tag) } else { "" });
            let real_tgt = (if pairp(tgt_tag) { head(tgt_tag) } else { tgt_tag });
            let job = vec![
                sym("user"),
                compiler_bin,
                src_path,
                obj_id,
                vec![stem, ext_bytes, cache_dir, idx, src_h16, orig_path, real_tgt, tc_mode],
                x2path,
                src_sz,
                secret
            ];
            xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), cons(job, jobs_rev), uhits, al_wrap((umisses + 1)), raws_map)
        }
    }
}

/// Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
// !caps: (!fs-ro !try)
pub fn xal_plan_all_objs(orig_paths: Val, paths: Val, hashes: Val, sizes: Val, sums: Val, cfg: Val, raws_map: Val) -> Val {
    let gmap = al_at(cfg, 3);
    let umap = al_at(cfg, 4);
    let cmap = al_at(cfg, 5);
    let tgt_tag = al_vec_get_or(cfg, 8, None);
    let mod_sig_map = xal_build_mod_sig_map(sums, gmap, umap, cmap);
    let gdecls = xal_collect_global_decls_h16(sums, None, None);
    let r = xal_plan_user_objs(orig_paths, paths, hashes, sizes, sums, 0, al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 6), gmap, umap, cmap, mod_sig_map, gdecls, al_at(cfg, 7), tgt_tag, HashMap::new(), None, None, 0, 0, raws_map);
    (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))
}

/// Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
pub fn xal_ns_to_ms10(ns: i64) -> i64 {
    al_wrap(al_div(al_wrap((ns + 50000)), 100000))
}

/// Format tenths of a millisecond as '<whole>.<frac>'.
pub fn xal_fmt_ms10(ms10: i64) -> String {
    concat((al_wrap(al_div(ms10, 10))).to_string(), ".", (al_mod(ms10, 10)).to_string())
}

/// Clean up an unused preflight staging directory when a build aborts before ELF publication.
// !caps: !exec
pub fn xal_cleanup_stage_info(stage_info: Val) -> Val {
    if (al_truthy(&(stage_info)) && al_eq(al_at(stage_info, 0), sym("stage"))) {
        xal_rm_empty_stage(al_at(stage_info, 1))
    } else {
        None
    }
}

/// Abort a build: drop the preflight staging dir (if any) and return `(values nil err)`.
// local
// !caps: !exec
fn xal_fail_staged(stage_info: Val, err: Val) -> Val {
    xal_cleanup_stage_info(stage_info);
    (None, err)
}

/// Shared load+link tail for both plan-hit fast path and full incremental build path
// !caps: (!io !fs !exec !actors !try)
pub fn xal_finish_build_staged(all_x2s: Val, verified_raws: Val, raws_map: Val, meta: Val, t_tot0: Val, scan_ns: Val, comp_ns: Val, stage_info: Val) -> Val {
    let out_elf = al_at(meta, 0);
    let manifest_path = al_at(meta, 1);
    let compiler_bin = al_at(meta, 2);
    let cache_dir = al_at(meta, 3);
    let n_user = al_at(meta, 4);
    let include_stdlib = al_at(meta, 5);
    let hits = al_at(meta, 6);
    let misses_tot = al_at(meta, 7);
    let uhits = al_at(meta, 8);
    let umisses = al_at(meta, 9);
    let rt_hit = al_at(meta, 10);
    let std_hit = al_at(meta, 11);
    let nw = al_at(meta, 12);
    let bss_size = al_at(meta, 13);
    let t_load0 = sys_time_ns();
    let eff_stage = if (al_truthy(&(stage_info)) && al_eq(al_at(stage_info, 0), sym("priv"))) {
        vec![sym("priv"), al_at(stage_info, 1), sys_time_ns().to_string()]
    } else {
        stage_info
    };
    let (loaded, lerr) = xal_load_xao2_seq_map(al_at(meta, 14), all_x2s, verified_raws, raws_map, None);
    if al_truthy(&(lerr)) {
        xal_fail_staged(stage_info, lerr)
    } else {
        let rt_obj = map_put(head(loaded), 2, true);
        let all_objs = cons(rt_obj, tail(loaded));
        let load_ns = al_wrap((sys_time_ns() - t_load0));
        let t_link0 = sys_time_ns();
        let (lstats, lkerr) = xal_link_xao_objects_staged(all_objs, out_elf, bss_size, nw, eff_stage);
        if al_truthy(&(lkerr)) {
            xal_fail_staged(stage_info, lkerr)
        } else {
            let link_ns = al_wrap((sys_time_ns() - t_link0));
            let tot_ns = al_wrap((sys_time_ns() - t_tot0));
            (vec![
                out_elf,
                manifest_path,
                compiler_bin,
                cache_dir,
                xal_list_len(all_objs),
                n_user,
                include_stdlib,
                hits,
                misses_tot,
                uhits,
                umisses,
                rt_hit,
                std_hit,
                xal_ns_to_ms10(scan_ns),
                xal_ns_to_ms10(comp_ns),
                xal_ns_to_ms10(load_ns),
                xal_ns_to_ms10(link_ns),
                xal_ns_to_ms10(tot_ns),
                al_at(lstats, 1),
                al_at(lstats, 2),
                al_at(lstats, 3),
                al_at(lstats, 5),
                al_at(lstats, 6),
                al_at(lstats, 7),
                al_at(lstats, 8)
            ], None)
        }
    }
}

/// Main incremental build entry: returns (values stats-vec err-or-nil)
/// Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
/// `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
/// (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
pub fn xal_reap_stale_tmps_script() -> String {
    concat("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; ", "if xp_bsd; then (cd -P -- \"$directory\" && /usr/bin/find . ! -name . -prune -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -exec /bin/rm -f -- {} +) 2>/dev/null || true; else ", "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; fi; ")
}

/// Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
/// the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
/// key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
/// Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
/// old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
/// without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
/// Regular, user-owned, non-symlink files directly inside the validated cache dir only.
pub fn xal_reap_old_format_script() -> String {
    concat("(if xp_bsd; then cd -P -- \"$directory\" || exit 1; set -- -E . ! -name . -prune -type f -user \"$me\"; else ", "set -- \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" -regextype posix-extended; fi; ", "/usr/bin/find \"$@\" -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' ", "-exec /bin/sh -c 'for f; do case \"$f\" in ", "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; ", "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; ", "esac; done' _ {} +) 2>/dev/null || true; ")
}

/// Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
pub fn xal_hex_run_p(s: Val, i: Val, rem: Val) -> Val {
    if (rem <= 0) {
        true
    } else {
        let b = al_at(s, i);
        if (((b >= 48) && (b <= 57)) || ((b >= 97) && (b <= 102))) {
            xal_hex_run_p(s, al_wrap((i + 1)), al_wrap((rem - 1)))
        } else {
            None
        }
    }
}

/// Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
pub fn xal_legacy_hex16_before_p(s: Val, end: Val) -> Val {
    if (end >= 18) {
        if (al_at(s, al_wrap((end - 17))) == 95) {
            xal_hex_run_p(s, al_wrap((end - 16)), 16)
        } else {
            None
        }
    } else {
        None
    }
}

/// Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
pub fn xal_may_be_legacy_entry_p(name: Val) -> Val {
    let n = name.len();
    if ((n >= 12) &&
        al_truthy(&(string_eq_at(name, 0, "_sigs_v"))) &&
        (al_at(name, 7) >= 49) &&
        (al_at(name, 7) <= 53)) {
        true
    } else if ((n >= 12) && al_truthy(&(string_eq_at(name, 0, "_plan_v1.bin")))) {
        true
    } else if ((n >= 23) && al_truthy(&(string_eq_at(name, al_wrap((n - 5)), ".xao2")))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 5)))
    } else if ((n >= 27) && al_truthy(&(string_eq_at(name, al_wrap((n - 9)), ".xao2.mac")))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 9)))
    } else if ((n >= 22) && al_truthy(&(string_eq_at(name, al_wrap((n - 4)), ".xif")))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    } else if ((n >= 26) && al_truthy(&(string_eq_at(name, al_wrap((n - 8)), ".xif.mac")))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    } else if ((n >= 22) && al_truthy(&(string_eq_at(name, al_wrap((n - 4)), ".xme")))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    } else if ((n >= 26) && al_truthy(&(string_eq_at(name, al_wrap((n - 8)), ".xme.mac")))) {
        xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    } else {
        None
    }
}

/// Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
pub fn xal_scan_reap_needs_loop(ents: Val, need_tmp: Val, need_old: Val) -> Val {
    if (ents.is_none() || (al_truthy(&(need_tmp)) && al_truthy(&(need_old)))) {
        (need_tmp, need_old)
    } else {
        let nm = head(ents);
        let nt = if al_truthy(&(need_tmp)) {
            need_tmp
        } else {
            (if (nm.len() >= 5) { string_eq_at(nm, 0, ".tmp_") } else { None })
        };
        let no = (if al_truthy(&(need_old)) { need_old } else { xal_may_be_legacy_entry_p(nm) });
        xal_scan_reap_needs_loop(tail(ents), nt, no)
    }
}

/// Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
// !caps: (!fs-ro !try)
pub fn xal_cache_reap_needs(dir: Val) -> Val {
    let rd = xa_try(
        (|| {
            sys_readdir(dir)
        })
    );
    if al_eq(al_at(rd, 0), sym("ok")) {
        xal_scan_reap_needs_loop(al_at(rd, 1), None, None)
    } else {
        (true, true)
    }
}

/// POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
/// using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
pub fn xal_check_cache_entries_script() -> Val {
    concat("_ce_find() { if xp_bsd; then for _ce in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_ce\" ] || [ -L \"$_ce\" ] || continue; _cs=$(st '%u %a %h %F' \"$_ce\") || return 1; _ce_check || return 1; done; return 0; fi; ", "bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 \\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; ", "_ce_check() ( _nl=$(printf '\\n_'); _nl=${_nl%_}; ", "set -f; IFS=$_nl; for _ln in $_cs; do ", "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; ", "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && ", "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; ", "done; ); ", "set --; _cnt=0; _over=0; for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; _cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; if [ \"$_over\" -eq 1 ]; then _ce_find; elif [ $# -gt 0 ]; then ", "if _cs=$(st '%u %a %h %F' \"$@\" 2>/dev/null); then _ce_check; else _ce_find; fi; fi; ")
}

/// Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
pub fn xal_has_bad_ctrl_loop(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if ((al_at(s, i) < 32) || (al_at(s, i) == 127)) {
        true
    } else {
        xal_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)
    }
}

/// Return true if a path contains unsafe ASCII control bytes.
pub fn xal_has_bad_ctrl_p(s: Val) -> Val {
    if s.is_none() {
        None
    } else {
        xal_has_bad_ctrl_loop(s, 0, s.len())
    }
}

/// Check whether a path is non-empty and begins with '/'.
pub fn xal_abs_path_p(p: Val) -> Val {
    ((!p.is_none()) && ((p.len() > 0) && (al_at(p, 0) == 47)))
}

/// Check whether a path segment list contains "." or ".." dot segments.
pub fn xal_has_dot_seg_p(segs: Val) -> Val {
    if segs.is_none() {
        None
    } else if ((head(segs) == ".") || (head(segs) == "..")) {
        true
    } else {
        xal_has_dot_seg_p(tail(segs))
    }
}

/// Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
/// (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
// !caps: (!fs-ro !try)
pub fn xal_lstat_symlink_p(p: Val) -> Val {
    let st = xal_lstat_or_err(p);
    (al_eq(st, sym("err")) || ((!st.is_none()) && ((nth(2, st) & 61440) == 40960)))
}

/// Check via sys-stat whether a path exists and resolves to a directory.
// !caps: (!fs-ro !try)
pub fn xal_dir_p(p: Val) -> Val {
    let st = xal_stat_quiet(p);
    ((!st.is_none()) && (!(nth(3, st)).is_none()))
}

/// Compare needle bytes against haystack starting at byte offset pos.
pub fn xal_match_at_loop(hay: Val, pos: Val, needle: Val, j: Val, nlen: Val) -> Val {
    if (j >= nlen) {
        true
    } else if (al_at(hay, al_wrap((pos + j))) == al_at(needle, j)) {
        xal_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    } else {
        None
    }
}

/// Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
pub fn xal_proc_env_find_loop(buf: Val, pos: Val, n: Val, name: Val, nlen: Val) -> Val {
    if (pos >= n) {
        None
    } else {
        let nul = bytes_find_byte(buf, pos, 0);
        let end = (if (nul < 0) { n } else { nul });
        let elen = al_wrap((end - pos));
        if ((elen > nlen) &&
            (al_at(buf, al_wrap((pos + nlen))) == 61) &&
            al_truthy(&(xal_match_at_loop(buf, pos, name, 0, nlen)))) {
            cons(
                true,
                (&buf[al_wrap((pos + al_wrap((nlen + 1))))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            xal_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)
        }
    }
}

/// Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
// !caps: (!fs-ro !exec !try)
pub fn xal_getenv(name: Val) -> Val {
    let pr = xa_try(
        (|| {
            read_file("/proc/self/environ")
        })
    );
    if al_eq(al_at(pr, 0), sym("ok")) {
        let buf = al_at(pr, 1);
        let hit = xal_proc_env_find_loop(buf, 0, buf.len(), name, name.len());
        if hit.is_none() {
            None
        } else {
            tail(hit)
        }
    } else {
        let sh_cmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
        let ex = sys_exec(vec!["/bin/sh", "-c", sh_cmd, "_", name], "");
        if (nth(0, ex) == 0) {
            nth(1, ex)
        } else {
            None
        }
    }
}

/// Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
// !caps: (!fs-ro !try)
pub fn xal_current_dir() -> Val {
    let r = xa_try(
        (|| {
            sys_getcwd()
        })
    );
    if (al_eq(al_at(r, 0), sym("ok")) && al_truthy(&(xal_abs_path_p(al_at(r, 1))))) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
/// a component that cannot be probed resolves to nil like a missing one.
// !caps: (!fs-ro !try)
pub fn xal_realpath_f_loop(cur: Val, segs: Val, hops: Val, want_dir: Val) -> Val {
    if (hops > 40) {
        None
    } else if segs.is_none() {
        if (al_truthy(&(want_dir)) &&
            al_truthy(&({
                let st = xal_lstat_quiet(cur);
                (st.is_none() || (nth(3, st)).is_none())
            }))) {
            None
        } else {
            cur
        }
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xal_realpath_f_loop(cur, rem, hops, want_dir)
        } else if (seg == "..") {
            let cst = xal_lstat_quiet(cur);
            if (cst.is_none() || (nth(3, cst)).is_none()) {
                None
            } else {
                xal_realpath_f_loop(xal_abs_parent(cur), rem, hops, want_dir)
            }
        } else {
            let next = (if (cur == "/") { concat("/", seg) } else { concat(cur, "/", seg) });
            let st = xal_lstat_quiet(next);
            if ((!st.is_none()) && ((nth(2, st) & 61440) == 40960)) {
                let tgt = xal_readlink_quiet(next);
                if (tgt.is_none() || (tgt.len() == 0) || al_truthy(&(xal_has_bad_ctrl_p(tgt)))) {
                    None
                } else {
                    let ttrail = ((tgt.len() > 1) && (al_at(tgt, al_wrap((tgt.len() - 1))) == 47));
                    let nwant = if rem.is_none() {
                        (if al_truthy(&(want_dir)) { want_dir } else { ttrail })
                    } else {
                        want_dir
                    };
                    let tsegs = xal_split_segs(tgt);
                    let base = (if al_truthy(&(xal_abs_path_p(tgt))) { "/" } else { cur });
                    xal_realpath_f_loop(base, append(tsegs, rem), al_wrap((hops + 1)), nwant)
                }
            } else if rem.is_none() {
                if (al_truthy(&(want_dir)) && (st.is_none() || (nth(3, st)).is_none())) {
                    None
                } else {
                    next
                }
            } else if ((!st.is_none()) && (!(nth(3, st)).is_none())) {
                xal_realpath_f_loop(next, rem, hops, want_dir)
            } else {
                None
            }
        }
    }
}

/// Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
// !caps: (!fs-ro !try)
pub fn xal_realpath_f(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0) || al_truthy(&(xal_has_bad_ctrl_p(path)))) {
        None
    } else {
        let want_dir = ((path.len() > 1) && (al_at(path, al_wrap((path.len() - 1))) == 47));
        let abs_p = if al_truthy(&(xal_abs_path_p(path))) {
            path
        } else {
            {
                let cwd = xal_current_dir();
                if cwd.is_none() {
                    None
                } else {
                    xal_path_join(cwd, path)
                }
            }
        };
        if abs_p.is_none() {
            None
        } else {
            xal_realpath_f_loop("/", xal_split_segs(abs_p), 0, want_dir)
        }
    }
}

/// Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
// !caps: (!fs-ro !exec !try)
pub fn xal_logical_cwd() -> Val {
    let phys = xal_current_dir();
    if phys.is_none() {
        None
    } else {
        let pwd_raw = xal_getenv("PWD");
        if ((!pwd_raw.is_none()) &&
            al_truthy(&(xal_abs_path_p(pwd_raw))) &&
            (!al_truthy(&(xal_has_bad_ctrl_p(pwd_raw))))) {
            let pwd_clean = xal_strip_trail_slashes(pwd_raw);
            if ((!al_truthy(&(xal_has_dot_seg_p(xal_split_segs(pwd_clean))))) &&
                al_truthy(&(xal_dir_p(pwd_clean))) &&
                (xal_realpath_f(pwd_clean) == phys)) {
                pwd_clean
            } else {
                phys
            }
        } else {
            phys
        }
    }
}

/// Only the protected Apple /tmp and /var aliases can be crossed by a writable cache path.
// local
// !caps: !exec
fn xal_os_link_p(path: String) -> bool {
    (
        ((path == "/tmp") || (path == "/var")) &&
        (head(sys_exec(vec!["/bin/sh", "-c", concat(xal_bsd_host_script(), "os_lnk \"$1\""), "_", path], "")) == 0)
    )
}

/// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// !caps: (!fs-ro !exec !try)
pub fn xal_walk_abs_symlink_stack(segs: Val, stk: Val) -> Val {
    if segs.is_none() {
        None
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xal_walk_abs_symlink_stack(rem, stk)
        } else if (seg == "..") {
            xal_walk_abs_symlink_stack(rem, (if stk.is_none() { None } else { tail(stk) }))
        } else {
            let next = (if stk.is_none() { concat("/", seg) } else { concat(head(stk), "/", seg) });
            if (!al_truthy(&(xal_lstat_symlink_p(next)))) {
                xal_walk_abs_symlink_stack(rem, cons(next, stk))
            } else if al_truthy(&(xal_os_link_p(next))) {
                xal_walk_abs_symlink_stack(rem, vec![concat("/private", next), "/private"])
            } else {
                next
            }
        }
    }
}

/// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
// !caps: (!fs-ro !exec !try)
pub fn xal_check_abs_symlink_hit(abs_path: Val) -> Val {
    xal_walk_abs_symlink_stack(xal_split_segs(abs_path), None)
}

/// Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
// !caps: (!fs-ro !exec !try)
pub fn xal_path_symlink_hit(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0)) {
        None
    } else if al_truthy(&(xal_has_bad_ctrl_p(path))) {
        path
    } else {
        let p = xal_strip_trail_slashes(path);
        if al_truthy(&(xal_abs_path_p(p))) {
            xal_check_abs_symlink_hit(p)
        } else {
            let lcwd = xal_logical_cwd();
            if lcwd.is_none() {
                path
            } else {
                xal_check_abs_symlink_hit(xal_path_join(lcwd, p))
            }
        }
    }
}

/// Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
// !caps: (!fs-ro !exec !try)
pub fn xal_prepare_cache_dir(path: Val) -> Val {
    if (path.is_none() ||
        (path.len() == 0) ||
        al_truthy(&(xal_has_bad_ctrl_p(path))) ||
        (!xal_path_symlink_hit(path).is_none())) {
        None
    } else {
        let cpath = xal_strip_trail_slashes(path);
        let lst = xal_lstat_or_err(cpath);
        if (al_eq(lst, sym("err")) || (al_truthy(&(lst)) && ((nth(2, lst) & 61440) == 40960))) {
            None
        } else {
            let (need_tmp, need_old) = if (al_truthy(&(lst)) && al_truthy(&(nth(3, lst)))) {
    xal_cache_reap_needs(cpath)
} else {
    (None, None)
};
            let check = concat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", xal_bsd_host_script(), xal_bsd_stat_script(), xal_bsd_realpath_script(), xal_chk_pfx_script(), "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(_rp_m \"$1\"); chk_pfx \"$directory\"; ", xal_sh_me_script(), xal_check_ancestors_script(), "[ -d \"$directory\" ] || _mkdir \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; ", "_ds=$(st '%u %a' \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; ", xal_check_cache_entries_script(), (if al_truthy(&(need_tmp)) { xal_reap_stale_tmps_script() } else { "" }), (if al_truthy(&(need_old)) { xal_reap_old_format_script() } else { "" }), "printf %s \"$directory\"");
            let res = sys_exec(vec!["/bin/sh", "-c", check, "_", cpath], "");
            if (head(res) == 0) {
                head(tail(res))
            } else {
                None
            }
        }
    }
}

/// Strip trailing '/' bytes from a non-root path.
pub fn xal_strip_trail_slashes_loop(p: Val, hi: Val) -> Val {
    if ((hi > 1) && (al_at(p, al_wrap((hi - 1))) == 47)) {
        xal_strip_trail_slashes_loop(p, al_wrap((hi - 1)))
    } else {
        (&p[0..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return path with redundant trailing '/' characters removed while preserving "/".
pub fn xal_strip_trail_slashes(p: Val) -> Val {
    let n = p.len();
    if (n <= 1) {
        p
    } else {
        xal_strip_trail_slashes_loop(p, n)
    }
}

/// Tail-recursively split a POSIX path string on '/' into non-empty segments.
pub fn xal_split_segs_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(
            if (i > start) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            }
        )
    } else if (al_at(s, i) == 47) {
        let acc2 = if (i > start) {
            cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
        } else {
            acc
        };
        xal_split_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2)
    } else {
        xal_split_segs_loop(s, al_wrap((i + 1)), n, start, acc)
    }
}

/// Split a POSIX path on '/' into non-empty components.
pub fn xal_split_segs(s: Val) -> Val {
    xal_split_segs_loop(s, 0, s.len(), 0, None)
}

/// Pop the last segment of an absolute canonical path, clamping at "/".
pub fn xal_abs_parent(cur: Val) -> Val {
    let n = cur.len();
    if (n <= 1) {
        "/"
    } else {
        let idx = xal_rfind_byte(cur, 47, al_wrap((n - 1)));
        if (idx <= 0) {
            "/"
        } else {
            (&cur[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
/// component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
// !caps: (!fs-ro !try)
pub fn xal_realpath_m_loop(cur: Val, segs: Val, hops: Val) -> Val {
    if (hops > 40) {
        None
    } else if segs.is_none() {
        cur
    } else {
        let seg = head(segs);
        let rem = tail(segs);
        if ((seg == "") || (seg == ".")) {
            xal_realpath_m_loop(cur, rem, hops)
        } else if (seg == "..") {
            xal_realpath_m_loop(xal_abs_parent(cur), rem, hops)
        } else {
            let next_p = (if (cur == "/") { concat("/", seg) } else { concat(cur, "/", seg) });
            let st = xal_lstat_or_err(next_p);
            if al_eq(st, sym("err")) {
                None
            } else if ((!st.is_none()) && ((nth(2, st) & 61440) == 40960)) {
                let target = xal_readlink_quiet(next_p);
                if (target.is_none() ||
                    (target.len() == 0) ||
                    al_truthy(&(xal_has_nul_p(target, 0, target.len())))) {
                    None
                } else {
                    let base = (if (al_at(target, 0) == 47) { "/" } else { cur });
                    xal_realpath_m_loop(base, append(xal_split_segs(target), rem), al_wrap((hops + 1)))
                }
            } else {
                xal_realpath_m_loop(next_p, rem, hops)
            }
        }
    }
}

/// Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
/// an unreadable working directory, or a component that cannot be probed.
// !caps: (!fs-ro !try)
pub fn xal_realpath_missing(path: Val) -> Val {
    if (path.is_none() || (path.len() == 0) || al_truthy(&(xal_has_nul_p(path, 0, path.len())))) {
        None
    } else {
        let abs_p = if (al_at(path, 0) == 47) {
            path
        } else {
            {
                let cwd = xal_current_dir();
                if (cwd.is_none() || (cwd.len() == 0)) {
                    None
                } else if (cwd == "/") {
                    concat("/", path)
                } else {
                    concat(cwd, "/", path)
                }
            }
        };
        if abs_p.is_none() {
            None
        } else {
            xal_realpath_m_loop("/", xal_split_segs(abs_p), 0)
        }
    }
}

/// Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
// !caps: (!fs-ro !try)
pub fn xal_resolve_out_native(out: Val) -> Val {
    if (out.is_none() || (out.len() == 0)) {
        (None, None, None)
    } else {
        let out_r = xal_realpath_missing(out);
        if out_r.is_none() {
            (None, None, None)
        } else {
            let tpath = xal_strip_trail_slashes(out);
            let tn = tpath.len();
            let sl = xal_rfind_byte(tpath, 47, al_wrap((tn - 1)));
            if (tpath == "/") {
                (out_r, "/", "/")
            } else if (sl >= 0) {
                let d = if (sl == 0) {
                    "/"
                } else {
                    (&tpath[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                };
                let b = (&tpath[al_wrap((sl + 1))..tn] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let out_p = xal_realpath_missing(d);
                if out_p.is_none() {
                    (None, None, None)
                } else {
                    let out_d = (if ((b.len() == 0) || (b == ".")) { out_p } else { (if (b == "..") { xal_realpath_missing(concat(out_p, "/..")) } else { (if (out_p == "/") { concat("/", b) } else { concat(out_p, "/", b) }) }) });
                    if out_d.is_none() {
                        (None, None, None)
                    } else {
                        (out_r, out_p, out_d)
                    }
                }
            } else if ((tpath == ".") || (tpath == "..")) {
                let out_p = xal_realpath_missing(".");
                if out_p.is_none() {
                    (None, None, None)
                } else {
                    (out_r, out_p, out_r)
                }
            } else {
                let out_p = xal_realpath_missing(".");
                if out_p.is_none() {
                    (None, None, None)
                } else {
                    (out_r, out_p, (if (out_p == "/") { concat("/", tpath) } else { concat(out_p, "/", tpath) }))
                }
            }
        }
    }
}

/// Check whether canonical path a equals or lies inside canonical directory b.
pub fn xal_in_dir_p(a: Val, b: Val) -> Val {
    let la = a.len();
    let lb = b.len();
    if (a == b) {
        true
    } else if (b == "/") {
        true
    } else if ((la > lb) && al_truthy(&(string_eq_at(a, 0, b))) && (al_at(a, lb) == 47)) {
        true
    } else {
        None
    }
}

/// Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
pub fn xal_stat_may_be_ef_p(st1: Val, st2: Val) -> Val {
    (
        (!st1.is_none()) &&
        (
            (!st2.is_none()) &&
            (
                (head(st1) == head(st2)) &&
                (
                    (head(tail(st1)) == head(tail(st2))) &&
                    ((nth(2, st1) == nth(2, st2)) && (nth(3, st1) == nth(3, st2)))
                )
            )
        )
    )
}

/// Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
// !caps: (!fs-ro !try)
pub fn xal_read_proc_env() -> Val {
    let r = xa_try(
        (|| {
            read_file("/proc/self/environ")
        })
    );
    if al_eq(al_at(r, 0), sym("ok")) {
        al_at(r, 1)
    } else {
        None
    }
}

/// Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
pub fn xal_env_get_loop(buf: Val, pos: Val, n: Val, pfx: Val, plen: Val) -> Val {
    if (pos >= n) {
        None
    } else {
        let nul = bytes_find_byte(buf, pos, 0);
        let end = (if (nul < 0) { n } else { nul });
        let nxt = (if (nul < 0) { n } else { al_wrap((nul + 1)) });
        if ((al_wrap((end - pos)) >= plen) && al_truthy(&(string_eq_at(buf, pos, pfx)))) {
            (&buf[al_wrap((pos + plen))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            xal_env_get_loop(buf, nxt, n, pfx, plen)
        }
    }
}

/// Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
pub fn xal_env_get(env_buf: Val, name: Val) -> Val {
    if env_buf.is_none() {
        None
    } else {
        let pfx = concat(name, "=");
        xal_env_get_loop(env_buf, 0, env_buf.len(), pfx, pfx.len())
    }
}

/// Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
pub fn xal_default_key_from_env(env_buf: Val) -> Val {
    let akf = xal_env_get(env_buf, "ALIEN_XAO_KEY_FILE");
    if (al_truthy(&(akf)) && (akf.len() > 0)) {
        (akf, true)
    } else {
        let xdg = xal_env_get(env_buf, "XDG_CONFIG_HOME");
        if (al_truthy(&(xdg)) && (xdg.len() > 0)) {
            (concat(xdg, "/alien/xao-cache.key"), None)
        } else {
            let hm = xal_env_get(env_buf, "HOME");
            if (al_truthy(&(hm)) && (hm.len() > 0)) {
                (concat(hm, "/.config/alien/xao-cache.key"), None)
            } else {
                (None, None)
            }
        }
    }
}

/// Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
pub fn xal_trim_trail_lf(s: Val, hi: Val) -> Val {
    if ((hi > 0) && (al_at(s, al_wrap((hi - 1))) == 10)) {
        xal_trim_trail_lf(s, al_wrap((hi - 1)))
    } else {
        (&s[0..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
pub fn xal_sh_resolve_out_script() -> String {
    concat(xal_bsd_host_script(), xal_bsd_realpath_script(), "[ -n \"$out\" ] || exit 2; ", "out_r=$(_rp_m \"$out\") || exit 2; t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; ", "case \"$t\" in /) out_p=/; out_d=/ ;; */*) d=${t%/*}; d=${d:-/}; b=${t##*/}; out_p=$(_rp_m \"$d\") || exit 2; ", "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(_rp_m \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; ", ".|..) out_p=$(_rp_m .) || exit 2; out_d=$out_r ;; *) out_p=$(_rp_m .) || exit 2; out_d=${out_p%/}/$t ;; esac; ")
}

/// Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
pub fn xal_format_cache_alias(raw: String) -> String {
    if ((raw.len() >= 4) &&
        ((&raw[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "key:")) {
        concat("XAO output aliases the XAO cache key file: ", (&raw[4..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((raw.len() >= 5) &&
        ((&raw[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "plan:")) {
        concat("XAO output aliases the XAO cache plan file: ", (&raw[5..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((raw.len() >= 6) &&
        ((&raw[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "cache:")) {
        concat("XAO output aliases the XAO cache directory or a file inside it: ", (&raw[6..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if ((raw.len() >= 6) &&
        ((&raw[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "stage:")) {
        concat("XAO output aliases the XAO private staging directory: ", (&raw[6..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        concat("XAO output aliases an XAO cache path: ", raw)
    }
}

/// Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
// !caps: !exec
pub fn xal_output_cache_alias_sh(output: Val, cache_dir: Val, key_path: Val, plan_path: Val, staging_dir: Val) -> Val {
    let check = concat("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; ", xal_sh_resolve_out_script(), "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; ", "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(_rp_m \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; ", "if [ -z \"$kf\" ]; then ", "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; ", "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; ", "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; ", "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; ", "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; ", "if [ -n \"$cdir\" ]; then cr=$(_rp_m \"$cdir\") || exit 2; ", "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; ", "if [ -n \"$sdir\" ]; then sr=$(_rp_m \"$sdir\") || exit 2; ", "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; ", "exit 1");
    let res = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            check,
            "_",
            output,
            (if cache_dir.is_none() { "" } else { cache_dir }),
            (if key_path.is_none() { "" } else { key_path }),
            (if plan_path.is_none() { "" } else { plan_path }),
            (if staging_dir.is_none() { "" } else { staging_dir })
        ],
        ""
    );
    if (head(res) == 0) {
        (xal_format_cache_alias(head(tail(res))), None)
    } else if (head(res) == 1) {
        (None, None)
    } else {
        (None, "Cannot check XAO output against XAO cache paths")
    }
}

/// Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
// !caps: (!fs-ro !try)
pub fn xal_native_same_p(out_r: Val, out_d: Val, out_st: Val, target: Val) -> Val {
    let tr = xal_realpath_missing(target);
    if tr.is_none() {
        sym("fallback")
    } else if ((out_r == tr) || (out_d == tr)) {
        sym("yes")
    } else if (al_truthy(&(out_st)) && al_truthy(&(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(target))))) {
        sym("fallback")
    } else {
        sym("no")
    }
}

/// Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
// !caps: (!fs-ro !try)
pub fn xal_native_in_dir_p(out_r: Val, out_p: Val, out_d: Val, out_st: Val, dir: Val) -> Val {
    let dr = xal_realpath_missing(dir);
    if dr.is_none() {
        (sym("fallback"), None)
    } else if (al_truthy(&(xal_in_dir_p(out_r, dr))) ||
        al_truthy(&(xal_in_dir_p(out_d, dr))) ||
        al_truthy(&(xal_in_dir_p(out_p, dr)))) {
        (sym("yes"), dr)
    } else if (al_truthy(&(out_st)) && al_truthy(&(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(dir))))) {
        (sym("fallback"), dr)
    } else {
        (sym("no"), dr)
    }
}

/// Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
/// or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
// !caps: (!fs-ro !exec !try)
pub fn xal_output_cache_alias(output: Val, cache_dir: Val, key_path: Val, plan_path: Val, staging_dir: Val) -> Val {
    let (out_r, out_p, out_d) = xal_resolve_out_native(output);
    if out_r.is_none() {
        xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
    } else {
        let env_buf = (if (key_path.is_none() || (key_path.len() == 0)) { xal_read_proc_env() } else { None });
        let kf = (if (al_truthy(&(key_path)) && (key_path.len() > 0)) { key_path } else { (if env_buf.is_none() { None } else { {
            let (dkf, _exp) = xal_default_key_from_env(env_buf);
            (if al_truthy(&(dkf)) { dkf } else { "" })
        } }) });
        if kf.is_none() {
            xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
        } else {
            let out_st = xal_stat_quiet(output);
            let kres = (if (kf.len() > 0) { xal_native_same_p(out_r, out_d, out_st, kf) } else { sym("no") });
            if al_eq(kres, sym("yes")) {
                (xal_format_cache_alias(concat("key:", kf)), None)
            } else if al_eq(kres, sym("fallback")) {
                xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
            } else {
                let pres = if (al_truthy(&(plan_path)) && (plan_path.len() > 0)) {
                    xal_native_same_p(out_r, out_d, out_st, plan_path)
                } else {
                    sym("no")
                };
                if al_eq(pres, sym("yes")) {
                    (xal_format_cache_alias(concat("plan:", plan_path)), None)
                } else if al_eq(pres, sym("fallback")) {
                    xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                } else {
                    let (cres, cr) = if (al_truthy(&(cache_dir)) && (cache_dir.len() > 0)) {
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, cache_dir)
} else {
    (sym("no"), None)
};
                    if al_eq(cres, sym("yes")) {
                        (xal_format_cache_alias(concat("cache:", cr)), None)
                    } else if al_eq(cres, sym("fallback")) {
                        xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                    } else {
                        let (sres, sr) = if (al_truthy(&(staging_dir)) && (staging_dir.len() > 0)) {
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, staging_dir)
} else {
    (sym("no"), None)
};
                        if al_eq(sres, sym("yes")) {
                            (xal_format_cache_alias(concat("stage:", sr)), None)
                        } else if al_eq(sres, sym("fallback")) {
                            xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                        } else {
                            (None, None)
                        }
                    }
                }
            }
        }
    }
}

/// Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
// !caps: !exec
pub fn xal_output_input_alias_loop(output: String, inputs: XalStrlist, batch_size: i64) -> Val {
    if inputs.is_none() {
        (None, None)
    } else {
        let (batch, remaining) = xal_split_prefix(inputs, batch_size, None);
        let check = concat("out=$1; shift; ", xal_sh_resolve_out_script(), if pairp(tail(batch)) {
            concat("check_batch() { resolved=$(_rp_m \"$@\" && printf .) || return; ", "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; ", "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; ", "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; ", "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; ", "check_batch \"$@\"; ")
        } else {
            ""
        }, "for input do if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; ", "in_r=$(_rp_m \"$input\") || exit 2; if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; done; exit 1");
        let res = sys_exec(cons("/bin/sh", cons("-c", cons(check, cons("_", cons(output, batch))))), "");
        if (head(res) == 0) {
            (head(tail(res)), None)
        } else if (head(res) == 1) {
            xal_output_input_alias_loop(output, remaining, batch_size)
        } else if pairp(tail(batch)) {
            xal_output_input_alias_loop(output, inputs, 1)
        } else {
            (None, "Cannot check XAO output against build inputs")
        }
    }
}

/// Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
// !caps: (!fs-ro !try)
pub fn xal_output_input_alias_native_loop(inputs: Val, out_r: Val, out_d: Val, out_st: Val, need_ef: Val) -> Val {
    if inputs.is_none() {
        (None, reverse(need_ef), None)
    } else {
        let inp = head(inputs);
        let in_r = xal_realpath_missing(inp);
        if in_r.is_none() {
            (None, inputs, true)
        } else if ((out_r == in_r) || (out_d == in_r)) {
            (inp, None, None)
        } else if (al_truthy(&(out_st)) && al_truthy(&(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(inp))))) {
            xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, cons(inp, need_ef))
        } else {
            xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, need_ef)
        }
    }
}

/// Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
// !caps: (!fs-ro !exec !try)
pub fn xal_output_input_alias(output: Val, inputs: Val) -> Val {
    let (out_r, _out_p, out_d) = xal_resolve_out_native(output);
    if out_r.is_none() {
        xal_output_input_alias_loop(output, inputs, 16)
    } else {
        let (hit, need_ef, full_fb) = xal_output_input_alias_native_loop(inputs, out_r, out_d, xal_stat_quiet(output), None);
        if al_truthy(&(hit)) {
            (hit, None)
        } else if al_truthy(&(full_fb)) {
            xal_output_input_alias_loop(output, inputs, 16)
        } else if need_ef.is_none() {
            (None, None)
        } else {
            xal_output_input_alias_loop(output, inputs, 16)
        }
    }
}

/// Normalize target triples (x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios,
/// aarch64-apple-ios-sim, x86_64-pc-windows-msvc) or return nil on invalid targets.
pub fn xal_norm_target(tgt: String) -> Val {
    if ((tgt == "x86_64-linux") || (tgt == "x86-64-linux")) {
        "x86_64-linux"
    } else if ((tgt == "aarch64-linux") || (tgt == "arm64-linux") || (tgt == "aarch64") || (tgt == "arm64")) {
        "aarch64-linux"
    } else if ((tgt == "aarch64-apple-darwin") ||
        (tgt == "arm64-darwin") ||
        (tgt == "macos-arm64") ||
        (tgt == "arm64-apple-darwin")) {
        "aarch64-apple-darwin"
    } else if ((tgt == "aarch64-apple-ios") || (tgt == "arm64-ios") || (tgt == "arm64-apple-ios")) {
        "aarch64-apple-ios"
    } else if ((tgt == "aarch64-apple-ios-sim") || (tgt == "arm64-ios-sim") || (tgt == "arm64-apple-ios-sim")) {
        "aarch64-apple-ios-sim"
    } else if ((tgt == "x86_64-pc-windows-msvc") ||
        (tgt == "x86-64-pc-windows-msvc") ||
        (tgt == "x86-64-windows") ||
        (tgt == "x86_64-windows") ||
        (tgt == "win64")) {
        "x86_64-pc-windows-msvc"
    } else {
        None
    }
}

/// Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
/// Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
// !caps: (!fs-ro !exec !try)
pub fn xal_preflight_build(cache_dir: Val, out_elf: Val) -> Val {
    if (cache_dir.is_none() ||
        (cache_dir.len() == 0) ||
        al_truthy(&(xal_has_bad_ctrl_p(cache_dir))) ||
        (!xal_path_symlink_hit(cache_dir).is_none())) {
        (sym("bad-cache"), None, None, None, None)
    } else {
        let env_buf = xal_read_proc_env();
        let cdir_clean = xal_strip_trail_slashes(cache_dir);
        let cdir_lst = xal_lstat_or_err(cdir_clean);
        if env_buf.is_none() {
            (sym("fallback"), None, None, None, None)
        } else if (al_eq(cdir_lst, sym("err")) ||
            (al_truthy(&(cdir_lst)) && ((nth(2, cdir_lst) & 61440) == 40960))) {
            (sym("bad-cache"), None, None, None, None)
        } else {
            let (raw_kf, _exp_kf) = xal_default_key_from_env(env_buf);
            let raw_kd = if (al_truthy(&(raw_kf)) && (raw_kf.len() > 1) && (al_at(raw_kf, 0) == 47)) {
                xal_strip_trail_slashes(xal_path_dirname(raw_kf))
            } else {
                None
            };
            let raw_od = xal_path_dirname(out_elf);
            let cdir_r = if (al_truthy(&(cdir_lst)) && al_truthy(&(nth(3, cdir_lst)))) {
                xal_realpath_missing(cdir_clean)
            } else {
                None
            };
            let kd_lst = (if al_truthy(&(raw_kd)) { xal_lstat_quiet(raw_kd) } else { None });
            let kd_sym = (if al_truthy(&(kd_lst)) { ((nth(2, kd_lst) & 61440) == 40960) } else { None });
            let kdir_r = if (al_truthy(&(kd_lst)) && al_truthy(&(nth(3, kd_lst))) && (!al_truthy(&(kd_sym)))) {
                xal_realpath_missing(raw_kd)
            } else {
                None
            };
            let kf_r = (if al_truthy(&(kdir_r)) { xal_path_join(kdir_r, xal_path_basename(raw_kf)) } else { None });
            let kf_lst = (if al_truthy(&(kf_r)) { xal_lstat_quiet(kf_r) } else { None });
            let od_r = xal_realpath_missing(raw_od);
            let od_st = (if al_truthy(&(od_r)) { xal_stat_quiet(od_r) } else { None });
            if al_truthy(&(kd_sym)) {
                (sym("bad-key"), None, None, None, None)
            } else if (cdir_r.is_none() ||
                kdir_r.is_none() ||
                kf_r.is_none() ||
                kf_lst.is_none() ||
                (!((nth(2, kf_lst) & 61440) == 32768)) ||
                od_r.is_none() ||
                od_st.is_none() ||
                (!(al_truthy(&(nth(3, od_st)))))) {
                (sym("fallback"), None, None, None, None)
            } else {
                let (need_tmp, need_old) = xal_cache_reap_needs(cdir_r);
                let script = concat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; ", xal_bsd_host_script(), xal_chk_pfx_script(), xal_sh_me_script(), xal_pgsafe_defs_script(), "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; ", "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; ", "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; ", "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; ", "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; ", "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_e=0; _over=0; ", "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do ", "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; ", "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; ", "if [ \"$_over\" -eq 1 ]; then exit 10; fi; ", "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; ", "_nl=$(printf '\\n_'); _nl=${_nl%_}; ", "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; ", "chk_anc() { [ \"$_f\" = directory ] || exit $2; ", "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; ", "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; ", "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; ", "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; ", "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; ", "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; ", "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; ", "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; ", "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; ", "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; ", "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; ", "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; ", "shift; done; unset IFS; set +f; ", "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; ", "directory=$cdir; ", (if al_truthy(&(need_tmp)) { xal_reap_stale_tmps_script() } else { "" }), (if al_truthy(&(need_old)) { xal_reap_old_format_script() } else { "" }), "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then ", "printf 'P%s' \"$odir\"; ", "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi");
                let res = sys_exec(vec!["/bin/sh", "-c", script, "_", cdir_clean, cdir_r, raw_kd, kdir_r, kf_r, od_r], "");
                let rc = head(res);
                let out = head(tail(res));
                if (rc == 11) {
                    (sym("bad-cache"), None, None, None, None)
                } else if (rc == 12) {
                    (sym("bad-key"), None, None, None, None)
                } else if (rc == 13) {
                    (sym("bad-out"), None, None, None, None)
                } else if ((!(rc == 0)) || (out.len() < 2)) {
                    (sym("fallback"), None, None, None, None)
                } else {
                    let raw_sec = xal_read_input(kf_r);
                    let sec = (if al_truthy(&(raw_sec)) { xal_trim_trail_lf(raw_sec, raw_sec.len()) } else { None });
                    let tag = al_at(out, 0);
                    let spath = (&out[1..out.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    let sinfo = (if (tag == 80) { vec![sym("priv"), spath, ""] } else { vec![sym("stage"), spath] });
                    if (sec.is_none() || (sec.len() < 32)) {
                        xal_cleanup_stage_info(sinfo);
                        (sym("bad-key"), None, None, None, None)
                    } else {
                        (sym("ok"), cdir_r, kf_r, sec, sinfo)
                    }
                }
            }
        }
    }
}

/// Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
/// returning a clear error string (nil when the directory is accessible or does not exist yet).
// !caps: (!fs-ro !try)
pub fn xal_cache_dir_access_err(cache_dir: String) -> Val {
    let c = xal_strip_trail_slashes(cache_dir);
    let st = xal_lstat_or_err(c);
    if al_eq(st, sym("err")) {
        concat("Cannot access XAO cache directory (permission denied or not a directory): ", cache_dir)
    } else if (al_truthy(&(st)) &&
        al_truthy(&(nth(3, st))) &&
        al_eq(xal_lstat_or_err(xal_path_join(c, ".")), sym("err"))) {
        concat("Cannot access XAO cache directory (permission denied): ", cache_dir)
    } else {
        None
    }
}

/// Run the independent filesystem preflight while the coordinator hashes compiler bytes.
// local
// !caps: (!fs-ro !exec !actors !try)
fn xal_preflight_worker(parent: Pid, cache_dir: String, out_elf: String) -> Val {
    let res = xa_try(
        (|| {
            let (status, dir, key, secret, stage) = xal_preflight_build(cache_dir, out_elf);
            vec![status, dir, key, secret, stage]
        })
    );
    send(parent, vec![sym("xal-preflight"), self_(), res])
}

/// Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
/// Serial/one-worker builds and small compiler files keep the cheaper sequential path.
// local
// !caps: (!fs-ro !exec !actors !try)
fn xal_preflight_and_key(cache_dir: String, out_elf: String, target: String, tc_mode: String, bytes: String, workers: i64) -> Val {
    if ((!(workers == 1)) && (bytes.len() >= 4194304)) {
        let worker = spawn(xal_preflight_worker, vec![self_(), cache_dir, out_elf]);
        let comp_key = xal_compiler_cache_key_tc(target, tc_mode, bytes);
        let r = {
            let __xar_msg = recv(); // recv-match
            if ((is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("xal-preflight"))) &&
                (|pid, result| (pid == worker))(__xar_msg[1], __xar_msg[2])) {
                let pid = __xar_msg[1];
                let result = __xar_msg[2];
                result
            } else {
                None
            }
        };
        if al_eq(al_at(r, 0), sym("ok")) {
            let p = al_at(r, 1);
            (al_at(p, 0), al_at(p, 1), al_at(p, 2), al_at(p, 3), al_at(p, 4), comp_key)
        } else {
            panic!("{}", al_at(r, 1));
        }
    } else {
        let (pstat, pdir, kp, sec, sinfo) = xal_preflight_build(cache_dir, out_elf);
        (pstat, pdir, kp, sec, sinfo, None)
    }
}

/// Encode typechecking, verification, float contraction, `-O2`, `--acr`/`--acr-coop`, and AArch64 LSE into the cache key.
pub fn xal_compiler_build_mode_ex(tc_mode: String, verify_ir: bool, fpc: String, o2: bool, acr_mode: String, a64_lse: String) -> String {
    let m0 = xal_compiler_build_mode(tc_mode, verify_ir, fpc);
    let m1 = (if al_truthy(&(o2)) { concat(m0, "+O2") } else { m0 });
    let m2 = (if (acr_mode == "acr") { concat(m1, "+acr") } else { (if (acr_mode == "acr-coop") { concat(m1, "+acr-coop") } else { m1 }) });
    xal_compiler_build_mode_lse(m2, a64_lse)
}

/// Detect the `+O2` optimization suffix in a compiler build mode.
pub fn xal_o2_mode_p(mode: String) -> bool {
    (string_find(mode, "+O2", 0) >= 0)
}

/// Recover the ACR runtime mode (`"acr-coop"`, `"acr"`, or `""`) from a compiler build mode.
pub fn xal_acr_mode_of(mode: String) -> String {
    if (string_find(mode, "+acr-coop", 0) >= 0) {
        "acr-coop"
    } else if (string_find(mode, "+acr", 0) >= 0) {
        "acr"
    } else {
        ""
    }
}

/// Recover the AArch64 LSE override flag (`"--no-a64-lse"`, `"--a64-lse"`, or `nil`) from a compiler build mode.
// local
fn xal_a64_lse_dd_flag(mode: String) -> Val {
    if (string_find(mode, "+no-a64-lse", 0) >= 0) {
        "--no-a64-lse"
    } else if (string_find(mode, "+a64-lse", 0) >= 0) {
        "--a64-lse"
    } else {
        None
    }
}

/// Recover the AArch64 dotprod override flag (`"--no-a64-dotprod"`, `"--a64-dotprod"`, or `nil`) from a build mode.
// local
fn xal_a64_dp_dd_flag(mode: String) -> Val {
    if (string_find(mode, "+no-a64-dotprod", 0) >= 0) {
        "--no-a64-dotprod"
    } else if (string_find(mode, "+a64-dotprod", 0) >= 0) {
        "--a64-dotprod"
    } else {
        None
    }
}

/// Compiler flags after `--` forwarded to user and stdlib compilation jobs (`--verify-ir` first for `xa-cli-verify-ir-p`).
pub fn xal_build_dd_flags_ext(mode: String) -> XalStrlist {
    let acr = xal_acr_mode_of(mode);
    let lse = xal_a64_lse_dd_flag(mode);
    let dp = xal_a64_dp_dd_flag(mode);
    append(
        (if al_truthy(&(xal_verify_ir_mode_p(mode))) { vec!["--verify-ir"] } else { None }),
        append(
            if (string_find(mode, "+fp-contract=fast", 0) >= 0) {
                vec!["--fp-contract=fast"]
            } else {
                None
            },
            append(
                (if al_truthy(&(xal_o2_mode_p(mode))) { vec!["-O2"] } else { None }),
                append(
                    (if (acr == "acr") { vec!["--acr"] } else { (if (acr == "acr-coop") { vec!["--acr-coop"] } else { None }) }),
                    append(
                        (if al_truthy(&(lse)) { vec![lse] } else { None }),
                        (if al_truthy(&(dp)) { vec![dp] } else { None })
                    )
                )
            )
        )
    )
}

/// Cache key for `_runtime_acr_<sha>.xao2`: keyed per compiler binary and target so one ACR runtime serves all modes.
pub fn xal_rt_acr_key(target: String, comp_key: String, comp_bytes: Val) -> String {
    if stringp(comp_bytes) {
        xal_hash16_multi(vec![xal_cache_format_ver(), target, "acr-rt1", sha256(comp_bytes)])
    } else {
        comp_key
    }
}

/// Probe before using the post-delimiter flag that older compilers would silently ignore.
// local
// !caps: !exec
fn xal_compiler_verify_ir_p(compiler: String) -> bool {
    let r = sys_exec(vec![compiler, "--call", "xa-cli-verify-ir-p", "--", "--verify-ir"], "");
    ((head(r) == 0) && (nth(1, r) == "t\n"))
}

/// Build with a compiler mode that encodes typechecking and optional IR verification for the cache.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_manifest_target_tc(manifest_path: Val, out_elf: Val, compiler_bin: Val, cache_dir: Val, wb_pair: Val, target: Val, tc_mode: Val) -> Val {
    let ntgt = xal_norm_target((if (target.is_none() || (target == "")) { "x86_64-linux" } else { target }));
    let tcm = (if (tc_mode.is_none() || (tc_mode == "")) { "" } else { tc_mode });
    let cacc = if (cache_dir.is_none() || (cache_dir == "")) {
        None
    } else {
        xal_cache_dir_access_err(cache_dir)
    };
    if ntgt.is_none() {
        (None, concat("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): ", target))
    } else if al_truthy(&(cacc)) {
        (None, cacc)
    } else {
        let bytes = xal_read_input(compiler_bin);
        if bytes.is_none() {
            (None, concat("Cannot read native compiler: ", compiler_bin))
        } else {
            let pre_plan = xal_path_join(cache_dir, xal_plan_file_name_for(ntgt));
            let (calias, cerr) = xal_output_cache_alias(out_elf, cache_dir, None, pre_plan, None);
            if al_truthy(&(cerr)) {
                (None, cerr)
            } else if al_truthy(&(calias)) {
                (None, calias)
            } else {
                let (upaths, merr) = xal_read_manifest(manifest_path);
                let (ialias, ierr) = if (!al_truthy(&(merr))) {
    xal_output_input_alias(out_elf, cons(compiler_bin, cons(manifest_path, upaths)))
} else {
    (None, None)
};
                if al_truthy(&(merr)) {
                    (None, merr)
                } else if al_truthy(&(ierr)) {
                    (None, ierr)
                } else if al_truthy(&(ialias)) {
                    (None, concat("XAO output aliases a build input: ", ialias))
                } else {
                    let (pstat, pdir, kp, sec, sinfo, pre_key) = xal_preflight_and_key(cache_dir, out_elf, ntgt, tcm, bytes, head(wb_pair));
                    if al_eq(pstat, sym("bad-cache")) {
                        (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                    } else if al_eq(pstat, sym("bad-key")) {
                        (None, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)")
                    } else if al_eq(pstat, sym("bad-out")) {
                        (None, "Cannot stage XAO output under an untrusted or inaccessible directory")
                    } else if al_eq(pstat, sym("ok")) {
                        let key = (if al_truthy(&(pre_key)) { pre_key } else { xal_compiler_cache_key_tc(ntgt, tcm, bytes) });
                        let sdir = if (al_truthy(&(sinfo)) && al_eq(al_at(sinfo, 0), sym("stage"))) {
                            al_at(sinfo, 1)
                        } else {
                            None
                        };
                        xal_build_manifest_private(manifest_path, out_elf, vec![None, key, compiler_bin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm], pdir, wb_pair)
                    } else {
                        let private_dir = xal_prepare_cache_dir(cache_dir);
                        if private_dir.is_none() {
                            (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                        } else {
                            let (secret, key_path, serr) = xal_resolve_cache_secret_with_path();
                            if al_truthy(&(serr)) {
                                (None, serr)
                            } else {
                                let key = (if al_truthy(&(pre_key)) { pre_key } else { xal_compiler_cache_key_tc(ntgt, tcm, bytes) });
                                xal_build_manifest_private(manifest_path, out_elf, vec![None, key, compiler_bin, secret, ntgt, key_path, None, bytes, None, upaths, tcm], private_dir, wb_pair)
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Top-level incremental manifest builder defaulting to normal typechecking.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_manifest_target(manifest_path: Val, out_elf: Val, compiler_bin: Val, cache_dir: Val, wb_pair: Val, target: Val) -> Val {
    xal_build_manifest_target_tc(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target, "")
}

/// Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_rt_compile_worker(parent: Pid, job: Vec<Val>) -> Val {
    let err = xal_exec_compile_job(job);
    send(parent, vec![sym("rt-done"), self_(), err])
}

/// Wait for the background _runtime compilation actor (if spawned) and return its error status.
// !caps: !actors
pub fn xal_join_rt_actor(rt_pid: Val) -> Val {
    if rt_pid.is_none() {
        None
    } else {
        let __xar_msg = recv(); // recv-match
        if ((is_vec(__xar_msg) && __xar_msg.len() == 3 && (__xar_msg[0] == sym("rt-done"))) &&
            (|pid, err| (pid == rt_pid))(__xar_msg[1], __xar_msg[2])) {
            let pid = __xar_msg[1];
            let err = __xar_msg[2];
            err
        } else {
            None
        }
    }
}

/// Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_incr_pipeline(user_paths: Val, fstats: Val, src_map: Val, rt_x2: Val, rt_hit: Val, rt_raw: Val, rt_seq_job: Val, manifest_path: Val, out_elf: Val, compiler_bin: Val, comp_key: Val, compiler_label: Val, secret: Val, target: Val, is_a64: Val, cache_dir: Val, nw: Val, bss_size: Val, t_scan0: Val, tc_mode: Val) -> Val {
    xal_let_chain(
        xal_pipe_fail(),
        n_user(xal_list_len(user_paths))(
            bind_ok(
                eff_paths(eff_fstats, eff_src_map, pre_txt, xme_mowners, xme_iowners, mac_err),
                xal_prepare_macro_fstats_with(user_paths, fstats, src_map, comp_key, cache_dir, compiler_bin, secret, nw)
            ),
            sig_cache_path(xal_path_join(cache_dir, xal_sig_file_name_for(target))),
            sig_cache0(xal_load_sig_cache(secret, sig_cache_path)),
            {
                let (hashes, sizes, hit_map, misses) = xal_prep_all_sources(user_paths, eff_fstats, sig_cache0);
                None
            },
            miss_map(xal_run_scan_misses_with(misses, nw, eff_src_map)),
            changed(xal_first_missing_scan(misses, miss_map)),
            fail_when(changed, concat("Source changed during XAO build: ", changed)),
            {
                let (sums, sig_cache1, has_std_parse) = xal_merge_all_summaries(user_paths, hit_map, miss_map, sig_cache0);
                None
            },
            _sv(
                if (!misses.is_none()) {
                    xal_save_sig_cache(secret, sig_cache_path, sig_cache1)
                } else {
                    None
                }
            ),
            include_stdlib((!al_truthy(&(has_std_parse)))),
            scan_ns(al_wrap((sys_time_ns() - t_scan0))),
            t_comp0(sys_time_ns()),
            std_x2(xal_path_join(cache_dir, concat("_stdlib_", comp_key, ".xao2"))),
            std_raw0((if al_truthy(&(include_stdlib)) { xal_read_authentic(secret, std_x2) } else { None })),
            std_hit((if al_truthy(&(include_stdlib)) { (!std_raw0.is_none()) } else { true })),
            std_entry((if (target == "aarch64-linux") { "xa-compile-stdlib-xao-a64" } else { "xa-compile-stdlib-xao-air-x64" })),
            bj0(
                if (al_truthy(&(include_stdlib)) && (!al_truthy(&(std_hit)))) {
                    vec![vec![sym("base"), compiler_bin, std_entry, "_stdlib", cache_dir, std_x2, 500000, secret, tc_mode]]
                } else {
                    None
                }
            ),
            base_jobs((if al_truthy(&(rt_seq_job)) { cons(rt_seq_job, bj0) } else { bj0 })),
            {
                let (xif_jobs, xif_xps) = xal_xif_collect_loop_with(
                user_paths,
                eff_paths,
                hashes,
                sizes,
                0,
                comp_key,
                cache_dir,
                compiler_bin,
                secret,
                eff_src_map,
                None,
                None
            );
                None
            },
            fail_if(xal_run_compile_jobs(append(base_jobs, xif_jobs), nw)),
            std_raw(
                if (al_truthy(&(include_stdlib)) && std_raw0.is_none()) {
                    xal_read_authentic(secret, std_x2)
                } else {
                    std_raw0
                }
            ),
            bind_ok(
                std_obj(serr),
                if al_truthy(&(include_stdlib)) {
                    if std_raw.is_none() {
                        (None, concat("Missing or unauthenticated XAO2 cache file: ", std_x2))
                    } else {
                        xal_decode_xao2_safe(std_raw)
                    }
                } else {
                    (None, None)
                }
            ),
            gmap0(
                if al_truthy(&(include_stdlib)) {
                    {
                        let eb = al_at(std_obj, 14);
                        xal_seed_stdlib_sigs(eb, 0, eb.len(), HashMap::new())
                    }
                } else {
                    HashMap::new()
                }
            ),
            umap0(
                if al_truthy(&(include_stdlib)) {
                    xal_unpack_u64_map(al_at(std_obj, 16))
                } else {
                    HashMap::new()
                }
            ),
            cmap0(
                if al_truthy(&(include_stdlib)) {
                    xal_unpack_u64_map(al_at(std_obj, 18))
                } else {
                    HashMap::new()
                }
            ),
            {
                let (gmap1, umap, cmap) = xal_merge_all_sigs(sums, gmap0, umap0, cmap0);
                None
            },
            bind_ok(imap0(lerr), xal_xif_load_all(xif_xps, secret, 0, HashMap::new())),
            fail_if(
                al_or(
                    xal_xif_dup_check(0, xif_xps.len(), imap0, user_paths, HashMap::new()),
                    || if al_truthy(&(xal_xif_any_trait_p(0, xif_xps.len(), imap0))) {
                        {
                            let n_u = xif_xps.len();
                            let mod_exps = xal_prelude_mod_exports(pre_txt, xal_imap_mod_exports(0, n_u, imap0, HashMap::new()));
                            let mowners = xal_merge_owner_map(
                                xme_mowners,
                                xal_prelude_macro_owners(pre_txt, n_user, xal_macro_owner_map(user_paths, 0, HashMap::new()))
                            );
                            let iowners = xal_merge_owner_map(xme_iowners, xal_import_owner_map(user_paths, mod_exps, 0, HashMap::new()));
                            let sowners = xal_scope_owner_map(user_paths, mod_exps, 0, HashMap::new());
                            xal_xif_trait_collide_check_with(imap0, sums, n_u, user_paths, mowners, iowners, sowners)
                        }
                    } else {
                        None
                    }
                )
            ),
            bind_ok(
                imap(rerr),
                xal_xif_refine(
                    imap0,
                    xal_xif_context(imap0, n_user, HashMap::new()),
                    sums,
                    user_paths,
                    eff_paths,
                    hashes,
                    sizes,
                    comp_key,
                    cache_dir,
                    compiler_bin,
                    secret,
                    eff_src_map,
                    nw
                )
            ),
            sovr(xal_stdlib_overrides(sums, gmap0, HashMap::new())),
            ictx(
                xal_xif_with_pins(
                    xal_xif_context(imap, n_user, xal_sig_stdlib_overrides(0, n_user, imap, gmap0, sovr)),
                    xal_dbase_pins(imap0, n_user)
                )
            ),
            {
                let (gmap, umap2, cmap1) = xal_sig_override_sigs(map_keys(al_at(ictx, 2)), al_at(ictx, 2), al_at(ictx, 4), sovr, xal_xif_seed_gmap(map_keys(al_at(ictx, 2)), al_at(ictx, 2), gmap1), umap, cmap);
                None
            },
            cmap2(xal_xif_seed_impl_caps(map_keys(al_at(ictx, 2)), al_at(ictx, 2), cmap1)),
            raws0(
                {
                    let m0 = (if al_truthy(&(rt_raw)) { map_put(HashMap::new(), rt_x2, rt_raw) } else { HashMap::new() });
                    if al_truthy(&(std_raw)) {
                        map_put(m0, std_x2, std_raw)
                    } else {
                        m0
                    }
                }
            ),
            {
                let (user_x2s, comp_jobs, uhits, umisses, raws_map) = xal_plan_all_objs(user_paths, eff_paths, hashes, sizes, sums, vec![compiler_bin, comp_key, cache_dir, gmap, umap2, cmap2, secret, ictx, cons(target, tc_mode)], raws0);
                None
            },
            fail_if(xal_run_compile_jobs(comp_jobs, nw)),
            all_x2s(cons(rt_x2, (if al_truthy(&(include_stdlib)) { cons(std_x2, user_x2s) } else { user_x2s }))),
            btot(al_wrap((1 + (if al_truthy(&(include_stdlib)) { 1 } else { 0 })))),
            bhits(al_wrap(((if al_truthy(&(rt_hit)) { 1 } else { 0 }) + (if (al_truthy(&(include_stdlib)) && al_truthy(&(std_hit))) { 1 } else { 0 })))),
            hits(al_wrap((bhits + uhits))),
            misses_tot(al_wrap((al_wrap((btot - bhits)) + umisses))),
            meta(
                vec![
                    out_elf,
                    manifest_path,
                    compiler_label,
                    cache_dir,
                    n_user,
                    include_stdlib,
                    hits,
                    misses_tot,
                    uhits,
                    umisses,
                    rt_hit,
                    std_hit,
                    nw,
                    bss_size,
                    secret
                ]
            )
        ),
        vec![all_x2s, meta, scan_ns, t_comp0, None, raws_map]
    )
}

/// Wrap an incremental-pipeline error in its 6-slot result vector `#(nil nil 0 0 err nil)`.
// local
fn xal_pipe_fail(err: Val) -> Vec<Val> {
    vec![None, None, 0, 0, err, None]
}

/// Validate target/mode flags (`-O2` works on x86_64-linux and aarch64-linux; `--acr` is x86_64-linux only)
/// and probe the exact compiler snapshot before enabling verified jobs.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_miss_build(user_paths: Val, fstats: Val, src_map: Val, mkey: Val, plan_path: Val, manifest_path: Val, out_elf: Val, compiler_bin: Val, comp_bytes: Val, comp_key: Val, compiler_label: Val, secret: Val, target: Val, is_a64: Val, cache_dir: Val, nw: Val, bss_size: Val, t_tot0: Val, t_scan0: Val, stage_info: Val, tc_mode: Val) -> Val {
    if (al_truthy(&(is_a64)) && (!(xal_acr_mode_of(tc_mode) == ""))) {
        xal_fail_staged(stage_info, "--acr / --acr-coop in alien-link is currently supported for x86_64-linux only")
    } else if (al_truthy(&(xal_verify_ir_mode_p(tc_mode))) &&
        (!al_truthy(&(xal_compiler_verify_ir_p(compiler_bin))))) {
        xal_fail_staged(stage_info, "Compiler does not support --verify-ir")
    } else {
        xal_run_miss_build_checked(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
    }
}

/// Execute the object pipeline with the accepted compiler and save the authenticated plan.
// local
// !caps: (!io !fs !exec !actors !try)
fn xal_run_miss_build_checked(user_paths: Val, fstats: Val, src_map: Val, mkey: Val, plan_path: Val, manifest_path: Val, out_elf: Val, compiler_bin: Val, comp_bytes: Val, comp_key: Val, compiler_label: Val, secret: Val, target: Val, is_a64: Val, cache_dir: Val, nw: Val, bss_size: Val, t_tot0: Val, t_scan0: Val, stage_info: Val, tc_mode: Val) -> Val {
    let acr_p = (!(xal_acr_mode_of(tc_mode) == ""));
    let rt_x2 = if al_truthy(&(acr_p)) {
        xal_path_join(
            cache_dir,
            concat("_runtime_acr_", xal_rt_acr_key(target, comp_key, comp_bytes), ".xao2")
        )
    } else {
        xal_path_join(cache_dir, concat("_runtime_", comp_key, ".xao2"))
    };
    let rt_raw = xal_read_authentic(secret, rt_x2);
    let rt_hit = (!rt_raw.is_none());
    let rt_entry = (if (target == "aarch64-linux") { "xa-compile-rt-xao-a64" } else { (if al_truthy(&(acr_p)) { "xa-compile-rt-acr-xao-air-x64" } else { "xa-compile-rt-xao-air-x64" }) });
    let rt_bmode = if al_truthy(&(is_a64)) {
        {
            let m0 = (if (string_find(tc_mode, "+no-a64-lse", 0) >= 0) { "+no-a64-lse" } else { (if (string_find(tc_mode, "+a64-lse", 0) >= 0) { "+a64-lse" } else { "" }) });
            let m1 = (if (string_find(tc_mode, "+no-a64-dotprod", 0) >= 0) { concat(m0, "+no-a64-dotprod") } else { (if (string_find(tc_mode, "+a64-dotprod", 0) >= 0) { concat(m0, "+a64-dotprod") } else { m0 }) });
            if (m1 == "") {
                None
            } else {
                m1
            }
        }
    } else {
        None
    };
    let rt_job = if (!al_truthy(&(rt_hit))) {
        if al_truthy(&(rt_bmode)) {
            vec![
                sym("base"),
                compiler_bin,
                rt_entry,
                (if al_truthy(&(acr_p)) { "_runtime_acr" } else { "_runtime" }),
                cache_dir,
                rt_x2,
                200000,
                secret,
                rt_bmode
            ]
        } else {
            vec![
                sym("base"),
                compiler_bin,
                rt_entry,
                (if al_truthy(&(acr_p)) { "_runtime_acr" } else { "_runtime" }),
                cache_dir,
                rt_x2,
                200000,
                secret
            ]
        }
    } else {
        None
    };
    let rt_pid = if (al_truthy(&(rt_job)) && (nw > 1)) {
        spawn(xal_rt_compile_worker, vec![self_(), rt_job])
    } else {
        None
    };
    let rt_seq_job = (if (al_truthy(&(rt_job)) && (nw <= 1)) { rt_job } else { None });
    let pres = xal_t21a_run_pipe(
        (|| {
            xal_incr_pipeline(user_paths, fstats, src_map, rt_x2, rt_hit, rt_raw, rt_seq_job, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_scan0, tc_mode)
        })
    );
    let rt_err = xal_join_rt_actor(rt_pid);
    let pipe_err = al_at(pres, 4);
    if al_truthy(&(pipe_err)) {
        xal_fail_staged(stage_info, pipe_err)
    } else if al_truthy(&(rt_err)) {
        xal_fail_staged(stage_info, rt_err)
    } else {
        let all_x2s = al_at(pres, 0);
        let meta = al_at(pres, 1);
        let scan_ns = al_at(pres, 2);
        let comp_ns = al_wrap((sys_time_ns() - al_at(pres, 3)));
        let raws_map = al_at(pres, 5);
        let _sp = xal_save_plan(secret, plan_path, mkey, al_at(meta, 5), all_x2s);
        xal_finish_build_staged(all_x2s, None, raws_map, meta, t_tot0, scan_ns, comp_ns, stage_info)
    }
}

/// Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
// !caps: (!io !fs !try)
pub fn xal_ensure_cached_compiler_snap(cache_dir: Val, comp_key: Val, comp_bytes: Val) -> Val {
    let snap = xal_path_join(cache_dir, concat("_compiler_", comp_key, ".bin"));
    let st = xal_lstat_quiet(snap);
    if (al_truthy(&(st)) &&
        ((nth(2, st) & 61440) == 32768) &&
        (head(st) == comp_bytes.len()) &&
        (!((nth(2, st) & 64) == 0)) &&
        al_truthy(&({
            let existing = xal_read_input(snap);
            (if al_truthy(&(existing)) { (existing == comp_bytes) } else { None })
        }))) {
        snap
    } else {
        let wr = xa_try(
            (|| {
                xal_atomic_write(comp_bytes, snap, 448, "comp")
            })
        );
        if (al_eq(al_at(wr, 0), sym("ok")) && al_truthy(&(al_at(wr, 1)))) {
            snap
        } else {
            None
        }
    }
}

/// Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_run_miss_with_compiler(user_paths: Val, fstats: Val, src_map: Val, mkey: Val, plan_path: Val, manifest_path: Val, out_elf: Val, compiler_bin: Val, comp_bytes: Val, comp_key: Val, compiler_label: Val, secret: Val, target: Val, is_a64: Val, cache_dir: Val, nw: Val, bss_size: Val, t_tot0: Val, t_scan0: Val, stage_info: Val, tc_mode: Val) -> Val {
    if (!compiler_bin.is_none()) {
        xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
    } else if comp_bytes.is_none() {
        xal_fail_staged(stage_info, "Cannot write the native compiler snapshot")
    } else {
        let cached_snap = xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes);
        if al_truthy(&(cached_snap)) {
            xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, cached_snap, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
        } else {
            let (dir, err) = xal_output_staging(out_elf);
            if al_truthy(&(err)) {
                xal_fail_staged(stage_info, err)
            } else {
                let snapshot = xal_path_join(dir, "compiler");
                let written = xa_try(
                    (|| {
                        bytes_write_file(comp_bytes, snapshot, 448)
                    })
                );
                if al_eq(al_at(written, 0), sym("ok")) {
                    let (stats, build_err) = xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, snapshot, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode);
                    xal_rm_temp_dir(dir);
                    (stats, build_err)
                } else {
                    xal_rm_temp_dir(dir);
                    xal_cleanup_stage_info(stage_info);
                    (None, "Cannot write the native compiler snapshot")
                }
            }
        }
    }
}

/// Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_manifest_private(manifest_path: String, out_elf: String, compiler: Vec<Val>, cache_dir: String, wb_pair: XalIntpair) -> Val {
    let workers = head(wb_pair);
    let bss_size = tail(wb_pair);
    let t_tot0 = sys_time_ns();
    let compiler_bin = al_at(compiler, 0);
    let comp_key = al_at(compiler, 1);
    let compiler_label = al_at(compiler, 2);
    let secret = al_at(compiler, 3);
    let raw_target = al_vec_get_or(compiler, 4, "x86_64-linux");
    let key_path = al_vec_get_or(compiler, 5, None);
    let staging_dir = al_vec_get_or(compiler, 6, None);
    let comp_bytes = al_vec_get_or(compiler, 7, None);
    let stage_info = al_vec_get_or(compiler, 8, None);
    let pre_upaths = al_vec_get_or(compiler, 9, None);
    let tc_mode = al_vec_get_or(compiler, 10, "");
    let target = xal_norm_target((if (raw_target.is_none() || (raw_target == "")) { "x86_64-linux" } else { raw_target }));
    let is_a64 = (target == "aarch64-linux");
    if target.is_none() {
        xal_fail_staged(stage_info, concat("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): ", raw_target))
    } else if ((workers < 0) || (workers > 64)) {
        xal_fail_staged(stage_info, "Invalid workers (must be 0..64)")
    } else if ((bss_size < 0) || (bss_size > 268435456)) {
        xal_fail_staged(stage_info, "Invalid bss-size (must be 0..268435456)")
    } else if (al_truthy(&(xal_dbg_mode_p(tc_mode))) &&
        (!((target == "x86_64-linux") || (target == "aarch64-linux")))) {
        xal_fail_staged(stage_info, concat("-g / --debug-prefix-map is only supported on Linux ELF64 targets (x86_64-linux, aarch64-linux), not ", target))
    } else if (target == "aarch64-apple-darwin") {
        xal_build_macho_manifest(manifest_path, out_elf, compiler, cache_dir, wb_pair, t_tot0)
    } else if ((target == "aarch64-apple-ios") ||
        (target == "aarch64-apple-ios-sim") ||
        (target == "x86_64-pc-windows-msvc")) {
        xal_build_ext_target_manifest(target, manifest_path, out_elf, compiler, cache_dir, wb_pair, t_tot0)
    } else if al_truthy(&(xal_dbg_mode_p(tc_mode))) {
        xal_build_linux_dbg_manifest(target, manifest_path, out_elf, compiler, cache_dir, wb_pair, t_tot0)
    } else {
        xal_let_chain(
            xal_fail_staged(stage_info),
            (nw((if (workers <= 0) { 4 } else { workers })))(
                t_scan0(sys_time_ns()),
                plan_path(xal_path_join(cache_dir, xal_plan_file_name_for(target))),
                bind_ok(calias(cerr), xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir)),
                fail_if(calias),
                {
                    let (user_paths, merr) = (if al_truthy(&(pre_upaths)) { (pre_upaths, None) } else { xal_read_manifest(manifest_path) });
                    None
                },
                {
                    let (alias, alias_err) = if ((!al_truthy(&(merr))) && pre_upaths.is_none()) {
                    xal_output_input_alias(out_elf, cons(compiler_label, cons(manifest_path, user_paths)))
                } else {
                    (None, None)
                };
                    None
                },
                fail_if(merr),
                fail_if(alias_err),
                fail_when(alias, concat("XAO output aliases a build input: ", alias)),
                bind_ok(fstats(src_map, ferr), xal_hash_all_sources_with_srcs(user_paths, nw)),
                n_user(xal_list_len(user_paths)),
                mkey(xal_manifest_key(comp_key, fstats)),
                {
                    let (plan_ok, p_inc_std, p_x2s, p_raws) = xal_try_load_plan_par(secret, plan_path, mkey, cache_dir, nw);
                    None
                }
            ),
            if al_truthy(&(plan_ok)) {
                {
                    let scan_ns = al_wrap((sys_time_ns() - t_scan0));
                    let n_all = xal_list_len(p_x2s);
                    let meta = vec![
                        out_elf,
                        manifest_path,
                        compiler_label,
                        cache_dir,
                        n_user,
                        p_inc_std,
                        n_all,
                        0,
                        n_user,
                        0,
                        true,
                        true,
                        nw,
                        bss_size,
                        secret
                    ];
                    xal_finish_build_staged(p_x2s, p_raws, None, meta, t_tot0, scan_ns, 0, stage_info)
                }
            } else {
                {
                    let dup_err = xal_manifest_dup_err_with_srcs(user_paths, nw, src_map);
                    if stringp(dup_err) {
                        xal_fail_staged(stage_info, dup_err)
                    } else {
                        xal_run_miss_with_compiler(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
                    }
                }
            }
        )
    }
}

/// Module prefix of a qualified name (`m` of `m/f`), or "" for an unqualified name, as `xa-tr-name-mod` reads it.
pub fn xal_tgen_mod_of(nm: String) -> String {
    let sl = xal_xif_last_slash(nm, 0, nm.len(), -1);
    if (sl <= 0) {
        ""
    } else {
        (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// A published name: non-empty, lowercase, outside the reserved `__xat_` namespace.
pub fn xal_tgen_name_p(nm: Val) -> bool {
    (
        stringp(nm) &&
        ((nm.len() > 0) && ((nm == string_downcase(nm)) && (string_find(nm, "__xat_", 0) < 0)))
    )
}

/// An integer in `[lo, hi)`.
pub fn xal_tgen_int_in_p(x: Val, lo: i64, hi: i64) -> bool {
    (numberp(x) && ((!f64p(x)) && ((x >= lo) && (x < hi))))
}

/// One generic header entry: a bare type or effect parameter, or a constrained `(a Trait ...)` list of symbols.
pub fn xal_tgen_tp_p(x: Val) -> bool {
    if (symbolp(x) && (!x.is_none())) {
        true
    } else {
        if pairp(x) {
            if al_truthy(&(xal_xif_proper_list_p(x))) {
                (if pairp(tail(x)) { xal_xif_sym_list_p(x) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Every entry of a header tail is a valid generic parameter, and at least one (`seen`) carries a trait constraint.
pub fn xal_tgen_tps_p(xs: Val, seen: bool) -> bool {
    if xs.is_none() {
        seen
    } else if (pairp(xs) && symbolp(head(xs)) && (string_downcase(head(xs).to_string()) == ":where")) {
        xal_t15_where_p(tail(xs))
    } else if (pairp(xs) && al_truthy(&(xal_tgen_tp_p(head(xs))))) {
        xal_tgen_tps_p(tail(xs), (if al_truthy(&(seen)) { seen } else { pairp(head(xs)) }))
    } else {
        None
    }
}

/// The template definition: a proper `def`/`def-`/`defun`/`defun-local` form defining exactly `nm` under a
/// constrained generic header, with a proper parameter list and a body.
pub fn xal_tgen_def_p(f: Val, nm: String) -> bool {
    if pairp(f) {
        if al_truthy(&(xal_xif_proper_list_p(f))) {
            if (xal_list_len(f) >= 4) {
                if symbolp(head(f)) {
                    if (!head(f).is_none()) {
                        if al_truthy(&({
                                let h = string_downcase(head(f).to_string());
                                ((h == "def") || ((h == "def-") || ((h == "defun") || (h == "defun-local"))))
                            })) {
                            if al_truthy(&({
                                    let hdr = nth(1, f);
                                    if pairp(hdr) {
                                        if al_truthy(&(xal_xif_proper_list_p(hdr))) {
                                            if symbolp(head(hdr)) {
                                                if (!head(hdr).is_none()) {
                                                    if (string_downcase(head(hdr).to_string()) == nm) {
                                                        xal_tgen_tps_p(tail(hdr), None)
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
                                })) {
                                if al_truthy(&(xal_xif_proper_list_p(nth(2, f)))) {
                                    xal_tgen_has_body_p(tail(tail(tail(f))))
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

/// The link list: `("<fn>" <ar> <umask> <cmask> <pub> <stub>)` entries naming functions of the template's own module
/// (a top-level template links only public top-level functions), an arity below 4096, a non-negative fixnum unique
/// mask, a capability mask of defined bits (0..9) and a body-less `defun` stub of exactly that name and arity.
pub fn xal_tgen_links_p(ls: Val, mod_: String) -> bool {
    if ls.is_none() {
        true
    } else if (!pairp(ls)) {
        None
    } else {
        let e = head(ls);
        if pairp(e) {
            if al_truthy(&(xal_xif_proper_list_p(e))) {
                if (xal_list_len(e) == 6) {
                    if al_truthy(&(xal_tgen_name_p(nth(0, e)))) {
                        if (xal_tgen_mod_of(nth(0, e)) == mod_) {
                            if al_truthy(&(xal_tgen_int_in_p(nth(1, e), 0, 4096))) {
                                if numberp(nth(2, e)) {
                                    if (!(f64p(nth(2, e)))) {
                                        if (nth(2, e) >= 0) {
                                            if (nth(2, e) <= 1152921504606846975) {
                                                if al_truthy(&(xal_tgen_int_in_p(nth(3, e), 0, 1024))) {
                                                    if ((nth(4, e)).is_none() || al_eq(nth(4, e), true)) {
                                                        if ((!(mod_ == "")) || al_eq(nth(4, e), true)) {
                                                            if al_truthy(&(xal_tgen_stub_p(nth(5, e), nth(0, e), nth(1, e)))) {
                                                                xal_tgen_links_p(tail(ls), mod_)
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
}

/// The tail of a stub after its parameters: an optional `-> <ret>`, an optional capability spec, then the `nil` body.
pub fn xal_tgen_stub_tail_p(xs: Val) -> bool {
    let r1 = (if (pairp(xs) && al_eq(head(xs), sym("->")) && pairp(tail(xs))) { tail(tail(xs)) } else { xs });
    let r2 = if (pairp(r1) && pairp(tail(r1)) && al_truthy(&(xal_tgen_cap_spec_p(head(r1))))) {
        tail(r1)
    } else {
        r1
    };
    (pairp(r2) && (head(r2).is_none() && tail(r2).is_none()))
}

/// A capability spec: a `!cap` symbol or a non-empty proper list of them.
pub fn xal_tgen_cap_spec_p(x: Val) -> bool {
    al_or(
        xal_tgen_bang_p(x),
        || if pairp(x) {
            (if al_truthy(&(xal_xif_proper_list_p(x))) { xal_tgen_all_bang_p(x) } else { None })
        } else {
            None
        }
    )
}

/// A non-nil symbol spelled with a leading `!`.
pub fn xal_tgen_bang_p(x: Val) -> bool {
    (
        symbolp(x) &&
        ((!x.is_none()) && ((x.to_string().len() > 1) && (al_at(x.to_string(), 0) == 33)))
    )
}

/// Every element of a proper list is a `!` symbol.
pub fn xal_tgen_all_bang_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(&(xal_tgen_bang_p(head(xs)))) {
        xal_tgen_all_bang_p(tail(xs))
    } else {
        None
    }
}

/// A template body follows the parameters, an optional `-> <ret>` and an optional capability spec.
pub fn xal_tgen_has_body_p(xs: Val) -> bool {
    let r1 = (if (pairp(xs) && al_eq(head(xs), sym("->")) && pairp(tail(xs))) { tail(tail(xs)) } else { xs });
    let r2 = if (pairp(r1) && pairp(tail(r1)) && al_truthy(&(xal_tgen_cap_spec_p(head(r1))))) {
        tail(r1)
    } else {
        r1
    };
    pairp(r2)
}

/// A link-list signature stub: `(defun <hdr> (<params>) [-> <ret>] [<caps>] nil)` defining exactly `nm` under a plain
/// or unconstrained generic header, with `ar` parameters and no `&rest` tail.
pub fn xal_tgen_stub_p(st: Val, nm: String, ar: i64) -> bool {
    if pairp(st) {
        if al_truthy(&(xal_xif_proper_list_p(st))) {
            if al_eq(head(st), sym("defun")) {
                if (xal_list_len(st) >= 4) {
                    if al_truthy(&(xal_tgen_stub_tail_p(tail(tail(tail(st)))))) {
                        if al_truthy(&({
                                let hdr = nth(1, st);
                                if (symbolp(hdr) && (!hdr.is_none()) && (string_downcase(hdr.to_string()) == nm)) {
                                    true
                                } else {
                                    if pairp(hdr) {
                                        if al_truthy(&(xal_xif_proper_list_p(hdr))) {
                                            if symbolp(head(hdr)) {
                                                if (!head(hdr).is_none()) {
                                                    if (string_downcase(head(hdr).to_string()) == nm) {
                                                        xal_xif_sym_list_p(tail(hdr))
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
                            })) {
                            if al_truthy(&(xal_xif_proper_list_p(nth(2, st)))) {
                                (
                                    (!(al_truthy(&(xal_tgen_has_rest_p(nth(2, st)))))) &&
                                    (xal_xif_param_count(nth(2, st), 0) == ar)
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Whether a parameter list carries an `&rest` marker.
pub fn xal_tgen_has_rest_p(ps: Val) -> bool {
    if (!pairp(ps)) {
        None
    } else if (symbolp(head(ps)) &&
        (!head(ps).is_none()) &&
        (string_downcase(head(ps).to_string()) == "&rest")) {
        true
    } else {
        xal_tgen_has_rest_p(tail(ps))
    }
}

/// Validate one parsed `__xa_tgen_meta` record, mirroring `xa-tgx-valid-meta-p` in src/xa_comp_traits.aln.
pub fn xal_tgen_valid_p(f: Val) -> bool {
    if pairp(f) {
        if al_truthy(&(xal_xif_proper_list_p(f))) {
            if (xal_list_len(f) == 6) {
                if al_truthy(&(xal_tgen_name_p(nth(1, f)))) {
                    if ((nth(2, f)).is_none() || al_eq(nth(2, f), true)) {
                        if al_truthy(&(xal_tgen_def_p(nth(3, f), nth(1, f)))) {
                            if al_truthy(&(xal_tgen_links_p(nth(4, f), xal_tgen_mod_of(nth(1, f))))) {
                                xal_tgen_frees_p(nth(5, f))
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

/// The free-reference list: a proper list of published names.
pub fn xal_tgen_frees_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(&(xal_tgen_name_p(head(xs))))) {
        xal_tgen_frees_p(tail(xs))
    } else {
        None
    }
}

/// Parsed `__xa_tgen_meta` records among a list of pulled metadata texts, plus the import shape of the Wave-T18E
/// parameterized-impl and default-method records (`xal-xu-tgen-forms`), whose link and free lists work the same way.
pub fn xal_tgen_forms(metas: XalStrlist, acc: Vec<Val>) -> Vec<Val> {
    if metas.is_none() {
        acc
    } else {
        xal_tgen_forms(tail(metas), if al_truthy(&(string_eq_at(head(metas), 0, "(__xa_tgen_meta"))) {
            {
                let r = try_parse_lisp(head(metas));
                if (al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) {
                    cons(head(al_at(r, 1)), acc)
                } else {
                    acc
                }
            }
        } else {
            xal_xu_tgen_forms(head(metas), acc)
        })
    }
}

/// Adds every string of a list to a set unless `self` (the caller's own definitions) holds it.
pub fn xal_tgen_add_names(xs: Val, self_: XalStrset, acc: XalStrset) -> XalStrset {
    if (!pairp(xs)) {
        acc
    } else if self_.contains_key(head(xs)) {
        xal_tgen_add_names(tail(xs), self_, acc)
    } else {
        xal_tgen_add_names(tail(xs), self_, map_put(acc, head(xs), true))
    }
}

/// Adds the link-list names of one record to a set unless `self` holds them.
pub fn xal_tgen_add_links(ls: Val, self_: XalStrset, acc: XalStrset) -> XalStrset {
    if (!pairp(ls)) {
        acc
    } else if self_.contains_key(nth(0, head(ls))) {
        xal_tgen_add_links(tail(ls), self_, acc)
    } else {
        xal_tgen_add_links(tail(ls), self_, map_put(acc, nth(0, head(ls)), true))
    }
}

/// The candidate references the imported templates of a record list add to a caller: each record's free
/// references and linked functions, never a name the caller defines itself (a caller definition must not be
/// overridden by an extern, and one that collides with a template reference is refused by the caller's compile).
pub fn xal_tgen_tokens(fs: Vec<Val>, self_: XalStrset, acc: XalStrset) -> XalStrset {
    if fs.is_none() {
        acc
    } else {
        xal_tgen_tokens(tail(fs), self_, xal_tgen_add_links(nth(4, head(fs)), self_, xal_tgen_add_names(nth(5, head(fs)), self_, acc)))
    }
}

/// Extern entry value of one link-list entry, in the `xal-ext-sig-val` shape.
pub fn xal_tgen_ext_val(e: Val) -> Val {
    let ar = nth(1, e);
    let um = nth(2, e);
    let cm = nth(3, e);
    if (cm > 0) {
        cons(ar, cons(um, cm))
    } else if (um > 0) {
        cons(ar, um)
    } else {
        ar
    }
}

/// Map of the externs the link lists of a record list declare, `name -> extern value`.
pub fn xal_tgen_link_map(fs: Vec<Val>, acc: HashMap<String, Val>) -> HashMap<String, Val> {
    if fs.is_none() {
        acc
    } else {
        xal_tgen_link_map(tail(fs), xal_tgen_link_map_one(nth(4, head(fs)), acc))
    }
}

/// Adds one record's link-list entries to an extern map.
pub fn xal_tgen_link_map_one(ls: Val, acc: HashMap<String, Val>) -> HashMap<String, Val> {
    if (!pairp(ls)) {
        acc
    } else {
        xal_tgen_link_map_one(tail(ls), map_put(acc, nth(0, head(ls)), xal_tgen_ext_val(head(ls))))
    }
}

/// Pull closure of a unit's imported templates: their symbols are scanned like the unit's own candidate references,
/// pulling the sibling units and signatures they name, until no new symbol appears (bounded, since each round only
/// grows `toks`). Returns (vec mods sigs toks forms).
pub fn xal_tgen_extend(self_: i64, ictx: Vec<Val>, mods: Val, sigs: Val, toks: XalStrset, rounds: i64, own: XalStrset) -> Vec<Val> {
    let fs = xal_tgen_forms(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), None);
    let ntoks = xal_tgen_tokens(fs, own, toks);
    if (fs.is_none() || (ntoks.len() == toks.len()) || (rounds > 64)) {
        vec![mods, sigs, ntoks, fs]
    } else {
        let bin = xal_xif_names_bin(xal_sort_str_list(map_keys(ntoks)), None);
        let r = xal_xif_scan_cands(bin, 0, bin.len(), self_, ictx, mods, sigs);
        let seed = xal_xif_closure_seed(
            map_keys(al_at(r, 1)),
            al_at(ictx, 2),
            map_keys(al_at(r, 0)),
            al_at(ictx, 0),
            None
        );
        let m2 = xal_xif_meta_closure(seed, self_, ictx, al_at(r, 0));
        xal_tgen_extend(self_, ictx, m2, al_at(r, 1), ntoks, al_wrap((rounds + 1)), own)
    }
}

/// Adds the names of a packed `[u32 len, name]*` table to a set: applied to a unit's XSG8 pruned references, the
/// names it both references and defines itself (public, `def-` and module members alike).
pub fn xal_tgen_bin_names(bin: String, pos: i64, n: i64, acc: Val) -> XalStrset {
    if (pos >= n) {
        acc
    } else {
        let (nm, np) = xal_read_str_at(bin, pos);
        xal_tgen_bin_names(bin, np, n, map_put(acc, nm, true))
    }
}

/// Adds the extern entries of a template link map that a unit's externs alist does not already carry.
pub fn xal_tgen_add_externs(exts: Vec<XalStranypair>, lm: HashMap<String, Val>) -> Vec<XalStranypair> {
    if (lm.len() == 0) {
        exts
    } else {
        let have = xal_tgen_ext_names(exts, HashMap::new());
        xal_tgen_add_externs_loop(map_keys(lm), lm, have, exts)
    }
}

/// The names of an externs alist.
pub fn xal_tgen_ext_names(exts: Vec<XalStranypair>, acc: XalStrset) -> XalStrset {
    if exts.is_none() {
        acc
    } else {
        xal_tgen_ext_names(tail(exts), map_put(acc, head(head(exts)), true))
    }
}

/// Appends every link-map entry whose name `have` lacks.
pub fn xal_tgen_add_externs_loop(ks: XalStrlist, lm: HashMap<String, Val>, have: XalStrset, acc: Vec<XalStranypair>) -> Vec<XalStranypair> {
    if ks.is_none() {
        acc
    } else {
        xal_tgen_add_externs_loop(tail(ks), lm, have, (if have.contains_key(head(ks)) { acc } else { cons(cons(head(ks), lm.get(head(ks))), acc) }))
    }
}

/// A COMDAT symbol: the function or closure symbol of a compiler-generated `__xat_` definition (a template instance
/// or impl helper). No source definition can spell such a name (compiler and linker reject it), and every unit derives
/// it identically from one published template and the manifest's single impl per `(trait, type)`.
pub fn xal_comdat_sym_p(sym_2: String) -> bool {
    if al_truthy(&(al_or(string_eq_at(sym_2, 0, "xfn:"), || string_eq_at(sym_2, 0, "xclo:")))) {
        (string_find(sym_2, "__xat_", 0) >= 0)
    } else {
        None
    }
}

/// Lowercase function name a `xfn:` / `xclo:` symbol carries (the CAP_EXPORT / UNIQ_EXPORT key).
pub fn xal_dup_sym_fn(sym_2: String) -> String {
    string_downcase((&sym_2[(if al_truthy(&(string_eq_at(sym_2, 0, "xfn:"))) { 4 } else { 5 })..sym_2.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
}

/// Two definers of one COMDAT symbol must export the same capability, uniqueness and (Wave-T18) borrow masks for it.
pub fn xal_comdat_agree_p(sym_2: String, a: Vec<Val>, b: Vec<Val>) -> bool {
    let fn_ = xal_dup_sym_fn(sym_2);
    if al_truthy(&(xal_t18c_comdat_bor_agree_p(fn_, a, b))) {
        (
            ((xal_unpack_u64_map(al_at(a, 18))).get(fn_) == (xal_unpack_u64_map(al_at(b, 18))).get(fn_)) &&
            ((xal_unpack_u64_map(al_at(a, 16))).get(fn_) == (xal_unpack_u64_map(al_at(b, 16))).get(fn_))
        )
    } else {
        None
    }
}

/// Wave-T15 (Section 3.6): two definers of one COMDAT symbol fold only when both record a generated-body identity
/// for it and the identities are equal; a missing or differing identity is a link error, never a fold. The compiler
/// records the identity as the `__xat_gid:<fn>` entry of the object's CAP_EXPORT table (`xa-trmp-fmt-gen-idents`),
/// a name no function can take, so every object format and cache path carries it unchanged.
pub fn xal_comdat_ident_p(sym_2: String, a: Vec<Val>, b: Vec<Val>) -> bool {
    let k = concat("__xat_gid:", xal_dup_sym_fn(sym_2));
    let ia = (xal_unpack_u64_map(al_at(a, 18))).get(k);
    let ib = (xal_unpack_u64_map(al_at(b, 18))).get(k);
    ((!ia.is_none()) && ((!ib.is_none()) && (ia == ib)))
}

/// Checks one packed `[u32 off, u32 slen, sym]*` definition table of user object `idx` against the owners seen so far.
pub fn xal_dup_syms_bin(bin: String, pos: i64, n: i64, idx: i64, obj: Vec<Val>, owners: XalIntmap, objs: XalIdxvecmap) -> Vec<Val> {
    if (pos >= n) {
        vec![owners, None]
    } else {
        let slen = xal_read_u32_at(bin, al_wrap((pos + 4)));
        let s0 = al_wrap((pos + 8));
        let sym_2 = xal_read_slice_at(bin, s0, slen, "def sym");
        let prev = if (al_truthy(&(string_eq_at(sym_2, 0, "xfn:"))) || al_truthy(&(string_eq_at(sym_2, 0, "xclo:")))) {
            owners.get(sym_2)
        } else {
            None
        };
        if (prev.is_none() || (prev == idx)) {
            xal_dup_syms_bin(bin, al_wrap((s0 + slen)), n, idx, obj, if (al_truthy(&(string_eq_at(sym_2, 0, "xfn:"))) || al_truthy(&(string_eq_at(sym_2, 0, "xclo:")))) {
                map_put(owners, sym_2, idx)
            } else {
                owners
            }, objs)
        } else if (!al_truthy(&(xal_comdat_sym_p(sym_2)))) {
            vec![
                owners,
                concat("Link error: symbol ", sym_2, " is defined by both units ", al_at(objs.get(prev), 0), " and ", al_at(obj, 0))
            ]
        } else if (!(al_truthy(&(xal_comdat_agree_p(sym_2, objs.get(prev), obj))))) {
            vec![
                owners,
                concat("Link error: template instance ", sym_2, " has different capability or uniqueness exports in units ", al_at(objs.get(prev), 0), " and ", al_at(obj, 0))
            ]
        } else if (!(al_truthy(&(xal_comdat_ident_p(sym_2, objs.get(prev), obj))))) {
            vec![
                owners,
                concat("Link error: generated symbol ", sym_2, " differs between ", al_at(objs.get(prev), 0), " and ", al_at(obj, 0))
            ]
        } else {
            xal_dup_syms_bin(bin, al_wrap((s0 + slen)), n, idx, obj, owners, objs)
        }
    }
}

/// Walks every user object's global text and deferred closure definitions in manifest order (`xal-check-dup-syms`).
pub fn xal_dup_syms_loop(iobjs: Vec<XalIdxobjpair>, owners: XalIntmap, objs: XalIdxvecmap) -> Val {
    if iobjs.is_none() {
        None
    } else {
        let idx = head(head(iobjs));
        let obj = tail(head(iobjs));
        if (al_truthy(&(al_at(obj, 2))) || (!(al_truthy(&(xal_obj_has_local_pfx(al_at(obj, 0))))))) {
            xal_dup_syms_loop(tail(iobjs), owners, objs)
        } else {
            let objs1 = map_put(objs, idx, obj);
            let r1 = xal_dup_syms_bin(al_at(obj, 7), 0, (al_at(obj, 7)).len(), idx, obj, owners, objs1);
            let r2 = if al_truthy(&(al_at(r1, 1))) {
                r1
            } else {
                xal_dup_syms_bin(al_at(obj, 15), 0, (al_at(obj, 15)).len(), idx, obj, al_at(r1, 0), objs1)
            };
            if al_truthy(&(al_at(r2, 1))) {
                al_at(r2, 1)
            } else {
                xal_dup_syms_loop(tail(iobjs), al_at(r2, 0), objs1)
            }
        }
    }
}

/// Rejects a function or closure symbol two user units both define, except a COMDAT `__xat_` duplicate whose
/// exports agree; the layout passes then keep its first definition (`xal-reg-defs-loop`, `xal-scan-xclo-defs-loop`).
/// Returns an error string or nil.
pub fn xal_check_dup_syms(iobjs: Vec<XalIdxobjpair>) -> Val {
    xal_dup_syms_loop(iobjs, HashMap::new(), HashMap::new())
}

/// Capability mask of an `S` stub's trailing capability spec (the form before its `nil` body), or 0.
pub fn xal_stub_cap_mask(stub: Val) -> i64 {
    let n = (if al_truthy(&(xal_xif_proper_list_p(stub))) { xal_list_len(stub) } else { 0 });
    let c = (if (n >= 5) { nth(al_wrap((n - 2)), stub) } else { None });
    if al_truthy(&(xal_tgen_bang_p(c))) {
        xal_cap_tok_mask(string_downcase(c.to_string()))
    } else if (pairp(c) && al_truthy(&(xal_tgen_cap_spec_p(c)))) {
        xal_stub_cap_list_mask(c, 0)
    } else {
        0
    }
}

/// Sum of the masks of a list of `!cap` symbols.
pub fn xal_stub_cap_list_mask(cs: Val, acc: i64) -> i64 {
    if cs.is_none() {
        acc
    } else {
        xal_stub_cap_list_mask(tail(cs), (acc | xal_cap_tok_mask(string_downcase(head(cs).to_string()))))
    }
}

/// Seeds the capability masks of the Wave-T9C impl helpers (`__xat_impl_*`) from their `S` stubs. No source scan sees a
/// lowered impl name, so without this a caller's extern for an effectful impl method carries mask 0 and either fails
/// the link-time CAP_EXPORT equality or misses the caller's compile-time capability check.
pub fn xal_xif_seed_impl_caps(names: XalStrlist, smap: XalVecmap, cmap: XalIntmap) -> XalIntmap {
    if names.is_none() {
        cmap
    } else {
        let nm = head(names);
        xal_xif_seed_impl_caps(tail(names), smap, if (al_truthy(&(string_eq_at(nm, 0, "__xat_impl_"))) && (!cmap.contains_key(nm))) {
            {
                let r = try_parse_lisp(al_at(smap.get(nm), 2));
                let st = (if (al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) { head(al_at(r, 1)) } else { None });
                let cm = (if st.is_none() { 0 } else { xal_stub_cap_mask(st) });
                if (cm > 0) {
                    map_put(cmap, nm, cm)
                } else {
                    cmap
                }
            }
        } else {
            cmap
        })
    }
}

/// Stdlib-override set `acc` plus every XIF1 signature name that user units `i..n-1` publish over a stdlib export. A
/// generated struct, ADT or newtype helper (`get-or` of `(newtype Get i64 or)`) overrides the stdlib function at link
/// time like a top-level `def`, but only the `def` reaches the source scan's override set.
pub fn xal_sig_stdlib_overrides(i: i64, n: i64, imap: XalIdxvecmap, std: XalIntmap, acc: XalStrset) -> XalStrset {
    if (i >= n) {
        acc
    } else {
        xal_sig_stdlib_overrides(al_wrap((i + 1)), n, imap, std, xal_sig_overrides_of(al_at(imap.get(i), 2), std, acc))
    }
}

/// One unit's signature loop of `xal-sig-stdlib-overrides`.
pub fn xal_sig_overrides_of(sigs: XalVeclist, std: XalIntmap, acc: XalStrset) -> XalStrset {
    if sigs.is_none() {
        acc
    } else {
        let low = string_downcase(al_at(head(sigs), 0));
        xal_sig_overrides_of(tail(sigs), std, (if std.contains_key(low) { map_put(acc, low, true) } else { acc }))
    }
}

/// Gives each signature of `smap` that overrides a stdlib function without a scanned `def` (in `ovr`, not in `sovr`) its
/// own arity and drops the stdlib's unique, capability and borrow masks, as `xal-merge-top-ord-bin` does for a `def`,
/// so a caller's extern for such a helper is checked against the helper it links to, not the stdlib function.
pub fn xal_sig_override_sigs(names: XalStrlist, smap: XalVecmap, ovr: XalStrset, sovr: XalStrset, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap) -> Val {
    if names.is_none() {
        (gmap, umap, cmap)
    } else {
        let nm = head(names);
        let low = string_downcase(nm);
        if (ovr.contains_key(low) && (!sovr.contains_key(low))) {
            xal_sig_override_sigs(tail(names), smap, ovr, sovr, map_put(gmap, nm, al_at(smap.get(nm), 1)), (if umap.contains_key(nm) { map_del(umap, nm) } else { umap }), xal_t18c_del_bor((if cmap.contains_key(nm) { map_del(cmap, nm) } else { cmap }), nm))
        } else {
            xal_sig_override_sigs(tail(names), smap, ovr, sovr, gmap, umap, cmap)
        }
    }
}

/// Read an unsigned 16-bit little-endian integer at byte offset `off` in `bs`.
// local
fn xal_coff_u16le(bs: String, off: i64) -> i64 {
    (al_at(bs, off) | al_wrap((al_at(bs, al_wrap((off + 1))) << 8)))
}

/// Read an unsigned 32-bit little-endian integer at byte offset `off` in `bs`.
// local
fn xal_coff_u32le(bs: String, off: i64) -> i64 {
    ((al_at(bs, off) | al_wrap((al_at(bs, al_wrap((off + 1))) << 8))) | (al_wrap((al_at(bs, al_wrap((off + 2))) << 16)) | al_wrap((al_at(bs, al_wrap((off + 3))) << 24))))
}

/// Encode an unsigned 32-bit big-endian integer as a 4-byte binary string for COFF `.lib` linker member `/`.
// local
fn xal_coff_u32be(v: i64) -> String {
    xal_bytes_of(vec![((v >> 24) & 255), ((v >> 16) & 255), ((v >> 8) & 255), (v & 255)])
}

/// Validate a Win64 x86-64 COFF `.obj` header (`IMAGE_FILE_MACHINE_AMD64 == 0x8664` and in-bounds symbol table).
// local
fn xal_coff_x64_valid_p(bs: String) -> bool {
    let n = bs.len();
    if (n < 20) {
        None
    } else {
        let mach = xal_coff_u16le(bs, 0);
        let sym_off = xal_coff_u32le(bs, 8);
        let nsyms = xal_coff_u32le(bs, 12);
        (
            (mach == 34404) &&
            ((sym_off == 0) || ((sym_off >= 20) && (al_wrap((sym_off + al_wrap((nsyms * 18)))) <= n)))
        )
    }
}

/// Scan up to `lim` bytes in `bs` starting at `i` for a NUL terminator.
// local
fn xal_coff_nul_end(bs: String, i: i64, lim: i64) -> i64 {
    if ((i >= lim) || (al_at(bs, i) == 0)) {
        i
    } else {
        xal_coff_nul_end(bs, al_wrap((i + 1)), lim)
    }
}

/// Decode a COFF symbol name at `pos` (8-byte inline short name or `strtab-off + offset` long name).
// local
fn xal_coff_sym_name(bs: String, pos: i64, strtab_off: i64, n: i64) -> String {
    if (xal_coff_u32le(bs, pos) == 0) {
        let soff = al_wrap((strtab_off + xal_coff_u32le(bs, al_wrap((pos + 4)))));
        if ((soff < strtab_off) || (soff >= n)) {
            ""
        } else {
            (&bs[soff..xal_coff_nul_end(bs, soff, n)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    } else {
        (&bs[pos..xal_coff_nul_end(bs, pos, al_wrap((pos + 8)))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Collect all defined external symbol names (`SectionNumber > 0`, `StorageClass == 2`) from a COFF `.obj`.
// local
fn xal_coff_ext_syms_loop(bs: String, sym_off: i64, nsyms: i64, strtab_off: i64, n: i64, idx: i64, acc: XalStrlist) -> XalStrlist {
    if (idx >= nsyms) {
        reverse(acc)
    } else {
        let pos = al_wrap((sym_off + al_wrap((idx * 18))));
        let sec = xal_coff_u16le(bs, al_wrap((pos + 12)));
        let sclass = al_at(bs, al_wrap((pos + 16)));
        let naux = al_at(bs, al_wrap((pos + 17)));
        let next_idx = al_wrap((idx + al_wrap((1 + naux))));
        if ((sec > 0) && (sec < 32768) && (sclass == 2)) {
            let nm = xal_coff_sym_name(bs, pos, strtab_off, n);
            xal_coff_ext_syms_loop(bs, sym_off, nsyms, strtab_off, n, next_idx, (if (nm.len() > 0) { cons(nm, acc) } else { acc }))
        } else {
            xal_coff_ext_syms_loop(bs, sym_off, nsyms, strtab_off, n, next_idx, acc)
        }
    }
}

/// Right-pad `s` with ASCII spaces to exact width `w` (truncating if longer) for `ar` headers.
// local
fn xal_coff_sp_pad(s: String, w: i64, acc: XalStrlist) -> String {
    let n = s.len();
    if (n >= w) {
        (&s[0..w] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else if (al_wrap((n + xal_list_len(acc))) == w) {
        concat(s, bytes_concat(acc))
    } else {
        xal_coff_sp_pad(s, w, cons(" ", acc))
    }
}

/// Format a 60-byte standard `ar` member header for COFF `.lib` archives.
// local
fn xal_coff_ar_hdr(name: String, sz: i64, mode: String) -> String {
    concat(xal_coff_sp_pad(name, 16, None), "0           ", "0     ", "0     ", xal_coff_sp_pad(mode, 8, None), xal_coff_sp_pad(sz.to_string(), 10, None), "`\n")
}

/// Repeat `u32be(off)` `cnt` times for the COFF `.lib` first-linker member offset table.
// local
fn xal_coff_rep_off(off_b: String, cnt: i64, acc: XalStrlist) -> String {
    if (cnt <= 0) {
        bytes_concat(acc)
    } else {
        xal_coff_rep_off(off_b, al_wrap((cnt - 1)), cons(off_b, acc))
    }
}

/// Concatenate `syms` as NUL-terminated strings for the COFF `.lib` first-linker member string table.
// local
fn xal_coff_nul_join(syms: XalStrlist, acc: XalStrlist) -> String {
    if syms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_coff_nul_join(tail(syms), cons(bytes_byte(0), cons(head(syms), acc)))
    }
}

/// Pack a single Win64 COFF `.obj` into a standard COFF `.lib` archive (`!<arch>\n` + `/` linker member + `<name>/`).
// local
fn xal_coff_lib_pack(member_name: String, obj_bytes: String) -> String {
    let n = obj_bytes.len();
    let sym_off = xal_coff_u32le(obj_bytes, 8);
    let nsyms = xal_coff_u32le(obj_bytes, 12);
    let strtab_off = al_wrap((sym_off + al_wrap((nsyms * 18))));
    let syms = if ((sym_off > 0) && (nsyms > 0)) {
        xal_coff_ext_syms_loop(obj_bytes, sym_off, nsyms, strtab_off, n, 0, None)
    } else {
        None
    };
    let cnt = xal_list_len(syms);
    let str_tbl = xal_coff_nul_join(syms, None);
    let toc_len = al_wrap((4 + al_wrap((al_wrap((cnt * 4)) + str_tbl.len()))));
    let toc_pad = (if ((toc_len & 1) == 1) { "\n" } else { "" });
    let mem_off = al_wrap((68 + al_wrap((toc_len + toc_pad.len()))));
    let toc_body = concat(xal_coff_u32be(cnt), xal_coff_rep_off(xal_coff_u32be(mem_off), cnt, None), str_tbl);
    let obj_pad = (if ((n & 1) == 1) { "\n" } else { "" });
    bytes_concat(
        vec![
            "!<arch>\n",
            xal_coff_ar_hdr("/", toc_len, "0"),
            toc_body,
            toc_pad,
            xal_coff_ar_hdr(concat(member_name, "/"), n, "100644"),
            obj_bytes,
            obj_pad
        ]
    )
}

/// Build `xa-compile-air-obj-cli` argv for iOS (`--lib` enforced), iOS-Sim (`--lib`), or Win64 COFF targets.
// local
fn xal_ext_obj_argv(comp_bin: String, target: String, tc_mode: String, in_flag: String, in_val: String, out_obj: String) -> XalStrlist {
    let is_ios = ((target == "aarch64-apple-ios") || (target == "aarch64-apple-ios-sim"));
    let b0 = append(
        vec![comp_bin, "--call", "xa-compile-air-obj-cli", "--", "--target", target],
        if al_truthy(&(is_ios)) {
            vec!["--lib", "--out-obj", out_obj]
        } else {
            vec!["--out-obj", out_obj]
        }
    );
    let b1 = if al_truthy(&(xal_o2_mode_p(tc_mode))) {
        append(b0, vec!["-O2"])
    } else {
        append(b0, vec!["-O1"])
    };
    let b2 = (if (string_find(tc_mode, "strict", 0) >= 0) { append(b1, vec!["--strict-types"]) } else { (if (string_find(tc_mode, "notc", 0) >= 0) { append(b1, vec!["--no-typecheck"]) } else { b1 }) });
    let b3 = (if (string_find(tc_mode, "verify-ir", 0) >= 0) { append(b2, vec!["--verify-ir"]) } else { b2 });
    let b4 = if (string_find(tc_mode, "+fp-contract=fast", 0) >= 0) {
        append(b3, vec!["--fp-contract=fast"])
    } else {
        b3
    };
    let lse = (if al_truthy(&(is_ios)) { xal_a64_lse_dd_flag(tc_mode) } else { None });
    let dp = (if al_truthy(&(is_ios)) { xal_a64_dp_dd_flag(tc_mode) } else { None });
    let b5 = (if al_truthy(&(lse)) { append(b4, vec![lse]) } else { b4 });
    let b6 = (if al_truthy(&(dp)) { append(b5, vec![dp]) } else { b5 });
    append(b6, vec![in_flag, in_val])
}

/// Compile or reuse the cached iOS Mach-O `.o` or Win64 COFF `.obj` using the verified compiler snapshot and
/// TOCTOU-free staged source copies, with key-bound SHA-256 verification and mode-0600 atomic cache publication.
// local
// !caps: (!io !fs !exec !try)
fn xal_ext_ensure_obj(target: String, topo_idxs: Vec<i64>, fvec: Vec<Val>, ord_hashes: XalStrlist, src_map: Val, compiler: Vec<Val>, tc_mode: String, cache_dir: String) -> Val {
    let is_win = (target == "x86_64-pc-windows-msvc");
    let comp_key = al_at(compiler, 1);
    let okey = xal_hash16_multi(cons("ext-obj-v1", cons(comp_key, cons(target, cons(tc_mode, ord_hashes)))));
    let pfx = (if al_truthy(&(is_win)) { "coff_" } else { "ios_" });
    let ext = (if al_truthy(&(is_win)) { ".obj" } else { ".o" });
    let dom = (if al_truthy(&(is_win)) { "COFF-OBJ-V1\n" } else { "IOS-OBJ-V1\n" });
    let obj_path = xal_path_join(cache_dir, concat(pfx, okey, ext));
    let sha_path = xal_path_join(cache_dir, concat(pfx, okey, ".sha256"));
    let c_obj = xal_read_input(obj_path);
    let c_sha = xal_read_input(sha_path);
    let valid_c = if stringp(c_obj) {
        if al_truthy(&(is_win)) {
            xal_coff_x64_valid_p(c_obj)
        } else {
            xal_macho_arm64_valid_p(c_obj)
        }
    } else {
        None
    };
    let hit_p = if al_truthy(&(valid_c)) {
        (stringp(c_sha) && (xal_sha256_hex(concat(dom, okey, "\n", c_obj)) == c_sha))
    } else {
        None
    };
    if al_truthy(&(hit_p)) {
        (obj_path, c_obj, true, None)
    } else {
        let snap0 = al_at(compiler, 0);
        let comp_bytes = al_vec_get_or(compiler, 7, None);
        let comp_bin = (if (stringp(snap0) && (snap0.len() > 0)) { snap0 } else { (if stringp(comp_bytes) { xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes) } else { None }) });
        if comp_bin.is_none() {
            (None, None, None, concat("Cannot materialize private compiler snapshot for ", target, " build"))
        } else {
            let tmp_tag = sys_time_ns().to_string();
            let stage_dir = concat(obj_path, ".src.", tmp_tag);
            if (!al_truthy(&(sys_mkdir(stage_dir)))) {
                (None, None, None, concat("Cannot create private source staging directory: ", stage_dir))
            } else {
                let (staged_paths, serr) = xal_macho_stage_srcs(topo_idxs, fvec, src_map, stage_dir, 0, None);
                if al_truthy(&(serr)) {
                    xal_macho_unlink_list(staged_paths);
                    xal_rm_empty_stage(stage_dir);
                    (None, None, None, serr)
                } else {
                    let tmp_obj = concat(obj_path, ".tmp.", tmp_tag);
                    let single_p = (pairp(staged_paths) && tail(staged_paths).is_none());
                    let tmp_man = (if al_truthy(&(single_p)) { None } else { concat(obj_path, ".man.", tmp_tag) });
                    let _wm = if al_truthy(&(tmp_man)) {
                        bytes_write_file(bytes_concat(xal_macho_man_lines(staged_paths, None)), tmp_man, 384)
                    } else {
                        None
                    };
                    let argv = xal_ext_obj_argv(comp_bin, target, tc_mode, (if al_truthy(&(tmp_man)) { "--aln-manifest" } else { "--file" }), (if al_truthy(&(tmp_man)) { tmp_man } else { head(staged_paths) }), tmp_obj);
                    let ex = sys_exec(argv, "");
                    if al_truthy(&(tmp_man)) {
                        sys_unlink(tmp_man);
                    }
                    xal_macho_unlink_list(staged_paths);
                    xal_rm_empty_stage(stage_dir);
                    if (!(head(ex) == 0)) {
                        sys_unlink(tmp_obj);
                        (None, None, None, concat(target, " object compile failed: ", nth(2, ex), head(tail(ex))))
                    } else {
                        let bs = xal_read_input(tmp_obj);
                        if (!(stringp(bs) &&
                            al_truthy(&((if al_truthy(&(is_win)) { xal_coff_x64_valid_p(bs) } else { xal_macho_arm64_valid_p(bs) }))))) {
                            sys_unlink(tmp_obj);
                            (None, None, None, concat("Invalid object emitted for ", target))
                        } else {
                            let dig = xal_sha256_hex(concat(dom, okey, "\n", bs));
                            let tmp_sha = concat(sha_path, ".tmp.", tmp_tag);
                            let ch_ok = (head(sys_exec(vec!["/bin/chmod", "0600", tmp_obj], "")) == 0);
                            let pub_ok = if al_truthy(&(ch_ok)) {
                                if al_truthy(&(bytes_write_file(dig, tmp_sha, 384))) {
                                    (if al_truthy(&(sys_rename(tmp_obj, obj_path))) { sys_rename(tmp_sha, sha_path) } else { None })
                                } else {
                                    None
                                }
                            } else {
                                None
                            };
                            if al_truthy(&(pub_ok)) {
                                (obj_path, bs, None, None)
                            } else {
                                xa_try(
                                    (|| {
                                        sys_unlink(tmp_obj)
                                    })
                                );
                                xa_try(
                                    (|| {
                                        sys_unlink(tmp_sha)
                                    })
                                );
                                (None, None, None, concat("Cannot publish cached object: ", obj_path))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Build deterministic JSON link plan sidecar for iOS, iOS-Sim, or Win64 cached static libraries.
// local
fn xal_ext_link_plan_json(target: String, out_path: String, obj_path: String, parse_hits: i64, parse_misses: i64, obj_hit: bool) -> String {
    let cmd = (if (target == "aarch64-apple-ios") { vec!["clang", "-arch", "arm64", "-mios-version-min=17.0", "-Wl,-dead_strip", out_path] } else { (if (target == "aarch64-apple-ios-sim") { vec!["clang", "-arch", "arm64", "-mios-simulator-version-min=17.0", "-Wl,-dead_strip", out_path] } else { vec![
        "lld-link",
        "/nologo",
        "/subsystem:console",
        out_path,
        "kernel32.lib",
        "ws2_32.lib",
        "bcrypt.lib",
        "libcmt.lib"
    ] }) });
    bytes_concat(
        vec![
            "{\n",
            "  \"target\": ",
            xal_json_str(target),
            ",\n",
            "  \"archive\": ",
            xal_json_str(out_path),
            ",\n",
            "  \"object\": ",
            xal_json_str(obj_path),
            ",\n",
            "  \"link_cmd\": ",
            xal_macho_json_arr(cmd, None),
            ",\n",
            "  \"mod_parse_hits\": ",
            parse_hits.to_string(),
            ",\n",
            "  \"mod_parse_misses\": ",
            parse_misses.to_string(),
            ",\n",
            "  \"obj_hit\": ",
            (if al_truthy(&(obj_hit)) { "true" } else { "false" }),
            "\n",
            "}\n"
        ]
    )
}

/// Incremental cached static-library builder for `aarch64-apple-ios`, `aarch64-apple-ios-sim`, and `x86_64-pc-windows-msvc`.
/// Emits an 8-byte aligned Apple/BSD `__.SYMDEF SORTED` `.a` (iOS/iOS-sim, `--lib`) or standard COFF `.lib` (Win64).
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_ext_target_manifest(target: String, manifest_path: String, out_path: String, compiler: Vec<Val>, cache_dir: String, wb_pair: XalIntpair, t_tot0: i64) -> Val {
    let nw = (if (head(wb_pair) <= 0) { 4 } else { head(wb_pair) });
    let comp_key = al_at(compiler, 1);
    let compiler_label = al_at(compiler, 2);
    let key_path = al_vec_get_or(compiler, 5, None);
    let staging_dir = al_vec_get_or(compiler, 6, None);
    let stage_info = al_vec_get_or(compiler, 8, None);
    let pre_upaths = al_vec_get_or(compiler, 9, None);
    let tc_mode = al_vec_get_or(compiler, 10, "");
    let acr_m = xal_acr_mode_of(tc_mode);
    let is_win = (target == "x86_64-pc-windows-msvc");
    let t_scan0 = sys_time_ns();
    if (!(acr_m == "")) {
        xal_fail_staged(stage_info, concat("--acr / --acr-coop is not supported on --target ", target, " in alien-link"))
    } else {
        let (user_paths, merr) = (if al_truthy(&(pre_upaths)) { (pre_upaths, None) } else { xal_read_manifest(manifest_path) });
        if al_truthy(&(merr)) {
            xal_fail_staged(stage_info, merr)
        } else {
            let plan_p = concat(out_path, (if al_truthy(&(is_win)) { ".win64-link.json" } else { ".ios-link.json" }));
            let plan_err = xal_macho_plan_safe_err(
                plan_p,
                cache_dir,
                key_path,
                staging_dir,
                compiler_label,
                manifest_path,
                user_paths
            );
            if al_truthy(&(plan_err)) {
                xal_fail_staged(stage_info, plan_err)
            } else {
                let (fstats, src_map, ferr) = xal_hash_all_sources_with_srcs(user_paths, nw);
                if al_truthy(&(ferr)) {
                    xal_fail_staged(stage_info, ferr)
                } else {
                    let fvec = apply(vec, fstats);
                    let n_user = fvec.len();
                    let (metas, mod_owner, parse_hits, parse_misses) = xal_macho_load_metas_loop(0, n_user, fvec, src_map, comp_key, cache_dir, None, HashMap::new(), 0, 0);
                    let scan_ns = al_wrap((sys_time_ns() - t_scan0));
                    let t_comp0 = sys_time_ns();
                    let topo_idxs = xal_macho_topo_all(0, n_user, metas, mod_owner, HashMap::new(), None);
                    let ord_hashes = xal_macho_idx_field(topo_idxs, fvec, 4, None);
                    let (obj_path, obj_bytes, obj_hit, oerr) = xal_ext_ensure_obj(target, topo_idxs, fvec, ord_hashes, src_map, compiler, tc_mode, cache_dir);
                    if al_truthy(&(oerr)) {
                        xal_fail_staged(stage_info, oerr)
                    } else {
                        let comp_ns = al_wrap((sys_time_ns() - t_comp0));
                        let t_lnk0 = sys_time_ns();
                        let ar_bytes = if al_truthy(&(is_win)) {
                            xal_coff_lib_pack("app.obj", obj_bytes)
                        } else {
                            xal_bsd_ar_pack("app.o", obj_bytes)
                        };
                        let plan_json = xal_ext_link_plan_json(target, out_path, obj_path, parse_hits, parse_misses, obj_hit);
                        let link_err = xal_macho_publish_pair(out_path, ar_bytes, plan_p, plan_json, stage_info);
                        if al_truthy(&(link_err)) {
                            xal_fail_staged(stage_info, link_err)
                        } else {
                            let lnk_ns = al_wrap((sys_time_ns() - t_lnk0));
                            let tot_ns = al_wrap((sys_time_ns() - t_tot0));
                            let out_bs = al_or(xal_read_input(out_path), || "");
                            let out_sz = out_bs.len();
                            xal_cleanup_stage_info(stage_info);
                            (vec![
                                out_path,
                                manifest_path,
                                compiler_label,
                                cache_dir,
                                n_user,
                                n_user,
                                None,
                                parse_hits,
                                parse_misses,
                                parse_hits,
                                parse_misses,
                                obj_hit,
                                None,
                                al_wrap(al_div(al_wrap((scan_ns + 50000)), 100000)),
                                al_wrap(al_div(al_wrap((comp_ns + 50000)), 100000)),
                                0,
                                al_wrap(al_div(al_wrap((lnk_ns + 50000)), 100000)),
                                al_wrap(al_div(al_wrap((tot_ns + 50000)), 100000)),
                                out_sz,
                                obj_bytes.len(),
                                0,
                                0,
                                0,
                                0,
                                0,
                                target,
                                plan_p
                            ], None)
                        }
                    }
                }
            }
        }
    }
}

/// True when `tc-mode` carries the `-g` / `--debug-info` (`+dbg`) flag.
pub fn xal_dbg_mode_p(tc_mode: String) -> bool {
    (string_find(tc_mode, "+dbg", 0) >= 0)
}

/// Convert one lowercase/uppercase hex ASCII byte to 0..15, or -1 if invalid.
// local
fn xal_dbg_hex_val(c: i64) -> i64 {
    if ((c >= 48) && (c <= 57)) {
        al_wrap((c - 48))
    } else if ((c >= 97) && (c <= 102)) {
        al_wrap((c - 87))
    } else if ((c >= 65) && (c <= 70)) {
        al_wrap((c - 55))
    } else {
        -1
    }
}

/// Decode a hex-encoded byte string `s` from `i` to `n`.
// local
fn xal_dbg_hex_decode(s: String, i: i64, n: i64, acc: XalStrlist) -> String {
    if (al_wrap((i + 1)) >= n) {
        bytes_concat(reverse(acc))
    } else {
        let hi = xal_dbg_hex_val(al_at(s, i));
        let lo = xal_dbg_hex_val(al_at(s, al_wrap((i + 1))));
        if ((hi < 0) || (lo < 0)) {
            bytes_concat(reverse(acc))
        } else {
            xal_dbg_hex_decode(s, al_wrap((i + 2)), n, cons(bytes_byte((al_wrap((hi << 4)) | lo)), acc))
        }
    }
}

/// Extract all `+dmap:<hex>` `--debug-prefix-map` `(old . new)` pairs from `tc-mode` in CLI order.
// local
fn xal_dbg_extract_maps(tc_mode: String, pos: i64, acc: Vec<XalStrpair>) -> Vec<XalStrpair> {
    let hit = string_find(tc_mode, "+dmap:", pos);
    if (hit < 0) {
        reverse(acc)
    } else {
        let hs = al_wrap((hit + 6));
        let nxt = string_find(tc_mode, "+", hs);
        let he = (if (nxt < 0) { tc_mode.len() } else { nxt });
        let raw = xal_dbg_hex_decode((&tc_mode[hs..he] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, al_wrap((he - hs)), None);
        let eqp = string_find(raw, "=", 0);
        let acc2 = if (eqp > 0) {
            cons(
                cons(
                    (&raw[0..eqp] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&raw[al_wrap((eqp + 1))..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ),
                acc
            )
        } else {
            acc
        };
        xal_dbg_extract_maps(tc_mode, he, acc2)
    }
}

/// Format `s` as an Alien double-quoted string literal escaping `\`, `"`, `\n`, `\r`, `\t` and dropping raw controls.
// local
fn xal_dbg_lisp_str_loop(s: String, i: i64, n: i64, acc: XalStrlist) -> String {
    if (i >= n) {
        concat("\"", bytes_concat(reverse(acc)), "\"")
    } else {
        let c = al_at(s, i);
        xal_dbg_lisp_str_loop(s, al_wrap((i + 1)), n, (if (c == 92) { cons("\\\\", acc) } else { (if (c == 34) { cons("\\\"", acc) } else { (if (c == 10) { cons("\\n", acc) } else { (if (c == 13) { cons("\\r", acc) } else { (if (c == 9) { cons("\\t", acc) } else { (if ((c < 32) || (c == 127)) { acc } else { cons(bytes_byte(c), acc) }) }) }) }) }) }))
    }
}

/// Format a list of strings as an Alien string list literal `("a" "b" ...)`.
// local
fn xal_dbg_lisp_slist(xs: XalStrlist, acc: XalStrlist) -> String {
    if xs.is_none() {
        concat("(", bytes_concat(reverse(acc)), ")")
    } else {
        xal_dbg_lisp_slist(tail(xs), cons(
            concat((if acc.is_none() { "" } else { " " }), xal_dbg_lisp_str_loop(head(xs), 0, head(xs).len(), None)),
            acc
        ))
    }
}

/// Format a list of `(old . new)` pairs as an Alien alist literal `(("old" . "new") ...)`.
// local
fn xal_dbg_lisp_plist(ps: Vec<XalStrpair>, acc: XalStrlist) -> String {
    if ps.is_none() {
        concat("(", bytes_concat(reverse(acc)), ")")
    } else {
        let p = head(ps);
        xal_dbg_lisp_plist(tail(ps), cons(
            concat((if acc.is_none() { "" } else { " " }), "(", xal_dbg_lisp_str_loop(head(p), 0, head(p).len(), None), " . ", xal_dbg_lisp_str_loop(tail(p), 0, tail(p).len(), None), ")"),
            acc
        ))
    }
}

/// Resolve the current working directory via `pwd`, falling back to `"/"`.
// local
// !caps: (!exec !try)
fn xal_dbg_cwd() -> String {
    let r = sys_exec(vec!["pwd"], "");
    let o = head(tail(r));
    if ((head(r) == 0) && (o.len() > 1)) {
        (&o[0..al_wrap((o.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        "/"
    }
}

/// Make relative paths absolute against `cwd` while preserving manifest order.
// local
fn xal_dbg_abs_paths(cwd: String, ps: XalStrlist, acc: XalStrlist) -> XalStrlist {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let ap = (if ((p.len() > 0) && (al_at(p, 0) == 47)) { p } else { xal_path_join(cwd, p) });
        xal_dbg_abs_paths(cwd, tail(ps), cons(ap, acc))
    }
}

/// Collect source hashes from `fvec` in manifest order `0..n-1`.
// local
fn xal_dbg_ordered_hashes(fvec: Vec<Val>, i: i64, n: i64, acc: XalStrlist) -> XalStrlist {
    if (i >= n) {
        reverse(acc)
    } else {
        xal_dbg_ordered_hashes(fvec, al_wrap((i + 1)), n, cons(al_at(al_at(fvec, i), 4), acc))
    }
}

/// True when `bs` begins with a valid 64-byte ELF header (`\x7fELF`).
// local
fn xal_dbg_elf_valid_p(bs: Val) -> bool {
    (
        stringp(bs) &&
        (
            (bs.len() >= 64) &&
            (
                (al_at(bs, 0) == 127) &&
                ((al_at(bs, 1) == 69) && ((al_at(bs, 2) == 76) && (al_at(bs, 3) == 70)))
            )
        )
    )
}

/// Build compiler argv for Linux ELF64 `-g` build using the verified compiler snapshot, placing compiler-side flags after `--`.
// local
fn xal_dbg_compile_argv(comp_bin: String, target: String, tc_mode: String, man_path: String, out_elf: String, dbg_spec: String) -> XalStrlist {
    let is_a64 = (target == "aarch64-linux");
    let o2 = xal_o2_mode_p(tc_mode);
    let acr = xal_acr_mode_of(tc_mode);
    let vir = xal_verify_ir_mode_p(tc_mode);
    let plus = string_find(tc_mode, "+", 0);
    let tcm = if (plus < 0) {
        tc_mode
    } else {
        (&tc_mode[0..plus] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    };
    let entry = (if (!(acr == "")) { (if al_truthy(&(is_a64)) { "xa-acr-compile-a64-elf-opts" } else { "xa-acr-compile-elf-opts" }) } else { (if al_truthy(&(vir)) { "xa-compile-air-elf-verified" } else { (if al_truthy(&(is_a64)) { "xa-compile-air-a64-elf-dbg" } else { "xa-compile-air-m4b-elf-dbg" }) }) });
    let args_s = (if (!(acr == "")) { concat("(", (if al_truthy(&(o2)) { "t " } else { "nil " }), (if (acr == "acr-coop") { "nil " } else { "t " }), "nil \"all\" nil ", dbg_spec, ")") } else { (if al_truthy(&(vir)) { concat("(\"all\" t nil t ", (if al_truthy(&(o2)) { "t " } else { "nil " }), "nil nil ", (if al_truthy(&(is_a64)) { "t " } else { "nil " }), dbg_spec, ")") } else { concat("(\"all\" t nil t ", (if al_truthy(&(o2)) { "t " } else { "nil " }), "nil nil ", dbg_spec, ")") }) });
    let b0 = vec![comp_bin, "--call", entry, "--aln-manifest", man_path, "--args", args_s, "--out-elf", out_elf];
    let b1 = (if (tcm == "strict") { append(b0, vec!["--strict-types"]) } else { (if (tcm == "notc") { append(b0, vec!["--no-typecheck"]) } else { b0 }) });
    let lse = (if al_truthy(&(is_a64)) { xal_a64_lse_dd_flag(tc_mode) } else { None });
    let dp = (if al_truthy(&(is_a64)) { xal_a64_dp_dd_flag(tc_mode) } else { None });
    let fpc = (string_find(tc_mode, "+fp-contract=fast", 0) >= 0);
    let extra = append(
        (if al_truthy(&(vir)) { vec!["--verify-ir"] } else { None }),
        append(
            (if al_truthy(&(fpc)) { vec!["--fp-contract=fast"] } else { None }),
            append(
                (if al_truthy(&(lse)) { vec![lse] } else { None }),
                (if al_truthy(&(dp)) { vec![dp] } else { None })
            )
        )
    );
    if al_truthy(&(extra)) {
        append(b1, cons("--", extra))
    } else {
        b1
    }
}

/// Re-verify every manifest source file still matches its pre-compile digest before publishing to the cache.
// local
// !caps: (!fs-ro !try)
fn xal_dbg_hashes_match_p(ps: XalStrlist, hs: XalStrlist) -> bool {
    if ps.is_none() {
        hs.is_none()
    } else if hs.is_none() {
        None
    } else if (xal_read_matching_source(head(ps), head(hs))).is_none() {
        None
    } else {
        xal_dbg_hashes_match_p(tail(ps), tail(hs))
    }
}

/// Read a little-endian unsigned 64-bit integer from `bs` at byte offset `off`.
// local
fn xal_dbg_rd_u64_le(bs: String, off: i64) -> i64 {
    (al_at(bs, off) | (al_wrap((al_at(bs, al_wrap((off + 1))) << 8)) | (al_wrap((al_at(bs, al_wrap((off + 2))) << 16)) | (al_wrap((al_at(bs, al_wrap((off + 3))) << 24)) | (al_wrap((al_at(bs, al_wrap((off + 4))) << 32)) | (al_wrap((al_at(bs, al_wrap((off + 5))) << 40)) | (al_wrap((al_at(bs, al_wrap((off + 6))) << 48)) | al_wrap((al_at(bs, al_wrap((off + 7))) << 56)))))))))
}

/// Encode a 64-bit integer as 8 little-endian bytes.
// local
fn xal_dbg_wr_u64_le(v: i64) -> String {
    bytes_concat(
        vec![
            bytes_byte((v & 255)),
            bytes_byte(((v >> 8) & 255)),
            bytes_byte(((v >> 16) & 255)),
            bytes_byte(((v >> 24) & 255)),
            bytes_byte(((v >> 32) & 255)),
            bytes_byte(((v >> 40) & 255)),
            bytes_byte(((v >> 48) & 255)),
            bytes_byte(((v >> 56) & 255))
        ]
    )
}

/// Expand the RW `PT_LOAD` segment's `p_memsz` by `bss-size - 180224` when `--bss-size > 180224`.
// local
fn xal_dbg_patch_bss_size(bs: String, bss_size: i64) -> Option<String> {
    if (bss_size == 180224) {
        bs
    } else if ((bs.len() < 176) ||
        (!(al_at(bs, 120) == 1)) ||
        (!(al_at(bs, 121) == 0)) ||
        (!(al_at(bs, 122) == 0)) ||
        (!(al_at(bs, 123) == 0)) ||
        (!(al_at(bs, 124) == 6)) ||
        (!(al_at(bs, 125) == 0)) ||
        (!(al_at(bs, 126) == 0)) ||
        (!(al_at(bs, 127) == 0))) {
        None
    } else {
        let old_memsz = xal_dbg_rd_u64_le(bs, 160);
        let new_memsz = al_wrap((old_memsz + al_wrap((bss_size - 180224))));
        bytes_concat(
            vec![
                (&bs[0..160] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                xal_dbg_wr_u64_le(new_memsz),
                (&bs[168..bs.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            ]
        )
    }
}

/// Compile or reuse a content-addressed whole-program Linux ELF64 `-g` executable in `cache-dir` with key-bound SHA-256 verification.
// local
// !caps: (!io !fs !exec !try)
fn xal_dbg_ensure_elf(target: String, abs_paths: XalStrlist, ord_hashes: XalStrlist, compiler: Vec<Val>, tc_mode: String, bss_size: i64, cache_dir: String, cwd: String) -> Val {
    let comp_key = al_at(compiler, 1);
    let dkey = xal_hash16_multi(
        cons(
            "elf-dbg-v1",
            cons(
                comp_key,
                cons(target, cons(tc_mode, cons(bss_size.to_string(), cons(cwd, append(abs_paths, ord_hashes)))))
            )
        )
    );
    let elf_path = xal_path_join(cache_dir, concat("elfdbg_", dkey, ".elf"));
    let sha_path = xal_path_join(cache_dir, concat("elfdbg_", dkey, ".sha256"));
    let c_elf = xal_read_input(elf_path);
    let c_sha = xal_read_input(sha_path);
    let hit_p = if al_truthy(&(xal_dbg_elf_valid_p(c_elf))) {
        (stringp(c_sha) && (xal_sha256_hex(concat("ELF-DBG-V1\n", dkey, "\n", c_elf)) == c_sha))
    } else {
        None
    };
    if al_truthy(&(hit_p)) {
        (c_elf, true, None)
    } else {
        let snap0 = al_at(compiler, 0);
        let comp_bytes = al_vec_get_or(compiler, 7, None);
        let comp_bin = (if (stringp(snap0) && (snap0.len() > 0)) { snap0 } else { (if stringp(comp_bytes) { xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes) } else { None }) });
        if comp_bin.is_none() {
            (None, None, "Cannot materialize private compiler snapshot for -g ELF64 build")
        } else {
            let tag = sys_time_ns().to_string();
            let tmp_man = concat(elf_path, ".man.", tag);
            let tmp_elf = concat(elf_path, ".tmp.", tag);
            let tmp_sha = concat(sha_path, ".tmp.", tag);
            let pmaps = xal_dbg_extract_maps(tc_mode, 0, None);
            let dspec = concat("(", xal_dbg_lisp_str_loop(cwd, 0, cwd.len(), None), " ", xal_dbg_lisp_slist(reverse(abs_paths), None), " () ", xal_dbg_lisp_plist(pmaps, None), " nil)");
            let wm_ok = bytes_write_file(bytes_concat(xal_macho_man_lines(abs_paths, None)), tmp_man, 384);
            if (!al_truthy(&(wm_ok))) {
                xa_try(
                    (|| {
                        sys_unlink(tmp_man)
                    })
                );
                (None, None, "Cannot write temporary manifest for -g ELF64 build")
            } else {
                let ex = sys_exec(xal_dbg_compile_argv(comp_bin, target, tc_mode, tmp_man, tmp_elf, dspec), "");
                xa_try(
                    (|| {
                        sys_unlink(tmp_man)
                    })
                );
                if (!(head(ex) == 0)) {
                    xa_try(
                        (|| {
                            sys_unlink(tmp_elf)
                        })
                    );
                    (None, None, concat("-g ELF64 compile failed: ", nth(2, ex), head(tail(ex))))
                } else if (!(al_truthy(&(xal_dbg_hashes_match_p(abs_paths, ord_hashes))))) {
                    xa_try(
                        (|| {
                            sys_unlink(tmp_elf)
                        })
                    );
                    (None, None, "Source changed during -g ELF64 build")
                } else {
                    let bs0 = xal_read_input(tmp_elf);
                    if (!al_truthy(&(xal_dbg_elf_valid_p(bs0)))) {
                        xa_try(
                            (|| {
                                sys_unlink(tmp_elf)
                            })
                        );
                        (None, None, "Invalid ELF64 binary emitted for -g build")
                    } else {
                        let bs = xal_dbg_patch_bss_size(bs0, bss_size);
                        if bs.is_none() {
                            xa_try(
                                (|| {
                                    sys_unlink(tmp_elf)
                                })
                            );
                            (None, None, "Cannot patch RW PT_LOAD p_memsz for --bss-size in -g ELF64")
                        } else {
                            let wrote_p = (if (bss_size == 180224) { true } else { bytes_write_file(bs, tmp_elf, 384) });
                            let dig = xal_sha256_hex(concat("ELF-DBG-V1\n", dkey, "\n", bs));
                            let ch_ok = if al_truthy(&(wrote_p)) {
                                (head(sys_exec(vec!["/bin/chmod", "0600", tmp_elf], "")) == 0)
                            } else {
                                None
                            };
                            let pub_ok = if al_truthy(&(ch_ok)) {
                                if al_truthy(&(bytes_write_file(dig, tmp_sha, 384))) {
                                    (if al_truthy(&(sys_rename(tmp_elf, elf_path))) { sys_rename(tmp_sha, sha_path) } else { None })
                                } else {
                                    None
                                }
                            } else {
                                None
                            };
                            if al_truthy(&(pub_ok)) {
                                (bs, None, None)
                            } else {
                                xa_try(
                                    (|| {
                                        sys_unlink(tmp_elf)
                                    })
                                );
                                xa_try(
                                    (|| {
                                        sys_unlink(tmp_sha)
                                    })
                                );
                                (None, None, concat("Cannot publish cached -g ELF64 binary: ", elf_path))
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Whole-program cached Linux ELF64 `-g` builder preserving full DWARF sections across all manifest modules.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_build_linux_dbg_manifest(target: String, manifest_path: String, out_elf: String, compiler: Vec<Val>, cache_dir: String, wb_pair: XalIntpair, t_tot0: i64) -> Val {
    let nw = (if (head(wb_pair) <= 0) { 4 } else { head(wb_pair) });
    let bss_size = tail(wb_pair);
    let compiler_label = al_at(compiler, 2);
    let key_path = al_vec_get_or(compiler, 5, None);
    let staging_dir = al_vec_get_or(compiler, 6, None);
    let stage_info = al_vec_get_or(compiler, 8, None);
    let pre_upaths = al_vec_get_or(compiler, 9, None);
    let tc_mode = al_vec_get_or(compiler, 10, "");
    let t_scan0 = sys_time_ns();
    let plan_path = xal_path_join(cache_dir, xal_plan_file_name_for(target));
    if (bss_size < 180224) {
        xal_fail_staged(stage_info, "--bss-size < 180224 is not supported with -g (minimum runtime BSS is 180224)")
    } else {
        xal_let_chain(
            xal_fail_staged(stage_info),
            (bind_ok(calias(cerr), xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir)))(
                fail_if(calias),
                {
                    let (user_paths, merr) = (if al_truthy(&(pre_upaths)) { (pre_upaths, None) } else { xal_read_manifest(manifest_path) });
                    None
                },
                {
                    let (alias, alias_err) = if ((!al_truthy(&(merr))) && pre_upaths.is_none()) {
                    xal_output_input_alias(out_elf, cons(compiler_label, cons(manifest_path, user_paths)))
                } else {
                    (None, None)
                };
                    None
                },
                fail_if(merr),
                fail_if(alias_err),
                fail_when(alias, concat("XAO output aliases a build input: ", alias)),
                bind_ok(fstats(src_map, ferr), xal_hash_all_sources_with_srcs(user_paths, nw))
            ),
            {
                let dup_err = xal_manifest_dup_err_with_srcs(user_paths, nw, src_map);
                if stringp(dup_err) {
                    xal_fail_staged(stage_info, dup_err)
                } else {
                    let fvec = apply(vec, fstats);
                    let n_user = fvec.len();
                    let cwd = xal_dbg_cwd();
                    let abs_paths = xal_dbg_abs_paths(cwd, user_paths, None);
                    let ord_hashes = xal_dbg_ordered_hashes(fvec, 0, n_user, None);
                    let scan_ns = al_wrap((sys_time_ns() - t_scan0));
                    let t_comp0 = sys_time_ns();
                    let (elf_bytes, hit_p, cerr2) = xal_dbg_ensure_elf(target, abs_paths, ord_hashes, compiler, tc_mode, bss_size, cache_dir, cwd);
                    if al_truthy(&(cerr2)) {
                        xal_fail_staged(stage_info, cerr2)
                    } else {
                        let comp_ns = al_wrap((sys_time_ns() - t_comp0));
                        let t_lnk0 = sys_time_ns();
                        if (!(al_truthy(&(xal_publish_elf_with_stage(elf_bytes, out_elf, stage_info))))) {
                            xal_fail_staged(stage_info, concat("Failed to publish -g ELF64 atomically to ", out_elf))
                        } else {
                            let lnk_ns = al_wrap((sys_time_ns() - t_lnk0));
                            let tot_ns = al_wrap((sys_time_ns() - t_tot0));
                            let hits = (if al_truthy(&(hit_p)) { 1 } else { 0 });
                            let misses = (if al_truthy(&(hit_p)) { 0 } else { 1 });
                            xal_cleanup_stage_info(stage_info);
                            (vec![
                                out_elf,
                                manifest_path,
                                compiler_label,
                                cache_dir,
                                n_user,
                                n_user,
                                true,
                                hits,
                                misses,
                                hits,
                                misses,
                                hit_p,
                                true,
                                al_wrap(al_div(al_wrap((scan_ns + 50000)), 100000)),
                                al_wrap(al_div(al_wrap((comp_ns + 50000)), 100000)),
                                0,
                                al_wrap(al_div(al_wrap((lnk_ns + 50000)), 100000)),
                                al_wrap(al_div(al_wrap((tot_ns + 50000)), 100000)),
                                elf_bytes.len(),
                                0,
                                0,
                                0,
                                0,
                                0,
                                0,
                                "linux-dbg-elf",
                                target
                            ], None)
                        }
                    }
                }
            }
        )
    }
}

