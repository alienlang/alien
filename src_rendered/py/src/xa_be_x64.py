# [Alien pure view (python) | 477 fns, 0 structs | 3 effectful]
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Backend x86-64 type aliases (Wave 1+2 parameterized containers).
type XaBeX64StrList = list[str]

type XaBeX64I64List = list[int]

type XaBeX64I64Pair = tuple[int, int]

type XaBeX64SlotMap = dict[int, int]

type XaBeX64RegOffList = list[tuple[str, int]]

type XaBeX64Alist[K, V] = list[tuple[K, V]]

# Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
# ([-2^60, 2^60 - 1]) so immediate constants can avoid heap bigint boxing.
def xa_be_x64_fixnum_fits(n):
    return (al_bool((n >= -1152921504606846976)) and al_bool((n <= 1152921504606846975)))

# Check whether a signed integer fits in x86-64's sign-extended imm32/disp32
# encoding window ([-2^31, 2^31 - 1]) for compact ALU and memory forms.
def xa_be_x64_i32_fits(n):
    return (al_bool((n >= -2147483648)) and al_bool((n <= 2147483647)))

# Round a non-negative byte size up to the next multiple of the alignment
# boundary for stack frames, SIMD spill slots, and static data objects.
def xa_be_x64_align_up(n: int, align: int) -> int:
    if ((align <= 1) or (n <= 0)):
        if (n < 0):
            return 0
        else:
            return n
    else:
        rem = (n % align)
        if al_num_eq(rem, 0):
            return n
        else:
            return al_wrap((n + al_wrap((align - rem))))

# Return the larger of two fixnums; used when sizing per-function staging slots.
def xa_be_x64_max2(a: int, b: int) -> int:
    if (a >= b):
        return a
    else:
        return b

# Structural membership predicate over a list; used to avoid forbidden scratch
# registers when picking temporary GPRs or XMM registers.
def xa_be_x64_in_list_p[A](x: A, xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_be_x64_in_list_p(x, tail(xs))

# Tail-recursive accumulator that joins diagnostic items with "; " separators.
def xa_be_x64_join_errs_loop(errs, acc):
    if (errs is None):
        return acc
    elif pairp(errs):
        s = (head(errs) if stringp(head(errs)) else format_sexp(head(errs)))
        return xa_be_x64_join_errs_loop(tail(errs), (s if al_equal(acc, "") else xa_cat3(acc, "; ", s)))
    else:
        if stringp(errs):
            return errs
        else:
            return format_sexp(errs)

# Format a list of verification or checker error objects into one diagnostic string.
def xa_be_x64_join_errs(errs):
    return xa_be_x64_join_errs_loop(errs, "")

# Convert an ASCII code point for '0'-'9', 'a'-'f', or 'A'-'F' to 0..15, or -1.
def xa_be_x64_hex_digit(cc: int) -> int:
    if ((cc >= 48) and (cc <= 57)):
        return al_wrap((cc - 48))
    elif ((cc >= 97) and (cc <= 102)):
        return al_wrap((10 + al_wrap((cc - 97))))
    elif ((cc >= 65) and (cc <= 70)):
        return al_wrap((10 + al_wrap((cc - 65))))
    else:
        return -1

# Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
def xa_be_x64_parse_hex_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        d = xa_be_x64_hex_digit(al_at(s, i))
        if (d < 0):
            return acc
        else:
            return xa_be_x64_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))

# Reinterpret an unsigned 64-bit integer above INT64_MAX as a signed two's-complement i64.
def xa_be_x64_u64_to_i64(u):
    if (u > 9223372036854775807):
        return (u - 18446744073709551616)
    else:
        return u

# Parse a "0x..." hex float bit-pattern literal into a signed 64-bit bit pattern.
def xa_be_x64_parse_hex_i64(s):
    return xa_be_x64_u64_to_i64(xa_be_x64_parse_hex_loop(s, 2, al_len(s), 0))

# Map symbolic IEEE-754 special float literals (+inf, -inf, nan) to their
# signed 64-bit bit patterns for static f64 boxing and immediate loads.
def xa_be_x64_float_special_bits(s):
    low = string_downcase(s)
    if (al_equal(low, "inf") or al_equal(low, "+inf")):
        return 9218868437227405312
    elif al_equal(low, "-inf"):
        return -4503599627370496
    elif al_equal(low, "nan"):
        return 9221120237041090560
    else:
        return None

# Push vector elements in reverse index order onto the quote-normalizer work stack.
def xa_be_x64_norm_qval_push_vec(v, i, n, stk):
    if (i < 0):
        return stk
    else:
        return xa_be_x64_norm_qval_push_vec(v, al_wrap((i - 1)), n, cons([sym("eval"), al_vec_ref(v, i)], stk))

# Convert a compile-time map literal into an association list for quote serialization.
def xa_be_x64_norm_qval_map_alist[Tk, Tv](ks: list[Tk], m: dict[Tk, Tv], acc: XaBeX64Alist[Tk, Tv]) -> XaBeX64Alist[Tk, Tv]:
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return xa_be_x64_norm_qval_map_alist(tail(ks), m, cons(cons(k, m.get(k)), acc))

# Iterative stack machine that rewrites maps and vectors inside quoted AIR data
# into tagged __xa_map_lit / __xa_vec_lit lists consumable by xa-cmod-add-quote.
def xa_be_x64_norm_qval_loop(stk, valstk):
    if (stk is None):
        if pairp(valstk):
            return head(valstk)
        else:
            return None
    else:
        cmd = head(stk)
        rem = tail(stk)
        tag = head(cmd)
        if al_eq(tag, sym("eval")):
            x = nth(1, cmd)
            if mapp(x):
                alist = xa_be_x64_norm_qval_map_alist(map_keys(x), x, None)
                return xa_be_x64_norm_qval_loop(cons([sym("eval"), alist], cons([sym("mkmap")], rem)), valstk)
            elif vecp(x):
                n = al_len(x)
                return xa_be_x64_norm_qval_loop(xa_be_x64_norm_qval_push_vec(x, al_wrap((n - 1)), n, cons([sym("mkvec"), n], rem)), valstk)
            elif pairp(x):
                return xa_be_x64_norm_qval_loop(cons([sym("eval"), head(x)], cons([sym("eval"), tail(x)], cons([sym("mkcons")], rem))), valstk)
            else:
                return xa_be_x64_norm_qval_loop(rem, cons(x, valstk))
        elif al_eq(tag, sym("mkcons")):
            d = head(valstk)
            a = head(tail(valstk))
            return xa_be_x64_norm_qval_loop(rem, cons(cons(a, d), tail(tail(valstk))))
        elif al_eq(tag, sym("mkmap")):
            return xa_be_x64_norm_qval_loop(rem, cons(cons(sym("__xa_map_lit"), head(valstk)), tail(valstk)))
        elif al_eq(tag, sym("mkvec")):
            return xa_be_x64_norm_qval_take(nth(1, cmd), rem, valstk, None)
        else:
            return xa_be_x64_norm_qval_loop(rem, valstk)

# Pop k normalized elements off the value stack and wrap them in a __xa_vec_lit form.
def xa_be_x64_norm_qval_take(k, rem, valstk, acc):
    if (k <= 0):
        return xa_be_x64_norm_qval_loop(rem, cons(cons(sym("__xa_vec_lit"), acc), valstk))
    else:
        return xa_be_x64_norm_qval_take(al_wrap((k - 1)), rem, tail(valstk), cons(head(valstk), acc))

# Normalize a quoted constant datum (pairs, vectors, maps) for module quote interning.
def xa_be_x64_norm_qval(x):
    return xa_be_x64_norm_qval_loop([[sym("eval"), x]], None)

# Resolve an AIR function name to its x86-64 code label, defaulting to "xfn_<name>".
def xa_be_x64_fn_lbl(fname, fn_lbl_map):
    h = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
    if (h is None):
        return ("xfn_" + fname)
    else:
        return nth(0, h)

# Resolve a function or __xa_b_ builtin name to its static closure label, keeping
# builtin closure lookup immune to user-function label map hijacking.
def xa_be_x64_clo_lbl(fname, fn_lbl_map):
    if ((al_len(fname) >= 7) and al_equal(al_sub(fname, 0, 7), "__xa_b_")):
        bi = xa_builtin_info(al_sub(fname, 7, al_len(fname)))
        if (not (bi is None)):
            return nth(2, bi)
        else:
            return None
    else:
        h = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
        if (not (h is None)):
            return nth(1, h)
        else:
            bi = xa_builtin_info(fname)
            if (not (bi is None)):
                return nth(2, bi)
            else:
                return ("xclo_" + fname)

# Look up a compiled function's declared fixed arity in the function label table, or -1.
def xa_be_x64_fn_arity(fname, fn_lbl_map):
    h = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
    if (h is None):
        return -1
    else:
        return nth(2, h)

# Return all 25 caller-saved x86-64 registers (9 GPRs + 16 XMMs) clobbered
# across C/runtime ABI calls.
def xa_be_x64_c_clobbers() -> XaBeX64StrList:
    return [
        "rax",
        "rcx",
        "rdx",
        "rsi",
        "rdi",
        "r8",
        "r9",
        "r10",
        "r11",
        "xmm0",
        "xmm1",
        "xmm2",
        "xmm3",
        "xmm4",
        "xmm5",
        "xmm6",
        "xmm7",
        "xmm8",
        "xmm9",
        "xmm10",
        "xmm11",
        "xmm12",
        "xmm13",
        "xmm14",
        "xmm15"
    ]

# Identify runtime entry points that use the variadic (argc, argv_ptr) ABI
# instead of fixed SysV argument registers.
def xa_be_x64_rt_variadic_p(rt_name: str) -> bool:
    return (
        al_equal(rt_name, "rt_b_vec") or
        (
            al_equal(rt_name, "rt_b_list") or
            (
                al_equal(rt_name, "rt_b_append") or
                (
                    al_equal(rt_name, "rt_b_string_append") or
                    (
                        al_equal(rt_name, "rt_b_print") or
                        (
                            al_equal(rt_name, "rt_b_print_err") or
                            (
                                al_equal(rt_name, "rt_b_funcall") or
                                (
                                    al_equal(rt_name, "rt_b_apply") or
                                    (
                                        al_equal(rt_name, "rt_b_error") or
                                        (
                                            al_equal(rt_name, "rt_b_add") or
                                            (
                                                al_equal(rt_name, "rt_b_sub") or
                                                (
                                                    al_equal(rt_name, "rt_b_mul") or
                                                    (
                                                        al_equal(rt_name, "rt_b_fx_sub_v") or
                                                        (
                                                            al_equal(rt_name, "rt_b_xa_jit_sandbox") or
                                                            (
                                                                al_equal(rt_name, "rt_b_xa_jit_sandbox_stats") or
                                                                al_equal(rt_name, "rt_b_xa_jit_sandbox_isolated")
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

# Whitelist runtime routines proven not to trigger GC so call.rt sites can omit
# safepoint flags and avoid forcing a counted GC frame.
def xa_be_x64_rt_nogc_p(rt_name: str) -> bool:
    return (
        al_equal(rt_name, "rt_b_fx_add") or
        (
            al_equal(rt_name, "rt_b_fx_sub") or
            (
                al_equal(rt_name, "rt_b_fx_mul") or
                (
                    al_equal(rt_name, "rt_b_fx_div") or
                    (
                        al_equal(rt_name, "rt_b_fx_mod") or
                        (
                            al_equal(rt_name, "rt_b_fx_lt") or
                            (
                                al_equal(rt_name, "rt_b_fx_gt") or
                                (
                                    al_equal(rt_name, "rt_b_fx_le") or
                                    (
                                        al_equal(rt_name, "rt_b_fx_ge") or
                                        (
                                            al_equal(rt_name, "rt_b_fx_eq") or
                                            (
                                                al_equal(rt_name, "rt_b_fxand") or
                                                (
                                                    al_equal(rt_name, "rt_b_fxor") or
                                                    (
                                                        al_equal(rt_name, "rt_b_fxxor") or
                                                        (
                                                            al_equal(rt_name, "rt_b_fxshl") or
                                                            (
                                                                al_equal(rt_name, "rt_b_fxshr") or
                                                                (
                                                                    al_equal(rt_name, "rt_b_fx_sub_v") or
                                                                    (
                                                                        al_equal(rt_name, "rt_b_null") or
                                                                        (
                                                                            al_equal(rt_name, "rt_b_not") or
                                                                            (
                                                                                al_equal(rt_name, "rt_b_pairp") or
                                                                                (
                                                                                    al_equal(rt_name, "rt_b_symbolp") or
                                                                                    (
                                                                                        al_equal(rt_name, "rt_b_stringp") or
                                                                                        (
                                                                                            al_equal(rt_name, "rt_b_numberp") or
                                                                                            (
                                                                                                al_equal(rt_name, "rt_b_functionp") or
                                                                                                (
                                                                                                    al_equal(rt_name, "rt_b_vecp") or
                                                                                                    (
                                                                                                        al_equal(rt_name, "rt_b_mapp") or
                                                                                                        (
                                                                                                            al_equal(rt_name, "rt_b_pidp") or
                                                                                                            (
                                                                                                                al_equal(rt_name, "rt_b_slicep") or
                                                                                                                (
                                                                                                                    al_equal(rt_name, "rt_b_futurep") or
                                                                                                                    (
                                                                                                                        al_equal(rt_name, "rt_b_f64p") or
                                                                                                                        (
                                                                                                                            al_equal(rt_name, "rt_b_f64_vecp") or
                                                                                                                            (
                                                                                                                                al_equal(rt_name, "rt_b_i64_vecp") or
                                                                                                                                (
                                                                                                                                    al_equal(rt_name, "rt_b_f32_vecp") or
                                                                                                                                    (
                                                                                                                                        al_equal(rt_name, "rt_b_i32_vecp") or
                                                                                                                                        (
                                                                                                                                            al_equal(rt_name, "rt_b_u8_vecp") or
                                                                                                                                            (
                                                                                                                                                al_equal(rt_name, "rt_b_eq") or
                                                                                                                                                (
                                                                                                                                                    al_equal(rt_name, "rt_b_equal") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(rt_name, "rt_equal_bool") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(rt_name, "rt_cmp") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(rt_name, "rt_cmp_i") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(rt_name, "rt_b_len") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(rt_name, "rt_b_length") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(rt_name, "rt_b_vec_len") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(rt_name, "rt_b_string_length") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(rt_name, "rt_b_slice_len") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(rt_name, "rt_b_map_len") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(rt_name, "rt_b_f64_vec_len") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(rt_name, "rt_b_i64_vec_len") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(rt_name, "rt_b_f32_vec_len") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(rt_name, "rt_b_i32_vec_len") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(rt_name, "rt_b_u8_vec_len") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(rt_name, "rt_b_char_code") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_char_code_at") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_string_eq_at") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_string_find") or
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_f64_lt") or
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_f64_gt") or
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_f64_eq") or
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_i32_vec_ref") or
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_u8_vec_ref") or
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_u8_vec_find") or
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_u8_vec_sum") or
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_slice_ref") or
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_slice_eq") or
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_slice_chk") or
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_map_get_str_range") or
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_str_range_eq") or
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_map_has") or
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_map_get") or
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_map_get_raw") or
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_map_has_raw") or
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_map_get_sym_raw") or
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_map_has_sym_raw") or
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_bytes_byte") or
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_bytes_u32_at") or
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_bytes_find_byte") or
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_bytes_skip_ws") or
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_unix_close") or
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_rem_slot") or
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_arena_enter") or
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_arena_exit_mv") or
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_arena_unwind_to") or
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_arena_unwind_to_depth") or
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_f64_unbox") or
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_val_to_i64") or
                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_val_to_raw_i64") or
                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_recv_stash_take") or
                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_recv_stash_put") or
                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_recv_deadline") or
                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_lt") or
                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_gt") or
                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_b_le") or
                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_b_ge") or
                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_b_num_eq") or
                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                            al_equal(rt_name, "rt_b_nth") or
                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                al_equal(rt_name, "rt_f64_both") or
                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                    al_equal(rt_name, "rt_big_cmp_abs") or
                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                        al_equal(rt_name, "rt_el_core") or
                                                                                                                                                                                                                                                                                                                                                                                                        (al_equal(rt_name, "rt_ryu_ent_mv") or al_equal(rt_name, "rt_sha256_blocks_shani"))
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
                            )
                        )
                    )
                )
            )
        )
    )

# Lookup table for 0- and 1-argument fixed-arity runtime helpers (delegates >=2 to -2).
def xa_be_x64_rt_fixed_arity_1(rt_name):
    if (al_equal(rt_name, "rt_b_make_map") or
        al_equal(rt_name, "rt_b_read_line") or
        al_equal(rt_name, "rt_b_cli_args") or
        al_equal(rt_name, "rt_b_sys_argv") or
        al_equal(rt_name, "rt_b_sys_time_ns") or
        al_equal(rt_name, "rt_b_sys_getcwd") or
        al_equal(rt_name, "rt_b_self") or
        al_equal(rt_name, "rt_b_recv") or
        al_equal(rt_name, "rt_b_recv_stash_take") or
        al_equal(rt_name, "rt_arena_enter") or
        al_equal(rt_name, "rt_arena_exit_mv")):
        return 0
    elif (al_equal(rt_name, "rt_b_car") or
        al_equal(rt_name, "rt_b_cdr") or
        al_equal(rt_name, "rt_b_cadr") or
        al_equal(rt_name, "rt_b_cddr") or
        al_equal(rt_name, "rt_b_caar") or
        al_equal(rt_name, "rt_b_cdar") or
        al_equal(rt_name, "rt_b_null") or
        al_equal(rt_name, "rt_b_not") or
        al_equal(rt_name, "rt_b_pairp") or
        al_equal(rt_name, "rt_b_symbolp") or
        al_equal(rt_name, "rt_b_stringp") or
        al_equal(rt_name, "rt_b_numberp") or
        al_equal(rt_name, "rt_b_functionp") or
        al_equal(rt_name, "rt_b_vecp") or
        al_equal(rt_name, "rt_b_mapp") or
        al_equal(rt_name, "rt_b_pidp") or
        al_equal(rt_name, "rt_b_slicep") or
        al_equal(rt_name, "rt_b_futurep") or
        al_equal(rt_name, "rt_b_f64p") or
        al_equal(rt_name, "rt_b_f64_vecp") or
        al_equal(rt_name, "rt_b_i64_vecp") or
        al_equal(rt_name, "rt_b_f32_vecp") or
        al_equal(rt_name, "rt_b_i32_vecp") or
        al_equal(rt_name, "rt_b_u8_vecp") or
        al_equal(rt_name, "rt_b_len") or
        al_equal(rt_name, "rt_b_length") or
        al_equal(rt_name, "rt_b_vec_len") or
        al_equal(rt_name, "rt_b_string_length") or
        al_equal(rt_name, "rt_b_slice_len") or
        al_equal(rt_name, "rt_b_map_len") or
        al_equal(rt_name, "rt_b_map_keys") or
        al_equal(rt_name, "rt_b_map_from_pairs") or
        al_equal(rt_name, "rt_b_reverse") or
        al_equal(rt_name, "rt_b_str") or
        al_equal(rt_name, "rt_b_sym") or
        al_equal(rt_name, "rt_b_int") or
        al_equal(rt_name, "rt_b_char_code") or
        al_equal(rt_name, "rt_b_string_downcase") or
        al_equal(rt_name, "rt_b_string_to_symbol") or
        al_equal(rt_name, "rt_b_symbol_to_string") or
        al_equal(rt_name, "rt_b_string_to_number") or
        al_equal(rt_name, "rt_b_number_to_string") or
        al_equal(rt_name, "rt_b_f64") or
        al_equal(rt_name, "rt_b_f64_to_int") or
        al_equal(rt_name, "rt_b_f64_to_str") or
        al_equal(rt_name, "rt_f64_to_str_raw") or
        al_equal(rt_name, "rt_b_f64_sqrt") or
        al_equal(rt_name, "rt_b_format_sexp") or
        al_equal(rt_name, "rt_b_format_program") or
        al_equal(rt_name, "rt_b_parse_lisp") or
        al_equal(rt_name, "rt_b_sha256") or
        al_equal(rt_name, "rt_b_read_file") or
        al_equal(rt_name, "rt_b_mmap_file") or
        al_equal(rt_name, "rt_b_write_stdout") or
        al_equal(rt_name, "rt_b_sys_stat") or
        al_equal(rt_name, "rt_b_sys_lstat") or
        al_equal(rt_name, "rt_b_sys_readlink") or
        al_equal(rt_name, "rt_b_sys_mkdir") or
        al_equal(rt_name, "rt_b_sys_unlink") or
        al_equal(rt_name, "rt_b_sys_readdir") or
        al_equal(rt_name, "rt_b_xa_try") or
        al_equal(rt_name, "rt_b_force") or
        al_equal(rt_name, "rt_b_future") or
        al_equal(rt_name, "rt_b_par_run") or
        al_equal(rt_name, "rt_b_monitor") or
        al_equal(rt_name, "rt_b_recv_timeout") or
        al_equal(rt_name, "rt_b_recv_deadline") or
        al_equal(rt_name, "rt_b_recv_mbox_raw") or
        al_equal(rt_name, "rt_b_recv_stash_put") or
        al_equal(rt_name, "rt_b_unix_listen") or
        al_equal(rt_name, "rt_b_unix_accept") or
        al_equal(rt_name, "rt_b_unix_connect") or
        al_equal(rt_name, "rt_b_unix_read_line") or
        al_equal(rt_name, "rt_b_unix_close") or
        al_equal(rt_name, "rt_b_proc_spawn") or
        al_equal(rt_name, "rt_b_proc_read_line") or
        al_equal(rt_name, "rt_b_proc_wait") or
        al_equal(rt_name, "rt_b_bytes_byte") or
        al_equal(rt_name, "rt_b_bytes_u32") or
        al_equal(rt_name, "rt_b_bytes_u64") or
        al_equal(rt_name, "rt_b_bytes_concat") or
        al_equal(rt_name, "rt_b_slice_to_string") or
        al_equal(rt_name, "rt_b_slice_to_symbol") or
        al_equal(rt_name, "rt_b_f64_vec_from_list") or
        al_equal(rt_name, "rt_b_f64_vec_len") or
        al_equal(rt_name, "rt_b_f64_vec_sum") or
        al_equal(rt_name, "rt_b_i64_vec_from_list") or
        al_equal(rt_name, "rt_b_i64_vec_len") or
        al_equal(rt_name, "rt_b_i64_vec_sum") or
        al_equal(rt_name, "rt_b_f32_vec_from_list") or
        al_equal(rt_name, "rt_b_f32_vec_len") or
        al_equal(rt_name, "rt_b_f32_vec_sum") or
        al_equal(rt_name, "rt_b_i32_vec_from_list") or
        al_equal(rt_name, "rt_b_i32_vec_len") or
        al_equal(rt_name, "rt_b_i32_vec_sum") or
        al_equal(rt_name, "rt_b_u8_vec_from_list") or
        al_equal(rt_name, "rt_b_u8_vec_len") or
        al_equal(rt_name, "rt_b_u8_vec_sum") or
        al_equal(rt_name, "rt_alloc") or
        al_equal(rt_name, "rt_neg") or
        al_equal(rt_name, "rt_arena_exit") or
        al_equal(rt_name, "rt_f64_unbox") or
        al_equal(rt_name, "rt_f64_box") or
        al_equal(rt_name, "rt_f64_box_slow") or
        al_equal(rt_name, "rt_val_to_i64") or
        al_equal(rt_name, "rt_val_to_raw_i64") or
        al_equal(rt_name, "rt_i64_to_val") or
        al_equal(rt_name, "rt_unwind_return") or
        al_equal(rt_name, "rt_fbip_reverse") or
        al_equal(rt_name, "rt_sb_longjmp") or
        al_equal(rt_name, "rt_u64_to_val")):
        return 1
    else:
        return xa_be_x64_rt_fixed_arity_2(rt_name)

# Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity runtime helpers, or -1 if unknown.
def xa_be_x64_rt_fixed_arity_2(rt_name):
    if (al_equal(rt_name, "rt_b_cons") or
        al_equal(rt_name, "rt_b_eq") or
        al_equal(rt_name, "rt_b_equal") or
        al_equal(rt_name, "rt_b_at") or
        al_equal(rt_name, "rt_b_nth") or
        al_equal(rt_name, "rt_b_elt") or
        al_equal(rt_name, "rt_b_assoc") or
        al_equal(rt_name, "rt_b_member") or
        al_equal(rt_name, "rt_b_vec_ref") or
        al_equal(rt_name, "rt_b_map_get") or
        al_equal(rt_name, "rt_b_map_has") or
        al_equal(rt_name, "rt_b_map_del") or
        al_equal(rt_name, "rt_b_map_get_raw") or
        al_equal(rt_name, "rt_b_map_has_raw") or
        al_equal(rt_name, "rt_b_map_get_sym_raw") or
        al_equal(rt_name, "rt_b_map_has_sym_raw") or
        al_equal(rt_name, "rt_b_map_merge") or
        al_equal(rt_name, "rt_b_char_code_at") or
        al_equal(rt_name, "rt_b_string_ref") or
        al_equal(rt_name, "rt_b_string_join") or
        al_equal(rt_name, "rt_b_write_file") or
        al_equal(rt_name, "rt_b_append_file") or
        al_equal(rt_name, "rt_b_write_elf_raw") or
        al_equal(rt_name, "rt_b_make_pid") or
        al_equal(rt_name, "rt_b_spawn") or
        al_equal(rt_name, "rt_b_send") or
        al_equal(rt_name, "rt_b_node_listen") or
        al_equal(rt_name, "rt_b_pmap") or
        al_equal(rt_name, "rt_b_pmap_vec") or
        al_equal(rt_name, "rt_b_sys_rename") or
        al_equal(rt_name, "rt_b_sys_exec") or
        al_equal(rt_name, "rt_b_proc_write") or
        al_equal(rt_name, "rt_b_unix_write") or
        al_equal(rt_name, "rt_b_slice_ref") or
        al_equal(rt_name, "rt_b_slice_eq") or
        al_equal(rt_name, "rt_b_hmac_sha256") or
        al_equal(rt_name, "rt_b_bytes_u32_at") or
        al_equal(rt_name, "rt_b_bytes_u64_at") or
        al_equal(rt_name, "rt_b_bytes_i64_at") or
        al_equal(rt_name, "rt_b_bytes_skip_ws") or
        al_equal(rt_name, "rt_b_bytes_scan_atom") or
        al_equal(rt_name, "rt_b_fx_add") or
        al_equal(rt_name, "rt_b_fx_sub") or
        al_equal(rt_name, "rt_b_fx_mul") or
        al_equal(rt_name, "rt_b_fx_div") or
        al_equal(rt_name, "rt_b_fx_mod") or
        al_equal(rt_name, "rt_b_fx_lt") or
        al_equal(rt_name, "rt_b_fx_gt") or
        al_equal(rt_name, "rt_b_fx_le") or
        al_equal(rt_name, "rt_b_fx_ge") or
        al_equal(rt_name, "rt_b_fx_eq") or
        al_equal(rt_name, "rt_b_fxand") or
        al_equal(rt_name, "rt_b_fxor") or
        al_equal(rt_name, "rt_b_fxxor") or
        al_equal(rt_name, "rt_b_fxshl") or
        al_equal(rt_name, "rt_b_fxshr") or
        al_equal(rt_name, "rt_b_lt") or
        al_equal(rt_name, "rt_b_gt") or
        al_equal(rt_name, "rt_b_le") or
        al_equal(rt_name, "rt_b_ge") or
        al_equal(rt_name, "rt_b_num_eq") or
        al_equal(rt_name, "rt_b_f64_add") or
        al_equal(rt_name, "rt_b_f64_sub") or
        al_equal(rt_name, "rt_b_f64_mul") or
        al_equal(rt_name, "rt_b_f64_div") or
        al_equal(rt_name, "rt_b_f64_lt") or
        al_equal(rt_name, "rt_b_f64_gt") or
        al_equal(rt_name, "rt_b_f64_eq") or
        al_equal(rt_name, "rt_b_f64_vec_ref") or
        al_equal(rt_name, "rt_b_f64_vec_dot") or
        al_equal(rt_name, "rt_b_f64_vec_add") or
        al_equal(rt_name, "rt_b_f64_vec_mul") or
        al_equal(rt_name, "rt_b_f64_vec_scale") or
        al_equal(rt_name, "rt_b_i64_vec_make") or
        al_equal(rt_name, "rt_b_i64_vec_ref") or
        al_equal(rt_name, "rt_b_f32_vec_make") or
        al_equal(rt_name, "rt_b_f32_vec_ref") or
        al_equal(rt_name, "rt_b_f32_vec_dot") or
        al_equal(rt_name, "rt_b_f32_vec_add") or
        al_equal(rt_name, "rt_b_f32_vec_scale") or
        al_equal(rt_name, "rt_b_i32_vec_make") or
        al_equal(rt_name, "rt_b_i32_vec_ref") or
        al_equal(rt_name, "rt_b_i32_vec_add") or
        al_equal(rt_name, "rt_b_i32_vec_dot") or
        al_equal(rt_name, "rt_b_u8_vec_make") or
        al_equal(rt_name, "rt_b_u8_vec_ref") or
        al_equal(rt_name, "rt_add2") or
        al_equal(rt_name, "rt_sub2") or
        al_equal(rt_name, "rt_mul2") or
        al_equal(rt_name, "rt_div2") or
        al_equal(rt_name, "rt_mod2") or
        al_equal(rt_name, "rt_cmp") or
        al_equal(rt_name, "rt_cmp_i") or
        al_equal(rt_name, "rt_equal_bool") or
        al_equal(rt_name, "rt_str_append2") or
        al_equal(rt_name, "rt_rem_slot") or
        al_equal(rt_name, "rt_arena_unwind_to") or
        al_equal(rt_name, "rt_arena_unwind_to_depth") or
        al_equal(rt_name, "rt_vref_f64s") or
        al_equal(rt_name, "rt_vref_i64s") or
        al_equal(rt_name, "rt_cstr_to_num") or
        al_equal(rt_name, "rt_call_clo_vec")):
        return 2
    elif (al_equal(rt_name, "rt_b_vec_set") or
        al_equal(rt_name, "rt_b_map_put") or
        al_equal(rt_name, "rt_b_put") or
        al_equal(rt_name, "rt_b_substring") or
        al_equal(rt_name, "rt_b_string_eq_at") or
        al_equal(rt_name, "rt_b_string_find") or
        al_equal(rt_name, "rt_b_slice") or
        al_equal(rt_name, "rt_b_node_connect") or
        al_equal(rt_name, "rt_b_xa_jit_call") or
        al_equal(rt_name, "rt_b_bytes_patch_u32") or
        al_equal(rt_name, "rt_b_bytes_write_file") or
        al_equal(rt_name, "rt_b_bytes_find_byte") or
        al_equal(rt_name, "rt_b_unix_read_line_bounded") or
        al_equal(rt_name, "rt_b_unix_write_bounded") or
        al_equal(rt_name, "rt_b_f64_vec_axpy") or
        al_equal(rt_name, "rt_b_f64_vec_set") or
        al_equal(rt_name, "rt_b_i64_vec_set") or
        al_equal(rt_name, "rt_b_f32_vec_set") or
        al_equal(rt_name, "rt_b_i32_vec_set") or
        al_equal(rt_name, "rt_b_u8_vec_set") or
        al_equal(rt_name, "rt_b_u8_vec_find") or
        al_equal(rt_name, "rt_call_clo") or
        al_equal(rt_name, "rt_fbip_vec_set") or
        al_equal(rt_name, "rt_fbip_map_put") or
        al_equal(rt_name, "rt_slice_chk") or
        al_equal(rt_name, "rt_str_range_to_str") or
        al_equal(rt_name, "rt_str_range_to_sym") or
        al_equal(rt_name, "rt_sha256_blocks_shani")):
        return 3
    elif (al_equal(rt_name, "rt_b_pfold") or
        al_equal(rt_name, "rt_alloc_clo") or
        al_equal(rt_name, "rt_map_get_str_range") or
        al_equal(rt_name, "rt_str_range_eq") or
        al_equal(rt_name, "rt_clone_thread")):
        return 4
    elif al_equal(rt_name, "rt_jit_invoke_tramp"):
        return 7
    else:
        return -1

# Build the runtime ABI descriptor (name, arity, variadic-p, gc-p, clobbers, kind)
# driving MIR safepoint flags and call.rt / tailcall.rt lowering.
def xa_be_x64_rt_abi(rt_name):
    var_p = xa_be_x64_rt_variadic_p(rt_name)
    arity = (-1 if al_truthy(var_p) else xa_be_x64_rt_fixed_arity_1(rt_name))
    gc_p = al_bool((not al_truthy(xa_be_x64_rt_nogc_p(rt_name))))
    clobs = xa_be_x64_c_clobbers()
    kind = (sym("variadic") if al_truthy(var_p) else sym("fixed"))
    return [rt_name, arity, var_p, gc_p, clobs, kind]

# Map an x86-64 GPR name ("rax".."r15") to its hardware encoding index 0..15, or -1.
def xa_be_x64_gpr_id(rname):
    if (not stringp(rname)):
        return -1
    else:
        n = al_len(rname)
        if al_num_eq(n, 3):
            if (not al_num_eq(al_at(rname, 0), 114)):
                return -1
            else:
                __xar_case_k = al_at(rname, 1)
                if al_equal(__xar_case_k, 97):
                    if al_num_eq(al_at(rname, 2), 120):
                        return 0
                    else:
                        return -1
                elif al_equal(__xar_case_k, 99):
                    if al_num_eq(al_at(rname, 2), 120):
                        return 1
                    else:
                        return -1
                elif al_equal(__xar_case_k, 100):
                    __xar_case_k_2 = al_at(rname, 2)
                    if al_equal(__xar_case_k_2, 120):
                        return 2
                    elif al_equal(__xar_case_k_2, 105):
                        return 7
                    else:
                        return -1
                elif al_equal(__xar_case_k, 98):
                    __xar_case_k_2 = al_at(rname, 2)
                    if al_equal(__xar_case_k_2, 120):
                        return 3
                    elif al_equal(__xar_case_k_2, 112):
                        return 5
                    else:
                        return -1
                elif al_equal(__xar_case_k, 115):
                    __xar_case_k_2 = al_at(rname, 2)
                    if al_equal(__xar_case_k_2, 112):
                        return 4
                    elif al_equal(__xar_case_k_2, 105):
                        return 6
                    else:
                        return -1
                elif al_equal(__xar_case_k, 49):
                    c2 = al_at(rname, 2)
                    if ((c2 >= 48) and (c2 <= 53)):
                        return al_wrap((10 + al_wrap((c2 - 48))))
                    else:
                        return -1
                else:
                    return -1
        elif al_num_eq(n, 2):
            if (not al_num_eq(al_at(rname, 0), 114)):
                return -1
            else:
                __xar_case_k = al_at(rname, 1)
                if al_equal(__xar_case_k, 56):
                    return 8
                elif al_equal(__xar_case_k, 57):
                    return 9
                else:
                    return -1
        else:
            return -1

# Map an x86-64 XMM register name ("xmm0".."xmm15") to its index 0..15, or -1.
def xa_be_x64_xmm_id(rname):
    if (not stringp(rname)):
        return -1
    else:
        n = al_len(rname)
        if (al_num_eq(n, 4) and
            al_num_eq(al_at(rname, 0), 120) and
            al_num_eq(al_at(rname, 1), 109) and
            al_num_eq(al_at(rname, 2), 109)):
            c3 = al_at(rname, 3)
            if ((c3 >= 48) and (c3 <= 57)):
                return al_wrap((c3 - 48))
            else:
                return -1
        elif (al_num_eq(n, 5) and
            al_num_eq(al_at(rname, 0), 120) and
            al_num_eq(al_at(rname, 1), 109) and
            al_num_eq(al_at(rname, 2), 109) and
            al_num_eq(al_at(rname, 3), 49)):
            c4 = al_at(rname, 4)
            if ((c4 >= 48) and (c4 <= 53)):
                return al_wrap((10 + al_wrap((c4 - 48))))
            else:
                return -1
        else:
            return -1

# Parse a 256-bit "ymmN" edge-copy location name (tagged by `xa-be-x64-ymm-loc` for 32-byte vector vregs) to its
# register id, or -1.
def xa_be_x64_ymm_id(rname):
    if (not stringp(rname)):
        return -1
    else:
        n = al_len(rname)
        if (al_num_eq(n, 4) and
            al_num_eq(al_at(rname, 0), 121) and
            al_num_eq(al_at(rname, 1), 109) and
            al_num_eq(al_at(rname, 2), 109)):
            c3 = al_at(rname, 3)
            if ((c3 >= 48) and (c3 <= 57)):
                return al_wrap((c3 - 48))
            else:
                return -1
        elif (al_num_eq(n, 5) and
            al_num_eq(al_at(rname, 0), 121) and
            al_num_eq(al_at(rname, 1), 109) and
            al_num_eq(al_at(rname, 2), 109) and
            al_num_eq(al_at(rname, 3), 49)):
            c4 = al_at(rname, 4)
            if ((c4 >= 48) and (c4 <= 53)):
                return al_wrap((10 + al_wrap((c4 - 48))))
            else:
                return -1
        else:
            return -1

# Retag an XMM register location of a 32-byte vector vreg as "ymmN" so parallel copies move all 256 bits; a
# 256-bit vector is never spilled (its 16-byte slots cannot hold it), so any other location fails closed.
def xa_be_x64_ymm_loc(loc):
    xid = xa_be_x64_xmm_id(loc)
    if (xid >= 0):
        return ("ymm" + str(xid))
    else:
        raise RuntimeError(("x64 SIMD: 256-bit vector not register-resident at a block edge: " + format_sexp(loc)))

# Frame descriptor:
# (vec 'x64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
#      stage-start saved-roots-regs saved-raw-offs raw-off-map
#      tmp0-off tmp1-off tmp2-off tmp3-off raw-sub total-frame-bytes vrep-m has-simd live-m
#      prof-fid prof-off alloca-base alloca-map
#      pos-after-prof top-used xloc-map)
# Frame accessor: whether the prologue emits a GC-scanned counted slot header.
def xa_be_x64_fr_counted_p(fr):
    return al_at(fr, 1)

# Frame accessor: whether the function omits push rbp / mov rbp, rsp completely.
def xa_be_x64_fr_frameless_p(fr):
    return al_at(fr, 2)

# Frame accessor: count of RA-assigned GC spill slots plus saved callee-root slots.
def xa_be_x64_fr_n_gc_ra(fr):
    return al_at(fr, 3)

# Frame accessor: peak GC-rooted call/closure/arena staging slots needed in this function.
def xa_be_x64_fr_max_stage(fr):
    return al_at(fr, 4)

# Frame accessor: total GC-scanned qwords pushed below rbp (RA GC slots + staging slots).
def xa_be_x64_fr_n_tot(fr):
    return al_at(fr, 5)

# Frame accessor: starting GC-slot index of the reusable call/closure staging area.
def xa_be_x64_fr_stage_start(fr):
    return al_at(fr, 6)

# Frame accessor: ordered list of callee-saved root GPR names preserved across the call.
def xa_be_x64_fr_saved_roots(fr):
    return al_at(fr, 7)

# Frame accessor: (reg . rbp-disp) pairs for saving callee-saved roots in uncounted frames.
def xa_be_x64_fr_saved_raw_offs(fr):
    return al_at(fr, 8)

# Frame accessor: map from RA raw/SIMD spill slot index to negative rbp byte displacement.
def xa_be_x64_fr_raw_map(fr):
    return al_at(fr, 9)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp0.
def xa_be_x64_fr_tmp0(fr):
    return al_at(fr, 10)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp1.
def xa_be_x64_fr_tmp1(fr):
    return al_at(fr, 11)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp2.
def xa_be_x64_fr_tmp2(fr):
    return al_at(fr, 12)

# Frame accessor: rbp offset of 16B-aligned backend scratch region tmp3.
def xa_be_x64_fr_tmp3(fr):
    return al_at(fr, 13)

# Frame accessor: bytes to subtract from rsp below the pushed GC header+slots.
def xa_be_x64_fr_raw_sub(fr):
    return al_at(fr, 14)

# Frame accessor: total 16B-aligned frame bytes allocated below saved rbp.
def xa_be_x64_fr_tot_bytes(fr):
    return al_at(fr, 15)

# Frame accessor: map from vreg id to normalized representation (e.g. "simd", "f64", "val").
def xa_be_x64_fr_vrep_m(fr):
    return al_at(fr, 16)

# Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte XMM save/restore.
def xa_be_x64_fr_has_simd(fr):
    return al_at(fr, 17)

# Frame accessor: set of vreg ids with non-negative live intervals (filters dead defs/params).
def xa_be_x64_fr_live_m(fr):
    return al_at(fr, 18)

# Frame accessor: numeric profiler function id from (prof-fid N), or nil when unprofiled.
def xa_be_x64_fr_prof_fid(fr):
    return al_at(fr, 19)

# Frame accessor: rbp offset of the 8-byte RDTSC entry timestamp slot when profiling is enabled.
def xa_be_x64_fr_prof_off(fr):
    return al_at(fr, 20)

# Frame accessor: lowest negative rbp displacement anchoring l.alloca raw stack buffers.
def xa_be_x64_fr_alloca_base(fr):
    return al_at(fr, 21)

# Frame accessor: map from l.alloca destination vreg name to byte offset from alloca-base.
def xa_be_x64_fr_alloca_map(fr):
    return al_at(fr, 22)

# Frame accessor: frame byte offset immediately after the optional profiler timestamp slot.
def xa_be_x64_fr_pos_after_prof(fr):
    return al_at(fr, 23)

# Frame accessor: total bytes occupied by GC header and slots above the raw frame area.
def xa_be_x64_fr_top_used(fr):
    return al_at(fr, 24)

# Frame accessor: pre-resolved map from AIR vreg name directly to its concrete x86-64 operand.
def xa_be_x64_fr_xloc_map(fr):
    return al_at(fr, 25)

# Test whether an AIR attribute list carries a truthy boolean flag (bare or (key val)).
def xa_be_x64_attr_flag_p(attrs, key):
    h = xa_air_v_get_attr(attrs, key)
    if (h is None):
        return xa_air_v_has_attr_p(attrs, key)
    else:
        return al_bool((not (tail(h) is None)))

# True when operand `op` is a vreg defined by `l.shl x k` with a constant 3 <= k < 64: its low three bits are
# already zero, so an `l.fix.word` tag mask on it is a no-op.
def xa_be_x64_op_shl3_p(op, air_fn):
    if (not al_eq(xa_air_v_op_tag(op), sym("var"))):
        return None
    else:
        ve = xa_air_v_val_entry(xa_air_v_op_arg1(op), xa_air_fn_valtbl(air_fn))
        if ((ve is None) or
            (not al_equal(str(nth(5, ve)), "l.shl")) or
            (not numberp(nth(3, ve))) or
            (not numberp(nth(4, ve))) or
            (nth(3, ve) < 0) or
            (nth(4, ve) < 0) or
            (nth(3, ve) >= xa_air_v_nblks(xa_air_fn_blocks(air_fn)))):
            return None
        else:
            blk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), nth(3, ve))
            insts = xa_air_blk_insts(blk)
            dins = (xa_air_v_inst_at(insts, nth(4, ve)) if (nth(4, ve) < xa_air_v_ninsts(insts)) else None)
            dds = (None if (dins is None) else xa_air_inst_dsts(dins))
            a = (None if (dins is None) else xa_air_inst_args(dins))
            return (
                al_bool((not (dins is None))) and
                (
                    al_equal(str(xa_air_inst_op(dins)), "l.shl") and
                    (
                        pairp(dds) and
                        (
                            al_bool((tail(dds) is None)) and
                            (
                                al_equal(xa_air_v_dst_name(head(dds)), xa_air_v_op_arg1(op)) and
                                (
                                    al_equal(str(xa_air_v_dst_type(head(dds))), "i64") and
                                    (
                                        pairp(a) and
                                        (
                                            pairp(tail(a)) and
                                            (
                                                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) and
                                                (
                                                    numberp(xa_air_v_op_arg1(nth(1, a))) and
                                                    (al_bool((xa_air_v_op_arg1(nth(1, a)) >= 3)) and al_bool((xa_air_v_op_arg1(nth(1, a)) < 64)))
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

# Verify all switch arm keys are fixnum-sized integers and find their [min, max] bounds.
def xa_be_x64_switch_jtbl_scan(arms, scrut_val_p, mn, mx, n):
    if (arms is None):
        return [n, mn, mx]
    else:
        key = xa_air_v_op_arg1(head(arms))
        if ((not numberp(key)) or f64p(key) or (not al_truthy(xa_be_x64_fixnum_fits(key)))):
            return None
        else:
            nmn = (key if ((mn is None) or (key < mn)) else mn)
            nmx = (key if ((mx is None) or (key > mx)) else mx)
            return xa_be_x64_switch_jtbl_scan(tail(arms), scrut_val_p, nmn, nmx, al_wrap((n + 1)))

# Decide whether a switch terminator qualifies for dense jump-table lowering
# (>=4 integer arms, span <= 256, density <= 2*n + 8) and extract its dispatch descriptor.
def xa_be_x64_switch_jtbl_info(args, valtbl):
    if (not pairp(args)):
        return None
    else:
        op_scrut = head(args)
        sty = xa_air_v_op_type(op_scrut, valtbl)
        scrut_val_p = xa_air_v_type_is_p(sty, "val")
        rev_rest = reverse(tail(args))
        def_bref = head(rev_rest)
        arms = reverse(tail(rev_rest))
        sc = xa_be_x64_switch_jtbl_scan(arms, scrut_val_p, None, None, 0)
        if (sc is None):
            return None
        else:
            n = nth(0, sc)
            mn = nth(1, sc)
            mx = nth(2, sc)
            span = ((mx - mn) + 1)
            if ((n >= 4) and (span > 0) and (span <= 256) and (span <= (al_wrap((2 * n)) + 8))):
                return [op_scrut, scrut_val_p, mn, span, arms, def_bref]
            else:
                return None

# Scan allocated vregs to find the highest raw-slot index and mark which slots hold 16B SIMD values.
def xa_be_x64_scan_raw_slots(vregs, i, n, loc_map, simd_m, max_idx):
    if (i >= n):
        return cons(simd_m, max_idx)
    else:
        vr = al_vec_ref(vregs, i)
        vid = xa_air_ra_vreg_id(vr)
        rep = xa_air_ra_vreg_rep(vr)
        loc = loc_map.get(vid)
        if ((not (loc is None)) and al_truthy(xa_air_ra_raw_slot_p(loc))):
            sidx = nth(1, loc)
            nmax = (sidx if (sidx > max_idx) else max_idx)
            nsm = (map_put(simd_m, sidx, True) if al_equal(rep, "simd") else simd_m)
            return xa_be_x64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, nsm, nmax)
        else:
            return xa_be_x64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, simd_m, max_idx)

# Detect whether any MIR vreg has "simd" representation so XMM helpers preserve full 128-bit lanes.
def xa_be_x64_vregs_has_simd_p(vregs, i, n):
    if (i >= n):
        return None
    elif al_equal(xa_air_ra_vreg_rep(al_vec_ref(vregs, i)), "simd"):
        return True
    else:
        return xa_be_x64_vregs_has_simd_p(vregs, al_wrap((i + 1)), n)

# Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
def xa_be_x64_split_raw_slots(i: int, max_idx: int, simd_m, s16_acc: XaBeX64I64List, s8_acc: XaBeX64I64List) -> tuple[XaBeX64I64List, XaBeX64I64List]:
    if (i > max_idx):
        return cons(reverse(s16_acc), reverse(s8_acc))
    elif (i in simd_m):
        return xa_be_x64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, cons(i, s16_acc), s8_acc)
    else:
        return xa_be_x64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, s16_acc, cons(i, s8_acc))

# Assign 16-byte-aligned negative rbp offsets to each SIMD raw spill slot.
def xa_be_x64_map_16b_slots(slots: XaBeX64I64List, base_pos: int, m: XaBeX64SlotMap) -> XaBeX64SlotMap:
    if (slots is None):
        return m
    else:
        npos = al_wrap((base_pos + 16))
        return xa_be_x64_map_16b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))

# Assign 8-byte negative rbp offsets to each scalar raw spill slot.
def xa_be_x64_map_8b_slots(slots: XaBeX64I64List, base_pos: int, m: XaBeX64SlotMap) -> XaBeX64SlotMap:
    if (slots is None):
        return m
    else:
        npos = al_wrap((base_pos + 8))
        return xa_be_x64_map_8b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))

# Unwrap RA saved-root entries into a plain list of callee-saved GPR names.
def xa_be_x64_extract_root_regs(saved_roots, acc: XaBeX64StrList) -> XaBeX64StrList:
    if (saved_roots is None):
        return reverse(acc)
    else:
        it = head(saved_roots)
        r = (tail(it) if pairp(it) else it)
        return xa_be_x64_extract_root_regs(tail(saved_roots), cons(r, acc))

# Assign 8-byte negative rbp save offsets for callee-saved roots in uncounted frames.
def xa_be_x64_map_saved_regs(regs: XaBeX64StrList, base_pos: int, acc: XaBeX64RegOffList) -> XaBeX64RegOffList:
    if (regs is None):
        return reverse(acc)
    else:
        npos = al_wrap((base_pos + 8))
        return xa_be_x64_map_saved_regs(tail(regs), npos, cons(cons(head(regs), al_wrap((0 - npos))), acc))

# Count GPR versus FP/SIMD function parameters to detect SysV register overflow (>6 GPR or >8 XMM).
def xa_be_x64_count_params_kinds(params, gcnt: int, fcnt: int) -> XaBeX64I64Pair:
    if (params is None):
        return cons(gcnt, fcnt)
    else:
        pty = xa_air_v_param_type(head(params))
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (pty is None) else pty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return xa_be_x64_count_params_kinds(tail(params), gcnt, al_wrap((fcnt + 1)))
        else:
            return xa_be_x64_count_params_kinds(tail(params), al_wrap((gcnt + 1)), fcnt)

# Count GPR versus FP/SIMD call arguments to detect extra-arg staging needs.
def xa_be_x64_count_args_kinds(args, gcnt: int, fcnt: int, valtbl) -> XaBeX64I64Pair:
    if (args is None):
        return cons(gcnt, fcnt)
    else:
        oty = xa_air_v_op_type(head(args), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return xa_be_x64_count_args_kinds(tail(args), gcnt, al_wrap((fcnt + 1)), valtbl)
        else:
            return xa_be_x64_count_args_kinds(tail(args), al_wrap((gcnt + 1)), fcnt, valtbl)

# Return true if a call's arguments exceed x86-64's 6 GPR or 8 XMM argument registers.
def xa_be_x64_extra_args_need_p(args, valtbl):
    kc = xa_be_x64_count_args_kinds(args, 0, 0, valtbl)
    return (al_bool((head(kc) > 6)) or al_bool((tail(kc) > 8)))

# Check whether a resolved parallel-copy sequence touches frame-relative scratch slots.
def xa_be_x64_movs_need_tmp_p(movs):
    if (movs is None):
        return None
    elif al_truthy((
        lambda d, s:
            (
                (
                    pairp(d) and
                    (
                        al_eq(head(d), sym("scratch-slot")) or
                        (
                            al_eq(head(d), sym("fp-tmp")) or
                            (
                                al_eq(head(d), sym("fp-tmp2")) or
                                (
                                    al_eq(head(d), sym("simd-tmp")) or
                                    (al_eq(head(d), sym("simd-tmp2")) or al_eq(head(d), sym("ymm-tmp")))
                                )
                            )
                        )
                    )
                ) or
                (
                    pairp(s) and
                    (
                        al_eq(head(s), sym("scratch-slot")) or
                        (
                            al_eq(head(s), sym("fp-tmp")) or
                            (
                                al_eq(head(s), sym("fp-tmp2")) or
                                (
                                    al_eq(head(s), sym("simd-tmp")) or
                                    (al_eq(head(s), sym("simd-tmp2")) or al_eq(head(s), sym("ymm-tmp")))
                                )
                            )
                        )
                    )
                )
            )
    )(nth(1, head(movs)), nth(2, head(movs)))):
        return True
    else:
        return xa_be_x64_movs_need_tmp_p(tail(movs))

# Check whether any RA-generated parallel copy in the function requires frame scratch slots.
def xa_be_x64_parcopies_need_tmp_p(pcs):
    if (pcs is None):
        return None
    elif al_truthy(xa_be_x64_movs_need_tmp_p(nth(2, head(pcs)))):
        return True
    else:
        return xa_be_x64_parcopies_need_tmp_p(tail(pcs))

# Scan all blocks to determine if any instruction or terminator can invoke a runtime/callee
# (disqualifying frameless leaf emission).
def xa_be_x64_fn_has_any_call_p(blks, i, n):
    if (i >= n):
        return None
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        term = xa_air_blk_term(blk)
        tm_op = ("" if (term is None) else str(xa_air_term_op(term)))
        if (al_truthy(xa_be_x64_insts_have_call_p(insts, 0, ni)) or
            al_equal(tm_op, "tailcall.clo") or
            al_equal(tm_op, "tailcall.rt") or
            al_equal(tm_op, "h.catch-ret") or
            (al_equal(tm_op, "trap") and
                pairp(xa_air_term_args(term)) and
                al_equal(str(xa_air_v_op_arg1(head(xa_air_term_args(term)))), "user"))):
            return True
        else:
            return xa_be_x64_fn_has_any_call_p(blks, al_wrap((i + 1)), n)

# Check whether a block's instruction vector contains any call, allocation, WB, arena, catch, or memset op.
def xa_be_x64_insts_have_call_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        if (al_equal(op, "call") or
            al_equal(op, "call.u") or
            al_equal(op, "call.clo") or
            al_equal(op, "call.rt") or
            al_equal(op, "h.mv.call") or
            al_equal(op, "l.alloc") or
            al_equal(op, "l.alloc.fill") or
            al_equal(op, "l.store.wb") or
            al_equal(op, "h.arena.enter") or
            al_equal(op, "h.arena.exit") or
            al_equal(op, "h.catch.enter") or
            al_equal(op, "l.memset") or
            (al_equal(op, "h.clo.new") and (xa_list_len(args) > 1))):
            return True
        else:
            return xa_be_x64_insts_have_call_p(insts, al_wrap((i + 1)), n)

# Compute how many GC-rooted staging qwords one instruction needs across a safepoint
# (closure/variadic argv, multi-value arena exit, closure env capture, or alloc.fill).
def xa_be_x64_inst_stage_need(ins):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    if (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")):
        return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
    elif al_equal(op, "call.rt"):
        rt_name = xa_air_v_callee_name(args)
        if (stringp(rt_name) and al_truthy(xa_be_x64_rt_variadic_p(rt_name))):
            return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
        else:
            return 0
    elif al_equal(op, "h.arena.exit"):
        if (xa_list_len(dsts) > 1):
            return xa_list_len(args)
        else:
            return 0
    elif (al_equal(op, "h.clo.new") and (xa_list_len(args) > 1)):
        return xa_list_len(args)
    elif al_equal(op, "l.alloc.fill"):
        return 1
    else:
        return 0

# Compute GC-rooted staging qwords required by tailcall.clo, variadic tailcall.rt, or user trap.
def xa_be_x64_term_stage_need(term):
    if (term is None):
        return 0
    else:
        op = str(xa_air_term_op(term))
        args = xa_air_term_args(term)
        if al_equal(op, "tailcall.clo"):
            return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
        elif al_equal(op, "tailcall.rt"):
            rt_name = xa_air_v_callee_name(args)
            if (stringp(rt_name) and al_truthy(xa_be_x64_rt_variadic_p(rt_name))):
                return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
            else:
                return 0
        elif al_equal(op, "trap"):
            if (pairp(args) and al_equal(str(xa_air_v_op_arg1(head(args))), "user")):
                return xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
            else:
                return 0
        else:
            return 0

# Compute the maximum staging slot requirement across a single block's instructions.
def xa_be_x64_blk_max_stage(insts, i, n, mx):
    if (i >= n):
        return mx
    else:
        need = xa_be_x64_inst_stage_need(xa_air_v_inst_at(insts, i))
        return xa_be_x64_blk_max_stage(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need))

# Conservatively detect instructions whose lowering may spill a register to [rbp+tmp0..tmp3].
def xa_be_x64_inst_may_use_tmp_p(ins):
    op = str(xa_air_inst_op(ins))
    return (
        al_equal(op, "l.bswap") or
        (
            al_equal(op, "l.rotr32") or
            (
                al_equal(op, "l.cpu.has") or
                (
                    al_equal(op, "l.fence") or
                    (
                        al_equal(op, "l.sys") or
                        (
                            al_equal(op, "l.xchg") or
                            (
                                al_equal(op, "l.xadd") or
                                (
                                    al_equal(op, "l.cas") or
                                    (
                                        al_equal(op, "l.fma") or
                                        (
                                            al_equal(op, "l.fsqrt") or
                                            (
                                                al_equal(op, "l.fadd") or
                                                (
                                                    al_equal(op, "l.fsub") or
                                                    (
                                                        al_equal(op, "l.fmul") or
                                                        (
                                                            al_equal(op, "l.fdiv") or
                                                            (
                                                                al_equal(op, "l.fcmp") or
                                                                (
                                                                    al_equal(op, "l.cvt.i64.f64") or
                                                                    (
                                                                        al_equal(op, "l.cvt.f64.i64") or
                                                                        (
                                                                            al_equal(op, "l.cvt.f32.f64") or
                                                                            (
                                                                                al_equal(op, "l.cvt.f64.f32") or
                                                                                (
                                                                                    al_equal(op, "l.shl") or
                                                                                    (
                                                                                        al_equal(op, "l.shr") or
                                                                                        (
                                                                                            al_equal(op, "l.sar") or
                                                                                            (
                                                                                                al_equal(op, "l.add.ovf") or
                                                                                                (
                                                                                                    al_equal(op, "l.sub.ovf") or
                                                                                                    (
                                                                                                        al_equal(op, "l.mul.ovf") or
                                                                                                        (
                                                                                                            al_equal(op, "l.add.c") or
                                                                                                            (
                                                                                                                al_equal(op, "l.sub.c") or
                                                                                                                (
                                                                                                                    al_equal(op, "l.load") or
                                                                                                                    (
                                                                                                                        al_equal(op, "l.load.imm") or
                                                                                                                        (
                                                                                                                            al_equal(op, "l.load.vol") or
                                                                                                                            (
                                                                                                                                al_equal(op, "l.load.acq") or
                                                                                                                                (
                                                                                                                                    al_equal(op, "l.load.sc") or
                                                                                                                                    (
                                                                                                                                        al_equal(op, "l.loadx") or
                                                                                                                                        (
                                                                                                                                            al_equal(op, "l.store") or
                                                                                                                                            (
                                                                                                                                                al_equal(op, "l.store.rel") or
                                                                                                                                                (
                                                                                                                                                    al_equal(op, "l.store.sc") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(op, "l.storex") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(op, "l.tc.load") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(op, "l.tc.store") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(op, "v.load") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(op, "v.store") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(op, "v.add") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(op, "v.mul") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(op, "v.fma") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(op, "v.cmpeq") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(op, "v.movemask") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(op, "v.broadcast") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(op, "v.reduce") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(op, "l.eq") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(op, "l.ne") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(op, "l.lt") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(op, "l.le") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(op, "l.gt") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(op, "l.ge") or
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_equal(op, "l.ult") or
                                                                                                                                                                                                                                (al_equal(op, "l.ule") or (al_equal(op, "l.ugt") or al_equal(op, "l.uge")))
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

# Conservatively detect terminators (multi-arg tailcalls, jump-table switches, MV ret)
# that may require rbp-relative scratch slots.
def xa_be_x64_term_may_use_tmp_p(tm, valtbl):
    if (tm is None):
        return None
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        return al_or(
            (
                (
                    (
                        lambda kc:
                            (al_bool((head(kc) > 6)) or al_bool((tail(kc) >= 2)))
                    )(xa_be_x64_count_args_kinds(tail(args), 0, 0, valtbl))
                    if pairp(args)
                    else None
                )
                if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt"))
                else None
            ),
            lambda: (
                (
                    al_equal(op, "switch") and
                    (
                        pairp(args) and
                        (
                            al_bool((not al_eq(xa_air_v_op_tag(head(args)), sym("var")))) or
                            al_bool((not (xa_be_x64_switch_jtbl_info(args, valtbl) is None)))
                        )
                    )
                ) or
                (al_equal(op, "ret") and al_bool((xa_list_len(args) > 1)))
            )
        )

# Check whether any instruction in a block may use frame scratch slots.
def xa_be_x64_blk_uses_tmp_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_be_x64_inst_may_use_tmp_p(xa_air_v_inst_at(insts, i))):
        return True
    else:
        return xa_be_x64_blk_uses_tmp_p(insts, al_wrap((i + 1)), n)

# Check whether any block or terminator in a function may require rbp-relative scratch slots.
def xa_be_x64_fn_uses_tmp_p(blks, i, n, valtbl):
    if (i >= n):
        return None
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        if (al_truthy(xa_be_x64_blk_uses_tmp_p(insts, 0, xa_air_v_ninsts(insts))) or
            al_truthy(xa_be_x64_term_may_use_tmp_p(xa_air_blk_term(blk), valtbl))):
            return True
        else:
            return xa_be_x64_fn_uses_tmp_p(blks, al_wrap((i + 1)), n, valtbl)

# Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
def xa_be_x64_fn_max_stage(blks, i, n, mx):
    if (i >= n):
        return mx
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        m1 = xa_be_x64_blk_max_stage(insts, 0, xa_air_v_ninsts(insts), mx)
        m2 = xa_be_x64_term_stage_need(xa_air_blk_term(blk))
        return xa_be_x64_fn_max_stage(blks, al_wrap((i + 1)), n, xa_be_x64_max2(m1, m2))

# Single-pass scan for (cons max-stage has-call) over all blocks/instructions
def xa_be_x64_scan_blk_frame(insts, i, n, mx, hc):
    if (i >= n):
        return cons(mx, hc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        c0 = (al_at(op, 0) if (al_len(op) > 0) else 0)
        if al_num_eq(c0, 99):
            need = (xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1))) if al_equal(op, "call.clo") else ((
                lambda args:
                    (
                        lambda rt_name:
                            (
                                xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
                                if (stringp(rt_name) and al_truthy(xa_be_x64_rt_variadic_p(rt_name)))
                                else 0
                            )
                    )(xa_air_v_callee_name(args))
            )(xa_air_inst_args(ins)) if al_equal(op, "call.rt") else 0))
            return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), True)
        elif al_num_eq(c0, 104):
            if al_equal(op, "h.mv.call"):
                need = xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1)))
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), True)
            elif al_equal(op, "h.arena.exit"):
                need = (xa_list_len(xa_air_inst_args(ins)) if (xa_list_len(xa_air_inst_dsts(ins)) > 1) else 0)
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), True)
            elif al_equal(op, "h.clo.new"):
                na = xa_list_len(xa_air_inst_args(ins))
                if (na > 1):
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, na), True)
                else:
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            elif (al_equal(op, "h.arena.enter") or al_equal(op, "h.catch.enter")):
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            else:
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        elif al_num_eq(c0, 108):
            c2 = (al_at(op, 2) if (al_len(op) > 2) else 0)
            if al_num_eq(c2, 97):
                if al_equal(op, "l.alloc.fill"):
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, 1), True)
                elif al_equal(op, "l.alloc"):
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
                else:
                    return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            elif (al_num_eq(c2, 115) and al_equal(op, "l.store.wb")):
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            elif (al_num_eq(c2, 109) and al_equal(op, "l.memset")):
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            else:
                return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        else:
            return xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)

def xa_be_x64_scan_fn_frame(blks, i, n, mx, hc):
    if (i >= n):
        return cons(mx, hc)
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        r1 = xa_be_x64_scan_blk_frame(insts, 0, xa_air_v_ninsts(insts), mx, hc)
        mx1 = head(r1)
        hc1 = tail(r1)
        term = xa_air_blk_term(blk)
        if (term is None):
            return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)
        else:
            tm_op0 = xa_air_term_op(term)
            tm_op = (tm_op0 if stringp(tm_op0) else str(tm_op0))
            c0 = (al_at(tm_op, 0) if (al_len(tm_op) > 0) else 0)
            if al_num_eq(c0, 116):
                targs = xa_air_term_args(term)
                tneed = xa_be_x64_term_stage_need(term)
                thc = (
                    hc1
                    if al_truthy(hc1)
                    else (
                        al_equal(tm_op, "tailcall.clo") or
                        (
                            al_equal(tm_op, "tailcall.rt") or
                            (
                                al_equal(tm_op, "trap") and
                                (pairp(targs) and al_equal(str(xa_air_v_op_arg1(head(targs))), "user"))
                            )
                        )
                    )
                )
                return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, xa_be_x64_max2(mx1, tneed), thc)
            elif (al_num_eq(c0, 104) and al_equal(tm_op, "h.catch-ret")):
                return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, True)
            else:
                return xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)

# Pre-resolve every allocated vreg's concrete x86-64 operand into a single `vname -> xloc` map once per function.
def xa_be_x64_build_xloc_map(vregs, i, n, loc_map, rmap1, tmp0, tmp1, acc):
    if (i >= n):
        return acc
    else:
        vr = al_vec_ref(vregs, i)
        vid = xa_air_ra_vreg_id(vr)
        loc = loc_map.get(vid)
        if (loc is None):
            return xa_be_x64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, acc)
        else:
            vname = xa_air_ra_vreg_name(vr)
            xloc = ((
                lambda gid:
                    (
                        cons(sym("gpr"), gid)
                        if (gid >= 0)
                        else (lambda xid: (cons(sym("xmm"), xid) if (xid >= 0) else None))(xa_be_x64_xmm_id(loc))
                    )
            )(xa_be_x64_gpr_id(loc)) if stringp(loc) else ((
                lambda tag:
                    (cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc)))))) if al_eq(tag, sym("gc-slot")) else ((
                        lambda off:
                            (
                                None
                                if (off is None)
                                else cons((sym("mem-simd") if al_equal(xa_air_ra_vreg_rep(vr), "simd") else sym("mem")), off)
                            )
                    )(rmap1.get(nth(1, loc))) if al_eq(tag, sym("raw-slot")) else ((lambda off: (None if (off is None) else cons(sym("mem-simd"), off)))(rmap1.get(nth(1, loc))) if al_eq(tag, sym("simd-slot")) else (cons(sym("mem"), tmp0) if al_eq(tag, sym("scratch-slot")) else (cons(sym("mem-16tmp"), tmp0) if al_eq(tag, sym("fp-tmp")) else (cons(sym("mem-16tmp"), tmp1) if al_eq(tag, sym("fp-tmp2")) else (cons(sym("mem-simd"), tmp0) if al_eq(tag, sym("simd-tmp")) else (cons(sym("mem-simd"), tmp1) if al_eq(tag, sym("simd-tmp2")) else None))))))))
            )(head(loc)) if pairp(loc) else None))
            nacc = (acc if (xloc is None) else map_put(acc, vname, xloc))
            return xa_be_x64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, nacc)

# Compute the complete x86-64 stack frame layout (counted vs uncounted vs frameless,
# GC header/slots, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area).
def xa_be_x64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, frameless_mode):
    blks = xa_air_fn_blocks(air_fn)
    nb = xa_air_v_nblks(blks)
    valtbl = xa_air_fn_valtbl(air_fn)
    vregs = xa_air_ra_mfn_vregs(mfn)
    nv = al_len(vregs)
    loc_map = xa_air_ra_res_loc_map(ra_res)
    ra_counted = xa_air_ra_res_counted_p(ra_res)
    ra_ngc = xa_air_ra_res_n_gc_slots(ra_res)
    fscan = xa_be_x64_scan_fn_frame(blks, 0, nb, 0, None)
    max_stage = head(fscan)
    has_call = tail(fscan)
    has_simd = xa_be_x64_vregs_has_simd_p(vregs, 0, nv)
    live_m = xa_be_x64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(ra_res)), {})
    pc_tmp = xa_be_x64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(ra_res))
    saved_roots = xa_be_x64_extract_root_regs(xa_air_ra_res_saved_roots(ra_res), None)
    k_roots = xa_list_len(saved_roots)
    eff_counted = (ra_counted if al_truthy(ra_counted) else al_bool((max_stage > 0)))
    eff_ngc_ra = ((ra_ngc if al_truthy(ra_counted) else k_roots) if al_truthy(eff_counted) else 0)
    n_tot = (al_wrap((eff_ngc_ra + max_stage)) if al_truthy(eff_counted) else 0)
    stage_start = eff_ngc_ra
    rscan = xa_be_x64_scan_raw_slots(vregs, 0, nv, loc_map, {}, -1)
    simd_m = head(rscan)
    max_raw_idx = xa_be_x64_plan_max_raw(xa_air_ra_res_save_plan(ra_res), tail(rscan))
    has_raw = al_bool((max_raw_idx >= 0))
    prof_h = xa_air_v_get_attr(xa_air_fn_attrs(air_fn), "prof-fid")
    prof_fid = (tail(prof_h) if ((not (prof_h is None)) and numberp(tail(prof_h))) else None)
    alloca_scan = xa_air_ra_scan_allocas(air_fn)
    total_alloca_bytes = head(alloca_scan)
    alloca_offs_map = tail(alloca_scan)
    has_alloca = al_bool((total_alloca_bytes > 0))
    has_mv_extras = al_bool((xa_list_len(xa_air_fn_rets(air_fn)) > 4))
    can_frameless_base = (
        al_bool((not al_truthy(eff_counted))) and
        (
            al_bool((not al_truthy(has_call))) and
            (
                al_bool((saved_roots is None)) and
                (
                    al_bool((not al_truthy(has_raw))) and
                    (
                        al_bool((prof_fid is None)) and
                        (al_bool((not al_truthy(has_alloca))) and al_bool((not al_truthy(has_mv_extras))))
                    )
                )
            )
        )
    )
    frameless_p = (None if al_eq(frameless_mode, sym("force-frame")) else ((al_bool((not al_truthy(pc_tmp))) if al_truthy(can_frameless_base) else None) if al_eq(frameless_mode, sym("try-frameless")) else (
        (
            (
                (
                    al_bool((not al_truthy(xa_be_x64_fn_uses_tmp_p(blks, 0, nb, valtbl))))
                    if al_truthy((
                        lambda pk:
                            (al_bool((head(pk) <= 6)) and al_bool((tail(pk) < 2)))
                    )(xa_be_x64_count_params_kinds(xa_air_fn_params(air_fn), 0, 0)))
                    else None
                )
                if (not al_truthy(has_simd))
                else None
            )
            if (not al_truthy(pc_tmp))
            else None
        )
        if al_truthy(can_frameless_base)
        else None
    )))
    rsplit = (
        xa_be_x64_split_raw_slots(0, max_raw_idx, simd_m, None, None)
        if al_truthy(has_raw)
        else cons(None, None)
    )
    s16 = head(rsplit)
    s8 = tail(rsplit)
    n16 = xa_list_len(s16)
    n8 = xa_list_len(s8)
    top_used = al_wrap((8 * al_wrap((1 + n_tot))))
    saved_raw_regs = (None if al_truthy(eff_counted) else saved_roots)
    n_saved_raw = xa_list_len(saved_raw_regs)
    pos_after_16 = (
        (lambda first16: al_wrap((first16 + al_wrap((16 * n16)))))(xa_be_x64_align_up(top_used, 16))
        if (n16 > 0)
        else top_used
    )
    rmap0 = (xa_be_x64_map_16b_slots(s16, xa_be_x64_align_up(top_used, 16), {}) if (n16 > 0) else {})
    saved_raw_offs = xa_be_x64_map_saved_regs(saved_raw_regs, pos_after_16, None)
    pos_after_saved = al_wrap((pos_after_16 + al_wrap((8 * n_saved_raw))))
    rmap1 = xa_be_x64_map_8b_slots(s8, pos_after_saved, rmap0)
    pos_after_8 = al_wrap((pos_after_saved + al_wrap((8 * n8))))
    prof_off = (0 if (prof_fid is None) else al_wrap((0 - al_wrap((pos_after_8 + 8)))))
    pos_after_prof = (pos_after_8 if (prof_fid is None) else al_wrap((pos_after_8 + 8)))
    tmp_base = xa_be_x64_align_up(pos_after_prof, 16)
    tmp0_off = al_wrap((0 - al_wrap((tmp_base + 16))))
    tmp1_off = al_wrap((0 - al_wrap((tmp_base + 32))))
    tmp2_off = al_wrap((0 - al_wrap((tmp_base + 48))))
    tmp3_off = al_wrap((0 - al_wrap((tmp_base + 64))))
    alloca_start_pos = xa_be_x64_align_up(al_wrap((tmp_base + 64)), 16)
    alloca_end_pos = xa_be_x64_align_up(al_wrap((alloca_start_pos + total_alloca_bytes)), 16)
    alloca_base_rbp_off = (al_wrap((0 - alloca_end_pos)) if al_truthy(has_alloca) else 0)
    total_below = (0 if al_truthy(frameless_p) else (alloca_end_pos if al_truthy(has_alloca) else xa_be_x64_align_up(al_wrap((tmp_base + 64)), 16)))
    raw_sub = (0 if al_truthy(frameless_p) else al_wrap((total_below - top_used)))
    xloc_map = xa_be_x64_build_xloc_map(vregs, 0, nv, loc_map, rmap1, tmp0_off, tmp1_off, {})
    return [
        sym("x64-frame"),
        eff_counted,
        frameless_p,
        eff_ngc_ra,
        max_stage,
        n_tot,
        stage_start,
        saved_roots,
        saved_raw_offs,
        rmap1,
        tmp0_off,
        tmp1_off,
        tmp2_off,
        tmp3_off,
        raw_sub,
        total_below,
        vrep_m,
        has_simd,
        live_m,
        prof_fid,
        prof_off,
        alloca_base_rbp_off,
        alloca_offs_map,
        pos_after_prof,
        top_used,
        xloc_map
    ]

# Build the default x86-64 frame descriptor using conservative frameless eligibility.
def xa_be_x64_build_frame(air_fn, mfn, ra_res, vrep_m):
    return xa_be_x64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, None)

# Convert RA loc -> concrete x64 operand:
# (cons 'gpr id) | (cons 'xmm id) | (cons 'mem off) | (cons 'mem-simd off) | (cons 'mem-16tmp off)
def xa_be_x64_resolve_loc_typed(loc, simd_p, fr):
    if stringp(loc):
        gid = xa_be_x64_gpr_id(loc)
        if (gid >= 0):
            return cons(sym("gpr"), gid)
        else:
            xid = xa_be_x64_xmm_id(loc)
            if (xid >= 0):
                return cons(sym("xmm"), xid)
            else:
                yid = xa_be_x64_ymm_id(loc)
                if (yid >= 0):
                    return cons(sym("ymm"), yid)
                else:
                    raise RuntimeError(("Unknown x64 register: " + loc))
    elif pairp(loc):
        tag = head(loc)
        if al_eq(tag, sym("gc-slot")):
            return cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
        elif al_eq(tag, sym("raw-slot")):
            off = xa_be_x64_fr_raw_map(fr).get(nth(1, loc))
            if (off is None):
                raise RuntimeError(("Missing raw-slot offset: " + str(nth(1, loc))))
            else:
                return cons((sym("mem-simd") if al_truthy(simd_p) else sym("mem")), off)
        elif al_eq(tag, sym("simd-slot")):
            off = xa_be_x64_fr_raw_map(fr).get(nth(1, loc))
            if (off is None):
                raise RuntimeError(("Missing simd-slot offset: " + str(nth(1, loc))))
            else:
                return cons(sym("mem-simd"), off)
        elif al_eq(tag, sym("scratch-slot")):
            return cons(sym("mem"), xa_be_x64_fr_tmp0(fr))
        elif al_eq(tag, sym("fp-tmp")):
            return cons(sym("mem-16tmp"), xa_be_x64_fr_tmp0(fr))
        elif al_eq(tag, sym("fp-tmp2")):
            return cons(sym("mem-16tmp"), xa_be_x64_fr_tmp1(fr))
        elif al_eq(tag, sym("simd-tmp")):
            return cons(sym("mem-simd"), xa_be_x64_fr_tmp0(fr))
        elif al_eq(tag, sym("simd-tmp2")):
            return cons(sym("mem-simd"), xa_be_x64_fr_tmp1(fr))
        elif al_eq(tag, sym("ymm-tmp")):
            return cons(sym("mem-ymm"), xa_be_x64_fr_tmp3(fr))
        else:
            raise RuntimeError(("Unsupported loc: " + format_sexp(loc)))
    else:
        raise RuntimeError(("Invalid loc: " + format_sexp(loc)))

# Resolve an RA location to a non-SIMD concrete x86-64 operand (gpr, xmm, or rbp-relative mem).
def xa_be_x64_resolve_loc(loc, fr):
    return xa_be_x64_resolve_loc_typed(loc, None, fr)

# Compute the rbp displacement for counted GC slot s: -16 - 8*s (below saved rbp and slot-count header).
def xa_be_x64_gc_slot_off(s):
    return al_wrap((-16 - al_wrap((8 * s))))

# Compute the rbp displacement for reusable GC staging slot idx.
def xa_be_x64_stage_slot_off(fr, idx):
    return xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + idx)))

# Return the lowest rbp displacement of a reversed-order staged argv array so [argv + 8*j] ascends.
def xa_be_x64_stage_argv_off(fr, argc):
    return xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((argc - 1)))))

# State threaded through codegen:
# (list acc cold-acc cmod)
# Prepend one x86-64 IR instruction onto the hot code accumulator in codegen state.
def xa_be_x64_emit(ins, st):
    return cons(cons(ins, head(st)), tail(st))

# Prepend one x86-64 IR instruction onto the out-of-line cold code accumulator.
def xa_be_x64_emit_cold(ins, st):
    return [nth(0, st), cons(ins, nth(1, st)), nth(2, st)]

# Allocate a fresh local code label from the module state while preserving accumulators.
def xa_be_x64_new_lbl(pfx, st):
    lp = xa_cmod_label(pfx, nth(2, st))
    return cons(head(lp), [nth(0, st), nth(1, st), tail(lp)])

# Extract the hardware GPR id (0..15) from a resolved operand, or -1 if memory/XMM.
def xa_be_x64_op_gpr_id(xloc):
    if (pairp(xloc) and al_eq(head(xloc), sym("gpr"))):
        return tail(xloc)
    else:
        return -1

# Extract the hardware XMM id (0..15) from a resolved operand, or -1 if memory/GPR.
def xa_be_x64_op_xmm_id(xloc):
    if (pairp(xloc) and al_eq(head(xloc), sym("xmm"))):
        return tail(xloc)
    else:
        return -1

# Return the first candidate register id not present in the forbidden set.
def xa_be_x64_pick_temp_loop(cands: XaBeX64I64List, forbid: XaBeX64I64List) -> int:
    if (cands is None):
        return 0
    elif al_truthy(xa_be_x64_in_list_p(head(cands), forbid)):
        return xa_be_x64_pick_temp_loop(tail(cands), forbid)
    else:
        return head(cands)

# Pick a temporary GPR outside the forbidden list (preferring caller-saved regs) for save/restore use.
def xa_be_x64_pick_gpr_temp(forbid: XaBeX64I64List) -> int:
    return xa_be_x64_pick_temp_loop([0, 1, 2, 6, 7, 8, 9, 10], forbid)

# Pick a temporary XMM register outside the forbidden list (preferring xmm15/xmm14 first).
def xa_be_x64_pick_xmm_temp(forbid: XaBeX64I64List) -> int:
    return xa_be_x64_pick_temp_loop([15, 14, 0, 1, 2, 3], forbid)

# Emit a move loading a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand into a target GPR; a dead
# (nil) location is a no-op and any other location fails closed.
def xa_be_x64_load_gpr(xloc, reg, st):
    tag = (head(xloc) if pairp(xloc) else None)
    val = (tail(xloc) if pairp(xloc) else None)
    if al_eq(tag, sym("gpr")):
        if al_num_eq(val, reg):
            return st
        else:
            return xa_be_x64_emit([1, reg, val], st)
    elif (al_eq(tag, sym("mem")) or
        al_eq(tag, sym("mem-simd")) or
        al_eq(tag, sym("mem-16tmp")) or
        al_eq(tag, sym("mem-ymm"))):
        return xa_be_x64_emit([2, reg, 5, val], st)
    elif al_eq(tag, sym("xmm")):
        return xa_be_x64_emit([80, reg, val], st)
    elif (tag is None):
        return st
    else:
        raise RuntimeError(("x64: GPR load from unsupported location " + format_sexp(xloc)))

# Emit a move storing a GPR value into a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand; a dead
# (nil) location is a no-op and any other location fails closed.
def xa_be_x64_store_gpr(xloc, reg, st):
    tag = (head(xloc) if pairp(xloc) else None)
    val = (tail(xloc) if pairp(xloc) else None)
    if al_eq(tag, sym("gpr")):
        if al_num_eq(val, reg):
            return st
        else:
            return xa_be_x64_emit([1, val, reg], st)
    elif (al_eq(tag, sym("mem")) or
        al_eq(tag, sym("mem-simd")) or
        al_eq(tag, sym("mem-16tmp")) or
        al_eq(tag, sym("mem-ymm"))):
        return xa_be_x64_emit([3, 5, val, reg], st)
    elif al_eq(tag, sym("xmm")):
        return xa_be_x64_emit([79, val, reg], st)
    elif (tag is None):
        return st
    else:
        raise RuntimeError(("x64: GPR store to unsupported location " + format_sexp(xloc)))

# Load a resolved operand into an XMM register, preserving full 128-bit lanes via tmp3
# when the function uses SIMD (since movsd only copies the low 64 bits).
def xa_be_x64_load_xmm(xloc, xreg, fr, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("xmm")):
        if al_num_eq(val, xreg):
            return st
        elif al_truthy(xa_be_x64_fr_has_simd(fr)):
            tmp3 = xa_be_x64_fr_tmp3(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([98, 5, tmp3, val], __th_1)
            return xa_be_x64_emit([97, xreg, 5, tmp3], __th_2)
        else:
            return xa_be_x64_emit([94, xreg, val], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_x64_emit([95, xreg, 5, val], st)
    elif (al_eq(tag, sym("mem-simd")) or al_eq(tag, sym("mem-16tmp"))):
        return xa_be_x64_emit([97, xreg, 5, val], st)
    elif al_eq(tag, sym("gpr")):
        return xa_be_x64_emit([79, xreg, val], st)
    elif (al_eq(tag, sym("ymm")) or al_eq(tag, sym("mem-ymm"))):
        raise RuntimeError(("x64 SIMD: 128-bit load from a 256-bit location " + format_sexp(xloc)))
    else:
        return st

# Construct a width-appropriate XMM save instruction (movups if SIMD is active, else movsd).
def xa_be_x64_xmm_save_ins(fr, base, disp, xreg):
    return [(98 if al_truthy(xa_be_x64_fr_has_simd(fr)) else 96), base, disp, xreg]

# Construct a width-appropriate XMM restore instruction (movups if SIMD is active, else movsd).
def xa_be_x64_xmm_rest_ins(fr, xreg, base, disp):
    return [(97 if al_truthy(xa_be_x64_fr_has_simd(fr)) else 95), xreg, base, disp]

# Store an XMM register into a resolved destination, preserving 128-bit SIMD lanes when active.
def xa_be_x64_store_xmm(xloc, xreg, fr, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("xmm")):
        if al_num_eq(val, xreg):
            return st
        elif al_truthy(xa_be_x64_fr_has_simd(fr)):
            tmp3 = xa_be_x64_fr_tmp3(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([98, 5, tmp3, xreg], __th_1)
            return xa_be_x64_emit([97, val, 5, tmp3], __th_2)
        else:
            return xa_be_x64_emit([94, val, xreg], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_x64_emit([96, 5, val, xreg], st)
    elif (al_eq(tag, sym("mem-simd")) or al_eq(tag, sym("mem-16tmp"))):
        return xa_be_x64_emit([98, 5, val, xreg], st)
    elif al_eq(tag, sym("gpr")):
        return xa_be_x64_emit([80, val, xreg], st)
    elif (al_eq(tag, sym("ymm")) or al_eq(tag, sym("mem-ymm"))):
        raise RuntimeError(("x64 SIMD: 128-bit store to a 256-bit location " + format_sexp(xloc)))
    else:
        return st

# Narrow a widened 256-bit location to its 128-bit view: `ymm` -> `xmm` register, `mem-ymm` temp -> `mem-simd`.
def xa_be_x64_narrow_xloc(xloc):
    if al_eq(head(xloc), sym("ymm")):
        return cons(sym("xmm"), tail(xloc))
    elif al_eq(head(xloc), sym("mem-ymm")):
        return cons(sym("mem-simd"), tail(xloc))
    else:
        return xloc

# Emit a move between any two resolved x86-64 locations, routing mem-to-mem copies through
# unallocated scratch r11 (two 8-byte moves for 16-byte SIMD slots). 256-bit `ymm` registers move to each other
# (`vmovapd`) and to the 32-byte `mem-ymm` cycle temp (`vmovupd`); any other `ymm`/`mem-ymm` move is narrowed.
def xa_be_x64_mov_xloc(dst_xloc, src_xloc, fr, st):
    if al_equal(dst_xloc, src_xloc):
        return st
    else:
        dt = head(dst_xloc)
        dv = tail(dst_xloc)
        s_t = head(src_xloc)
        sv = tail(src_xloc)
        if (al_eq(dt, sym("ymm")) or
            al_eq(s_t, sym("ymm")) or
            al_eq(dt, sym("mem-ymm")) or
            al_eq(s_t, sym("mem-ymm"))):
            if (al_eq(dt, sym("ymm")) and al_eq(s_t, sym("ymm"))):
                return xa_be_x64_emit([164, dv, sv], st)
            elif (al_eq(dt, sym("ymm")) and al_eq(s_t, sym("mem-ymm"))):
                return xa_be_x64_emit([106, dv, 5, sv], st)
            elif (al_eq(dt, sym("mem-ymm")) and al_eq(s_t, sym("ymm"))):
                return xa_be_x64_emit([107, 5, dv, sv], st)
            elif (al_eq(dt, sym("mem-ymm")) and al_eq(s_t, sym("mem-ymm"))):
                raise RuntimeError("x64 SIMD: 256-bit cycle temp copied onto itself")
            else:
                return xa_be_x64_mov_xloc(xa_be_x64_narrow_xloc(dst_xloc), xa_be_x64_narrow_xloc(src_xloc), fr, st)
        elif al_eq(dt, sym("gpr")):
            return xa_be_x64_load_gpr(src_xloc, dv, st)
        elif al_eq(s_t, sym("gpr")):
            return xa_be_x64_store_gpr(dst_xloc, sv, st)
        elif al_eq(dt, sym("xmm")):
            return xa_be_x64_load_xmm(src_xloc, dv, fr, st)
        elif al_eq(s_t, sym("xmm")):
            return xa_be_x64_store_xmm(dst_xloc, sv, fr, st)
        elif ((al_eq(dt, sym("mem-simd")) or al_eq(dt, sym("mem-16tmp"))) and
            (al_eq(s_t, sym("mem-simd")) or al_eq(s_t, sym("mem-16tmp")))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, 5, sv], __th_1)
            __th_3 = xa_be_x64_emit([3, 5, dv, 11], __th_2)
            __th_4 = xa_be_x64_emit([2, 11, 5, al_wrap((sv + 8))], __th_3)
            return xa_be_x64_emit([3, 5, al_wrap((dv + 8)), 11], __th_4)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, 5, sv], __th_1)
            return xa_be_x64_emit([3, 5, dv, 11], __th_2)

# Lower a cycle-free sequence of RA parallel-copy moves into concrete x86-64 instructions.
def xa_be_x64_emit_parcopy_movs(movs, fr, st):
    if (movs is None):
        return st
    else:
        m = head(movs)
        dloc = xa_be_x64_resolve_loc(nth(1, m), fr)
        sloc = xa_be_x64_resolve_loc(nth(2, m), fr)
        return xa_be_x64_emit_parcopy_movs(tail(movs), fr, xa_be_x64_mov_xloc(dloc, sloc, fr, st))

# Allocate a parallel-safe, unique static data label prefixed with the module's object prefix.
def xa_be_x64_new_data_lbl(pfx, st):
    lp = xa_cmod_next_id(nth(2, st))
    cm1 = tail(lp)
    return cons(xa_obj_sym(pfx, head(lp), cm1), [nth(0, st), nth(1, st), cm1])

# Emit an 8B-aligned immutable static f64 heap box (header 4312 + raw bits) in .data
# and load its tag-5 pointer into reg.
def xa_be_x64_emit_static_f64_box(bits, reg, st):
    lp = xa_be_x64_new_data_lbl("xbx_df64_", st)
    lbl = head(lp)
    st1 = tail(lp)
    __th_1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_cmod_emit_data([46, bits], __th_4))(xa_cmod_emit_data([46, 4312], __th_3))
                    )(xa_cmod_emit_data([0, lbl], __th_2))
            )(xa_cmod_emit_data([50], __th_1))
    )(nth(2, st1))
    __th_2 = [nth(0, st1), nth(1, st1), __th_1]
    __th_3 = xa_be_x64_emit([15, reg, lbl], __th_2)
    return xa_be_x64_emit([11, reg, 5], __th_3)

# Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
# 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
def xa_be_x64_emit_raw_str_data(lbl, payload, cm):
    n = al_len(payload)
    __th_1 = cm
    __th_2 = xa_cmod_emit_data([50], __th_1)
    __th_3 = xa_cmod_emit_data([0, lbl], __th_2)
    __th_4 = xa_cmod_emit_data([48, payload], __th_3)
    return xa_cmod_emit_data([49, al_wrap((xa_be_x64_align_up(al_wrap((n + 1)), 8) - n))], __th_4)

# Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-x64-load-const-reg and laid
# out from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
def xa_be_x64_raw_str_align_ok_p(n):
    if (n < 0):
        return True
    else:
        dm = map_put({}, "rs", ["raw", al_sub("0123456789abcdefghijklmnopqrstuvwxyz", 0, n)])
        st = xa_be_x64_load_const_reg([sym("imm-data"), "rs"], 0, None, dm, [None, None, xa_cmod_new()])
        items = reverse(xa_cmod_xcmdata(nth(2, st)))
        p1 = xa_pass1_loop(items, 3, 0, None)
        li = nth(1, items)
        if (al_num_eq(head(li), 0) and
            al_num_eq(xa_lookup_label(nth(1, li), tail(p1)), 8) and
            al_num_eq(head(p1), al_wrap((8 + xa_be_x64_align_up(al_wrap((n + 1)), 8))))):
            return xa_be_x64_raw_str_align_ok_p(al_wrap((n - 1)))
        else:
            return None

# Self-test helper: an xa-rt-data-bclo static closure record laid out from an odd offset must self-align to 8 (its
# tagged value is address + 4) and span exactly 40 bytes.
def xa_be_x64_bclo_align_ok_p():
    p1 = xa_pass1_loop(reverse(xa_rt_data_bclo("c", "f", 1, None)), 3, 0, None)
    return (al_bool(al_num_eq(xa_lookup_label("c", tail(p1)), 8)) and al_bool(al_num_eq(head(p1), 48)))

# Pack a list of byte values little-endian into 64-bit data words in the module data section.
def xa_be_x64_emit_byte_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        b0 = (head(xs) & 255)
        r1 = tail(xs)
        b1 = ((head(r1) & 255) if pairp(r1) else 0)
        r2 = (tail(r1) if pairp(r1) else None)
        b2 = ((head(r2) & 255) if pairp(r2) else 0)
        r3 = (tail(r2) if pairp(r2) else None)
        b3 = ((head(r3) & 255) if pairp(r3) else 0)
        r4 = (tail(r3) if pairp(r3) else None)
        b4 = ((head(r4) & 255) if pairp(r4) else 0)
        r5 = (tail(r4) if pairp(r4) else None)
        b5 = ((head(r5) & 255) if pairp(r5) else 0)
        r6 = (tail(r5) if pairp(r5) else None)
        b6 = ((head(r6) & 255) if pairp(r6) else 0)
        r7 = (tail(r6) if pairp(r6) else None)
        b7 = ((head(r7) & 255) if pairp(r7) else 0)
        rest = (tail(r7) if pairp(r7) else None)
        lo32 = (b0 + ((b1 * 256) + ((b2 * 65536) + (b3 * 16777216))))
        hi32 = (b4 + ((b5 * 256) + ((b6 * 65536) + (b7 * 16777216))))
        qw = xa_be_x64_u64_to_i64((lo32 + (hi32 * 4294967296)))
        return xa_be_x64_emit_byte_list_data(rest, xa_cmod_emit_data([46, qw], cm))

# Emit a sequence of 64-bit integer words into the module data section.
def xa_be_x64_emit_i64_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        return xa_be_x64_emit_i64_list_data(tail(xs), xa_cmod_emit_data([46, head(xs)], cm))

# Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
def xa_be_x64_emit_i32_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        w0 = ((head(xs) + 4294967296) % 4294967296)
        w1 = (((head(tail(xs)) + 4294967296) % 4294967296) if pairp(tail(xs)) else 0)
        rest = (tail(tail(xs)) if pairp(tail(xs)) else None)
        qw = xa_be_x64_u64_to_i64((w0 + (w1 * 4294967296)))
        return xa_be_x64_emit_i32_list_data(rest, xa_cmod_emit_data([46, qw], cm))

# Tail-recursively convert a vector slice to a list.
def xa_be_x64_vec_to_list_loop[A](v: list[A], i: int, n: int, acc: list[A]) -> list[A]:
    if (i >= n):
        return reverse(acc)
    else:
        return xa_be_x64_vec_to_list_loop(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))

# Normalize a compile-time vector or list datum into a plain list for static data emission.
def xa_be_x64_vec_to_list(v):
    if vecp(v):
        return xa_be_x64_vec_to_list_loop(v, 0, al_len(v), None)
    else:
        return v

# Load constant operand into GPR `reg`, updating `cmod` in `st`
def xa_be_x64_load_const_reg(op, reg, box_int_p, data_map, st):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    if al_eq(tag, sym("imm-nil")):
        return xa_be_x64_emit([4, reg, 7], st)
    elif al_eq(tag, sym("imm-t")):
        return xa_be_x64_emit([16, reg, "rt_val_t"], st)
    elif al_eq(tag, sym("imm-i")):
        if al_truthy(box_int_p):
            if al_truthy(xa_be_x64_fixnum_fits(a1)):
                return xa_be_x64_emit([4, reg, (a1 * 8)], st)
            else:
                pair = xa_cmod_intern_big(number_to_string(a1), nth(2, st))
                lbl = xa_obj_sym("xbig_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                return xa_be_x64_emit([16, reg, lbl], st1)
        else:
            return xa_be_x64_emit([4, reg, a1], st)
    elif al_eq(tag, sym("imm-sym")):
        low = string_downcase(a1)
        if al_equal(low, "t"):
            return xa_be_x64_emit([16, reg, "rt_val_t"], st)
        else:
            pair = xa_cmod_intern_sym(low, nth(2, st))
            lbl = xa_obj_sym("xsym_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            return xa_be_x64_emit([16, reg, lbl], st1)
    elif al_eq(tag, sym("imm-str")):
        if al_num_eq(al_len(a1), 0):
            return xa_be_x64_emit([16, reg, "rt_val_empty_str"], st)
        else:
            pair = xa_cmod_intern_str(a1, nth(2, st))
            lbl = xa_obj_sym("xstr_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            __th_1 = st1
            __th_2 = xa_be_x64_emit([15, reg, lbl], __th_1)
            return xa_be_x64_emit([11, reg, 2], __th_2)
    elif al_eq(tag, sym("imm-f")):
        spbits = xa_be_x64_float_special_bits(a1)
        if (not (spbits is None)):
            if al_truthy(box_int_p):
                return xa_be_x64_emit_static_f64_box(spbits, reg, st)
            else:
                return xa_be_x64_emit([4, reg, spbits], st)
        elif al_truthy(xa_air_hex_imm_p(a1)):
            hbits = xa_be_x64_parse_hex_i64(a1)
            if al_truthy(box_int_p):
                return xa_be_x64_emit_static_f64_box(hbits, reg, st)
            else:
                return xa_be_x64_emit([4, reg, hbits], st)
        else:
            fv = f64(a1)
            pair = xa_cmod_add_quote(fv, nth(2, st))
            lbl = xa_obj_sym("xq_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            if al_truthy(box_int_p):
                return xa_be_x64_emit([16, reg, lbl], st1)
            else:
                __th_1 = st1
                __th_2 = xa_be_x64_emit([16, reg, lbl], __th_1)
                return xa_be_x64_emit([2, reg, reg, 3], __th_2)
    elif al_eq(tag, sym("imm-data")):
        entry = (None if (data_map is None) else data_map.get(a1))
        if (entry is None):
            return xa_be_x64_emit([4, reg, 7], st)
        else:
            kind = nth(0, entry)
            payload = nth(1, entry)
            if al_equal(kind, "string"):
                return xa_be_x64_load_const_reg([sym("imm-str"), payload], reg, box_int_p, data_map, st)
            elif al_equal(kind, "bytes"):
                if stringp(payload):
                    return xa_be_x64_load_const_reg([sym("imm-str"), payload], reg, box_int_p, data_map, st)
                else:
                    lp = xa_be_x64_new_data_lbl("xbx_db_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    bs = xa_be_x64_vec_to_list(payload)
                    n = xa_list_len(bs)
                    aligned = xa_be_x64_align_up((17 + n), 8)
                    hdr = (16 + (aligned * 256))
                    cm0 = (
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    (
                                        lambda __th_3:
                                            (
                                                lambda __th_4:
                                                    (lambda __th_5: xa_be_x64_emit_byte_list_data(bs, __th_5))(xa_cmod_emit_data([46, n], __th_4))
                                            )(xa_cmod_emit_data([46, hdr], __th_3))
                                    )(xa_cmod_emit_data([0, lbl], __th_2))
                            )(xa_cmod_emit_data([50], __th_1))
                    )(nth(2, st1))
                    cm1 = (xa_cmod_emit_data([46, 0], cm0) if al_num_eq((n % 8), 0) else cm0)
                    __th_1 = [nth(0, st1), nth(1, st1), cm1]
                    __th_2 = xa_be_x64_emit([15, reg, lbl], __th_1)
                    return xa_be_x64_emit([11, reg, 2], __th_2)
            elif al_equal(kind, "raw"):
                if numberp(payload):
                    return xa_be_x64_emit([4, reg, payload], st)
                elif stringp(payload):
                    lp = xa_be_x64_new_data_lbl("xbx_dr_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    cm1 = xa_be_x64_emit_raw_str_data(lbl, payload, nth(2, st1))
                    return xa_be_x64_emit([15, reg, lbl], [nth(0, st1), nth(1, st1), cm1])
                elif (pairp(payload) or vecp(payload)):
                    lp = xa_be_x64_new_data_lbl("xbx_dr_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    bs = xa_be_x64_vec_to_list(payload)
                    cm1 = xa_be_x64_emit_byte_list_data(bs, xa_cmod_emit_data([0, lbl], xa_cmod_emit_data([50], nth(2, st1))))
                    return xa_be_x64_emit([15, reg, lbl], [nth(0, st1), nth(1, st1), cm1])
                else:
                    return xa_be_x64_emit([4, reg, 0], st)
            elif al_equal(kind, "symbol"):
                return xa_be_x64_load_const_reg([sym("imm-sym"), str(payload)], reg, box_int_p, data_map, st)
            elif al_equal(kind, "bigint"):
                dec = (payload if stringp(payload) else number_to_string(payload))
                pair = xa_cmod_intern_big(dec, nth(2, st))
                lbl = xa_obj_sym("xbig_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                return xa_be_x64_emit([16, reg, lbl], st1)
            elif al_equal(kind, "f64"):
                s = (f64_to_str(payload) if f64p(payload) else str(payload))
                return xa_be_x64_load_const_reg([sym("imm-f"), s], reg, box_int_p, data_map, st)
            elif (al_equal(kind, "u8-vec") or al_equal(kind, "i32-vec") or al_equal(kind, "i64-vec")):
                lp = xa_be_x64_new_data_lbl("xbx_dtv_", st)
                lbl = head(lp)
                st1 = tail(lp)
                xs = (None if (payload is None) else xa_be_x64_vec_to_list(payload))
                n = xa_list_len(xs)
                knum = (248 if al_equal(kind, "u8-vec") else (184 if al_equal(kind, "i32-vec") else 136))
                eb = (1 if al_equal(kind, "u8-vec") else (4 if al_equal(kind, "i32-vec") else 8))
                aligned = xa_be_x64_align_up((16 + (n * eb)), 8)
                hdr = (knum + (aligned * 256))
                cm1 = (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (lambda __th_4: xa_cmod_emit_data([46, n], __th_4))(xa_cmod_emit_data([46, hdr], __th_3))
                                )(xa_cmod_emit_data([0, lbl], __th_2))
                        )(xa_cmod_emit_data([50], __th_1))
                )(nth(2, st1))
                __th_1 = (xa_be_x64_emit_byte_list_data(xs, cm1) if al_equal(kind, "u8-vec") else (xa_be_x64_emit_i32_list_data(xs, cm1) if al_equal(kind, "i32-vec") else xa_be_x64_emit_i64_list_data(xs, cm1)))
                __th_2 = [nth(0, st1), nth(1, st1), __th_1]
                __th_3 = xa_be_x64_emit([15, reg, lbl], __th_2)
                return xa_be_x64_emit([11, reg, 5], __th_3)
            elif (al_equal(kind, "pair") or al_equal(kind, "vec") or al_equal(kind, "map")):
                qv = xa_be_x64_norm_qval(payload)
                pair = xa_cmod_add_quote(qv, nth(2, st))
                lbl = xa_obj_sym("xq_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                return xa_be_x64_emit([16, reg, lbl], st1)
            else:
                return xa_be_x64_emit([4, reg, 7], st)
    else:
        return xa_be_x64_emit([4, reg, 7], st)

# Look up an AIR vreg's pre-resolved concrete x86-64 operand in O(1), falling back to exact error diagnostics on miss.
def xa_be_x64_vreg_loc(vname, loc_map, vmap, fr):
    xloc = (al_at(fr, 25)).get(vname)
    if (not (xloc is None)):
        return xloc
    else:
        vid = vmap.get(vname)
        if (vid is None):
            raise RuntimeError(("Unknown AIR vreg: " + vname))
        else:
            loc = loc_map.get(vid)
            if (loc is None):
                raise RuntimeError(("Unallocated AIR vreg: " + vname))
            elif stringp(loc):
                gid = xa_be_x64_gpr_id(loc)
                if (gid >= 0):
                    return cons(sym("gpr"), gid)
                else:
                    xid = xa_be_x64_xmm_id(loc)
                    if (xid >= 0):
                        return cons(sym("xmm"), xid)
                    else:
                        raise RuntimeError(("Unknown x64 register: " + loc))
            else:
                rep = xa_be_x64_fr_vrep_m(fr).get(vid)
                simd_p = (al_bool((not (rep is None))) and al_equal(rep, "simd"))
                return xa_be_x64_resolve_loc_typed(loc, simd_p, fr)

# Load either a vreg or a constant AIR operand into a target GPR.
def xa_be_x64_load_op_gpr(op, reg, loc_map, vmap, fr, box_int_p, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_x64_load_gpr(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), reg, st)
    else:
        return xa_be_x64_load_const_reg(op, reg, box_int_p, data_map, st)

# Load a vreg or constant AIR operand into an XMM register (routing immediates via r11 + movq).
def xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st):
    tag = xa_air_v_op_tag(op)
    if al_eq(tag, sym("var")):
        return xa_be_x64_load_xmm(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), xreg, fr, st)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_load_const_reg(op, 11, None, data_map, __th_1)
        return xa_be_x64_emit([79, xreg, 11], __th_2)

# Extract a sign-extended imm32 value for direct mov qword [mem], imm32 stores, or nil if unencodable.
def xa_be_x64_const_i32_if_ok(op, box_int_p, data_map):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    if al_eq(tag, sym("imm-nil")):
        return 7
    elif al_eq(tag, sym("imm-i")):
        if al_truthy(box_int_p):
            if al_truthy(xa_be_x64_fixnum_fits(a1)):
                v = (a1 * 8)
                if al_truthy(xa_be_x64_i32_fits(v)):
                    return v
                else:
                    return None
            else:
                return None
        elif al_truthy(xa_be_x64_i32_fits(a1)):
            return a1
        else:
            return None
    elif al_eq(tag, sym("imm-data")):
        entry = (None if (data_map is None) else data_map.get(a1))
        if ((not (entry is None)) and
            al_equal(nth(0, entry), "raw") and
            numberp(nth(1, entry)) and
            al_truthy(xa_be_x64_i32_fits(nth(1, entry)))):
            return nth(1, entry)
        else:
            return None
    else:
        return None

# Materialize a constant AIR operand directly into a GPR or memory slot (using mov-mi64 when imm32 fits).
def xa_be_x64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st):
    if al_eq(head(dst_xloc), sym("gpr")):
        return xa_be_x64_load_const_reg(op, tail(dst_xloc), box_int_p, data_map, st)
    else:
        imm32 = (
            xa_be_x64_const_i32_if_ok(op, box_int_p, data_map)
            if al_eq(head(dst_xloc), sym("mem"))
            else None
        )
        if (not (imm32 is None)):
            return xa_be_x64_emit([142, 5, tail(dst_xloc), imm32], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_const_reg(op, 11, box_int_p, data_map, __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)

# Move any AIR operand (vreg or constant) into any resolved destination (GPR, XMM, or memory).
def xa_be_x64_move_op_to_xloc(dst_xloc, op, loc_map, vmap, fr, box_int_p, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        sloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr)
        return xa_be_x64_mov_xloc(dst_xloc, sloc, fr, st)
    elif al_eq(head(dst_xloc), sym("xmm")):
        return xa_be_x64_load_op_xmm(op, tail(dst_xloc), loc_map, vmap, fr, data_map, st)
    else:
        return xa_be_x64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st)

def xa_be_x64_mir_use_kind(opstr):
    n = al_len(opstr)
    if ((n < 4) or (not al_num_eq(al_at(opstr, 0), 108))):
        return 0
    else:
        __xar_case_k = al_at(opstr, 2)
        if al_equal(__xar_case_k, 115):
            if (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem")):
                return 1
            elif (al_equal(opstr, "l.shl") or al_equal(opstr, "l.shr") or al_equal(opstr, "l.sar")):
                return 2
            elif al_equal(opstr, "l.sys"):
                return 5
            else:
                return 0
        elif al_equal(__xar_case_k, 117):
            if (al_equal(opstr, "l.udiv") or al_equal(opstr, "l.urem") or al_equal(opstr, "l.umulh")):
                return 1
            else:
                return 0
        elif al_equal(__xar_case_k, 109):
            if al_equal(opstr, "l.mulh"):
                return 1
            elif al_equal(opstr, "l.memcpy"):
                return 4
            else:
                return 0
        elif al_equal(__xar_case_k, 99):
            if al_equal(opstr, "l.cas"):
                return 3
            else:
                return 0
        else:
            return 0

# Pack per-instruction register-constraint configuration (op name, arg/ret regs, CAS index)
# for MIR use-list construction.
def xa_be_x64_mir_mk_use_cfg(opstr, raw_args, target, fixed_call_p, ret_p):
    ukind = (0 if al_truthy(fixed_call_p) else xa_be_x64_mir_use_kind(opstr))
    arg_regs = (
        (xa_air_ra_tgt_rets(target) if al_truthy(ret_p) else xa_air_ra_tgt_args(target))
        if al_truthy(fixed_call_p)
        else None
    )
    n_targs = (0 if (arg_regs is None) else xa_list_len(arg_regs))
    tfp = (xa_air_ra_tgt_fp(target) if al_truthy(fixed_call_p) else None)
    cas_old_idx = (
        3
        if (al_num_eq(ukind, 3) and
            pairp(raw_args) and
            al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type")))
        else 2
    )
    return [ukind, arg_regs, tfp, fixed_call_p, cas_old_idx, n_targs]

# Fast path when an instruction has NO fixed-register operand constraints (90%+ of MIR instructions)
def xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, acc):
    if (raw_args is None):
        return reverse(acc)
    else:
        a = head(raw_args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
        else:
            vid = vmap.get(xa_air_v_op_arg1(a))
            if (vid is None):
                return xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
            else:
                rep0 = vrep_m.get(vid)
                con = (
                    sym("fp")
                    if ((not (rep0 is None)) and
                        (al_equal(rep0, "f64") or al_equal(rep0, "f32") or al_equal(rep0, "simd")))
                    else sym("any")
                )
                return xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, cons(xa_air_ra_mk_use(vid, con), acc))

# Translate AIR operand uses into MIR RA use constraints (SysV call/ret regs, rax for div/mulh/cas,
# rcx for shifts, rdi/rsi/rdx for memcpy, Linux syscall regs), relaxing duplicate fixed uses of one vreg.
def xa_be_x64_mir_add_uses_raw(raw_args, raw_idx, vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc):
    if (raw_args is None):
        return reverse(acc)
    else:
        a = head(raw_args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
        else:
            vid = vmap.get(xa_air_v_op_arg1(a))
            if (vid is None):
                return xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
            else:
                rep0 = vrep_m.get(vid)
                fp_or_simd = (
                    al_bool((not (rep0 is None))) and
                    (al_equal(rep0, "f64") or (al_equal(rep0, "f32") or al_equal(rep0, "simd")))
                )
                ukind = nth(0, ucfg)
                targs = nth(1, ucfg)
                tfp = nth(2, ucfg)
                fixed_call_p = nth(3, ucfg)
                cas_old_idx = nth(4, ucfg)
                n_targs = nth(5, ucfg)
                con_raw = ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_truthy(fp_or_simd) else ([sym("fixed"), nth(gidx, targs)] if (gidx < n_targs) else sym("any"))) if al_truthy(fixed_call_p) else ([sym("fixed"), "rax"] if (al_num_eq(ukind, 1) and al_num_eq(raw_idx, 0)) else ([sym("fixed"), "rcx"] if (al_num_eq(ukind, 2) and al_num_eq(raw_idx, 1)) else ([sym("fixed"), "rax"] if (al_num_eq(ukind, 3) and al_num_eq(raw_idx, cas_old_idx)) else ([sym("fixed"), "rdi"] if (al_num_eq(ukind, 4) and al_num_eq(raw_idx, 0)) else ([sym("fixed"), "rsi"] if (al_num_eq(ukind, 4) and al_num_eq(raw_idx, 1)) else ([sym("fixed"), "rdx"] if (al_num_eq(ukind, 4) and al_num_eq(raw_idx, 2)) else ([sym("fixed"), nth(raw_idx, ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"])] if (al_num_eq(ukind, 5) and (raw_idx < 7)) else (sym("fp") if al_truthy(fp_or_simd) else sym("any"))))))))))
                is_fixed = (pairp(con_raw) and al_eq(head(con_raw), sym("fixed")))
                dup_fixed = (
                    (al_bool((not (fixed_seen is None))) and al_bool((vid in fixed_seen)))
                    if al_truthy(is_fixed)
                    else None
                )
                con = ((sym("fp") if al_truthy(fp_or_simd) else sym("any")) if al_truthy(dup_fixed) else con_raw)
                fseen1 = (
                    map_put(({} if (fixed_seen is None) else fixed_seen), vid, True)
                    if (al_truthy(is_fixed) and (not al_truthy(dup_fixed)))
                    else fixed_seen
                )
                gidx1 = (al_wrap((gidx + 1)) if (al_truthy(fixed_call_p) and (not al_truthy(fp_or_simd))) else gidx)
                fidx1 = (al_wrap((fidx + 1)) if (al_truthy(fixed_call_p) and al_truthy(fp_or_simd)) else fidx)
                return xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx1, fidx1, fseen1, cons(xa_air_ra_mk_use(vid, con), acc))

# Identify x86-64 two-address ALU/FP ops whose destination prefers tying to operand 0 in RA.
def xa_be_x64_mir_2addr_p(opstr):
    if ((al_len(opstr) < 4) or (not al_num_eq(al_at(opstr, 0), 108))):
        return None
    else:
        __xar_case_k = al_at(opstr, 2)
        if al_equal(__xar_case_k, 97):
            return (al_equal(opstr, "l.add") or (al_equal(opstr, "l.and") or al_equal(opstr, "l.add.ovf")))
        elif al_equal(__xar_case_k, 115):
            return (
                al_equal(opstr, "l.sub") or
                (
                    al_equal(opstr, "l.shl") or
                    (al_equal(opstr, "l.shr") or (al_equal(opstr, "l.sar") or al_equal(opstr, "l.sub.ovf")))
                )
            )
        elif al_equal(__xar_case_k, 111):
            return al_equal(opstr, "l.or")
        elif al_equal(__xar_case_k, 120):
            return al_equal(opstr, "l.xor")
        elif al_equal(__xar_case_k, 102):
            return (
                al_equal(opstr, "l.fadd") or
                (al_equal(opstr, "l.fsub") or (al_equal(opstr, "l.fmul") or al_equal(opstr, "l.fdiv")))
            )
        elif al_equal(__xar_case_k, 112):
            return al_equal(opstr, "l.ptr.add")
        else:
            return None

# Use index the destination of a SIMD op prefers to share (RA `tied` hint), or nil: `v.fma` accumulates into its
# addend (vfmadd231 dst = a*b + dst), 128-bit `v.add`/`v.mul`/`v.cmpeq` are 2-address SSE (dst op= src), and a
# `v.extract`/`v.widen` reusing its dying source register needs no copy.
def xa_be_x64_mir_v_tie_idx(opstr, raw_args, dsts):
    if al_equal(opstr, "v.fma"):
        if (al_num_eq(xa_list_len(raw_args), 3) and
            al_eq(xa_air_v_op_tag(nth(0, raw_args)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, raw_args)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, raw_args)), sym("var"))):
            return 2
        else:
            return None
    elif (al_equal(opstr, "v.add") or
        al_equal(opstr, "v.mul") or
        al_equal(opstr, "v.cmpeq") or
        al_equal(opstr, "v.or")):
        if (pairp(raw_args) and
            al_eq(xa_air_v_op_tag(head(raw_args)), sym("var")) and
            pairp(dsts) and
            (xa_air_type_bytes(xa_air_v_dst_type(head(dsts))) <= 16)):
            return 0
        else:
            return None
    elif (al_equal(opstr, "v.extract") or al_equal(opstr, "v.widen")):
        src = (
            tail(raw_args)
            if (pairp(raw_args) and al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type")))
            else raw_args
        )
        if (pairp(src) and al_eq(xa_air_v_op_tag(head(src)), sym("var"))):
            return 0
        else:
            return None
    else:
        return None

# Attach x86-64 RA definition constraints (fixed rax/rdx for div/rem/mulh/cas/cycles/sys,
# tied-0 for 2-address ops, ABI return registers for calls) to an instruction's defs.
def xa_be_x64_mir_def_fixed0(opstr):
    if ((al_len(opstr) < 4) or (not al_num_eq(al_at(opstr, 0), 108))):
        return None
    else:
        __xar_case_k = al_at(opstr, 2)
        if al_equal(__xar_case_k, 115):
            if al_equal(opstr, "l.sdiv"):
                return "rax"
            elif al_equal(opstr, "l.srem"):
                return "rdx"
            elif al_equal(opstr, "l.sys"):
                return "rax"
            else:
                return None
        elif al_equal(__xar_case_k, 117):
            if al_equal(opstr, "l.udiv"):
                return "rax"
            elif (al_equal(opstr, "l.urem") or al_equal(opstr, "l.umulh")):
                return "rdx"
            else:
                return None
        elif al_equal(__xar_case_k, 99):
            if (al_equal(opstr, "l.cas") or al_equal(opstr, "l.cycles")):
                return "rax"
            else:
                return None
        elif al_equal(__xar_case_k, 109):
            if al_equal(opstr, "l.mulh"):
                return "rdx"
            else:
                return None
        else:
            return None

def xa_be_x64_mir_build_defs_loop(dvids, idx, vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx, fidx, acc):
    if (dvids is None):
        return reverse(acc)
    else:
        vid = head(dvids)
        rep0 = vrep_m.get(vid)
        fp_or_simd = (
            al_bool((not (rep0 is None))) and
            (al_equal(rep0, "f64") or (al_equal(rep0, "f32") or al_equal(rep0, "simd")))
        )
        con = ([sym("fixed"), fixed0] if (al_num_eq(idx, 0) and (not (fixed0 is None))) else ([sym("tied"), (tied0_ok if numberp(tied0_ok) else 0)] if (al_num_eq(idx, 0) and al_truthy(tied0_ok)) else ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_truthy(fp_or_simd) else ([sym("fixed"), nth(gidx, trets)] if (gidx < n_trets) else sym("any"))) if al_truthy(call_or_ret) else (sym("fp") if al_truthy(fp_or_simd) else sym("any")))))
        gidx1 = (al_wrap((gidx + 1)) if (al_truthy(call_or_ret) and (not al_truthy(fp_or_simd))) else gidx)
        fidx1 = (al_wrap((fidx + 1)) if (al_truthy(call_or_ret) and al_truthy(fp_or_simd)) else fidx)
        return xa_be_x64_mir_build_defs_loop(tail(dvids), al_wrap((idx + 1)), vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc))

def xa_be_x64_mir_build_defs(dvids, idx, vrep_m, opstr, target, call_p, ret_p, tied0_ok, gidx, fidx, acc):
    call_or_ret = (call_p if al_truthy(call_p) else ret_p)
    fixed0 = (None if al_truthy(call_or_ret) else xa_be_x64_mir_def_fixed0(opstr))
    trets = (xa_air_ra_tgt_rets(target) if al_truthy(call_or_ret) else None)
    n_trets = (xa_list_len(trets) if al_truthy(call_or_ret) else 0)
    tfp = (xa_air_ra_tgt_fp(target) if al_truthy(call_or_ret) else None)
    return xa_be_x64_mir_build_defs_loop(dvids, idx, vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx, fidx, acc)

# Lower one AIR instruction to an RA MIR instruction with exact safepoint/call/arena/catch
# flags, hardware clobber sets, and fixed/tied operand constraints.
def xa_be_x64_mir_inst(ins, vmap, vrep_m, target, all_caller_clobs):
    op0 = xa_air_inst_op(ins)
    opstr = (op0 if stringp(op0) else str(op0))
    c0 = (al_at(opstr, 0) if (al_len(opstr) > 0) else 0)
    raw_args = xa_air_inst_args(ins)
    def_vids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None)
    if al_num_eq(c0, 108):
        c2 = (al_at(opstr, 2) if (al_len(opstr) > 2) else 0)
        alloc_p = (al_bool(al_num_eq(c2, 97)) and (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")))
        cold_alloc_p = (al_equal(opstr, "l.alloc") if al_truthy(alloc_p) else None)
        wb_p = (al_bool(al_num_eq(c2, 115)) and al_equal(opstr, "l.store.wb"))
        memset_p = (al_bool(al_num_eq(c2, 109)) and al_equal(opstr, "l.memset"))
        flags = (257 if al_truthy(cold_alloc_p) else (1 if al_truthy(alloc_p) else 0))
        clobbers = (["rax", "rcx"] if al_truthy(cold_alloc_p) else (all_caller_clobs if (al_truthy(alloc_p) or al_truthy(wb_p) or al_truthy(memset_p)) else ((["rax", "rcx", "r11", "rdi", "rsi", "rdx", "r10", "r8", "r9"] if al_equal(opstr, "l.sys") else (["rax", "rdx"] if (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem")) else None)) if al_num_eq(c2, 115) else ((
            ["rax", "rdx"]
            if (al_equal(opstr, "l.udiv") or al_equal(opstr, "l.urem") or al_equal(opstr, "l.umulh"))
            else None
        ) if al_num_eq(c2, 117) else ((["rax"] if al_equal(opstr, "l.cas") else (["rax", "rcx", "rdx"] if al_equal(opstr, "l.cpu.has") else (["rax", "rdx"] if al_equal(opstr, "l.cycles") else None))) if al_num_eq(c2, 99) else ((["rdi", "rsi", "rdx", "rcx"] if al_equal(opstr, "l.memcpy") else (["rax", "rdx"] if al_equal(opstr, "l.mulh") else None)) if al_num_eq(c2, 109) else None))))))
        ukind = xa_be_x64_mir_use_kind(opstr)
        uses = (
            xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
            if al_num_eq(ukind, 0)
            else (
                lambda cas_old_idx:
                    xa_be_x64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, [ukind, None, None, None, cas_old_idx, 0], 0, 0, None, None)
            )((
                    3
                    if (al_num_eq(ukind, 3) and
                        pairp(raw_args) and
                        al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type")))
                    else 2
                ))
        )
        tied0_ok = (
            (
                (pairp(uses) and pairp(def_vids))
                if al_truthy(xa_air_ra_bridge_raw_arg0_var_p(raw_args))
                else None
            )
            if al_truthy(xa_be_x64_mir_2addr_p(opstr))
            else None
        )
        defs = (None if (al_num_eq(c2, 99) and al_equal(opstr, "l.clo.self")) else (None if (def_vids is None) else (
            lambda fixed0:
                xa_be_x64_mir_build_defs_loop(def_vids, 0, vrep_m, fixed0, None, 0, None, None, tied0_ok, 0, 0, None)
        )(xa_be_x64_mir_def_fixed0(opstr))))
        return xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    elif al_num_eq(c0, 118):
        uses = xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
        tie = (
            xa_be_x64_mir_v_tie_idx(opstr, raw_args, xa_air_inst_dsts(ins))
            if (pairp(uses) and pairp(def_vids))
            else None
        )
        defs = (
            None
            if (def_vids is None)
            else xa_be_x64_mir_build_defs_loop(def_vids, 0, vrep_m, None, None, 0, None, None, tie, 0, 0, None)
        )
        return xa_air_ra_mk_minst(opstr, uses, defs, None, 0)
    else:
        attrs = xa_air_inst_attrs(ins)
        call_p = (
            (
                al_equal(opstr, "call") or
                (al_equal(opstr, "call.u") or (al_equal(opstr, "call.clo") or al_equal(opstr, "call.rt")))
            )
            if al_num_eq(c0, 99)
            else al_equal(opstr, "h.mv.call")
        )
        clo_call_p = (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call"))
        rt_call_p = (al_bool(al_num_eq(c0, 99)) and al_equal(opstr, "call.rt"))
        rt_callee = (xa_air_v_callee_name(raw_args) if (al_truthy(rt_call_p) and pairp(raw_args)) else None)
        rt_gc_p = (True if (rt_callee is None) else al_bool((not al_truthy(xa_be_x64_rt_nogc_p(rt_callee)))))
        nogc_call_p = (
            (
                (al_bool((attrs is None)) or al_bool((xa_air_v_has_attr_p(attrs, "safepoint") is None)))
                if al_truthy((
                    True
                    if (not al_truthy(rt_gc_p))
                    else (
                        (
                            lambda ng_attr:
                                (
                                    al_bool((not (ng_attr is None))) and
                                    (
                                        al_bool((not (tail(ng_attr) is None))) and
                                        al_bool(al_num_eq((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28), 0))
                                    )
                                )
                        )(xa_air_v_get_attr(attrs, "nogc"))
                        if pairp(attrs)
                        else None
                    )
                ))
                else None
            )
            if al_truthy(rt_call_p)
            else None
        )
        arena_enter_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.arena.enter"))
        arena_exit_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.arena.exit"))
        catch_enter_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.catch.enter"))
        catch_exit_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.catch.exit"))
        clo_new_sp_p = (
            al_bool(al_num_eq(c0, 104)) and
            (al_equal(opstr, "h.clo.new") and al_bool((xa_list_len(raw_args) > 1)))
        )
        safepoint_p = al_or(
            (al_bool((not al_truthy(nogc_call_p))) if al_truthy(call_p) else None),
            lambda: (
                arena_exit_p
                if al_truthy(arena_exit_p)
                else (
                    catch_enter_p
                    if al_truthy(catch_enter_p)
                    else (
                        clo_new_sp_p
                        if al_truthy(clo_new_sp_p)
                        else (xa_air_ra_bridge_is_h_gc_op_p(opstr) if al_num_eq(c0, 104) else None)
                    )
                )
            )
        )
        f0 = (1 if al_truthy(safepoint_p) else 0)
        f1 = ((f0 | 2) if al_truthy(call_p) else f0)
        f4 = ((f1 | 16) if al_truthy(arena_enter_p) else f1)
        f5 = ((f4 | 32) if al_truthy(arena_exit_p) else f4)
        f6 = ((f5 | 64) if al_truthy(catch_enter_p) else f5)
        flags = ((f6 | 128) if al_truthy(catch_exit_p) else f6)
        clobbers = (
            all_caller_clobs
            if (al_truthy(call_p) or
                al_truthy(arena_exit_p) or
                al_truthy(safepoint_p) or
                al_truthy(arena_enter_p))
            else None
        )
        var_rt_p = (
            (xa_be_x64_rt_variadic_p(rt_callee) if (not (rt_callee is None)) else None)
            if al_truthy(rt_call_p)
            else None
        )
        fixed_call_p = (
            (al_bool((not al_truthy(clo_call_p))) and al_bool((not al_truthy(var_rt_p))))
            if al_truthy(call_p)
            else None
        )
        uses = (
            (
                lambda ucfg:
                    xa_be_x64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, ucfg, 0, 0, None, None)
            )(xa_be_x64_mir_mk_use_cfg(opstr, raw_args, target, True, None))
            if al_truthy(fixed_call_p)
            else xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
        )
        defs = (
            None
            if (def_vids is None)
            else xa_be_x64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, None, 0, 0, None)
        )
        return xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)

# Collect vreg ids defined by l.clo.self in a block so they are captured from r10 at function entry.
def xa_be_x64_collect_clo_self_insts(insts, i, n, vmap, acc):
    if (i >= n):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        if (al_eq(op, sym("l.clo.self")) or al_equal(op, "l.clo.self")):
            dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None)
            return xa_be_x64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, xa_rev_prepend(dvids, acc))
        else:
            return xa_be_x64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, acc)

# Scan all blocks for l.clo.self destinations so entry block parameters keep closure-self live.
def xa_be_x64_collect_clo_self_blks(blocks, i, n, vmap, acc):
    if (i >= n):
        return reverse(acc)
    else:
        blk = xa_air_v_blk_at(blocks, i)
        insts = xa_air_blk_insts(blk)
        acc1 = xa_be_x64_collect_clo_self_insts(insts, 0, xa_air_v_ninsts(insts), vmap, acc)
        return xa_be_x64_collect_clo_self_blks(blocks, al_wrap((i + 1)), n, vmap, acc1)

# Convert a block's AIR instructions into a list of RA MIR instructions.
def xa_be_x64_mir_insts_loop(insts, i, n, vmap, vrep_m, target, all_caller_clobs, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_be_x64_mir_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(xa_be_x64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs), acc))

def xa_be_x64_mir_insts_rev(insts, i, n, vmap, vrep_m, target, all_caller_clobs, acc, fmask):
    if (i >= n):
        return cons(acc, fmask)
    else:
        mi = xa_be_x64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs)
        return xa_be_x64_mir_insts_rev(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(mi, acc), (fmask | xa_air_ra_minst_flags(mi)))

# Runtime error routines (rt_err_* and fatal/OOB diagnostics) that mark a calling block as an error path; only a
# layout/spill-weight hint, so a wrong or missing name costs speed, never correctness.
def xa_be_x64_noreturn_rt_p(nm):
    return (
        stringp(nm) and
        (
            (al_bool((al_len(nm) > 7)) and al_equal(al_sub(nm, 0, 7), "rt_err_")) or
            (
                al_equal(nm, "rt_prim_oob") or
                (
                    al_equal(nm, "rt_prim_oob_val") or
                    (
                        al_equal(nm, "rt_div_zero") or
                        (
                            al_equal(nm, "rt_fatal_str") or
                            (
                                al_equal(nm, "rt_gc_oom") or
                                (
                                    al_equal(nm, "rt_sb_stack_err") or
                                    (al_equal(nm, "rt_b_error") or al_equal(nm, "rt_sandbox_fuel_err"))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when an AIR block calls a never-returning runtime routine (so the RA lays it out and weighs it as cold).
def xa_be_x64_blk_noreturn_call_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op0 = xa_air_inst_op(ins)
        op = (op0 if stringp(op0) else str(op0))
        if ((al_equal(op, "call.rt") or al_equal(op, "call") or al_equal(op, "call.u")) and
            al_truthy(xa_be_x64_noreturn_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins))))):
            return True
        else:
            return xa_be_x64_blk_noreturn_call_p(insts, al_wrap((i + 1)), n)

# Lower every AIR block and terminator into RA MIR blocks, marking frame-retaining
# tailcalls (tailcall.clo, variadic tailcall.rt) as safepoint calls and wiring abnormal catch edges.
def xa_be_x64_mir_blocks_loop(blocks, i, n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, blk_acc, sp_p, catch_p):
    if (i >= n):
        return [xa_air_list_to_vec(reverse(blk_acc)), sp_p, catch_p]
    else:
        blk = xa_air_v_blk_at(blocks, i)
        bname = xa_air_blk_name(blk)
        battrs = xa_air_blk_attrs(blk)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        cold_p = al_or(
            (xa_air_v_has_attr_p(battrs, "cold") if pairp(battrs) else None),
            lambda: (xa_be_x64_blk_noreturn_call_p(insts, 0, ni) if (i > 0) else None)
        )
        handler_p = (xa_air_v_has_attr_p(battrs, "handler") if pairp(battrs) else None)
        params0 = al_vec_ref(bpvids, i)
        params = (
            xa_append_fast(params0, clo_self_vids)
            if (al_num_eq(i, 0) and pairp(clo_self_vids))
            else params0
        )
        mi_res = xa_be_x64_mir_insts_rev(insts, 0, ni, vmap, vrep_m, target, all_caller_clobs, None, 0)
        minsts_rev = head(mi_res)
        body_fmask = tail(mi_res)
        tm = xa_air_blk_term(blk)
        tm_op0 = xa_air_term_op(tm)
        tm_op = (tm_op0 if stringp(tm_op0) else str(tm_op0))
        tm_args = xa_air_term_args(tm)
        tcall_p = xa_air_v_tailcall_op_p(tm_op)
        clo_tcall_p = al_equal(tm_op, "tailcall.clo")
        ret_p = al_equal(tm_op, "ret")
        cret_p = al_equal(tm_op, "h.catch-ret")
        user_trap_p = (
            al_equal(tm_op, "trap") and
            (pairp(tm_args) and al_equal(str(xa_air_v_op_arg1(head(tm_args))), "user"))
        )
        var_trt_p = (
            (xa_be_x64_rt_variadic_p(xa_air_v_callee_name(tm_args)) if pairp(tm_args) else None)
            if al_equal(tm_op, "tailcall.rt")
            else None
        )
        tm_fixed_call_p = (
            (al_bool((not al_truthy(clo_tcall_p))) and al_bool((not al_truthy(var_trt_p))))
            if al_truthy((ret_p if al_truthy(ret_p) else tcall_p))
            else None
        )
        tm_uses = (
            (
                lambda tm_ucfg:
                    xa_be_x64_mir_add_uses_raw(tm_args, 0, vmap, vrep_m, tm_ucfg, 0, 0, None, None)
            )(xa_be_x64_mir_mk_use_cfg(tm_op, tm_args, target, True, ret_p))
            if al_truthy(tm_fixed_call_p)
            else xa_be_x64_mir_add_uses_nofixed(tm_args, vmap, vrep_m, None)
        )
        retaining_call_p = (clo_tcall_p if al_truthy(clo_tcall_p) else var_trt_p)
        tm_flags = ((2 if al_truthy(retaining_call_p) else 0) | (1 if (al_truthy(retaining_call_p) or al_truthy(cret_p) or al_truthy(user_trap_p)) else 0))
        tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags)
        minsts = reverse(cons(tm_minst, minsts_rev))
        all_fmask = (body_fmask | tm_flags)
        hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, ni, bmap, bpvids, vmap, None, None)
        trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None)
        abn_succs = abn_edges_m.get(i)
        succs = xa_air_ra_iset_from_list(xa_append_fast(abn_succs, xa_append_fast(head(hcase_refs), head(trefs))))
        ecs = xa_append_fast(tail(hcase_refs), tail(trefs))
        blk_catch = (
            handler_p
            if al_truthy(handler_p)
            else (True if (not al_num_eq((all_fmask & 192), 0)) else cret_p)
        )
        blk_sp = (blk_catch if al_truthy(blk_catch) else al_bool((not al_num_eq((all_fmask & 1), 0))))
        mblk = xa_air_ra_mk_mblk_h(i, bname, cold_p, handler_p, params, minsts, succs, ecs)
        return xa_be_x64_mir_blocks_loop(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, cons(mblk, blk_acc), (sp_p if al_truthy(sp_p) else blk_sp), (catch_p if al_truthy(catch_p) else blk_catch))

# Build the x86-64 MIR function, vreg/block maps, representation map, and closure-self
# vreg list needed to drive register allocation.
def xa_be_x64_build_mir(air_fn, target):
    blocks = xa_air_fn_blocks(air_fn)
    nblks = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(air_fn)
    vars = xa_air_v_ordered_vars(air_fn)
    vr = xa_air_ra_bridge_vregs_loop(vars, valtbl, 0, {}, {}, None)
    vmap = nth(0, vr)
    vrep_m = nth(1, vr)
    vregs = nth(2, vr)
    bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, {})
    bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None)
    clo_self_vids = xa_be_x64_collect_clo_self_blks(blocks, 0, nblks, vmap, None)
    all_caller_clobs = xa_air_ra_tgt_all_caller(target)
    abn_edges_m = (
        {}
        if (al_num_eq(nblks, 0) or (not al_truthy(xa_air_ra_blocks_have_handler_p(blocks, 0, nblks))))
        else xa_air_ra_bridge_catch_wl(
            xa_air_ra_q_push(0, cons(None, None)),
            map_put({}, 0, True),
            blocks,
            bmap,
            map_put({}, 0, None),
            {}
        )
    )
    bres = xa_be_x64_mir_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, None, None, None)
    return [
        xa_air_ra_mk_mfn(
            xa_air_fn_name(air_fn),
            vregs,
            nth(0, bres),
            nth(1, bres),
            nth(2, bres),
            xa_air_fn_attrs(air_fn)
        ),
        vmap,
        vrep_m,
        bmap,
        clo_self_vids
    ]

# Emit prologue + entry parameter setup
# Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
def xa_be_x64_push_nil_slots(cnt, st):
    if (cnt <= 0):
        return st
    else:
        return xa_be_x64_push_nil_slots(al_wrap((cnt - 1)), xa_be_x64_emit([20, 7], st))

# Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
def xa_be_x64_push_roots(regs, st):
    if (regs is None):
        return st
    else:
        return xa_be_x64_push_roots(tail(regs), xa_be_x64_emit([18, xa_be_x64_gpr_id(head(regs))], st))

# Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
def xa_be_x64_save_raw_roots(pairs, st):
    if (pairs is None):
        return st
    else:
        p = head(pairs)
        rid = xa_be_x64_gpr_id(head(p))
        off = tail(p)
        return xa_be_x64_save_raw_roots(tail(pairs), xa_be_x64_emit([3, 5, off, rid], st))

# Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
def xa_be_x64_restore_roots_counted(regs, idx, st):
    if (regs is None):
        return st
    else:
        rid = xa_be_x64_gpr_id(head(regs))
        off = xa_be_x64_gc_slot_off(idx)
        return xa_be_x64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_x64_emit([2, rid, 5, off], st))

# Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
def xa_be_x64_restore_roots_raw(pairs, st):
    if (pairs is None):
        return st
    else:
        p = head(pairs)
        rid = xa_be_x64_gpr_id(head(p))
        off = tail(p)
        return xa_be_x64_restore_roots_raw(tail(pairs), xa_be_x64_emit([2, rid, 5, off], st))

# When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
def xa_be_x64_emit_prof_entry(fr, st):
    fid = xa_be_x64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        clbl = ("xpc_" + str(fid) + "_c")
        poff = xa_be_x64_fr_prof_off(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([16, 11, clbl], __th_1)
        __th_3 = xa_be_x64_emit([11, 11, 1], __th_2)
        __th_4 = xa_be_x64_emit([17, clbl, 11], __th_3)
        __th_5 = xa_be_x64_emit([18, 2], __th_4)
        __th_6 = xa_be_x64_emit([18, 0], __th_5)
        __th_7 = xa_be_x64_emit([68], __th_6)
        __th_8 = xa_be_x64_emit([34, 2, 32], __th_7)
        __th_9 = xa_be_x64_emit([25, 0, 2], __th_8)
        __th_10 = xa_be_x64_emit([3, 5, poff, 0], __th_9)
        __th_11 = xa_be_x64_emit([19, 0], __th_10)
        return xa_be_x64_emit([19, 2], __th_11)

# When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
def xa_be_x64_emit_prof_exit(fr, st):
    fid = xa_be_x64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        tlbl = ("xpc_" + str(fid) + "_t")
        poff = xa_be_x64_fr_prof_off(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([18, 2], __th_1)
        __th_3 = xa_be_x64_emit([18, 0], __th_2)
        __th_4 = xa_be_x64_emit([68], __th_3)
        __th_5 = xa_be_x64_emit([34, 2, 32], __th_4)
        __th_6 = xa_be_x64_emit([25, 0, 2], __th_5)
        __th_7 = xa_be_x64_emit([2, 11, 5, poff], __th_6)
        __th_8 = xa_be_x64_emit([24, 0, 11], __th_7)
        __th_9 = xa_be_x64_emit([16, 11, tlbl], __th_8)
        __th_10 = xa_be_x64_emit([23, 11, 0], __th_9)
        __th_11 = xa_be_x64_emit([17, tlbl, 11], __th_10)
        __th_12 = xa_be_x64_emit([19, 0], __th_11)
        return xa_be_x64_emit([19, 2], __th_12)

# Flatten string/symbol/list entry alias specifications into a list of assembly label names.
def xa_be_x64_collect_entry_names(xs, acc):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        if stringp(x):
            return xa_be_x64_collect_entry_names(tail(xs), cons(x, acc))
        elif symbolp(x):
            return xa_be_x64_collect_entry_names(tail(xs), cons(symbol_to_string(x), acc))
        elif pairp(x):
            if al_truthy(xa_air_proper_list_p(x)):
                return xa_be_x64_collect_entry_names(xa_append_fast(x, tail(xs)), acc)
            else:
                return xa_be_x64_collect_entry_names(tail(xs), acc)
        else:
            return xa_be_x64_collect_entry_names(tail(xs), acc)

# Extract additional public entry labels declared via (entry ...) function attributes.
def xa_be_x64_fn_entry_aliases(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    else:
        it = head(attrs)
        if (pairp(it) and al_equal(str(head(it)), "entry") and pairp(tail(it))):
            return xa_be_x64_fn_entry_aliases(tail(attrs), xa_be_x64_collect_entry_names(tail(it), acc))
        else:
            return xa_be_x64_fn_entry_aliases(tail(attrs), acc)

# Emit label definitions for all extra function entry aliases at the function's start address.
def xa_be_x64_emit_entry_aliases(aliases, st):
    if (aliases is None):
        return st
    else:
        return xa_be_x64_emit_entry_aliases(tail(aliases), xa_be_x64_emit([0, head(aliases)], st))

# Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
# negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
def xa_be_x64_emit_sb_fuel(st):
    __th_1 = st
    __th_2 = xa_be_x64_emit([70, 11, 328], __th_1)
    __th_3 = xa_be_x64_emit([12, 11, 1], __th_2)
    __th_4 = xa_be_x64_emit([71, 328, 11], __th_3)
    return xa_be_x64_emit([5, "l", "rt_sandbox_fuel_err"], __th_4)

# Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
# ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
def xa_be_x64_emit_sb_fuel_loop(frameless_p, st):
    if al_truthy(frameless_p):
        return xa_be_x64_emit_sb_fuel(st)
    else:
        lr = xa_be_x64_new_lbl(".Lsbf_", st)
        lsbf = head(lr)
        __th_1 = tail(lr)
        __th_2 = xa_be_x64_emit([70, 11, 328], __th_1)
        __th_3 = xa_be_x64_emit([12, 11, 1], __th_2)
        __th_4 = xa_be_x64_emit([71, 328, 11], __th_3)
        __th_5 = xa_be_x64_emit([5, "l", lsbf], __th_4)
        __th_6 = xa_be_x64_emit_cold([0, lsbf], __th_5)
        __th_7 = xa_be_x64_emit_cold([9, "rt_sandbox_fuel_err"], __th_6)
        return xa_be_x64_emit_cold([75], __th_7)

# Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
# fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
def xa_be_x64_emit_prologue_opts(fn_lbl, aliases, noguard_p, fr, st):
    counted_p = xa_be_x64_fr_counted_p(fr)
    frameless_p = xa_be_x64_fr_frameless_p(fr)
    n_tot = xa_be_x64_fr_n_tot(fr)
    saved_roots = xa_be_x64_fr_saved_roots(fr)
    k_roots = xa_list_len(saved_roots)
    raw_sub = xa_be_x64_fr_raw_sub(fr)
    sb_p = (xa_cmod_sandbox_p(nth(2, st)) if (not al_truthy(noguard_p)) else None)
    _sb_fchk = (
        raise_err("Sandbox frame size limit exceeded")
        if (al_truthy(sb_p) and (xa_be_x64_fr_tot_bytes(fr) > 32768))
        else True
    )
    st0 = xa_be_x64_emit_entry_aliases(aliases, xa_be_x64_emit([0, fn_lbl], st))
    st1a = (
        st0
        if al_truthy(noguard_p)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([5, "be", "rt_sb_stack_err"], __th_3)
                        )(xa_be_x64_emit([22, 4, 11], __th_2))
                )(xa_be_x64_emit([70, 11, 504], __th_1))
        )(st0)
    )
    st1 = (xa_be_x64_emit_sb_fuel(st1a) if al_truthy(sb_p) else st1a)
    if al_truthy(frameless_p):
        return st1
    elif al_truthy(counted_p):
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit([20, n_tot], __th_3))(xa_be_x64_emit([1, 5, 4], __th_2))
                )(xa_be_x64_emit([18, 5], __th_1))
        )(st1)
        st3 = xa_be_x64_push_roots(saved_roots, st2)
        st4 = xa_be_x64_push_nil_slots(al_wrap((n_tot - k_roots)), st3)
        st5 = (xa_be_x64_emit([12, 4, raw_sub], st4) if (raw_sub > 0) else st4)
        return xa_be_x64_emit_prof_entry(fr, st5)
    else:
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit([20, 0], __th_3))(xa_be_x64_emit([1, 5, 4], __th_2))
                )(xa_be_x64_emit([18, 5], __th_1))
        )(st1)
        __th_1 = (xa_be_x64_emit([12, 4, raw_sub], st2) if (raw_sub > 0) else st2)
        __th_2 = xa_be_x64_save_raw_roots(xa_be_x64_fr_saved_raw_offs(fr), __th_1)
        return xa_be_x64_emit_prof_entry(fr, __th_2)

# Emit the standard guarded prologue with no extra entry aliases.
def xa_be_x64_emit_prologue(fn_lbl, fr, st):
    return xa_be_x64_emit_prologue_opts(fn_lbl, None, None, fr, st)

# Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
def xa_be_x64_emit_epilogue(fr, st):
    if al_truthy(xa_be_x64_fr_frameless_p(fr)):
        return st
    elif al_truthy(xa_be_x64_fr_counted_p(fr)):
        __th_1 = st
        __th_2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, __th_1)
        __th_3 = xa_be_x64_emit([1, 4, 5], __th_2)
        return xa_be_x64_emit([19, 5], __th_3)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(fr), __th_1)
        __th_3 = xa_be_x64_emit([1, 4, 5], __th_2)
        return xa_be_x64_emit([19, 5], __th_3)

# Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
def xa_be_x64_live_vids_map(ivs, m):
    if (ivs is None):
        return m
    else:
        iv = head(ivs)
        s = xa_air_ra_iv_start(iv)
        return xa_be_x64_live_vids_map(tail(ivs), (map_put(m, xa_air_ra_iv_vid(iv), True) if (s >= 0) else m))

# Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
def xa_be_x64_extra_arg_slot_ok_p(eidx, rk):
    nq = (2 if al_eq(rk, sym("simd")) else 1)
    return al_bool((al_wrap((eidx + nq)) <= 1024))

# Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM) and gs:[512..]
# overflow loads, skipping dead parameters.
def xa_be_x64_entry_param_split(params, gidx, fidx, eidx, loc_map, vmap, live_m, target, reg_pairs, extras):
    if (params is None):
        if (eidx > 1024):
            raise RuntimeError(("x64 entry extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(extras)]
    else:
        p = head(params)
        pname = xa_air_v_param_name(p)
        pty = xa_air_v_param_type(p)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        vid0 = vmap.get(pname)
        vid = (-1 if (vid0 is None) else vid0)
        live_p = (al_bool((vid >= 0)) and al_bool((vid in live_m)))
        loc_raw = (None if (not al_truthy(live_p)) else loc_map.get(vid))
        loc = (
            [sym("simd-slot"), nth(1, loc_raw)]
            if ((not (loc_raw is None)) and al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc_raw)))
            else loc_raw
        )
        targs = xa_air_ra_tgt_args(target)
        tfp = xa_air_ra_tgt_fp(target)
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                return xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(fidx, tfp)), reg_pairs)), extras)
            else:
                next_eidx = al_wrap((eidx + (2 if al_truthy(simd_p) else 1)))
                if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))):
                    raise RuntimeError(("x64 entry extra-args overflow at slot " + str(eidx)))
                else:
                    return xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), next_eidx, loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))
        elif (gidx < 6):
            return xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(gidx, targs)), reg_pairs)), extras)
        else:
            if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("x64 entry extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))

# Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc.
def xa_be_x64_load_extra_params(extras, fr, st):
    if (extras is None):
        return st
    else:
        __th_1 = st
        __th_2 = xa_be_x64_load_extra_params_loop(extras, fr, __th_1)
        return xa_be_x64_emit([150, 200, 0], __th_2)

# Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
def xa_be_x64_load_extra_params_loop(extras, fr, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (
            None
            if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))
            else raise_err(("x64 callee extra-args overflow at slot " + str(eidx)))
        )
        xloc = xa_be_x64_resolve_loc_typed(nth(2, it), al_eq(rk, sym("simd")), fr)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = ((
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([97, tail(xloc), 11, off], __th_2)
                    )(xa_be_x64_emit([70, 11, 0], __th_1))
            )(st)
            if al_eq(head(xloc), sym("xmm"))
            else (
                lambda tx, tmp0:
                    (
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    (
                                        lambda __th_3:
                                            (
                                                lambda __th_4:
                                                    (
                                                        lambda __th_5:
                                                            xa_be_x64_emit([97, tx, 5, tmp0], __th_5)
                                                    )(xa_be_x64_store_xmm(xloc, tx, fr, __th_4))
                                            )(xa_be_x64_emit([97, tx, 11, off], __th_3))
                                    )(xa_be_x64_emit([70, 11, 0], __th_2))
                            )(xa_be_x64_emit([98, 5, tmp0, tx], __th_1))
                    )(st)
            )(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp0(fr))
        ) if al_eq(rk, sym("simd")) else ((
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([79, tail(xloc), 11], __th_2)
                    )(xa_be_x64_emit([70, 11, off], __th_1))
            )(st)
            if al_eq(head(xloc), sym("xmm"))
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, off], __th_1))
            )(st)
        ) if al_eq(rk, sym("fp")) else (xa_be_x64_emit([70, tail(xloc), off], st) if al_eq(head(xloc), sym("gpr")) else (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, off], __th_1))
        )(st))))
        return xa_be_x64_load_extra_params_loop(tail(extras), fr, st1)

# Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
def xa_be_x64_clo_self_pairs(vids, loc_map, live_m, acc):
    if (vids is None):
        return reverse(acc)
    else:
        vid = head(vids)
        live_p = al_bool((vid in live_m))
        loc = (loc_map.get(vid) if al_truthy(live_p) else None)
        return xa_be_x64_clo_self_pairs(tail(vids), loc_map, live_m, (acc if (loc is None) else cons(cons(loc, "r10"), acc)))

# Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
def xa_be_x64_emit_entry_params(air_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st):
    params = xa_air_fn_params(air_fn)
    live_m = xa_be_x64_fr_live_m(fr)
    sp = xa_be_x64_entry_param_split(params, 0, 0, 0, loc_map, vmap, live_m, target, None, None)
    clo_pairs = xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, None)
    reg_pairs = xa_append_fast(nth(0, sp), clo_pairs)
    extras = nth(1, sp)
    movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "r11"))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("Entry parcopy error: " + nth(1, movs)))
    else:
        st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st)
        return xa_be_x64_load_extra_params(extras, fr, st1)

# Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
def xa_be_x64_mul_lea_sc(imm):
    if al_num_eq(imm, 3):
        return 1
    elif al_num_eq(imm, 5):
        return 2
    elif al_num_eq(imm, 9):
        return 3
    else:
        return 0

def xa_be_x64_pow2_shift_loop(n, sh):
    if al_num_eq(n, 1):
        return sh
    elif al_num_eq((n & 1), 1):
        return -1
    else:
        return xa_be_x64_pow2_shift_loop((n >> 1), al_wrap((sh + 1)))

def xa_be_x64_pow2_shift(imm):
    if ((imm >= 2) and al_num_eq((imm & al_wrap((imm - 1))), 0)):
        return xa_be_x64_pow2_shift_loop(imm, 0)
    else:
        return -1

def xa_be_x64_w64_p(dty):
    return (al_equal(dty, "i64") or (al_equal(dty, "val") or al_equal(dty, "ptr")))

# Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
def xa_be_x64_emit_alu_gpr(rr_op, ri_op, dst_xloc, op_a0, op_b0, dty, loc_map, vmap, fr, data_map, st):
    comm_p = (
        al_bool(al_num_eq(rr_op, 23)) or
        (
            al_bool(al_num_eq(rr_op, 37)) or
            (
                al_bool(al_num_eq(rr_op, 26)) or
                (al_bool(al_num_eq(rr_op, 25)) or al_bool(al_num_eq(rr_op, 27)))
            )
        )
    )
    swap_ab = (
        (
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) and
            al_bool((not al_eq(xa_air_v_op_tag(op_b0), sym("imm-i"))))
        )
        if al_truthy(comm_p)
        else None
    )
    op_a = (op_b0 if al_truthy(swap_ab) else op_a0)
    op_b = (op_a0 if al_truthy(swap_ab) else op_b0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    b_imm_ok = (
        (
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
            if al_eq(xa_air_v_op_tag(op_b), sym("imm-i"))
            else None
        )
        if (not (ri_op is None))
        else None
    )
    if al_truthy(b_imm_ok):
        r_d = (dg if (dg >= 0) else 11)
        imm = xa_air_v_op_arg1(op_b)
        w64_p = xa_be_x64_w64_p(dty)
        mul_sc = (
            xa_be_x64_mul_lea_sc(imm)
            if (al_num_eq(ri_op, 77) and (ag >= 0) and (not al_num_eq((ag & 7), 4)))
            else 0
        )
        mul_sh = (xa_be_x64_pow2_shift(imm) if al_num_eq(ri_op, 77) else -1)
        st1 = (xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) if (al_truthy(w64_p) and
            al_num_eq(imm, 0) and
            (al_num_eq(ri_op, 11) or al_num_eq(ri_op, 12) or al_num_eq(ri_op, 32) or al_num_eq(ri_op, 33))) else (xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) if (al_truthy(w64_p) and
            ((al_num_eq(ri_op, 31) and al_num_eq(imm, -1)) or (al_num_eq(ri_op, 77) and al_num_eq(imm, 1)))) else (xa_be_x64_emit([4, r_d, 0], st) if (al_num_eq(imm, 0) and (al_num_eq(ri_op, 77) or al_num_eq(ri_op, 31))) else (xa_be_x64_emit([148, r_d, ag, ag, 0, 0], st) if (al_num_eq(ri_op, 77) and
            al_num_eq(imm, 2) and
            (ag >= 0) and
            (not al_num_eq(r_d, ag)) and
            (not al_num_eq((ag & 7), 4))) else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([34, r_d, mul_sh], __th_2)
                )(xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1))
        )(st) if (al_num_eq(ri_op, 77) and (mul_sh > 0) and (mul_sh < 64)) else (xa_be_x64_emit([148, r_d, ag, ag, mul_sc, 0], st) if (mul_sc > 0) else (xa_be_x64_emit([14, r_d, ag, imm], st) if (al_num_eq(ri_op, 11) and (ag >= 0) and (not al_num_eq(r_d, ag))) else (xa_be_x64_emit([14, r_d, ag, (0 - imm)], st) if (al_num_eq(ri_op, 12) and
            (ag >= 0) and
            (not al_num_eq(r_d, ag)) and
            al_truthy(xa_be_x64_i32_fits((0 - imm)))) else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit(([77, r_d, r_d, imm] if al_num_eq(ri_op, 77) else [ri_op, r_d, imm]), __th_2)
                )(xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1))
        )(st)))))))))
        __th_1 = st1
        __th_2 = xa_be_x64_wrap_reg_width(r_d, dty, True, __th_1)
        return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
    elif (dg >= 0):
        add_swap = al_bool(al_num_eq((bg & 7), 4))
        add_base = (bg if al_truthy(add_swap) else ag)
        add_idx = (ag if al_truthy(add_swap) else bg)
        can_lea3 = (
            al_bool(al_num_eq(rr_op, 23)) and
            (
                al_bool((ag >= 0)) and
                (
                    al_bool((bg >= 0)) and
                    (al_bool((not al_num_eq(dg, ag))) and al_bool((not al_num_eq((add_idx & 7), 4))))
                )
            )
        )
        if al_truthy(can_lea3):
            __th_1 = st
            __th_2 = xa_be_x64_emit([148, dg, add_base, add_idx, 0, 0], __th_1)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
        elif (al_truthy(comm_p) and al_num_eq(bg, dg) and (not al_num_eq(ag, dg))):
            st1 = (st if (ag >= 0) else xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, st))
            __th_1 = st1
            __th_2 = xa_be_x64_emit([rr_op, dg, (ag if (ag >= 0) else 11)], __th_1)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
        elif (al_num_eq(bg, dg) and (not al_equal(a_xloc, b_xloc))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([1, 11, bg], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_emit([rr_op, dg, 11], __th_3)
            return xa_be_x64_wrap_reg_width(dg, dty, True, __th_4)
        else:
            st1 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, st)
            if (bg >= 0):
                __th_1 = st1
                __th_2 = xa_be_x64_emit([rr_op, dg, bg], __th_1)
                return xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
            else:
                __th_1 = st1
                __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([rr_op, dg, 11], __th_2)
                return xa_be_x64_wrap_reg_width(dg, dty, True, __th_3)
    elif (bg >= 0):
        add_swap = al_bool(al_num_eq((bg & 7), 4))
        add_base = (bg if al_truthy(add_swap) else ag)
        add_idx = (ag if al_truthy(add_swap) else bg)
        can_lea3 = (
            al_bool(al_num_eq(rr_op, 23)) and
            (al_bool((ag >= 0)) and al_bool((not al_num_eq((add_idx & 7), 4))))
        )
        st1 = (
            xa_be_x64_emit([148, 11, add_base, add_idx, 0, 0], st)
            if al_truthy(can_lea3)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([rr_op, 11, bg], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
        __th_1 = st1
        __th_2 = xa_be_x64_wrap_reg_width(11, dty, True, __th_1)
        return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        t0 = xa_be_x64_pick_gpr_temp(([ag] if (ag >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
        __th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_x64_emit([rr_op, t0, 11], __th_4)
        __th_6 = xa_be_x64_wrap_reg_width(t0, dty, True, __th_5)
        __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6)
        return xa_be_x64_emit([2, t0, 5, tmp0], __th_7)

# Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
def xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, mat_flag_p, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d_res)
    fg = (xa_be_x64_op_gpr_id(d_flag) if al_truthy(mat_flag_p) else 0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    need_t0 = (True if (dg < 0) else (al_bool((fg < 0)) if al_truthy(mat_flag_p) else None))
    forb = (
        lambda f1:
            (
                lambda f2:
                    (lambda f3: (cons(bg, f3) if (bg >= 0) else f3))((cons(ag, f2) if (ag >= 0) else f2))
            )((cons(fg, f1) if (al_truthy(mat_flag_p) and (fg >= 0)) else f1))
    )(([dg] if (dg >= 0) else None))
    t0 = (xa_be_x64_pick_gpr_temp(forb) if al_truthy(need_t0) else -1)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    r_res = (dg if (dg >= 0) else t0)
    r_flg = (fg if (al_truthy(mat_flag_p) and (fg >= 0)) else t0)
    st0 = (xa_be_x64_emit([3, 5, tmp0, t0], st) if al_truthy(need_t0) else st)
    st1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([rr_op, r_res, 11], __th_3)
                        )(xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, __th_2))
                )(xa_be_x64_emit([1, 11, bg], __th_1))
        )(st0)
        if (al_num_eq(bg, r_res) and (not al_equal(a_xloc, b_xloc)))
        else (
            lambda s1:
                (
                    xa_be_x64_emit([rr_op, r_res, bg], s1)
                    if (bg >= 0)
                    else (
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    xa_be_x64_emit([rr_op, r_res, 11], __th_2)
                            )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1))
                    )(s1)
                )
        )(xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, st0))
    )
    st2 = (xa_be_x64_store_gpr(d_res, r_res, st1) if (dg < 0) else st1)
    st4 = (
        st2
        if (not al_truthy(mat_flag_p))
        else (
            lambda st3:
                (xa_be_x64_store_gpr(d_flag, r_flg, st3) if (fg < 0) else st3)
        )((
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([141, r_flg], __th_2))(xa_be_x64_emit([140, cc, r_flg], __th_1))
            )(st2))
    )
    if al_truthy(need_t0):
        return xa_be_x64_emit([2, t0, 5, tmp0], st4)
    else:
        return st4

# Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
def xa_be_x64_emit_alu_ovf(rr_op, cc, d_res, d_flag, op_a, op_b, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, True, op_a, op_b, loc_map, vmap, fr, data_map, st)

# Map zero-comparison condition codes (e/ne/l/ge) to flag predicates valid after `test r, r`.
def xa_be_x64_test0_cc(cc):
    if (al_equal(cc, "e") or al_equal(cc, "ne")):
        return cc
    elif al_equal(cc, "l"):
        return "s"
    elif al_equal(cc, "ge"):
        return "ns"
    else:
        return None

def xa_be_x64_swap_cc(cc):
    if al_equal(cc, "e"):
        return "e"
    elif al_equal(cc, "ne"):
        return "ne"
    elif al_equal(cc, "l"):
        return "g"
    elif al_equal(cc, "g"):
        return "l"
    elif al_equal(cc, "le"):
        return "ge"
    elif al_equal(cc, "ge"):
        return "le"
    elif al_equal(cc, "b"):
        return "a"
    elif al_equal(cc, "a"):
        return "b"
    elif al_equal(cc, "be"):
        return "ae"
    elif al_equal(cc, "ae"):
        return "be"
    else:
        return None

# Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
def xa_be_x64_emit_cmp_flags_cc(cc0, forbid, op_a0, op_b0, loc_map, vmap, fr, data_map, st):
    swap_cc = (
        xa_be_x64_swap_cc(cc0)
        if ((not (cc0 is None)) and
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) and
            al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_a0))) and
            al_eq(xa_air_v_op_tag(op_b0), sym("var")))
        else None
    )
    cc = (cc0 if (swap_cc is None) else swap_cc)
    op_a = (op_a0 if (swap_cc is None) else op_b0)
    op_b = (op_b0 if (swap_cc is None) else op_a0)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    b_imm_ok = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
        if al_eq(xa_air_v_op_tag(op_b), sym("imm-i"))
        else None
    )
    t0cc = (
        xa_be_x64_test0_cc(cc)
        if (al_truthy(b_imm_ok) and al_num_eq(xa_air_v_op_arg1(op_b), 0))
        else None
    )
    if ((ag >= 0) and (not (t0cc is None))):
        return cons(t0cc, xa_be_x64_emit([28, ag, ag], st))
    elif ((ag >= 0) and al_truthy(b_imm_ok)):
        return cons(cc, xa_be_x64_emit([10, ag, xa_air_v_op_arg1(op_b)], st))
    elif ((ag >= 0) and (bg >= 0)):
        return cons(cc, xa_be_x64_emit([22, ag, bg], st))
    elif (ag >= 0):
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([22, ag, 11], __th_2)
                    )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    elif (not (t0cc is None)):
        return cons(
            t0cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([28, 11, 11], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    elif al_truthy(b_imm_ok):
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([10, 11, xa_air_v_op_arg1(op_b)], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    elif (bg >= 0):
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([22, 11, bg], __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
            )(st)
        )
    else:
        t0 = xa_be_x64_pick_gpr_temp(forbid)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        return cons(
            cc,
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (lambda __th_5: xa_be_x64_emit([2, t0, 5, tmp0], __th_5))(xa_be_x64_emit([22, t0, 11], __th_4))
                                    )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3))
                            )(xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp0, t0], __th_1))
            )(st)
        )

# Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
def xa_be_x64_emit_cmp_flags(forbid, op_a, op_b, loc_map, vmap, fr, data_map, st):
    return tail(xa_be_x64_emit_cmp_flags_cc(None, forbid, op_a, op_b, loc_map, vmap, fr, data_map, st))

# Emit integer comparison -> 0/1 in d-xloc
def xa_be_x64_emit_cmp_b1(cc, d_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d_xloc)
    cres = xa_be_x64_emit_cmp_flags_cc(cc, ([dg] if (dg >= 0) else None), op_a, op_b, loc_map, vmap, fr, data_map, st)
    eff_cc = head(cres)
    st1 = tail(cres)
    if (dg >= 0):
        __th_1 = st1
        __th_2 = xa_be_x64_emit([140, eff_cc, dg], __th_1)
        return xa_be_x64_emit([141, dg], __th_2)
    else:
        __th_1 = st1
        __th_2 = xa_be_x64_emit([140, eff_cc, 11], __th_1)
        __th_3 = xa_be_x64_emit([141, 11], __th_2)
        return xa_be_x64_store_gpr(d_xloc, 11, __th_3)

# Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
def xa_be_x64_emit_shift(ri_op, rcl_op, skind, dty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    is_shr = al_equal(skind, "shr")
    is_sar = al_equal(skind, "sar")
    if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")):
        cnt = (xa_air_v_op_arg1(op_b) % 64)
        r_d = (dg if (dg >= 0) else 11)
        w64_p = xa_be_x64_w64_p(dty)
        ag = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_a), sym("var"))
            else -1
        )
        if (al_truthy(w64_p) and al_num_eq(cnt, 0)):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        elif (al_truthy(w64_p) and
            al_num_eq(ri_op, 34) and
            al_num_eq(cnt, 1) and
            (ag >= 0) and
            (not al_num_eq(r_d, ag)) and
            (not al_num_eq((ag & 7), 4))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([148, r_d, ag, ag, 0, 0], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        else:
            s0 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st)
            s1 = (xa_be_x64_wrap_reg_width(r_d, dty, None, s0) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(r_d, dty, True, s0) if al_truthy(is_sar) else s0))
            __th_1 = s1
            __th_2 = xa_be_x64_emit([ri_op, r_d, cnt], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(r_d, dty, True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
    else:
        a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
        a_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
        b_xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
        ag = (xa_be_x64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
        bg = xa_be_x64_op_gpr_id(b_xloc)
        need_save_rcx = al_bool((not (al_num_eq(bg, 1) or al_num_eq(dg, 1))))
        if ((dg >= 0) and (not al_num_eq(dg, 1))):
            tmp0 = xa_be_x64_fr_tmp0(fr)
            st0 = (xa_be_x64_emit([3, 5, tmp0, 1], st) if al_truthy(need_save_rcx) else st)
            st1 = ((
                lambda __th_1:
                    (
                        lambda __th_2:
                            (lambda __th_3: xa_be_x64_emit([1, 1, 11], __th_3))(xa_be_x64_emit([1, dg, 1], __th_2))
                    )(xa_be_x64_emit([1, 11, dg], __th_1))
            )(st0) if (al_num_eq(ag, 1) and al_num_eq(bg, dg)) else ((
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_load_gpr(b_xloc, 1, __th_2)
                    )(xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_1))
            )(st0) if al_num_eq(ag, 1) else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2)
                    )(xa_be_x64_load_gpr(b_xloc, 1, __th_1))
            )(st0)))
            st1b = (xa_be_x64_wrap_reg_width(dg, dty, None, st1) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(dg, dty, True, st1) if al_truthy(is_sar) else st1))
            st2 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_wrap_reg_width(dg, dty, True, __th_2)
                    )(xa_be_x64_emit([rcl_op, dg], __th_1))
            )(st1b)
            if al_truthy(need_save_rcx):
                return xa_be_x64_emit([2, 1, 5, tmp0], st2)
            else:
                return st2
        else:
            tmp0 = xa_be_x64_fr_tmp0(fr)
            st0 = (xa_be_x64_emit([3, 5, tmp0, 1], st) if al_truthy(need_save_rcx) else st)
            st1 = (
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_load_gpr(b_xloc, 1, __th_2)
                        )(xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1))
                )(st0)
                if al_num_eq(ag, 1)
                else (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_2)
                        )(xa_be_x64_load_gpr(b_xloc, 1, __th_1))
                )(st0)
            )
            st1b = (xa_be_x64_wrap_reg_width(11, dty, None, st1) if al_truthy(is_shr) else (xa_be_x64_wrap_reg_width(11, dty, True, st1) if al_truthy(is_sar) else st1))
            st2 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_wrap_reg_width(11, dty, True, __th_2)
                    )(xa_be_x64_emit([rcl_op, 11], __th_1))
            )(st1b)
            st3 = (xa_be_x64_emit([2, 1, 5, tmp0], st2) if al_truthy(need_save_rcx) else st2)
            return xa_be_x64_store_gpr(dst_xloc, 11, st3)

# Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
# Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
def xa_be_x64_wrap_reg_width(reg, wty, signed_p, st):
    if al_equal(wty, "i8"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 8, reg, reg], st)
        else:
            return xa_be_x64_emit([31, reg, 255], st)
    elif al_equal(wty, "i16"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 16, reg, reg], st)
        else:
            return xa_be_x64_emit([31, reg, 65535], st)
    elif al_equal(wty, "i32"):
        if al_truthy(signed_p):
            return xa_be_x64_emit([145, 32, reg, reg], st)
        else:
            return xa_be_x64_emit([56, reg, reg], st)
    else:
        return st

# Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
# and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
def xa_be_x64_emit_divrem(opstr, d0_ty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    signed_p = (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem"))
    rem_p = (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem"))
    wty = str(d0_ty)
    lz_r = xa_be_x64_new_lbl(".Ldivz_", st)
    ldivz = head(lz_r)
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    xa_be_x64_emit_trap_call_cold("rt_div_zero", fr, __th_8)
                                                            )(xa_be_x64_emit_cold([0, ldivz], __th_7))
                                                    )(xa_be_x64_emit([5, "e", ldivz], __th_6))
                                            )(xa_be_x64_emit([28, 11, 11], __th_5))
                                    )(xa_be_x64_wrap_reg_width(0, wty, signed_p, __th_4))
                            )(xa_be_x64_wrap_reg_width(11, wty, signed_p, __th_3))
                    )(xa_be_x64_load_op_gpr(op_a, 0, loc_map, vmap, fr, None, data_map, __th_2))
            )(xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(tail(lz_r))
    if al_truthy(signed_p):
        l1 = xa_be_x64_new_lbl(".Ldivok_", st1)
        lok = head(l1)
        l2 = xa_be_x64_new_lbl(".Ldivdn_", tail(l1))
        ldn = head(l2)
        res_r = (2 if al_truthy(rem_p) else 0)
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        xa_be_x64_wrap_reg_width(res_r, wty, signed_p, __th_12)
                                                                                                )(xa_be_x64_emit([0, ldn], __th_11))
                                                                                        )(xa_be_x64_emit([66, 11], __th_10))
                                                                                )(xa_be_x64_emit([52], __th_9))
                                                                        )(xa_be_x64_emit([0, lok], __th_8))
                                                                )(xa_be_x64_emit([7, ldn], __th_7))
                                                        )(xa_be_x64_emit([4, res_r, (0 if al_truthy(rem_p) else -9223372036854775808)], __th_6))
                                                )(xa_be_x64_emit([5, "ne", lok], __th_5))
                                        )(xa_be_x64_emit([22, 0, 2], __th_4))
                                )(xa_be_x64_emit([4, 2, -9223372036854775808], __th_3))
                        )(xa_be_x64_emit([5, "ne", lok], __th_2))
                )(xa_be_x64_emit([10, 11, -1], __th_1))
        )(tail(l2))
        return xa_be_x64_store_gpr(dst_xloc, res_r, st2)
    else:
        res_r = (2 if al_truthy(rem_p) else 0)
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_wrap_reg_width(res_r, wty, True, __th_3)
                        )(xa_be_x64_emit([65, 11], __th_2))
                )(xa_be_x64_emit([27, 2, 2], __th_1))
        )(st1)
        return xa_be_x64_store_gpr(dst_xloc, res_r, st2)

# Compute byte address (base + off) into `addr-reg`
def xa_be_x64_emit_addr_add(addr_reg, op_base, op_off, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
        if al_truthy(b_var_p)
        else None
    )
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
        if al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
        else None
    )
    if ((bg >= 0) and al_truthy(off_imm_p)):
        imm = xa_air_v_op_arg1(op_off)
        if al_num_eq(imm, 0):
            if al_num_eq(addr_reg, bg):
                return st
            else:
                return xa_be_x64_emit([1, addr_reg, bg], st)
        else:
            return xa_be_x64_emit([14, addr_reg, bg, imm], st)
    elif al_truthy(off_imm_p):
        imm = xa_air_v_op_arg1(op_off)
        if al_num_eq(imm, 0):
            return xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([11, addr_reg, imm], __th_2)
    else:
        o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
        o_xloc = (
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)
            if al_truthy(o_var_p)
            else None
        )
        og = (xa_be_x64_op_gpr_id(o_xloc) if al_truthy(o_var_p) else -1)
        if ((bg >= 0) and (og >= 0) and ((not al_num_eq((og & 7), 4)) or (not al_num_eq((bg & 7), 4)))):
            swap_bo = al_bool(al_num_eq((og & 7), 4))
            lb = (og if al_truthy(swap_bo) else bg)
            li = (bg if al_truthy(swap_bo) else og)
            return xa_be_x64_emit([148, addr_reg, lb, li, 0, 0], st)
        elif (al_truthy(o_var_p) and (og >= 0) and (not al_num_eq(og, addr_reg))):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([23, addr_reg, og], __th_2)
        else:
            t0 = xa_be_x64_pick_gpr_temp(([addr_reg, bg] if (bg >= 0) else [addr_reg]))
            tmp2 = xa_be_x64_fr_tmp2(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp2, t0], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_off, t0, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_3)
            __th_5 = xa_be_x64_emit([23, addr_reg, t0], __th_4)
            return xa_be_x64_emit([2, t0, 5, tmp2], __th_5)

# Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
def xa_be_x64_load_from_mem(dst_xloc, ty, base_reg, disp, fr, st):
    if al_equal(ty, "f64"):
        dx = xa_be_x64_op_xmm_id(dst_xloc)
        if (dx >= 0):
            return xa_be_x64_emit([95, dx, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif al_equal(ty, "f32"):
        dx = xa_be_x64_op_xmm_id(dst_xloc)
        if (dx >= 0):
            return xa_be_x64_emit([114, dx, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif al_equal(ty, "b1"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, dg, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_emit([28, dg, dg], __th_2)
            __th_4 = xa_be_x64_emit([140, "ne", dg], __th_3)
            return xa_be_x64_emit([141, dg], __th_4)
        else:
            t0 = xa_be_x64_pick_gpr_temp(None)
            tmp1 = xa_be_x64_fr_tmp1(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp1, t0], __th_1)
            __th_3 = xa_be_x64_emit([38, t0, base_reg, disp], __th_2)
            __th_4 = xa_be_x64_emit([28, t0, t0], __th_3)
            __th_5 = xa_be_x64_emit([140, "ne", t0], __th_4)
            __th_6 = xa_be_x64_emit([141, t0], __th_5)
            __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6)
            return xa_be_x64_emit([2, t0, 5, tmp1], __th_7)
    elif al_equal(ty, "i8"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, dg, base_reg, disp], __th_1)
            return xa_be_x64_wrap_reg_width(dg, "i8", True, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, 11, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(11, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
    elif al_equal(ty, "i16"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            return xa_be_x64_emit([143, dg, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([143, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    elif al_equal(ty, "i32"):
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, dg, base_reg, disp], __th_1)
            return xa_be_x64_wrap_reg_width(dg, "i32", True, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, 11, base_reg, disp], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(11, "i32", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
    else:
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        if (dg >= 0):
            return xa_be_x64_emit([2, dg, base_reg, disp], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([2, 11, base_reg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)

# Clean 16-bit load via movsx r64, word ptr [base+disp] (Op 143)
def xa_be_x64_load_i16_safe(dst_xloc, base_reg, disp, fr, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    if (dg >= 0):
        return xa_be_x64_emit([143, dg, base_reg, disp], st)
    elif (not al_num_eq(base_reg, 11)):
        __th_1 = st
        __th_2 = xa_be_x64_emit([143, 11, base_reg, disp], __th_1)
        return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        t0 = xa_be_x64_pick_gpr_temp([base_reg])
        tmp1 = xa_be_x64_fr_tmp1(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp1, t0], __th_1)
        __th_3 = xa_be_x64_emit([143, t0, base_reg, disp], __th_2)
        __th_4 = xa_be_x64_store_gpr(dst_xloc, t0, __th_3)
        return xa_be_x64_emit([2, t0, 5, tmp1], __th_4)

# Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc / l.load.vol)
def xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    need_save_rcx = al_bool((not al_num_eq(dg, 1)))
    t0 = (dg if ((dg >= 0) and (not al_num_eq(dg, 1))) else xa_be_x64_pick_gpr_temp([1]))
    need_save_t0 = al_bool((not al_num_eq(dg, t0)))
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp3 = xa_be_x64_fr_tmp3(fr)
    s0 = (xa_be_x64_emit([3, 5, tmp1, 1], st) if al_truthy(need_save_rcx) else st)
    s1 = (xa_be_x64_emit([3, 5, tmp3, t0], s0) if al_truthy(need_save_t0) else s0)
    s2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            xa_be_x64_wrap_reg_width(t0, "i16", True, __th_9)
                                                                    )(xa_be_x64_emit([31, t0, 65535], __th_8))
                                                            )(xa_be_x64_emit([58, t0], __th_7))
                                                    )(xa_be_x64_emit([2, t0, 11, 0], __th_6))
                                            )(xa_be_x64_emit([31, 11, -8], __th_5))
                                    )(xa_be_x64_emit([34, 1, 3], __th_4))
                            )(xa_be_x64_emit([31, 1, 7], __th_3))
                    )(xa_be_x64_emit([1, 1, 11], __th_2))
            )(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1))
    )(s1)
    s3 = (xa_be_x64_emit([2, 1, 5, tmp1], s2) if al_truthy(need_save_rcx) else s2)
    s4 = xa_be_x64_store_gpr(dst_xloc, t0, s3)
    if al_truthy(need_save_t0):
        return xa_be_x64_emit([2, t0, 5, tmp3], s4)
    else:
        return s4

# Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
# direct loads, computed addresses, and single-copy atomic 16-bit loads.
def xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
        if al_truthy(b_var_p)
        else None
    )
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
        if al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
        else None
    )
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
        if al_truthy(o_var_p)
        else -1
    )
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    if (al_truthy(atom_p) and al_equal(mty, "i16")):
        return xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, loc_map, vmap, fr, data_map, st)
    elif ((bg >= 0) and al_truthy(off_imm_p)):
        disp = xa_air_v_op_arg1(op_off)
        if (al_truthy(zext_p) and al_equal(mty, "i8")):
            rd = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([38, rd, bg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        elif (al_truthy(zext_p) and al_equal(mty, "i32")):
            rd = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([135, rd, bg, disp], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        elif al_equal(mty, "i16"):
            return xa_be_x64_load_i16_safe(dst_xloc, bg, disp, fr, st)
        else:
            return xa_be_x64_load_from_mem(dst_xloc, mty, bg, disp, fr, st)
    elif ((al_equal(mty, "i8") or al_equal(mty, "b1")) and
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = al_bool((not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))))
        sb = (og if al_truthy(swap_bo) else bg)
        si = (bg if al_truthy(swap_bo) else og)
        rd = (dg if (dg >= 0) else 11)
        if al_equal(mty, "b1"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            __th_3 = xa_be_x64_emit([28, rd, rd], __th_2)
            __th_4 = xa_be_x64_emit([140, "ne", rd], __th_3)
            __th_5 = xa_be_x64_emit([141, rd], __th_4)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_5)
        elif al_truthy(zext_p):
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([40, rd, sb, si], __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
    else:
        use_t0 = (
            al_bool((dg < 0)) and
            (al_bool((not al_equal(mty, "f64"))) and al_bool((not al_equal(mty, "f32"))))
        )
        areg = (xa_be_x64_pick_gpr_temp(None) if al_truthy(use_t0) else 11)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        st0 = (xa_be_x64_emit([3, 5, tmp0, areg], st) if al_truthy(use_t0) else st)
        st1 = xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0)
        st2 = ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([38, rd, areg, 0], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i8")) else ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([135, rd, areg, 0], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i32")) else (xa_be_x64_load_i16_safe(dst_xloc, areg, 0, fr, st1) if al_equal(mty, "i16") else xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1))))
        if al_truthy(use_t0):
            return xa_be_x64_emit([2, areg, 5, tmp0], st2)
        else:
            return st2

def xa_be_x64_emit_load(dst_xloc, args, dty, atom_p, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, None, loc_map, vmap, fr, data_map, st)

# Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
def xa_be_x64_emit_sc_fence(fr, st):
    __th_1 = st
    __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
    return xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)

# Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
# trailing SC fence when sequential consistency is required.
def xa_be_x64_store_to_mem(ty, base_reg, disp, op_val, sc_p, loc_map, vmap, fr, data_map, st):
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
        if al_truthy(v_var_p)
        else None
    )
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    vx = (xa_be_x64_op_xmm_id(v_xloc) if al_truthy(v_var_p) else -1)
    st1 = ((
        xa_be_x64_emit([96, base_reg, disp, vx], st)
        if (vx >= 0)
        else (
            lambda t0, tmp1:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t0, 5, tmp1), __th_4)
                                        )(xa_be_x64_emit([96, base_reg, disp, t0], __th_3))
                                )(xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, __th_2))
                        )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t0), __th_1))
                )(st)
        )(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp1(fr))
    ) if al_equal(ty, "f64") else ((
        lambda need_cvt:
            (
                xa_be_x64_emit([115, base_reg, disp, vx], st)
                if ((vx >= 0) and (not al_truthy(need_cvt)))
                else (
                    lambda t0:
                        (
                            lambda tmp1:
                                (
                                    lambda s0:
                                        (
                                            lambda s1:
                                                (
                                                    lambda s2:
                                                        (
                                                            lambda __th_1:
                                                                (
                                                                    lambda __th_2:
                                                                        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t0, 5, tmp1), __th_2)
                                                                )(xa_be_x64_emit([115, base_reg, disp, t0], __th_1))
                                                        )(s2)
                                                )((xa_be_x64_emit([117, t0, t0], s1) if al_truthy(need_cvt) else s1))
                                        )(xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, s0))
                                )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t0), st))
                        )(xa_be_x64_fr_tmp1(fr))
                )(xa_be_x64_pick_xmm_temp(None))
            )
    )((
            al_bool((not al_truthy(v_var_p))) and
            al_bool((not al_eq(xa_air_v_op_tag(op_val), sym("imm-i"))))
        )) if al_equal(ty, "f32") else ((
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_be_x64_emit([39, base_reg, disp, 11], __th_5)
                                        )(xa_be_x64_emit([141, 11], __th_4))
                                )(xa_be_x64_emit([140, "ne", 11], __th_3))
                        )(xa_be_x64_emit([28, 11, 11], __th_2))
                )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st)
        if (not al_num_eq(base_reg, 11))
        else (
            lambda t0, tmp1:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (
                                                                    lambda __th_7:
                                                                        xa_be_x64_emit([2, t0, 5, tmp1], __th_7)
                                                                )(xa_be_x64_emit([39, base_reg, disp, t0], __th_6))
                                                        )(xa_be_x64_emit([141, t0], __th_5))
                                                )(xa_be_x64_emit([140, "ne", t0], __th_4))
                                        )(xa_be_x64_emit([28, t0, t0], __th_3))
                                )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                        )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
                )(st)
        )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))
    ) if al_equal(ty, "b1") else ((xa_be_x64_emit([39, base_reg, disp, vg], st) if (vg >= 0) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([39, base_reg, disp, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st) if (not al_num_eq(base_reg, 11)) else (
        lambda t0, tmp1:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                    )(xa_be_x64_emit([39, base_reg, disp, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(st)
    )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if al_equal(ty, "i8") else ((xa_be_x64_emit([144, base_reg, disp, vg], st) if (vg >= 0) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([144, base_reg, disp, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st) if (not al_num_eq(base_reg, 11)) else (
        lambda t0, tmp1:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                    )(xa_be_x64_emit([144, base_reg, disp, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(st)
    )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if al_equal(ty, "i16") else ((xa_be_x64_emit([136, base_reg, disp, vg], st) if (vg >= 0) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([136, base_reg, disp, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st) if (not al_num_eq(base_reg, 11)) else (
        lambda t0, tmp1:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                    )(xa_be_x64_emit([136, base_reg, disp, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(st)
    )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr)))) if al_equal(ty, "i32") else ((
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([73, base_reg, disp, 11], __th_2)
                )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st)
        if (not al_num_eq(base_reg, 11))
        else (
            lambda t0, tmp1:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                        )(xa_be_x64_emit([73, base_reg, disp, t0], __th_3))
                                )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                        )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
                )(st)
        )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))
    ) if al_truthy(sc_p) else (
        xa_be_x64_emit([3, base_reg, disp, vg], st)
        if (vg >= 0)
        else (
            lambda imm32:
                (xa_be_x64_emit([142, base_reg, disp, imm32], st) if (not (imm32 is None)) else ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_emit([3, base_reg, disp, 11], __th_2)
                        )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
                )(st) if (not al_num_eq(base_reg, 11)) else (
                    lambda t0, tmp1:
                        (
                            lambda __th_1:
                                (
                                    lambda __th_2:
                                        (
                                            lambda __th_3:
                                                (
                                                    lambda __th_4:
                                                        xa_be_x64_emit([2, t0, 5, tmp1], __th_4)
                                                )(xa_be_x64_emit([3, base_reg, disp, t0], __th_3))
                                        )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                                )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
                        )(st)
                )(xa_be_x64_pick_gpr_temp([base_reg]), xa_be_x64_fr_tmp1(fr))))
        )(xa_be_x64_const_i32_if_ok(op_val, None, data_map))
    ))))))))
    if (al_truthy(sc_p) and
        (al_equal(ty, "b1") or
            al_equal(ty, "i8") or
            al_equal(ty, "i16") or
            al_equal(ty, "i32") or
            al_equal(ty, "f32") or
            al_equal(ty, "f64"))):
        return xa_be_x64_emit_sc_fence(fr, st1)
    else:
        return st1

# Lower l.store / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
def xa_be_x64_emit_store(args, sc_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else (("i64" if (vmap.get(xa_air_v_op_arg1(op_val)) is None) else "val") if al_eq(xa_air_v_op_tag(op_val), sym("var")) else "i64")))
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
        if al_truthy(b_var_p)
        else None
    )
    bg = (xa_be_x64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
        if al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
        else None
    )
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
        if al_truthy(o_var_p)
        else -1
    )
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
        if al_truthy(v_var_p)
        else None
    )
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    if ((bg >= 0) and al_truthy(off_imm_p)):
        return xa_be_x64_store_to_mem(mty, bg, xa_air_v_op_arg1(op_off), op_val, sc_p, loc_map, vmap, fr, data_map, st)
    elif ((not al_truthy(sc_p)) and
        al_equal(mty, "i8") and
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) or al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))):
        swap_bo = al_bool((not al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))))
        sb = (og if al_truthy(swap_bo) else bg)
        si = (bg if al_truthy(swap_bo) else og)
        if (vg >= 0):
            return xa_be_x64_emit([41, sb, si, vg], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([41, sb, si, 11], __th_2)
    elif ((not al_truthy(sc_p)) and
        (not al_equal(mty, "b1")) and
        ((vg >= 0) or
            (al_truthy(xa_be_x64_w64_p(mty)) and
                (not (xa_be_x64_const_i32_if_ok(op_val, None, data_map) is None))))):
        __th_1 = st
        __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_x64_store_to_mem(mty, 11, 0, op_val, None, loc_map, vmap, fr, data_map, __th_2)
    else:
        areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
        __th_3 = xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, __th_2)
        __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, sc_p, loc_map, vmap, fr, data_map, __th_3)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_4)

# Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
def xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    bg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
        if al_truthy(b_var_p)
        else -1
    )
    sc_var_p = (al_bool((not (op_sc is None))) and al_eq(xa_air_v_op_tag(op_sc), sym("var")))
    sg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr))
        if al_truthy(sc_var_p)
        else -1
    )
    disp_var_p = (al_bool((not (op_disp is None))) and al_eq(xa_air_v_op_tag(op_disp), sym("var")))
    dg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr))
        if al_truthy(disp_var_p)
        else -1
    )
    sc_imm_p = (al_bool((not (op_sc is None))) and al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")))
    sc_val = (8 if (op_sc is None) else (xa_air_v_op_arg1(op_sc) if al_truthy(sc_imm_p) else -1))
    disp_imm_ok = (
        True
        if (op_disp is None)
        else (
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp))
            if al_eq(xa_air_v_op_tag(op_disp), sym("imm-i"))
            else None
        )
    )
    disp_val = (0 if (op_disp is None) else (xa_air_v_op_arg1(op_disp) if al_truthy(disp_imm_ok) else 0))
    forb0 = ([areg, bg] if (bg >= 0) else [areg])
    forb1 = (cons(sg, forb0) if (sg >= 0) else forb0)
    forb = (cons(dg, forb1) if (dg >= 0) else forb1)
    t0 = xa_be_x64_pick_gpr_temp(forb)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    st0 = xa_be_x64_emit([3, 5, tmp1, t0], st)
    st1 = xa_be_x64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, None, data_map, st0)
    st2 = (st1 if al_num_eq(sc_val, 1) else (xa_be_x64_emit([34, t0, 1], st1) if al_num_eq(sc_val, 2) else (xa_be_x64_emit([34, t0, 2], st1) if al_num_eq(sc_val, 4) else (xa_be_x64_emit([34, t0, 3], st1) if al_num_eq(sc_val, 8) else (xa_be_x64_emit([77, t0, t0, sc_val], st1) if ((sc_val >= 0) and al_truthy(xa_be_x64_i32_fits(sc_val))) else (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([37, t0, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_sc, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st1))))))
    st3 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([23, t0, 11], __th_2)
                )(xa_be_x64_load_op_gpr(op_disp, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st2)
        if ((not (op_disp is None)) and (not al_truthy(disp_imm_ok)))
        else st2
    )
    st4 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([23, areg, t0], __th_2)
            )(xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, __th_1))
    )(st3)
    st5 = (
        xa_be_x64_emit([11, areg, disp_val], st4)
        if (al_truthy(disp_imm_ok) and (not al_num_eq(disp_val, 0)))
        else st4
    )
    return xa_be_x64_emit([2, t0, 5, tmp1], st5)

# Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
def xa_be_x64_sib_disp_val(op_disp):
    if (op_disp is None):
        return 0
    elif (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) and
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp)))):
        return xa_air_v_op_arg1(op_disp)
    else:
        return None

# Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
def xa_be_x64_imm_scale(op_sc):
    if (op_sc is None):
        return 8
    elif al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")):
        return xa_air_v_op_arg1(op_sc)
    else:
        return -1

# Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and rsp/r12 index).
def xa_be_x64_sib_regs_ok_p(bg, ig):
    return (
        al_bool((bg >= 0)) and
        (
            al_bool((not al_num_eq(bg, 11))) and
            (
                al_bool((ig >= 0)) and
                (al_bool((not al_num_eq(ig, 11))) and al_bool((not al_num_eq((ig & 7), 4))))
            )
        )
    )

# Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
def xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_idx = nth(1, rem)
    nrem = xa_list_len(rem)
    op_sc = (nth(2, rem) if (nrem >= 3) else None)
    op_disp = (nth(3, rem) if (nrem >= 4) else None)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    bg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_base), sym("var"))
        else -1
    )
    ig = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_idx), sym("var"))
        else -1
    )
    sc_val = xa_be_x64_imm_scale(op_sc)
    disp_val = xa_be_x64_sib_disp_val(op_disp)
    sib_both = xa_be_x64_sib_regs_ok_p(bg, ig)
    sib_load_idx = (
        al_bool((not al_truthy(sib_both))) and
        (al_bool((bg >= 0)) and (al_bool((not al_num_eq(bg, 11))) and al_bool((ig < 0))))
    )
    sib_load_base = (
        al_bool((not al_truthy(sib_both))) and
        (
            al_bool((bg < 0)) and
            (
                al_bool((ig >= 0)) and
                (al_bool((not al_num_eq(ig, 11))) and al_bool((not al_num_eq((ig & 7), 4))))
            )
        )
    )
    sib_ok = (
        (
            sib_both
            if al_truthy(sib_both)
            else (sib_load_idx if al_truthy(sib_load_idx) else sib_load_base)
        )
        if (not (disp_val is None))
        else None
    )
    sib_b = (11 if al_truthy(sib_load_base) else bg)
    sib_i = (11 if al_truthy(sib_load_idx) else ig)
    if (al_truthy(sib_ok) and
        al_num_eq(sc_val, 8) and
        (al_equal(mty, "i64") or al_equal(mty, "val") or al_equal(mty, "ptr"))):
        rd = (dg if (dg >= 0) else 11)
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        __th_1 = st0
        __th_2 = xa_be_x64_emit(([44, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [44, rd, sib_b, sib_i, disp_val]), __th_1)
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    elif (al_truthy(sib_ok) and al_num_eq(sc_val, 4) and al_equal(mty, "i32")):
        rd = (dg if (dg >= 0) else 11)
        opc = (42 if al_truthy(zext_p) else 120)
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        __th_1 = st0
        __th_2 = xa_be_x64_emit(([opc, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [opc, rd, sib_b, sib_i, disp_val]), __th_1)
        return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    elif (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_equal(mty, "i8")):
        rd = (dg if (dg >= 0) else 11)
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        if al_truthy(zext_p):
            __th_1 = st0
            __th_2 = xa_be_x64_emit(([40, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [40, rd, sib_b, sib_i, disp_val]), __th_1)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        else:
            __th_1 = st0
            __th_2 = xa_be_x64_emit(([40, rd, sib_b, sib_i] if al_num_eq(disp_val, 0) else [40, rd, sib_b, sib_i, disp_val]), __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", True, __th_2)
            return xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
    elif (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_equal(mty, "b1") and (dg >= 0)):
        st0 = (xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_idx) else (xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) if al_truthy(sib_load_base) else st))
        __th_1 = st0
        __th_2 = xa_be_x64_emit(([40, dg, sib_b, sib_i] if al_num_eq(disp_val, 0) else [40, dg, sib_b, sib_i, disp_val]), __th_1)
        __th_3 = xa_be_x64_emit([28, dg, dg], __th_2)
        __th_4 = xa_be_x64_emit([140, "ne", dg], __th_3)
        return xa_be_x64_emit([141, dg], __th_4)
    else:
        use_t0 = (
            al_bool((dg < 0)) and
            (al_bool((not al_equal(mty, "f64"))) and al_bool((not al_equal(mty, "f32"))))
        )
        areg = (xa_be_x64_pick_gpr_temp(None) if al_truthy(use_t0) else 11)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        st0 = (xa_be_x64_emit([3, 5, tmp0, areg], st) if al_truthy(use_t0) else st)
        st1 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st0)
        st2 = ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([38, rd, areg, 0], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i8")) else ((
            lambda rd:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
                        )(xa_be_x64_emit([135, rd, areg, 0], __th_1))
                )(st1)
        )((dg if (dg >= 0) else 11)) if (al_truthy(zext_p) and al_equal(mty, "i32")) else (xa_be_x64_load_i16_safe(dst_xloc, areg, 0, fr, st1) if al_equal(mty, "i16") else xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1))))
        if al_truthy(use_t0):
            return xa_be_x64_emit([2, areg, 5, tmp0], st2)
        else:
            return st2

def xa_be_x64_emit_loadx(dst_xloc, args, dty, loc_map, vmap, fr, data_map, st):
    return xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, None, loc_map, vmap, fr, data_map, st)

# Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
def xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_idx = nth(1, rem)
    nrem = xa_list_len(rem)
    op_val = head(reverse(rem))
    vty = xa_air_v_op_type(op_val, valtbl)
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else (vty if (not (vty is None)) else "i64")))
    op_sc = (nth(2, rem) if (nrem >= 4) else None)
    op_disp = (nth(3, rem) if (nrem >= 5) else None)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
        if al_truthy(v_var_p)
        else None
    )
    vg = (xa_be_x64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    bg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_base), sym("var"))
        else -1
    )
    ig = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_idx), sym("var"))
        else -1
    )
    sc_val = xa_be_x64_imm_scale(op_sc)
    disp_val = xa_be_x64_sib_disp_val(op_disp)
    sib_both = xa_be_x64_sib_regs_ok_p(bg, ig)
    sib_load_idx = (
        al_bool((not al_truthy(sib_both))) and
        (
            al_bool((bg >= 0)) and
            (
                al_bool((not al_num_eq(bg, 11))) and
                (al_bool((ig < 0)) and (al_bool((vg >= 0)) and al_bool((not al_num_eq(vg, 11)))))
            )
        )
    )
    sib_load_base = (
        al_bool((not al_truthy(sib_both))) and
        (
            al_bool((bg < 0)) and
            (
                al_bool((ig >= 0)) and
                (
                    al_bool((not al_num_eq(ig, 11))) and
                    (
                        al_bool((not al_num_eq((ig & 7), 4))) and
                        (al_bool((vg >= 0)) and al_bool((not al_num_eq(vg, 11))))
                    )
                )
            )
        )
    )
    sib_ok = (
        (
            sib_both
            if al_truthy(sib_both)
            else (sib_load_idx if al_truthy(sib_load_idx) else sib_load_base)
        )
        if (not (disp_val is None))
        else None
    )
    sib_op = (45 if (al_truthy(sib_ok) and
        al_num_eq(sc_val, 8) and
        (al_equal(mty, "i64") or al_equal(mty, "val") or al_equal(mty, "ptr"))) else (43 if (al_truthy(sib_ok) and al_num_eq(sc_val, 4) and al_equal(mty, "i32")) else (41 if (al_truthy(sib_ok) and al_num_eq(sc_val, 1) and al_equal(mty, "i8")) else 0)))
    if (sib_op > 0):
        if al_truthy(sib_load_idx):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit(([sib_op, bg, 11, vg] if al_num_eq(disp_val, 0) else [sib_op, bg, 11, vg, disp_val]), __th_2)
        elif al_truthy(sib_load_base):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit(([sib_op, 11, ig, vg] if al_num_eq(disp_val, 0) else [sib_op, 11, ig, vg, disp_val]), __th_2)
        elif (vg >= 0):
            return xa_be_x64_emit(([sib_op, bg, ig, vg] if al_num_eq(disp_val, 0) else [sib_op, bg, ig, vg, disp_val]), st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit(([sib_op, bg, ig, 11] if al_num_eq(disp_val, 0) else [sib_op, bg, ig, 11, disp_val]), __th_2)
    else:
        areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
        __th_3 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_2)
        __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, None, loc_map, vmap, fr, data_map, __th_3)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_4)

# Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
# active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
def xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    vg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr))
        if al_truthy(v_var_p)
        else -1
    )
    tmp0 = xa_be_x64_fr_tmp0(fr)
    lskip_r = xa_be_x64_new_lbl(".Lwbs_", st)
    lskip = head(lskip_r)
    lcall_r = xa_be_x64_new_lbl(".Lwbc_", tail(lskip_r))
    lcall = head(lcall_r)
    st0 = tail(lcall_r)
    st1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([2, 6, 5, tmp0], __th_3)
                        )(xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_2))
                )(xa_be_x64_emit([3, 5, tmp0, 7], __th_1))
        )(st0)
        if al_num_eq(vg, 7)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_load_op_gpr(op_val, 6, loc_map, vmap, fr, None, data_map, __th_2)
                )(xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_1))
        )(st0)
    )
    __th_1 = st1
    __th_2 = xa_be_x64_emit([3, 7, 0, 6], __th_1)
    __th_3 = xa_be_x64_emit([1, 0, 6], __th_2)
    __th_4 = xa_be_x64_emit([31, 0, 7], __th_3)
    __th_5 = xa_be_x64_emit([5, "e", lskip], __th_4)
    __th_6 = xa_be_x64_emit([10, 0, 7], __th_5)
    __th_7 = xa_be_x64_emit([5, "e", lskip], __th_6)
    __th_8 = xa_be_x64_emit([70, 10, 16], __th_7)
    __th_9 = xa_be_x64_emit([1, 11, 7], __th_8)
    __th_10 = xa_be_x64_emit([24, 11, 10], __th_9)
    __th_11 = xa_be_x64_emit([70, 10, 32], __th_10)
    __th_12 = xa_be_x64_emit([22, 11, 10], __th_11)
    __th_13 = xa_be_x64_emit([5, "ae", lcall], __th_12)
    __th_14 = xa_be_x64_emit([70, 10, 65496], __th_13)
    __th_15 = xa_be_x64_emit([28, 10, 10], __th_14)
    __th_16 = xa_be_x64_emit([5, "ne", lcall], __th_15)
    __th_17 = xa_be_x64_emit([0, lskip], __th_16)
    __th_18 = xa_be_x64_emit_cold([0, lcall], __th_17)
    __th_19 = xa_be_x64_emit_cold([9, "rt_rem_slot"], __th_18)
    return xa_be_x64_emit_cold([7, lskip], __th_19)

# Indexes the RA cold-safepoint save plan by linear instruction position.
def xa_be_x64_save_plan_map(plan, m):
    if (plan is None):
        return m
    else:
        return xa_be_x64_save_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))

# Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil.
def xa_be_x64_csp_saves(ctx, ipos):
    if (al_len(ctx) > 11):
        return (al_at(ctx, 11)).get(ipos)
    else:
        return None

# Highest raw save slot index in the pairs of one save-plan position, at least `mx`.
def xa_be_x64_pairs_max_raw(pairs, mx):
    if (pairs is None):
        return mx
    elif al_truthy(xa_air_ra_raw_slot_p(nth(1, head(pairs)))):
        return xa_be_x64_pairs_max_raw(tail(pairs), xa_be_x64_max2(mx, nth(1, nth(1, head(pairs)))))
    else:
        return xa_be_x64_pairs_max_raw(tail(pairs), mx)

# Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out).
def xa_be_x64_plan_max_raw(plan, mx):
    if (plan is None):
        return mx
    else:
        return xa_be_x64_plan_max_raw(tail(plan), xa_be_x64_pairs_max_raw(tail(head(plan)), mx))

# Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
# preserve into its save slot (GPRs by mov, FP values by movsd).
def xa_be_x64_emit_csp_saves_cold(saves, fr, st):
    if (saves is None):
        return st
    else:
        sv = head(saves)
        rx = xa_be_x64_resolve_loc(nth(0, sv), fr)
        sx = xa_be_x64_resolve_loc(nth(1, sv), fr)
        return xa_be_x64_emit_csp_saves_cold(tail(saves), fr, xa_be_x64_emit_cold(([96, 5, tail(sx), tail(rx)] if al_eq(head(rx), sym("xmm")) else [3, 5, tail(sx), tail(rx)]), st))

# Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
# reset to nil so no stale root outlives the call.
def xa_be_x64_emit_csp_restores_cold(saves, fr, st):
    if (saves is None):
        return st
    else:
        sv = head(saves)
        rx = xa_be_x64_resolve_loc(nth(0, sv), fr)
        sx = xa_be_x64_resolve_loc(nth(1, sv), fr)
        st1 = xa_be_x64_emit_cold(([95, tail(rx), 5, tail(sx)] if al_eq(head(rx), sym("xmm")) else [2, tail(rx), 5, tail(sx)]), st)
        return xa_be_x64_emit_csp_restores_cold(tail(saves), fr, (
            xa_be_x64_emit_cold([142, 5, tail(sx), 7], st1)
            if al_truthy(xa_air_ra_gc_slot_p(nth(1, sv)))
            else st1
        ))

def xa_be_x64_emit_alloc_hdr(r_dst, hdr, st):
    if al_truthy(xa_be_x64_i32_fits(hdr)):
        return xa_be_x64_emit([142, r_dst, 0, hdr], st)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_emit([4, 11, hdr], __th_1)
        return xa_be_x64_emit([3, r_dst, 0, 11], __th_2)

# Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
# batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
def xa_be_x64_emit_alloc_const_fast(dst_xloc, n, ntot, hdr, batch_member_p, saves, fr, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    r_dst = (dg if (dg >= 0) else 0)
    if al_truthy(batch_member_p):
        __th_1 = st
        __th_2 = xa_be_x64_emit([1, r_dst, 12], __th_1)
        __th_3 = xa_be_x64_emit([11, 12, n], __th_2)
        __th_4 = xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3)
        return xa_be_x64_store_gpr(dst_xloc, r_dst, __th_4)
    else:
        lslow_r = xa_be_x64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_be_x64_emit(([1, 12, 11] if al_num_eq(ntot, n) else [11, 12, n]), __th_5)
                                        )(xa_be_x64_emit([1, r_dst, 12], __th_4))
                                )(xa_be_x64_emit([5, "a", lslow], __th_3))
                        )(xa_be_x64_emit([22, 11, 13], __th_2))
                )(xa_be_x64_emit([14, 11, 12, ntot], __th_1))
        )(st0)
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5)
                                        )(xa_be_x64_emit_cold([9, "rt_alloc"], __th_4))
                                )(xa_be_x64_emit_cold([4, 7, ntot], __th_3))
                        )(xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2))
                )(xa_be_x64_emit_cold([0, lslow], __th_1))
        )(st1)
        st3 = (xa_be_x64_emit_cold([14, 12, 0, n], st2) if (ntot > n) else st2)
        st4 = (st3 if al_num_eq(r_dst, 0) else xa_be_x64_emit_cold([1, r_dst, 0], st3))
        st5 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3)
                        )(xa_be_x64_emit([0, ldone], __th_2))
                )(xa_be_x64_emit_cold([7, ldone], __th_1))
        )(st4)
        return xa_be_x64_store_gpr(dst_xloc, r_dst, st5)

# Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
# cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
def xa_be_x64_emit_alloc(dst_xloc, args, attrs, fill_p, valtbl, loc_map, vmap, fr, data_map, saves, st):
    op_sz = nth(0, args)
    op_hdr = nth(1, args)
    sz_imm_p = (
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_sz))
        if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i"))
        else None
    )
    imm_raw_sz = (xa_air_v_op_arg1(op_sz) if al_truthy(sz_imm_p) else 0)
    imm_oob = (
        (al_bool((imm_raw_sz < 0)) or al_bool((imm_raw_sz > 536870912)))
        if al_truthy(sz_imm_p)
        else None
    )
    imm_eff_sz = (
        (lambda a: (8 if (a < 8) else a))(xa_be_x64_align_up(imm_raw_sz, 8))
        if (al_truthy(sz_imm_p) and (not al_truthy(imm_oob)))
        else 0
    )
    const_fast_p = (
        (
            (
                al_bool((not al_truthy(imm_oob))) and
                (
                    al_bool((imm_raw_sz > 0)) and
                    (al_bool(al_num_eq((imm_raw_sz % 8), 0)) and al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")))
                )
            )
            if al_truthy(sz_imm_p)
            else None
        )
        if (not al_truthy(fill_p))
        else None
    )
    if al_truthy(const_fast_p):
        batch_member_p = xa_be_x64_attr_flag_p(attrs, "alloc-batch-member")
        bt_h = xa_air_v_get_attr(attrs, "alloc-batch-total")
        ntot = (
            tail(bt_h)
            if ((not (bt_h is None)) and
                numberp(tail(bt_h)) and
                (tail(bt_h) >= imm_eff_sz) and
                (tail(bt_h) <= 32768))
            else imm_eff_sz
        )
        return xa_be_x64_emit_alloc_const_fast(dst_xloc, imm_eff_sz, ntot, xa_air_v_op_arg1(op_hdr), batch_member_p, saves, fr, st)
    else:
        op_fill = (nth(2, args) if al_truthy(fill_p) else None)
        val_fill_p = (
            (
                lambda ft:
                    (
                        (
                            lambda fty:
                                (al_bool((fty is None)) or al_equal(str(fty), "val"))
                        )(xa_air_v_op_type(op_fill, valtbl))
                        if al_eq(ft, sym("var"))
                        else (
                            al_eq(ft, sym("imm-nil")) or
                            (
                                al_eq(ft, sym("imm-t")) or
                                (
                                    al_eq(ft, sym("imm-sym")) or
                                    (al_eq(ft, sym("imm-str")) or (al_eq(ft, sym("imm-data")) or al_eq(ft, sym("imm-quote"))))
                                )
                            )
                        )
                    )
            )(xa_air_v_op_tag(op_fill))
            if al_truthy(fill_p)
            else None
        )
        lslow_r = xa_be_x64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        tmp2 = xa_be_x64_fr_tmp2(fr)
        tmp3 = xa_be_x64_fr_tmp3(fr)
        fill_stage_off = xa_be_x64_stage_slot_off(fr, 0)
        fill_slot = (fill_stage_off if al_truthy(val_fill_p) else tmp2)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([3, 5, tmp1, 11], __th_4)
                                )(xa_be_x64_load_op_gpr(op_hdr, 11, loc_map, vmap, fr, None, data_map, __th_3))
                        )(xa_be_x64_emit([3, 5, tmp0, 11], __th_2))
                )(xa_be_x64_load_op_gpr(op_sz, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st0)
        st2a = (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([3, 5, fill_slot, 11], __th_2)
                    )(xa_be_x64_load_op_gpr(op_fill, 11, loc_map, vmap, fr, val_fill_p, data_map, __th_1))
            )(st1)
            if al_truthy(fill_p)
            else st1
        )
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([2, 1, 5, tmp1], __th_2)
                )(xa_be_x64_emit([2, 0, 5, tmp0], __th_1))
        )(st2a)
        st3 = (xa_be_x64_emit([7, lslow], st2) if al_truthy(imm_oob) else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([14, 11, 12, imm_eff_sz], __th_3)
                        )(xa_be_x64_emit([3, 5, tmp0, 11], __th_2))
                )(xa_be_x64_emit([4, 11, imm_eff_sz], __th_1))
        )(st2) if al_truthy(sz_imm_p) else (
            lambda lnz_r:
                (
                    lambda lnz:
                        (
                            lambda __th_1:
                                (
                                    lambda __th_2:
                                        (
                                            lambda __th_3:
                                                (
                                                    lambda __th_4:
                                                        (
                                                            lambda __th_5:
                                                                (
                                                                    lambda __th_6:
                                                                        (
                                                                            lambda __th_7:
                                                                                (
                                                                                    lambda __th_8:
                                                                                        (
                                                                                            lambda __th_9:
                                                                                                (
                                                                                                    lambda __th_10:
                                                                                                        (lambda __th_11: xa_be_x64_emit([23, 11, 0], __th_11))(xa_be_x64_emit([1, 11, 12], __th_10))
                                                                                                )(xa_be_x64_emit([3, 5, tmp0, 0], __th_9))
                                                                                        )(xa_be_x64_emit([31, 0, -8], __th_8))
                                                                                )(xa_be_x64_emit([11, 0, 7], __th_7))
                                                                        )(xa_be_x64_emit([0, lnz], __th_6))
                                                                )(xa_be_x64_emit([4, 0, 8], __th_5))
                                                        )(xa_be_x64_emit([5, "g", lnz], __th_4))
                                                )(xa_be_x64_emit([10, 0, 0], __th_3))
                                        )(xa_be_x64_emit([5, "a", lslow], __th_2))
                                )(xa_be_x64_emit([10, 0, 536870912], __th_1))
                        )(tail(lnz_r))
                )(head(lnz_r))
        )(xa_be_x64_new_lbl(".Laln0_", st2))))
        st4 = (
            st3
            if al_truthy(imm_oob)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (lambda __th_5: xa_be_x64_emit([3, 0, 0, 1], __th_5))(xa_be_x64_emit([1, 12, 11], __th_4))
                                    )(xa_be_x64_emit([1, 0, 12], __th_3))
                            )(xa_be_x64_emit([5, "a", lslow], __th_2))
                    )(xa_be_x64_emit([22, 11, 13], __th_1))
            )(st3)
        )
        st5 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        xa_be_x64_emit_cold([7, ldone], __th_8)
                                                                )(xa_be_x64_emit_cold([3, 0, 0, 1], __th_7))
                                                        )(xa_be_x64_emit_cold([2, 1, 5, tmp1], __th_6))
                                                )(xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5))
                                        )(xa_be_x64_emit_cold([9, "rt_alloc"], __th_4))
                                )(xa_be_x64_emit_cold([2, 7, 5, tmp0], __th_3))
                        )(xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2))
                )(xa_be_x64_emit_cold([0, lslow], __th_1))
        )(st4)
        st6 = xa_be_x64_emit([0, ldone], st5)
        if (not al_truthy(fill_p)):
            return xa_be_x64_store_gpr(dst_xloc, 0, st6)
        else:
            lloop_r = xa_be_x64_new_lbl(".Lalfill_", st6)
            lloop = head(lloop_r)
            lfend_r = xa_be_x64_new_lbl(".Lalfdn_", tail(lloop_r))
            lfend = head(lfend_r)
            st7 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (
                                                                                lambda __th_9:
                                                                                    (
                                                                                        lambda __th_10:
                                                                                            (
                                                                                                lambda __th_11:
                                                                                                    (lambda __th_12: xa_be_x64_emit([0, lfend], __th_12))(xa_be_x64_emit([7, lloop], __th_11))
                                                                                            )(xa_be_x64_emit([11, 8, 8], __th_10))
                                                                                    )(xa_be_x64_emit([3, 8, 0, 2], __th_9))
                                                                            )(xa_be_x64_emit([5, "ae", lfend], __th_8))
                                                                    )(xa_be_x64_emit([22, 8, 9], __th_7))
                                                            )(xa_be_x64_emit([0, lloop], __th_6))
                                                    )(xa_be_x64_emit([23, 9, 1], __th_5))
                                            )(xa_be_x64_emit([1, 9, 0], __th_4))
                                    )(xa_be_x64_emit([14, 8, 0, 8], __th_3))
                            )(xa_be_x64_emit([2, 2, 5, fill_slot], __th_2))
                    )(xa_be_x64_emit([2, 1, 5, tmp0], __th_1))
            )(tail(lfend_r))
            if ((not al_truthy(val_fill_p)) or
                (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) and
                    (not al_truthy(xa_air_v_hdr_kind_has_val_p((xa_air_v_op_arg1(op_hdr) % 256)))))):
                return xa_be_x64_store_gpr(dst_xloc, 0, st7)
            else:
                lwb_r = xa_be_x64_new_lbl(".Lalwb_", st7)
                lwb = head(lwb_r)
                lwbn_r = xa_be_x64_new_lbl(".Lalwbn_", tail(lwb_r))
                lwbn = head(lwbn_r)
                lwbdn_r = xa_be_x64_new_lbl(".Lalwbdn_", tail(lwbn_r))
                lwbdn = head(lwbdn_r)
                lskip_r = xa_be_x64_new_lbl(".Lalwbsk_", tail(lwbdn_r))
                lskip = head(lskip_r)
                wb_start = (
                    16
                    if (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) and
                        al_num_eq((xa_air_v_op_arg1(op_hdr) % 256), 104))
                    else 8
                )
                st8 = (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                (
                                                                    lambda __th_7:
                                                                        (
                                                                            lambda __th_8:
                                                                                (
                                                                                    lambda __th_9:
                                                                                        (
                                                                                            lambda __th_10:
                                                                                                (
                                                                                                    lambda __th_11:
                                                                                                        (
                                                                                                            lambda __th_12:
                                                                                                                (
                                                                                                                    lambda __th_13:
                                                                                                                        (
                                                                                                                            lambda __th_14:
                                                                                                                                (
                                                                                                                                    lambda __th_15:
                                                                                                                                        (
                                                                                                                                            lambda __th_16:
                                                                                                                                                (
                                                                                                                                                    lambda __th_17:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_18:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_19:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_20:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_21:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_22:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_23:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda __th_24:
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    lambda __th_25:
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            lambda __th_26:
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    lambda __th_27:
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            lambda __th_28:
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    lambda __th_29:
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            lambda __th_30:
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    lambda __th_31:
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            lambda __th_32:
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    lambda __th_33:
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            lambda __th_34:
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    lambda __th_35:
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            lambda __th_36:
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    lambda __th_37:
                                                                                                                                                                                                                                                                                                                        xa_be_x64_emit([3, 5, fill_stage_off, 11], __th_37)
                                                                                                                                                                                                                                                                                                                )(xa_be_x64_emit([4, 11, 7], __th_36))
                                                                                                                                                                                                                                                                                                        )(xa_be_x64_emit([0, lskip], __th_35))
                                                                                                                                                                                                                                                                                                )(xa_be_x64_emit([2, 0, 5, tmp1], __th_34))
                                                                                                                                                                                                                                                                                        )(xa_be_x64_emit([0, lwbdn], __th_33))
                                                                                                                                                                                                                                                                                )(xa_be_x64_emit([7, lwbn], __th_32))
                                                                                                                                                                                                                                                                        )(xa_be_x64_emit([3, 5, tmp2, 8], __th_31))
                                                                                                                                                                                                                                                                )(xa_be_x64_emit([11, 8, 8], __th_30))
                                                                                                                                                                                                                                                        )(xa_be_x64_emit([2, 8, 5, tmp2], __th_29))
                                                                                                                                                                                                                                                )(xa_be_x64_emit([9, "rt_rem_slot"], __th_28))
                                                                                                                                                                                                                                        )(xa_be_x64_emit([2, 6, 5, fill_stage_off], __th_27))
                                                                                                                                                                                                                                )(xa_be_x64_emit([1, 7, 8], __th_26))
                                                                                                                                                                                                                        )(xa_be_x64_emit([5, "ae", lwbdn], __th_25))
                                                                                                                                                                                                                )(xa_be_x64_emit([22, 8, 9], __th_24))
                                                                                                                                                                                                        )(xa_be_x64_emit([2, 9, 5, tmp3], __th_23))
                                                                                                                                                                                                )(xa_be_x64_emit([2, 8, 5, tmp2], __th_22))
                                                                                                                                                                                        )(xa_be_x64_emit([0, lwbn], __th_21))
                                                                                                                                                                                )(xa_be_x64_emit([3, 5, tmp3, 9], __th_20))
                                                                                                                                                                        )(xa_be_x64_emit([3, 5, tmp2, 8], __th_19))
                                                                                                                                                                )(xa_be_x64_emit([14, 8, 0, wb_start], __th_18))
                                                                                                                                                        )(xa_be_x64_emit([3, 5, tmp1, 0], __th_17))
                                                                                                                                                )(xa_be_x64_emit([0, lwb], __th_16))
                                                                                                                                        )(xa_be_x64_emit([7, lskip], __th_15))
                                                                                                                                )(xa_be_x64_emit([5, "ne", lwb], __th_14))
                                                                                                                        )(xa_be_x64_emit([28, 11, 11], __th_13))
                                                                                                                )(xa_be_x64_emit([70, 11, 65496], __th_12))
                                                                                                        )(xa_be_x64_emit([5, "ae", lwb], __th_11))
                                                                                                )(xa_be_x64_emit([22, 11, 8], __th_10))
                                                                                        )(xa_be_x64_emit([70, 8, 32], __th_9))
                                                                                )(xa_be_x64_emit([24, 11, 8], __th_8))
                                                                        )(xa_be_x64_emit([1, 11, 0], __th_7))
                                                                )(xa_be_x64_emit([70, 8, 16], __th_6))
                                                        )(xa_be_x64_emit([5, "e", lskip], __th_5))
                                                )(xa_be_x64_emit([10, 11, 7], __th_4))
                                        )(xa_be_x64_emit([5, "e", lskip], __th_3))
                                )(xa_be_x64_emit([31, 11, 7], __th_2))
                        )(xa_be_x64_emit([1, 11, 2], __th_1))
                )(tail(lskip_r))
                return xa_be_x64_store_gpr(dst_xloc, 0, st8)

# Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
def xa_be_x64_emit_fill_clo_env(envs, idx, fr, st):
    if (envs is None):
        return st
    else:
        clo_off = xa_be_x64_stage_slot_off(fr, 0)
        env_off = xa_be_x64_stage_slot_off(fr, al_wrap((idx + 1)))
        slot_off = al_wrap((36 + al_wrap((8 * idx))))
        return xa_be_x64_emit_fill_clo_env(tail(envs), al_wrap((idx + 1)), fr, (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([9, "rt_rem_slot"], __th_4)
                                )(xa_be_x64_emit([2, 6, 5, env_off], __th_3))
                        )(xa_be_x64_emit([14, 7, 7, slot_off], __th_2))
                )(xa_be_x64_emit([2, 7, 5, clo_off], __th_1))
        )(st))

# Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
def xa_be_x64_stage_args_loop(args, idx, base_slot, loc_map, vmap, fr, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_x64_gc_slot_off(al_wrap((base_slot + idx)))
        return xa_be_x64_stage_args_loop(tail(args), al_wrap((idx + 1)), base_slot, loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
def xa_be_x64_stage_argv_loop(args, j, argc, fr, loc_map, vmap, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((al_wrap((argc - 1)) - j)))))
        return xa_be_x64_stage_argv_loop(tail(args), al_wrap((j + 1)), argc, fr, loc_map, vmap, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
def xa_be_x64_scrub_stage_slots(cnt, fr, st):
    if (cnt <= 0):
        return st
    elif al_num_eq(cnt, 1):
        return xa_be_x64_emit([142, 5, xa_be_x64_stage_slot_off(fr, 0), 7], st)
    else:
        st1 = xa_be_x64_emit([4, 11, 7], st)
        return xa_be_x64_scrub_stage_slots_loop(0, cnt, fr, st1)

# Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
def xa_be_x64_scrub_stage_slots_loop(idx, cnt, fr, st):
    if (idx >= cnt):
        return st
    else:
        off = xa_be_x64_stage_slot_off(fr, idx)
        return xa_be_x64_scrub_stage_slots_loop(al_wrap((idx + 1)), cnt, fr, xa_be_x64_emit([3, 5, off, 11], st))

# Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
# allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
def xa_be_x64_emit_clo_new(dst_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st):
    fname = xa_air_v_callee_name(args)
    envs = tail(args)
    nenv = xa_list_len(envs)
    if al_num_eq(nenv, 0):
        clbl = xa_be_x64_clo_lbl(fname, fn_lbl_map)
        if (clbl is None):
            raise RuntimeError(("Unknown builtin closure: " + fname))
        else:
            r_d = (xa_be_x64_op_gpr_id(dst_xloc) if (xa_be_x64_op_gpr_id(dst_xloc) >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_emit([15, r_d, clbl], __th_1)
            __th_3 = xa_be_x64_emit([11, r_d, 4], __th_2)
            return xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
    else:
        flbl = xa_be_x64_fn_lbl(fname, fn_lbl_map)
        fh = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
        arity = (0 if (fh is None) else nth(2, fh))
        clo_off = xa_be_x64_stage_slot_off(fr, 0)
        st1 = xa_be_x64_stage_args_loop(envs, 1, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, st)
        __th_1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        xa_be_x64_emit([3, 5, clo_off, 0], __th_6)
                                                )(xa_be_x64_emit([9, "rt_alloc_clo"], __th_5))
                                        )(xa_be_x64_emit([4, 1, 7], __th_4))
                                )(xa_be_x64_emit([4, 2, nenv], __th_3))
                        )(xa_be_x64_emit([4, 6, arity], __th_2))
                )(xa_be_x64_emit([15, 7, flbl], __th_1))
        )(st1)
        __th_2 = xa_be_x64_emit_fill_clo_env(envs, 0, fr, __th_1)
        __th_3 = xa_be_x64_load_gpr(cons(sym("mem"), clo_off), 0, __th_2)
        __th_4 = xa_be_x64_scrub_stage_slots(al_wrap((1 + nenv)), fr, __th_3)
        return xa_be_x64_store_gpr(dst_xloc, 0, __th_4)

# Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
def xa_be_x64_split_call_args(args, gidx, fidx, eidx, vmap, valtbl, loc_map, reg_pairs, imm_regs, extras):
    if (args is None):
        if (eidx > 1024):
            raise RuntimeError(("x64 call extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(imm_regs), reverse(extras), eidx]
    else:
        op = head(args)
        tag = xa_air_v_op_tag(op)
        oty = xa_air_v_op_type(op, valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        targs = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"]
        tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                dst_reg = nth(fidx, tfp)
                if al_eq(tag, sym("var")):
                    loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
                    loc = (
                        [sym("simd-slot"), nth(1, loc0)]
                        if (al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc0)))
                        else loc0
                    )
                    return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
                else:
                    return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
            elif (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))):
                raise RuntimeError(("x64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), al_wrap((eidx + (2 if al_truthy(simd_p) else 1))), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, rk, op], extras))
        elif (gidx < 6):
            dst_reg = nth(gidx, targs)
            if al_eq(tag, sym("var")):
                loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
            else:
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
        else:
            if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("x64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, sym("gpr"), op], extras))

# Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
def xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        __th_1 = st
        __th_2 = xa_be_x64_store_extra_call_args_loop(extras, 0, 0, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_x64_emit([150, 200, n_qwords], __th_2)

# Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
def xa_be_x64_store_extra_call_args_loop(extras, t0, tmp0, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (
            None
            if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk))
            else raise_err(("x64 call extra-args overflow at slot " + str(eidx)))
        )
        op = nth(2, it)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = ((
            lambda tx, tmp1:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        xa_be_x64_emit([97, tx, 5, tmp1], __th_5)
                                                )(xa_be_x64_emit([98, 11, off, tx], __th_4))
                                        )(xa_be_x64_emit([70, 11, 0], __th_3))
                                )(xa_be_x64_load_op_xmm(op, tx, loc_map, vmap, fr, data_map, __th_2))
                        )(xa_be_x64_emit([98, 5, tmp1, tx], __th_1))
                )(st)
        )(xa_be_x64_pick_xmm_temp(None), xa_be_x64_fr_tmp1(fr)) if al_eq(rk, sym("simd")) else ((
            lambda v_var_p:
                (
                    lambda vxloc:
                        (
                            lambda vx:
                                (
                                    (
                                        lambda __th_1:
                                            (lambda __th_2: xa_be_x64_emit([71, off, 11], __th_2))(xa_be_x64_emit([80, 11, vx], __th_1))
                                    )(st)
                                    if (vx >= 0)
                                    else (
                                        lambda __th_1:
                                            (
                                                lambda __th_2:
                                                    xa_be_x64_emit([71, off, 11], __th_2)
                                            )(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1))
                                    )(st)
                                )
                        )((xa_be_x64_op_xmm_id(vxloc) if al_truthy(v_var_p) else -1))
                )((xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr) if al_truthy(v_var_p) else None))
        )(al_eq(xa_air_v_op_tag(op), sym("var"))) if al_eq(rk, sym("fp")) else (
            lambda v_var_p:
                (
                    lambda vg:
                        (
                            xa_be_x64_emit([71, off, vg], st)
                            if (vg >= 0)
                            else (
                                lambda imm32:
                                    (
                                        xa_be_x64_emit([150, off, imm32], st)
                                        if (not (imm32 is None))
                                        else (
                                            lambda __th_1:
                                                (
                                                    lambda __th_2:
                                                        xa_be_x64_emit([71, off, 11], __th_2)
                                                )(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1))
                                        )(st)
                                    )
                            )(xa_be_x64_const_i32_if_ok(op, None, data_map))
                        )
                )((
                        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
                        if al_truthy(v_var_p)
                        else -1
                    ))
        )(al_eq(xa_air_v_op_tag(op), sym("var")))))
        return xa_be_x64_store_extra_call_args_loop(tail(extras), t0, tmp0, loc_map, vmap, fr, data_map, st1)

# Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
def xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, st):
    if (imm_regs is None):
        return st
    else:
        it = head(imm_regs)
        rname = head(it)
        op = tail(it)
        gid = xa_be_x64_gpr_id(rname)
        if (gid >= 0):
            return xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, None, data_map, st))
        else:
            xid = xa_be_x64_xmm_id(rname)
            return xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm(op, xid, loc_map, vmap, fr, data_map, st))

# Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
# cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
def xa_be_x64_emit_fixed_args_setup(args, extra_pairs, valtbl, loc_map, vmap, fr, data_map, st):
    sp = xa_be_x64_split_call_args(args, 0, 0, 0, vmap, valtbl, loc_map, None, None, None)
    reg_pairs = xa_append_fast(nth(0, sp), extra_pairs)
    imm_regs = nth(1, sp)
    extras = nth(2, sp)
    n_qwords = nth(3, sp)
    st1 = xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st)
    movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "r11"))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("Call parcopy error: " + nth(1, movs)))
    else:
        __th_1 = st1
        __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1)
        return xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)

# Receive 1 or multiple return values into dsts
# Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
def xa_be_x64_mv_reg_for_idx(i):
    __xar_case_k = i
    if al_equal(__xar_case_k, 0):
        return "rax"
    elif al_equal(__xar_case_k, 1):
        return "rdx"
    elif al_equal(__xar_case_k, 2):
        return "rcx"
    elif al_equal(__xar_case_k, 3):
        return "r8"
    else:
        return None

# Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
def xa_be_x64_emit_recv_fill_nil_xlocs(xlocs, lives, st):
    if ((xlocs is None) or (lives is None)):
        return st
    else:
        return xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(lives), (
            xa_be_x64_store_const_xloc(head(xlocs), [sym("imm-nil")], None, None, st)
            if al_truthy(head(lives))
            else st
        ))

# Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
def xa_be_x64_mv_build_parcopy_123(raw_locs, lives, idx, acc):
    if ((raw_locs is None) or (lives is None) or (idx >= 4)):
        return reverse(acc)
    elif al_truthy(head(lives)):
        return xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), cons(cons(head(raw_locs), xa_be_x64_mv_reg_for_idx(idx)), acc))
    else:
        return xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), acc)

# Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
def xa_be_x64_mv_off_ok_p(idx):
    return al_bool((al_wrap((232 + al_wrap((8 * al_wrap((idx - 4)))))) < 264))

# Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
def xa_be_x64_fp_ret_count_ok_p(n):
    return al_bool((n <= 8))

# Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
def xa_be_x64_emit_recv_mv_extra_4plus(xlocs, lives, idx, fr, st):
    if ((xlocs is None) or (lives is None)):
        return st
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    elif (not al_truthy(head(lives))):
        return xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st)
    else:
        xloc = head(xlocs)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        lnil_r = xa_be_x64_new_lbl(".Lmv4n_", st)
        lnil = head(lnil_r)
        ldone_r = xa_be_x64_new_lbl(".Lmv4d_", tail(lnil_r))
        ldone = head(ldone_r)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit([5, "le", lnil], __th_3))(xa_be_x64_emit([10, 11, idx], __th_2))
                )(xa_be_x64_emit([2, 11, 5, tmp1], __th_1))
        )(tail(ldone_r))
        st2 = (
            xa_be_x64_emit([70, tail(xloc), gs_off], st1)
            if al_eq(head(xloc), sym("gpr"))
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, gs_off], __th_1))
            )(st1)
        )
        st3 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([0, ldone], __th_4)
                                )(xa_be_x64_store_const_xloc(xloc, [sym("imm-nil")], None, None, __th_3))
                        )(xa_be_x64_emit([0, lnil], __th_2))
                )(xa_be_x64_emit([7, ldone], __th_1))
        )(st2)
        return xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st3)

# Advance past the first n elements of a list (used to slice return destinations 4+).
def xa_be_x64_drop_first_n(xs, n):
    if ((xs is None) or (n <= 0)):
        return xs
    else:
        return xa_be_x64_drop_first_n(tail(xs), al_wrap((n - 1)))

# Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
# Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
def xa_be_x64_emit_mv_gpr_recv_core(ra_locs, xlocs, live_flags, fr, skip_clear_marker_p, st):
    n = xa_list_len(xlocs)
    lsng_r = xa_be_x64_new_lbl(".Lmvsng_", st)
    lsng = head(lsng_r)
    ldone_r = xa_be_x64_new_lbl(".Lmvdon_", tail(lsng_r))
    ldone = head(ldone_r)
    xloc0 = head(xlocs)
    live0 = head(live_flags)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    pairs123 = xa_be_x64_mv_build_parcopy_123(tail(ra_locs), tail(live_flags), 1, None)
    movs123 = (None if (pairs123 is None) else xa_air_ra_resolve_parcopy(pairs123, "r11"))
    st0 = tail(ldone_r)
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (lambda __th_9: xa_be_x64_emit([76, "le", 2, 0], __th_9))(xa_be_x64_emit([10, 11, 1], __th_8))
                                                            )(xa_be_x64_emit([4, 0, 7], __th_7))
                                                    )(xa_be_x64_emit([3, 5, tmp1, 11], __th_6))
                                            )(xa_be_x64_emit([70, 11, 216], __th_5))
                                    )(xa_be_x64_emit([3, 5, tmp0, 0], __th_4))
                            )(xa_be_x64_emit([5, "ne", lsng], __th_3))
                    )(xa_be_x64_emit([22, 11, 4], __th_2))
            )(xa_be_x64_emit([70, 11, 224], __th_1))
    )(st0)
    st2 = (
        (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_emit([76, "le", 1, 0], __th_2))(xa_be_x64_emit([10, 11, 2], __th_1))
        )(st1)
        if (n >= 3)
        else st1
    )
    st3 = (
        (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_emit([76, "le", 8, 0], __th_2))(xa_be_x64_emit([10, 11, 3], __th_1))
        )(st2)
        if (n >= 4)
        else st2
    )
    st4 = (
        raise_err(("MV recv parcopy error: " + nth(1, movs123)))
        if (pairp(movs123) and al_eq(head(movs123), sym("err")))
        else xa_be_x64_emit_parcopy_movs(movs123, fr, st3)
    )
    rest4 = xa_be_x64_drop_first_n(xlocs, 4)
    rest4_l = xa_be_x64_drop_first_n(live_flags, 4)
    st4b = xa_be_x64_emit_recv_mv_extra_4plus(rest4, rest4_l, 4, fr, st4)
    st4c = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_store_gpr(xloc0, 11, __th_2)
                )(xa_be_x64_emit([2, 11, 5, tmp0], __th_1))
        )(st4b)
        if al_truthy(live0)
        else st4b
    )
    st4d = (
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([0, lsng], __th_2))(xa_be_x64_emit([7, ldone], __th_1))
    )(st4c)
    st4e = (xa_be_x64_store_gpr(xloc0, 0, st4d) if al_truthy(live0) else st4d)
    st5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([0, ldone], __th_2)
            )(xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(live_flags), __th_1))
    )(st4e)
    if al_truthy(skip_clear_marker_p):
        return st5
    else:
        __th_1 = st5
        __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
        return xa_be_x64_emit([71, 224, 11], __th_2)

# Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
def xa_be_x64_vname_live_p(vname, vmap, live_m):
    vid = vmap.get(vname)
    return (al_bool((not (vid is None))) and al_bool((vid in live_m)))

# Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
def xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, fidx, gpr_ra, gpr_xl, gpr_live, fp_pairs):
    if (dsts is None):
        return [reverse(gpr_ra), reverse(gpr_xl), reverse(gpr_live), reverse(fp_pairs)]
    else:
        d = head(dsts)
        dname = xa_air_v_dst_name(d)
        dty = xa_air_v_dst_type(d)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(dty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        vid = vmap.get(dname)
        live_p = al_bool((vid in xa_be_x64_fr_live_m(fr)))
        loc0 = loc_map.get(vid)
        loc = (
            [sym("simd-slot"), nth(1, loc0)]
            if (al_eq(rk, sym("simd")) and al_truthy(xa_air_ra_raw_slot_p(loc0)))
            else loc0
        )
        tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
        if al_truthy(fp_or_simd):
            if (not al_truthy(xa_be_x64_fp_ret_count_ok_p(al_wrap((fidx + 1))))):
                raise RuntimeError(("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx " + str(fidx)))
            else:
                np = (cons(cons(loc, nth(fidx, tfp)), fp_pairs) if al_truthy(live_p) else fp_pairs)
                return xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, al_wrap((fidx + 1)), gpr_ra, gpr_xl, gpr_live, np)
        else:
            return xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, fidx, cons(loc, gpr_ra), cons(xa_be_x64_resolve_loc(loc, fr), gpr_xl), cons(live_p, gpr_live), fp_pairs)

# Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
def xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st):
    if (dsts is None):
        return st
    else:
        sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None)
        gpr_ra = nth(0, sp)
        gpr_xl = nth(1, sp)
        gpr_live = nth(2, sp)
        fp_pairs = nth(3, sp)
        fp_movs = (None if (fp_pairs is None) else xa_air_ra_resolve_parcopy(fp_pairs, "r11"))
        st1 = (
            raise_err(("Recv FP parcopy error: " + nth(1, fp_movs)))
            if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err")))
            else xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
        )
        ng = xa_list_len(gpr_xl)
        if al_num_eq(ng, 0):
            return st1
        elif al_num_eq(ng, 1):
            if al_truthy(head(gpr_live)):
                return xa_be_x64_store_gpr(head(gpr_xl), 0, st1)
            else:
                return st1
        else:
            return xa_be_x64_emit_mv_gpr_recv_core(gpr_ra, gpr_xl, gpr_live, fr, None, st1)

# True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy).
def xa_be_x64_dsts_unused_p(dsts, use_cnt_m):
    if (dsts is None):
        return True
    elif (not (use_cnt_m.get(xa_air_v_dst_name(head(dsts))) is None)):
        return None
    else:
        return xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m)

# Destinations a call must receive: a multi-result call whose results after the first are never used receives only
# its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
def xa_be_x64_mv_live_dsts(dsts, use_cnt_m):
    if (pairp(dsts) and
        pairp(tail(dsts)) and
        al_truthy(xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m))):
        return [head(dsts)]
    else:
        return dsts

# After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
# outlives the call site (the same final marker state as the full MV receive sequence).
def xa_be_x64_mv_post_clear(dsts, rdsts, st):
    if (xa_list_len(dsts) > xa_list_len(rdsts)):
        return xa_be_x64_emit([150, 224, 0], st)
    else:
        return st

# Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
# gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
def xa_be_x64_emit_recv_exact(dsts, loc_map, vmap, fr, st):
    sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None)
    gpr_ra = nth(0, sp)
    gpr_xl = nth(1, sp)
    gpr_live = nth(2, sp)
    fp_pairs = nth(3, sp)
    fp_movs = (None if (fp_pairs is None) else xa_air_ra_resolve_parcopy(fp_pairs, "r11"))
    st1 = (
        raise_err(("Recv FP parcopy error: " + nth(1, fp_movs)))
        if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err")))
        else xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
    )
    pairs = xa_be_x64_mv_build_parcopy_123(gpr_ra, gpr_live, 0, None)
    movs = (None if (pairs is None) else xa_air_ra_resolve_parcopy(pairs, "r11"))
    __th_1 = (
        raise_err(("MV exact recv parcopy error: " + nth(1, movs)))
        if (pairp(movs) and al_eq(head(movs), sym("err")))
        else xa_be_x64_emit_parcopy_movs(movs, fr, st1)
    )
    __th_2 = xa_be_x64_emit_recv_exact_4plus(xa_be_x64_drop_first_n(gpr_xl, 4), xa_be_x64_drop_first_n(gpr_live, 4), 4, __th_1)
    return xa_be_x64_emit([150, 224, 0], __th_2)

# Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations.
def xa_be_x64_emit_recv_exact_4plus(xlocs, lives, idx, st):
    if ((xlocs is None) or (lives is None)):
        return st
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    elif (not al_truthy(head(lives))):
        return xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st)
    else:
        xloc = head(xlocs)
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        st1 = (
            xa_be_x64_emit([70, tail(xloc), gs_off], st)
            if al_eq(head(xloc), sym("gpr"))
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_store_gpr(xloc, 11, __th_2))(xa_be_x64_emit([70, 11, gs_off], __th_1))
            )(st)
        )
        return xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st1)

# Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
def xa_be_x64_args_all_gpr_p(args, valtbl):
    if (args is None):
        return True
    else:
        oty = xa_air_v_op_type(head(args), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return None
        else:
            return xa_be_x64_args_all_gpr_p(tail(args), valtbl)

# Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
# falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
def xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    op_clo = head(args)
    cargs = tail(args)
    argc = xa_list_len(cargs)
    if ((argc <= 6) and
        (xa_list_len(dsts) <= 1) and
        al_truthy(xa_be_x64_args_all_gpr_p(cargs, valtbl))):
        lslow_r = xa_be_x64_new_lbl(".Lccslw_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_x64_new_lbl(".Lccdn_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        xa_be_x64_emit([5, "ne", lslow], __th_8)
                                                                )(xa_be_x64_emit([10, 11, argc], __th_7))
                                                        )(xa_be_x64_emit([2, 11, 11, 12], __th_6))
                                                )(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5))
                                        )(xa_be_x64_emit([5, "ne", lslow], __th_4))
                                )(xa_be_x64_emit([10, 11, 4], __th_3))
                        )(xa_be_x64_emit([31, 11, 7], __th_2))
                )(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(st0)
        clo_pair = (
            [cons("r10", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))]
            if al_eq(xa_air_v_op_tag(op_clo), sym("var"))
            else None
        )
        st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1)
        st3 = (
            st2
            if al_eq(xa_air_v_op_tag(op_clo), sym("var"))
            else xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2)
        )
        st4 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: xa_be_x64_emit([0, ldone], __th_3))(xa_be_x64_emit([59, 11], __th_2))
                )(xa_be_x64_emit([2, 11, 10, 4], __th_1))
        )(st3)
        st5a = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, [cons([0, lslow], nth(1, st4)), nth(0, st4), nth(2, st4)])
        st5b = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        xa_be_x64_emit([7, ldone], __th_6)
                                                )(xa_be_x64_scrub_stage_slots(argc, fr, __th_5))
                                        )(xa_be_x64_emit([9, "rt_call_clo"], __th_4))
                                )(xa_be_x64_emit(([4, 2, 0] if al_num_eq(argc, 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_3))
                        )(xa_be_x64_emit([4, 6, argc], __th_2))
                )(xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_1))
        )(st5a)
        st5 = [nth(1, st5b), nth(0, st5b), nth(2, st5b)]
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st5)
    else:
        st0 = (xa_be_x64_emit([150, 224, 0], st) if (xa_list_len(dsts) > 1) else st)
        st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        st2 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, st1)
        __th_1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([9, "rt_call_clo"], __th_3)
                        )(xa_be_x64_emit(([4, 2, 0] if al_num_eq(argc, 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_2))
                )(xa_be_x64_emit([4, 6, argc], __th_1))
        )(st2)
        __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)

# Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
def xa_be_x64_emit_call_rt(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    rt_name = xa_air_v_callee_name(args)
    cargs = tail(args)
    var_p = xa_be_x64_rt_variadic_p(rt_name)
    st0 = (xa_be_x64_emit([150, 224, 0], st) if (xa_list_len(dsts) > 1) else st)
    if al_truthy(var_p):
        argc = xa_list_len(cargs)
        st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        __th_1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([9, rt_name], __th_3)
                        )(xa_be_x64_emit(([4, 6, 0] if al_num_eq(argc, 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_2))
                )(xa_be_x64_emit([4, 7, argc], __th_1))
        )(st1)
        __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    else:
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([9, rt_name], __th_2)
                )(xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1))
        )(st0)
        return xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st1)

# Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated.
def xa_be_x64_emit_scrub_list(locs, fr, st):
    if (locs is None):
        return st
    else:
        xloc = xa_be_x64_resolve_loc(head(locs), fr)
        return xa_be_x64_emit_scrub_list(tail(locs), fr, xa_be_x64_store_const_xloc(xloc, [sym("imm-nil")], None, None, st))

# Look up the list of GC locations to scrub at a given arena-exit instruction position.
def xa_be_x64_find_scrub_locs(ae_pos, plan):
    if (plan is None):
        return None
    elif al_num_eq(nth(0, head(plan)), ae_pos):
        return nth(1, head(plan))
    else:
        return xa_be_x64_find_scrub_locs(ae_pos, tail(plan))

# Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations.
def xa_be_x64_move_stage_to_dsts(dsts, idx, argc, fr, loc_map, vmap, st):
    if (dsts is None):
        return st
    else:
        d = head(dsts)
        xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d), loc_map, vmap, fr)
        st1 = (
            xa_be_x64_mov_xloc(xloc, cons(sym("mem"), xa_be_x64_stage_slot_off(fr, idx)), fr, st)
            if (idx < argc)
            else xa_be_x64_store_const_xloc(xloc, [sym("imm-nil")], None, None, st)
        )
        return xa_be_x64_move_stage_to_dsts(tail(dsts), al_wrap((idx + 1)), argc, fr, loc_map, vmap, st1)

# Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi).
def xa_be_x64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st):
    nd = xa_list_len(dsts)
    slocs = xa_be_x64_find_scrub_locs(ipos, xa_air_ra_res_scrub_plan(ra_res))
    if (nd <= 1):
        st1 = (
            xa_be_x64_load_op_gpr(head(args), 7, loc_map, vmap, fr, None, data_map, st)
            if pairp(args)
            else xa_be_x64_emit([4, 7, 7], st)
        )
        st2 = xa_be_x64_emit_scrub_list(slocs, fr, st1)
        st3 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([9, "rt_arena_exit"], __th_3)
                        )(xa_be_x64_emit([71, 224, 11], __th_2))
                )(xa_be_x64_emit([4, 11, 0], __th_1))
        )(st2)
        if al_num_eq(nd, 1):
            return xa_be_x64_store_gpr(xa_be_x64_vreg_loc(xa_air_v_dst_name(head(dsts)), loc_map, vmap, fr), 0, st3)
        else:
            return st3
    else:
        argc = xa_list_len(args)
        __th_1 = st
        __th_2 = xa_be_x64_stage_args_loop(args, 0, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit_scrub_list(slocs, fr, __th_2)
        __th_4 = xa_be_x64_emit([9, "rt_arena_exit_mv"], __th_3)
        __th_5 = xa_be_x64_move_stage_to_dsts(dsts, 0, argc, fr, loc_map, vmap, __th_4)
        return xa_be_x64_scrub_stage_slots(argc, fr, __th_5)

# Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
# thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
def xa_be_x64_emit_catch_enter(args, blk_lbl_map, bmap, st):
    bref = head(args)
    hbid = bmap.get(xa_air_v_op_arg1(bref))
    hlbl = blk_lbl_map.get(hbid)
    lz_r = xa_be_x64_new_lbl(".Lctz_", st)
    lzer = head(lz_r)
    lp_r = xa_be_x64_new_lbl(".Lctp_", tail(lz_r))
    lpush = head(lp_r)
    le_r = xa_be_x64_new_lbl(".Lcte_", tail(lp_r))
    lerr = head(le_r)
    __th_1 = tail(le_r)
    __th_2 = xa_be_x64_emit([70, 1, 208], __th_1)
    __th_3 = xa_be_x64_emit([10, 1, 0], __th_2)
    __th_4 = xa_be_x64_emit([5, "e", lzer], __th_3)
    __th_5 = xa_be_x64_emit([14, 2, 1, 32], __th_4)
    __th_6 = xa_be_x64_emit([70, 0, 0], __th_5)
    __th_7 = xa_be_x64_emit([11, 0, 63392], __th_6)
    __th_8 = xa_be_x64_emit([22, 2, 0], __th_7)
    __th_9 = xa_be_x64_emit([5, "ae", lerr], __th_8)
    __th_10 = xa_be_x64_emit_cold([0, lerr], __th_9)
    __th_11 = xa_be_x64_emit_cold([9, "rt_err_catch_depth"], __th_10)
    __th_12 = xa_be_x64_emit_cold([75], __th_11)
    __th_13 = xa_be_x64_emit([7, lpush], __th_12)
    __th_14 = xa_be_x64_emit([0, lzer], __th_13)
    __th_15 = xa_be_x64_emit([70, 2, 0], __th_14)
    __th_16 = xa_be_x64_emit([11, 2, 8704], __th_15)
    __th_17 = xa_be_x64_emit([0, lpush], __th_16)
    __th_18 = xa_be_x64_emit([3, 2, 0, 1], __th_17)
    __th_19 = xa_be_x64_emit([3, 2, 8, 5], __th_18)
    __th_20 = xa_be_x64_emit([3, 2, 16, 4], __th_19)
    __th_21 = xa_be_x64_emit([15, 0, hlbl], __th_20)
    __th_22 = xa_be_x64_emit([3, 2, 24, 0], __th_21)
    return xa_be_x64_emit([71, 208, 2], __th_22)

# Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required).
def xa_be_x64_emit_clz_clean(dst_xloc, op_a, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    r_d = (dg if (dg >= 0) else 11)
    lzero_r = xa_be_x64_new_lbl(".Lclz0_", st)
    lzero = head(lzero_r)
    ldn_r = xa_be_x64_new_lbl(".Lclzd_", tail(lzero_r))
    ldn = head(ldn_r)
    __th_1 = tail(ldn_r)
    __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1)
    __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
    __th_4 = xa_be_x64_emit([5, "e", lzero], __th_3)
    __th_5 = xa_be_x64_emit([139, r_d, 11], __th_4)
    __th_6 = xa_be_x64_emit([33, r_d, 63], __th_5)
    __th_7 = xa_be_x64_emit([7, ldn], __th_6)
    __th_8 = xa_be_x64_emit([0, lzero], __th_7)
    __th_9 = xa_be_x64_emit([4, r_d, 64], __th_8)
    __th_10 = xa_be_x64_emit([0, ldn], __th_9)
    return xa_be_x64_store_gpr(dst_xloc, r_d, __th_10)

# Load an operand into an XMM register, narrowing f64 immediates to f32 via cvtsd2ss when ety is "f32".
def xa_be_x64_load_op_xmm_typed(op, ety, xreg, loc_map, vmap, fr, data_map, st):
    st1 = xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st)
    if (al_equal(ety, "f32") and (not al_eq(xa_air_v_op_tag(op), sym("var")))):
        return xa_be_x64_emit([117, xreg, xreg], st1)
    else:
        return st1

# Float/SIMD binary op helper on XMM (dst = a op b; `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore)
def xa_be_x64_emit_xmm_binop_ex(xx_op, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, ety, f32_cvt_p, simd16_p):
    dx = xa_be_x64_op_xmm_id(dst_xloc)
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    b_xloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    a_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
        if al_eq(xa_air_v_op_tag(op_a), sym("var"))
        else None
    )
    bx = (xa_be_x64_op_xmm_id(b_xloc) if al_truthy(b_var_p) else -1)
    ax = (-1 if (a_xloc is None) else xa_be_x64_op_xmm_id(a_xloc))
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    ld_op = (97 if (al_truthy(simd16_p) or al_truthy(xa_be_x64_fr_has_simd(fr))) else 95)
    st_op = (98 if (al_truthy(simd16_p) or al_truthy(xa_be_x64_fr_has_simd(fr))) else 96)
    imm_b_f32 = (al_equal(ety, "f32") and al_bool((not al_truthy(b_var_p))))
    r_d = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(([bx] if (bx >= 0) else None)))
    st0 = (xa_be_x64_emit([st_op, 5, tmp0, r_d], st) if (dx < 0) else st)
    if (al_truthy(f32_cvt_p) or
        al_truthy(imm_b_f32) or
        ((bx >= 0) and al_num_eq(bx, r_d) and (not al_equal(a_xloc, b_xloc)))):
        t1 = xa_be_x64_pick_xmm_temp([r_d, (ax if (ax >= 0) else -1), (bx if (bx >= 0) else -1)])
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, __th_3)
                        )(xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2))
                )(xa_be_x64_emit([st_op, 5, tmp1, t1], __th_1))
        )(st0)
        s2 = (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([117, r_d, r_d], __th_4)
                                    )(xa_be_x64_emit([xx_op, r_d, t1], __th_3))
                            )(xa_be_x64_emit([116, t1, t1], __th_2))
                    )(xa_be_x64_emit([116, r_d, r_d], __th_1))
            )(s1)
            if al_truthy(f32_cvt_p)
            else xa_be_x64_emit([xx_op, r_d, t1], s1)
        )
        s3 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_store_xmm(dst_xloc, r_d, fr, __th_2)
                )(xa_be_x64_emit([ld_op, t1, 5, tmp1], __th_1))
        )(s2)
        if (dx < 0):
            return xa_be_x64_emit([ld_op, r_d, 5, tmp0], s3)
        else:
            return s3
    else:
        st1 = xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, st0)
        st2 = (
            xa_be_x64_emit([xx_op, r_d, bx], st1)
            if (bx >= 0)
            else (
                lambda t1:
                    (
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    (
                                        lambda __th_3:
                                            (
                                                lambda __th_4:
                                                    xa_be_x64_emit([ld_op, t1, 5, tmp1], __th_4)
                                            )(xa_be_x64_emit([xx_op, r_d, t1], __th_3))
                                    )(xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2))
                            )(xa_be_x64_emit([st_op, 5, tmp1, t1], __th_1))
                    )(st1)
            )(xa_be_x64_pick_xmm_temp([r_d]))
        )
        st3 = xa_be_x64_store_xmm(dst_xloc, r_d, fr, st2)
        if (dx < 0):
            return xa_be_x64_emit([ld_op, r_d, 5, tmp0], st3)
        else:
            return st3

# Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
# without clobbering live XMM vregs, returning the normalized predicate.
def xa_be_x64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st):
    has_pred = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
    pred0 = (string_downcase(xa_air_v_op_arg1(head(args))) if al_truthy(has_pred) else "eq")
    pred = ("eq" if al_equal(pred0, "==") else ("une" if al_equal(pred0, "!=") else ("olt" if al_equal(pred0, "<") else ("ole" if al_equal(pred0, "<=") else ("ogt" if al_equal(pred0, ">") else ("oge" if al_equal(pred0, ">=") else pred0))))))
    rem = (tail(args) if al_truthy(has_pred) else args)
    op_a = nth(0, rem)
    op_b = nth(1, rem)
    f32_p = al_or(
        xa_air_v_type_is_p(xa_air_v_op_type(op_a, valtbl), "f32"),
        lambda: xa_air_v_type_is_p(xa_air_v_op_type(op_b, valtbl), "f32")
    )
    swap_p = (
        al_equal(pred, "olt") or
        (
            al_equal(pred, "lt") or
            (
                al_equal(pred, "ole") or
                (al_equal(pred, "le") or (al_equal(pred, "ugt") or al_equal(pred, "uge")))
            )
        )
    )
    lhs = (op_b if al_truthy(swap_p) else op_a)
    rhs = (op_a if al_truthy(swap_p) else op_b)
    lx = (
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(lhs), sym("var"))
        else -1
    )
    rx = (
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(rhs), sym("var"))
        else -1
    )
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    need_tl = (f32_p if al_truthy(f32_p) else al_bool((lx < 0)))
    need_tr = (f32_p if al_truthy(f32_p) else al_bool((rx < 0)))
    tl = (lx if (not al_truthy(need_tl)) else xa_be_x64_pick_xmm_temp(([rx] if (rx >= 0) else None)))
    tr = (rx if (not al_truthy(need_tr)) else xa_be_x64_pick_xmm_temp([tl, (lx if (lx >= 0) else -1)]))
    s0 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_load_op_xmm_typed(lhs, ("f32" if al_truthy(f32_p) else "f64"), tl, loc_map, vmap, fr, data_map, __th_2)
                )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tl), __th_1))
        )(st)
        if al_truthy(need_tl)
        else st
    )
    s0b = (xa_be_x64_emit([116, tl, tl], s0) if al_truthy(f32_p) else s0)
    s1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_load_op_xmm_typed(rhs, ("f32" if al_truthy(f32_p) else "f64"), tr, loc_map, vmap, fr, data_map, __th_2)
                )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, tr), __th_1))
        )(s0b)
        if al_truthy(need_tr)
        else s0b
    )
    s1b = (xa_be_x64_emit([116, tr, tr], s1) if al_truthy(f32_p) else s1)
    s2 = xa_be_x64_emit([91, tl, tr], s1b)
    s3 = (xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tr, 5, tmp1), s2) if al_truthy(need_tr) else s2)
    s4 = (xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tl, 5, tmp0), s3) if al_truthy(need_tl) else s3)
    return cons(pred, s4)

# Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR.
def xa_be_x64_emit_fcmp(dst_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    res = xa_be_x64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st)
    pred = head(res)
    s4 = tail(res)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    dg = xa_be_x64_op_gpr_id(dst_xloc)
    t0 = (xa_be_x64_pick_gpr_temp(None) if (dg < 0) else -1)
    rd2 = (dg if (dg >= 0) else t0)
    s5 = (xa_be_x64_emit([3, 5, tmp0, rd2], s4) if (dg < 0) else s4)
    s6 = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([76, "b", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 0], __th_3))
                    )(xa_be_x64_emit([141, rd2], __th_2))
            )(xa_be_x64_emit([140, "e", rd2], __th_1))
    )(s5) if (al_equal(pred, "oeq") or al_equal(pred, "eq")) else ((
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "e", rd2], __th_1))
    )(s5) if al_equal(pred, "ueq") else ((
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "ne", rd2], __th_1))
    )(s5) if al_equal(pred, "one") else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([76, "b", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 1], __th_3))
                    )(xa_be_x64_emit([141, rd2], __th_2))
            )(xa_be_x64_emit([140, "ne", rd2], __th_1))
    )(s5) if (al_equal(pred, "une") or al_equal(pred, "ne")) else ((
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "b", rd2], __th_1))
    )(s5) if (al_equal(pred, "ult") or al_equal(pred, "ugt")) else ((
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, "be", rd2], __th_1))
    )(s5) if (al_equal(pred, "ule") or al_equal(pred, "uge")) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([76, "ne", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 1], __th_3))
                    )(xa_be_x64_emit([141, rd2], __th_2))
            )(xa_be_x64_emit([140, "ae", rd2], __th_1))
    )(s5) if al_equal(pred, "ord") else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([76, "ne", rd2, 11], __th_4))(xa_be_x64_emit([4, 11, 0], __th_3))
                    )(xa_be_x64_emit([141, rd2], __th_2))
            )(xa_be_x64_emit([140, "b", rd2], __th_1))
    )(s5) if al_equal(pred, "uno") else (
        lambda cc:
            (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([141, rd2], __th_2))(xa_be_x64_emit([140, cc, rd2], __th_1))
            )(s5)
    )((
            "ae"
            if (al_equal(pred, "ole") or al_equal(pred, "le") or al_equal(pred, "oge") or al_equal(pred, "ge"))
            else "a"
        ))))))))))
    if (dg >= 0):
        return s6
    else:
        __th_1 = s6
        __th_2 = xa_be_x64_store_gpr(dst_xloc, rd2, __th_1)
        return xa_be_x64_emit([2, rd2, 5, tmp0], __th_2)

# Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
# OSXSAVE/XGETBV YMM state) returning 0/1.
def xa_be_x64_emit_cpuid_bit(leaf, subleaf, reg_id, mask, need_xgetbv, d0_xloc, fr, st):
    tmp0 = xa_be_x64_fr_tmp0(fr)
    lfail_r = xa_be_x64_new_lbl(".Lcpf_", st)
    lfail = head(lfail_r)
    ldone_r = xa_be_x64_new_lbl(".Lcpd_", tail(lfail_r))
    ldone = head(ldone_r)
    is_ext = al_bool((leaf >= 2147483648))
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (lambda __th_6: xa_be_x64_emit([5, "b", lfail], __th_6))(xa_be_x64_emit([22, 0, 11], __th_5))
                                    )(xa_be_x64_emit([4, 11, leaf], __th_4))
                            )(xa_be_x64_emit([103], __th_3))
                    )(xa_be_x64_emit([4, 0, (2147483648 if al_truthy(is_ext) else 0)], __th_2))
            )(xa_be_x64_emit([3, 5, tmp0, 3], __th_1))
    )(tail(ldone_r))
    st2 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (lambda __th_10: xa_be_x64_emit([5, "ne", lfail], __th_10))(xa_be_x64_emit([10, 0, 6], __th_9))
                                                                        )(xa_be_x64_emit([31, 0, 6], __th_8))
                                                                )(xa_be_x64_emit([104], __th_7))
                                                        )(xa_be_x64_emit([27, 1, 1], __th_6))
                                                )(xa_be_x64_emit([5, "ne", lfail], __th_5))
                                        )(xa_be_x64_emit([10, 1, 402653184], __th_4))
                                )(xa_be_x64_emit([31, 1, 402653184], __th_3))
                        )(xa_be_x64_emit([103], __th_2))
                )(xa_be_x64_emit([4, 0, 1], __th_1))
        )(st1)
        if al_truthy(need_xgetbv)
        else st1
    )
    st3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (lambda __th_12: xa_be_x64_emit([2, 3, 5, tmp0], __th_12))(xa_be_x64_emit([0, ldone], __th_11))
                                                                                    )(xa_be_x64_emit([4, 11, 0], __th_10))
                                                                            )(xa_be_x64_emit([0, lfail], __th_9))
                                                                    )(xa_be_x64_emit([7, ldone], __th_8))
                                                            )(xa_be_x64_emit([4, 11, 1], __th_7))
                                                    )(xa_be_x64_emit([5, "e", lfail], __th_6))
                                            )(xa_be_x64_emit([28, reg_id, 11], __th_5))
                                    )(xa_be_x64_emit([4, 11, mask], __th_4))
                            )(xa_be_x64_emit([103], __th_3))
                    )(xa_be_x64_emit([4, 1, subleaf], __th_2))
            )(xa_be_x64_emit([4, 0, leaf], __th_1))
    )(st2)
    return xa_be_x64_store_gpr(d0_xloc, 11, st3)

# Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt).
def xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st):
    a0 = (head(args) if pairp(args) else None)
    raw = (
        string_downcase(xa_air_v_op_arg1(a0))
        if ((not (a0 is None)) and stringp(xa_air_v_op_arg1(a0)))
        else ""
    )
    dg = xa_be_x64_op_gpr_id(d0_xloc)
    if al_equal(raw, "sse2"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 2, 67108864, None, d0_xloc, fr, st)
    elif al_equal(raw, "sse4.2"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 1, 1048576, None, d0_xloc, fr, st)
    elif al_equal(raw, "popcnt"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 1, 8388608, None, d0_xloc, fr, st)
    elif al_equal(raw, "fma"):
        return xa_be_x64_emit_cpuid_bit(1, 0, 1, 4096, True, d0_xloc, fr, st)
    elif al_equal(raw, "avx2"):
        return xa_be_x64_emit_cpuid_bit(7, 0, 3, 32, True, d0_xloc, fr, st)
    elif (al_equal(raw, "bmi1") or al_equal(raw, "tzcnt")):
        return xa_be_x64_emit_cpuid_bit(7, 0, 3, 8, None, d0_xloc, fr, st)
    elif al_equal(raw, "bmi2"):
        return xa_be_x64_emit_cpuid_bit(7, 0, 3, 256, None, d0_xloc, fr, st)
    elif al_equal(raw, "lzcnt"):
        return xa_be_x64_emit_cpuid_bit(2147483649, 0, 1, 32, None, d0_xloc, fr, st)
    else:
        return xa_be_x64_store_const_xloc(d0_xloc, [sym("imm-i"), 0], None, None, st)

# Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`).
def xa_be_x64_emit_tc_load(dst_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    sname = xa_air_v_tc_slot_name(head(rem))
    sinfo = xa_air_tc_slot_info(sname)
    off = nth(0, sinfo)
    has_idx = al_bool((xa_list_len(rem) >= 2))
    op_idx = (nth(1, rem) if al_truthy(has_idx) else None)
    idx_imm = (
        (
            xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx))))
            if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i"))
            else None
        )
        if al_truthy(has_idx)
        else None
    )
    eff_off = ((off + (8 * xa_air_v_op_arg1(op_idx))) if al_truthy(idx_imm) else off)
    if ((not al_truthy(has_idx)) or al_truthy(idx_imm)):
        if al_truthy(xa_air_v_float_type_p(d0_ty)):
            dx = xa_be_x64_op_xmm_id(dst_xloc)
            if (dx >= 0):
                __th_1 = st
                __th_2 = xa_be_x64_emit([70, 11, eff_off], __th_1)
                return xa_be_x64_emit([79, dx, 11], __th_2)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_emit([70, 11, eff_off], __th_1)
                return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        else:
            dg = xa_be_x64_op_gpr_id(dst_xloc)
            if (dg >= 0):
                return xa_be_x64_emit([70, dg, eff_off], st)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_emit([70, 11, eff_off], __th_1)
                return xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    else:
        dg = xa_be_x64_op_gpr_id(dst_xloc)
        areg = xa_be_x64_pick_gpr_temp(([dg] if (dg >= 0) else None))
        t0 = xa_be_x64_pick_gpr_temp(([dg, areg] if (dg >= 0) else [areg]))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        tmp1 = xa_be_x64_fr_tmp1(fr)
        mty = ("f64" if al_truthy(xa_air_v_float_type_p(d0_ty)) else "i64")
        __th_1 = st
        __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
        __th_3 = xa_be_x64_emit([3, 5, tmp1, t0], __th_2)
        __th_4 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_x64_emit([34, areg, 3], __th_4)
        __th_6 = xa_be_x64_emit([70, t0, 0], __th_5)
        __th_7 = xa_be_x64_emit([23, areg, t0], __th_6)
        __th_8 = xa_be_x64_emit([2, t0, 5, tmp1], __th_7)
        __th_9 = xa_be_x64_load_from_mem(dst_xloc, mty, areg, off, fr, __th_8)
        return xa_be_x64_emit([2, areg, 5, tmp0], __th_9)

def xa_be_x64_emit_tc_store_direct(off, op_v, loc_map, vmap, fr, data_map, st):
    v_var_p = al_eq(xa_air_v_op_tag(op_v), sym("var"))
    vxloc = (xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr) if al_truthy(v_var_p) else None)
    vg = (xa_be_x64_op_gpr_id(vxloc) if al_truthy(v_var_p) else -1)
    vx = (xa_be_x64_op_xmm_id(vxloc) if al_truthy(v_var_p) else -1)
    if (vg >= 0):
        return xa_be_x64_emit([71, off, vg], st)
    elif (vx >= 0):
        __th_1 = st
        __th_2 = xa_be_x64_emit([80, 11, vx], __th_1)
        return xa_be_x64_emit([71, off, 11], __th_2)
    else:
        imm32 = xa_be_x64_const_i32_if_ok(op_v, None, data_map)
        if (not (imm32 is None)):
            return xa_be_x64_emit([150, off, imm32], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_v, 11, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_x64_emit([71, off, 11], __th_2)

# Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed).
def xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    sname = xa_air_v_tc_slot_name(head(rem))
    sinfo = xa_air_tc_slot_info(sname)
    off = nth(0, sinfo)
    nrem = xa_list_len(rem)
    if al_num_eq(nrem, 2):
        return xa_be_x64_emit_tc_store_direct(off, nth(1, rem), loc_map, vmap, fr, data_map, st)
    else:
        op_idx = nth(1, rem)
        op_v = nth(2, rem)
        idx_imm = (
            xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx))))
            if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i"))
            else None
        )
        vg = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_v), sym("var"))
            else -1
        )
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else "i64")
        if al_truthy(idx_imm):
            return xa_be_x64_emit_tc_store_direct((off + (8 * xa_air_v_op_arg1(op_idx))), op_v, loc_map, vmap, fr, data_map, st)
        else:
            areg = xa_be_x64_pick_gpr_temp(([vg] if (vg >= 0) else None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp0, areg], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_emit([34, areg, 3], __th_3)
            __th_5 = xa_be_x64_emit([70, 11, 0], __th_4)
            __th_6 = xa_be_x64_emit([23, areg, 11], __th_5)
            __th_7 = xa_be_x64_store_to_mem(mty, areg, off, op_v, None, loc_map, vmap, fr, data_map, __th_6)
            return xa_be_x64_emit([2, areg, 5, tmp0], __th_7)

# Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation.
def xa_be_x64_sub64_mask(mty):
    if (al_equal(mty, "b1") or al_equal(mty, "i8")):
        return 255
    elif al_equal(mty, "i16"):
        return 65535
    else:
        return 4294967295

# Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword
def xa_be_x64_emit_sub64_atomic(kind, mty, dsts, args, loc_map, vmap, fr, data_map, st):
    op_base = nth(0, args)
    op_off = nth(1, args)
    is_cas = al_equal(kind, "cas")
    is_xadd = al_equal(kind, "xadd")
    is_store = al_equal(kind, "store")
    op_old = (nth(2, args) if al_truthy(is_cas) else None)
    op_val = (nth(3, args) if al_truthy(is_cas) else nth(2, args))
    mask = xa_be_x64_sub64_mask(mty)
    d0_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(0, dsts)), loc_map, vmap, fr)
        if pairp(dsts)
        else None
    )
    d1_xloc = (
        xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
        if (al_truthy(is_cas) and (xa_list_len(dsts) >= 2))
        else None
    )
    d0g = (-1 if (d0_xloc is None) else xa_be_x64_op_gpr_id(d0_xloc))
    d1g = (-1 if (d1_xloc is None) else xa_be_x64_op_gpr_id(d1_xloc))
    save_rax = (al_bool((not al_num_eq(d0g, 0))) and al_bool((not al_num_eq(d1g, 0))))
    t0 = xa_be_x64_pick_gpr_temp([0, 1])
    t1 = xa_be_x64_pick_gpr_temp([0, 1, t0])
    t2 = xa_be_x64_pick_gpr_temp([0, 1, t0, t1])
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp2 = xa_be_x64_fr_tmp2(fr)
    tmp3 = xa_be_x64_fr_tmp3(fr)
    lloop_r = xa_be_x64_new_lbl(".Ls64lp_", st)
    lloop = head(lloop_r)
    lfail_r = xa_be_x64_new_lbl(".Ls64fl_", tail(lloop_r))
    lfail = head(lfail_r)
    ldone_r = xa_be_x64_new_lbl(".Ls64dn_", tail(lfail_r))
    ldone = head(ldone_r)
    s0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([18, t2], __th_4))(xa_be_x64_emit([18, t1], __th_3))
                    )(xa_be_x64_emit([18, t0], __th_2))
            )(xa_be_x64_emit([18, 1], __th_1))
    )(tail(ldone_r))
    s0b = (xa_be_x64_emit([18, 0], s0) if al_truthy(save_rax) else s0)
    s1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([3, 5, tmp1, 11], __th_2)
            )(xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(s0b)
    s1b = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([3, 5, tmp3, 11], __th_2)
                )(xa_be_x64_load_op_gpr(op_old, 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(s1)
        if al_truthy(is_cas)
        else s1
    )
    s2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            xa_be_x64_emit([2, t1, 5, tmp1], __th_11)
                                                                                    )(xa_be_x64_emit([3, 5, tmp0, 11], __th_10))
                                                                            )(xa_be_x64_emit([62, 11], __th_9))
                                                                    )(xa_be_x64_emit([57, 11], __th_8))
                                                            )(xa_be_x64_emit([4, 11, mask], __th_7))
                                                    )(xa_be_x64_emit([31, t0, -8], __th_6))
                                            )(xa_be_x64_emit([1, t0, 11], __th_5))
                                    )(xa_be_x64_emit([34, 1, 3], __th_4))
                            )(xa_be_x64_emit([31, 1, 7], __th_3))
                    )(xa_be_x64_emit([1, 1, 11], __th_2))
            )(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1))
    )(s1b)
    s2b = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([141, t1], __th_3))(xa_be_x64_emit([140, "ne", t1], __th_2))
            )(xa_be_x64_emit([28, t1, t1], __th_1))
    )(s2) if al_equal(mty, "b1") else (xa_be_x64_emit([31, t1, 255], s2) if al_equal(mty, "i8") else (xa_be_x64_emit([31, t1, 65535], s2) if al_equal(mty, "i16") else xa_be_x64_emit([56, t1, t1], s2))))
    s3 = (
        (
            lambda st_o:
                ((
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (lambda __th_3: xa_be_x64_emit([141, t2], __th_3))(xa_be_x64_emit([140, "ne", t2], __th_2))
                        )(xa_be_x64_emit([28, t2, t2], __th_1))
                )(st_o) if al_equal(mty, "b1") else (xa_be_x64_emit([31, t2, 255], st_o) if al_equal(mty, "i8") else (xa_be_x64_emit([31, t2, 65535], st_o) if al_equal(mty, "i16") else xa_be_x64_emit([56, t2, t2], st_o))))
        )(xa_be_x64_emit([2, t2, 5, tmp3], s2b))
        if al_truthy(is_cas)
        else s2b
    )
    s4 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([58, 0], __th_4))(xa_be_x64_emit([3, 5, tmp1, 0], __th_3))
                    )(xa_be_x64_emit([0, lloop], __th_2))
            )(xa_be_x64_emit([2, 0, t0, 0], __th_1))
    )(s3)
    s4b = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([141, 0], __th_4))(xa_be_x64_emit([140, "ne", 0], __th_3))
                    )(xa_be_x64_emit([28, 0, 0], __th_2))
            )(xa_be_x64_emit([31, 0, 255], __th_1))
    )(s4) if al_equal(mty, "b1") else (xa_be_x64_emit([31, 0, 255], s4) if al_equal(mty, "i8") else (xa_be_x64_emit([31, 0, 65535], s4) if al_equal(mty, "i16") else xa_be_x64_emit([56, 0, 0], s4))))
    s4c = xa_be_x64_emit([3, 5, tmp2, 0], s4b)
    s5 = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([1, 0, t1], __th_3))(xa_be_x64_emit([5, "ne", lfail], __th_2))
            )(xa_be_x64_emit([22, 0, t2], __th_1))
    )(s4c) if al_truthy(is_cas) else ((lambda __th_1: xa_be_x64_emit([23, 0, t1], __th_1))(s4c) if al_truthy(is_xadd) else (lambda __th_1: xa_be_x64_emit([1, 0, t1], __th_1))(s4c)))
    s5b = (xa_be_x64_emit([31, 0, 1], s5) if al_equal(mty, "b1") else (xa_be_x64_emit([31, 0, 255], s5) if al_equal(mty, "i8") else (xa_be_x64_emit([31, 0, 65535], s5) if al_equal(mty, "i16") else xa_be_x64_emit([56, 0, 0], s5))))
    s6 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    (
                                                                                        lambda __th_11:
                                                                                            (
                                                                                                lambda __th_12:
                                                                                                    (
                                                                                                        lambda __th_13:
                                                                                                            (
                                                                                                                lambda __th_14:
                                                                                                                    (
                                                                                                                        lambda __th_15:
                                                                                                                            (
                                                                                                                                lambda __th_16:
                                                                                                                                    (lambda __th_17: xa_be_x64_emit([0, ldone], __th_17))(xa_be_x64_emit([3, 5, tmp3, 11], __th_16))
                                                                                                                            )(xa_be_x64_emit([4, 11, 0], __th_15))
                                                                                                                    )(xa_be_x64_emit([0, lfail], __th_14))
                                                                                                            )(xa_be_x64_emit([7, ldone], __th_13))
                                                                                                    )(xa_be_x64_emit([3, 5, tmp3, 11], __th_12))
                                                                                            )(xa_be_x64_emit([4, 11, 1], __th_11))
                                                                                    )(xa_be_x64_emit([5, "ne", lloop], __th_10))
                                                                            )(xa_be_x64_emit([74, t0, 0, 11], __th_9))
                                                                    )(xa_be_x64_emit([2, 0, 5, tmp1], __th_8))
                                                            )(xa_be_x64_emit([25, 11, 0], __th_7))
                                                    )(xa_be_x64_emit([19, 0], __th_6))
                                            )(xa_be_x64_emit([26, 11, 0], __th_5))
                                    )(xa_be_x64_emit([2, 0, 5, tmp0], __th_4))
                            )(xa_be_x64_emit([18, 0], __th_3))
                    )(xa_be_x64_emit([2, 11, 5, tmp1], __th_2))
            )(xa_be_x64_emit([57, 0], __th_1))
    )(s5b)
    s9 = (xa_be_x64_emit([19, 0], s6) if al_truthy(save_rax) else s6)
    s10 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([19, 1], __th_4))(xa_be_x64_emit([19, t0], __th_3))
                    )(xa_be_x64_emit([19, t1], __th_2))
            )(xa_be_x64_emit([19, t2], __th_1))
    )(s9)
    s11 = (
        s10
        if (d0_xloc is None)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
                        )(xa_be_x64_wrap_reg_width(11, mty, True, __th_2))
                )(xa_be_x64_emit([2, 11, 5, tmp2], __th_1))
        )(s10)
    )
    if (not (d1_xloc is None)):
        __th_1 = s11
        __th_2 = xa_be_x64_emit([2, 11, 5, tmp3], __th_1)
        return xa_be_x64_store_gpr(d1_xloc, 11, __th_2)
    else:
        return s11

# SIMD type helper: (list ety lanes eb tot-bytes)
def xa_be_x64_vec_info(vty):
    if (pairp(vty) and al_eq(head(vty), sym("vec"))):
        ety = str(nth(1, vty))
        lanes = nth(2, vty)
        eb = xa_air_scalar_type_bytes(ety)
        return [ety, lanes, eb, al_wrap((lanes * eb))]
    else:
        return ["f64", 2, 8, 16]

# Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot.
def xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(d0_ty)
    tb = nth(3, vi)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
    areg = xa_be_x64_pick_gpr_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    s0 = (xa_be_x64_emit([98, 5, tmp0, tx], st) if (dx < 0) else st)
    s1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_5)
                                    )(xa_be_x64_emit([2, areg, 5, tmp1], __th_4))
                            )(xa_be_x64_emit(([114, tx, areg, 0] if (tb <= 4) else ([95, tx, areg, 0] if (tb <= 8) else [97, tx, areg, 0])), __th_3))
                    )(xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_2))
            )(xa_be_x64_emit([3, 5, tmp1, areg], __th_1))
    )(s0)
    if (dx < 0):
        return xa_be_x64_emit([97, tx, 5, tmp0], s1)
    else:
        return s1

# Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand.
def xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(vty)
    tb = nth(3, vi)
    tx = xa_be_x64_pick_xmm_temp(None)
    areg = xa_be_x64_pick_gpr_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    __th_1 = st
    __th_2 = xa_be_x64_emit([98, 5, tmp0, tx], __th_1)
    __th_3 = xa_be_x64_emit([3, 5, tmp1, areg], __th_2)
    __th_4 = xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_3)
    __th_5 = xa_be_x64_load_op_xmm(nth(2, rem), tx, loc_map, vmap, fr, data_map, __th_4)
    __th_6 = xa_be_x64_emit(([115, areg, 0, tx] if (tb <= 4) else ([96, areg, 0, tx] if (tb <= 8) else [98, areg, 0, tx])), __th_5)
    __th_7 = xa_be_x64_emit([2, areg, 5, tmp1], __th_6)
    return xa_be_x64_emit([97, tx, 5, tmp0], __th_7)

# Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply).
def xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(d0_ty)
    ety = nth(0, vi)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    s0 = (xa_be_x64_emit([98, 5, tmp0, tx], st) if (dx < 0) else st)
    s1 = ((
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([101, tx, tx], __th_2)
            )(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_1))
    )(s0) if al_equal(ety, "f64") else ((
        lambda t0:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (
                                                                                lambda __th_9:
                                                                                    (
                                                                                        lambda __th_10:
                                                                                            xa_be_x64_emit([2, t0, 5, tmp1], __th_10)
                                                                                    )(xa_be_x64_emit([85, tx, tx], __th_9))
                                                                            )(xa_be_x64_emit([79, tx, 11], __th_8))
                                                                    )(xa_be_x64_emit([25, 11, t0], __th_7))
                                                            )(xa_be_x64_emit([34, t0, 32], __th_6))
                                                    )(xa_be_x64_emit([1, t0, 11], __th_5))
                                            )(xa_be_x64_emit([56, 11, 11], __th_4))
                                    )(xa_be_x64_emit([80, 11, tx], __th_3))
                            )(xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(s0)
    )(xa_be_x64_pick_gpr_temp(None)) if al_equal(ety, "f32") else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([85, tx, tx], __th_3))(xa_be_x64_emit([79, tx, 11], __th_2))
            )(xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(s0) if al_equal(ety, "i64") else ((
        lambda t0:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (lambda __th_9: xa_be_x64_emit([2, t0, 5, tmp1], __th_9))(xa_be_x64_emit([85, tx, tx], __th_8))
                                                                    )(xa_be_x64_emit([79, tx, 11], __th_7))
                                                            )(xa_be_x64_emit([25, 11, t0], __th_6))
                                                    )(xa_be_x64_emit([34, t0, 32], __th_5))
                                            )(xa_be_x64_emit([1, t0, 11], __th_4))
                                    )(xa_be_x64_emit([56, 11, 11], __th_3))
                            )(xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(s0)
    )(xa_be_x64_pick_gpr_temp(None)) if al_equal(ety, "i32") else (
        lambda t0, mask, mul_k:
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (lambda __th_8: xa_be_x64_emit([2, t0, 5, tmp1], __th_8))(xa_be_x64_emit([85, tx, tx], __th_7))
                                                            )(xa_be_x64_emit([79, tx, 11], __th_6))
                                                    )(xa_be_x64_emit([37, 11, t0], __th_5))
                                            )(xa_be_x64_emit([4, t0, mul_k], __th_4))
                                    )(xa_be_x64_emit([31, 11, mask], __th_3))
                            )(xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp1, t0], __th_1))
            )(s0)
    )(xa_be_x64_pick_gpr_temp(None), (65535 if al_equal(ety, "i16") else 255), (281479271743489 if al_equal(ety, "i16") else 72340172838076673))))))
    s2 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s1)
    if (dx < 0):
        return xa_be_x64_emit([97, tx, 5, tmp0], s2)
    else:
        return s2

# Emit scalar emulation for one SIMD lane (f32 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2.
def xa_be_x64_simd_lane_step(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st):
    d_a = al_wrap((tmp0 + off))
    d_b = al_wrap((tmp1 + off))
    d_c = al_wrap((tmp2 + off))
    if al_equal(ety, "f64"):
        return st
    elif al_equal(ety, "f32"):
        if al_equal(opstr, "v.add"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([118, tx, t2], __th_3)
            return xa_be_x64_emit([115, 5, d_a, tx], __th_4)
        elif al_equal(opstr, "v.mul"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([119, tx, t2], __th_3)
            return xa_be_x64_emit([115, 5, d_a, tx], __th_4)
        elif al_equal(opstr, "v.fma"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([116, tx, tx], __th_3)
            __th_5 = xa_be_x64_emit([116, t2, t2], __th_4)
            __th_6 = xa_be_x64_emit([88, tx, t2], __th_5)
            __th_7 = xa_be_x64_emit([114, t2, 5, d_c], __th_6)
            __th_8 = xa_be_x64_emit([116, t2, t2], __th_7)
            __th_9 = xa_be_x64_emit([86, tx, t2], __th_8)
            __th_10 = xa_be_x64_emit([117, tx, tx], __th_9)
            return xa_be_x64_emit([115, 5, d_a, tx], __th_10)
        else:
            lf_r = xa_be_x64_new_lbl(".Lvf32cf_", st)
            lf = head(lf_r)
            ldn_r = xa_be_x64_new_lbl(".Lvf32cd_", tail(lf_r))
            ldn = head(ldn_r)
            __th_1 = tail(ldn_r)
            __th_2 = xa_be_x64_emit([114, tx, 5, d_a], __th_1)
            __th_3 = xa_be_x64_emit([114, t2, 5, d_b], __th_2)
            __th_4 = xa_be_x64_emit([116, tx, tx], __th_3)
            __th_5 = xa_be_x64_emit([116, t2, t2], __th_4)
            __th_6 = xa_be_x64_emit([91, tx, t2], __th_5)
            __th_7 = xa_be_x64_emit([5, "b", lf], __th_6)
            __th_8 = xa_be_x64_emit([5, "ne", lf], __th_7)
            __th_9 = xa_be_x64_emit([4, 11, -1], __th_8)
            __th_10 = xa_be_x64_emit([7, ldn], __th_9)
            __th_11 = xa_be_x64_emit([0, lf], __th_10)
            __th_12 = xa_be_x64_emit([4, 11, 0], __th_11)
            __th_13 = xa_be_x64_emit([0, ldn], __th_12)
            return xa_be_x64_emit([136, 5, d_a, 11], __th_13)
    else:
        ld_ins = (38 if al_equal(ety, "i8") else (135 if al_equal(ety, "i32") else 2))
        s1 = (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (lambda __th_4: xa_be_x64_emit([25, 0, 11], __th_4))(xa_be_x64_emit([34, 11, 8], __th_3))
                            )(xa_be_x64_emit([38, 11, 5, al_wrap((d_a + 1))], __th_2))
                    )(xa_be_x64_emit([38, 0, 5, d_a], __th_1))
            )(st)
            if al_equal(ety, "i16")
            else xa_be_x64_emit([ld_ins, 0, 5, d_a], st)
        )
        s2 = (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (lambda __th_6: xa_be_x64_emit([19, 0], __th_6))(xa_be_x64_emit([25, 11, 0], __th_5))
                                            )(xa_be_x64_emit([34, 0, 8], __th_4))
                                    )(xa_be_x64_emit([38, 0, 5, al_wrap((d_b + 1))], __th_3))
                            )(xa_be_x64_emit([18, 0], __th_2))
                    )(xa_be_x64_emit([38, 11, 5, d_b], __th_1))
            )(s1)
            if al_equal(ety, "i16")
            else xa_be_x64_emit([ld_ins, 11, 5, d_b], s1)
        )
        s3 = (xa_be_x64_emit([23, 0, 11], s2) if al_equal(opstr, "v.add") else (xa_be_x64_emit([37, 0, 11], s2) if al_equal(opstr, "v.mul") else ((
            lambda s3a:
                (
                    (
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    (
                                        lambda __th_3:
                                            (
                                                lambda __th_4:
                                                    (lambda __th_5: xa_be_x64_emit([23, 0, 11], __th_5))(xa_be_x64_emit([34, 11, 8], __th_4))
                                            )(xa_be_x64_emit([38, 11, 5, al_wrap((d_c + 1))], __th_3))
                                    )(xa_be_x64_emit([23, 0, 11], __th_2))
                            )(xa_be_x64_emit([38, 11, 5, d_c], __th_1))
                    )(s3a)
                    if al_equal(ety, "i16")
                    else (
                        lambda __th_1:
                            (
                                lambda __th_2:
                                    xa_be_x64_emit([23, 0, 11], __th_2)
                            )(xa_be_x64_emit([ld_ins, 11, 5, d_c], __th_1))
                    )(s3a)
                )
        )(xa_be_x64_emit([37, 0, 11], s2)) if al_equal(opstr, "v.fma") else (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_be_x64_emit([76, "e", 0, 11], __th_4))(xa_be_x64_emit([4, 11, -1], __th_3))
                        )(xa_be_x64_emit([4, 0, 0], __th_2))
                )(xa_be_x64_emit([22, 0, 11], __th_1))
        )(s2))))
        if al_equal(ety, "i8"):
            return xa_be_x64_emit([39, 5, d_a, 0], s3)
        elif al_equal(ety, "i16"):
            __th_1 = s3
            __th_2 = xa_be_x64_emit([39, 5, d_a, 0], __th_1)
            __th_3 = xa_be_x64_emit([35, 0, 8], __th_2)
            return xa_be_x64_emit([39, 5, al_wrap((d_a + 1)), 0], __th_3)
        elif al_equal(ety, "i32"):
            return xa_be_x64_emit([136, 5, d_a, 0], s3)
        else:
            return xa_be_x64_emit([3, 5, d_a, 0], s3)

# Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops).
def xa_be_x64_simd_lane_loop(opstr, ety, idx, lanes, eb, tmp0, tmp1, tmp2, tx, t2, st):
    if (idx >= lanes):
        return st
    else:
        off = al_wrap((idx * eb))
        st1 = (
            (
                lambda lf_r:
                    (
                        lambda lf:
                            (
                                lambda ldn_r:
                                    (
                                        lambda ldn:
                                            (
                                                lambda __th_1:
                                                    (
                                                        lambda __th_2:
                                                            (
                                                                lambda __th_3:
                                                                    (
                                                                        lambda __th_4:
                                                                            (
                                                                                lambda __th_5:
                                                                                    (
                                                                                        lambda __th_6:
                                                                                            (
                                                                                                lambda __th_7:
                                                                                                    (
                                                                                                        lambda __th_8:
                                                                                                            (
                                                                                                                lambda __th_9:
                                                                                                                    (
                                                                                                                        lambda __th_10:
                                                                                                                            (
                                                                                                                                lambda __th_11:
                                                                                                                                    xa_be_x64_emit([3, 5, al_wrap((tmp0 + off)), 11], __th_11)
                                                                                                                            )(xa_be_x64_emit([0, ldn], __th_10))
                                                                                                                    )(xa_be_x64_emit([4, 11, 0], __th_9))
                                                                                                            )(xa_be_x64_emit([0, lf], __th_8))
                                                                                                    )(xa_be_x64_emit([7, ldn], __th_7))
                                                                                            )(xa_be_x64_emit([4, 11, -1], __th_6))
                                                                                    )(xa_be_x64_emit([5, "ne", lf], __th_5))
                                                                            )(xa_be_x64_emit([5, "b", lf], __th_4))
                                                                    )(xa_be_x64_emit([91, tx, t2], __th_3))
                                                            )(xa_be_x64_emit([95, t2, 5, al_wrap((tmp1 + off))], __th_2))
                                                    )(xa_be_x64_emit([95, tx, 5, al_wrap((tmp0 + off))], __th_1))
                                            )(tail(ldn_r))
                                    )(head(ldn_r))
                            )(xa_be_x64_new_lbl(".Lvf64cd_", tail(lf_r)))
                    )(head(lf_r))
            )(xa_be_x64_new_lbl(".Lvf64cf_", st))
            if (al_equal(ety, "f64") and al_equal(opstr, "v.cmpeq"))
            else xa_be_x64_simd_lane_step(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st)
        )
        return xa_be_x64_simd_lane_loop(opstr, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tmp1, tmp2, tx, t2, st1)

# Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result.
def xa_be_x64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp2 = xa_be_x64_fr_tmp2(fr)
    bx = (
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr))
        if ((not (op_b is None)) and al_eq(xa_air_v_op_tag(op_b), sym("var")))
        else -1
    )
    cx = (
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr))
        if ((not (op_c is None)) and al_eq(xa_air_v_op_tag(op_c), sym("var")))
        else -1
    )
    tx = xa_be_x64_pick_xmm_temp([bx, cx])
    t2 = xa_be_x64_pick_xmm_temp([tx, bx, cx])
    is_fl = (al_equal(ety, "f64") or al_equal(ety, "f32"))
    s0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([98, 4, 16, t2], __th_3))(xa_be_x64_emit([98, 4, 0, tx], __th_2))
            )(xa_be_x64_emit([12, 4, 32], __th_1))
    )(st)
    s1 = (s0 if al_truthy(is_fl) else xa_be_x64_emit([18, 0], s0))
    s2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_emit([98, 5, tmp1, tx], __th_4)
                            )(xa_be_x64_load_op_xmm(op_b, tx, loc_map, vmap, fr, data_map, __th_3))
                    )(xa_be_x64_emit([98, 5, tmp0, tx], __th_2))
            )(xa_be_x64_load_op_xmm(op_a, tx, loc_map, vmap, fr, data_map, __th_1))
    )(s1)
    s3 = (
        s2
        if (op_c is None)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([98, 5, tmp2, tx], __th_2)
                )(xa_be_x64_load_op_xmm(op_c, tx, loc_map, vmap, fr, data_map, __th_1))
        )(s2)
    )
    s4 = xa_be_x64_simd_lane_loop(opstr, ety, 0, lanes, eb, tmp0, tmp1, tmp2, tx, t2, s3)
    s5 = (s4 if al_truthy(is_fl) else xa_be_x64_emit([19, 0], s4))
    s6 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([12, 4, -32], __th_3))(xa_be_x64_emit([97, tx, 4, 0], __th_2))
            )(xa_be_x64_emit([97, t2, 4, 16], __th_1))
    )(s5)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    if (dx >= 0):
        return xa_be_x64_emit([97, dx, 5, tmp0], s6)
    else:
        return xa_be_x64_mov_xloc(d0_xloc, cons(sym("mem-simd"), tmp0), fr, s6)

# Lower v.add, v.mul, and v.cmpeq using native SSE2 (addpd, mulpd, pcmpeqb) when available, else lane emulation.
def xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    op_a = nth(0, args)
    op_b = nth(1, args)
    vty = xa_air_v_op_type(op_a, valtbl)
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    if (al_equal(opstr, "v.add") and al_equal(ety, "f64") and al_num_eq(lanes, 2)):
        return xa_be_x64_emit_xmm_binop_ex(99, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "f64", None, True)
    elif (al_equal(opstr, "v.mul") and al_equal(ety, "f64") and al_num_eq(lanes, 2)):
        return xa_be_x64_emit_xmm_binop_ex(100, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "f64", None, True)
    elif (al_equal(opstr, "v.cmpeq") and al_equal(ety, "i8") and al_num_eq(lanes, 16)):
        return xa_be_x64_emit_xmm_binop_ex(82, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "i64", None, True)
    else:
        return xa_be_x64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, None, loc_map, vmap, fr, data_map, st)

# Find an allocated XMM operand, or report that it needs materialization.
def xa_be_x64_op_xmm_reg(op, loc_map, vmap, fr):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    else:
        return -1

# Emit the SSE2 fallback with private temporaries for its destructive multiply/add.
def xa_be_x64_emit_soft_fma(simd16_p, ety, d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    f32_p = al_equal(ety, "f32")
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    r_d = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
    bx = xa_be_x64_op_xmm_reg(op_b, loc_map, vmap, fr)
    cx = xa_be_x64_op_xmm_reg(op_c, loc_map, vmap, fr)
    t1 = xa_be_x64_pick_xmm_temp([r_d, cx, bx])
    t2 = xa_be_x64_pick_xmm_temp([r_d, t1, cx])
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp2 = xa_be_x64_fr_tmp2(fr)
    s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, r_d), st) if (dx < 0) else st)
    s1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            xa_be_x64_load_op_xmm_typed(op_c, ety, r_d, loc_map, vmap, fr, data_map, __th_5)
                                    )(xa_be_x64_load_op_xmm_typed(op_b, ety, t2, loc_map, vmap, fr, data_map, __th_4))
                            )(xa_be_x64_load_op_xmm_typed(op_a, ety, t1, loc_map, vmap, fr, data_map, __th_3))
                    )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp2, t2), __th_2))
            )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t1), __th_1))
    )(s0)
    s2 = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (lambda __th_6: xa_be_x64_emit([117, r_d, r_d], __th_6))(xa_be_x64_emit([86, r_d, t1], __th_5))
                                    )(xa_be_x64_emit([88, t1, t2], __th_4))
                            )(xa_be_x64_emit([116, r_d, r_d], __th_3))
                    )(xa_be_x64_emit([116, t2, t2], __th_2))
            )(xa_be_x64_emit([116, t1, t1], __th_1))
    )(s1) if al_truthy(f32_p) else ((
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([86, r_d, t1], __th_2))(xa_be_x64_emit([88, t1, t2], __th_1))
    )(s1) if (not al_truthy(simd16_p)) else (
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([99, r_d, t1], __th_2))(xa_be_x64_emit([100, t1, t2], __th_1))
    )(s1)))
    s3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            xa_be_x64_store_xmm(d0_xloc, r_d, fr, __th_3)
                    )(xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t1, 5, tmp1), __th_2))
            )(xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t2, 5, tmp2), __th_1))
    )(s2)
    if (dx < 0):
        return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, r_d, 5, tmp0), s3)
    else:
        return s3

# Reuse allocated multiplicands and select scalar XMM or packed YMM FMA for the result.
# Borrow a register for a spilled input or when loading the addend would overwrite a multiplicand.
def xa_be_x64_emit_hw_fma(packed_p, ety, dst, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    dx = xa_be_x64_op_xmm_id(dst)
    ax = xa_be_x64_op_xmm_reg(op_a, loc_map, vmap, fr)
    bx = xa_be_x64_op_xmm_reg(op_b, loc_map, vmap, fr)
    cx = xa_be_x64_op_xmm_reg(op_c, loc_map, vmap, fr)
    rd = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp([ax, bx, cx]))
    forbid = [rd, ax, bx, cx]
    save_a = (al_bool((ax < 0)) or (al_bool(al_num_eq(ax, rd)) and al_bool((not al_num_eq(cx, rd)))))
    ra = (xa_be_x64_pick_xmm_temp(forbid) if al_truthy(save_a) else ax)
    same_ab = (al_equal(op_a, op_b) if al_truthy(save_a) else None)
    save_b = (
        al_bool((not al_truthy(same_ab))) and
        (al_bool((bx < 0)) or (al_bool(al_num_eq(bx, rd)) and al_bool((not al_num_eq(cx, rd)))))
    )
    rb = (ra if al_truthy(same_ab) else (xa_be_x64_pick_xmm_temp(cons(ra, forbid)) if al_truthy(save_b) else bx))
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tmp2 = xa_be_x64_fr_tmp2(fr)
    s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, rd), st) if (dx < 0) else st)
    s1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_load_op_xmm_typed(op_a, ety, ra, loc_map, vmap, fr, data_map, __th_2)
                )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, ra), __th_1))
        )(s0)
        if al_truthy(save_a)
        else s0
    )
    s2 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_load_op_xmm_typed(op_b, ety, rb, loc_map, vmap, fr, data_map, __th_2)
                )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp2, rb), __th_1))
        )(s1)
        if al_truthy(save_b)
        else s1
    )
    opc = ((125 if al_equal(ety, "f32") else 110) if al_truthy(packed_p) else (162 if al_equal(ety, "f32") else 161))
    s3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_emit([opc, rd, ra, rb], __th_2)
            )(xa_be_x64_load_op_xmm_typed(op_c, ety, rd, loc_map, vmap, fr, data_map, __th_1))
    )(s2)
    s3a = (xa_be_x64_emit([105], s3) if al_truthy(packed_p) else s3)
    s4 = (xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, rb, 5, tmp2), s3a) if al_truthy(save_b) else s3a)
    s5 = (xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, ra, 5, tmp1), s4) if al_truthy(save_a) else s4)
    s6 = xa_be_x64_store_xmm(dst, rd, fr, s5)
    if (dx < 0):
        return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, rd, 5, tmp0), s6)
    else:
        return s6

# Guard FMA3 with the existing CPU/OS feature flag and keep the SSE2 fallback out of the hot path.
def xa_be_x64_emit_hw_fma_core(simd16_p, ety, dst, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    ls = xa_be_x64_new_lbl(".Lfmasf_", st)
    ld = xa_be_x64_new_lbl(".Lfmadn_", tail(ls))
    s0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            xa_be_x64_emit([0, head(ld)], __th_5)
                                    )(xa_be_x64_emit_hw_fma(simd16_p, ety, dst, op_a, op_b, op_c, loc_map, vmap, fr, data_map, __th_4))
                            )(xa_be_x64_emit([5, "e", head(ls)], __th_3))
                    )(xa_be_x64_emit([28, 11, 11], __th_2))
            )(xa_be_x64_emit([16, 11, "rt_has_avx2_fma"], __th_1))
    )(tail(ld))
    s1 = [[[0, head(ls)]], None, nth(2, s0)]
    s2 = (
        xa_be_x64_emit_v_lane_op("v.fma", dst, [sym("vec"), sym("f32"), 4], op_a, op_b, op_c, loc_map, vmap, fr, data_map, s1)
        if (al_truthy(simd16_p) and al_equal(ety, "f32"))
        else xa_be_x64_emit_soft_fma(simd16_p, ety, dst, op_a, op_b, op_c, loc_map, vmap, fr, data_map, s1)
    )
    return [nth(0, s0), xa_append_fast(cons([7, head(ld)], nth(0, s2)), nth(1, s0)), nth(2, s2)]

# Lower v.fma using runtime-checked FMA3 for (vec f64 2) and (vec f32 4), or lane emulation for other vector types.
def xa_be_x64_emit_v_fma(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    op_a = nth(0, args)
    op_b = nth(1, args)
    op_c = nth(2, args)
    vty = xa_air_v_op_type(op_a, valtbl)
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    if ((al_equal(ety, "f64") and al_num_eq(lanes, 2)) or
        (al_equal(ety, "f32") and al_num_eq(lanes, 4))):
        return xa_be_x64_emit_hw_fma_core(True, ety, d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
    else:
        return xa_be_x64_emit_v_lane_op("v.fma", d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)

# Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits.
def xa_be_x64_pack_movemask_loop(idx, lanes, eb, rd, tmp0, st):
    if (idx >= lanes):
        return st
    else:
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([31, 11, 1], __th_3)
                        )(xa_be_x64_emit([35, 11, al_wrap((al_wrap((idx * eb)) + al_wrap((eb - 1))))], __th_2))
                )(xa_be_x64_emit([2, 11, 5, tmp0], __th_1))
        )(st)
        return xa_be_x64_pack_movemask_loop(al_wrap((idx + 1)), lanes, eb, rd, tmp0, (
            xa_be_x64_emit([25, rd, 11], st1)
            if al_num_eq(idx, 0)
            else (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([25, rd, 11], __th_2))(xa_be_x64_emit([34, 11, idx], __th_1))
            )(st1)
        ))

# Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits.
def xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st):
    vty = xa_air_v_op_type(src_op, valtbl)
    vi = xa_be_x64_vec_info(vty)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    dg = xa_be_x64_op_gpr_id(d0_xloc)
    t0 = (dg if (dg >= 0) else xa_be_x64_pick_gpr_temp(None))
    tx = xa_be_x64_pick_xmm_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    s0 = (xa_be_x64_emit([3, 5, tmp1, t0], st) if (dg < 0) else st)
    s1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (lambda __th_4: xa_be_x64_emit([97, tx, 5, tmp0], __th_4))(xa_be_x64_emit([84, t0, tx], __th_3))
                    )(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_2))
            )(xa_be_x64_emit([98, 5, tmp0, tx], __th_1))
    )(s0)
    s2 = (
        (
            lambda lmask:
                (xa_be_x64_emit([31, t0, lmask], s1) if (lanes < 16) else s1)
        )(al_wrap((al_wrap((1 << (lanes & 63))) - 1)))
        if al_num_eq(eb, 1)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_pack_movemask_loop(0, lanes, eb, t0, tmp0, __th_3)
                        )(xa_be_x64_emit([4, t0, 0], __th_2))
                )(xa_be_x64_emit([3, 5, tmp0, t0], __th_1))
        )(s1)
    )
    s3 = xa_be_x64_store_gpr(d0_xloc, t0, s2)
    if (dg < 0):
        return xa_be_x64_emit([2, t0, 5, tmp1], s3)
    else:
        return s3

# Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators.
def xa_be_x64_simd_red_float_step(rop, ety, d_x, tx, t2, st):
    s0 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([116, t2, t2], __th_2)
                )(xa_be_x64_emit([114, t2, 5, d_x], __th_1))
        )(st)
        if al_equal(ety, "f32")
        else xa_be_x64_emit([95, t2, 5, d_x], st)
    )
    if al_equal(rop, "mul"):
        return xa_be_x64_emit([88, tx, t2], s0)
    elif (al_equal(rop, "min") or al_equal(rop, "max")):
        lsk_r = xa_be_x64_new_lbl(".Lvrfs_", s0)
        lsk = head(lsk_r)
        lcp_r = xa_be_x64_new_lbl(".Lvrfc_", tail(lsk_r))
        lcp = head(lcp_r)
        cc = ("ae" if al_equal(rop, "min") else "be")
        __th_1 = tail(lcp_r)
        __th_2 = xa_be_x64_emit([91, tx, tx], __th_1)
        __th_3 = xa_be_x64_emit([5, "b", lsk], __th_2)
        __th_4 = xa_be_x64_emit([91, t2, t2], __th_3)
        __th_5 = xa_be_x64_emit([5, "b", lcp], __th_4)
        __th_6 = xa_be_x64_emit([91, t2, tx], __th_5)
        __th_7 = xa_be_x64_emit([5, cc, lsk], __th_6)
        __th_8 = xa_be_x64_emit([0, lcp], __th_7)
        __th_9 = xa_be_x64_emit([94, tx, t2], __th_8)
        return xa_be_x64_emit([0, lsk], __th_9)
    else:
        return xa_be_x64_emit([86, tx, t2], s0)

# Unroll horizontal floating-point vector reduction across lanes 1..N-1.
def xa_be_x64_simd_red_float_loop(rop, ety, idx, lanes, eb, tmp0, tx, t2, st):
    if (idx >= lanes):
        return st
    else:
        return xa_be_x64_simd_red_float_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tx, t2, xa_be_x64_simd_red_float_step(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tx, t2, st))

# Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1.
def xa_be_x64_simd_red_int_loop(rop, ety, idx, lanes, eb, tmp0, r_acc, st):
    if (idx >= lanes):
        return st
    else:
        d_x = al_wrap((tmp0 + al_wrap((idx * eb))))
        s1 = (xa_be_x64_emit([38, 11, 5, d_x], st) if al_equal(ety, "i8") else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (lambda __th_6: xa_be_x64_emit([19, r_acc], __th_6))(xa_be_x64_emit([25, 11, r_acc], __th_5))
                                        )(xa_be_x64_emit([34, r_acc, 8], __th_4))
                                )(xa_be_x64_emit([38, r_acc, 5, al_wrap((d_x + 1))], __th_3))
                        )(xa_be_x64_emit([18, r_acc], __th_2))
                )(xa_be_x64_emit([38, 11, 5, d_x], __th_1))
        )(st) if al_equal(ety, "i16") else (xa_be_x64_emit([135, 11, 5, d_x], st) if al_equal(ety, "i32") else xa_be_x64_emit([2, 11, 5, d_x], st))))
        sh = (56 if al_equal(ety, "i8") else (48 if al_equal(ety, "i16") else (32 if al_equal(ety, "i32") else 0)))
        s2 = (
            (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([36, 11, sh], __th_2))(xa_be_x64_emit([34, 11, sh], __th_1))
            )(s1)
            if ((al_equal(rop, "min") or al_equal(rop, "max")) and (sh > 0))
            else s1
        )
        s3 = (xa_be_x64_emit([37, r_acc, 11], s2) if al_equal(rop, "mul") else (xa_be_x64_emit([26, r_acc, 11], s2) if al_equal(rop, "and") else (xa_be_x64_emit([25, r_acc, 11], s2) if al_equal(rop, "or") else (xa_be_x64_emit([27, r_acc, 11], s2) if al_equal(rop, "xor") else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([76, "l", r_acc, 11], __th_2)
                )(xa_be_x64_emit([22, 11, r_acc], __th_1))
        )(s2) if al_equal(rop, "min") else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([76, "g", r_acc, 11], __th_2)
                )(xa_be_x64_emit([22, 11, r_acc], __th_1))
        )(s2) if al_equal(rop, "max") else xa_be_x64_emit([23, r_acc, 11], s2)))))))
        return xa_be_x64_simd_red_int_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, r_acc, s3)

# Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result.
def xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    a0 = head(args)
    has_rop = (pairp(args) and al_eq(xa_air_v_op_tag(a0), sym("imm-sym")))
    rop = (string_downcase(xa_air_v_op_arg1(a0)) if al_truthy(has_rop) else "add")
    rem = (tail(args) if al_truthy(has_rop) else args)
    has_ty = (pairp(rem) and al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")))
    src_op = (nth(1, rem) if al_truthy(has_ty) else head(rem))
    vty = xa_air_v_op_type(src_op, valtbl)
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    is_fl = (al_equal(ety, "f64") or al_equal(ety, "f32"))
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    tx = (
        xa_be_x64_op_xmm_id(d0_xloc)
        if (xa_be_x64_op_xmm_id(d0_xloc) >= 0)
        else xa_be_x64_pick_xmm_temp(None)
    )
    if al_truthy(is_fl):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        t2 = xa_be_x64_pick_xmm_temp([tx])
        s0 = (xa_be_x64_emit([98, 5, tmp1, tx], st) if (dx < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([98, 5, tmp0, tx], __th_4)
                                )(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3))
                        )(xa_be_x64_emit([98, 4, 0, t2], __th_2))
                )(xa_be_x64_emit([12, 4, 16], __th_1))
        )(s0)
        s2 = ((lambda __th_1: xa_be_x64_emit([116, tx, tx], __th_1))(s1) if al_equal(ety, "f32") else s1)
        s3 = xa_be_x64_simd_red_float_loop(rop, ety, 1, lanes, eb, tmp0, tx, t2, s2)
        s4 = (xa_be_x64_emit([117, tx, tx], s3) if al_equal(ety, "f32") else s3)
        s5 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
                        )(xa_be_x64_emit([12, 4, -16], __th_2))
                )(xa_be_x64_emit([97, t2, 4, 0], __th_1))
        )(s4)
        if (dx < 0):
            return xa_be_x64_emit([97, tx, 5, tmp1], s5)
        else:
            return s5
    else:
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        rd = (dg if (dg >= 0) else xa_be_x64_pick_gpr_temp(None))
        s0 = (xa_be_x64_emit([3, 5, tmp1, rd], st) if (dg < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (lambda __th_6: xa_be_x64_emit([12, 4, -16], __th_6))(xa_be_x64_emit([97, tx, 4, 0], __th_5))
                                        )(xa_be_x64_emit([98, 5, tmp0, tx], __th_4))
                                )(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3))
                        )(xa_be_x64_emit([98, 4, 0, tx], __th_2))
                )(xa_be_x64_emit([12, 4, 16], __th_1))
        )(s0)
        s2 = (xa_be_x64_emit([38, rd, 5, tmp0], s1) if al_equal(ety, "i8") else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_be_x64_emit([25, rd, 11], __th_4))(xa_be_x64_emit([34, 11, 8], __th_3))
                        )(xa_be_x64_emit([38, 11, 5, al_wrap((tmp0 + 1))], __th_2))
                )(xa_be_x64_emit([38, rd, 5, tmp0], __th_1))
        )(s1) if al_equal(ety, "i16") else (xa_be_x64_emit([135, rd, 5, tmp0], s1) if al_equal(ety, "i32") else xa_be_x64_emit([2, rd, 5, tmp0], s1))))
        sh = (56 if al_equal(ety, "i8") else (48 if al_equal(ety, "i16") else (32 if al_equal(ety, "i32") else 0)))
        s2b = (
            (
                lambda __th_1:
                    (lambda __th_2: xa_be_x64_emit([36, rd, sh], __th_2))(xa_be_x64_emit([34, rd, sh], __th_1))
            )(s2)
            if ((al_equal(rop, "min") or al_equal(rop, "max")) and (sh > 0))
            else s2
        )
        s3 = xa_be_x64_simd_red_int_loop(rop, ety, 1, lanes, eb, tmp0, rd, s2b)
        s4 = xa_be_x64_wrap_reg_width(rd, ety, True, s3)
        s5 = xa_be_x64_store_gpr(d0_xloc, rd, s4)
        if (dg < 0):
            return xa_be_x64_emit([2, rd, 5, tmp1], s5)
        else:
            return s5

# Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge).
def xa_be_x64_cmp_op_p(opstr):
    n = al_len(opstr)
    if ((n < 4) or (n > 5) or (not al_num_eq(al_at(opstr, 0), 108))):
        return None
    else:
        __xar_case_k = al_at(opstr, 2)
        if al_equal(__xar_case_k, 101):
            return al_equal(opstr, "l.eq")
        elif al_equal(__xar_case_k, 110):
            return al_equal(opstr, "l.ne")
        elif al_equal(__xar_case_k, 108):
            return (al_equal(opstr, "l.lt") or al_equal(opstr, "l.le"))
        elif al_equal(__xar_case_k, 103):
            return (al_equal(opstr, "l.gt") or al_equal(opstr, "l.ge"))
        elif al_equal(__xar_case_k, 117):
            return (
                al_equal(opstr, "l.ult") or
                (al_equal(opstr, "l.ule") or (al_equal(opstr, "l.ugt") or al_equal(opstr, "l.uge")))
            )
        else:
            return None

# Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae).
def xa_be_x64_cmp_op_cc(opstr):
    if al_equal(opstr, "l.eq"):
        return "e"
    elif al_equal(opstr, "l.ne"):
        return "ne"
    elif al_equal(opstr, "l.lt"):
        return "l"
    elif al_equal(opstr, "l.le"):
        return "le"
    elif al_equal(opstr, "l.gt"):
        return "g"
    elif al_equal(opstr, "l.ge"):
        return "ge"
    elif al_equal(opstr, "l.ult"):
        return "b"
    elif al_equal(opstr, "l.ule"):
        return "be"
    elif al_equal(opstr, "l.ugt"):
        return "a"
    else:
        return "ae"

# Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1.
def xa_be_x64_sel_op_gpr(op, loc_map, vmap, fr):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    else:
        return -1

# Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg).
def xa_be_x64_sel_arm_ok_p(op, loc_map, vmap, fr):
    return (
        al_bool((not al_eq(xa_air_v_op_tag(op), sym("var")))) or
        al_bool((xa_be_x64_sel_op_gpr(op, loc_map, vmap, fr) >= 0))
    )

# Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags).
def xa_be_x64_const_flags_safe_p(op):
    tag = xa_air_v_op_tag(op)
    return (
        al_eq(tag, sym("imm-nil")) or
        (
            al_eq(tag, sym("imm-t")) or
            (
                al_eq(tag, sym("imm-i")) or
                (
                    al_eq(tag, sym("imm-sym")) or
                    (al_eq(tag, sym("imm-str")) and al_bool(al_num_eq(al_len(xa_air_v_op_arg1(op)), 0)))
                )
            )
        )
    )

# Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup.
def xa_be_x64_emit_sel_load_gpr(op, reg, gpr_id, data_map, st):
    if (gpr_id >= 0):
        if al_num_eq(reg, gpr_id):
            return st
        else:
            return xa_be_x64_emit([1, reg, gpr_id], st)
    else:
        return xa_be_x64_load_const_reg(op, reg, None, data_map, st)

# Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info.
def xa_be_x64_emit_sel_cmov(dg, op_t, tg, op_f, fg, data_map, st):
    if (al_num_eq(dg, tg) and al_num_eq(dg, fg)):
        return st
    elif al_num_eq(dg, tg):
        st1 = (st if (fg >= 0) else xa_be_x64_load_const_reg(op_f, 11, None, data_map, st))
        return xa_be_x64_emit([76, "e", dg, (fg if (fg >= 0) else 11)], st1)
    elif al_num_eq(dg, fg):
        st1 = (st if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st))
        return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], st1)
    else:
        st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st)
        st2 = (st1 if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1))
        return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], st2)

# Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering.
def xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st):
    lf_r = xa_be_x64_new_lbl(".Lself_", st)
    lf = head(lf_r)
    ldn_r = xa_be_x64_new_lbl(".Lseldn_", tail(lf_r))
    ldn = head(ldn_r)
    __th_1 = tail(ldn_r)
    __th_2 = xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1)
    __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
    __th_4 = xa_be_x64_emit([5, "e", lf], __th_3)
    __th_5 = xa_be_x64_move_op_to_xloc(d0_xloc, op_t, loc_map, vmap, fr, None, data_map, __th_4)
    __th_6 = xa_be_x64_emit([7, ldn], __th_5)
    __th_7 = xa_be_x64_emit([0, lf], __th_6)
    __th_8 = xa_be_x64_move_op_to_xloc(d0_xloc, op_f, loc_map, vmap, fr, None, data_map, __th_7)
    return xa_be_x64_emit([0, ldn], __th_8)

# Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch.
def xa_be_x64_emit_select(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st):
    dg = xa_be_x64_op_gpr_id(d0_xloc)
    if (not ((dg >= 0) and
        al_truthy(xa_be_x64_sel_arm_ok_p(op_t, loc_map, vmap, fr)) and
        al_truthy(xa_be_x64_sel_arm_ok_p(op_f, loc_map, vmap, fr)))):
        return xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)
    else:
        tg = xa_be_x64_sel_op_gpr(op_t, loc_map, vmap, fr)
        fg = xa_be_x64_sel_op_gpr(op_f, loc_map, vmap, fr)
        cg = xa_be_x64_sel_op_gpr(op_c, loc_map, vmap, fr)
        safe_t = (True if (tg >= 0) else xa_be_x64_const_flags_safe_p(op_t))
        safe_f = (True if (fg >= 0) else xa_be_x64_const_flags_safe_p(op_f))
        if (al_truthy(safe_t) and al_truthy(safe_f)):
            st1 = (
                xa_be_x64_emit([28, cg, cg], st)
                if (cg >= 0)
                else (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_emit([28, 11, 11], __th_2)
                        )(xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1))
                )(st)
            )
            return xa_be_x64_emit_sel_cmov(dg, op_t, tg, op_f, fg, data_map, st1)
        elif ((cg >= 0) and (not al_num_eq(cg, dg))):
            if (al_num_eq(dg, tg) and al_num_eq(dg, fg)):
                return st
            elif al_num_eq(dg, tg):
                st1 = (st if (fg >= 0) else xa_be_x64_load_const_reg(op_f, 11, None, data_map, st))
                __th_1 = st1
                __th_2 = xa_be_x64_emit([28, cg, cg], __th_1)
                return xa_be_x64_emit([76, "e", dg, (fg if (fg >= 0) else 11)], __th_2)
            elif al_num_eq(dg, fg):
                st1 = (st if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st))
                __th_1 = st1
                __th_2 = xa_be_x64_emit([28, cg, cg], __th_1)
                return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], __th_2)
            else:
                st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st)
                st2 = (st1 if (tg >= 0) else xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1))
                __th_1 = st2
                __th_2 = xa_be_x64_emit([28, cg, cg], __th_1)
                return xa_be_x64_emit([76, "ne", dg, (tg if (tg >= 0) else 11)], __th_2)
        else:
            return xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)

# Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy.
def xa_be_x64_emit_memcpy_imm_qwords(off, rem, st):
    if (rem < 8):
        return cons(off, st)
    else:
        return xa_be_x64_emit_memcpy_imm_qwords(al_wrap((off + 8)), al_wrap((rem - 8)), (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([3, 7, off, 11], __th_2)
                )(xa_be_x64_emit([2, 11, 6, off], __th_1))
        )(st))

# Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy.
def xa_be_x64_emit_memcpy_imm_bytes(off, rem, st):
    if (rem <= 0):
        return st
    else:
        return xa_be_x64_emit_memcpy_imm_bytes(al_wrap((off + 1)), al_wrap((rem - 1)), (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([39, 7, off, 11], __th_2)
                )(xa_be_x64_emit([38, 11, 6, off], __th_1))
        )(st))

# Emit a fully unrolled 8B/4B/1B copy sequence for constant l.memcpy lengths <= 64 bytes.
def xa_be_x64_emit_memcpy_imm(off, rem, st):
    qr = xa_be_x64_emit_memcpy_imm_qwords(off, rem, st)
    off1 = head(qr)
    st1 = tail(qr)
    rem1 = (rem & 7)
    has4 = al_bool((rem1 >= 4))
    st2 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([136, 7, off1, 11], __th_2)
                )(xa_be_x64_emit([135, 11, 6, off1], __th_1))
        )(st1)
        if al_truthy(has4)
        else st1
    )
    off2 = (al_wrap((off1 + 4)) if al_truthy(has4) else off1)
    rem2 = (al_wrap((rem1 - 4)) if al_truthy(has4) else rem1)
    return xa_be_x64_emit_memcpy_imm_bytes(off2, rem2, st2)

# XMM register id of a vector var operand, or -1 (a spilled vreg or a constant).
def xa_be_x64_v_op_xid(op, loc_map, vmap, fr):
    if (pairp(op) and al_eq(xa_air_v_op_tag(op), sym("var"))):
        return xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    else:
        return -1

# Byte width of an AIR vector type, or 0 for a non-vector type.
def xa_be_x64_v_bytes(vty):
    if (pairp(vty) and al_eq(head(vty), sym("vec"))):
        return nth(3, xa_be_x64_vec_info(vty))
    else:
        return 0

# Resolve a register-resident SIMD address `base + off` (base in a GPR) to `(list base-reg disp st)`: an i32
# immediate offset folds into the displacement, a GPR offset is summed into scratch r11 with one lea. Returns nil
# when the base or offset is not register-resident, leaving the memory-staged lowering to handle it.
def xa_be_x64_v_addr(op_base, op_off, loc_map, vmap, fr, st):
    bg = xa_be_x64_sel_op_gpr(op_base, loc_map, vmap, fr)
    if (bg < 0):
        return None
    elif (al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) and
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off)))):
        return [bg, xa_air_v_op_arg1(op_off), st]
    else:
        og = xa_be_x64_sel_op_gpr(op_off, loc_map, vmap, fr)
        if ((og < 0) or al_num_eq(og, 4)):
            return None
        else:
            return [11, 0, xa_be_x64_emit([148, 11, bg, og, 0, 0], st)]

# Opcode of a register-resident vector binop: 3-operand VEX for 32-byte vectors (AVX/AVX2) and 2-address SSE2/SSE
# for 16-byte vectors; nil for a lane type without a native form (the lane-emulation lowering handles it).
def xa_be_x64_v_binop_opc(opstr, ety, tb):
    if al_num_eq(tb, 32):
        if al_equal(opstr, "v.add"):
            if al_equal(ety, "f64"):
                return 108
            elif al_equal(ety, "f32"):
                return 123
            elif al_equal(ety, "i32"):
                return 129
            elif al_equal(ety, "i64"):
                return 172
            else:
                return None
        elif al_equal(opstr, "v.mul"):
            if al_equal(ety, "f64"):
                return 109
            elif al_equal(ety, "f32"):
                return 124
            elif al_equal(ety, "i32"):
                return 130
            else:
                return None
        elif al_equal(opstr, "v.cmpeq"):
            if al_equal(ety, "i8"):
                return 131
            else:
                return None
        elif al_equal(opstr, "v.or"):
            return 174
        else:
            return None
    elif al_num_eq(tb, 16):
        if al_equal(opstr, "v.add"):
            if al_equal(ety, "f64"):
                return 99
            elif al_equal(ety, "f32"):
                return 169
            elif al_equal(ety, "i32"):
                return 154
            else:
                return None
        elif al_equal(opstr, "v.mul"):
            if al_equal(ety, "f64"):
                return 100
            elif al_equal(ety, "f32"):
                return 170
            else:
                return None
        elif al_equal(opstr, "v.cmpeq"):
            if al_equal(ety, "i8"):
                return 82
            else:
                return None
        elif al_equal(opstr, "v.or"):
            return 83
        else:
            return None
    else:
        return None

# Register-resident vector binop: 32-byte forms are 3-operand VEX; 16-byte forms are 2-address SSE, computing
# `a op b` in place when dst = a, after a register copy when dst is distinct, and commuted for integer lanes or the
# bitwise `v.or` when dst = b (float arithmetic keeps the `a op b` operand order, so NaN-payload selection matches
# the scalar path).
def xa_be_x64_v_fast_binop(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st):
    op_a = nth(0, args)
    op_b = nth(1, args)
    vty = xa_air_v_op_type(op_a, valtbl)
    vi = xa_be_x64_vec_info(vty)
    ety = nth(0, vi)
    tb = xa_be_x64_v_bytes(vty)
    opc = xa_be_x64_v_binop_opc(opstr, ety, tb)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    ax = xa_be_x64_v_op_xid(op_a, loc_map, vmap, fr)
    bx = xa_be_x64_v_op_xid(op_b, loc_map, vmap, fr)
    if ((opc is None) or (dx < 0) or (ax < 0) or (bx < 0)):
        return None
    elif al_num_eq(tb, 32):
        return xa_be_x64_emit([opc, dx, ax, bx], st)
    elif al_num_eq(dx, ax):
        return xa_be_x64_emit([opc, dx, bx], st)
    elif (not al_num_eq(dx, bx)):
        __th_1 = st
        __th_2 = xa_be_x64_emit([152, dx, ax], __th_1)
        return xa_be_x64_emit([opc, dx, bx], __th_2)
    elif (al_truthy(xa_be_x64_v_float_p(ety)) and (not al_equal(opstr, "v.or"))):
        return None
    else:
        return xa_be_x64_emit([opc, dx, ax], st)

# Whether a vector lane element type is floating point.
def xa_be_x64_v_float_p(ety):
    return (al_equal(ety, "f64") or al_equal(ety, "f32"))

# Register-resident 32-byte `v.fma` (dst = a*b + c) as `vfmadd231` accumulating into the addend's register: the RA
# ties dst to c, otherwise c is first copied into a distinct dst. The 231 form keeps the operand order of the
# legacy kernels (and of their NaN-payload selection). When the RA gives dst a dying multiplicand's register
# instead (c stays live), `vfmadd213` computes the same single-rounding a*b + c in place.
def xa_be_x64_v_fast_fma(args, d0_xloc, d0_ty, loc_map, vmap, fr, st):
    vi = xa_be_x64_vec_info(d0_ty)
    ety = nth(0, vi)
    tb = nth(3, vi)
    opc = (
        (110 if al_equal(ety, "f64") else (125 if al_equal(ety, "f32") else None))
        if al_num_eq(tb, 32)
        else None
    )
    opc213 = (175 if al_equal(ety, "f64") else 176)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    ax = xa_be_x64_v_op_xid(nth(0, args), loc_map, vmap, fr)
    bx = xa_be_x64_v_op_xid(nth(1, args), loc_map, vmap, fr)
    cx = xa_be_x64_v_op_xid(nth(2, args), loc_map, vmap, fr)
    if ((opc is None) or (dx < 0) or (ax < 0) or (bx < 0) or (cx < 0)):
        return None
    elif al_num_eq(dx, cx):
        return xa_be_x64_emit([opc, dx, ax, bx], st)
    elif al_num_eq(dx, ax):
        return xa_be_x64_emit([opc213, dx, bx, cx], st)
    elif al_num_eq(dx, bx):
        return xa_be_x64_emit([opc213, dx, ax, cx], st)
    else:
        __th_1 = st
        __th_2 = xa_be_x64_emit([164, dx, cx], __th_1)
        return xa_be_x64_emit([opc, dx, ax, bx], __th_2)

# Register-resident `v.broadcast`: a zero splat is the xor idiom; 32-byte f64/f32/i8 splats are AVX2
# vbroadcastsd/vbroadcastss/vpbroadcastb from a register; a 16-byte i8 splat multiplies the low byte by 0x01010101
# in r11 and pshufd-replicates the dword; a 16-byte f64 splat is unpcklpd. Other forms return nil.
def xa_be_x64_v_fast_broadcast(src_op, d0_xloc, d0_ty, loc_map, vmap, fr, st):
    vi = xa_be_x64_vec_info(d0_ty)
    ety = nth(0, vi)
    tb = nth(3, vi)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    tag = xa_air_v_op_tag(src_op)
    zero_p = (
        (al_eq(tag, sym("imm-i")) and al_equal(xa_air_v_op_arg1(src_op), 0)) or
        (al_eq(tag, sym("imm-f")) and al_equal(xa_air_v_op_arg1(src_op), "0.0"))
    )
    if (dx < 0):
        return None
    elif al_truthy(zero_p):
        if al_num_eq(tb, 32):
            return xa_be_x64_emit([113, dx, dx, dx], st)
        elif al_num_eq(tb, 16):
            return xa_be_x64_emit([168, dx, dx], st)
        else:
            return None
    elif (al_num_eq(tb, 32) and (al_equal(ety, "f64") or al_equal(ety, "f32"))):
        sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr)
        if (sx < 0):
            return None
        else:
            return xa_be_x64_emit([(165 if al_equal(ety, "f64") else 166), dx, sx], st)
    elif (al_num_eq(tb, 32) and al_equal(ety, "i8")):
        sg = xa_be_x64_sel_op_gpr(src_op, loc_map, vmap, fr)
        if (sg < 0):
            return None
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([79, dx, sg], __th_1)
            return xa_be_x64_emit([133, dx, dx], __th_2)
    elif (al_num_eq(tb, 16) and al_equal(ety, "i8")):
        sg = xa_be_x64_sel_op_gpr(src_op, loc_map, vmap, fr)
        if (sg < 0):
            return None
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([1, 11, sg], __th_1)
            __th_3 = xa_be_x64_emit([31, 11, 255], __th_2)
            __th_4 = xa_be_x64_emit([77, 11, 11, 16843009], __th_3)
            __th_5 = xa_be_x64_emit([79, dx, 11], __th_4)
            return xa_be_x64_emit([155, dx, dx, 0], __th_5)
    elif (al_num_eq(tb, 16) and al_equal(ety, "f64")):
        sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr)
        if (sx < 0):
            return None
        elif al_num_eq(sx, dx):
            return xa_be_x64_emit([101, dx, dx], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([152, dx, sx], __th_1)
            return xa_be_x64_emit([101, dx, dx], __th_2)
    elif (al_num_eq(tb, 16) and al_equal(ety, "f32")):
        sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr)
        if (sx < 0):
            return None
        else:
            return xa_be_x64_emit([155, dx, sx, 0], st)
    else:
        return None

# Register-resident SIMD lowering (the hot path of the runtime vector kernels): vector operands in XMM/YMM
# registers and addresses as a base GPR plus an i32 immediate or a GPR offset, so each v.* op is one or two
# instructions with no stack staging. Returns nil when an operand is spilled or a form has no native encoding;
# the caller then uses the memory-staged 128-bit lowering, and fails closed for 256-bit vectors.
def xa_be_x64_emit_v_fast(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    if al_equal(opstr, "v.load"):
        vi = xa_be_x64_vec_info(d0_ty)
        fl = xa_be_x64_v_float_p(nth(0, vi))
        tb = nth(3, vi)
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        opc = ((106 if al_truthy(fl) else 127) if al_num_eq(tb, 32) else ((97 if al_truthy(fl) else 81) if al_num_eq(tb, 16) else None))
        ad = (
            None
            if ((opc is None) or (dx < 0))
            else xa_be_x64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, st)
        )
        if (ad is None):
            return None
        else:
            return xa_be_x64_emit([opc, dx, nth(0, ad), nth(1, ad)], nth(2, ad))
    elif al_equal(opstr, "v.store"):
        vty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else xa_air_v_op_type(nth(2, rem), valtbl))
        vi = xa_be_x64_vec_info(vty)
        fl = xa_be_x64_v_float_p(nth(0, vi))
        tb = xa_be_x64_v_bytes(vty)
        sx = xa_be_x64_v_op_xid(nth(2, rem), loc_map, vmap, fr)
        opc = ((107 if al_truthy(fl) else 128) if al_num_eq(tb, 32) else ((98 if al_truthy(fl) else 151) if al_num_eq(tb, 16) else None))
        ad = (
            None
            if ((opc is None) or (sx < 0))
            else xa_be_x64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, st)
        )
        if (ad is None):
            return None
        else:
            return xa_be_x64_emit([opc, nth(0, ad), nth(1, ad), sx], nth(2, ad))
    elif (al_equal(opstr, "v.add") or
        al_equal(opstr, "v.mul") or
        al_equal(opstr, "v.cmpeq") or
        al_equal(opstr, "v.or")):
        return xa_be_x64_v_fast_binop(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
    elif al_equal(opstr, "v.fma"):
        return xa_be_x64_v_fast_fma(args, d0_xloc, d0_ty, loc_map, vmap, fr, st)
    elif al_equal(opstr, "v.broadcast"):
        return xa_be_x64_v_fast_broadcast(head(rem), d0_xloc, d0_ty, loc_map, vmap, fr, st)
    elif al_equal(opstr, "v.movemask"):
        src_op = head(rem)
        sty = xa_air_v_op_type(src_op, valtbl)
        ety = nth(0, xa_be_x64_vec_info(sty))
        tb = xa_be_x64_v_bytes(sty)
        sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr)
        opc = (None if (not al_equal(ety, "i8")) else (132 if al_num_eq(tb, 32) else (84 if al_num_eq(tb, 16) else None)))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        if ((opc is None) or (sx < 0)):
            return None
        elif (dg >= 0):
            return xa_be_x64_emit([opc, dg, sx], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([opc, 11, sx], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, 11, __th_2)
    elif al_equal(opstr, "v.widen"):
        tb = xa_be_x64_v_bytes(d0_ty)
        ety = nth(0, xa_be_x64_vec_info(d0_ty))
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        sx = xa_be_x64_v_op_xid(head(rem), loc_map, vmap, fr)
        if (al_num_eq(tb, 32) and (dx >= 0) and (sx >= 0)):
            return xa_be_x64_emit([(167 if al_equal(ety, "f64") else 173), dx, sx], st)
        else:
            return None
    elif al_equal(opstr, "v.zeroupper"):
        return xa_be_x64_emit([105], st)
    elif al_equal(opstr, "v.extract"):
        return xa_be_x64_v_fast_extract(head(rem), xa_air_v_op_arg1(nth(1, rem)), d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
    else:
        return None

# Register-resident `v.extract`: the high 16-byte half of a 32-byte vector is vextractf128 (the low half is the
# register itself, copied with a VEX move); f64 lane k is half k/2 then unpckhpd for odd k; f32 lane k is half k/4
# then pshufd. Copies of 16-byte sources stay legacy-SSE (valid on SSE2-only hosts). Other forms return nil.
def xa_be_x64_v_fast_extract(src_op, k, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st):
    sty = xa_air_v_op_type(src_op, valtbl)
    sb = xa_be_x64_v_bytes(sty)
    ety = nth(0, xa_be_x64_vec_info(sty))
    sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    copy_op = (164 if al_num_eq(sb, 32) else 152)
    if ((sx < 0) or (dx < 0) or (not numberp(k))):
        return None
    elif (pairp(d0_ty) and al_eq(head(d0_ty), sym("vec"))):
        if (not (al_num_eq(xa_be_x64_v_bytes(d0_ty), 16) and al_num_eq(sb, 32))):
            return None
        elif al_num_eq(k, 0):
            if al_num_eq(dx, sx):
                return st
            else:
                return xa_be_x64_emit([164, dx, sx], st)
        elif al_num_eq(k, 1):
            return xa_be_x64_emit([112, dx, sx, 1], st)
        else:
            return None
    elif al_equal(ety, "f64"):
        hi_p = (al_bool(al_num_eq(sb, 32)) and al_bool((k >= 2)))
        s1 = (xa_be_x64_emit([112, dx, sx, 1], st) if al_truthy(hi_p) else (st if al_num_eq(dx, sx) else xa_be_x64_emit([copy_op, dx, sx], st)))
        if al_num_eq((k & 1), 1):
            return xa_be_x64_emit([102, dx, dx], s1)
        else:
            return s1
    elif al_equal(ety, "f32"):
        hi_p = (al_bool(al_num_eq(sb, 32)) and al_bool((k >= 4)))
        s1 = (xa_be_x64_emit([112, dx, sx, 1], st) if al_truthy(hi_p) else st)
        src = (dx if al_truthy(hi_p) else sx)
        kk = (k & 3)
        if (not al_num_eq(kk, 0)):
            return xa_be_x64_emit([155, dx, src, kk], s1)
        elif al_num_eq(dx, src):
            return s1
        else:
            return xa_be_x64_emit([copy_op, dx, src], s1)
    else:
        return None

# Whether a SIMD instruction touches a 32-byte vector (its result, stored value or movemask source), whose only
# lowering is the register-resident fast path: the 16-byte memory-staged paths would silently truncate it.
def xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl):
    return al_or(xa_be_x64_wide_ty_p(d0_ty), lambda: xa_be_x64_wide_ops_p(args, valtbl))

# Memory-staged `v.extract` from a source of at most 16 bytes in any location (spilled vector, integer lane, 16-byte
# sub-vector): the source is staged into tmp0 through a saved XMM temp; a float lane or a 4/8/16-byte sub-vector is
# loaded from tmp0 into the destination through that temp, an integer lane loads 8 bytes into r11 and is
# sign-extended from its width (the AArch64 lowering's convention). 256-bit sources never get here (fail closed).
def xa_be_x64_emit_v_extract_mem(src_op, k, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, data_map, st):
    sty = xa_air_v_op_type(src_op, valtbl)
    svi = xa_be_x64_vec_info(sty)
    ety = nth(0, svi)
    eb = nth(2, svi)
    vec_p = (pairp(d0_ty) and al_eq(head(d0_ty), sym("vec")))
    db = (xa_be_x64_v_bytes(d0_ty) if al_truthy(vec_p) else eb)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    off = al_wrap((tmp0 + al_wrap((k * db))))
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    tx = xa_be_x64_pick_xmm_temp(([dx] if (dx >= 0) else None))
    s0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_emit([98, 5, tmp0, tx], __th_4)
                            )(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3))
                    )(xa_be_x64_emit([98, 4, 0, tx], __th_2))
            )(xa_be_x64_emit([12, 4, 16], __th_1))
    )(st)
    s1 = (
        (
            lambda ld:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
                        )(xa_be_x64_emit([ld, tx, 5, off], __th_1))
                )(s0)
        )((97 if al_num_eq(db, 16) else (95 if al_num_eq(db, 8) else (114 if al_num_eq(db, 4) else raise_err(("x64 SIMD: v.extract of a " + (str(db) + "-byte part is unsupported")))))))
        if (al_truthy(vec_p) or al_truthy(xa_be_x64_v_float_p(ety)))
        else (
            lambda sh:
                (
                    lambda s2:
                        (
                            lambda s3:
                                xa_be_x64_store_gpr(d0_xloc, 11, s3)
                        )((
                                (
                                    lambda __th_1:
                                        (lambda __th_2: xa_be_x64_emit([36, 11, sh], __th_2))(xa_be_x64_emit([34, 11, sh], __th_1))
                                )(s2)
                                if (sh > 0)
                                else s2
                            ))
                )(xa_be_x64_emit([2, 11, 5, off], s0))
        )(al_wrap((64 - al_wrap((8 * eb)))))
    )
    __th_1 = s1
    __th_2 = xa_be_x64_emit([97, tx, 4, 0], __th_1)
    return xa_be_x64_emit([12, 4, -16], __th_2)

# Memory-staged `v.widen` into a destination of at most 16 bytes (f32 lanes to f64, i32 lanes to i64, sign-extended)
# for operands in any location: the source is staged into tmp0 through a saved XMM temp, each low lane is
# converted into tmp1 (cvtss2sd, or an r11 shl/sar sign extension), and tmp1 is stored to the destination.
def xa_be_x64_emit_v_widen_mem(src_op, d0_xloc, d0_ty, loc_map, vmap, fr, data_map, st):
    vi = xa_be_x64_vec_info(d0_ty)
    lanes = nth(1, vi)
    fl_p = al_equal(nth(0, vi), "f64")
    tmp0 = xa_be_x64_fr_tmp0(fr)
    tmp1 = xa_be_x64_fr_tmp1(fr)
    dx = xa_be_x64_op_xmm_id(d0_xloc)
    tx = xa_be_x64_pick_xmm_temp(([dx] if (dx >= 0) else None))
    __th_1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_emit([98, 5, tmp0, tx], __th_4)
                            )(xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3))
                    )(xa_be_x64_emit([98, 4, 0, tx], __th_2))
            )(xa_be_x64_emit([12, 4, 16], __th_1))
    )(st)
    __th_2 = xa_be_x64_emit_v_widen_lanes(0, lanes, fl_p, tmp0, tmp1, tx, __th_1)
    __th_3 = xa_be_x64_emit([97, tx, 5, tmp1], __th_2)
    __th_4 = xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
    __th_5 = xa_be_x64_emit([97, tx, 4, 0], __th_4)
    return xa_be_x64_emit([12, 4, -16], __th_5)

# Converts staged lanes k..lanes-1 of `xa-be-x64-emit-v-widen-mem` (4-byte sources in tmp0, 8-byte results in tmp1).
def xa_be_x64_emit_v_widen_lanes(k, lanes, fl_p, tmp0, tmp1, tx, st):
    if (k >= lanes):
        return st
    else:
        return xa_be_x64_emit_v_widen_lanes(al_wrap((k + 1)), lanes, fl_p, tmp0, tmp1, tx, (
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    xa_be_x64_emit([96, 5, al_wrap((tmp1 + al_wrap((8 * k)))), tx], __th_3)
                            )(xa_be_x64_emit([116, tx, tx], __th_2))
                    )(xa_be_x64_emit([114, tx, 5, al_wrap((tmp0 + al_wrap((4 * k))))], __th_1))
            )(st)
            if al_truthy(fl_p)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_emit([3, 5, al_wrap((tmp1 + al_wrap((8 * k)))), 11], __th_4)
                                    )(xa_be_x64_emit([36, 11, 32], __th_3))
                            )(xa_be_x64_emit([34, 11, 32], __th_2))
                    )(xa_be_x64_emit([2, 11, 5, al_wrap((tmp0 + al_wrap((4 * k))))], __th_1))
            )(st)
        ))

# Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
def xa_be_x64_wide_ty_p(ty):
    return al_bool((xa_be_x64_v_bytes(ty) > 16))

# Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
def xa_be_x64_wide_ops_p(ops, valtbl):
    if (not pairp(ops)):
        return None
    elif al_truthy((
        lambda op:
            (
                al_or(
                    (
                        xa_be_x64_wide_ty_p(xa_air_v_op_arg1(op))
                        if al_eq(xa_air_v_op_tag(op), sym("imm-type"))
                        else None
                    ),
                    lambda: (
                        xa_be_x64_wide_ty_p(xa_air_v_op_type(op, valtbl))
                        if al_eq(xa_air_v_op_tag(op), sym("var"))
                        else None
                    )
                )
                if pairp(op)
                else None
            )
    )(head(ops))):
        return True
    else:
        return xa_be_x64_wide_ops_p(tail(ops), valtbl)

# Whether any parameter entry has a 256-bit vector type.
def xa_be_x64_wide_params_p(ps):
    if (not pairp(ps)):
        return None
    elif al_truthy(xa_be_x64_wide_ty_p(xa_air_v_param_type(head(ps)))):
        return True
    else:
        return xa_be_x64_wide_params_p(tail(ps))

# Whether any type of a list is a 256-bit vector.
def xa_be_x64_wide_tys_p(ts):
    if (not pairp(ts)):
        return None
    elif al_truthy(xa_be_x64_wide_ty_p(head(ts))):
        return True
    else:
        return xa_be_x64_wide_tys_p(tail(ts))

# Whether any (name type) destination has a 256-bit vector type.
def xa_be_x64_wide_dsts_p(ds):
    if (not pairp(ds)):
        return None
    elif al_truthy(xa_be_x64_wide_ty_p(xa_air_v_dst_type(head(ds)))):
        return True
    else:
        return xa_be_x64_wide_dsts_p(tail(ds))

# Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
def xa_be_x64_call_op_p(opstr):
    return (
        al_equal(opstr, "call") or
        (
            al_equal(opstr, "call.u") or
            (al_equal(opstr, "call.rt") or (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call")))
        )
    )

# Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
# type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
# overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
# leaf-local: register-resident inside one function, crossing only block edges).
def xa_be_x64_wide_abi_site(air_fn):
    valtbl = xa_air_fn_valtbl(air_fn)
    blks = xa_air_fn_blocks(air_fn)
    if al_truthy(xa_be_x64_wide_params_p(xa_air_fn_params(air_fn))):
        return "a parameter"
    elif al_truthy(xa_be_x64_wide_tys_p(xa_air_fn_rets(air_fn))):
        return "a return value"
    else:
        return xa_be_x64_wide_abi_blks(blks, 0, xa_air_v_nblks(blks), valtbl)

# Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
def xa_be_x64_wide_abi_blks(blks, b, nb, valtbl):
    if (b >= nb):
        return None
    else:
        blk = xa_air_v_blk_at(blks, b)
        insts = xa_air_blk_insts(blk)
        hit = xa_be_x64_wide_abi_insts(insts, 0, xa_air_v_ninsts(insts), valtbl)
        tm = xa_air_blk_term(blk)
        top = (str(xa_air_term_op(tm)) if pairp(tm) else "")
        if (not (hit is None)):
            return hit
        elif ((al_equal(top, "ret") or al_truthy(xa_air_v_tailcall_op_p(top))) and
            al_truthy(xa_be_x64_wide_ops_p(xa_air_term_args(tm), valtbl))):
            return ("a " + (top + " operand"))
        else:
            return xa_be_x64_wide_abi_blks(blks, al_wrap((b + 1)), nb, valtbl)

# Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
def xa_be_x64_wide_abi_insts(insts, i, n, valtbl):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        opstr = str(xa_air_inst_op(ins))
        if (al_truthy(xa_be_x64_call_op_p(opstr)) and
            (al_truthy(xa_be_x64_wide_dsts_p(xa_air_inst_dsts(ins))) or
                al_truthy(xa_be_x64_wide_ops_p(xa_air_inst_args(ins), valtbl)))):
            return ("a " + (opstr + " argument or result"))
        else:
            return xa_be_x64_wide_abi_insts(insts, al_wrap((i + 1)), n, valtbl)

# Fast first-char dispatch in main per-instruction lowering dispatcher
def xa_be_x64_lower_inst(ins, ipos, air_fn, ctx, st):
    op0 = xa_air_inst_op(ins)
    opstr = (op0 if stringp(op0) else str(op0))
    c0 = (al_at(opstr, 0) if (al_len(opstr) > 0) else 0)
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    fn_lbl_map = al_at(ctx, 0)
    data_map = al_at(ctx, 1)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    fr = al_at(ctx, 4)
    ra_res = al_at(ctx, 5)
    blk_lbl_map = al_at(ctx, 6)
    bmap = al_at(ctx, 7)
    valtbl = xa_air_fn_valtbl(air_fn)
    has_d0 = pairp(dsts)
    d0 = (head(dsts) if al_truthy(has_d0) else None)
    d0_ty = (xa_air_v_dst_type(d0) if al_truthy(has_d0) else "val")
    d0_xloc = (xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr) if al_truthy(has_d0) else None)
    if al_num_eq(c0, 99):
        rdsts = xa_be_x64_mv_live_dsts(dsts, al_at(ctx, 8))
        if (al_equal(opstr, "call") or al_equal(opstr, "call.u")):
            cname = xa_air_v_callee_name(args)
            flbl = xa_be_x64_fn_lbl(cname, fn_lbl_map)
            exact_p = (
                al_bool((xa_list_len(rdsts) > 1)) and
                al_bool((not (xa_air_v_get_attr(xa_air_inst_attrs(ins), "mv-exact") is None)))
            )
            st0 = (
                xa_be_x64_emit([150, 224, 0], st)
                if ((xa_list_len(rdsts) > 1) and (not al_truthy(exact_p)))
                else st
            )
            st1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([9, flbl], __th_2)
                    )(xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1))
            )(st0)
            if al_truthy(exact_p):
                return xa_be_x64_emit_recv_exact(rdsts, loc_map, vmap, fr, st1)
            else:
                return xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_recv_results(rdsts, loc_map, vmap, fr, st1))
        elif al_equal(opstr, "call.rt"):
            return xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_call_rt(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st))
        elif al_equal(opstr, "call.clo"):
            return xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_call_clo(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st))
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
    elif al_num_eq(c0, 104):
        if al_equal(opstr, "h.const"):
            return xa_be_x64_store_const_xloc(d0_xloc, head(args), True, data_map, st)
        elif al_equal(opstr, "h.refine"):
            return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        elif al_equal(opstr, "h.clo.new"):
            return xa_be_x64_emit_clo_new(d0_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "h.mv.call"):
            return xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        elif al_equal(opstr, "h.arena.enter"):
            return xa_be_x64_emit([9, "rt_arena_enter"], st)
        elif al_equal(opstr, "h.arena.exit"):
            return xa_be_x64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "h.catch.enter"):
            return xa_be_x64_emit_catch_enter(args, blk_lbl_map, bmap, st)
        elif al_equal(opstr, "h.catch.exit"):
            __th_1 = st
            __th_2 = xa_be_x64_emit([70, 11, 208], __th_1)
            __th_3 = xa_be_x64_emit([2, 11, 11, 0], __th_2)
            return xa_be_x64_emit([71, 208, 11], __th_3)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
    elif al_num_eq(c0, 118):
        fast = xa_be_x64_emit_v_fast(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
        if (not (fast is None)):
            return fast
        elif al_truthy(xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl)):
            raise RuntimeError(("x64 SIMD: 256-bit " + (opstr + (" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst " + (format_sexp(d0_xloc) + (" args " + format_sexp(args)))))))
        elif al_equal(opstr, "v.load"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            return xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.store"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            vty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else xa_air_v_op_type(nth(2, rem), valtbl))
            return xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
        elif (al_equal(opstr, "v.add") or al_equal(opstr, "v.mul") or al_equal(opstr, "v.cmpeq")):
            return xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.fma"):
            return xa_be_x64_emit_v_fma(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.movemask"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.broadcast"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.reduce"):
            return xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.or"):
            return xa_be_x64_emit_xmm_binop_ex(83, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, "i64", None, True)
        elif al_equal(opstr, "v.widen"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_x64_emit_v_widen_mem(src_op, d0_xloc, d0_ty, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.extract"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            return xa_be_x64_emit_v_extract_mem(nth(0, rem), xa_air_v_op_arg1(nth(1, rem)), d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, data_map, st)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))
    elif (al_equal(opstr, "l.load") or al_equal(opstr, "l.load.imm")):
        return xa_be_x64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.store"):
        return xa_be_x64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.add"):
        return xa_be_x64_emit_alu_gpr(23, 11, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.sub"):
        return xa_be_x64_emit_alu_gpr(24, 12, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.and"):
        return xa_be_x64_emit_alu_gpr(26, 31, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_truthy(xa_be_x64_cmp_op_p(opstr)):
        return xa_be_x64_emit_cmp_b1(xa_be_x64_cmp_op_cc(opstr), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.alloc"):
        return xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, xa_be_x64_csp_saves(ctx, ipos), st)
    elif al_equal(opstr, "l.tag"):
        op_a = nth(0, args)
        tg = xa_air_v_op_arg1(nth(1, args))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        ag = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_a), sym("var"))
            else -1
        )
        if al_num_eq(tg, 0):
            return xa_be_x64_move_op_to_xloc(d0_xloc, op_a, loc_map, vmap, fr, None, data_map, st)
        elif ((ag >= 0) and (not al_num_eq(r_d, ag)) and al_truthy(xa_be_x64_i32_fits(tg))):
            __th_1 = st
            __th_2 = xa_be_x64_emit([14, r_d, ag, tg], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([11, r_d, tg], __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif (al_equal(opstr, "l.val.bits") or
        al_equal(opstr, "l.ptr.to.i64") or
        al_equal(opstr, "l.i64.to.ptr") or
        al_equal(opstr, "l.val.from.i64")):
        return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.ptr.add"):
        return xa_be_x64_emit_alu_gpr(23, 11, d0_xloc, nth(0, args), nth(1, args), "i64", loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.clo.self"):
        return st
    elif al_equal(opstr, "l.tc.load"):
        return xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.tc.store"):
        return xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.hp.get"):
        return xa_be_x64_store_gpr(d0_xloc, 12, st)
    elif al_equal(opstr, "l.hp.set"):
        return xa_be_x64_load_op_gpr(head(args), 12, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.hl.get"):
        return xa_be_x64_store_gpr(d0_xloc, 13, st)
    elif al_equal(opstr, "l.hl.set"):
        return xa_be_x64_load_op_gpr(head(args), 13, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.fp.get"):
        return xa_be_x64_store_gpr(d0_xloc, 5, st)
    elif al_equal(opstr, "l.alloca"):
        dname = str(xa_air_v_dst_name(d0))
        aoff = xa_be_x64_fr_alloca_map(fr).get(dname)
        if (aoff is None):
            raise RuntimeError(("Missing alloca frame slot for: " + dname))
        else:
            eff_off = (xa_be_x64_fr_alloca_base(fr) + aoff)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            r_d = (dg if (dg >= 0) else 11)
            st1 = (
                xa_be_x64_emit([14, r_d, 5, eff_off], st)
                if al_truthy(xa_be_x64_i32_fits(eff_off))
                else (
                    lambda __th_1:
                        (lambda __th_2: xa_be_x64_emit([23, r_d, 5], __th_2))(xa_be_x64_emit([4, r_d, eff_off], __th_1))
                )(st)
            )
            return xa_be_x64_store_gpr(d0_xloc, r_d, st1)
    elif al_equal(opstr, "l.icache.flush"):
        return st
    elif al_equal(opstr, "l.sym.addr"):
        lbl = str(xa_air_v_op_arg1(nth(0, args)))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_emit([15, r_d, lbl], __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.fix.word"):
        if (al_truthy(xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0")) or
            al_truthy(xa_be_x64_op_shl3_p(head(args), air_fn))):
            return xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        else:
            r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([31, r_d, -8], __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.bitcast"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        dty = str(d0_ty)
        if (al_equal(dty, "f32") and al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))):
            dx = xa_be_x64_op_xmm_id(d0_xloc)
            tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
            s1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
                    )(xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1))
            )(s0)
            if (dx < 0):
                return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
            else:
                return s1
        elif al_equal(dty, "i32"):
            s1 = xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            if (dg >= 0):
                return xa_be_x64_wrap_reg_width(dg, "i32", True, s1)
            else:
                __th_1 = s1
                __th_2 = xa_be_x64_load_gpr(d0_xloc, 11, __th_1)
                __th_3 = xa_be_x64_wrap_reg_width(11, "i32", True, __th_2)
                return xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
        else:
            return xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.zext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        st1 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st)
        __th_1 = (xa_be_x64_wrap_reg_width(r_d, sty, None, st1) if (not al_equal(sty, "b1")) else (st1 if al_truthy(xa_air_opt_l_cmp_result_p(src_op, valtbl)) else xa_be_x64_emit([31, r_d, 1], st1)))
        __th_2 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.sext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        w = (8 if al_equal(sty, "i8") else (16 if al_equal(sty, "i16") else (32 if al_equal(sty, "i32") else 0)))
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 11)
        sg = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(src_op), sym("var"))
            else -1
        )
        if (w > 0):
            if (sg >= 0):
                __th_1 = st
                __th_2 = xa_be_x64_emit([145, w, r_d, sg], __th_1)
                return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
            else:
                __th_1 = st
                __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([145, w, r_d, r_d], __th_2)
                return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        else:
            return xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.trunc"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_2)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.mul"):
        return xa_be_x64_emit_alu_gpr(37, 77, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.or"):
        return xa_be_x64_emit_alu_gpr(25, 32, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.xor"):
        return xa_be_x64_emit_alu_gpr(27, 33, d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.not"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([62, r_d], __th_2)
        __th_4 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    elif al_equal(opstr, "l.neg"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([61, r_d], __th_2)
        __th_4 = xa_be_x64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    elif (al_equal(opstr, "l.add.ovf") or
        al_equal(opstr, "l.sub.ovf") or
        al_equal(opstr, "l.mul.ovf") or
        al_equal(opstr, "l.add.c") or
        al_equal(opstr, "l.sub.c")):
        d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
        rr_op = (23 if (al_equal(opstr, "l.add.ovf") or al_equal(opstr, "l.add.c")) else (24 if (al_equal(opstr, "l.sub.ovf") or al_equal(opstr, "l.sub.c")) else 37))
        cc = ("b" if (al_equal(opstr, "l.add.c") or al_equal(opstr, "l.sub.c")) else "o")
        return xa_be_x64_emit_alu_ovf(rr_op, cc, d0_xloc, d1_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.shl"):
        return xa_be_x64_emit_shift(34, 57, "shl", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.shr"):
        return xa_be_x64_emit_shift(35, 58, "shr", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.sar"):
        return xa_be_x64_emit_shift(36, 67, "sar", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.sdiv") or
        al_equal(opstr, "l.udiv") or
        al_equal(opstr, "l.srem") or
        al_equal(opstr, "l.urem")):
        return xa_be_x64_emit_divrem(opstr, d0_ty, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.mulh") or al_equal(opstr, "l.umulh")):
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(nth(1, args), 11, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_load_op_gpr(nth(0, args), 0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_x64_emit([(64 if al_equal(opstr, "l.mulh") else 63), 11], __th_3)
        return xa_be_x64_store_gpr(d0_xloc, 2, __th_4)
    elif al_equal(opstr, "l.select"):
        return xa_be_x64_emit_select(d0_xloc, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.alloc"):
        return xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, xa_be_x64_csp_saves(ctx, ipos), st)
    elif al_equal(opstr, "l.alloc.fill"):
        return xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), True, valtbl, loc_map, vmap, fr, data_map, None, st)
    elif al_equal(opstr, "l.addr"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        __th_1 = st
        __th_2 = xa_be_x64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([31, r_d, -8], __th_2)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    elif (al_equal(opstr, "l.load.imm") or
        al_equal(opstr, "l.load.vol") or
        al_equal(opstr, "l.load.acq") or
        al_equal(opstr, "l.load.sc")):
        return xa_be_x64_emit_load(d0_xloc, args, d0_ty, (al_equal(opstr, "l.load.acq") or al_equal(opstr, "l.load.sc")), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.loadx"):
        return xa_be_x64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.store.rel") or al_equal(opstr, "l.store.sc")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else "i64")
        rem = (tail(args) if al_truthy(has_ty) else args)
        if (al_equal(mty, "i16") and (al_equal(opstr, "l.store.rel") or al_equal(opstr, "l.store.sc"))):
            return xa_be_x64_emit_sub64_atomic("store", "i16", None, rem, loc_map, vmap, fr, data_map, st)
        else:
            return xa_be_x64_emit_store(args, al_equal(opstr, "l.store.sc"), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.storex"):
        return xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.store.wb"):
        return xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.tc.load"):
        return xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.tc.store"):
        return xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.memcpy"):
        len_op = nth(2, args)
        imm_len_p = al_eq(xa_air_v_op_tag(len_op), sym("imm-i"))
        imm_n = (xa_air_v_op_arg1(len_op) if al_truthy(imm_len_p) else 0)
        if (al_truthy(imm_len_p) and (imm_n <= 0)):
            return st
        elif (al_truthy(imm_len_p) and (imm_n <= 64)):
            __th_1 = st
            __th_2 = xa_be_x64_emit_fixed_args_setup([nth(0, args), nth(1, args)], None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            return xa_be_x64_emit_memcpy_imm(0, imm_n, __th_2)
        else:
            lq_r = xa_be_x64_new_lbl(".Lmcpq_", st)
            lq = head(lq_r)
            lb_r = xa_be_x64_new_lbl(".Lmcpb_", tail(lq_r))
            lb = head(lb_r)
            lbt_r = xa_be_x64_new_lbl(".Lmcpt_", tail(lb_r))
            lbt = head(lbt_r)
            lrep_r = xa_be_x64_new_lbl(".Lmcpr_", tail(lbt_r))
            lrep = head(lrep_r)
            ldn_r = xa_be_x64_new_lbl(".Lmcdn_", tail(lrep_r))
            ldn = head(ldn_r)
            __th_1 = tail(ldn_r)
            __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            __th_3 = xa_be_x64_emit([28, 2, 2], __th_2)
            __th_4 = xa_be_x64_emit([5, "le", ldn], __th_3)
            __th_5 = xa_be_x64_emit([1, 1, 2], __th_4)
            __th_6 = xa_be_x64_emit([10, 1, 64], __th_5)
            __th_7 = xa_be_x64_emit([5, "ae", lrep], __th_6)
            __th_8 = xa_be_x64_emit([35, 1, 3], __th_7)
            __th_9 = xa_be_x64_emit([5, "e", lbt], __th_8)
            __th_10 = xa_be_x64_emit([0, lq], __th_9)
            __th_11 = xa_be_x64_emit([2, 11, 6, 0], __th_10)
            __th_12 = xa_be_x64_emit([3, 7, 0, 11], __th_11)
            __th_13 = xa_be_x64_emit([11, 6, 8], __th_12)
            __th_14 = xa_be_x64_emit([11, 7, 8], __th_13)
            __th_15 = xa_be_x64_emit([12, 1, 1], __th_14)
            __th_16 = xa_be_x64_emit([5, "ne", lq], __th_15)
            __th_17 = xa_be_x64_emit([0, lbt], __th_16)
            __th_18 = xa_be_x64_emit([31, 2, 7], __th_17)
            __th_19 = xa_be_x64_emit([5, "e", ldn], __th_18)
            __th_20 = xa_be_x64_emit([0, lb], __th_19)
            __th_21 = xa_be_x64_emit([38, 11, 6, 0], __th_20)
            __th_22 = xa_be_x64_emit([39, 7, 0, 11], __th_21)
            __th_23 = xa_be_x64_emit([11, 6, 1], __th_22)
            __th_24 = xa_be_x64_emit([11, 7, 1], __th_23)
            __th_25 = xa_be_x64_emit([12, 2, 1], __th_24)
            __th_26 = xa_be_x64_emit([5, "ne", lb], __th_25)
            __th_27 = xa_be_x64_emit([7, ldn], __th_26)
            __th_28 = xa_be_x64_emit([0, lrep], __th_27)
            __th_29 = xa_be_x64_emit([35, 1, 3], __th_28)
            __th_30 = xa_be_x64_emit([55], __th_29)
            __th_31 = xa_be_x64_emit([31, 2, 7], __th_30)
            __th_32 = xa_be_x64_emit([5, "e", ldn], __th_31)
            __th_33 = xa_be_x64_emit([1, 1, 2], __th_32)
            __th_34 = xa_be_x64_emit([54], __th_33)
            return xa_be_x64_emit([0, ldn], __th_34)
    elif al_equal(opstr, "l.memset"):
        lqw_r = xa_be_x64_new_lbl(".Lmsqw_", st)
        lqw = head(lqw_r)
        ltl_r = xa_be_x64_new_lbl(".Lmstl_", tail(lqw_r))
        ltl = head(ltl_r)
        lb_r = xa_be_x64_new_lbl(".Lmset_", tail(ltl_r))
        lb = head(lb_r)
        ldn_r = xa_be_x64_new_lbl(".Lmsdn_", tail(lb_r))
        ldn = head(ldn_r)
        __th_1 = tail(ldn_r)
        __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit([28, 2, 2], __th_2)
        __th_4 = xa_be_x64_emit([5, "le", ldn], __th_3)
        __th_5 = xa_be_x64_emit([10, 2, 8], __th_4)
        __th_6 = xa_be_x64_emit([5, "l", ltl], __th_5)
        __th_7 = xa_be_x64_emit([31, 6, 255], __th_6)
        __th_8 = xa_be_x64_emit([4, 0, 72340172838076673], __th_7)
        __th_9 = xa_be_x64_emit([37, 0, 6], __th_8)
        __th_10 = xa_be_x64_emit([0, lqw], __th_9)
        __th_11 = xa_be_x64_emit([3, 7, 0, 0], __th_10)
        __th_12 = xa_be_x64_emit([11, 7, 8], __th_11)
        __th_13 = xa_be_x64_emit([12, 2, 8], __th_12)
        __th_14 = xa_be_x64_emit([10, 2, 8], __th_13)
        __th_15 = xa_be_x64_emit([5, "ge", lqw], __th_14)
        __th_16 = xa_be_x64_emit([0, ltl], __th_15)
        __th_17 = xa_be_x64_emit([28, 2, 2], __th_16)
        __th_18 = xa_be_x64_emit([5, "e", ldn], __th_17)
        __th_19 = xa_be_x64_emit([0, lb], __th_18)
        __th_20 = xa_be_x64_emit([39, 7, 0, 6], __th_19)
        __th_21 = xa_be_x64_emit([11, 7, 1], __th_20)
        __th_22 = xa_be_x64_emit([12, 2, 1], __th_21)
        __th_23 = xa_be_x64_emit([5, "ne", lb], __th_22)
        return xa_be_x64_emit([0, ldn], __th_23)
    elif al_equal(opstr, "l.fadd"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex((118 if al_truthy(f32_p) else 86), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), None, None)
    elif al_equal(opstr, "l.fsub"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex(87, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), f32_p, None)
    elif al_equal(opstr, "l.fmul"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex((119 if al_truthy(f32_p) else 88), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), None, None)
    elif al_equal(opstr, "l.fdiv"):
        f32_p = al_equal(str(d0_ty), "f32")
        return xa_be_x64_emit_xmm_binop_ex(89, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), f32_p, None)
    elif al_equal(opstr, "l.fsqrt"):
        f32_p = al_equal(str(d0_ty), "f32")
        ety = ("f32" if al_truthy(f32_p) else "f64")
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = xa_be_x64_load_op_xmm_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, s0)
        s2 = (xa_be_x64_emit([116, tx, tx], s1) if al_truthy(f32_p) else s1)
        s3 = xa_be_x64_emit([90, tx, tx], s2)
        s4 = (xa_be_x64_emit([117, tx, tx], s3) if al_truthy(f32_p) else s3)
        s5 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s4)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s5)
        else:
            return s5
    elif al_equal(opstr, "l.fma"):
        return xa_be_x64_emit_fma(d0_xloc, d0_ty, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.fcmp"):
        return xa_be_x64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.cvt.i64.f64"):
        dx = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dx if (dx >= 0) else 11)
        tx = xa_be_x64_pick_xmm_temp(None)
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), __th_4)
                                )(xa_be_x64_emit([93, r_d, tx], __th_3))
                        )(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_2))
                )(xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), __th_1))
        )(st)
        return xa_be_x64_store_gpr(d0_xloc, r_d, s0)
    elif al_equal(opstr, "l.cvt.f64.i64"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
                        )(xa_be_x64_emit([92, tx, 11], __th_2))
                )(xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1))
        )(s0)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        else:
            return s1
    elif al_equal(opstr, "l.cvt.f32.f64"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
                        )(xa_be_x64_emit([117, tx, tx], __th_2))
                )(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1))
        )(s0)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        else:
            return s1
    elif al_equal(opstr, "l.cvt.f64.f32"):
        dx = xa_be_x64_op_xmm_id(d0_xloc)
        tx = (dx if (dx >= 0) else xa_be_x64_pick_xmm_temp(None))
        tmp0 = xa_be_x64_fr_tmp0(fr)
        s0 = (xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) if (dx < 0) else st)
        s1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
                        )(xa_be_x64_emit([116, tx, tx], __th_2))
                )(xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1))
        )(s0)
        if (dx < 0):
            return xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        else:
            return s1
    elif al_equal(opstr, "l.popcnt"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        dty = str(d0_ty)
        s0 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, st)
        s1 = (xa_be_x64_emit([31, 11, 255], s0) if al_equal(dty, "i8") else (xa_be_x64_emit([31, 11, 65535], s0) if al_equal(dty, "i16") else (xa_be_x64_emit([56, 11, 11], s0) if al_equal(dty, "i32") else s0)))
        __th_1 = s1
        __th_2 = xa_be_x64_emit([69, r_d, 11], __th_1)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.ctz"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        lzero_r = xa_be_x64_new_lbl(".Lctz0_", st)
        lzero = head(lzero_r)
        ldn_r = xa_be_x64_new_lbl(".Lctzd_", tail(lzero_r))
        ldn = head(ldn_r)
        __th_1 = tail(ldn_r)
        __th_2 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_x64_emit([28, 11, 11], __th_2)
        __th_4 = xa_be_x64_emit([5, "e", lzero], __th_3)
        __th_5 = xa_be_x64_emit([78, r_d, 11], __th_4)
        __th_6 = xa_be_x64_emit([7, ldn], __th_5)
        __th_7 = xa_be_x64_emit([0, lzero], __th_6)
        __th_8 = xa_be_x64_emit([4, r_d, 64], __th_7)
        __th_9 = xa_be_x64_emit([0, ldn], __th_8)
        return xa_be_x64_store_gpr(d0_xloc, r_d, __th_9)
    elif al_equal(opstr, "l.clz"):
        return xa_be_x64_emit_clz_clean(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.bswap"):
        r_d = (xa_be_x64_op_gpr_id(d0_xloc) if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) else 11)
        t0 = xa_be_x64_pick_gpr_temp([r_d])
        tmp0 = xa_be_x64_fr_tmp0(fr)
        dty = str(d0_ty)
        if al_equal(dty, "i8"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_wrap_reg_width(r_d, "i8", True, __th_2)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        elif al_equal(dty, "i16"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([138, r_d], __th_2)
            __th_4 = xa_be_x64_emit([35, r_d, 16], __th_3)
            __th_5 = xa_be_x64_wrap_reg_width(r_d, "i16", True, __th_4)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_5)
        elif al_equal(dty, "i32"):
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([138, r_d], __th_2)
            __th_4 = xa_be_x64_wrap_reg_width(r_d, "i32", True, __th_3)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
            __th_3 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_x64_emit([1, t0, r_d], __th_3)
            __th_5 = xa_be_x64_emit([138, t0], __th_4)
            __th_6 = xa_be_x64_emit([34, t0, 32], __th_5)
            __th_7 = xa_be_x64_emit([35, r_d, 32], __th_6)
            __th_8 = xa_be_x64_emit([138, r_d], __th_7)
            __th_9 = xa_be_x64_emit([25, r_d, t0], __th_8)
            __th_10 = xa_be_x64_emit([2, t0, 5, tmp0], __th_9)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_10)
    elif al_equal(opstr, "l.rotr32"):
        dg = xa_be_x64_op_gpr_id(d0_xloc)
        r_d = (dg if ((dg >= 0) and (not al_num_eq(dg, 1))) else 11)
        dty = str(d0_ty)
        wrap_ty = ("i32" if al_equal(dty, "i32") else "i64")
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")):
            ri = (dg if (dg >= 0) else 11)
            __th_1 = st
            __th_2 = xa_be_x64_load_op_gpr(nth(0, args), ri, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_x64_emit([137, ri, (xa_air_v_op_arg1(nth(1, args)) % 32)], __th_2)
            __th_4 = xa_be_x64_wrap_reg_width(ri, wrap_ty, True, __th_3)
            return xa_be_x64_store_gpr(d0_xloc, ri, __th_4)
        else:
            a_xloc = (
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr)
                if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var"))
                else None
            )
            b_xloc = (
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr)
                if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))
                else None
            )
            ag = (-1 if (a_xloc is None) else xa_be_x64_op_gpr_id(a_xloc))
            bg = (-1 if (b_xloc is None) else xa_be_x64_op_gpr_id(b_xloc))
            f0 = ([r_d, 1, bg] if (bg >= 0) else [r_d, 1])
            forb = (cons(ag, f0) if (ag >= 0) else f0)
            t0 = xa_be_x64_pick_gpr_temp(forb)
            tmp0 = xa_be_x64_fr_tmp0(fr)
            tmp1 = xa_be_x64_fr_tmp1(fr)
            need_save_rcx = al_bool((not al_num_eq(dg, 1)))
            s0 = xa_be_x64_emit([3, 5, tmp0, t0], st)
            s1 = (xa_be_x64_emit([3, 5, tmp1, 1], s0) if al_truthy(need_save_rcx) else s0)
            s2 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    (
                                                                        lambda __th_8:
                                                                            (
                                                                                lambda __th_9:
                                                                                    (
                                                                                        lambda __th_10:
                                                                                            (
                                                                                                lambda __th_11:
                                                                                                    (
                                                                                                        lambda __th_12:
                                                                                                            (
                                                                                                                lambda __th_13:
                                                                                                                    xa_be_x64_wrap_reg_width(r_d, wrap_ty, True, __th_13)
                                                                                                            )(xa_be_x64_emit([25, r_d, t0], __th_12))
                                                                                                    )(xa_be_x64_emit([56, t0, t0], __th_11))
                                                                                            )(xa_be_x64_emit([57, t0], __th_10))
                                                                                    )(xa_be_x64_emit([31, 1, 31], __th_9))
                                                                            )(xa_be_x64_emit([11, 1, 32], __th_8))
                                                                    )(xa_be_x64_emit([61, 1], __th_7))
                                                            )(xa_be_x64_emit([58, r_d], __th_6))
                                                    )(xa_be_x64_emit([1, r_d, t0], __th_5))
                                            )(xa_be_x64_emit([31, 1, 31], __th_4))
                                    )(xa_be_x64_load_op_gpr(nth(1, args), 1, loc_map, vmap, fr, None, data_map, __th_3))
                            )(xa_be_x64_emit([56, t0, t0], __th_2))
                    )(xa_be_x64_load_op_gpr(nth(0, args), t0, loc_map, vmap, fr, None, data_map, __th_1))
            )(s1)
            s3 = (xa_be_x64_emit([2, 1, 5, tmp1], s2) if al_truthy(need_save_rcx) else s2)
            __th_1 = s3
            __th_2 = xa_be_x64_emit([2, t0, 5, tmp0], __th_1)
            return xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.cycles"):
        __th_1 = st
        __th_2 = xa_be_x64_emit([68], __th_1)
        __th_3 = xa_be_x64_emit([34, 2, 32], __th_2)
        __th_4 = xa_be_x64_emit([25, 0, 2], __th_3)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    elif al_equal(opstr, "l.cpu.has"):
        return xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st)
    elif al_equal(opstr, "l.sys"):
        sys_regs = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"]
        a0 = head(args)
        sys_args = (
            (
                lambda sname:
                    (
                        lambda snum:
                            (
                                raise_err(("Unknown Linux x86-64 syscall name in l.sys: " + sname))
                                if (snum is None)
                                else cons([sym("imm-i"), snum], tail(args))
                            )
                    )(xa_be_x64_sys_num(sname))
            )(string_downcase(xa_air_v_op_arg1(a0)))
            if al_eq(xa_air_v_op_tag(a0), sym("imm-sym"))
            else args
        )
        sp = xa_be_x64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None)
        movs = (None if (head(sp) is None) else xa_air_ra_resolve_parcopy(head(sp), "r11"))
        __th_1 = (
            raise_err(("Syscall parcopy error: " + nth(1, movs)))
            if (pairp(movs) and al_eq(head(movs), sym("err")))
            else xa_be_x64_emit_parcopy_movs(movs, fr, st)
        )
        __th_2 = xa_be_x64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_x64_emit([53], __th_2)
        return xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    elif al_equal(opstr, "l.fence"):
        ord = (
            lambda h:
                ("sc" if (h is None) else str(tail(h)))
        )(xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord"))
        if (al_equal(ord, "sc") or al_equal(ord, "acqrel")):
            __th_1 = st
            __th_2 = xa_be_x64_emit([4, 11, 0], __th_1)
            return xa_be_x64_emit([73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)
        else:
            return st
    elif al_equal(opstr, "l.spin-hint"):
        return xa_be_x64_emit([75], st)
    elif (al_equal(opstr, "l.xchg") or al_equal(opstr, "l.xadd")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else str(d0_ty))
        rem = (tail(args) if al_truthy(has_ty) else args)
        if (al_equal(mty, "b1") or
            al_equal(mty, "i8") or
            al_equal(mty, "i16") or
            al_equal(mty, "i32") or
            al_equal(mty, "f32")):
            return xa_be_x64_emit_sub64_atomic(("xchg" if al_equal(opstr, "l.xchg") else "xadd"), mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        else:
            op_base = nth(0, rem)
            op_off = nth(1, rem)
            op_val = nth(2, rem)
            dg = xa_be_x64_op_gpr_id(d0_xloc)
            t0 = (dg if (dg >= 0) else xa_be_x64_pick_gpr_temp(None))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            lck_op = (73 if al_equal(opstr, "l.xchg") else 72)
            s0 = (xa_be_x64_emit([3, 5, tmp0, t0], st) if (dg < 0) else st)
            s1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_x64_store_gpr(d0_xloc, t0, __th_4)
                                    )(xa_be_x64_emit([lck_op, 11, 0, t0], __th_3))
                            )(xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2))
                    )(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1))
            )(s0)
            if (dg < 0):
                return xa_be_x64_emit([2, t0, 5, tmp0], s1)
            else:
                return s1
    elif al_equal(opstr, "l.cas"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else str(d0_ty))
        rem = (tail(args) if al_truthy(has_ty) else args)
        if (al_equal(mty, "b1") or
            al_equal(mty, "i8") or
            al_equal(mty, "i16") or
            al_equal(mty, "i32") or
            al_equal(mty, "f32")):
            return xa_be_x64_emit_sub64_atomic("cas", mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        else:
            op_base = nth(0, rem)
            op_off = nth(1, rem)
            op_old = nth(2, rem)
            op_new = nth(3, rem)
            og = (
                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr))
                if al_eq(xa_air_v_op_tag(op_old), sym("var"))
                else -1
            )
            t0 = xa_be_x64_pick_gpr_temp(([0, og] if (og >= 0) else [0]))
            tmp0 = xa_be_x64_fr_tmp0(fr)
            s1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            (
                                                lambda __th_5:
                                                    (
                                                        lambda __th_6:
                                                            (
                                                                lambda __th_7:
                                                                    xa_be_x64_store_gpr(d0_xloc, 0, __th_7)
                                                            )(xa_be_x64_emit([2, t0, 5, tmp0], __th_6))
                                                    )(xa_be_x64_emit([74, 11, 0, t0], __th_5))
                                            )(xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_4))
                                    )(xa_be_x64_load_op_gpr(op_new, t0, loc_map, vmap, fr, None, data_map, __th_3))
                            )(xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_2))
                    )(xa_be_x64_emit([3, 5, tmp0, t0], __th_1))
            )(st)
            if (xa_list_len(dsts) >= 2):
                d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
                d1g = xa_be_x64_op_gpr_id(d1_xloc)
                if (d1g >= 0):
                    __th_1 = s1
                    __th_2 = xa_be_x64_emit([140, "e", d1g], __th_1)
                    return xa_be_x64_emit([141, d1g], __th_2)
                else:
                    __th_1 = s1
                    __th_2 = xa_be_x64_emit([3, 5, tmp0, t0], __th_1)
                    __th_3 = xa_be_x64_emit([140, "e", t0], __th_2)
                    __th_4 = xa_be_x64_emit([141, t0], __th_3)
                    __th_5 = xa_be_x64_store_gpr(d1_xloc, t0, __th_4)
                    return xa_be_x64_emit([2, t0, 5, tmp0], __th_5)
            else:
                return s1
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_x64: " + opstr))

# Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
def xa_be_x64_sys_num(sname):
    if al_equal(sname, "read"):
        return 0
    elif al_equal(sname, "write"):
        return 1
    elif al_equal(sname, "open"):
        return 2
    elif al_equal(sname, "close"):
        return 3
    elif al_equal(sname, "stat"):
        return 4
    elif al_equal(sname, "fstat"):
        return 5
    elif al_equal(sname, "lstat"):
        return 6
    elif al_equal(sname, "poll"):
        return 7
    elif al_equal(sname, "lseek"):
        return 8
    elif al_equal(sname, "mmap"):
        return 9
    elif al_equal(sname, "mprotect"):
        return 10
    elif al_equal(sname, "munmap"):
        return 11
    elif al_equal(sname, "brk"):
        return 12
    elif al_equal(sname, "rt_sigaction"):
        return 13
    elif al_equal(sname, "ioctl"):
        return 16
    elif al_equal(sname, "pread64"):
        return 17
    elif al_equal(sname, "pwrite64"):
        return 18
    elif al_equal(sname, "pipe"):
        return 22
    elif al_equal(sname, "sched_yield"):
        return 24
    elif al_equal(sname, "dup"):
        return 32
    elif al_equal(sname, "dup2"):
        return 33
    elif al_equal(sname, "nanosleep"):
        return 35
    elif al_equal(sname, "getpid"):
        return 39
    elif al_equal(sname, "socket"):
        return 41
    elif al_equal(sname, "connect"):
        return 42
    elif al_equal(sname, "accept"):
        return 43
    elif al_equal(sname, "sendto"):
        return 44
    elif al_equal(sname, "recvfrom"):
        return 45
    elif al_equal(sname, "shutdown"):
        return 48
    elif al_equal(sname, "bind"):
        return 49
    elif al_equal(sname, "listen"):
        return 50
    elif al_equal(sname, "setsockopt"):
        return 54
    elif al_equal(sname, "getsockopt"):
        return 55
    elif al_equal(sname, "clone"):
        return 56
    elif al_equal(sname, "fork"):
        return 57
    elif al_equal(sname, "execve"):
        return 59
    elif al_equal(sname, "exit"):
        return 60
    elif al_equal(sname, "wait4"):
        return 61
    elif al_equal(sname, "kill"):
        return 62
    elif al_equal(sname, "fcntl"):
        return 72
    elif al_equal(sname, "flock"):
        return 73
    elif al_equal(sname, "fsync"):
        return 74
    elif al_equal(sname, "fdatasync"):
        return 75
    elif al_equal(sname, "ftruncate"):
        return 77
    elif al_equal(sname, "getcwd"):
        return 79
    elif al_equal(sname, "chdir"):
        return 80
    elif al_equal(sname, "rename"):
        return 82
    elif al_equal(sname, "mkdir"):
        return 83
    elif al_equal(sname, "rmdir"):
        return 84
    elif al_equal(sname, "unlink"):
        return 87
    elif al_equal(sname, "readlink"):
        return 89
    elif al_equal(sname, "chmod"):
        return 90
    elif al_equal(sname, "fchmod"):
        return 91
    elif al_equal(sname, "umask"):
        return 95
    elif al_equal(sname, "getrlimit"):
        return 97
    elif al_equal(sname, "getuid"):
        return 102
    elif al_equal(sname, "getgid"):
        return 104
    elif al_equal(sname, "geteuid"):
        return 107
    elif al_equal(sname, "getegid"):
        return 108
    elif al_equal(sname, "getppid"):
        return 110
    elif al_equal(sname, "prctl"):
        return 157
    elif al_equal(sname, "arch_prctl"):
        return 158
    elif al_equal(sname, "gettid"):
        return 186
    elif al_equal(sname, "futex"):
        return 202
    elif al_equal(sname, "getdents64"):
        return 217
    elif al_equal(sname, "clock_gettime"):
        return 228
    elif al_equal(sname, "exit_group"):
        return 231
    elif al_equal(sname, "openat"):
        return 257
    elif al_equal(sname, "mkdirat"):
        return 258
    elif al_equal(sname, "newfstatat"):
        return 262
    elif al_equal(sname, "unlinkat"):
        return 263
    elif al_equal(sname, "renameat"):
        return 264
    elif al_equal(sname, "readlinkat"):
        return 267
    elif al_equal(sname, "fchmodat"):
        return 268
    elif al_equal(sname, "ppoll"):
        return 271
    elif al_equal(sname, "accept4"):
        return 288
    elif al_equal(sname, "dup3"):
        return 292
    elif al_equal(sname, "pipe2"):
        return 293
    elif al_equal(sname, "prlimit64"):
        return 302
    elif al_equal(sname, "renameat2"):
        return 316
    elif al_equal(sname, "seccomp"):
        return 317
    elif al_equal(sname, "getrandom"):
        return 318
    elif al_equal(sname, "statx"):
        return 332
    elif al_equal(sname, "close_range"):
        return 436
    else:
        return None

# Exact hardware FMA (via rt_has_avx2_fma) + clean scalar fallback
def xa_be_x64_emit_fma(dst_xloc, d0_ty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    ety = ("f32" if al_equal(str(d0_ty), "f32") else "f64")
    return xa_be_x64_emit_hw_fma_core(None, ety, dst_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)

# Collect (dst-param-loc . src-arg-loc) parallel-copy pairs for variable arguments on a block edge; 32-byte vector
# params move as "ymmN" register pairs (all 256 bits), never through 16-byte slots.
def xa_be_x64_bref_var_pairs(bparams, arg_ops, vmap, loc_map, vrep_m, acc):
    if ((bparams is None) or (arg_ops is None)):
        return reverse(acc)
    else:
        p = head(bparams)
        aop = head(arg_ops)
        if (not al_eq(xa_air_v_op_tag(aop), sym("var"))):
            return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
        else:
            dvid = vmap.get(xa_air_v_param_name(p))
            svid = vmap.get(xa_air_v_op_arg1(aop))
            if ((dvid is None) or (svid is None)):
                return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
            else:
                dloc = loc_map.get(dvid)
                sloc = loc_map.get(svid)
                if ((dloc is None) or (sloc is None)):
                    return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
                elif (xa_be_x64_v_bytes(xa_air_v_param_type(p)) > 16):
                    return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, cons(cons(xa_be_x64_ymm_loc(dloc), xa_be_x64_ymm_loc(sloc)), acc))
                else:
                    return xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, cons(
                        cons(xa_air_ra_parcopy_tag_loc(dvid, dloc, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sloc, vrep_m)),
                        acc
                    ))

# Whether any edge-copy pair moves a 256-bit "ymmN" register location.
def xa_be_x64_pairs_have_ymm_p(pairs):
    if (pairs is None):
        return None
    elif ((xa_be_x64_ymm_id(head(head(pairs))) >= 0) or (xa_be_x64_ymm_id(tail(head(pairs))) >= 0)):
        return True
    else:
        return xa_be_x64_pairs_have_ymm_p(tail(pairs))

# Rename every "xmmN" register location of an edge holding a 256-bit copy to "ymmN", so the parallel-copy
# scheduler sees one name per physical register (its dependency order compares names) and register moves copy
# all 256 bits; a narrower value moving to or from a slot keeps its XMM width (see `xa-be-x64-mov-xloc`).
def xa_be_x64_pairs_widen(pairs, acc):
    if (pairs is None):
        return reverse(acc)
    else:
        p = head(pairs)
        d = head(p)
        s = tail(p)
        d1 = (("ymm" + str(xa_be_x64_xmm_id(d))) if (xa_be_x64_xmm_id(d) >= 0) else d)
        s1 = (("ymm" + str(xa_be_x64_xmm_id(s))) if (xa_be_x64_xmm_id(s) >= 0) else s)
        return xa_be_x64_pairs_widen(tail(pairs), cons(cons(d1, s1), acc))

# Resolve SSA block-argument variable transfers on an outgoing edge into a cycle-free move list.
def xa_be_x64_bref_edge_movs(bref, air_fn, ctx):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return None
    else:
        dst_bid = (al_at(ctx, 7)).get(bname)
        dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
        loc_map = al_at(ctx, 2)
        vmap = al_at(ctx, 3)
        vrep_m = xa_be_x64_fr_vrep_m(al_at(ctx, 4))
        pairs0 = xa_be_x64_bref_var_pairs(xa_air_blk_params(dblk), bargs, vmap, loc_map, vrep_m, None)
        pairs = (
            xa_be_x64_pairs_widen(pairs0, None)
            if al_truthy(xa_be_x64_pairs_have_ymm_p(pairs0))
            else pairs0
        )
        if (pairs is None):
            return None
        else:
            movs = xa_air_ra_resolve_parcopy(pairs, "r11")
            if (pairp(movs) and al_eq(head(movs), sym("err"))):
                raise RuntimeError(("Edge parcopy error: " + nth(1, movs)))
            else:
                return movs

# Materialize constant block arguments into their target block-parameter locations on an outgoing edge.
def xa_be_x64_const_edge_args(bparams, arg_ops, loc_map, vmap, fr, data_map, st):
    if ((bparams is None) or (arg_ops is None)):
        return st
    else:
        p = head(bparams)
        aop = head(arg_ops)
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            return xa_be_x64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, st)
        else:
            ploc = xa_be_x64_vreg_loc(xa_air_v_param_name(p), loc_map, vmap, fr)
            box_p = xa_air_v_type_is_p(xa_air_v_param_type(p), "val")
            return xa_be_x64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(ploc, aop, loc_map, vmap, fr, box_p, data_map, st))

# Return true if a block reference passes any non-variable (constant) edge argument.
def xa_be_x64_edge_has_const_p(arg_ops):
    if (arg_ops is None):
        return None
    elif (not al_eq(xa_air_v_op_tag(head(arg_ops)), sym("var"))):
        return True
    else:
        return xa_be_x64_edge_has_const_p(tail(arg_ops))

# Check whether branching to a block reference requires emitting any variable or constant edge copies.
def xa_be_x64_bref_has_copies_p(bref, air_fn, ctx):
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return None
    else:
        return al_or(
            xa_be_x64_edge_has_const_p(bargs),
            lambda: pairp(xa_be_x64_bref_edge_movs(bref, air_fn, ctx))
        )

# Emit pre-resolved variable parcopy moves followed by constant argument materializations for an edge.
def xa_be_x64_emit_edge_copies_movs(movs, bref, air_fn, ctx, st):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    bmap = al_at(ctx, 7)
    dst_bid = bmap.get(bname)
    fr = al_at(ctx, 4)
    st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st)
    dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
    return xa_be_x64_const_edge_args(xa_air_blk_params(dblk), bargs, al_at(ctx, 2), al_at(ctx, 3), fr, al_at(ctx, 1), st1)

# Resolve and emit all variable and constant SSA block-argument transfers for one CFG edge.
def xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, st):
    return xa_be_x64_emit_edge_copies_movs(xa_be_x64_bref_edge_movs(bref, air_fn, ctx), bref, air_fn, ctx, st)

# Emit edge copies for a block reference and jump to its label unless it falls through to next-bid.
def xa_be_x64_emit_jump_to_bref(src_bid, bref0, next_bid, air_fn, ctx, st):
    bjoin_m = al_at(ctx, 9)
    bref = (bref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(bref0, bjoin_m, 6))
    bname = xa_air_v_op_arg1(bref)
    dst_bid = (al_at(ctx, 7)).get(bname)
    dst_lbl = (al_at(ctx, 6)).get(dst_bid)
    st1 = xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, st)
    if ((not (next_bid is None)) and al_num_eq(dst_bid, next_bid)):
        return st1
    else:
        return xa_be_x64_emit([7, dst_lbl], st1)

# Materialize immediate arguments (with per-item boxing and f32/f64 typing) into target GPR/XMM regs.
def xa_be_x64_load_imm_typed_args(items, loc_map, vmap, fr, data_map, st):
    if (items is None):
        return st
    else:
        it = head(items)
        rname = nth(0, it)
        op = nth(1, it)
        box_p = nth(2, it)
        ety = nth(3, it)
        gid = xa_be_x64_gpr_id(rname)
        if (gid >= 0):
            return xa_be_x64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, box_p, data_map, st))
        else:
            xid = xa_be_x64_xmm_id(rname)
            return xa_be_x64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm_typed(op, ety, xid, loc_map, vmap, fr, data_map, st))

# Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
def xa_be_x64_partition_ret_args(args, rets, valtbl, gacc, facc):
    if (args is None):
        return cons(reverse(gacc), reverse(facc))
    else:
        op = head(args)
        rty0 = (head(rets) if pairp(rets) else xa_air_v_op_type(op, valtbl))
        rty = (None if (rty0 is None) else (rty0 if pairp(rty0) else str(rty0)))
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (rty is None) else rty)))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        item = cons(op, rty)
        nrets = (tail(rets) if pairp(rets) else None)
        if al_truthy(fp_or_simd):
            return xa_be_x64_partition_ret_args(tail(args), nrets, valtbl, gacc, cons(item, facc))
        else:
            return xa_be_x64_partition_ret_args(tail(args), nrets, valtbl, cons(item, gacc), facc)

# Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
def xa_be_x64_typed_reg_pairs(items, regs, rk_simd_p, vmap, loc_map, reg_acc, imm_acc):
    if ((items is None) or (regs is None)):
        return cons(reverse(reg_acc), reverse(imm_acc))
    else:
        it = head(items)
        op = head(it)
        rty = tail(it)
        rname = head(regs)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (rty is None) else rty)))
        simd_p = (al_eq(rk, sym("simd")) if al_truthy(rk_simd_p) else None)
        box_p = al_equal(str(rty), "val")
        if al_eq(xa_air_v_op_tag(op), sym("var")):
            loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
            loc = (
                [sym("simd-slot"), nth(1, loc0)]
                if (al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc0)))
                else loc0
            )
            return xa_be_x64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, cons(cons(rname, loc), reg_acc), imm_acc)
        else:
            return xa_be_x64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, reg_acc, cons([rname, op, box_p, rty], imm_acc))

# Store multi-value GPR return values at indices 4..7 into thread-context mv-roots (gs:[232..256]).
def xa_be_x64_store_mv_extra_typed(items, idx, loc_map, vmap, fr, data_map, st):
    if (items is None):
        return st
    elif (idx < 4):
        return xa_be_x64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, st)
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    else:
        it = head(items)
        op = head(it)
        box_p = al_equal(str(tail(it)), "val")
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        return xa_be_x64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([71, gs_off, 11], __th_2)
                )(xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, box_p, data_map, __th_1))
        )(st))

# Lower `ret`: populate xmm0..xmm7 and GPR return lanes (setting gs:[216]/gs:[224] for MV returns
# or clearing gs:[224] for single returns), run profiler exit + epilogue, and emit `ret`.
def xa_be_x64_emit_ret(args, air_fn, ctx, st):
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    data_map = al_at(ctx, 1)
    valtbl = xa_air_fn_valtbl(air_fn)
    part = xa_be_x64_partition_ret_args(args, xa_air_fn_rets(air_fn), valtbl, None, None)
    gpr_items = head(part)
    fp_items = tail(part)
    _fp_chk = (
        None
        if al_truthy(xa_be_x64_fp_ret_count_ok_p(xa_list_len(fp_items)))
        else raise_err(("x64 ret FP overflow: max 8 FP/SIMD return regs, got " + str(xa_list_len(fp_items))))
    )
    tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]
    fp_sp = (
        cons(None, None)
        if (fp_items is None)
        else xa_be_x64_typed_reg_pairs(fp_items, tfp, True, vmap, loc_map, None, None)
    )
    fp_movs = (None if (head(fp_sp) is None) else xa_air_ra_resolve_parcopy(head(fp_sp), "r11"))
    st_fp = (
        raise_err(("Ret FP parcopy error: " + nth(1, fp_movs)))
        if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err")))
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_load_imm_typed_args(tail(fp_sp), loc_map, vmap, fr, data_map, __th_2)
                )(xa_be_x64_emit_parcopy_movs(fp_movs, fr, __th_1))
        )(st)
    )
    ng = xa_list_len(gpr_items)
    if al_num_eq(ng, 0):
        __th_1 = st_fp
        __th_2 = xa_be_x64_emit([4, 0, 7], __th_1)
        __th_3 = xa_be_x64_emit([150, 224, 0], __th_2)
        __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_x64_emit_epilogue(fr, __th_4)
        return xa_be_x64_emit([21], __th_5)
    elif al_num_eq(ng, 1):
        it0 = head(gpr_items)
        a0 = head(it0)
        box0 = al_equal(str(tail(it0)), "val")
        __th_1 = st_fp
        __th_2 = xa_be_x64_load_op_gpr(a0, 0, loc_map, vmap, fr, box0, data_map, __th_1)
        __th_3 = xa_be_x64_emit([150, 224, 0], __th_2)
        __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_x64_emit_epilogue(fr, __th_4)
        return xa_be_x64_emit([21], __th_5)
    else:
        st1 = xa_be_x64_store_mv_extra_typed(gpr_items, 0, loc_map, vmap, fr, data_map, st_fp)
        mv_pairs = xa_be_x64_typed_reg_pairs(gpr_items, ["rax", "rdx", "rcx", "r8"], None, vmap, loc_map, None, None)
        reg_pairs = head(mv_pairs)
        imm_items = tail(mv_pairs)
        movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "r11"))
        st2 = (
            raise_err(("Ret MV parcopy error: " + nth(1, movs)))
            if (pairp(movs) and al_eq(head(movs), sym("err")))
            else xa_be_x64_emit_parcopy_movs(movs, fr, st1)
        )
        st3 = xa_be_x64_load_imm_typed_args(imm_items, loc_map, vmap, fr, data_map, st2)
        frameless_p = xa_be_x64_fr_frameless_p(fr)
        st4 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        xa_be_x64_emit([71, 224, 11], __th_4)
                                )(xa_be_x64_emit(([14, 11, 4, 8] if al_truthy(frameless_p) else [14, 11, 5, 16]), __th_3))
                        )(xa_be_x64_emit([71, 216, 11], __th_2))
                )(xa_be_x64_emit([4, 11, ng], __th_1))
        )(st3)
        __th_1 = st4
        __th_2 = xa_be_x64_emit_prof_exit(fr, __th_1)
        __th_3 = xa_be_x64_emit_epilogue(fr, __th_2)
        return xa_be_x64_emit([21], __th_3)

# Store extra multi-value catch-ret operands (index >= 4) into thread-context mv-roots (gs:[232..256]).
def xa_be_x64_store_mv_extra(args, idx, box_p, loc_map, vmap, fr, data_map, st):
    if (args is None):
        return st
    elif (idx < 4):
        return xa_be_x64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, st)
    elif (not al_truthy(xa_be_x64_mv_off_ok_p(idx))):
        raise RuntimeError(("x64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    else:
        gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))))
        return xa_be_x64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([71, gs_off, 11], __th_2)
                )(xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, box_p, data_map, __th_1))
        )(st))

# Partition operands for MV catch-ret or l.sys into fixed-register parcopy pairs and immediate items.
def xa_be_x64_mv_reg_pairs_typed(args, regs, box_p, loc_map, vmap, reg_acc, imm_acc):
    if ((args is None) or (regs is None)):
        return cons(reverse(reg_acc), reverse(imm_acc))
    else:
        op = head(args)
        rname = head(regs)
        if al_eq(xa_air_v_op_tag(op), sym("var")):
            loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
            return xa_be_x64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, cons(cons(rname, loc), reg_acc), imm_acc)
        else:
            return xa_be_x64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, reg_acc, cons([rname, op, box_p, "val"], imm_acc))

# Forward an active multi-value return across a frame-retaining tailcall by re-stamping
# gs:[224] with the caller's expected rsp before running epilogue and `ret`.
def xa_be_x64_emit_mv_fwd_epilogue(fr, st):
    lskip_r = xa_be_x64_new_lbl(".Lmvfw_", st)
    lskip = head(lskip_r)
    __th_1 = tail(lskip_r)
    __th_2 = xa_be_x64_emit([70, 9, 224], __th_1)
    __th_3 = xa_be_x64_emit([22, 9, 4], __th_2)
    __th_4 = xa_be_x64_emit([5, "ne", lskip], __th_3)
    __th_5 = xa_be_x64_emit([14, 9, 5, 16], __th_4)
    __th_6 = xa_be_x64_emit([71, 224, 9], __th_5)
    __th_7 = xa_be_x64_emit([0, lskip], __th_6)
    __th_8 = xa_be_x64_emit_prof_exit(fr, __th_7)
    __th_9 = xa_be_x64_emit_epilogue(fr, __th_8)
    return xa_be_x64_emit([21], __th_9)

# Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its x86-64 `rt_tail_guard` descriptor code (0..21), or nil.
def xa_be_x64_retguard_code(attrs):
    a = xa_air_v_get_attr(attrs, "ret-guard")
    if (a is None):
        return None
    else:
        k = tail(a)
        if al_equal(k, "any"):
            return 0
        elif al_equal(k, "fix"):
            return 1
        elif al_equal(k, "f64"):
            return 2
        elif (al_equal(k, "string") or al_equal(k, "str")):
            return 3
        elif (al_equal(k, "symbol") or al_equal(k, "sym")):
            return 4
        elif al_equal(k, "pair"):
            return 5
        elif al_equal(k, "list"):
            return 6
        elif al_equal(k, "vec"):
            return 7
        elif al_equal(k, "map"):
            return 8
        elif (al_equal(k, "closure") or al_equal(k, "clo") or al_equal(k, "fn")):
            return 9
        elif al_equal(k, "slice"):
            return 10
        elif al_equal(k, "pid"):
            return 11
        elif al_equal(k, "i64-vec"):
            return 12
        elif al_equal(k, "f64-vec"):
            return 13
        elif al_equal(k, "f32-vec"):
            return 14
        elif al_equal(k, "i32-vec"):
            return 15
        elif al_equal(k, "u8-vec"):
            return 16
        elif al_equal(k, "number"):
            return 17
        elif al_equal(k, "bigint"):
            return 18
        elif al_equal(k, "future"):
            return 19
        elif al_equal(k, "raw-f64-struct"):
            return 20
        elif al_equal(k, "raw-i64-struct"):
            return 21
        else:
            return None

# Lower tailcall.clo: inline tag-4/arity check + true tail jump (or rt_tail_guard) for matching closures,
# falling back to GC-staged rt_call_clo + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
def xa_be_x64_emit_tailcall_clo(args, attrs, air_fn, ctx, st):
    op_clo = head(args)
    cargs = tail(args)
    argc = xa_list_len(cargs)
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    data_map = al_at(ctx, 1)
    valtbl = xa_air_fn_valtbl(air_fn)
    tg = xa_be_x64_retguard_code(attrs)
    lslow_r = xa_be_x64_new_lbl(".Ltcslw_", st)
    lslow = head(lslow_r)
    st0 = tail(lslow_r)
    st1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    xa_be_x64_emit([5, "ne", lslow], __th_8)
                                                            )(xa_be_x64_emit([10, 11, argc], __th_7))
                                                    )(xa_be_x64_emit([2, 11, 11, 12], __th_6))
                                            )(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5))
                                    )(xa_be_x64_emit([5, "ne", lslow], __th_4))
                            )(xa_be_x64_emit([10, 11, 4], __th_3))
                    )(xa_be_x64_emit([31, 11, 7], __th_2))
            )(xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1))
    )(st0)
    clo_pair = (
        [cons("r10", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))]
        if al_eq(xa_air_v_op_tag(op_clo), sym("var"))
        else None
    )
    st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1)
    st3 = (
        st2
        if al_eq(xa_air_v_op_tag(op_clo), sym("var"))
        else xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2)
    )
    st4a = (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([2, 11, 10, 4], __th_3))(xa_be_x64_emit_epilogue(fr, __th_2))
            )(xa_be_x64_emit_prof_exit(fr, __th_1))
    )(st3)
    st4 = (
        xa_be_x64_emit([60, 11], st4a)
        if (tg is None)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([7, "rt_tail_guard"], __th_2)
                )(xa_be_x64_emit([4, 0, tg], __th_1))
        )(st4a)
    )
    st5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            xa_be_x64_scrub_stage_slots(argc, fr, __th_9)
                                                                    )(xa_be_x64_emit([9, "rt_call_clo"], __th_8))
                                                            )(xa_be_x64_emit([71, 224, 11], __th_7))
                                                    )(xa_be_x64_emit([4, 11, 0], __th_6))
                                            )(xa_be_x64_emit(([4, 2, 0] if al_num_eq(argc, 0) else [14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_5))
                                    )(xa_be_x64_emit([4, 6, argc], __th_4))
                            )(xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_3))
                    )(xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_2))
            )(xa_be_x64_emit([0, lslow], __th_1))
    )(st4)
    if (tg is None):
        return xa_be_x64_emit_mv_fwd_epilogue(fr, st5)
    else:
        __th_1 = st5
        __th_2 = xa_be_x64_emit([4, 11, tg], __th_1)
        __th_3 = xa_be_x64_emit([9, "rt_tail_guard_chk"], __th_2)
        __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_x64_emit_epilogue(fr, __th_4)
        return xa_be_x64_emit([21], __th_5)

# Lower a sparse `switch` terminator as a linear chain of compare-and-branch arm checks.
def xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st):
    if (arms is None):
        return xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st)
    else:
        arm = head(arms)
        key = xa_air_v_op_arg1(arm)
        bref = xa_air_v_op_arg2(arm)
        bname = xa_air_v_op_arg1(bref)
        dst_bid = (al_at(ctx, 7)).get(bname)
        dst_lbl = (al_at(ctx, 6)).get(dst_bid)
        fr = al_at(ctx, 4)
        loc_map = al_at(ctx, 2)
        vmap = al_at(ctx, 3)
        data_map = al_at(ctx, 1)
        key_op = ([sym("imm-sym"), key] if stringp(key) else ([sym("imm-i"), key] if al_truthy(scrut_val_p) else [sym("imm-i"), key]))
        sg = (
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_scrut), loc_map, vmap, fr))
            if al_eq(xa_air_v_op_tag(op_scrut), sym("var"))
            else -1
        )
        movs = xa_be_x64_bref_edge_movs(bref, air_fn, ctx)
        has_ec = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(bref)), lambda: pairp(movs))
        st_cmp = ((
            lambda kval:
                xa_be_x64_emit([10, sg, kval], st)
        )(((key * 8) if al_truthy(scrut_val_p) else key)) if ((sg >= 0) and
            numberp(key) and
            al_truthy((
                lambda kval:
                    (xa_be_x64_i32_fits(kval) if (not (kval is None)) else None)
            )((
                    ((key * 8) if al_truthy(xa_be_x64_fixnum_fits(key)) else None)
                    if al_truthy(scrut_val_p)
                    else key
                )))) else ((
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit([22, sg, 11], __th_2)
                )(xa_be_x64_load_const_reg(key_op, 11, scrut_val_p, data_map, __th_1))
        )(st) if (sg >= 0) else (
            lambda t0, tmp0:
                (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (lambda __th_5: xa_be_x64_emit([2, t0, 5, tmp0], __th_5))(xa_be_x64_emit([22, t0, 11], __th_4))
                                        )(xa_be_x64_load_const_reg(key_op, 11, scrut_val_p, data_map, __th_3))
                                )(xa_be_x64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2))
                        )(xa_be_x64_emit([3, 5, tmp0, t0], __th_1))
                )(st)
        )(xa_be_x64_pick_gpr_temp(None), xa_be_x64_fr_tmp0(fr))))
        if (not al_truthy(has_ec)):
            return xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, xa_be_x64_emit([5, "e", dst_lbl], st_cmp))
        else:
            lnxt_r = xa_be_x64_new_lbl(".Lswn_", st_cmp)
            lnxt = head(lnxt_r)
            st2 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (lambda __th_4: xa_be_x64_emit([0, lnxt], __th_4))(xa_be_x64_emit([7, dst_lbl], __th_3))
                            )(xa_be_x64_emit_edge_copies_movs(movs, bref, air_fn, ctx, __th_2))
                    )(xa_be_x64_emit([5, "ne", lnxt], __th_1))
            )(tail(lnxt_r))
            return xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, st2)

# Assign unique jump-table trampoline labels for each distinct switch key (keeping first arm on duplicates).
def xa_be_x64_jtbl_prep_arms(src_bid, arms, kmap, tramps, ctx, st):
    if (arms is None):
        return [kmap, reverse(tramps), st]
    else:
        arm = head(arms)
        key = xa_air_v_op_arg1(arm)
        bref = xa_air_v_op_arg2(arm)
        if (key in kmap):
            return xa_be_x64_jtbl_prep_arms(src_bid, tail(arms), kmap, tramps, ctx, st)
        else:
            bname = xa_air_v_op_arg1(bref)
            dst_bid = (al_at(ctx, 7)).get(bname)
            dst_lbl = (al_at(ctx, 6)).get(dst_bid)
            lp = xa_be_x64_new_data_lbl("xjta_", st)
            tlbl = head(lp)
            return xa_be_x64_jtbl_prep_arms(src_bid, tail(arms), map_put(kmap, key, tlbl), cons([tlbl, bref, dst_lbl], tramps), ctx, tail(lp))

# Emit contiguous 8-byte label relocation entries in .data for a dense switch jump table.
def xa_be_x64_emit_jtbl_data(cur, lim, kmap, def_target, cm):
    if (cur >= lim):
        return cm
    else:
        hit = kmap.get(cur)
        return xa_be_x64_emit_jtbl_data((cur + 1), lim, kmap, def_target, xa_cmod_emit_data([47, (def_target if (hit is None) else hit)], cm))

# Emit per-arm jump-table landing pads that execute SSA edge copies before jumping to the target block.
def xa_be_x64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, st):
    if (tramps is None):
        return st
    else:
        tr = head(tramps)
        tlbl = nth(0, tr)
        bref = nth(1, tr)
        dst_lbl = nth(2, tr)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([7, dst_lbl], __th_3)
                        )(xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, __th_2))
                )(xa_be_x64_emit([0, tlbl], __th_1))
        )(st)
        return xa_be_x64_emit_jtbl_tramps(src_bid, tail(tramps), air_fn, ctx, st1)

# Lower a dense integer `switch` into an O(1) bounds-checked jump table (handling fixnum tag check/untag
# for val scrutinees, indirect `jmp r11`, and safe temp restoration on both arm and default paths).
def xa_be_x64_emit_switch_jtbl(src_bid, info, next_bid, air_fn, ctx, st):
    op_scrut = nth(0, info)
    scrut_val_p = nth(1, info)
    mn = nth(2, info)
    span = nth(3, info)
    arms = nth(4, info)
    def_bref = nth(5, info)
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    data_map = al_at(ctx, 1)
    bmap = al_at(ctx, 7)
    blk_lbl_map = al_at(ctx, 6)
    dl_r = xa_be_x64_new_lbl(".Lswdr_", st)
    def_entry = head(dl_r)
    dt_r = xa_be_x64_new_data_lbl("xjtd_", tail(dl_r))
    def_target = head(dt_r)
    pr = xa_be_x64_jtbl_prep_arms(src_bid, arms, {}, None, ctx, tail(dt_r))
    kmap = nth(0, pr)
    tramps = nth(1, pr)
    st1 = nth(2, pr)
    jlp = xa_be_x64_new_data_lbl("xjtbl_", st1)
    jtbl_lbl = head(jlp)
    st2 = tail(jlp)
    cm1 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            xa_be_x64_emit_jtbl_data(mn, (mn + span), kmap, def_target, __th_3)
                    )(xa_cmod_emit_data([0, jtbl_lbl], __th_2))
            )(xa_cmod_emit_data([50], __th_1))
    )(nth(2, st2))
    st3 = [nth(0, st2), nth(1, st2), cm1]
    sg = (
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_scrut), loc_map, vmap, fr))
        if al_eq(xa_air_v_op_tag(op_scrut), sym("var"))
        else -1
    )
    if (al_num_eq(mn, 0) and
        (not al_truthy(scrut_val_p)) and
        (sg >= 0) and
        (not al_num_eq(sg, 11)) and
        (not al_num_eq((sg & 7), 4))):
        st4 = (
            st3
            if al_truthy(xa_be_x64_switch_masked_p(air_fn, src_bid, xa_air_v_op_arg1(op_scrut), span))
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit([5, "ae", def_target], __th_2)
                    )(xa_be_x64_emit([10, sg, span], __th_1))
            )(st3)
        )
        __th_1 = st4
        __th_2 = xa_be_x64_emit([15, 11, jtbl_lbl], __th_1)
        __th_3 = xa_be_x64_emit([44, 11, 11, sg], __th_2)
        __th_4 = xa_be_x64_emit([60, 11], __th_3)
        __th_5 = xa_be_x64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, __th_4)
        __th_6 = xa_be_x64_emit([0, def_target], __th_5)
        return xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, __th_6)
    else:
        return xa_be_x64_emit_switch_jtbl_tmp(src_bid, op_scrut, scrut_val_p, mn, span, def_bref, def_entry, def_target, jtbl_lbl, tramps, next_bid, air_fn, ctx, st3)

# General jump-table dispatch: loads the scrutinee into a saved temp, untags/rebases it, bounds-checks against the
# span and restores the temp on both the table and default paths.
def xa_be_x64_emit_switch_jtbl_tmp(src_bid, op_scrut, scrut_val_p, mn, span, def_bref, def_entry, def_target, jtbl_lbl, tramps, next_bid, air_fn, ctx, st3):
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    data_map = al_at(ctx, 1)
    t0 = xa_be_x64_pick_gpr_temp(None)
    tmp0 = xa_be_x64_fr_tmp0(fr)
    st4 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_x64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2)
            )(xa_be_x64_emit([3, 5, tmp0, t0], __th_1))
    )(st3)
    st5 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_be_x64_emit([36, t0, 3], __th_3)
                        )(xa_be_x64_emit([5, "ne", def_entry], __th_2))
                )(xa_be_x64_emit([13, t0, 7], __th_1))
        )(st4)
        if al_truthy(scrut_val_p)
        else st4
    )
    st6 = (st5 if al_num_eq(mn, 0) else (xa_be_x64_emit([12, t0, mn], st5) if al_truthy(xa_be_x64_i32_fits(mn)) else (
        lambda __th_1:
            (lambda __th_2: xa_be_x64_emit([24, t0, 11], __th_2))(xa_be_x64_emit([4, 11, mn], __th_1))
    )(st5)))
    st7 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (
                                                lambda __th_6:
                                                    (
                                                        lambda __th_7:
                                                            (
                                                                lambda __th_8:
                                                                    (
                                                                        lambda __th_9:
                                                                            (
                                                                                lambda __th_10:
                                                                                    xa_be_x64_emit([0, def_target], __th_10)
                                                                            )(xa_be_x64_emit([2, t0, 5, tmp0], __th_9))
                                                                    )(xa_be_x64_emit([0, def_entry], __th_8))
                                                            )(xa_be_x64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, __th_7))
                                                    )(xa_be_x64_emit([60, 11], __th_6))
                                            )(xa_be_x64_emit([2, t0, 5, tmp0], __th_5))
                                    )(xa_be_x64_emit([44, 11, 11, t0], __th_4))
                            )(xa_be_x64_emit([15, 11, jtbl_lbl], __th_3))
                    )(xa_be_x64_emit([5, "ae", def_entry], __th_2))
            )(xa_be_x64_emit([10, t0, span], __th_1))
    )(st6)
    return xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st7)

# True when switch scrutinee `nm` is defined in block `bid` by `l.and` with a constant mask in [0, span), so the
# table index is always in range and its bounds check is redundant.
def xa_be_x64_switch_masked_p(air_fn, bid, nm, span):
    insts = xa_air_blk_insts(xa_air_v_blk_at(xa_air_fn_blocks(air_fn), bid))
    return xa_be_x64_switch_masked_loop(insts, al_wrap((xa_air_v_ninsts(insts) - 1)), nm, span)

# Scans a block backwards for the definition of `nm` (see xa-be-x64-switch-masked-p). Narrow results are kept
# sign-extended in their 64-bit register, so the mask must also clear the type's sign bit (i8 needs a mask below
# 128; i16/i32/i64 are covered by span <= 256); other result types never qualify.
def xa_be_x64_switch_masked_loop(insts, i, nm, span):
    if (i < 0):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        dsts = xa_air_inst_dsts(ins)
        if (pairp(dsts) and al_equal(xa_air_v_dst_name(head(dsts)), nm)):
            args = xa_air_inst_args(ins)
            a1 = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
            m = (xa_air_v_op_arg1(a1) if (pairp(a1) and al_eq(xa_air_v_op_tag(a1), sym("imm-i"))) else None)
            dty = str(xa_air_v_dst_type(head(dsts)))
            lim = (span if (al_equal(dty, "i64") or al_equal(dty, "i32") or al_equal(dty, "i16")) else ((span if (span < 128) else 128) if al_equal(dty, "i8") else 0))
            return (
                al_equal(str(xa_air_inst_op(ins)), "l.and") and
                (numberp(m) and (al_bool((m >= 0)) and al_bool((m < lim))))
            )
        else:
            return xa_be_x64_switch_masked_loop(insts, al_wrap((i - 1)), nm, span)

# Return the logical inverse of an x86-64 condition code (e.g. "e" <-> "ne", "l" <-> "ge").
def xa_be_x64_invert_cc(cc):
    if al_equal(cc, "e"):
        return "ne"
    elif al_equal(cc, "ne"):
        return "e"
    elif al_equal(cc, "l"):
        return "ge"
    elif al_equal(cc, "ge"):
        return "l"
    elif al_equal(cc, "le"):
        return "g"
    elif al_equal(cc, "g"):
        return "le"
    elif al_equal(cc, "b"):
        return "ae"
    elif al_equal(cc, "ae"):
        return "b"
    elif al_equal(cc, "be"):
        return "a"
    elif al_equal(cc, "a"):
        return "be"
    elif al_equal(cc, "o"):
        return "no"
    elif al_equal(cc, "no"):
        return "o"
    elif al_equal(cc, "s"):
        return "ns"
    elif al_equal(cc, "ns"):
        return "s"
    else:
        raise RuntimeError(("x64: cannot invert condition code " + str(cc)))

# Emit a conditional branch from live RFLAGS with fallthrough optimization and minimal edge-copy blocks.
def xa_be_x64_emit_cc_br(cc, bid, tbref0, fbref0, next_bid, air_fn, ctx, st):
    blk_lbl_map = al_at(ctx, 6)
    bmap = al_at(ctx, 7)
    bjoin_m = al_at(ctx, 9)
    tbref = (tbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(tbref0, bjoin_m, 6))
    fbref = (fbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(fbref0, bjoin_m, 6))
    tbid = bmap.get(xa_air_v_op_arg1(tbref))
    fbid = bmap.get(xa_air_v_op_arg1(fbref))
    tlbl = blk_lbl_map.get(tbid)
    flbl = blk_lbl_map.get(fbid)
    tmovs = xa_be_x64_bref_edge_movs(tbref, air_fn, ctx)
    fmovs = xa_be_x64_bref_edge_movs(fbref, air_fn, ctx)
    tec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(tbref)), lambda: pairp(tmovs))
    fec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(fbref)), lambda: pairp(fmovs))
    inv_cc = xa_be_x64_invert_cc(cc)
    if ((not al_truthy(tec_p)) and (not al_truthy(fec_p))):
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return xa_be_x64_emit([5, cc, tlbl], st)
        elif ((not (next_bid is None)) and al_num_eq(tbid, next_bid)):
            return xa_be_x64_emit([5, inv_cc, flbl], st)
        else:
            __th_1 = st
            __th_2 = xa_be_x64_emit([5, cc, tlbl], __th_1)
            return xa_be_x64_emit([7, flbl], __th_2)
    elif (al_truthy(tec_p) and (not al_truthy(fec_p))):
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)
                )(xa_be_x64_emit([5, inv_cc, flbl], __th_1))
        )(st)
        if ((not (next_bid is None)) and al_num_eq(tbid, next_bid)):
            return st1
        else:
            return xa_be_x64_emit([7, tlbl], st1)
    elif ((not al_truthy(tec_p)) and al_truthy(fec_p)):
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2)
                )(xa_be_x64_emit([5, cc, tlbl], __th_1))
        )(st)
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return st1
        else:
            return xa_be_x64_emit([7, flbl], st1)
    else:
        lf_r = xa_be_x64_new_lbl(".Lbrf_", st)
        lf = head(lf_r)
        st1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_5)
                                        )(xa_be_x64_emit([0, lf], __th_4))
                                )(xa_be_x64_emit([7, tlbl], __th_3))
                        )(xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2))
                )(xa_be_x64_emit([5, inv_cc, lf], __th_1))
        )(tail(lf_r))
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return st1
        else:
            return xa_be_x64_emit([7, flbl], st1)

# Emit the 2-branch RFLAGS sequence required for compound IEEE-754 predicates (oeq, une, ord, uno) after ucomisd.
def xa_be_x64_emit_fcmp2_br(pred, bid, tbref0, fbref0, next_bid, air_fn, ctx, st):
    blk_lbl_map = al_at(ctx, 6)
    bmap = al_at(ctx, 7)
    bjoin_m = al_at(ctx, 9)
    tbref = (tbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(tbref0, bjoin_m, 6))
    fbref = (fbref0 if (bjoin_m is None) else xa_be_x64_resolve_bref(fbref0, bjoin_m, 6))
    tbid = bmap.get(xa_air_v_op_arg1(tbref))
    fbid = bmap.get(xa_air_v_op_arg1(fbref))
    tlbl = blk_lbl_map.get(tbid)
    flbl = blk_lbl_map.get(fbid)
    tmovs = xa_be_x64_bref_edge_movs(tbref, air_fn, ctx)
    fmovs = xa_be_x64_bref_edge_movs(fbref, air_fn, ctx)
    tec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(tbref)), lambda: pairp(tmovs))
    fec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(fbref)), lambda: pairp(fmovs))
    tr_r = (xa_be_x64_new_lbl(".Lft_", st) if al_truthy(tec_p) else cons(tlbl, st))
    t_edge = head(tr_r)
    fr_r = (xa_be_x64_new_lbl(".Lff_", tail(tr_r)) if al_truthy(fec_p) else cons(flbl, tail(tr_r)))
    f_edge = head(fr_r)
    s0 = tail(fr_r)
    s1 = ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "e", t_edge], __th_2))
            )(xa_be_x64_emit([5, "b", f_edge], __th_1))
    )(s0) if (al_equal(pred, "oeq") or al_equal(pred, "eq")) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "b", t_edge], __th_2))
            )(xa_be_x64_emit([5, "ne", t_edge], __th_1))
    )(s0) if (al_equal(pred, "une") or al_equal(pred, "ne")) else ((
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "ae", t_edge], __th_2))
            )(xa_be_x64_emit([5, "ne", t_edge], __th_1))
    )(s0) if al_equal(pred, "ord") else (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_be_x64_emit([7, f_edge], __th_3))(xa_be_x64_emit([5, "b", t_edge], __th_2))
            )(xa_be_x64_emit([5, "ne", f_edge], __th_1))
    )(s0))))
    s2 = (
        (
            lambda st1:
                (
                    st1
                    if ((not (next_bid is None)) and al_num_eq(tbid, next_bid) and (not al_truthy(fec_p)))
                    else xa_be_x64_emit([7, tlbl], st1)
                )
        )((
                lambda __th_1:
                    (
                        lambda __th_2:
                            xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)
                    )(xa_be_x64_emit([0, t_edge], __th_1))
            )(s1))
        if al_truthy(tec_p)
        else s1
    )
    if al_truthy(fec_p):
        st2 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2)
                )(xa_be_x64_emit([0, f_edge], __th_1))
        )(s2)
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return st2
        else:
            return xa_be_x64_emit([7, flbl], st2)
    else:
        return s2

# Worklist-based traversal counting vreg occurrences across operands, block refs, and switch arms.
def xa_be_x64_count_ops_wl(wl, m):
    if (wl is None):
        return m
    else:
        op = head(wl)
        rest = tail(wl)
        tag = xa_air_v_op_tag(op)
        if al_eq(tag, sym("var")):
            vn = xa_air_v_op_arg1(op)
            c = m.get(vn)
            return xa_be_x64_count_ops_wl(rest, map_put(m, vn, (1 if (c is None) else al_wrap((c + 1)))))
        elif al_eq(tag, sym("blk-ref")):
            return xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(op), rest), m)
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(op)
            return xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(bref), rest), m)
        else:
            return xa_be_x64_count_ops_wl(rest, m)

# Accumulate vreg use counts across all instructions in a block.
def xa_be_x64_count_insts_uses(insts, i, n, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        return xa_be_x64_count_insts_uses(insts, al_wrap((i + 1)), n, xa_be_x64_count_ops_wl(xa_air_inst_args(ins), m))

# Compute per-vreg use counts across a whole function to identify single-use compare/ovf flags for branch fusion.
def xa_be_x64_count_fn_uses_blks(blks, i, n, m):
    if (i >= n):
        return m
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        m1 = xa_be_x64_count_insts_uses(insts, 0, xa_air_v_ninsts(insts), m)
        tm = xa_air_blk_term(blk)
        m2 = (m1 if (tm is None) else xa_be_x64_count_ops_wl(xa_air_term_args(tm), m1))
        return xa_be_x64_count_fn_uses_blks(blks, al_wrap((i + 1)), n, m2)

def xa_be_x64_bref_var_count_loop(cname, ops, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        return xa_be_x64_bref_var_count_loop(cname, tail(ops), (
            al_wrap((acc + 1))
            if (al_eq(xa_air_v_op_tag(op), sym("var")) and al_equal(xa_air_v_op_arg1(op), cname))
            else acc
        ))

def xa_be_x64_bref_subst_safe_loop(cname, bparams, ops):
    if ((bparams is None) or (ops is None)):
        return True
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and
        al_equal(xa_air_v_op_arg1(head(ops)), cname) and
        al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(head(bparams)), "val"))):
        return None
    else:
        return xa_be_x64_bref_subst_safe_loop(cname, tail(bparams), tail(ops))

def xa_be_x64_bref_subst_safe_p(cname, bref, air_fn, bmap):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return True
    else:
        dst_bid = bmap.get(bname)
        dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
        return xa_be_x64_bref_subst_safe_loop(cname, xa_air_blk_params(dblk), bargs)

def xa_be_x64_bref_subst_args(cname, imm_val, ops, acc):
    if (ops is None):
        return reverse(acc)
    else:
        op = head(ops)
        return xa_be_x64_bref_subst_args(cname, imm_val, tail(ops), cons(
            (
                [sym("imm-i"), imm_val]
                if (al_eq(xa_air_v_op_tag(op), sym("var")) and al_equal(xa_air_v_op_arg1(op), cname))
                else op
            ),
            acc
        ))

def xa_be_x64_bref_subst(cname, imm_val, bref):
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return bref
    else:
        return [sym("blk-ref"), xa_air_v_op_arg1(bref), xa_be_x64_bref_subst_args(cname, imm_val, bargs, None)]

# Check if (l.and ...) + (l.eq/l.ne t 0) can fuse into a single x86 test + jcc
def xa_be_x64_and_test_info(prev_ins, last_ins, use_cnt_m, loc_map, vmap, fr):
    lop0 = xa_air_inst_op(last_ins)
    lop = (lop0 if stringp(lop0) else str(lop0))
    if (not (al_equal(lop, "l.eq") or al_equal(lop, "l.ne"))):
        return None
    else:
        largs = xa_air_inst_args(last_ins)
        la0 = nth(0, largs)
        la1 = nth(1, largs)
        tname = (xa_air_v_op_arg1(la0) if (al_eq(xa_air_v_op_tag(la0), sym("var")) and
            al_eq(xa_air_v_op_tag(la1), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(la1), 0)) else (xa_air_v_op_arg1(la1) if (al_eq(xa_air_v_op_tag(la1), sym("var")) and
            al_eq(xa_air_v_op_tag(la0), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(la0), 0)) else None))
        pop0 = xa_air_inst_op(prev_ins)
        pop = (pop0 if stringp(pop0) else str(pop0))
        if ((tname is None) or (not al_equal(use_cnt_m.get(tname), 1)) or (not al_equal(pop, "l.and"))):
            return None
        else:
            pdsts = xa_air_inst_dsts(prev_ins)
            if (not (pairp(pdsts) and
                (tail(pdsts) is None) and
                al_equal(xa_air_v_dst_name(head(pdsts)), tname) and
                al_truthy(xa_be_x64_w64_p(str(xa_air_v_dst_type(head(pdsts))))))):
                return None
            else:
                pargs = xa_air_inst_args(prev_ins)
                p0 = nth(0, pargs)
                p1 = nth(1, pargs)
                cc = ("e" if al_equal(lop, "l.eq") else "ne")
                if (al_eq(xa_air_v_op_tag(p1), sym("imm-i")) and
                    al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(p1)))):
                    return [sym("imm"), cc, p0, xa_air_v_op_arg1(p1)]
                elif (al_eq(xa_air_v_op_tag(p0), sym("imm-i")) and
                    al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(p0)))):
                    return [sym("imm"), cc, p1, xa_air_v_op_arg1(p0)]
                elif (al_eq(xa_air_v_op_tag(p0), sym("var")) and al_eq(xa_air_v_op_tag(p1), sym("var"))):
                    g0 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(p0), loc_map, vmap, fr))
                    g1 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(p1), loc_map, vmap, fr))
                    if ((g0 >= 0) and (g1 >= 0)):
                        return [sym("rr"), cc, g0, g1]
                    else:
                        return None
                else:
                    return None

# Returns 0 (not fusible), 1 (1-insn cmp/fcmp/ovf+br), or 2 (2-insn l.and + l.eq/ne 0 + br)
# When from-bjoin-p is true, tbref/fbref came from a bool-join block J (not exclusively this block),
# so edge-arg substitution is disallowed and uc == 1 is required strictly.
def xa_be_x64_fusible_br_kind(insts, ni, term, use_cnt_m, air_fn, ctx, from_bjoin_p):
    if ((ni <= 0) or
        (term is None) or
        al_truthy((
            lambda top:
                al_bool((not al_equal((top if stringp(top) else str(top)), "br")))
        )(xa_air_term_op(term)))):
        return 0
    else:
        targs = xa_air_term_args(term)
        if ((targs is None) or (not al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
            return 0
        else:
            cname = xa_air_v_op_arg1(head(targs))
            uc = use_cnt_m.get(cname)
            tbref = nth(1, targs)
            fbref = nth(2, targs)
            nt_uses = (
                0
                if al_truthy(from_bjoin_p)
                else xa_be_x64_bref_var_count_loop(cname, xa_air_v_op_arg2(tbref), 0)
            )
            nf_uses = (
                0
                if al_truthy(from_bjoin_p)
                else xa_be_x64_bref_var_count_loop(cname, xa_air_v_op_arg2(fbref), 0)
            )
            n_edge = al_wrap((nt_uses + nf_uses))
            if ((uc is None) or (not al_num_eq(uc, al_wrap((1 + n_edge))))):
                return 0
            elif ((n_edge > 0) and
                ((not al_truthy(xa_be_x64_bref_subst_safe_p(cname, tbref, air_fn, al_at(ctx, 7)))) or
                    (not al_truthy(xa_be_x64_bref_subst_safe_p(cname, fbref, air_fn, al_at(ctx, 7)))))):
                return 0
            else:
                last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
                lop0 = xa_air_inst_op(last_ins)
                lop = (lop0 if stringp(lop0) else str(lop0))
                ldsts = xa_air_inst_dsts(last_ins)
                if (al_truthy(xa_be_x64_cmp_op_p(lop)) or al_equal(lop, "l.fcmp")):
                    if (pairp(ldsts) and (tail(ldsts) is None) and al_equal(xa_air_v_dst_name(head(ldsts)), cname)):
                        if ((ni >= 2) and
                            (not (xa_be_x64_and_test_info(xa_air_v_inst_at(insts, al_wrap((ni - 2))), last_ins, use_cnt_m, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4)) is None))):
                            return 2
                        else:
                            return 1
                    else:
                        return 0
                elif (al_equal(lop, "l.add.ovf") or
                    al_equal(lop, "l.sub.ovf") or
                    al_equal(lop, "l.mul.ovf") or
                    al_equal(lop, "l.add.c") or
                    al_equal(lop, "l.sub.c")):
                    if (pairp(ldsts) and pairp(tail(ldsts)) and al_equal(xa_air_v_dst_name(nth(1, ldsts)), cname)):
                        return 1
                    else:
                        return 0
                else:
                    return 0

# Check if a block's `br` consumes a single-use flag produced by the immediately preceding cmp/fcmp/ovf op.
def xa_be_x64_fusible_br_p(insts, ni, term, use_cnt_m):
    if ((ni <= 0) or
        (term is None) or
        al_truthy((
            lambda top:
                al_bool((not al_equal((top if stringp(top) else str(top)), "br")))
        )(xa_air_term_op(term)))):
        return None
    else:
        targs = xa_air_term_args(term)
        if ((targs is None) or (not al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
            return None
        else:
            cname = xa_air_v_op_arg1(head(targs))
            uc = use_cnt_m.get(cname)
            if ((uc is None) or (not al_num_eq(uc, 1))):
                return None
            else:
                last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
                lop0 = xa_air_inst_op(last_ins)
                lop = (lop0 if stringp(lop0) else str(lop0))
                ldsts = xa_air_inst_dsts(last_ins)
                if (al_truthy(xa_be_x64_cmp_op_p(lop)) or al_equal(lop, "l.fcmp")):
                    return (
                        pairp(ldsts) and
                        (al_bool((tail(ldsts) is None)) and al_equal(xa_air_v_dst_name(head(ldsts)), cname))
                    )
                elif (al_equal(lop, "l.add.ovf") or
                    al_equal(lop, "l.sub.ovf") or
                    al_equal(lop, "l.mul.ovf") or
                    al_equal(lop, "l.add.c") or
                    al_equal(lop, "l.sub.c")):
                    return (pairp(ldsts) and (pairp(tail(ldsts)) and al_equal(xa_air_v_dst_name(nth(1, ldsts)), cname)))
                else:
                    return None

def xa_be_x64_lower_fused_and_br(bid, prev_ins, last_ins, term, next_bid, air_fn, ctx, st):
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs))
    data_map = al_at(ctx, 1)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    fr = al_at(ctx, 4)
    tinfo = xa_be_x64_and_test_info(prev_ins, last_ins, al_at(ctx, 8), loc_map, vmap, fr)
    kind = nth(0, tinfo)
    cc = nth(1, tinfo)
    st1 = (
        (
            lambda op_x:
                (
                    lambda mask:
                        (
                            lambda xg:
                                (
                                    xa_be_x64_emit([13, xg, mask], st)
                                    if (xg >= 0)
                                    else (
                                        lambda __th_1:
                                            (
                                                lambda __th_2:
                                                    xa_be_x64_emit([13, 11, mask], __th_2)
                                            )(xa_be_x64_load_op_gpr(op_x, 11, loc_map, vmap, fr, None, data_map, __th_1))
                                    )(st)
                                )
                        )((
                                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_x), loc_map, vmap, fr))
                                if al_eq(xa_air_v_op_tag(op_x), sym("var"))
                                else -1
                            ))
                )(nth(3, tinfo))
        )(nth(2, tinfo))
        if al_eq(kind, sym("imm"))
        else xa_be_x64_emit([28, nth(2, tinfo), nth(3, tinfo)], st)
    )
    return xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)

# Lower a fused compare/fcmp/ovf + `br` pair directly from RFLAGS without materializing a b1 boolean.
def xa_be_x64_lower_fused_br(bid, last_ins, term, next_bid, air_fn, ctx, st):
    lop0 = xa_air_inst_op(last_ins)
    lop = (lop0 if stringp(lop0) else str(lop0))
    largs = xa_air_inst_args(last_ins)
    ldsts = xa_air_inst_dsts(last_ins)
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs))
    data_map = al_at(ctx, 1)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    fr = al_at(ctx, 4)
    valtbl = xa_air_fn_valtbl(air_fn)
    if al_truthy(xa_be_x64_cmp_op_p(lop)):
        cc0 = xa_be_x64_cmp_op_cc(lop)
        cres = xa_be_x64_emit_cmp_flags_cc(cc0, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st)
        return xa_be_x64_emit_cc_br(head(cres), bid, tbref, fbref, next_bid, air_fn, ctx, tail(cres))
    elif al_equal(lop, "l.fcmp"):
        fres = xa_be_x64_emit_fcmp_flags(largs, valtbl, loc_map, vmap, fr, data_map, st)
        pred = head(fres)
        st1 = tail(fres)
        if (al_equal(pred, "oeq") or
            al_equal(pred, "eq") or
            al_equal(pred, "une") or
            al_equal(pred, "ne") or
            al_equal(pred, "ord") or
            al_equal(pred, "uno")):
            return xa_be_x64_emit_fcmp2_br(pred, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif al_equal(pred, "ueq"):
            return xa_be_x64_emit_cc_br("e", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif al_equal(pred, "one"):
            return xa_be_x64_emit_cc_br("ne", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif (al_equal(pred, "ult") or al_equal(pred, "ugt")):
            return xa_be_x64_emit_cc_br("b", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif (al_equal(pred, "ule") or al_equal(pred, "uge")):
            return xa_be_x64_emit_cc_br("be", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        elif (al_equal(pred, "ole") or al_equal(pred, "le") or al_equal(pred, "oge") or al_equal(pred, "ge")):
            return xa_be_x64_emit_cc_br("ae", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        else:
            return xa_be_x64_emit_cc_br("a", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
    else:
        d0_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(head(ldsts)), loc_map, vmap, fr)
        rr_op = (23 if (al_equal(lop, "l.add.ovf") or al_equal(lop, "l.add.c")) else (24 if (al_equal(lop, "l.sub.ovf") or al_equal(lop, "l.sub.c")) else 37))
        cc = ("b" if (al_equal(lop, "l.add.c") or al_equal(lop, "l.sub.c")) else "o")
        st1 = xa_be_x64_emit_alu_ovf_core(rr_op, cc, d0_xloc, None, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st)
        return xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)

# Emit an x86-64 inline trap call, establishing an rbp frame first when frameless so backtraces include the leaf.
def xa_be_x64_emit_trap_call(lbl, fr, st):
    st1 = (
        (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_emit([1, 5, 4], __th_2))(xa_be_x64_emit([18, 5], __th_1))
        )(st)
        if al_truthy(xa_be_x64_fr_frameless_p(fr))
        else st
    )
    __th_1 = st1
    __th_2 = xa_be_x64_emit([9, lbl], __th_1)
    return xa_be_x64_emit([75], __th_2)

# Emit a cold-path x86-64 trap call with a minimal rbp frame when frameless so backtraces preserve the trapping leaf.
def xa_be_x64_emit_trap_call_cold(lbl, fr, st):
    st1 = (
        (
            lambda __th_1:
                (lambda __th_2: xa_be_x64_emit_cold([1, 5, 4], __th_2))(xa_be_x64_emit_cold([18, 5], __th_1))
        )(st)
        if al_truthy(xa_be_x64_fr_frameless_p(fr))
        else st
    )
    __th_1 = st1
    __th_2 = xa_be_x64_emit_cold([9, lbl], __th_1)
    return xa_be_x64_emit_cold([75], __th_2)

# Map an AIR trap kind (type, bounds, div0, arity, overflow, cap, stack, fuel, oom, etc.) to its runtime trap symbol.
def xa_be_x64_trap_label(kind):
    if al_equal(kind, "type"):
        return "rt_err_type"
    elif al_equal(kind, "pair"):
        return "rt_err_pair"
    elif al_equal(kind, "int"):
        return "rt_err_not_num"
    elif al_equal(kind, "i64"):
        return "rt_err_i64_val"
    elif al_equal(kind, "bounds"):
        return "rt_prim_oob"
    elif al_equal(kind, "div0"):
        return "rt_div_zero"
    elif al_equal(kind, "arity"):
        return "rt_err_arity"
    elif al_equal(kind, "overflow"):
        return "rt_err_i64raw_ovf"
    elif al_equal(kind, "cap"):
        return "rt_sb_cap_err"
    elif al_equal(kind, "stack"):
        return "rt_sb_stack_err"
    elif al_equal(kind, "fuel"):
        return "rt_sandbox_fuel_err"
    elif al_equal(kind, "oom"):
        return "rt_gc_oom"
    else:
        return "rt_err_type"

# Lower all AIR block terminators (jump, br, switch, ret, tailcall/*, h.catch-ret with arena unwind, trap, unreachable).
def xa_be_x64_lower_term(bid, term, next_bid, air_fn, ctx, st):
    if (term is None):
        return st
    else:
        op0 = xa_air_term_op(term)
        opstr = (op0 if stringp(op0) else str(op0))
        args = xa_air_term_args(term)
        fn_lbl_map = al_at(ctx, 0)
        data_map = al_at(ctx, 1)
        loc_map = al_at(ctx, 2)
        vmap = al_at(ctx, 3)
        fr = al_at(ctx, 4)
        ra_res = al_at(ctx, 5)
        blk_lbl_map = al_at(ctx, 6)
        bmap = al_at(ctx, 7)
        valtbl = xa_air_fn_valtbl(air_fn)
        pcs = xa_air_ra_res_parcopies(ra_res)
        if al_equal(opstr, "jump"):
            return xa_be_x64_emit_jump_to_bref(bid, head(args), next_bid, air_fn, ctx, st)
        elif al_equal(opstr, "br"):
            op_c = nth(0, args)
            tbref = nth(1, args)
            fbref = nth(2, args)
            cg = (
                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr))
                if al_eq(xa_air_v_op_tag(op_c), sym("var"))
                else -1
            )
            st_tst = (
                xa_be_x64_emit([28, cg, cg], st)
                if (cg >= 0)
                else (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                xa_be_x64_emit([28, 11, 11], __th_2)
                        )(xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1))
                )(st)
            )
            return xa_be_x64_emit_cc_br("ne", bid, tbref, fbref, next_bid, air_fn, ctx, st_tst)
        elif al_equal(opstr, "switch"):
            jinfo = xa_be_x64_switch_jtbl_info(args, valtbl)
            if (not (jinfo is None)):
                return xa_be_x64_emit_switch_jtbl(bid, jinfo, next_bid, air_fn, ctx, st)
            else:
                op_scrut = head(args)
                sty = xa_air_v_op_type(op_scrut, valtbl)
                scrut_val_p = xa_air_v_type_is_p(sty, "val")
                rev_rest = reverse(tail(args))
                def_bref = head(rev_rest)
                arms = reverse(tail(rev_rest))
                return xa_be_x64_emit_switch_arms(bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st)
        elif al_equal(opstr, "ret"):
            return xa_be_x64_emit_ret(args, air_fn, ctx, st)
        elif (al_equal(opstr, "tailcall") or al_equal(opstr, "tailcall.u")):
            cname = xa_air_v_callee_name(args)
            flbl = xa_be_x64_fn_lbl(cname, fn_lbl_map)
            tg = xa_be_x64_retguard_code(xa_air_term_attrs(term))
            st1 = (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (lambda __th_3: xa_be_x64_emit_epilogue(fr, __th_3))(xa_be_x64_emit_prof_exit(fr, __th_2))
                    )(xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1))
            )(st)
            if (tg is None):
                return xa_be_x64_emit([7, flbl], st1)
            else:
                __th_1 = st1
                __th_2 = xa_be_x64_emit([15, 11, flbl], __th_1)
                __th_3 = xa_be_x64_emit([4, 0, tg], __th_2)
                return xa_be_x64_emit([7, "rt_tail_guard"], __th_3)
        elif al_equal(opstr, "tailcall.clo"):
            return xa_be_x64_emit_tailcall_clo(args, xa_air_term_attrs(term), air_fn, ctx, st)
        elif al_equal(opstr, "tailcall.rt"):
            rt_name = xa_air_v_callee_name(args)
            cargs = tail(args)
            var_p = xa_be_x64_rt_variadic_p(rt_name)
            tg = xa_be_x64_retguard_code(xa_air_term_attrs(term))
            if al_truthy(var_p):
                argc = xa_list_len(cargs)
                st1 = (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (
                                    lambda __th_3:
                                        (
                                            lambda __th_4:
                                                (
                                                    lambda __th_5:
                                                        (
                                                            lambda __th_6:
                                                                xa_be_x64_scrub_stage_slots(argc, fr, __th_6)
                                                        )(xa_be_x64_emit([9, rt_name], __th_5))
                                                )(xa_be_x64_emit([150, 224, 0], __th_4))
                                        )(xa_be_x64_emit(([4, 6, 0] if al_num_eq(argc, 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_3))
                                )(xa_be_x64_emit([4, 7, argc], __th_2))
                        )(xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_1))
                )(st)
                if (tg is None):
                    return xa_be_x64_emit_mv_fwd_epilogue(fr, st1)
                else:
                    __th_1 = st1
                    __th_2 = xa_be_x64_emit([4, 11, tg], __th_1)
                    __th_3 = xa_be_x64_emit([9, "rt_tail_guard_chk"], __th_2)
                    __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3)
                    __th_5 = xa_be_x64_emit_epilogue(fr, __th_4)
                    return xa_be_x64_emit([21], __th_5)
            else:
                st1 = (
                    lambda __th_1:
                        (
                            lambda __th_2:
                                (lambda __th_3: xa_be_x64_emit_epilogue(fr, __th_3))(xa_be_x64_emit_prof_exit(fr, __th_2))
                        )(xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1))
                )(st)
                if (tg is None):
                    return xa_be_x64_emit([7, rt_name], st1)
                else:
                    __th_1 = st1
                    __th_2 = xa_be_x64_emit([15, 11, rt_name], __th_1)
                    __th_3 = xa_be_x64_emit([4, 0, tg], __th_2)
                    return xa_be_x64_emit([7, "rt_tail_guard"], __th_3)
        elif al_equal(opstr, "h.catch-ret"):
            m = xa_list_len(args)
            if al_num_eq(m, 0):
                __th_1 = st
                __th_2 = xa_be_x64_emit([150, 224, 0], __th_1)
                __th_3 = xa_be_x64_emit([4, 7, 7], __th_2)
                return xa_be_x64_emit([7, "rt_unwind_return"], __th_3)
            elif al_num_eq(m, 1):
                __th_1 = st
                __th_2 = xa_be_x64_emit([150, 224, 0], __th_1)
                __th_3 = xa_be_x64_load_op_gpr(head(args), 7, loc_map, vmap, fr, True, data_map, __th_2)
                return xa_be_x64_emit([7, "rt_unwind_return"], __th_3)
            else:
                lnoa_r = xa_be_x64_new_lbl(".Lcrna_", st)
                lnoa = head(lnoa_r)
                st1 = xa_be_x64_store_mv_extra(args, 0, True, loc_map, vmap, fr, data_map, tail(lnoa_r))
                mv_pairs = xa_be_x64_mv_reg_pairs_typed(args, ["rdi", "rdx", "rcx", "r8"], True, loc_map, vmap, None, None)
                movs = (None if (head(mv_pairs) is None) else xa_air_ra_resolve_parcopy(head(mv_pairs), "r11"))
                __th_1 = (
                    raise_err(("catch-ret parcopy err: " + nth(1, movs)))
                    if (pairp(movs) and al_eq(head(movs), sym("err")))
                    else xa_be_x64_emit_parcopy_movs(movs, fr, st1)
                )
                __th_2 = xa_be_x64_load_imm_typed_args(tail(mv_pairs), loc_map, vmap, fr, data_map, __th_1)
                __th_3 = xa_be_x64_emit([70, 9, 208], __th_2)
                __th_4 = xa_be_x64_emit([10, 9, 0], __th_3)
                __th_5 = xa_be_x64_emit([5, "e", "rt_unwind_return"], __th_4)
                __th_6 = xa_be_x64_emit([70, 0, 65496], __th_5)
                __th_7 = xa_be_x64_emit([10, 0, 0], __th_6)
                __th_8 = xa_be_x64_emit([5, "e", lnoa], __th_7)
                __th_9 = xa_be_x64_emit([18, 7], __th_8)
                __th_10 = xa_be_x64_emit([18, 2], __th_9)
                __th_11 = xa_be_x64_emit([18, 1], __th_10)
                __th_12 = xa_be_x64_emit([18, 8], __th_11)
                __th_13 = xa_be_x64_emit([18, 9], __th_12)
                __th_14 = xa_be_x64_emit([1, 10, 4], __th_13)
                __th_15 = xa_be_x64_emit([31, 4, -16], __th_14)
                __th_16 = xa_be_x64_emit([18, 10], __th_15)
                __th_17 = xa_be_x64_emit([12, 4, 8], __th_16)
                __th_18 = xa_be_x64_emit([2, 7, 9, 8], __th_17)
                __th_19 = xa_be_x64_emit([1, 6, 9], __th_18)
                __th_20 = xa_be_x64_emit([9, "rt_arena_unwind_to"], __th_19)
                __th_21 = xa_be_x64_emit([11, 4, 8], __th_20)
                __th_22 = xa_be_x64_emit([19, 10], __th_21)
                __th_23 = xa_be_x64_emit([1, 4, 10], __th_22)
                __th_24 = xa_be_x64_emit([19, 9], __th_23)
                __th_25 = xa_be_x64_emit([19, 8], __th_24)
                __th_26 = xa_be_x64_emit([19, 1], __th_25)
                __th_27 = xa_be_x64_emit([19, 2], __th_26)
                __th_28 = xa_be_x64_emit([19, 7], __th_27)
                __th_29 = xa_be_x64_emit([0, lnoa], __th_28)
                __th_30 = xa_be_x64_emit([4, 11, m], __th_29)
                __th_31 = xa_be_x64_emit([71, 216, 11], __th_30)
                __th_32 = xa_be_x64_emit([2, 10, 9, 16], __th_31)
                __th_33 = xa_be_x64_emit([71, 224, 10], __th_32)
                __th_34 = xa_be_x64_emit([2, 10, 9, 0], __th_33)
                __th_35 = xa_be_x64_emit([71, 208, 10], __th_34)
                __th_36 = xa_be_x64_emit([2, 5, 9, 8], __th_35)
                __th_37 = xa_be_x64_emit([2, 4, 9, 16], __th_36)
                __th_38 = xa_be_x64_emit([2, 11, 9, 24], __th_37)
                __th_39 = xa_be_x64_emit([1, 0, 7], __th_38)
                return xa_be_x64_emit([60, 11], __th_39)
        elif al_equal(opstr, "trap"):
            kind = str(xa_air_v_op_arg1(head(args)))
            if al_equal(kind, "user"):
                targs = tail(args)
                argc = xa_list_len(targs)
                __th_1 = st
                __th_2 = xa_be_x64_stage_argv_loop(targs, 0, argc, fr, loc_map, vmap, data_map, __th_1)
                __th_3 = xa_be_x64_emit([4, 7, argc], __th_2)
                __th_4 = xa_be_x64_emit(([4, 6, 0] if al_num_eq(argc, 0) else [14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)]), __th_3)
                __th_5 = xa_be_x64_emit([9, "rt_b_error"], __th_4)
                __th_6 = xa_be_x64_scrub_stage_slots(argc, fr, __th_5)
                return xa_be_x64_emit_mv_fwd_epilogue(fr, __th_6)
            elif (al_equal(kind, "i64") and pairp(tail(args))):
                __th_1 = st
                __th_2 = xa_be_x64_load_op_gpr(nth(1, args), 7, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_x64_emit([1, 6, 7], __th_2)
                return xa_be_x64_emit_trap_call(xa_be_x64_trap_label(kind), fr, __th_3)
            else:
                return xa_be_x64_emit_trap_call(xa_be_x64_trap_label(kind), fr, st)
        elif al_equal(opstr, "unreachable"):
            return xa_be_x64_emit_trap_call("rt_err_type", fr, st)
        else:
            raise RuntimeError(("Unknown AIR terminator: " + opstr))

# Gather RA locations, resolved x64 operands, and liveness flags for a catch handler block's parameters.
def xa_be_x64_collect_handler_params(params, loc_map, vmap, fr, ra_acc, xl_acc, live_acc):
    if (params is None):
        return [reverse(ra_acc), reverse(xl_acc), reverse(live_acc)]
    else:
        pname = xa_air_v_param_name(head(params))
        vid = vmap.get(pname)
        live_p = al_bool((vid in xa_be_x64_fr_live_m(fr)))
        raloc = loc_map.get(vid)
        xloc = xa_be_x64_resolve_loc(raloc, fr)
        return xa_be_x64_collect_handler_params(tail(params), loc_map, vmap, fr, cons(raloc, ra_acc), cons(xloc, xl_acc), cons(live_p, live_acc))

# Emit catch-handler landing-pad prologue: restore callee-saved roots from the counted frame
# and receive single- or multi-value caught payloads while clearing the MV marker.
def xa_be_x64_emit_handler_entry(blk, ctx, st):
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    params = xa_air_blk_params(blk)
    np = xa_list_len(params)
    st1 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, st)
    if al_num_eq(np, 0):
        return xa_be_x64_emit([150, 224, 0], st1)
    elif al_num_eq(np, 1):
        p0 = head(params)
        pname = xa_air_v_param_name(p0)
        live0 = xa_be_x64_vname_live_p(pname, vmap, xa_be_x64_fr_live_m(fr))
        st2 = (
            xa_be_x64_store_gpr(xa_be_x64_vreg_loc(pname, loc_map, vmap, fr), 0, st1)
            if al_truthy(live0)
            else st1
        )
        return xa_be_x64_emit([150, 224, 0], st2)
    else:
        hp = xa_be_x64_collect_handler_params(params, loc_map, vmap, fr, None, None, None)
        return xa_be_x64_emit_mv_gpr_recv_core(nth(0, hp), nth(1, hp), nth(2, hp), fr, None, st1)

# Check if ins0 (l.load*/l.loadx of i8/i32) + ins1 (l.zext to i64/i32) can fuse directly
def xa_be_x64_fusible_load_zext_p(ins0, ins1, use_cnt_m):
    op1_raw = xa_air_inst_op(ins1)
    op1 = (op1_raw if stringp(op1_raw) else str(op1_raw))
    if (not al_equal(op1, "l.zext")):
        return None
    else:
        op0_raw = xa_air_inst_op(ins0)
        op0 = (op0_raw if stringp(op0_raw) else str(op0_raw))
        if (not (al_equal(op0, "l.load") or
            al_equal(op0, "l.load.imm") or
            al_equal(op0, "l.load.vol") or
            al_equal(op0, "l.load.acq") or
            al_equal(op0, "l.load.sc") or
            al_equal(op0, "l.loadx"))):
            return None
        else:
            d0s = xa_air_inst_dsts(ins0)
            d1s = xa_air_inst_dsts(ins1)
            if (not (pairp(d0s) and (tail(d0s) is None) and pairp(d1s) and (tail(d1s) is None))):
                return None
            else:
                ld0 = head(d0s)
                vname = xa_air_v_dst_name(ld0)
                dty0 = str(xa_air_v_dst_type(ld0))
                args0 = xa_air_inst_args(ins0)
                has_ty0 = (pairp(args0) and al_eq(xa_air_v_op_tag(head(args0)), sym("imm-type")))
                mty0 = (str(xa_air_v_op_arg1(head(args0))) if al_truthy(has_ty0) else dty0)
                args1 = xa_air_inst_args(ins1)
                has_ty1 = (pairp(args1) and al_eq(xa_air_v_op_tag(head(args1)), sym("imm-type")))
                src1 = (nth(1, args1) if al_truthy(has_ty1) else head(args1))
                dty1 = str(xa_air_v_dst_type(head(d1s)))
                return (
                    al_equal(use_cnt_m.get(vname), 1) and
                    (
                        al_eq(xa_air_v_op_tag(src1), sym("var")) and
                        (
                            al_equal(xa_air_v_op_arg1(src1), vname) and
                            (
                                (
                                    al_equal(mty0, "i8") and
                                    (al_equal(dty0, "i8") and (al_equal(dty1, "i64") or al_equal(dty1, "i32")))
                                ) or
                                (al_equal(mty0, "i32") and (al_equal(dty0, "i32") and al_equal(dty1, "i64")))
                            )
                        )
                    )
                )

# Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
def xa_be_x64_lower_blk_insts(insts, i, n, bstart, air_fn, ctx, st):
    if (i >= n):
        return st
    else:
        ins = xa_air_v_inst_at(insts, i)
        vfused = (
            xa_be_x64_try_vload_widen(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), ctx, st)
            if (al_wrap((i + 1)) < n)
            else None
        )
        if (not (vfused is None)):
            return xa_be_x64_lower_blk_insts(insts, al_wrap((i + 2)), n, bstart, air_fn, ctx, vfused)
        elif ((al_wrap((i + 1)) < n) and
            al_truthy(xa_be_x64_fusible_load_zext_p(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), al_at(ctx, 8)))):
            ins1 = xa_air_v_inst_at(insts, al_wrap((i + 1)))
            op0_raw = xa_air_inst_op(ins)
            op0 = (op0_raw if stringp(op0_raw) else str(op0_raw))
            zd0 = head(xa_air_inst_dsts(ins1))
            zd0_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(zd0), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4))
            dty0 = xa_air_v_dst_type(head(xa_air_inst_dsts(ins)))
            st1 = (
                xa_be_x64_emit_loadx_ex(zd0_xloc, xa_air_inst_args(ins), dty0, True, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st)
                if al_equal(op0, "l.loadx")
                else xa_be_x64_emit_load_ex(zd0_xloc, xa_air_inst_args(ins), dty0, (al_equal(op0, "l.load.acq") or al_equal(op0, "l.load.sc")), True, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st)
            )
            return xa_be_x64_lower_blk_insts(insts, al_wrap((i + 2)), n, bstart, air_fn, ctx, st1)
        else:
            ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))))
            op0_raw = xa_air_inst_op(ins)
            opstr = (op0_raw if stringp(op0_raw) else str(op0_raw))
            st1 = (
                (
                    lambda args:
                        (
                            lambda d0:
                                (
                                    lambda d0_xloc:
                                        xa_be_x64_emit_fma(d0_xloc, xa_air_v_dst_type(d0), nth(0, args), nth(1, args), nth(2, args), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st)
                                )(xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4)))
                        )(head(xa_air_inst_dsts(ins)))
                )(xa_air_inst_args(ins))
                if al_equal(opstr, "l.fma")
                else xa_be_x64_lower_inst(ins, ipos, air_fn, ctx, st)
            )
            return xa_be_x64_lower_blk_insts(insts, al_wrap((i + 1)), n, bstart, air_fn, ctx, st1)

# Fuse `t = v.load (vec f32 4)|(vec i32 4) base off` with a following `v.widen` to 32 bytes of t (t's only use)
# into one widening load (vcvtps2pd / vpmovsxdq ymm, m128, as the legacy kernels do). Returns the new codegen state,
# or nil when the pair does not match or an operand is not register-resident (both are then lowered separately).
def xa_be_x64_try_vload_widen(ins0, ins1, ctx, st):
    if (not (al_equal(str(xa_air_inst_op(ins0)), "v.load") and
        al_equal(str(xa_air_inst_op(ins1)), "v.widen"))):
        return None
    else:
        d0s = xa_air_inst_dsts(ins0)
        d1s = xa_air_inst_dsts(ins1)
        a0 = xa_air_inst_args(ins0)
        a1 = xa_air_inst_args(ins1)
        rem0 = (tail(a0) if (pairp(a0) and al_eq(xa_air_v_op_tag(head(a0)), sym("imm-type"))) else a0)
        src1 = (nth(1, a1) if (pairp(a1) and al_eq(xa_air_v_op_tag(head(a1)), sym("imm-type"))) else head(a1))
        if (not (pairp(d0s) and
            (tail(d0s) is None) and
            pairp(d1s) and
            (tail(d1s) is None) and
            pairp(src1) and
            al_eq(xa_air_v_op_tag(src1), sym("var")) and
            al_equal(xa_air_v_op_arg1(src1), xa_air_v_dst_name(head(d0s))) and
            al_equal((al_at(ctx, 8)).get(xa_air_v_dst_name(head(d0s))), 1) and
            al_num_eq(xa_be_x64_v_bytes(xa_air_v_dst_type(head(d0s))), 16) and
            al_num_eq(xa_be_x64_v_bytes(xa_air_v_dst_type(head(d1s))), 32))):
            return None
        else:
            loc_map = al_at(ctx, 2)
            vmap = al_at(ctx, 3)
            fr = al_at(ctx, 4)
            opc = (134 if al_equal(nth(0, xa_be_x64_vec_info(xa_air_v_dst_type(head(d1s)))), "f64") else 171)
            dx = xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_dst_name(head(d1s)), loc_map, vmap, fr))
            ad = (None if (dx < 0) else xa_be_x64_v_addr(nth(0, rem0), nth(1, rem0), loc_map, vmap, fr, st))
            if (ad is None):
                return None
            else:
                return xa_be_x64_emit([opc, dx, nth(0, ad), nth(1, ad)], nth(2, ad))

# Detect pure boolean-join trampoline blocks J(p) -> (br p T F) [with optional 1-insn b1-normalize/eq0/ne0]
# Soundness: p (and optional q) have total function use-cnt == 1, so neither T nor F nor any block reads p/q.
def xa_be_x64_bool_join_info(blk, bid, use_cnt_m):
    if al_num_eq(bid, 0):
        return None
    else:
        battrs = xa_air_blk_attrs(blk)
        if (pairp(battrs) and
            (al_truthy(xa_air_v_has_attr_p(battrs, "handler")) or
                al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")))):
            return None
        else:
            params = xa_air_blk_params(blk)
            tm = xa_air_blk_term(blk)
            if ((params is None) or
                pairp(tail(params)) or
                (tm is None) or
                (not al_equal(str(xa_air_term_op(tm)), "br"))):
                return None
            else:
                p0 = head(params)
                pname = xa_air_v_param_name(p0)
                pty = xa_air_v_param_type(p0)
                bname = xa_air_blk_name(blk)
                targs = xa_air_term_args(tm)
                tc = head(targs)
                tbref = nth(1, targs)
                fbref = nth(2, targs)
                insts = xa_air_blk_insts(blk)
                ni = xa_air_v_ninsts(insts)
                if (al_truthy(xa_air_v_type_is_p(pty, "val")) or
                    (not al_eq(xa_air_v_op_tag(tc), sym("var"))) or
                    (not al_equal(use_cnt_m.get(pname), 1)) or
                    al_equal(xa_air_v_op_arg1(tbref), bname) or
                    al_equal(xa_air_v_op_arg1(fbref), bname)):
                    return None
                else:
                    cname = xa_air_v_op_arg1(tc)
                    if (al_num_eq(ni, 0) and al_equal(cname, pname)):
                        return [tbref, fbref]
                    elif al_num_eq(ni, 1):
                        ins0 = xa_air_v_inst_at(insts, 0)
                        op0_raw = xa_air_inst_op(ins0)
                        op0 = (op0_raw if stringp(op0_raw) else str(op0_raw))
                        d0s = xa_air_inst_dsts(ins0)
                        a0s = xa_air_inst_args(ins0)
                        if (not (pairp(d0s) and
                            (tail(d0s) is None) and
                            al_equal(xa_air_v_dst_name(head(d0s)), cname) and
                            al_equal(use_cnt_m.get(cname), 1))):
                            return None
                        elif ((al_equal(op0, "l.ne") or al_equal(op0, "l.eq")) and
                            al_truthy((
                                lambda x0, x1:
                                    (
                                        (
                                            al_eq(xa_air_v_op_tag(x0), sym("var")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(x0), pname) and
                                                (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x1), 0))
                                            )
                                        ) or
                                        (
                                            al_eq(xa_air_v_op_tag(x1), sym("var")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(x1), pname) and
                                                (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x0), 0))
                                            )
                                        )
                                    )
                            )(nth(0, a0s), nth(1, a0s)))):
                            if al_equal(op0, "l.eq"):
                                return [fbref, tbref]
                            else:
                                return [tbref, fbref]
                        elif (al_truthy(xa_air_v_type_is_p(pty, "b1")) and
                            al_equal(op0, "l.and") and
                            al_truthy((
                                lambda x0, x1:
                                    (
                                        (
                                            al_eq(xa_air_v_op_tag(x0), sym("var")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(x0), pname) and
                                                (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x1), 1))
                                            )
                                        ) or
                                        (
                                            al_eq(xa_air_v_op_tag(x1), sym("var")) and
                                            (
                                                al_equal(xa_air_v_op_arg1(x1), pname) and
                                                (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x0), 1))
                                            )
                                        )
                                    )
                            )(nth(0, a0s), nth(1, a0s)))):
                            return [tbref, fbref]
                        elif (al_truthy(xa_air_v_type_is_p(pty, "b1")) and al_equal(op0, "l.zext")):
                            has_ty = (pairp(a0s) and al_eq(xa_air_v_op_tag(head(a0s)), sym("imm-type")))
                            s0 = (nth(1, a0s) if al_truthy(has_ty) else head(a0s))
                            if (al_eq(xa_air_v_op_tag(s0), sym("var")) and al_equal(xa_air_v_op_arg1(s0), pname)):
                                return [tbref, fbref]
                            else:
                                return None
                        else:
                            return None
                    else:
                        return None

def xa_be_x64_build_bool_joins(blks, i, n, use_cnt_m, m):
    if (i >= n):
        return m
    else:
        blk = xa_air_v_blk_at(blks, i)
        info = xa_be_x64_bool_join_info(blk, i, use_cnt_m)
        return xa_be_x64_build_bool_joins(blks, al_wrap((i + 1)), n, use_cnt_m, (m if (info is None) else map_put(m, xa_air_blk_name(blk), info)))

def xa_be_x64_resolve_bref(bref, bjoin_m, hops):
    if ((hops <= 0) or (bjoin_m is None)):
        return bref
    else:
        bname = xa_air_v_op_arg1(bref)
        bargs = xa_air_v_op_arg2(bref)
        ent = (bjoin_m.get(bname) if (pairp(bargs) and (tail(bargs) is None)) else None)
        if ((not (ent is None)) and al_eq(xa_air_v_op_tag(head(bargs)), sym("imm-i"))):
            nxt = (nth(1, ent) if al_equal(xa_air_v_op_arg1(head(bargs)), 0) else nth(0, ent))
            return xa_be_x64_resolve_bref(nxt, bjoin_m, al_wrap((hops - 1)))
        else:
            return bref

def xa_be_x64_norm_term_bjoin(term, bjoin_m):
    if ((term is None) or
        (bjoin_m is None) or
        al_truthy((
            lambda top:
                al_bool((not al_equal((top if stringp(top) else str(top)), "jump")))
        )(xa_air_term_op(term)))):
        return term
    else:
        bref = head(xa_air_term_args(term))
        bname = xa_air_v_op_arg1(bref)
        bargs = xa_air_v_op_arg2(bref)
        ent = (bjoin_m.get(bname) if (pairp(bargs) and (tail(bargs) is None)) else None)
        if (ent is None):
            return term
        else:
            a0 = head(bargs)
            if al_eq(xa_air_v_op_tag(a0), sym("var")):
                return xa_air_mk_term(
                    sym("br"),
                    [
                        a0,
                        xa_be_x64_resolve_bref(nth(0, ent), bjoin_m, 5),
                        xa_be_x64_resolve_bref(nth(1, ent), bjoin_m, 5)
                    ],
                    None,
                    None
                )
            elif al_eq(xa_air_v_op_tag(a0), sym("imm-i")):
                return xa_air_mk_term(sym("jump"), [xa_be_x64_resolve_bref(bref, bjoin_m, 6)], None, None)
            else:
                return term

# Emit all blocks in hot-before-cold order with 16B loop-header alignment, sandbox loop-header fuel ticks, handler
# entries, and cmp+br fusion.
def xa_be_x64_lower_blks_loop(ord, air_fn, ctx, st):
    if (ord is None):
        return st
    else:
        bid = head(ord)
        next_bid = (head(tail(ord)) if pairp(tail(ord)) else None)
        blk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), bid)
        blbl = (al_at(ctx, 6)).get(bid)
        ivinfo = xa_air_ra_res_ivinfo(al_at(ctx, 5))
        bsh = xa_air_ra_ivinfo_blk_spans(ivinfo).get(bid)
        bstart = (0 if (bsh is None) else head(bsh))
        battrs = xa_air_blk_attrs(blk)
        align_m = al_at(ctx, 10)
        align_record = (None if (align_m is None) else align_m.get(bid))
        lh_align_p = (
            True
            if al_eq(align_record, sym("body"))
            else (
                (
                    (xa_air_v_has_attr_p(battrs, "loop-header") if pairp(battrs) else None)
                    if (not al_num_eq(bid, 0))
                    else None
                )
                if (align_record is None)
                else None
            )
        )
        st_al = (xa_be_x64_emit([51], st) if al_truthy(lh_align_p) else st)
        st0 = xa_be_x64_emit([0, blbl], st_al)
        lh_tick_p = (
            (
                (
                    al_bool((not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "noguard"))))
                    if al_truthy(xa_air_v_has_attr_p(battrs, "loop-header"))
                    else None
                )
                if pairp(battrs)
                else None
            )
            if al_truthy(xa_cmod_sandbox_p(nth(2, st0)))
            else None
        )
        st0b = (
            xa_be_x64_emit_sb_fuel_loop(xa_be_x64_fr_frameless_p(al_at(ctx, 4)), st0)
            if al_truthy(lh_tick_p)
            else st0
        )
        handler_p = (xa_air_v_has_attr_p(battrs, "handler") if pairp(battrs) else None)
        st1 = (xa_be_x64_emit_handler_entry(blk, ctx, st0b) if al_truthy(handler_p) else st0b)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        orig_term = xa_air_blk_term(blk)
        term = xa_be_x64_norm_term_bjoin(orig_term, al_at(ctx, 9))
        from_bjoin_p = al_bool((not al_eq(term, orig_term)))
        fkind = xa_be_x64_fusible_br_kind(insts, ni, term, al_at(ctx, 8), air_fn, ctx, from_bjoin_p)
        emit_n = (al_wrap((ni - 2)) if al_num_eq(fkind, 2) else (al_wrap((ni - 1)) if al_num_eq(fkind, 1) else ni))
        st2 = xa_be_x64_lower_blk_insts(insts, 0, emit_n, bstart, air_fn, ctx, st1)
        st3 = (xa_be_x64_lower_fused_and_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 2))), xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) if al_num_eq(fkind, 2) else (xa_be_x64_lower_fused_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) if al_num_eq(fkind, 1) else xa_be_x64_lower_term(bid, term, next_bid, air_fn, ctx, st2)))
        return xa_be_x64_lower_blks_loop(tail(ord), air_fn, ctx, st3)

# Partition the RA block order so non-entry `cold` blocks are deferred after hot blocks to improve I-cache locality.
def xa_be_x64_partition_cold_order_ex(ord, blks, bjoin_m, hot_acc, cold_acc):
    if (ord is None):
        return xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    else:
        bid = head(ord)
        blk = xa_air_v_blk_at(blks, bid)
        cold_p = (
            al_or(
                (xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold") if pairp(xa_air_blk_attrs(blk)) else None),
                lambda: (al_bool((not (bjoin_m is None))) and al_bool((xa_air_blk_name(blk) in bjoin_m)))
            )
            if (not al_num_eq(bid, 0))
            else None
        )
        if al_truthy(cold_p):
            return xa_be_x64_partition_cold_order_ex(tail(ord), blks, bjoin_m, hot_acc, cons(bid, cold_acc))
        else:
            return xa_be_x64_partition_cold_order_ex(tail(ord), blks, bjoin_m, cons(bid, hot_acc), cold_acc)

def xa_be_x64_partition_cold_order(ord, blks, hot_acc, cold_acc):
    return xa_be_x64_partition_cold_order_ex(ord, blks, None, hot_acc, cold_acc)

# Pre-allocate a unique `.Lb_*` code label for every block id in the function.
def xa_be_x64_alloc_blk_lbls(i, n, lbl_map, cmod):
    if (i >= n):
        return cons(lbl_map, cmod)
    else:
        lp = xa_cmod_label(".Lb_", cmod)
        return xa_be_x64_alloc_blk_lbls(al_wrap((i + 1)), n, map_put(lbl_map, i, head(lp)), tail(lp))

# Validate that an IR register operand is an integer hardware register index in 0..15.
def xa_be_x64_chk_reg_p(r):
    return (numberp(r) and (al_bool((r >= 0)) and al_bool((r <= 15))))

# Validate that a condition code string is a legal x86-64 jcc/setcc/cmovcc mnemonic.
def xa_be_x64_chk_cc_p(cc):
    return (
        stringp(cc) and
        (
            al_equal(cc, "o") or
            (
                al_equal(cc, "no") or
                (
                    al_equal(cc, "b") or
                    (
                        al_equal(cc, "ae") or
                        (
                            al_equal(cc, "e") or
                            (
                                al_equal(cc, "ne") or
                                (
                                    al_equal(cc, "be") or
                                    (
                                        al_equal(cc, "a") or
                                        (
                                            al_equal(cc, "s") or
                                            (
                                                al_equal(cc, "ns") or
                                                (al_equal(cc, "l") or (al_equal(cc, "ge") or (al_equal(cc, "le") or al_equal(cc, "g"))))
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

# Validate one emitted x86-64 IR instruction's opcode range, register indices, imm32 bounds,
# shift counts, and SIB index legality (rejecting rsp as SIB index).
def xa_be_x64_chk_one_inst(ins, idx, errs):
    if (not pairp(ins)):
        return cons(("non-pair IR instruction at #" + str(idx)), errs)
    else:
        op = head(ins)
        if (not numberp(op)):
            return cons(("non-integer opcode at #" + str(idx)), errs)
        elif ((op < 0) or (op > 176) or al_num_eq(op, 146) or al_num_eq(op, 147) or al_num_eq(op, 149)):
            return cons(("opcode out of range 0..176 at #" + str(idx)), errs)
        elif al_num_eq(op, 0):
            if (nth(1, ins) is None):
                return cons(("missing label name at #" + str(idx)), errs)
            else:
                return errs
        elif (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 9)):
            if (nth(1, ins) is None):
                return cons(("missing jump/call target at #" + str(idx)), errs)
            else:
                return errs
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) and (not (nth(2, ins) is None))):
                return errs
            else:
                return cons(("invalid jcc operand at #" + str(idx)), errs)
        elif al_num_eq(op, 4):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and numberp(nth(2, ins))):
                return errs
            else:
                return cons(("invalid mov-ri operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 10) or
            al_num_eq(op, 11) or
            al_num_eq(op, 12) or
            al_num_eq(op, 13) or
            al_num_eq(op, 31) or
            al_num_eq(op, 32) or
            al_num_eq(op, 33)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                numberp(nth(2, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid reg-imm32 operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 34) or al_num_eq(op, 35) or al_num_eq(op, 36) or al_num_eq(op, 137)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                numberp(nth(2, ins)) and
                (nth(2, ins) >= 0) and
                (nth(2, ins) <= 63)):
                return errs
            else:
                return cons(("invalid shift/rot imm operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 15) or al_num_eq(op, 16)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and (not (nth(2, ins) is None))):
                return errs
            else:
                return cons(("invalid rip load operand at #" + str(idx)), errs)
        elif al_num_eq(op, 17):
            if ((not (nth(1, ins) is None)) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid rip store operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 18) or
            al_num_eq(op, 19) or
            al_num_eq(op, 57) or
            al_num_eq(op, 58) or
            al_num_eq(op, 59) or
            al_num_eq(op, 60) or
            al_num_eq(op, 61) or
            al_num_eq(op, 62) or
            al_num_eq(op, 63) or
            al_num_eq(op, 64) or
            al_num_eq(op, 65) or
            al_num_eq(op, 66) or
            al_num_eq(op, 67) or
            al_num_eq(op, 138)):
            if al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))):
                return errs
            else:
                return cons(("invalid unary/shift reg operand at #" + str(idx)), errs)
        elif al_num_eq(op, 20):
            if (numberp(nth(1, ins)) and al_truthy(xa_be_x64_i32_fits(nth(1, ins)))):
                return errs
            else:
                return cons(("invalid push-i operand at #" + str(idx)), errs)
        elif al_num_eq(op, 70):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                numberp(nth(2, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid mov-rgs operand at #" + str(idx)), errs)
        elif al_num_eq(op, 71):
            if (numberp(nth(1, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid mov-gsr operand at #" + str(idx)), errs)
        elif al_num_eq(op, 77):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                numberp(nth(3, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid imul-rri operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 1) or
            al_num_eq(op, 22) or
            al_num_eq(op, 23) or
            al_num_eq(op, 24) or
            al_num_eq(op, 25) or
            al_num_eq(op, 26) or
            al_num_eq(op, 27) or
            al_num_eq(op, 28) or
            al_num_eq(op, 29) or
            al_num_eq(op, 30) or
            al_num_eq(op, 37) or
            al_num_eq(op, 56) or
            al_num_eq(op, 69) or
            al_num_eq(op, 78) or
            al_num_eq(op, 79) or
            al_num_eq(op, 80) or
            al_num_eq(op, 82) or
            al_num_eq(op, 83) or
            al_num_eq(op, 84) or
            al_num_eq(op, 85) or
            al_num_eq(op, 86) or
            al_num_eq(op, 87) or
            al_num_eq(op, 88) or
            al_num_eq(op, 89) or
            al_num_eq(op, 90) or
            al_num_eq(op, 91) or
            al_num_eq(op, 92) or
            al_num_eq(op, 93) or
            al_num_eq(op, 94) or
            al_num_eq(op, 99) or
            al_num_eq(op, 100) or
            al_num_eq(op, 101) or
            al_num_eq(op, 102) or
            al_num_eq(op, 116) or
            al_num_eq(op, 117) or
            al_num_eq(op, 118) or
            al_num_eq(op, 119) or
            al_num_eq(op, 132) or
            al_num_eq(op, 133) or
            al_num_eq(op, 139) or
            al_num_eq(op, 163) or
            al_num_eq(op, 152) or
            al_num_eq(op, 153) or
            al_num_eq(op, 154) or
            al_num_eq(op, 156) or
            al_num_eq(op, 158) or
            al_num_eq(op, 159) or
            al_num_eq(op, 160) or
            al_num_eq(op, 164) or
            al_num_eq(op, 165) or
            al_num_eq(op, 166) or
            al_num_eq(op, 167) or
            al_num_eq(op, 168) or
            al_num_eq(op, 169) or
            al_num_eq(op, 170) or
            al_num_eq(op, 173)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid reg operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 155) or al_num_eq(op, 157)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                numberp(nth(3, ins)) and
                (nth(3, ins) >= 0) and
                (nth(3, ins) <= 255)):
                return errs
            else:
                return cons(("invalid xxi imm8 operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 2) or
            al_num_eq(op, 14) or
            al_num_eq(op, 38) or
            al_num_eq(op, 81) or
            al_num_eq(op, 95) or
            al_num_eq(op, 97) or
            al_num_eq(op, 114) or
            al_num_eq(op, 135) or
            al_num_eq(op, 143) or
            al_num_eq(op, 106) or
            al_num_eq(op, 111) or
            al_num_eq(op, 121) or
            al_num_eq(op, 126) or
            al_num_eq(op, 127) or
            al_num_eq(op, 134) or
            al_num_eq(op, 171)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                numberp(nth(3, ins))):
                return errs
            else:
                return cons(("invalid mem load operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 3) or
            al_num_eq(op, 39) or
            al_num_eq(op, 72) or
            al_num_eq(op, 73) or
            al_num_eq(op, 74) or
            al_num_eq(op, 96) or
            al_num_eq(op, 98) or
            al_num_eq(op, 115) or
            al_num_eq(op, 136) or
            al_num_eq(op, 144) or
            al_num_eq(op, 107) or
            al_num_eq(op, 122) or
            al_num_eq(op, 128) or
            al_num_eq(op, 151)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                numberp(nth(2, ins)) and
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid mem store operand at #" + str(idx)), errs)
        elif al_num_eq(op, 140):
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) and al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid setcc operand at #" + str(idx)), errs)
        elif al_num_eq(op, 141):
            if al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))):
                return errs
            else:
                return cons(("invalid movzx-rb operand at #" + str(idx)), errs)
        elif al_num_eq(op, 142):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                numberp(nth(2, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(2, ins))) and
                numberp(nth(3, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid mov-mi64 operand at #" + str(idx)), errs)
        elif al_num_eq(op, 145):
            wty = nth(1, ins)
            if (numberp(wty) and
                (al_num_eq(wty, 8) or al_num_eq(wty, 16) or al_num_eq(wty, 32)) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid movsx-rr operand at #" + str(idx)), errs)
        elif al_num_eq(op, 148):
            sc = nth(4, ins)
            dp = nth(5, ins)
            if (not (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins))))):
                return cons(("invalid lea-sib reg at #" + str(idx)), errs)
            elif al_num_eq(nth(3, ins), 4):
                return cons(("illegal rsp lea-sib index at #" + str(idx)), errs)
            elif (not (numberp(sc) and (sc >= 0) and (sc <= 3) and numberp(dp) and al_truthy(xa_be_x64_i32_fits(dp)))):
                return cons(("invalid lea-sib scale/disp at #" + str(idx)), errs)
            else:
                return errs
        elif al_num_eq(op, 150):
            if (numberp(nth(1, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(1, ins))) and
                numberp(nth(2, ins)) and
                al_truthy(xa_be_x64_i32_fits(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid mov-gsi64 operand at #" + str(idx)), errs)
        elif (al_num_eq(op, 40) or
            al_num_eq(op, 41) or
            al_num_eq(op, 42) or
            al_num_eq(op, 43) or
            al_num_eq(op, 44) or
            al_num_eq(op, 45) or
            al_num_eq(op, 120)):
            idx_r = (nth(2, ins) if (al_num_eq(op, 41) or al_num_eq(op, 43) or al_num_eq(op, 45)) else nth(3, ins))
            t4 = tail(tail(tail(tail(ins))))
            if (not (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins))))):
                return cons(("invalid SIB reg at #" + str(idx)), errs)
            elif al_num_eq(idx_r, 4):
                return cons(("illegal rsp SIB index at #" + str(idx)), errs)
            elif (pairp(t4) and (not (numberp(head(t4)) and al_truthy(xa_be_x64_i32_fits(head(t4)))))):
                return cons(("invalid SIB disp at #" + str(idx)), errs)
            else:
                return errs
        elif (al_num_eq(op, 108) or
            al_num_eq(op, 109) or
            al_num_eq(op, 110) or
            al_num_eq(op, 113) or
            al_num_eq(op, 123) or
            al_num_eq(op, 124) or
            al_num_eq(op, 125) or
            al_num_eq(op, 129) or
            al_num_eq(op, 130) or
            al_num_eq(op, 131) or
            al_num_eq(op, 161) or
            al_num_eq(op, 162) or
            al_num_eq(op, 172) or
            al_num_eq(op, 174) or
            al_num_eq(op, 175) or
            al_num_eq(op, 176)):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid 3-reg AVX operand at #" + str(idx)), errs)
        elif al_num_eq(op, 112):
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                numberp(nth(3, ins))):
                return errs
            else:
                return cons(("invalid vextractf128 operand at #" + str(idx)), errs)
        elif al_num_eq(op, 76):
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) and
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid cmovcc at #" + str(idx)), errs)
        else:
            return errs

# Detect whether an IR instruction dereferences a negative `[rbp - k]` offset (illegal in frameless leaves).
# Detect an instruction addressing `[rbp - k]` (k > 0); used for frameless retry and post-emission frame checks, so
# its store list must stay in sync with `xa-be-x64-ins-rbp-below-p` (incl. SHA-NI `movdqu-mx`, opcode 151).
def xa_be_x64_chk_neg_rbp_p(ins):
    if (not pairp(ins)):
        return None
    else:
        op = head(ins)
        if (al_num_eq(op, 2) or
            al_num_eq(op, 14) or
            al_num_eq(op, 38) or
            al_num_eq(op, 81) or
            al_num_eq(op, 95) or
            al_num_eq(op, 97) or
            al_num_eq(op, 114) or
            al_num_eq(op, 135) or
            al_num_eq(op, 143) or
            al_num_eq(op, 106) or
            al_num_eq(op, 111) or
            al_num_eq(op, 121) or
            al_num_eq(op, 126) or
            al_num_eq(op, 127) or
            al_num_eq(op, 134) or
            al_num_eq(op, 171)):
            return (al_equal(nth(2, ins), 5) and (numberp(nth(3, ins)) and al_bool((nth(3, ins) < 0))))
        elif (al_num_eq(op, 3) or
            al_num_eq(op, 39) or
            al_num_eq(op, 72) or
            al_num_eq(op, 73) or
            al_num_eq(op, 74) or
            al_num_eq(op, 96) or
            al_num_eq(op, 98) or
            al_num_eq(op, 115) or
            al_num_eq(op, 136) or
            al_num_eq(op, 142) or
            al_num_eq(op, 144) or
            al_num_eq(op, 107) or
            al_num_eq(op, 122) or
            al_num_eq(op, 128) or
            al_num_eq(op, 151)):
            return (al_equal(nth(1, ins), 5) and (numberp(nth(2, ins)) and al_bool((nth(2, ins) < 0))))
        elif al_num_eq(op, 148):
            return (al_equal(nth(2, ins), 5) and (numberp(nth(5, ins)) and al_bool((nth(5, ins) < 0))))
        elif (al_num_eq(op, 40) or al_num_eq(op, 42) or al_num_eq(op, 44) or al_num_eq(op, 120)):
            t4 = tail(tail(tail(tail(ins))))
            return (al_equal(nth(2, ins), 5) and (pairp(t4) and (numberp(head(t4)) and al_bool((head(t4) < 0)))))
        elif (al_num_eq(op, 41) or al_num_eq(op, 43) or al_num_eq(op, 45)):
            t4 = tail(tail(tail(tail(ins))))
            return (al_equal(nth(1, ins), 5) and (pairp(t4) and (numberp(head(t4)) and al_bool((head(t4) < 0)))))
        else:
            return None

# Scan an emitted IR list for any negative `[rbp - k]` access to trigger 2-pass frameless fallback.
def xa_be_x64_ir_uses_neg_rbp_p(ir):
    if (ir is None):
        return None
    elif al_truthy(xa_be_x64_chk_neg_rbp_p(head(ir))):
        return True
    else:
        return xa_be_x64_ir_uses_neg_rbp_p(tail(ir))

# Single-pass IR scanner verifying per-instruction syntax, stack guard presence, frame prologue,
# push-i GC header, negative rbp usage, and local label definitions/references.
def xa_be_x64_chk_scan_loop(xs, idx, has_guard, has_push_rbp, has_mov_rbp, push_i_val, uses_neg_rbp, defined_lbls, ref_lbls, errs):
    if (xs is None):
        return [has_guard, has_push_rbp, has_mov_rbp, push_i_val, defined_lbls, ref_lbls, errs, uses_neg_rbp]
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else -1)
        e1 = xa_be_x64_chk_one_inst(ins, idx, errs)
        hg1 = (
            has_guard
            if al_truthy(has_guard)
            else (
                pairp(tail(xs)) and
                (
                    pairp(tail(tail(xs))) and
                    (
                        al_equal(ins, [70, 11, 504]) and
                        (
                            al_equal(head(tail(xs)), [22, 4, 11]) and
                            al_equal(head(tail(tail(xs))), [5, "be", "rt_sb_stack_err"])
                        )
                    )
                )
            )
        )
        hpr = (has_push_rbp if al_truthy(has_push_rbp) else al_equal(ins, [18, 5]))
        hmr = (has_mov_rbp if al_truthy(has_mov_rbp) else al_equal(ins, [1, 5, 4]))
        unr = (uses_neg_rbp if al_truthy(uses_neg_rbp) else xa_be_x64_chk_neg_rbp_p(ins))
        piv = (
            nth(1, ins)
            if ((push_i_val is None) and al_num_eq(op, 20) and pairp(tail(ins)))
            else push_i_val
        )
        dl1 = (map_put(defined_lbls, nth(1, ins), True) if al_num_eq(op, 0) else defined_lbls)
        rl1 = (cons(nth(1, ins), ref_lbls) if (al_num_eq(op, 7) or al_num_eq(op, 8)) else (cons(nth(2, ins), ref_lbls) if (al_num_eq(op, 5) or al_num_eq(op, 6)) else ref_lbls))
        return xa_be_x64_chk_scan_loop(tail(xs), al_wrap((idx + 1)), hg1, hpr, hmr, piv, unr, dl1, rl1, e1)

# Verify that every numeric local branch target referenced in the IR has a matching label definition.
def xa_be_x64_chk_local_refs(refs, defined_lbls, errs):
    if (refs is None):
        return errs
    else:
        lbl = head(refs)
        if (numberp(lbl) and (not (lbl in defined_lbls))):
            return xa_be_x64_chk_local_refs(tail(refs), defined_lbls, cons(("undefined local numeric label: " + str(lbl)), errs))
        else:
            return xa_be_x64_chk_local_refs(tail(refs), defined_lbls, errs)

# Run post-emission structural verification on a compiled x86-64 IR function (entry label,
# stack guard, frameless safety, counted frame header >= n-gc-slots, and resolved local labels).
def xa_be_x64_check_ir_opts(x86_ir_list, counted_p, n_gc_slots, noguard_p):
    if ((x86_ir_list is None) or
        (not pairp(head(x86_ir_list))) or
        (not al_equal(head(head(x86_ir_list)), 0))):
        return cons(None, ["x86-ir-list must start with (0 fn-lbl)"])
    else:
        sr = xa_be_x64_chk_scan_loop(x86_ir_list, 0, None, None, None, None, None, {}, None, None)
        has_guard = nth(0, sr)
        has_push = nth(1, sr)
        has_mov = nth(2, sr)
        push_i_val = nth(3, sr)
        def_lbls = nth(4, sr)
        ref_lbls = nth(5, sr)
        e0 = nth(6, sr)
        uses_neg_rbp = nth(7, sr)
        e1 = (
            e0
            if (al_truthy(noguard_p) or al_truthy(has_guard))
            else cons("missing entry stack guard (gs:[504])", e0)
        )
        e1b = (
            cons("frameless function accesses negative [rbp-k] frame offset", e1)
            if (al_truthy(uses_neg_rbp) and (not (al_truthy(has_push) and al_truthy(has_mov))))
            else e1
        )
        e2 = (
            (cons("counted frame missing push rbp; mov rbp, rsp", e1b) if (not (al_truthy(has_push) and al_truthy(has_mov))) else (cons("counted frame push-i header smaller than n-gc-slots", e1b) if ((push_i_val is None) or (push_i_val < n_gc_slots)) else e1b))
            if al_truthy(counted_p)
            else e1b
        )
        e3 = xa_be_x64_chk_local_refs(ref_lbls, def_lbls, e2)
        final_errs = reverse(e3)
        return cons(al_bool((final_errs is None)), final_errs)

# Value of the first push-i of a function's IR (its counted-frame header), or nil. At -O2 a header below n-gc-slots
# is the xa-gcd-run prologue (running or floor count); the checker then only requires it to cover the saved roots.
def xa_be_x64_ir_first_pushi(xs):
    if (xs is None):
        return None
    elif al_num_eq(head(head(xs)), 20):
        return nth(1, head(xs))
    else:
        return xa_be_x64_ir_first_pushi(tail(xs))

# Run post-emission x86-64 IR verification with stack guard enforcement enabled.
def xa_be_x64_check_ir(x86_ir_list, counted_p, n_gc_slots):
    return xa_be_x64_check_ir_opts(x86_ir_list, counted_p, n_gc_slots, None)

# Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
def xa_be_x64_peep_al_get(k, al):
    if (al is None):
        return None
    elif al_num_eq(head(head(al)), k):
        return tail(head(al))
    else:
        return xa_be_x64_peep_al_get(k, tail(al))

def xa_be_x64_peep_al_del_copy(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if (al_num_eq(head(p), r) or al_num_eq(tail(p), r)):
            return xa_be_x64_peep_al_del_copy(r, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_copy(r, tail(al), cons(p, acc))

def xa_be_x64_peep_al_del_and(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if (al_num_eq(head(p), r) or al_num_eq(head(tail(p)), r)):
            return xa_be_x64_peep_al_del_and(r, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_and(r, tail(al), cons(p, acc))

def xa_be_x64_peep_al_del_slot_reg(r, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if al_num_eq(tail(p), r):
            return xa_be_x64_peep_al_del_slot_reg(r, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_slot_reg(r, tail(al), cons(p, acc))

def xa_be_x64_peep_al_del_slot_off(off, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if al_num_eq(head(p), off):
            return xa_be_x64_peep_al_del_slot_off(off, tail(al), acc)
        else:
            return xa_be_x64_peep_al_del_slot_off(off, tail(al), cons(p, acc))

# Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
# (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
def xa_be_x64_peep_skip_unref_lbls(xs, ref_m):
    if (pairp(xs) and
        al_num_eq(head(head(xs)), 0) and
        al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, head(xs)))) and
        (not (nth(1, head(xs)) in head(ref_m)))):
        return xa_be_x64_peep_skip_unref_lbls(tail(xs), ref_m)
    else:
        return xs

def xa_be_x64_peep_local_lbl_p(lbl):
    return (
        numberp(lbl) or
        (
            stringp(lbl) and
            (
                al_bool((al_len(lbl) >= 2)) and
                (al_bool(al_num_eq(al_at(lbl, 0), 46)) and al_bool(al_num_eq(al_at(lbl, 1), 76)))
            )
        )
    )

# Collect referenced labels and independently prove which label entries discard incoming flags.
def xa_be_x64_peep_label_info(xs, ref_m, flag_m):
    if (xs is None):
        return cons(ref_m, flag_m)
    else:
        ins = head(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_be_x64_peep_label_info(tail(xs), ref_m, (
                map_put(flag_m, nth(1, ins), True)
                if al_truthy(xa_be_x64_peep_flags_dead_next_p(tail(xs), None, 8))
                else flag_m
            ))
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
            l = nth(2, ins)
            return xa_be_x64_peep_label_info(tail(xs), (ref_m if (l in ref_m) else map_put(ref_m, l, True)), flag_m)
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            l = nth(1, ins)
            return xa_be_x64_peep_label_info(tail(xs), (ref_m if (l in ref_m) else map_put(ref_m, l, True)), flag_m)
        else:
            return xa_be_x64_peep_label_info(tail(xs), ref_m, flag_m)

# Recognize complete arithmetic flag overwrites and AIR ABI calls/returns, which pass no flags.
def xa_be_x64_peep_flag_sink_p(op):
    return (
        al_bool(al_num_eq(op, 9)) or
        (
            al_bool(al_num_eq(op, 10)) or
            (
                al_bool(al_num_eq(op, 11)) or
                (
                    al_bool(al_num_eq(op, 12)) or
                    (
                        al_bool(al_num_eq(op, 13)) or
                        (
                            al_bool(al_num_eq(op, 21)) or
                            (
                                al_bool(al_num_eq(op, 22)) or
                                (
                                    al_bool(al_num_eq(op, 23)) or
                                    (
                                        al_bool(al_num_eq(op, 24)) or
                                        (
                                            al_bool(al_num_eq(op, 25)) or
                                            (
                                                al_bool(al_num_eq(op, 26)) or
                                                (
                                                    al_bool(al_num_eq(op, 27)) or
                                                    (
                                                        al_bool(al_num_eq(op, 28)) or
                                                        (
                                                            al_bool(al_num_eq(op, 31)) or
                                                            (
                                                                al_bool(al_num_eq(op, 32)) or
                                                                (
                                                                    al_bool(al_num_eq(op, 33)) or
                                                                    (al_bool(al_num_eq(op, 69)) or (al_bool(al_num_eq(op, 91)) or al_bool(al_num_eq(op, 163))))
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
    )

# Allow straight-line copies and address calculations between a zero and its flag overwrite.
def xa_be_x64_peep_flag_transp_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 145) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 151) or al_equal(__xar_case_k, 152):
        return True
    else:
        return None

# Look through a bounded run of transparent instructions or to a separately proven jump target.
def xa_be_x64_peep_flags_dead_next_p(rest, flag_m, fuel):
    if ((rest is None) or (fuel <= 0)):
        return None
    else:
        ins = head(rest)
        op = head(ins)
        if al_truthy(xa_be_x64_peep_flag_sink_p(op)):
            return al_bool((not al_truthy(xa_peep_nop_p(ins))))
        elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
            return (al_bool((not (flag_m is None))) and al_bool((nth(1, ins) in flag_m)))
        elif al_truthy(xa_be_x64_peep_flag_transp_p(op)):
            return xa_be_x64_peep_flags_dead_next_p(tail(rest), flag_m, al_wrap((fuel - 1)))
        else:
            return None

# Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
def xa_be_x64_peep_leading_lbl_p(xs, target_lbl):
    if (xs is None):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 0):
            if al_equal(nth(1, ins), target_lbl):
                return True
            else:
                return xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
        elif al_num_eq(op, 51):
            return xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
        else:
            return None

# Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
def xa_be_x64_peep_overwrites_gpr_p(ins1, d):
    op1 = head(ins1)
    if al_num_eq(op1, 1):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool((not al_num_eq(nth(2, ins1), d))))
    elif al_num_eq(op1, 4):
        return al_bool(al_num_eq(nth(1, ins1), d))
    elif al_num_eq(op1, 2):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool((not al_num_eq(nth(2, ins1), d))))
    elif al_num_eq(op1, 14):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool((not al_num_eq(nth(2, ins1), d))))
    elif (al_num_eq(op1, 27) or al_num_eq(op1, 163)):
        return (al_bool(al_num_eq(nth(1, ins1), d)) and al_bool(al_num_eq(nth(2, ins1), d)))
    else:
        return None

# Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
def xa_be_x64_peep_trim_acc_lbl(acc, lbl):
    if (acc is None):
        return acc
    else:
        p0 = head(acc)
        op0 = head(p0)
        if (al_num_eq(op0, 7) and al_equal(nth(1, p0), lbl)):
            return xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        elif (al_num_eq(op0, 5) and al_equal(nth(2, p0), lbl)):
            return xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        elif (al_num_eq(op0, 7) and
            pairp(tail(acc)) and
            al_num_eq(head(head(tail(acc))), 5) and
            al_equal(nth(2, head(tail(acc))), lbl)):
            return cons([5, xa_be_x64_invert_cc(nth(1, head(tail(acc)))), nth(1, p0)], tail(tail(acc)))
        else:
            return acc

def xa_be_x64_peep_single_gpr_def_p(op):
    return (
        al_bool(al_num_eq(op, 1)) or
        (
            al_bool(al_num_eq(op, 2)) or
            (
                al_bool(al_num_eq(op, 4)) or
                (
                    al_bool(al_num_eq(op, 11)) or
                    (
                        al_bool(al_num_eq(op, 12)) or
                        (
                            al_bool(al_num_eq(op, 14)) or
                            (
                                al_bool(al_num_eq(op, 15)) or
                                (
                                    al_bool(al_num_eq(op, 16)) or
                                    (
                                        al_bool(al_num_eq(op, 23)) or
                                        (
                                            al_bool(al_num_eq(op, 24)) or
                                            (
                                                al_bool(al_num_eq(op, 25)) or
                                                (
                                                    al_bool(al_num_eq(op, 26)) or
                                                    (
                                                        al_bool(al_num_eq(op, 27)) or
                                                        (
                                                            al_bool(al_num_eq(op, 29)) or
                                                            (
                                                                al_bool(al_num_eq(op, 30)) or
                                                                (
                                                                    al_bool(al_num_eq(op, 31)) or
                                                                    (
                                                                        al_bool(al_num_eq(op, 32)) or
                                                                        (
                                                                            al_bool(al_num_eq(op, 33)) or
                                                                            (
                                                                                al_bool(al_num_eq(op, 34)) or
                                                                                (
                                                                                    al_bool(al_num_eq(op, 35)) or
                                                                                    (
                                                                                        al_bool(al_num_eq(op, 36)) or
                                                                                        (
                                                                                            al_bool(al_num_eq(op, 37)) or
                                                                                            (
                                                                                                al_bool(al_num_eq(op, 38)) or
                                                                                                (
                                                                                                    al_bool(al_num_eq(op, 40)) or
                                                                                                    (
                                                                                                        al_bool(al_num_eq(op, 42)) or
                                                                                                        (
                                                                                                            al_bool(al_num_eq(op, 44)) or
                                                                                                            (
                                                                                                                al_bool(al_num_eq(op, 56)) or
                                                                                                                (
                                                                                                                    al_bool(al_num_eq(op, 57)) or
                                                                                                                    (
                                                                                                                        al_bool(al_num_eq(op, 58)) or
                                                                                                                        (
                                                                                                                            al_bool(al_num_eq(op, 61)) or
                                                                                                                            (
                                                                                                                                al_bool(al_num_eq(op, 62)) or
                                                                                                                                (
                                                                                                                                    al_bool(al_num_eq(op, 67)) or
                                                                                                                                    (
                                                                                                                                        al_bool(al_num_eq(op, 69)) or
                                                                                                                                        (
                                                                                                                                            al_bool(al_num_eq(op, 70)) or
                                                                                                                                            (
                                                                                                                                                al_bool(al_num_eq(op, 77)) or
                                                                                                                                                (
                                                                                                                                                    al_bool(al_num_eq(op, 78)) or
                                                                                                                                                    (
                                                                                                                                                        al_bool(al_num_eq(op, 80)) or
                                                                                                                                                        (
                                                                                                                                                            al_bool(al_num_eq(op, 84)) or
                                                                                                                                                            (
                                                                                                                                                                al_bool(al_num_eq(op, 93)) or
                                                                                                                                                                (
                                                                                                                                                                    al_bool(al_num_eq(op, 120)) or
                                                                                                                                                                    (
                                                                                                                                                                        al_bool(al_num_eq(op, 132)) or
                                                                                                                                                                        (
                                                                                                                                                                            al_bool(al_num_eq(op, 135)) or
                                                                                                                                                                            (
                                                                                                                                                                                al_bool(al_num_eq(op, 137)) or
                                                                                                                                                                                (
                                                                                                                                                                                    al_bool(al_num_eq(op, 138)) or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_bool(al_num_eq(op, 139)) or
                                                                                                                                                                                        (al_bool(al_num_eq(op, 141)) or (al_bool(al_num_eq(op, 143)) or al_bool(al_num_eq(op, 148))))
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

def xa_be_x64_peep_logic_op_p(op):
    return (
        al_bool(al_num_eq(op, 25)) or
        (
            al_bool(al_num_eq(op, 26)) or
            (
                al_bool(al_num_eq(op, 27)) or
                (al_bool(al_num_eq(op, 31)) or (al_bool(al_num_eq(op, 32)) or al_bool(al_num_eq(op, 33))))
            )
        )
    )

def xa_be_x64_peep_addsub_op_p(op):
    return (
        al_bool(al_num_eq(op, 11)) or
        (al_bool(al_num_eq(op, 12)) or (al_bool(al_num_eq(op, 23)) or al_bool(al_num_eq(op, 24))))
    )

def xa_be_x64_peep_fold_lea_load(ins, ins1):
    r = nth(1, ins)
    base = nth(2, ins)
    disp = nth(3, ins)
    op1 = head(ins1)
    if ((al_num_eq(op1, 40) or al_num_eq(op1, 42) or al_num_eq(op1, 44) or al_num_eq(op1, 120)) and
        al_num_eq(nth(1, ins1), r) and
        al_num_eq(nth(2, ins1), r) and
        (not al_num_eq(nth(3, ins1), r)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(base, nth(3, ins1)))):
        t4 = tail(tail(tail(tail(ins1))))
        disp2 = (head(t4) if pairp(t4) else 0)
        sum_2 = (disp + disp2)
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            if al_num_eq(sum_2, 0):
                return [op1, r, base, nth(3, ins1)]
            else:
                return [op1, r, base, nth(3, ins1), sum_2]
        else:
            return None
    elif ((al_num_eq(op1, 2) or al_num_eq(op1, 38) or al_num_eq(op1, 135) or al_num_eq(op1, 143)) and
        al_num_eq(nth(1, ins1), r) and
        al_num_eq(nth(2, ins1), r)):
        sum_2 = (disp + nth(3, ins1))
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            return [op1, r, base, sum_2]
        else:
            return None
    else:
        return None

# Retarget an address calculation copied back to its base when the next instruction kills the temporary.
def xa_be_x64_peep_fold_lea_copy(ins, rest):
    mv = head(rest)
    tmp = nth(1, ins)
    base = nth(2, ins)
    if (al_num_eq(head(mv), 1) and
        al_num_eq(nth(1, mv), base) and
        al_num_eq(nth(2, mv), tmp) and
        (not al_num_eq(base, tmp)) and
        (not (al_num_eq(base, 4) or al_num_eq(base, 5) or al_num_eq(tmp, 4) or al_num_eq(tmp, 5))) and
        pairp(tail(rest))):
        kill = head(tail(rest))
        k_op = head(kill)
        if ((al_num_eq(k_op, 1) or al_num_eq(k_op, 4) or al_num_eq(k_op, 14)) and
            al_num_eq(nth(1, kill), tmp) and
            (al_num_eq(k_op, 4) or (not al_num_eq(nth(2, kill), tmp)))):
            return [14, base, base, nth(3, ins)]
        else:
            return None
    else:
        return None

def xa_be_x64_peep_run(xs, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        r1 = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            lbl = nth(1, ins)
            acc1 = xa_be_x64_peep_trim_acc_lbl(acc, nth(1, ins))
            if ((not al_truthy(has_jtbl_p)) and
                al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) and
                (not (lbl in head(ref_m)))):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc1))
            else:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc1))
        elif al_equal(__xar_case_k, 51):
            return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, cons(ins, acc))
        elif al_equal(__xar_case_k, 1):
            d = nth(1, ins)
            s = nth(2, ins)
            fcl = (
                xa_be_x64_peep_fold_lea_load([14, d, s, 0], head(r1))
                if (pairp(r1) and (not al_num_eq(d, 4)) and (not al_num_eq(d, 5)) and (not al_num_eq(d, s)))
                else None
            )
            if al_num_eq(d, s):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
            elif (not (fcl is None)):
                return xa_be_x64_peep_run(cons(fcl, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
            elif ((not al_num_eq(d, 4)) and
                (not al_num_eq(d, 5)) and
                pairp(r1) and
                al_truthy(xa_be_x64_peep_overwrites_gpr_p(head(r1), d))):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
            elif (pairp(r1) and al_num_eq(head(head(r1)), 31) and al_num_eq(nth(1, head(r1)), d)):
                ins1 = head(r1)
                imm = nth(2, ins1)
                r2 = tail(r1)
                cur_and = (None if (and_m is None) else xa_be_x64_peep_al_get(d, and_m))
                next_cmp_p = (
                    (
                        (
                            (
                                (
                                    lambda op2:
                                        (
                                            (al_bool(al_num_eq(op2, 10)) and al_bool(al_num_eq(nth(1, head(r2)), d))) or
                                            (
                                                al_bool(al_num_eq(op2, 22)) and
                                                (al_bool(al_num_eq(nth(1, head(r2)), d)) or al_bool(al_num_eq(nth(2, head(r2)), d)))
                                            )
                                        )
                                )(head(head(r2)))
                                if pairp(r2)
                                else None
                            )
                            if al_num_eq(tail(cur_and), imm)
                            else None
                        )
                        if al_num_eq(head(cur_and), s)
                        else None
                    )
                    if (not (cur_and is None))
                    else None
                )
                if al_truthy(next_cmp_p):
                    return xa_be_x64_peep_run(r2, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                    am1 = cons(
                        cons(d, cons(s, imm)),
                        (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                    )
                    sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                    return xa_be_x64_peep_run(r2, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("logic"), d), cons(ins1, cons(ins, acc)))
            elif ((not (copy_m is None)) and
                al_truthy((
                    lambda c1, c2:
                        (
                            (al_bool((not (c1 is None))) and al_bool(al_num_eq(c1, s))) or
                            (al_bool((not (c2 is None))) and al_bool(al_num_eq(c2, d)))
                        )
                )(xa_be_x64_peep_al_get(d, copy_m), xa_be_x64_peep_al_get(s, copy_m)))):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            elif ((not al_num_eq(d, 4)) and
                (not al_num_eq(s, 4)) and
                (not al_num_eq(d, 5)) and
                (not al_num_eq(s, 5)) and
                pairp(r1) and
                (al_num_eq(head(head(r1)), 11) or al_num_eq(head(head(r1)), 12)) and
                al_num_eq(nth(1, head(r1)), d) and
                al_truthy((
                    lambda disp:
                        (
                            xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                            if al_truthy(xa_be_x64_i32_fits(disp))
                            else None
                        )
                )((nth(2, head(r1)) if al_num_eq(head(head(r1)), 11) else al_wrap((0 - nth(2, head(r1)))))))):
                disp = (nth(2, head(r1)) if al_num_eq(head(head(r1)), 11) else al_wrap((0 - nth(2, head(r1)))))
                if al_num_eq(disp, 0):
                    return xa_be_x64_peep_run(cons(ins, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    return xa_be_x64_peep_run(cons([14, d, s, disp], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            else:
                cm1 = cons(cons(d, s), (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None)))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 2):
            r = nth(1, ins)
            base = nth(2, ins)
            off = nth(3, ins)
            if (al_num_eq(base, 5) and (off < 0) and (off >= safe_slot_min)):
                cached = (None if (slot_m is None) else xa_be_x64_peep_al_get(off, slot_m))
                if ((not (cached is None)) and al_num_eq(cached, r)):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                elif (not (cached is None)):
                    return xa_be_x64_peep_run(cons([1, r, cached], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                else:
                    cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
                    am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                    sm0 = (
                        None
                        if (slot_m is None)
                        else xa_be_x64_peep_al_del_slot_reg(r, xa_be_x64_peep_al_del_slot_off(off, slot_m, None), None)
                    )
                    sm1 = (sm0 if al_num_eq(r, 5) else cons(cons(off, r), sm0))
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            else:
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 3):
            base = nth(1, ins)
            off = nth(2, ins)
            r = nth(3, ins)
            if (not al_num_eq(base, 5)):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            elif ((off < 0) and (off >= safe_slot_min)):
                cached = (None if (slot_m is None) else xa_be_x64_peep_al_get(off, slot_m))
                if ((not (cached is None)) and al_num_eq(cached, r)):
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                else:
                    sm0 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_off(off, slot_m, None))
                    sm1 = (sm0 if al_num_eq(r, 5) else cons(cons(off, r), sm0))
                    return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, last_flags, cons(ins, acc))
            else:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 4):
            r = nth(1, ins)
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
            sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, slot_m, None))
            if (al_equal(nth(2, ins), 0) and al_truthy(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8))):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("logic"), r), cons([163, r, r], acc))
            else:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 5):
            r1s = (r1 if al_truthy(has_jtbl_p) else xa_be_x64_peep_skip_unref_lbls(r1, ref_m))
            if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(2, ins))):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            elif (pairp(r1s) and
                al_num_eq(head(head(r1s)), 7) and
                al_truthy(xa_be_x64_peep_leading_lbl_p(tail(r1s), nth(2, ins)))):
                tgt2 = nth(1, head(r1s))
                inv = [5, xa_be_x64_invert_cc(nth(1, ins)), tgt2]
                return xa_be_x64_peep_run(tail(r1s), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, (acc if al_truthy(xa_be_x64_peep_leading_lbl_p(tail(r1s), tgt2)) else cons(inv, acc)))
            else:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 7):
            if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(1, ins))):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            elif (pairp(acc) and
                al_num_eq(head(head(acc)), 5) and
                al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(2, head(acc))))):
                inv = [5, xa_be_x64_invert_cc(nth(1, head(acc))), nth(1, ins)]
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(inv, tail(acc)))
            else:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 22):
            return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 28):
            if ((not (last_flags is None)) and
                al_num_eq(nth(1, ins), nth(2, ins)) and
                al_num_eq(tail(last_flags), nth(1, ins)) and
                al_eq(head(last_flags), sym("logic"))):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            else:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 14):
            folded = (
                al_or(
                    xa_be_x64_peep_fold_lea_copy(ins, r1),
                    lambda: xa_be_x64_peep_fold_lea_load(ins, head(r1))
                )
                if pairp(r1)
                else None
            )
            if (not (folded is None)):
                r = nth(1, folded)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(r, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(r, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(r, slot_m, None))
                return xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(folded, acc))
            elif (pairp(r1) and
                al_truthy((
                    lambda d, base, ins1:
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    lambda sum_2:
                                                        (
                                                            xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                                                            if al_truthy(xa_be_x64_i32_fits(sum_2))
                                                            else None
                                                        )
                                                )((nth(3, ins) + (nth(2, ins1) if al_num_eq(head(ins1), 11) else al_wrap((0 - nth(2, ins1))))))
                                                if al_num_eq(nth(1, ins1), d)
                                                else None
                                            )
                                            if (al_num_eq(head(ins1), 11) or al_num_eq(head(ins1), 12))
                                            else None
                                        )
                                        if (not al_num_eq(base, 5))
                                        else None
                                    )
                                    if (not al_num_eq(base, 4))
                                    else None
                                )
                                if (not al_num_eq(d, 5))
                                else None
                            )
                            if (not al_num_eq(d, 4))
                            else None
                        )
                )(nth(1, ins), nth(2, ins), head(r1)))):
                d = nth(1, ins)
                base = nth(2, ins)
                ins1 = head(r1)
                sum_2 = (nth(3, ins) + (nth(2, ins1) if al_num_eq(head(ins1), 11) else al_wrap((0 - nth(2, ins1)))))
                if (al_num_eq(sum_2, 0) and al_num_eq(d, base)):
                    return xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                elif al_num_eq(sum_2, 0):
                    return xa_be_x64_peep_run(cons([1, d, base], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    return xa_be_x64_peep_run(cons([14, d, base, sum_2], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            else:
                d = nth(1, ins)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (al_num_eq(nth(2, ins), 5) and (nth(3, ins) < 0)) else (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None)))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 145):
            if (al_num_eq(nth(1, ins), 8) and
                al_num_eq(nth(2, ins), nth(3, ins)) and
                pairp(r1) and
                al_num_eq(head(head(r1)), 31) and
                al_num_eq(nth(1, head(r1)), nth(2, ins)) and
                al_num_eq(nth(2, head(r1)), 255)):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            else:
                d = nth(2, ins)
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140):
            d = nth(2, ins)
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
            sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
            return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 114):
            return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 115):
            if (not al_num_eq(nth(1, ins), 5)):
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            else:
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            d = nth(1, ins)
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
            sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
            return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, (None if al_truthy(xa_peep_nop_p(ins)) else cons(sym("logic"), d)), cons(([163, d, d] if (al_num_eq(op, 27) and al_num_eq(d, nth(2, ins))) else ins), acc))
        elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12):
            d = nth(1, ins)
            if ((not al_num_eq(d, 4)) and
                (not al_num_eq(d, 5)) and
                pairp(r1) and
                (al_num_eq(head(head(r1)), 11) or al_num_eq(head(head(r1)), 12)) and
                al_num_eq(nth(1, head(r1)), d) and
                al_truthy((
                    lambda op1:
                        (
                            lambda d1:
                                (
                                    lambda d2:
                                        (
                                            lambda delta:
                                                (
                                                    (xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8) if (delta <= 2147483647) else None)
                                                    if (delta >= -2147483647)
                                                    else None
                                                )
                                        )(al_wrap((d1 + d2)))
                                )((nth(2, head(r1)) if al_num_eq(op1, 11) else al_wrap((0 - nth(2, head(r1))))))
                        )((nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins)))))
                )(head(head(r1))))):
                op1 = head(head(r1))
                d1 = (nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins))))
                d2 = (nth(2, head(r1)) if al_num_eq(op1, 11) else al_wrap((0 - nth(2, head(r1)))))
                delta = al_wrap((d1 + d2))
                if al_num_eq(delta, 0):
                    return xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                else:
                    folded = ([11, d, delta] if (delta > 0) else [12, d, al_wrap((0 - delta))])
                    return xa_be_x64_peep_run(cons(folded, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
            else:
                cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148):
            d = nth(1, ins)
            cm1 = (None if (copy_m is None) else xa_be_x64_peep_al_del_copy(d, copy_m, None))
            am1 = (None if (and_m is None) else xa_be_x64_peep_al_del_and(d, and_m, None))
            sm1 = (None if (slot_m is None) else xa_be_x64_peep_al_del_slot_reg(d, slot_m, None))
            return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
        else:
            return xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc))

def xa_be_x64_fn_has_jtbl_or_fp_p(blks, i, n, has_sw, has_fp):
    if (i >= n):
        return cons(has_sw, has_fp)
    else:
        blk = xa_air_v_blk_at(blks, i)
        tm = xa_air_blk_term(blk)
        sw1 = (
            has_sw
            if al_truthy(has_sw)
            else (al_bool((not (tm is None))) and al_equal(str(xa_air_term_op(tm)), "switch"))
        )
        fp1 = (
            has_fp
            if al_truthy(has_fp)
            else xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)))
        )
        return xa_be_x64_fn_has_jtbl_or_fp_p(blks, al_wrap((i + 1)), n, sw1, fp1)

def xa_be_x64_blk_has_fp_get_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy((
        lambda op:
            (al_eq(op, sym("l.fp.get")) or al_equal(op, "l.fp.get"))
    )(xa_air_inst_op(xa_air_v_inst_at(insts, i)))):
        return True
    else:
        return xa_be_x64_blk_has_fp_get_p(insts, al_wrap((i + 1)), n)

# Run the x86 peephole with label and frame-slot facts gathered for this function.
def xa_be_x64_peephole(ir_list, fr, has_jtbl_p, has_fp_get_p):
    if (ir_list is None):
        return ir_list
    else:
        ref_m = xa_be_x64_peep_label_info(ir_list, {}, {})
        safe_slot_min = (0 if al_truthy(has_fp_get_p) else (xa_be_x64_fr_tmp3(fr) if (xa_be_x64_fr_alloca_base(fr) < 0) else -1000000000))
        return xa_be_x64_peep_run(ir_list, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None)

# Check whether any instruction in `ir` addresses [rbp + disp] with disp < limit
def xa_be_x64_ins_rbp_below_p(ins, limit):
    if (not pairp(ins)):
        return None
    else:
        op = head(ins)
        if (al_num_eq(op, 2) or
            al_num_eq(op, 14) or
            al_num_eq(op, 38) or
            al_num_eq(op, 81) or
            al_num_eq(op, 95) or
            al_num_eq(op, 97) or
            al_num_eq(op, 114) or
            al_num_eq(op, 135) or
            al_num_eq(op, 143) or
            al_num_eq(op, 106) or
            al_num_eq(op, 111) or
            al_num_eq(op, 121) or
            al_num_eq(op, 126) or
            al_num_eq(op, 127) or
            al_num_eq(op, 134) or
            al_num_eq(op, 171)):
            return (al_equal(nth(2, ins), 5) and (numberp(nth(3, ins)) and al_bool((nth(3, ins) < limit))))
        elif (al_num_eq(op, 3) or
            al_num_eq(op, 39) or
            al_num_eq(op, 72) or
            al_num_eq(op, 73) or
            al_num_eq(op, 74) or
            al_num_eq(op, 96) or
            al_num_eq(op, 98) or
            al_num_eq(op, 115) or
            al_num_eq(op, 136) or
            al_num_eq(op, 142) or
            al_num_eq(op, 144) or
            al_num_eq(op, 107) or
            al_num_eq(op, 122) or
            al_num_eq(op, 128) or
            al_num_eq(op, 151)):
            return (al_equal(nth(1, ins), 5) and (numberp(nth(2, ins)) and al_bool((nth(2, ins) < limit))))
        elif al_num_eq(op, 148):
            return (al_equal(nth(2, ins), 5) and (numberp(nth(5, ins)) and al_bool((nth(5, ins) < limit))))
        elif (al_num_eq(op, 40) or al_num_eq(op, 42) or al_num_eq(op, 44) or al_num_eq(op, 120)):
            t4 = tail(tail(tail(tail(ins))))
            return (
                al_equal(nth(2, ins), 5) and
                (pairp(t4) and (numberp(head(t4)) and al_bool((head(t4) < limit))))
            )
        elif (al_num_eq(op, 41) or al_num_eq(op, 43) or al_num_eq(op, 45)):
            t4 = tail(tail(tail(tail(ins))))
            return (
                al_equal(nth(1, ins), 5) and
                (pairp(t4) and (numberp(head(t4)) and al_bool((head(t4) < limit))))
            )
        else:
            return None

def xa_be_x64_ir_uses_rbp_below_p(ir, limit):
    if (ir is None):
        return None
    elif al_truthy(xa_be_x64_ins_rbp_below_p(head(ir), limit)):
        return True
    else:
        return xa_be_x64_ir_uses_rbp_below_p(tail(ir), limit)

def xa_be_x64_patch_prologue_sub(xs, old_sub, new_sub, seen_pro, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_truthy(seen_pro) and
            al_num_eq(op, 12) and
            al_num_eq(nth(1, ins), 4) and
            al_num_eq(nth(2, ins), old_sub)):
            if (new_sub > 0):
                return xa_rev_prepend(acc, cons([12, 4, new_sub], tail(xs)))
            else:
                return xa_rev_prepend(acc, tail(xs))
        elif (al_truthy(seen_pro) and al_num_eq(op, 0)):
            return xa_rev_prepend(acc, xs)
        else:
            return xa_be_x64_patch_prologue_sub(tail(xs), old_sub, new_sub, (
                seen_pro
                if al_truthy(seen_pro)
                else (
                    al_bool(al_num_eq(op, 1)) and
                    (al_bool(al_num_eq(nth(1, ins), 5)) and al_bool(al_num_eq(nth(2, ins), 4)))
                )
            ), cons(ins, acc))

def xa_be_x64_trim_frame(ir_list, fr):
    pos_prof = xa_be_x64_fr_pos_after_prof(fr)
    top_used = xa_be_x64_fr_top_used(fr)
    if (al_truthy(xa_be_x64_fr_frameless_p(fr)) or
        (xa_be_x64_fr_alloca_base(fr) < 0) or
        (pos_prof is None) or
        (top_used is None)):
        return ir_list
    else:
        old_raw_sub = xa_be_x64_fr_raw_sub(fr)
        new_tot = xa_be_x64_align_up(pos_prof, 16)
        new_raw_sub = al_wrap((new_tot - top_used))
        if ((new_raw_sub >= 0) and
            (new_raw_sub < old_raw_sub) and
            (not al_truthy(xa_be_x64_ir_uses_rbp_below_p(ir_list, al_wrap((0 - pos_prof)))))):
            return xa_be_x64_patch_prologue_sub(ir_list, old_raw_sub, new_raw_sub, None, None)
        else:
            return ir_list

def xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1):
    blks = xa_air_fn_blocks(air_l_fn)
    layout = xa_air_opt_loop_layout(emit_ord, blks, bmap, None, None)
    ctx = [
        fn_lbl_map,
        data_map,
        loc_map,
        vmap,
        fr,
        ra_res,
        blk_lbl_map,
        bmap,
        use_cnt_m,
        bjoin_m,
        tail(layout),
        xa_be_x64_save_plan_map(xa_air_ra_res_save_plan(ra_res), {})
    ]
    st0 = [None, None, cmod1]
    st1 = xa_be_x64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0)
    st2 = xa_be_x64_emit_entry_params(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st1)
    st3 = xa_be_x64_lower_blks_loop(head(layout), air_l_fn, ctx, st2)
    ir_raw = xa_append_fast(reverse(nth(0, st3)), reverse(nth(1, st3)))
    sf = xa_be_x64_fn_has_jtbl_or_fp_p(blks, 0, xa_air_v_nblks(blks), None, None)
    ir_peep = xa_be_x64_peephole(ir_raw, fr, head(sf), tail(sf))
    ir_list = xa_be_x64_gcd(xa_be_x64_trim_frame(ir_peep, fr), fr, cmod1, nth(2, st3), xa_be_x64_gcd_last(nth(1, st3)))
    return cons(ir_list, nth(2, st3))

# Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
# mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
# sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
def xa_be_x64_gcd_split(xs, n_tot, roots, k, phase, acc):
    if (xs is None):
        return None
    else:
        ins = head(xs)
        __xar_case_k = phase
        if al_equal(__xar_case_k, 0):
            if al_num_eq(head(ins), 0):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [70, 11, 504]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [22, 4, 11]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [5, "be", "rt_sb_stack_err"]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
            elif al_equal(ins, [18, 5]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 1, cons(ins, acc))
            else:
                return None
        elif al_equal(__xar_case_k, 1):
            if al_equal(ins, [1, 5, 4]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 2, cons(ins, acc))
            else:
                return None
        elif al_equal(__xar_case_k, 2):
            if al_equal(ins, [20, n_tot]):
                return xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 3, cons([20, k], acc))
            else:
                return None
        elif al_equal(__xar_case_k, 3):
            if (not (roots is None)):
                if al_equal(ins, [18, xa_be_x64_gpr_id(head(roots))]):
                    return xa_be_x64_gcd_split(tail(xs), n_tot, tail(roots), k, 3, cons(ins, acc))
                else:
                    return None
            else:
                return xa_be_x64_gcd_skip_nils(xs, al_wrap((n_tot - k)), acc)
        else:
            return None

# Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
def xa_be_x64_gcd_skip_nils(xs, n, acc):
    if (n > 0):
        if ((not (xs is None)) and al_equal(head(xs), [20, 7])):
            return xa_be_x64_gcd_skip_nils(tail(xs), al_wrap((n - 1)), acc)
        else:
            return None
    elif ((not (xs is None)) and
        al_num_eq(head(head(xs)), 12) and
        al_equal(nth(1, head(xs)), 4) and
        numberp(nth(2, head(xs)))):
        return [acc, nth(2, head(xs)), tail(xs)]
    else:
        return [acc, 0, xs]

# Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
# of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
# safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
def xa_be_x64_gcd(ir, fr, cmod_in, cmod_out, cold_first):
    if ((not al_truthy(xa_be_x64_fr_counted_p(fr))) or
        al_truthy(xa_be_x64_fr_frameless_p(fr)) or
        (not al_truthy(xa_cmod_o2_p(cmod_out)))):
        return ir
    else:
        n_tot = xa_be_x64_fr_n_tot(fr)
        roots = xa_be_x64_fr_saved_roots(fr)
        k = xa_list_len(roots)
        sp = (xa_be_x64_gcd_split(ir, n_tot, roots, k, 0, None) if (k < n_tot) else None)
        dyn = (
            None
            if (sp is None)
            else xa_gcd_run(
                [nth(2, sp)],
                n_tot,
                k,
                xa_cmod_xcmdata(cmod_out),
                xa_cmod_xcmdata(cmod_in),
                {},
                xa_be_x64_gcd_cold_idx(nth(2, sp), cold_first, 0)
            )
        )
        if (dyn is None):
            return ir
        else:
            sub = al_wrap((al_wrap((8 * al_wrap((n_tot - k)))) + nth(1, sp)))
            pre = xa_be_x64_gcd_set_count(nth(0, sp), k, nth(2, dyn), None)
            acc = (cons([12, 4, sub], pre) if (sub > 0) else pre)
            return reverse(xa_gcd_rewrite(nth(2, sp), None, 0, nth(1, dyn), xa_gcd_emit_fills(head(dyn), 0, acc)))

# Last element of a list (the first instruction of a reversed cold-code accumulator), or nil.
def xa_be_x64_gcd_last(xs):
    if (xs is None):
        return None
    elif (tail(xs) is None):
        return head(xs)
    else:
        return xa_be_x64_gcd_last(tail(xs))

# Index in XS of the label instruction COLD-FIRST that starts the out-of-line cold code (xa-gcd-run treats safepoints
# from there on as slow paths), or a huge index when it is absent or not a label.
def xa_be_x64_gcd_cold_idx(xs, cold_first, i):
    if ((xs is None) or (not pairp(cold_first)) or (not al_eq(head(cold_first), 0))):
        return 1073741824
    elif (al_eq(head(head(xs)), 0) and al_equal(head(xs), cold_first)):
        return i
    else:
        return xa_be_x64_gcd_cold_idx(tail(xs), cold_first, al_wrap((i + 1)))

# Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
# xa-gcd-run chose (k in running mode, the largest needed count in static mode).
def xa_be_x64_gcd_set_count(xs, k, c, acc):
    if al_num_eq(k, c):
        return xs
    elif (xs is None):
        return reverse(acc)
    elif al_equal(head(xs), [20, k]):
        return xa_rev_prepend(acc, cons([20, c], tail(xs)))
    else:
        return xa_be_x64_gcd_set_count(tail(xs), k, c, cons(head(xs), acc))

def xa_be_x64_emit_fn_body(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, emit_ord, target, clo_self_vids, cmod1):
    return xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, None, emit_ord, target, clo_self_vids, cmod1)

# Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
# a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
def xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target):
    wide_site = xa_be_x64_wide_abi_site(air_l_fn)
    if (wide_site is None):
        return xa_be_x64_compile_fn_ra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target)
    else:
        return xa_air_err(("x64 SIMD: 256-bit vector crosses a function boundary as " + (wide_site + (" in " + str(xa_air_fn_name(air_l_fn))))))

# Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
# emission with automatic framed retry on negative-rbp access, and IR check.
def xa_be_x64_compile_fn_ra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target):
    mir_res = xa_be_x64_build_mir(air_l_fn, target)
    mfn = nth(0, mir_res)
    vmap = nth(1, mir_res)
    vrep_m = nth(2, mir_res)
    bmap = nth(3, mir_res)
    clo_self_vids = nth(4, mir_res)
    ra_res = (
        xa_air_ra_allocate_fast_opts(mfn, target, check_p)
        if al_truthy(fast_ra_p)
        else xa_air_ra_allocate_opts(mfn, target, check_p)
    )
    ra_chk = (xa_air_ra_check_result(mfn, target, ra_res) if al_truthy(check_p) else [True, None])
    if (nth(0, ra_chk) is None):
        return xa_air_err(("Post-RA check failed in " + (xa_air_fn_name(air_l_fn) + (": " + xa_be_x64_join_errs(nth(1, ra_chk))))))
    else:
        fname = xa_air_fn_name(air_l_fn)
        fn_lbl = xa_be_x64_fn_lbl(fname, fn_lbl_map)
        fattrs = xa_air_fn_attrs(air_l_fn)
        noguard_p = xa_air_v_has_attr_p(fattrs, "noguard")
        entry_aliases = xa_be_x64_fn_entry_aliases(fattrs, None)
        blks = xa_air_fn_blocks(air_l_fn)
        nblks = xa_air_v_nblks(blks)
        bl_res = xa_be_x64_alloc_blk_lbls(0, nblks, {}, cmod)
        blk_lbl_map = head(bl_res)
        cmod1 = tail(bl_res)
        loc_map = xa_air_ra_res_loc_map(ra_res)
        use_cnt_m = xa_be_x64_count_fn_uses_blks(blks, 0, nblks, {})
        bjoin_m = xa_be_x64_build_bool_joins(blks, 0, nblks, use_cnt_m, {})
        emit_ord = xa_be_x64_partition_cold_order_ex(xa_air_ra_res_order(ra_res), blks, bjoin_m, None, None)
        fr0 = xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("try-frameless"))
        res0 = xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr0, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1)
        need_retry = (xa_be_x64_ir_uses_neg_rbp_p(head(res0)) if al_truthy(xa_be_x64_fr_frameless_p(fr0)) else None)
        fr = (
            xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("force-frame"))
            if al_truthy(need_retry)
            else fr0
        )
        res1 = (
            xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1)
            if al_truthy(need_retry)
            else res0
        )
        ir_list = head(res1)
        new_cmod = tail(res1)
        n_vregs = al_len(xa_air_ra_mfn_vregs(mfn))
        n_gc_slots = xa_be_x64_fr_n_tot(fr)
        tot_bytes = xa_be_x64_fr_tot_bytes(fr)
        pushi0 = xa_be_x64_ir_first_pushi(ir_list)
        n_gc_min = (
            xa_list_len(xa_be_x64_fr_saved_roots(fr))
            if (numberp(pushi0) and (pushi0 < n_gc_slots) and al_truthy(xa_cmod_o2_p(cmod1)))
            else n_gc_slots
        )
        chk = (
            xa_be_x64_check_ir_opts(ir_list, xa_be_x64_fr_counted_p(fr), n_gc_min, noguard_p)
            if al_truthy(check_p)
            else cons(True, None)
        )
        if (head(chk) is None):
            return xa_air_err(("Post-emission IR check failed in " + (fname + (": " + xa_be_x64_join_errs(tail(chk))))))
        else:
            return xa_air_ok([ir_list, new_cmod, [n_vregs, n_gc_slots, tot_bytes, xa_air_ra_res_mode(ra_res)]])

def xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p):
    return xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64())

# Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
def xa_be_x64_compile_fn(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p):
    return xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, True)

# Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
def xa_be_x64_build_data_map_loop(entries, dm):
    if (entries is None):
        return dm
    else:
        d = head(entries)
        return xa_be_x64_build_data_map_loop(tail(entries), map_put(dm, str(nth(0, d)), [str(nth(1, d)), nth(2, d)]))

# Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
def xa_be_x64_compile_mod_loop_tgt(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, acc):
    if (funcs is None):
        return xa_air_ok([reverse(acc), cmod])
    else:
        res = xa_be_x64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target)
        if al_truthy(xa_air_err_p(res)):
            return res
        else:
            payload = tail(res)
            fn_ir = nth(0, payload)
            cmod1 = nth(1, payload)
            return xa_be_x64_compile_mod_loop_tgt(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, cons(fn_ir, acc))

# Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
def xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, acc):
    return xa_be_x64_compile_mod_loop_tgt(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64(), acc)

# Compile a module's function list with post-RA and post-emission checks enabled.
def xa_be_x64_compile_mod_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, acc):
    return xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, True, acc)

# Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
def xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, verify_p, check_p):
    vres = (xa_air_verify_mod_opts(air_l_mod, allow_priv_p) if al_truthy(verify_p) else [True, None])
    if (nth(0, vres) is None):
        return xa_air_err(("AIR module verification failed: " + xa_be_x64_join_errs(nth(1, vres))))
    else:
        dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), {})
        return xa_be_x64_compile_mod_loop_opts(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p, None)

# Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
def xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p):
    return xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, True, True)

# Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
def xa_be_x64_compile_mod(air_l_mod, fn_lbl_map, cmod, fast_ra_p):
    return xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, None)

# Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
def xa_be_x64_jit_ext_tbl(symalist, tbl):
    if (symalist is None):
        return tbl
    else:
        ent = head(symalist)
        return xa_be_x64_jit_ext_tbl(tail(symalist), map_put(tbl, head(ent), tail(ent)))

# Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
# reference to a local definition can never be pre-bound to a same-named runtime address.
def xa_be_x64_jit_seed_tbl(symalist, local_lbls, tbl):
    if (symalist is None):
        return tbl
    else:
        ent = head(symalist)
        return xa_be_x64_jit_seed_tbl(tail(symalist), local_lbls, (tbl if (head(ent) in local_lbls) else xa_lbl_put(head(ent), tail(ent), tbl)))

# Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
def xa_be_x64_jit_lookup_ext(sym_2, ext_tbl):
    hit = ext_tbl.get(sym_2)
    if (hit is None):
        raise RuntimeError(("Unknown x86-64 JIT symbol: " + str(sym_2)))
    else:
        return hit

# True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
# reaches `addr` without signed 32-bit displacement overflow.
def xa_be_x64_jit_rel32_safe_p(addr, jitvbase):
    return (
        al_bool(((addr - (jitvbase + 33619968)) >= -2147483648)) and
        al_bool(((addr - jitvbase) <= 2147483647))
    )

# Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
def xa_be_x64_jit_collect_lbls(insts, tbl):
    if (insts is None):
        return tbl
    else:
        ins = head(insts)
        if (pairp(ins) and al_num_eq(head(ins), 0) and stringp(nth(1, ins))):
            return xa_be_x64_jit_collect_lbls(tail(insts), map_put(tbl, nth(1, ins), True))
        else:
            return xa_be_x64_jit_collect_lbls(tail(insts), tbl)

# Record the string labels of every normalized function IR in `irs`.
def xa_be_x64_jit_collect_irs_lbls(irs, tbl):
    if (irs is None):
        return tbl
    else:
        return xa_be_x64_jit_collect_irs_lbls(tail(irs), xa_be_x64_jit_collect_lbls(head(irs), tbl))

# Normalize every function IR in `irs` to numeric opcodes, preserving order.
def xa_be_x64_jit_norm_irs(irs, acc):
    if (irs is None):
        return reverse(acc)
    else:
        return xa_be_x64_jit_norm_irs(tail(irs), cons(xa_norm_insts(head(irs)), acc))

# External target of a label operand: a string label not defined by the unit itself, else nil.
def xa_be_x64_jit_ext_target(lbl, local_lbls):
    if (stringp(lbl) and (not (lbl in local_lbls))):
        return lbl
    else:
        return None

# Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
# macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
def xa_be_x64_cmod_reset_code(mod):
    return cons(None, cons(None, tail(tail(mod))))

# Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
def xa_be_x64_cmod_reset_hot(mod):
    return cons(None, tail(mod))

# Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
def xa_be_x64_cmod_set_pure_o2(mod, o2val):
    return xa_cmod_with_v(mod, map_put(map_put(tail(tail(tail(mod))), 20, True), 21, o2val))

# First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
def xa_be_x64_jit_free_ven_id(id, local_lbls, ext_tbl):
    vlbl = (".Ljit_ven_" + str(id))
    if ((vlbl in local_lbls) or (vlbl in ext_tbl)):
        return xa_be_x64_jit_free_ven_id(al_wrap((id + 1)), local_lbls, ext_tbl)
    else:
        return id

# Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
# `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
# Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
def xa_be_x64_jit_add_veneer(sym_2, jc, next_id, ven_map, ven_rev):
    hit = ven_map.get(sym_2)
    if (not (hit is None)):
        return [hit, next_id, ven_map, ven_rev]
    else:
        addr = xa_be_x64_jit_lookup_ext(sym_2, nth(1, jc))
        vid = xa_be_x64_jit_free_ven_id(next_id, nth(0, jc), nth(1, jc))
        vlbl = (".Ljit_ven_" + str(vid))
        ven_rev2 = cons([46, addr], cons([46, 796855659068007935], cons([0, vlbl], ven_rev)))
        return [vlbl, al_wrap((vid + 1)), map_put(ven_map, sym_2, vlbl), ven_rev2]

# Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
# short rel8 forms are widened since external targets are never within rel8 range.
def xa_be_x64_jit_rw_branch(wop, cc, ext, jc, next_id, ven_map, ven_rev, acc):
    addr = xa_be_x64_jit_lookup_ext(ext, nth(1, jc))
    if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, nth(2, jc))):
        return [cons(([wop, ext] if (cc is None) else [wop, cc, ext]), acc), next_id, ven_map, ven_rev]
    else:
        vr = xa_be_x64_jit_add_veneer(ext, jc, next_id, ven_map, ven_rev)
        vlbl = nth(0, vr)
        return [cons(([wop, vlbl] if (cc is None) else [wop, cc, vlbl]), acc), nth(1, vr), nth(2, vr), nth(3, vr)]

# Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
# (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
# through r11, and external `quad-label` words become absolute quads.
def xa_be_x64_jit_rw_ins(ins, jc, next_id, ven_map, ven_rev, acc):
    op = head(ins)
    local_lbls = nth(0, jc)
    ext_tbl = nth(1, jc)
    jitvbase = nth(2, jc)
    if (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 9)):
        ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            return xa_be_x64_jit_rw_branch((9 if al_num_eq(op, 9) else 7), None, ext, jc, next_id, ven_map, ven_rev, acc)
    elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
        ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            return xa_be_x64_jit_rw_branch(5, nth(1, ins), ext, jc, next_id, ven_map, ven_rev, acc)
    elif (al_num_eq(op, 15) or al_num_eq(op, 16)):
        ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl)
            reg = nth(1, ins)
            if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase)):
                return [cons(ins, acc), next_id, ven_map, ven_rev]
            elif al_num_eq(op, 15):
                return [cons([4, reg, addr], acc), next_id, ven_map, ven_rev]
            else:
                return [cons([2, reg, reg, 0], cons([4, reg, addr], acc)), next_id, ven_map, ven_rev]
    elif al_num_eq(op, 17):
        ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl)
            reg = nth(2, ins)
            if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase)):
                return [cons(ins, acc), next_id, ven_map, ven_rev]
            elif al_num_eq(reg, 11):
                raise RuntimeError("x86-64 JIT far mov-ripr from r11 unsupported")
            else:
                return [cons([3, 11, 0, reg], cons([4, 11, addr], acc)), next_id, ven_map, ven_rev]
    elif al_num_eq(op, 47):
        ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls)
        if (ext is None):
            return [cons(ins, acc), next_id, ven_map, ven_rev]
        else:
            return [cons([46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)], acc), next_id, ven_map, ven_rev]
    else:
        return [cons(ins, acc), next_id, ven_map, ven_rev]

# Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
def xa_be_x64_jit_rw_loop(insts, jc, next_id, ven_map, ven_rev, acc):
    if (insts is None):
        return [reverse(acc), next_id, ven_map, ven_rev]
    else:
        ins = head(insts)
        __xar_case_k = head(ins)
        if al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            r = xa_be_x64_jit_rw_ins(ins, jc, next_id, ven_map, ven_rev, acc)
            return xa_be_x64_jit_rw_loop(tail(insts), jc, nth(1, r), nth(2, r), nth(3, r), nth(0, r))
        else:
            return xa_be_x64_jit_rw_loop(tail(insts), jc, next_id, ven_map, ven_rev, cons(ins, acc))

# Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
def xa_be_x64_jit_rewrite_data(dforms, local_lbls, ext_tbl, acc):
    if (dforms is None):
        return reverse(acc)
    else:
        ins = head(dforms)
        ext = (xa_be_x64_jit_ext_target(nth(1, ins), local_lbls) if al_num_eq(head(ins), 47) else None)
        return xa_be_x64_jit_rewrite_data(tail(dforms), local_lbls, ext_tbl, cons((ins if (ext is None) else [46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)]), acc))

# Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
# returns (sst next-id ven-map ven-rev).
def xa_be_x64_jit_stream_irs(irs, jc, next_id, ven_map, ven_rev, sst):
    if (irs is None):
        return [sst, next_id, ven_map, ven_rev]
    else:
        rw = xa_be_x64_jit_rw_loop(head(irs), jc, next_id, ven_map, ven_rev, None)
        return xa_be_x64_jit_stream_irs(tail(irs), jc, nth(1, rw), nth(2, rw), nth(3, rw), xa_stream_add_fn_ir(nth(0, rw), nth(2, jc), sst))

# Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
# `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it.
def xa_be_x64_emit_jit(u_irs, init_ir, top_irs, udata, symalist, jitvbase):
    u_n = xa_be_x64_jit_norm_irs(u_irs, None)
    init_n = xa_norm_insts(init_ir)
    top_n = xa_be_x64_jit_norm_irs(top_irs, None)
    udata_n = xa_norm_insts(udata)
    local_lbls = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_jit_collect_lbls(udata_n, __th_4)
                            )(xa_be_x64_jit_collect_irs_lbls(top_n, __th_3))
                    )(xa_be_x64_jit_collect_lbls(init_n, __th_2))
            )(xa_be_x64_jit_collect_irs_lbls(u_n, __th_1))
    )({})
    ext_tbl = xa_be_x64_jit_ext_tbl(symalist, {})
    jc = [local_lbls, ext_tbl, jitvbase]
    sst0 = xa_stream_new(0, xa_be_x64_jit_seed_tbl(symalist, local_lbls, None))
    r1 = xa_be_x64_jit_stream_irs(u_n, jc, 0, {}, None, sst0)
    r2 = xa_be_x64_jit_stream_irs([init_n], jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1))
    r3 = xa_be_x64_jit_stream_irs(top_n, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2))
    ven_rev = nth(3, r3)
    sst4 = (nth(0, r3) if (ven_rev is None) else xa_stream_add_ir(reverse(ven_rev), jitvbase, nth(0, r3)))
    return xa_stream_finish_jit(sst4, xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, None), jitvbase)

# Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
# symbol/bigint/quote init, then a call to the post-init top-level function (no standalone const freeze or
# sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
def xa_be_x64_jit_init_program_ir(cmod, top_fn, fn_lbl_map):
    initregs = [3, 14, 15]
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    qmod0 = xa_be_x64_cmod_reset_code(cmod)
    rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0)
    qmod1 = tail(rq)
    quocode = reverse(xa_cmod_xcmcode(qmod1))
    smod2 = xa_be_x64_cmod_reset_hot(qmod1)
    objpfx = xa_cmod_xcmobjpfx(smod2)
    nslots0 = al_wrap((3 + xa_fnctx_xfcmaxslot(head(rq))))
    nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
    sb_p = xa_cmod_sandbox_p(smod2)
    _sb_fchk = (
        raise_err("Sandbox frame size limit exceeded")
        if (al_truthy(sb_p) and (nslots > 4096))
        else True
    )
    b0 = xa_asm(
        None,
        label("xa_init_program"),
        mov_rgs(11, 504),
        add_ri(11, al_wrap((8 * al_wrap(((4096 if (nslots > 4096) else nslots) + 4))))),
        cmp_rr(4, 11),
        jcc("be", "rt_sb_stack_err")
    )
    b1 = (
        xa_asm(b0, mov_rgs(11, 328), sub_ri(11, 1), mov_gsr(328, 11), jcc("l", "rt_sandbox_fuel_err"))
        if al_truthy(sb_p)
        else b0
    )
    b2 = xa_rt_pro_with(nslots, 0, b1)
    b3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, b2)
    b4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, b3)
    b5 = xa_rev_prepend(quocode, b4)
    b6 = (
        b5
        if (xa_cmod_xcmtops(smod2) is None)
        else xa_asm(b5, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map)))
    )
    b7 = xa_rt_epi_onto(b6)
    return cons(smod2, xa_peephole_for_mod(reverse(b7), smod2))

# Compile AIR-L functions to peepholed x86-64 IR lists (`o2-peep-p`: the AOT O2 peephole used for non-sandbox
# user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
def xa_be_x64_jit_compile_irs(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, o2_peep_p, target, acc):
    if (funcs is None):
        return cons(reverse(acc), cmod)
    else:
        res = xa_be_x64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            cmod1 = xa_be_x64_cmod_reset_hot(nth(1, payload))
            ir = nth(0, payload)
            opt = (xa_peephole_o2(ir) if al_truthy(o2_peep_p) else xa_peephole_for_mod(ir, cmod1))
            return xa_be_x64_jit_compile_irs(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, o2_peep_p, target, cons(opt, acc))

# Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
# sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
# `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
def xa_be_x64_compile_jit_from_cmod(cmod0, symalist, jitvbase):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["jit", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), {})
    sb = al_bool((not (xa_cmod_sandbox_p(cmod0b) is None)))
    lmod = (xa_air_opt_verify_hmod(True, hmod) if al_truthy(sb) else xa_air_opt_compile_hmod(None, hmod))
    target = xa_air_ra_target_x64()
    f_sp = xa_air_split_top_fn(xa_air_mod_funcs(lmod), top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    upr = xa_be_x64_jit_compile_irs(head(f_sp), fn_lbl_map, data_map, cmod0b, sb, sb, al_bool((not al_truthy(sb))), target, None)
    tpr = xa_be_x64_jit_compile_irs(tail(f_sp), fn_lbl_map, data_map, tail(upr), sb, sb, None, target, None)
    ipr = xa_be_x64_jit_init_program_ir(tail(tpr), top_fn, fn_lbl_map)
    return xa_be_x64_emit_jit(head(upr), tail(ipr), head(tpr), xa_build_user_data(head(ipr)), symalist, jitvbase)

# Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
# AIR W^X JIT package linked against the host runtime symbols in `symalist`.
# !caps: (!jit !io !try)
def xa_be_x64_compile_jit(forms, symalist, jitvbase):
    uforms = xa_expand_user_macros(forms)
    mforms = xa_prep_forms_with(uforms, xa_forms_use_std_p([uforms]))
    no_tc = xa_cli_no_typecheck_p()
    mod0a = xa_cmod_new()
    mod0 = (
        xa_cmod_set_o2(mod0a, [None, None, None, xa_cflags_with_no_tc(None, True)])
        if al_truthy(no_tc)
        else mod0a
    )
    mod1 = xa_scan_top_loop_pre(mforms, mod0)
    mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None)
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_infer_types_mod(mod1f)
    return xa_be_x64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)

# Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
# compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package.
# !caps: !io
def xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps):
    forms = xa_norm_vec_lits(forms0)
    _dchk = xa_sbx_check_depth(forms)
    _chk = xa_check_no_internal_ops(forms)
    _pchk = xa_check_pure_syntax(forms)
    _sbok = xa_sb_validate_ast(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    mforms = (xa_expand_modules(forms) if al_truthy(xa_mod_has_forms_p(forms)) else forms)
    _nomac = (
        raise_err("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first")
        if al_truthy(xa_umac_has_defmacro_p(mforms))
        else True
    )
    expanded = xa_expand_macros_lim(mforms, 20000)
    _dchk2 = xa_sbx_check_depth(expanded)
    _nstd = xa_sb_check_no_std_redef(expanded)
    pforms = xa_append_fast(xa_prep_std_forms(expanded), expanded)
    cspec = xa_sandbox_caps_spec(caps)
    cf = xa_cflags_with_no_tc([None, cspec, True], xa_cli_no_typecheck_direct_p())
    mod0a = xa_cmod_new()
    mod0 = xa_be_x64_cmod_set_pure_o2(mod0a, [None, None, None, cf])
    mod1 = xa_scan_top_loop(pforms, mod0)
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), True))
    mod1s = xa_shake_mod(mod1u, None)
    mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(mod1s, True))
    mod1f = xa_infer_fixparams(mod1c)
    mod1ty = xa_infer_types_mod(mod1f)
    return xa_be_x64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)

# Re-run the post-emission IR checker across every compiled function in a selftest module.
def xa_be_x64_check_all_fns_ir(fn_irs, fns):
    if (fn_irs is None):
        return True
    else:
        f = head(fns)
        counted = (None if (not (xa_air_fn_attrs(f) is None)) else None)
        noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(f), "noguard")
        ir = head(fn_irs)
        has_push_i = xa_be_x64_ir_has_pushi_p(ir)
        c = xa_be_x64_check_ir_opts(ir, has_push_i, 0, noguard_p)
        if al_truthy(head(c)):
            return xa_be_x64_check_all_fns_ir(tail(fn_irs), tail(fns))
        else:
            return None

# Selftest helper: check whether an IR list emits a counted-frame `push imm` (opcode 20).
def xa_be_x64_ir_has_pushi_p(ir):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_num_eq(head(head(ir)), 20)):
        return True
    else:
        return xa_be_x64_ir_has_pushi_p(tail(ir))

# Selftest helper: check whether an IR list contains any instruction with the given opcode number.
def xa_be_x64_ir_has_op_p(ir, op):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_num_eq(head(head(ir)), op)):
        return True
    else:
        return xa_be_x64_ir_has_op_p(tail(ir), op)

# Selftest helper: check whether an IR list contains an instruction matching an exact tuple.
def xa_be_x64_ir_has_exact_op_p(ir, pat):
    if (ir is None):
        return None
    elif al_equal(head(ir), pat):
        return True
    else:
        return xa_be_x64_ir_has_exact_op_p(tail(ir), pat)

# Selftest helper: return the 0-based index of the first IR instruction matching `pat`, or -1 if absent.
def xa_be_x64_ir_index_exact(ir, pat, idx):
    if (ir is None):
        return -1
    elif al_equal(head(ir), pat):
        return idx
    else:
        return xa_be_x64_ir_index_exact(tail(ir), pat, al_wrap((idx + 1)))

# Selftest helper: verify that an IR list copies closure-self out of entry register r10 (id 10).
def xa_be_x64_ir_has_r10_copy_p(ir):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and
        al_truthy((
            lambda ins:
                (
                    (al_bool(al_num_eq(head(ins), 1)) and al_bool(al_num_eq(nth(2, ins), 10))) or
                    (al_bool(al_num_eq(head(ins), 3)) and al_bool(al_num_eq(nth(3, ins), 10)))
                )
        )(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_r10_copy_p(tail(ir))

# Selftest helper: check whether an IR list references a given RIP-relative symbol label.
def xa_be_x64_ir_has_lbl_ref_p(ir, lbl):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and
        al_truthy((
            lambda ins:
                (
                    (
                        (al_bool(al_num_eq(head(ins), 16)) or al_bool(al_num_eq(head(ins), 15))) and
                        al_equal(nth(2, ins), lbl)
                    ) or
                    (al_bool(al_num_eq(head(ins), 17)) and al_equal(nth(1, ins), lbl))
                )
        )(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_lbl_ref_p(tail(ir), lbl)

# Selftest helper: check whether an IR list defines a given assembly label (opcode 0).
def xa_be_x64_ir_has_lbl_def_p(ir, lbl):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_num_eq(head(head(ir)), 0) and al_equal(nth(1, head(ir)), lbl)):
        return True
    else:
        return xa_be_x64_ir_has_lbl_def_p(tail(ir), lbl)

# Selftest helper: check whether an IR list moves from or into a specific GPR id (e.g. hp=r12, hl=r13).
def xa_be_x64_ir_has_mov_reg_p(ir, reg):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and
        al_truthy((
            lambda ins:
                (
                    lambda op:
                        (
                            (
                                al_bool(al_num_eq(op, 1)) and
                                (al_bool(al_num_eq(nth(1, ins), reg)) or al_bool(al_num_eq(nth(2, ins), reg)))
                            ) or
                            (
                                (al_bool(al_num_eq(op, 2)) and al_bool(al_num_eq(nth(1, ins), reg))) or
                                (al_bool(al_num_eq(op, 3)) and al_bool(al_num_eq(nth(3, ins), reg)))
                            )
                        )
                )(head(ins))
        )(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_mov_reg_p(tail(ir), reg)

# Selftest helper: check whether an IR list reads a specific GPR id as a move/store source.
def xa_be_x64_ir_has_src_reg_p(ir, reg):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and
        al_truthy((
            lambda ins:
                (
                    lambda op:
                        (
                            (al_bool(al_num_eq(op, 1)) and al_bool(al_num_eq(nth(2, ins), reg))) or
                            (al_bool(al_num_eq(op, 3)) and al_bool(al_num_eq(nth(3, ins), reg)))
                        )
                )(head(ins))
        )(head(ir)))):
        return True
    else:
        return xa_be_x64_ir_has_src_reg_p(tail(ir), reg)

# Selftest helper: count occurrences of a specific numeric opcode in an IR list.
def xa_be_x64_ir_count_op(ir, op, acc):
    if (ir is None):
        return acc
    elif (pairp(head(ir)) and al_num_eq(head(head(ir)), op)):
        return xa_be_x64_ir_count_op(tail(ir), op, al_wrap((acc + 1)))
    else:
        return xa_be_x64_ir_count_op(tail(ir), op, acc)

# Verify tailcall frame-retention and safepoint invariants across fixture functions for x64 or a64.
def xa_be_x64_tail_frame_test_loop(fns, target, a64_p, fast_p):
    if (fns is None):
        return True
    else:
        f = head(fns)
        name = xa_air_fn_name(f)
        retains = (
            al_equal(name, "closure_zero") or
            (al_equal(name, "variadic_zero") or al_equal(name, "variadic_one"))
        )
        counted = (retains if al_truthy(retains) else al_equal(name, "normal_call"))
        pr = (xa_be_a64_build_mir(f, target) if al_truthy(a64_p) else xa_be_x64_build_mir(f, target))
        mfn = nth(0, pr)
        minsts = xa_air_ra_mblk_minsts(xa_air_ra_mfn_blks(mfn)[0])
        flags = xa_air_ra_minst_flags(al_vec_ref(minsts, al_wrap((al_len(minsts) - 1))))
        ra = (xa_air_ra_allocate_fast(mfn, target) if al_truthy(fast_p) else xa_air_ra_allocate(mfn, target))
        fr = (
            xa_be_a64_build_frame(f, mfn, ra, nth(2, pr))
            if al_truthy(a64_p)
            else xa_be_x64_build_frame(f, mfn, ra, nth(2, pr))
        )
        fr_counted = (xa_be_a64_fr_counted_p(fr) if al_truthy(a64_p) else xa_be_x64_fr_counted_p(fr))
        stage = (xa_be_a64_fr_max_stage(fr) if al_truthy(a64_p) else xa_be_x64_fr_max_stage(fr))
        raw_roots = (xa_be_a64_fr_saved_raw_offs(fr) if al_truthy(a64_p) else xa_be_x64_fr_saved_raw_offs(fr))
        if (al_equal(al_bool((not (xa_air_ra_mfn_has_safepoint(mfn) is None))), counted) and
            al_equal(al_bool((not (xa_air_ra_res_counted_p(ra) is None))), counted) and
            al_equal(al_bool((not (fr_counted is None))), counted) and
            al_truthy((
                al_bool(al_num_eq((flags & 3), 3))
                if al_truthy(retains)
                else al_bool(al_num_eq((flags & 1), 0))
            )) and
            al_num_eq(stage, (1 if al_equal(name, "variadic_one") else 0)) and
            ((not al_truthy(counted)) or (raw_roots is None)) and
            al_truthy(head(xa_air_ra_check_result(mfn, target, ra)))):
            return xa_be_x64_tail_frame_test_loop(tail(fns), target, a64_p, fast_p)
        else:
            raise RuntimeError(("tail frame layout mismatch in " + xa_air_ra_tgt_name(target) + " " + name))

# Selftest helper: dense switch arm text `(k (blk))` for keys lo..hi-1.
def xa_be_x64_jtbl_arms_text(k, hi, blk, acc):
    if (k >= hi):
        return string_join(reverse(acc), " ")
    else:
        return xa_be_x64_jtbl_arms_text(al_wrap((k + 1)), hi, blk, cons(("(" + (str(k) + (" (" + (blk + "))")))), acc))

# Selftest helper: true when an IR list compares some register against immediate `imm` (op 10).
def xa_be_x64_ir_has_cmp_imm_p(ir, imm):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_num_eq(head(head(ir)), 10) and al_equal(nth(2, head(ir)), imm)):
        return True
    else:
        return xa_be_x64_ir_has_cmp_imm_p(tail(ir), imm)

# Edge-copy adjacency regression: a block param holding its source's register from their shared boundary must not be
# evicted by another interval starting there (it would touch that source in the same register). Compiles the
# triggering program through the checked AIR dump pipeline (post-RA checker on), which raises on an overlap.
# !caps: (!jit !io !try)
def xa_be_x64_adj_evict_selftest():
    src = "(def opaque (x n) (if (<= n 0) x (opaque x (- n 1))))\n              (def trigger (c a b)\n                (mv-let (p1 p2)\n                  (if c\n                    (let* ((x1 (opaque a 0)) (y1 (opaque b 0))) (values x1 y1))\n                    (let* ((x2 (opaque a 0)) (y2 (opaque b 0))) (values x2 y2)))\n                  (opaque p2 1) (opaque p2 2) (opaque p2 3) (opaque p2 4) (opaque p2 5)\n                  (opaque a 1) (opaque a 2) (opaque a 3) (opaque a 4) (opaque a 5)\n                  (opaque b 1) (opaque b 2) (opaque b 3) (opaque b 4) (opaque b 5)\n                  (opaque a 6) (opaque b 6)\n                  (if (null p1) 1 2)))\n              (print (list (trigger t 10 20) (trigger nil 30 40)))"
    return stringp(xa_dump_air_mir_sexp_core(xa_std_parse_lisp(src), None, None))

# Jump-table bounds regression: a masked switch index elides its bounds check only when the mask also clears the
# result type's sign bit (an i8 `l.and` with mask 128 is sign-extended negative and must keep `cmp idx, span`); an
# i64 index masked below the span drops it. Raises on failure.
def xa_be_x64_jtbl_mask_selftest():
    src = string_join(
        [
            "(air-module jtbl_mask (func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
            "(= (x i8) (l.and a (i 128))) (switch x",
            xa_be_x64_jtbl_arms_text(0, 64, "b0", None),
            "(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
            "(block bd () (ret (i 42)))) (func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
            "(= (x i64) (l.and a (i 7))) (switch x",
            xa_be_x64_jtbl_arms_text(0, 8, "b0", None),
            "(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))"
        ],
        " "
    )
    pr = xa_air_parse_str(src)
    res = (
        xa_be_x64_compile_mod(tail(pr), {}, xa_cmod_new(), None)
        if al_truthy(head(pr))
        else xa_air_err("jtbl fixture parse")
    )
    irs = (None if al_truthy(xa_air_err_p(res)) else nth(0, tail(res)))
    if (pairp(irs) and
        pairp(tail(irs)) and
        al_truthy(xa_be_x64_ir_has_op_p(head(irs), 60)) and
        al_truthy(xa_be_x64_ir_has_cmp_imm_p(head(irs), 129)) and
        al_truthy(xa_be_x64_ir_has_op_p(nth(1, irs), 60)) and
        (not al_truthy(xa_be_x64_ir_has_cmp_imm_p(nth(1, irs), 8)))):
        return True
    else:
        raise RuntimeError("x64 selftest: jump-table mask bounds check regression")

# Run tailcall frame-layout regression checks under both full and fast RA on x64 or a64.
def xa_be_x64_tail_frame_selftest(a64_p):
    src = "(air-module tail_frame\n             (func closure_zero ((c val)) -> (val)\n               (block entry ((c val)) (tailcall.clo c)))\n             (func variadic_zero () -> (val)\n               (block entry () (tailcall.rt (sym rt_b_vec))))\n             (func variadic_one ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_vec) v)))\n             (func normal_call () -> (val)\n               (block entry ()\n                 (= (v val) (call.rt (sym rt_b_vec)))\n                 (ret v)))\n             (func fixed_jump ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_car) v)))\n             (func user_jump () -> (val)\n               (block entry () (tailcall variadic_zero))))"
    parsed = xa_air_parse_str(src)
    fns = (
        xa_air_mod_funcs(tail(parsed))
        if al_truthy(head(parsed))
        else raise_err(("tail frame fixture: " + tail(parsed)))
    )
    target = (xa_air_ra_target_a64() if al_truthy(a64_p) else xa_air_ra_target_x64())
    return (
        xa_be_x64_tail_frame_test_loop(fns, target, a64_p, True)
        if al_truthy(xa_be_x64_tail_frame_test_loop(fns, target, a64_p, None))
        else None
    )

# Selftest helper: collect the `jl` targets of every contiguous sandbox fuel tick (gs:[328] load, `sub 1`, store, `jl`).
def xa_be_x64_ir_fuel_tick_tgts(ir, acc):
    if (ir is None):
        return reverse(acc)
    elif (al_equal(head(ir), [70, 11, 328]) and
        al_equal(nth(1, ir), [12, 11, 1]) and
        al_equal(nth(2, ir), [71, 328, 11]) and
        pairp(nth(3, ir)) and
        al_num_eq(head(nth(3, ir)), 5) and
        al_equal(nth(1, nth(3, ir)), "l")):
        return xa_be_x64_ir_fuel_tick_tgts(tail(ir), cons(nth(2, nth(3, ir)), acc))
    else:
        return xa_be_x64_ir_fuel_tick_tgts(tail(ir), acc)

# Selftest helper: true iff `ir` defines label `lbl` immediately followed by `call rt_sandbox_fuel_err; pause`.
def xa_be_x64_ir_has_fuel_stub_p(ir, lbl):
    if (ir is None):
        return None
    elif (al_equal(head(ir), [0, lbl]) and
        al_equal(nth(1, ir), [9, "rt_sandbox_fuel_err"]) and
        al_equal(nth(2, ir), [75])):
        return True
    else:
        return xa_be_x64_ir_has_fuel_stub_p(tail(ir), lbl)

# Selftest helper: every loop-header tick target is a direct `rt_sandbox_fuel_err` (`cold-p` nil) or a local label
# whose cold stub CALLs it (`cold-p` t).
def xa_be_x64_fuel_loop_tgts_ok_p(ir, tgts, cold_p):
    if (tgts is None):
        return True
    elif al_truthy((
        (xa_be_x64_ir_has_fuel_stub_p(ir, head(tgts)) if numberp(head(tgts)) else None)
        if al_truthy(cold_p)
        else al_equal(head(tgts), "rt_sandbox_fuel_err")
    )):
        return xa_be_x64_fuel_loop_tgts_ok_p(ir, tail(tgts), cold_p)
    else:
        return None

# Selftest helper: true iff `ir` carries exactly one direct prologue fuel tick followed by `n-loop` loop-header ticks
# of the expected kind (direct `jl` when frameless, cold CALL stub when framed).
def xa_be_x64_fuel_ticks_ok_p(ir, n_loop, cold_p):
    tgts = xa_be_x64_ir_fuel_tick_tgts(ir, None)
    return (
        (
            xa_be_x64_fuel_loop_tgts_ok_p(ir, tail(tgts), cold_p)
            if al_equal(head(tgts), "rt_sandbox_fuel_err")
            else None
        )
        if al_num_eq(xa_list_len(tgts), al_wrap((1 + n_loop)))
        else None
    )

# Selftest helper: true iff `ir` references the sandbox fuel trap anywhere (it must not in non-sandbox code).
def xa_be_x64_ir_refs_fuel_p(ir):
    return al_or(
        xa_be_x64_ir_has_exact_op_p(ir, [5, "l", "rt_sandbox_fuel_err"]),
        lambda: al_or(
            xa_be_x64_ir_has_exact_op_p(ir, [9, "rt_sandbox_fuel_err"]),
            lambda: al_bool((not (xa_be_x64_ir_fuel_tick_tgts(ir, None) is None)))
        )
    )

# Selftest for the M6 x86-64 AIR JIT: sandbox prologue/loop-header fuel ticks (direct `jl` in frameless bodies,
# cold CALL stub in framed ones) that survive both peepholes and stay out of non-sandbox code, plus near/far
# external-reference rewriting, data relocation, and shadow-safe seeding. Returns t or a diagnostic list.
def xa_be_x64_jit_selftest(cmod0):
    pr = xa_air_parse_str("(air-module jit_sb_x64\n                  (func jsb_framed ((n i64) (f f64)) -> (i64)\n                    (attrs (effects read write alloc move hp trap div) (caps))\n                    (block entry ((n i64) (f f64))\n                      (jump (lh n)))\n                    (block lh ((k i64)) (attrs loop-header)\n                      (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex k1) (lh k1)))\n                    (block ex ((res i64))\n                      (ret res)))\n                  (func jsb_leaf ((x i64)) -> (i64)\n                    (attrs (effects div) (caps))\n                    (block entry ((x i64))\n                      (jump (lh2 x)))\n                    (block lh2 ((k i64)) (attrs loop-header)\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex2 k1) (lh2 k1)))\n                    (block ex2 ((res i64))\n                      (ret res))))")
    amod = (tail(pr) if al_truthy(head(pr)) else None)
    sb_cmod = xa_be_x64_cmod_set_pure_o2(cmod0, [None, None, None, [None, None, True]])
    fa_res = (xa_air_err("jit parse") if (amod is None) else xa_be_x64_compile_mod(amod, {}, sb_cmod, True))
    fu_res = (xa_air_err("jit parse") if (amod is None) else xa_be_x64_compile_mod(amod, {}, sb_cmod, None))
    pl_res = (xa_air_err("jit parse") if (amod is None) else xa_be_x64_compile_mod(amod, {}, cmod0, None))
    fa_irs = (None if al_truthy(xa_air_err_p(fa_res)) else nth(0, tail(fa_res)))
    fu_irs = (None if al_truthy(xa_air_err_p(fu_res)) else nth(0, tail(fu_res)))
    pl_irs = (None if al_truthy(xa_air_err_p(pl_res)) else nth(0, tail(pl_res)))
    fr_ir = nth(0, fa_irs)
    lf_ir = nth(1, fu_irs)
    fuel_ok = (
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
                                                    al_bool((not al_truthy(xa_be_x64_ir_has_exact_op_p(lf_ir, [9, "rt_sandbox_fuel_err"])))) and
                                                    (
                                                        al_bool((not al_truthy(xa_be_x64_ir_refs_fuel_p(nth(0, pl_irs))))) and
                                                        al_bool((not al_truthy(xa_be_x64_ir_refs_fuel_p(nth(1, pl_irs)))))
                                                    )
                                                )
                                                if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_o2(lf_ir), 1, None))
                                                else None
                                            )
                                            if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_for_mod(lf_ir, sb_cmod), 1, None))
                                            else None
                                        )
                                        if al_truthy(xa_be_x64_fuel_ticks_ok_p(lf_ir, 1, None))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_x64_ir_has_exact_op_p(lf_ir, [18, 5])))
                                    else None
                                )
                                if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_o2(fr_ir), 1, True))
                                else None
                            )
                            if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_for_mod(fr_ir, sb_cmod), 1, True))
                            else None
                        )
                        if al_truthy(xa_be_x64_fuel_ticks_ok_p(fr_ir, 1, True))
                        else None
                    )
                    if al_truthy(xa_be_x64_ir_has_exact_op_p(fr_ir, [18, 5]))
                    else None
                )
                if (not al_truthy(xa_air_err_p(pl_res)))
                else None
            )
            if (not al_truthy(xa_air_err_p(fu_res)))
            else None
        )
        if (not al_truthy(xa_air_err_p(fa_res)))
        else None
    )
    ext = xa_be_x64_jit_ext_tbl([cons("rt_alloc", 4200000), cons("rt_val_t", 4204096), cons("rt_clo_x", 4208192)], {})
    lcl = map_put({}, "xfn_f", True)
    src = [
        [0, "xfn_f"],
        [9, "rt_alloc"],
        [6, "e", "rt_alloc"],
        [8, "rt_alloc"],
        [16, 0, "rt_val_t"],
        [15, 1, "rt_clo_x"],
        [17, "rt_val_t", 2],
        [9, "xfn_f"],
        [21]
    ]
    far = xa_be_x64_jit_rw_loop(src, [lcl, ext, 139637976727552], 0, {}, None, None)
    near = xa_be_x64_jit_rw_loop(src, [lcl, ext, 134217728], 0, {}, None, None)
    rw_ok = (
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
                                                al_bool((not al_truthy(xa_be_x64_jit_rel32_safe_p(((134217728 + 33619968) - 2147483649), 134217728))))
                                                if al_truthy(xa_be_x64_jit_rel32_safe_p(((134217728 + 33619968) - 2147483648), 134217728))
                                                else None
                                            )
                                            if (not al_truthy(xa_be_x64_jit_rel32_safe_p((134217728 + 2147483648), 134217728)))
                                            else None
                                        )
                                        if al_truthy(xa_be_x64_jit_rel32_safe_p((134217728 + 2147483647), 134217728))
                                        else None
                                    )
                                    if al_truthy((
                                        lambda cv:
                                            (
                                                al_equal(nth(0, cv), [[9, ".Ljit_ven_1"], [9, ".Ljit_ven_0"]]) and
                                                (
                                                    al_bool(al_num_eq(nth(1, cv), 2)) and
                                                    al_equal(reverse(nth(3, cv)), [[0, ".Ljit_ven_1"], [46, 796855659068007935], [46, 4200000]])
                                                )
                                            )
                                    )(xa_be_x64_jit_rw_loop([[9, "rt_alloc"], [9, ".Ljit_ven_0"]], [map_put(lcl, ".Ljit_ven_0", True), ext, 139637976727552], 0, {}, None, None)))
                                    else None
                                )
                                if al_truthy((
                                    lambda seed:
                                        (al_equal(seed.get("rt_alloc"), 4200000) and al_bool((not ("xfn_f" in seed))))
                                )(xa_be_x64_jit_seed_tbl([cons("xfn_f", 1), cons("rt_alloc", 4200000)], lcl, None)))
                                else None
                            )
                            if al_equal(xa_be_x64_jit_rewrite_data([[47, "rt_clo_x"], [47, "xfn_f"], [46, 5]], lcl, ext, None), [[46, 4208192], [47, "xfn_f"], [46, 5]])
                            else None
                        )
                        if (nth(3, near) is None)
                        else None
                    )
                    if al_equal(nth(0, near), [
                        [0, "xfn_f"],
                        [9, "rt_alloc"],
                        [5, "e", "rt_alloc"],
                        [7, "rt_alloc"],
                        [16, 0, "rt_val_t"],
                        [15, 1, "rt_clo_x"],
                        [17, "rt_val_t", 2],
                        [9, "xfn_f"],
                        [21]
                    ])
                    else None
                )
                if al_equal(reverse(nth(3, far)), [[0, ".Ljit_ven_0"], [46, 796855659068007935], [46, 4200000]])
                else None
            )
            if al_num_eq(nth(1, far), 1)
            else None
        )
        if al_equal(nth(0, far), [
            [0, "xfn_f"],
            [9, ".Ljit_ven_0"],
            [5, "e", ".Ljit_ven_0"],
            [7, ".Ljit_ven_0"],
            [4, 0, 4204096],
            [2, 0, 0, 0],
            [4, 1, 4208192],
            [4, 11, 4204096],
            [3, 11, 0, 2],
            [9, "xfn_f"],
            [21]
        ])
        else None
    )
    if (al_truthy(fuel_ok) and al_truthy(rw_ok)):
        return True
    else:
        return [
            sym("fuel"),
            fuel_ok,
            sym("errs"),
            [
                (tail(fa_res) if al_truthy(xa_air_err_p(fa_res)) else True),
                (tail(fu_res) if al_truthy(xa_air_err_p(fu_res)) else True),
                (tail(pl_res) if al_truthy(xa_air_err_p(pl_res)) else True)
            ],
            sym("framed"),
            xa_be_x64_ir_fuel_tick_tgts(fr_ir, None),
            sym("leaf"),
            [xa_be_x64_ir_has_exact_op_p(lf_ir, [18, 5]), xa_be_x64_ir_fuel_tick_tgts(lf_ir, None)],
            sym("rw"),
            rw_ok,
            sym("far"),
            nth(0, far)
        ]

# Regression checks for the AIR SIMD backend fixes: memory-staged v.or/v.widen/v.extract, vfmadd213 aliasing,
# the post-emission opcode range, and fail-closed 256-bit function boundaries and operands. Returns t or failures.
def xa_be_x64_simd_selftest():
    pos_src = "(air-module simd_pos (attrs privileged)\n              (func t_vz ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (z (vec f32 4)) (v.broadcast (type (vec f32 4)) (f 0.0)))\n                  (v.store (type (vec f32 4)) p (i 0) z)\n                  (ret)))\n              (func t_or ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (v0 (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n                  (= (v1 (vec i8 16)) (v.load (type (vec i8 16)) p (i 16)))\n                  (= (v2 (vec i8 16)) (v.load (type (vec i8 16)) p (i 32)))\n                  (= (v3 (vec i8 16)) (v.load (type (vec i8 16)) p (i 48)))\n                  (= (v4 (vec i8 16)) (v.load (type (vec i8 16)) p (i 64)))\n                  (= (v5 (vec i8 16)) (v.load (type (vec i8 16)) p (i 80)))\n                  (= (v6 (vec i8 16)) (v.load (type (vec i8 16)) p (i 96)))\n                  (= (v7 (vec i8 16)) (v.load (type (vec i8 16)) p (i 112)))\n                  (= (v8 (vec i8 16)) (v.load (type (vec i8 16)) p (i 128)))\n                  (= (v9 (vec i8 16)) (v.load (type (vec i8 16)) p (i 144)))\n                  (= (v10 (vec i8 16)) (v.load (type (vec i8 16)) p (i 160)))\n                  (= (v11 (vec i8 16)) (v.load (type (vec i8 16)) p (i 176)))\n                  (= (v12 (vec i8 16)) (v.load (type (vec i8 16)) p (i 192)))\n                  (= (v13 (vec i8 16)) (v.load (type (vec i8 16)) p (i 208)))\n                  (= (v14 (vec i8 16)) (v.load (type (vec i8 16)) p (i 224)))\n                  (= (v15 (vec i8 16)) (v.load (type (vec i8 16)) p (i 240)))\n                  (= (v16 (vec i8 16)) (v.load (type (vec i8 16)) p (i 256)))\n                  (= (v17 (vec i8 16)) (v.load (type (vec i8 16)) p (i 272)))\n                  (= (o1 (vec i8 16)) (v.or v17 v16))\n                  (= (o2 (vec i8 16)) (v.or o1 v15))\n                  (= (o3 (vec i8 16)) (v.or o2 v14))\n                  (= (o4 (vec i8 16)) (v.or o3 v13))\n                  (= (o5 (vec i8 16)) (v.or o4 v12))\n                  (= (o6 (vec i8 16)) (v.or o5 v11))\n                  (= (o7 (vec i8 16)) (v.or o6 v10))\n                  (= (o8 (vec i8 16)) (v.or o7 v9))\n                  (= (o9 (vec i8 16)) (v.or o8 v8))\n                  (= (o10 (vec i8 16)) (v.or o9 v7))\n                  (= (o11 (vec i8 16)) (v.or o10 v6))\n                  (= (o12 (vec i8 16)) (v.or o11 v5))\n                  (= (o13 (vec i8 16)) (v.or o12 v4))\n                  (= (o14 (vec i8 16)) (v.or o13 v3))\n                  (= (o15 (vec i8 16)) (v.or o14 v2))\n                  (= (o16 (vec i8 16)) (v.or o15 v1))\n                  (= (o17 (vec i8 16)) (v.or o16 v0))\n                  (v.store (type (vec i8 16)) p (i 0) o17)\n                  (ret)))\n              (func t_we ((p ptr)) -> (i64)\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n                  (= (w (vec f64 2)) (v.widen (type (vec f64 2)) a))\n                  (v.store (type (vec f64 2)) p (i 16) w)\n                  (= (b (vec i32 4)) (v.load (type (vec i32 4)) p (i 32)))\n                  (= (wi (vec i64 2)) (v.widen (type (vec i64 2)) b))\n                  (v.store (type (vec i64 2)) p (i 48) wi)\n                  (= (h (vec f64 2)) (v.extract (type (vec f64 2)) w (i 0)))\n                  (v.store (type (vec f64 2)) p (i 64) h)\n                  (= (e i32) (v.extract (type i32) b (i 2)))\n                  (= (r i64) (l.sext (type i64) e))\n                  (ret r)))\n              (func t_fma ((p ptr)) -> ()\n                (attrs (effects read write sync) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f64 4)) (v.load (type (vec f64 4)) p (i 0)))\n                  (= (b (vec f64 4)) (v.load (type (vec f64 4)) p (i 32)))\n                  (= (c (vec f64 4)) (v.load (type (vec f64 4)) p (i 64)))\n                  (= (d (vec f64 4)) (v.fma a b c))\n                  (= (e (vec f64 4)) (v.add d c))\n                  (v.store (type (vec f64 4)) p (i 96) e)\n                  (v.zeroupper)\n                  (ret))))"
    neg_src = "(air-module simd_neg (attrs privileged)\n              (func t_p256 ((v (vec f64 4))) -> ()\n                (attrs noguard)\n                (block b0 ((v (vec f64 4)))\n                  (ret))))"
    pos_pr = xa_air_parse_str(pos_src)
    neg_pr = xa_air_parse_str(neg_src)
    pos_res = (
        xa_be_x64_compile_mod_full_opts(tail(pos_pr), {}, xa_cmod_new(), None, True, True, True)
        if al_truthy(head(pos_pr))
        else xa_air_err(("parse: " + str(tail(pos_pr))))
    )
    neg_res = (
        xa_be_x64_compile_mod_full_opts(tail(neg_pr), {}, xa_cmod_new(), None, True, True, True)
        if al_truthy(head(neg_pr))
        else xa_air_err(("parse: " + str(tail(neg_pr))))
    )
    neg_msg = (str(tail(neg_res)) if al_truthy(xa_air_err_p(neg_res)) else "")
    v4 = [sym("vec"), "f64", 4]
    v2 = [sym("vec"), "f64", 2]
    vt = map_put(map_put({}, "n", ["n", v2]), "w", ["w", v4])
    red_wide = xa_be_x64_v_wide_inst_p("v.reduce", [[sym("imm-sym"), "add"], [sym("var"), "w"]], "f64", vt)
    red_narrow = xa_be_x64_v_wide_inst_p("v.reduce", [[sym("imm-sym"), "add"], [sym("var"), "n"]], "f64", vt)
    lg_ir = reverse(nth(0, xa_be_x64_load_gpr(cons(sym("mem-ymm"), -64), 0, [None, None, xa_cmod_new()])))
    sg_ir = reverse(nth(0, xa_be_x64_store_gpr(cons(sym("mem-simd"), -48), 2, [None, None, xa_cmod_new()])))
    fails = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            cons(
                                                (
                                                    None
                                                    if (al_equal(lg_ir, [[2, 0, 5, -64]]) and al_equal(sg_ir, [[3, 5, -48, 2]]))
                                                    else [sym("gpr-slot-moves"), lg_ir, sg_ir]
                                                ),
                                                __th_5
                                            )
                                    )(cons(
                                            (
                                                None
                                                if (al_truthy(xa_be_a64_v_wide_ty_p(v4)) and (not al_truthy(xa_be_a64_v_wide_ty_p(v2))))
                                                else [sym("a64-wide")]
                                            ),
                                            __th_4
                                        ))
                            )(cons(
                                    (
                                        None
                                        if (al_truthy(red_wide) and (not al_truthy(red_narrow)))
                                        else [sym("wide-reduce"), red_wide, red_narrow]
                                    ),
                                    __th_3
                                ))
                    )(cons(
                            (
                                None
                                if (al_truthy(xa_air_err_p(neg_res)) and
                                    al_truthy(string_find(neg_msg, "crosses a function boundary", 0)))
                                else [sym("neg-abi"), neg_msg]
                            ),
                            __th_2
                        ))
            )(cons(([sym("pos"), tail(pos_res)] if al_truthy(xa_air_err_p(pos_res)) else None), __th_1))
    )(None)
    bad = xa_be_x64_simd_st_nonnil(fails, None)
    if (bad is None):
        return True
    else:
        return bad

# Collects the non-nil entries of a failure list.
def xa_be_x64_simd_st_nonnil(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (head(xs) is None):
        return xa_be_x64_simd_st_nonnil(tail(xs), acc)
    else:
        return xa_be_x64_simd_st_nonnil(tail(xs), cons(head(xs), acc))

# Comprehensive built-in self-test covering runtime ABIs, full/fast RA codegen, SIMD/FP/atomics,
# arenas/catches, privileged ops, SIB addressing, branch fusion, jump tables, and frameless retry.
def xa_be_x64_selftest():
    _tail_frame_check = xa_be_x64_tail_frame_selftest(None)
    _jtbl_mask_check = xa_be_x64_jtbl_mask_selftest()
    abi_vec = xa_be_x64_rt_abi("rt_b_vec")
    abi_cons = xa_be_x64_rt_abi("rt_b_cons")
    abi_fxadd = xa_be_x64_rt_abi("rt_b_fx_add")
    abi_vsum = xa_be_x64_rt_abi("rt_b_i64_vec_sum")
    abi_auw = xa_be_x64_rt_abi("rt_arena_unwind_to")
    abi_self = xa_be_x64_rt_abi("rt_b_self")
    abi_unk = xa_be_x64_rt_abi("rt_b_custom_unknown")
    abi_schk = xa_be_x64_rt_abi("rt_slice_chk")
    abi_srstr = xa_be_x64_rt_abi("rt_str_range_to_str")
    abi_srsym = xa_be_x64_rt_abi("rt_str_range_to_sym")
    abi_mgsr = xa_be_x64_rt_abi("rt_map_get_str_range")
    abi_sreq = xa_be_x64_rt_abi("rt_str_range_eq")
    abi_nump = xa_be_x64_rt_abi("rt_b_numberp")
    abi_v2i = xa_be_x64_rt_abi("rt_val_to_i64")
    abi_i2v = xa_be_x64_rt_abi("rt_i64_to_val")
    abi_fbox = xa_be_x64_rt_abi("rt_f64_box_slow")
    abi_rst = xa_be_x64_rt_abi("rt_b_recv_stash_take")
    abi_rsp = xa_be_x64_rt_abi("rt_b_recv_stash_put")
    abi_rdl = xa_be_x64_rt_abi("rt_b_recv_deadline")
    abi_rmb = xa_be_x64_rt_abi("rt_b_recv_mbox_raw")
    abi_par = xa_be_x64_rt_abi("rt_b_par_run")
    abi_fut = xa_be_x64_rt_abi("rt_b_future")
    abi_frc = xa_be_x64_rt_abi("rt_b_force")
    abi_spw = xa_be_x64_rt_abi("rt_b_spawn")
    abi_snd = xa_be_x64_rt_abi("rt_b_send")
    abi_rcv = xa_be_x64_rt_abi("rt_b_recv")
    abi_rtm = xa_be_x64_rt_abi("rt_b_recv_timeout")
    abi_mon = xa_be_x64_rt_abi("rt_b_monitor")
    abi_pmp = xa_be_x64_rt_abi("rt_b_pmap")
    abi_pmv = xa_be_x64_rt_abi("rt_b_pmap_vec")
    abi_pfd = xa_be_x64_rt_abi("rt_b_pfold")
    abi_hmc = xa_be_x64_rt_abi("rt_b_hmac_sha256")
    hijack_fm = map_put(map_put({}, "__xa_b_bogus", ["xfn_evil2", "xclo_evil2", 1]), "__xa_b_car", ["xfn_evil", "xclo_evil", 1])
    abi_ok = (
        al_equal(nth(2, abi_vec), True) and
        (
            al_eq(nth(5, abi_vec), sym("variadic")) and
            (
                al_equal(nth(3, abi_vec), True) and
                (
                    al_bool((nth(2, abi_cons) is None)) and
                    (
                        al_eq(nth(5, abi_cons), sym("fixed")) and
                        (
                            al_equal(nth(1, abi_cons), 2) and
                            (
                                al_bool((nth(2, abi_fxadd) is None)) and
                                (
                                    al_bool((nth(3, abi_fxadd) is None)) and
                                    (
                                        al_equal(nth(3, abi_vsum), True) and
                                        (
                                            al_equal(nth(3, abi_self), True) and
                                            (
                                                al_bool((nth(3, abi_auw) is None)) and
                                                (
                                                    al_bool((nth(2, abi_unk) is None)) and
                                                    (
                                                        al_equal(nth(3, abi_unk), True) and
                                                        (
                                                            al_bool(al_num_eq(xa_list_len(nth(4, abi_unk)), 25)) and
                                                            (
                                                                al_equal(nth(1, abi_schk), 3) and
                                                                (
                                                                    al_bool((nth(2, abi_schk) is None)) and
                                                                    (
                                                                        al_bool((nth(3, abi_schk) is None)) and
                                                                        (
                                                                            al_equal(nth(1, abi_srstr), 3) and
                                                                            (
                                                                                al_bool((nth(2, abi_srstr) is None)) and
                                                                                (
                                                                                    al_equal(nth(3, abi_srstr), True) and
                                                                                    (
                                                                                        al_equal(nth(1, abi_srsym), 3) and
                                                                                        (
                                                                                            al_bool((nth(2, abi_srsym) is None)) and
                                                                                            (
                                                                                                al_equal(nth(3, abi_srsym), True) and
                                                                                                (
                                                                                                    al_equal(nth(1, abi_mgsr), 4) and
                                                                                                    (
                                                                                                        al_bool((nth(2, abi_mgsr) is None)) and
                                                                                                        (
                                                                                                            al_bool((nth(3, abi_mgsr) is None)) and
                                                                                                            (
                                                                                                                al_equal(nth(1, abi_sreq), 4) and
                                                                                                                (
                                                                                                                    al_bool((nth(2, abi_sreq) is None)) and
                                                                                                                    (
                                                                                                                        al_bool((nth(3, abi_sreq) is None)) and
                                                                                                                        (
                                                                                                                            al_equal(nth(1, abi_nump), 1) and
                                                                                                                            (
                                                                                                                                al_bool((nth(2, abi_nump) is None)) and
                                                                                                                                (
                                                                                                                                    al_bool((nth(3, abi_nump) is None)) and
                                                                                                                                    (
                                                                                                                                        al_equal(nth(1, abi_v2i), 1) and
                                                                                                                                        (
                                                                                                                                            al_bool((nth(2, abi_v2i) is None)) and
                                                                                                                                            (
                                                                                                                                                al_bool((nth(3, abi_v2i) is None)) and
                                                                                                                                                (
                                                                                                                                                    al_equal(nth(1, abi_i2v), 1) and
                                                                                                                                                    (
                                                                                                                                                        al_bool((nth(2, abi_i2v) is None)) and
                                                                                                                                                        (
                                                                                                                                                            al_equal(nth(3, abi_i2v), True) and
                                                                                                                                                            (
                                                                                                                                                                al_equal(nth(1, abi_fbox), 1) and
                                                                                                                                                                (
                                                                                                                                                                    al_bool((nth(2, abi_fbox) is None)) and
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(nth(3, abi_fbox), True) and
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(nth(1, abi_rst), 0) and
                                                                                                                                                                            (
                                                                                                                                                                                al_bool((nth(2, abi_rst) is None)) and
                                                                                                                                                                                (
                                                                                                                                                                                    al_bool((nth(3, abi_rst) is None)) and
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(nth(1, abi_rsp), 1) and
                                                                                                                                                                                        (
                                                                                                                                                                                            al_bool((nth(2, abi_rsp) is None)) and
                                                                                                                                                                                            (
                                                                                                                                                                                                al_bool((nth(3, abi_rsp) is None)) and
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(nth(1, abi_rdl), 1) and
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_bool((nth(2, abi_rdl) is None)) and
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_bool((nth(3, abi_rdl) is None)) and
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(nth(1, abi_rmb), 1) and
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_bool((nth(2, abi_rmb) is None)) and
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(nth(3, abi_rmb), True) and
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(nth(1, abi_par), 1) and
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_bool((nth(2, abi_par) is None)) and
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_equal(nth(3, abi_par), True) and
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_equal(nth(1, abi_fut), 1) and
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            al_bool((nth(2, abi_fut) is None)) and
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                al_equal(nth(3, abi_fut), True) and
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    al_equal(nth(1, abi_frc), 1) and
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        al_bool((nth(2, abi_frc) is None)) and
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            al_equal(nth(3, abi_frc), True) and
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                al_equal(nth(1, abi_spw), 2) and
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    al_bool((nth(2, abi_spw) is None)) and
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        al_equal(nth(3, abi_spw), True) and
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            al_equal(nth(1, abi_snd), 2) and
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                al_bool((nth(2, abi_snd) is None)) and
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    al_equal(nth(3, abi_snd), True) and
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        al_equal(nth(1, abi_rcv), 0) and
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            al_bool((nth(2, abi_rcv) is None)) and
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                al_equal(nth(3, abi_rcv), True) and
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    al_equal(nth(1, abi_rtm), 1) and
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        al_bool((nth(2, abi_rtm) is None)) and
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            al_equal(nth(3, abi_rtm), True) and
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                al_equal(nth(1, abi_mon), 1) and
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    al_bool((nth(2, abi_mon) is None)) and
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        al_equal(nth(3, abi_mon), True) and
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            al_equal(nth(1, abi_pmp), 2) and
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                al_bool((nth(2, abi_pmp) is None)) and
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    al_equal(nth(3, abi_pmp), True) and
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        al_equal(nth(1, abi_pmv), 2) and
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            al_bool((nth(2, abi_pmv) is None)) and
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                al_equal(nth(3, abi_pmv), True) and
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    al_equal(nth(1, abi_pfd), 4) and
                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                        al_bool((nth(2, abi_pfd) is None)) and
                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                            al_equal(nth(3, abi_pfd), True) and
                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                al_equal(nth(1, abi_hmc), 2) and
                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                    al_bool((nth(2, abi_hmc) is None)) and
                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                        al_equal(nth(3, abi_hmc), True) and
                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                            al_equal(xa_be_x64_clo_lbl("__xa_b_car", hijack_fm), "rt_clo_car") and
                                                                                                                                                                                                                                                                                                                                                                            al_bool((xa_be_x64_clo_lbl("__xa_b_bogus", hijack_fm) is None))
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
    air_src = "(air-module be_x64_test\n              (data d_str string \"hello\")\n              (data d_big bigint 123456789012345678901234567890)\n              (data d_f64 f64 3.5)\n              (data d_pair pair (1 . 2))\n              (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) a)\n                  (l.store (type val) p (i 16) g)\n                  (= (pv val) (l.tag p (i 1)))\n                  (l.store.wb (type val) pv (i 7) b)\n                  (ret pv g)))\n              (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n                (attrs (effects div trap) (caps))\n                (block entry ((x i64) (y i64) (fx f64) (fy f64))\n                  (= ((s i64) (ovf b1)) (l.add.ovf x y))\n                  (= (q i64) (l.sdiv s y))\n                  (= (r i64) (l.srem x y))\n                  (= (sh i64) (l.shl q r))\n                  (= (rt i32) (l.trunc q))\n                  (= (r32 i32) (l.trunc r))\n                  (= (rr i32) (l.rotr32 rt r32))\n                  (= (pc i64) (l.popcnt sh))\n                  (= (lz i64) (l.clz pc))\n                  (= (tz i64) (l.ctz lz))\n                  (= (has_sse2 b1) (l.cpu.has (sym sse2)))\n                  (= (fz f64) (l.fadd fx fy))\n                  (= (fm f64) (l.fma fx fy fz))\n                  (= (fs f64) (l.fsqrt fm))\n                  (= (fc b1) (l.fcmp (sym ult) fx fs))\n                  (= (f32a f32) (l.cvt.f32.f64 fx))\n                  (= (f32b f32) (l.cvt.f32.f64 fy))\n                  (= (f32m f32) (l.fma f32a f32b f32a))\n                  (= (f32s f32) (l.fsqrt f32m))\n                  (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n                  (= (fc64 i64) (l.zext fc))\n                  (= (f32c64 i64) (l.zext f32c))\n                  (= (cboth i64) (l.or fc64 f32c64))\n                  (= (tzc i64) (l.add tz cboth))\n                  (= (rri i64) (l.zext rr))\n                  (= (tzi i64) (l.add tzc rri))\n                  (= (fi i64) (l.cvt.i64.f64 fm))\n                  (= (sel i64) (l.select ovf fi tzi))\n                  (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n                (block b0 ((v0 i64))\n                  (= (b0v i64) (l.add v0 (i 10)))\n                  (ret b0v))\n                (block b1 ((v1 i64))\n                  (= (b1v i64) (l.sub v1 (i 1)))\n                  (ret b1v))\n                (block bdef ((vd i64))\n                  (ret vd)))\n              (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n                (attrs (effects) (caps))\n                (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n                  (= (s89 f64) (l.fadd a8 a9))\n                  (= (s f64) (l.fadd a0 s89))\n                  (= (cinf val) (h.const (f inf)))\n                  (ret cinf s)))\n              (func simd_mem ((p ptr) (n i64)) -> (i64)\n                (attrs (effects read write alloc move hp sync) (caps))\n                (block entry ((p ptr) (n i64))\n                  (l.storex (type i64) p n (i 8) (i 0) (i 42))\n                  (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n                  (= (c1 i32) (l.trunc (i 1)))\n                  (= (c2 i32) (l.trunc (i 2)))\n                  (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n                  (= (cnil val) (h.const nil))\n                  (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n                  (= (dynt val) (l.tag dynp (i 1)))\n                  (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n                  (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n                  (= (vc (vec f64 2)) (v.fma va vb va))\n                  (v.store (type (vec f64 2)) dynp (i 0) vc)\n                  (= (rsum f64) (v.reduce vc))\n                  (= (c7 i32) (l.trunc (i 7)))\n                  (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n                  (= (vj (vec i32 4)) (v.add vi vi))\n                  (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n                  (= (msk i64) (v.movemask vceq))\n                  (= (ri i64) (l.cvt.i64.f64 rsum))\n                  (= (s1 i64) (l.add msk ri))\n                  (= (s2 i64) (l.add lv s1))\n                  (ret s2)))\n              (func arena_catch_mv ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps dyn))\n                (block entry ((x val) (n i64))\n                  (= cnil (h.const nil))\n                  (= ct (h.const t))\n                  (= csym (h.const (sym foo)))\n                  (= cstr (h.const \"hi\"))\n                  (= cs (h.const (data d_str)))\n                  (= cb (h.const (data d_big)))\n                  (= cf (h.const (data d_f64)))\n                  (= cp (h.const (data d_pair)))\n                  (= clo0 (h.clo.new (sym helper)))\n                  (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n                  (h.arena.enter)\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) r0)\n                  (l.store (type val) p (i 16) r1)\n                  (= (av val) (l.tag p (i 1)))\n                  (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n                  (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n                  (h.catch.enter (blk hblk))\n                  (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n                  (h.catch.exit)\n                  (ret cv))\n                (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n                  (ret hv0)))\n              (func tc_catch ((c val) (a0 val) (a1 val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync noreturn) (caps dyn))\n                (block entry ((c val) (a0 val) (a1 val))\n                  (= (x0 i64) (l.tc.load (type i64) (sym extra-argc)))\n                  (l.tc.store (sym mv-roots) (i 1) a0)\n                  (l.tc.store (type i64) (sym mv-count) x0)\n                  (h.catch.enter (blk hblk))\n                  (h.catch-ret a0 a1))\n                (block hblk ((hv0 val) (hv1 val)) (attrs handler)\n                  (tailcall.clo c hv0 hv1 c c c c c)))\n              (func tail_fp_target ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (= (s f64) (l.fadd a b))\n                  (ret s)))\n              (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (tailcall tail_fp_target b a)))\n              (func tail_leaf ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x y))\n                  (br c tblk fblk))\n                (block tblk ()\n                  (ret x))\n                (block fblk ()\n                  (ret y)))\n              (func self_gc ((x val)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((x val))\n                  (= (me val) (call.rt (sym rt_b_self)))\n                  (l.store.wb (type val) x (i 7) me)\n                  (ret x)))\n              (func m3_features ((x val) (y i64) (fx f64) (fy f64)) -> (val)\n                (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n                (block entry ((x val) (y i64) (fx f64) (fy f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n                  (l.store (type val) p1 (i 8) x)\n                  (l.store (type val) p1 (i 16) x)\n                  (= (t1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n                  (l.store (type val) p2 (i 8) t1)\n                  (l.store (type val) p2 (i 16) t1)\n                  (= (t2 val) (l.tag p2 (i 1)))\n                  (= (clo1 val) (h.clo.new (sym tail_leaf) t1 t2))\n                  (= (w1 i64) (l.shl y (i 3)))\n                  (= (v1 val) (l.fix.word w1) (attr tag0 t))\n                  (= ((s i64) (ovf b1)) (l.add.ovf y (i 1)))\n                  (br ovf (bovf s) (bfcmp s)))\n                (block bovf ((sv i64))\n                  (= (fv val) (l.fix.word sv))\n                  (ret fv))\n                (block bfcmp ((sv2 i64))\n                  (= (fc2 b1) (l.fcmp (sym oeq) fx fy))\n                  (br fc2 (bsw x) (bdef x)))\n                (block bsw ((k val))\n                  (switch k\n                    ((i 10) (barm0 k))\n                    ((i 11) (barm1 k))\n                    ((i 12) (barm0 k))\n                    ((i 13) (barm1 k))\n                    ((i 14) (barm0 k))\n                    (default (bdef k))))\n                (block barm0 ((a0 val))\n                  (ret a0))\n                (block barm1 ((a1 val))\n                  (ret a1))\n                (block bdef ((ad val))\n                  (ret ad))))"
    pr = xa_air_parse_str(air_src)
    parsed_ok = head(pr)
    mod_ir = (tail(pr) if al_truthy(parsed_ok) else None)
    fn_lbl_map = (
        lambda m:
            (
                lambda m_2:
                    (
                        lambda m_3:
                            (
                                lambda m_4:
                                    (
                                        lambda m_5:
                                            (
                                                lambda m_6:
                                                    (
                                                        lambda m_7:
                                                            (
                                                                lambda m_8:
                                                                    (
                                                                        lambda m_9:
                                                                            (
                                                                                lambda m_10:
                                                                                    (
                                                                                        lambda m_11:
                                                                                            (lambda m_12: m_12)(map_put(m_11, "m3_features", ["xfn_m3_features", "xclo_m3_features", 4]))
                                                                                    )(map_put(m_10, "self_gc", ["xfn_self_gc", "xclo_self_gc", 1]))
                                                                            )(map_put(m_9, "tail_leaf", ["xfn_tail_leaf", "xclo_tail_leaf", 2]))
                                                                    )(map_put(m_8, "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]))
                                                            )(map_put(m_7, "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2]))
                                                    )(map_put(m_6, "tc_catch", ["xfn_tc_catch", "xclo_tc_catch", 3]))
                                            )(map_put(m_5, "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]))
                                    )(map_put(m_4, "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2]))
                            )(map_put(m_3, "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11]))
                    )(map_put(m_2, "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4]))
            )(map_put(m, "helper", ["xfn_helper", "xclo_helper", 7]))
    )({})
    cmod0 = xa_cmod_new()
    res_full = (
        xa_be_x64_compile_mod(mod_ir, fn_lbl_map, cmod0, None)
        if al_truthy(parsed_ok)
        else xa_air_err("parse failed")
    )
    res_fast = (
        xa_be_x64_compile_mod(mod_ir, fn_lbl_map, cmod0, True)
        if al_truthy(parsed_ok)
        else xa_air_err("parse failed")
    )
    full_ok = (
        xa_be_x64_check_all_fns_ir(nth(0, tail(res_full)), xa_air_mod_funcs(mod_ir))
        if (not al_truthy(xa_air_err_p(res_full)))
        else None
    )
    fast_ok = (
        xa_be_x64_check_all_fns_ir(nth(0, tail(res_fast)), xa_air_mod_funcs(mod_ir))
        if (not al_truthy(xa_air_err_p(res_fast)))
        else None
    )
    m3_ir = (head(reverse(nth(0, tail(res_full)))) if al_truthy(full_ok) else None)
    arith_ir = (nth(1, nth(0, tail(res_full))) if al_truthy(full_ok) else None)
    simd_ir = (nth(3, nth(0, tail(res_full))) if al_truthy(full_ok) else None)
    leaf_ir = (nth(8, nth(0, tail(res_full))) if al_truthy(full_ok) else None)
    self_gc_ir = (nth(9, nth(0, tail(res_full))) if al_truthy(full_ok) else None)
    m3_checks = (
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
                                                    xa_be_x64_ir_has_lbl_ref_p(m3_ir, "xpc_42_t")
                                                    if al_truthy(xa_be_x64_ir_has_lbl_ref_p(m3_ir, "xpc_42_c"))
                                                    else None
                                                )
                                                if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 68))
                                                else None
                                            )
                                            if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 60))
                                            else None
                                        )
                                        if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 44))
                                        else None
                                    )
                                    if (not al_truthy(xa_be_x64_ir_has_op_p(leaf_ir, 28)))
                                    else None
                                )
                                if (not al_truthy(xa_be_x64_ir_has_op_p(leaf_ir, 76)))
                                else None
                            )
                            if al_truthy(xa_be_x64_ir_has_op_p(simd_ir, 105))
                            else None
                        )
                        if al_truthy(xa_be_x64_ir_has_op_p(simd_ir, 110))
                        else None
                    )
                    if (not al_truthy(xa_be_x64_ir_has_op_p(arith_ir, 105)))
                    else None
                )
                if al_truthy(xa_be_x64_ir_has_op_p(arith_ir, 162))
                else None
            )
            if al_truthy(xa_be_x64_ir_has_op_p(arith_ir, 161))
            else None
        )
        if al_truthy(full_ok)
        else None
    )
    peep_ok = (
        (
            lambda p0:
                (pairp(p0) and al_equal(head(p0), [0, "xfn_helper"]))
        )(xa_peephole_for_mod(head(nth(0, tail(res_full))), nth(1, tail(res_full))))
        if al_truthy(full_ok)
        else None
    )
    vb_src = "(air-module vb_mod\n              (func vb_test ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (w i64) (l.val.bits x))\n                  (= (y val) (l.fix.word w) (attr tag0 t))\n                  (ret y))))"
    vb_pr = xa_air_parse_str(vb_src)
    vb_res = (
        xa_be_x64_compile_fn(head(xa_air_mod_funcs(tail(vb_pr))), fn_lbl_map, {}, cmod0, None)
        if al_truthy(head(vb_pr))
        else xa_air_err("vb parse failed")
    )
    vb_ok = (
        (
            al_bool((not al_truthy(xa_be_x64_ir_has_op_p(nth(0, tail(vb_res)), 31))))
            if al_truthy(head(xa_be_x64_check_ir(nth(0, tail(vb_res)), None, 0)))
            else None
        )
        if (not al_truthy(xa_air_err_p(vb_res)))
        else None
    )
    cs_src = "(air-module cs_mod\n              (func cs_fn ((x val)) -> (val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (me val) (h.const nil))\n                  (= (p val) (call.rt (sym rt_b_cons) me x))\n                  (= (r val) (call.rt (sym rt_b_cons) p me))\n                  (ret r))))"
    cs_pr = xa_air_parse_str(cs_src)
    cs_fn0 = (head(xa_air_mod_funcs(tail(cs_pr))) if al_truthy(head(cs_pr)) else None)
    cs_blk0 = (None if (cs_fn0 is None) else xa_air_v_blk_at(xa_air_fn_blocks(cs_fn0), 0))
    cs_insts = (
        None
        if (cs_blk0 is None)
        else xa_air_list_to_vec(
            [
                xa_air_mk_inst([["me", "val"]], "l.clo.self", None, None, None, None),
                xa_air_v_inst_at(xa_air_blk_insts(cs_blk0), 1),
                xa_air_v_inst_at(xa_air_blk_insts(cs_blk0), 2)
            ]
        )
    )
    cs_fn1 = (
        None
        if (cs_fn0 is None)
        else xa_air_mk_fn(
            xa_air_fn_name(cs_fn0),
            xa_air_fn_params(cs_fn0),
            xa_air_fn_rets(cs_fn0),
            xa_air_fn_effects(cs_fn0),
            xa_air_fn_caps(cs_fn0),
            xa_air_list_to_vec(
                [
                    xa_air_mk_blk(
                        0,
                        "entry",
                        xa_air_blk_params(cs_blk0),
                        cs_insts,
                        xa_air_blk_term(cs_blk0),
                        xa_air_blk_attrs(cs_blk0)
                    )
                ]
            ),
            xa_air_fn_valtbl(cs_fn0),
            xa_air_fn_valord(cs_fn0),
            xa_air_fn_blkidx(cs_fn0),
            xa_air_fn_attrs(cs_fn0)
        )
    )
    cs_res_full = (
        xa_air_err("cs parse")
        if (cs_fn1 is None)
        else xa_be_x64_compile_fn(cs_fn1, fn_lbl_map, {}, cmod0, None)
    )
    cs_res_fast = (
        xa_air_err("cs parse")
        if (cs_fn1 is None)
        else xa_be_x64_compile_fn(cs_fn1, fn_lbl_map, {}, cmod0, True)
    )
    cs_ok = (
        (
            (
                (
                    (
                        xa_be_x64_ir_has_r10_copy_p(nth(0, tail(cs_res_fast)))
                        if al_truthy(xa_be_x64_ir_has_r10_copy_p(nth(0, tail(cs_res_full))))
                        else None
                    )
                    if al_truthy(xa_be_x64_ir_has_pushi_p(nth(0, tail(cs_res_fast))))
                    else None
                )
                if al_truthy(xa_be_x64_ir_has_pushi_p(nth(0, tail(cs_res_full))))
                else None
            )
            if (not al_truthy(xa_air_err_p(cs_res_fast)))
            else None
        )
        if (not al_truthy(xa_air_err_p(cs_res_full)))
        else None
    )
    par_cmod = make_xa_cmod(
        xa_cmod_xcmcode(cmod0),
        xa_cmod_xcmcold(cmod0),
        xa_cmod_xcmid(cmod0),
        xa_cmod_xcmfuns(cmod0),
        xa_cmod_xcmfunord(cmod0),
        xa_cmod_xcmglobs(cmod0),
        xa_cmod_xcmglobord(cmod0),
        xa_cmod_xcmtops(cmod0),
        xa_cmod_xcmlams(cmod0),
        xa_cmod_xcmsyms(cmod0),
        xa_cmod_xcmsymord(cmod0),
        xa_cmod_xcmstrs(cmod0),
        xa_cmod_xcmstrord(cmod0),
        xa_cmod_xcmbigs(cmod0),
        xa_cmod_xcmbigord(cmod0),
        xa_cmod_xcmquos(cmod0),
        xa_cmod_xcmdata(cmod0),
        xa_cmod_xcminline(cmod0),
        xa_cmod_xcmlocals(cmod0),
        xa_cmod_xcmexports(cmod0),
        xa_cmod_xcmfixparams(cmod0),
        xa_cmod_xcmprof(cmod0),
        "_p2_",
        xa_cmod_xcmpure(cmod0),
        xa_cmod_xcmo2(cmod0)
    )
    par_lbl_ok = al_equal(head(xa_be_x64_new_data_lbl("xjtbl_", [None, None, par_cmod])), "_p2_xjtbl_1")
    neg_chk = xa_be_x64_check_ir([[0, "xfn_bad"], [21]], True, 2)
    neg_ok = al_bool((head(neg_chk) is None))
    h2_src = "(air-module h2_mod\n              (func h2_fn ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.const 576460752303423488))\n                  (= (w i64) (l.val.bits c))\n                  (= (s i64) (l.shl (i 1) w))\n                  (= (r i64) (l.rotr32 (i 305419896) w))\n                  (= (sm i64) (l.add s r))\n                  (= (sh i64) (l.shl sm (i 3)))\n                  (= (out val) (l.fix.word sh) (attr tag0 t))\n                  (ret out))))"
    h2_pr = xa_air_parse_str(h2_src)
    h2_opt = (xa_air_opt_l_fn(head(xa_air_mod_funcs(tail(h2_pr)))) if al_truthy(head(h2_pr)) else None)
    h2_res = (
        xa_air_err("h2 parse failed")
        if (h2_opt is None)
        else xa_be_x64_compile_fn(h2_opt, fn_lbl_map, {}, cmod0, None)
    )
    h2_ok = (
        head(xa_be_x64_check_ir(nth(0, tail(h2_res)), None, 0))
        if (not al_truthy(xa_air_err_p(h2_res)))
        else None
    )
    self_counted_ok = (xa_be_x64_ir_has_pushi_p(self_gc_ir) if al_truthy(full_ok) else None)
    priv_src = "(air-module priv_mod\n              (attrs privileged)\n              (func rt_priv_test ((x i64)) -> (val)\n                (attrs (effects read hp) noguard (entry \"rt_alias_test\"))\n                (block entry ((x i64))\n                  (= (hp i64) (l.hp.get))\n                  (= (hl i64) (l.hl.get))\n                  (= (fp i64) (l.fp.get))\n                  (= (p0 ptr) (l.i64.to.ptr hp))\n                  (= (p1 ptr) (l.ptr.add p0 (i 16)))\n                  (= (p2 ptr) (l.ptr.add p1 x))\n                  (= (a0 i64) (l.ptr.to.i64 p2))\n                  (= (sa i64) (l.sym.addr (sym rt_val_t)))\n                  (= (sum0 i64) (l.add a0 hl))\n                  (= (sum1 i64) (l.add sum0 fp))\n                  (= (sum2 i64) (l.add sum1 sa))\n                  (l.hp.set hp)\n                  (l.hl.set hl)\n                  (= (out val) (l.val.from.i64 sum2))\n                  (ret out))))"
    priv_pr = xa_air_parse_str(priv_src)
    priv_mod = (tail(priv_pr) if al_truthy(head(priv_pr)) else None)
    priv_nopriv_err = (
        None
        if (priv_mod is None)
        else xa_air_err_p(xa_be_x64_compile_mod(priv_mod, fn_lbl_map, cmod0, None))
    )
    priv_res_full = (
        xa_air_err("priv parse")
        if (priv_mod is None)
        else xa_be_x64_compile_mod_opts(priv_mod, fn_lbl_map, cmod0, None, True)
    )
    priv_res_fast = (
        xa_air_err("priv parse")
        if (priv_mod is None)
        else xa_be_x64_compile_mod_opts(priv_mod, fn_lbl_map, cmod0, True, True)
    )
    priv_ir_full = (None if al_truthy(xa_air_err_p(priv_res_full)) else head(nth(0, tail(priv_res_full))))
    priv_ir_fast = (None if al_truthy(xa_air_err_p(priv_res_fast)) else head(nth(0, tail(priv_res_fast))))
    priv_ok = (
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
                                                                                                head(xa_be_x64_check_ir_opts(priv_ir_fast, None, 0, True))
                                                                                                if al_truthy(head(xa_be_x64_check_ir_opts(priv_ir_full, None, 0, True)))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_x64_ir_has_src_reg_p(priv_ir_fast, 5))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_x64_ir_has_src_reg_p(priv_ir_full, 5))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_fast, 13))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_full, 13))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_fast, 12))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_full, 12))
                                                                        else None
                                                                    )
                                                                    if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_fast, 23), lambda: xa_be_x64_ir_has_op_p(priv_ir_fast, 148)))
                                                                    else None
                                                                )
                                                                if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_full, 23), lambda: xa_be_x64_ir_has_op_p(priv_ir_full, 148)))
                                                                else None
                                                            )
                                                            if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_fast, 11), lambda: xa_be_x64_ir_has_op_p(priv_ir_fast, 14)))
                                                            else None
                                                        )
                                                        if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_full, 11), lambda: xa_be_x64_ir_has_op_p(priv_ir_full, 14)))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_x64_ir_has_lbl_ref_p(priv_ir_fast, "rt_val_t"))
                                                    else None
                                                )
                                                if al_truthy(xa_be_x64_ir_has_lbl_ref_p(priv_ir_full, "rt_val_t"))
                                                else None
                                            )
                                            if (not al_truthy(xa_be_x64_ir_has_op_p(priv_ir_fast, 70)))
                                            else None
                                        )
                                        if (not al_truthy(xa_be_x64_ir_has_op_p(priv_ir_full, 70)))
                                        else None
                                    )
                                    if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_fast, "rt_alias_test"))
                                    else None
                                )
                                if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_fast, "xfn_rt_priv_test"))
                                else None
                            )
                            if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_full, "rt_alias_test"))
                            else None
                        )
                        if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_full, "xfn_rt_priv_test"))
                        else None
                    )
                    if (not al_truthy(xa_air_err_p(priv_res_fast)))
                    else None
                )
                if (not al_truthy(xa_air_err_p(priv_res_full)))
                else None
            )
            if al_truthy(priv_nopriv_err)
            else None
        )
        if (not (priv_mod is None))
        else None
    )
    m4b_sys_ok = (
        al_equal(xa_be_x64_sys_num("fchmod"), 91) and
        (
            al_equal(xa_be_x64_sys_num("prctl"), 157) and
            (
                al_equal(xa_be_x64_sys_num("accept4"), 288) and
                (
                    al_equal(xa_be_x64_sys_num("prlimit64"), 302) and
                    (
                        al_equal(xa_be_x64_sys_num("seccomp"), 317) and
                        (al_equal(xa_be_x64_sys_num("statx"), 332) and al_equal(xa_be_x64_sys_num("close_range"), 436))
                    )
                )
            )
        )
    )
    m4b_src = "(air-module m4b_x64_mod (attrs privileged)\n              (func m4b_alloca_only ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 7))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_only ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))"
    m4b_pr = xa_air_parse_str(m4b_src)
    m4b_mod = (tail(m4b_pr) if al_truthy(head(m4b_pr)) else None)
    m4b_res = (
        xa_air_err("m4b parse")
        if (m4b_mod is None)
        else xa_be_x64_compile_mod_opts(m4b_mod, fn_lbl_map, cmod0, None, True)
    )
    m4b_irs = (None if al_truthy(xa_air_err_p(m4b_res)) else nth(0, tail(m4b_res)))
    m4b_al_ir = (None if (m4b_irs is None) else nth(0, m4b_irs))
    m4b_fl_ir = (None if (m4b_irs is None) else nth(1, m4b_irs))
    m4b_sy_ir = (None if (m4b_irs is None) else nth(2, m4b_irs))
    m4b_ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        head(xa_be_x64_check_ir_opts(m4b_sy_ir, None, 0, True))
                                        if al_truthy(xa_be_x64_ir_has_op_p(m4b_sy_ir, 53))
                                        else None
                                    )
                                    if al_truthy(head(xa_be_x64_check_ir_opts(m4b_fl_ir, None, 0, True)))
                                    else None
                                )
                                if (not al_truthy(xa_be_x64_ir_has_op_p(m4b_fl_ir, 18)))
                                else None
                            )
                            if al_truthy(head(xa_be_x64_check_ir_opts(m4b_al_ir, None, 0, True)))
                            else None
                        )
                        if al_truthy(xa_be_x64_ir_has_op_p(m4b_al_ir, 14))
                        else None
                    )
                    if al_truthy(xa_be_x64_ir_has_op_p(m4b_al_ir, 18))
                    else None
                )
                if (not al_truthy(xa_air_err_p(m4b_res)))
                else None
            )
            if (not (m4b_mod is None))
            else None
        )
        if al_truthy(m4b_sys_ok)
        else None
    )
    sh_fr = [
        sym("x64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        {},
        -16,
        -24,
        -32,
        -40,
        48,
        48,
        {},
        None,
        {},
        None,
        0,
        0,
        {},
        0,
        0,
        {}
    ]
    sh_vm = map_put(map_put({}, "b", 1), "a", 0)
    sh_lm = map_put(map_put({}, 1, "rax"), 0, "rcx")
    sh_ir = reverse(
        nth(
            0,
            xa_be_x64_emit_shift(57, 57, "shl", "i64", cons(sym("gpr"), 0), [sym("var"), "a"], [sym("var"), "b"], sh_lm, sh_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sh_ok = (
        (
            xa_be_x64_ir_has_exact_op_p(sh_ir, [1, 1, 11])
            if al_truthy(xa_be_x64_ir_has_exact_op_p(sh_ir, [1, 0, 1]))
            else None
        )
        if al_truthy(xa_be_x64_ir_has_exact_op_p(sh_ir, [1, 11, 0]))
        else None
    )
    lim_ok = (
        (
            (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, sym("simd")))))
                                if al_truthy(xa_be_x64_extra_arg_slot_ok_p(1022, sym("simd")))
                                else None
                            )
                            if (not al_truthy(xa_be_x64_extra_arg_slot_ok_p(1024, sym("gpr"))))
                            else None
                        )
                        if al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, sym("gpr")))
                        else None
                    )
                    if (not al_truthy(xa_be_x64_fp_ret_count_ok_p(9)))
                    else None
                )
                if al_truthy(xa_be_x64_fp_ret_count_ok_p(8))
                else None
            )
            if (not al_truthy(xa_be_x64_mv_off_ok_p(8)))
            else None
        )
        if al_truthy(xa_be_x64_mv_off_ok_p(7))
        else None
    )
    sx_vm = map_put(map_put(map_put(map_put(map_put(map_put(map_put({}, "r12", 6), "sp", 5), "r13", 4), "bp", 3), "v", 2), "i", 1), "b", 0)
    sx_lm = map_put(map_put(map_put(map_put(map_put(map_put(map_put({}, 6, "r12"), 5, "rsp"), 4, "r13"), 3, "rbp"), 2, "rdx"), 1, "rcx"), 0, "rax")
    sx_l64 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i64"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_l32 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i32"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 4],
                [sym("imm-i"), 0]
            ], "i32", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_l8 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i8"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 1],
                [sym("imm-i"), 0]
            ], "i8", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_s64 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex([
                [sym("imm-type"), "i64"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 0],
                [sym("var"), "v"]
            ], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_s32 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex([
                [sym("imm-type"), "i32"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 4],
                [sym("imm-i"), 0],
                [sym("var"), "v"]
            ], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_s8 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex([
                [sym("imm-type"), "i8"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 1],
                [sym("imm-i"), 0],
                [sym("var"), "v"]
            ], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_rbp = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i64"],
                [sym("var"), "bp"],
                [sym("var"), "i"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_r13 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i64"],
                [sym("var"), "r13"],
                [sym("var"), "i"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_rsp = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i64"],
                [sym("var"), "b"],
                [sym("var"), "sp"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_r12 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i64"],
                [sym("var"), "b"],
                [sym("var"), "r12"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_d16 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i64"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 16]
            ], "i64", sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_sd16 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex([
                [sym("imm-type"), "i64"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 16],
                [sym("var"), "v"]
            ], {}, sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sx_ok = (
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
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        head(xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_r13, [[21]])), None, 0, True))
                                                                                        if al_truthy(head(xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_rbp, [[21]])), None, 0, True)))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sd16, [45, 0, 1, 2, 16]))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_d16, [44, 2, 0, 1, 16]))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 34))
                                                                            else None
                                                                        )
                                                                        if (not al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 44)))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 34))
                                                                    else None
                                                                )
                                                                if (not al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 44)))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_r13, [44, 2, 13, 1]))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_rbp, [44, 2, 5, 1]))
                                                        else None
                                                    )
                                                    if al_num_eq(xa_list_len(sx_s8), 1)
                                                    else None
                                                )
                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s8, [41, 0, 1, 2]))
                                                else None
                                            )
                                            if al_num_eq(xa_list_len(sx_s32), 1)
                                            else None
                                        )
                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s32, [43, 0, 1, 2]))
                                        else None
                                    )
                                    if al_num_eq(xa_list_len(sx_s64), 1)
                                    else None
                                )
                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s64, [45, 0, 1, 2]))
                                else None
                            )
                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l8, [40, 2, 0, 1]))
                            else None
                        )
                        if al_num_eq(xa_be_x64_ir_count_op(sx_l32, 36, 0), 0)
                        else None
                    )
                    if al_num_eq(xa_be_x64_ir_count_op(sx_l32, 34, 0), 0)
                    else None
                )
                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l32, [120, 2, 0, 1]))
                else None
            )
            if al_num_eq(xa_list_len(sx_l64), 1)
            else None
        )
        if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l64, [44, 2, 0, 1]))
        else None
    )
    r3_nogc_ok = (
        al_bool((nth(3, xa_be_x64_rt_abi("rt_b_lt")) is None)) and
        (
            al_bool((nth(3, xa_be_x64_rt_abi("rt_b_gt")) is None)) and
            (
                al_bool((nth(3, xa_be_x64_rt_abi("rt_b_le")) is None)) and
                (
                    al_bool((nth(3, xa_be_x64_rt_abi("rt_b_ge")) is None)) and
                    (
                        al_bool((nth(3, xa_be_x64_rt_abi("rt_b_num_eq")) is None)) and
                        (
                            al_bool((nth(3, xa_be_x64_rt_abi("rt_b_nth")) is None)) and
                            (
                                al_bool((nth(3, xa_be_x64_rt_abi("rt_f64_both")) is None)) and
                                (
                                    al_bool((nth(3, xa_be_x64_rt_abi("rt_big_cmp_abs")) is None)) and
                                    (
                                        al_bool((nth(3, xa_be_x64_rt_abi("rt_el_core")) is None)) and
                                        (
                                            al_bool((nth(3, xa_be_x64_rt_abi("rt_ryu_ent_mv")) is None)) and
                                            (
                                                al_equal(nth(3, xa_be_x64_rt_abi("rt_b_int")), True) and
                                                (
                                                    al_equal(nth(3, xa_be_x64_rt_abi("rt_b_f64_to_int")), True) and
                                                    (
                                                        al_equal(nth(3, xa_be_x64_rt_abi("rt_b_string_to_number")), True) and
                                                        (
                                                            al_equal(nth(3, xa_be_x64_rt_abi("rt_b_string_ref")), True) and
                                                            al_equal(nth(3, xa_be_x64_rt_abi("rt_b_elt")), True)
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
    r3_src = "(air-module r3_mod\n              (func r3_clz_leaf ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (z i64) (l.clz x))\n                  (ret z)))\n              (func r3_sel_leaf ((c b1) (a i64) (b i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((c b1) (a i64) (b i64))\n                  (= (s i64) (l.select c a b))\n                  (ret s)))\n              (func r3_load_leaf ((p ptr)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((p ptr))\n                  (= (v i64) (l.load (type i64) p (i 8)))\n                  (= (w i64) (l.shl v (i 2)))\n                  (ret w)))\n              (func r3_bswap_fallback ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (y i64) (l.bswap x))\n                  (ret y)))\n              (func r3_mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memset d (i 65) n)\n                  (l.memcpy d s n)\n                  (ret n))))"
    r3_pr = xa_air_parse_str(r3_src)
    r3_mod = (tail(r3_pr) if al_truthy(head(r3_pr)) else None)
    r3_fn_map = (
        lambda m:
            (
                lambda m_2:
                    (
                        lambda m_3:
                            (
                                lambda m_4:
                                    (
                                        lambda m_5:
                                            (lambda m_6: m_6)(map_put(m_5, "r3_mem_ops", ["xfn_r3_mem", "xclo_r3_mem", 3]))
                                    )(map_put(m_4, "r3_bswap_fallback", ["xfn_r3_bswap", "xclo_r3_bswap", 1]))
                            )(map_put(m_3, "r3_load_leaf", ["xfn_r3_load", "xclo_r3_load", 1]))
                    )(map_put(m_2, "r3_sel_leaf", ["xfn_r3_sel", "xclo_r3_sel", 3]))
            )(map_put(m, "r3_clz_leaf", ["xfn_r3_clz", "xclo_r3_clz", 1]))
    )({})
    r3_res = (
        xa_air_err("r3 parse")
        if (r3_mod is None)
        else xa_be_x64_compile_mod(r3_mod, r3_fn_map, cmod0, None)
    )
    r3_irs = (None if al_truthy(xa_air_err_p(r3_res)) else nth(0, tail(r3_res)))
    r3_clz_ir = (None if (r3_irs is None) else nth(0, r3_irs))
    r3_sel_ir = (None if (r3_irs is None) else nth(1, r3_irs))
    r3_load_ir = (None if (r3_irs is None) else nth(2, r3_irs))
    r3_bsw_ir = (None if (r3_irs is None) else nth(3, r3_irs))
    r3_mem_ir = (None if (r3_irs is None) else nth(4, r3_irs))
    sel_vm = map_put(map_put(map_put({}, "f", 2), "t", 1), "c", 0)
    sel_lm_c = map_put(map_put(map_put({}, 2, "rdx"), 1, "rcx"), 0, "rax")
    sel_c_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 0), [sym("var"), "c"], [sym("var"), "t"], [sym("imm-i"), 9], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sel_t_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 1), [sym("var"), "c"], [sym("var"), "t"], [sym("imm-i"), 9], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sel_f_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 2), [sym("var"), "c"], [sym("imm-i"), 4], [sym("var"), "f"], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    sel_str_c = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 0), [sym("var"), "c"], [sym("imm-str"), "hi"], [sym("imm-nil")], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    clz_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_clz_clean(cons(sym("gpr"), 0), [sym("var"), "c"], sel_lm_c, sel_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    r3_ok = (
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
                                                                                                (
                                                                                                    (
                                                                                                        xa_be_x64_ir_has_op_p(r3_bsw_ir, 18)
                                                                                                        if (not al_truthy(xa_be_x64_ir_has_op_p(r3_load_ir, 18)))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xa_be_x64_ir_has_op_p(sel_str_c, 5))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_f_alias, [76, "ne", 2, 11]))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_t_alias, [76, "e", 1, 11]))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_c_alias, [76, "ne", 0, 1]))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_c_alias, [28, 0, 0]))
                                                                                    else None
                                                                                )
                                                                                if (not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 18)))
                                                                                else None
                                                                            )
                                                                            if (not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 7)))
                                                                            else None
                                                                        )
                                                                        if al_num_eq(xa_be_x64_ir_count_op(r3_sel_ir, 5, 0), 1)
                                                                        else None
                                                                    )
                                                                    if al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 76))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 54))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 55))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 39))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [3, 7, 0, 0]))
                                                    else None
                                                )
                                                if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 37))
                                                else None
                                            )
                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [4, 0, 72340172838076673]))
                                            else None
                                        )
                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(clz_alias, [139, 0, 11]))
                                        else None
                                    )
                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(clz_alias, [1, 11, 0]))
                                    else None
                                )
                                if (not al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 18)))
                                else None
                            )
                            if al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 33))
                            else None
                        )
                        if al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 139))
                        else None
                    )
                    if al_truthy(xa_be_x64_check_all_fns_ir(r3_irs, xa_air_mod_funcs(r3_mod)))
                    else None
                )
                if (not al_truthy(xa_air_err_p(r3_res)))
                else None
            )
            if (not (r3_mod is None))
            else None
        )
        if al_truthy(r3_nogc_ok)
        else None
    )
    r4e_src = "(air-module r4e_mod\n              (func r4e_mcp_imm ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 15))\n                  (ret (i 15))))\n              (func r4e_call_clo_fast ((c val) (a val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                (block entry ((c val) (a val))\n                  (= (r val) (call.clo c c a))\n                  (ret r))))"
    r4e_pr = xa_air_parse_str(r4e_src)
    r4e_mod = (tail(r4e_pr) if al_truthy(head(r4e_pr)) else None)
    r4e_res = (
        xa_air_err("r4e parse")
        if (r4e_mod is None)
        else xa_be_x64_compile_mod(r4e_mod, {}, cmod0, None)
    )
    r4e_irs = (None if al_truthy(xa_air_err_p(r4e_res)) else nth(0, tail(r4e_res)))
    r4e_mcp_ir = (None if (r4e_irs is None) else nth(0, r4e_irs))
    r4e_clo_ir = (None if (r4e_irs is None) else nth(1, r4e_irs))
    r4e_ok = (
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
                                                    (
                                                        (
                                                            xa_be_x64_ir_has_exact_op_p(r4e_clo_ir, [9, "rt_call_clo"])
                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(r4e_clo_ir, [59, 11]))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 38))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [10, 1, 64]))
                                                    else None
                                                )
                                                if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 39))
                                                else None
                                            )
                                            if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 38))
                                            else None
                                        )
                                        if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 136))
                                        else None
                                    )
                                    if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 135))
                                    else None
                                )
                                if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 3))
                                else None
                            )
                            if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 2))
                            else None
                        )
                        if (not al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 54)))
                        else None
                    )
                    if (not al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 55)))
                    else None
                )
                if al_truthy(xa_be_x64_check_all_fns_ir(r4e_irs, xa_air_mod_funcs(r4e_mod)))
                else None
            )
            if (not al_truthy(xa_air_err_p(r4e_res)))
            else None
        )
        if (not (r4e_mod is None))
        else None
    )
    abi_f64str = xa_be_x64_rt_abi("rt_f64_to_str_raw")
    r5_src = "(air-module r5_mod\n              (func r5_ops ((p ptr) (x i64) (y i64)) -> (i64)\n                (attrs (effects read write div) (caps))\n                (block entry ((p ptr) (x i64) (y i64))\n                  (l.store (type i64) p (i 8) (i 0))\n                  (= (w16 i16) (l.load (type i16) p (i 16)))\n                  (l.store (type i16) p (i 16) w16)\n                  (= (w32 i32) (l.trunc x))\n                  (= (w32e i64) (l.sext w32))\n                  (= (m5 i64) (l.mul x (i 5)))\n                  (= (a3 i64) (l.add y w32e))\n                  (= (negp b1) (l.lt x (i 0)))\n                  (= (neg64 i64) (l.zext negp))\n                  (= (s0 i64) (l.add m5 a3))\n                  (= (s1 i64) (l.add s0 neg64))\n                  (jump (loop_hdr s1)))\n                (block loop_hdr ((k i64)) (attrs loop-header)\n                  (= (k1 i64) (l.sub k (i 1)))\n                  (= (done b1) (l.eq k1 (i 0)))\n                  (br done (exit_b k1) (loop_hdr k1)))\n                (block exit_b ((res i64))\n                  (ret res)))\n              (func r5_f64_str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1))))"
    r5_pr = xa_air_parse_str(r5_src)
    r5_mod = (tail(r5_pr) if al_truthy(head(r5_pr)) else None)
    r5_res = (xa_air_err("r5 parse") if (r5_mod is None) else xa_be_x64_compile_mod(r5_mod, {}, cmod0, None))
    r5_irs = (None if al_truthy(xa_air_err_p(r5_res)) else nth(0, tail(r5_res)))
    r5_ops_ir = (None if (r5_irs is None) else nth(0, r5_irs))
    r5_f64_ir = (None if (r5_irs is None) else nth(1, r5_irs))
    r5_cr_ir = (None if (r5_irs is None) else nth(2, r5_irs))
    tc_auw_idx = xa_be_x64_ir_index_exact(r5_cr_ir, [9, "rt_arena_unwind_to"], 0)
    tc_mvc_idx = xa_be_x64_ir_index_exact(r5_cr_ir, [71, 216, 11], 0)
    tc_mvm_idx = xa_be_x64_ir_index_exact(r5_cr_ir, [71, 224, 10], 0)
    wb_only_pr = xa_air_parse_str("(air-module wb_only_x64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))")
    wb_only_refs = (
        xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(tail(wb_only_pr)), None)
        if al_truthy(head(wb_only_pr))
        else None
    )
    r5_cmp0 = reverse(
        nth(
            0,
            xa_be_x64_emit_cmp_b1("l", cons(sym("gpr"), 0), [sym("var"), "b"], [sym("imm-i"), 0], sx_lm, sx_vm, sh_fr, {}, [None, None, cmod0])
        )
    )
    r5_ok = (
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
                                                                                                (
                                                                                                    (
                                                                                                        xa_be_x64_ir_has_exact_op_p(r5_f64_ir, [150, 224, 0])
                                                                                                        if (not al_truthy(xa_be_x64_ir_has_op_p(r5_f64_ir, 80)))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_f64_ir, [9, "rt_f64_to_str_raw"]))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 51))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_ops_ir, [150, 224, 0]))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 148))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 145))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 144))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 143))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 142))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 31)))
                                                                    else None
                                                                )
                                                                if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 141))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 140))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, [141, 0]))
                                                        else None
                                                    )
                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, [140, "s", 0]))
                                                    else None
                                                )
                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, [28, 0, 0]))
                                                else None
                                            )
                                            if al_truthy(xa_air_rt_in_list_p("rt_rem_slot", wb_only_refs))
                                            else None
                                        )
                                        if (tc_auw_idx < tc_mvm_idx)
                                        else None
                                    )
                                    if (tc_auw_idx < tc_mvc_idx)
                                    else None
                                )
                                if (tc_auw_idx >= 0)
                                else None
                            )
                            if al_truthy(xa_be_x64_check_all_fns_ir(r5_irs, xa_air_mod_funcs(r5_mod)))
                            else None
                        )
                        if (not al_truthy(xa_air_err_p(r5_res)))
                        else None
                    )
                    if (not (r5_mod is None))
                    else None
                )
                if al_equal(nth(3, abi_f64str), True)
                else None
            )
            if (nth(2, abi_f64str) is None)
            else None
        )
        if al_equal(nth(1, abi_f64str), 1)
        else None
    )
    bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))")
    bj_mod = (tail(bj_pr) if al_truthy(head(bj_pr)) else raise_err(("bj parse: " + tail(bj_pr))))
    bj_fmap = map_put({}, "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2])
    bj_res = xa_be_x64_compile_mod_opts(bj_mod, bj_fmap, cmod0, None, True)
    bj_ir = (None if al_truthy(xa_air_err_p(bj_res)) else nth(0, nth(0, tail(bj_res))))
    bi_and_ok = al_bool((xa_be_x64_and_test_info(xa_air_mk_inst([["t", "i64"]], "l.and", [[sym("var"), "x"], [sym("imm-i"), 7]], None, None, None), xa_air_mk_inst(
        [["c", "b1"]],
        "l.eq",
        [[sym("var"), "t"], [sym("imm-i"), -9223372036854775808]],
        None,
        None,
        None
    ), map_put({}, "t", 1), {}, {}, None) is None))
    bi_bj_ok = al_bool((xa_be_x64_bool_join_info([
        sym("air-blk"),
        1,
        "j",
        [["p", "i64", None]],
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(
                    [["q", "b1"]],
                    "l.eq",
                    [[sym("var"), "p"], [sym("imm-i"), -9223372036854775808]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            sym("br"),
            [[sym("var"), "q"], [sym("blk-ref"), "t", None], [sym("blk-ref"), "f", None]],
            None,
            None
        ),
        None
    ], 1, map_put(map_put({}, "q", 1), "p", 1)) is None))
    fl_peep = xa_be_x64_peep_run([[23, 0, 1], [28, 0, 0], [5, "e", 10], [10, 3, 0], [0, 10], [76, "o", 2, 1]], cons(map_put({}, 10, True), {}), -1000000000, True, None, None, None, None, None)
    live_flags = [[22, 2, 3], [4, 8, 0], [7, 10], [0, 9], [21], [0, 10], [76, "b", 8, 9]]
    zero_live = xa_be_x64_peep_run(live_flags, xa_be_x64_peep_label_info(live_flags, {}, {}), -1000000000, None, None, None, None, None, None)
    jump_dead = [[4, 8, 0], [7, 10], [0, 9], [21], [0, 10], [22, 2, 3], [21]]
    zero_jump = xa_be_x64_peep_run(jump_dead, xa_be_x64_peep_label_info(jump_dead, {}, {}), -1000000000, None, None, None, None, None, None)
    zero_dead = xa_be_x64_peep_run([[4, 8, 0], [1, 3, 2], [28, 8, 8], [21]], cons({}, {}), -1000000000, None, None, None, None, None, None)
    removed_sink = [[10, 7, 0], [4, 11, 0], [1, 8, 9], [1, 10, 12], [32, 6, 0], [5, "e", 9], [4, 0, 7], [0, 9], [21]]
    zero_through_o2 = xa_peephole_o2(xa_be_x64_peep_run(removed_sink, xa_be_x64_peep_label_info(removed_sink, {}, {}), -1000000000, None, None, None, None, None, None))
    test_after_nop = [[32, 6, 0], [28, 6, 6], [5, "e", 9], [4, 0, 1], [0, 9], [21]]
    test_through_o2 = xa_peephole_o2(xa_be_x64_peep_run(test_after_nop, cons({}, {}), -1000000000, None, None, None, None, None, None))
    test_o2_tail = [[5, "e", 9], [4, 0, 1], [0, 9], [21]]
    lea_copy = xa_be_x64_peep_run([[14, 11, 2, 8], [1, 2, 11], [14, 11, 2, 8], [21]], cons({}, {}), -1000000000, None, None, None, None, None, None)
    lea_live = [[14, 11, 2, 8], [1, 2, 11], [14, 11, 11, 8], [21]]
    p_inv = xa_be_x64_peep_run([[5, "e", 10], [7, 20], [51], [0, 9], [0, 10], [7, 11], [0, 11], [0, 20]], cons(map_put(map_put(map_put({}, 20, True), 11, True), 10, True), {}), -1000000000, True, None, None, None, None, None)
    p_dmv = xa_be_x64_peep_run([[1, 3, 11], [1, 3, 10], [4, 1, 0], [51], [0, 10], [14, 2, 3, 8], [22, 2, 1]], cons(map_put({}, 10, True), {}), -1000000000, True, None, None, None, None, None)
    p_add = xa_be_x64_peep_run([[11, 0, 16], [11, 0, 7], [1, 1, 3], [12, 1, 5], [2, 1, 1, 16], [21]], cons({}, {}), -1000000000, True, None, None, None, None, None)
    sx_sp_vm = map_put(map_put(map_put({}, "v", 2), "i", 1), "b", 0)
    sx_sp_lm = map_put(map_put(map_put({}, 2, "rdx"), 1, [sym("raw-slot"), 0]), 0, "rax")
    sx_sp_fr = [
        sym("x64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        map_put({}, 0, -16),
        -32,
        -48,
        -64,
        -80,
        96,
        96,
        {},
        None,
        {},
        None,
        0,
        0,
        {},
        0,
        0,
        {}
    ]
    sx_sp_st = reverse(
        nth(
            0,
            xa_be_x64_emit_storex([
                [sym("imm-type"), "i32"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 4],
                [sym("imm-i"), 16],
                [sym("var"), "v"]
            ], {}, sx_sp_lm, sx_sp_vm, sx_sp_fr, {}, [None, None, cmod0])
        )
    )
    sx_sp_ld = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), [
                [sym("imm-type"), "i64"],
                [sym("var"), "b"],
                [sym("var"), "i"],
                [sym("imm-i"), 8],
                [sym("imm-i"), 16]
            ], "i64", sx_sp_lm, sx_sp_vm, sx_sp_fr, {}, [None, None, cmod0])
        )
    )
    adv_ok = (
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
                                                                                                (
                                                                                                    al_bool(al_num_eq(xa_list_len(sx_sp_ld), 2))
                                                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_ld, [44, 2, 0, 11, 16]))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_ld, [2, 11, 5, -16]))
                                                                                                else None
                                                                                            )
                                                                                            if al_num_eq(xa_list_len(sx_sp_st), 2)
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_st, [43, 0, 11, 2, 16]))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_st, [2, 11, 5, -16]))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(p_add, [2, 1, 3, 11]))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(p_add, [11, 0, 23]))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(p_dmv, [163, 1, 1]))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(xa_be_x64_ir_has_exact_op_p(p_dmv, [1, 3, 11])))
                                                                    else None
                                                                )
                                                                if (not al_truthy(xa_be_x64_ir_has_op_p(p_inv, 7)))
                                                                else None
                                                            )
                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(p_inv, [5, "ne", 20]))
                                                            else None
                                                        )
                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(fl_peep, [28, 0, 0]))
                                                        else None
                                                    )
                                                    if al_equal(lea_live, xa_be_x64_peep_run(lea_live, cons({}, {}), -1000000000, None, None, None, None, None, None))
                                                    else None
                                                )
                                                if al_equal(lea_copy, [[14, 2, 2, 8], [14, 11, 2, 8], [21]])
                                                else None
                                            )
                                            if (al_equal(test_through_o2, cons([32, 6, 0], test_o2_tail)) or
                                                al_equal(test_through_o2, cons([28, 6, 6], test_o2_tail)) or
                                                al_equal(test_through_o2, cons([32, 6, 0], cons([28, 6, 6], test_o2_tail))))
                                            else None
                                        )
                                        if al_truthy(al_or(
                                            xa_be_x64_ir_has_exact_op_p(zero_through_o2, [4, 11, 0]),
                                            lambda: xa_be_x64_ir_has_exact_op_p(zero_through_o2, [163, 11, 11])
                                        ))
                                        else None
                                    )
                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(zero_through_o2, [32, 6, 0]))
                                    else None
                                )
                                if al_equal(zero_dead, [[163, 8, 8], [1, 3, 2], [28, 8, 8], [21]])
                                else None
                            )
                            if al_equal(zero_jump, cons([163, 8, 8], tail(jump_dead)))
                            else None
                        )
                        if al_equal(zero_live, live_flags)
                        else None
                    )
                    if al_truthy(bi_bj_ok)
                    else None
                )
                if al_truthy(bi_and_ok)
                else None
            )
            if al_truthy(xa_be_x64_ir_has_op_p(bj_ir, 140))
            else None
        )
        if (not al_truthy(xa_air_err_p(bj_res)))
        else None
    )
    raw_ok = (xa_be_x64_bclo_align_ok_p() if al_truthy(xa_be_x64_raw_str_align_ok_p(24)) else None)
    jit_res = xa_be_x64_jit_selftest(cmod0)
    jit_ok = al_eq(jit_res, True)
    simd_st = xa_be_x64_simd_selftest()
    simd_ok = al_eq(simd_st, True)
    all_ok = (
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
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        ((simd_ok if al_truthy(jit_ok) else None) if al_truthy(raw_ok) else None)
                                                                                        if al_truthy(adv_ok)
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(r5_ok)
                                                                                    else None
                                                                                )
                                                                                if al_truthy(r4e_ok)
                                                                                else None
                                                                            )
                                                                            if al_truthy(r3_ok)
                                                                            else None
                                                                        )
                                                                        if al_truthy(sx_ok)
                                                                        else None
                                                                    )
                                                                    if al_truthy(lim_ok)
                                                                    else None
                                                                )
                                                                if al_truthy(sh_ok)
                                                                else None
                                                            )
                                                            if al_truthy(m4b_ok)
                                                            else None
                                                        )
                                                        if al_truthy(priv_ok)
                                                        else None
                                                    )
                                                    if al_truthy(self_counted_ok)
                                                    else None
                                                )
                                                if al_truthy(h2_ok)
                                                else None
                                            )
                                            if al_truthy(neg_ok)
                                            else None
                                        )
                                        if al_truthy(par_lbl_ok)
                                        else None
                                    )
                                    if al_truthy(cs_ok)
                                    else None
                                )
                                if al_truthy(vb_ok)
                                else None
                            )
                            if al_truthy(peep_ok)
                            else None
                        )
                        if al_truthy(m3_checks)
                        else None
                    )
                    if al_truthy(fast_ok)
                    else None
                )
                if al_truthy(full_ok)
                else None
            )
            if al_truthy(parsed_ok)
            else None
        )
        if al_truthy(abi_ok)
        else None
    )
    if al_truthy(all_ok):
        return xa_air_ok(
            [
                sym("abi"),
                abi_ok,
                sym("full"),
                full_ok,
                sym("fast"),
                fast_ok,
                sym("m3"),
                m3_checks,
                sym("peephole"),
                peep_ok,
                sym("val-bits"),
                vb_ok,
                sym("clo-self"),
                cs_ok,
                sym("par-lbl"),
                par_lbl_ok,
                sym("neg-caught"),
                neg_ok,
                sym("h2-big-shift"),
                h2_ok,
                sym("priv"),
                priv_ok,
                sym("m4b"),
                m4b_ok,
                sym("shift-clobber"),
                sh_ok,
                sym("limits"),
                lim_ok,
                sym("sib-loadx-storex"),
                sx_ok,
                sym("r3"),
                r3_ok,
                sym("r4e"),
                r4e_ok,
                sym("r5"),
                r5_ok,
                sym("raw-data"),
                raw_ok,
                sym("jit"),
                jit_ok,
                sym("simd"),
                simd_ok,
                sym("n-funcs"),
                (xa_list_len(nth(0, tail(res_full))) if al_truthy(full_ok) else 0)
            ]
        )
    else:
        return xa_air_err(
            [
                sym("abi"),
                abi_ok,
                sym("parsed"),
                (True if al_truthy(parsed_ok) else tail(pr)),
                sym("full"),
                (tail(res_full) if al_truthy(xa_air_err_p(res_full)) else full_ok),
                sym("fast"),
                (tail(res_fast) if al_truthy(xa_air_err_p(res_fast)) else fast_ok),
                sym("m3"),
                m3_checks,
                sym("peephole"),
                peep_ok,
                sym("val-bits"),
                (tail(vb_res) if al_truthy(xa_air_err_p(vb_res)) else vb_ok),
                sym("clo-self"),
                (tail(cs_res_full) if al_truthy(xa_air_err_p(cs_res_full)) else cs_ok),
                sym("par-lbl"),
                par_lbl_ok,
                sym("neg-caught"),
                neg_ok,
                sym("h2-big-shift"),
                (tail(h2_res) if al_truthy(xa_air_err_p(h2_res)) else h2_ok),
                sym("priv"),
                (tail(priv_res_full) if al_truthy(xa_air_err_p(priv_res_full)) else priv_ok),
                sym("m4b"),
                (tail(m4b_res) if al_truthy(xa_air_err_p(m4b_res)) else (True if al_truthy(m4b_ok) else [
                    sym("sys"),
                    m4b_sys_ok,
                    sym("al18"),
                    xa_be_x64_ir_has_op_p(m4b_al_ir, 18),
                    sym("al14"),
                    xa_be_x64_ir_has_op_p(m4b_al_ir, 14),
                    sym("alchk"),
                    xa_be_x64_check_ir_opts(m4b_al_ir, None, 0, True),
                    sym("fl18"),
                    xa_be_x64_ir_has_op_p(m4b_fl_ir, 18),
                    sym("flchk"),
                    xa_be_x64_check_ir_opts(m4b_fl_ir, None, 0, True),
                    sym("sy53"),
                    xa_be_x64_ir_has_op_p(m4b_sy_ir, 53),
                    sym("sychk"),
                    xa_be_x64_check_ir_opts(m4b_sy_ir, None, 0, True)
                ])),
                sym("shift-clobber"),
                sh_ok,
                sym("limits"),
                lim_ok,
                sym("sib-loadx-storex"),
                [
                    sym("l64"),
                    xa_be_x64_ir_has_exact_op_p(sx_l64, [44, 2, 0, 1]),
                    sym("l64len"),
                    xa_list_len(sx_l64),
                    sym("l32"),
                    xa_be_x64_ir_has_exact_op_p(sx_l32, [120, 2, 0, 1]),
                    sym("l32sh"),
                    xa_be_x64_ir_count_op(sx_l32, 34, 0),
                    sym("l32sa"),
                    xa_be_x64_ir_count_op(sx_l32, 36, 0),
                    sym("l8"),
                    xa_be_x64_ir_has_exact_op_p(sx_l8, [40, 2, 0, 1]),
                    sym("s64"),
                    xa_be_x64_ir_has_exact_op_p(sx_s64, [45, 0, 1, 2]),
                    sym("s32"),
                    xa_be_x64_ir_has_exact_op_p(sx_s32, [43, 0, 1, 2]),
                    sym("s8"),
                    xa_be_x64_ir_has_exact_op_p(sx_s8, [41, 0, 1, 2]),
                    sym("rbp"),
                    xa_be_x64_ir_has_exact_op_p(sx_rbp, [44, 2, 5, 1]),
                    sym("r13"),
                    xa_be_x64_ir_has_exact_op_p(sx_r13, [44, 2, 13, 1]),
                    sym("rsp"),
                    [al_bool((not al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 44)))), xa_be_x64_ir_has_op_p(sx_rsp, 34)],
                    sym("r12"),
                    [al_bool((not al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 44)))), xa_be_x64_ir_has_op_p(sx_r12, 34)],
                    sym("d16"),
                    xa_be_x64_ir_has_exact_op_p(sx_d16, [44, 2, 0, 1, 16]),
                    sym("sd16"),
                    xa_be_x64_ir_has_exact_op_p(sx_sd16, [45, 0, 1, 2, 16]),
                    sym("chk1"),
                    xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_rbp, [[21]])), None, 0, True),
                    sym("chk2"),
                    xa_be_x64_check_ir_opts(cons([0, "xfn_sx"], xa_append_fast(sx_r13, [[21]])), None, 0, True)
                ],
                sym("r3"),
                (tail(r3_res) if al_truthy(xa_air_err_p(r3_res)) else (True if al_truthy(r3_ok) else [
                    sym("nogc"),
                    r3_nogc_ok,
                    sym("chk"),
                    xa_be_x64_check_all_fns_ir(r3_irs, xa_air_mod_funcs(r3_mod)),
                    sym("clz"),
                    [
                        xa_be_x64_ir_has_op_p(r3_clz_ir, 139),
                        al_bool((not al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 18))))
                    ],
                    sym("mem"),
                    [
                        xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [4, 0, 72340172838076673]),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 37),
                        xa_be_x64_ir_has_exact_op_p(r3_mem_ir, [3, 7, 0, 0]),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 39),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 55),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 54)
                    ],
                    sym("sel"),
                    [
                        xa_be_x64_ir_has_op_p(r3_sel_ir, 76),
                        xa_be_x64_ir_count_op(r3_sel_ir, 5, 0),
                        al_bool((not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 7)))),
                        al_bool((not al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 18)))),
                        xa_be_x64_ir_has_exact_op_p(sel_c_alias, [28, 0, 0]),
                        xa_be_x64_ir_has_exact_op_p(sel_c_alias, [76, "ne", 0, 1]),
                        xa_be_x64_ir_has_exact_op_p(sel_t_alias, [76, "e", 1, 11]),
                        xa_be_x64_ir_has_exact_op_p(sel_f_alias, [76, "ne", 2, 11]),
                        xa_be_x64_ir_has_op_p(sel_str_c, 5)
                    ],
                    sym("frameless"),
                    [
                        al_bool((not al_truthy(xa_be_x64_ir_has_op_p(r3_load_ir, 18)))),
                        xa_be_x64_ir_has_op_p(r3_bsw_ir, 18)
                    ]
                ])),
                sym("r4e"),
                (tail(r4e_res) if al_truthy(xa_air_err_p(r4e_res)) else r4e_ok),
                sym("r5"),
                (tail(r5_res) if al_truthy(xa_air_err_p(r5_res)) else r5_ok),
                sym("raw-data"),
                raw_ok,
                sym("jit"),
                jit_res,
                sym("simd"),
                simd_st
            ]
        )

