# [Alien pure view (python) | 6 fns, 0 structs | 4 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Build a depth-9 nested linear length expression `(+ 1 (+ 1 ...))` to verify the depth-8 parse budget.
# local
def xao_st_t21_deep_len(d: int):
    if (d <= 0):
        return sym("n")
    else:
        return [sym("+"), 1, xao_st_t21_deep_len(al_wrap((d - 1)))]

# Build a 9-variable map `v1..v9` to verify the 8-distinct-variable length budget.
# local
def xao_st_t21_nine_tpset():
    return map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put({}, "v1", True), "v2", True), "v3", True), "v4", True), "v5", True), "v6", True), "v7", True), "v8", True), "v9", True)

# Verify linear length grammar acceptance across all six families, `!`/`&`, `(? ...)`, `fn`, and return splitting.
# local
# !caps: !io
def xao_st_t21_len_grammar_ok() -> bool:
    tp = map_put(map_put({}, "m", True), "n", True)
    tp9 = xao_st_t21_nine_tpset()
    ok_pos = xao_proper_list_all_p(
        [
            [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
            [sym("!vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
            [sym("&vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
            [sym("i64-vec"), [sym("+"), sym("m"), 1]],
            [sym("!i64-vec"), [sym("-"), sym("m"), 1]],
            [sym("&i64-vec"), [sym("*"), 2, sym("n")]],
            [sym("f64-vec"), [sym("*"), sym("n"), 3]],
            [sym("!f64-vec"), [sym("+"), 1, [sym("*"), 2, sym("n")]]],
            [sym("&f64-vec"), [sym("-"), [sym("+"), sym("m"), sym("n")], 1]],
            [sym("f32-vec"), [sym("+"), sym("m"), sym("n"), 1, 2, 3, 4, 5, 6]],
            [sym("!f32-vec"), [sym("*"), 0, sym("n")]],
            [sym("&f32-vec"), [sym("*"), 1048576, sym("n")]],
            [sym("i32-vec"), [sym("-"), [sym("+"), 1048576, sym("n")], 1048576]],
            [sym("!i32-vec"), [sym("+"), sym("m"), sym("n")]],
            [sym("&i32-vec"), [sym("-"), sym("m"), sym("n")]],
            [sym("u8-vec"), [sym("+"), [sym("*"), 2, sym("m")], [sym("*"), 3, sym("n")]]],
            [sym("!u8-vec"), [sym("+"), 1, sym("n")]],
            [sym("&u8-vec"), [sym("+"), sym("m"), 0]],
            [sym("?"), [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]],
            [sym("?"), [sym("f64-vec"), [sym("-"), sym("n"), 1]]],
            [
                sym("fn"),
                [[sym("vec"), sym("i64"), sym("m")], [sym("vec"), sym("i64"), sym("n")]],
                [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]
            ],
            [sym("record"), [sym(":v"), [sym("vec"), sym("i64"), sym("n")]], [sym(":w"), [sym("f64-vec"), 4]]]
        ],
        (lambda ty: xao_type_expr_p_with(ty, tp, None))
    )
    ok_8v = xao_type_expr_p_with(
        [
            sym("vec"),
            sym("i64"),
            [sym("+"), sym("v1"), sym("v2"), sym("v3"), sym("v4"), sym("v5"), sym("v6"), sym("v7"), sym("v8")]
        ],
        tp9,
        None
    )
    ok_9term = xao_type_expr_p_with(
        [
            sym("vec"),
            sym("i64"),
            [
                sym("+"),
                1,
                [sym("+"), sym("v1"), sym("v2"), sym("v3"), sym("v4"), sym("v5"), sym("v6"), sym("v7"), sym("v8")]
            ]
        ],
        tp9,
        None
    )
    ok_ret_nosplit = (
        al_equal(xao_split_ret_refinement_with([sym("f64-vec"), [sym("+"), sym("m"), sym("n")]], tp), cons([sym("f64-vec"), [sym("+"), sym("m"), sym("n")]], None)) and
        (
            al_equal(xao_split_ret_refinement_with([sym("!i64-vec"), [sym("-"), sym("n"), 1]], tp), cons([sym("!i64-vec"), [sym("-"), sym("n"), 1]], None)) and
            al_equal(xao_split_ret_refinement_with(
                [
                    [sym("f64-vec"), [sym("+"), sym("m"), sym("n")]],
                    [sym(">"), [sym("f64-vec-len"), sym("result")], 0]
                ],
                tp
            ), cons(
                [sym("f64-vec"), [sym("+"), sym("m"), sym("n")]],
                [sym(">"), [sym("f64-vec-len"), sym("result")], 0]
            ))
        )
    )
    return xao_st_report(
        "t21c-len-grammar-accept",
        (
            ((ok_ret_nosplit if al_truthy(ok_9term) else None) if al_truthy(ok_8v) else None)
            if al_truthy(ok_pos)
            else None
        ),
        "compound linear lengths across six families, !/&, (? ...), fn, 8 vars, 9-term sum, and return split"
    )

# Verify linear length grammar rejections: C1 negative const, C2 nonlinear, C7 budgets/overflow, C8 ops, C9 record field.
# local
# !caps: !io
def xao_st_t21_len_grammar_rej() -> bool:
    tp = map_put(map_put({}, "m", True), "n", True)
    tp9 = xao_st_t21_nine_tpset()
    ok_neg = xao_proper_list_all_p(
        [
            [sym("vec"), sym("i64"), [sym("-"), 2, 5]],
            [sym("f64-vec"), [sym("-"), 0, 1]],
            [sym("vec"), sym("i64"), [sym("*"), sym("m"), sym("n")]],
            [sym("f64-vec"), [sym("*"), [sym("+"), sym("m"), 1], [sym("+"), sym("n"), 1]]],
            [sym("vec"), sym("i64"), [sym("/"), sym("n"), 2]],
            [sym("vec"), sym("i64"), [sym("mod"), sym("n"), 2]],
            [sym("vec"), sym("i64"), [sym("+"), sym("n")]],
            [sym("vec"), sym("i64"), [sym("+"), 1, 2, 3, 4, 5, 6, 7, 8, 9]],
            [sym("vec"), sym("i64"), [sym("-"), sym("n")]],
            [sym("vec"), sym("i64"), [sym("-"), sym("m"), sym("n"), 1]],
            [sym("vec"), sym("i64"), [sym("*"), -1, sym("n")]],
            [sym("vec"), sym("i64"), [sym("*"), 1048577, sym("n")]],
            [sym("vec"), sym("i64"), [sym("*"), 1048576, [sym("*"), 2, sym("n")]]],
            [sym("vec"), sym("i64"), [sym("+"), 1048576, 1]],
            [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("k")]],
            [sym("vec"), sym("n"), [sym("+"), sym("n"), 1]],
            [sym("list"), [sym("i64-vec"), [sym("+"), sym("m"), sym("n")]]],
            [sym("record"), [sym(":v"), [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]]],
            [sym("vec"), sym("i64"), xao_st_t21_deep_len(9)]
        ],
        (lambda ty: al_bool((xao_type_expr_p_with(ty, tp, True) is None)))
    )
    ok_9v = al_bool((xao_type_expr_p_with(
        [
            sym("vec"),
            sym("i64"),
            [
                sym("+"),
                sym("v1"),
                [sym("+"), sym("v2"), sym("v3"), sym("v4"), sym("v5"), sym("v6"), sym("v7"), sym("v8"), sym("v9")]
            ]
        ],
        tp9,
        True
    ) is None))
    return xao_st_report(
        "t21c-len-grammar-reject",
        (ok_9v if al_truthy(ok_neg) else None),
        "C1 negative const, C2 nonlinear, C7 budgets/canon overflow, C8 ops, C9 record field, role clash rejected"
    )

# Verify the six Pillar C builtins are pure and allocating (never total, never int/fix, never dropped, shadowing respected).
# local
# !caps: !io
def xao_st_t21_builtins_and_guards(laws) -> bool:
    bi_ops = [
        sym("vec-append"),
        sym("vec-push"),
        sym("vec-sub"),
        sym("vec-take"),
        sym("vec-drop"),
        sym("vec-tail")
    ]
    ok_pure = xao_proper_list_all_p(bi_ops, (lambda op: xao_pure_op_p(op)))
    ok_nontotal = (
        al_bool((xao_total_expr_p(
            [sym("vec-append"), sym("a"), sym("b")],
            map_put(map_put({}, sym("a"), True), sym("b"), True),
            {}
        ) is None)) and
        (
            al_bool((xao_total_expr_p([sym("vec-push"), sym("v"), 1], map_put({}, sym("v"), True), {}) is None)) and
            (
                al_bool((xao_total_expr_p([sym("vec-sub"), sym("v"), 0, 1], map_put({}, sym("v"), True), {}) is None)) and
                (
                    al_bool((xao_total_expr_p([sym("vec-take"), sym("v"), 1], map_put({}, sym("v"), True), {}) is None)) and
                    (
                        al_bool((xao_total_expr_p([sym("vec-drop"), sym("v"), 1], map_put({}, sym("v"), True), {}) is None)) and
                        (
                            al_bool((xao_total_expr_p([sym("vec-tail"), sym("v")], map_put({}, sym("v"), True), {}) is None)) and
                            (
                                al_bool((xao_int_result_p([sym("vec-push"), sym("v"), 1], {}, {}) is None)) and
                                al_bool((xao_fix_result_p([sym("vec-tail"), sym("v")], {}, {}) is None))
                            )
                        )
                    )
                )
            )
        )
    )
    ok_shadow = (
        (
            al_bool((xao_pure_expr_sh_p(
                [sym("vec-append"), sym("a"), sym("b")],
                map_put({}, sym("vec-append"), True),
                None
            ) is None)) and
            (
                al_bool((xao_pure_expr_sh_p([sym("vec-push"), sym("v"), sym("x")], map_put({}, sym("vec-push"), True), None) is None)) and
                (
                    al_bool((xao_pure_expr_sh_p([sym("vec-sub"), sym("v"), 0, 1], map_put({}, sym("vec-sub"), True), None) is None)) and
                    (
                        al_bool((xao_pure_expr_sh_p([sym("vec-take"), sym("v"), 1], map_put({}, sym("vec-take"), True), None) is None)) and
                        (
                            al_bool((xao_pure_expr_sh_p([sym("vec-drop"), sym("v"), 1], map_put({}, sym("vec-drop"), True), None) is None)) and
                            al_bool((xao_pure_expr_sh_p([sym("vec-tail"), sym("v")], map_put({}, sym("vec-tail"), True), None) is None))
                        )
                    )
                )
            )
        )
        if al_truthy(xao_pure_expr_p([sym("vec-append"), sym("a"), sym("b")]))
        else None
    )
    return xao_all_pass(
        xao_st_report(
            "t21c-builtins-pure-nontotal-shadow",
            ((ok_shadow if al_truthy(ok_nontotal) else None) if al_truthy(ok_pure) else None),
            "six builtins are pure, non-total, non-int, and respect lexical shadowing"
        ),
        xao_st_check_prog(
            "t21c-no-drop-partial-and-guards-preserved",
            ("(def (f m n) ((a (vec i64 m)) (b (vec i64 n)) (k i64)) -> (vec i64 (+ m n))\n" + "  (let ((_dead (car (cons 1 (vec-tail a)))))\n" + "    (if (fx>= k 0) (vec-append a (vec-sub b (fx+ 0 0) (len b))) (vec-append a b))))\n" + "(def (g n) ((v (f64-vec n)) (x i64)) -> (f64-vec (+ n 1))\n" + "  (vec-push v (fx+ x 0)))\n" + "(def keep-guard ((a (vec i64)) (b (vec i64))) -> (vec i64)\n" + "  (if (fx= (len a) (len b)) (vec-append a b) (vec-append a b)))\n" + "(def keep-nonint ((v (vec i64))) -> i64\n" + "  (let ((x (vec-push v 1))) (fx+ x 0)))\n" + "(def (clash n) ((a (vec n (+ n 1)))) -> i64 (fx+ 1 2))\n" + "(def (bad-rec m n) ((r (record (:v (vec i64 (+ m n)))))) -> i64 (fx+ 1 2))\n"),
            [
                [
                    sym("def"),
                    [sym("f"), sym("m"), sym("n")],
                    [
                        [sym("a"), [sym("vec"), sym("i64"), sym("m")]],
                        [sym("b"), [sym("vec"), sym("i64"), sym("n")]],
                        [sym("k"), sym("i64")]
                    ],
                    sym("->"),
                    [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
                    [
                        sym("let"),
                        [[sym("_dead"), [sym("car"), [sym("cons"), 1, [sym("vec-tail"), sym("a")]]]]],
                        [
                            sym("if"),
                            [sym("fx>="), sym("k"), 0],
                            [sym("vec-append"), sym("a"), [sym("vec-sub"), sym("b"), 0, [sym("len"), sym("b")]]],
                            [sym("vec-append"), sym("a"), sym("b")]
                        ]
                    ]
                ],
                [
                    sym("def"),
                    [sym("g"), sym("n")],
                    [[sym("v"), [sym("f64-vec"), sym("n")]], [sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("f64-vec"), [sym("+"), sym("n"), 1]],
                    [sym("vec-push"), sym("v"), sym("x")]
                ],
                [
                    sym("def"),
                    sym("keep-guard"),
                    [[sym("a"), [sym("vec"), sym("i64")]], [sym("b"), [sym("vec"), sym("i64")]]],
                    sym("->"),
                    [sym("vec"), sym("i64")],
                    [
                        sym("if"),
                        [sym("fx="), [sym("len"), sym("a")], [sym("len"), sym("b")]],
                        [sym("vec-append"), sym("a"), sym("b")],
                        [sym("vec-append"), sym("a"), sym("b")]
                    ]
                ],
                [
                    sym("def"),
                    sym("keep-nonint"),
                    [[sym("v"), [sym("vec"), sym("i64")]]],
                    sym("->"),
                    sym("i64"),
                    [sym("let"), [[sym("x"), [sym("vec-push"), sym("v"), 1]]], [sym("fx+"), sym("x"), 0]]
                ],
                [
                    sym("def"),
                    [sym("clash"), sym("n")],
                    [[sym("a"), [sym("vec"), sym("n"), [sym("+"), sym("n"), 1]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ],
                [
                    sym("def"),
                    [sym("bad-rec"), sym("m"), sym("n")],
                    [[sym("r"), [sym("record"), [sym(":v"), [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]]]]],
                    sym("->"),
                    sym("i64"),
                    [sym("fx+"), 1, 2]
                ]
            ],
            laws
        ),
        xao_st_check_prog(
            "t21c-shadowed-builtin-opaque",
            ("(def vec-push (v x) !io (print x) v)\n" + "(def caller ((v (vec i64)) (x i64)) -> (vec i64) !io\n" + "  (if (fx= x 0) (vec-push v (fx+ x 0)) (vec-push v x)))\n" + "(def local-shadow ((v (vec i64)) (x i64)) -> i64\n" + "  (let ((vec-tail (lambda (u) (fx+ 1 2)))) (car (cons (fx+ x 0) (funcall vec-tail v)))))\n"),
            [
                [sym("def"), sym("vec-push"), [sym("v"), sym("x")], sym("!io"), [sym("print"), sym("x")], sym("v")],
                [
                    sym("def"),
                    sym("caller"),
                    [[sym("v"), [sym("vec"), sym("i64")]], [sym("x"), sym("i64")]],
                    sym("->"),
                    [sym("vec"), sym("i64")],
                    sym("!io"),
                    [
                        sym("if"),
                        [sym("fx="), sym("x"), 0],
                        [sym("vec-push"), sym("v"), sym("x")],
                        [sym("vec-push"), sym("v"), sym("x")]
                    ]
                ],
                [
                    sym("def"),
                    sym("local-shadow"),
                    [[sym("v"), [sym("vec"), sym("i64")]], [sym("x"), sym("i64")]],
                    sym("->"),
                    sym("i64"),
                    [
                        sym("let"),
                        [[sym("vec-tail"), [sym("lambda"), [sym("u")], 3]]],
                        [sym("car"), [sym("cons"), sym("x"), [sym("funcall"), sym("vec-tail"), sym("v")]]]
                    ]
                ]
            ],
            laws
        )
    )

# Run all Wave-T21 Pillar C optimizer self-tests.
# !caps: !io
def xao_st_test_t21(laws) -> bool:
    return xao_all_pass(
        xao_st_t21_len_grammar_ok(),
        xao_st_t21_len_grammar_rej(),
        xao_st_t21_builtins_and_guards(laws)
    )

