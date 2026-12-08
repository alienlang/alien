// [Alien pure view (rust) | 75 fns, 0 structs | 1 effectful]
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

/// Unforgeable marker function tagging the base type of a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
pub fn xae_t21a_ntbase_tag() -> Val {
    None
}

/// True when `x` is a carrier base wrapper `(<xae-t21a-ntbase-tag> Base)`.
pub fn xae_t21a_ntbase_p(x: Val) -> bool {
    (
        pairp(x) &&
        (al_eq(head(x), xae_t21a_ntbase_tag) && (pairp(tail(x)) && tail(tail(x)).is_none()))
    )
}

/// True when a struct field-spec list `r2` is a single newtype carrier field `((field (<tag> Base)))`.
pub fn xae_t21a_carrier_r2_p(r2: Val) -> bool {
    if pairp(r2) {
        if tail(r2).is_none() {
            {
                let f0 = head(r2);
                if pairp(f0) {
                    if symbolp(head(f0)) {
                        if (!head(f0).is_none()) {
                            if pairp(tail(f0)) {
                                (if tail(tail(f0)).is_none() { xae_t21a_ntbase_p(head(tail(f0))) } else { None })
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
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `args` of a `(struct ...)` form is a desugared newtype carrier `(Hdr (field (<tag> Base)))`.
pub fn xae_t21a_carrier_args_p(args: Val) -> bool {
    (if pairp(args) { xae_t21a_carrier_r2_p(tail(args)) } else { None })
}

/// True when top-level form `f` is a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
pub fn xae_t21a_carrier_p(f: Val) -> bool {
    if pairp(f) {
        if symbolp(head(f)) {
            if (!head(f).is_none()) {
                if (string_downcase(head(f).to_string()) == "struct") {
                    xae_t21a_carrier_args_p(tail(f))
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

/// Unwrap a carrier field list `((field (<tag> Base)))` to `((field Base))` for generic struct field readers.
pub fn xae_t21a_unwrap_carrier_r2(r2: Val) -> Val {
    let f0 = head(r2);
    vec![vec![head(f0), head(tail(head(tail(f0))))]]
}

/// Record newtype base metadata into `smap` during type prescanning when `f` is a desugared newtype carrier.
pub fn xae_t21a_prescan_carrier(f: Val, nm: String, tps: Val, smap: Val) -> Val {
    if (!al_truthy(&(xae_t21a_carrier_p(f)))) {
        smap
    } else {
        let f0 = nth(2, f);
        let field = head(f0);
        let base = head(tail(head(tail(f0))));
        let prev = al_map_get_or(smap, sym("__nt_names"), None);
        map_put(map_put(smap, string_to_symbol(concat("__nt_base:", nm)), vec![tps, base, field]), sym("__nt_names"), cons(nm, prev))
    }
}

/// Rejects non-symbols, booleans, keywords, `!`-prefixed names, reader forms, and internal prefixes.
// local
fn xae_t21a_valid_sym_p(s: Val) -> bool {
    if (symbolp(s).is_none() || s.is_none() || al_eq(s, true)) {
        None
    } else {
        let low = string_downcase(s.to_string());
        let n = low.len();
        if (n == 0) {
            None
        } else if ((low == "nil") || (low == "t")) {
            None
        } else if ((al_at(low, 0) == 58) || (al_at(low, 0) == 33)) {
            None
        } else if ((low == "&rest") ||
            (low == "quote") ||
            (low == "quasiquote") ||
            (low == "unquote") ||
            (low == "unquote-splicing")) {
            None
        } else if (al_truthy(&(xae_str_pfx_p(low, "__xa_"))) ||
            al_truthy(&(xae_str_pfx_p(low, "__xam_"))) ||
            al_truthy(&(xae_str_pfx_p(low, "xa-std-")))) {
            None
        } else {
            true
        }
    }
}

/// Restricts `xae-t21a-valid-sym-p` to unqualified local binder names (no `/`).
// local
fn xae_t21a_valid_binder_p(s: Val) -> bool {
    if al_truthy(&(xae_t21a_valid_sym_p(s))) {
        (string_find(s.to_string(), "/", 0) < 0)
    } else {
        None
    }
}

/// Legal user type or type-parameter identifier: excludes builtins, `_`, and declaration keywords.
// local
fn xae_t21a_valid_type_ident_p(s: Val) -> bool {
    if al_truthy(&(xae_t21a_valid_binder_p(s))) {
        {
            let low = string_downcase(s.to_string());
            (
                (string_find(low, "|", 0) >= 0) ||
                (string_find(
                    "|any|t|nil|_|?|or|tuple|future|i64|int|num|number|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|strbuf|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|defstruct|data|type|newtype|trait|impl|record|dyn|pack-dyn|module|import|export|",
                    concat("|", low, "|"),
                    0
                ) < 0)
            )
        }
    } else {
        None
    }
}

/// Legal `!e` effect parameter in a newtype header (excludes capabilities, `!pure`, `!unique`, and FBIP bases).
// local
fn xae_t21a_valid_eff_param_p(s: Val) -> bool {
    if symbolp(s) {
        if (!s.is_none()) {
            if (!(al_eq(s, true))) {
                {
                    let low = string_downcase(s.to_string());
                    let n = low.len();
                    if (n > 1) {
                        if (al_at(low, 0) == 33) {
                            if (string_find(low, "/", 0) < 0) {
                                {
                                    let tail_2 = (&low[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                    if (!(tail_2 == "pure")) {
                                        if (!(tail_2 == "unique")) {
                                            if (!al_truthy(&(xae_cap_name_valid_p(tail_2)))) {
                                                if (!al_truthy(&(xae_type_fbip_base_p(tail_2)))) {
                                                    if (!(tail_2 == "record")) {
                                                        (if (!(tail_2 == "strbuf")) { xae_t21a_valid_binder_p(string_to_symbol(tail_2)) } else { None })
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

/// Legal base-type symbol: plain or qualified non-reserved symbols, or `!`-prefixed valid symbols (rejecting `!nil`, `!123`).
// local
fn xae_t21a_valid_type_sym_p(s: Val) -> bool {
    if symbolp(s) {
        if (!s.is_none()) {
            if (!(al_eq(s, true))) {
                {
                    let low = string_downcase(s.to_string());
                    let n = low.len();
                    if (n > 0) {
                        if (!(low == "_")) {
                            if (!(al_at(low, 0) == 47)) {
                                if (!(al_at(low, al_wrap((n - 1))) == 47)) {
                                    if (al_at(low, 0) == 33) {
                                        if (n > 1) {
                                            {
                                                let base = (&low[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                                let p = try_parse_lisp(base);
                                                if (!(base == "_")) {
                                                    if (!(al_at(base, 0) == 47)) {
                                                        if al_eq(al_at(p, 0), sym("ok")) {
                                                            if (al_at(p, 1) == vec![string_to_symbol(base)]) {
                                                                xae_t21a_valid_sym_p(string_to_symbol(base))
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
                                        } else {
                                            None
                                        }
                                    } else {
                                        xae_t21a_valid_sym_p(s)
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

/// Validates newtype header parameters and rejects duplicates (case-insensitively, including the type name).
// local
fn xae_t21a_check_tparams(ps: Val, seen: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let tp = head(ps);
        let ok = al_or(xae_t21a_valid_type_ident_p(tp), || xae_t21a_valid_eff_param_p(tp));
        let low = if al_truthy(&(ok)) {
            string_downcase(tp.to_string())
        } else {
            xae_raise(concat("newtype: invalid type parameter ", xae_format_sexp(tp)))
        };
        if seen.contains_key(low) {
            xae_raise(concat("newtype: duplicate type parameter ", xae_format_sexp(tp)))
        } else {
            xae_t21a_check_tparams(tail(ps), map_put(seen, low, true), cons(low, acc))
        }
    }
}

/// Validates a newtype header (`Name` or `(Name tp1 ...)`), returning the list of lowercased parameter names.
// local
fn xae_t21a_check_hdr(hdr: Val) -> Val {
    if (symbolp(hdr) && (!hdr.is_none())) {
        if al_truthy(&(xae_t21a_valid_type_ident_p(hdr))) {
            None
        } else {
            xae_raise(concat("newtype: invalid type name ", xae_format_sexp(hdr)))
        }
    } else if (pairp(hdr) &&
        al_truthy(&(xae_proper_list_p(hdr))) &&
        al_truthy(&(xae_t21a_valid_type_ident_p(head(hdr))))) {
        if pairp(tail(hdr)) {
            xae_t21a_check_tparams(tail(hdr), map_put(HashMap::new(), string_downcase(head(hdr).to_string()), true), None)
        } else {
            xae_raise(concat("newtype: generic type header expects at least 1 type parameter ", xae_format_sexp(hdr)))
        }
    } else {
        xae_raise(concat("newtype: invalid type header ", xae_format_sexp(hdr)))
    }
}

/// Raises message 17 if any symbol inside a vector length expression names a header type parameter in `tpset`.
// local
fn xae_t21a_chk_len_expr(e: Val, tpset: Val) -> bool {
    if (symbolp(e) && (!e.is_none())) {
        let low = string_downcase(e.to_string());
        if tpset.contains_key(low) {
            xae_raise(concat("newtype: length parameter ", low, " is not supported in a newtype header"))
        } else {
            true
        }
    } else if pairp(e) {
        xae_t21a_chk_len_expr(head(e), tpset);
        xae_t21a_chk_len_expr(tail(e), tpset)
    } else {
        true
    }
}

/// Recursively scans a newtype base type for any header type parameter used as a vector length index (message 17).
// local
fn xae_t21a_chk_no_len_param(ty: Val, tpset: Val) -> bool {
    if (!(pairp(ty) && al_truthy(&(xae_proper_list_p(ty))) && symbolp(head(ty)) && (!head(ty).is_none()))) {
        true
    } else {
        let hs = xae_unbang_type_str(head(ty));
        let args = tail(ty);
        let n = xae_proper_list_len_loop(args, 0);
        if (((hs == "vec") || (hs == "vector")) && (n == 2)) {
            xae_t21a_chk_no_len_param(head(args), tpset);
            xae_t21a_chk_len_expr(head(tail(args)), tpset)
        } else if (al_truthy(&(xae_typed_vec_head_p(hs))) && (n == 1)) {
            xae_t21a_chk_len_expr(head(args), tpset)
        } else {
            xae_t21a_chk_no_len_list(args, tpset)
        }
    }
}

/// Helper walking child type expressions for `xae-t21a-chk-no-len-param`.
// local
fn xae_t21a_chk_no_len_list(xs: Val, tpset: Val) -> bool {
    if (!pairp(xs)) {
        true
    } else {
        xae_t21a_chk_no_len_param(head(xs), tpset);
        xae_t21a_chk_no_len_list(tail(xs), tpset)
    }
}

/// Validates a `(newtype Hdr Base [field])` form (messages 1-8 and 17) and emits `(struct Hdr (field (<tag> Base)))`.
// local
fn xae_t21a_desugar_one(f: Val) -> Val {
    if ((!al_truthy(&(xae_proper_list_p(f)))) || (!pairp(tail(f))) || (!pairp(tail(tail(f))))) {
        xae_raise("newtype: expected (newtype Name BaseType [field-name])")
    } else {
        let hdr = head(tail(f));
        let base = nth(2, f);
        let rest = tail(tail(tail(f)));
        let tps = xae_t21a_check_hdr(hdr);
        let _bt = if (al_truthy(&(xae_t21a_valid_type_sym_p(base))) ||
                (pairp(base) &&
                    al_truthy(&(xae_proper_list_p(base))) &&
                    al_truthy(&(xae_t21a_valid_type_sym_p(head(base)))) &&
                    pairp(tail(base)))) {
            true
        } else {
            xae_raise(concat("newtype: invalid base type ", xae_format_sexp(base)))
        };
        let field = (if rest.is_none() { sym("val") } else { (if (pairp(rest) && tail(rest).is_none()) { {
            let fn_ = head(rest);
            if (al_truthy(&(xae_t21a_valid_binder_p(fn_))) &&
                (!(fn_.to_string() == "_")) &&
                (!(string_downcase(fn_.to_string()) == "p"))) {
                fn_
            } else {
                xae_raise(concat("newtype: invalid field name ", xae_format_sexp(fn_)))
            }
        } } else { xae_raise("newtype: expected (newtype Name BaseType [field-name])") }) });
        let _nl = if tps.is_none() {
            true
        } else {
            xae_t21a_chk_no_len_param(base, xae_tparam_set(tps, HashMap::new()))
        };
        vec![sym("struct"), hdr, vec![field, vec![xae_t21a_ntbase_tag, base]]]
    }
}

/// True when `hd` names `newtype`, `macros/newtype`, or `<alias>/newtype` for an active `macros` alias in `maliases`.
// local
fn xae_t21a_newtype_head_p(hd: Val, maliases: Val) -> bool {
    if symbolp(hd) {
        if (!hd.is_none()) {
            {
                let s = string_downcase(hd.to_string());
                (
                    (s == "newtype") ||
                    (
                        (s.len() > 8) &&
                        (
                            ((&s[al_wrap((s.len() - 8))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "/newtype") &&
                            maliases.contains_key((&s[0..al_wrap((s.len() - 8))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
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
}

/// True when `forms` defines an explicit `(module macros ...)` declaration.
// local
fn xae_t21a_has_macros_mod_p(forms: Val) -> bool {
    if (!pairp(forms)) {
        None
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (!head(f).is_none()) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            symbolp(head(tail(f))) &&
            (!head(tail(f)).is_none()) &&
            (string_downcase(head(tail(f)).to_string()) == "macros")) {
            true
        } else {
            xae_t21a_has_macros_mod_p(tail(forms))
        }
    }
}

/// Extract the `:as` alias from an `(import macros ...)` form, returning `(is-macros-import . alias-or-nil)`.
// local
fn xae_t21a_parse_macros_import(f: Val) -> Val {
    if (pairp(f) &&
        symbolp(head(f)) &&
        (!head(f).is_none()) &&
        (string_downcase(head(f).to_string()) == "import") &&
        pairp(tail(f)) &&
        symbolp(head(tail(f))) &&
        (!head(tail(f)).is_none()) &&
        (string_downcase(head(tail(f)).to_string()) == "macros") &&
        al_truthy(&(xae_proper_list_p(f)))) {
        cons(true, xae_t21a_find_as_alias(tail(tail(f))))
    } else {
        cons(None, None)
    }
}

/// Scan import option list for `:as <sym>` and return the lowercased alias string or nil.
// local
fn xae_t21a_find_as_alias(opts: Val) -> Val {
    if (!pairp(opts)) {
        None
    } else if (symbolp(head(opts)) &&
        (!head(opts).is_none()) &&
        (string_downcase(head(opts).to_string()) == ":as") &&
        pairp(tail(opts)) &&
        symbolp(head(tail(opts))) &&
        (!head(tail(opts)).is_none())) {
        string_downcase(head(tail(opts)).to_string())
    } else {
        xae_t21a_find_as_alias(tail(opts))
    }
}

/// Walk `let`/`let*`/`par-let` binding initializers (skipping binding pair heads like `(newtype 5)`) for `xae-t21a-chk-nested`.
// local
fn xae_t21a_chk_nested_bnds(bnds: Val, maliases: Val) -> bool {
    if (!pairp(bnds)) {
        true
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b))) {
            xae_t21a_chk_nested_list(tail(b), maliases);
        } else {
            true;
        }
        xae_t21a_chk_nested_bnds(tail(bnds), maliases)
    }
}

/// Reject any nested `(newtype Name Base ...)` declaration (2+ args) in expression position (message 9),
/// while allowing binders, parameters, and 1-arg forms named `newtype`.
// local
fn xae_t21a_chk_nested(e: Val, maliases: Val) -> bool {
    if (!pairp(e)) {
        true
    } else {
        let hd = head(e);
        if (symbolp(hd) && (!hd.is_none())) {
            let hn = string_downcase(hd.to_string());
            if ((hn == "quote") ||
                (hn == "quasiquote") ||
                (hn == "__xa_vec_lit") ||
                (hn == "defmacro") ||
                (hn == "struct") ||
                (hn == "defstruct") ||
                (hn == "data") ||
                (hn == "type")) {
                true
            } else if (((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) &&
                pairp(tail(e)) &&
                pairp(tail(tail(e)))) {
                xae_t21a_chk_nested_list(tail(tail(tail(e))), maliases)
            } else if ((hn == "lambda") && pairp(tail(e))) {
                xae_t21a_chk_nested_list(tail(tail(e)), maliases)
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) && pairp(tail(e))) {
                xae_t21a_chk_nested_bnds(head(tail(e)), maliases);
                xae_t21a_chk_nested_list(tail(tail(e)), maliases)
            } else if (al_truthy(&(xae_t21a_newtype_head_p(hd, maliases))) && pairp(tail(e)) && pairp(tail(tail(e)))) {
                xae_raise("newtype: a newtype declaration is only allowed at top level or directly inside a module")
            } else {
                xae_t21a_chk_nested_list(tail(e), maliases)
            }
        } else {
            xae_t21a_chk_nested(hd, maliases);
            xae_t21a_chk_nested_list(tail(e), maliases)
        }
    }
}

/// Walk a list of sub-expressions for `xae-t21a-chk-nested`.
// local
fn xae_t21a_chk_nested_list(xs: Val, maliases: Val) -> bool {
    if (!pairp(xs)) {
        true
    } else {
        xae_t21a_chk_nested(head(xs), maliases);
        xae_t21a_chk_nested_list(tail(xs), maliases)
    }
}

/// Desugar one scope's forms (top level or module body), returning `(values out-forms found-newtype-p)`.
// local
fn xae_t21a_desugar_scope(forms: Val, maliases: Val, has_mm: bool, in_mod: bool, acc: Val, found: bool) -> Val {
    if (!pairp(forms)) {
        (reverse(acc), found)
    } else {
        let f = head(forms);
        if (!pairp(f)) {
            xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(f, acc), found)
        } else if al_truthy(&(xae_t21a_newtype_head_p(head(f), maliases))) {
            xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(xae_t21a_desugar_one(f), acc), true)
        } else if ((!al_truthy(&(in_mod))) &&
            symbolp(head(f)) &&
            (!head(f).is_none()) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            al_truthy(&(xae_proper_list_p(f)))) {
            let (mbody, mfound) = xae_t21a_desugar_scope(tail(tail(f)), map_put(HashMap::new(), "macros", true), has_mm, true, None, None);
            let mbody2 = if (al_truthy(&(mfound)) && (!al_truthy(&(has_mm)))) {
                xae_t21a_strip_macros_imports(mbody, None)
            } else {
                mbody
            };
            xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(cons(head(f), cons(head(tail(f)), mbody2)), acc), (if al_truthy(&(found)) { found } else { mfound }))
        } else {
            let mi = xae_t21a_parse_macros_import(f);
            if al_truthy(&(head(mi))) {
                let ma2 = (if tail(mi).is_none() { maliases } else { map_put(maliases, tail(mi), true) });
                xae_t21a_desugar_scope(tail(forms), ma2, has_mm, in_mod, cons(f, acc), found)
            } else {
                xae_t21a_chk_nested(f, maliases);
                xae_t21a_desugar_scope(tail(forms), maliases, has_mm, in_mod, cons(f, acc), found)
            }
        }
    }
}

/// Drop synthetic `(import macros ...)` directives when no `(module macros ...)` is defined and newtype was used.
// local
fn xae_t21a_strip_macros_imports(forms: Val, acc: Val) -> Val {
    if (!pairp(forms)) {
        reverse(acc)
    } else {
        let mi = xae_t21a_parse_macros_import(head(forms));
        xae_t21a_strip_macros_imports(tail(forms), (if al_truthy(&(head(mi))) { acc } else { cons(head(forms), acc) }))
    }
}

/// Entry point called by `xae-eval-program` to desugar compiler-native `newtype` declarations across top level and modules.
pub fn xae_t21a_desugar_forms(forms: Val) -> Val {
    let has_mm = xae_t21a_has_macros_mod_p(forms);
    let (out, found) = xae_t21a_desugar_scope(forms, map_put(HashMap::new(), "macros", true), has_mm, None, None, None);
    if (al_truthy(&(found)) && (!al_truthy(&(has_mm)))) {
        xae_t21a_strip_macros_imports(out, None)
    } else {
        out
    }
}

/// Extract the base target newtype name of `ty` (unwrapping refinements, `!`, and type aliases), or nil if non-newtype.
// local
fn xae_t21a_base_target(ty: Val, tpset: Val, smap: Val, depth: i64) -> Val {
    if (depth > 32) {
        None
    } else if (symbolp(ty) && (!ty.is_none())) {
        let s = xae_unbang_type_str(ty);
        if tpset.contains_key(s) {
            None
        } else if smap.contains_key(string_to_symbol(concat("__nt_base:", s))) {
            s
        } else if (!(xae_lookup_alias(s, smap)).is_none()) {
            let ar = xae_lookup_alias(s, smap);
            if (al_at(ar, 0)).is_none() {
                xae_t21a_base_target(al_at(ar, 1), HashMap::new(), smap, al_wrap((depth + 1)))
            } else {
                None
            }
        } else {
            None
        }
    } else if (pairp(ty) && symbolp(head(ty)) && (!head(ty).is_none())) {
        let hs = xae_unbang_type_str(head(ty));
        if smap.contains_key(string_to_symbol(concat("__nt_base:", hs))) {
            hs
        } else if al_truthy(&(xae_t12_refine_p(ty, smap, tpset))) {
            xae_t21a_base_target(head(ty), tpset, smap, al_wrap((depth + 1)))
        } else if (!(xae_lookup_alias(hs, smap)).is_none()) {
            let ar = xae_lookup_alias(hs, smap);
            xae_t21a_base_target(al_at(ar, 1), xae_tparam_set(al_at(ar, 0), HashMap::new()), smap, al_wrap((depth + 1)))
        } else {
            None
        }
    } else {
        None
    }
}

/// Slice an ordered cycle path starting at `target`, returning `("a" "b" ... "a")`.
// local
fn xae_t21a_cycle_slice(path: XaeStrList, target: String) -> XaeStrList {
    if (!pairp(path)) {
        vec![target]
    } else if (head(path) == target) {
        append(path, vec![target])
    } else {
        xae_t21a_cycle_slice(tail(path), target)
    }
}

/// True when `target` already appears in `path`.
// local
fn xae_t21a_in_path_p(path: XaeStrList, target: String) -> bool {
    if pairp(path) {
        (if (head(path) == target) { true } else { xae_t21a_in_path_p(tail(path), target) })
    } else {
        None
    }
}

/// Follow newtype base links from `nm`, raising message 16 on any cycle.
// local
fn xae_t21a_check_one_cycle(nm: String, path: XaeStrList, smap: Val) -> bool {
    let rec = smap.get(string_to_symbol(concat("__nt_base:", nm)));
    if rec.is_none() {
        true
    } else {
        let tpset = xae_tparam_set(al_at(rec, 0), HashMap::new());
        let nxt = xae_t21a_base_target(al_at(rec, 1), tpset, smap, 0);
        if nxt.is_none() {
            true
        } else if al_truthy(&(xae_t21a_in_path_p(path, nxt))) {
            xae_raise(concat("newtype: cyclic newtype definition ", string_join(xae_t21a_cycle_slice(path, nxt), " -> ")))
        } else {
            xae_t21a_check_one_cycle(nxt, append(path, vec![nxt]), smap)
        }
    }
}

/// True when a newtype's raw base (or chain target) is `!`-prefixed (affine newtype), following newtype chains with the
/// type aliases of each base expanded as the compiler expands them before it collects newtype bases.
// local
fn xae_t21a_base_affine_p(ty: Val, tpset: Val, smap: Val, depth: i64) -> bool {
    if (depth > 32) {
        None
    } else {
        let ex = xae_t21a_unwrap_nt(xae_t21a_ta_exp(ty, tpset, HashMap::new(), None, smap, 0), tpset, smap);
        let hd = (if (symbolp(ex) && (!ex.is_none())) { ex } else { (if (pairp(ex) && symbolp(head(ex)) && (!head(ex).is_none())) { head(ex) } else { None }) });
        let s = (if hd.is_none() { "" } else { string_downcase(hd.to_string()) });
        if hd.is_none() {
            None
        } else if al_truthy(&(xae_sym_bang_p(hd))) {
            true
        } else if (symbolp(ex) && tpset.contains_key(s)) {
            None
        } else if smap.contains_key(string_to_symbol(concat("__nt_base:", s))) {
            let rec = smap.get(string_to_symbol(concat("__nt_base:", s)));
            xae_t21a_base_affine_p(al_at(rec, 1), xae_tparam_set(al_at(rec, 0), HashMap::new()), smap, al_wrap((depth + 1)))
        } else {
            None
        }
    }
}

/// The nominal `N` for a `(struct N)` the alias expansion wrote for newtype `N`, unless the header parameters `tpset`
/// shadow `N`, as the compiler's `xa-ta-unwrap-nt` gives it back at every use site; any other type is unchanged.
// local
fn xae_t21a_unwrap_nt(ty: Val, tpset: Val, smap: Val) -> Val {
    if (pairp(ty) &&
        symbolp(head(ty)) &&
        (string_downcase(head(ty).to_string()) == "struct") &&
        pairp(tail(ty)) &&
        tail(tail(ty)).is_none() &&
        symbolp(head(tail(ty))) &&
        (!head(tail(ty)).is_none())) {
        let s = string_downcase(head(tail(ty)).to_string());
        if (smap.contains_key(string_to_symbol(concat("__nt_base:", s))) && (!tpset.contains_key(s))) {
            head(tail(ty))
        } else {
            ty
        }
    } else {
        ty
    }
}

/// Type `ty` with its aliases expanded like the compiler's `xa-ta-exp-eval`: an alias becomes its target with the
/// (already expanded) arguments substituted (`sub`), the header parameters `tpset` shadow aliases, and inside an alias
/// body (`inbody`) a bare name of a 0-arity struct, ADT or newtype becomes the capture-free `(struct Name)`, which
/// `xae-t21a-unwrap-nt` turns back into a newtype, so an alias that names a newtype stands for that newtype.
// local
fn xae_t21a_ta_exp(ty: Val, tpset: Val, sub: Val, inbody: bool, smap: Val, depth: i64) -> Val {
    if (depth > 32) {
        ty
    } else if (symbolp(ty) && (!ty.is_none())) {
        let s = string_downcase(ty.to_string());
        let ar = (if (sub.contains_key(s) || tpset.contains_key(s)) { None } else { xae_lookup_alias(s, smap) });
        if sub.contains_key(s) {
            sub.get(s)
        } else if tpset.contains_key(s) {
            ty
        } else if ((!ar.is_none()) && (al_at(ar, 0)).is_none()) {
            xae_t21a_ta_exp(al_at(ar, 1), HashMap::new(), HashMap::new(), true, smap, al_wrap((depth + 1)))
        } else if (al_truthy(&(inbody)) && ar.is_none() && (xae_lookup_tdecl_arity(s, smap) == 0)) {
            vec![sym("struct"), ty]
        } else {
            ty
        }
    } else if (pairp(ty) && al_truthy(&(xae_proper_list_p(ty))) && symbolp(head(ty)) && (!head(ty).is_none())) {
        let hs = string_downcase(head(ty).to_string());
        if ((hs == "struct") || (hs == "quote")) {
            ty
        } else {
            let ar = xae_lookup_alias(hs, smap);
            let args = xae_t21a_ta_exp_list(tail(ty), tpset, sub, inbody, smap, depth, None);
            if ((!ar.is_none()) &&
                (xae_proper_list_len_loop(al_at(ar, 0), 0) == xae_proper_list_len_loop(args, 0))) {
                xae_t21a_ta_exp(al_at(ar, 1), HashMap::new(), xae_t15r_zip_map(al_at(ar, 0), args, HashMap::new()), true, smap, al_wrap((depth + 1)))
            } else {
                cons(head(ty), args)
            }
        }
    } else {
        ty
    }
}

/// Each element of type list `ts` expanded by `xae-t21a-ta-exp`, in order.
// local
fn xae_t21a_ta_exp_list(ts: Val, tpset: Val, sub: Val, inbody: bool, smap: Val, depth: i64, acc: Val) -> Val {
    if (!pairp(ts)) {
        reverse(acc)
    } else {
        xae_t21a_ta_exp_list(tail(ts), tpset, sub, inbody, smap, depth, cons(xae_t21a_ta_exp(head(ts), tpset, sub, inbody, smap, al_wrap((depth + 1))), acc))
    }
}

/// Compute and memoize the erased runtime descriptor `__nt_erased:<nm>` for one newtype (after cycle checks).
// local
fn xae_t21a_erase_one(nm: String, smap: Val) -> Val {
    let ek = string_to_symbol(concat("__nt_erased:", nm));
    if smap.contains_key(ek) {
        smap
    } else {
        let rec = smap.get(string_to_symbol(concat("__nt_base:", nm)));
        if rec.is_none() {
            smap
        } else {
            let tpset = xae_tparam_set(al_at(rec, 0), HashMap::new());
            let base = al_at(rec, 1);
            let nxt = xae_t21a_base_target(base, tpset, smap, 0);
            let sm1 = (if nxt.is_none() { smap } else { xae_t21a_erase_one(nxt, smap) });
            let pt = xae_norm_type(base, tpset, sm1);
            let aff = xae_t21a_base_affine_p(base, tpset, sm1, 0);
            map_put(map_put(sm1, ek, pt), string_to_symbol(concat("__nt_affine:", nm)), aff)
        }
    }
}

/// Check all prescanned newtypes for cycles (message 16) and populate `__nt_erased:<n>` and `__nt_affine:<n>`.
pub fn xae_t21a_finalize_prescan(nt_names: Val, smap: Val) -> Val {
    if nt_names.is_none() {
        smap
    } else {
        let _chk = xae_t21a_check_cycles_all(nt_names, smap);
        xae_t21a_erase_all(nt_names, smap)
    }
}

/// Helper running cycle detection over all prescanned newtype names.
// local
fn xae_t21a_check_cycles_all(nms: Val, smap: Val) -> bool {
    if (!pairp(nms)) {
        true
    } else {
        xae_t21a_check_one_cycle(head(nms), vec![head(nms)], smap);
        xae_t21a_check_cycles_all(tail(nms), smap)
    }
}

/// Helper computing erased runtime descriptors for all prescanned newtype names.
// local
fn xae_t21a_erase_all(nms: Val, smap: Val) -> Val {
    if (!pairp(nms)) {
        smap
    } else {
        xae_t21a_erase_all(tail(nms), xae_t21a_erase_one(head(nms), smap))
    }
}

/// True when `x` is a `&`-prefixed borrow type symbol (`&Buf`, `&Ids`), excluding `&rest` and `&open`.
pub fn xae_t21a_sym_amp_p(x: Val) -> bool {
    if symbolp(x) {
        if (!x.is_none()) {
            {
                let s = string_downcase(x.to_string());
                ((s.len() > 1) && ((al_at(s, 0) == 38) && ((!(s == "&rest")) && (!(s == "&open")))))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `hd` is a `!`- or `&`-prefixed symbol whose tail names a declared newtype in `smap`.
pub fn xae_t21a_qual_nt_head_p(hd: Val, smap: Val) -> bool {
    if al_truthy(&(al_or(xae_sym_bang_p(hd), || xae_t21a_sym_amp_p(hd)))) {
        {
            let s = string_downcase(hd.to_string());
            (
                (s.len() > 1) &&
                smap.contains_key(string_to_symbol(concat("__nt_erased:", (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))
            )
        }
    } else {
        None
    }
}

/// Human-readable erased base name of declared newtype `nm` in `smap` for diagnostics 14 and 15.
pub fn xae_t21a_erased_name(nm: String, smap: Val) -> String {
    let pt = smap.get(string_to_symbol(concat("__nt_erased:", nm)));
    if (pt == 1) {
        "i64"
    } else if (pt == 0) {
        "any"
    } else if pairp(pt) {
        if al_truthy(&(xae_or_pt_p(pt))) {
            "or"
        } else if al_truthy(&(xae_opt_pt_p(pt))) {
            "?"
        } else {
            head(pt).to_string()
        }
    } else if stringp(pt) {
        if al_truthy(&(xae_str_pfx_p(pt, "opt:"))) {
            concat("(? ", (&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ")")
        } else if al_truthy(&(xae_str_pfx_p(pt, "tup:"))) {
            "tuple"
        } else if al_truthy(&(xae_str_pfx_p(pt, "sym:"))) {
            concat("'", (&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        } else {
            pt
        }
    } else {
        "any"
    }
}

/// Raise diagnostic 14 (`!N`) or 15 (`&N`) when newtype `tail` does not erase to an FBIP container base.
// local
fn xae_t21a_raise_bad_qual(is_amp: bool, tail_2: String, smap: Val) -> Val {
    let bn = xae_t21a_erased_name(tail_2, smap);
    if al_truthy(&(is_amp)) {
        xae_raise(concat("Type error: &", tail_2, " is not a borrow type: newtype ", tail_2, " erases to ", bn, ", which has no borrowed form"))
    } else {
        xae_raise(concat("Type error: !", tail_2, " is not a unique type: newtype ", tail_2, " erases to ", bn, ", which has no unique form"))
    }
}

/// Validate a bare `!N` or `&N` newtype annotation, enforcing FBIP base eligibility, top-level placement, and 0-arity.
pub fn xae_t21a_validate_qual_sym(is_amp: bool, tail_2: String, smap: Val, intarg: Val) -> bool {
    if ((!al_truthy(&(is_amp))) && al_truthy(&(intarg))) {
        xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
    } else if (al_truthy(&(is_amp)) && al_truthy(&(intarg))) {
        xae_raise(concat("Type error: unknown type &", tail_2))
    } else if (!(al_truthy(&(xae_t21a_qual_nt_ok_p(is_amp, tail_2, smap))))) {
        xae_t21a_raise_bad_qual(is_amp, tail_2, smap)
    } else {
        let ar = xae_lookup_tdecl_arity(tail_2, smap);
        if ((!ar.is_none()) && (ar == 0)) {
            true
        } else {
            xae_raise(concat("Type error: type ", tail_2, " expects ", ar.to_string(), (if (ar == 1) { " type argument, got 0" } else { " type arguments, got 0" })))
        }
    }
}

/// Validate a parameterized `(!N a ...)` or `(&N a ...)` newtype annotation, enforcing FBIP base, arity, and args.
pub fn xae_t21a_validate_qual_app(is_amp: bool, tail_2: String, args: Val, smap: Val, tpset: Val, effset: Val, intarg: Val) -> bool {
    if ((!al_truthy(&(is_amp))) && al_truthy(&(intarg))) {
        xae_raise("Type error: uniqueness annotation ! is only allowed at top level")
    } else if (al_truthy(&(is_amp)) && al_truthy(&(intarg))) {
        xae_raise(concat("Type error: unknown parameterized type &", tail_2))
    } else if (!(al_truthy(&(xae_t21a_qual_nt_ok_p(is_amp, tail_2, smap))))) {
        xae_t21a_raise_bad_qual(is_amp, tail_2, smap)
    } else {
        let ar = xae_lookup_tdecl_arity(tail_2, smap);
        let n = xae_proper_list_len_loop(args, 0);
        if (ar.is_none() || (!(n == ar))) {
            xae_raise(concat("Type error: type ", tail_2, " expects ", ar.to_string(), (if (ar == 1) { " type argument, got " } else { " type arguments, got " }), n.to_string()))
        } else {
            xae_validate_targ_list_pos(
                args,
                xae_lookup_tdecl_params(tail_2, smap),
                None,
                tail_2,
                smap,
                tpset,
                effset
            )
        }
    }
}

/// Rewrite a `!`- or `&`-prefixed type symbol inside a module, qualifying non-builtin user newtype names.
pub fn xae_t21a_mod_rw_qual_sym(texpr: Val, tpset: Val, env: Val) -> Val {
    let s = texpr.to_string();
    let low = string_downcase(s);
    let n = s.len();
    if ((n <= 1) || tpset.contains_key(low)) {
        texpr
    } else {
        let pfx = (&s[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let tail_2 = (&s[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let tlow = (&low[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (al_truthy(&(xae_type_fbip_base_p(tlow))) ||
            (tlow == "record") ||
            (tlow == "strbuf") ||
            (tlow == "rest") ||
            (tlow == "open") ||
            (tlow == "pure") ||
            al_truthy(&(xae_cap_name_valid_p(tlow)))) {
            texpr
        } else {
            let rw = xae_mod_rw_sym(string_to_symbol(tail_2), tpset, true, env);
            if (string_downcase(rw.to_string()) == tlow) {
                texpr
            } else {
                string_to_symbol(concat(pfx, rw.to_string()))
            }
        }
    }
}

/// Extract a let/let* typed binding variable while permitting `!N` / `(!N ...)` newtypes validated by `smap`.
pub fn xae_t21a_extract_bind_lhs(lhs: Val, smap: Val) -> Val {
    if symbolp(lhs) {
        lhs
    } else if (pairp(lhs) && symbolp(head(lhs)) && pairp(tail(lhs)) && tail(tail(lhs)).is_none()) {
        let ty = head(tail(lhs));
        if ((symbolp(ty) && al_truthy(&(xae_t21a_qual_nt_head_p(ty, smap)))) ||
            (pairp(ty) && symbolp(head(ty)) && al_truthy(&(xae_t21a_qual_nt_head_p(head(ty), smap))))) {
            head(lhs)
        } else {
            xae_extract_bind_lhs(lhs)
        }
    } else {
        None
    }
}

/// True when `s` (without leading `!`) names a declared newtype whose erased base is an FBIP container type.
pub fn xae_t21a_bang_nt_ok_p(s: String, smap: Val) -> bool {
    if (!(smap.contains_key(string_to_symbol(concat("__nt_erased:", s))))) {
        None
    } else {
        let pt = smap.get(string_to_symbol(concat("__nt_erased:", s)));
        if stringp(pt) {
            al_or(
                xae_type_fbip_base_p(pt),
                || if (pt == "strbuf") {
                    true
                } else {
                    al_or(
                        xae_str_pfx_p(pt, "rec:"),
                        || al_or(
                            xae_str_pfx_p(pt, "vecn:"),
                            || al_or(
                                xae_str_pfx_p(pt, "i64vn:"),
                                || al_or(
                                    xae_str_pfx_p(pt, "f64vn:"),
                                    || al_or(
                                        xae_str_pfx_p(pt, "f32vn:"),
                                        || al_or(xae_str_pfx_p(pt, "i32vn:"), || xae_str_pfx_p(pt, "u8vn:"))
                                    )
                                )
                            )
                        )
                    )
                }
            )
        } else {
            None
        }
    }
}

/// True when `!N` (an affine container base) or `&N` (any container base with a borrowed form, affine or plain)
/// is admissible for newtype `s`, matching the compiler's messages 14 and 15.
pub fn xae_t21a_qual_nt_ok_p(is_amp: bool, s: String, smap: Val) -> bool {
    if al_truthy(&(xae_t21a_bang_nt_ok_p(s, smap))) {
        if al_truthy(&(is_amp)) {
            is_amp
        } else {
            (!(al_map_get_or(smap, string_to_symbol(concat("__nt_affine:", s)), None)).is_none())
        }
    } else {
        None
    }
}

/// True when lowercase name `low` is a declared newtype in `smap`.
pub fn xae_t21a_is_newtype_p(low: String, smap: Val) -> bool {
    smap.contains_key(string_to_symbol(concat("__nt_erased:", low)))
}

/// Evaluates a type-pattern runtime test `(: p N)` for declared newtype `low` using its erased base representation
/// (strict `bool` matching `xae-t18-leaf-test`, `t` when base erases to `any`, else `xae-type-ok-p`).
pub fn xae_t21a_type_pat_test(low: String, val: Val, smap: Val) -> bool {
    let pt = smap.get(string_to_symbol(concat("__nt_erased:", low)));
    if ((pt == "bool") || (pt == "opt:bool")) {
        (al_eq(val, true) || val.is_none())
    } else {
        xae_type_ok_p(pt, val, smap)
    }
}

/// Internal evaluator form `(__xae_b_nt_ok_p base-pt expr)` implementing `<n>-p` as the base representation test.
// !caps: (!io !fs !net !exec !actors !jit !try)
pub fn xae_t21a_eval_nt_ok_p(args: Val, lenv: Val, genv: Val, d: i64) -> Val {
    let (v, ng1) = xae_eval_nt_d(head(tail(args)), lenv, genv, d);
    (xae_type_ok_p(head(args), v, xae_genv_structs(ng1)), ng1)
}

/// Evaluates a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`, binding erased guarded identity helpers.
pub fn xae_t21a_eval_newtype(args: Val, genv: Val) -> Val {
    let hinfo = xae_parse_type_hdr(head(args), "Struct error");
    let nstr = al_at(hinfo, 0);
    let _dchk = xae_chk_struct_redecl(nstr, xae_genv_structs(genv));
    let ntparams = al_at(hinfo, 1);
    let tparams = al_at(hinfo, 2);
    let tpset = xae_tparam_set(tparams, HashMap::new());
    let sname = string_to_symbol(nstr);
    let f0 = head(tail(args));
    let field_sym = head(f0);
    let fstr = string_downcase(field_sym.to_string());
    let base = head(tail(head(tail(f0))));
    let smap = xae_genv_structs(genv);
    let smap0 = xae_smap_add_all_tparams(
        map_put(map_put(map_put(smap, string_to_symbol(concat("__typ_decl:", nstr)), ntparams), string_to_symbol(concat("__typ_params:", nstr)), tparams), string_to_symbol(concat("__stype:", nstr)), true),
        tparams
    );
    let raw_fields = vec![vec![field_sym, base]];
    let _vbase = xae_strip_param_types(raw_fields, "newtype", smap0, tpset);
    let base_pt = if smap0.contains_key(string_to_symbol(concat("__nt_erased:", nstr))) {
        smap0.get(string_to_symbol(concat("__nt_erased:", nstr)))
    } else {
        xae_norm_type(base, tpset, smap0)
    };
    let is_aff = al_map_get_or(smap0, string_to_symbol(concat("__nt_affine:", nstr)), xae_t21a_base_affine_p(base, tpset, smap0, 0));
    let freqs = xae_t12_field_reqs(raw_fields, vec![field_sym], smap0, tpset);
    let fupds = xae_t12_field_upd_reqs(raw_fields, smap0, tpset);
    let fens = xae_t12_preds_for(base, smap0, tpset, sym("result"));
    let tsc = xae_t12_tscope(tpset);
    let mp = xae_split_mod_prefix(nstr);
    let mksym = string_to_symbol(concat(head(mp), "make-", tail(mp)));
    let accsym = string_to_symbol(concat(nstr, "-", fstr));
    let updsym = string_to_symbol(concat(nstr, "-with-", fstr));
    let predsym = string_to_symbol(concat(nstr, "-p"));
    let _rm = xae_chk_reserved_name(mksym);
    let _ra = xae_chk_reserved_name(accsym);
    let _ru = xae_chk_reserved_name(updsym);
    let _rp = xae_chk_reserved_name(predsym);
    let g1 = xae_genv_with_structs(genv, smap0);
    let g2 = xae_env_define_global(
        mksym,
        xae_make_clo_t(
            vec![field_sym],
            vec![field_sym],
            tsc,
            g1,
            mksym.to_string(),
            freqs,
            None,
            None,
            xae_opt_pts(vec![base_pt]),
            None
        ),
        g1
    );
    let g3 = xae_env_define_global(
        accsym,
        xae_make_clo_t(
            vec![sym("__xa_sv")],
            vec![sym("__xa_sv")],
            tsc,
            g2,
            accsym.to_string(),
            None,
            fens,
            None,
            xae_opt_pts(vec![base_pt]),
            None
        ),
        g2
    );
    let g4 = xae_env_define_global(
        updsym,
        xae_make_clo_t(
            vec![sym("__xa_sv"), sym("__xa_snv")],
            vec![sym("__xa_snv")],
            tsc,
            g3,
            updsym.to_string(),
            (if pairp(fupds) { head(fupds) } else { None }),
            None,
            None,
            xae_opt_pts(vec![base_pt, base_pt]),
            None
        ),
        g3
    );
    let g5 = if al_truthy(&(is_aff)) {
        g4
    } else {
        xae_env_define_global(
            predsym,
            xae_make_clo(
                vec![sym("v")],
                vec![vec![sym("__xae_b_nt_ok_p"), base_pt, sym("v")]],
                None,
                g4,
                predsym.to_string()
            ),
            g4
        )
    };
    (sname, g5)
}

/// Generated helper names of newtype `nm` in the finalized prescan `smap`: `make-<n>`, `<n>-p` (not for an affine
/// newtype), `<n>-<field>` and `<n>-with-<field>`, exactly the globals `xae-t21a-eval-newtype` binds.
// local
fn xae_t21a_helper_names(nm: String, smap: Val) -> Val {
    let rec = smap.get(string_to_symbol(concat("__nt_base:", nm)));
    if rec.is_none() {
        None
    } else {
        let fstr = string_downcase((al_at(rec, 2)).to_string());
        let mp = xae_split_mod_prefix(nm);
        let tl = vec![concat(nm, "-", fstr), concat(nm, "-with-", fstr)];
        cons(
            concat(head(mp), "make-", tail(mp)),
            if al_truthy(&(smap.get(string_to_symbol(concat("__nt_affine:", nm))))) {
                tl
            } else {
                cons(concat(nm, "-p"), tl)
            }
        )
    }
}

/// Raises the helper collision diagnostic the compiler raises for generated name `h` of newtype `nm`.
// local
fn xae_t21a_helper_clash(h: String, nm: String) -> Val {
    xae_raise(concat("newtype: helper ", h, " of newtype ", nm, " collides with another definition of ", h, " in this unit"))
}

/// Adds helper names `hs` of newtype `nm` to map `hm` (`helper -> newtype`); a name another newtype or an earlier helper
/// of `nm` itself generates raises (`(newtype Make i64 make)` names its constructor and accessor `make-make`).
// local
fn xae_t21a_helper_put(hs: Val, nm: String, hm: Val) -> Val {
    if (!pairp(hs)) {
        hm
    } else if hm.contains_key(head(hs)) {
        xae_t21a_helper_clash(head(hs), nm)
    } else {
        xae_t21a_helper_put(tail(hs), nm, map_put(hm, head(hs), nm))
    }
}

/// Helper map of the newtype names `nms` in declaration order; a repeated name (`seen`) is skipped, so a redeclared
/// newtype is the duplicate type evaluation reports.
// local
fn xae_t21a_helper_map(nms: Val, smap: Val, hm: Val, seen: Val) -> Val {
    if (!pairp(nms)) {
        hm
    } else if seen.contains_key(head(nms)) {
        xae_t21a_helper_map(tail(nms), smap, hm, seen)
    } else {
        xae_t21a_helper_map(tail(nms), smap, xae_t21a_helper_put(xae_t21a_helper_names(head(nms), smap), head(nms), hm), map_put(seen, head(nms), true))
    }
}

/// Lowercase name of a field or variant spec (a symbol, or the head of a list spec), or "" when it has none.
// local
fn xae_t21a_spec_name(spec: Val) -> String {
    let x = (if pairp(spec) { head(spec) } else { spec });
    if (symbolp(x) && (!x.is_none())) {
        string_downcase(x.to_string())
    } else {
        ""
    }
}

/// Accessor `<s>-<f>` and updater `<s>-with-<f>` names of struct fields `fields`, newest first onto `acc`.
// local
fn xae_t21a_field_names(s: String, fields: Val, acc: Val) -> Val {
    if (!pairp(fields)) {
        acc
    } else {
        let fnm = xae_t21a_spec_name(head(fields));
        xae_t21a_field_names(s, tail(fields), (if (fnm == "") { acc } else { cons(concat(s, "-with-", fnm), cons(concat(s, "-", fnm), acc)) }))
    }
}

/// Constructor `<v>`, predicate `<v>-p` and accessor `<v>-<field>` names of ADT variants `vars`, newest first onto `acc`.
// local
fn xae_t21a_variant_names(vars: Val, acc: Val) -> Val {
    if (!pairp(vars)) {
        acc
    } else {
        let v = head(vars);
        let vn = xae_t21a_spec_name(v);
        xae_t21a_variant_names(tail(vars), if (vn == "") {
            acc
        } else {
            xae_t21a_vfield_names(vn, (if pairp(v) { tail(v) } else { None }), cons(concat(vn, "-p"), cons(vn, acc)))
        })
    }
}

/// Accessor names `<v>-<field>` of one variant's fields, newest first onto `acc`.
// local
fn xae_t21a_vfield_names(v: String, fields: Val, acc: Val) -> Val {
    if (!pairp(fields)) {
        acc
    } else {
        let fnm = xae_t21a_spec_name(head(fields));
        xae_t21a_vfield_names(v, tail(fields), (if (fnm == "") { acc } else { cons(concat(v, "-", fnm), acc) }))
    }
}

/// Helper names a struct or data declaration `f` (head `hn`) binds, in the compiler's emission order (struct: `make-<s>`,
/// `<s>-p`, then each field's accessor and updater; data: `<t>-p`, then each variant's constructor, predicate and
/// accessors), its fields read as `xae-eval-defstruct` reads them (`xae-defstruct-raw-fields` under the header's type
/// parameters); nil for a malformed header or a type named like a newtype, whose redeclaration evaluation reports.
// local
fn xae_t21a_decl_names(hn: String, f: Val, smap: Val) -> Val {
    let hdr = head(tail(f));
    let h = xae_def_hdr_name(hdr);
    let nm = (if h.is_none() { "" } else { string_downcase(h.to_string()) });
    if ((nm == "") || (!(smap.get(string_to_symbol(concat("__nt_base:", nm)))).is_none())) {
        None
    } else if (hn == "data") {
        reverse(xae_t21a_variant_names(tail(tail(f)), vec![concat(nm, "-p")]))
    } else {
        let mp = xae_split_mod_prefix(nm);
        let tps = (if pairp(hdr) { xae_collect_sym_strs(tail(hdr), None) } else { None });
        reverse(xae_t21a_field_names(nm, xae_defstruct_raw_fields(tail(tail(f)), xae_tparam_set(tps, HashMap::new()), smap), vec![concat(nm, "-p"), concat(head(mp), "make-", tail(mp))]))
    }
}

/// Global names top-level form `f` (head `hn`) binds other than newtype helpers: a `def` family name, or the helpers
/// of a struct or ADT declaration.
// local
fn xae_t21a_form_names(hn: String, f: Val, smap: Val) -> Val {
    if ((hn == "def") || (hn == "def-") || (hn == "defun") || (hn == "defun-local")) {
        let nm = xae_def_hdr_name(head(tail(f)));
        if nm.is_none() {
            None
        } else {
            vec![string_downcase(nm.to_string())]
        }
    } else if al_truthy(&(xae_t21a_carrier_p(f))) {
        None
    } else if ((hn == "struct") || (hn == "defstruct") || (hn == "data")) {
        xae_t21a_decl_names(hn, f, smap)
    } else {
        None
    }
}

/// Raises when one of `names` is a generated helper of map `hm`.
// local
fn xae_t21a_chk_names(names: Val, hm: Val) -> bool {
    if (!pairp(names)) {
        true
    } else if hm.contains_key(head(names)) {
        xae_t21a_helper_clash(head(names), hm.get(head(names)))
    } else {
        xae_t21a_chk_names(tail(names), hm)
    }
}

/// Checks every top-level form of `forms` (module wrappers removed, `progn` bodies spliced) against helper map `hm`.
// local
fn xae_t21a_chk_defs(forms: Val, hm: Val, smap: Val) -> bool {
    if (!pairp(forms)) {
        true
    } else {
        let f = head(forms);
        let hn = if (pairp(f) && symbolp(head(f)) && (!head(f).is_none()) && pairp(tail(f))) {
            string_downcase(head(f).to_string())
        } else {
            ""
        };
        if ((hn == "__xa_mod_top") && pairp(tail(tail(f)))) {
            xae_t21a_chk_defs(cons(nth(2, f), tail(forms)), hm, smap)
        } else if ((hn == "progn") && al_truthy(&(xae_proper_list_p(f)))) {
            xae_t21a_chk_defs(append(tail(f), tail(forms)), hm, smap)
        } else {
            let _c = xae_t21a_chk_names(xae_t21a_form_names(hn, f, smap), hm);
            xae_t21a_chk_defs(tail(forms), hm, smap)
        }
    }
}

/// Rejects a program in which a generated newtype helper shares its name with another top-level definition (a `def`,
/// a struct or ADT helper, or another newtype's helper), like the compiler: compiled code erases every call of such a
/// name to the helper while its checker would type the call with the other definition. Every extern-c binding is then
/// checked against all defined functions (`xae-t21a-chk-externs`). `smap` is the finalized prescan.
pub fn xae_t21a_chk_helper_redefs(forms: Val, smap: Val) -> bool {
    let nms = al_map_get_or(smap, sym("__nt_names"), None);
    let hm = if nms.is_none() {
        HashMap::new()
    } else {
        xae_t21a_helper_map(reverse(nms), smap, HashMap::new(), HashMap::new())
    };
    let _h = (if nms.is_none() { true } else { xae_t21a_chk_defs(forms, hm, smap) });
    xae_t21a_chk_externs(forms, hm, smap)
}

/// Raises the compiler's `--out-obj` diagnostic for the first extern-c binding (source order) whose name a top-level
/// definition also takes, as FFI validation finds it among the defined functions: a `def`, a struct, ADT or newtype
/// helper (`hm`), or a public function of the embedded stdlib.
// local
fn xae_t21a_chk_externs(forms: Val, hm: Val, smap: Val) -> bool {
    let ext = al_at(xae_t21a_top_names(forms, smap, vec![None, hm], None), 0);
    if ext.is_none() {
        true
    } else {
        xae_t21a_chk_extern_hits(reverse(ext), al_at(xae_t21a_top_names(forms, smap, vec![None, hm], true), 1))
    }
}

/// Folds top-level `forms` (module wrappers removed, `progn` bodies spliced) into `#(externs defined)`: the extern-c
/// binding names, newest first, and (only when `defs-p`) the set of every other defined function name.
// local
fn xae_t21a_top_names(forms: Val, smap: Val, acc: Val, defs_p: bool) -> Val {
    if (!pairp(forms)) {
        acc
    } else {
        let f = head(forms);
        let hn = if (pairp(f) && symbolp(head(f)) && (!head(f).is_none()) && pairp(tail(f))) {
            string_downcase(head(f).to_string())
        } else {
            ""
        };
        if ((hn == "__xa_mod_top") && pairp(tail(tail(f)))) {
            xae_t21a_top_names(cons(nth(2, f), tail(forms)), smap, acc, defs_p)
        } else if ((hn == "progn") && al_truthy(&(xae_proper_list_p(f)))) {
            xae_t21a_top_names(append(tail(f), tail(forms)), smap, acc, defs_p)
        } else if ((hn == "extern-c") && symbolp(head(tail(f))) && (!head(tail(f)).is_none())) {
            xae_t21a_top_names(tail(forms), smap, vec![cons(head(tail(f)), al_at(acc, 0)), al_at(acc, 1)], defs_p)
        } else if (!al_truthy(&(defs_p))) {
            xae_t21a_top_names(tail(forms), smap, acc, defs_p)
        } else {
            xae_t21a_top_names(tail(forms), smap, vec![al_at(acc, 0), xae_t21a_put_names(xae_t21a_form_names(hn, f, smap), al_at(acc, 1))], defs_p)
        }
    }
}

/// Adds each name of `names` to set `m`.
// local
fn xae_t21a_put_names(names: Val, m: Val) -> Val {
    if (!pairp(names)) {
        m
    } else {
        xae_t21a_put_names(tail(names), map_put(m, head(names), true))
    }
}

/// Raises for the first extern-c binding of `exts` named like a member of `defs` or a public stdlib function.
// local
fn xae_t21a_chk_extern_hits(exts: Val, defs: Val) -> bool {
    if (!pairp(exts)) {
        true
    } else if al_truthy(&({
        let low = string_downcase(head(exts).to_string());
        (if defs.contains_key(low) { true } else { xae_t21a_std_fn_p(low) })
    })) {
        xae_raise(concat("FFI error: extern-c binding ", head(exts).to_string(), " collides with a defined function"))
    } else {
        xae_t21a_chk_extern_hits(tail(exts), defs)
    }
}

/// True for a public function the compiler's embedded stdlib defines in every unit (the `src/xa_stdlib_embed.aln`
/// defuns without an `xa-` prefix), which FFI validation counts among the defined functions.
// local
fn xae_t21a_std_fn_p(low: String) -> bool {
    xae_t21a_str_in_p(low, vec![
        "pvec-empty",
        "pvecp",
        "pvec-len",
        "pvec-ref",
        "pvec-set",
        "pvec-push",
        "map-get-or",
        "get-or",
        "vec-get-or",
        "pvec-get-or",
        "list-head-or",
        "try-parse-lisp"
    ])
}

/// Raises the compiler's `--out-obj` diagnostic when extern-c binding `aname` takes the name of a generated newtype
/// helper of the program (FFI validation finds every helper among the defined functions); returns t otherwise.
pub fn xae_t21a_chk_extern_name(aname: Val, smap: Val) -> bool {
    if al_truthy(&(xae_t21a_helper_of_p(string_downcase(aname.to_string()), al_map_get_or(smap, sym("__nt_names"), None), smap))) {
        xae_raise(concat("FFI error: extern-c binding ", aname.to_string(), " collides with a defined function"))
    } else {
        true
    }
}

/// True when lowercase name `h` is a generated helper of one of the newtype names `nms`.
// local
fn xae_t21a_helper_of_p(h: String, nms: Val, smap: Val) -> bool {
    if pairp(nms) {
        al_or(
            xae_t21a_str_in_p(h, xae_t21a_helper_names(head(nms), smap)),
            || xae_t21a_helper_of_p(h, tail(nms), smap)
        )
    } else {
        None
    }
}

/// True when string `s` is an element of list `xs`.
// local
fn xae_t21a_str_in_p(s: String, xs: Val) -> bool {
    if pairp(xs) {
        (if (head(xs) == s) { true } else { xae_t21a_str_in_p(s, tail(xs)) })
    } else {
        None
    }
}

