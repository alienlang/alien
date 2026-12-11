# [Alien pure view (python) | 24 fns, 0 structs | 3 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Classifies a dereferenced value into one of the six supported vector families, or nil otherwise.
# local
def xaire_vecx_fam(v: Any) -> str | None:
    if vecp(v):
        return sym("vec")
    elif isinstance(v, list):
        return sym("i64")
    elif isinstance(v, list):
        return sym("f64")
    elif isinstance(v, list):
        return sym("f32")
    elif isinstance(v, list):
        return sym("i32")
    elif isinstance(v, list):
        return sym("u8")
    else:
        return None

# Returns the element count of a classified vector value.
# local
def xaire_vecx_len(fam: str, v: Any) -> int:
    __xar_case_k = fam
    if al_equal(__xar_case_k, sym("vec")):
        return al_len(v)
    elif al_equal(__xar_case_k, sym("i64")):
        return al_len(v)
    elif al_equal(__xar_case_k, sym("f64")):
        return al_len(v)
    elif al_equal(__xar_case_k, sym("f32")):
        return al_len(v)
    elif al_equal(__xar_case_k, sym("i32")):
        return al_len(v)
    else:
        return al_len(v)

# Returns the runtime maximum element count enforced for a vector family.
# local
def xaire_vecx_max(fam: str) -> int:
    __xar_case_k = fam
    if al_equal(__xar_case_k, sym("vec")) or al_equal(__xar_case_k, sym("i64")) or al_equal(__xar_case_k, sym("f64")):
        return 33554432
    elif al_equal(__xar_case_k, sym("f32")) or al_equal(__xar_case_k, sym("i32")):
        return 134217724
    else:
        return 268435456

# Returns a native-style type name for a value (virtual wrapper or host value) in f64 conversion errors.
# local
def xaire_vecx_type_name(v: Any, mem: XaaeMemMap) -> str:
    vn = xaire_virtual_type_name(v, mem)
    if (not (vn is None)):
        return vn
    elif (v is None):
        return "nil"
    elif al_eq(v, True):
        return "bool"
    elif symbolp(v):
        return "symbol"
    elif stringp(v):
        return "string"
    elif vecp(v):
        return "vec"
    elif isinstance(v, list):
        return "i64-vec"
    elif isinstance(v, list):
        return "f64-vec"
    elif isinstance(v, list):
        return "f32-vec"
    elif isinstance(v, list):
        return "i32-vec"
    elif isinstance(v, list):
        return "u8-vec"
    elif mapp(v):
        return "map"
    elif pairp(v):
        return "pair"
    elif al_truthy(slicep(v)):
        return "slice"
    elif al_truthy(pidp(v)):
        return "pid"
    elif al_truthy(functionp(v)):
        return "function"
    else:
        return "object"

# Tail-recursively copies `cnt` boxed vector slots from `src[s-off..]` into unique `dst[d-off..]`.
# local
# !unique: dst: !vec, -> !vec
def xaire_vecx_copy_vec(dst: list[Any], src: list[Any], s_off: int, d_off: int, cnt: int) -> list[Any]:
    if (cnt <= 0):
        return dst
    else:
        return xaire_vecx_copy_vec(vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))

# Tail-recursively copies `cnt` i64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
# local
# !unique: dst: !i64-vec, -> !i64-vec
def xaire_vecx_copy_i64(dst: list[int], src: list[int], s_off: int, d_off: int, cnt: int) -> list[int]:
    if (cnt <= 0):
        return dst
    else:
        return xaire_vecx_copy_i64(i64_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))

# Tail-recursively copies `cnt` f64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
# local
# !unique: dst: !f64-vec, -> !f64-vec
def xaire_vecx_copy_f64(dst: list[float], src: list[float], s_off: int, d_off: int, cnt: int) -> list[float]:
    if (cnt <= 0):
        return dst
    else:
        return xaire_vecx_copy_f64(f64_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))

# Tail-recursively copies `cnt` f32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
# local
# !unique: dst: !f32-vec, -> !f32-vec
def xaire_vecx_copy_f32(dst: list[float], src: list[float], s_off: int, d_off: int, cnt: int) -> list[float]:
    if (cnt <= 0):
        return dst
    else:
        return xaire_vecx_copy_f32(f32_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))

# Tail-recursively copies `cnt` i32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
# local
# !unique: dst: !i32-vec, -> !i32-vec
def xaire_vecx_copy_i32(dst: list[int], src: list[int], s_off: int, d_off: int, cnt: int) -> list[int]:
    if (cnt <= 0):
        return dst
    else:
        return xaire_vecx_copy_i32(i32_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))

# Tail-recursively copies `cnt` u8-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
# local
# !unique: dst: !u8-vec, -> !u8-vec
def xaire_vecx_copy_u8(dst: list[int], src: list[int], s_off: int, d_off: int, cnt: int) -> list[int]:
    if (cnt <= 0):
        return dst
    else:
        return xaire_vecx_copy_u8(u8_vec_set(dst, d_off, al_vec_ref(src, s_off)), src, al_wrap((s_off + 1)), al_wrap((d_off + 1)), al_wrap((cnt - 1)))

# Allocates a fresh vector of `fam` containing `a[0..na)` followed by `b[0..nb)`.
# local
def xaire_vecx_append_fam(fam: str, a: Any, b: Any, na: int, nb: int) -> Any:
    tot = al_wrap((na + nb))
    __xar_case_k = fam
    if al_equal(__xar_case_k, sym("vec")):
        return xaire_vecx_copy_vec(xaire_vecx_copy_vec(([None] * tot), a, 0, 0, na), b, 0, na, nb)
    elif al_equal(__xar_case_k, sym("i64")):
        return xaire_vecx_copy_i64(xaire_vecx_copy_i64(([0] * tot), a, 0, 0, na), b, 0, na, nb)
    elif al_equal(__xar_case_k, sym("f64")):
        return xaire_vecx_copy_f64(xaire_vecx_copy_f64(([float(0.0)] * tot), a, 0, 0, na), b, 0, na, nb)
    elif al_equal(__xar_case_k, sym("f32")):
        return xaire_vecx_copy_f32(xaire_vecx_copy_f32(([0.0] * tot), a, 0, 0, na), b, 0, na, nb)
    elif al_equal(__xar_case_k, sym("i32")):
        return xaire_vecx_copy_i32(xaire_vecx_copy_i32(([0] * tot), a, 0, 0, na), b, 0, na, nb)
    else:
        return xaire_vecx_copy_u8(xaire_vecx_copy_u8(([0] * tot), a, 0, 0, na), b, 0, na, nb)

# Allocates a fresh vector of `fam` containing `v[0..n)` followed by validated element `x`.
# local
def xaire_vecx_push_fam(fam: str, v: Any, n: int, x: Any) -> Any:
    tot = al_wrap((n + 1))
    __xar_case_k = fam
    if al_equal(__xar_case_k, sym("vec")):
        return vec_set(xaire_vecx_copy_vec(([None] * tot), v, 0, 0, n), n, x)
    elif al_equal(__xar_case_k, sym("i64")):
        return i64_vec_set(xaire_vecx_copy_i64(([0] * tot), v, 0, 0, n), n, x)
    elif al_equal(__xar_case_k, sym("f64")):
        return f64_vec_set(xaire_vecx_copy_f64(([float(0.0)] * tot), v, 0, 0, n), n, x)
    elif al_equal(__xar_case_k, sym("f32")):
        return f32_vec_set(xaire_vecx_copy_f32(([0.0] * tot), v, 0, 0, n), n, x)
    elif al_equal(__xar_case_k, sym("i32")):
        return i32_vec_set(xaire_vecx_copy_i32(([0] * tot), v, 0, 0, n), n, x)
    else:
        return u8_vec_set(xaire_vecx_copy_u8(([0] * tot), v, 0, 0, n), n, x)

# Allocates a fresh vector of `fam` containing the slice `v[lo..lo+cnt)`.
# local
def xaire_vecx_sub_fam(fam: str, v: Any, lo: int, cnt: int) -> Any:
    __xar_case_k = fam
    if al_equal(__xar_case_k, sym("vec")):
        return xaire_vecx_copy_vec(([None] * cnt), v, lo, 0, cnt)
    elif al_equal(__xar_case_k, sym("i64")):
        return xaire_vecx_copy_i64(([0] * cnt), v, lo, 0, cnt)
    elif al_equal(__xar_case_k, sym("f64")):
        return xaire_vecx_copy_f64(([float(0.0)] * cnt), v, lo, 0, cnt)
    elif al_equal(__xar_case_k, sym("f32")):
        return xaire_vecx_copy_f32(([0.0] * cnt), v, lo, 0, cnt)
    elif al_equal(__xar_case_k, sym("i32")):
        return xaire_vecx_copy_i32(([0] * cnt), v, lo, 0, cnt)
    else:
        return xaire_vecx_copy_u8(([0] * cnt), v, lo, 0, cnt)

# Validates an element for `vec-push` according to the family's exact `<k>-set` conversion rules.
# local
def xaire_vecx_chk_elem(fam: str, raw_x: Any, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap):
    if al_eq(fam, sym("vec")):
        return (True, raw_x)
    else:
        return xaire_ok_star_(
            (x(xaire_packed_deref(raw_x, dgen, agen, mem)))(),
            (lambda __xar_k: ((
                (True, x)
                if ((not al_truthy(xaire_raw_p(x))) and
                    numberp(x) and
                    (not f64p(x)) and
                    (x >= -9223372036854775808) and
                    (x <= 9223372036854775807))
                else xaire_trap("type", "Expected integer")
            ) if al_equal(__xar_k, sym("i64")) else ((
                (True, x)
                if ((not al_truthy(xaire_raw_p(x))) and (f64p(x) or numberp(x)))
                else xaire_trap("type", ("expected an f64 value, got " + xaire_vecx_type_name(x, mem)))
            ) if al_equal(__xar_k, sym("f64")) else ((
                (True, x)
                if ((not al_truthy(xaire_raw_p(x))) and (f64p(x) or numberp(x)))
                else xaire_trap("type", "Expected integer")
            ) if al_equal(__xar_k, sym("f32")) else ((xaire_trap("type", "Expected integer") if (al_truthy(xaire_raw_p(x)) or (not numberp(x)) or f64p(x)) else (xaire_trap("type", "i32 element out of range (expected -2147483648..2147483647)") if ((x < -2147483648) or (x > 2147483647)) else (True, x))) if al_equal(__xar_k, sym("i32")) else (xaire_trap("type", "Expected integer") if (al_truthy(xaire_raw_p(x)) or (not numberp(x)) or f64p(x)) else (xaire_trap("type", "u8 element out of range (expected 0..255)") if ((x < 0) or (x > 255)) else (True, x))))))))(fam)
        )

# Requires a tagged 61-bit fixnum index for slicing forms, trapping with Runtime type error otherwise.
# local
def xaire_vecx_req_fx(v: Any, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap):
    return xaire_ok_star_(
        (dv(xaire_packed_deref(v, dgen, agen, mem)))(),
        (
            (True, dv)
            if ((not al_truthy(xaire_raw_p(dv))) and (not f64p(dv)) and al_truthy(xaire_fixnum_p(dv)))
            else xaire_trap("type", "Runtime type error")
        )
    )

# Executes `rt_b_vecx_append`: checks arg0 kind, arg1 matching family, and family size limit before copying.
# local
def xaire_rt_vecx_append(vals: XaaeAnyList, st: XaaeState):
    return xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            "rt_b_vecx_append",
            vals,
            xaire_ok_star_(
                (a(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                (
                    lambda fa:
                        (
                            xaire_trap("type", "Runtime type error")
                            if (fa is None)
                            else xaire_ok_star_(
                                (b(xaire_packed_deref(nth(1, vals), dgen, agen, mem)))(),
                                (
                                    lambda fb:
                                        (
                                            xaire_trap("type", "Runtime type error")
                                            if (not al_eq(fa, fb))
                                            else (
                                                lambda na, nb:
                                                    (
                                                        xaire_trap("bounds", "Index out of bounds")
                                                        if ((na + nb) > xaire_vecx_max(fa))
                                                        else (True, [xaire_wrap_arena(xaire_vecx_append_fam(fa, a, b, na, nb), astk)])
                                                    )
                                            )(xaire_vecx_len(fa, a), xaire_vecx_len(fa, b))
                                        )
                                )(xaire_vecx_fam(b))
                            )
                        )
                )(xaire_vecx_fam(a))
            )
        )
    )

# Executes `rt_b_vecx_push`: checks arg0 kind, element conversion, and family size limit before copying.
# local
def xaire_rt_vecx_push(vals: XaaeAnyList, st: XaaeState):
    return xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            "rt_b_vecx_push",
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                (
                    lambda fam:
                        (
                            xaire_trap("type", "Runtime type error")
                            if (fam is None)
                            else xaire_ok_star_(
                                (x(xaire_vecx_chk_elem(fam, nth(1, vals), dgen, agen, mem)))(),
                                (
                                    lambda n:
                                        (
                                            xaire_trap("bounds", "Index out of bounds")
                                            if ((n + 1) > xaire_vecx_max(fam))
                                            else (True, [xaire_wrap_arena(xaire_vecx_push_fam(fam, v, n, x), astk)])
                                        )
                                )(xaire_vecx_len(fam, v))
                            )
                        )
                )(xaire_vecx_fam(v))
            )
        )
    )

# Executes `rt_b_vecx_sub`: checks arg0 kind, fixnum lo/hi, and 0 <= lo <= hi <= len before copying.
# local
def xaire_rt_vecx_sub(vals: XaaeAnyList, st: XaaeState):
    return xaire_with_rt_ctx(
        xaire_req_arity(
            3,
            "rt_b_vecx_sub",
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                (
                    lambda fam:
                        (
                            xaire_trap("type", "Runtime type error")
                            if (fam is None)
                            else xaire_ok_star_(
                                (lo(xaire_vecx_req_fx(nth(1, vals), dgen, agen, mem)))(hi(xaire_vecx_req_fx(nth(2, vals), dgen, agen, mem))),
                                (
                                    lambda n:
                                        (
                                            xaire_trap("bounds", "Index out of bounds")
                                            if ((lo < 0) or (hi < lo) or (hi > n))
                                            else (True, [xaire_wrap_arena(xaire_vecx_sub_fam(fam, v, lo, al_wrap((hi - lo))), astk)])
                                        )
                                )(xaire_vecx_len(fam, v))
                            )
                        )
                )(xaire_vecx_fam(v))
            )
        )
    )

# Executes `rt_b_vecx_take` or `rt_b_vecx_drop`: checks arg0 kind, fixnum k, and 0 <= k <= len before slicing.
# local
def xaire_rt_vecx_take_drop(is_take: bool, rname: str, vals: XaaeAnyList, st: XaaeState):
    return xaire_with_rt_ctx(
        xaire_req_arity(
            2,
            rname,
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                (
                    lambda fam:
                        (
                            xaire_trap("type", "Runtime type error")
                            if (fam is None)
                            else xaire_ok_star_(
                                (k(xaire_vecx_req_fx(nth(1, vals), dgen, agen, mem)))(),
                                (
                                    lambda n:
                                        (
                                            xaire_trap("bounds", "Index out of bounds")
                                            if ((k < 0) or (k > n))
                                            else (
                                                lambda lo, cnt:
                                                    (True, [xaire_wrap_arena(xaire_vecx_sub_fam(fam, v, lo, cnt), astk)])
                                            )((0 if al_truthy(is_take) else k), (k if al_truthy(is_take) else al_wrap((n - k))))
                                        )
                                )(xaire_vecx_len(fam, v))
                            )
                        )
                )(xaire_vecx_fam(v))
            )
        )
    )

# Executes `rt_b_vecx_tail`: checks arg0 kind and 1 <= len before returning slice [1, len).
# local
def xaire_rt_vecx_tail(vals: XaaeAnyList, st: XaaeState):
    return xaire_with_rt_ctx(
        xaire_req_arity(
            1,
            "rt_b_vecx_tail",
            vals,
            xaire_ok_star_(
                (v(xaire_packed_deref(nth(0, vals), dgen, agen, mem)))(),
                (
                    lambda fam:
                        (
                            xaire_trap("type", "Runtime type error")
                            if (fam is None)
                            else (
                                lambda n:
                                    (
                                        xaire_trap("bounds", "Index out of bounds")
                                        if (n < 1)
                                        else (True, [xaire_wrap_arena(xaire_vecx_sub_fam(fam, v, 1, al_wrap((n - 1))), astk)])
                                    )
                            )(xaire_vecx_len(fam, v))
                        )
                )(xaire_vecx_fam(v))
            )
        )
    )

# Dispatches the six Wave-T21 Pillar C vector runtime labels for direct and first-class calls.
def xaire_rt_vecx(rname: str, vals: XaaeAnyList, st: XaaeState):
    match rname:
        case "rt_b_vecx_append":
            return xaire_rt_vecx_append(vals, st)
        case "rt_b_vecx_push":
            return xaire_rt_vecx_push(vals, st)
        case "rt_b_vecx_sub":
            return xaire_rt_vecx_sub(vals, st)
        case "rt_b_vecx_take":
            return xaire_rt_vecx_take_drop(True, rname, vals, st)
        case "rt_b_vecx_drop":
            return xaire_rt_vecx_take_drop(None, rname, vals, st)
        case "rt_b_vecx_tail":
            return xaire_rt_vecx_tail(vals, st)
        case _:
            return xaire_trap("user", ("unknown runtime routine: " + rname))

# Self-test group 20a: six-family value parity, fresh empty results, tailcall.rt, and first-class closures.
# local
# !caps: (!io !try)
def xaire_tests_20a_values(acc: XaaeStList) -> XaaeStList:
    m_vec = "(air-module m_t21a\n                   (func tail_wrap ((v val)) -> (val)\n                     (block entry ((v val))\n                       (tailcall.rt (sym rt_b_vecx_tail) v)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3)) (= c4 (h.const 4))\n                       (= c0 (h.const 0))\n                       (= va (call.rt (sym rt_b_vec) c1 c2))\n                       (= vb (call.rt (sym rt_b_vec) c3))\n                       (= ap (call.rt (sym rt_b_vecx_append) va vb))\n                       (= pu (call.rt (sym rt_b_vecx_push) ap c4))\n                       (= su (call.rt (sym rt_b_vecx_sub) pu c1 c3))\n                       (= tk (call.rt (sym rt_b_vecx_take) pu c2))\n                       (= dr (call.rt (sym rt_b_vecx_drop) pu c2))\n                       (= tl (call tail_wrap pu))\n                       (= e1 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= e2 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= clo_ap (h.clo.new __xa_b_vec-append))\n                       (= ap2 (call.clo clo_ap va vb))\n                       (= clo_pu (h.clo.new vec-push))\n                       (= pu2 (call.clo clo_pu ap2 c4))\n                       (= clo_eq (h.clo.new __xa_b_eq))\n                       (= fresh (call.clo clo_eq e1 e2))\n                       (= r (call.rt (sym rt_b_vec) ap pu su tk dr tl pu2 fresh))\n                       (ret r))))"
    m_packed_ok = "(air-module m_t21b\n                         (func xa_main () -> (val)\n                           (block entry ()\n                             (= c0 (h.const 0)) (= c1 (h.const 1)) (= c2 (h.const 2))\n                             (= c10 (h.const 10)) (= c20 (h.const 20)) (= c255 (h.const 255))\n                             (= f1 (call.rt (sym rt_b_f64) c1)) (= f2 (call.rt (sym rt_b_f64) c2))\n                             (= i64a (call.rt (sym rt_b_i64_vec_make) c1 c10))\n                             (= i64p (call.rt (sym rt_b_vecx_push) i64a c20))\n                             (= i64t (call.rt (sym rt_b_vecx_tail) i64p))\n                             (= f64a (call.rt (sym rt_b_f64_vec_make) c1 f1))\n                             (= f64b (call.rt (sym rt_b_vecx_append) f64a f64a))\n                             (= f64p (call.rt (sym rt_b_vecx_push) f64b f2))\n                             (= f32a (call.rt (sym rt_b_f32_vec_make) c1 f1))\n                             (= f32p (call.rt (sym rt_b_vecx_push) f32a f2))\n                             (= i32a (call.rt (sym rt_b_i32_vec_make) c1 c10))\n                             (= i32p (call.rt (sym rt_b_vecx_push) i32a c20))\n                             (= u8a (call.rt (sym rt_b_u8_vec_make) c1 c10))\n                             (= u8p (call.rt (sym rt_b_vecx_push) u8a c255))\n                             (= clo_tk (h.clo.new __xa_b_vec-take))\n                             (= u8tk (call.clo clo_tk u8p c1))\n                             (= clo_dr (h.clo.new __xa_b_vec-drop))\n                             (= u8dr (call.clo clo_dr u8p c1))\n                             (= clo_su (h.clo.new __xa_b_vec-sub))\n                             (= i32su (call.clo clo_su i32p c1 c2))\n                             (= clo_tl (h.clo.new __xa_b_vec-tail))\n                             (= f32tl (call.clo clo_tl f32p))\n                             (= i64_v (call.rt (sym rt_b_i64_vec_ref) i64t c0))\n                             (= f64_v (call.rt (sym rt_b_f64_vec_ref) f64p c2))\n                             (= f32_v (call.rt (sym rt_b_f32_vec_ref) f32tl c0))\n                             (= i32_v (call.rt (sym rt_b_i32_vec_ref) i32su c0))\n                             (= u8_0 (call.rt (sym rt_b_u8_vec_ref) u8tk c0))\n                             (= u8_1 (call.rt (sym rt_b_u8_vec_ref) u8dr c0))\n                             (= r (call.rt (sym rt_b_vec) i64_v f64_v f32_v i32_v u8_0 u8_1))\n                             (ret r))))"
    __th_1 = acc
    __th_2 = xaire_st_check(
        "65a.t21c_vecx_vec_ops_and_fresh",
        m_vec,
        "xa_main",
        None,
        20000,
        None,
        sym("done"),
        "#(#(1 2 3) #(1 2 3 4) #(2 3) #(1 2) #(3 4) #(2 3 4) #(1 2 3 4) nil)",
        __th_1
    )
    return xaire_st_check(
        "65b.t21c_vecx_packed_six_families",
        m_packed_ok,
        "xa_main",
        None,
        20000,
        None,
        sym("done"),
        "#(20 2.0 2.0 20 10 255)",
        __th_2
    )

# Self-test group 20b: exact signed 64-bit i64-vec lane bounds and all five error precedence levels.
# local
# !caps: (!io !try)
def xaire_tests_20b_signed64_and_errors(acc: XaaeStList) -> XaaeStList:
    m_s64 = "(air-module m_t21c\n                   (func th_hi () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= hi (call.rt (sym rt_b_string_to_number) (str \"9223372036854775808\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv hi)) (ret r)))\n                   (func th_lo () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= lo (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775809\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv lo)) (ret r)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= c1 (h.const 1))\n                       (= iv0 (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= mx (call.rt (sym rt_b_string_to_number) (str \"9223372036854775807\")))\n                       (= mn (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775808\")))\n                       (= iv1 (call.rt (sym rt_b_vecx_push) iv0 mx))\n                       (= iv2 (call.rt (sym rt_b_vecx_push) iv1 mn))\n                       (= v0 (call.rt (sym rt_b_i64_vec_ref) iv2 c0))\n                       (= v1 (call.rt (sym rt_b_i64_vec_ref) iv2 c1))\n                       (= c_hi (h.clo.new th_hi)) (= e_hi (call.rt (sym rt_b_xa_try) c_hi))\n                       (= c_lo (h.clo.new th_lo)) (= e_lo (call.rt (sym rt_b_xa_try) c_lo))\n                       (= r (call.rt (sym rt_b_vec) v0 v1 e_hi e_lo))\n                       (ret r))))"
    m_prec = "(air-module m_t21d\n                    (func th_kind () -> (val)\n                      (block entry () (= c1 (h.const 1)) (= r (call.rt (sym rt_b_vecx_append) c1 c1)) (ret r)))\n                    (func th_fam () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_append) v iv)) (ret r)))\n                    (func th_sub_prec () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1)) (= s (h.const (str \"bad\")))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 s)) (ret r)))\n                    (func th_take_big () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= v (call.rt (sym rt_b_vec) c1))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"1152921504606846976\")))\n                        (= r (call.rt (sym rt_b_vecx_take) v big)) (ret r)))\n                    (func th_oob () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 c1)) (ret r)))\n                    (func th_tail_empty () -> (val)\n                      (block entry ()\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= r (call.rt (sym rt_b_vecx_tail) v)) (ret r)))\n                    (func th_u8_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= c256 (h.const 256))\n                        (= v (call.rt (sym rt_b_u8_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v c256)) (ret r)))\n                    (func th_i32_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"2147483648\")))\n                        (= v (call.rt (sym rt_b_i32_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v big)) (ret r)))\n                    (func th_f64_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f64_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func th_f32_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f32_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func xa_main () -> (val)\n                      (block entry ()\n                        (= t0 (h.clo.new th_kind)) (= r0 (call.rt (sym rt_b_xa_try) t0))\n                        (= t1 (h.clo.new th_fam)) (= r1 (call.rt (sym rt_b_xa_try) t1))\n                        (= t2 (h.clo.new th_sub_prec)) (= r2 (call.rt (sym rt_b_xa_try) t2))\n                        (= t3 (h.clo.new th_take_big)) (= r3 (call.rt (sym rt_b_xa_try) t3))\n                        (= t4 (h.clo.new th_oob)) (= r4 (call.rt (sym rt_b_xa_try) t4))\n                        (= t5 (h.clo.new th_tail_empty)) (= r5 (call.rt (sym rt_b_xa_try) t5))\n                        (= t6 (h.clo.new th_u8_rng)) (= r6 (call.rt (sym rt_b_xa_try) t6))\n                        (= t7 (h.clo.new th_i32_rng)) (= r7 (call.rt (sym rt_b_xa_try) t7))\n                        (= t8 (h.clo.new th_f64_conv)) (= r8 (call.rt (sym rt_b_xa_try) t8))\n                        (= t9 (h.clo.new th_f32_conv)) (= r9 (call.rt (sym rt_b_xa_try) t9))\n                        (= out (call.rt (sym rt_b_vec) r0 r1 r2 r3 r4 r5 r6 r7 r8 r9))\n                        (ret out))))"
    __th_1 = acc
    __th_2 = xaire_st_check(
        "65c.t21c_vecx_signed64_exact",
        m_s64,
        "xa_main",
        None,
        20000,
        None,
        sym("done"),
        "#(9223372036854775807 -9223372036854775808 #(err \"Expected integer\") #(err \"Expected integer\"))",
        __th_1
    )
    return xaire_st_check(
        "65d.t21c_vecx_error_precedence",
        m_prec,
        "xa_main",
        None,
        30000,
        None,
        sym("done"),
        "#(#(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Index out of bounds\") #(err \"Index out of bounds\") #(err \"u8 element out of range (expected 0..255)\") #(err \"i32 element out of range (expected -2147483648..2147483647)\") #(err \"expected an f64 value, got string\") #(err \"Expected integer\"))",
        __th_2
    )

# Runs the Wave-T21 Pillar C AIR-eval self-test group (part 20).
# !caps: (!io !try)
def xaire_tests_20_t21(acc: XaaeStList) -> XaaeStList:
    __th_1 = acc
    __th_2 = xaire_tests_20a_values(__th_1)
    return xaire_tests_20b_signed64_and_errors(__th_2)

