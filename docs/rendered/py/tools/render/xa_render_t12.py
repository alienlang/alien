# [Alien pure view (python) | 46 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")

# Recognize a singleton symbol literal in type position (the reader delivers `'ok` as `(quote ok)`),
# the type whose only inhabitant is that symbol; `'nil` and `'t` stay literals, never types.
def xar_t12_sym_lit_p(ty) -> bool:
    return (
        (
            (
                pairp(tail(ty)) and
                (
                    al_bool((tail(tail(ty)) is None)) and
                    (
                        symbolp(head(ty)) and
                        (
                            al_bool((not (head(ty) is None))) and
                            (
                                al_bool((not al_eq(head(ty), True))) and
                                (
                                    al_equal(str(head(ty)), "quote") and
                                    (
                                        symbolp(head(tail(ty))) and
                                        (al_bool((not (head(tail(ty)) is None))) and al_bool((not al_eq(head(tail(ty)), True))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
            if al_truthy(xar_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Case-normalized member name of a singleton symbol literal, since Alien symbols are
# case-insensitive and every target spells the member in one canonical casing.
def xar_t12_sym_lit_name(ty) -> str:
    return string_downcase(str(head(tail(ty))))

# Walk a flattened union's alternatives, giving up as soon as one is not a singleton symbol literal
# so a mixed union such as `(or 'ok str)` still renders member by member.
# local
def xar_t12_sym_names_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (pairp(xs) and al_truthy(xar_t12_sym_lit_p(head(xs)))):
        return xar_t12_sym_names_loop(tail(xs), cons(xar_t12_sym_lit_name(head(xs)), acc))
    else:
        return None

# Member names of a closed union whose every alternative is a singleton, nil otherwise.
def xar_t12_sym_union_names(xs):
    if al_truthy(xar_proper_list_p(xs)):
        return xar_t12_sym_names_loop(xs, None)
    else:
        return None

# Join member names back into their Alien spelling (`'get | 'post`) for the targets that keep the
# closed member list in a provenance comment.
# local
def xar_t12_sym_tick_join(names, acc):
    if (names is None):
        return string_join(reverse(acc), " | ")
    else:
        return xar_t12_sym_tick_join(tail(names), cons(("'" + head(names)), acc))

# `/* 'get | 'post */` provenance comment appended by Rust, Go and C++20, sanitized against block-comment breakout.
def xar_t12_sym_cmt(names) -> str:
    return (" /* " + xar_cpp_sanitize_comment(xar_t12_sym_tick_join(names, None), True) + " */")

# Join member names as double-quoted string literals, the shape Python `Literal[...]` and the
# TypeScript/JavaScript literal unions both need.
# local
def xar_t12_sym_quoted_join(names, sep: str, acc):
    if (names is None):
        return string_join(reverse(acc), sep)
    else:
        return xar_t12_sym_quoted_join(tail(names), sep, cons(xar_escape_str(head(names)), acc))

# Render a closed singleton union for Python (`Literal[...]`), TypeScript and JavaScript (literal
# string unions, matching how both already spell `sym`) or Rust (`Symbol` plus the member comment).
def xar_t12_sym_union_str(names, lang: str) -> str:
    if al_equal(lang, "py"):
        return ("Literal[" + xar_t12_sym_quoted_join(names, ", ", None) + "]")
    elif al_equal(lang, "ts"):
        return xar_t12_sym_quoted_join(names, " | ", None)
    elif al_equal(lang, "js"):
        if (tail(names) is None):
            return xar_t12_sym_quoted_join(names, " | ", None)
        else:
            return ("(" + xar_t12_sym_quoted_join(names, " | ", None) + ")")
    else:
        return ("Symbol" + xar_t12_sym_cmt(names))

# Go and C++20 both model an Alien symbol as `AlSym`, so a closed singleton union keeps that type
# and carries its member list in a comment.
def xar_t12_sym_union_alsym(names) -> str:
    return ("AlSym" + xar_t12_sym_cmt(names))

# Erlang is the one target whose type language carries singleton symbols natively: a closed union of
# singletons is an atom union in its `-type` / `-spec`.
def xar_t12_sym_union_erl(names, kw, acc) -> str:
    if (names is None):
        return string_join(reverse(acc), " | ")
    else:
        return xar_t12_sym_union_erl(tail(names), kw, cons(xar_erl_atom_ident(head(names), kw), acc))

# Recognize a declared header length variable in a vector annotation's length slot: a bare symbol
# the enclosing generic header introduced, as opposed to today's integer literal length.
def xar_t12_len_var_p(x, stbl, tpset) -> bool:
    return (
        (
            (
                (
                    lambda nm:
                        (True if ((not (tpset is None)) and (nm in tpset)) else xar_all_tparams_has_p(nm, stbl))
                )(string_downcase(str(x)))
                if (not al_eq(x, True))
                else None
            )
            if (not (x is None))
            else None
        )
        if symbolp(x)
        else None
    )

# Symbolic or compound linear length of `(vec T L)` / `(pvec T L)`, or "" when none.
def xar_t12_vec_tail_len_sym(args, stbl, tpset) -> str:
    if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        slot = head(tail(args))
        if al_truthy(xar_t12_len_var_p(slot, stbl, tpset)):
            return str(slot)
        elif al_truthy(xar_t21_compound_len_p(slot, stbl, tpset)):
            return xar_t21_len_raw_str(slot)
        else:
            return ""
    else:
        return ""

# Symbolic or compound linear length of a packed `(f64-vec L)`-style annotation, or "" when none.
def xar_t12_prim_vec_len_sym(args, stbl, tpset) -> str:
    if (pairp(args) and (tail(args) is None)):
        slot = head(args)
        if al_truthy(xar_t12_len_var_p(slot, stbl, tpset)):
            return str(slot)
        elif al_truthy(xar_t21_compound_len_p(slot, stbl, tpset)):
            return xar_t21_len_raw_str(slot)
        else:
            return ""
    else:
        return ""

# `/* len=N */` provenance comment for a symbolic length, sanitized against block-comment breakout.
def xar_t12_len_cmt_s(s: str) -> str:
    return (" /* len=" + xar_cpp_sanitize_comment(s, True) + " */")

# Comment spelling of a symbolic or compound vector length, pascal-casing variable identifiers while keeping compound forms intact.
def xar_t12_len_ident(s: str, kw) -> str:
    return xar_t21_len_ident(s, kw)

# Python, JavaScript, TypeScript and Rust spelling of a vector whose length is a header length
# variable: erasable everywhere, so only the provenance tag each target can carry survives.
def xar_t12_sym_len_str(base: str, elem: str, ts_arr: str, slen: str, lang: str, packed: bool) -> str:
    unsized = (base if al_truthy(packed) else ("Vec<" + elem + ">"))
    if al_equal(lang, "py"):
        return ("Annotated[" + (base if al_truthy(packed) else ("list[" + elem + "]")) + ", " + xar_escape_str(slen) + "]")
    elif al_equal(lang, "js"):
        if al_truthy(packed):
            return base
        else:
            return ("Array<" + elem + ">")
    elif al_equal(lang, "ts"):
        return ((base if al_truthy(packed) else ts_arr) + xar_t12_len_cmt_s(slen))
    else:
        return (unsized + xar_t12_len_cmt_s(slen))

# Signature forms of a declaration (its parameter list and any `-> R`), the only places a length
# variable may be used, so a same-named body local can never be mistaken for one.
# local
def xar_t12_sig_forms(form):
    if (not (pairp(tail(form)) and pairp(tail(tail(form))))):
        return None
    else:
        params = head(tail(tail(form)))
        rest = tail(tail(tail(form)))
        has_ret = (pairp(rest) and (symbolp(head(rest)) and (al_eq(head(rest), sym("->")) and pairp(tail(rest)))))
        if al_truthy(has_ret):
            return [params, head(tail(rest))]
        else:
            return [params]

# Split a form into its length slot (nil when it is not a length-indexed vector) and the subforms
# still to walk, so `(f64-vec N)` and `(f64-vec (+ M N))` never file length variables as ordinary type uses.
# local
def xar_t12_split_len_slot(f):
    _isb, hn = xar_strip_bang(string_downcase(str(head(f))))
    args = tail(f)
    if (al_truthy(xar_prim_vec_head_p(hn)) and
        pairp(args) and
        (tail(args) is None) and
        (symbolp(head(args)) or al_truthy(xar_t21_len_shape_p(head(args))))):
        return (head(args), None)
    elif ((al_equal(hn, "vec") or al_equal(hn, "pvec")) and
        pairp(args) and
        pairp(tail(args)) and
        (tail(tail(args)) is None) and
        (symbolp(head(tail(args))) or al_truthy(xar_t21_len_shape_p(head(tail(args)))))):
        return (head(tail(args)), [head(args)])
    else:
        return (None, f)

# Collect the lowercased symbols a signature uses as a vector length and the ones it uses anywhere
# else, the two sets that separate a length variable from an ordinary type variable.
# local
def xar_t12_scan_loop(stk, lens, others):
    if (stk is None):
        return (lens, others)
    else:
        f = head(stk)
        rem = tail(stk)
        if (symbolp(f) and (not (f is None)) and (not al_eq(f, True))):
            return xar_t12_scan_loop(rem, lens, map_put(others, string_downcase(str(f)), True))
        elif (not (pairp(f) and
            al_truthy(xar_proper_list_p(f)) and
            symbolp(head(f)) and
            (not (head(f) is None)) and
            (not al_eq(head(f), True)))):
            return xar_t12_scan_loop((xar_push_list_rev(f, rem) if pairp(f) else rem), lens, others)
        else:
            lslot, subs = xar_t12_split_len_slot(f)
            return xar_t12_scan_loop(xar_push_list_rev(subs, rem), (lens if (lslot is None) else (map_put(lens, string_downcase(str(lslot)), True) if symbolp(lslot) else xar_t21_collect_len_vars(lslot, lens))), others)

# Keep the header parameters that occur only in length slots, in declaration order.
# local
def xar_t12_pick_len_tps(tps, lens, others, acc):
    if (tps is None):
        return reverse(acc)
    elif ((head(tps) in lens) and (not (head(tps) in others))):
        return xar_t12_pick_len_tps(tail(tps), lens, others, cons(head(tps), acc))
    else:
        return xar_t12_pick_len_tps(tail(tps), lens, others, acc)

# Drop a declaration's length variables from the generic parameter list a target renders.
def xar_t12_strip_len_tps(tps, lens, acc):
    if (tps is None):
        return reverse(acc)
    elif al_truthy(xar_str_in_list_p(head(tps), lens)):
        return xar_t12_strip_len_tps(tail(tps), lens, acc)
    else:
        return xar_t12_strip_len_tps(tail(tps), lens, cons(head(tps), acc))

# Length variables of a declaration: the value type parameters it uses only as a vector length, an
# erasable annotation Rust and Go could never infer at a call site if it stayed a generic parameter.
def xar_t12_len_tparams(form, tps):
    if (tps is None):
        return None
    else:
        lens, others = xar_t12_scan_loop(xar_t12_sig_forms(form), {}, {})
        return xar_t12_pick_len_tps(tps, lens, others, None)

# Re-admit erased length variables to the scoped type-parameter set, so `(f64-vec N)` still resolves
# its length while no target declares `N` as a generic parameter.
# local
def xar_t12_tpset_lens_loop(lens, m):
    if (lens is None):
        return m
    else:
        return xar_t12_tpset_lens_loop(tail(lens), (m if (head(lens) in m) else map_put(m, head(lens), head(lens))))

# Scoped type-parameter set extended with a declaration's erased length variables.
def xar_t12_tpset_with_lens(tpset, lens):
    if (lens is None):
        return tpset
    else:
        return xar_t12_tpset_lens_loop(lens, ({} if (tpset is None) else tpset))

# Atomic bases a refinement may constrain: the primitive types that take no type arguments.
def xar_t12_atomic_base_p(nm: str) -> bool:
    return (
        al_equal(nm, "i64") or
        (
            al_equal(nm, "int") or
            (
                al_equal(nm, "fixnum") or
                (
                    al_equal(nm, "num") or
                    (
                        al_equal(nm, "number") or
                        (
                            al_equal(nm, "f64") or
                            (
                                al_equal(nm, "float") or
                                (
                                    al_equal(nm, "bool") or
                                    (
                                        al_equal(nm, "boolean") or
                                        (
                                            al_equal(nm, "str") or
                                            (
                                                al_equal(nm, "string") or
                                                (
                                                    al_equal(nm, "sym") or
                                                    (
                                                        al_equal(nm, "symbol") or
                                                        (al_equal(nm, "slice") or (al_equal(nm, "any") or al_equal(nm, "val")))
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

# A refinement base names a non-parameterized type: an atomic type, a 0-arity user type, or another
# refinement alias.
def xar_t12_refine_base_ok_p(nm: str, stbl, mod_ctx) -> bool:
    return al_or(xar_t12_atomic_base_p(nm), lambda: xar_has_zero_type_in_ctx_p(nm, stbl, mod_ctx))

# Every element of a list is a pair: the shape that tells a refinement's predicates apart from the
# length of `(vec T N)` and from a parameterized constructor's type arguments.
# local
def xar_t12_all_pairs_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and pairp(head(xs))):
        return xar_t12_all_pairs_p(tail(xs))
    else:
        return None

# Recognize a refinement type expression `(Base b p1 p2 ...)`: at least three elements, a fresh
# symbol binder, and pair predicates over it read as an implicit conjunction.
def xar_t12_refine_p(ty, stbl, mod_ctx) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xar_t12_refine_base_ok_p(string_downcase(str(head(ty))), stbl, mod_ctx)
                                            if al_truthy(xar_t12_all_pairs_p(tail(tail(ty))))
                                            else None
                                        )
                                        if (not al_eq(head(tail(ty)), True))
                                        else None
                                    )
                                    if (not (head(tail(ty)) is None))
                                    else None
                                )
                                if symbolp(head(tail(ty)))
                                else None
                            )
                            if (not al_eq(head(ty), True))
                            else None
                        )
                        if (not (head(ty) is None))
                        else None
                    )
                    if symbolp(head(ty))
                    else None
                )
                if (xar_proper_list_len(ty) >= 3)
                else None
            )
            if al_truthy(xar_proper_list_p(ty))
            else None
        )
        if pairp(ty)
        else None
    )

# Base type a refinement constrains, the type every target actually represents.
def xar_t12_refine_base(ty):
    return head(ty)

# Print one predicate back in Alien spelling, so each target's refinement note reads identically and
# needs no target expression renderer.
def xar_t12_sexp_str(x) -> str:
    if (x is None):
        return "nil"
    elif al_eq(x, True):
        return "t"
    elif stringp(x):
        return xar_escape_str(x)
    elif symbolp(x):
        return str(x)
    elif pairp(x):
        return ("(" + xar_t12_sexp_items(x, None) + ")")
    else:
        return str(x)

# Print the elements of a (possibly dotted) predicate list separated by single spaces.
def xar_t12_sexp_items(xs, acc):
    if (xs is None):
        return string_join(reverse(acc), " ")
    elif pairp(xs):
        return xar_t12_sexp_items(tail(xs), cons(xar_t12_sexp_str(head(xs)), acc))
    else:
        return string_join(reverse(cons((". " + xar_t12_sexp_str(xs)), acc)), " ")

# Join a refinement's predicates with commas, the implicit conjunction spelled out.
# local
def xar_t12_preds_join(xs, acc):
    if (xs is None):
        return string_join(reverse(acc), ", ")
    else:
        return xar_t12_preds_join(tail(xs), cons(xar_t12_sexp_str(head(xs)), acc))

# Human-readable refinement note (`refine p: (>= p 1), (<= p 65535)`) every target carries in the
# form its syntax allows.
def xar_t12_refine_note(ty) -> str:
    return ("refine " + str(head(tail(ty))) + ": " + xar_t12_preds_join(tail(tail(ty)), None))

# Attach a refinement note to its rendered base type: a Python `Annotated` tag, a block comment for
# TypeScript, Rust, Go and C++20, and the bare base for JavaScript (its types live inside JSDoc,
# which a nested block comment would close) and Erlang (which has no block comment at all).
def xar_t12_refine_decorate(base: str, note: str, lang: str) -> str:
    if al_equal(lang, "py"):
        return ("Annotated[" + base + ", " + xar_escape_str(note) + "]")
    elif (al_equal(lang, "js") or al_equal(lang, "erl")):
        return base
    else:
        return (base + " /* " + xar_cpp_sanitize_comment(note, True) + " */")

# Render a closed union for Python, JavaScript, TypeScript or Rust: an all-singleton union becomes
# the target's own literal union, anything else keeps the existing member-by-member spelling.
def xar_t12_or_str(args, lang: str, kw, env, stbl) -> str:
    mems = xar_flatten_or_args(args)
    sn = xar_t12_sym_union_names(mems)
    if (not (sn is None)):
        return xar_t12_sym_union_str(sn, lang)
    else:
        ts = xar_dedup_strs(xar_render_type_list_in(mems, lang, kw, env, stbl, None))
        if (ts is None):
            return xar_render_type_in(sym("any"), lang, kw, env, stbl)
        elif (tail(ts) is None):
            return head(ts)
        elif al_equal(lang, "py"):
            return string_join(ts, " | ")
        elif al_equal(lang, "js"):
            return ("(" + string_join(ts, " | ") + ")")
        elif al_equal(lang, "ts"):
            return string_join(ts, " | ")
        else:
            return ("AlienVal<(" + string_join(ts, ", ") + ")>")

# Value a non-exhaustive `case` chain falls back to: Rust's `None` cannot stand in for the arms' own
# type, so a Rust chain ends in a diverging `unreachable!()` the way the Go view already panics.
def xar_t12_case_fallback(lang: str) -> str:
    if al_equal(lang, "rust"):
        return "unreachable!(\"non-exhaustive case\")"
    else:
        return xar_lit_nil(lang)

# Record which typing names a Python view must import for one annotation: `Literal` for a singleton
# symbol union, `Annotated` for a refinement.
# local
def xar_t12_ty_flags(ty, stbl, mod_ctx, has_sym, has_ref):
    if al_truthy(xar_t12_sym_lit_p(ty)):
        return (True, has_ref)
    elif al_truthy(xar_t12_refine_p(ty, stbl, mod_ctx)):
        return (has_sym, True)
    elif (pairp(ty) and al_truthy(xar_proper_list_p(ty))):
        return xar_t12_ty_flags_list(tail(ty), stbl, mod_ctx, has_sym, has_ref)
    else:
        return (has_sym, has_ref)

# Fold the typing-import scan across a type expression's arguments.
def xar_t12_ty_flags_list(tys, stbl, mod_ctx, has_sym, has_ref):
    if (not pairp(tys)):
        return (has_sym, has_ref)
    else:
        s1, r1 = xar_t12_ty_flags(head(tys), stbl, mod_ctx, has_sym, has_ref)
        return xar_t12_ty_flags_list(tail(tys), stbl, mod_ctx, s1, r1)

# Annotated type positions of one declaration (parameter and field types, `-> R`, alias targets),
# the only places Wave-T12 types may appear, so a quoted value never triggers a typing import.
# local
def xar_t12_decl_tys(f, acc):
    hn = string_downcase(str(head(f)))
    if (al_equal(hn, "def") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun") or
        al_equal(hn, "defun-local")):
        return xar_t12_item_tys(xar_t12_sig_forms(f), acc)
    elif (al_equal(hn, "struct") or al_equal(hn, "defstruct")):
        if pairp(tail(tail(f))):
            return xar_t12_item_tys(tail(tail(f)), acc)
        else:
            return acc
    elif al_equal(hn, "data"):
        return xar_t12_variant_tys(tail(tail(f)), acc)
    elif (al_equal(hn, "lambda") or al_equal(hn, "bind")):
        if pairp(tail(f)):
            return xar_t12_item_tys([head(tail(f))], acc)
        else:
            return acc
    elif al_equal(hn, "type"):
        if (pairp(tail(f)) and pairp(tail(tail(f)))):
            return cons(head(tail(tail(f))), acc)
        else:
            return acc
    else:
        return acc

# Harvest the annotated type of each `(name Type)` item, descending one level into parameter and
# field lists while leaving a bare `(x)` or untyped binder alone.
def xar_t12_item_tys(items, acc):
    if (not pairp(items)):
        return acc
    elif (pairp(head(items)) and al_truthy(xar_proper_list_p(head(items)))):
        return xar_t12_item_tys(tail(items), xar_t12_item_tys(head(items), acc))
    elif (pairp(head(items)) and symbolp(head(head(items)))):
        return xar_t12_item_tys(tail(items), acc)
    else:
        return xar_t12_item_tys(tail(items), cons(head(items), acc))

# Harvest every `data` variant's field types.
def xar_t12_variant_tys(vars, acc):
    if (not pairp(vars)):
        return acc
    else:
        return xar_t12_variant_tys(tail(vars), (
            xar_t12_item_tys(tail(head(vars)), acc)
            if (pairp(head(vars)) and pairp(tail(head(vars))))
            else acc
        ))

# Walk every form for Wave-T12 annotations, so the Python view imports `Literal` and `Annotated`
# exactly when a singleton union or a refinement needs the name.
# local
def xar_t12_flags_loop(stk, stbl, has_sym, has_ref):
    if (not pairp(stk)):
        return (has_sym, has_ref)
    else:
        f = head(stk)
        rem = tail(stk)
        if (not pairp(f)):
            return xar_t12_flags_loop(rem, stbl, has_sym, has_ref)
        else:
            tys = (
                xar_t12_decl_tys(f, None)
                if (symbolp(head(f)) and (not (head(f) is None)) and (not al_eq(head(f), True)))
                else None
            )
            s1, r1 = xar_t12_ty_flags_list(tys, stbl, {}, has_sym, has_ref)
            return xar_t12_flags_loop(xar_push_list_rev(f, rem), stbl, s1, r1)

# Flag a program that annotates a singleton symbol union or a refinement anywhere, the two
# Wave-T12 shapes whose Python spelling needs a `typing` import.
def xar_t12_prescan_flags(forms, stbl):
    has_sym, has_ref = xar_t12_flags_loop([forms], stbl, None, None)
    s1 = (map_put(stbl, "__has_sym_lit", True) if al_truthy(has_sym) else stbl)
    if al_truthy(has_ref):
        return map_put(s1, "__has_refine", True)
    else:
        return s1

# True when any field in `fields` has a different lowercase key than `klow` that sanitizes to the same `kstem`.
def xar_t15_kstem_coll_p(fields, klow: str, kstem: str, kw) -> bool:
    if (not pairp(fields)):
        return None
    elif al_truthy((
        lambda k2:
            (
                al_bool((not al_equal(string_downcase(k2), klow))) and
                al_equal(xar_pascal_ident(al_sub(k2, 1, al_len(k2)), kw), kstem)
            )
    )(str(head(head(fields))))):
        return True
    else:
        return xar_t15_kstem_coll_p(tail(fields), klow, kstem, kw)

# Bind `match` pattern variables into `st`, using ADT variant field types when known and shadowing outer bindings.
def xar_t15_match_pat_st(pat, st):
    if (symbolp(pat) and (not (pat is None)) and (not al_eq(pat, True))):
        low = string_downcase(str(pat))
        if (al_equal(low, "_") or al_equal(low, "else")):
            return st
        else:
            return xar_t15_var(st, pat, None)
    elif (pairp(pat) and symbolp(head(pat)) and (not (head(pat) is None))):
        sig = xar_t15_find(st.get("registry"), "sig/", head(pat), st.get("scope"), st.get("imports"))
        return xar_t15_match_pat_fields(tail(pat), (head(tail(sig)) if al_truthy(sig) else None), st)
    else:
        return st

# Bind constructor pattern field variables to their variant field types (or nil when untyped/nested).
# local
def xar_t15_match_pat_fields(ps, ftys, st):
    if (not pairp(ps)):
        return st
    else:
        p = head(ps)
        ft = (head(ftys) if pairp(ftys) else None)
        return xar_t15_match_pat_fields(tail(ps), (tail(ftys) if pairp(ftys) else None), (
            xar_t15_var(st, p, ft)
            if (symbolp(p) and
                (not (p is None)) and
                (not al_eq(p, True)) and
                (not al_equal(string_downcase(str(p)), "_")))
            else xar_t15_match_pat_st(p, st)
        ))

