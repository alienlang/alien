# [Alien pure view (python) | 81 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True for the exact borrow head names (lowercased). Matching is by whole name, never by prefix, so `&rest`,
# `&open` and other `&` markers are never mistaken for a borrow type.
def xa_bor_head_p(s):
    return xa_str_in(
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

# True when a raw type expression is a borrow type: a bare borrow symbol (`&strbuf`) or an application headed by
# one (`(&vec i64)`).
def xa_bor_type_p(typ):
    if al_truthy(xa_nt_ntb_p(typ)):
        return True
    elif (symbolp(typ) and (not (typ is None))):
        return xa_bor_head_p(string_downcase(str(typ)))
    elif (pairp(typ) and symbolp(head(typ)) and (not (head(typ) is None))):
        return xa_bor_head_p(string_downcase(str(head(typ))))
    else:
        return None

# Name of a borrow head with its leading `&` removed (`&vec` -> `vec`).
def xa_bor_tail(s):
    n = str(s)
    return al_sub(n, 1, al_len(n))

# The base type a borrow type erases to: `(&vec T)` -> `(vec T)`, `&strbuf` -> `strbuf`, `(&record ...)` ->
# `(record ...)`. Any other type is returned unchanged.
def xa_bor_erase(typ):
    if al_truthy(xa_nt_ntb_p(typ)):
        return nth(1, typ)
    elif (xa_bor_type_p(typ) is None):
        return typ
    elif pairp(typ):
        return cons(string_to_symbol(xa_bor_tail(head(typ))), tail(typ))
    else:
        return string_to_symbol(xa_bor_tail(typ))

# The `!` spelling of a borrow type, whose shape rules `xa-type-unique-base` already enforces.
def xa_bor_to_bang(typ):
    if pairp(typ):
        return cons(string_to_symbol(("!" + xa_bor_tail(head(typ)))), tail(typ))
    else:
        return string_to_symbol(("!" + xa_bor_tail(typ)))

# True when the `!` spelling of a borrow type is a well-formed unique type (the same arities `!` accepts), so
# `xa-type-unique-base` on it cannot fail.
def xa_bor_valid_bang_p(bang):
    if pairp(bang):
        return (
            (
                lambda s:
                    (
                        lambda base:
                            (
                                lambda argc:
                                    (True if al_equal(base, "record") else ((al_equal(argc, 1) or (al_equal(argc, 2) and al_bool((not (xa_vecn_parse(bang) is None))))) if al_equal(base, "vec") else (al_equal(argc, 2) if al_equal(base, "map") else ((al_equal(argc, 1) and al_bool((not (xa_vecn_parse(bang) is None)))) if al_truthy(xa_vecn_packed_kind_p(base)) else None))))
                            )(xa_list_len(tail(bang)))
                    )(al_sub(s, 1, al_len(s)))
            )(string_downcase(str(head(bang))))
            if al_truthy(xa_proper_list_p(bang))
            else None
        )
    else:
        s = string_downcase(str(bang))
        return xa_type_fbip_base_p(al_sub(s, 1, al_len(s)))

# Container base code of a borrow type (`"vec"`, `"map"`, `"strbuf"`, a packed kind), raising
# `Type error: invalid borrow type <t>` for a malformed one.
def xa_bor_base(typ):
    bang = (xa_bor_to_bang(nth(2, typ)) if al_truthy(xa_nt_ntb_p(typ)) else xa_bor_to_bang(typ))
    if al_truthy(xa_bor_valid_bang_p(bang)):
        return xa_type_unique_base(bang)
    else:
        raise RuntimeError(("Type error: invalid borrow type " + str(typ)))

# Message for a borrow type outside the top level of a `def` parameter.
def xa_bor_pos_msg():
    return "Type error: borrow annotation & is only allowed at the top level of a def parameter"

# Rejects a borrow type in a non-parameter position (a return, binder, field or `&rest` type): returns `t`
# when `typ` is not a borrow type.
def xa_bor_chk_not_here(typ):
    if al_truthy(xa_bor_type_p(typ)):
        raise RuntimeError(xa_bor_pos_msg())
    else:
        return True

# Rejects a borrow type on a lambda or `bind` parameter.
def xa_bor_chk_lambda_param(typ):
    if al_truthy(xa_bor_type_p(typ)):
        raise RuntimeError("Type error: borrow annotation & is not supported in lambda/bind")
    else:
        return True

# True for a borrow slot: `(bor . base)` in a uniqueness table or `(bor base fname)` in a checker environment.
def xa_bor_slot_p(x):
    return (pairp(x) and al_eq(head(x), sym("bor")))

# Uniqueness-table slot for a borrow parameter of container base `base`.
def xa_bor_mk_slot(base):
    return cons(sym("bor"), base)

# Uniqueness-table slot of one parameter's raw type: a base string for `!`, `(bor . base)` for `&`, else nil.
def xa_bor_param_slot(rawt):
    if al_truthy(xa_type_is_unique_p(rawt)):
        return xa_type_unique_base(rawt)
    elif al_truthy(xa_bor_type_p(rawt)):
        return xa_bor_mk_slot(xa_bor_base(rawt))
    else:
        return None

# True when a uniqueness list holds at least one borrow slot.
def xa_bor_any_p(pu):
    if (pu is None):
        return None
    elif al_truthy(xa_bor_slot_p(head(pu))):
        return True
    else:
        return xa_bor_any_p(tail(pu))

# 60-bit borrow mask of a uniqueness list: bit `i` set for a borrow slot at parameter index `i < 60`. A borrow at
# index 60 or above is checked inside its unit but never published (a cross-unit caller then consumes, which is
# sound).
def xa_bor_mask(pu, idx, acc):
    if ((pu is None) or (idx >= 60)):
        return acc
    elif al_truthy(xa_bor_slot_p(head(pu))):
        return xa_bor_mask(tail(pu), (idx + 1), (acc | al_wrap((1 << (idx & 63)))))
    else:
        return xa_bor_mask(tail(pu), (idx + 1), acc)

# Decodes a cross-unit borrow mask into a uniqueness list of arity `ar`, keeping every slot `pu0` already gives
# and turning a set bit over a nil slot into `(bor . "!any")`.
def xa_bor_mask_merge(bmask, pu0, idx, ar, acc):
    if (idx >= ar):
        return reverse(acc)
    else:
        s0 = (head(pu0) if pairp(pu0) else None)
        bit = (al_bool((idx < 60)) and al_bool((not al_equal((bmask & al_wrap((1 << (idx & 63)))), 0))))
        s1 = (xa_bor_mk_slot("!any") if (al_truthy(bit) and (s0 is None)) else s0)
        return xa_bor_mask_merge(bmask, (tail(pu0) if pairp(pu0) else None), (idx + 1), ar, cons(s1, acc))

# Checker-environment form of a function's uniqueness list: every borrow slot `(bor . base)` becomes
# `(bor base fname)` so later diagnostics can name the borrowing function.
def xa_bor_env_pu(pu, fname, acc):
    if (pu is None):
        return reverse(acc)
    else:
        s = head(pu)
        return xa_bor_env_pu(tail(pu), fname, cons(([sym("bor"), tail(s), fname] if al_truthy(xa_bor_slot_p(s)) else s), acc))

# True for a `ubor` checker value (a borrowed container read outside a borrow position).
def xa_bor_val_p(v):
    return (pairp(v) and al_eq(head(v), sym("ubor")))

# Raises the borrow-escape diagnostic for value `v` with `verb` (`be returned`, `be stored in vec` ...).
def xa_bor_err(v, verb):
    raise RuntimeError(("Borrow error: borrowed parameter " + (nth(3, v) + (" of " + (nth(4, v) + (" cannot " + verb))))))

# Raises the borrow-escape diagnostic for a borrowed environment entry slot `(bor base fname)` read as `nm`.
def xa_bor_err_slot(nm, slot, verb):
    return xa_bor_err([sym("ubor"), nth(1, slot), 0, nm, nth(2, slot)], verb)

# Reads a borrowed variable: a read inside a closure body is a capture (checked first, so even a borrow position
# inside a `lambda` is rejected); a borrow position yields `'shared`; anything else yields a `ubor` value.
def xa_bor_read(nm, slot, vuid, borrow_p, env):
    if (vuid < xa_uq_env_lamfloor(env)):
        return xa_bor_err_slot(nm, slot, "be captured by a closure")
    elif al_truthy(borrow_p):
        return sym("shared")
    else:
        return [sym("ubor"), nth(1, slot), vuid, nm, nth(2, slot)]

# Environment slot 0 of a borrowed alias bound from `ubor` value `v`: the alias obeys the same rules.
def xa_bor_alias_slot(v):
    return [sym("bor"), nth(1, v), nth(4, v)]

# Binds every name of `pnames` as a borrowed alias with slot `slot` (an `mv-let` destructuring a borrowed value).
def xa_bor_bind_alias_list(pnames, vars, ld, ad, uid, slot):
    if (pnames is None):
        return cons(vars, uid)
    else:
        return xa_bor_bind_alias_list(tail(pnames), xa_avl_put(str(head(pnames)), [slot, ld, ad, uid], vars), ld, ad, (uid + 1), slot)

# Builtins that store an argument inside the container they build or update.
def xa_bor_store_ctor_p(fname):
    return (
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
        if stringp(fname)
        else None
    )

# Decides a `ubor` value reaching a call argument of `fname` at 1-based index `i` with uniqueness slot `pt`:
# a borrow slot re-lends (accepted, `t`); a result-position form (`return-val`, `values`, `catch-return`)
# returns it; a constructor stores it; any other slot passes it to a non-borrowing parameter.
def xa_bor_call_arg(v, pt, i, fname):
    if al_truthy(xa_bor_slot_p(pt)):
        return True
    elif al_truthy(xa_str_in((fname if stringp(fname) else ""), "return-val", "values", "catch-return")):
        return xa_bor_err(v, "be returned")
    elif ((pt is None) and al_truthy(xa_bor_store_ctor_p(fname))):
        return xa_bor_err(v, ("be stored in " + fname))
    else:
        return xa_bor_err(v, ("be passed to non-borrowing parameter " + (str(i) + (" of " + (fname if stringp(fname) else "funcall")))))

# Collects `(vuid . name)` for every bare-symbol `!T` variable an argument list lends to a borrow slot of `pu`,
# so the call's `chk-borrows` frame rejects a sibling argument that consumes or updates it.
def xa_bor_collect_lent(args, pu, env, acc):
    if ((args is None) or (pu is None)):
        return acc
    else:
        a0 = head(args)
        if (al_truthy(xa_bor_slot_p(head(pu))) and symbolp(a0) and (not (a0 is None))):
            hit = xa_avl_get(str(a0), xa_uq_env_vars(env))
            if ((not (hit is None)) and stringp(nth(0, tail(hit)))):
                return xa_bor_collect_lent(tail(args), tail(pu), env, cons(cons(nth(3, tail(hit)), str(a0)), acc))
            else:
                return xa_bor_collect_lent(tail(args), tail(pu), env, acc)
        else:
            return xa_bor_collect_lent(tail(args), tail(pu), env, acc)

# Binder name of the `let` / `let*` frame directly under a `uniq-cast` frame, for the unique-binder diagnostic.
def xa_bor_cast_binder(rem):
    if (rem is None):
        return "?"
    else:
        fr = head(rem)
        if (al_eq(head(fr), sym("let-bnd")) or al_eq(head(fr), sym("letstar-bnd"))):
            return str(xa_mac_bnd_var(nth(1, fr)))
        elif al_eq(head(fr), sym("par-branch")):
            return ("par-let branch " + str(nth(1, fr)))
        else:
            return "?"

# Uniqueness-table update for the cross-unit borrow masks ` ?xb <name>` the linker seeded into `globs`: a callee
# without a local entry in `utbl0` (no XIF1 stub) gets `(bor . "!any")` slots, merged with any ` ?xu` slots
# `utbl` already holds for it, so a caller lends rather than consumes.
def xa_bor_build_ext(ks, globs, funs, utbl0, utbl):
    if (ks is None):
        return utbl
    else:
        k = head(ks)
        if (stringp(k) and (al_len(k) >= 6) and al_truthy(string_eq_at(k, 0, " ?xb "))):
            nm = al_sub(k, 5, al_len(k))
            vhit = xa_sb_get(k, globs)
            bmask = (0 if (vhit is None) else tail(vhit))
            fhit = xa_sb_get(nm, funs)
            if (numberp(bmask) and
                (bmask > 0) and
                (not (fhit is None)) and
                (xa_sb_has_p(nm, utbl0) is None) and
                (nth(1, tail(fhit)) > 0)):
                old = xa_sb_get_val(nm, utbl)
                pu0 = (head(old) if pairp(old) else None)
                pu = xa_bor_mask_merge(bmask, pu0, 0, nth(1, tail(fhit)), None)
                ut1 = xa_sb_put(" ?has_uniq", True, xa_sb_put(nm, cons(pu, (tail(old) if pairp(old) else None)), utbl))
                return xa_bor_build_ext(tail(ks), globs, funs, utbl0, ut1)
            else:
                return xa_bor_build_ext(tail(ks), globs, funs, utbl0, utbl)
        else:
            return xa_bor_build_ext(tail(ks), globs, funs, utbl0, utbl)

# Value of a `drop-shared` frame tagged `tag`: a `ubor` value assigned by `__xa_setq` escapes (`be stored by
# assignment`), one that is the value arm of `and` / `or` stays borrowed for the enclosing join, and every other
# dropped value is `'shared`.
def xa_bor_drop(val, tag):
    if (xa_bor_val_p(val) is None):
        return sym("shared")
    elif al_eq(tag, sym("setq")):
        return xa_bor_err(val, "be stored by assignment")
    elif al_eq(tag, sym("andor")):
        return val
    else:
        return sym("shared")

# Value a body-less `cond` clause contributes: its test value when that is borrowed (the clause returns it), else
# `'shared`.
def xa_bor_tv(val):
    if al_truthy(xa_bor_val_p(val)):
        return val
    else:
        return sym("shared")

# Explicit-stack scan: true when any symbol inside a type tree is a borrow head, for positions such as trait method
# signatures where a borrow may appear at no depth.
def xa_bor_tree_has_loop(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        if (symbolp(x) and (not (x is None))):
            if al_truthy(xa_bor_head_p(string_downcase(str(x)))):
                return True
            else:
                return xa_bor_tree_has_loop(tail(stk))
        elif pairp(x):
            return xa_bor_tree_has_loop(cons(head(x), cons(tail(x), tail(stk))))
        else:
            return xa_bor_tree_has_loop(tail(stk))

# Rejects a borrow type anywhere in a trait method's parameter or return types.
def xa_bor_chk_trait_sig(ps, ret, mdisp, tdisp):
    if al_truthy(xa_bor_tree_has_loop([ps, ret])):
        raise RuntimeError(("Trait error: borrow annotation & is not supported in the signature of method " + (mdisp + (" of trait " + tdisp))))
    else:
        return True

# Rejects a user type name beginning with `&` (borrow heads are reserved spellings).
def xa_bor_chk_type_name(nm):
    if (stringp(nm) and (al_len(nm) > 0) and al_equal(al_at(nm, 0), 38)):
        raise RuntimeError("Struct error: type names may not begin with &")
    else:
        return True

# The `!T` part of a uniqueness list: borrow slots become nil, and a list with no `!T` slot left becomes nil, for
# consumers (contract pre-state copies) that only track owned parameters.
def xa_bor_uniq_only(pu):
    if (xa_uq_any_nonnull_p(pu) is None):
        return None
    else:
        return xa_bor_uniq_only_loop(pu, None)

# Worker of `xa-bor-uniq-only`.
def xa_bor_uniq_only_loop(pu, acc):
    if (pu is None):
        return reverse(acc)
    else:
        return xa_bor_uniq_only_loop(tail(pu), cons((head(pu) if stringp(head(pu)) else None), acc))

# `(name . bmask)` pairs of every public function `names` whose uniqueness slots carry a borrow (`UNIQ_BORROW`).
def xa_bor_collect_bexp(names, utbl, acc):
    if ((names is None) or (utbl is None)):
        return acc
    else:
        fname = head(names)
        uhit = (
            lambda h1:
                (xa_sb_get(string_downcase(fname), utbl) if (h1 is None) else h1)
        )(xa_sb_get(fname, utbl))
        bm = (0 if ((uhit is None) or (tail(uhit) is None)) else xa_bor_mask(head(tail(uhit)), 0, 0))
        return xa_bor_collect_bexp(tail(names), utbl, (cons(cons(string_downcase(fname), bm), acc) if (bm > 0) else acc))

# `(name . bmask)` pairs of the ` ?xb <name>` extern borrow masks this unit's callers were checked against
# (`UNIQ_BORROW_CHECKED`).
def xa_bor_collect_bchk(ks, globs, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if (stringp(k) and (al_len(k) >= 6) and al_truthy(string_eq_at(k, 0, " ?xb "))):
            vhit = xa_sb_get(k, globs)
            bm = (0 if (vhit is None) else tail(vhit))
            return xa_bor_collect_bchk(tail(ks), globs, (cons(cons(al_sub(k, 5, al_len(k)), bm), acc) if (numberp(bm) and (bm > 0)) else acc))
        else:
            return xa_bor_collect_bchk(tail(ks), globs, acc)

# Checked borrow pairs of a module (empty without globals).
def xa_bor_mod_bchk(mod):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return None
    else:
        return xa_bor_collect_bchk(map_keys(globs), globs, None)

# Prepends one `<tag> <name> <mask>` XAO1 line per pair (sorted by name) onto `acc`.
def xa_bor_emit_lines(tag, pairs, acc):
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        return xa_bor_emit_lines(tag, tail(pairs), cons(xa_cat5(tag, xa_xao_esc(head(p)), " ", str(tail(p)), "\n"), acc))

# XAO1 borrow lines of a unit: `UNIQ_BORROW` for public borrowing functions, `UNIQ_BORROW_CHECKED` for checked
# externs, each only for a non-zero mask (a borrow-free unit's XAO1 text is unchanged).
def xa_bor_fmt_xao(pubs, mod, acc):
    __th_1 = acc
    __th_2 = xa_bor_emit_lines("UNIQ_BORROW ", xa_xao_sort_pairs(xa_bor_collect_bexp(pubs, xa_cmod_utbl(mod), None), None), __th_1)
    return xa_bor_emit_lines("UNIQ_BORROW_CHECKED ", xa_xao_sort_pairs(xa_bor_mod_bchk(mod), None), __th_2)

# Records an imported sibling's published borrow mask under ` ?xb <name>` (from its XIF1 stub), so this unit's
# `UNIQ_BORROW_CHECKED` names every borrow its callers relied on. A `&` at index 60 or above has no bit: the stub's
# slot is dropped to an ordinary parameter by `xa-bor-cap60`.
def xa_bor_record_xb(name, pu, mod):
    bm = xa_bor_mask(pu, 0, 0)
    if (bm > 0):
        return xa_cmod_upd(mod, _globs, xa_sb_put((" ?xb " + string_downcase(name)), bm, xa_cmod_xcmglobs(mod)))
    else:
        return mod

# A cross-unit uniqueness list with every borrow slot at index 60 or above turned into an ordinary parameter: such a
# borrow is never published, so a caller in another unit must consume rather than lend (sound, only less precise).
def xa_bor_cap60(pu, idx, acc):
    if (pu is None):
        return reverse(acc)
    else:
        return xa_bor_cap60(tail(pu), (idx + 1), cons((None if ((idx >= 60) and al_truthy(xa_bor_slot_p(head(pu)))) else head(pu)), acc))

# Alias-expanded twin of `xa-bor-chk-trait-sig` over a parsed trait method record `(mlow mdisp params ret ...)`
# (`params` as `(name . type)` pairs): Pass A runs before alias expansion, so a `(type BV (&vec i64))` alias in a
# method signature is expanded through the trait context's alias table before the borrow ban is applied.
def xa_bor_chk_trait_rec(rec, tdisp, ctx):
    return xa_bor_chk_trait_sig(xa_bor_exp_param_tys(nth(2, rec), ctx, None), xa_tr_exp_ty(nth(3, rec), None, ctx), nth(1, rec), tdisp)

# Alias-expanded types of `(name . type)` parameter pairs.
def xa_bor_exp_param_tys(ps, ctx, acc):
    if (not pairp(ps)):
        return reverse(acc)
    else:
        p = head(ps)
        return xa_bor_exp_param_tys(tail(ps), ctx, (cons(xa_tr_exp_ty(tail(p), None, ctx), acc) if pairp(p) else acc))

# 60-bit borrow mask of `fname` in uniqueness table `ut` (0 when `ut` is nil or `fname` has no `&` parameters).
def xa_bor_utbl_bmask(fname, ut):
    if (ut is None):
        return 0
    else:
        uhit = xa_uq_utbl_get(fname, ut)
        if (pairp(uhit) and pairp(tail(uhit)) and pairp(head(tail(uhit)))):
            return xa_bor_mask(head(tail(uhit)), 0, 0)
        else:
            return 0

# Returns `cmod` with cross-unit ` ?xu`/` ?xb` masks merged into its uniqueness table (a no-op when absent).
def xa_bor_cmod_with_ext(cmod):
    ut0 = xa_cmod_utbl(cmod)
    ut1 = xa_uq_build_tbl(xa_cmod_xcmfuns(cmod), ut0, xa_cmod_xcmglobs(cmod))
    if al_eq(ut1, ut0):
        return cmod
    else:
        return xa_cmod_set_utbl(cmod, ut1)

# True when `th` is a zero-arg compiler-generated `par-let` thunk `(lambda () body)`.
def xa_borp_thunk_p(th):
    return (
        pairp(th) and
        (
            symbolp(head(th)) and
            (
                al_equal(str(head(th)), "lambda") and
                (
                    pairp(tail(th)) and
                    (
                        al_bool((nth(1, th) is None)) and
                        (pairp(tail(tail(th))) and al_bool((tail(tail(tail(th))) is None)))
                    )
                )
            )
        )
    )

# True when every element of `ths` is a `(lambda () body)` thunk.
def xa_borp_thunks_p(ths):
    if (ths is None):
        return True
    elif (pairp(ths) is None):
        return None
    elif al_truthy(xa_borp_thunk_p(head(ths))):
        return xa_borp_thunks_p(tail(ths))
    else:
        return None

# True when `args` of `__xa_par_run` is the compiler-generated shape `((__xa_par_vec (lambda () body) ...))`.
def xa_borp_shape_p(args):
    return (
        (
            (
                lambda v:
                    (
                        (
                            (
                                (xa_borp_thunks_p(tail(v)) if pairp(tail(v)) else None)
                                if al_equal(str(head(v)), "__xa_par_vec")
                                else None
                            )
                            if symbolp(head(v))
                            else None
                        )
                        if pairp(v)
                        else None
                    )
            )(head(args))
            if (tail(args) is None)
            else None
        )
        if pairp(args)
        else None
    )

# Extracts the list of branch body expressions from a validated `__xa_par_vec` thunk list.
def xa_borp_thunk_bodies(ths, acc):
    if (ths is None):
        return reverse(acc)
    else:
        return xa_borp_thunk_bodies(tail(ths), cons(nth(2, head(ths)), acc))

# True when `kstk` contains an enclosing `par-branch` frame (lexically nested `par-let`).
def xa_borp_in_branch_p(kstk):
    if (kstk is None):
        return None
    elif (pairp(head(kstk)) and al_eq(head(head(kstk)), sym("par-branch"))):
        return True
    else:
        return xa_borp_in_branch_p(tail(kstk))

# Raises one of the exact Pillar B diagnostics (B1, B2, B3, B4) for a branch index or function name.
def xa_borp_err(kind, ctx, vnm):
    raise RuntimeError((("Borrow error: par-let branch " + (str(ctx) + (" cannot return the borrowed variable " + vnm))) if al_eq(kind, sym("b1")) else (("Borrow error: par-let branch " + (str(ctx) + (" cannot consume or update the outer unique variable " + (vnm + "; par-let branches may only read it")))) if al_eq(kind, sym("b2")) else (("Borrow error: par-let branch " + (str(ctx) + (" cannot assign the outer variable " + vnm))) if al_eq(kind, sym("b3")) else ("Borrow error: par-let in " + (ctx + (" reads the outer unique variable " + (vnm + ", which is not yet supported under --acr"))))))))

# Enters a compiler-generated `par-let` under the outer lambda floor, or falls back to closure capture when lexically nested.
def xa_borp_eval(args, env, dead, uid, kstk, state):
    if al_truthy(xa_borp_in_branch_p(kstk)):
        return xa_uq_eval_fn_args(
            args,
            0,
            None,
            "__xa_par_run",
            env,
            dead,
            uid,
            cons([sym("ret-shared")], kstk),
            state
        )
    else:
        bodies = xa_borp_thunk_bodies(tail(head(args)), None)
        return xa_uq_eval(
            head(bodies),
            None,
            env,
            dead,
            uid,
            cons([sym("par-branch"), 1, tail(bodies), dead, uid, env], kstk),
            state
        )

# Rejects a `par-let` branch result that is a borrowed `ubor` or an outer `!T` owner (`vuid < floor`) with B1.
def xa_borp_chk_result(i, val, floor):
    if al_truthy(xa_bor_val_p(val)):
        return xa_borp_err(sym("b1"), i, nth(3, val))
    elif (pairp(val) and al_eq(head(val), sym("uvar")) and (nth(2, val) < floor)):
        return xa_borp_err(sym("b1"), i, nth(3, val))
    else:
        return True

# Finds the outer variable name bound to `target-uid` in `vars` (or `"?"` if absent).
def xa_borp_uid_name(ks, vars, target_uid):
    if (ks is None):
        return "?"
    else:
        k = head(ks)
        ent = vars.get(k)
        if (pairp(ent) and al_equal(nth(3, ent), target_uid)):
            return k
        else:
            return xa_borp_uid_name(tail(ks), vars, target_uid)

# Rejects any outer unique variable (`uid < floor` live before `par-let`) consumed inside branch `i` with B2.
def xa_borp_outer_dead(i, us, stop, pre_dead, floor, env, found):
    if ((us is None) or al_eq(us, stop)):
        if (found is None):
            return True
        else:
            vars = xa_uq_env_vars(env)
            return xa_borp_err(sym("b2"), i, xa_borp_uid_name((None if (vars is None) else map_keys(vars)), vars, found))
    else:
        u = head(us)
        hit = (al_bool((u < floor)) and al_bool((xa_uq_dead_has_p(u, pre_dead) is None)))
        return xa_borp_outer_dead(i, tail(us), stop, pre_dead, floor, env, (u if al_truthy(hit) else found))

# Continuation for a `par-branch` frame: enforces B1/B2 on branch `i`, then advances to the next branch or exits with `'shared`.
def xa_borp_cont(fr, val, dead, uid, rem, state):
    i = nth(1, fr)
    bodies = nth(2, fr)
    pre_dead = nth(3, fr)
    floor = nth(4, fr)
    env = nth(5, fr)
    _rchk = xa_borp_chk_result(i, val, floor)
    _dchk = xa_borp_outer_dead(i, tail(dead), tail(pre_dead), pre_dead, floor, env, None)
    if (bodies is None):
        return xa_uq_cont(sym("shared"), pre_dead, uid, rem, state)
    else:
        return xa_uq_eval(
            head(bodies),
            None,
            env,
            pre_dead,
            uid,
            cons([sym("par-branch"), (i + 1), tail(bodies), pre_dead, uid, env], rem),
            state
        )

# Rejects `__xa_setq` of a global (`hit` nil) or outer local (`vuid < floor`) inside any enclosing `par-branch` with B3.
def xa_borp_chk_setq(vn, hit, kstk):
    if (kstk is None):
        return True
    elif (pairp(head(kstk)) and al_eq(head(head(kstk)), sym("par-branch"))):
        fr = head(kstk)
        i = nth(1, fr)
        floor = nth(4, fr)
        if ((hit is None) or (nth(3, tail(hit)) < floor)):
            return xa_borp_err(sym("b3"), i, vn)
        else:
            return xa_borp_chk_setq(vn, hit, tail(kstk))
    else:
        return xa_borp_chk_setq(vn, hit, tail(kstk))

# Pushes every expression of `xs` paired with `uenv` onto `stk`.
def xa_borp_acr_push_all(xs, uenv, stk):
    if (not pairp(xs)):
        return stk
    else:
        return xa_borp_acr_push_all(tail(xs), uenv, cons(cons(head(xs), uenv), stk))

# Pushes every clause expression list of `cond` (`cls`) paired with `uenv` onto `stk`.
def xa_borp_acr_push_cond(cls, uenv, stk):
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        return xa_borp_acr_push_cond(tail(cls), uenv, (xa_borp_acr_push_all(cl, uenv, stk) if pairp(cl) else stk))

# Pushes every clause body of `case` (`cls`, skipping literal datum heads) paired with `uenv` onto `stk`.
def xa_borp_acr_push_case(cls, uenv, stk):
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        return xa_borp_acr_push_case(tail(cls), uenv, (xa_borp_acr_push_all(tail(cl), uenv, stk) if (pairp(cl) and pairp(tail(cl))) else stk))

# Shadows every symbol name in `syms` to `val` inside `uenv`.
def xa_borp_acr_set_syms(syms, val, uenv):
    if (not pairp(syms)):
        return uenv
    else:
        return xa_borp_acr_set_syms(tail(syms), val, xa_sb_put(str(head(syms)), val, uenv))

# Shadows every binder of a `let` binding list to `nil` inside `uenv`.
def xa_borp_acr_shadow_bnds(bnds, uenv):
    if (not pairp(bnds)):
        return uenv
    else:
        b = head(bnds)
        return xa_borp_acr_shadow_bnds(tail(bnds), (xa_sb_put(str(xa_mac_bnd_var(b)), None, uenv) if pairp(b) else uenv))

# Pushes every initializer RHS of a `let` binding list paired with `uenv` onto `stk`.
def xa_borp_acr_push_rhss(bnds, uenv, stk):
    if (not pairp(bnds)):
        return stk
    else:
        b = head(bnds)
        return xa_borp_acr_push_rhss(tail(bnds), uenv, (cons(cons(nth(1, b), uenv), stk) if (pairp(b) and pairp(tail(b))) else stk))

# Last element of a non-empty proper list, or `nil`.
def xa_borp_acr_last(xs):
    if (not pairp(xs)):
        return None
    elif (not pairp(tail(xs))):
        return head(xs)
    else:
        return xa_borp_acr_last(tail(xs))

# Pushes the result expression of each `cond` clause onto `stk` for borrow-alias propagation.
def xa_borp_acr_bor_cond(cls, uenv, stk):
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        return xa_borp_acr_bor_cond(tail(cls), uenv, (
            cons(cons((xa_borp_acr_last(tail(cl)) if pairp(tail(cl)) else head(cl)), uenv), stk)
            if pairp(cl)
            else stk
        ))

# Pushes the result expression of each `case` clause onto `stk` for borrow-alias propagation.
def xa_borp_acr_bor_case(cls, uenv, stk):
    if (not pairp(cls)):
        return stk
    else:
        cl = head(cls)
        return xa_borp_acr_bor_case(tail(cls), uenv, (cons(cons(xa_borp_acr_last(tail(cl)), uenv), stk) if (pairp(cl) and pairp(tail(cl))) else stk))

# Updates `uenv` for one `let` / `let*` binding in borrow-alias propagation (keeping `'bor` for borrowed aliases).
def xa_borp_acr_bor_bnds(bnds, base_uenv, cur_uenv, star_p):
    if (not pairp(bnds)):
        return cur_uenv
    else:
        b = head(bnds)
        if (not (pairp(b) and pairp(tail(b)))):
            return xa_borp_acr_bor_bnds(tail(bnds), base_uenv, cur_uenv, star_p)
        else:
            vn = str(xa_mac_bnd_var(b))
            rhs = nth(1, b)
            lu = (cur_uenv if al_truthy(star_p) else base_uenv)
            isb = (xa_borp_acr_bor_stk([cons(rhs, lu)]) if (not (lu is None)) else None)
            return xa_borp_acr_bor_bnds(tail(bnds), base_uenv, xa_sb_put(vn, (sym("bor") if al_truthy(isb) else None), cur_uenv), star_p)

# Updates `uenv` for an `mv-let` inside borrow-alias propagation (propagating `'bor` when the producer can return a borrow).
def xa_borp_acr_bor_mvlet(vars, prod, uenv):
    isb = (xa_borp_acr_bor_stk([cons(prod, uenv)]) if (not (uenv is None)) else None)
    return xa_borp_acr_set_syms(xa_pure_param_names(vars, None), (sym("bor") if al_truthy(isb) else None), uenv)

# Explicit-stack predicate: true when `expr` can evaluate to a borrowed alias of a `'bor` variable in `uenv`.
def xa_borp_acr_bor_stk(stk):
    if (stk is None):
        return None
    else:
        e = head(head(stk))
        uenv = tail(head(stk))
        rem = tail(stk)
        if (uenv is None):
            return xa_borp_acr_bor_stk(rem)
        elif symbolp(e):
            if al_eq(xa_sb_get_val(str(e), uenv), sym("bor")):
                return True
            else:
                return xa_borp_acr_bor_stk(rem)
        elif (not (pairp(e) and symbolp(head(e)))):
            return xa_borp_acr_bor_stk(rem)
        else:
            hn = str(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or
                al_equal(hn, "__xa_vec_lit") or
                al_equal(hn, "lambda") or
                al_equal(hn, "function")):
                return xa_borp_acr_bor_stk(rem)
            elif al_equal(hn, "__xa_uniq"):
                if (pairp(args) and (head(args) is None) and pairp(tail(args))):
                    return xa_borp_acr_bor_stk(cons(cons(nth(1, args), uenv), rem))
                else:
                    return xa_borp_acr_bor_stk(rem)
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
                return xa_borp_acr_bor_stk((cons(cons(xa_borp_acr_last(args), uenv), rem) if pairp(args) else rem))
            elif al_equal(hn, "if"):
                s1 = (cons(cons(nth(1, args), uenv), rem) if pairp(tail(args)) else rem)
                s2 = (cons(cons(nth(2, args), uenv), s1) if (pairp(tail(args)) and pairp(tail(tail(args)))) else s1)
                return xa_borp_acr_bor_stk(s2)
            elif al_equal(hn, "cond"):
                return xa_borp_acr_bor_stk(xa_borp_acr_bor_cond(args, uenv, rem))
            elif al_equal(hn, "case"):
                return xa_borp_acr_bor_stk((xa_borp_acr_bor_case(tail(args), uenv, rem) if pairp(args) else rem))
            elif al_equal(hn, "and"):
                return xa_borp_acr_bor_stk((cons(cons(xa_borp_acr_last(args), uenv), rem) if pairp(args) else rem))
            elif al_equal(hn, "or"):
                return xa_borp_acr_bor_stk(xa_borp_acr_push_all(args, uenv, rem))
            elif (al_equal(hn, "let") or al_equal(hn, "let*")):
                if (pairp(args) and pairp(tail(args))):
                    u2 = xa_borp_acr_bor_bnds(head(args), uenv, uenv, al_equal(hn, "let*"))
                    return xa_borp_acr_bor_stk(cons(cons(xa_borp_acr_last(tail(args)), u2), rem))
                else:
                    return xa_borp_acr_bor_stk(rem)
            elif al_equal(hn, "mv-let"):
                if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                    u2 = xa_borp_acr_bor_mvlet(head(args), nth(1, args), uenv)
                    return xa_borp_acr_bor_stk(cons(cons(xa_borp_acr_last(tail(tail(args))), u2), rem))
                else:
                    return xa_borp_acr_bor_stk(rem)
            else:
                return xa_borp_acr_bor_stk(rem)

# True when `rhs` is a `(__xa_uniq non-nil ...)` unique binding wrapper.
def xa_borp_acr_uniq_rhs_p(rhs):
    return (
        pairp(rhs) and
        (
            symbolp(head(rhs)) and
            (
                al_equal(str(head(rhs)), "__xa_uniq") and
                (pairp(tail(rhs)) and al_bool((not (head(tail(rhs)) is None))))
            )
        )
    )

# Ownership tag (`'uniq`, `'bor`, or `nil`) for a binding initialized by `rhs` under `uenv`.
def xa_borp_acr_rhs_tag(rhs, uenv):
    if al_truthy(xa_borp_acr_uniq_rhs_p(rhs)):
        return sym("uniq")
    elif ((not (uenv is None)) and al_truthy(xa_borp_acr_bor_stk([cons(rhs, uenv)]))):
        return sym("bor")
    else:
        return None

# Builds the post-binding `uenv` for a parallel `let` binding list.
def xa_borp_acr_bind_let(bnds, outer_uenv, cur_uenv):
    if (not pairp(bnds)):
        return cur_uenv
    else:
        b = head(bnds)
        if (not pairp(b)):
            return xa_borp_acr_bind_let(tail(bnds), outer_uenv, cur_uenv)
        else:
            vn = str(xa_mac_bnd_var(b))
            tag = (xa_borp_acr_rhs_tag(nth(1, b), outer_uenv) if pairp(tail(b)) else None)
            return xa_borp_acr_bind_let(tail(bnds), outer_uenv, xa_sb_put(vn, tag, cur_uenv))

# Pushes `let*` initializers and body with sequential `uenv` updates (`shadow-only` shadows to `nil` inside thunks).
def xa_borp_acr_push_letstar(bnds, body, uenv, stk, shadow_only):
    if (not pairp(bnds)):
        return xa_borp_acr_push_all(body, uenv, stk)
    else:
        b = head(bnds)
        if (not pairp(b)):
            return xa_borp_acr_push_letstar(tail(bnds), body, uenv, stk, shadow_only)
        else:
            vn = str(xa_mac_bnd_var(b))
            hasr = pairp(tail(b))
            stk1 = (cons(cons(nth(1, b), uenv), stk) if al_truthy(hasr) else stk)
            tag = (None if (al_truthy(shadow_only) or (hasr is None)) else xa_borp_acr_rhs_tag(nth(1, b), uenv))
            return xa_borp_acr_push_letstar(tail(bnds), body, xa_sb_put(vn, tag, uenv), stk1, shadow_only)

# Explicit-stack scan over a `par-let` thunk body raising B4 on any unshadowed reference to a variable in `uenv`.
def xa_borp_acr_thunk_stk(stk, fn):
    if (stk is None):
        return True
    else:
        e = head(head(stk))
        uenv = tail(head(stk))
        rem = tail(stk)
        if (uenv is None):
            return xa_borp_acr_thunk_stk(rem, fn)
        elif symbolp(e):
            if (not (xa_sb_get_val(str(e), uenv) is None)):
                return xa_borp_err(sym("b4"), fn, str(e))
            else:
                return xa_borp_acr_thunk_stk(rem, fn)
        elif (not pairp(e)):
            return xa_borp_acr_thunk_stk(rem, fn)
        elif (not symbolp(head(e))):
            return xa_borp_acr_thunk_stk(cons(cons(head(e), uenv), xa_borp_acr_push_all(tail(e), uenv, rem)), fn)
        else:
            hn = str(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "function")):
                return xa_borp_acr_thunk_stk(rem, fn)
            elif al_equal(hn, "__xa_uniq"):
                return xa_borp_acr_thunk_stk((cons(cons(nth(1, args), uenv), rem) if (pairp(args) and pairp(tail(args))) else rem), fn)
            elif al_equal(hn, "let"):
                if (pairp(args) and pairp(tail(args))):
                    u2 = xa_borp_acr_shadow_bnds(head(args), uenv)
                    s1 = xa_borp_acr_push_all(tail(args), u2, rem)
                    return xa_borp_acr_thunk_stk(xa_borp_acr_push_rhss(head(args), uenv, s1), fn)
                else:
                    return xa_borp_acr_thunk_stk(rem, fn)
            elif al_equal(hn, "let*"):
                if (pairp(args) and pairp(tail(args))):
                    return xa_borp_acr_thunk_stk(xa_borp_acr_push_letstar(head(args), tail(args), uenv, rem, True), fn)
                else:
                    return xa_borp_acr_thunk_stk(rem, fn)
            elif al_equal(hn, "mv-let"):
                if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                    u2 = xa_borp_acr_set_syms(xa_pure_param_names(head(args), None), None, uenv)
                    s1 = xa_borp_acr_push_all(tail(tail(args)), u2, rem)
                    return xa_borp_acr_thunk_stk(cons(cons(nth(1, args), uenv), s1), fn)
                else:
                    return xa_borp_acr_thunk_stk(rem, fn)
            elif al_equal(hn, "lambda"):
                if pairp(args):
                    lh = xa_parse_lambda_hdr(args)
                    u2 = xa_borp_acr_set_syms(nth(1, lh), None, uenv)
                    return xa_borp_acr_thunk_stk(xa_borp_acr_push_all(nth(4, lh), u2, rem), fn)
                else:
                    return xa_borp_acr_thunk_stk(rem, fn)
            elif al_equal(hn, "case"):
                if pairp(args):
                    return xa_borp_acr_thunk_stk(cons(cons(head(args), uenv), xa_borp_acr_push_case(tail(args), uenv, rem)), fn)
                else:
                    return xa_borp_acr_thunk_stk(rem, fn)
            elif al_equal(hn, "cond"):
                return xa_borp_acr_thunk_stk(xa_borp_acr_push_cond(args, uenv, rem), fn)
            elif al_equal(hn, "__xa_setq"):
                _chk = (
                    xa_borp_err(sym("b4"), fn, str(head(args)))
                    if (pairp(args) and symbolp(head(args)) and (not (xa_sb_get_val(str(head(args)), uenv) is None)))
                    else True
                )
                return xa_borp_acr_thunk_stk((cons(cons(nth(1, args), uenv), rem) if (pairp(args) and pairp(tail(args))) else rem), fn)
            elif al_truthy(xa_str_in(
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
            )):
                return xa_borp_acr_thunk_stk(xa_borp_acr_push_all(args, uenv, rem), fn)
            else:
                _hchk = (
                    xa_borp_err(sym("b4"), fn, hn)
                    if ((xa_bi_alias_p(hn) is None) and (not (xa_sb_get_val(hn, uenv) is None)))
                    else True
                )
                return xa_borp_acr_thunk_stk(xa_borp_acr_push_all(args, uenv, rem), fn)

# Checks every thunk of a `par-let` for references to outer unique/borrowed vars in `uenv`.
def xa_borp_acr_chk_thunks(ths, uenv, fn):
    if ((ths is None) or (uenv is None)):
        return True
    else:
        _ok = xa_borp_acr_thunk_stk([cons(nth(2, head(ths)), uenv)], fn)
        return xa_borp_acr_chk_thunks(tail(ths), uenv, fn)

# Explicit-stack walker over a function body or top-level form tracking `!T`/`&T` bindings and checking every `par-let`.
def xa_borp_acr_walk(stk, fn):
    if (stk is None):
        return True
    else:
        e = head(head(stk))
        uenv = tail(head(stk))
        rem = tail(stk)
        if (not pairp(e)):
            return xa_borp_acr_walk(rem, fn)
        elif (not symbolp(head(e))):
            return xa_borp_acr_walk(cons(cons(head(e), uenv), xa_borp_acr_push_all(tail(e), uenv, rem)), fn)
        else:
            hn = str(head(e))
            args = tail(e)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit") or al_equal(hn, "function")):
                return xa_borp_acr_walk(rem, fn)
            elif (al_equal(hn, "__xa_par_run") and al_truthy(xa_borp_shape_p(args))):
                ths = tail(head(args))
                _chk = xa_borp_acr_chk_thunks(ths, uenv, fn)
                bodies = xa_borp_thunk_bodies(ths, None)
                return xa_borp_acr_walk(xa_borp_acr_push_all(bodies, None, rem), fn)
            elif al_equal(hn, "__xa_uniq"):
                return xa_borp_acr_walk((cons(cons(nth(1, args), uenv), rem) if (pairp(args) and pairp(tail(args))) else rem), fn)
            elif al_equal(hn, "let"):
                if (pairp(args) and pairp(tail(args))):
                    u2 = xa_borp_acr_bind_let(head(args), uenv, uenv)
                    s1 = xa_borp_acr_push_all(tail(args), u2, rem)
                    return xa_borp_acr_walk(xa_borp_acr_push_rhss(head(args), uenv, s1), fn)
                else:
                    return xa_borp_acr_walk(rem, fn)
            elif al_equal(hn, "let*"):
                if (pairp(args) and pairp(tail(args))):
                    return xa_borp_acr_walk(xa_borp_acr_push_letstar(head(args), tail(args), uenv, rem, None), fn)
                else:
                    return xa_borp_acr_walk(rem, fn)
            elif al_equal(hn, "mv-let"):
                if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))):
                    isb = (xa_borp_acr_bor_stk([cons(nth(1, args), uenv)]) if (not (uenv is None)) else None)
                    u2 = xa_borp_acr_set_syms(xa_pure_param_names(head(args), None), (sym("bor") if al_truthy(isb) else None), uenv)
                    s1 = xa_borp_acr_push_all(tail(tail(args)), u2, rem)
                    return xa_borp_acr_walk(cons(cons(nth(1, args), uenv), s1), fn)
                else:
                    return xa_borp_acr_walk(rem, fn)
            elif al_equal(hn, "lambda"):
                if pairp(args):
                    lh = xa_parse_lambda_hdr(args)
                    return xa_borp_acr_walk(xa_borp_acr_push_all(nth(4, lh), None, rem), fn)
                else:
                    return xa_borp_acr_walk(rem, fn)
            elif al_equal(hn, "case"):
                if pairp(args):
                    return xa_borp_acr_walk(cons(cons(head(args), uenv), xa_borp_acr_push_case(tail(args), uenv, rem)), fn)
                else:
                    return xa_borp_acr_walk(rem, fn)
            elif al_equal(hn, "cond"):
                return xa_borp_acr_walk(xa_borp_acr_push_cond(args, uenv, rem), fn)
            elif al_equal(hn, "__xa_setq"):
                return xa_borp_acr_walk((cons(cons(nth(1, args), uenv), rem) if (pairp(args) and pairp(tail(args))) else rem), fn)
            else:
                return xa_borp_acr_walk(xa_borp_acr_push_all(args, uenv, rem), fn)

# Seeds a function's `!T` and `&T` parameters into its initial ACR scan environment.
def xa_borp_acr_seed_params(params, pu, uenv):
    if ((not pairp(params)) or (not pairp(pu))):
        return uenv
    else:
        slot = head(pu)
        tag = (sym("uniq") if stringp(slot) else (sym("bor") if al_truthy(xa_bor_slot_p(slot)) else None))
        u1 = (uenv if (tag is None) else xa_sb_put(str(head(params)), tag, uenv))
        return xa_borp_acr_seed_params(tail(params), tail(pu), u1)

# Scans every function body in `names` for `xa-borp-acr-scan`.
def xa_borp_acr_scan_funs(names, funs, utbl):
    if (names is None):
        return True
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if ((frec is None) or (nth(3, frec) is None)):
            return xa_borp_acr_scan_funs(tail(names), funs, utbl)
        else:
            uhit = xa_uq_utbl_get(fn, utbl)
            pu = (None if ((uhit is None) or (tail(uhit) is None)) else head(tail(uhit)))
            uenv = xa_borp_acr_seed_params(nth(2, frec), pu, None)
            _ok = xa_borp_acr_walk(xa_borp_acr_push_all(nth(3, frec), uenv, None), fn)
            return xa_borp_acr_scan_funs(tail(names), funs, utbl)

# Walks every function body and top-level form of a module for `xa-borp-acr-reject`.
def xa_borp_acr_scan(names, funs, utbl, tops):
    _ok = xa_borp_acr_scan_funs(names, funs, utbl)
    return xa_borp_acr_walk(xa_borp_acr_push_all(tops, None, None), "<top-level>")

# Pure post-preparation ACR scan rejecting any `par-let` that reads an outer `!T` or `&T` variable with B4.
# Fast-skips modules with no unique/borrow signatures or uses; mutates nothing.
def xa_borp_acr_reject(mod):
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    globs = xa_cmod_xcmglobs(mod)
    utbl = xa_uq_build_tbl(funs, xa_cmod_utbl(mod), globs)
    tops = xa_cmod_xcmtops(mod)
    if ((xa_uq_utbl_nonempty_p(utbl) is None) and
        al_truthy((
            al_bool((xa_sb_has_p(" ?has_uniq_use", utbl) is None))
            if al_truthy(xa_sb_has_p(" ?saw_uq_scan", utbl))
            else (
                al_bool((xa_uq_scan_funs_uses_p(names, funs) is None)) and
                al_bool((xa_uq_scan_exprs_p(tops) is None))
            )
        ))):
        return True
    else:
        return xa_borp_acr_scan(names, funs, utbl, tops)

