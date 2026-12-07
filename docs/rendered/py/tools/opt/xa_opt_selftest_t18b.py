# [Alien pure view (python) | 3 fns, 0 structs | 3 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)

# Check that the optimizer separates type positions, effect arguments and expression positions.
# local
# !caps: !io
def xao_st_t18b_shapes() -> bool:
    return xao_st_report(
        "t18b-effect-arguments-and-reservations",
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xao_thread_bad_head_p("pack-dyn")
                                            if al_truthy(xao_macro_reserved_p(sym("pack-dyn")))
                                            else None
                                        )
                                        if al_truthy(xao_type_expr_p_with(
                                            [sym("dyn"), [sym("store"), sym("!io"), [sym("="), [sym("item")], sym("i64")]]],
                                            None,
                                            True
                                        ))
                                        else None
                                    )
                                    if al_truthy(xao_opt_impl_form_p([sym("impl"), [sym("store"), sym("db"), [sym("!io"), sym("!fs")]]]))
                                    else None
                                )
                                if al_truthy(xao_opt_param_impl_form_p(
                                    [
                                        sym("impl"),
                                        [sym("s"), sym("!e"), sym(":where"), [sym("store"), sym("s"), sym("!e")]],
                                        [sym("store"), [sym("cached"), sym("s")], sym("!e")]
                                    ]
                                ))
                                else None
                            )
                            if al_truthy(xao_opt_trait_form_p(
                                [
                                    sym("trait"),
                                    [sym("store"), sym("s"), sym("!e")],
                                    [sym("fetch"), [[sym("x"), sym("s")]], sym("->"), sym("str"), sym("!e")]
                                ]
                            ))
                            else None
                        )
                        if (not al_truthy(xao_fn_hdr_valid_p([sym("lookup"), sym("a"), sym(":where"), [sym("store"), sym("a"), sym("!io"), sym("b")]])))
                        else None
                    )
                    if (not al_truthy(xao_fn_hdr_valid_p([sym("lookup"), sym("a"), sym(":where"), [sym("store"), sym("!io")]])))
                    else None
                )
                if al_truthy(xao_fn_hdr_valid_p([sym("lookup"), sym("a"), sym(":where"), [sym("store"), sym("a"), [sym("!io"), sym("!fs")]]]))
                else None
            )
            if al_truthy(xao_fn_hdr_valid_p([sym("lookup"), sym("a"), sym("!e"), sym(":where"), [sym("store"), sym("a"), sym("!e")]]))
            else None
        ),
        "effectful trait headers, dyn associated bindings, and reserved pack-dyn"
    )

# Exercise the ordinary program path: a pack's receiver optimizes, but its spec and impl bodies do not.
# local
# !caps: (!io !fs-ro !try)
def xao_st_t18b_opaque(laws) -> bool:
    return xao_st_t15_chk(
        "t18b-pack-rewrites-only-operand",
        ("(trait (store s !e) (fetch ((x s)) -> i64 !e))\n" + "(impl (store i64) (def fetch ((x i64)) -> i64 (fx+ 5 6)))\n" + "(impl (store str (!io !fs)) (def fetch ((x str)) -> i64 (!io !fs) (fx+ 7 8)))\n" + "(impl (a !e :where (store a !e)) (store (list a) !e) (def fetch ((x (list a))) -> i64 !e (fx+ 9 10)))\n" + "(def wrapped () -> (dyn store) (pack-dyn (store !pure) (fx+ 1 2)))\n"),
        ["(trait (store s !e)", "(fx+ 5 6)", "(fx+ 7 8)", "(fx+ 9 10)", "(pack-dyn (store !pure) 3)"],
        ["(fx+ 1 2)"],
        1,
        laws
    )

# Run both syntax and non-vacuous rewrite regressions for the T18B optimizer path.
# !caps: (!io !fs-ro !try)
def xao_st_test_t18b(laws) -> bool:
    return xao_all_pass(xao_st_t18b_shapes(), xao_st_t18b_opaque(laws))

