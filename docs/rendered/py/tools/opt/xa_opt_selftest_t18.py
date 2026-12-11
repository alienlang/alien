# [Alien pure view (python) | 7 fns, 0 structs | 7 effectful]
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
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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

# Verifies `xao-collect-match-subpat-vars` on type patterns and record patterns (puns, subpats, defaults, keys).
# local
# !caps: !io
def xao_st_t18_binders() -> bool:
    v1 = xao_collect_match_subpat_vars([sym(":"), sym("x"), sym("i64")], None)
    v2 = xao_collect_match_subpat_vars([sym(":"), sym("x"), [sym("or"), sym("i64"), sym("str")]], None)
    v3 = xao_collect_match_subpat_vars(
        [
            sym("record"),
            [sym(":host")],
            [sym(":port"), sym("p")],
            [sym(":timeout"), sym(":opt"), sym("tmo"), [sym("+"), sym("a"), 1]],
            sym("&open")
        ],
        None
    )
    v4 = xao_collect_match_subpat_vars(
        [
            sym("record"),
            [sym(":_")],
            [sym(":t")],
            [sym(":nil")],
            [sym(":a"), sym(":opt"), sym("_"), [sym("+"), sym("b"), 1]]
        ],
        None
    )
    v5 = xao_collect_match_subpat_vars(
        [
            sym("record"),
            [sym(":a"), [sym(":"), sym("x"), sym("i64")]],
            [sym(":b"), sym(":opt"), [sym("cons"), sym("y"), sym("z")]]
        ],
        None
    )
    return xao_st_report(
        "t18-pattern-binder-collection",
        (
            al_equal(v1, [sym("x")]) and
            (
                al_equal(v2, [sym("x")]) and
                (
                    al_bool((not (member(sym("host"), v3) is None))) and
                    (
                        al_bool((not (member(sym("p"), v3) is None))) and
                        (
                            al_bool((not (member(sym("tmo"), v3) is None))) and
                            (
                                al_bool(al_num_eq(al_len(v3), 3)) and
                                (
                                    al_bool((v4 is None)) and
                                    (
                                        al_bool((not (member(sym("x"), v5) is None))) and
                                        (
                                            al_bool((not (member(sym("y"), v5) is None))) and
                                            (al_bool((not (member(sym("z"), v5) is None))) and al_bool(al_num_eq(al_len(v5), 3)))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        ),
        "(: p T) collects only p; record collects puns, subpats, and default binders only"
    )

# Verifies reserved-name and ->> bad-head parity for if-some/when-some/if-match/when-match and default ->> checks.
# local
# !caps: !io
def xao_st_t18_reserved_and_thread() -> bool:
    return xao_st_report(
        "t18-reserved-and-thread-heads",
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    head(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->> 1 inc))) x)))"))
                                                    if (head(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->>))) x)))")) is None)
                                                    else None
                                                )
                                                if (head(xao_parse_program("(def f () (->> 1 (when-match _ 2)))")) is None)
                                                else None
                                            )
                                            if (head(xao_parse_program("(def f () (->> 1 (if-some (x 2))))")) is None)
                                            else None
                                        )
                                        if al_truthy(xao_thread_bad_head_p("when-match"))
                                        else None
                                    )
                                    if al_truthy(xao_thread_bad_head_p("if-match"))
                                    else None
                                )
                                if al_truthy(xao_thread_bad_head_p("when-some"))
                                else None
                            )
                            if al_truthy(xao_thread_bad_head_p("if-some"))
                            else None
                        )
                        if al_truthy(xao_macro_reserved_p(sym("when-match")))
                        else None
                    )
                    if al_truthy(xao_macro_reserved_p(sym("if-match")))
                    else None
                )
                if al_truthy(xao_macro_reserved_p(sym("when-some")))
                else None
            )
            if al_truthy(xao_macro_reserved_p(sym("if-some")))
            else None
        ),
        "if-some/when-some/if-match/when-match reserved and bad ->> heads; defaults checked for ->>"
    )

# Verifies purity tracking of record defaults and the four binding forms (with exact binder scoping).
# local
# !caps: !io
def xao_st_t18_purity() -> bool:
    return xao_st_report(
        "t18-purity-defaults-and-binding-forms",
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        xao_pure_expr_p([sym("when-match"), [sym(":"), sym("x"), sym("i64")], sym("v"), [sym("+"), sym("x"), 1]])
                                        if (xao_pure_expr_p(
                                            [
                                                sym("if-match"),
                                                [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("print"), 1]]],
                                                sym("v"),
                                                [sym("+"), sym("x"), sym("y")],
                                                0
                                            ]
                                        ) is None)
                                        else None
                                    )
                                    if al_truthy(xao_pure_expr_p(
                                        [
                                            sym("if-match"),
                                            [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("+"), 1, 2]]],
                                            sym("v"),
                                            [sym("+"), sym("x"), sym("y")],
                                            0
                                        ]
                                    ))
                                    else None
                                )
                                if al_truthy(xao_pure_expr_p([sym("when-some"), [sym("x"), 1], [sym("+"), sym("x"), 2]]))
                                else None
                            )
                            if (xao_pure_expr_p([sym("if-some"), [sym("x"), 1], sym("x"), [sym("print"), 0]]) is None)
                            else None
                        )
                        if (xao_pure_expr_p(
                            [
                                sym("if-some"),
                                [[sym("x"), 1], [sym("y"), [sym("print"), sym("x")]]],
                                [sym("+"), sym("x"), sym("y")],
                                0
                            ]
                        ) is None)
                        else None
                    )
                    if al_truthy(xao_pure_expr_p(
                        [
                            sym("if-some"),
                            [[sym("x"), 1], [sym("y"), [sym("+"), sym("x"), 2]]],
                            [sym("+"), sym("x"), sym("y")],
                            0
                        ]
                    ))
                    else None
                )
                if (xao_pure_expr_p(
                    [
                        sym("match"),
                        sym("v"),
                        [
                            [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("print"), 1]]],
                            [sym("+"), sym("x"), sym("y")]
                        ]
                    ]
                ) is None)
                else None
            )
            if al_truthy(xao_pure_expr_p(
                [
                    sym("match"),
                    sym("v"),
                    [
                        [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("+"), 1, 2]]],
                        [sym("+"), sym("x"), sym("y")]
                    ]
                ]
            ))
            else None
        ),
        "record defaults and if-some/when-some/if-match/when-match purity classification"
    )

# Verifies optimizations never rewrite inside a type of (: p T) or a record key, never rewrite a
# variable/builtin shadowed by a record pun or pattern binder, and DO rewrite defaults in enclosing scope.
# local
# !caps: (!io !fs-ro !try)
def xao_st_t18_pattern_rewrites(laws) -> bool:
    return xao_all_pass(
        xao_st_t15_chk(
            "t18-no-rewrite-in-type-or-key",
            ("(type Pos (i64 it (> it (fx+ 0 0))))\n" + "(def f ((v any) (n i64)) -> i64 (match v ((: x (i64 it (> it (fx+ 1 0)))) (fx+ n 0)) ((record (:a x)) (fx+ n 0)) (_ 0)))\n"),
            [
                "(: x (i64 it (> it (fx+ 1 0))))",
                "(record (:a x))",
                "((: x (i64 it (> it (fx+ 1 0)))) n)",
                "((record (:a x)) n)"
            ],
            ["(fx+ n 0)"],
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-type-name-does-not-shadow-body",
            "(def f ((i64 i64) v) -> i64 (match v ((: x i64) (fx+ i64 0)) (_ 0)))\n",
            ["((: x i64) i64)"],
            ["(fx+ i64 0)"],
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-pun-shadows-builtin-and-litget",
            ("(def f ((x i64) v) (match v ((record (:fx+)) (fx+ x 0)) ((record (:get)) (get (map ':a 1) ':a)) (_ 0)))\n" + xao_st_t15_sib()),
            [
                "((record (:fx+)) (fx+ x 0))",
                "((record (:get)) (get (map ':a 1) ':a))",
                "(def sib ((x i64)) -> i64 7)"
            ],
            None,
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-default-rewritten-in-enclosing-scope-body-shadowed",
            "(def f ((x i64) v) (match v ((record (:a :opt x (fx+ x 0))) (fx* x 8)) ((record (:x)) (fx* x 8)) (_ 0)))\n",
            ["((record (:a :opt x x)) (fx* x 8))", "((record (:x)) (fx* x 8))"],
            ["(fx+ x 0)"],
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-nested-default-rewritten-and-taint-safe",
            "(def g ((x i64) (bi int) v) (match v ((record (:k (record (:m :opt m (fx+ x 0)))) (:q :opt q (fx* bi 8))) (list m q)) (_ nil)))\n",
            ["(:m :opt m x)", "(:q :opt q (fx* bi 8))"],
            ["(fx+ x 0)"],
            1,
            laws
        )
    )

# Verifies scoping, shadowing, taint, and optimization for if-some, when-some, if-match, and when-match.
# local
# !caps: (!io !fs-ro !try)
def xao_st_t18_binding_forms(laws) -> bool:
    return xao_all_pass(
        xao_st_t15_chk(
            "t18-if-some-sequential-shadow-and-else-scope",
            "(def f ((a i64) b) (if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) (fx+ a 0)))\n",
            ["(if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) a)"],
            None,
            1,
            laws
        ),
        xao_st_t15_chk(
            "t18-if-some-and-when-some-rewrites",
            ("(def f1 ((a i64)) (if-some (x (fx+ a 0)) (fx+ a 0) (fx+ a 0)))\n" + "(def f2 ((a i64)) (when-some ((x (fx+ a 0)) ((y i64) (fx+ a 0))) (fx+ y 0)))\n"),
            ["(if-some (x a) a a)", "(when-some ((x a) ((y i64) a)) y)"],
            ["(fx+ a 0)", "(fx+ y 0)"],
            2,
            laws
        ),
        xao_st_t15_chk(
            "t18-if-match-scoping-and-default-rewrite",
            ("(def m1 ((x i64) v) (if-match (record (:a :opt x (fx+ x 0))) v (fx* x 8) (fx+ x 0)))\n" + "(def m2 ((x i64) v) (if-match (record (:fx+)) v (fx+ x 0) (fx+ x 0)))\n" + "(def m3 ((x i64) v) (when-match (: y i64) (fx+ x 0) (fx+ x 0)))\n"),
            [
                "(if-match (record (:a :opt x x)) v (fx* x 8) x)",
                "(if-match (record (:fx+)) v (fx+ x 0) x)",
                "(when-match (: y i64) x x)"
            ],
            None,
            3,
            laws
        )
    )

# Verifies that the independent congruence verifier accepts legal default rewrites and rejects forged type/key/binder rewrites.
# local
# !caps: !io
def xao_st_t18_verifier(laws) -> bool:
    lmap = xao_build_law_map(laws)
    iv = map_put({}, sym("x"), sym("fix"))
    return xao_st_report(
        "t18-pattern-congruence-verifier",
        (
            (
                al_bool((xao_t18_vstep_pat(
                    [sym(":"), sym("y"), [sym("fx+"), sym("x"), 0]],
                    [sym(":"), sym("y"), sym("x")],
                    sym("fxadd-zero-r"),
                    sym("fwd"),
                    lmap,
                    None,
                    {},
                    iv,
                    None
                ) is None)) and
                (
                    al_bool((xao_t18_vstep_pat(
                        [sym("record"), [sym(":a"), sym("y")]],
                        [sym("record"), [sym(":b"), sym("y")]],
                        sym("fxadd-zero-r"),
                        sym("fwd"),
                        lmap,
                        None,
                        {},
                        iv,
                        None
                    ) is None)) and
                    al_bool((xao_t18_vstep_pat(
                        [sym("record"), [sym(":a"), sym(":opt"), sym("y"), sym("x")]],
                        [sym("record"), [sym(":a"), sym(":opt"), sym("z"), sym("x")]],
                        sym("fxadd-zero-r"),
                        sym("fwd"),
                        lmap,
                        None,
                        {},
                        iv,
                        None
                    ) is None))
                )
            )
            if al_truthy(xao_t18_vstep_pat(
                [sym("record"), [sym(":a"), sym(":opt"), sym("y"), [sym("fx+"), sym("x"), 0]]],
                [sym("record"), [sym(":a"), sym(":opt"), sym("y"), sym("x")]],
                sym("fxadd-zero-r"),
                sym("fwd"),
                lmap,
                None,
                {},
                iv,
                None
            ))
            else None
        ),
        "verifier accepts default rewrites and rejects forged type, key, or binder changes"
    )

# Wave-T18 Pillar A gate for alien-opt.
# !caps: (!io !fs-ro !try)
def xao_st_test_t18(laws) -> bool:
    return xao_all_pass(
        xao_st_t18_binders(),
        xao_st_t18_reserved_and_thread(),
        xao_st_t18_purity(),
        xao_st_t18_pattern_rewrites(laws),
        xao_st_t18_binding_forms(laws),
        xao_st_t18_verifier(laws)
    )

