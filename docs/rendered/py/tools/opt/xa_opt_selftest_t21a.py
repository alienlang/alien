# [Alien pure view (python) | 4 fns, 0 structs | 4 effectful]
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

# Check that `newtype` is reserved for macros and rejected as a `->>` step head.
# local
# !caps: !io
def xao_st_t21a_reserved() -> bool:
    bad_th = xao_parse_program("(def f ((x i64)) -> i64 (->> x (newtype UserId)))")
    ok = (
        (al_bool((head(bad_th) is None)) if al_truthy(xao_thread_bad_head_p("newtype")) else None)
        if al_truthy(xao_macro_reserved_p(sym("newtype")))
        else None
    )
    return xao_st_report(
        "t21a-newtype-reserved-and-thread-bad-head",
        ok,
        "newtype reserved in xao-macro-reserved-p, xao-thread-bad-head-p, and rejected in ->>"
    )

# Check that top-level and module newtypes pass through untouched and helper calls stay opaque while pure args optimize.
# local
# !caps: (!io !fs-ro !try)
def xao_st_t21a_passthrough(laws) -> bool:
    return xao_st_t15_chk(
        "t21a-newtype-passthrough-and-opaque-helpers",
        ("(newtype UserId i64)\n" + "(newtype Price f64 amount)\n" + "(newtype (Id a) i64)\n" + "(newtype (Cb !e) (fn (i64) i64 !e))\n" + "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(newtype Buf (!vec i64))\n" + "(module acct (export UserId make-userid userid-val) (newtype UserId i64))\n" + "(def use-nt ((u UserId) (p Price)) -> i64 (fx+ (userid-val (make-userid (fx+ 1 2))) (fx+ (userid-val u) 0)))\n" + "(def use-buf ((b !Buf)) -> Buf (buf-with-val b (buf-val b)))\n"),
        [
            "(newtype userid i64)",
            "(newtype price f64 amount)",
            "(newtype (id a) i64)",
            "(newtype (cb !e) (fn (i64) i64 !e))",
            "(newtype port (i64 p (and (>= p 1) (<= p 65535))))",
            "(newtype buf (!vec i64))",
            "(make-userid 3)",
            "(userid-val u)",
            "(buf-with-val b (buf-val b))"
        ],
        ["(fx+ 1 2)"],
        1,
        laws
    )

# Check that a newtype over exact `int` taints its accessor so fixnum-only laws do not rewrite across it.
# local
# !caps: (!io !fs-ro !try)
def xao_st_t21a_taint(laws) -> bool:
    return xao_st_t15_chk(
        "t21a-newtype-int-accessor-tainted",
        ("(newtype BigId int)\n" + "(def bad ((x BigId)) -> i64 (fx* (bigid-val x) 8))\n" + "(def ok ((n i64)) -> i64 (fx+ n 0))\n"),
        ["(newtype bigid int)", "(fx* (bigid-val x) 8)", "(def ok ((n i64)) -> i64 n)"],
        ["(fx+ n 0)"],
        1,
        laws
    )

# Run all Wave-T21 Pillar A optimizer self-tests.
# !caps: (!io !fs-ro !try)
def xao_st_test_t21a(laws) -> bool:
    return xao_all_pass(xao_st_t21a_reserved(), xao_st_t21a_passthrough(laws), xao_st_t21a_taint(laws))

