// [Alien pure view (rust) | 57 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True when `f` is a raw `(newtype ...)` or `(macros/newtype ...)` declaration (or `<alias>/newtype`).
// local
fn xal_t21a_raw_head_p(f: Val, aliases: Val) -> bool {
    if pairp(f) {
        if al_truthy(&(xal_proper_list_p(f))) {
            if symbolp(head(f)) {
                if (!head(f).is_none()) {
                    {
                        let h = string_downcase(head(f).to_string());
                        (
                            (h == "newtype") ||
                            ((h == "macros/newtype") || ((!aliases.is_none()) && aliases.contains_key(h)))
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
}

/// True when `ty` is an internal `(__xa_ntbase <base>)` newtype carrier marker.
pub fn xal_t21a_ntbase_p(ty: Val) -> bool {
    if pairp(ty) {
        if al_truthy(&(xal_proper_list_p(ty))) {
            (
                (xal_proper_list_len(ty) == 2) &&
                (
                    symbolp(head(ty)) &&
                    ((!head(ty).is_none()) && (string_downcase(head(ty).to_string()) == "__xa_ntbase"))
                )
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Extracts `(cons field base)` from a carrier field spec `(field (__xa_ntbase base))`,
/// `(field (__xa_ntbase base) pred ...)` (post-refinement-desugar shape), or parenthesized `((...))`.
// local
fn xal_t21a_carrier_field(f: Val) -> Val {
    if (pairp(f) &&
        al_truthy(&(xal_proper_list_p(f))) &&
        (xal_proper_list_len(f) == 3) &&
        symbolp(head(f)) &&
        (al_eq(head(f), sym("struct")) || al_eq(head(f), sym("defstruct")))) {
        let f2 = nth(2, f);
        let fld = if (pairp(f2) &&
                al_truthy(&(xal_proper_list_p(f2))) &&
                (xal_proper_list_len(f2) == 1) &&
                pairp(head(f2))) {
            head(f2)
        } else {
            f2
        };
        let fln = if (pairp(fld) && al_truthy(&(xal_proper_list_p(fld)))) {
            xal_proper_list_len(fld)
        } else {
            0
        };
        if ((fln >= 2) &&
            symbolp(head(fld)) &&
            (!head(fld).is_none()) &&
            al_truthy(&(xal_t21a_ntbase_p(head(tail(fld)))))) {
            let inner = head(tail(head(tail(fld))));
            if (fln == 2) {
                cons(head(fld), inner)
            } else {
                cons(
                    head(fld),
                    cons(inner, cons(sym("nt-b"), xal_t12_subst_list(tail(tail(fld)), head(fld), sym("nt-b"), None)))
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Unwraps `(__xa_ntbase base)` (and any refinement wrapper) for trait-pass struct field scans.
pub fn xal_t21a_strip_ntbase(ty: Val) -> Val {
    let t1 = (if al_truthy(&(xal_t21a_ntbase_p(ty))) { head(tail(ty)) } else { ty });
    if al_truthy(&(xal_t12_refine_form_p(t1, None))) {
        head(t1)
    } else {
        t1
    }
}

/// Unwraps `(__xa_ntbase ...)` inside a single flattened `(field type)` struct spec for trait-pass scans.
pub fn xal_t21a_flat_field(fld: Val) -> Val {
    if (pairp(fld) &&
        al_truthy(&(xal_proper_list_p(fld))) &&
        (xal_proper_list_len(fld) >= 2) &&
        al_truthy(&(xal_t21a_ntbase_p(head(tail(fld)))))) {
        vec![head(fld), xal_t21a_strip_ntbase(head(tail(fld)))]
    } else {
        fld
    }
}

/// True when `f` is a compiler `--macroexpand` newtype carrier `(struct hdr (field (__xa_ntbase base)))`.
// local
fn xal_t21a_carrier_p(f: Val) -> bool {
    (!xal_t21a_carrier_field(f).is_none())
}

/// Collects `"<alias>/newtype"` keys from `(import macros :as <alias>)` forms in the current scope.
// local
fn xal_t21a_macro_aliases(forms: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        xal_t21a_macro_aliases(tail(forms), if (pairp(f) &&
                al_truthy(&(xal_proper_list_p(f))) &&
                (xal_proper_list_len(f) >= 4) &&
                symbolp(head(f)) &&
                (string_downcase(head(f).to_string()) == "import") &&
                symbolp(nth(1, f)) &&
                (string_downcase((nth(1, f)).to_string()) == "macros") &&
                symbolp(nth(2, f)) &&
                (string_downcase((nth(2, f)).to_string()) == ":as") &&
                symbolp(nth(3, f)) &&
                (!((nth(3, f)).is_none()))) {
            map_put(acc, concat(string_downcase((nth(3, f)).to_string()), "/newtype"), true)
        } else {
            acc
        })
    }
}

/// Fast-path scan: true when `forms` (top-level or directly inside any `(module ...)`) contains a newtype or carrier.
pub fn xal_t21a_present_p(forms: Val, aliases: Val) -> bool {
    if (!pairp(forms)) {
        None
    } else if (al_truthy(&(xal_t21a_raw_head_p(head(forms), aliases))) ||
        al_truthy(&(xal_t21a_carrier_p(head(forms))))) {
        true
    } else if (pairp(head(forms)) &&
        al_truthy(&(xal_proper_list_p(head(forms)))) &&
        al_eq(head(head(forms)), sym("module")) &&
        pairp(tail(head(forms))) &&
        al_truthy(&({
            let mb = tail(tail(head(forms)));
            xal_t21a_present_p(mb, xal_t21a_macro_aliases(mb, aliases))
        }))) {
        true
    } else {
        xal_t21a_present_p(tail(forms), aliases)
    }
}

/// Reserved type names that a newtype declaration cannot shadow.
// local
fn xal_t21a_reserved_type_p(s: String) -> bool {
    al_or(
        xal_reserved_type_name_p(string_to_symbol(s)),
        || (
            (s == "or") ||
            (
                (s == "?") ||
                (
                    (s == "tuple") ||
                    (
                        (s == "fn") ||
                        (
                            (s == "function") ||
                            (
                                (s == "record") ||
                                (
                                    (s == "!record") ||
                                    (
                                        (s == "values") ||
                                        ((s == "dyn") || ((s == "t") || ((s == "nil") || ((s == "_") || (s == "newtype")))))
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

/// True for a valid newtype name symbol.
// local
fn xal_t21a_valid_type_name_p(s: Val) -> bool {
    if symbolp(s) {
        if (!s.is_none()) {
            if (!(al_eq(s, true))) {
                {
                    let low = string_downcase(s.to_string());
                    (
                        (low.len() > 0) &&
                        (
                            (!(al_at(low, 0) == 58)) &&
                            (
                                (!(al_at(low, 0) == 33)) &&
                                ((!(al_at(low, 0) == 38)) && (!al_truthy(&(xal_t21a_reserved_type_p(low)))))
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
}

/// True for a packed vector base name.
// local
fn xal_t21a_packed_vec_p(s: String) -> bool {
    (
        (s == "i64-vec") ||
        ((s == "f64-vec") || ((s == "f32-vec") || ((s == "i32-vec") || (s == "u8-vec"))))
    )
}

/// True for a `!`-prefixed FBIP container base name.
// local
fn xal_t21a_bang_base_p(rest: String) -> bool {
    if (rest == "vec") {
        true
    } else {
        if (rest == "map") {
            true
        } else {
            if (rest == "strbuf") {
                true
            } else {
                (if (rest == "record") { true } else { xal_t21a_packed_vec_p(rest) })
            }
        }
    }
}

/// True for a valid newtype parameter: plain type variable `a` or effect variable `!e`.
// local
fn xal_t21a_valid_tparam_p(p: Val) -> bool {
    if symbolp(p) {
        if (!p.is_none()) {
            if (!(al_eq(p, true))) {
                {
                    let low = string_downcase(p.to_string());
                    if (low.len() == 0) {
                        None
                    } else if (al_at(low, 0) == 33) {
                        let rest = (&low[1..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                        (
                            (rest.len() > 0) &&
                            (
                                (!(rest == "pure")) &&
                                (
                                    (!(rest == "unique")) &&
                                    (
                                        (!al_truthy(&(xal_t21a_bang_base_p(rest)))) &&
                                        (!(al_truthy(&(member(
                                            rest,
                                            vec!["io", "fs", "fs-ro", "fs-rw", "net", "exec", "actors", "jit", "try", "dyn", "ffi"]
                                        )))))
                                    )
                                )
                            )
                        )
                    } else {
                        (
                            (!(al_at(low, 0) == 58)) &&
                            ((!(al_at(low, 0) == 38)) && (!al_truthy(&(xal_t21a_reserved_type_p(low)))))
                        )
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

/// Validates a non-empty list of newtype parameters with no duplicates.
// local
fn xal_t21a_chk_tparams(tps: Val, seen: Val) -> XalRespair {
    if tps.is_none() {
        cons(true, true)
    } else if (!pairp(tps)) {
        cons(None, "newtype: invalid type header")
    } else if (!al_truthy(&(xal_t21a_valid_tparam_p(head(tps))))) {
        cons(None, concat("newtype: invalid type parameter ", head(tps).to_string()))
    } else if seen.contains_key(string_downcase(head(tps).to_string())) {
        cons(None, concat("newtype: duplicate type parameter ", head(tps).to_string()))
    } else {
        xal_t21a_chk_tparams(tail(tps), map_put(seen, string_downcase(head(tps).to_string()), true))
    }
}

/// Validates a newtype header `Name` or `(Name tparam ...)`, returning `(cons t (cons name tparams))`.
// local
fn xal_t21a_chk_hdr(hdr: Val) -> XalRespair {
    if symbolp(hdr) {
        if al_truthy(&(xal_t21a_valid_type_name_p(hdr))) {
            cons(true, cons(hdr, None))
        } else {
            cons(None, concat("newtype: invalid type name ", hdr.to_string()))
        }
    } else if (pairp(hdr) && al_truthy(&(xal_proper_list_p(hdr)))) {
        if (!al_truthy(&(xal_t21a_valid_type_name_p(head(hdr))))) {
            cons(None, concat("newtype: invalid type name ", head(hdr).to_string()))
        } else if tail(hdr).is_none() {
            cons(
                None,
                concat("newtype: generic type header expects at least 1 type parameter ", hdr.to_string())
            )
        } else {
            xal_let_ok(
                (_ok(xal_t21a_chk_tparams(tail(hdr), HashMap::new())))(),
                cons(true, cons(head(hdr), tail(hdr)))
            )
        }
    } else {
        cons(None, concat("newtype: invalid type header ", hdr.to_string()))
    }
}

/// Validates the surface base type expression of a newtype declaration.
// local
fn xal_t21a_chk_base(base: Val) -> XalRespair {
    if (symbolp(base) && (!base.is_none()) && (!(al_eq(base, true)))) {
        let low = string_downcase(base.to_string());
        if ((al_at(low, 0) == 33) &&
            (!((low.len() > 1) &&
                al_truthy(&(xal_t21a_bang_base_p((&low[1..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))))) {
            cons(None, concat("newtype: invalid base type ", base.to_string()))
        } else {
            cons(true, base)
        }
    } else if (pairp(base) && al_truthy(&(xal_proper_list_p(base))) && (!head(base).is_none())) {
        cons(true, base)
    } else {
        cons(None, concat("newtype: invalid base type ", base.to_string()))
    }
}

/// Validates the field name of a newtype declaration (rejecting `p`, `_`, keywords, booleans).
// local
fn xal_t21a_chk_field(fld: Val) -> XalRespair {
    if (symbolp(fld) &&
        (!fld.is_none()) &&
        (!(al_eq(fld, true))) &&
        al_truthy(&({
            let low = string_downcase(fld.to_string());
            (
                (low.len() > 0) &&
                (
                    (!(low == "p")) &&
                    (
                        (!(low == "_")) &&
                        ((!(al_at(low, 0) == 58)) && ((!(al_at(low, 0) == 33)) && (!(al_at(low, 0) == 38))))
                    )
                )
            )
        }))) {
        cons(true, fld)
    } else {
        cons(None, concat("newtype: invalid field name ", fld.to_string()))
    }
}

/// Rejects any newtype header type parameter used as a vector length index in `base` (message 17).
// local
fn xal_t21a_chk_no_len_param(stk: Val, tp_set: Val) -> XalRespair {
    if stk.is_none() {
        cons(true, true)
    } else if pairp(head(stk)) {
        let e = head(stk);
        if (al_truthy(&(xal_proper_list_p(e))) && symbolp(head(e)) && (!head(e).is_none())) {
            let h = xal_unbang_type_str(head(e));
            let ln = xal_proper_list_len(e);
            if (((h == "vec") || (h == "vector")) &&
                (ln == 3) &&
                symbolp(nth(2, e)) &&
                tp_set.contains_key(string_downcase((nth(2, e)).to_string()))) {
                cons(
                    None,
                    concat("newtype: length parameter ", (nth(2, e)).to_string(), " is not supported in a newtype header")
                )
            } else if (al_truthy(&(xal_t21a_packed_vec_p(h))) &&
                (ln == 2) &&
                symbolp(nth(1, e)) &&
                tp_set.contains_key(string_downcase((nth(1, e)).to_string()))) {
                cons(
                    None,
                    concat("newtype: length parameter ", (nth(1, e)).to_string(), " is not supported in a newtype header")
                )
            } else {
                xal_t21a_chk_no_len_param(xal_append_fast(tail(e), tail(stk)), tp_set)
            }
        } else {
            xal_t21a_chk_no_len_param(cons(head(e), cons(tail(e), tail(stk))), tp_set)
        }
    } else {
        xal_t21a_chk_no_len_param(tail(stk), tp_set)
    }
}

/// Builds a lowercase string set from a list of parameter symbols.
// local
fn xal_t21a_sym_set(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xal_t21a_sym_set(tail(xs), map_put(acc, string_downcase(head(xs).to_string()), true))
    }
}

/// Strips a leading `!` uniqueness sigil from an affine newtype base type so Lean models its pure value.
// local
fn xal_t21a_strip_affine_base(base: Val) -> Val {
    if (symbolp(base) && (!base.is_none())) {
        let s = string_downcase(base.to_string());
        if ((s.len() > 1) &&
            (al_at(s, 0) == 33) &&
            al_truthy(&(xal_t21a_bang_base_p((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
            string_to_symbol((&base.to_string()[1..base.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            base
        }
    } else if (pairp(base) &&
        al_truthy(&(xal_proper_list_p(base))) &&
        symbolp(head(base)) &&
        (!head(base).is_none())) {
        let s = string_downcase(head(base).to_string());
        if ((s.len() > 1) &&
            (al_at(s, 0) == 33) &&
            al_truthy(&(xal_t21a_bang_base_p((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))) {
            cons(
                string_to_symbol((&head(base).to_string()[1..head(base).to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                tail(base)
            )
        } else {
            base
        }
    } else {
        base
    }
}

/// Parses either a raw `(newtype hdr base [field])` or carrier `(struct hdr (field (__xa_ntbase base)))`
/// into `(cons t (vec name tparams hdr base field))`, or `(cons nil err)`.
// local
fn xal_t21a_parse_decl(f: Val) -> XalRespair {
    let cf = xal_t21a_carrier_field(f);
    let is_car = (!cf.is_none());
    let ln = xal_proper_list_len(f);
    if ((!al_truthy(&(is_car))) && (!((ln == 3) || (ln == 4)))) {
        cons(None, "newtype: expected (newtype Name BaseType [field-name])")
    } else {
        let hdr = nth(1, f);
        let base = (if al_truthy(&(is_car)) { tail(cf) } else { nth(2, f) });
        let fld = (if al_truthy(&(is_car)) { head(cf) } else { (if (ln == 4) { nth(3, f) } else { sym("val") }) });
        xal_t21a_check_decl(hdr, base, fld)
    }
}

/// Validates parsed newtype components (header, base, field, no length params) and returns `(cons t decl-vec)`.
// local
fn xal_t21a_check_decl(hdr: Val, base: Val, fld: Val) -> XalRespair {
    xal_let_ok(
        hp(xal_t21a_chk_hdr(hdr))(
            _b(xal_t21a_chk_base(base)),
            _f(xal_t21a_chk_field(fld)),
            _l(xal_t21a_chk_no_len_param(vec![base], xal_t21a_sym_set(tail(hp), HashMap::new())))
        ),
        cons(true, vec![head(hp), tail(hp), hdr, xal_t21a_strip_affine_base(base), fld])
    )
}

/// Strips refinement wrapper `(Base binder pred ...)` to inspect the head type symbol.
// local
fn xal_t21a_unrefine(base: Val) -> Val {
    if al_truthy(&(xal_t12_refine_form_p(base, None))) {
        head(base)
    } else {
        base
    }
}

/// Walks local newtype chains to detect cyclic declarations.
// local
fn xal_t21a_check_cycle_one(nm: String, ntmap: HashMap<String, Val>, vis: Vec<String>) -> XalRespair {
    if al_truthy(&(member(nm, vis))) {
        cons(
            None,
            concat("newtype: cyclic newtype definition ", string_join(reverse(cons(nm, vis)), " -> "))
        )
    } else {
        let d = ntmap.get(nm);
        let base = xal_t21a_unrefine(al_at(d, 3));
        let bhead = (if (symbolp(base) && (!base.is_none())) { string_downcase(base.to_string()) } else { (if (pairp(base) && symbolp(head(base)) && (!head(base).is_none())) { string_downcase(head(base).to_string()) } else { "" }) });
        if ((bhead.len() > 0) && ntmap.contains_key(bhead)) {
            xal_t21a_check_cycle_one(bhead, ntmap, cons(nm, vis))
        } else {
            cons(true, base)
        }
    }
}

/// Checks every declared newtype in `names` for cycles.
// local
fn xal_t21a_check_cycles(names: Val, ntmap: Val) -> XalRespair {
    if names.is_none() {
        cons(true, true)
    } else {
        xal_let_ok(
            (_ok(xal_t21a_check_cycle_one(head(names), ntmap, None)))(),
            xal_t21a_check_cycles(tail(names), ntmap)
        )
    }
}

/// Strips `&` or `!` from a type naming a declared newtype in `ntmap` (parameter/return annotations).
// local
fn xal_t21a_erase_nt_type(ty: Val, ntmap: Val) -> Val {
    if (symbolp(ty) && (!ty.is_none())) {
        let s = string_downcase(ty.to_string());
        if ((s.len() > 1) &&
            ((al_at(s, 0) == 38) || (al_at(s, 0) == 33)) &&
            ntmap.contains_key((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
            string_to_symbol((&ty.to_string()[1..ty.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            ty
        }
    } else if (pairp(ty) && al_truthy(&(xal_proper_list_p(ty)))) {
        let hd = head(ty);
        if (symbolp(hd) && (!hd.is_none())) {
            let s = string_downcase(hd.to_string());
            if ((s.len() > 1) &&
                ((al_at(s, 0) == 38) || (al_at(s, 0) == 33)) &&
                ntmap.contains_key((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) {
                cons(
                    string_to_symbol((&hd.to_string()[1..hd.to_string().len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                    xal_t21a_erase_nt_types(tail(ty), ntmap, None)
                )
            } else {
                cons(hd, xal_t21a_erase_nt_types(tail(ty), ntmap, None))
            }
        } else {
            ty
        }
    } else {
        ty
    }
}

/// Maps `xal-t21a-erase-nt-type` over a list of type expressions.
// local
fn xal_t21a_erase_nt_types(xs: Val, ntmap: Val, acc: Val) -> Val {
    if (!pairp(xs)) {
        reverse(acc)
    } else {
        xal_t21a_erase_nt_types(tail(xs), ntmap, cons(xal_t21a_erase_nt_type(head(xs), ntmap), acc))
    }
}

/// Erases `&N`/`!N` in a `def`/`def-` parameter list.
// local
fn xal_t21a_erase_params(ps: Val, ntmap: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        xal_t18c_lean_rev_tail(acc, ps)
    } else {
        let p = head(ps);
        xal_t21a_erase_params(tail(ps), ntmap, cons(
            if (pairp(p) && pairp(tail(p))) {
                cons(head(p), cons(xal_t21a_erase_nt_type(head(tail(p)), ntmap), tail(tail(p))))
            } else {
                p
            },
            acc
        ))
    }
}

/// Erases `&N`/`!N` in a `def`/`def-` return type annotation.
// local
fn xal_t21a_erase_ret(rest: Val, ntmap: Val) -> Val {
    if (pairp(rest) &&
        symbolp(head(rest)) &&
        (string_downcase(head(rest).to_string()) == "->") &&
        pairp(tail(rest))) {
        cons(head(rest), cons(xal_t21a_erase_nt_type(head(tail(rest)), ntmap), tail(tail(rest))))
    } else {
        rest
    }
}

/// Applies `&N`/`!N` erasure to one sibling `def`/`def-` form when newtypes exist in scope.
// local
fn xal_t21a_erase_form(f: Val, ntmap: Val) -> Val {
    if (ntmap.len() == 0) {
        f
    } else if (!(pairp(f) &&
        al_truthy(&(xal_proper_list_p(f))) &&
        symbolp(head(f)) &&
        (!head(f).is_none()) &&
        pairp(tail(f)))) {
        f
    } else {
        let h = string_downcase(head(f).to_string());
        if (((h == "def") || (h == "def-") || (h == "defun") || (h == "defun-local")) &&
            pairp(tail(tail(f)))) {
            cons(
                head(f),
                cons(
                    head(tail(f)),
                    cons(xal_t21a_erase_params(nth(2, f), ntmap, None), xal_t21a_erase_ret(tail(tail(tail(f))), ntmap))
                )
            )
        } else {
            f
        }
    }
}

/// First pass over a scope collecting and validating every newtype / carrier declaration.
// local
fn xal_t21a_collect_scope(forms: Val, aliases: Val, ntmap: Val, order: Val) -> XalRespair {
    if (!pairp(forms)) {
        cons(true, vec![ntmap, reverse(order)])
    } else {
        let f = head(forms);
        if (al_truthy(&(xal_t21a_raw_head_p(f, aliases))) || al_truthy(&(xal_t21a_carrier_p(f)))) {
            xal_let_ok(
                d(xal_t21a_parse_decl(f))(),
                {
                    let nlow = string_downcase((al_at(d, 0)).to_string());
                    xal_t21a_collect_scope(tail(forms), aliases, map_put(ntmap, nlow, d), cons(nlow, order))
                }
            )
        } else {
            xal_t21a_collect_scope(tail(forms), aliases, ntmap, order)
        }
    }
}

/// Second pass over a scope rewriting each newtype into its canonical carrier `(struct hdr (fld (__xa_ntbase base)))`.
// local
fn xal_t21a_rewrite_scope(forms: Val, aliases: Val, ntmap: Val, acc: Val) -> XalRespair {
    if (!pairp(forms)) {
        cons(true, reverse(acc))
    } else {
        let f = head(forms);
        if (al_truthy(&(xal_t21a_raw_head_p(f, aliases))) || al_truthy(&(xal_t21a_carrier_p(f)))) {
            xal_let_ok(
                d(xal_t21a_parse_decl(f))(),
                {
                    let carrier = vec![
                        sym("struct"),
                        al_at(d, 2),
                        vec![al_at(d, 4), vec![string_to_symbol("__xa_ntbase"), al_at(d, 3)]]
                    ];
                    xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, cons(carrier, acc))
                }
            )
        } else if (pairp(f) &&
            al_truthy(&(xal_proper_list_p(f))) &&
            al_eq(head(f), sym("module")) &&
            pairp(tail(f))) {
            xal_let_ok(
                (mb2(xal_t21a_desugar_scope(tail(tail(f)), xal_t21a_macro_aliases(tail(tail(f)), aliases))))(),
                xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, cons(cons(sym("module"), cons(head(tail(f)), mb2)), acc))
            )
        } else if (pairp(f) &&
            al_truthy(&(xal_proper_list_p(f))) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "__xa_newtype_meta")) {
            xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, acc)
        } else {
            xal_t21a_rewrite_scope(tail(forms), aliases, ntmap, cons(xal_t21a_erase_form(f, ntmap), acc))
        }
    }
}

/// Normalizes all newtype declarations and carriers within one scope (top-level or module body).
// local
fn xal_t21a_desugar_scope(forms: Val, aliases: Val) -> XalRespair {
    xal_let_ok(
        (col(xal_t21a_collect_scope(forms, aliases, HashMap::new(), None)))(_cyc(xal_t21a_check_cycles(al_at(col, 1), al_at(col, 0)))),
        xal_t21a_rewrite_scope(forms, aliases, al_at(col, 0), None)
    )
}

/// Top-level Wave-T21 Pillar A normalization pass for alien-lean: fast-paths when no newtype or carrier is present.
pub fn xal_t21a_desugar(forms: Val) -> XalRespair {
    let aliases = xal_t21a_macro_aliases(forms, HashMap::new());
    if (!(al_truthy(&(xal_t21a_present_p(forms, aliases))))) {
        cons(true, forms)
    } else {
        xal_t21a_desugar_scope(forms, aliases)
    }
}

/// Extracts `(vec acc-sym binder preds)` from a refined newtype carrier `(struct Name (fld (__xa_ntbase (Base b p ...))))`.
// local
fn xal_t21a_collect_nt_refs_loop(forms: Val, amap: Val, tmap: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        let cf = xal_t21a_carrier_field(f);
        if cf.is_none() {
            xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, acc)
        } else {
            let hdr = xal_parse_type_header(head(tail(f)));
            if (hdr.is_none() || (!((al_at(hdr, 1)).is_none()))) {
                xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, acc)
            } else {
                let sn = al_at(hdr, 0);
                let fld = head(cf);
                let base = tail(cf);
                let r = xal_t12_rw_field_type(base, amap, tmap);
                if ((al_at(r, 0)).is_none() || (al_at(r, 2)).is_none()) {
                    xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, acc)
                } else {
                    let acc_sym = xal_struct_op_sym_get(sn, fld);
                    xal_t21a_collect_nt_refs_loop(tail(forms), amap, tmap, map_put(acc, sn, vec![acc_sym, al_at(r, 2), al_at(r, 3)]))
                }
            }
        }
    }
}

/// Attaches the map of refined newtype invariants under `'__xal_t21a_ntrefs` in `amap` for `xal-t12-pass-decls`.
pub fn xal_t21a_with_ntrefs(forms: Val, amap: Val, tmap: Val) -> Val {
    let ntrefs = xal_t21a_collect_nt_refs_loop(forms, amap, tmap, HashMap::new());
    if (ntrefs.len() == 0) {
        amap
    } else {
        map_put(amap, sym("__xal_t21a_ntrefs"), ntrefs)
    }
}

/// Rewrites a carrier field type `(__xa_ntbase Base)` via `xal-t12-rw-field-type`, preserving the `__xa_ntbase` wrapper.
pub fn xal_t21a_rw_ntbase(ty: Val, amap: Val, tmap: Val) -> Val {
    let r = xal_t12_rw_field_type(head(tail(ty)), amap, tmap);
    if (al_at(r, 0)).is_none() {
        r
    } else {
        vec![sym("ok"), vec![string_to_symbol("__xa_ntbase"), al_at(r, 1)], al_at(r, 2), al_at(r, 3)]
    }
}

/// Propagates a refined newtype's invariant onto a struct/ADT field typed `Port` or `(? Port)`.
/// Returns `(vec 'ok ty b preds)` when `ty` names a refined newtype in `amap`, or nil otherwise.
pub fn xal_t21a_field_ntref(ty: Val, amap: Val, b: Val) -> Val {
    let ntrefs = (if amap.is_none() { None } else { al_map_get_or(amap, sym("__xal_t21a_ntrefs"), None) });
    if ntrefs.is_none() {
        None
    } else if (symbolp(ty) && ntrefs.contains_key(ty)) {
        let ent = ntrefs.get(ty);
        vec![
            sym("ok"),
            ty,
            b,
            xal_t12_subst_list(al_at(ent, 2), al_at(ent, 1), vec![al_at(ent, 0), b], None)
        ]
    } else if (pairp(ty) &&
        al_truthy(&(xal_proper_list_p(ty))) &&
        (xal_proper_list_len(ty) == 2) &&
        symbolp(head(ty)) &&
        (string_downcase(head(ty).to_string()) == "?") &&
        symbolp(head(tail(ty))) &&
        ntrefs.contains_key(head(tail(ty)))) {
        let ent = ntrefs.get(head(tail(ty)));
        let ps = xal_t12_subst_list(al_at(ent, 2), al_at(ent, 1), vec![al_at(ent, 0), b], None);
        vec![sym("ok"), ty, b, vec![vec![sym("if"), vec![sym("null"), b], true, xal_t12_conj(ps)]]]
    } else {
        None
    }
}

/// Parses a 1-field newtype carrier `(struct sn (fld (__xa_ntbase base)))` into an 8-slot `srec` whose slot 7
/// marks it as a newtype holding `(cons base nil)` (resolved to `(cons erased-base guard-pred)` once `smap` is built).
pub fn xal_t21a_parse_nt_struct(sn: Val, raw: Val, tparams: Val, eparams: Val, all_params: Val) -> Val {
    if (pairp(raw) &&
        tail(raw).is_none() &&
        pairp(head(raw)) &&
        al_truthy(&(xal_proper_list_p(head(raw)))) &&
        (xal_proper_list_len(head(raw)) == 2) &&
        symbolp(head(head(raw))) &&
        (!head(head(raw)).is_none()) &&
        al_truthy(&(xal_t21a_ntbase_p(head(tail(head(raw))))))) {
        let fld = head(head(raw));
        let base = head(tail(head(tail(head(raw)))));
        vec![sn, vec![fld], vec![base], true, tparams, eparams, all_params, cons(base, None)]
    } else {
        None
    }
}

/// True when a parsed struct descriptor `srec` represents a Wave-T21 Pillar A newtype.
pub fn xal_t21a_nt_srec_p(srec: Val) -> bool {
    (vecp(srec) && ((srec.len() >= 8) && (!((al_at(srec, 7)).is_none()))))
}

/// Follows a chain of newtype `srec`s in `smap` to obtain the final erased base type.
// local
fn xal_t21a_erased_base(ty: Val, smap: Val, depth: i64) -> Val {
    if (depth <= 0) {
        ty
    } else if (symbolp(ty) &&
        (!smap.is_none()) &&
        smap.contains_key(ty) &&
        al_truthy(&(xal_t21a_nt_srec_p(smap.get(ty))))) {
        xal_t21a_erased_base(head(al_at(smap.get(ty), 7)), smap, al_wrap((depth - 1)))
    } else if (pairp(ty) &&
        al_truthy(&(xal_proper_list_p(ty))) &&
        symbolp(head(ty)) &&
        (!smap.is_none()) &&
        smap.contains_key(head(ty)) &&
        al_truthy(&(xal_t21a_nt_srec_p(smap.get(head(ty)))))) {
        let sr = smap.get(head(ty));
        let bt = head(al_at(sr, 7));
        let tps = al_at(sr, 4);
        if (symbolp(bt) && (!((member(bt, tps)).is_none()))) {
            sym("any")
        } else {
            xal_t21a_erased_base(bt, smap, al_wrap((depth - 1)))
        }
    } else {
        ty
    }
}

/// Resolves one newtype `srec`'s slot 7 to `(cons erased-base guard-pred-str)` using the full `smap`/`dmap`.
/// Uses `xal-aval-union-member-pred` so non-`any` bases (`bool`, `fn`, `struct`, `data`, unknown) never fall back to `true`.
// local
fn xal_t21a_resolve_srec(srec: Val, smap: Val, dmap: Val) -> Val {
    if (!al_truthy(&(xal_t21a_nt_srec_p(srec)))) {
        srec
    } else {
        let tparams = al_at(srec, 4);
        let raw_b = head(al_at(srec, 7));
        let eb = if (symbolp(raw_b) && (!((member(raw_b, tparams)).is_none()))) {
            sym("any")
        } else {
            xal_t21a_erased_base(raw_b, smap, 32)
        };
        let tenv_s = vec![smap, dmap, None, None, tparams];
        let gp_str = xal_aval_union_member_pred(eb, tenv_s);
        vec![
            al_at(srec, 0),
            al_at(srec, 1),
            al_at(srec, 2),
            al_at(srec, 3),
            al_at(srec, 4),
            al_at(srec, 5),
            al_at(srec, 6),
            cons(eb, gp_str)
        ]
    }
}

/// Updates every newtype `srec` in `smap` with its resolved `(erased-base . guard-pred)`.
// local
fn xal_t21a_resolve_smap_loop(ks: Val, smap0: Val, dmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xal_t21a_resolve_smap_loop(tail(ks), smap0, dmap, map_put(acc, k, xal_t21a_resolve_srec(smap0.get(k), smap0, dmap)))
    }
}

/// Updates every newtype `(cons 'struct srec)` entry in `tdecls` to match the resolved `smap`.
// local
fn xal_t21a_resolve_tdecls_loop(tdecls: Val, smap: Val, acc: Val) -> Val {
    if tdecls.is_none() {
        reverse(acc)
    } else {
        let td = head(tdecls);
        xal_t21a_resolve_tdecls_loop(tail(tdecls), smap, cons(
            if (al_eq(head(td), sym("struct")) && al_truthy(&(xal_t21a_nt_srec_p(tail(td))))) {
                cons(sym("struct"), smap.get(al_at(tail(td), 0)))
            } else {
                td
            },
            acc
        ))
    }
}

/// Resolves all newtype `srec`s in `(values tdecls tenv)` after `xal-collect-parsed-loop`.
pub fn xal_t21a_resolve_tenv(tdecls: Val, tenv0: Val) -> Val {
    let smap0 = al_at(tenv0, 0);
    let dmap = al_at(tenv0, 1);
    let smap1 = xal_t21a_resolve_smap_loop(map_keys(smap0), smap0, dmap, HashMap::new());
    let tdecls1 = xal_t21a_resolve_tdecls_loop(tdecls, smap1, None);
    let tenv1 = vec![smap1, dmap, al_at(tenv0, 2), al_at(tenv0, 3)];
    (tdecls1, tenv1)
}

/// Returns the erased-base `AVal -> Bool` guard predicate for a newtype `srec` (never `aIsRawStruct`/`aIsBoxedStruct`).
pub fn xal_t21a_nt_guard_pred(srec: Val) -> String {
    let info = al_at(srec, 7);
    if (pairp(info) && stringp(tail(info))) {
        tail(info)
    } else {
        "(aIsUnmodelledTag \"unknown\")"
    }
}

/// True when internal kind `k` denotes a declared Wave-T21A newtype `(list 'struct Name nil)` in `smap`.
pub fn xal_t21a_nt_kind_p(k: Val, smap: Val) -> bool {
    if pairp(k) {
        if al_eq(head(k), sym("struct")) {
            if pairp(tail(k)) {
                if (!smap.is_none()) {
                    if smap.contains_key(head(tail(k))) {
                        xal_t21a_nt_srec_p(smap.get(head(tail(k))))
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

/// Builds the type environment for translating a refined ADT variant field predicate over a newtype `base`.
pub fn xal_t21a_ref_tenv(base: Val, smap: Val, dmap: Val) -> Val {
    vec![
        smap,
        dmap,
        None,
        if al_truthy(&(xal_t21a_nt_kind_p(base, smap))) {
            xal_reg_struct_ops(smap.get(head(tail(base))), HashMap::new())
        } else {
            None
        }
    ]
}

/// Emits the erased untyped `AVal` helper definitions (`make_<n>`, `<n>_p`, `<n>_<field>`, `<n>_with_<field>`)
/// for a newtype `srec`, using guarded identities and the erased base's representation predicate (zero `AVal.rawStruct`).
pub fn xal_t21a_emit_nt_aval(srec: Val, smap: Val, dmap: Val) -> String {
    let sn = al_at(srec, 0);
    let fld = head(al_at(srec, 1));
    let tparams = al_at(srec, 4);
    let info = al_at(srec, 7);
    let eb = (if pairp(info) { head(info) } else { head(al_at(srec, 2)) });
    let tenv_s = vec![smap, dmap, None, None, tparams];
    let mk_lname = xal_lean_ident(xal_struct_op_sym_make(sn));
    let p_lname = xal_lean_ident(xal_struct_op_sym_pred(sn));
    let a_lname = xal_lean_ident(xal_struct_op_sym_get(sn, fld));
    let u_lname = xal_lean_ident(xal_struct_op_sym_set(sn, fld));
    let fvar = xal_lean_var(fld);
    let mk_body = xal_aval_wrap_val_guard(eb, fvar, fvar, tenv_s, None);
    let acc_body = xal_aval_wrap_val_guard(eb, "v", "v", tenv_s, None);
    let u_inner = xal_aval_wrap_val_guard(eb, "nv", "nv", tenv_s, None);
    let u_body = xal_aval_wrap_val_guard(eb, "v", u_inner, tenv_s, None);
    let v_param = (if (u_body == u_inner) { "(_v : AVal)" } else { "(v : AVal)" });
    let gpred = xal_aval_union_member_pred(eb, tenv_s);
    let mk_def = concat("@[simp] def ", mk_lname, " (", fvar, " : AVal) : AVal := ", mk_body, "\n");
    let p_def = if (gpred == "(fun _ => true)") {
        concat("@[simp] def ", p_lname, " (_v : AVal) : AVal := aTrue\n")
    } else {
        concat("@[simp] def ", p_lname, " (v : AVal) : AVal := if ", gpred, " v then aTrue else AVal.nil\n")
    };
    let a_def = concat("@[simp] def ", a_lname, " (v : AVal) : AVal := ", acc_body, "\n");
    let u_def = concat("@[simp] def ", u_lname, " ", v_param, " (nv : AVal) : AVal := ", u_body, "\n");
    concat(mk_def, p_def, a_def, u_def, "\n")
}

/// True when `k` is the kind of a non-generic newtype `(struct N nil)` declared in `smap`.
// local
fn xal_t21a_nt_mono_kind_p(k: Val, smap: Val) -> bool {
    if al_truthy(&(xal_t21a_nt_kind_p(k, smap))) {
        (pairp(tail(tail(k))) && (nth(2, k)).is_none())
    } else {
        None
    }
}

/// Peels a newtype chain (`A` over `UserId` over `i64`) down to its erased base: `(cons base-kind field-read-text)`,
/// reading one field per link (`((x).val).val`); nil for a non-newtype kind or a chain deeper than `depth`.
// local
fn xal_t21a_nt_peel(k: Val, s: Val, smap: Val, dmap: Val, depth: i64) -> Val {
    if (depth <= 0) {
        None
    } else if (!(al_truthy(&(xal_t21a_nt_mono_kind_p(k, smap))))) {
        None
    } else {
        let sr = smap.get(head(tail(k)));
        let fk = (if pairp(al_at(sr, 2)) { xal_type_kind(head(al_at(sr, 2)), smap, dmap) } else { None });
        let s1 = concat("(", s, ").", xal_lean_ident(head(al_at(sr, 1))));
        if fk.is_none() {
            None
        } else if al_truthy(&(xal_t21a_nt_mono_kind_p(fk, smap))) {
            xal_t21a_nt_peel(fk, s1, smap, dmap, al_wrap((depth - 1)))
        } else {
            cons(fk, s1)
        }
    }
}

/// Erased base kind of the non-generic newtype kind `k` (`'int` for `UserId` over `i64`, also through a chain), or nil.
pub fn xal_t21a_nt_base_kind(k: Val, smap: Val, dmap: Val) -> Val {
    let r = xal_t21a_nt_peel(k, "x", smap, dmap, 16);
    if r.is_none() {
        None
    } else {
        head(r)
    }
}

/// True when `op` compares two values of the one newtype kind `k` faithfully: comparing the peeled erased bases is
/// equality of the values, which `=` models for an `i64` base and `equal` for an `i64` or `str` base (a `bool` base
/// is excluded: an erased `bool` accepts any truthy value, which Lean `Bool` cannot represent).
pub fn xal_t21a_nt_cmp_kind_p(op: Val, k: Val, tenv: Val) -> bool {
    let bk = xal_t21a_nt_base_kind(k, xal_tenv_smap(tenv), xal_tenv_dmap(tenv));
    if bk.is_none() {
        None
    } else if al_eq(op, sym("=")) {
        al_eq(bk, sym("int"))
    } else if al_eq(op, sym("equal")) {
        (al_eq(bk, sym("int")) || al_eq(bk, sym("str")))
    } else {
        None
    }
}

/// True when the inner kind of a typed `(? N)` is an unrefined non-generic newtype over a symbol-named `i64`, `str`
/// or `sym` base, so `Option N` models it exactly (a refined base keeps failing closed).
pub fn xal_t21a_nt_opt_inner_p(ik: Val, smap: Val) -> bool {
    if al_truthy(&(xal_t21a_nt_kind_p(ik, smap))) {
        if pairp(tail(tail(ik))) {
            if (nth(2, ik)).is_none() {
                {
                    let info = al_at(smap.get(head(tail(ik))), 7);
                    if pairp(info) {
                        if symbolp(head(info)) {
                            if (!head(info).is_none()) {
                                {
                                    let sk = xal_scalar_kind(head(info));
                                    (al_eq(sk, sym("int")) || (al_eq(sk, sym("str")) || al_eq(sk, sym("sym"))))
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

/// Newtype name symbol whose `<n>-p` predicate is `hd`, or nil.
pub fn xal_t21a_pred_nt(hd: Val, smap: Val) -> Val {
    let s = (if (symbolp(hd) && (!hd.is_none())) { hd.to_string() } else { "" });
    let n = s.len();
    if ((n < 3) ||
        smap.is_none() ||
        (!((&s[al_wrap((n - 2))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "-p"))) {
        None
    } else {
        let nm = string_to_symbol((&s[0..al_wrap((n - 2))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if (smap.contains_key(nm) &&
            al_truthy(&(xal_t21a_nt_srec_p(smap.get(nm)))) &&
            (xal_struct_op_sym_pred(nm).to_string() == s)) {
            nm
        } else {
            None
        }
    }
}

/// Typed `(<n>-p e)` with `e` statically of newtype kind `N` (never `(? N)` or a union): the erased representation
/// test always holds for a guarded `N`, so the result is `true`, applied to the translated operand so Lean still
/// elaborates every obligation inside `e` (a callee's `requires`); any other operand fails closed (nil).
pub fn xal_t21a_typed_pred(nm: Val, args: Val, vt: Val, tsigs: Val, tenv: Val) -> Val {
    if (!(pairp(args) && tail(args).is_none())) {
        None
    } else {
        let r = xal_typed_expr(head(args), vt, tsigs, tenv, None, None);
        if ((!r.is_none()) &&
            al_truthy(&(xal_t21a_nt_kind_p(head(r), xal_tenv_smap(tenv)))) &&
            pairp(tail(tail(head(r)))) &&
            (nth(2, head(r))).is_none() &&
            (head(tail(head(r))).to_string() == nm.to_string())) {
            cons(sym("bool"), concat("((fun (_ : ", xal_kind_lean_type(head(r)), ") => true) ", tail(r), ")"))
        } else {
            None
        }
    }
}

/// Operand text of a comparison: a newtype-kind operand is read down to its erased base through every chain link
/// (`((a).val).val`), so Lean compares base values that `omega` and `simp` see directly; other kinds are unchanged.
pub fn xal_t21a_nt_cmp_term(k: Val, s: Val, tenv: Val) -> String {
    let r = xal_t21a_nt_peel(k, s, xal_tenv_smap(tenv), xal_tenv_dmap(tenv), 16);
    if r.is_none() {
        s
    } else {
        tail(r)
    }
}

