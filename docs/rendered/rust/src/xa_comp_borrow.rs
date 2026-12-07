// [Alien pure view (rust) | 81 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True for the exact borrow head names (lowercased). Matching is by whole name, never by prefix, so `&rest`,
/// `&open` and other `&` markers are never mistaken for a borrow type.
pub fn xa_bor_head_p(s: Val) -> Val {
    xa_str_in(
        s,
        "&vec",
        "&map",
        "&record",
        "&strbuf",
        "&i64-vec",
        "&f64-vec",
        "&f32-vec",
        "&i32-vec",
        "&u8-vec"
    )
}

/// True when a raw type expression is a borrow type: a bare borrow symbol (`&strbuf`) or an application headed by
/// one (`(&vec i64)`).
pub fn xa_bor_type_p(typ: Val) -> Val {
    if al_truthy(&(xa_nt_ntb_p(typ))) {
        true
    } else if (symbolp(typ) && (!typ.is_none())) {
        xa_bor_head_p(string_downcase(typ.to_string()))
    } else if (pairp(typ) && symbolp(head(typ)) && (!head(typ).is_none())) {
        xa_bor_head_p(string_downcase(head(typ).to_string()))
    } else {
        None
    }
}

/// Name of a borrow head with its leading `&` removed (`&vec` -> `vec`).
pub fn xa_bor_tail(s: Val) -> Val {
    let n = s.to_string();
    (&n[1..n.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// The base type a borrow type erases to: `(&vec T)` -> `(vec T)`, `&strbuf` -> `strbuf`, `(&record ...)` ->
/// `(record ...)`. Any other type is returned unchanged.
pub fn xa_bor_erase(typ: Val) -> Val {
    if al_truthy(&(xa_nt_ntb_p(typ))) {
        nth(1, typ)
    } else if xa_bor_type_p(typ).is_none() {
        typ
    } else if pairp(typ) {
        cons(string_to_symbol(xa_bor_tail(head(typ))), tail(typ))
    } else {
        string_to_symbol(xa_bor_tail(typ))
    }
}

/// The `!` spelling of a borrow type, whose shape rules `xa-type-unique-base` already enforces.
pub fn xa_bor_to_bang(typ: Val) -> Val {
    if pairp(typ) {
        cons(string_to_symbol(concat("!", xa_bor_tail(head(typ)))), tail(typ))
    } else {
        string_to_symbol(concat("!", xa_bor_tail(typ)))
    }
}

/// True when the `!` spelling of a borrow type is a well-formed unique type (the same arities `!` accepts), so
/// `xa-type-unique-base` on it cannot fail.
pub fn xa_bor_valid_bang_p(bang: Val) -> Val {
    if pairp(bang) {
        if al_truthy(&(xa_proper_list_p(bang))) {
            {
                let s = string_downcase(head(bang).to_string());
                let base = (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let argc = xa_list_len(tail(bang));
                if (base == "record") {
                    true
                } else if (base == "vec") {
                    ((argc == 1) || ((argc == 2) && (!xa_vecn_parse(bang).is_none())))
                } else if (base == "map") {
                    (argc == 2)
                } else if al_truthy(&(xa_vecn_packed_kind_p(base))) {
                    ((argc == 1) && (!xa_vecn_parse(bang).is_none()))
                } else {
                    None
                }
            }
        } else {
            None
        }
    } else {
        let s = string_downcase(bang.to_string());
        xa_type_fbip_base_p((&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Container base code of a borrow type (`"vec"`, `"map"`, `"strbuf"`, a packed kind), raising
/// `Type error: invalid borrow type <t>` for a malformed one.
pub fn xa_bor_base(typ: Val) -> Val {
    let bang = (if al_truthy(&(xa_nt_ntb_p(typ))) { xa_bor_to_bang(nth(2, typ)) } else { xa_bor_to_bang(typ) });
    if al_truthy(&(xa_bor_valid_bang_p(bang))) {
        xa_type_unique_base(bang)
    } else {
        panic!("{}", concat("Type error: invalid borrow type ", typ.to_string()));
    }
}

/// Message for a borrow type outside the top level of a `def` parameter.
pub fn xa_bor_pos_msg() -> Val {
    "Type error: borrow annotation & is only allowed at the top level of a def parameter"
}

/// Rejects a borrow type in a non-parameter position (a return, binder, field or `&rest` type): returns `t`
/// when `typ` is not a borrow type.
pub fn xa_bor_chk_not_here(typ: Val) -> Val {
    if al_truthy(&(xa_bor_type_p(typ))) {
        panic!("{}", xa_bor_pos_msg());
    } else {
        true
    }
}

/// Rejects a borrow type on a lambda or `bind` parameter.
pub fn xa_bor_chk_lambda_param(typ: Val) -> Val {
    if al_truthy(&(xa_bor_type_p(typ))) {
        panic!("{}", "Type error: borrow annotation & is not supported in lambda/bind");
    } else {
        true
    }
}

/// True for a borrow slot: `(bor . base)` in a uniqueness table or `(bor base fname)` in a checker environment.
pub fn xa_bor_slot_p(x: Val) -> Val {
    (pairp(x) && al_eq(head(x), sym("bor")))
}

/// Uniqueness-table slot for a borrow parameter of container base `base`.
pub fn xa_bor_mk_slot(base: Val) -> Val {
    cons(sym("bor"), base)
}

/// Uniqueness-table slot of one parameter's raw type: a base string for `!`, `(bor . base)` for `&`, else nil.
pub fn xa_bor_param_slot(rawt: Val) -> Val {
    if al_truthy(&(xa_type_is_unique_p(rawt))) {
        xa_type_unique_base(rawt)
    } else if al_truthy(&(xa_bor_type_p(rawt))) {
        xa_bor_mk_slot(xa_bor_base(rawt))
    } else {
        None
    }
}

/// True when a uniqueness list holds at least one borrow slot.
pub fn xa_bor_any_p(pu: Val) -> Val {
    if pu.is_none() {
        None
    } else if al_truthy(&(xa_bor_slot_p(head(pu)))) {
        true
    } else {
        xa_bor_any_p(tail(pu))
    }
}

/// 60-bit borrow mask of a uniqueness list: bit `i` set for a borrow slot at parameter index `i < 60`. A borrow at
/// index 60 or above is checked inside its unit but never published (a cross-unit caller then consumes, which is
/// sound).
pub fn xa_bor_mask(pu: Val, idx: Val, acc: Val) -> Val {
    if (pu.is_none() || (idx >= 60)) {
        acc
    } else if al_truthy(&(xa_bor_slot_p(head(pu)))) {
        xa_bor_mask(tail(pu), (idx + 1), (acc | al_wrap((1 << (idx & 63)))))
    } else {
        xa_bor_mask(tail(pu), (idx + 1), acc)
    }
}

/// Decodes a cross-unit borrow mask into a uniqueness list of arity `ar`, keeping every slot `pu0` already gives
/// and turning a set bit over a nil slot into `(bor . "!any")`.
pub fn xa_bor_mask_merge(bmask: Val, pu0: Val, idx: Val, ar: Val, acc: Val) -> Val {
    if (idx >= ar) {
        reverse(acc)
    } else {
        let s0 = (if pairp(pu0) { head(pu0) } else { None });
        let bit = ((idx < 60) && (!((bmask & al_wrap((1 << (idx & 63)))) == 0)));
        let s1 = (if (al_truthy(&(bit)) && s0.is_none()) { xa_bor_mk_slot("!any") } else { s0 });
        xa_bor_mask_merge(bmask, (if pairp(pu0) { tail(pu0) } else { None }), (idx + 1), ar, cons(s1, acc))
    }
}

/// Checker-environment form of a function's uniqueness list: every borrow slot `(bor . base)` becomes
/// `(bor base fname)` so later diagnostics can name the borrowing function.
pub fn xa_bor_env_pu(pu: Val, fname: Val, acc: Val) -> Val {
    if pu.is_none() {
        reverse(acc)
    } else {
        let s = head(pu);
        xa_bor_env_pu(tail(pu), fname, cons((if al_truthy(&(xa_bor_slot_p(s))) { vec![sym("bor"), tail(s), fname] } else { s }), acc))
    }
}

/// True for a `ubor` checker value (a borrowed container read outside a borrow position).
pub fn xa_bor_val_p(v: Val) -> Val {
    (pairp(v) && al_eq(head(v), sym("ubor")))
}

/// Raises the borrow-escape diagnostic for value `v` with `verb` (`be returned`, `be stored in vec` ...).
pub fn xa_bor_err(v: Val, verb: Val) -> Val {
    panic!("{}", concat("Borrow error: borrowed parameter ", concat(nth(3, v), concat(" of ", concat(nth(4, v), concat(" cannot ", verb))))));
}

/// Raises the borrow-escape diagnostic for a borrowed environment entry slot `(bor base fname)` read as `nm`.
pub fn xa_bor_err_slot(nm: Val, slot: Val, verb: Val) -> Val {
    xa_bor_err(vec![sym("ubor"), nth(1, slot), 0, nm, nth(2, slot)], verb)
}

/// Reads a borrowed variable: a read inside a closure body is a capture (checked first, so even a borrow position
/// inside a `lambda` is rejected); a borrow position yields `'shared`; anything else yields a `ubor` value.
pub fn xa_bor_read(nm: Val, slot: Val, vuid: Val, borrow_p: Val, env: Val) -> Val {
    if (vuid < xa_uq_env_lamfloor(env)) {
        xa_bor_err_slot(nm, slot, "be captured by a closure")
    } else if al_truthy(&(borrow_p)) {
        sym("shared")
    } else {
        vec![sym("ubor"), nth(1, slot), vuid, nm, nth(2, slot)]
    }
}

/// Environment slot 0 of a borrowed alias bound from `ubor` value `v`: the alias obeys the same rules.
pub fn xa_bor_alias_slot(v: Val) -> Val {
    vec![sym("bor"), nth(1, v), nth(4, v)]
}

/// Binds every name of `pnames` as a borrowed alias with slot `slot` (an `mv-let` destructuring a borrowed value).
pub fn xa_bor_bind_alias_list(pnames: Val, vars: Val, ld: Val, ad: Val, uid: Val, slot: Val) -> Val {
    if pnames.is_none() {
        cons(vars, uid)
    } else {
        xa_bor_bind_alias_list(tail(pnames), xa_avl_put(head(pnames).to_string(), vec![slot, ld, ad, uid], vars), ld, ad, (uid + 1), slot)
    }
}

/// Builtins that store an argument inside the container they build or update.
pub fn xa_bor_store_ctor_p(fname: Val) -> Val {
    if stringp(fname) {
        xa_str_in(
            fname,
            "cons",
            "list",
            "list*",
            "vec",
            "map",
            "make-map",
            "pvec",
            "pvec-conj",
            "pvec-set",
            "append",
            "put",
            "map-put",
            "vec-set",
            "vec-set!",
            "vec-push",
            "vec-make",
            "__xa_par_vec",
            "make-vec",
            "hash-set",
            "send",
            "spawn",
            "atom",
            "reset!",
            "box",
            "set-box!"
        )
    } else {
        None
    }
}

/// Decides a `ubor` value reaching a call argument of `fname` at 1-based index `i` with uniqueness slot `pt`:
/// a borrow slot re-lends (accepted, `t`); a result-position form (`return-val`, `values`, `catch-return`)
/// returns it; a constructor stores it; any other slot passes it to a non-borrowing parameter.
pub fn xa_bor_call_arg(v: Val, pt: Val, i: Val, fname: Val) -> Val {
    if al_truthy(&(xa_bor_slot_p(pt))) {
        true
    } else if al_truthy(&(xa_str_in((if stringp(fname) { fname } else { "" }), "return-val", "values", "catch-return"))) {
        xa_bor_err(v, "be returned")
    } else if (pt.is_none() && al_truthy(&(xa_bor_store_ctor_p(fname)))) {
        xa_bor_err(v, concat("be stored in ", fname))
    } else {
        xa_bor_err(v, concat("be passed to non-borrowing parameter ", concat(i.to_string(), concat(" of ", (if stringp(fname) { fname } else { "funcall" })))))
    }
}

/// Collects `(vuid . name)` for every bare-symbol `!T` variable an argument list lends to a borrow slot of `pu`,
/// so the call's `chk-borrows` frame rejects a sibling argument that consumes or updates it.
pub fn xa_bor_collect_lent(args: Val, pu: Val, env: Val, acc: Val) -> Val {
    if (args.is_none() || pu.is_none()) {
        acc
    } else {
        let a0 = head(args);
        if (al_truthy(&(xa_bor_slot_p(head(pu)))) && symbolp(a0) && (!a0.is_none())) {
            let hit = xa_avl_get(a0.to_string(), xa_uq_env_vars(env));
            if ((!hit.is_none()) && stringp(nth(0, tail(hit)))) {
                xa_bor_collect_lent(tail(args), tail(pu), env, cons(cons(nth(3, tail(hit)), a0.to_string()), acc))
            } else {
                xa_bor_collect_lent(tail(args), tail(pu), env, acc)
            }
        } else {
            xa_bor_collect_lent(tail(args), tail(pu), env, acc)
        }
    }
}

/// Binder name of the `let` / `let*` frame directly under a `uniq-cast` frame, for the unique-binder diagnostic.
pub fn xa_bor_cast_binder(rem: Val) -> Val {
    if rem.is_none() {
        "?"
    } else {
        let fr = head(rem);
        if (al_eq(head(fr), sym("let-bnd")) || al_eq(head(fr), sym("letstar-bnd"))) {
            (xa_mac_bnd_var(nth(1, fr))).to_string()
        } else if al_eq(head(fr), sym("par-branch")) {
            concat("par-let branch ", (nth(1, fr)).to_string())
        } else {
            "?"
        }
    }
}

/// Uniqueness-table update for the cross-unit borrow masks ` ?xb <name>` the linker seeded into `globs`: a callee
/// without a local entry in `utbl0` (no XIF1 stub) gets `(bor . "!any")` slots, merged with any ` ?xu` slots
/// `utbl` already holds for it, so a caller lends rather than consumes.
pub fn xa_bor_build_ext(ks: Val, globs: Val, funs: Val, utbl0: Val, utbl: Val) -> Val {
    if ks.is_none() {
        utbl
    } else {
        let k = head(ks);
        if (stringp(k) && (k.len() >= 6) && al_truthy(&(string_eq_at(k, 0, " ?xb ")))) {
            let nm = (&k[5..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let vhit = xa_sb_get(k, globs);
            let bmask = (if vhit.is_none() { 0 } else { tail(vhit) });
            let fhit = xa_sb_get(nm, funs);
            if (numberp(bmask) &&
                (bmask > 0) &&
                (!fhit.is_none()) &&
                (xa_sb_has_p(nm, utbl0)).is_none() &&
                (nth(1, tail(fhit)) > 0)) {
                let old = xa_sb_get_val(nm, utbl);
                let pu0 = (if pairp(old) { head(old) } else { None });
                let pu = xa_bor_mask_merge(bmask, pu0, 0, nth(1, tail(fhit)), None);
                let ut1 = xa_sb_put(
                    " ?has_uniq",
                    true,
                    xa_sb_put(nm, cons(pu, (if pairp(old) { tail(old) } else { None })), utbl)
                );
                xa_bor_build_ext(tail(ks), globs, funs, utbl0, ut1)
            } else {
                xa_bor_build_ext(tail(ks), globs, funs, utbl0, utbl)
            }
        } else {
            xa_bor_build_ext(tail(ks), globs, funs, utbl0, utbl)
        }
    }
}

/// Value of a `drop-shared` frame tagged `tag`: a `ubor` value assigned by `__xa_setq` escapes (`be stored by
/// assignment`), one that is the value arm of `and` / `or` stays borrowed for the enclosing join, and every other
/// dropped value is `'shared`.
pub fn xa_bor_drop(val: Val, tag: Val) -> Val {
    if xa_bor_val_p(val).is_none() {
        sym("shared")
    } else if al_eq(tag, sym("setq")) {
        xa_bor_err(val, "be stored by assignment")
    } else if al_eq(tag, sym("andor")) {
        val
    } else {
        sym("shared")
    }
}

/// Value a body-less `cond` clause contributes: its test value when that is borrowed (the clause returns it), else
/// `'shared`.
pub fn xa_bor_tv(val: Val) -> Val {
    if al_truthy(&(xa_bor_val_p(val))) {
        val
    } else {
        sym("shared")
    }
}

/// Explicit-stack scan: true when any symbol inside a type tree is a borrow head, for positions such as trait method
/// signatures where a borrow may appear at no depth.
pub fn xa_bor_tree_has_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        if (symbolp(x) && (!x.is_none())) {
            if al_truthy(&(xa_bor_head_p(string_downcase(x.to_string())))) {
                true
            } else {
                xa_bor_tree_has_loop(tail(stk))
            }
        } else if pairp(x) {
            xa_bor_tree_has_loop(cons(head(x), cons(tail(x), tail(stk))))
        } else {
            xa_bor_tree_has_loop(tail(stk))
        }
    }
}

/// Rejects a borrow type anywhere in a trait method's parameter or return types.
pub fn xa_bor_chk_trait_sig(ps: Val, ret: Val, mdisp: Val, tdisp: Val) -> Val {
    if al_truthy(&(xa_bor_tree_has_loop(vec![ps, ret]))) {
        panic!("{}", concat("Trait error: borrow annotation & is not supported in the signature of method ", concat(mdisp, concat(" of trait ", tdisp))));
    } else {
        true
    }
}

/// Rejects a user type name beginning with `&` (borrow heads are reserved spellings).
pub fn xa_bor_chk_type_name(nm: Val) -> Val {
    if (stringp(nm) && (nm.len() > 0) && (al_at(nm, 0) == 38)) {
        panic!("{}", "Struct error: type names may not begin with &");
    } else {
        true
    }
}

/// The `!T` part of a uniqueness list: borrow slots become nil, and a list with no `!T` slot left becomes nil, for
/// consumers (contract pre-state copies) that only track owned parameters.
pub fn xa_bor_uniq_only(pu: Val) -> Val {
    if xa_uq_any_nonnull_p(pu).is_none() {
        None
    } else {
        xa_bor_uniq_only_loop(pu, None)
    }
}

/// Worker of `xa-bor-uniq-only`.
pub fn xa_bor_uniq_only_loop(pu: Val, acc: Val) -> Val {
    if pu.is_none() {
        reverse(acc)
    } else {
        xa_bor_uniq_only_loop(tail(pu), cons((if stringp(head(pu)) { head(pu) } else { None }), acc))
    }
}

/// `(name . bmask)` pairs of every public function `names` whose uniqueness slots carry a borrow (`UNIQ_BORROW`).
pub fn xa_bor_collect_bexp(names: Val, utbl: Val, acc: Val) -> Val {
    if (names.is_none() || utbl.is_none()) {
        acc
    } else {
        let fname = head(names);
        let uhit = {
            let h1 = xa_sb_get(fname, utbl);
            if h1.is_none() {
                xa_sb_get(string_downcase(fname), utbl)
            } else {
                h1
            }
        };
        let bm = (if (uhit.is_none() || tail(uhit).is_none()) { 0 } else { xa_bor_mask(head(tail(uhit)), 0, 0) });
        xa_bor_collect_bexp(tail(names), utbl, (if (bm > 0) { cons(cons(string_downcase(fname), bm), acc) } else { acc }))
    }
}

/// `(name . bmask)` pairs of the ` ?xb <name>` extern borrow masks this unit's callers were checked against
/// (`UNIQ_BORROW_CHECKED`).
pub fn xa_bor_collect_bchk(ks: Val, globs: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if (stringp(k) && (k.len() >= 6) && al_truthy(&(string_eq_at(k, 0, " ?xb ")))) {
            let vhit = xa_sb_get(k, globs);
            let bm = (if vhit.is_none() { 0 } else { tail(vhit) });
            xa_bor_collect_bchk(tail(ks), globs, if (numberp(bm) && (bm > 0)) {
                cons(
                    cons((&k[5..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bm),
                    acc
                )
            } else {
                acc
            })
        } else {
            xa_bor_collect_bchk(tail(ks), globs, acc)
        }
    }
}

/// Checked borrow pairs of a module (empty without globals).
pub fn xa_bor_mod_bchk(mod_: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        None
    } else {
        xa_bor_collect_bchk(map_keys(globs), globs, None)
    }
}

/// Prepends one `<tag> <name> <mask>` XAO1 line per pair (sorted by name) onto `acc`.
pub fn xa_bor_emit_lines(tag: Val, pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let p = head(pairs);
        xa_bor_emit_lines(tag, tail(pairs), cons(xa_cat5(tag, xa_xao_esc(head(p)), " ", tail(p).to_string(), "\n"), acc))
    }
}

/// XAO1 borrow lines of a unit: `UNIQ_BORROW` for public borrowing functions, `UNIQ_BORROW_CHECKED` for checked
/// externs, each only for a non-zero mask (a borrow-free unit's XAO1 text is unchanged).
pub fn xa_bor_fmt_xao(pubs: Val, mod_: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_bor_emit_lines("UNIQ_BORROW ", xa_xao_sort_pairs(xa_bor_collect_bexp(pubs, xa_cmod_utbl(mod_), None), None), __th_1);
    xa_bor_emit_lines("UNIQ_BORROW_CHECKED ", xa_xao_sort_pairs(xa_bor_mod_bchk(mod_), None), __th_2)
}

/// Records an imported sibling's published borrow mask under ` ?xb <name>` (from its XIF1 stub), so this unit's
/// `UNIQ_BORROW_CHECKED` names every borrow its callers relied on. A `&` at index 60 or above has no bit: the stub's
/// slot is dropped to an ordinary parameter by `xa-bor-cap60`.
pub fn xa_bor_record_xb(name: Val, pu: Val, mod_: Val) -> Val {
    let bm = xa_bor_mask(pu, 0, 0);
    if (bm > 0) {
        xa_cmod_upd(
            mod_,
            _globs,
            xa_sb_put(concat(" ?xb ", string_downcase(name)), bm, xa_cmod_xcmglobs(mod_))
        )
    } else {
        mod_
    }
}

/// A cross-unit uniqueness list with every borrow slot at index 60 or above turned into an ordinary parameter: such a
/// borrow is never published, so a caller in another unit must consume rather than lend (sound, only less precise).
pub fn xa_bor_cap60(pu: Val, idx: Val, acc: Val) -> Val {
    if pu.is_none() {
        reverse(acc)
    } else {
        xa_bor_cap60(tail(pu), (idx + 1), cons((if ((idx >= 60) && al_truthy(&(xa_bor_slot_p(head(pu))))) { None } else { head(pu) }), acc))
    }
}

/// Alias-expanded twin of `xa-bor-chk-trait-sig` over a parsed trait method record `(mlow mdisp params ret ...)`
/// (`params` as `(name . type)` pairs): Pass A runs before alias expansion, so a `(type BV (&vec i64))` alias in a
/// method signature is expanded through the trait context's alias table before the borrow ban is applied.
pub fn xa_bor_chk_trait_rec(rec: Val, tdisp: Val, ctx: Val) -> Val {
    xa_bor_chk_trait_sig(xa_bor_exp_param_tys(nth(2, rec), ctx, None), xa_tr_exp_ty(nth(3, rec), None, ctx), nth(1, rec), tdisp)
}

/// Alias-expanded types of `(name . type)` parameter pairs.
pub fn xa_bor_exp_param_tys(ps: Val, ctx: Val, acc: Val) -> Val {
    if (!pairp(ps)) {
        reverse(acc)
    } else {
        let p = head(ps);
        xa_bor_exp_param_tys(tail(ps), ctx, (if pairp(p) { cons(xa_tr_exp_ty(tail(p), None, ctx), acc) } else { acc }))
    }
}

/// 60-bit borrow mask of `fname` in uniqueness table `ut` (0 when `ut` is nil or `fname` has no `&` parameters).
pub fn xa_bor_utbl_bmask(fname: Val, ut: Val) -> Val {
    if ut.is_none() {
        0
    } else {
        let uhit = xa_uq_utbl_get(fname, ut);
        if (pairp(uhit) && pairp(tail(uhit)) && pairp(head(tail(uhit)))) {
            xa_bor_mask(head(tail(uhit)), 0, 0)
        } else {
            0
        }
    }
}

/// Returns `cmod` with cross-unit ` ?xu`/` ?xb` masks merged into its uniqueness table (a no-op when absent).
pub fn xa_bor_cmod_with_ext(cmod: Val) -> Val {
    let ut0 = xa_cmod_utbl(cmod);
    let ut1 = xa_uq_build_tbl(xa_cmod_xcmfuns(cmod), ut0, xa_cmod_xcmglobs(cmod));
    if al_eq(ut1, ut0) {
        cmod
    } else {
        xa_cmod_set_utbl(cmod, ut1)
    }
}

/// True when `th` is a zero-arg compiler-generated `par-let` thunk `(lambda () body)`.
pub fn xa_borp_thunk_p(th: Val) -> Val {
    (
        pairp(th) &&
        (
            symbolp(head(th)) &&
            (
                (head(th).to_string() == "lambda") &&
                (
                    pairp(tail(th)) &&
                    ((nth(1, th)).is_none() && (pairp(tail(tail(th))) && tail(tail(tail(th))).is_none()))
                )
            )
        )
    )
}

/// True when every element of `ths` is a `(lambda () body)` thunk.
pub fn xa_borp_thunks_p(ths: Val) -> Val {
    if ths.is_none() {
        true
    } else if pairp(ths).is_none() {
        None
    } else if al_truthy(&(xa_borp_thunk_p(head(ths)))) {
        xa_borp_thunks_p(tail(ths))
    } else {
        None
    }
}

/// True when `args` of `__xa_par_run` is the compiler-generated shape `((__xa_par_vec (lambda () body) ...))`.
pub fn xa_borp_shape_p(args: Val) -> Val {
    if pairp(args) {
        if tail(args).is_none() {
            {
                let v = head(args);
                if pairp(v) {
                    if symbolp(head(v)) {
                        if (head(v).to_string() == "__xa_par_vec") {
                            (if pairp(tail(v)) { xa_borp_thunks_p(tail(v)) } else { None })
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

/// Extracts the list of branch body expressions from a validated `__xa_par_vec` thunk list.
pub fn xa_borp_thunk_bodies(ths: Val, acc: Val) -> Val {
    if ths.is_none() {
        reverse(acc)
    } else {
        xa_borp_thunk_bodies(tail(ths), cons(nth(2, head(ths)), acc))
    }
}

/// True when `kstk` contains an enclosing `par-branch` frame (lexically nested `par-let`).
pub fn xa_borp_in_branch_p(kstk: Val) -> Val {
    if kstk.is_none() {
        None
    } else if (pairp(head(kstk)) && al_eq(head(head(kstk)), sym("par-branch"))) {
        true
    } else {
        xa_borp_in_branch_p(tail(kstk))
    }
}

/// Raises one of the exact Pillar B diagnostics (B1, B2, B3, B4) for a branch index or function name.
pub fn xa_borp_err(kind: Val, ctx: Val, vnm: Val) -> Val {
    panic!("{}", (if al_eq(kind, sym("b1")) { concat("Borrow error: par-let branch ", concat(ctx.to_string(), concat(" cannot return the borrowed variable ", vnm))) } else { (if al_eq(kind, sym("b2")) { concat("Borrow error: par-let branch ", concat(ctx.to_string(), concat(" cannot consume or update the outer unique variable ", concat(vnm, "; par-let branches may only read it")))) } else { (if al_eq(kind, sym("b3")) { concat("Borrow error: par-let branch ", concat(ctx.to_string(), concat(" cannot assign the outer variable ", vnm))) } else { concat("Borrow error: par-let in ", concat(ctx, concat(" reads the outer unique variable ", concat(vnm, ", which is not yet supported under --acr")))) }) }) }));
}

/// Enters a compiler-generated `par-let` under the outer lambda floor, or falls back to closure capture when lexically nested.
pub fn xa_borp_eval(args: Val, env: Val, dead: Val, uid: Val, kstk: Val, state: Val) -> Val {
    if al_truthy(&(xa_borp_in_branch_p(kstk))) {
        xa_uq_eval_fn_args(
            args,
            0,
            None,
            "__xa_par_run",
            env,
            dead,
            uid,
            cons(vec![sym("ret-shared")], kstk),
            state
        )
    } else {
        let bodies = xa_borp_thunk_bodies(tail(head(args)), None);
        xa_uq_eval(
            head(bodies),
            None,
            env,
            dead,
            uid,
            cons(vec![sym("par-branch"), 1, tail(bodies), dead, uid, env], kstk),
            state
        )
    }
}

/// Rejects a `par-let` branch result that is a borrowed `ubor` or an outer `!T` owner (`vuid < floor`) with B1.
pub fn xa_borp_chk_result(i: Val, val: Val, floor: Val) -> Val {
    if al_truthy(&(xa_bor_val_p(val))) {
        xa_borp_err(sym("b1"), i, nth(3, val))
    } else if (pairp(val) && al_eq(head(val), sym("uvar")) && (nth(2, val) < floor)) {
        xa_borp_err(sym("b1"), i, nth(3, val))
    } else {
        true
    }
}

/// Finds the outer variable name bound to `target-uid` in `vars` (or `"?"` if absent).
pub fn xa_borp_uid_name(ks: Val, vars: Val, target_uid: Val) -> Val {
    if ks.is_none() {
        "?"
    } else {
        let k = head(ks);
        let ent = vars.get(k);
        if (pairp(ent) && (nth(3, ent) == target_uid)) {
            k
        } else {
            xa_borp_uid_name(tail(ks), vars, target_uid)
        }
    }
}

/// Rejects any outer unique variable (`uid < floor` live before `par-let`) consumed inside branch `i` with B2.
pub fn xa_borp_outer_dead(i: Val, us: Val, stop: Val, pre_dead: Val, floor: Val, env: Val, found: Val) -> Val {
    if (us.is_none() || al_eq(us, stop)) {
        if found.is_none() {
            true
        } else {
            let vars = xa_uq_env_vars(env);
            xa_borp_err(sym("b2"), i, xa_borp_uid_name((if vars.is_none() { None } else { map_keys(vars) }), vars, found))
        }
    } else {
        let u = head(us);
        let hit = ((u < floor) && (xa_uq_dead_has_p(u, pre_dead)).is_none());
        xa_borp_outer_dead(i, tail(us), stop, pre_dead, floor, env, (if al_truthy(&(hit)) { u } else { found }))
    }
}

/// Continuation for a `par-branch` frame: enforces B1/B2 on branch `i`, then advances to the next branch or exits with `'shared`.
pub fn xa_borp_cont(fr: Val, val: Val, dead: Val, uid: Val, rem: Val, state: Val) -> Val {
    let i = nth(1, fr);
    let bodies = nth(2, fr);
    let pre_dead = nth(3, fr);
    let floor = nth(4, fr);
    let env = nth(5, fr);
    let _rchk = xa_borp_chk_result(i, val, floor);
    let _dchk = xa_borp_outer_dead(i, tail(dead), tail(pre_dead), pre_dead, floor, env, None);
    if bodies.is_none() {
        xa_uq_cont(sym("shared"), pre_dead, uid, rem, state)
    } else {
        xa_uq_eval(
            head(bodies),
            None,
            env,
            pre_dead,
            uid,
            cons(vec![sym("par-branch"), (i + 1), tail(bodies), pre_dead, uid, env], rem),
            state
        )
    }
}

/// Rejects `__xa_setq` of a global (`hit` nil) or outer local (`vuid < floor`) inside any enclosing `par-branch` with B3.
pub fn xa_borp_chk_setq(vn: Val, hit: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        true
    } else if (pairp(head(kstk)) && al_eq(head(head(kstk)), sym("par-branch"))) {
        let fr = head(kstk);
        let i = nth(1, fr);
        let floor = nth(4, fr);
        if (hit.is_none() || (nth(3, tail(hit)) < floor)) {
            xa_borp_err(sym("b3"), i, vn)
        } else {
            xa_borp_chk_setq(vn, hit, tail(kstk))
        }
    } else {
        xa_borp_chk_setq(vn, hit, tail(kstk))
    }
}

/// Pushes every expression of `xs` paired with `uenv` onto `stk`.
pub fn xa_borp_acr_push_all(xs: Val, uenv: Val, stk: Val) -> Val {
    if (!pairp(xs)) {
        stk
    } else {
        xa_borp_acr_push_all(tail(xs), uenv, cons(cons(head(xs), uenv), stk))
    }
}

/// Pushes every clause expression list of `cond` (`cls`) paired with `uenv` onto `stk`.
pub fn xa_borp_acr_push_cond(cls: Val, uenv: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        xa_borp_acr_push_cond(tail(cls), uenv, (if pairp(cl) { xa_borp_acr_push_all(cl, uenv, stk) } else { stk }))
    }
}

/// Pushes every clause body of `case` (`cls`, skipping literal datum heads) paired with `uenv` onto `stk`.
pub fn xa_borp_acr_push_case(cls: Val, uenv: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        xa_borp_acr_push_case(tail(cls), uenv, (if (pairp(cl) && pairp(tail(cl))) { xa_borp_acr_push_all(tail(cl), uenv, stk) } else { stk }))
    }
}

/// Shadows every symbol name in `syms` to `val` inside `uenv`.
pub fn xa_borp_acr_set_syms(syms: Val, val: Val, uenv: Val) -> Val {
    if (!pairp(syms)) {
        uenv
    } else {
        xa_borp_acr_set_syms(tail(syms), val, xa_sb_put(head(syms).to_string(), val, uenv))
    }
}

/// Shadows every binder of a `let` binding list to `nil` inside `uenv`.
pub fn xa_borp_acr_shadow_bnds(bnds: Val, uenv: Val) -> Val {
    if (!pairp(bnds)) {
        uenv
    } else {
        let b = head(bnds);
        xa_borp_acr_shadow_bnds(tail(bnds), (if pairp(b) { xa_sb_put(xa_mac_bnd_var(b).to_string(), None, uenv) } else { uenv }))
    }
}

/// Pushes every initializer RHS of a `let` binding list paired with `uenv` onto `stk`.
pub fn xa_borp_acr_push_rhss(bnds: Val, uenv: Val, stk: Val) -> Val {
    if (!pairp(bnds)) {
        stk
    } else {
        let b = head(bnds);
        xa_borp_acr_push_rhss(tail(bnds), uenv, (if (pairp(b) && pairp(tail(b))) { cons(cons(nth(1, b), uenv), stk) } else { stk }))
    }
}

/// Last element of a non-empty proper list, or `nil`.
pub fn xa_borp_acr_last(xs: Val) -> Val {
    if (!pairp(xs)) {
        None
    } else if (!pairp(tail(xs))) {
        head(xs)
    } else {
        xa_borp_acr_last(tail(xs))
    }
}

/// Pushes the result expression of each `cond` clause onto `stk` for borrow-alias propagation.
pub fn xa_borp_acr_bor_cond(cls: Val, uenv: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        xa_borp_acr_bor_cond(tail(cls), uenv, if pairp(cl) {
            cons(cons((if pairp(tail(cl)) { xa_borp_acr_last(tail(cl)) } else { head(cl) }), uenv), stk)
        } else {
            stk
        })
    }
}

/// Pushes the result expression of each `case` clause onto `stk` for borrow-alias propagation.
pub fn xa_borp_acr_bor_case(cls: Val, uenv: Val, stk: Val) -> Val {
    if (!pairp(cls)) {
        stk
    } else {
        let cl = head(cls);
        xa_borp_acr_bor_case(tail(cls), uenv, if (pairp(cl) && pairp(tail(cl))) {
            cons(cons(xa_borp_acr_last(tail(cl)), uenv), stk)
        } else {
            stk
        })
    }
}

/// Updates `uenv` for one `let` / `let*` binding in borrow-alias propagation (keeping `'bor` for borrowed aliases).
pub fn xa_borp_acr_bor_bnds(bnds: Val, base_uenv: Val, cur_uenv: Val, star_p: Val) -> Val {
    if (!pairp(bnds)) {
        cur_uenv
    } else {
        let b = head(bnds);
        if (!(pairp(b) && pairp(tail(b)))) {
            xa_borp_acr_bor_bnds(tail(bnds), base_uenv, cur_uenv, star_p)
        } else {
            let vn = xa_mac_bnd_var(b).to_string();
            let rhs = nth(1, b);
            let lu = (if al_truthy(&(star_p)) { cur_uenv } else { base_uenv });
            let isb = (if (!lu.is_none()) { xa_borp_acr_bor_stk(vec![cons(rhs, lu)]) } else { None });
            xa_borp_acr_bor_bnds(tail(bnds), base_uenv, xa_sb_put(vn, (if al_truthy(&(isb)) { sym("bor") } else { None }), cur_uenv), star_p)
        }
    }
}

/// Updates `uenv` for an `mv-let` inside borrow-alias propagation (propagating `'bor` when the producer can return a borrow).
pub fn xa_borp_acr_bor_mvlet(vars: Val, prod: Val, uenv: Val) -> Val {
    let isb = (if (!uenv.is_none()) { xa_borp_acr_bor_stk(vec![cons(prod, uenv)]) } else { None });
    xa_borp_acr_set_syms(xa_pure_param_names(vars, None), (if al_truthy(&(isb)) { sym("bor") } else { None }), uenv)
}

/// Explicit-stack predicate: true when `expr` can evaluate to a borrowed alias of a `'bor` variable in `uenv`.
pub fn xa_borp_acr_bor_stk(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(head(stk));
        let uenv = tail(head(stk));
        let rem = tail(stk);
        if uenv.is_none() {
            xa_borp_acr_bor_stk(rem)
        } else if symbolp(e) {
            if al_eq(xa_sb_get_val(e.to_string(), uenv), sym("bor")) {
                true
            } else {
                xa_borp_acr_bor_stk(rem)
            }
        } else if (!(pairp(e) && symbolp(head(e)))) {
            xa_borp_acr_bor_stk(rem)
        } else {
            let hn = head(e).to_string();
            let args = tail(e);
            if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "lambda") || (hn == "function")) {
                xa_borp_acr_bor_stk(rem)
            } else if (hn == "__xa_uniq") {
                if (pairp(args) && head(args).is_none() && pairp(tail(args))) {
                    xa_borp_acr_bor_stk(cons(cons(nth(1, args), uenv), rem))
                } else {
                    xa_borp_acr_bor_stk(rem)
                }
            } else if ((hn == "progn") || (hn == "with-arena")) {
                xa_borp_acr_bor_stk((if pairp(args) { cons(cons(xa_borp_acr_last(args), uenv), rem) } else { rem }))
            } else if (hn == "if") {
                let s1 = (if pairp(tail(args)) { cons(cons(nth(1, args), uenv), rem) } else { rem });
                let s2 = if (pairp(tail(args)) && pairp(tail(tail(args)))) {
                    cons(cons(nth(2, args), uenv), s1)
                } else {
                    s1
                };
                xa_borp_acr_bor_stk(s2)
            } else if (hn == "cond") {
                xa_borp_acr_bor_stk(xa_borp_acr_bor_cond(args, uenv, rem))
            } else if (hn == "case") {
                xa_borp_acr_bor_stk((if pairp(args) { xa_borp_acr_bor_case(tail(args), uenv, rem) } else { rem }))
            } else if (hn == "and") {
                xa_borp_acr_bor_stk((if pairp(args) { cons(cons(xa_borp_acr_last(args), uenv), rem) } else { rem }))
            } else if (hn == "or") {
                xa_borp_acr_bor_stk(xa_borp_acr_push_all(args, uenv, rem))
            } else if ((hn == "let") || (hn == "let*")) {
                if (pairp(args) && pairp(tail(args))) {
                    let u2 = xa_borp_acr_bor_bnds(head(args), uenv, uenv, (hn == "let*"));
                    xa_borp_acr_bor_stk(cons(cons(xa_borp_acr_last(tail(args)), u2), rem))
                } else {
                    xa_borp_acr_bor_stk(rem)
                }
            } else if (hn == "mv-let") {
                if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                    let u2 = xa_borp_acr_bor_mvlet(head(args), nth(1, args), uenv);
                    xa_borp_acr_bor_stk(cons(cons(xa_borp_acr_last(tail(tail(args))), u2), rem))
                } else {
                    xa_borp_acr_bor_stk(rem)
                }
            } else {
                xa_borp_acr_bor_stk(rem)
            }
        }
    }
}

/// True when `rhs` is a `(__xa_uniq non-nil ...)` unique binding wrapper.
pub fn xa_borp_acr_uniq_rhs_p(rhs: Val) -> Val {
    (
        pairp(rhs) &&
        (
            symbolp(head(rhs)) &&
            ((head(rhs).to_string() == "__xa_uniq") && (pairp(tail(rhs)) && (!head(tail(rhs)).is_none())))
        )
    )
}

/// Ownership tag (`'uniq`, `'bor`, or `nil`) for a binding initialized by `rhs` under `uenv`.
pub fn xa_borp_acr_rhs_tag(rhs: Val, uenv: Val) -> Val {
    if al_truthy(&(xa_borp_acr_uniq_rhs_p(rhs))) {
        sym("uniq")
    } else if ((!uenv.is_none()) && al_truthy(&(xa_borp_acr_bor_stk(vec![cons(rhs, uenv)])))) {
        sym("bor")
    } else {
        None
    }
}

/// Builds the post-binding `uenv` for a parallel `let` binding list.
pub fn xa_borp_acr_bind_let(bnds: Val, outer_uenv: Val, cur_uenv: Val) -> Val {
    if (!pairp(bnds)) {
        cur_uenv
    } else {
        let b = head(bnds);
        if (!pairp(b)) {
            xa_borp_acr_bind_let(tail(bnds), outer_uenv, cur_uenv)
        } else {
            let vn = xa_mac_bnd_var(b).to_string();
            let tag = (if pairp(tail(b)) { xa_borp_acr_rhs_tag(nth(1, b), outer_uenv) } else { None });
            xa_borp_acr_bind_let(tail(bnds), outer_uenv, xa_sb_put(vn, tag, cur_uenv))
        }
    }
}

/// Pushes `let*` initializers and body with sequential `uenv` updates (`shadow-only` shadows to `nil` inside thunks).
pub fn xa_borp_acr_push_letstar(bnds: Val, body: Val, uenv: Val, stk: Val, shadow_only: Val) -> Val {
    if (!pairp(bnds)) {
        xa_borp_acr_push_all(body, uenv, stk)
    } else {
        let b = head(bnds);
        if (!pairp(b)) {
            xa_borp_acr_push_letstar(tail(bnds), body, uenv, stk, shadow_only)
        } else {
            let vn = xa_mac_bnd_var(b).to_string();
            let hasr = pairp(tail(b));
            let stk1 = (if al_truthy(&(hasr)) { cons(cons(nth(1, b), uenv), stk) } else { stk });
            let tag = if (al_truthy(&(shadow_only)) || hasr.is_none()) {
                None
            } else {
                xa_borp_acr_rhs_tag(nth(1, b), uenv)
            };
            xa_borp_acr_push_letstar(tail(bnds), body, xa_sb_put(vn, tag, uenv), stk1, shadow_only)
        }
    }
}

/// Explicit-stack scan over a `par-let` thunk body raising B4 on any unshadowed reference to a variable in `uenv`.
pub fn xa_borp_acr_thunk_stk(stk: Val, fn_: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(head(stk));
        let uenv = tail(head(stk));
        let rem = tail(stk);
        if uenv.is_none() {
            xa_borp_acr_thunk_stk(rem, fn_)
        } else if symbolp(e) {
            if (!(xa_sb_get_val(e.to_string(), uenv)).is_none()) {
                xa_borp_err(sym("b4"), fn_, e.to_string())
            } else {
                xa_borp_acr_thunk_stk(rem, fn_)
            }
        } else if (!pairp(e)) {
            xa_borp_acr_thunk_stk(rem, fn_)
        } else if (!symbolp(head(e))) {
            xa_borp_acr_thunk_stk(cons(cons(head(e), uenv), xa_borp_acr_push_all(tail(e), uenv, rem)), fn_)
        } else {
            let hn = head(e).to_string();
            let args = tail(e);
            if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "function")) {
                xa_borp_acr_thunk_stk(rem, fn_)
            } else if (hn == "__xa_uniq") {
                xa_borp_acr_thunk_stk((if (pairp(args) && pairp(tail(args))) { cons(cons(nth(1, args), uenv), rem) } else { rem }), fn_)
            } else if (hn == "let") {
                if (pairp(args) && pairp(tail(args))) {
                    let u2 = xa_borp_acr_shadow_bnds(head(args), uenv);
                    let s1 = xa_borp_acr_push_all(tail(args), u2, rem);
                    xa_borp_acr_thunk_stk(xa_borp_acr_push_rhss(head(args), uenv, s1), fn_)
                } else {
                    xa_borp_acr_thunk_stk(rem, fn_)
                }
            } else if (hn == "let*") {
                if (pairp(args) && pairp(tail(args))) {
                    xa_borp_acr_thunk_stk(xa_borp_acr_push_letstar(head(args), tail(args), uenv, rem, true), fn_)
                } else {
                    xa_borp_acr_thunk_stk(rem, fn_)
                }
            } else if (hn == "mv-let") {
                if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                    let u2 = xa_borp_acr_set_syms(xa_pure_param_names(head(args), None), None, uenv);
                    let s1 = xa_borp_acr_push_all(tail(tail(args)), u2, rem);
                    xa_borp_acr_thunk_stk(cons(cons(nth(1, args), uenv), s1), fn_)
                } else {
                    xa_borp_acr_thunk_stk(rem, fn_)
                }
            } else if (hn == "lambda") {
                if pairp(args) {
                    let lh = xa_parse_lambda_hdr(args);
                    let u2 = xa_borp_acr_set_syms(nth(1, lh), None, uenv);
                    xa_borp_acr_thunk_stk(xa_borp_acr_push_all(nth(4, lh), u2, rem), fn_)
                } else {
                    xa_borp_acr_thunk_stk(rem, fn_)
                }
            } else if (hn == "case") {
                if pairp(args) {
                    xa_borp_acr_thunk_stk(cons(cons(head(args), uenv), xa_borp_acr_push_case(tail(args), uenv, rem)), fn_)
                } else {
                    xa_borp_acr_thunk_stk(rem, fn_)
                }
            } else if (hn == "cond") {
                xa_borp_acr_thunk_stk(xa_borp_acr_push_cond(args, uenv, rem), fn_)
            } else if (hn == "__xa_setq") {
                let _chk = if (pairp(args) &&
                        symbolp(head(args)) &&
                        (!(xa_sb_get_val(head(args).to_string(), uenv)).is_none())) {
                    xa_borp_err(sym("b4"), fn_, head(args).to_string())
                } else {
                    true
                };
                xa_borp_acr_thunk_stk((if (pairp(args) && pairp(tail(args))) { cons(cons(nth(1, args), uenv), rem) } else { rem }), fn_)
            } else if al_truthy(&(xa_str_in(
                hn,
                "progn",
                "with-arena",
                "__xa_while",
                "if",
                "and",
                "or",
                "catch-return",
                "return-val",
                "values"
            ))) {
                xa_borp_acr_thunk_stk(xa_borp_acr_push_all(args, uenv, rem), fn_)
            } else {
                let _hchk = if (xa_bi_alias_p(hn).is_none() && (!(xa_sb_get_val(hn, uenv)).is_none())) {
                    xa_borp_err(sym("b4"), fn_, hn)
                } else {
                    true
                };
                xa_borp_acr_thunk_stk(xa_borp_acr_push_all(args, uenv, rem), fn_)
            }
        }
    }
}

/// Checks every thunk of a `par-let` for references to outer unique/borrowed vars in `uenv`.
pub fn xa_borp_acr_chk_thunks(ths: Val, uenv: Val, fn_: Val) -> Val {
    if (ths.is_none() || uenv.is_none()) {
        true
    } else {
        let _ok = xa_borp_acr_thunk_stk(vec![cons(nth(2, head(ths)), uenv)], fn_);
        xa_borp_acr_chk_thunks(tail(ths), uenv, fn_)
    }
}

/// Explicit-stack walker over a function body or top-level form tracking `!T`/`&T` bindings and checking every `par-let`.
pub fn xa_borp_acr_walk(stk: Val, fn_: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(head(stk));
        let uenv = tail(head(stk));
        let rem = tail(stk);
        if (!pairp(e)) {
            xa_borp_acr_walk(rem, fn_)
        } else if (!symbolp(head(e))) {
            xa_borp_acr_walk(cons(cons(head(e), uenv), xa_borp_acr_push_all(tail(e), uenv, rem)), fn_)
        } else {
            let hn = head(e).to_string();
            let args = tail(e);
            if ((hn == "quote") || (hn == "__xa_vec_lit") || (hn == "function")) {
                xa_borp_acr_walk(rem, fn_)
            } else if ((hn == "__xa_par_run") && al_truthy(&(xa_borp_shape_p(args)))) {
                let ths = tail(head(args));
                let _chk = xa_borp_acr_chk_thunks(ths, uenv, fn_);
                let bodies = xa_borp_thunk_bodies(ths, None);
                xa_borp_acr_walk(xa_borp_acr_push_all(bodies, None, rem), fn_)
            } else if (hn == "__xa_uniq") {
                xa_borp_acr_walk((if (pairp(args) && pairp(tail(args))) { cons(cons(nth(1, args), uenv), rem) } else { rem }), fn_)
            } else if (hn == "let") {
                if (pairp(args) && pairp(tail(args))) {
                    let u2 = xa_borp_acr_bind_let(head(args), uenv, uenv);
                    let s1 = xa_borp_acr_push_all(tail(args), u2, rem);
                    xa_borp_acr_walk(xa_borp_acr_push_rhss(head(args), uenv, s1), fn_)
                } else {
                    xa_borp_acr_walk(rem, fn_)
                }
            } else if (hn == "let*") {
                if (pairp(args) && pairp(tail(args))) {
                    xa_borp_acr_walk(xa_borp_acr_push_letstar(head(args), tail(args), uenv, rem, None), fn_)
                } else {
                    xa_borp_acr_walk(rem, fn_)
                }
            } else if (hn == "mv-let") {
                if (pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) {
                    let isb = (if (!uenv.is_none()) { xa_borp_acr_bor_stk(vec![cons(nth(1, args), uenv)]) } else { None });
                    let u2 = xa_borp_acr_set_syms(xa_pure_param_names(head(args), None), (if al_truthy(&(isb)) { sym("bor") } else { None }), uenv);
                    let s1 = xa_borp_acr_push_all(tail(tail(args)), u2, rem);
                    xa_borp_acr_walk(cons(cons(nth(1, args), uenv), s1), fn_)
                } else {
                    xa_borp_acr_walk(rem, fn_)
                }
            } else if (hn == "lambda") {
                if pairp(args) {
                    let lh = xa_parse_lambda_hdr(args);
                    xa_borp_acr_walk(xa_borp_acr_push_all(nth(4, lh), None, rem), fn_)
                } else {
                    xa_borp_acr_walk(rem, fn_)
                }
            } else if (hn == "case") {
                if pairp(args) {
                    xa_borp_acr_walk(cons(cons(head(args), uenv), xa_borp_acr_push_case(tail(args), uenv, rem)), fn_)
                } else {
                    xa_borp_acr_walk(rem, fn_)
                }
            } else if (hn == "cond") {
                xa_borp_acr_walk(xa_borp_acr_push_cond(args, uenv, rem), fn_)
            } else if (hn == "__xa_setq") {
                xa_borp_acr_walk((if (pairp(args) && pairp(tail(args))) { cons(cons(nth(1, args), uenv), rem) } else { rem }), fn_)
            } else {
                xa_borp_acr_walk(xa_borp_acr_push_all(args, uenv, rem), fn_)
            }
        }
    }
}

/// Seeds a function's `!T` and `&T` parameters into its initial ACR scan environment.
pub fn xa_borp_acr_seed_params(params: Val, pu: Val, uenv: Val) -> Val {
    if ((!pairp(params)) || (!pairp(pu))) {
        uenv
    } else {
        let slot = head(pu);
        let tag = (if stringp(slot) { sym("uniq") } else { (if al_truthy(&(xa_bor_slot_p(slot))) { sym("bor") } else { None }) });
        let u1 = (if tag.is_none() { uenv } else { xa_sb_put(head(params).to_string(), tag, uenv) });
        xa_borp_acr_seed_params(tail(params), tail(pu), u1)
    }
}

/// Scans every function body in `names` for `xa-borp-acr-scan`.
pub fn xa_borp_acr_scan_funs(names: Val, funs: Val, utbl: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        if (frec.is_none() || (nth(3, frec)).is_none()) {
            xa_borp_acr_scan_funs(tail(names), funs, utbl)
        } else {
            let uhit = xa_uq_utbl_get(fn_, utbl);
            let pu = (if (uhit.is_none() || tail(uhit).is_none()) { None } else { head(tail(uhit)) });
            let uenv = xa_borp_acr_seed_params(nth(2, frec), pu, None);
            let _ok = xa_borp_acr_walk(xa_borp_acr_push_all(nth(3, frec), uenv, None), fn_);
            xa_borp_acr_scan_funs(tail(names), funs, utbl)
        }
    }
}

/// Walks every function body and top-level form of a module for `xa-borp-acr-reject`.
pub fn xa_borp_acr_scan(names: Val, funs: Val, utbl: Val, tops: Val) -> Val {
    let _ok = xa_borp_acr_scan_funs(names, funs, utbl);
    xa_borp_acr_walk(xa_borp_acr_push_all(tops, None, None), "<top-level>")
}

/// Pure post-preparation ACR scan rejecting any `par-let` that reads an outer `!T` or `&T` variable with B4.
/// Fast-skips modules with no unique/borrow signatures or uses; mutates nothing.
pub fn xa_borp_acr_reject(mod_: Val) -> Val {
    let names = xa_cmod_xcmfunord(mod_);
    let funs = xa_cmod_xcmfuns(mod_);
    let globs = xa_cmod_xcmglobs(mod_);
    let utbl = xa_uq_build_tbl(funs, xa_cmod_utbl(mod_), globs);
    let tops = xa_cmod_xcmtops(mod_);
    if (xa_uq_utbl_nonempty_p(utbl).is_none() &&
        al_truthy(&(if al_truthy(&(xa_sb_has_p(" ?saw_uq_scan", utbl))) {
            (xa_sb_has_p(" ?has_uniq_use", utbl)).is_none()
        } else {
            ((xa_uq_scan_funs_uses_p(names, funs)).is_none() && xa_uq_scan_exprs_p(tops).is_none())
        }))) {
        true
    } else {
        xa_borp_acr_scan(names, funs, utbl, tops)
    }
}

