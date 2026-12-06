# [Alien pure view (python) | 26 fns, 0 structs | 15 effectful]
# effects: sys-exec=4
from __future__ import annotations
from typing import Annotated
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Byte-exact round-trip assertion: optimize `src` and require both the emitted program text to equal
# `expected-text` exactly and exactly `rc` verified def rewrites, so preservation and a fired optimization
# are proven in one check rather than separately.
# local
# !caps: !io
def xao_st_t12_roundtrip(name: str, src: str, expected_text: str, rc: int, laws) -> bool:
    pres = xao_parse_lisp(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, _dc, rcnt, vcnt, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
        out = xao_format_out(oforms)
        pass_ = (
            al_equal(out, expected_text) and
            (al_bool(al_num_eq(rcnt, rc)) and al_bool(al_num_eq(vcnt, rc)))
        )
        return xao_st_report(
            name,
            pass_,
            (out + " (rewritten=" + str(rcnt) + " verified=" + str(vcnt) + " expected-rewrites=" + str(rc) + ")")
        )

# Every needle must appear verbatim in the emitted text; used to pin exact annotation spellings without
# restating a whole program.
# local
def xao_st_t12_all_in_p(txt: str, needles: list[str]) -> bool:
    if (needles is None):
        return True
    elif al_truthy(xao_str_contains_p(txt, head(needles))):
        return xao_st_t12_all_in_p(txt, tail(needles))
    else:
        return None

# No needle may appear in the emitted text; used to pin spellings the optimizer must never introduce, such as a
# bare case key silently turned into a quoted one.
# local
def xao_st_t12_none_in_p(txt: str, needles: list[str]) -> bool:
    if (needles is None):
        return True
    elif al_truthy(xao_str_contains_p(txt, head(needles))):
        return None
    else:
        return xao_st_t12_none_in_p(txt, tail(needles))

# Spelling assertion over an optimized program: every `present` string must survive verbatim, no `absent`
# string may appear, and exactly `rc` defs must have been rewritten and verified.
# local
# !caps: !io
def xao_st_t12_text_check(name: str, src: str, present: list[str], absent: list[str], rc: int, laws) -> bool:
    pres = xao_parse_lisp(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, _dc, rcnt, vcnt, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
        out = xao_format_out(oforms)
        pass_ = (
            (
                (al_bool(al_num_eq(rcnt, rc)) and al_bool(al_num_eq(vcnt, rc)))
                if al_truthy(xao_st_t12_none_in_p(out, absent))
                else None
            )
            if al_truthy(xao_st_t12_all_in_p(out, present))
            else None
        )
        return xao_st_report(name, pass_, (out + " (rewritten=" + str(rcnt) + ")"))

# Source of the feature #4 round-trip program: singleton and union aliases, a mixed union, singleton struct and
# ADT fields, an exhaustive bare-key case, a singleton return type, and one foldable body elsewhere.
# local
def xao_st_t12_sym_src() -> str:
    return ("(type method (or 'get 'post 'put 'delete))\n" + "(type ok 'ok)\n" + "(type mixed (or 'ok str))\n" + "(struct resp (status 'ok) (code i64))\n" + "(data verb (getv (m 'get)) (postv (m 'post)))\n" + "(def code ((m method)) -> i64 (case m ((get) 200) ((post) (fx+ 200 1)) ((put) 200) ((delete) 204)))\n" + "(def ok1 ((x ok)) -> 'ok x)\n" + "(def mixed-id ((x mixed)) -> i64 (fx* (fx+ 1 2) 1))\n")

# Expected emission of the feature #4 program: every singleton type, union and case arm identical, with only the
# two foldable bodies rewritten.
# local
def xao_st_t12_sym_expected() -> str:
    return ("(type method (or 'get 'post 'put 'delete))\n\n" + "(type ok 'ok)\n\n" + "(type mixed (or 'ok str))\n\n" + "(struct resp (status 'ok) (code i64))\n\n" + "(data verb (getv (m 'get)) (postv (m 'post)))\n\n" + "(def code ((m method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n\n" + "(def ok1 ((x ok)) -> 'ok x)\n\n" + "(def mixed-id ((x mixed)) -> i64 3)\n")

# Feature #4 negatives: a singleton nested in a container, `'nil`, `'t`, a one-arm union and a duplicated union
# member are all malformed, so the def carrying one is kept verbatim while a sibling def still optimizes.
# local
# !caps: !io
def xao_st_t12_sym_negatives(laws) -> bool:
    return xao_all_pass(
        xao_st_check_prog(
            "t12-sym-nested-vec-kept",
            "(def f ((a (vec 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), [sym("vec"), [sym("quote"), sym("ok")]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-opt-kept",
            "(def f ((a (? 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), [sym("?"), [sym("quote"), sym("ok")]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-union-kept",
            "(def f ((a (vec (or 'get 'post)))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), [sym("vec"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-quoted-nil-t-kept",
            "(def f ((a 'nil)) -> i64 (fx+ 1 2)) (def h ((a 't)) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), [sym("quote"), None]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("a"), [sym("quote"), True]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-union-arity-dup-kept",
            "(def f ((a (or 'get))) -> i64 (fx+ 1 2)) (def h ((a (or 'get 'get))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), [sym("or"), [sym("quote"), sym("get")]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("a"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("get")]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        )
    )

# Feature #4 grammar acceptance at the type-expression level: singleton literals and closed or mixed unions are
# types in parameter, return and union positions only, and only a real non-`nil`, non-`t` symbol qualifies.
# local
# !caps: !io
def xao_st_t12_sym_grammar() -> bool:
    return xao_st_report(
        "t12-sym-type-grammar",
        (
            (
                (
                    (
                        (
                            (
                                al_bool((xao_type_expr_p_with([sym("quote"), None], None, True) is None)) and
                                (
                                    al_bool((xao_type_expr_p_with([sym("quote"), True], None, True) is None)) and
                                    (
                                        al_bool((xao_type_expr_p_with([sym("quote"), 3], None, True) is None)) and
                                        (
                                            al_bool((xao_type_expr_p_with([sym("quote"), "s"], None, True) is None)) and
                                            (
                                                al_bool((xao_type_expr_p_with([sym("quote"), [sym("a"), sym("b")]], None, True) is None)) and
                                                (
                                                    al_bool((xao_type_expr_p_with([sym("quote"), string_to_symbol("")], None, True) is None)) and
                                                    (
                                                        al_bool((xao_type_expr_p_with([sym("or"), [sym("quote"), sym("get")]], None, True) is None)) and
                                                        (
                                                            al_bool((xao_type_expr_p_with(
                                                                [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("get")]],
                                                                None,
                                                                True
                                                            ) is None)) and
                                                            (
                                                                al_bool((xao_type_expr_p_with([sym("vec"), [sym("quote"), sym("ok")]], None, True) is None)) and
                                                                (
                                                                    al_bool((xao_type_expr_p_with([sym("map"), sym("str"), [sym("quote"), sym("ok")]], None, True) is None)) and
                                                                    (
                                                                        al_bool((xao_type_expr_p_with([sym("?"), [sym("quote"), sym("ok")]], None, True) is None)) and
                                                                        (
                                                                            al_bool((xao_type_expr_p_with([sym("list"), [sym("quote"), sym("ok")]], None, True) is None)) and
                                                                            (
                                                                                al_bool((xao_type_expr_p_with(
                                                                                    [sym("vec"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]]],
                                                                                    None,
                                                                                    True
                                                                                ) is None)) and
                                                                                (
                                                                                    al_bool((xao_type_expr_p_with(
                                                                                        [sym("or"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]], sym("str")],
                                                                                        None,
                                                                                        True
                                                                                    ) is None)) and
                                                                                    (
                                                                                        al_bool((xao_type_expr_p_with(
                                                                                            [
                                                                                                sym("or"),
                                                                                                [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]],
                                                                                                [sym("quote"), sym("put")]
                                                                                            ],
                                                                                            None,
                                                                                            True
                                                                                        ) is None)) and
                                                                                        al_bool((xao_type_expr_p_with(
                                                                                            [
                                                                                                sym("or"),
                                                                                                [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]],
                                                                                                [sym("quote"), sym("get")]
                                                                                            ],
                                                                                            None,
                                                                                            True
                                                                                        ) is None))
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
                            if al_truthy(xao_type_expr_p_with([sym("or"), [sym("or"), sym("i64"), sym("str")], sym("bool")], None, None))
                            else None
                        )
                        if al_truthy(xao_type_expr_p_with([sym("or"), [sym("quote"), sym("ok")], sym("str")], None, None))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with(
                        [
                            sym("or"),
                            [sym("quote"), sym("get")],
                            [sym("quote"), sym("post")],
                            [sym("quote"), sym("put")],
                            [sym("quote"), sym("delete")]
                        ],
                        None,
                        None
                    ))
                    else None
                )
                if al_truthy(xao_type_expr_p_with(
                    [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]],
                    None,
                    None
                ))
                else None
            )
            if al_truthy(xao_type_expr_p_with([sym("quote"), sym("ok")], None, None))
            else None
        ),
        "singleton symbol types accepted in type positions, rejected nested and for non-symbol quotes"
    )

# Wave-T12 #4: singleton symbol literal types, closed and mixed unions, and `case` arms over them survive
# optimization untouched while unrelated bodies in the same source are still folded.
# !caps: !io
def xao_st_test_t12_symbol_types(laws) -> bool:
    return xao_all_pass(
        xao_st_t12_roundtrip("t12-sym-type-roundtrip", xao_st_t12_sym_src(), xao_st_t12_sym_expected(), 2, laws),
        xao_st_t12_text_check("t12-case-keys-bare-vs-quoted", "(def pick ((m sym)) -> i64 (case m ((get) (fx+ 100 1)) (('get) (fx+ 200 2)) ((post put) 3) (t (fx+ 0 0))))", ["(case m ((get) 101) (('get) 202) ((post put) 3) (t 0))"], ["(('get) 101)", "((get) 202)", "((quote get) 101)"], 1, laws),
        xao_st_t12_text_check("t12-case-arms-order-kept", "(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) (fx* 100 2)) ((post) 201) ((put) 200) ((delete) (fx+ 200 4))))", [
            "((m (or 'get 'post 'put 'delete)))",
            "(case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204))"
        ], ["((get post)", "((post) 200)"], 1, laws),
        xao_st_t12_sym_negatives(laws),
        xao_st_t12_sym_grammar()
    )

# Source of the feature #5 round-trip program: all six length-indexed families and their `!`-unique spellings
# carrying a symbolic length, a length-preserving return type, and two foldable bodies.
# local
def xao_st_t12_vlen_src() -> str:
    return ("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n" + "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n" + "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n" + "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n" + "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 (fx* (fx+ 1 2) 7))\n" + "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 (fx+ 10 0))\n")

# Expected emission of the feature #5 program: every symbolic length parameter still in its slot, never dropped
# and never erased to the unindexed form, with only the two foldable bodies rewritten.
# local
def xao_st_t12_vlen_expected() -> str:
    return ("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n\n" + "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n\n" + "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n\n" + "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n\n" + "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 21)\n\n" + "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 10)\n")

# Feature #5 negatives: a free length symbol and a binder used as both element type and length are malformed, so
# the def is kept verbatim; literal lengths and their existing bounds keep today's behaviour.
# local
# !caps: !io
def xao_st_t12_vlen_negatives(laws) -> bool:
    return xao_all_pass(
        xao_st_check_prog(
            "t12-vlen-free-symbol-kept",
            "(def f ((a (i64-vec m))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), [sym("i64-vec"), sym("m")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-vlen-elem-len-clash-kept",
            "(def (f n) ((a (vec n n))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    [sym("f"), sym("n")],
                    [[sym("a"), [sym("vec"), sym("n"), sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_report(
            "t12-vlen-literal-unchanged",
            (
                (
                    (
                        (
                            al_bool((xao_type_expr_p_with([sym("i64-vec"), 1048577], None, True) is None)) and
                            (
                                al_bool((xao_type_expr_p_with([sym("i64-vec"), -1], None, True) is None)) and
                                al_bool((xao_type_expr_p_with([sym("i64-vec"), f64("4.0")], None, True) is None))
                            )
                        )
                        if al_truthy(xao_type_expr_p_with([sym("vec"), sym("i64"), 4], None, None))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with([sym("i64-vec"), 1048576], None, None))
                    else None
                )
                if al_truthy(xao_type_expr_p_with([sym("i64-vec"), 0], None, None))
                else None
            ),
            "literal length indexes and their 0..1048576 bound unchanged"
        )
    )

# Wave-T12 #5: a symbolic length parameter bound by a generic header is accepted in every length-indexed family
# and preserved exactly, while a free or doubly-bound symbol still fails closed.
# !caps: !io
def xao_st_test_t12_length_vars(laws) -> bool:
    tp_n = map_put(map_put({}, "n", True), "e", True)
    return xao_all_pass(
        xao_st_t12_roundtrip("t12-vlen-roundtrip", xao_st_t12_vlen_src(), xao_st_t12_vlen_expected(), 2, laws),
        xao_st_report(
            "t12-vlen-grammar",
            (
                xao_proper_list_all_p(
                    [
                        [sym("i64-vec"), sym("m")],
                        [sym("f64-vec"), sym("m")],
                        [sym("vec"), sym("i64"), sym("m")],
                        [sym("!vec"), sym("i64"), sym("m")],
                        [sym("vec"), sym("n"), sym("n")],
                        [sym("vec"), sym("e"), sym("e")]
                    ],
                    (lambda ty: al_bool((xao_type_expr_p_with(ty, tp_n, True) is None)))
                )
                if al_truthy(xao_proper_list_all_p(
                    [
                        [sym("i64-vec"), sym("n")],
                        [sym("!i64-vec"), sym("n")],
                        [sym("f64-vec"), sym("n")],
                        [sym("!f64-vec"), sym("n")],
                        [sym("f32-vec"), sym("n")],
                        [sym("!f32-vec"), sym("n")],
                        [sym("i32-vec"), sym("n")],
                        [sym("!i32-vec"), sym("n")],
                        [sym("u8-vec"), sym("n")],
                        [sym("!u8-vec"), sym("n")],
                        [sym("vec"), sym("i64"), sym("n")],
                        [sym("vec"), sym("e"), sym("n")],
                        [sym("!vec"), sym("i64"), sym("n")]
                    ],
                    (lambda ty: xao_type_expr_p_with(ty, tp_n, None))
                ))
                else None
            ),
            "symbolic lengths accepted only for header-bound binders, never free, never dual-purpose"
        ),
        xao_st_t12_vlen_negatives(laws)
    )

# Source of the feature #6 round-trip program: single and multi-predicate refined aliases, a chained alias, a
# refined string alias, refined struct and ADT fields, an inline refined field, and one foldable body.
# local
def xao_st_t12_refine_src() -> str:
    return ("(type port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(type port2 (i64 p (>= p 1) (<= p 65535)))\n" + "(type privport (port p (<= p 1023)))\n" + "(type nonemptystr (str s (> (string-length s) 0)))\n" + "(struct endpoint (host nonemptystr) (port port))\n" + "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n" + "(data bounds (range (lo port) (hi port)))\n" + "(def usei ((x i64) (y i64)) -> i64 (fx* (fx+ 1 2) x))\n")

# Expected emission of the feature #6 program: every predicate kept in its original order and shape, the
# multi-predicate list never folded into a different form, with only the foldable body rewritten.
# local
def xao_st_t12_refine_expected() -> str:
    return ("(type port (i64 p (and (>= p 1) (<= p 65535))))\n\n" + "(type port2 (i64 p (>= p 1) (<= p 65535)))\n\n" + "(type privport (port p (<= p 1023)))\n\n" + "(type nonemptystr (str s (> (string-length s) 0)))\n\n" + "(struct endpoint (host nonemptystr) (port port))\n\n" + "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n\n" + "(data bounds (range (lo port) (hi port)))\n\n" + "(def usei ((x i64) (y i64)) -> i64 (fx* 3 x))\n")

# Feature #6 negatives: a predicate-less alias and an alias cycle are malformed declarations, so the whole
# program is kept verbatim, and a refined alias nested in a container still fails closed per def.
# local
# !caps: !io
def xao_st_t12_refine_negatives(laws) -> bool:
    return xao_all_pass(
        xao_st_check_prog(
            "t12-refine-zero-pred-kept",
            "(type bad (i64 p)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [sym("type"), sym("bad"), [sym("i64"), sym("p")]],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3, 4]]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-alias-cycle-kept",
            "(type a (b p (>= p 1))) (type b (a p (>= p 2))) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [sym("type"), sym("a"), [sym("b"), sym("p"), [sym(">="), sym("p"), 1]]],
                [sym("type"), sym("b"), [sym("a"), sym("p"), [sym(">="), sym("p"), 2]]],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3, 4]]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-nested-kept",
            "(type port (i64 p (>= p 1))) (def f ((a (? port))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [sym("type"), sym("port"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1]]],
                [
                    sym("def"),
                    sym("f"),
                    [[sym("a"), [sym("?"), sym("port")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        )
    )

# Wave-T12 #6: refinement type aliases and inline refined struct or ADT fields are accepted and emitted back with
# every predicate intact, while the existing inline parameter and return refinements keep working as before.
# !caps: !io
def xao_st_test_t12_refinements(laws) -> bool:
    return xao_all_pass(
        xao_st_t12_roundtrip("t12-refine-roundtrip", xao_st_t12_refine_src(), xao_st_t12_refine_expected(), 1, laws),
        xao_st_t12_text_check("t12-refine-inline-param-unchanged", "(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ (fx* 2 3) x))", ["(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ 6 x))"], None, 1, laws),
        xao_st_report(
            "t12-refine-grammar",
            (
                (
                    (
                        (
                            (
                                al_bool((xao_type_expr_p_with([sym("i64"), sym("p")], None, True) is None)) and
                                (
                                    al_bool((xao_type_expr_p_with([sym("i64"), sym("i64"), [sym(">="), sym("i64"), 1]], None, True) is None)) and
                                    (
                                        al_bool((xao_type_expr_p_with([sym("i64"), True, [sym(">="), True, 1]], None, True) is None)) and
                                        (
                                            al_bool((xao_type_expr_p_with([sym("i64"), sym("p"), 7], None, True) is None)) and
                                            (
                                                al_bool((xao_type_expr_p_with([sym("?"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1]]], None, True) is None)) and
                                                al_bool((xao_type_expr_p_with([sym("vec"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1]]], None, True) is None))
                                            )
                                        )
                                    )
                                )
                            )
                            if al_truthy(xao_type_expr_p_with(
                                [sym("str"), sym("s"), [sym(">"), [sym("string-length"), sym("s")], 0]],
                                None,
                                None
                            ))
                            else None
                        )
                        if al_truthy(xao_type_expr_p_with(
                            [sym("i64"), sym("p"), [sym(">="), sym("p"), 1], [sym("<="), sym("p"), 65535]],
                            None,
                            None
                        ))
                        else None
                    )
                    if al_truthy(xao_type_expr_p_with(
                        [sym("i64"), sym("p"), [sym("and"), [sym(">="), sym("p"), 1], [sym("<="), sym("p"), 65535]]],
                        None,
                        None
                    ))
                    else None
                )
                if al_truthy(xao_type_expr_p_with([sym("i64"), sym("p"), [sym(">="), sym("p"), 1]], None, None))
                else None
            ),
            "refinement shapes accepted in declaration positions, rejected nested and without a predicate"
        ),
        xao_st_t12_refine_negatives(laws)
    )

# Wave-T12 adversarial review regressions: every finding of the independent audit of the first T12 commit is
# pinned here, so an accepted new form can never reopen an `int`/`num` fail-closed guard, fabricate a struct
# accessor name, widen the refinement reading, or bypass the nested-singleton rejection in return position.
# !caps: !io
def xao_st_test_t12_review(laws) -> bool:
    return xao_all_pass(
        xao_st_check_prog(
            "t12-refine-int-num-fail-closed",
            "(type PosInt (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def g ((x PosInt)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [sym("type"), sym("posint"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0]]],
                [
                    sym("def"),
                    sym("f"),
                    [[sym("x"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx*"), [sym("fx+"), sym("x"), 1], 8]
                ],
                [
                    sym("def"),
                    sym("g"),
                    [[sym("x"), sym("posint")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx*"), [sym("fx+"), sym("x"), 1], 8]
                ],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fxshl"), [sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_report(
            "t12-declared-kind-through-refinement",
            (
                al_eq(xao_declared_type_kind([sym("int"), sym("p"), [sym(">="), sym("p"), 0]]), sym("exact-int")) and
                (
                    al_eq(xao_declared_type_kind([sym("integer"), sym("p"), [sym(">="), sym("p"), 0]]), sym("exact-int")) and
                    (
                        al_eq(xao_declared_type_kind([sym("num"), sym("p"), [sym(">="), sym("p"), 0]]), sym("num")) and
                        (
                            al_eq(xao_declared_type_kind([sym("number"), sym("p"), [sym(">="), sym("p"), 0]]), sym("num")) and
                            (
                                al_bool((xao_declared_type_kind([sym("i64"), sym("p"), [sym(">="), sym("p"), 0]]) is None)) and
                                (
                                    al_eq(xao_declared_type_kind_al(sym("myint"), map_put({}, "myint", [sym("alias"), None, sym("int")])), sym("exact-int")) and
                                    al_bool((xao_declared_type_kind_al(sym("myi64"), map_put({}, "myi64", [sym("alias"), None, sym("i64")])) is None))
                                )
                            )
                        )
                    )
                )
            ),
            "int and num keep their fail-closed kind through a refinement base and through a declared alias"
        ),
        xao_st_check_prog(
            "t12-struct-alias-accessor-not-total",
            "(type Port (i64 p (>= p 1))) (struct S (p Port)) (def bad () (if s-port 1 1)) (def real () (if s-p 1 1))",
            [
                [sym("type"), sym("port"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1]]],
                [sym("struct"), sym("s"), [sym("p"), sym("port")]],
                [sym("def"), sym("bad"), None, [sym("if"), sym("s-port"), 1, 1]],
                [sym("def"), sym("real"), None, 1]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-head-not-an-expression",
            "(def g1 ((x (MyType a (!vec i64)))) -> i64 (fx+ 1 2)) (def g2 ((x (if p (> p 0)))) -> i64 (fx+ 1 2)) (def g3 ((x (fx+ p (> p 0)))) -> i64 (fx+ 1 2)) (def g4 ((x i64)) -> i64 (fx+ 3 4))",
            [
                [
                    sym("def"),
                    sym("g1"),
                    [[sym("x"), [sym("mytype"), sym("a"), [sym("!vec"), sym("i64")]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    sym("g2"),
                    [[sym("x"), [sym("if"), sym("p"), [sym(">"), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    sym("g3"),
                    [[sym("x"), [sym("fx+"), sym("p"), [sym(">"), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [sym("def"), sym("g4"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-in-return-kept",
            "(def r1 ((x i64)) -> (vec (or 'get 'post)) (fx+ 1 2)) (def r2 ((x i64)) -> (i64-vec 'ok) (fx+ 1 2)) (def ok1 ((x i64)) -> (or 'get 'post) (fx+ 1 2)) (def ok2 ((x i64)) -> (i64 (> result 0)) (fx+ 1 2))",
            [
                [
                    sym("def"),
                    sym("r1"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("vec"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]]],
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    sym("r2"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("i64-vec"), [sym("quote"), sym("ok")]],
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    sym("ok1"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]],
                    3
                ],
                [
                    sym("def"),
                    sym("ok2"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("i64"), [sym(">"), sym("result"), 0]],
                    3
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-container-base-accepted",
            "(type NonEmptyList (list xs (> (len xs) 0))) (type NonEmptyIVec (i64-vec v (> (i64-vec-len v) 0))) (def use ((x i64)) -> i64 (fx* (fx+ 1 2) x))",
            [
                [sym("type"), sym("nonemptylist"), [sym("list"), sym("xs"), [sym(">"), [sym("len"), sym("xs")], 0]]],
                [
                    sym("type"),
                    sym("nonemptyivec"),
                    [sym("i64-vec"), sym("v"), [sym(">"), [sym("i64-vec-len"), sym("v")], 0]]
                ],
                [sym("def"), sym("use"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx*"), 3, sym("x")]]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-vlen-elem-clash-kept",
            "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2)) (def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2)) (def (h N) ((a (i64-vec N)) (b (map str N))) -> i64 (fx+ 1 2)) (def (i N) ((a (i64-vec N)) (b (fn (N) i64))) -> i64 (fx+ 1 2)) (def (j N) ((a (i64-vec N))) -> N (fx+ 1 2)) (def (k N) ((a (i64-vec N))) -> i64 (fx+ 1 2))",
            [
                [
                    sym("def"),
                    [sym("f"), sym("n")],
                    [[sym("a"), [sym("i64-vec"), sym("n")]], [sym("b"), sym("n")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    [sym("g"), sym("n")],
                    [[sym("a"), [sym("vec"), [sym("list"), sym("n")], sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    [sym("h"), sym("n")],
                    [[sym("a"), [sym("i64-vec"), sym("n")]], [sym("b"), [sym("map"), sym("str"), sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    [sym("i"), sym("n")],
                    [[sym("a"), [sym("i64-vec"), sym("n")]], [sym("b"), [sym("fn"), [sym("n")], sym("i64")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    [sym("j"), sym("n")],
                    [[sym("a"), [sym("i64-vec"), sym("n")]]],
                    sym("->"),
                    sym("n"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    [sym("k"), sym("n")],
                    [[sym("a"), [sym("i64-vec"), sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    3
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-vlen-clash-through-alias-kept",
            "(type (VN k) (i64-vec k)) (def (o N) ((a (VN N)) (b N)) -> i64 (fx+ 1 2)) (def (p N) ((a (VN N)) (b (VN N))) -> i64 (fx+ 1 2))",
            [
                [sym("type"), [sym("vn"), sym("k")], [sym("i64-vec"), sym("k")]],
                [
                    sym("def"),
                    [sym("o"), sym("n")],
                    [[sym("a"), [sym("vn"), sym("n")]], [sym("b"), sym("n")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    [sym("p"), sym("n")],
                    [[sym("a"), [sym("vn"), sym("n")]], [sym("b"), [sym("vn"), sym("n")]]],
                    sym("->"),
                    sym("i64"),
                    3
                ]
            ],
            laws
        ),
        xao_st_test_t12_binder_shadow(laws)
    )

# Merge-review Tools-MEDIUM-2: the reader folds symbol case, so `(type P (int p (>= p 0)))` writes a refinement
# whose binder IS the alias being declared. That spelling is legal (the binder shadows the alias inside the
# predicate), and misreading it as a malformed applied type used to make alien-opt a whole-program no-op. Pinned
# here with the shadowing rules it must NOT relax and with the per-def `int` protection it must NOT lose.
# local
# !caps: !io
def xao_st_test_t12_binder_shadow(laws) -> bool:
    return xao_all_pass(
        xao_st_check_prog(
            "t12-refine-binder-shadows-own-alias",
            "(type P (int p (>= p 0))) (def g ((x P)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [sym("type"), sym("p"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0]]],
                [
                    sym("def"),
                    sym("g"),
                    [[sym("x"), sym("p")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx*"), [sym("fx+"), sym("x"), 1], 8]
                ],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fxshl"), [sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-shadows-own-alias-in-module",
            "(module m (export P) (type P (i64 p (>= p 1))) (def pid ((x P)) -> i64 (fx* (fx+ x 1) 8))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [
                    sym("module"),
                    sym("m"),
                    [sym("export"), sym("p")],
                    [sym("type"), sym("p"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1]]],
                    [
                        sym("def"),
                        sym("pid"),
                        [[sym("x"), sym("p")]],
                        sym("->"),
                        sym("i64"),
                        [sym("fxshl"), [sym("fx+"), sym("x"), 1], 3]
                    ]
                ],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fxshl"), [sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-inline-binder-shadow-kept",
            "(type P (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [sym("type"), sym("p"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0]]],
                [
                    sym("def"),
                    sym("f"),
                    [[sym("x"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx*"), [sym("fx+"), sym("x"), 1], 8]
                ],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fxshl"), [sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-shadows-other-decl-kept",
            "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [sym("struct"), sym("foo"), [sym("a"), sym("i64")]],
                [sym("type"), sym("bad"), [sym("i64"), sym("foo"), [sym(">"), sym("foo"), 0]]],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx*"), [sym("fx+"), sym("x"), 1], 8]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-self-base-kept",
            "(type P (P p (> p 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [sym("type"), sym("p"), [sym("p"), sym("p"), [sym(">"), sym("p"), 0]]],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx*"), [sym("fx+"), sym("x"), 1], 8]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t14-refine-per-decl-binder-scoping",
            "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def h ((x P) (y Q)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [sym("type"), sym("p"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1]]],
                [sym("type"), sym("q"), [sym("i64"), sym("p"), [sym("<="), sym("p"), 10]]],
                [
                    sym("def"),
                    sym("h"),
                    [[sym("x"), sym("p")], [sym("y"), sym("q")]],
                    sym("->"),
                    sym("i64"),
                    [sym("fxshl"), [sym("fx+"), sym("x"), 1], 3]
                ]
            ],
            laws
        )
    )

# Compare optimized forms under a law set that includes TRUSTED custom laws, where the verified count is the
# custom marker rather than the rewrite count, so the plain program assertion cannot be used.
# local
# !caps: !io
def xao_st_t12_prog_laws(name: str, src: str, expected: str, laws) -> bool:
    pres = xao_parse_lisp(src)
    if (head(pres) is None):
        return xao_st_report(name, None, tail(pres))
    else:
        oforms, _d, _r, _v, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
        out = xao_format_out(oforms)
        return xao_st_report(name, al_equal(out, expected), (out + " (expected " + expected + ")"))

# The built-in law set plus one trusted custom strength-reduction law: a custom law is NOT blocked by a merely
# non-integer operand, so it is the sharpest probe that an `int`/`num` taint really reached the operand.
# local
def xao_st_t12_custom_laws(laws):
    r = xao_parse_law_forms([[sym("law"), sym("t12-shr"), [sym("x")], [sym("fx*"), sym("x"), 8], [sym("fxshl"), sym("x"), 3]]])
    if (head(r) is None):
        return laws
    else:
        return xao_append_fast(laws, tail(r))

# Compile and run the original and the optimized program and require identical exit status and output. A rewrite
# that erased a runtime trap would show up here as a passing optimized binary against a trapping original.
# local
# !caps: (!io !fs !exec !try)
def xao_st_t12_live_parity(name: str, src: str, laws, tmp_dir) -> bool:
    comp = xao_resolve_compiler()
    if (comp is None):
        return xao_st_report(name, None, "alien-compiler binary not found")
    else:
        op = xao_path_join(tmp_dir, (name + "-o.aln"))
        np = xao_path_join(tmp_dir, (name + "-n.aln"))
        ob = xao_path_join(tmp_dir, (name + "-o.elf"))
        nb = xao_path_join(tmp_dir, (name + "-n.elf"))
        pres = xao_parse_lisp(src)
        if (head(pres) is None):
            return xao_st_report(name, None, tail(pres))
        else:
            oforms, _d, _r, _v, _on, _nn = xao_optimize_program(tail(pres), laws, 4, 250)
            write_file(op, src)
            write_file(np, xao_format_out(oforms))
            c1 = sys_exec(
                [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob],
                ""
            )
            c2 = sys_exec(
                [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", np, "--out-elf", nb],
                ""
            )
            if ((not al_num_eq(head(c1), 0)) or (not al_num_eq(head(c2), 0))):
                return xao_st_report(name, None, ("compile failed rc1=" + str(head(c1)) + " rc2=" + str(head(c2))))
            else:
                r1 = sys_exec([ob], "")
                r2 = sys_exec([nb], "")
                return xao_st_report(
                    name,
                    (al_bool(al_num_eq(head(r1), head(r2))) and al_equal(nth(1, r1), nth(1, r2))),
                    ("orig rc=" + str(head(r1)) + " vs opt rc=" + str(head(r2)) + " stdout " + ("EXACT" if al_equal(nth(1, r1), nth(1, r2)) else "MISMATCH"))
                )

# Build a closed singleton symbol union of `n` distinct arms, for the Wave-T12 512-arm cap check.
# local
def xao_st_t12_sym_union(n: int, acc):
    if (n <= 0):
        return cons(sym("or"), acc)
    else:
        return xao_st_t12_sym_union(al_wrap((n - 1)), cons([sym("quote"), string_to_symbol(("s" + str(n)))], acc))

# Build a refinement over `i64` carrying `n` predicates, for the Wave-T12 64-predicate cap check.
# local
def xao_st_t12_refine_of(n: int, acc):
    if (n <= 0):
        return cons(sym("i64"), cons(sym("p"), acc))
    else:
        return xao_st_t12_refine_of(al_wrap((n - 1)), cons([sym(">"), sym("p"), n], acc))

# Second-review regressions: an `int`/`num` reached through a plain, refined or GENERIC alias in a return type,
# struct field, ADT field or parameter must keep its fail-closed taint even against a trusted custom law, and a
# type form alien-opt cannot fully classify must leave its def verbatim instead of exposing it to any law.
# !caps: (!io !fs !exec !try)
def xao_st_test_t12_review_b(laws, tmp_dir) -> bool:
    claws = xao_st_t12_custom_laws(laws)
    return xao_all_pass(
        xao_st_t12_prog_laws("t12-alias-num-return-taint", "(type MyNum num) (def gn () -> MyNum (f64/ 0.0 0.0)) (def f () (fx* (gn) 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", ("(type mynum num)\n\n(def gn nil -> mynum (f64/ 0.0 0.0))\n\n" + "(def f nil (fx* (gn) 8))\n\n(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_t12_prog_laws("t12-generic-alias-param-taint", "(type (Id a) a) (def f ((x (Id num))) (fx* x 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", ("(type (id a) a)\n\n(def f ((x (id num))) (fx* x 8))\n\n" + "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_t12_prog_laws("t12-refined-alias-field-taint", "(type PosInt (int p (>= p 0))) (type PosNum (num p (>= p 0))) (struct S (v PosInt)) (data D (A (n PosNum))) (def r1 () -> PosInt 5) (def u1 ((s S)) (fx* (s-v s) 8)) (def u2 ((d D)) (fx* (a-n d) 8)) (def u3 () (fx* (r1) 8))", ("(type posint (int p (>= p 0)))\n\n(type posnum (num p (>= p 0)))\n\n" + "(struct s (v posint))\n\n(data d (a (n posnum)))\n\n(def r1 nil -> posint 5)\n\n" + "(def u1 ((s s)) (fx* (s-v s) 8))\n\n(def u2 ((d d)) (fx* (a-n d) 8))\n\n" + "(def u3 nil (fx* (r1) 8))\n"), claws),
        xao_st_t12_prog_laws("t12-unclassified-type-exempt-from-custom-laws", "(def u1 ((x (UndefBase p (>= p 0)))) -> i64 (fx* x 8)) (def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", ("(def u1 ((x (undefbase p (>= p 0)))) -> i64 (fx* x 8))\n\n" + "(def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8))\n\n" + "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_t12_prog_laws("t12-nested-symbolic-length-kept", "(def (f N) ((a (list (i64-vec N))) (x i64)) -> i64 (fx* x 8)) (def (g N) ((a (i64-vec N)) (x i64)) -> i64 (fx* x 8)) (def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fx* x 8))", ("(def (f n) ((a (list (i64-vec n))) (x i64)) -> i64 (fx* x 8))\n\n" + "(def (g n) ((a (i64-vec n)) (x i64)) -> i64 (fxshl x 3))\n\n" + "(def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fxshl x 3))\n"), claws),
        xao_st_check_prog(
            "t12-refine-binder-must-be-fresh",
            "(type Bad (i64 _ (> _ 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
            [
                [sym("type"), sym("bad"), [sym("i64"), sym("_"), [sym(">"), sym("_"), 0]]],
                [sym("def"), sym("ok"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3, 4]]
            ],
            laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-not-a-type-name",
            "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
            [
                [sym("struct"), sym("foo"), [sym("a"), sym("i64")]],
                [sym("type"), sym("bad"), [sym("i64"), sym("foo"), [sym(">"), sym("foo"), 0]]],
                [sym("def"), sym("ok"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3, 4]]
            ],
            laws
        ),
        xao_st_t12_prog_laws("t12-inline-refinement-type-kept", "(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8)) (def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8)) (def b1 ((x i64 (> x 0))) -> i64 (fx* x 8)) (def b2 ((x i64)) -> (i64 (> result 0)) (fx* x 8))", ("(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8))\n\n" + "(def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8))\n\n" + "(def b1 ((x i64 (> x 0))) -> i64 (fxshl x 3))\n\n" + "(def b2 ((x i64)) -> (i64 (> result 0)) (fxshl x 3))\n"), claws),
        xao_st_report(
            "t12-grammar-caps",
            (
                (
                    (
                        al_bool((xao_type_expr_p_with(xao_st_t12_refine_of(65, None), None, True) is None))
                        if al_truthy(xao_type_expr_p_with(xao_st_t12_refine_of(64, None), None, None))
                        else None
                    )
                    if (xao_type_expr_p_with(xao_st_t12_sym_union(513, None), None, True) is None)
                    else None
                )
                if al_truthy(xao_type_expr_p_with(xao_st_t12_sym_union(512, None), None, None))
                else None
            ),
            "closed symbol union capped at 512 arms, refinement capped at 64 predicates"
        ),
        xao_st_t12_live_parity("t12-live-alias-int-return", ("(type MyNum i64)\n" + "(def gn () -> MyNum 7)\n" + "(def f () (let ((y (gn))) (- (+ y 1) (+ y 1))))\n" + "(def xa-cli-main () !io (print (f)) 0)\n"), (
            lambda r:
                (laws if (head(r) is None) else xao_append_fast(laws, tail(r)))
        )(xao_parse_law_forms(
                [
                    [
                        sym("law"),
                        sym("t12-sub-self"),
                        [sym("x")],
                        [sym("-"), [sym("+"), sym("x"), 1], [sym("+"), sym("x"), 1]],
                        0
                    ]
                ]
            )), tmp_dir),
        xao_st_t12_live_parity("t12-live-generic-alias-param", ("(type (Id a) a)\n" + "(def f ((x (Id i64))) (- (+ x 1) (+ x 1)))\n" + "(def xa-cli-main () !io (print (f 7)) 0)\n"), (
            lambda r:
                (laws if (head(r) is None) else xao_append_fast(laws, tail(r)))
        )(xao_parse_law_forms(
                [
                    [
                        sym("law"),
                        sym("t12-sub-self"),
                        [sym("x")],
                        [sym("-"), [sym("+"), sym("x"), 1], [sym("+"), sym("x"), 1]],
                        0
                    ]
                ]
            )), tmp_dir)
    )

# Wave-T12 acceptance and preservation gate: alien-opt must never corrupt the three new surface forms while it
# keeps optimizing the rest of the same program.
# !caps: (!io !fs !exec !try)
def xao_st_test_t12(laws, tmp_dir) -> bool:
    return xao_all_pass(
        xao_st_test_t12_symbol_types(laws),
        xao_st_test_t12_length_vars(laws),
        xao_st_test_t12_refinements(laws),
        xao_st_test_t12_review(laws),
        xao_st_test_t12_review_b(laws, tmp_dir)
    )

