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

/// Tests whether a lowercase head names a Wave-T18E record.
pub fn xal_xu_head_p(h: String) -> bool {
    xal_t15_member_p(h, vec!["__xa_pimpl_meta", "__xa_pimpl_none", "__xa_tdef_meta", "__xa_tdef_none"])
}

/// The z-encoding of the shared naming contract (`xa-tr-zenc`): `z` doubles to `zz`, other lowercase letters and
/// digits stay and every other byte becomes `z<hh>`.
pub fn xal_xu_zenc(s: String) -> String {
    let low = string_downcase(s);
    xal_xu_zenc_loop(low, 0, low.len(), None)
}

/// Byte loop of `xal-xu-zenc`.
pub fn xal_xu_zenc_loop(s: String, i: i64, n: i64, acc: XalStrlist) -> String {
    if (i >= n) {
        bytes_concat(reverse(acc))
    } else {
        let c = al_at(s, i);
        xal_xu_zenc_loop(s, al_wrap((i + 1)), n, cons(
            (if (c == 122) { "zz" } else { (if (((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57))) { (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { concat("z", concat(xal_xu_hex((c >> 4)), xal_xu_hex((c & 15)))) }) }),
            acc
        ))
    }
}

/// Lowercase hex digit of a nibble.
pub fn xal_xu_hex(v: i64) -> String {
    (&"0123456789abcdef"[v..al_wrap((v + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Base name of a possibly module-qualified name.
pub fn xal_xu_base(nm: String) -> String {
    let sl = xal_xif_last_slash(nm, 0, nm.len(), -1);
    if (sl < 0) {
        nm
    } else {
        (&nm[al_wrap((sl + 1))..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Name prefix of the method templates of one parameterized impl, `__xat_bimpl_<trait>_<comp>_`.
pub fn xal_xu_bimpl_pfx(tlow: String, comp: String) -> String {
    concat("__xat_bimpl_", concat(xal_xu_zenc(tlow), concat("_", concat(comp, "_"))))
}

/// Name of the default-method template of one trait method, `__xat_tdef_<trait>_<method>`.
pub fn xal_xu_tdef_name(tlow: String, m: String) -> String {
    concat("__xat_tdef_", concat(xal_xu_zenc(tlow), concat("_", xal_xu_zenc(xal_xu_base(m)))))
}

/// A published trait name: non-empty, lowercase, outside `__xat_`, without spaces, and a plain name or one
/// `mod/name` qualifier whose module part is a valid module name (the compiler's `xa-trxu-tname-p`).
pub fn xal_xu_tname_p(s: Val) -> bool {
    if stringp(s) {
        if (s.len() > 0) {
            if (s == string_downcase(s)) {
                if (string_find(s, "__xat_", 0) < 0) {
                    if (string_find(s, " ", 0) < 0) {
                        {
                            let sl = string_find(s, "/", 0);
                            if (sl < 0) {
                                true
                            } else {
                                if (sl > 0) {
                                    if (sl < al_wrap((s.len() - 1))) {
                                        if (string_find(s, "/", al_wrap((sl + 1))) < 0) {
                                            xal_xu_modname_p((&s[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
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

/// A module name: 1..64 bytes of dot-separated segments, each a letter or `_` followed by letters, digits, `_` or
/// `-` (the compiler's `xa-mod-valid-name-p`).
pub fn xal_xu_modname_p(s: String) -> bool {
    if (s.len() >= 1) {
        if (s.len() <= 64) {
            if (xal_xu_count_byte(s, 46, 0, 0) <= 7) {
                xal_xu_modname_loop(s, 0, s.len(), true)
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

/// Number of bytes `b` in `s` from `i`.
pub fn xal_xu_count_byte(s: String, b: i64, i: i64, acc: i64) -> i64 {
    if (i >= s.len()) {
        acc
    } else {
        xal_xu_count_byte(s, b, al_wrap((i + 1)), (if (al_at(s, i) == b) { al_wrap((acc + 1)) } else { acc }))
    }
}

/// Byte loop of `xal-xu-modname-p`; `start` is true at the first byte of a segment.
pub fn xal_xu_modname_loop(s: String, i: i64, n: i64, start: bool) -> bool {
    if (i >= n) {
        (!al_truthy(&(start)))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            if al_truthy(&(start)) {
                None
            } else {
                xal_xu_modname_loop(s, al_wrap((i + 1)), n, true)
            }
        } else if (((c >= 97) && (c <= 122)) || (c == 95)) {
            xal_xu_modname_loop(s, al_wrap((i + 1)), n, None)
        } else if ((!al_truthy(&(start))) && (((c >= 48) && (c <= 57)) || (c == 45))) {
            xal_xu_modname_loop(s, al_wrap((i + 1)), n, None)
        } else {
            None
        }
    }
}

/// Every string of a list is a valid published trait name.
pub fn xal_xu_tnames_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && al_truthy(&(xal_xu_tname_p(head(xs))))) {
        xal_xu_tnames_p(tail(xs))
    } else {
        None
    }
}

/// The mangled component of a target list (the compiler's `xa-trxu-targets-comp`): per position `zv` for an impl
/// variable, the z-encoded name of a named type, the z-encoded head of a constructor pattern, joined by `__`; nil
/// for any other shape.
pub fn xal_xu_targets_comp(ts: Val, ivs: XalStrlist, acc: Val) -> Val {
    if (!pairp(ts)) {
        acc
    } else {
        let t0 = head(ts);
        let c = (if (symbolp(t0) &&
            (!t0.is_none()) &&
            al_truthy(&(xal_t15_member_p(string_downcase(t0.to_string()), ivs)))) { "zv" } else { (if (symbolp(t0) && (!t0.is_none())) { xal_xu_zenc(t0.to_string()) } else { (if (pairp(t0) && symbolp(head(t0)) && (!head(t0).is_none())) { xal_xu_zenc(head(t0).to_string()) } else { None }) }) });
        if c.is_none() {
            None
        } else {
            xal_xu_targets_comp(tail(ts), ivs, (if acc.is_none() { c } else { concat(acc, concat("__", c)) }))
        }
    }
}

/// A mangled component: non-empty lowercase letters, digits and `_`.
pub fn xal_xu_comp_p(s: Val) -> bool {
    if stringp(s) {
        (if (s.len() > 0) { xal_xu_comp_loop(s, 0, s.len()) } else { None })
    } else {
        None
    }
}

/// Byte loop of `xal-xu-comp-p`.
pub fn xal_xu_comp_loop(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else if al_truthy(&({
        let c = al_at(s, i);
        (((c >= 97) && (c <= 122)) || (((c >= 48) && (c <= 57)) || (c == 95)))
    })) {
        xal_xu_comp_loop(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// A default-method name: a non-empty lowercase base name outside `__xat_`.
pub fn xal_xu_meth_p(s: Val) -> bool {
    (
        stringp(s) &&
        (
            (s.len() > 0) &&
            (
                (s == string_downcase(s)) &&
                ((string_find(s, "/", 0) < 0) && (string_find(s, "__xat_", 0) < 0))
            )
        )
    )
}

/// An owner slot: "" (a top-level impl) or a lowercase module name.
pub fn xal_xu_owner_p(s: Val) -> bool {
    if stringp(s) {
        if (s == "") {
            true
        } else {
            (if (s == string_downcase(s)) { xal_xu_modname_p(s) } else { None })
        }
    } else {
        None
    }
}

/// Impl variable slot: proper lists of non-empty lowercase strings with distinct unqualified variable names, each
/// constraint a valid trait name.
pub fn xal_xu_ivars_p(es: Val, seen: XalStrset) -> bool {
    if es.is_none() {
        true
    } else if (!pairp(es)) {
        None
    } else if (pairp(head(es)) &&
        al_truthy(&(xal_xif_proper_list_p(head(es)))) &&
        al_truthy(&(xal_xu_lstrs_p(head(es)))) &&
        (!seen.contains_key(head(head(es)))) &&
        al_truthy(&(xal_xu_meth_p(head(head(es))))) &&
        al_truthy(&(xal_xu_tnames_p(tail(head(es)))))) {
        xal_xu_ivars_p(tail(es), map_put(seen, head(head(es)), true))
    } else {
        None
    }
}

/// A proper list of non-empty lowercase strings.
pub fn xal_xu_lstrs_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) &&
        stringp(head(xs)) &&
        (head(xs).len() > 0) &&
        (head(xs) == string_downcase(head(xs)))) {
        xal_xu_lstrs_p(tail(xs))
    } else {
        None
    }
}

/// One parameterized-impl method template: a proper definition whose header names a template of this impl over
/// valid generic parameters (constrained or not), with proper parameters and a body.
pub fn xal_xu_bdef_p(f: Val, pfx: String) -> bool {
    if pairp(f) {
        if al_truthy(&(xal_xif_proper_list_p(f))) {
            if (xal_list_len(f) >= 4) {
                if symbolp(head(f)) {
                    if (!head(f).is_none()) {
                        if al_truthy(&(xal_t15_member_p(string_downcase(head(f).to_string()), vec!["def", "def-", "defun", "defun-local"]))) {
                            if al_truthy(&({
                                    let hdr = nth(1, f);
                                    if pairp(hdr) {
                                        if al_truthy(&(xal_xif_proper_list_p(hdr))) {
                                            if symbolp(head(hdr)) {
                                                if (!head(hdr).is_none()) {
                                                    if pairp(tail(hdr)) {
                                                        if al_truthy(&({
                                                                let nm = string_downcase(head(hdr).to_string());
                                                                if (nm.len() > pfx.len()) {
                                                                    if al_truthy(&(string_eq_at(nm, 0, pfx))) {
                                                                        xal_xu_comp_p((&nm[pfx.len()..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            })) {
                                                            xal_xu_tps_p(tail(hdr))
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

/// Generic parameters of a method template header: bare or constrained entries, or a `:where` tail.
pub fn xal_xu_tps_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (pairp(xs) && symbolp(head(xs)) && (string_downcase(head(xs).to_string()) == ":where")) {
        xal_t15_where_p(tail(xs))
    } else if (pairp(xs) && al_truthy(&(xal_tgen_tp_p(head(xs))))) {
        xal_xu_tps_p(tail(xs))
    } else {
        None
    }
}

/// Every template of a group, with distinct names.
pub fn xal_xu_bdefs_p(ds: Val, pfx: String, seen: XalStrset) -> bool {
    if ds.is_none() {
        true
    } else if (!pairp(ds)) {
        None
    } else if (al_truthy(&(xal_xu_bdef_p(head(ds), pfx))) &&
        (!(seen.contains_key(string_downcase((head(nth(1, head(ds)))).to_string()))))) {
        xal_xu_bdefs_p(tail(ds), pfx, map_put(seen, string_downcase((head(nth(1, head(ds)))).to_string()), true))
    } else {
        None
    }
}

/// A transported group's link list: Wave-T14 entries (`xal-tgen-links-p` per entry, against its own module), and a
/// private entry only for a module-qualified function of the owning module.
pub fn xal_xu_links_p(ls: Val, own: String) -> bool {
    if ls.is_none() {
        true
    } else if (!pairp(ls)) {
        None
    } else if (pairp(head(ls)) &&
        al_truthy(&(xal_xif_proper_list_p(head(ls)))) &&
        (xal_list_len(head(ls)) == 6) &&
        al_truthy(&(xal_tgen_name_p(nth(0, head(ls))))) &&
        al_truthy(&(xal_tgen_links_p(vec![head(ls)], xal_tgen_mod_of(nth(0, head(ls)))))) &&
        (al_eq(nth(4, head(ls)), true) ||
            ((own.len() > 0) && (xal_tgen_mod_of(nth(0, head(ls))) == own)))) {
        xal_xu_links_p(tail(ls), own)
    } else {
        None
    }
}

/// A non-empty proper list of type expressions.
pub fn xal_xu_targets_p(ts: Val) -> bool {
    if pairp(ts) {
        (if al_truthy(&(xal_xif_proper_list_p(ts))) { xal_t15_tyx_p(vec![ts]) } else { None })
    } else {
        None
    }
}

/// `xal-xif-valid-meta-p` arm for the Wave-T18E heads (mirrors `xa-trxu-valid-meta-p` in the compiler); every
/// record must be spelled in the compiler's lowercase.
pub fn xal_xu_valid_p(h: String, m: String, f: Val) -> bool {
    if al_truthy(&(string_eq_at(m, 0, concat("(", concat(h, " "))))) {
        if al_truthy(&(xal_xu_tname_p(nth(1, f)))) {
            (if (h == "__xa_pimpl_meta") { if (xal_list_len(f) == 9) {
                if al_truthy(&(xal_xu_comp_p(nth(2, f)))) {
                    if al_truthy(&(xal_xu_targets_p(nth(3, f)))) {
                        if al_truthy(&(xal_xif_proper_list_p(nth(4, f)))) {
                            if al_truthy(&(xal_xu_ivars_p(nth(4, f), HashMap::new()))) {
                                if al_truthy(&(xal_xu_owner_p(nth(5, f)))) {
                                    if al_truthy(&(xal_t15_ivars_used_p(xal_t15_ivar_names(nth(4, f), None), nth(3, f)))) {
                                        if (xal_xu_targets_comp(nth(3, f), xal_t15_ivar_names(nth(4, f), None), None) == nth(2, f)) {
                                            if pairp(nth(6, f)) {
                                                if al_truthy(&(xal_xu_bdefs_p(nth(6, f), xal_xu_bimpl_pfx(nth(1, f), nth(2, f)), HashMap::new()))) {
                                                    if al_truthy(&(xal_xu_links_p(nth(7, f), nth(5, f)))) {
                                                        xal_tgen_frees_p(nth(8, f))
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
            } } else { (if (h == "__xa_tdef_meta") { if (xal_list_len(f) == 7) {
                if al_truthy(&(xal_xu_meth_p(nth(2, f)))) {
                    if al_truthy(&(xal_xu_owner_p(nth(3, f)))) {
                        if (nth(3, f) == xal_tgen_mod_of(nth(1, f))) {
                            if al_truthy(&(xal_tgen_def_p(nth(4, f), xal_xu_tdef_name(nth(1, f), nth(2, f))))) {
                                if al_truthy(&(xal_xu_links_p(nth(5, f), nth(3, f)))) {
                                    xal_tgen_frees_p(nth(6, f))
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
            } } else { (if (h == "__xa_pimpl_none") { if (xal_list_len(f) == 4) {
                if al_truthy(&(xal_xu_comp_p(nth(2, f)))) {
                    (stringp(nth(3, f)) && ((nth(3, f)).len() > 0))
                } else {
                    None
                }
            } else {
                None
            } } else { (if (h == "__xa_tdef_none") { if (xal_list_len(f) == 4) {
                if al_truthy(&(xal_xu_meth_p(nth(2, f)))) {
                    (stringp(nth(3, f)) && ((nth(3, f)).len() > 0))
                } else {
                    None
                }
            } else {
                None
            } } else { None }) }) }) })
        } else {
            None
        }
    } else {
        None
    }
}

/// Parses one metadata text into its form, or nil.
pub fn xal_xu_parse(m: String) -> Val {
    let r = try_parse_lisp(m);
    if (al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1))) {
        head(al_at(r, 1))
    } else {
        None
    }
}

/// The Wave-T14 import shape `(__xa_tgen_meta <name> t <def> <links> <frees>)` of the templates of one Wave-T18E
/// record text, prepended to `acc` (refusals carry none), so `xal-tgen-tokens` and `xal-tgen-link-map` see them.
pub fn xal_xu_tgen_forms(m: String, acc: Vec<Val>) -> Vec<Val> {
    let h = xal_t15_meta_head(m);
    let f = (if ((h == "__xa_pimpl_meta") || (h == "__xa_tdef_meta")) { xal_xu_parse(m) } else { None });
    if (!pairp(f)) {
        acc
    } else if (h == "__xa_tdef_meta") {
        cons(vec![sym("__xa_tgen_meta"), "", true, nth(4, f), nth(5, f), nth(6, f)], acc)
    } else {
        cons(vec![sym("__xa_tgen_meta"), "", true, None, nth(7, f), nth(8, f)], acc)
    }
}

/// Duplicate key of a Wave-T18E record: one transport (or refusal) per parameterized impl component and per trait
/// default method in the manifest.
pub fn xal_xu_dup_key(m: String) -> Val {
    let h = xal_t15_meta_head(m);
    let f = xal_xu_parse(m);
    if (!(pairp(f) && (xal_list_len(f) >= 3) && stringp(nth(1, f)) && stringp(nth(2, f)))) {
        None
    } else if ((h == "__xa_pimpl_meta") || (h == "__xa_pimpl_none")) {
        cons("pimpl", concat(nth(1, f), concat(" at ", nth(2, f))))
    } else {
        cons("tdef", concat(nth(1, f), concat(" method ", nth(2, f))))
    }
}

/// Mangled method names of the impl records of one trait in one unit's metadata texts.
pub fn xal_xu_impl_names(ms: XalStrlist, tlow: String, acc: XalStrset) -> XalStrset {
    if ms.is_none() {
        acc
    } else {
        let h = xal_t15_meta_head(head(ms));
        let f = if ((h == "__xa_impl_meta") || (h == "__xa_impl_meta2")) {
            xal_xu_parse(head(ms))
        } else {
            None
        };
        xal_xu_impl_names(tail(ms), tlow, if (pairp(f) && (xal_list_len(f) >= 4) && (nth(1, f) == tlow)) {
            xal_xu_mangled(nth(3, f), acc)
        } else {
            acc
        })
    }
}

/// Adds the mangled names of a `(("<m>" "<mangled>") ...)` list.
pub fn xal_xu_mangled(ps: Val, acc: XalStrset) -> XalStrset {
    if (!pairp(ps)) {
        acc
    } else if (pairp(head(ps)) && pairp(tail(head(ps))) && stringp(nth(1, head(ps)))) {
        xal_xu_mangled(tail(ps), map_put(acc, nth(1, head(ps)), true))
    } else {
        xal_xu_mangled(tail(ps), acc)
    }
}

/// Tests whether some template of a group is named by an impl record of the same unit.
pub fn xal_xu_some_named_p(ds: Val, names: XalStrset) -> bool {
    if (!pairp(ds)) {
        None
    } else if names.contains_key(string_downcase((head(nth(1, head(ds)))).to_string())) {
        true
    } else {
        xal_xu_some_named_p(tail(ds), names)
    }
}

/// One overlap target `(vec trait patterns display unit-index)` of a parameterized-impl transport record: its
/// targets with every declared variable as a pattern variable and every other position a constructor pattern or
/// a concrete key, the shape `xal-t15-overlap-p` compares.
pub fn xal_xu_target(f: Val, idx: i64) -> Val {
    vec![
        nth(1, f),
        xal_xu_pats(nth(3, f), xal_t15_ivar_names(nth(4, f), None), None),
        xal_t15_pats_show(nth(3, f), None),
        idx
    ]
}

/// Pattern form of a target list.
pub fn xal_xu_pats(ts: Val, ivs: XalStrlist, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(ts)) {
        reverse(acc)
    } else {
        let t0 = head(ts);
        xal_xu_pats(tail(ts), ivs, cons(
            (if (symbolp(t0) &&
                (!t0.is_none()) &&
                al_truthy(&(xal_t15_member_p(string_downcase(t0.to_string()), ivs)))) { t0 } else { (if (pairp(t0) && symbolp(head(t0))) { t0 } else { (if symbolp(t0) { string_downcase(t0.to_string()) } else { format_sexp(t0) }) }) }),
            acc
        ))
    }
}

/// Checks every Wave-T18E record of one unit against what that unit itself publishes, so no unit can speak for
/// another unit's trait, impl or module. A parameterized-impl transport must name only method templates of its
/// trait (`xal-xu-tmpl-names-ok-p`), at least one of them listed by an impl record of the same unit, with an owner
/// module the unit defines; a parameterized-impl refusal must match an impl record of the unit; a default-method
/// record or refusal must come from the unit that publishes the trait, for a method the trait declares (and, for a
/// `meta2` trait, lists as defaulted). Returns `(error . targets)` with the transport targets added.
pub fn xal_xu_unit(ms: XalStrlist, all: XalStrlist, idx: i64, prev: Vec<Val>, paths: XalStrlist, tm: HashMap<String, Val>, mods: XalStrset, sn: XalStrset) -> Val {
    if ms.is_none() {
        cons(None, prev)
    } else {
        let h = xal_t15_meta_head(head(ms));
        let f = if (al_truthy(&(xal_xu_head_p(h))) || (h == "__xa_tgen_meta")) {
            xal_xu_parse(head(ms))
        } else {
            None
        };
        let e = (if (!pairp(f)) { None } else { (if (h == "__xa_tgen_meta") { xal_xu_tgen_err(f, mods, sn) } else { xal_xu_own_err(h, f, all, idx, tm, mods, sn) }) });
        if (!pairp(f)) {
            xal_xu_unit(tail(ms), all, idx, prev, paths, tm, mods, sn)
        } else if al_truthy(&(e)) {
            cons(
                concat("Link error: ", concat(h, concat(" record of ", concat(nth(1, f), concat(" in ", concat(nth(idx, paths), concat(": ", e))))))),
                prev
            )
        } else if (!(h == "__xa_pimpl_meta")) {
            xal_xu_unit(tail(ms), all, idx, prev, paths, tm, mods, sn)
        } else {
            let tg = xal_xu_target(f, idx);
            let oe = xal_t15_overlap_one(tg, prev, paths);
            if al_truthy(&(oe)) {
                cons(oe, prev)
            } else {
                xal_xu_unit(tail(ms), all, idx, cons(tg, prev), paths, tm, mods, sn)
            }
        }
    }
}

/// Ownership error of the link list of a template record published by one unit, or nil. Every function a template
/// of a unit calls is a function of that unit, so an entry claiming a public function must name one of the unit's
/// `S` signatures, and a private entry must name a function of the record's home module `home`, which the unit
/// must define: a forged entry can name no other unit's function, public flag or not.
pub fn xal_xu_links_err(ls: Val, home: String, mods: XalStrset, sn: XalStrset) -> Val {
    if (!pairp(ls)) {
        None
    } else if al_eq(nth(4, head(ls)), true) {
        if sn.contains_key(nth(0, head(ls))) {
            xal_xu_links_err(tail(ls), home, mods, sn)
        } else {
            concat("link entry ", concat(nth(0, head(ls)), " is not a public function of that unit"))
        }
    } else if ((home.len() > 0) && mods.contains_key(home) && (xal_tgen_mod_of(nth(0, head(ls))) == home)) {
        xal_xu_links_err(tail(ls), home, mods, sn)
    } else {
        concat("link entry ", concat(nth(0, head(ls)), " is not a function of a module that unit defines"))
    }
}

/// Ownership error of a Wave-T14 `__xa_tgen_meta` record: a module-qualified template must belong to a module its
/// unit defines, and its link list obeys `xal-xu-links-err`.
pub fn xal_xu_tgen_err(f: Val, mods: XalStrset, sn: XalStrset) -> Val {
    let home = xal_tgen_mod_of(nth(1, f));
    if ((home.len() > 0) && (!mods.contains_key(home))) {
        "its module is not defined by that unit"
    } else {
        xal_xu_links_err(nth(4, f), home, mods, sn)
    }
}

/// Lowercase names of a unit's `S` signatures.
pub fn xal_xu_sig_names(sigs: XalVeclist, acc: XalStrset) -> XalStrset {
    if sigs.is_none() {
        acc
    } else {
        xal_xu_sig_names(tail(sigs), map_put(acc, string_downcase(al_at(head(sigs), 0)), true))
    }
}

/// Ownership error of one parsed Wave-T18E record of unit `idx`, or nil.
pub fn xal_xu_own_err(h: String, f: Val, all: XalStrlist, idx: i64, tm: HashMap<String, Val>, mods: XalStrset, sn: XalStrset) -> Val {
    let tr = tm.get(nth(1, f));
    if (h == "__xa_pimpl_meta") {
        if (!((nth(5, f) == "") || mods.contains_key(nth(5, f)))) {
            "its owner module is not defined by that unit"
        } else if al_truthy(&(xal_xu_links_err(nth(7, f), nth(5, f), mods, sn))) {
            xal_xu_links_err(nth(7, f), nth(5, f), mods, sn)
        } else if tr.is_none() {
            "no unit publishes the trait"
        } else if (!(al_truthy(&(xal_xu_tmpl_names_ok_p(nth(6, f), xal_xu_bimpl_pfx(nth(1, f), nth(2, f)), al_at(tr, 1)))))) {
            "a template is not a method of the trait at that impl"
        } else if (!(al_truthy(&(xal_xu_some_named_p(nth(6, f), xal_xu_impl_names(all, nth(1, f), HashMap::new())))))) {
            "it matches no impl record of that unit"
        } else {
            None
        }
    } else if (h == "__xa_pimpl_none") {
        if al_truthy(&(xal_xu_pfx_named_p(map_keys(xal_xu_impl_names(all, nth(1, f), HashMap::new())), xal_xu_bimpl_pfx(nth(1, f), nth(2, f))))) {
            None
        } else {
            "it matches no impl record of that unit"
        }
    } else if (tr.is_none() || (!(al_at(tr, 0) == idx))) {
        "that unit does not publish the trait"
    } else if (!(al_truthy(&(xal_t15_member_p(nth(2, f), al_at(tr, 1)))))) {
        "the trait declares no such method"
    } else if ((h == "__xa_tdef_meta") &&
        (!(al_eq(al_at(tr, 2), sym("any")))) &&
        (!(al_truthy(&(xal_t15_member_p(nth(2, f), al_at(tr, 2))))))) {
        "the trait declares no default for that method"
    } else if (h == "__xa_tdef_meta") {
        xal_xu_links_err(nth(5, f), nth(3, f), mods, sn)
    } else {
        None
    }
}

/// Tests whether every template of a group is named `<prefix><method>` for a method of the trait.
pub fn xal_xu_tmpl_names_ok_p(ds: Val, pfx: String, ms: XalStrlist) -> bool {
    if (!pairp(ds)) {
        true
    } else if al_truthy(&({
        let nm = string_downcase((head(nth(1, head(ds)))).to_string());
        if al_truthy(&(string_eq_at(nm, 0, pfx))) {
            xal_xu_zenc_member_p((&nm[pfx.len()..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ms)
        } else {
            None
        }
    })) {
        xal_xu_tmpl_names_ok_p(tail(ds), pfx, ms)
    } else {
        None
    }
}

/// Tests whether a mangled method component is the z-encoding of a method base name of a list.
pub fn xal_xu_zenc_member_p(c: String, ms: XalStrlist) -> bool {
    if ms.is_none() {
        None
    } else if (xal_xu_zenc(head(ms)) == c) {
        true
    } else {
        xal_xu_zenc_member_p(c, tail(ms))
    }
}

/// Tests whether some name of a list starts with `pfx`.
pub fn xal_xu_pfx_named_p(ns: XalStrlist, pfx: String) -> bool {
    if ns.is_none() {
        None
    } else if al_truthy(&(string_eq_at(head(ns), 0, pfx))) {
        true
    } else {
        xal_xu_pfx_named_p(tail(ns), pfx)
    }
}

/// Every trait record of the manifest, `trait -> (vec unit-index method-base-names defaulted-base-names-or-any)`:
/// a `meta2` record lists its defaulted methods, an old-shape record does not (`any`).
pub fn xal_xu_trait_map(i: i64, n: i64, imap: XalIdxvecmap, acc: HashMap<String, Val>) -> HashMap<String, Val> {
    if (i >= n) {
        acc
    } else {
        xal_xu_trait_map(al_wrap((i + 1)), n, imap, xal_xu_unit_traits(al_at(imap.get(i), 1), i, acc))
    }
}

/// Adds one unit's trait records to a trait map.
pub fn xal_xu_unit_traits(ms: XalStrlist, idx: i64, acc: HashMap<String, Val>) -> HashMap<String, Val> {
    if ms.is_none() {
        acc
    } else {
        let h = xal_t15_meta_head(head(ms));
        let f = if ((h == "__xa_trait_meta") || (h == "__xa_trait_meta2")) {
            xal_xu_parse(head(ms))
        } else {
            None
        };
        xal_xu_unit_traits(tail(ms), idx, if (pairp(f) && (xal_list_len(f) >= 5) && stringp(nth(1, f))) {
            map_put(acc, nth(1, f), vec![
                idx,
                xal_xu_meth_bases(nth(4, f), None),
                (if (h == "__xa_trait_meta2") { xal_xu_str_bases(nth(7, f), None) } else { sym("any") })
            ])
        } else {
            acc
        })
    }
}

/// Lowercase base names of the method tuples of a trait record.
pub fn xal_xu_meth_bases(ms: Val, acc: XalStrlist) -> XalStrlist {
    if (!pairp(ms)) {
        acc
    } else if (pairp(head(ms)) && stringp(head(head(ms)))) {
        xal_xu_meth_bases(tail(ms), cons(string_downcase(xal_xu_base(head(head(ms)))), acc))
    } else {
        xal_xu_meth_bases(tail(ms), acc)
    }
}

/// Lowercase base names of a list of strings.
pub fn xal_xu_str_bases(xs: Val, acc: XalStrlist) -> XalStrlist {
    if (!pairp(xs)) {
        acc
    } else if stringp(head(xs)) {
        xal_xu_str_bases(tail(xs), cons(string_downcase(xal_xu_base(head(xs))), acc))
    } else {
        xal_xu_str_bases(tail(xs), acc)
    }
}

/// Names of the modules a unit defines (its `__xa_mod_meta` records).
pub fn xal_xu_unit_mods(ms: XalStrlist, acc: XalStrset) -> XalStrset {
    if ms.is_none() {
        acc
    } else {
        let f = (if (xal_t15_meta_head(head(ms)) == "__xa_mod_meta") { xal_xu_parse(head(ms)) } else { None });
        xal_xu_unit_mods(tail(ms), if (pairp(f) && stringp(nth(1, f))) {
            map_put(acc, string_downcase(nth(1, f)), true)
        } else {
            acc
        })
    }
}

/// Collects the impl targets every unit publishes (`xal-t15-impl-target`) into one list.
pub fn xal_xu_all_targets(i: i64, n: i64, imap: XalIdxvecmap, acc: Vec<Val>) -> Vec<Val> {
    if (i >= n) {
        acc
    } else {
        xal_xu_all_targets(al_wrap((i + 1)), n, imap, xal_xu_unit_targets(al_at(imap.get(i), 1), i, acc))
    }
}

/// Adds one unit's impl targets.
pub fn xal_xu_unit_targets(ms: XalStrlist, idx: i64, acc: Vec<Val>) -> Vec<Val> {
    if ms.is_none() {
        acc
    } else {
        let tg = xal_t15_impl_target(head(ms), idx);
        xal_xu_unit_targets(tail(ms), idx, (if tg.is_none() { acc } else { cons(tg, acc) }))
    }
}

/// Manifest-wide Wave-T18E check, run after the Wave-T15 overlap pass: every Wave-T18E record is owned by the unit
/// that publishes it (`xal-xu-own-err`), and every transport's targets overlap no impl target (concrete or pattern,
/// transport targets included) of another unit. Returns an error string or nil.
pub fn xal_xu_check(i: i64, n: i64, imap: XalIdxvecmap, paths: XalStrlist, prev: Vec<Val>, tm: HashMap<String, Val>) -> Val {
    if (i >= n) {
        None
    } else {
        let ms = al_at(imap.get(i), 1);
        let r = xal_xu_unit(ms, ms, i, prev, paths, tm, xal_xu_unit_mods(ms, HashMap::new()), xal_xu_sig_names((if (imap.get(i).len() > 2) { al_at(imap.get(i), 2) } else { None }), HashMap::new()));
        if al_truthy(&(head(r))) {
            head(r)
        } else {
            xal_xu_check(al_wrap((i + 1)), n, imap, paths, tail(r), tm)
        }
    }
}

/// Wave-T15 overlap pass followed by the Wave-T18E check (`xal-xif-dup-check`).
pub fn xal_xu_coherence(n: i64, imap: XalIdxvecmap, paths: XalStrlist) -> Val {
    let e = xal_t15_overlap_check(0, n, imap, paths, None);
    if al_truthy(&(e)) {
        e
    } else {
        xal_xu_check(0, n, imap, paths, xal_xu_all_targets(0, n, imap, None), xal_xu_trait_map(0, n, imap, HashMap::new()))
    }
}

/// Wave-T18E linker checks: well-formed transport and refusal records accepted and forged ones rejected (slot counts,
/// components, template names of another impl or trait, private links outside the owning module, a mismatched owner,
/// duplicate variables, a capitalized head); the import shape handing link lists to callers; one transport per key;
/// a transport naming no impl record of its unit or overlapping another unit's impl rejected; and COMDAT folding of
/// transported instances (equal identities fold, a differing member identity fails the link).
pub fn xal_run_self_test_xu() -> Option<String> {
    let def1 = "(defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a)) (y (list a))) -> i64 (m/count x 0))";
    let stub = "(defun (m/count a) ((xs (list a)) (n i64)) -> i64 nil)";
    let lk = concat("((\"m/count\" 2 0 0 nil ", stub, "))");
    let pm = concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " (\"null\"))");
    let tdef = "(defun (__xat_tdef_mz2ford_gt (a m/ord)) ((x a) (y a)) -> bool (> (m/cmp x y) 0))";
    let td = concat("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" ", tdef, " () (\">\"))");
    let ok = vec![
        pm,
        td,
        "(__xa_pimpl_none \"m/ord\" \"list\" \"it calls hid\")",
        "(__xa_tdef_none \"m/ord\" \"gt\" \"it calls hid\")"
    ];
    let bad = vec![
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, ")"),
        concat("(__xa_pimpl_meta \"m/ord\" \"LIST\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"vec\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/eq\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"q\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\") (\"a\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" () ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" () ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, " ", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" ((defun (__xat_bimpl_mz2ford_list_cmp (a m/ord)) ((x (list a))) -> i64)) ", lk, " ())"),
        concat("(__XA_PIMPL_META \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_tdef_meta \"m/ord\" \"lt\" \"m\" ", tdef, " () ())"),
        concat("(__xa_tdef_meta \"m/ord\" \"gt\" \"\" ", tdef, " () ())"),
        concat("(__xa_tdef_meta \"m/ord\" \"m/gt\" \"m\" ", tdef, " () ())"),
        concat("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" (defun (__xat_tdef_mz2ford_gt a) ((x a)) -> bool t) () ())"),
        concat("(__xa_tdef_meta \"m/ord\" \"gt\" \"m\" ", tdef, " ((\"q/count\" 2 0 0 nil (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((vec a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"not a trait\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\") (\"b\")) \"m\" (", def1, ") ", lk, " ())"),
        concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m..x\" (", def1, ") ", lk, " ())"),
        "(__xa_pimpl_none \"m/ord\" \"list\" \"\")",
        "(__xa_tdef_none \"m/ord\" \"gt\")"
    ];
    let fs = xal_tgen_forms(vec![pm, td], None);
    let im = "(__xa_impl_meta \"m/ord\" \"list\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))";
    let tr = "(__xa_trait_meta \"m/ord\" \"m/ord\" \"a\" ((\"m/cmp\" ((\"x\" a) (\"y\" a)) i64 nil) (\"m/gt\" ((\"x\" a) (\"y\" a)) bool nil)))";
    let md = "(__xa_mod_meta \"m\" (\"ord\" \"cmp\" \"gt\") nil nil nil)";
    let sq = "(__xa_trait_meta2 \"m/seq\" \"Seq\" (\"c\") ((\"seq-len\" ((\"xs\" c)) i64 nil nil) (\"seq-empty\" ((\"xs\" c)) bool nil nil)) () () (\"seq-empty\"))";
    let tdl = concat("(__xa_tdef_meta \"m/seq\" \"seq-len\" \"m\" (defun (__xat_tdef_mz2fseq_seqz2dlen (c m/seq)) ((xs c)) -> i64 0) () ())");
    let rogue = concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, " (defun (__xat_bimpl_mz2ford_list_rogue (a m/ord)) ((x (list a))) -> i64 0)) ", lk, " ())");
    let u0 = vec![tr, md, im, pm, td];
    let pubq = concat("(__xa_pimpl_meta \"m/ord\" \"list\" ((list a)) ((\"a\" \"m/ord\")) \"m\" (", def1, ") ((\"q/count\" 2 0 0 t (defun (q/count a) ((xs (list a)) (n i64)) -> i64 nil))) ())");
    let tg = "(__xa_tgen_meta \"q/sort\" t (defun (q/sort (a m/ord)) ((xs (list a))) -> (list a) xs) () ())";
    let imv = "(__xa_impl_meta \"m/ord\" \"vec\" ((\"cmp\" \"__xat_bimpl_mz2ford_list_cmp\")) ((\"a\" \"m/ord\")))";
    let paths = vec!["a.xao", "b.xao"];
    let inst = "xfn:__xat_impl_mz2ford_list_p_cmp";
    let gid = map_put(HashMap::new(), "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 41);
    let o1 = xal_st_dup_obj("o11111111_", vec![inst], gid);
    let o2 = xal_st_dup_obj("o22222222_", vec![inst], gid);
    let o3 = xal_st_dup_obj(
        "o33333333_",
        vec![inst],
        map_put(HashMap::new(), "__xat_gid:__xat_impl_mz2ford_list_p_cmp", 42)
    );
    if (!((xal_xu_zenc("m/ord") == "mz2ford") && (xal_xu_zenc("zed") == "zzed"))) {
        "Self-test failed: Wave-T18E z-encoding differs from the compiler's naming contract"
    } else if (!(al_truthy(&(xal_xif_valid_meta_p(nth(0, ok)))) &&
        al_truthy(&(xal_xif_valid_meta_p(nth(1, ok)))) &&
        al_truthy(&(xal_xif_valid_meta_p(nth(2, ok)))) &&
        al_truthy(&(xal_xif_valid_meta_p(nth(3, ok)))))) {
        "Self-test failed: XIF1 rejected a well-formed Wave-T18E transport or refusal record"
    } else if al_truthy(&(xal_st_any_valid_meta_p(bad))) {
        concat("Self-test failed: XIF1 accepted a malformed or forged Wave-T18E record ", xal_xu_first_valid(bad))
    } else if (!((xal_list_len(fs) == 2) &&
        (xal_tgen_link_map(fs, HashMap::new())).contains_key("m/count") &&
        (xal_tgen_tokens(fs, HashMap::new(), HashMap::new())).contains_key(">") &&
        (xal_tgen_tokens(fs, HashMap::new(), HashMap::new())).contains_key("null"))) {
        "Self-test failed: Wave-T18E link and free lists do not reach the caller's externs and references"
    } else if (!(xal_xif_meta_dup_key(pm) == cons("pimpl", "m/ord at list"))) {
        "Self-test failed: Wave-T18E duplicate key"
    } else if (!((xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, u0]), paths)).is_none())) {
        concat("Self-test failed: records owned by their unit were rejected: ", (xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, u0]), paths)).to_string())
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, vec![tr, md, pm]]), paths),
        "matches no impl record"
    ))))) {
        "Self-test failed: a transport without an impl record of its unit was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put(HashMap::new(), 0, vec![None, vec![tr, md, imv, pm]]), 1, vec![None, vec![im]]), paths),
        "overlapping impls of trait m/ord"
    ))))) {
        "Self-test failed: a transport overlapping another unit's impl was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put(HashMap::new(), 0, vec![None, vec![tr, md]]), 1, vec![None, vec![im, pm]]), paths),
        "owner module is not defined by that unit"
    ))))) {
        "Self-test failed: a transport naming another unit's module as its owner was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put(HashMap::new(), 0, vec![None, vec![tr, md]]), 1, vec![None, vec![td]]), paths),
        "does not publish the trait"
    ))))) {
        "Self-test failed: a default-method record published by a unit that does not own the trait was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put(HashMap::new(), 0, vec![None, vec![tr, md]]), 1, vec![None, vec![nth(3, ok)]]), paths),
        "does not publish the trait"
    ))))) {
        "Self-test failed: a default-method refusal published by a unit that does not own the trait was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(2, map_put(map_put(HashMap::new(), 0, vec![None, vec![tr, md, im]]), 1, vec![None, vec![nth(2, ok)]]), paths),
        "matches no impl record"
    ))))) {
        "Self-test failed: a parameterized-impl refusal published by a unit without that impl was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, vec![sq, md, tdl]]), paths),
        "declares no default"
    ))))) {
        "Self-test failed: a default-method record for a method without a default was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, vec![tr, md, im, rogue]]), paths),
        "not a method of the trait"
    ))))) {
        "Self-test failed: a transport smuggling a template that is no method of the trait was accepted"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, vec![tr, md, im, pubq]]), paths),
        "q/count is not a public function"
    ))))) {
        "Self-test failed: a transport link entry claiming another unit's function public was accepted"
    } else if (!((xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, vec![tr, md, im, pubq], vec![vec!["q/count", 2, ""]]]), paths)).is_none())) {
        "Self-test failed: a transport link entry naming a public function of its unit was rejected"
    } else if (!(al_truthy(&(xal_st_has_p(
        xal_xu_coherence(1, map_put(HashMap::new(), 0, vec![None, vec![md, tg]]), paths),
        "its module is not defined by that unit"
    ))))) {
        "Self-test failed: a template record of a module its unit does not define was accepted"
    } else if (!((xal_check_dup_syms(vec![cons(0, o1), cons(1, o2)])).is_none())) {
        "Self-test failed: equal transported impl instances in two units were not folded"
    } else if (!(al_truthy(&(xal_st_has_p(xal_check_dup_syms(vec![cons(0, o1), cons(1, o3)]), "differs between"))))) {
        "Self-test failed: transported impl instances with different identities were folded"
    } else {
        None
    }
}

/// First metadata text of a list that `xal-xif-valid-meta-p` accepts, or "" (self-test diagnostics).
pub fn xal_xu_first_valid(ms: XalStrlist) -> String {
    if ms.is_none() {
        ""
    } else if al_truthy(&(xal_xif_valid_meta_p(head(ms)))) {
        head(ms)
    } else {
        xal_xu_first_valid(tail(ms))
    }
}

