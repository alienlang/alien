# [Alien pure view (python) | 598 fns, 0 structs | 6 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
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

# Backend AArch64 type aliases (Wave 1+2 parameterized containers).
type XaBeA64StrList = list[str]

type XaBeA64I64List = list[int]

type XaBeA64I64Pair = tuple[int, int]

type XaBeA64SlotMap = dict[int, int]

type XaBeA64RegOffList = list[tuple[str, int]]

type XaBeA64RegPairList = list[tuple[int, int]]

type XaBeA64Alist[K, V] = list[tuple[K, V]]

# Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
# ([-2^60, 2^60 - 1]) so immediate constants avoid heap bigint boxing.
def xa_be_a64_fixnum_fits(n):
    return (al_bool((n >= -1152921504606846976)) and al_bool((n <= 1152921504606846975)))

# Check whether a signed integer fits in signed 32-bit range ([-2^31, 2^31 - 1]).
def xa_be_a64_i32_fits(n):
    return (al_bool((n >= -2147483648)) and al_bool((n <= 2147483647)))

# Round a non-negative integer up to the next multiple of `align` (used for
# 16B stack frames, 64KiB ELF segments, and static data object alignment).
def xa_be_a64_align_up(n: int, align: int) -> int:
    if ((align <= 1) or (n <= 0)):
        if (n < 0):
            return 0
        else:
            return n
    else:
        rem = (n % align)
        if al_equal(rem, 0):
            return n
        else:
            return (n + (align - rem))

# Return the larger of two fixnums; used to compute peak frame staging slots.
def xa_be_a64_max2(a: int, b: int) -> int:
    if (a >= b):
        return a
    else:
        return b

# Structural list membership predicate used for forbidden-register filtering and selftests.
def xa_be_a64_in_list_p[A](x: A, xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_be_a64_in_list_p(x, tail(xs))

# Tail-recursive helper concatenating diagnostic entries with "; " separators.
def xa_be_a64_join_errs_loop(errs, acc):
    if (errs is None):
        return acc
    elif pairp(errs):
        s = (head(errs) if stringp(head(errs)) else format_sexp(head(errs)))
        return xa_be_a64_join_errs_loop(tail(errs), (s if al_equal(acc, "") else xa_cat3(acc, "; ", s)))
    else:
        if stringp(errs):
            return errs
        else:
            return format_sexp(errs)

# Format a list of verifier or IR-checker error values into a single message string.
def xa_be_a64_join_errs(errs):
    return xa_be_a64_join_errs_loop(errs, "")

# Decode an ASCII hex character ('0'-'9', 'a'-'f', 'A'-'F') to 0..15, or -1.
def xa_be_a64_hex_digit(cc: int) -> int:
    if ((cc >= 48) and (cc <= 57)):
        return al_wrap((cc - 48))
    elif ((cc >= 97) and (cc <= 102)):
        return al_wrap((10 + al_wrap((cc - 97))))
    elif ((cc >= 65) and (cc <= 70)):
        return al_wrap((10 + al_wrap((cc - 65))))
    else:
        return -1

# Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
def xa_be_a64_parse_hex_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        d = xa_be_a64_hex_digit(al_at(s, i))
        if (d < 0):
            return acc
        else:
            return xa_be_a64_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))

# Reinterpret an unsigned 64-bit value above INT64_MAX as a signed two's-complement i64.
def xa_be_a64_u64_to_i64(u):
    if (u > 9223372036854775807):
        return (u - 18446744073709551616)
    else:
        return u

# Parse a "0x..." float bit-pattern literal into a signed 64-bit integer.
def xa_be_a64_parse_hex_i64(s):
    return xa_be_a64_u64_to_i64(xa_be_a64_parse_hex_loop(s, 2, al_len(s), 0))

# Map symbolic IEEE-754 special literals (+inf, -inf, nan) to their signed 64-bit encodings.
def xa_be_a64_float_special_bits(s):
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
def xa_be_a64_norm_qval_push_vec(v, i, n, stk):
    if (i < 0):
        return stk
    else:
        return xa_be_a64_norm_qval_push_vec(v, al_wrap((i - 1)), n, cons([sym("eval"), al_vec_ref(v, i)], stk))

# Convert a compile-time map literal into an association list for quote initialization.
def xa_be_a64_norm_qval_map_alist[Tk, Tv](ks: list[Tk], m: dict[Tk, Tv], acc: XaBeA64Alist[Tk, Tv]) -> XaBeA64Alist[Tk, Tv]:
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return xa_be_a64_norm_qval_map_alist(tail(ks), m, cons(cons(k, m.get(k)), acc))

# Iterative stack machine rewriting nested vectors and maps in quoted AIR data
# into tagged __xa_vec_lit / __xa_map_lit lists for module quote interning.
def xa_be_a64_norm_qval_loop(stk, valstk):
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
                alist = xa_be_a64_norm_qval_map_alist(map_keys(x), x, None)
                return xa_be_a64_norm_qval_loop(cons([sym("eval"), alist], cons([sym("mkmap")], rem)), valstk)
            elif vecp(x):
                n = al_len(x)
                return xa_be_a64_norm_qval_loop(xa_be_a64_norm_qval_push_vec(x, al_wrap((n - 1)), n, cons([sym("mkvec"), n], rem)), valstk)
            elif pairp(x):
                return xa_be_a64_norm_qval_loop(cons([sym("eval"), head(x)], cons([sym("eval"), tail(x)], cons([sym("mkcons")], rem))), valstk)
            else:
                return xa_be_a64_norm_qval_loop(rem, cons(x, valstk))
        elif al_eq(tag, sym("mkcons")):
            d = head(valstk)
            a = head(tail(valstk))
            return xa_be_a64_norm_qval_loop(rem, cons(cons(a, d), tail(tail(valstk))))
        elif al_eq(tag, sym("mkmap")):
            return xa_be_a64_norm_qval_loop(rem, cons(cons(sym("__xa_map_lit"), head(valstk)), tail(valstk)))
        elif al_eq(tag, sym("mkvec")):
            return xa_be_a64_norm_qval_take(nth(1, cmd), rem, valstk, None)
        else:
            return xa_be_a64_norm_qval_loop(rem, valstk)

# Pop k normalized elements from the value stack and wrap them in a __xa_vec_lit list.
def xa_be_a64_norm_qval_take(k, rem, valstk, acc):
    if (k <= 0):
        return xa_be_a64_norm_qval_loop(rem, cons(cons(sym("__xa_vec_lit"), acc), valstk))
    else:
        return xa_be_a64_norm_qval_take(al_wrap((k - 1)), rem, tail(valstk), cons(head(valstk), acc))

# Normalize a quoted constant datum so xa-cmod-add-quote and init-qval can serialize it.
def xa_be_a64_norm_qval(x):
    return xa_be_a64_norm_qval_loop([[sym("eval"), x]], None)

# Resolve an AIR function name to its AArch64 code label, defaulting to "xfn_<name>".
def xa_be_a64_fn_lbl(fname, fn_lbl_map):
    h = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
    if (h is None):
        return ("xfn_" + fname)
    else:
        return nth(0, h)

# Resolve a function or __xa_b_ builtin name to its static closure label, keeping
# builtin closures protected from user function-map overrides.
def xa_be_a64_clo_lbl(fname, fn_lbl_map):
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

# Look up a compiled function's declared fixed arity in the label map, or -1.
def xa_be_a64_fn_arity(fname, fn_lbl_map):
    h = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
    if (h is None):
        return -1
    else:
        return nth(2, h)

# Tail-recursively copy elements of a vector into a list.
def xa_be_a64_vec_to_list_loop[A](v: list[A], i: int, n: int, acc: list[A]) -> list[A]:
    if (i >= n):
        return reverse(acc)
    else:
        return xa_be_a64_vec_to_list_loop(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))

# Convert a vector datum into a list (passing lists through unchanged) for data emission.
def xa_be_a64_vec_to_list(v):
    if vecp(v):
        return xa_be_a64_vec_to_list_loop(v, 0, al_len(v), None)
    else:
        return v

# Map AArch64 (and x86-alias) condition code strings or 4-bit integers to ARMv8 cond nibble 0..15.
def xa_be_a64_cc_code(cc):
    if (al_equal(cc, "eq") or al_equal(cc, "e")):
        return 0
    elif al_equal(cc, "ne"):
        return 1
    elif (al_equal(cc, "cs") or al_equal(cc, "hs") or al_equal(cc, "ae")):
        return 2
    elif (al_equal(cc, "cc") or al_equal(cc, "lo") or al_equal(cc, "b")):
        return 3
    elif (al_equal(cc, "mi") or al_equal(cc, "s")):
        return 4
    elif (al_equal(cc, "pl") or al_equal(cc, "ns")):
        return 5
    elif (al_equal(cc, "vs") or al_equal(cc, "o")):
        return 6
    elif (al_equal(cc, "vc") or al_equal(cc, "no")):
        return 7
    elif (al_equal(cc, "hi") or al_equal(cc, "a")):
        return 8
    elif (al_equal(cc, "ls") or al_equal(cc, "be")):
        return 9
    elif al_equal(cc, "ge"):
        return 10
    elif (al_equal(cc, "lt") or al_equal(cc, "l")):
        return 11
    elif (al_equal(cc, "gt") or al_equal(cc, "g")):
        return 12
    elif al_equal(cc, "le"):
        return 13
    elif al_equal(cc, "al"):
        return 14
    elif al_equal(cc, "nv"):
        return 15
    elif numberp(cc):
        return (cc & 15)
    else:
        raise RuntimeError(("Unknown AArch64 cond: " + str(cc)))

# Return the inverted ARMv8 condition mnemonic (used for fallthrough branches and far-branch widening).
def xa_be_a64_invert_cc(cc):
    __xar_case_k = xa_be_a64_cc_code(cc)
    if al_equal(__xar_case_k, 0):
        return "ne"
    elif al_equal(__xar_case_k, 1):
        return "eq"
    elif al_equal(__xar_case_k, 2):
        return "cc"
    elif al_equal(__xar_case_k, 3):
        return "cs"
    elif al_equal(__xar_case_k, 4):
        return "pl"
    elif al_equal(__xar_case_k, 5):
        return "mi"
    elif al_equal(__xar_case_k, 6):
        return "vc"
    elif al_equal(__xar_case_k, 7):
        return "vs"
    elif al_equal(__xar_case_k, 8):
        return "ls"
    elif al_equal(__xar_case_k, 9):
        return "hi"
    elif al_equal(__xar_case_k, 10):
        return "lt"
    elif al_equal(__xar_case_k, 11):
        return "ge"
    elif al_equal(__xar_case_k, 12):
        return "le"
    elif al_equal(__xar_case_k, 13):
        return "gt"
    elif al_equal(__xar_case_k, 14):
        return "nv"
    elif al_equal(__xar_case_k, 15):
        return "al"
    else:
        return "ne"

# Validate that a hardware register index is an integer in 0..31 before bit-packing.
def xa_be_a64_chk_reg31(r, what):
    if (numberp(r) and (not f64p(r)) and al_truthy(xa_be_a64_fixnum_fits(r)) and (r >= 0) and (r <= 31)):
        return r
    else:
        raise RuntimeError(("Invalid AArch64 register for " + (what + (": " + str(r)))))

# Bounds-check an unsigned immediate field against [0, max] during instruction encoding.
def xa_be_a64_chk_u(v, max_2, what):
    if (numberp(v) and (v >= 0) and (v <= max_2)):
        return v
    else:
        raise RuntimeError(("Invalid AArch64 " + (what + (": " + str(v)))))

# Bounds-check a signed immediate field against [lo, hi] during instruction encoding.
def xa_be_a64_chk_s(v, lo, hi, what):
    if (numberp(v) and (v >= lo) and (v <= hi)):
        return v
    else:
        raise RuntimeError(("Invalid AArch64 " + (what + (": " + str(v)))))

# Mask an encoded AArch64 instruction word to 32 unsigned bits.
def xa_be_a64_u32(w):
    return (w & 4294967295)

# Encode a 64-bit move-wide instruction (MOVZ/MOVK/MOVN) with imm16 and 16-bit lane shift hw (0..3).
def xa_be_a64_movw_word(base, rd, imm16, hw):
    return xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_u(hw, 3, "movw hw") << 21)) | (al_wrap((xa_be_a64_chk_u(imm16, 65535, "movw imm16") << 5)) | xa_be_a64_chk_reg31(rd, "movw rd")))))

# Encode a standard 3-register ARMv8 data-processing/FP instruction word (rd, rn, rm).
def xa_be_a64_dproc2_word(base, rd, rn, rm):
    return xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_reg31(rm, "rm") << 16)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd")))))

# Encode a 4-register ARMv8 multiply-accumulate instruction word (MADD/MSUB/FMADD: rd, rn, rm, ra).
def xa_be_a64_dproc3_word(base, rd, rn, rm, ra):
    return xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_reg31(rm, "rm") << 16)) | (al_wrap((xa_be_a64_chk_reg31(ra, "ra") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd"))))))

# Encode an ARMv8 12-bit unsigned immediate ALU/load-store word (rd, rn, imm12).
def xa_be_a64_imm12_word(base, rd, rn, imm12):
    return xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_u(imm12, 4095, "imm12") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd")))))

# Encode an ARMv8 logical-immediate or bitfield instruction word (N, immr, imms, rn, rd).
def xa_be_a64_bitm_word(base, rd, rn, n, immr, imms):
    return xa_be_a64_u32((base | (al_wrap(((n & 1) << 22)) | (al_wrap((xa_be_a64_chk_u(immr, 63, "immr") << 16)) | (al_wrap((xa_be_a64_chk_u(imms, 63, "imms") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rd, "rd")))))))

# Encode an ARMv8 unscaled load/store (LDUR*/STUR*) with 9-bit signed byte offset [-256, 255].
def xa_be_a64_ldst_unscaled_word(base, rt, rn, simm9):
    s = xa_be_a64_chk_s(simm9, -256, 255, "simm9")
    return xa_be_a64_u32((base | (al_wrap(((s & 511) << 12)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rt, "rt")))))

# Encode an ARMv8 register-offset load/store `[Xn, Xm, LSL #scale]` with S-bit scaling toggle (0 or 1, else raises).
def xa_be_a64_ldst_reg_word(base, rt, rn, rm, sbit):
    return xa_be_a64_u32((base | (al_wrap((xa_be_a64_chk_reg31(rm, "rm") << 16)) | (al_wrap((xa_be_a64_chk_u(sbit, 1, "ldst-reg S bit") << 12)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rt, "rt"))))))

# Encode an ARMv8 unsigned scaled-offset load/store (LDR*/STR*), verifying alignment and imm12 range.
def xa_be_a64_ldst_scaled_word(base, rt, rn, off, scale):
    u = xa_be_a64_chk_u(off, (4095 * scale), "scaled offset")
    rem = (u % scale)
    if (not al_num_eq(rem, 0)):
        raise RuntimeError(("Unaligned scaled offset: " + str(off)))
    else:
        return xa_be_a64_imm12_word(base, rt, rn, al_div(u, scale))

# Encode an ARMv8 64-bit register-pair load/store (STP/LDP pre, post, or signed offset) with simm7.
def xa_be_a64_pair_word(base, rt1, rt2, rn, simm7):
    s = xa_be_a64_chk_s(simm7, -64, 63, "pair simm7")
    return xa_be_a64_u32((base | (al_wrap(((s & 127) << 15)) | (al_wrap((xa_be_a64_chk_reg31(rt2, "rt2") << 10)) | (al_wrap((xa_be_a64_chk_reg31(rn, "rn") << 5)) | xa_be_a64_chk_reg31(rt1, "rt1"))))))

# NEON (AdvSIMD) integer arrangement bits Q<<30 | size<<22 for `b8 b16 h4 h8 s2 s4 d2`; `d2-ok` is nil for the
# ops that reserve 64-bit lanes (MUL, MLA). Raises on any other arrangement.
def xa_be_a64_v_arr_bits(arr, d2_ok):
    __xar_case_k = arr
    if al_equal(__xar_case_k, sym("b8")):
        return 0
    elif al_equal(__xar_case_k, sym("b16")):
        return 1073741824
    elif al_equal(__xar_case_k, sym("h4")):
        return 4194304
    elif al_equal(__xar_case_k, sym("h8")):
        return 1077936128
    elif al_equal(__xar_case_k, sym("s2")):
        return 8388608
    elif al_equal(__xar_case_k, sym("s4")):
        return 1082130432
    elif al_equal(__xar_case_k, sym("d2")):
        if al_truthy(d2_ok):
            return 1086324736
        else:
            raise RuntimeError("Invalid AArch64 NEON arrangement d2 for this op")
    else:
        raise RuntimeError(("Invalid AArch64 NEON arrangement: " + str(arr)))

# NEON floating-point arrangement bits Q<<30 | sz<<22 for `s2 s4 d2` (bit 23 belongs to the FP opcode).
def xa_be_a64_v_fp_arr_bits(arr):
    __xar_case_k = arr
    if al_equal(__xar_case_k, sym("s2")):
        return 0
    elif al_equal(__xar_case_k, sym("s4")):
        return 1073741824
    elif al_equal(__xar_case_k, sym("d2")):
        return 1077936128
    else:
        raise RuntimeError(("Invalid AArch64 NEON FP arrangement: " + str(arr)))

# Element width in bits of a NEON arrangement symbol.
def xa_be_a64_v_arr_ebits(arr):
    __xar_case_k = arr
    if al_equal(__xar_case_k, sym("b8")) or al_equal(__xar_case_k, sym("b16")):
        return 8
    elif al_equal(__xar_case_k, sym("h4")) or al_equal(__xar_case_k, sym("h8")):
        return 16
    elif al_equal(__xar_case_k, sym("s2")) or al_equal(__xar_case_k, sym("s4")):
        return 32
    elif al_equal(__xar_case_k, sym("d2")):
        return 64
    else:
        raise RuntimeError(("Invalid AArch64 NEON arrangement: " + str(arr)))

# NEON across-lanes (ADDV/SMINV/SMAXV) arrangement bits: as xa-be-a64-v-arr-bits minus the reserved s2 and d2.
def xa_be_a64_v_across_bits(arr):
    if al_eq(arr, sym("s2")):
        raise RuntimeError("Invalid AArch64 NEON across-lanes arrangement s2")
    else:
        return xa_be_a64_v_arr_bits(arr, None)

# Encode a NEON shift-by-immediate (USHR/USRA): immh:immb = 2*esize - shift for a shift of 1..esize bits; only
# the Q bit of the arrangement is used (immh carries the element size).
def xa_be_a64_v_shr_word(base, arr, rd, rn, sh):
    eb = xa_be_a64_v_arr_ebits(arr)
    s = xa_be_a64_chk_s(sh, 1, eb, "NEON shift")
    qbit = (xa_be_a64_v_arr_bits(arr, True) & 1073741824)
    return xa_be_a64_dproc2_word(((base | qbit) | al_wrap((al_wrap((al_wrap((2 * eb)) - s)) << 16))), rd, rn, 0)

# imm5 field of a NEON element copy (DUP/UMOV/SMOV): index << (log2(bytes) + 1) | 1 << log2(bytes), the index
# ranging over one 128-bit register.
def xa_be_a64_v_imm5(ebits, idx):
    lg = (lambda __xar_k: (0 if al_equal(__xar_k, 8) else (1 if al_equal(__xar_k, 16) else (2 if al_equal(__xar_k, 32) else (3 if al_equal(__xar_k, 64) else raise_err("Invalid AArch64 NEON element width"))))))(ebits)
    return (al_wrap((xa_be_a64_chk_u(idx, al_wrap(((16 >> (lg & 63)) - 1)), "NEON lane index") << (al_wrap((lg + 1)) & 63))) | al_wrap((1 << (lg & 63))))

# Encode a NEON element copy word: base | imm5<<16 | Rn<<5 | Rd (imm5 occupies the 3-register Rm field).
def xa_be_a64_v_copy_word(base, ebits, rd, rn, idx):
    return xa_be_a64_dproc2_word(base, rd, rn, xa_be_a64_v_imm5(ebits, idx))

# Look up a label's resolved virtual address in the assembler symbol table, enforcing code-label checks.
def xa_be_a64_lookup_lbl(name, lbls, code_p):
    info = (None if (lbls is None) else lbls.get(name))
    if (info is None):
        raise RuntimeError(("Unknown AArch64 label: " + str(name)))
    elif pairp(info):
        if (al_truthy(code_p) and (tail(info) is None)):
            raise RuntimeError(("AArch64 code label required: " + str(name)))
        else:
            return head(info)
    else:
        return info

# Encode a 2-instruction `ADRP rd, page; ADD rd, rd, #pageoff` PC-relative address sequence (±4 GiB).
def xa_be_a64_adrp_words_addr(rd, tgt_vaddr, pc_vaddr):
    pc_page = (pc_vaddr >> 12)
    tgt_page = (tgt_vaddr >> 12)
    imm21 = (tgt_page - pc_page)
    _chk = xa_be_a64_chk_s(imm21, -1048576, 1048575, "adrp imm21")
    immlo = (imm21 & 3)
    immhi = ((imm21 >> 2) & 524287)
    w0 = xa_be_a64_u32((2415919104 | (al_wrap((immlo << 29)) | (al_wrap((immhi << 5)) | xa_be_a64_chk_reg31(rd, "adrp rd")))))
    __th_1 = (tgt_vaddr & 4095)
    __th_2 = xa_be_a64_imm12_word(2432696320, rd, rd, __th_1)
    return cons(w0, __th_2)

# Resolve a label address and encode its 2-word ADRP+ADD sequence relative to pc-vaddr.
def xa_be_a64_adrp_words(rd, lbl, pc_vaddr, lbls):
    return xa_be_a64_adrp_words_addr(rd, xa_be_a64_lookup_lbl(lbl, lbls, None), pc_vaddr)

# Encode an unconditional PC-relative branch (`B`/`BL`) from a 4-byte-aligned ±128 MiB byte delta.
def xa_be_a64_branch_delta_word(base, delta, lbl):
    if ((delta >= -134217728) and (delta < 134217728) and al_num_eq((delta & 3), 0)):
        return xa_be_a64_u32((base | ((delta >> 2) & 67108863)))
    else:
        raise RuntimeError(("AArch64 branch target out of ±128MiB range: " + str(lbl)))

# Resolve a code label and encode a PC-relative `B` or `BL` instruction word.
def xa_be_a64_branch_word(base, lbl, pc_vaddr, lbls):
    tgt = xa_be_a64_lookup_lbl(lbl, lbls, True)
    return xa_be_a64_branch_delta_word(base, (tgt - pc_vaddr), lbl)

# Encode `B.<cond> label` within ARMv8's ±1 MiB signed imm19 branch range.
def xa_be_a64_bcond_word(cc, lbl, pc_vaddr, lbls):
    tgt = xa_be_a64_lookup_lbl(lbl, lbls, True)
    delta = (tgt - pc_vaddr)
    code = xa_be_a64_cc_code(cc)
    if ((delta >= -1048576) and (delta < 1048576) and al_num_eq((delta & 3), 0)):
        return xa_be_a64_u32((1409286144 | (al_wrap((((delta >> 2) & 524287) << 5)) | code)))
    else:
        raise RuntimeError(("AArch64 b.cond target out of ±1MiB range: " + str(lbl)))

# Encode a widened 8-byte conditional branch (`B.!cond +8; B label`, or `B label; NOP` for AL/NV)
# to reach targets beyond ±1 MiB up to ±128 MiB.
def xa_be_a64_bcond_far_words(cc, lbl, pc_vaddr, lbls):
    c = xa_be_a64_cc_code(cc)
    if (c >= 14):
        return cons(xa_be_a64_branch_word(335544320, lbl, pc_vaddr, lbls), 3573751839)
    else:
        inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(cc))
        w0 = xa_be_a64_u32((1409286144 | (al_wrap((2 << 5)) | inv)))
        w1 = xa_be_a64_branch_word(335544320, lbl, (pc_vaddr + 4), lbls)
        return cons(w0, w1)

# Encode `CBZ`/`CBNZ Xt, label` within ARMv8's ±1 MiB signed imm19 range.
def xa_be_a64_cbz_word(is_nz, rt, lbl, pc_vaddr, lbls):
    tgt = xa_be_a64_lookup_lbl(lbl, lbls, True)
    delta = (tgt - pc_vaddr)
    base = (3036676096 if al_truthy(is_nz) else 3019898880)
    r = xa_be_a64_chk_reg31(rt, "cbz rt")
    if ((delta >= -1048576) and (delta < 1048576) and al_num_eq((delta & 3), 0)):
        return xa_be_a64_u32((base | (al_wrap((((delta >> 2) & 524287) << 5)) | r)))
    else:
        raise RuntimeError(("AArch64 cbz/cbnz target out of ±1MiB range: " + str(lbl)))

# Encode a widened 8-byte `CB(N)Z Xt, +8; B label` branch for targets beyond ±1 MiB.
def xa_be_a64_cbz_far_words(is_nz, rt, lbl, pc_vaddr, lbls):
    inv_base = (3019898880 if al_truthy(is_nz) else 3036676096)
    r = xa_be_a64_chk_reg31(rt, "cbz rt")
    w0 = xa_be_a64_u32((inv_base | (al_wrap((2 << 5)) | r)))
    w1 = xa_be_a64_branch_word(335544320, lbl, (pc_vaddr + 4), lbls)
    return cons(w0, w1)

# Encode `TBZ`/`TBNZ Xt, #bit, label` within ARMv8's ±32 KiB signed imm14 range.
def xa_be_a64_tbz_word(is_nz, rt, bit, lbl, pc_vaddr, lbls):
    tgt = xa_be_a64_lookup_lbl(lbl, lbls, True)
    delta = (tgt - pc_vaddr)
    base = (922746880 if al_truthy(is_nz) else 905969664)
    b = xa_be_a64_chk_u(bit, 63, "tbz bit")
    b5 = (b >> 5)
    b40 = (b & 31)
    r = xa_be_a64_chk_reg31(rt, "tbz rt")
    if ((delta >= -32768) and (delta < 32768) and al_num_eq((delta & 3), 0)):
        return xa_be_a64_u32((base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((((delta >> 2) & 16383) << 5)) | r)))))
    else:
        raise RuntimeError(("AArch64 tbz/tbnz target out of ±32KiB range: " + str(lbl)))

# Encode a widened 8-byte `TB(N)Z Xt, #bit, +8; B label` branch for targets beyond ±32 KiB.
def xa_be_a64_tbz_far_words(is_nz, rt, bit, lbl, pc_vaddr, lbls):
    inv_base = (905969664 if al_truthy(is_nz) else 922746880)
    b = xa_be_a64_chk_u(bit, 63, "tbz bit")
    b5 = (b >> 5)
    b40 = (b & 31)
    r = xa_be_a64_chk_reg31(rt, "tbz rt")
    w0 = xa_be_a64_u32((inv_base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((2 << 5)) | r)))))
    w1 = xa_be_a64_branch_word(335544320, lbl, (pc_vaddr + 4), lbls)
    return cons(w0, w1)

# Assemble one symbolic AArch64 IR instruction into its 32-bit little-endian ARMv8-A machine word.
def xa_be_a64_inst_word(ins, pc_vaddr, lbls):
    op = head(ins)
    args = tail(ins)
    a1 = (head(args) if pairp(args) else None)
    r1 = (tail(args) if pairp(args) else None)
    a2 = (head(r1) if pairp(r1) else None)
    r2 = (tail(r1) if pairp(r1) else None)
    a3 = (head(r2) if pairp(r2) else None)
    r3 = (tail(r2) if pairp(r2) else None)
    a4 = (head(r3) if pairp(r3) else None)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("movz")):
        return xa_be_a64_movw_word(3531603968, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("movk")):
        return xa_be_a64_movw_word(4068474880, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("movn")):
        return xa_be_a64_movw_word(2457862144, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("mov-rr")):
        if (al_num_eq(a1, 31) or al_num_eq(a2, 31)):
            return xa_be_a64_imm12_word(2432696320, a1, a2, 0)
        else:
            return xa_be_a64_dproc2_word(2852126720, a1, 31, a2)
    elif al_equal(__xar_case_k, sym("add-r")):
        return xa_be_a64_dproc2_word(2332033024, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("adds-r")):
        return xa_be_a64_dproc2_word(2868903936, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("sub-r")):
        return xa_be_a64_dproc2_word(3405774848, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("subs-r")):
        return xa_be_a64_dproc2_word(3942645760, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("add-r-lsl")):
        return xa_be_a64_u32((xa_be_a64_dproc2_word(2332033024, a1, a2, a3) | al_wrap((xa_be_a64_chk_u(a4, 63, "lsl") << 10))))
    elif al_equal(__xar_case_k, sym("sub-r-lsl")):
        return xa_be_a64_u32((xa_be_a64_dproc2_word(3405774848, a1, a2, a3) | al_wrap((xa_be_a64_chk_u(a4, 63, "lsl") << 10))))
    elif al_equal(__xar_case_k, sym("add-ext")):
        return xa_be_a64_dproc2_word(2334154752, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("sub-ext")):
        return xa_be_a64_dproc2_word(3407896576, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("cmp-sp")):
        return xa_be_a64_dproc2_word(3944767488, 31, a1, a2)
    elif al_equal(__xar_case_k, sym("add-i")):
        return xa_be_a64_imm12_word(2432696320, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("add-i12")):
        return xa_be_a64_imm12_word(2436890624, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("sub-i")):
        return xa_be_a64_imm12_word(3506438144, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("sub-i12")):
        return xa_be_a64_imm12_word(3510632448, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("adds-i")):
        return xa_be_a64_imm12_word(2969567232, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("subs-i")):
        return xa_be_a64_imm12_word(4043309056, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("cmp-r")):
        return xa_be_a64_dproc2_word(3942645760, 31, a1, a2)
    elif al_equal(__xar_case_k, sym("cmp-i")):
        return xa_be_a64_imm12_word(4043309056, 31, a1, a2)
    elif al_equal(__xar_case_k, sym("cmn-i")):
        return xa_be_a64_imm12_word(2969567232, 31, a1, a2)
    elif al_equal(__xar_case_k, sym("cmp-r-asr63")):
        return xa_be_a64_dproc2_word(3951098880, 31, a1, a2)
    elif al_equal(__xar_case_k, sym("and-r")):
        return xa_be_a64_dproc2_word(2315255808, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("orr-r")):
        return xa_be_a64_dproc2_word(2852126720, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("eor-r")):
        return xa_be_a64_dproc2_word(3388997632, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("orn-r")):
        return xa_be_a64_dproc2_word(2854223872, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("mvn-r")):
        return xa_be_a64_dproc2_word(2854223872, a1, 31, a2)
    elif al_equal(__xar_case_k, sym("tst-r")):
        return xa_be_a64_dproc2_word(3925868544, 31, a1, a2)
    elif al_equal(__xar_case_k, sym("neg-r")):
        return xa_be_a64_dproc2_word(3405774848, a1, 31, a2)
    elif al_equal(__xar_case_k, sym("and-bm")):
        return xa_be_a64_bitm_word(2449473536, a1, a2, 1, a3, a4)
    elif al_equal(__xar_case_k, sym("orr-bm")):
        return xa_be_a64_bitm_word(2986344448, a1, a2, 1, a3, a4)
    elif al_equal(__xar_case_k, sym("eor-bm")):
        return xa_be_a64_bitm_word(3523215360, a1, a2, 1, a3, a4)
    elif al_equal(__xar_case_k, sym("tst-bm")):
        return xa_be_a64_bitm_word(4060086272, 31, a1, 1, a2, a3)
    elif al_equal(__xar_case_k, sym("and-bm0")):
        return xa_be_a64_bitm_word(2449473536, a1, a2, 0, a3, a4)
    elif al_equal(__xar_case_k, sym("orr-bm0")):
        return xa_be_a64_bitm_word(2986344448, a1, a2, 0, a3, a4)
    elif al_equal(__xar_case_k, sym("eor-bm0")):
        return xa_be_a64_bitm_word(3523215360, a1, a2, 0, a3, a4)
    elif al_equal(__xar_case_k, sym("tst-bm0")):
        return xa_be_a64_bitm_word(4060086272, 31, a1, 0, a2, a3)
    elif al_equal(__xar_case_k, sym("mul")):
        return xa_be_a64_dproc2_word(2600500224, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("madd")):
        return xa_be_a64_dproc3_word(2600468480, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("msub")):
        return xa_be_a64_dproc3_word(2600501248, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("smulh")):
        return xa_be_a64_dproc2_word(2604694528, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("umulh")):
        return xa_be_a64_dproc2_word(2613083136, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("sdiv")):
        return xa_be_a64_dproc2_word(2596277248, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("udiv")):
        return xa_be_a64_dproc2_word(2596276224, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("lslv")):
        return xa_be_a64_dproc2_word(2596282368, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("lsrv")):
        return xa_be_a64_dproc2_word(2596283392, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("asrv")):
        return xa_be_a64_dproc2_word(2596284416, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("rorv")):
        return xa_be_a64_dproc2_word(2596285440, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("rorv32")):
        return xa_be_a64_dproc2_word(448801792, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ror-i32")):
        sh = xa_be_a64_chk_u(a3, 31, "ror-i32")
        return xa_be_a64_u32((327155712 | (al_wrap((xa_be_a64_chk_reg31(a2, "rn") << 16)) | (al_wrap((sh << 10)) | (al_wrap((a2 << 5)) | xa_be_a64_chk_reg31(a1, "rd"))))))
    elif al_equal(__xar_case_k, sym("ubfm")):
        return xa_be_a64_bitm_word(3544186880, a1, a2, 1, a3, a4)
    elif al_equal(__xar_case_k, sym("sbfm")):
        return xa_be_a64_bitm_word(2470445056, a1, a2, 1, a3, a4)
    elif al_equal(__xar_case_k, sym("clz")):
        return xa_be_a64_dproc2_word(3670020096, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("rbit")):
        return xa_be_a64_dproc2_word(3670016000, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("rev")):
        return xa_be_a64_dproc2_word(3670019072, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("rev32")):
        return xa_be_a64_dproc2_word(1522534400, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("csel")):
        return xa_be_a64_u32((xa_be_a64_dproc2_word(2592079872, a1, a2, a3) | al_wrap((xa_be_a64_cc_code(a4) << 12))))
    elif al_equal(__xar_case_k, sym("cset")):
        inv = (xa_be_a64_cc_code(a2) ^ 1)
        return xa_be_a64_u32((xa_be_a64_dproc2_word(2592080896, a1, 31, 31) | al_wrap((inv << 12))))
    elif al_equal(__xar_case_k, sym("ldur-x")):
        return xa_be_a64_ldst_unscaled_word(4164943872, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("stur-x")):
        return xa_be_a64_ldst_unscaled_word(4160749568, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldur-w")):
        return xa_be_a64_ldst_unscaled_word(3091202048, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("stur-w")):
        return xa_be_a64_ldst_unscaled_word(3087007744, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldursw-x")):
        return xa_be_a64_ldst_unscaled_word(3095396352, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldur-h")):
        return xa_be_a64_ldst_unscaled_word(2017460224, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("stur-h")):
        return xa_be_a64_ldst_unscaled_word(2013265920, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldursh-x")):
        return xa_be_a64_ldst_unscaled_word(2021654528, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldur-b")):
        return xa_be_a64_ldst_unscaled_word(943718400, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("stur-b")):
        return xa_be_a64_ldst_unscaled_word(939524096, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldursb-x")):
        return xa_be_a64_ldst_unscaled_word(947912704, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldur-d")):
        return xa_be_a64_ldst_unscaled_word(4232052736, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("stur-d")):
        return xa_be_a64_ldst_unscaled_word(4227858432, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldur-s")):
        return xa_be_a64_ldst_unscaled_word(3158310912, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("stur-s")):
        return xa_be_a64_ldst_unscaled_word(3154116608, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldur-q")):
        return xa_be_a64_ldst_unscaled_word(1019215872, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("stur-q")):
        return xa_be_a64_ldst_unscaled_word(1015021568, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("ldr-x")):
        return xa_be_a64_ldst_scaled_word(4181721088, a1, a2, a3, 8)
    elif al_equal(__xar_case_k, sym("str-x")):
        return xa_be_a64_ldst_scaled_word(4177526784, a1, a2, a3, 8)
    elif al_equal(__xar_case_k, sym("ldr-w")):
        return xa_be_a64_ldst_scaled_word(3107979264, a1, a2, a3, 4)
    elif al_equal(__xar_case_k, sym("str-w")):
        return xa_be_a64_ldst_scaled_word(3103784960, a1, a2, a3, 4)
    elif al_equal(__xar_case_k, sym("ldrsw-x")):
        return xa_be_a64_ldst_scaled_word(3112173568, a1, a2, a3, 4)
    elif al_equal(__xar_case_k, sym("ldr-h")):
        return xa_be_a64_ldst_scaled_word(2034237440, a1, a2, a3, 2)
    elif al_equal(__xar_case_k, sym("str-h")):
        return xa_be_a64_ldst_scaled_word(2030043136, a1, a2, a3, 2)
    elif al_equal(__xar_case_k, sym("ldrsh-x")):
        return xa_be_a64_ldst_scaled_word(2038431744, a1, a2, a3, 2)
    elif al_equal(__xar_case_k, sym("ldr-b")):
        return xa_be_a64_ldst_scaled_word(960495616, a1, a2, a3, 1)
    elif al_equal(__xar_case_k, sym("str-b")):
        return xa_be_a64_ldst_scaled_word(956301312, a1, a2, a3, 1)
    elif al_equal(__xar_case_k, sym("ldrsb-x")):
        return xa_be_a64_ldst_scaled_word(964689920, a1, a2, a3, 1)
    elif al_equal(__xar_case_k, sym("ldr-d")):
        return xa_be_a64_ldst_scaled_word(4248829952, a1, a2, a3, 8)
    elif al_equal(__xar_case_k, sym("str-d")):
        return xa_be_a64_ldst_scaled_word(4244635648, a1, a2, a3, 8)
    elif al_equal(__xar_case_k, sym("ldr-s")):
        return xa_be_a64_ldst_scaled_word(3175088128, a1, a2, a3, 4)
    elif al_equal(__xar_case_k, sym("str-s")):
        return xa_be_a64_ldst_scaled_word(3170893824, a1, a2, a3, 4)
    elif al_equal(__xar_case_k, sym("ldr-q")):
        return xa_be_a64_ldst_scaled_word(1035993088, a1, a2, a3, 16)
    elif al_equal(__xar_case_k, sym("str-q")):
        return xa_be_a64_ldst_scaled_word(1031798784, a1, a2, a3, 16)
    elif al_equal(__xar_case_k, sym("ldr-rx")):
        return xa_be_a64_ldst_reg_word(4167067648, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("str-rx")):
        return xa_be_a64_ldst_reg_word(4162873344, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldr-rw")):
        return xa_be_a64_ldst_reg_word(3093325824, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("str-rw")):
        return xa_be_a64_ldst_reg_word(3089131520, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldrsw-rx")):
        return xa_be_a64_ldst_reg_word(3097520128, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldr-rh")):
        return xa_be_a64_ldst_reg_word(2019584000, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("str-rh")):
        return xa_be_a64_ldst_reg_word(2015389696, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldrsh-rx")):
        return xa_be_a64_ldst_reg_word(2023778304, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldr-rb")):
        return xa_be_a64_ldst_reg_word(945842176, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("str-rb")):
        return xa_be_a64_ldst_reg_word(941647872, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldrsb-rx")):
        return xa_be_a64_ldst_reg_word(950036480, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldr-rd")):
        return xa_be_a64_ldst_reg_word(4234176512, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("str-rd")):
        return xa_be_a64_ldst_reg_word(4229982208, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldr-rs")):
        return xa_be_a64_ldst_reg_word(3160434688, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("str-rs")):
        return xa_be_a64_ldst_reg_word(3156240384, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("stp-pre")):
        return xa_be_a64_pair_word(2843738112, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldp-post")):
        return xa_be_a64_pair_word(2831155200, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("stp-off")):
        return xa_be_a64_pair_word(2835349504, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldp-off")):
        return xa_be_a64_pair_word(2839543808, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("ldar-x")):
        return xa_be_a64_dproc2_word(3370122240, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlr-x")):
        return xa_be_a64_dproc2_word(3365927936, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("ldaxr-x")):
        return xa_be_a64_dproc2_word(3361733632, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlxr-x")):
        return xa_be_a64_dproc2_word(3355507712, a2, a3, a1)
    elif al_equal(__xar_case_k, sym("ldar-w")):
        return xa_be_a64_dproc2_word(2296380416, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlr-w")):
        return xa_be_a64_dproc2_word(2292186112, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("ldaxr-w")):
        return xa_be_a64_dproc2_word(2287991808, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlxr-w")):
        return xa_be_a64_dproc2_word(2281765888, a2, a3, a1)
    elif al_equal(__xar_case_k, sym("ldar-h")):
        return xa_be_a64_dproc2_word(1222638592, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlr-h")):
        return xa_be_a64_dproc2_word(1218444288, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("ldaxr-h")):
        return xa_be_a64_dproc2_word(1214249984, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlxr-h")):
        return xa_be_a64_dproc2_word(1208024064, a2, a3, a1)
    elif al_equal(__xar_case_k, sym("ldar-b")):
        return xa_be_a64_dproc2_word(148896768, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlr-b")):
        return xa_be_a64_dproc2_word(144702464, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("ldaxr-b")):
        return xa_be_a64_dproc2_word(140508160, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("stlxr-b")):
        return xa_be_a64_dproc2_word(134282240, a2, a3, a1)
    elif al_equal(__xar_case_k, sym("dmb-ish")):
        return 3573758911
    elif al_equal(__xar_case_k, sym("dsb-ish")):
        return 3573758879
    elif al_equal(__xar_case_k, sym("isb")):
        return 3573759967
    elif al_equal(__xar_case_k, sym("yield")):
        return 3573751871
    elif al_equal(__xar_case_k, sym("clrex")):
        return 3573759839
    elif al_equal(__xar_case_k, sym("b")):
        return xa_be_a64_branch_word(335544320, a1, pc_vaddr, lbls)
    elif al_equal(__xar_case_k, sym("bl")):
        return xa_be_a64_branch_word(2483027968, a1, pc_vaddr, lbls)
    elif al_equal(__xar_case_k, sym("bcond")):
        return xa_be_a64_bcond_word(a1, a2, pc_vaddr, lbls)
    elif al_equal(__xar_case_k, sym("cbz")):
        return xa_be_a64_cbz_word(None, a1, a2, pc_vaddr, lbls)
    elif al_equal(__xar_case_k, sym("cbnz")):
        return xa_be_a64_cbz_word(True, a1, a2, pc_vaddr, lbls)
    elif al_equal(__xar_case_k, sym("tbz")):
        return xa_be_a64_tbz_word(None, a1, a2, a3, pc_vaddr, lbls)
    elif al_equal(__xar_case_k, sym("tbnz")):
        return xa_be_a64_tbz_word(True, a1, a2, a3, pc_vaddr, lbls)
    elif al_equal(__xar_case_k, sym("br")):
        return xa_be_a64_dproc2_word(3592355840, 0, a1, 0)
    elif al_equal(__xar_case_k, sym("blr")):
        return xa_be_a64_dproc2_word(3594452992, 0, a1, 0)
    elif al_equal(__xar_case_k, sym("ret")):
        return 3596551104
    elif al_equal(__xar_case_k, sym("svc")):
        return xa_be_a64_u32((3556769793 | al_wrap((xa_be_a64_chk_u(a1, 65535, "svc") << 5))))
    elif al_equal(__xar_case_k, sym("brk")):
        return xa_be_a64_u32((3558866944 | al_wrap((xa_be_a64_chk_u(a1, 65535, "brk") << 5))))
    elif al_equal(__xar_case_k, sym("nop")):
        return 3573751839
    elif al_equal(__xar_case_k, sym("dc-cvau")):
        return xa_be_a64_u32((3574299424 | xa_be_a64_chk_reg31(a1, "dc-cvau")))
    elif al_equal(__xar_case_k, sym("ic-ivau")):
        return xa_be_a64_u32((3574297888 | xa_be_a64_chk_reg31(a1, "ic-ivau")))
    elif al_equal(__xar_case_k, sym("mrs-ctr-el0")):
        return xa_be_a64_u32((3577413664 | xa_be_a64_chk_reg31(a1, "mrs-ctr-el0")))
    elif al_equal(__xar_case_k, sym("msr-tpidr")):
        return xa_be_a64_u32((3575369792 | xa_be_a64_chk_reg31(a1, "msr")))
    elif al_equal(__xar_case_k, sym("mrs-tpidr")):
        return xa_be_a64_u32((3577466944 | xa_be_a64_chk_reg31(a1, "mrs")))
    elif al_equal(__xar_case_k, sym("mrs-cntvct")):
        return xa_be_a64_u32((3577471040 | xa_be_a64_chk_reg31(a1, "cntvct")))
    elif al_equal(__xar_case_k, sym("fadd-d")):
        return xa_be_a64_dproc2_word(509618176, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fsub-d")):
        return xa_be_a64_dproc2_word(509622272, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fmul-d")):
        return xa_be_a64_dproc2_word(509609984, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fdiv-d")):
        return xa_be_a64_dproc2_word(509614080, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fsqrt-d")):
        return xa_be_a64_dproc2_word(509722624, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fmadd-d")):
        return xa_be_a64_dproc3_word(524288000, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("fcmp-d")):
        return xa_be_a64_dproc2_word(509616128, 0, a1, a2)
    elif al_equal(__xar_case_k, sym("fmov-dd")):
        return xa_be_a64_dproc2_word(509624320, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fmov-dx")):
        return xa_be_a64_dproc2_word(2657550336, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fmov-xd")):
        return xa_be_a64_dproc2_word(2657484800, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("scvtf-dx")):
        return xa_be_a64_dproc2_word(2657222656, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fcvtzs-xd")):
        return xa_be_a64_dproc2_word(2658664448, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fadd-s")):
        return xa_be_a64_dproc2_word(505423872, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fsub-s")):
        return xa_be_a64_dproc2_word(505427968, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fmul-s")):
        return xa_be_a64_dproc2_word(505415680, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fdiv-s")):
        return xa_be_a64_dproc2_word(505419776, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("fsqrt-s")):
        return xa_be_a64_dproc2_word(505528320, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fmadd-s")):
        return xa_be_a64_dproc3_word(520093696, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("fcmp-s")):
        return xa_be_a64_dproc2_word(505421824, 0, a1, a2)
    elif al_equal(__xar_case_k, sym("fmov-ss")):
        return xa_be_a64_dproc2_word(505430016, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fmov-sx")):
        return xa_be_a64_dproc2_word(505872384, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fmov-xs")):
        return xa_be_a64_dproc2_word(505806848, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fcvt-ds")):
        return xa_be_a64_dproc2_word(505593856, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("fcvt-sd")):
        return xa_be_a64_dproc2_word(509755392, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("cnt-8b")):
        return xa_be_a64_dproc2_word(237000704, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("addv-8b")):
        return xa_be_a64_dproc2_word(238139392, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("v-add")):
        return xa_be_a64_dproc2_word((237011968 | xa_be_a64_v_arr_bits(a1, True)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-mul")):
        return xa_be_a64_dproc2_word((237018112 | xa_be_a64_v_arr_bits(a1, None)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-mla")):
        return xa_be_a64_dproc2_word((237016064 | xa_be_a64_v_arr_bits(a1, None)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-cmeq")):
        return xa_be_a64_dproc2_word((773884928 | xa_be_a64_v_arr_bits(a1, True)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-fadd")):
        return xa_be_a64_dproc2_word((237032448 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-fmul")):
        return xa_be_a64_dproc2_word((773905408 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-fmla")):
        return xa_be_a64_dproc2_word((237030400 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-fcmeq")):
        return xa_be_a64_dproc2_word((237036544 | xa_be_a64_v_fp_arr_bits(a1)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-orr")):
        return xa_be_a64_dproc2_word((245373952 | (lambda __xar_k: (0 if al_equal(__xar_k, sym("b8")) else (1073741824 if al_equal(__xar_k, sym("b16")) else raise_err("Invalid AArch64 NEON orr arrangement"))))(a1)), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-mov")):
        return xa_be_a64_dproc2_word(1319115776, a1, a2, a2)
    elif al_equal(__xar_case_k, sym("v-fcvtl")):
        return xa_be_a64_dproc2_word(241268736, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("v-fcvtl2")):
        return xa_be_a64_dproc2_word(1315010560, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("v-sxtl")):
        return xa_be_a64_dproc2_word(253797376, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("v-ushr")):
        return xa_be_a64_v_shr_word(788530176, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-usra")):
        return xa_be_a64_v_shr_word(788534272, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-addv")):
        return xa_be_a64_dproc2_word((238139392 | xa_be_a64_v_across_bits(a1)), a2, a3, 0)
    elif al_equal(__xar_case_k, sym("v-sminv")):
        return xa_be_a64_dproc2_word((238135296 | xa_be_a64_v_across_bits(a1)), a2, a3, 0)
    elif al_equal(__xar_case_k, sym("v-smaxv")):
        return xa_be_a64_dproc2_word((238069760 | xa_be_a64_v_across_bits(a1)), a2, a3, 0)
    elif al_equal(__xar_case_k, sym("v-addp-d")):
        return xa_be_a64_dproc2_word(1592899584, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("v-faddp-d")):
        return xa_be_a64_dproc2_word(2121324544, a1, a2, 0)
    elif al_equal(__xar_case_k, sym("v-dup-gpr")):
        ab = xa_be_a64_v_arr_bits(a1, True)
        return xa_be_a64_v_copy_word((234884096 | (ab & 1073741824)), xa_be_a64_v_arr_ebits(a1), a2, a3, 0)
    elif al_equal(__xar_case_k, sym("v-dup-elt")):
        ab = xa_be_a64_v_arr_bits(a1, True)
        return xa_be_a64_v_copy_word((234882048 | (ab & 1073741824)), xa_be_a64_v_arr_ebits(a1), a2, a3, a4)
    elif al_equal(__xar_case_k, sym("v-dup-s")):
        return xa_be_a64_v_copy_word(1577059328, 32, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-dup-d")):
        return xa_be_a64_v_copy_word(1577059328, 64, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-umov-b")):
        return xa_be_a64_v_copy_word(234896384, 8, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-umov-h")):
        return xa_be_a64_v_copy_word(234896384, 16, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-umov-s")):
        return xa_be_a64_v_copy_word(234896384, 32, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-umov-d")):
        return xa_be_a64_v_copy_word(1308638208, 64, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-smov-b")):
        return xa_be_a64_v_copy_word(1308634112, 8, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-smov-h")):
        return xa_be_a64_v_copy_word(1308634112, 16, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-smov-s")):
        return xa_be_a64_v_copy_word(1308634112, 32, a1, a2, a3)
    elif al_equal(__xar_case_k, sym("v-movi0")):
        return xa_be_a64_u32((1862329344 | xa_be_a64_chk_reg31(a1, "rd")))
    elif al_equal(__xar_case_k, sym("ldr-rq")):
        return xa_be_a64_ldst_reg_word(1021339648, a1, a2, a3, a4)
    elif al_equal(__xar_case_k, sym("str-rq")):
        return xa_be_a64_ldst_reg_word(1017145344, a1, a2, a3, a4)
    else:
        raise RuntimeError(("Unknown AArch64 opcode: " + str(op)))

# Split a 64-bit integer into its four 16-bit unsigned halfwords (hw0..hw3) for MOVZ/MOVN/MOVK synthesis.
def xa_be_a64_u64_chunks(n):
    w0 = (n % 65536)
    q0 = al_div((n - w0), 65536)
    w1 = (q0 % 65536)
    q1 = al_div((q0 - w1), 65536)
    w2 = (q1 % 65536)
    q2 = al_div((q1 - w2), 65536)
    w3 = (q2 % 65536)
    return [w0, w1, w2, w3]

# Count how many 16-bit chunks equal 0 or 0xffff to choose the shorter MOVZ vs MOVN immediate sequence.
def xa_be_a64_count_eq(xs: XaBeA64I64List, v: int, acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return xa_be_a64_count_eq(tail(xs), v, (al_wrap((acc + 1)) if al_num_eq(head(xs), v) else acc))

# Emit minimal MOVZ/MOVN + MOVK instructions skipping all-zero (or all-one) 16-bit halfwords.
def xa_be_a64_emit_imm64_movk_loop(rd, chunks, hw, started, inv_p, acc):
    if (chunks is None):
        return acc
    else:
        w = head(chunks)
        skip = (al_bool(al_num_eq(w, 65535)) if al_truthy(inv_p) else al_bool(al_num_eq(w, 0)))
        if al_truthy(skip):
            return xa_be_a64_emit_imm64_movk_loop(rd, tail(chunks), al_wrap((hw + 1)), started, inv_p, acc)
        else:
            ins = ([sym("movk"), rd, w, hw] if al_truthy(started) else ([sym("movn"), rd, (w ^ 65535), hw] if al_truthy(inv_p) else [sym("movz"), rd, w, hw]))
            return xa_be_a64_emit_imm64_movk_loop(rd, tail(chunks), al_wrap((hw + 1)), True, inv_p, cons(ins, acc))

# Materialize any 64-bit constant into `rd` using 1-word logical-immediate ORR when encodable,
# else the shortest MOVZ/MOVN + MOVK sequence.
def xa_be_a64_emit_imm64_onto(rd, val, acc):
    cs = xa_be_a64_u64_chunks(val)
    n0 = xa_be_a64_count_eq(cs, 0, 0)
    nf = xa_be_a64_count_eq(cs, 65535, 0)
    if al_num_eq(n0, 4):
        return cons([sym("movz"), rd, 0, 0], acc)
    elif al_num_eq(nf, 4):
        return cons([sym("movn"), rd, 0, 0], acc)
    elif ((rd < 31) and (n0 < 3) and (nf < 3)):
        bm = xa_be_a64_encode_bitmask(val)
        if (not (bm is None)):
            return cons([(sym("orr-bm") if al_num_eq(nth(0, bm), 1) else sym("orr-bm0")), rd, 31, nth(1, bm), nth(2, bm)], acc)
        elif (nf > n0):
            return xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, True, acc)
        else:
            return xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, None, acc)
    elif (nf > n0):
        return xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, True, acc)
    else:
        return xa_be_a64_emit_imm64_movk_loop(rd, cs, 0, None, None, acc)

# Bitmask encoder: returns (list n immr imms) for N=1 (64b) and N=0 (32/16/8/4/2b) or nil
# Find the lowest set bit position `r` and shifted remainder of a candidate bitmask pattern.
def xa_be_a64_bitmask_match_loop(w, r):
    if (r >= 64):
        return None
    else:
        lsb = (w % 2)
        next = al_div((w - lsb), 2)
        if al_num_eq(lsb, 1):
            return cons(r, w)
        else:
            return xa_be_a64_bitmask_match_loop(next, al_wrap((r + 1)))

# Verify that a shifted value consists solely of a contiguous run of 1-bits and return its length, or nil.
def xa_be_a64_count_ones_u64(w, acc):
    if al_equal(w, 0):
        return acc
    else:
        b = (w % 2)
        if al_num_eq(b, 0):
            return None
        else:
            return xa_be_a64_count_ones_u64(al_div((w - 1), 2), al_wrap((acc + 1)))

# Attempt ARMv8 N=0 repeating sub-element bitmask encoding (element width 2/4/8/16/32 bits).
def xa_be_a64_encode_bitmask_sub_one(u, esize, mode, mult):
    pat = (u % mode)
    if (al_num_eq(pat, 0) or al_num_eq(pat, al_wrap((mode - 1))) or (not al_equal(u, (pat * mult)))):
        return None
    else:
        emask = al_wrap((mode - 1))
        if al_num_eq((pat & 1), 0):
            m = xa_be_a64_bitmask_match_loop(pat, 0)
            r = head(m)
            k = xa_be_a64_count_ones_u64(tail(m), 0)
            if ((not (k is None)) and (k >= 1) and (k < esize)):
                return [0, (al_wrap((esize - r)) & al_wrap((esize - 1))), al_wrap((al_wrap((64 - al_wrap((2 * esize)))) + al_wrap((k - 1))))]
            else:
                return None
        else:
            inv_p = al_wrap((emask - pat))
            m = xa_be_a64_bitmask_match_loop(inv_p, 0)
            r0 = head(m)
            k0 = xa_be_a64_count_ones_u64(tail(m), 0)
            if ((not (k0 is None)) and (k0 >= 1) and (k0 < esize)):
                k = al_wrap((esize - k0))
                r = (al_wrap((r0 + k0)) & al_wrap((esize - 1)))
                return [0, (al_wrap((esize - r)) & al_wrap((esize - 1))), al_wrap((al_wrap((64 - al_wrap((2 * esize)))) + al_wrap((k - 1))))]
            else:
                return None

# Search ARMv8 sub-64-bit repeating element widths (32..2) for a valid N=0 logical immediate encoding.
def xa_be_a64_encode_bitmask_sub(u, esizes):
    if (esizes is None):
        return None
    else:
        e = head(esizes)
        mode = (lambda __xar_k: (4294967296 if al_equal(__xar_k, 32) else (65536 if al_equal(__xar_k, 16) else (256 if al_equal(__xar_k, 8) else (16 if al_equal(__xar_k, 4) else 4)))))(e)
        mult = (lambda __xar_k: (4294967297 if al_equal(__xar_k, 32) else (281479271743489 if al_equal(__xar_k, 16) else (72340172838076673 if al_equal(__xar_k, 8) else (1229782938247303441 if al_equal(__xar_k, 4) else 6148914691236517205)))))(e)
        hit = xa_be_a64_encode_bitmask_sub_one(u, e, mode, mult)
        if (not (hit is None)):
            return hit
        else:
            return xa_be_a64_encode_bitmask_sub(u, tail(esizes))

# Encode a 64-bit integer as an ARMv8 logical bitmask immediate `(N immr imms)` for AND/ORR/EOR/TST, or nil.
def xa_be_a64_encode_bitmask(val):
    u = (val % 18446744073709551616)
    if (al_equal(u, 0) or al_equal(u, 18446744073709551615)):
        return None
    else:
        inv_u = (18446744073709551615 - u)
        lo1 = (u % 2)
        n1 = ((lambda m: (lambda r: (lambda k: ([1, (al_wrap((64 - r)) & 63), al_wrap((k - 1))] if ((not (k is None)) and (k >= 1) and (k <= 63)) else None))(xa_be_a64_count_ones_u64(tail(m), 0)))(head(m)))(xa_be_a64_bitmask_match_loop(u, 0)) if al_num_eq(lo1, 0) else (lambda m: (lambda r0: (lambda k0: ((lambda k: (lambda r: [1, (al_wrap((64 - r)) & 63), al_wrap((k - 1))])((al_wrap((r0 + k0)) % 64)))(al_wrap((64 - k0))) if ((not (k0 is None)) and (k0 >= 1) and (k0 <= 63)) else None))(xa_be_a64_count_ones_u64(tail(m), 0)))(head(m)))(xa_be_a64_bitmask_match_loop(inv_u, 0)))
        if (not (n1 is None)):
            return n1
        else:
            return xa_be_a64_encode_bitmask_sub(u, [32, 16, 8, 4, 2])

# Convert an N=1 bitmask opcode (`and-bm`/`orr-bm`/`eor-bm`/`tst-bm`) to its N=0 (`*-bm0`) variant.
def xa_be_a64_bm0_op(bm_op):
    __xar_case_k = bm_op
    if al_equal(__xar_case_k, sym("and-bm")):
        return sym("and-bm0")
    elif al_equal(__xar_case_k, sym("orr-bm")):
        return sym("orr-bm0")
    elif al_equal(__xar_case_k, sym("eor-bm")):
        return sym("eor-bm0")
    elif al_equal(__xar_case_k, sym("tst-bm")):
        return sym("tst-bm0")
    else:
        return bm_op

# Emit a single-instruction logical immediate when the mask encodes cleanly, else materialize via `tmp`.
def xa_be_a64_emit_bitm_op_onto(bm_op, rr_op, rd, rn, val, tmp, acc):
    bm = xa_be_a64_encode_bitmask(val)
    if (not (bm is None)):
        op = (bm_op if al_num_eq(nth(0, bm), 1) else xa_be_a64_bm0_op(bm_op))
        return cons([op, rd, rn, nth(1, bm), nth(2, bm)], acc)
    else:
        __th_1 = acc
        __th_2 = xa_be_a64_emit_imm64_onto(tmp, val, __th_1)
        return cons([rr_op, rd, rn, tmp], __th_2)

# Emit `rd = rn + off` using ADD/SUB imm12, shifted imm12 (<<12), 2-step 24-bit imm, or imm64 + ADD/ADD-EXT.
def xa_be_a64_emit_add_off_onto(rd, rn, off, tmp, acc):
    if al_equal(off, 0):
        if al_num_eq(rd, rn):
            return acc
        else:
            return cons([sym("mov-rr"), rd, rn], acc)
    elif ((off > 0) and (off <= 4095)):
        return cons([sym("add-i"), rd, rn, off], acc)
    elif ((off < 0) and (off >= -4095)):
        return cons([sym("sub-i"), rd, rn, (0 - off)], acc)
    elif ((off > 0) and (off <= 16773120) and al_num_eq((off % 4096), 0)):
        return cons([sym("add-i12"), rd, rn, al_div(off, 4096)], acc)
    elif ((off < 0) and (off >= -16773120) and al_num_eq(((0 - off) % 4096), 0)):
        return cons([sym("sub-i12"), rd, rn, al_div((0 - off), 4096)], acc)
    elif ((off > 0) and (off <= 16777215)):
        hi = al_div(off, 4096)
        lo = (off & 4095)
        __th_1 = acc
        __th_2 = cons([sym("add-i12"), rd, rn, hi], __th_1)
        return cons([sym("add-i"), rd, rd, lo], __th_2)
    elif ((off < 0) and (off >= -16777215)):
        a = (0 - off)
        hi = al_div(a, 4096)
        lo = (a & 4095)
        __th_1 = acc
        __th_2 = cons([sym("sub-i12"), rd, rn, hi], __th_1)
        return cons([sym("sub-i"), rd, rd, lo], __th_2)
    else:
        treg = (tmp if (al_num_eq(rd, rn) or al_num_eq(rd, 31)) else rd)
        __th_1 = acc
        __th_2 = xa_be_a64_emit_imm64_onto(treg, off, __th_1)
        return cons([(sym("add-ext") if (al_num_eq(rd, 31) or al_num_eq(rn, 31)) else sym("add-r")), rd, rn, treg], __th_2)

# Smart load/store with arbitrary offset:
# `width-kind`: 'x 'w 'sw 'h 'sh 'b 'sb 'd 's 'q
# Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its unscaled LDUR* mnemonic.
def xa_be_a64_ld_unscaled_op(wk):
    __xar_case_k = wk
    if al_equal(__xar_case_k, sym("x")):
        return sym("ldur-x")
    elif al_equal(__xar_case_k, sym("w")):
        return sym("ldur-w")
    elif al_equal(__xar_case_k, sym("sw")):
        return sym("ldursw-x")
    elif al_equal(__xar_case_k, sym("h")):
        return sym("ldur-h")
    elif al_equal(__xar_case_k, sym("sh")):
        return sym("ldursh-x")
    elif al_equal(__xar_case_k, sym("b")):
        return sym("ldur-b")
    elif al_equal(__xar_case_k, sym("sb")):
        return sym("ldursb-x")
    elif al_equal(__xar_case_k, sym("d")):
        return sym("ldur-d")
    elif al_equal(__xar_case_k, sym("s")):
        return sym("ldur-s")
    elif al_equal(__xar_case_k, sym("q")):
        return sym("ldur-q")
    else:
        return sym("ldur-x")

# Map a width-kind symbol (`x/w/h/b/d/s/q`) to its unscaled STUR* mnemonic.
def xa_be_a64_st_unscaled_op(wk):
    __xar_case_k = wk
    if al_equal(__xar_case_k, sym("x")):
        return sym("stur-x")
    elif al_equal(__xar_case_k, sym("w")):
        return sym("stur-w")
    elif al_equal(__xar_case_k, sym("h")):
        return sym("stur-h")
    elif al_equal(__xar_case_k, sym("b")):
        return sym("stur-b")
    elif al_equal(__xar_case_k, sym("d")):
        return sym("stur-d")
    elif al_equal(__xar_case_k, sym("s")):
        return sym("stur-s")
    elif al_equal(__xar_case_k, sym("q")):
        return sym("stur-q")
    else:
        return sym("stur-x")

# Map a width-kind symbol (`x/w/sw/h/sh/b/sb/d/s/q`) to its scaled unsigned-offset LDR* mnemonic.
def xa_be_a64_ld_scaled_op(wk):
    __xar_case_k = wk
    if al_equal(__xar_case_k, sym("x")):
        return sym("ldr-x")
    elif al_equal(__xar_case_k, sym("w")):
        return sym("ldr-w")
    elif al_equal(__xar_case_k, sym("sw")):
        return sym("ldrsw-x")
    elif al_equal(__xar_case_k, sym("h")):
        return sym("ldr-h")
    elif al_equal(__xar_case_k, sym("sh")):
        return sym("ldrsh-x")
    elif al_equal(__xar_case_k, sym("b")):
        return sym("ldr-b")
    elif al_equal(__xar_case_k, sym("sb")):
        return sym("ldrsb-x")
    elif al_equal(__xar_case_k, sym("d")):
        return sym("ldr-d")
    elif al_equal(__xar_case_k, sym("s")):
        return sym("ldr-s")
    elif al_equal(__xar_case_k, sym("q")):
        return sym("ldr-q")
    else:
        return sym("ldr-x")

# Map a width-kind symbol (`x/w/h/b/d/s/q`) to its scaled unsigned-offset STR* mnemonic.
def xa_be_a64_st_scaled_op(wk):
    __xar_case_k = wk
    if al_equal(__xar_case_k, sym("x")):
        return sym("str-x")
    elif al_equal(__xar_case_k, sym("w")):
        return sym("str-w")
    elif al_equal(__xar_case_k, sym("h")):
        return sym("str-h")
    elif al_equal(__xar_case_k, sym("b")):
        return sym("str-b")
    elif al_equal(__xar_case_k, sym("d")):
        return sym("str-d")
    elif al_equal(__xar_case_k, sym("s")):
        return sym("str-s")
    elif al_equal(__xar_case_k, sym("q")):
        return sym("str-q")
    else:
        return sym("str-x")

# Return the natural byte alignment/scale (1, 2, 4, 8, or 16) for a load/store width-kind.
def xa_be_a64_wk_scale(wk):
    __xar_case_k = wk
    if al_equal(__xar_case_k, sym("x")) or al_equal(__xar_case_k, sym("d")):
        return 8
    elif al_equal(__xar_case_k, sym("w")) or al_equal(__xar_case_k, sym("sw")) or al_equal(__xar_case_k, sym("s")):
        return 4
    elif al_equal(__xar_case_k, sym("h")) or al_equal(__xar_case_k, sym("sh")):
        return 2
    elif al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("sb")):
        return 1
    elif al_equal(__xar_case_k, sym("q")):
        return 16
    else:
        return 8

# Test whether an offset fits directly in either LDUR/STUR simm9 [-256, 255] or scaled imm12.
def xa_be_a64_off_direct_p(off, scale):
    return ((al_bool((off >= -256)) and al_bool((off <= 255))) or (al_bool((off >= 0)) and (al_bool((off <= (4095 * scale))) and al_equal((off % scale), 0))))

# Emit a load from `[rn + off]` using LDUR/LDR when in range, else materialize the effective address first.
def xa_be_a64_emit_load_off_onto(wk, rt, rn, off, tmp_hint, acc):
    scale = xa_be_a64_wk_scale(wk)
    if ((off >= -256) and (off <= 255)):
        return cons([xa_be_a64_ld_unscaled_op(wk), rt, rn, off], acc)
    elif ((off >= 0) and (off <= (4095 * scale)) and al_equal((off % scale), 0)):
        return cons([xa_be_a64_ld_scaled_op(wk), rt, rn, off], acc)
    else:
        is_fp = (al_eq(wk, sym("d")) or (al_eq(wk, sym("s")) or al_eq(wk, sym("q"))))
        areg = ((rt if ((rt >= 0) and (rt <= 30) and (not al_num_eq(rt, rn))) else tmp_hint) if (not al_truthy(is_fp)) else tmp_hint)
        acc1 = xa_be_a64_emit_add_off_onto(areg, rn, off, (16 if al_num_eq(areg, 17) else 17), acc)
        return cons([xa_be_a64_ld_scaled_op(wk), rt, areg, 0], acc1)

# Emit a store to `[rn + off]` using STUR/STR when in range, else compute the address cleanly
# (preserving live `rt`/`rn` and adjusting `off` by +16 if an emergency stack push is needed when `rn == sp`).
def xa_be_a64_emit_store_off_onto(wk, rt, rn, off, tmp_hint, acc):
    scale = xa_be_a64_wk_scale(wk)
    if ((off >= -256) and (off <= 255)):
        return cons([xa_be_a64_st_unscaled_op(wk), rt, rn, off], acc)
    elif ((off >= 0) and (off <= (4095 * scale)) and al_equal((off % scale), 0)):
        return cons([xa_be_a64_st_scaled_op(wk), rt, rn, off], acc)
    else:
        is_fp = (al_eq(wk, sym("d")) or (al_eq(wk, sym("s")) or al_eq(wk, sym("q"))))
        cand = ((16 if al_num_eq(tmp_hint, 17) else 17) if ((not al_truthy(is_fp)) and al_num_eq(tmp_hint, rt)) else tmp_hint)
        areg = ((16 if al_num_eq(cand, 17) else 17) if al_num_eq(cand, rn) else cand)
        if (((not al_truthy(is_fp)) and al_num_eq(areg, rt)) or al_num_eq(areg, rn)):
            sreg = (15 if ((not al_num_eq(rt, 15)) and (not al_num_eq(rn, 15))) else (14 if ((not al_num_eq(rt, 14)) and (not al_num_eq(rn, 14))) else 13))
            __th_1 = acc
            __th_2 = cons([sym("sub-i"), 31, 31, 16], __th_1)
            __th_3 = cons([sym("str-x"), sreg, 31, 0], __th_2)
            __th_4 = xa_be_a64_emit_add_off_onto(sreg, rn, (al_wrap((off + 16)) if al_num_eq(rn, 31) else off), sreg, __th_3)
            __th_5 = cons([xa_be_a64_st_scaled_op(wk), rt, sreg, 0], __th_4)
            __th_6 = cons([sym("ldr-x"), sreg, 31, 0], __th_5)
            return cons([sym("add-i"), 31, 31, 16], __th_6)
        else:
            acc1 = xa_be_a64_emit_add_off_onto(areg, rn, off, (16 if al_num_eq(areg, 17) else 17), acc)
            return cons([xa_be_a64_st_scaled_op(wk), rt, areg, 0], acc1)

# Compute the byte padding needed to advance `pos` to the next multiple of `align`.
def xa_be_a64_align_pad(pos, align):
    rem = (pos % align)
    if al_equal(rem, 0):
        return 0
    else:
        return (align - rem)

# Test whether an assembler form is a data/directive item rather than an executable instruction.
def xa_be_a64_data_form_p(op):
    return (al_eq(op, sym("lbl")) or (al_eq(op, sym("align8")) or (al_eq(op, sym("align16")) or (al_eq(op, sym("u64")) or (al_eq(op, sym("u64-lbl")) or (al_eq(op, sym("addr")) or (al_eq(op, sym("bytes")) or al_eq(op, sym("zeros")))))))))

# Bind queued label names to a virtual address and code/data flag, rejecting duplicate definitions.
def xa_be_a64_bind_pending(pending, vaddr, code_p, lbls):
    if (pending is None):
        return lbls
    else:
        nm = head(pending)
        if (nm in lbls):
            raise RuntimeError(("Duplicate AArch64 label: " + str(nm)))
        else:
            return xa_be_a64_bind_pending(tail(pending), vaddr, code_p, map_put(lbls, nm, cons(vaddr, code_p)))

# Return the encoded byte length of one AArch64 instruction, far-branch pair (8B), or data directive.
def xa_be_a64_form_size(form, pos):
    op = head(form)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("lbl")):
        return 0
    elif al_equal(__xar_case_k, sym("align8")):
        return xa_be_a64_align_pad(pos, 8)
    elif al_equal(__xar_case_k, sym("align16")):
        return xa_be_a64_align_pad(pos, 16)
    elif al_equal(__xar_case_k, sym("u64")) or al_equal(__xar_case_k, sym("u64-lbl")) or al_equal(__xar_case_k, sym("addr")):
        return 8
    elif al_equal(__xar_case_k, sym("bytes")):
        return al_len(nth(1, form))
    elif al_equal(__xar_case_k, sym("zeros")):
        cnt = nth(1, form)
        if (cnt > 0):
            return cnt
        else:
            return 0
    elif al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz-far")):
        return 8
    else:
        return 4

# Pass-1 layout walk assigning virtual addresses to all labels and checking 4-byte instruction alignment.
def xa_be_a64_layout_loop(forms, pos, vbase, pending, lbls):
    if (forms is None):
        return cons(pos, xa_be_a64_bind_pending(pending, (vbase + pos), None, lbls))
    else:
        form = head(forms)
        op = head(form)
        if al_eq(op, sym("lbl")):
            return xa_be_a64_layout_loop(tail(forms), pos, vbase, cons(nth(1, form), pending), lbls)
        elif (al_eq(op, sym("align8")) or al_eq(op, sym("align16"))):
            pad = xa_be_a64_align_pad(pos, (16 if al_eq(op, sym("align16")) else 8))
            return xa_be_a64_layout_loop(tail(forms), (pos + pad), vbase, pending, lbls)
        elif (al_eq(op, sym("u64")) or al_eq(op, sym("u64-lbl")) or al_eq(op, sym("addr")) or al_eq(op, sym("bytes")) or al_eq(op, sym("zeros"))):
            sz = xa_be_a64_form_size(form, pos)
            return xa_be_a64_layout_loop(tail(forms), (pos + sz), vbase, None, xa_be_a64_bind_pending(pending, (vbase + pos), None, lbls))
        else:
            if (not al_num_eq((pos & 3), 0)):
                raise RuntimeError(("Unaligned AArch64 instruction at " + str(pos)))
            else:
                sz = (8 if (al_eq(op, sym("adr-lbl")) or al_eq(op, sym("bcond-far")) or al_eq(op, sym("cbz-far")) or al_eq(op, sym("cbnz-far")) or al_eq(op, sym("tbz-far")) or al_eq(op, sym("tbnz-far"))) else 4)
                return xa_be_a64_layout_loop(tail(forms), (pos + sz), vbase, None, xa_be_a64_bind_pending(pending, (vbase + pos), True, lbls))

# Rewrite out-of-range conditional branches (`bcond`/`cbz`/`cbnz` > ±1 MiB, `tbz`/`tbnz` > ±32 KiB) to `*-far`.
def xa_be_a64_widen_bcond_loop(forms, pos, vbase, lbls, changed, acc):
    if (forms is None):
        return cons(changed, reverse(acc))
    else:
        form = head(forms)
        op = head(form)
        sz = xa_be_a64_form_size(form, pos)
        if (al_eq(op, sym("bcond")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))):
            tgt = xa_be_a64_lookup_lbl(nth(2, form), lbls, True)
            delta = (tgt - (vbase + pos))
            if ((delta < -1048576) or (delta >= 1048576)):
                far_op = (lambda __xar_k: (sym("bcond-far") if al_equal(__xar_k, sym("bcond")) else (sym("cbz-far") if al_equal(__xar_k, sym("cbz")) else sym("cbnz-far"))))(op)
                return xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, True, cons([far_op, nth(1, form), nth(2, form)], acc))
            else:
                return xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc))
        elif (al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))):
            tgt = xa_be_a64_lookup_lbl(nth(3, form), lbls, True)
            delta = (tgt - (vbase + pos))
            if ((delta < -32768) or (delta >= 32768)):
                far_op = (sym("tbz-far") if al_eq(op, sym("tbz")) else sym("tbnz-far"))
                return xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, True, cons([far_op, nth(1, form), nth(2, form), nth(3, form)], acc))
            else:
                return xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc))
        else:
            return xa_be_a64_widen_bcond_loop(tail(forms), (pos + sz), vbase, lbls, changed, cons(form, acc))

# Fast check for any `tbz`/`tbnz` exceeding ±32 KiB when total code span is between 32 KiB and 1 MiB.
def xa_be_a64_has_oob_tbz_p(forms, pos, vbase, lbls):
    if (forms is None):
        return None
    else:
        form = head(forms)
        op = head(form)
        sz = xa_be_a64_form_size(form, pos)
        if ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and al_truthy((lambda delta: (al_bool((delta < -32768)) or al_bool((delta >= 32768))))((xa_be_a64_lookup_lbl(nth(3, form), lbls, True) - (vbase + pos))))):
            return True
        else:
            return xa_be_a64_has_oob_tbz_p(tail(forms), (pos + sz), vbase, lbls)

# Iterate layout and conditional-branch widening until all branch displacements fit their instruction ranges.
def xa_be_a64_layout_code_fixpoint(forms, start_pos, vbase):
    lay = xa_be_a64_layout_loop(forms, start_pos, vbase, None, {})
    span = (head(lay) - start_pos)
    if (span < 32768):
        return [head(lay), tail(lay), forms]
    elif ((span < 1048576) and (not al_truthy(xa_be_a64_has_oob_tbz_p(forms, start_pos, vbase, tail(lay))))):
        return [head(lay), tail(lay), forms]
    else:
        wr = xa_be_a64_widen_bcond_loop(forms, start_pos, vbase, tail(lay), None, None)
        if al_truthy(head(wr)):
            return xa_be_a64_layout_code_fixpoint(tail(wr), start_pos, vbase)
        else:
            return [head(lay), tail(lay), forms]

# Pass-2 encoder converting laid-out code or data forms into packed little-endian byte chunks.
def xa_be_a64_encode_loop(forms, pos, vbase, lbls, acc):
    if (forms is None):
        return acc
    else:
        form = head(forms)
        op = head(form)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")):
            return xa_be_a64_encode_loop(tail(forms), pos, vbase, lbls, acc)
        elif al_equal(__xar_case_k, sym("align8")) or al_equal(__xar_case_k, sym("align16")):
            pad = xa_be_a64_align_pad(pos, (16 if al_eq(op, sym("align16")) else 8))
            return xa_be_a64_encode_loop(tail(forms), (pos + pad), vbase, lbls, xa_push_zeros_raw(pad, acc))
        elif al_equal(__xar_case_k, sym("zeros")):
            cnt = nth(1, form)
            if (cnt > 0):
                return xa_be_a64_encode_loop(tail(forms), (pos + cnt), vbase, lbls, xa_push_zeros_raw(cnt, acc))
            else:
                return xa_be_a64_encode_loop(tail(forms), pos, vbase, lbls, acc)
        elif al_equal(__xar_case_k, sym("bytes")):
            s = nth(1, form)
            return xa_be_a64_encode_loop(tail(forms), (pos + al_len(s)), vbase, lbls, xa_push_ascii_raw(s, acc))
        elif al_equal(__xar_case_k, sym("u64")):
            return xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, xa_push_u64_raw(nth(1, form), acc))
        elif al_equal(__xar_case_k, sym("u64-lbl")) or al_equal(__xar_case_k, sym("addr")):
            tgt = xa_be_a64_lookup_lbl(nth(1, form), lbls, None)
            addend = (nth(2, form) if (xa_list_len(form) >= 3) else 0)
            return xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, xa_push_u64_raw((tgt + addend), acc))
        elif al_equal(__xar_case_k, sym("adr-lbl")):
            ws = xa_be_a64_adrp_words(nth(1, form), nth(2, form), (vbase + pos), lbls)
            return xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        elif al_equal(__xar_case_k, sym("bcond-far")):
            ws = xa_be_a64_bcond_far_words(nth(1, form), nth(2, form), (vbase + pos), lbls)
            return xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        elif al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz-far")):
            ws = xa_be_a64_cbz_far_words(al_eq(op, sym("cbnz-far")), nth(1, form), nth(2, form), (vbase + pos), lbls)
            return xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        elif al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz-far")):
            ws = xa_be_a64_tbz_far_words(al_eq(op, sym("tbnz-far")), nth(1, form), nth(2, form), nth(3, form), (vbase + pos), lbls)
            return xa_be_a64_encode_loop(tail(forms), (pos + 8), vbase, lbls, cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), acc)))
        else:
            w = xa_be_a64_inst_word(form, (vbase + pos), lbls)
            return xa_be_a64_encode_loop(tail(forms), (pos + 4), vbase, lbls, cons(xa_pk_u32(w), acc))

# Emit the 64-byte ELF64 executable header for Linux AArch64 (`e_machine = EM_AARCH64 = 183`).
def xa_be_a64_push_ehdr(entry, phnum, acc):
    __th_1 = acc
    __th_2 = cons(xa_pk4(127, 69, 76, 70), __th_1)
    __th_3 = cons(xa_pk4(2, 1, 1, 0), __th_2)
    __th_4 = cons(-8, __th_3)
    __th_5 = cons(xa_pk4(2, 0, 183, 0), __th_4)
    __th_6 = cons(xa_pk4(1, 0, 0, 0), __th_5)
    __th_7 = xa_push_u64_raw(entry, __th_6)
    __th_8 = xa_push_u64_raw(64, __th_7)
    __th_9 = cons(-12, __th_8)
    __th_10 = cons(xa_pk4(64, 0, 56, 0), __th_9)
    __th_11 = cons(xa_pk_u32(phnum), __th_10)
    return cons(-4, __th_11)

# Emit one 56-byte `PT_LOAD` ELF64 program header describing an RX code or RW data+bss segment.
def xa_be_a64_push_phdr(flags, off, vaddr, filesz, memsz, align, acc):
    __th_1 = acc
    __th_2 = cons(xa_pk_u32(1), __th_1)
    __th_3 = cons(xa_pk_u32(flags), __th_2)
    __th_4 = xa_push_u64_raw(off, __th_3)
    __th_5 = xa_push_u64_raw(vaddr, __th_4)
    __th_6 = xa_push_u64_raw(vaddr, __th_5)
    __th_7 = xa_push_u64_raw(filesz, __th_6)
    __th_8 = xa_push_u64_raw(memsz, __th_7)
    return xa_push_u64_raw(align, __th_8)

# Two-segment static Linux AArch64 ELF64 writer:
# Segment 0 (RX): ELF header + 2 Phdrs (176B) + code-forms
# Segment 1 (RW): 64KiB-aligned data-forms + bss
def xa_be_a64_emit_elf(code_forms, data_forms, bss_size):
    vbase = 4194304
    code_off = 176
    cinfo = xa_be_a64_layout_code_fixpoint(code_forms, code_off, vbase)
    code_end = nth(0, cinfo)
    tbl1 = nth(1, cinfo)
    wcode = nth(2, cinfo)
    data_off = xa_be_a64_align_up(code_end, 65536)
    data_vaddr = (vbase + data_off)
    dlay = xa_be_a64_layout_loop(data_forms, 0, data_vaddr, None, tbl1)
    data_sz = head(dlay)
    tbl2 = tail(dlay)
    bss_pad = xa_be_a64_align_pad(data_sz, 8)
    bss_vaddr = ((data_vaddr + data_sz) + bss_pad)
    tbl3 = map_put(tbl2, "xa_bss_base", cons(bss_vaddr, None))
    entry = xa_be_a64_lookup_lbl("_start", tbl3, True)
    dmemsz = ((data_sz + bss_pad) + bss_size)
    r0 = xa_be_a64_push_ehdr(entry, 2, None)
    r1 = xa_be_a64_push_phdr(5, 0, vbase, code_end, code_end, 65536, r0)
    r2 = xa_be_a64_push_phdr(6, data_off, data_vaddr, data_sz, dmemsz, 65536, r1)
    r3 = xa_be_a64_encode_loop(wcode, code_off, vbase, tbl3, r2)
    gap = (data_off - code_end)
    r4 = xa_push_zeros_raw(gap, r3)
    r5 = xa_be_a64_encode_loop(data_forms, 0, data_vaddr, tbl3, r4)
    tot_bytes = (data_off + data_sz)
    return cons(tot_bytes, reverse(r5))

# Peephole pass on lowered AArch64 IR list (tail-recursive, O(n)):
# Prunes redundant mov-rr/add-i/sub-i/b->lbl, inverts branch-over-branch, folds cmp-i 0 + bcond -> cbz/cbnz,
# folds add-i/sub-i + load offset, tracks copies/fp-slots (never xzr=31)/and-bm CSE across fallthrough labels.
# Prunes redundant mov-rr/add-i/sub-i/b->lbl, forwards fp-slot store->load, cancels inverse mov-rr.
# Identify algebraic no-op AArch64 IR instructions (`mov-rr r r`, `add-i/sub-i r r 0`) for pruning.
def xa_be_a64_peep_nop_p(ins):
    if (not pairp(ins)):
        return None
    else:
        op = head(ins)
        if al_eq(op, sym("mov-rr")):
            return al_equal(nth(1, ins), nth(2, ins))
        elif (al_eq(op, sym("add-i")) or al_eq(op, sym("sub-i"))):
            return (al_equal(nth(1, ins), nth(2, ins)) and al_equal(nth(3, ins), 0))
        else:
            return None

# Local 2-instruction peephole combiner: elides jump-to-next-label, forwards `[x29+off]` store->load
# (excluding XZR=31), and drops redundant/inverse `mov-rr` pairs.
# Tail-recursive linear pass running `peep-nop-p` and `peep-emit` over an AArch64 IR list.
def xa_be_a64_peep_al_get(k, al):
    if (al is None):
        return None
    elif al_num_eq(head(head(al)), k):
        return tail(head(al))
    else:
        return xa_be_a64_peep_al_get(k, tail(al))

# Remove all register-copy entries mentioning `r` as either destination or source.
def xa_be_a64_peep_al_del_copy(r: int, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList:
    if (al is None):
        return acc
    else:
        p = head(al)
        if (al_num_eq(head(p), r) or al_num_eq(tail(p), r)):
            return xa_be_a64_peep_al_del_copy(r, tail(al), acc)
        else:
            return xa_be_a64_peep_al_del_copy(r, tail(al), cons(p, acc))

# Remove all bitmask-AND cache entries whose target or source register equals `r`.
def xa_be_a64_peep_al_del_and(r: int, al, acc):
    if (al is None):
        return acc
    else:
        p = head(al)
        if (al_num_eq(head(p), r) or al_num_eq(head(tail(p)), r)):
            return xa_be_a64_peep_al_del_and(r, tail(al), acc)
        else:
            return xa_be_a64_peep_al_del_and(r, tail(al), cons(p, acc))

# Invalidate cached stack-slot entries holding register `r`.
def xa_be_a64_peep_al_del_slot_reg(r: int, al: XaBeA64RegPairList, acc: XaBeA64RegPairList) -> XaBeA64RegPairList:
    if (al is None):
        return acc
    else:
        p = head(al)
        if al_num_eq(tail(p), r):
            return xa_be_a64_peep_al_del_slot_reg(r, tail(al), acc)
        else:
            return xa_be_a64_peep_al_del_slot_reg(r, tail(al), cons(p, acc))

# Invalidate cached stack-slot entries for frame offset `off`.
def xa_be_a64_peep_al_del_slot_off[V](off: int, al: XaBeA64Alist[int, V], acc: XaBeA64Alist[int, V]) -> XaBeA64Alist[int, V]:
    if (al is None):
        return acc
    else:
        p = head(al)
        if al_num_eq(head(p), off):
            return xa_be_a64_peep_al_del_slot_off(off, tail(al), acc)
        else:
            return xa_be_a64_peep_al_del_slot_off(off, tail(al), cons(p, acc))

def xa_be_a64_peep_local_lbl_p(lbl):
    return (numberp(lbl) or (stringp(lbl) and (al_bool((al_len(lbl) >= 2)) and (al_bool(al_num_eq(al_at(lbl, 0), 46)) and al_bool(al_num_eq(al_at(lbl, 1), 76))))))

def xa_be_a64_peep_count_refs(xs, ref_m):
    if (xs is None):
        return ref_m
    else:
        ins = head(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("u64-lbl")) or al_equal(__xar_case_k, sym("addr")):
            l = nth(1, ins)
            return xa_be_a64_peep_count_refs(tail(xs), (ref_m if (l in ref_m) else map_put(ref_m, l, True)))
        elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("adr-lbl")):
            l = nth(2, ins)
            return xa_be_a64_peep_count_refs(tail(xs), (ref_m if (l in ref_m) else map_put(ref_m, l, True)))
        elif al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("tbnz-far")):
            l = nth(3, ins)
            return xa_be_a64_peep_count_refs(tail(xs), (ref_m if (l in ref_m) else map_put(ref_m, l, True)))
        else:
            return xa_be_a64_peep_count_refs(tail(xs), ref_m)

def xa_be_a64_peep_flag_sink_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("b-far")) or al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("svc")):
        return True
    else:
        return None

def xa_be_a64_peep_flags_dead_after_p(rest):
    if (rest is None):
        return True
    else:
        op1 = head(head(rest))
        if al_truthy(xa_be_a64_peep_flag_sink_p(op1)):
            return True
        elif (al_eq(op1, sym("bcond")) or al_eq(op1, sym("bcond-far")) or al_eq(op1, sym("cset")) or al_eq(op1, sym("csel"))):
            return None
        elif pairp(tail(rest)):
            return xa_be_a64_peep_flag_sink_p(head(head(tail(rest))))
        else:
            return None

def xa_be_a64_peep_load_wk(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")):
        return sym("x")
    elif al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")):
        return sym("w")
    elif al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")):
        return sym("sw")
    elif al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")):
        return sym("h")
    elif al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")):
        return sym("sh")
    elif al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")):
        return sym("b")
    elif al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")):
        return sym("sb")
    else:
        return None

def xa_be_a64_peep_fold_add_load(ins, ins1):
    op = head(ins)
    rd = nth(1, ins)
    base = nth(2, ins)
    imm = nth(3, ins)
    wk = xa_be_a64_peep_load_wk(head(ins1))
    if ((wk is None) or (not (rd < 31)) or (not (base < 31)) or (not al_equal(nth(1, ins1), rd)) or (not al_equal(nth(2, ins1), rd))):
        return None
    else:
        delta = ((0 - imm) if al_eq(op, sym("sub-i")) else imm)
        sum_2 = (delta + nth(3, ins1))
        sc = xa_be_a64_wk_scale(wk)
        if ((sum_2 >= 0) and (sum_2 <= al_wrap((4095 * sc))) and al_num_eq((sum_2 % sc), 0)):
            return [xa_be_a64_ld_scaled_op(wk), rd, base, sum_2]
        elif ((sum_2 >= -256) and (sum_2 <= 255)):
            return [xa_be_a64_ld_unscaled_op(wk), rd, base, sum_2]
        else:
            return None

# Invert a conditional branch (`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz`) to jump to `tgt`, or nil for unconditional `al`/`nv`.
def xa_be_a64_peep_invert_br(ins, tgt):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("bcond")):
        cc = nth(1, ins)
        if (xa_be_a64_cc_code(cc) >= 14):
            return None
        else:
            return [sym("bcond"), xa_be_a64_invert_cc(cc), tgt]
    elif al_equal(__xar_case_k, sym("cbz")):
        return [sym("cbnz"), nth(1, ins), tgt]
    elif al_equal(__xar_case_k, sym("cbnz")):
        return [sym("cbz"), nth(1, ins), tgt]
    elif al_equal(__xar_case_k, sym("tbz")):
        return [sym("tbnz"), nth(1, ins), nth(2, ins), tgt]
    elif al_equal(__xar_case_k, sym("tbnz")):
        return [sym("tbz"), nth(1, ins), nth(2, ins), tgt]
    else:
        return None

# Extract the target label of a conditional branch instruction, or nil.
def xa_be_a64_peep_br_tgt(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")):
        return nth(2, ins)
    elif al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
        return nth(3, ins)
    else:
        return None

# Test whether `target-lbl` appears among consecutive leading `(lbl ...)` forms at the front of `xs`.
def xa_be_a64_peep_leading_lbl_p(xs, target_lbl):
    if (xs is None):
        return None
    elif (not al_eq(head(head(xs)), sym("lbl"))):
        return None
    elif al_equal(nth(1, head(xs)), target_lbl):
        return True
    else:
        return xa_be_a64_peep_leading_lbl_p(tail(xs), target_lbl)

# Test whether `ins` unconditionally overwrites all 64 bits of GPR `d` without reading `d`.
def xa_be_a64_peep_kills_gpr_p(ins, d):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mov-rr")):
        return (al_equal(nth(1, ins), d) and al_bool((not al_equal(nth(2, ins), d))))
    elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")):
        return al_equal(nth(1, ins), d)
    elif al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-x")):
        return (al_equal(nth(1, ins), d) and al_bool((not al_equal(nth(2, ins), d))))
    else:
        return None

# Fold two consecutive in-place `add-i`/`sub-i` instructions on GPR `d < 29` when their combined delta fits in `[-4095, 4095]`.
def xa_be_a64_peep_fold_add_add(ins, ins1):
    op2 = head(ins1)
    if (not (al_eq(op2, sym("add-i")) or al_eq(op2, sym("sub-i")))):
        return None
    else:
        d = nth(1, ins)
        rn1 = nth(2, ins)
        if ((not (d < 29)) or (not al_num_eq(rn1, d)) or (not al_equal(nth(1, ins1), d)) or (not al_equal(nth(2, ins1), d))):
            return None
        else:
            d1 = (al_wrap((0 - nth(3, ins))) if al_eq(head(ins), sym("sub-i")) else nth(3, ins))
            d2 = (al_wrap((0 - nth(3, ins1))) if al_eq(op2, sym("sub-i")) else nth(3, ins1))
            tot = al_wrap((d1 + d2))
            if al_num_eq(tot, 0):
                return sym("nop")
            elif ((tot > 0) and (tot <= 4095)):
                return [sym("add-i"), d, d, tot]
            elif ((tot < 0) and (tot >= -4095)):
                return [sym("sub-i"), d, d, al_wrap((0 - tot))]
            else:
                return None

def xa_be_a64_peep_single_gpr_def_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("lsl-v")) or al_equal(__xar_case_k, sym("lsr-v")) or al_equal(__xar_case_k, sym("asr-v")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("extr")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("rev16")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")):
        return True
    else:
        return None

# Clean up fallthrough b/cond-br or cond-br-over-b at the tail of acc immediately before label lbl.
def xa_be_a64_peep_trim_acc_lbl(acc, lbl):
    if (acc is None):
        return acc
    else:
        p0 = head(acc)
        op0 = head(p0)
        if (al_eq(op0, sym("b")) and al_equal(nth(1, p0), lbl)):
            return xa_be_a64_peep_trim_acc_lbl(tail(acc), lbl)
        elif ((al_eq(op0, sym("bcond")) or al_eq(op0, sym("cbz")) or al_eq(op0, sym("cbnz")) or al_eq(op0, sym("tbz")) or al_eq(op0, sym("tbnz"))) and al_equal(xa_be_a64_peep_br_tgt(p0), lbl)):
            return xa_be_a64_peep_trim_acc_lbl(tail(acc), lbl)
        elif (al_eq(op0, sym("b")) and pairp(tail(acc)) and al_truthy((lambda p1: (lambda op1: ((al_eq(op1, sym("bcond")) or (al_eq(op1, sym("cbz")) or (al_eq(op1, sym("cbnz")) or (al_eq(op1, sym("tbz")) or al_eq(op1, sym("tbnz")))))) and al_equal(xa_be_a64_peep_br_tgt(p1), lbl)))(head(p1)))(head(tail(acc))))):
            inv = xa_be_a64_peep_invert_br(head(tail(acc)), nth(1, p0))
            if (not (inv is None)):
                return cons(inv, tail(tail(acc)))
            else:
                return acc
        else:
            return acc

def xa_be_a64_peep_run(xs, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        r1 = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")):
            lbl = nth(1, ins)
            acc1 = xa_be_a64_peep_trim_acc_lbl(acc, nth(1, ins))
            if ((not al_truthy(has_jtbl_p)) and al_truthy(xa_be_a64_peep_local_lbl_p(lbl)) and (not (lbl in ref_m))):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc1))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc1))
        elif al_equal(__xar_case_k, sym("mov-rr")):
            d = nth(1, ins)
            s = nth(2, ins)
            if al_equal(d, s):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            elif ((d < 31) and (not al_num_eq(d, 29)) and pairp(r1) and al_truthy(xa_be_a64_peep_kills_gpr_p(head(r1), d))):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            elif ((d < 31) and (s < 31) and (not (copy_m is None)) and al_truthy((lambda c1, c2: ((al_bool((not (c1 is None))) and al_bool(al_num_eq(c1, s))) or (al_bool((not (c2 is None))) and al_bool(al_num_eq(c2, d)))))(xa_be_a64_peep_al_get(d, copy_m), xa_be_a64_peep_al_get(s, copy_m)))):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            elif ((d < 31) and (s < 31)):
                cm1 = cons(cons(d, s), (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(d, copy_m, None)))
                am1 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("b")):
            if al_truthy(xa_be_a64_peep_leading_lbl_p(r1, nth(1, ins))):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            elif (pairp(acc) and al_truthy((lambda op0: (xa_be_a64_peep_leading_lbl_p(r1, xa_be_a64_peep_br_tgt(head(acc))) if (al_eq(op0, sym("bcond")) or al_eq(op0, sym("cbz")) or al_eq(op0, sym("cbnz")) or al_eq(op0, sym("tbz")) or al_eq(op0, sym("tbnz"))) else None))(head(head(acc))))):
                inv = xa_be_a64_peep_invert_br(head(acc), nth(1, ins))
                if (not (inv is None)):
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(inv, tail(acc)))
                else:
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
            tgt = xa_be_a64_peep_br_tgt(ins)
            if al_truthy(xa_be_a64_peep_leading_lbl_p(r1, tgt)):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            elif (pairp(r1) and al_eq(head(head(r1)), sym("b")) and al_truthy(xa_be_a64_peep_leading_lbl_p(tail(r1), tgt))):
                inv = xa_be_a64_peep_invert_br(ins, nth(1, head(r1)))
                if (not (inv is None)):
                    return xa_be_a64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(inv, acc))
                else:
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("cmp-i")):
            if (al_equal(nth(2, ins), 0) and (nth(1, ins) < 31) and pairp(r1) and al_eq(head(head(r1)), sym("bcond")) and (al_equal(nth(1, head(r1)), "eq") or al_equal(nth(1, head(r1)), "ne")) and al_truthy(xa_be_a64_peep_flags_dead_after_p(tail(r1)))):
                cb = [(sym("cbz") if al_equal(nth(1, head(r1)), "eq") else sym("cbnz")), nth(1, ins), nth(2, head(r1))]
                return xa_be_a64_peep_run(cons(cb, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("sub-i")):
            if (al_equal(nth(1, ins), nth(2, ins)) and al_equal(nth(3, ins), 0)):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
            else:
                aa = (xa_be_a64_peep_fold_add_add(ins, head(r1)) if pairp(r1) else None)
                if al_eq(aa, sym("nop")):
                    return xa_be_a64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                elif (not (aa is None)):
                    return xa_be_a64_peep_run(cons(aa, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                else:
                    folded = (xa_be_a64_peep_fold_add_load(ins, head(r1)) if pairp(r1) else None)
                    if (not (folded is None)):
                        rd = nth(1, folded)
                        cm1 = (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(rd, copy_m, None))
                        am1 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(rd, and_m, None))
                        sm1 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(rd, slot_m, None))
                        return xa_be_a64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(folded, acc))
                    else:
                        d = nth(1, ins)
                        cm1 = (xa_be_a64_peep_al_del_copy(d, copy_m, None) if ((d < 31) and (not (copy_m is None))) else copy_m)
                        am1 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
                        sm1 = (None if al_equal(nth(2, ins), 29) else (xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) if ((d < 31) and (not (slot_m is None))) else slot_m))
                        return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("and-bm0")):
            d = nth(1, ins)
            rn = nth(2, ins)
            if ((d < 31) and (rn < 31)):
                sig = [rn, op, nth(3, ins), nth(4, ins)]
                cur = (None if (and_m is None) else xa_be_a64_peep_al_get(d, and_m))
                if al_equal(cur, sig):
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                else:
                    cm1 = (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(d, copy_m, None))
                    am0 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(d, and_m, None))
                    am1 = (am0 if al_num_eq(d, rn) else cons(cons(d, sig), am0))
                    sm1 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(d, slot_m, None))
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
            elif (d < 31):
                cm1 = (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(d, copy_m, None))
                am1 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(d, and_m, None))
                sm1 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(d, slot_m, None))
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("ldur-x")):
            rt = nth(1, ins)
            rn = nth(2, ins)
            off = nth(3, ins)
            if (al_equal(rn, 29) and (rt < 31) and (off < 0) and (off >= safe_slot_min)):
                cached = (None if (slot_m is None) else xa_be_a64_peep_al_get(off, slot_m))
                if ((not (cached is None)) and al_num_eq(cached, rt)):
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                elif (not (cached is None)):
                    return xa_be_a64_peep_run(cons([sym("mov-rr"), rt, cached], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                else:
                    cm1 = (None if (copy_m is None) else xa_be_a64_peep_al_del_copy(rt, copy_m, None))
                    am1 = (None if (and_m is None) else xa_be_a64_peep_al_del_and(rt, and_m, None))
                    sm0 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_reg(rt, xa_be_a64_peep_al_del_slot_off(off, slot_m, None), None))
                    sm1 = (sm0 if al_num_eq(rt, 29) else cons(cons(off, rt), sm0))
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
            else:
                cm1 = (xa_be_a64_peep_al_del_copy(rt, copy_m, None) if ((rt < 31) and (not (copy_m is None))) else copy_m)
                am1 = (xa_be_a64_peep_al_del_and(rt, and_m, None) if ((rt < 31) and (not (and_m is None))) else and_m)
                sm1 = (xa_be_a64_peep_al_del_slot_reg(rt, slot_m, None) if ((rt < 31) and (not (slot_m is None))) else slot_m)
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("stur-x")):
            rt = nth(1, ins)
            rn = nth(2, ins)
            off = nth(3, ins)
            if (not al_equal(rn, 29)):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            elif ((off < 0) and (off >= safe_slot_min)):
                cached = (None if (slot_m is None) else xa_be_a64_peep_al_get(off, slot_m))
                if ((rt < 31) and (not (cached is None)) and al_num_eq(cached, rt)):
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, acc)
                else:
                    sm0 = (None if (slot_m is None) else xa_be_a64_peep_al_del_slot_off(off, slot_m, None))
                    sm1 = (cons(cons(off, rt), sm0) if ((rt < 31) and (not al_num_eq(rt, 29))) else sm0)
                    return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, cons(ins, acc))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("bcond-far")) or al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz-far")) or al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz-far")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmadd-s")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("v-add")) or al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")) or al_equal(__xar_case_k, sym("v-cmeq")) or al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-orr")) or al_equal(__xar_case_k, sym("v-mov")) or al_equal(__xar_case_k, sym("v-fcvtl")) or al_equal(__xar_case_k, sym("v-fcvtl2")) or al_equal(__xar_case_k, sym("v-sxtl")) or al_equal(__xar_case_k, sym("v-ushr")) or al_equal(__xar_case_k, sym("v-usra")) or al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")) or al_equal(__xar_case_k, sym("v-addp-d")) or al_equal(__xar_case_k, sym("v-faddp-d")) or al_equal(__xar_case_k, sym("v-dup-gpr")) or al_equal(__xar_case_k, sym("v-dup-elt")) or al_equal(__xar_case_k, sym("v-dup-s")) or al_equal(__xar_case_k, sym("v-dup-d")) or al_equal(__xar_case_k, sym("v-movi0")):
            return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-q")):
            if (not al_equal(nth(2, ins), 29)):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")):
            if (al_equal(nth(2, ins), 29) or al_equal(nth(3, ins), 29)):
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
            else:
                return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("stp-off")):
            return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, cons(ins, acc))
        elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("lsl-v")) or al_equal(__xar_case_k, sym("lsr-v")) or al_equal(__xar_case_k, sym("asr-v")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")) or al_equal(__xar_case_k, sym("extr")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("rev16")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")):
            d = nth(1, ins)
            cm1 = (xa_be_a64_peep_al_del_copy(d, copy_m, None) if ((d < 31) and (not (copy_m is None))) else copy_m)
            am1 = (xa_be_a64_peep_al_del_and(d, and_m, None) if ((d < 31) and (not (and_m is None))) else and_m)
            sm1 = (None if (((al_eq(op, sym("add-r")) or al_eq(op, sym("sub-r")) or al_eq(op, sym("add-i12")) or al_eq(op, sym("sub-i12"))) and al_equal(nth(2, ins), 29)) or (al_eq(op, sym("add-r")) and al_equal(nth(3, ins), 29))) else (xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) if ((d < 31) and (not (slot_m is None))) else slot_m))
            return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(ins, acc))
        else:
            return xa_be_a64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, cons(ins, acc))

def xa_be_a64_peephole_ex(ir_list, safe_slot_min, has_jtbl_p):
    if (ir_list is None):
        return ir_list
    else:
        ref_m = xa_be_a64_peep_count_refs(ir_list, {})
        return xa_be_a64_peep_run(ir_list, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None)

# Run the O(n) local AArch64 IR peephole optimizer before assembly.
def xa_be_a64_peephole(ir_list):
    return xa_be_a64_peephole_ex(ir_list, -1000000000, True)

# Streaming & packed AArch64 assembler (fn-local ltbl, *-far external widening, NOP=0xd503201f)
# Initialize a streaming per-function packed AArch64 assembler state `(pos gtbl acc rels widx sdefs)`.
def xa_be_a64_stream_new(start_pos, seed_gtbl):
    return [start_pos, ({} if (seed_gtbl is None) else seed_gtbl), None, None, 0, None]

# Append `n` AArch64 `NOP` words (`0xd503201f`) for executable alignment padding in packed chunks.
def xa_be_a64_push_nop_words(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_be_a64_push_nop_words(al_wrap((n - 1)), cons(xa_pk_u32(3573751839), acc))

# Collect string labels defined inside a single function so inter-function branches can be identified.
def xa_be_a64_fn_collect_str_lbls(forms, tbl):
    if (forms is None):
        return tbl
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("lbl")) and stringp(nth(1, f))):
            return xa_be_a64_fn_collect_str_lbls(tail(forms), map_put(tbl, nth(1, f), True))
        else:
            return xa_be_a64_fn_collect_str_lbls(tail(forms), tbl)

# Pre-widen conditional branches targeting external string labels to `*-far` so chunk linking only needs 26-bit relocs.
def xa_be_a64_fn_widen_ext_br(forms, fn_str_lbls, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        op = head(f)
        nf = ([(lambda __xar_k: (sym("bcond-far") if al_equal(__xar_k, sym("bcond")) else (sym("cbz-far") if al_equal(__xar_k, sym("cbz")) else sym("cbnz-far"))))(op), nth(1, f), nth(2, f)] if ((al_eq(op, sym("bcond")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))) and stringp(nth(2, f)) and (not (nth(2, f) in fn_str_lbls))) else ([(sym("tbz-far") if al_eq(op, sym("tbz")) else sym("tbnz-far")), nth(1, f), nth(2, f), nth(3, f)] if ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and stringp(nth(3, f)) and (not (nth(3, f) in fn_str_lbls))) else f))
        return xa_be_a64_fn_widen_ext_br(tail(forms), fn_str_lbls, cons(nf, acc))

# Bind numeric labels into function-local `ltbl` and string labels into chunk `fn-gtbl` + export `sdefs`.
def xa_be_a64_fn_bind_pending(pending, pos, vbase, ltbl, fn_gtbl, sdefs):
    if (pending is None):
        return [ltbl, fn_gtbl, sdefs]
    else:
        nm = head(pending)
        vaddr = (vbase + pos)
        if numberp(nm):
            if (nm in ltbl):
                raise RuntimeError(("Duplicate AArch64 local label: " + str(nm)))
            else:
                return xa_be_a64_fn_bind_pending(tail(pending), pos, vbase, map_put(ltbl, nm, cons(vaddr, True)), fn_gtbl, sdefs)
        elif (nm in fn_gtbl):
            raise RuntimeError(("Duplicate AArch64 label: " + str(nm)))
        else:
            return xa_be_a64_fn_bind_pending(tail(pending), pos, vbase, ltbl, map_put(fn_gtbl, nm, cons(vaddr, True)), cons(cons(nm, pos), sdefs))

# Compute per-function instruction offsets and bind local/string labels in streaming packed assembly.
def xa_be_a64_fn_layout_loop(forms, pos, vbase, pending, ltbl, fn_gtbl, sdefs):
    if (forms is None):
        bs = xa_be_a64_fn_bind_pending(pending, pos, vbase, ltbl, fn_gtbl, sdefs)
        return [pos, nth(0, bs), nth(1, bs), nth(2, bs)]
    else:
        form = head(forms)
        op = head(form)
        if al_eq(op, sym("lbl")):
            return xa_be_a64_fn_layout_loop(tail(forms), pos, vbase, cons(nth(1, form), pending), ltbl, fn_gtbl, sdefs)
        elif (al_eq(op, sym("align8")) or al_eq(op, sym("align16"))):
            pad = xa_be_a64_align_pad(pos, (16 if al_eq(op, sym("align16")) else 8))
            return xa_be_a64_fn_layout_loop(tail(forms), (pos + pad), vbase, pending, ltbl, fn_gtbl, sdefs)
        elif al_eq(op, sym("zeros")):
            cnt = nth(1, form)
            sz = (xa_be_a64_align_up(cnt, 4) if (cnt > 0) else 0)
            return xa_be_a64_fn_layout_loop(tail(forms), (pos + sz), vbase, pending, ltbl, fn_gtbl, sdefs)
        else:
            if (not al_num_eq((pos & 3), 0)):
                raise RuntimeError(("Unaligned AArch64 instruction at " + str(pos)))
            else:
                sz = (8 if (al_eq(op, sym("adr-lbl")) or al_eq(op, sym("bcond-far")) or al_eq(op, sym("cbz-far")) or al_eq(op, sym("cbnz-far")) or al_eq(op, sym("tbz-far")) or al_eq(op, sym("tbnz-far"))) else 4)
                bs = xa_be_a64_fn_bind_pending(pending, pos, vbase, ltbl, fn_gtbl, sdefs)
                return xa_be_a64_fn_layout_loop(tail(forms), (pos + sz), vbase, None, nth(0, bs), nth(1, bs), nth(2, bs))

# Check whether any function-local `tbz`/`tbnz` exceeds ±32 KiB during streaming function layout.
def xa_be_a64_fn_has_oob_tbz_p(forms, pos, vbase, ltbl, fn_gtbl):
    if (forms is None):
        return None
    else:
        form = head(forms)
        op = head(form)
        sz = ((xa_be_a64_align_up(nth(1, form), 4) if (nth(1, form) > 0) else 0) if al_eq(op, sym("zeros")) else xa_be_a64_form_size(form, pos))
        if ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and al_truthy((lambda lbl: (lambda tbl: (lambda delta: (al_bool((delta < -32768)) or al_bool((delta >= 32768))))((xa_be_a64_lookup_lbl(lbl, tbl, True) - (vbase + pos))))((ltbl if numberp(lbl) else fn_gtbl)))(nth(3, form)))):
            return True
        else:
            return xa_be_a64_fn_has_oob_tbz_p(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl)

# Widen out-of-range function-local `bcond`/`cbz`/`cbnz`/`tbz`/`tbnz` to `*-far` in streaming assembly.
def xa_be_a64_fn_widen_bcond_loop(forms, pos, vbase, ltbl, fn_gtbl, changed, acc):
    if (forms is None):
        return cons(changed, reverse(acc))
    else:
        form = head(forms)
        op = head(form)
        sz = ((xa_be_a64_align_up(nth(1, form), 4) if (nth(1, form) > 0) else 0) if al_eq(op, sym("zeros")) else xa_be_a64_form_size(form, pos))
        if (al_eq(op, sym("bcond")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))):
            lbl = nth(2, form)
            tbl = (ltbl if numberp(lbl) else fn_gtbl)
            tgt = xa_be_a64_lookup_lbl(lbl, tbl, True)
            delta = (tgt - (vbase + pos))
            if ((delta < -1048576) or (delta >= 1048576)):
                far_op = (lambda __xar_k: (sym("bcond-far") if al_equal(__xar_k, sym("bcond")) else (sym("cbz-far") if al_equal(__xar_k, sym("cbz")) else sym("cbnz-far"))))(op)
                return xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, True, cons([far_op, nth(1, form), lbl], acc))
            else:
                return xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, changed, cons(form, acc))
        elif (al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))):
            lbl = nth(3, form)
            tbl = (ltbl if numberp(lbl) else fn_gtbl)
            tgt = xa_be_a64_lookup_lbl(lbl, tbl, True)
            delta = (tgt - (vbase + pos))
            if ((delta < -32768) or (delta >= 32768)):
                far_op = (sym("tbz-far") if al_eq(op, sym("tbz")) else sym("tbnz-far"))
                return xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, True, cons([far_op, nth(1, form), nth(2, form), lbl], acc))
            else:
                return xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, changed, cons(form, acc))
        else:
            return xa_be_a64_fn_widen_bcond_loop(tail(forms), (pos + sz), vbase, ltbl, fn_gtbl, changed, cons(form, acc))

# Run per-function layout + branch-widening fixpoint using split local/global label tables.
def xa_be_a64_fn_layout_fixpoint(forms, start_pos, vbase, gtbl, sdefs):
    lay = xa_be_a64_fn_layout_loop(forms, start_pos, vbase, None, {}, gtbl, sdefs)
    end_pos = nth(0, lay)
    ltbl = nth(1, lay)
    fn_gtbl = nth(2, lay)
    sdefs1 = nth(3, lay)
    span = (end_pos - start_pos)
    if (span < 32768):
        return [end_pos, ltbl, fn_gtbl, sdefs1, forms]
    elif ((span < 1048576) and (not al_truthy(xa_be_a64_fn_has_oob_tbz_p(forms, start_pos, vbase, ltbl, fn_gtbl)))):
        return [end_pos, ltbl, fn_gtbl, sdefs1, forms]
    else:
        wr = xa_be_a64_fn_widen_bcond_loop(forms, start_pos, vbase, ltbl, fn_gtbl, None, None)
        if al_truthy(head(wr)):
            return xa_be_a64_fn_layout_fixpoint(tail(wr), start_pos, vbase, gtbl, sdefs)
        else:
            return [end_pos, ltbl, fn_gtbl, sdefs1, forms]

# Encode a `B`/`BL` immediately when its target is already known, else emit a placeholder + `'b26` relocation.
def xa_be_a64_fn_enc_rel_br(base, lbl, pc_vaddr, ltbl, gtbl, widx, acc, rels):
    is_num = numberp(lbl)
    tbl = (ltbl if al_truthy(is_num) else gtbl)
    if (al_truthy(is_num) or (lbl in tbl)):
        w = xa_be_a64_branch_word(base, lbl, pc_vaddr, tbl)
        return cons(cons(xa_pk_u32(w), acc), rels)
    else:
        return cons(cons(xa_pk_u32(0), acc), cons([sym("b26"), widx, lbl, base], rels))

# Encode one laid-out function into packed 32-bit instruction words plus deferred `'b26`/`'adrp2` relocations.
def xa_be_a64_fn_encode_loop(forms, pos, vbase, ltbl, gtbl, acc, rels, widx):
    if (forms is None):
        return [acc, rels, widx]
    else:
        form = head(forms)
        op = head(form)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")):
            return xa_be_a64_fn_encode_loop(tail(forms), pos, vbase, ltbl, gtbl, acc, rels, widx)
        elif al_equal(__xar_case_k, sym("align8")) or al_equal(__xar_case_k, sym("align16")):
            pad = xa_be_a64_align_pad(pos, (16 if al_eq(op, sym("align16")) else 8))
            nw = al_div(pad, 4)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + pad), vbase, ltbl, gtbl, xa_be_a64_push_nop_words(nw, acc), rels, al_wrap((widx + nw)))
        elif al_equal(__xar_case_k, sym("zeros")):
            cnt = nth(1, form)
            nw = (al_div(xa_be_a64_align_up(cnt, 4), 4) if (cnt > 0) else 0)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + al_wrap((nw * 4))), vbase, ltbl, gtbl, xa_be_a64_push_nop_words(nw, acc), rels, al_wrap((widx + nw)))
        elif al_equal(__xar_case_k, sym("adr-lbl")):
            albl = nth(2, form)
            arel = ([sym("adrp2-off"), widx, (xa_be_a64_lookup_lbl(albl, ltbl, None) - vbase), nth(1, form)] if numberp(albl) else [sym("adrp2"), widx, albl, nth(1, form)])
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, cons(xa_pk_u32(0), cons(xa_pk_u32(0), acc)), cons(arel, rels), al_wrap((widx + 2)))
        elif al_equal(__xar_case_k, sym("bcond-far")):
            cc = nth(1, form)
            lbl = nth(2, form)
            c = xa_be_a64_cc_code(cc)
            if (c >= 14):
                pr = xa_be_a64_fn_enc_rel_br(335544320, lbl, (vbase + pos), ltbl, gtbl, widx, acc, rels)
                return xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, cons(xa_pk_u32(3573751839), head(pr)), tail(pr), al_wrap((widx + 2)))
            else:
                inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(cc))
                w0 = xa_be_a64_u32((1409286144 | (al_wrap((2 << 5)) | inv)))
                pr = xa_be_a64_fn_enc_rel_br(335544320, lbl, ((vbase + pos) + 4), ltbl, gtbl, al_wrap((widx + 1)), cons(xa_pk_u32(w0), acc), rels)
                return xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2)))
        elif al_equal(__xar_case_k, sym("cbz-far")) or al_equal(__xar_case_k, sym("cbnz-far")):
            inv_base = (3019898880 if al_eq(op, sym("cbnz-far")) else 3036676096)
            r = xa_be_a64_chk_reg31(nth(1, form), "cbz rt")
            w0 = xa_be_a64_u32((inv_base | (al_wrap((2 << 5)) | r)))
            pr = xa_be_a64_fn_enc_rel_br(335544320, nth(2, form), ((vbase + pos) + 4), ltbl, gtbl, al_wrap((widx + 1)), cons(xa_pk_u32(w0), acc), rels)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2)))
        elif al_equal(__xar_case_k, sym("tbz-far")) or al_equal(__xar_case_k, sym("tbnz-far")):
            inv_base = (905969664 if al_eq(op, sym("tbnz-far")) else 922746880)
            b = xa_be_a64_chk_u(nth(2, form), 63, "tbz bit")
            b5 = (b >> 5)
            b40 = (b & 31)
            r = xa_be_a64_chk_reg31(nth(1, form), "tbz rt")
            w0 = xa_be_a64_u32((inv_base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((2 << 5)) | r)))))
            pr = xa_be_a64_fn_enc_rel_br(335544320, nth(3, form), ((vbase + pos) + 4), ltbl, gtbl, al_wrap((widx + 1)), cons(xa_pk_u32(w0), acc), rels)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + 8), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 2)))
        elif al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bl")):
            base = (335544320 if al_eq(op, sym("b")) else 2483027968)
            pr = xa_be_a64_fn_enc_rel_br(base, nth(1, form), (vbase + pos), ltbl, gtbl, widx, acc, rels)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, head(pr), tail(pr), al_wrap((widx + 1)))
        elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")):
            lbl = nth(2, form)
            tbl = (ltbl if numberp(lbl) else gtbl)
            w = xa_be_a64_inst_word(form, (vbase + pos), tbl)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, cons(xa_pk_u32(w), acc), rels, al_wrap((widx + 1)))
        elif al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
            lbl = nth(3, form)
            tbl = (ltbl if numberp(lbl) else gtbl)
            w = xa_be_a64_inst_word(form, (vbase + pos), tbl)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, cons(xa_pk_u32(w), acc), rels, al_wrap((widx + 1)))
        else:
            w = xa_be_a64_inst_word(form, (vbase + pos), None)
            return xa_be_a64_fn_encode_loop(tail(forms), (pos + 4), vbase, ltbl, gtbl, cons(xa_pk_u32(w), acc), rels, al_wrap((widx + 1)))

# Assemble one function's IR into a streaming chunk (external branch widening, fixpoint layout, and encoding).
def xa_be_a64_stream_add_fn_ir(forms, vbase, sst):
    pos = nth(0, sst)
    gtbl = nth(1, sst)
    acc = nth(2, sst)
    rels = nth(3, sst)
    widx = nth(4, sst)
    sdefs = nth(5, sst)
    fn_str_lbls = xa_be_a64_fn_collect_str_lbls(forms, {})
    pforms = xa_be_a64_fn_widen_ext_br(forms, fn_str_lbls, None)
    lay = xa_be_a64_fn_layout_fixpoint(pforms, pos, vbase, gtbl, sdefs)
    end_pos = nth(0, lay)
    ltbl = nth(1, lay)
    gtbl1 = nth(2, lay)
    sdefs1 = nth(3, lay)
    wforms = nth(4, lay)
    enc = xa_be_a64_fn_encode_loop(wforms, pos, vbase, ltbl, gtbl1, acc, rels, widx)
    return [end_pos, gtbl1, nth(0, enc), nth(1, enc), nth(2, enc), sdefs1]

# Pad a streaming code chunk to 16-byte alignment with NOPs and pack its words into an `i64-vec`.
def xa_be_a64_stream_finish_chunk(sst):
    cpos0 = nth(0, sst)
    acc0 = nth(2, sst)
    cpad = xa_be_a64_align_pad(cpos0, 16)
    nw = al_div(cpad, 4)
    cpos = (cpos0 + cpad)
    acc1 = xa_be_a64_push_nop_words(nw, acc0)
    pvec = list(reverse(acc1))
    rels = reverse(nth(3, sst))
    sdefs = reverse(nth(5, sst))
    return [cpos, pvec, rels, sdefs]

# Shift a chunk's relative string label offsets by its final virtual base address into the global symbol table.
def xa_be_a64_shift_sdefs(sdefs, cvbase, gtbl):
    if (sdefs is None):
        return gtbl
    else:
        ent = head(sdefs)
        nm = head(ent)
        vaddr = (cvbase + tail(ent))
        if (nm in gtbl):
            raise RuntimeError(("Duplicate AArch64 label: " + str(nm)))
        else:
            return xa_be_a64_shift_sdefs(tail(sdefs), cvbase, map_put(gtbl, nm, cons(vaddr, True)))

# Place all parallel-compiled packed code chunks contiguously starting at `code-off` and build the global symbol table.
def xa_be_a64_shift_chunks_loop(chunks, pos, vbase, gtbl, rev_placed):
    if (chunks is None):
        return [pos, gtbl, reverse(rev_placed)]
    else:
        ch = head(chunks)
        cpos = nth(0, ch)
        pvec = nth(1, ch)
        rels = nth(2, ch)
        sdefs = nth(3, ch)
        cvbase = (vbase + pos)
        gtbl1 = xa_be_a64_shift_sdefs(sdefs, cvbase, gtbl)
        return xa_be_a64_shift_chunks_loop(tail(chunks), (pos + cpos), vbase, gtbl1, cons([pvec, rels, cvbase], rev_placed))

# Resolve a chunk's `'b26`, `'adrp2`, and `'adrp2-off` relocations into `(word-idx, patched-u32)` pairs.
def xa_be_a64_resolve_rels_loop(rels, cvbase, tbl3, racc):
    if (rels is None):
        return list(reverse(racc))
    else:
        rel = head(rels)
        kind = nth(0, rel)
        widx = nth(1, rel)
        lbl = nth(2, rel)
        extra = nth(3, rel)
        pc = (cvbase + al_wrap((widx * 4)))
        if al_eq(kind, sym("b26")):
            tgt = xa_be_a64_lookup_lbl(lbl, tbl3, True)
            w = xa_be_a64_branch_delta_word(extra, (tgt - pc), lbl)
            return xa_be_a64_resolve_rels_loop(tail(rels), cvbase, tbl3, cons(xa_pk_u32(w), cons(widx, racc)))
        elif al_eq(kind, sym("adrp2-off")):
            ws = xa_be_a64_adrp_words_addr(extra, (cvbase + lbl), pc)
            return xa_be_a64_resolve_rels_loop(tail(rels), cvbase, tbl3, cons(xa_pk_u32(tail(ws)), cons(al_wrap((widx + 1)), cons(xa_pk_u32(head(ws)), cons(widx, racc)))))
        else:
            ws = xa_be_a64_adrp_words(extra, lbl, pc, tbl3)
            return xa_be_a64_resolve_rels_loop(tail(rels), cvbase, tbl3, cons(xa_pk_u32(tail(ws)), cons(al_wrap((widx + 1)), cons(xa_pk_u32(head(ws)), cons(widx, racc)))))

# Attach each placed code chunk's resolved relocation patch vector for streaming ELF emission.
def xa_be_a64_push_resolved_chunks(placed, tbl3, acc):
    if (placed is None):
        return acc
    else:
        pl = head(placed)
        pvec = nth(0, pl)
        rels = nth(1, pl)
        cvbase = nth(2, pl)
        acc1 = (acc if al_num_eq(al_len(pvec), 0) else cons([pvec, xa_be_a64_resolve_rels_loop(rels, cvbase, tbl3, None)], acc))
        return xa_be_a64_push_resolved_chunks(tail(placed), tbl3, acc1)

# Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a 2-segment static ELF64 image;
# `jit-note-p` adds a third PT_NOTE PHDR carrying the `A64_AIR_JIT_V01` capability note (code then starts at 272).
def xa_be_a64_par_merge_packed_opts(code_chunks, data_forms, bss_size, jit_note_p):
    vbase = 4194304
    code_off = (xa_elf_air_jit_code_off() if al_truthy(jit_note_p) else 176)
    sh = xa_be_a64_shift_chunks_loop(code_chunks, code_off, vbase, {}, None)
    code_end = nth(0, sh)
    tbl1 = nth(1, sh)
    placed = nth(2, sh)
    data_off = xa_be_a64_align_up(code_end, 65536)
    data_vaddr = (vbase + data_off)
    dlay = xa_be_a64_layout_loop(data_forms, 0, data_vaddr, None, tbl1)
    data_sz = head(dlay)
    tbl2 = tail(dlay)
    bss_pad = xa_be_a64_align_pad(data_sz, 8)
    bss_vaddr = ((data_vaddr + data_sz) + bss_pad)
    tbl3 = map_put(tbl2, "xa_bss_base", cons(bss_vaddr, None))
    entry = xa_be_a64_lookup_lbl("_start", tbl3, True)
    dmemsz = ((data_sz + bss_pad) + bss_size)
    r0 = xa_be_a64_push_ehdr(entry, (3 if al_truthy(jit_note_p) else 2), None)
    r1 = xa_be_a64_push_phdr(5, 0, vbase, code_end, code_end, 65536, r0)
    r2 = xa_be_a64_push_phdr(6, data_off, data_vaddr, data_sz, dmemsz, 65536, r1)
    r2b = (xa_push_air_jit_note_raw(vbase, ("A64_AIR_" + "JIT_V01"), r2) if al_truthy(jit_note_p) else r2)
    r3 = xa_be_a64_push_resolved_chunks(placed, tbl3, r2b)
    gap = (data_off - code_end)
    r4 = xa_push_zeros_raw(gap, r3)
    r5 = xa_be_a64_encode_loop(data_forms, 0, data_vaddr, tbl3, r4)
    tot_bytes = (data_off + data_sz)
    return cons(tot_bytes, reverse(r5))

# Link parallel-assembled AArch64 packed code chunks, data forms, and BSS into a plain 2-PHDR static ELF64 image.
def xa_be_a64_par_merge_packed(code_chunks, data_forms, bss_size):
    return xa_be_a64_par_merge_packed_opts(code_chunks, data_forms, bss_size, None)

# Single-segment compatibility wrapper (for origin/arm64-style form lists)
# Translate legacy/origin-style AArch64 mnemonic aliases (`label`, `adr`, `ldr`, `add`, etc.) to internal IR forms.
def xa_be_a64_norm_raw_form(f):
    op = head(f)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("label")):
        return [sym("lbl"), nth(1, f)]
    elif al_equal(__xar_case_k, sym("adr")):
        return [sym("adr-lbl"), nth(1, f), nth(2, f)]
    elif al_equal(__xar_case_k, sym("adr-far")):
        return [sym("adr-lbl"), nth(1, f), nth(2, f)]
    elif al_equal(__xar_case_k, sym("u64-address")):
        return [sym("u64-lbl"), nth(1, f), nth(2, f)]
    elif al_equal(__xar_case_k, sym("cmp")):
        return [sym("cmp-r"), nth(1, f), nth(2, f)]
    elif al_equal(__xar_case_k, sym("add")):
        return [sym("add-r"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("adds")):
        return [sym("adds-r"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("sub")):
        return [sym("sub-r"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("and")):
        return [sym("and-r"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("orr")):
        return [sym("orr-r"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("eor")):
        return [sym("eor-r"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("ldr")):
        return [sym("ldr-x"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("str")):
        return [sym("str-x"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("ldrb")):
        return [sym("ldr-b"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("strb")):
        return [sym("str-b"), nth(1, f), nth(2, f), nth(3, f)]
    elif al_equal(__xar_case_k, sym("movz")):
        return [sym("movz"), nth(1, f), nth(2, f), 0]
    elif al_equal(__xar_case_k, sym("movk")):
        return [sym("movk"), nth(1, f), nth(2, f), al_div(nth(3, f), 16)]
    else:
        return f

# Normalize a list of legacy raw AArch64 assembly forms.
def xa_be_a64_norm_raw_forms(fs, acc):
    if (fs is None):
        return reverse(acc)
    else:
        return xa_be_a64_norm_raw_forms(tail(fs), cons(xa_be_a64_norm_raw_form(head(fs)), acc))

# Emit a minimal single-segment (RX) Linux AArch64 ELF64 binary from raw assembly forms (compatibility/tests).
def xa_be_a64_emit_raw_elf(forms):
    return xa_be_a64_emit_raw_elf_nfs(xa_be_a64_norm_raw_forms(forms, None))

# Emit the single-segment raw ELF of already-normalized (internal-mnemonic) forms.
def xa_be_a64_emit_raw_elf_nfs(nfs):
    vbase = 4194304
    code_off = 120
    cinfo = xa_be_a64_layout_code_fixpoint(nfs, code_off, vbase)
    sz = nth(0, cinfo)
    lbls = nth(1, cinfo)
    wforms = nth(2, cinfo)
    entry = xa_be_a64_lookup_lbl("_start", lbls, True)
    __th_1 = None
    __th_2 = xa_be_a64_push_ehdr(entry, 1, __th_1)
    __th_3 = xa_be_a64_push_phdr(5, 0, vbase, sz, sz, 65536, __th_2)
    __th_4 = xa_be_a64_encode_loop(wforms, code_off, vbase, lbls, __th_3)
    __th_5 = reverse(__th_4)
    return cons(sz, __th_5)

# Test support for tests/run_air_m5a_selftest.aln: compile the privileged `(air-module ...)` form that heads `forms`
# (full RA, or the fast RA after a leading `(fast-ra)` form) and emit a raw ELF of the remaining raw driver forms
# (which define `_start`) followed by the compiled code, which skips the legacy raw-form normalization (its
# `movz`/`movk` operands are already internal). Raises on a parse or compile error.
def xa_be_a64_emit_air_raw_elf(forms):
    fast_p = al_equal(head(forms), [sym("fast-ra")])
    fs = (tail(forms) if al_truthy(fast_p) else forms)
    pr = xa_air_parse_mod(head(fs))
    cr = (xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), fast_p, True) if al_truthy(head(pr)) else xa_air_err(("parse: " + str(tail(pr)))))
    if al_truthy(xa_air_err_p(cr)):
        raise RuntimeError(("xa-be-a64-emit-air-raw-elf: " + str(tail(cr))))
    else:
        return xa_be_a64_emit_raw_elf_nfs(xa_append_fast(xa_be_a64_norm_raw_forms(tail(fs), None), xa_be_a64_neon_cat_irs(nth(0, tail(cr)), None)))

# Return the 38 caller-saved AArch64 registers (x0..x15, d0..d7, d16..d29) clobbered across calls.
def xa_be_a64_c_clobbers() -> XaBeA64StrList:
    return ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "d16", "d17", "d18", "d19", "d20", "d21", "d22", "d23", "d24", "d25", "d26", "d27", "d28", "d29"]

# Identify runtime functions using the variadic `(x0=argc, x1=argv_ptr)` ABI rather than fixed arg regs.
def xa_be_a64_rt_variadic_p(rt_name: str) -> bool:
    return (al_equal(rt_name, "rt_b_vec") or (al_equal(rt_name, "rt_b_list") or (al_equal(rt_name, "rt_b_append") or (al_equal(rt_name, "rt_b_string_append") or (al_equal(rt_name, "rt_b_print") or (al_equal(rt_name, "rt_b_print_err") or (al_equal(rt_name, "rt_b_funcall") or (al_equal(rt_name, "rt_b_apply") or (al_equal(rt_name, "rt_b_error") or (al_equal(rt_name, "rt_b_add") or (al_equal(rt_name, "rt_b_sub") or (al_equal(rt_name, "rt_b_mul") or (al_equal(rt_name, "rt_b_fx_sub_v") or (al_equal(rt_name, "rt_b_xa_jit_sandbox") or (al_equal(rt_name, "rt_b_xa_jit_sandbox_stats") or al_equal(rt_name, "rt_b_xa_jit_sandbox_isolated"))))))))))))))))

# Whitelist runtime helpers proven not to allocate or trigger GC so call.rt sites need no safepoint.
def xa_be_a64_rt_nogc_p(rt_name: str) -> bool:
    return (al_equal(rt_name, "rt_b_fx_add") or (al_equal(rt_name, "rt_b_fx_sub") or (al_equal(rt_name, "rt_b_fx_mul") or (al_equal(rt_name, "rt_b_fx_div") or (al_equal(rt_name, "rt_b_fx_mod") or (al_equal(rt_name, "rt_b_fx_lt") or (al_equal(rt_name, "rt_b_fx_gt") or (al_equal(rt_name, "rt_b_fx_le") or (al_equal(rt_name, "rt_b_fx_ge") or (al_equal(rt_name, "rt_b_fx_eq") or (al_equal(rt_name, "rt_b_fxand") or (al_equal(rt_name, "rt_b_fxor") or (al_equal(rt_name, "rt_b_fxxor") or (al_equal(rt_name, "rt_b_fxshl") or (al_equal(rt_name, "rt_b_fxshr") or (al_equal(rt_name, "rt_b_fx_sub_v") or (al_equal(rt_name, "rt_b_null") or (al_equal(rt_name, "rt_b_not") or (al_equal(rt_name, "rt_b_pairp") or (al_equal(rt_name, "rt_b_symbolp") or (al_equal(rt_name, "rt_b_stringp") or (al_equal(rt_name, "rt_b_numberp") or (al_equal(rt_name, "rt_b_functionp") or (al_equal(rt_name, "rt_b_vecp") or (al_equal(rt_name, "rt_b_mapp") or (al_equal(rt_name, "rt_b_pidp") or (al_equal(rt_name, "rt_b_slicep") or (al_equal(rt_name, "rt_b_futurep") or (al_equal(rt_name, "rt_b_f64p") or (al_equal(rt_name, "rt_b_f64_vecp") or (al_equal(rt_name, "rt_b_i64_vecp") or (al_equal(rt_name, "rt_b_f32_vecp") or (al_equal(rt_name, "rt_b_i32_vecp") or (al_equal(rt_name, "rt_b_u8_vecp") or (al_equal(rt_name, "rt_b_eq") or (al_equal(rt_name, "rt_b_equal") or (al_equal(rt_name, "rt_equal_bool") or (al_equal(rt_name, "rt_cmp") or (al_equal(rt_name, "rt_cmp_i") or (al_equal(rt_name, "rt_b_len") or (al_equal(rt_name, "rt_b_length") or (al_equal(rt_name, "rt_b_vec_len") or (al_equal(rt_name, "rt_b_string_length") or (al_equal(rt_name, "rt_b_slice_len") or (al_equal(rt_name, "rt_b_map_len") or (al_equal(rt_name, "rt_b_f64_vec_len") or (al_equal(rt_name, "rt_b_i64_vec_len") or (al_equal(rt_name, "rt_b_f32_vec_len") or (al_equal(rt_name, "rt_b_i32_vec_len") or (al_equal(rt_name, "rt_b_u8_vec_len") or (al_equal(rt_name, "rt_b_char_code") or (al_equal(rt_name, "rt_b_char_code_at") or (al_equal(rt_name, "rt_b_string_eq_at") or (al_equal(rt_name, "rt_b_string_find") or (al_equal(rt_name, "rt_b_f64_lt") or (al_equal(rt_name, "rt_b_f64_gt") or (al_equal(rt_name, "rt_b_f64_eq") or (al_equal(rt_name, "rt_b_i32_vec_ref") or (al_equal(rt_name, "rt_b_u8_vec_ref") or (al_equal(rt_name, "rt_b_u8_vec_find") or (al_equal(rt_name, "rt_b_u8_vec_sum") or (al_equal(rt_name, "rt_b_slice_ref") or (al_equal(rt_name, "rt_b_slice_eq") or (al_equal(rt_name, "rt_slice_chk") or (al_equal(rt_name, "rt_map_get_str_range") or (al_equal(rt_name, "rt_str_range_eq") or (al_equal(rt_name, "rt_b_map_has") or (al_equal(rt_name, "rt_b_map_get") or (al_equal(rt_name, "rt_b_map_get_raw") or (al_equal(rt_name, "rt_b_map_has_raw") or (al_equal(rt_name, "rt_b_map_get_sym_raw") or (al_equal(rt_name, "rt_b_map_has_sym_raw") or (al_equal(rt_name, "rt_b_bytes_byte") or (al_equal(rt_name, "rt_b_bytes_u32_at") or (al_equal(rt_name, "rt_b_bytes_find_byte") or (al_equal(rt_name, "rt_b_bytes_skip_ws") or (al_equal(rt_name, "rt_b_unix_close") or (al_equal(rt_name, "rt_rem_slot") or (al_equal(rt_name, "rt_arena_enter") or (al_equal(rt_name, "rt_arena_exit_mv") or (al_equal(rt_name, "rt_arena_unwind_to") or (al_equal(rt_name, "rt_arena_unwind_to_depth") or (al_equal(rt_name, "rt_f64_unbox") or (al_equal(rt_name, "rt_val_to_i64") or (al_equal(rt_name, "rt_val_to_raw_i64") or (al_equal(rt_name, "rt_b_recv_stash_take") or (al_equal(rt_name, "rt_b_recv_stash_put") or (al_equal(rt_name, "rt_b_recv_deadline") or (al_equal(rt_name, "rt_b_lt") or (al_equal(rt_name, "rt_b_gt") or (al_equal(rt_name, "rt_b_le") or (al_equal(rt_name, "rt_b_ge") or (al_equal(rt_name, "rt_b_num_eq") or (al_equal(rt_name, "rt_b_nth") or (al_equal(rt_name, "rt_f64_both") or (al_equal(rt_name, "rt_big_cmp_abs") or (al_equal(rt_name, "rt_el_core") or (al_equal(rt_name, "rt_ryu_ent_mv") or (al_equal(rt_name, "rt_ryu_format") or al_equal(rt_name, "rt_sha256_blocks_shani"))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))

# Lookup table for 0- and 1-argument fixed-arity AArch64 runtime helpers (delegates >=2 to -2).
def xa_be_a64_rt_fixed_arity_1(rt_name):
    if (al_equal(rt_name, "rt_b_make_map") or al_equal(rt_name, "rt_b_read_line") or al_equal(rt_name, "rt_b_cli_args") or al_equal(rt_name, "rt_b_sys_argv") or al_equal(rt_name, "rt_b_sys_time_ns") or al_equal(rt_name, "rt_b_sys_getcwd") or al_equal(rt_name, "rt_b_self") or al_equal(rt_name, "rt_b_recv") or al_equal(rt_name, "rt_b_recv_stash_take") or al_equal(rt_name, "rt_arena_enter") or al_equal(rt_name, "rt_arena_exit_mv")):
        return 0
    elif (al_equal(rt_name, "rt_b_car") or al_equal(rt_name, "rt_b_cdr") or al_equal(rt_name, "rt_b_cadr") or al_equal(rt_name, "rt_b_cddr") or al_equal(rt_name, "rt_b_caar") or al_equal(rt_name, "rt_b_cdar") or al_equal(rt_name, "rt_b_null") or al_equal(rt_name, "rt_b_not") or al_equal(rt_name, "rt_b_pairp") or al_equal(rt_name, "rt_b_symbolp") or al_equal(rt_name, "rt_b_stringp") or al_equal(rt_name, "rt_b_numberp") or al_equal(rt_name, "rt_b_functionp") or al_equal(rt_name, "rt_b_vecp") or al_equal(rt_name, "rt_b_mapp") or al_equal(rt_name, "rt_b_pidp") or al_equal(rt_name, "rt_b_slicep") or al_equal(rt_name, "rt_b_futurep") or al_equal(rt_name, "rt_b_f64p") or al_equal(rt_name, "rt_b_f64_vecp") or al_equal(rt_name, "rt_b_i64_vecp") or al_equal(rt_name, "rt_b_f32_vecp") or al_equal(rt_name, "rt_b_i32_vecp") or al_equal(rt_name, "rt_b_u8_vecp") or al_equal(rt_name, "rt_b_len") or al_equal(rt_name, "rt_b_length") or al_equal(rt_name, "rt_b_vec_len") or al_equal(rt_name, "rt_b_string_length") or al_equal(rt_name, "rt_b_slice_len") or al_equal(rt_name, "rt_b_map_len") or al_equal(rt_name, "rt_b_map_keys") or al_equal(rt_name, "rt_b_map_from_pairs") or al_equal(rt_name, "rt_b_reverse") or al_equal(rt_name, "rt_b_str") or al_equal(rt_name, "rt_b_sym") or al_equal(rt_name, "rt_b_int") or al_equal(rt_name, "rt_b_char_code") or al_equal(rt_name, "rt_b_string_downcase") or al_equal(rt_name, "rt_b_string_to_symbol") or al_equal(rt_name, "rt_b_symbol_to_string") or al_equal(rt_name, "rt_b_string_to_number") or al_equal(rt_name, "rt_b_number_to_string") or al_equal(rt_name, "rt_b_f64") or al_equal(rt_name, "rt_b_f64_to_int") or al_equal(rt_name, "rt_b_f64_to_str") or al_equal(rt_name, "rt_f64_to_str_raw") or al_equal(rt_name, "rt_b_f64_sqrt") or al_equal(rt_name, "rt_b_format_sexp") or al_equal(rt_name, "rt_b_format_program") or al_equal(rt_name, "rt_b_parse_lisp") or al_equal(rt_name, "rt_b_sha256") or al_equal(rt_name, "rt_b_read_file") or al_equal(rt_name, "rt_b_mmap_file") or al_equal(rt_name, "rt_b_write_stdout") or al_equal(rt_name, "rt_b_sys_stat") or al_equal(rt_name, "rt_b_sys_lstat") or al_equal(rt_name, "rt_b_sys_readlink") or al_equal(rt_name, "rt_b_sys_mkdir") or al_equal(rt_name, "rt_b_sys_unlink") or al_equal(rt_name, "rt_b_sys_readdir") or al_equal(rt_name, "rt_b_xa_try") or al_equal(rt_name, "rt_b_force") or al_equal(rt_name, "rt_b_future") or al_equal(rt_name, "rt_b_par_run") or al_equal(rt_name, "rt_b_monitor") or al_equal(rt_name, "rt_b_recv_timeout") or al_equal(rt_name, "rt_b_recv_deadline") or al_equal(rt_name, "rt_b_recv_mbox_raw") or al_equal(rt_name, "rt_b_recv_stash_put") or al_equal(rt_name, "rt_b_unix_listen") or al_equal(rt_name, "rt_b_unix_accept") or al_equal(rt_name, "rt_b_unix_connect") or al_equal(rt_name, "rt_b_unix_read_line") or al_equal(rt_name, "rt_b_unix_close") or al_equal(rt_name, "rt_b_proc_spawn") or al_equal(rt_name, "rt_b_proc_read_line") or al_equal(rt_name, "rt_b_proc_wait") or al_equal(rt_name, "rt_b_bytes_byte") or al_equal(rt_name, "rt_b_bytes_u32") or al_equal(rt_name, "rt_b_bytes_u64") or al_equal(rt_name, "rt_b_bytes_concat") or al_equal(rt_name, "rt_b_slice_to_string") or al_equal(rt_name, "rt_b_slice_to_symbol") or al_equal(rt_name, "rt_b_f64_vec_from_list") or al_equal(rt_name, "rt_b_f64_vec_len") or al_equal(rt_name, "rt_b_f64_vec_sum") or al_equal(rt_name, "rt_b_i64_vec_from_list") or al_equal(rt_name, "rt_b_i64_vec_len") or al_equal(rt_name, "rt_b_i64_vec_sum") or al_equal(rt_name, "rt_b_f32_vec_from_list") or al_equal(rt_name, "rt_b_f32_vec_len") or al_equal(rt_name, "rt_b_f32_vec_sum") or al_equal(rt_name, "rt_b_i32_vec_from_list") or al_equal(rt_name, "rt_b_i32_vec_len") or al_equal(rt_name, "rt_b_i32_vec_sum") or al_equal(rt_name, "rt_b_u8_vec_from_list") or al_equal(rt_name, "rt_b_u8_vec_len") or al_equal(rt_name, "rt_b_u8_vec_sum") or al_equal(rt_name, "rt_alloc") or al_equal(rt_name, "rt_neg") or al_equal(rt_name, "rt_arena_exit") or al_equal(rt_name, "rt_f64_unbox") or al_equal(rt_name, "rt_f64_box") or al_equal(rt_name, "rt_f64_box_slow") or al_equal(rt_name, "rt_val_to_i64") or al_equal(rt_name, "rt_val_to_raw_i64") or al_equal(rt_name, "rt_i64_to_val") or al_equal(rt_name, "rt_u64_to_val") or al_equal(rt_name, "rt_fbip_reverse") or al_equal(rt_name, "rt_sb_longjmp") or al_equal(rt_name, "rt_unwind_return")):
        return 1
    else:
        return xa_be_a64_rt_fixed_arity_2(rt_name)

# Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity AArch64 runtime helpers, or -1 if unknown.
def xa_be_a64_rt_fixed_arity_2(rt_name):
    if (al_equal(rt_name, "rt_b_cons") or al_equal(rt_name, "rt_b_eq") or al_equal(rt_name, "rt_b_equal") or al_equal(rt_name, "rt_b_at") or al_equal(rt_name, "rt_b_nth") or al_equal(rt_name, "rt_b_elt") or al_equal(rt_name, "rt_b_assoc") or al_equal(rt_name, "rt_b_member") or al_equal(rt_name, "rt_b_vec_ref") or al_equal(rt_name, "rt_b_map_get") or al_equal(rt_name, "rt_b_map_has") or al_equal(rt_name, "rt_b_map_del") or al_equal(rt_name, "rt_b_map_get_raw") or al_equal(rt_name, "rt_b_map_has_raw") or al_equal(rt_name, "rt_b_map_get_sym_raw") or al_equal(rt_name, "rt_b_map_has_sym_raw") or al_equal(rt_name, "rt_b_map_merge") or al_equal(rt_name, "rt_b_char_code_at") or al_equal(rt_name, "rt_b_string_ref") or al_equal(rt_name, "rt_b_string_join") or al_equal(rt_name, "rt_b_write_file") or al_equal(rt_name, "rt_b_append_file") or al_equal(rt_name, "rt_b_write_elf_raw") or al_equal(rt_name, "rt_b_make_pid") or al_equal(rt_name, "rt_b_spawn") or al_equal(rt_name, "rt_b_send") or al_equal(rt_name, "rt_b_node_listen") or al_equal(rt_name, "rt_b_pmap") or al_equal(rt_name, "rt_b_pmap_vec") or al_equal(rt_name, "rt_b_sys_rename") or al_equal(rt_name, "rt_b_sys_exec") or al_equal(rt_name, "rt_b_proc_write") or al_equal(rt_name, "rt_b_unix_write") or al_equal(rt_name, "rt_b_slice_ref") or al_equal(rt_name, "rt_b_slice_eq") or al_equal(rt_name, "rt_b_hmac_sha256") or al_equal(rt_name, "rt_b_bytes_u32_at") or al_equal(rt_name, "rt_b_bytes_u64_at") or al_equal(rt_name, "rt_b_bytes_i64_at") or al_equal(rt_name, "rt_b_bytes_skip_ws") or al_equal(rt_name, "rt_b_bytes_scan_atom") or al_equal(rt_name, "rt_b_fx_add") or al_equal(rt_name, "rt_b_fx_sub") or al_equal(rt_name, "rt_b_fx_mul") or al_equal(rt_name, "rt_b_fx_div") or al_equal(rt_name, "rt_b_fx_mod") or al_equal(rt_name, "rt_b_fx_lt") or al_equal(rt_name, "rt_b_fx_gt") or al_equal(rt_name, "rt_b_fx_le") or al_equal(rt_name, "rt_b_fx_ge") or al_equal(rt_name, "rt_b_fx_eq") or al_equal(rt_name, "rt_b_fxand") or al_equal(rt_name, "rt_b_fxor") or al_equal(rt_name, "rt_b_fxxor") or al_equal(rt_name, "rt_b_fxshl") or al_equal(rt_name, "rt_b_fxshr") or al_equal(rt_name, "rt_b_lt") or al_equal(rt_name, "rt_b_gt") or al_equal(rt_name, "rt_b_le") or al_equal(rt_name, "rt_b_ge") or al_equal(rt_name, "rt_b_num_eq") or al_equal(rt_name, "rt_b_f64_add") or al_equal(rt_name, "rt_b_f64_sub") or al_equal(rt_name, "rt_b_f64_mul") or al_equal(rt_name, "rt_b_f64_div") or al_equal(rt_name, "rt_b_f64_lt") or al_equal(rt_name, "rt_b_f64_gt") or al_equal(rt_name, "rt_b_f64_eq") or al_equal(rt_name, "rt_b_f64_vec_ref") or al_equal(rt_name, "rt_b_f64_vec_dot") or al_equal(rt_name, "rt_b_f64_vec_add") or al_equal(rt_name, "rt_b_f64_vec_mul") or al_equal(rt_name, "rt_b_f64_vec_scale") or al_equal(rt_name, "rt_b_i64_vec_make") or al_equal(rt_name, "rt_b_i64_vec_ref") or al_equal(rt_name, "rt_b_f32_vec_make") or al_equal(rt_name, "rt_b_f32_vec_ref") or al_equal(rt_name, "rt_b_f32_vec_dot") or al_equal(rt_name, "rt_b_f32_vec_add") or al_equal(rt_name, "rt_b_f32_vec_scale") or al_equal(rt_name, "rt_b_i32_vec_make") or al_equal(rt_name, "rt_b_i32_vec_ref") or al_equal(rt_name, "rt_b_i32_vec_add") or al_equal(rt_name, "rt_b_i32_vec_dot") or al_equal(rt_name, "rt_b_u8_vec_make") or al_equal(rt_name, "rt_b_u8_vec_ref") or al_equal(rt_name, "rt_vref_f64s") or al_equal(rt_name, "rt_vref_i64s") or al_equal(rt_name, "rt_cstr_to_num") or al_equal(rt_name, "rt_call_clo_vec") or al_equal(rt_name, "rt_add2") or al_equal(rt_name, "rt_sub2") or al_equal(rt_name, "rt_mul2") or al_equal(rt_name, "rt_div2") or al_equal(rt_name, "rt_mod2") or al_equal(rt_name, "rt_cmp") or al_equal(rt_name, "rt_cmp_i") or al_equal(rt_name, "rt_equal_bool") or al_equal(rt_name, "rt_str_append2") or al_equal(rt_name, "rt_rem_slot") or al_equal(rt_name, "rt_arena_unwind_to") or al_equal(rt_name, "rt_arena_unwind_to_depth")):
        return 2
    elif (al_equal(rt_name, "rt_b_vec_set") or al_equal(rt_name, "rt_b_map_put") or al_equal(rt_name, "rt_b_put") or al_equal(rt_name, "rt_b_substring") or al_equal(rt_name, "rt_b_string_eq_at") or al_equal(rt_name, "rt_b_string_find") or al_equal(rt_name, "rt_b_slice") or al_equal(rt_name, "rt_b_node_connect") or al_equal(rt_name, "rt_b_xa_jit_call") or al_equal(rt_name, "rt_b_bytes_patch_u32") or al_equal(rt_name, "rt_b_bytes_write_file") or al_equal(rt_name, "rt_b_bytes_find_byte") or al_equal(rt_name, "rt_b_unix_read_line_bounded") or al_equal(rt_name, "rt_b_unix_write_bounded") or al_equal(rt_name, "rt_b_f64_vec_axpy") or al_equal(rt_name, "rt_b_f64_vec_set") or al_equal(rt_name, "rt_b_i64_vec_set") or al_equal(rt_name, "rt_b_f32_vec_set") or al_equal(rt_name, "rt_b_i32_vec_set") or al_equal(rt_name, "rt_b_u8_vec_set") or al_equal(rt_name, "rt_b_u8_vec_find") or al_equal(rt_name, "rt_call_clo") or al_equal(rt_name, "rt_fbip_vec_set") or al_equal(rt_name, "rt_fbip_map_put") or al_equal(rt_name, "rt_slice_chk") or al_equal(rt_name, "rt_str_range_to_str") or al_equal(rt_name, "rt_str_range_to_sym") or al_equal(rt_name, "rt_ryu_format") or al_equal(rt_name, "rt_sha256_blocks_shani")):
        return 3
    elif (al_equal(rt_name, "rt_b_pfold") or al_equal(rt_name, "rt_alloc_clo") or al_equal(rt_name, "rt_map_get_str_range") or al_equal(rt_name, "rt_str_range_eq") or al_equal(rt_name, "rt_clone_thread")):
        return 4
    elif al_equal(rt_name, "rt_jit_invoke_tramp"):
        return 7
    else:
        return -1

# Build the AArch64 runtime ABI descriptor `(name arity variadic-p gc-p clobbers kind)`.
def xa_be_a64_rt_abi(rt_name):
    var_p = xa_be_a64_rt_variadic_p(rt_name)
    arity = (-1 if al_truthy(var_p) else xa_be_a64_rt_fixed_arity_1(rt_name))
    gc_p = al_bool((not al_truthy(xa_be_a64_rt_nogc_p(rt_name))))
    clobs = xa_be_a64_c_clobbers()
    kind = (sym("variadic") if al_truthy(var_p) else sym("fixed"))
    return [rt_name, arity, var_p, gc_p, clobs, kind]

# Map an AArch64 GPR name (`"x0"`..`"x30"`, `"sp"`) to register number 0..31, or -1.
def xa_be_a64_gpr_id(rname):
    if (not stringp(rname)):
        return -1
    else:
        n = al_len(rname)
        if al_num_eq(n, 2):
            c0 = al_at(rname, 0)
            c1 = al_at(rname, 1)
            if (al_num_eq(c0, 120) and (c1 >= 48) and (c1 <= 57)):
                return al_wrap((c1 - 48))
            elif (al_num_eq(c0, 115) and al_num_eq(c1, 112)):
                return 31
            else:
                return -1
        elif (al_num_eq(n, 3) and al_num_eq(al_at(rname, 0), 120)):
            c1 = al_at(rname, 1)
            c2 = al_at(rname, 2)
            if (al_num_eq(c1, 49) and (c2 >= 48) and (c2 <= 57)):
                return al_wrap((10 + al_wrap((c2 - 48))))
            elif (al_num_eq(c1, 50) and (c2 >= 48) and (c2 <= 57)):
                return al_wrap((20 + al_wrap((c2 - 48))))
            elif (al_num_eq(c1, 51) and al_num_eq(c2, 48)):
                return 30
            else:
                return -1
        else:
            return -1

# Map an AArch64 FP/SIMD register name (`"d0"`..`"d31"`) to register number 0..31, or -1.
def xa_be_a64_fpr_id(rname):
    if (not stringp(rname)):
        return -1
    else:
        n = al_len(rname)
        if (al_num_eq(n, 2) and al_num_eq(al_at(rname, 0), 100)):
            c1 = al_at(rname, 1)
            if ((c1 >= 48) and (c1 <= 57)):
                return al_wrap((c1 - 48))
            else:
                return -1
        elif (al_num_eq(n, 3) and al_num_eq(al_at(rname, 0), 100)):
            c1 = al_at(rname, 1)
            c2 = al_at(rname, 2)
            if (al_num_eq(c1, 49) and (c2 >= 48) and (c2 <= 57)):
                return al_wrap((10 + al_wrap((c2 - 48))))
            elif (al_num_eq(c1, 50) and (c2 >= 48) and (c2 <= 57)):
                return al_wrap((20 + al_wrap((c2 - 48))))
            elif (al_num_eq(c1, 51) and (al_num_eq(c2, 48) or al_num_eq(c2, 49))):
                return al_wrap((30 + al_wrap((c2 - 48))))
            else:
                return -1
        else:
            return -1

# Frame descriptor (26-element vector, indices 0..25):
# (vec 'a64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
#      stage-start saved-roots saved-raw-offs saved-rawsave-offs saved-fpsave-offs
#      raw-off-map tmp0-off tmp1-off tmp2-off tmp3-off total-below vrep-m has-simd live-m
#      prof-fid prof-off alloca-base alloca-map pos-after-prof xloc-map)
# Frame accessor: whether the prologue writes a GC-scanned slot count at `[x29 - 8]`.
def xa_be_a64_fr_counted_p(fr):
    return al_at(fr, 1)

# Frame accessor: whether the leaf function omits `stp x29, x30` and stack frame allocation.
def xa_be_a64_fr_frameless_p(fr):
    return al_at(fr, 2)

# Frame accessor: number of RA-allocated GC spill slots plus saved callee-root slots.
def xa_be_a64_fr_n_gc_ra(fr):
    return al_at(fr, 3)

# Frame accessor: peak GC-rooted staging slots needed for variadic/closure calls, closures, or arena exits.
def xa_be_a64_fr_max_stage(fr):
    return al_at(fr, 4)

# Frame accessor: total GC-scanned slots below `[x29 - 8]`, padded so `(1 + n-tot)` is even for 16B alignment.
def xa_be_a64_fr_n_tot(fr):
    return al_at(fr, 5)

# Frame accessor: starting GC-slot index of the reusable call/closure staging area.
def xa_be_a64_fr_stage_start(fr):
    return al_at(fr, 6)

# Frame accessor: callee-saved GC-root GPR names (`x19..x22`) preserved by this function.
def xa_be_a64_fr_saved_roots(fr):
    return al_at(fr, 7)

# Frame accessor: `(reg . fp-off)` save offsets for callee-saved root GPRs in uncounted frames.
def xa_be_a64_fr_saved_raw_offs(fr):
    return al_at(fr, 8)

# Frame accessor: `(reg . fp-off)` save offsets for raw callee-saved GPRs (`x23..x25`).
def xa_be_a64_fr_saved_rawsave(fr):
    return al_at(fr, 9)

# Frame accessor: `(reg . fp-off)` save offsets for callee-saved FP registers (`d8..d15`).
def xa_be_a64_fr_saved_fpsave(fr):
    return al_at(fr, 10)

# Frame accessor: map from RA raw/SIMD spill slot index to negative `x29` byte offset.
def xa_be_a64_fr_raw_map(fr):
    return al_at(fr, 11)

# Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp0.
def xa_be_a64_fr_tmp0(fr):
    return al_at(fr, 12)

# Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp1.
def xa_be_a64_fr_tmp1(fr):
    return al_at(fr, 13)

# Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp2.
def xa_be_a64_fr_tmp2(fr):
    return al_at(fr, 14)

# Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp3.
def xa_be_a64_fr_tmp3(fr):
    return al_at(fr, 15)

# Frame accessor: total 16B-aligned bytes subtracted from `sp` below saved `(x29, x30)`.
def xa_be_a64_fr_tot_below(fr):
    return al_at(fr, 16)

# Frame accessor: map from vreg id to normalized representation (`"val"`, `"f64"`, `"simd"`, etc.).
def xa_be_a64_fr_vrep_m(fr):
    return al_at(fr, 17)

# Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte Q-register saves/moves.
def xa_be_a64_fr_has_simd(fr):
    return al_at(fr, 18)

# Frame accessor: lookup set of live vreg ids used to elide stores to dead parameters/destinations.
def xa_be_a64_fr_live_m(fr):
    return al_at(fr, 19)

# Frame accessor: profiler function id from `(prof-fid N)`, or nil when unprofiled.
def xa_be_a64_fr_prof_fid(fr):
    return al_at(fr, 20)

# Frame accessor: negative `x29` offset of the 8-byte `CNTVCT_EL0` entry timestamp slot.
def xa_be_a64_fr_prof_off(fr):
    return al_at(fr, 21)

# Frame accessor: lowest negative `x29` offset anchoring `l.alloca` raw stack buffers.
def xa_be_a64_fr_alloca_base(fr):
    return al_at(fr, 22)

# Frame accessor: map from `l.alloca` destination vreg name to offset relative to `alloca-base`.
def xa_be_a64_fr_alloca_map(fr):
    return al_at(fr, 23)

# Frame accessor: byte offset below `x29` immediately after spills and optional profiler slot.
def xa_be_a64_fr_pos_after_prof(fr):
    return al_at(fr, 24)

# Frame accessor: pre-resolved `vname -> xloc` operand map built once per function.
def xa_be_a64_fr_xloc_map(fr):
    return al_at(fr, 25)

# Test whether an AIR attribute list has a truthy flag (bare attribute or `(key val)`).
def xa_be_a64_attr_flag_p(attrs, key):
    h = xa_air_v_get_attr(attrs, key)
    if (h is None):
        return xa_air_v_has_attr_p(attrs, key)
    else:
        return al_bool((not (tail(h) is None)))

# Validate that all switch arms have fixnum-sized integer keys and compute their `[min, max]` range.
def xa_be_a64_switch_jtbl_scan(arms, mn, mx, n):
    if (arms is None):
        return [n, mn, mx]
    else:
        key = xa_air_v_op_arg1(head(arms))
        if ((not numberp(key)) or f64p(key) or (not al_truthy(xa_be_a64_fixnum_fits(key)))):
            return None
        else:
            nmn = (key if ((mn is None) or (key < mn)) else mn)
            nmx = (key if ((mx is None) or (key > mx)) else mx)
            return xa_be_a64_switch_jtbl_scan(tail(arms), nmn, nmx, al_wrap((n + 1)))

# Check if a switch qualifies for dense jump-table dispatch (>=4 integer arms, span <= 256, dense)
# and return its jump-table metadata.
def xa_be_a64_switch_jtbl_info(args, valtbl):
    if (not pairp(args)):
        return None
    else:
        op_scrut = head(args)
        sty = xa_air_v_op_type(op_scrut, valtbl)
        scrut_val_p = xa_air_v_type_is_p(sty, "val")
        rev_rest = reverse(tail(args))
        def_bref = head(rev_rest)
        arms = reverse(tail(rev_rest))
        sc = xa_be_a64_switch_jtbl_scan(arms, None, None, 0)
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

# Find the maximum raw spill slot index across allocated vregs and mark which indices are 16B SIMD slots.
def xa_be_a64_scan_raw_slots(vregs, i, n, loc_map, simd_m, max_idx):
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
            return xa_be_a64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, nsm, nmax)
        else:
            return xa_be_a64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, simd_m, max_idx)

# Detect whether any MIR vreg has `"simd"` representation so FPR moves preserve all 128 bits.
def xa_be_a64_vregs_has_simd_p(vregs, i, n):
    if (i >= n):
        return None
    elif al_equal(xa_air_ra_vreg_rep(al_vec_ref(vregs, i)), "simd"):
        return True
    else:
        return xa_be_a64_vregs_has_simd_p(vregs, al_wrap((i + 1)), n)

# Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
def xa_be_a64_split_raw_slots(i: int, max_idx: int, simd_m, s16_acc: XaBeA64I64List, s8_acc: XaBeA64I64List) -> tuple[XaBeA64I64List, XaBeA64I64List]:
    if (i > max_idx):
        return cons(reverse(s16_acc), reverse(s8_acc))
    elif (i in simd_m):
        return xa_be_a64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, cons(i, s16_acc), s8_acc)
    else:
        return xa_be_a64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, s16_acc, cons(i, s8_acc))

# Assign 16-byte-aligned negative `x29` offsets to SIMD spill slots.
def xa_be_a64_map_16b_slots(slots: XaBeA64I64List, base_pos: int, m: XaBeA64SlotMap) -> XaBeA64SlotMap:
    if (slots is None):
        return m
    else:
        npos = al_wrap((base_pos + 16))
        return xa_be_a64_map_16b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))

# Assign 8-byte negative `x29` offsets to scalar raw spill slots.
def xa_be_a64_map_8b_slots(slots: XaBeA64I64List, base_pos: int, m: XaBeA64SlotMap) -> XaBeA64SlotMap:
    if (slots is None):
        return m
    else:
        npos = al_wrap((base_pos + 8))
        return xa_be_a64_map_8b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))

# Extract callee-saved GC-root register names from RA's `saved-roots` descriptor list.
def xa_be_a64_extract_root_regs(saved_roots, acc: XaBeA64StrList) -> XaBeA64StrList:
    if (saved_roots is None):
        return reverse(acc)
    else:
        it = head(saved_roots)
        r = (tail(it) if pairp(it) else it)
        return xa_be_a64_extract_root_regs(tail(saved_roots), cons(r, acc))

# Assign 8-byte negative `x29` save offsets to a list of callee-saved register names.
def xa_be_a64_map_saved_regs(regs: XaBeA64StrList, base_pos: int, acc: XaBeA64RegOffList) -> XaBeA64RegOffList:
    if (regs is None):
        return reverse(acc)
    else:
        npos = al_wrap((base_pos + 8))
        return xa_be_a64_map_saved_regs(tail(regs), npos, cons(cons(head(regs), al_wrap((0 - npos))), acc))

# Count GPR versus FP/SIMD function parameters.
def xa_be_a64_count_params_kinds(params, gcnt: int, fcnt: int) -> XaBeA64I64Pair:
    if (params is None):
        return cons(gcnt, fcnt)
    else:
        pty = xa_air_v_param_type(head(params))
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (pty is None) else pty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return xa_be_a64_count_params_kinds(tail(params), gcnt, al_wrap((fcnt + 1)))
        else:
            return xa_be_a64_count_params_kinds(tail(params), al_wrap((gcnt + 1)), fcnt)

# Count GPR versus FP/SIMD arguments to detect register-ABI overflow (>8 GPR or >8 FPR).
def xa_be_a64_count_args_kinds(args, gcnt: int, fcnt: int, valtbl) -> XaBeA64I64Pair:
    if (args is None):
        return cons(gcnt, fcnt)
    else:
        oty = xa_air_v_op_type(head(args), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return xa_be_a64_count_args_kinds(tail(args), gcnt, al_wrap((fcnt + 1)), valtbl)
        else:
            return xa_be_a64_count_args_kinds(tail(args), al_wrap((gcnt + 1)), fcnt, valtbl)

# Scan all blocks and terminators to determine if the function makes any call (disqualifying frameless leaves).
def xa_be_a64_fn_has_any_call_p(blks, i, n):
    if (i >= n):
        return None
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        term = xa_air_blk_term(blk)
        tm_op = ("" if (term is None) else str(xa_air_term_op(term)))
        if (al_truthy(xa_be_a64_insts_have_call_p(insts, 0, ni)) or al_equal(tm_op, "tailcall.clo") or al_equal(tm_op, "tailcall.rt") or al_equal(tm_op, "h.catch-ret") or (al_equal(tm_op, "trap") and pairp(xa_air_term_args(term)) and al_equal(str(xa_air_v_op_arg1(head(xa_air_term_args(term)))), "user"))):
            return True
        else:
            return xa_be_a64_fn_has_any_call_p(blks, al_wrap((i + 1)), n)

# Check whether a block contains any call, allocation, write barrier, arena, catch, or memset op.
def xa_be_a64_insts_have_call_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.clo") or al_equal(op, "call.rt") or al_equal(op, "h.mv.call") or al_equal(op, "l.alloc") or al_equal(op, "l.alloc.fill") or al_equal(op, "l.store.wb") or al_equal(op, "h.arena.enter") or al_equal(op, "h.arena.exit") or al_equal(op, "h.catch.enter") or al_equal(op, "l.memset") or (al_equal(op, "h.clo.new") and (xa_list_len(args) > 1))):
            return True
        else:
            return xa_be_a64_insts_have_call_p(insts, al_wrap((i + 1)), n)

# Compute peak GC-rooted staging slots required by one instruction across a safepoint.
def xa_be_a64_inst_stage_need(ins):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    dsts = xa_air_inst_dsts(ins)
    if (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")):
        return xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
    elif al_equal(op, "call.rt"):
        rt_name = xa_air_v_callee_name(args)
        if (stringp(rt_name) and al_truthy(xa_be_a64_rt_variadic_p(rt_name))):
            return xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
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

# Compute GC-rooted staging slots required by `tailcall.clo`, variadic `tailcall.rt`, or user `trap`.
def xa_be_a64_term_stage_need(term):
    if (term is None):
        return 0
    else:
        op = str(xa_air_term_op(term))
        args = xa_air_term_args(term)
        if al_equal(op, "tailcall.clo"):
            return xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
        elif al_equal(op, "tailcall.rt"):
            rt_name = xa_air_v_callee_name(args)
            if (stringp(rt_name) and al_truthy(xa_be_a64_rt_variadic_p(rt_name))):
                return xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
            else:
                return 0
        elif al_equal(op, "trap"):
            if (pairp(args) and al_equal(str(xa_air_v_op_arg1(head(args))), "user")):
                return xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
            else:
                return 0
        else:
            return 0

# Compute the maximum staging slot requirement across a block's instructions.
def xa_be_a64_blk_max_stage(insts, i, n, mx):
    if (i >= n):
        return mx
    else:
        need = xa_be_a64_inst_stage_need(xa_air_v_inst_at(insts, i))
        return xa_be_a64_blk_max_stage(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need))

# Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
def xa_be_a64_fn_max_stage(blks, i, n, mx):
    if (i >= n):
        return mx
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        m1 = xa_be_a64_blk_max_stage(insts, 0, xa_air_v_ninsts(insts), mx)
        m2 = xa_be_a64_term_stage_need(xa_air_blk_term(blk))
        return xa_be_a64_fn_max_stage(blks, al_wrap((i + 1)), n, xa_be_a64_max2(m1, m2))

# Check whether a resolved parallel-copy move list references frame-relative scratch slots.
def xa_be_a64_movs_need_tmp_p(movs):
    if (movs is None):
        return None
    elif al_truthy((lambda d, s: ((pairp(d) and (al_eq(head(d), sym("scratch-slot")) or (al_eq(head(d), sym("fp-tmp")) or (al_eq(head(d), sym("fp-tmp2")) or (al_eq(head(d), sym("simd-tmp")) or al_eq(head(d), sym("simd-tmp2"))))))) or (pairp(s) and (al_eq(head(s), sym("scratch-slot")) or (al_eq(head(s), sym("fp-tmp")) or (al_eq(head(s), sym("fp-tmp2")) or (al_eq(head(s), sym("simd-tmp")) or al_eq(head(s), sym("simd-tmp2")))))))))(nth(1, head(movs)), nth(2, head(movs)))):
        return True
    else:
        return xa_be_a64_movs_need_tmp_p(tail(movs))

# Check whether any RA parallel copy in the function requires frame scratch slots.
def xa_be_a64_parcopies_need_tmp_p(pcs):
    if (pcs is None):
        return None
    elif al_truthy(xa_be_a64_movs_need_tmp_p(nth(2, head(pcs)))):
        return True
    else:
        return xa_be_a64_parcopies_need_tmp_p(tail(pcs))

# Detect terminators (>8 GPR / >=2 FP tailcalls, jump-table switches, MV ret) that may need `x29` scratch slots.
def xa_be_a64_term_may_use_tmp_p(tm, valtbl):
    if (tm is None):
        return None
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        return al_or((((lambda kc: (al_bool((head(kc) > 8)) or al_bool((tail(kc) >= 2))))(xa_be_a64_count_args_kinds(tail(args), 0, 0, valtbl)) if pairp(args) else None) if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt")) else None), lambda: ((al_equal(op, "switch") and (pairp(args) and (al_bool((not al_eq(xa_air_v_op_tag(head(args)), sym("var")))) or al_bool((not (xa_be_a64_switch_jtbl_info(args, valtbl) is None)))))) or (al_equal(op, "ret") and al_bool((xa_list_len(args) > 1)))))

# Check whether any block terminator in a function may require frame scratch slots.
def xa_be_a64_fn_uses_tmp_p(blks, i, n, valtbl):
    if (i >= n):
        return None
    else:
        blk = xa_air_v_blk_at(blks, i)
        if al_truthy(xa_be_a64_term_may_use_tmp_p(xa_air_blk_term(blk), valtbl)):
            return True
        else:
            return xa_be_a64_fn_uses_tmp_p(blks, al_wrap((i + 1)), n, valtbl)

# Build a lookup set of vreg ids with valid live-interval starts (filtering unused params/defs).
def xa_be_a64_live_vids_map(ivs, m):
    if (ivs is None):
        return m
    else:
        iv = head(ivs)
        s = xa_air_ra_iv_start(iv)
        return xa_be_a64_live_vids_map(tail(ivs), (map_put(m, xa_air_ra_iv_vid(iv), True) if (s >= 0) else m))

# Single-pass scan for (cons max-stage has-call) over all A64 blocks/instructions
def xa_be_a64_scan_blk_frame(insts, i, n, mx, hc):
    if (i >= n):
        return cons(mx, hc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        c0 = (al_at(op, 0) if (al_len(op) > 0) else 0)
        if al_num_eq(c0, 99):
            need = (xa_be_a64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1))) if al_equal(op, "call.clo") else ((lambda args: (lambda rt_name: (xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1))) if (stringp(rt_name) and al_truthy(xa_be_a64_rt_variadic_p(rt_name))) else 0))(xa_air_v_callee_name(args)))(xa_air_inst_args(ins)) if al_equal(op, "call.rt") else 0))
            return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), True)
        elif al_num_eq(c0, 104):
            if al_equal(op, "h.mv.call"):
                need = xa_be_a64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1)))
                return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), True)
            elif al_equal(op, "h.arena.exit"):
                need = (xa_list_len(xa_air_inst_args(ins)) if (xa_list_len(xa_air_inst_dsts(ins)) > 1) else 0)
                return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), True)
            elif al_equal(op, "h.clo.new"):
                na = xa_list_len(xa_air_inst_args(ins))
                if (na > 1):
                    return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, na), True)
                else:
                    return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            elif (al_equal(op, "h.arena.enter") or al_equal(op, "h.catch.enter")):
                return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            else:
                return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        elif al_num_eq(c0, 108):
            c2 = (al_at(op, 2) if (al_len(op) > 2) else 0)
            if al_num_eq(c2, 97):
                if al_equal(op, "l.alloc.fill"):
                    return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, 1), True)
                elif al_equal(op, "l.alloc"):
                    return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
                else:
                    return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            elif (al_num_eq(c2, 115) and al_equal(op, "l.store.wb")):
                return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            elif (al_num_eq(c2, 109) and al_equal(op, "l.memset")):
                return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, True)
            else:
                return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        else:
            return xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)

def xa_be_a64_scan_fn_frame(blks, i, n, mx, hc):
    if (i >= n):
        return cons(mx, hc)
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        r1 = xa_be_a64_scan_blk_frame(insts, 0, xa_air_v_ninsts(insts), mx, hc)
        mx1 = head(r1)
        hc1 = tail(r1)
        term = xa_air_blk_term(blk)
        if (term is None):
            return xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)
        else:
            tm_op = str(xa_air_term_op(term))
            c0 = (al_at(tm_op, 0) if (al_len(tm_op) > 0) else 0)
            if al_num_eq(c0, 116):
                targs = xa_air_term_args(term)
                tneed = xa_be_a64_term_stage_need(term)
                thc = (hc1 if al_truthy(hc1) else (al_equal(tm_op, "tailcall.clo") or (al_equal(tm_op, "tailcall.rt") or (al_equal(tm_op, "trap") and (pairp(targs) and al_equal(str(xa_air_v_op_arg1(head(targs))), "user"))))))
                return xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, xa_be_a64_max2(mx1, tneed), thc)
            elif (al_num_eq(c0, 104) and al_equal(tm_op, "h.catch-ret")):
                return xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, True)
            else:
                return xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)

# Pre-resolve every allocated vreg's concrete AArch64 operand into a single `vname -> xloc` map once per function.
def xa_be_a64_build_xloc_map(vregs, i, n, loc_map, rmap1, tmp0, tmp1, acc):
    if (i >= n):
        return acc
    else:
        vr = al_vec_ref(vregs, i)
        vid = xa_air_ra_vreg_id(vr)
        loc = loc_map.get(vid)
        if (loc is None):
            return xa_be_a64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, acc)
        else:
            vname = xa_air_ra_vreg_name(vr)
            xloc = ((lambda gid: (cons(sym("gpr"), gid) if (gid >= 0) else (lambda fid: (cons(sym("fpr"), fid) if (fid >= 0) else None))(xa_be_a64_fpr_id(loc))))(xa_be_a64_gpr_id(loc)) if stringp(loc) else ((lambda tag: (cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc)))))) if al_eq(tag, sym("gc-slot")) else ((lambda off: (None if (off is None) else cons((sym("mem-simd") if al_equal(xa_air_ra_vreg_rep(vr), "simd") else sym("mem")), off)))(rmap1.get(nth(1, loc))) if al_eq(tag, sym("raw-slot")) else ((lambda off: (None if (off is None) else cons(sym("mem-simd"), off)))(rmap1.get(nth(1, loc))) if al_eq(tag, sym("simd-slot")) else (cons(sym("mem"), tmp0) if al_eq(tag, sym("scratch-slot")) else (cons(sym("mem-16tmp"), tmp0) if al_eq(tag, sym("fp-tmp")) else (cons(sym("mem-16tmp"), tmp1) if al_eq(tag, sym("fp-tmp2")) else (cons(sym("mem-simd"), tmp0) if al_eq(tag, sym("simd-tmp")) else (cons(sym("mem-simd"), tmp1) if al_eq(tag, sym("simd-tmp2")) else None)))))))))(head(loc)) if pairp(loc) else None))
            nacc = (acc if (xloc is None) else map_put(acc, vname, xloc))
            return xa_be_a64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, nacc)

# Compute the complete 16B-aligned AArch64 stack frame layout: counted GC area, callee-saved
# roots/raw/FP regs, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area.
def xa_be_a64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, force_frame_p):
    blks = xa_air_fn_blocks(air_fn)
    nb = xa_air_v_nblks(blks)
    vregs = xa_air_ra_mfn_vregs(mfn)
    nv = al_len(vregs)
    loc_map = xa_air_ra_res_loc_map(ra_res)
    ra_counted = xa_air_ra_res_counted_p(ra_res)
    ra_ngc = xa_air_ra_res_n_gc_slots(ra_res)
    fscan = xa_be_a64_scan_fn_frame(blks, 0, nb, 0, None)
    max_stage = head(fscan)
    has_call = tail(fscan)
    has_simd = xa_be_a64_vregs_has_simd_p(vregs, 0, nv)
    live_m = xa_be_a64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(ra_res)), {})
    saved_roots = xa_be_a64_extract_root_regs(xa_air_ra_res_saved_roots(ra_res), None)
    saved_rawsave = xa_air_ra_res_saved_rawsave(ra_res)
    saved_fpsave = xa_air_ra_res_saved_fpsave(ra_res)
    k_roots = xa_list_len(saved_roots)
    eff_counted = (ra_counted if al_truthy(ra_counted) else al_bool((max_stage > 0)))
    eff_ngc_ra = ((ra_ngc if al_truthy(ra_counted) else k_roots) if al_truthy(eff_counted) else 0)
    n_tot0 = (al_wrap((eff_ngc_ra + max_stage)) if al_truthy(eff_counted) else 0)
    n_tot = (al_wrap((n_tot0 + 1)) if (al_truthy(eff_counted) and al_num_eq((al_wrap((1 + n_tot0)) % 2), 1)) else n_tot0)
    stage_start = eff_ngc_ra
    rscan = xa_be_a64_scan_raw_slots(vregs, 0, nv, loc_map, {}, -1)
    simd_m = head(rscan)
    max_raw_idx = tail(rscan)
    has_raw = al_bool((max_raw_idx >= 0))
    prof_h = xa_air_v_get_attr(xa_air_fn_attrs(air_fn), "prof-fid")
    prof_fid = (tail(prof_h) if ((not (prof_h is None)) and numberp(tail(prof_h))) else None)
    alloca_scan = xa_air_ra_scan_allocas(air_fn)
    total_alloca_bytes = head(alloca_scan)
    alloca_offs_map = tail(alloca_scan)
    has_alloca = al_bool((total_alloca_bytes > 0))
    can_frameless_base = (al_bool((not al_truthy(force_frame_p))) and (al_bool((not al_truthy(eff_counted))) and (al_bool((not al_truthy(has_call))) and (al_bool((not al_truthy(has_simd))) and (al_bool((saved_roots is None)) and (al_bool((saved_rawsave is None)) and (al_bool((saved_fpsave is None)) and (al_bool((not al_truthy(has_raw))) and (al_bool((prof_fid is None)) and al_bool((not al_truthy(has_alloca))))))))))))
    frameless_p = ((al_bool((not al_truthy(xa_be_a64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(ra_res))))) and al_bool((not al_truthy(xa_be_a64_fn_uses_tmp_p(blks, 0, nb, xa_air_fn_valtbl(air_fn)))))) if al_truthy(can_frameless_base) else None)
    rsplit = (xa_be_a64_split_raw_slots(0, max_raw_idx, simd_m, None, None) if al_truthy(has_raw) else cons(None, None))
    s16 = head(rsplit)
    s8 = tail(rsplit)
    n16 = xa_list_len(s16)
    n8 = xa_list_len(s8)
    top_used = al_wrap((8 * al_wrap((1 + n_tot))))
    pos_after_16 = ((lambda first16: al_wrap((first16 + al_wrap((16 * n16)))))(xa_be_a64_align_up(top_used, 16)) if (n16 > 0) else top_used)
    rmap0 = (xa_be_a64_map_16b_slots(s16, xa_be_a64_align_up(top_used, 16), {}) if (n16 > 0) else {})
    saved_raw_regs = (None if al_truthy(eff_counted) else saved_roots)
    saved_raw_offs = xa_be_a64_map_saved_regs(saved_raw_regs, pos_after_16, None)
    pos_after_rr = al_wrap((pos_after_16 + al_wrap((8 * xa_list_len(saved_raw_regs)))))
    saved_rawsave_offs = xa_be_a64_map_saved_regs(saved_rawsave, pos_after_rr, None)
    pos_after_rs = al_wrap((pos_after_rr + al_wrap((8 * xa_list_len(saved_rawsave)))))
    saved_fpsave_offs = xa_be_a64_map_saved_regs(saved_fpsave, pos_after_rs, None)
    pos_after_fs = al_wrap((pos_after_rs + al_wrap((8 * xa_list_len(saved_fpsave)))))
    rmap1 = xa_be_a64_map_8b_slots(s8, pos_after_fs, rmap0)
    pos_after_8 = al_wrap((pos_after_fs + al_wrap((8 * n8))))
    prof_off = (0 if (prof_fid is None) else al_wrap((0 - al_wrap((pos_after_8 + 8)))))
    pos_after_prof = (pos_after_8 if (prof_fid is None) else al_wrap((pos_after_8 + 8)))
    tmp_base = xa_be_a64_align_up(pos_after_prof, 16)
    tmp0_off = al_wrap((0 - al_wrap((tmp_base + 16))))
    tmp1_off = al_wrap((0 - al_wrap((tmp_base + 32))))
    tmp2_off = al_wrap((0 - al_wrap((tmp_base + 48))))
    tmp3_off = al_wrap((0 - al_wrap((tmp_base + 64))))
    alloca_start_pos = xa_be_a64_align_up(al_wrap((tmp_base + 64)), 16)
    alloca_end_pos = xa_be_a64_align_up(al_wrap((alloca_start_pos + total_alloca_bytes)), 16)
    alloca_base_fp_off = (al_wrap((0 - alloca_end_pos)) if al_truthy(has_alloca) else 0)
    total_below = (0 if al_truthy(frameless_p) else (alloca_end_pos if al_truthy(has_alloca) else xa_be_a64_align_up(al_wrap((tmp_base + 64)), 16)))
    xloc_map = xa_be_a64_build_xloc_map(vregs, 0, nv, loc_map, rmap1, tmp0_off, tmp1_off, {})
    return [sym("a64-frame"), eff_counted, frameless_p, eff_ngc_ra, max_stage, n_tot, stage_start, saved_roots, saved_raw_offs, saved_rawsave_offs, saved_fpsave_offs, rmap1, tmp0_off, tmp1_off, tmp2_off, tmp3_off, total_below, vrep_m, has_simd, live_m, prof_fid, prof_off, alloca_base_fp_off, alloca_offs_map, pos_after_prof, xloc_map]

# Build an AArch64 frame descriptor allowing optimistic frameless leaf emission.
def xa_be_a64_build_frame(air_fn, mfn, ra_res, vrep_m):
    return xa_be_a64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, None)

# Convert an RA location (reg name, gc-slot, raw/simd-slot, scratch/tmp) into a concrete AArch64 operand.
def xa_be_a64_resolve_loc_typed(loc, simd_p, fr):
    if stringp(loc):
        gid = xa_be_a64_gpr_id(loc)
        if (gid >= 0):
            return cons(sym("gpr"), gid)
        else:
            fid = xa_be_a64_fpr_id(loc)
            if (fid >= 0):
                return cons(sym("fpr"), fid)
            else:
                raise RuntimeError(("Unknown A64 register: " + loc))
    elif pairp(loc):
        tag = head(loc)
        if al_eq(tag, sym("gc-slot")):
            return cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
        elif al_eq(tag, sym("raw-slot")):
            off = xa_be_a64_fr_raw_map(fr).get(nth(1, loc))
            if (off is None):
                raise RuntimeError(("Missing raw-slot offset: " + str(nth(1, loc))))
            else:
                return cons((sym("mem-simd") if al_truthy(simd_p) else sym("mem")), off)
        elif al_eq(tag, sym("simd-slot")):
            off = xa_be_a64_fr_raw_map(fr).get(nth(1, loc))
            if (off is None):
                raise RuntimeError(("Missing simd-slot offset: " + str(nth(1, loc))))
            else:
                return cons(sym("mem-simd"), off)
        elif al_eq(tag, sym("scratch-slot")):
            return cons(sym("mem"), xa_be_a64_fr_tmp0(fr))
        elif al_eq(tag, sym("fp-tmp")):
            return cons(sym("mem-16tmp"), xa_be_a64_fr_tmp0(fr))
        elif al_eq(tag, sym("fp-tmp2")):
            return cons(sym("mem-16tmp"), xa_be_a64_fr_tmp1(fr))
        elif al_eq(tag, sym("simd-tmp")):
            return cons(sym("mem-simd"), xa_be_a64_fr_tmp0(fr))
        elif al_eq(tag, sym("simd-tmp2")):
            return cons(sym("mem-simd"), xa_be_a64_fr_tmp1(fr))
        else:
            raise RuntimeError(("Unsupported A64 loc: " + format_sexp(loc)))
    else:
        raise RuntimeError(("Invalid A64 loc: " + format_sexp(loc)))

# Resolve an RA location to a non-SIMD concrete AArch64 operand.
def xa_be_a64_resolve_loc(loc, fr):
    return xa_be_a64_resolve_loc_typed(loc, None, fr)

# Compute the `x29` byte offset for counted GC slot `s`: `-16 - 8*s` (below `[x29 - 8]` slot count).
def xa_be_a64_gc_slot_off(s):
    return al_wrap((-16 - al_wrap((8 * s))))

# Compute the `x29` byte offset for reusable GC staging slot `idx`.
def xa_be_a64_stage_slot_off(fr, idx):
    return xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + idx)))

# Return the lowest `x29` offset of a reverse-staged argv array so `[argv + 8*j]` increases with `j`.
def xa_be_a64_stage_argv_off(fr, argc):
    return xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + al_wrap((argc - 1)))))

# State threaded through codegen: (list acc cold-acc cmod)
# Prepend one AArch64 IR instruction onto the hot code accumulator.
def xa_be_a64_emit(ins, st):
    return cons(cons(ins, head(st)), tail(st))

# Prepend one AArch64 IR instruction onto the out-of-line cold code accumulator.
def xa_be_a64_emit_cold(ins, st):
    t1 = tail(st)
    return cons(head(st), cons(cons(ins, head(t1)), tail(t1)))

# Allocate a fresh numeric/local code label from `cmod` while preserving codegen accumulators.
def xa_be_a64_new_lbl(pfx, st):
    t1 = tail(st)
    lp = xa_cmod_label(pfx, head(tail(t1)))
    return cons(head(lp), cons(head(st), cons(head(t1), cons(tail(lp), None))))

# Allocate a unique parallel-safe static data label carrying the module's object prefix.
def xa_be_a64_new_data_lbl(pfx, st):
    t1 = tail(st)
    lp = xa_cmod_next_id(head(tail(t1)))
    cm1 = tail(lp)
    return cons(xa_obj_sym(pfx, head(lp), cm1), cons(head(st), cons(head(t1), cons(cm1, None))))

# Emit a 64-bit immediate load into `reg` directly onto codegen state.
def xa_be_a64_emit_imm64(reg, val, st):
    return cons(xa_be_a64_emit_imm64_onto(reg, val, head(st)), tail(st))

# Emit `rd = rn + off` directly onto codegen state.
def xa_be_a64_emit_add_off(rd, rn, off, tmp, st):
    return cons(xa_be_a64_emit_add_off_onto(rd, rn, off, tmp, head(st)), tail(st))

# Emit a typed load from `[rn + off]` directly onto codegen state.
def xa_be_a64_emit_load_off(wk, rt, rn, off, tmp_hint, st):
    return cons(xa_be_a64_emit_load_off_onto(wk, rt, rn, off, tmp_hint, head(st)), tail(st))

# Emit a typed store to `[rn + off]` directly onto codegen state.
def xa_be_a64_emit_store_off(wk, rt, rn, off, tmp_hint, st):
    return cons(xa_be_a64_emit_store_off_onto(wk, rt, rn, off, tmp_hint, head(st)), tail(st))

# Emit a logical bitmask operation (immediate or materialized via `tmp`) onto codegen state.
def xa_be_a64_emit_bitm(bm_op, rr_op, rd, rn, val, tmp, st):
    return cons(xa_be_a64_emit_bitm_op_onto(bm_op, rr_op, rd, rn, val, tmp, head(st)), tail(st))

# Extract the GPR number (0..30) from a resolved operand, or -1 if memory/FPR.
def xa_be_a64_op_gpr_id(xloc):
    if (pairp(xloc) and al_eq(head(xloc), sym("gpr"))):
        return tail(xloc)
    else:
        return -1

# Extract the FPR/SIMD register number (0..31) from a resolved operand, or -1 if memory/GPR.
def xa_be_a64_op_fpr_id(xloc):
    if (pairp(xloc) and al_eq(head(xloc), sym("fpr"))):
        return tail(xloc)
    else:
        return -1

# Return the first candidate register id not in the forbidden list (defaulting to x8).
def xa_be_a64_pick_temp_loop(cands: XaBeA64I64List, forbid: XaBeA64I64List) -> int:
    if (cands is None):
        return 8
    elif al_truthy(xa_be_a64_in_list_p(head(cands), forbid)):
        return xa_be_a64_pick_temp_loop(tail(cands), forbid)
    else:
        return head(cands)

# Scratch temps from caller-saved x8..x15, x0..x7 (never x16/x17/x18/x26..x31)
def xa_be_a64_pick_gpr_temp(forbid: XaBeA64I64List) -> int:
    return xa_be_a64_pick_temp_loop([11, 12, 13, 14, 15, 8, 9, 10, 0, 1, 2, 3, 4, 5, 6, 7], forbid)

# Pick a temporary caller-saved FPR outside the forbidden list (preferring d29..d22, never d30/d31).
def xa_be_a64_pick_fpr_temp(forbid: XaBeA64I64List) -> int:
    return xa_be_a64_pick_temp_loop([29, 28, 27, 26, 25, 24, 23, 22, 0, 1, 2, 3, 4, 5], forbid)

# Load a resolved GPR, `x29`-relative stack slot, or FPR operand into GPR `reg`.
def xa_be_a64_load_gpr(xloc, reg, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("gpr")):
        if al_num_eq(val, reg):
            return st
        else:
            return xa_be_a64_emit([sym("mov-rr"), reg, val], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_a64_emit_load_off(sym("x"), reg, 29, val, (16 if al_num_eq(reg, 17) else 17), st)
    elif al_eq(tag, sym("fpr")):
        return xa_be_a64_emit([sym("fmov-xd"), reg, val], st)
    else:
        return st

# Store GPR `reg` into a resolved GPR, `x29`-relative stack slot, or FPR, preserving `x16`
# via a temporary stack push if storing `x17` to a deep frame offset.
def xa_be_a64_store_gpr(xloc, reg, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("gpr")):
        if al_num_eq(val, reg):
            return st
        else:
            return xa_be_a64_emit([sym("mov-rr"), val, reg], st)
    elif al_eq(tag, sym("mem")):
        if (al_num_eq(reg, 17) and (not al_truthy(xa_be_a64_off_direct_p(val, 8)))):
            __th_1 = st
            __th_2 = xa_be_a64_emit([sym("sub-i"), 31, 31, 16], __th_1)
            __th_3 = xa_be_a64_emit([sym("str-x"), 16, 31, 0], __th_2)
            __th_4 = xa_be_a64_emit_add_off(16, 29, val, 16, __th_3)
            __th_5 = xa_be_a64_emit([sym("str-x"), 17, 16, 0], __th_4)
            __th_6 = xa_be_a64_emit([sym("ldr-x"), 16, 31, 0], __th_5)
            return xa_be_a64_emit([sym("add-i"), 31, 31, 16], __th_6)
        else:
            return xa_be_a64_emit_store_off(sym("x"), reg, 29, val, (16 if al_num_eq(reg, 17) else 17), st)
    elif al_eq(tag, sym("fpr")):
        return xa_be_a64_emit([sym("fmov-dx"), val, reg], st)
    else:
        return st

# Load a resolved operand into FPR `freg`; FPR->FPR copies keep all 128 bits (`v-mov`) when SIMD is active.
def xa_be_a64_load_fpr(xloc, freg, fr, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("fpr")):
        if al_num_eq(val, freg):
            return st
        elif al_truthy(xa_be_a64_fr_has_simd(fr)):
            return xa_be_a64_emit([sym("v-mov"), freg, val], st)
        else:
            return xa_be_a64_emit([sym("fmov-dd"), freg, val], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_a64_emit_load_off(sym("d"), freg, 29, val, 17, st)
    elif (al_eq(tag, sym("mem-simd")) or al_eq(tag, sym("mem-16tmp"))):
        return xa_be_a64_emit_load_off(sym("q"), freg, 29, val, 17, st)
    elif al_eq(tag, sym("gpr")):
        return xa_be_a64_emit([sym("fmov-dx"), freg, val], st)
    else:
        return st

# Save an FPR to `[base + off]` using 16B `str-q`/`stur-q` when SIMD is active, else 8B `str-d`/`stur-d`.
def xa_be_a64_fpr_save_st(fr, base, off, freg, st):
    return xa_be_a64_emit_store_off((sym("q") if al_truthy(xa_be_a64_fr_has_simd(fr)) else sym("d")), freg, base, off, 17, st)

# Restore an FPR from `[base + off]` using 16B `ldr-q`/`ldur-q` when SIMD is active, else 8B `ldr-d`/`ldur-d`.
def xa_be_a64_fpr_rest_st(fr, freg, base, off, st):
    return xa_be_a64_emit_load_off((sym("q") if al_truthy(xa_be_a64_fr_has_simd(fr)) else sym("d")), freg, base, off, 17, st)

# Store FPR `freg` into a resolved destination, preserving full 128-bit lanes when SIMD is active.
def xa_be_a64_store_fpr(xloc, freg, fr, st):
    tag = head(xloc)
    val = tail(xloc)
    if al_eq(tag, sym("fpr")):
        if al_num_eq(val, freg):
            return st
        elif al_truthy(xa_be_a64_fr_has_simd(fr)):
            return xa_be_a64_emit([sym("v-mov"), val, freg], st)
        else:
            return xa_be_a64_emit([sym("fmov-dd"), val, freg], st)
    elif al_eq(tag, sym("mem")):
        return xa_be_a64_emit_store_off(sym("d"), freg, 29, val, 17, st)
    elif (al_eq(tag, sym("mem-simd")) or al_eq(tag, sym("mem-16tmp"))):
        return xa_be_a64_emit_store_off(sym("q"), freg, 29, val, 17, st)
    elif al_eq(tag, sym("gpr")):
        return xa_be_a64_emit([sym("fmov-xd"), val, freg], st)
    else:
        return st

# Never clobbers x16 (parcopy cycle temp)!
# Emit a move between any two resolved AArch64 locations (routing mem-to-mem via x17 or q30)
# while strictly preserving parcopy cycle temporary `x16`.
def xa_be_a64_mov_xloc(dst_xloc, src_xloc, fr, st):
    if al_equal(dst_xloc, src_xloc):
        return st
    else:
        dt = head(dst_xloc)
        dv = tail(dst_xloc)
        s_t = head(src_xloc)
        sv = tail(src_xloc)
        if al_eq(dt, sym("gpr")):
            return xa_be_a64_load_gpr(src_xloc, dv, st)
        elif al_eq(s_t, sym("gpr")):
            return xa_be_a64_store_gpr(dst_xloc, sv, st)
        elif al_eq(dt, sym("fpr")):
            return xa_be_a64_load_fpr(src_xloc, dv, fr, st)
        elif al_eq(s_t, sym("fpr")):
            return xa_be_a64_store_fpr(dst_xloc, sv, fr, st)
        elif ((al_eq(dt, sym("mem-simd")) or al_eq(dt, sym("mem-16tmp"))) and (al_eq(s_t, sym("mem-simd")) or al_eq(s_t, sym("mem-16tmp")))):
            if (al_truthy(xa_be_a64_off_direct_p(sv, 16)) and al_truthy(xa_be_a64_off_direct_p(dv, 16))):
                __th_1 = st
                __th_2 = xa_be_a64_emit_load_off(sym("q"), 30, 29, sv, 17, __th_1)
                return xa_be_a64_emit_store_off(sym("q"), 30, 29, dv, 17, __th_2)
            else:
                __th_1 = st
                __th_2 = xa_be_a64_emit([sym("sub-i"), 31, 31, 16], __th_1)
                __th_3 = xa_be_a64_emit([sym("str-x"), 16, 31, 0], __th_2)
                __th_4 = xa_be_a64_emit_load_off(sym("q"), 30, 29, sv, 17, __th_3)
                __th_5 = xa_be_a64_emit_store_off(sym("q"), 30, 29, dv, 17, __th_4)
                __th_6 = xa_be_a64_emit([sym("ldr-x"), 16, 31, 0], __th_5)
                return xa_be_a64_emit([sym("add-i"), 31, 31, 16], __th_6)
        else:
            st1 = xa_be_a64_emit_load_off(sym("x"), 17, 29, sv, 17, st)
            if al_truthy(xa_be_a64_off_direct_p(dv, 8)):
                return xa_be_a64_emit_store_off(sym("x"), 17, 29, dv, 17, st1)
            else:
                __th_1 = st1
                __th_2 = xa_be_a64_emit([sym("sub-i"), 31, 31, 16], __th_1)
                __th_3 = xa_be_a64_emit([sym("str-x"), 16, 31, 0], __th_2)
                __th_4 = xa_be_a64_emit_add_off(16, 29, dv, 16, __th_3)
                __th_5 = xa_be_a64_emit([sym("str-x"), 17, 16, 0], __th_4)
                __th_6 = xa_be_a64_emit([sym("ldr-x"), 16, 31, 0], __th_5)
                return xa_be_a64_emit([sym("add-i"), 31, 31, 16], __th_6)

# Lower a cycle-free RA parallel-copy move list into AArch64 instructions.
def xa_be_a64_emit_parcopy_movs(movs, fr, st):
    if (movs is None):
        return st
    else:
        m = head(movs)
        dloc = xa_be_a64_resolve_loc(nth(1, m), fr)
        sloc = xa_be_a64_resolve_loc(nth(2, m), fr)
        return xa_be_a64_emit_parcopy_movs(tail(movs), fr, xa_be_a64_mov_xloc(dloc, sloc, fr, st))

# Emit an 8B-aligned immutable f64 heap box (header 4312 + bits) in `.data` and load its tag-5 pointer.
def xa_be_a64_emit_static_f64_box(bits, reg, st):
    lp = xa_be_a64_new_data_lbl("xba_df64_", st)
    lbl = head(lp)
    st1 = tail(lp)
    __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_cmod_emit_data([46, bits], __th_4))(xa_cmod_emit_data([46, 4312], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st1))
    __th_2 = [nth(0, st1), nth(1, st1), __th_1]
    __th_3 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_2)
    return xa_be_a64_emit([sym("add-i"), reg, reg, 5], __th_3)

# Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
# 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
def xa_be_a64_emit_raw_str_data(lbl, payload, cm):
    n = al_len(payload)
    __th_1 = cm
    __th_2 = xa_cmod_emit_data([50], __th_1)
    __th_3 = xa_cmod_emit_data([0, lbl], __th_2)
    __th_4 = xa_cmod_emit_data([48, payload], __th_3)
    return xa_cmod_emit_data([49, (xa_be_a64_align_up((n + 1), 8) - n)], __th_4)

# Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-a64-load-const-reg and laid
# out by the AArch64 data pipeline from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
def xa_be_a64_raw_str_align_ok_p(n):
    if (n < 0):
        return True
    else:
        dm = xa_sb_put("rs", ["raw", al_sub("0123456789abcdefghijklmnopqrstuvwxyz", 0, n)], {})
        st = xa_be_a64_load_const_reg([sym("imm-data"), "rs"], 0, None, dm, [None, None, xa_cmod_new()])
        forms = xa_be_a64_x86data_to_a64_loop(reverse(xa_cmod_xcmdata(nth(2, st))), None)
        lay = xa_be_a64_layout_loop(forms, 3, 0, None, {})
        li = nth(1, forms)
        if (al_eq(head(li), sym("lbl")) and al_num_eq(xa_be_a64_lookup_lbl(nth(1, li), tail(lay), None), 8) and al_num_eq(head(lay), (8 + xa_be_a64_align_up((n + 1), 8)))):
            return xa_be_a64_raw_str_align_ok_p((n - 1))
        else:
            return None

# Self-test helper: an xa-rt-data-bclo static closure record, converted and laid out like AArch64 .data from an odd
# offset, must self-align to 8 (its tagged value is address + 4) and span exactly 40 bytes.
def xa_be_a64_bclo_align_ok_p():
    lay = xa_be_a64_layout_loop(xa_be_a64_x86data_to_a64_loop(reverse(xa_rt_data_bclo("c", "f", 1, None)), None), 3, 0, None, {})
    return (al_bool(al_num_eq(xa_be_a64_lookup_lbl("c", tail(lay), None), 8)) and al_bool(al_num_eq(head(lay), 48)))

# Pack a list of bytes little-endian into 64-bit data words in the module data section.
def xa_be_a64_emit_byte_list_data(xs, cm):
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
        qw = xa_be_a64_u64_to_i64((lo32 + (hi32 * 4294967296)))
        return xa_be_a64_emit_byte_list_data(rest, xa_cmod_emit_data([46, qw], cm))

# Emit a sequence of 64-bit integer words into the module data section.
def xa_be_a64_emit_i64_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        return xa_be_a64_emit_i64_list_data(tail(xs), xa_cmod_emit_data([46, head(xs)], cm))

# Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
def xa_be_a64_emit_i32_list_data(xs, cm):
    if (xs is None):
        return cm
    else:
        w0 = ((head(xs) + 4294967296) % 4294967296)
        w1 = (((head(tail(xs)) + 4294967296) % 4294967296) if pairp(tail(xs)) else 0)
        rest = (tail(tail(xs)) if pairp(tail(xs)) else None)
        qw = xa_be_a64_u64_to_i64((w0 + (w1 * 4294967296)))
        return xa_be_a64_emit_i32_list_data(rest, xa_cmod_emit_data([46, qw], cm))

# Load constant operand into GPR `reg` (reg != x17 if cmod load/adr needed)
def xa_be_a64_load_const_reg(op, reg, box_int_p, data_map, st):
    tag = xa_air_v_op_tag(op)
    a1 = xa_air_v_op_arg1(op)
    if al_eq(tag, sym("imm-nil")):
        return xa_be_a64_emit([sym("movz"), reg, 7, 0], st)
    elif al_eq(tag, sym("imm-t")):
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, "rt_val_t"], __th_1)
        return xa_be_a64_emit([sym("ldr-x"), reg, reg, 0], __th_2)
    elif al_eq(tag, sym("imm-i")):
        if al_truthy(box_int_p):
            if al_truthy(xa_be_a64_fixnum_fits(a1)):
                return xa_be_a64_emit_imm64(reg, (a1 * 8), st)
            else:
                pair = xa_cmod_intern_big(number_to_string(a1), nth(2, st))
                lbl = xa_obj_sym("xbig_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                __th_1 = st1
                __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_1)
                return xa_be_a64_emit([sym("ldr-x"), reg, reg, 0], __th_2)
        else:
            return xa_be_a64_emit_imm64(reg, a1, st)
    elif al_eq(tag, sym("imm-sym")):
        low = string_downcase(a1)
        if al_equal(low, "t"):
            __th_1 = st
            __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, "rt_val_t"], __th_1)
            return xa_be_a64_emit([sym("ldr-x"), reg, reg, 0], __th_2)
        else:
            pair = xa_cmod_intern_sym(low, nth(2, st))
            lbl = xa_obj_sym("xsym_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            __th_1 = st1
            __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_1)
            return xa_be_a64_emit([sym("ldr-x"), reg, reg, 0], __th_2)
    elif al_eq(tag, sym("imm-str")):
        if al_num_eq(al_len(a1), 0):
            __th_1 = st
            __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, "rt_val_empty_str"], __th_1)
            return xa_be_a64_emit([sym("ldr-x"), reg, reg, 0], __th_2)
        else:
            pair = xa_cmod_intern_str(a1, nth(2, st))
            lbl = xa_obj_sym("xstr_", head(pair), tail(pair))
            st1 = [nth(0, st), nth(1, st), tail(pair)]
            __th_1 = st1
            __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_1)
            return xa_be_a64_emit([sym("add-i"), reg, reg, 2], __th_2)
    elif al_eq(tag, sym("imm-f")):
        spbits = xa_be_a64_float_special_bits(a1)
        if (not (spbits is None)):
            if al_truthy(box_int_p):
                return xa_be_a64_emit_static_f64_box(spbits, reg, st)
            else:
                return xa_be_a64_emit_imm64(reg, spbits, st)
        elif al_truthy(xa_air_hex_imm_p(a1)):
            hbits = xa_be_a64_parse_hex_i64(a1)
            if al_truthy(box_int_p):
                return xa_be_a64_emit_static_f64_box(hbits, reg, st)
            else:
                return xa_be_a64_emit_imm64(reg, hbits, st)
        else:
            bits = xa_be_a64_f64_to_bits(f64(a1))
            if al_truthy(box_int_p):
                return xa_be_a64_emit_static_f64_box(bits, reg, st)
            else:
                return xa_be_a64_emit_imm64(reg, bits, st)
    elif al_eq(tag, sym("imm-data")):
        entry = (None if (data_map is None) else data_map.get(a1))
        if (entry is None):
            return xa_be_a64_emit([sym("movz"), reg, 7, 0], st)
        else:
            kind = nth(0, entry)
            payload = nth(1, entry)
            if al_equal(kind, "string"):
                return xa_be_a64_load_const_reg([sym("imm-str"), payload], reg, box_int_p, data_map, st)
            elif al_equal(kind, "bytes"):
                if stringp(payload):
                    return xa_be_a64_load_const_reg([sym("imm-str"), payload], reg, box_int_p, data_map, st)
                else:
                    lp = xa_be_a64_new_data_lbl("xba_db_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    bs = xa_be_a64_vec_to_list(payload)
                    n = xa_list_len(bs)
                    aligned = xa_be_a64_align_up((17 + n), 8)
                    hdr = (16 + (aligned * 256))
                    cm0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_a64_emit_byte_list_data(bs, __th_5))(xa_cmod_emit_data([46, n], __th_4)))(xa_cmod_emit_data([46, hdr], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st1))
                    cm1 = (xa_cmod_emit_data([46, 0], cm0) if al_num_eq((n % 8), 0) else cm0)
                    __th_1 = [nth(0, st1), nth(1, st1), cm1]
                    __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_1)
                    return xa_be_a64_emit([sym("add-i"), reg, reg, 2], __th_2)
            elif al_equal(kind, "raw"):
                if numberp(payload):
                    return xa_be_a64_emit_imm64(reg, payload, st)
                elif stringp(payload):
                    lp = xa_be_a64_new_data_lbl("xba_dr_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    cm1 = xa_be_a64_emit_raw_str_data(lbl, payload, nth(2, st1))
                    return xa_be_a64_emit([sym("adr-lbl"), reg, lbl], [nth(0, st1), nth(1, st1), cm1])
                elif (pairp(payload) or vecp(payload)):
                    lp = xa_be_a64_new_data_lbl("xba_dr_", st)
                    lbl = head(lp)
                    st1 = tail(lp)
                    bs = xa_be_a64_vec_to_list(payload)
                    cm1 = xa_be_a64_emit_byte_list_data(bs, xa_cmod_emit_data([0, lbl], xa_cmod_emit_data([50], nth(2, st1))))
                    return xa_be_a64_emit([sym("adr-lbl"), reg, lbl], [nth(0, st1), nth(1, st1), cm1])
                else:
                    return xa_be_a64_emit([sym("movz"), reg, 0, 0], st)
            elif al_equal(kind, "symbol"):
                return xa_be_a64_load_const_reg([sym("imm-sym"), str(payload)], reg, box_int_p, data_map, st)
            elif al_equal(kind, "bigint"):
                dec = (payload if stringp(payload) else number_to_string(payload))
                pair = xa_cmod_intern_big(dec, nth(2, st))
                lbl = xa_obj_sym("xbig_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                __th_1 = st1
                __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_1)
                return xa_be_a64_emit([sym("ldr-x"), reg, reg, 0], __th_2)
            elif al_equal(kind, "f64"):
                s = (f64_to_str(payload) if f64p(payload) else str(payload))
                return xa_be_a64_load_const_reg([sym("imm-f"), s], reg, box_int_p, data_map, st)
            elif (al_equal(kind, "u8-vec") or al_equal(kind, "i32-vec") or al_equal(kind, "i64-vec")):
                lp = xa_be_a64_new_data_lbl("xba_dtv_", st)
                lbl = head(lp)
                st1 = tail(lp)
                xs = (None if (payload is None) else xa_be_a64_vec_to_list(payload))
                n = xa_list_len(xs)
                knum = (248 if al_equal(kind, "u8-vec") else (184 if al_equal(kind, "i32-vec") else 136))
                eb = (1 if al_equal(kind, "u8-vec") else (4 if al_equal(kind, "i32-vec") else 8))
                aligned = xa_be_a64_align_up((16 + (n * eb)), 8)
                hdr = (knum + (aligned * 256))
                cm1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_cmod_emit_data([46, n], __th_4))(xa_cmod_emit_data([46, hdr], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st1))
                __th_1 = (xa_be_a64_emit_byte_list_data(xs, cm1) if al_equal(kind, "u8-vec") else (xa_be_a64_emit_i32_list_data(xs, cm1) if al_equal(kind, "i32-vec") else xa_be_a64_emit_i64_list_data(xs, cm1)))
                __th_2 = [nth(0, st1), nth(1, st1), __th_1]
                __th_3 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_2)
                return xa_be_a64_emit([sym("add-i"), reg, reg, 5], __th_3)
            elif (al_equal(kind, "pair") or al_equal(kind, "vec") or al_equal(kind, "map")):
                qv = xa_be_a64_norm_qval(payload)
                pair = xa_cmod_add_quote(qv, nth(2, st))
                lbl = xa_obj_sym("xq_", head(pair), tail(pair))
                st1 = [nth(0, st), nth(1, st), tail(pair)]
                __th_1 = st1
                __th_2 = xa_be_a64_emit([sym("adr-lbl"), reg, lbl], __th_1)
                return xa_be_a64_emit([sym("ldr-x"), reg, reg, 0], __th_2)
            else:
                return xa_be_a64_emit([sym("movz"), reg, 7, 0], st)
    else:
        return xa_be_a64_emit([sym("movz"), reg, 7, 0], st)

# Look up an AIR vreg's pre-resolved concrete AArch64 operand in O(1), falling back to exact error diagnostics on miss.
def xa_be_a64_vreg_loc(vname, loc_map, vmap, fr):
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
                gid = xa_be_a64_gpr_id(loc)
                if (gid >= 0):
                    return cons(sym("gpr"), gid)
                else:
                    fid = xa_be_a64_fpr_id(loc)
                    if (fid >= 0):
                        return cons(sym("fpr"), fid)
                    else:
                        raise RuntimeError(("Unknown A64 register: " + loc))
            else:
                rep = xa_be_a64_fr_vrep_m(fr).get(vid)
                simd_p = (al_bool((not (rep is None))) and al_equal(rep, "simd"))
                return xa_be_a64_resolve_loc_typed(loc, simd_p, fr)

# Load either a vreg or a constant AIR operand into target GPR `reg`.
def xa_be_a64_load_op_gpr(op, reg, loc_map, vmap, fr, box_int_p, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_a64_load_gpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), reg, st)
    else:
        return xa_be_a64_load_const_reg(op, reg, box_int_p, data_map, st)

# Load a vreg or constant AIR operand into FPR `freg`, using `tmp-gpr` to stage constant bit patterns.
def xa_be_a64_load_op_fpr_with_tmp(op, freg, tmp_gpr, loc_map, vmap, fr, data_map, st):
    tag = xa_air_v_op_tag(op)
    if al_eq(tag, sym("var")):
        return xa_be_a64_load_fpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), freg, fr, st)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_load_const_reg(op, tmp_gpr, None, data_map, __th_1)
        return xa_be_a64_emit([sym("fmov-dx"), freg, tmp_gpr], __th_2)

# Load a vreg or constant AIR operand into FPR `freg` using default scratch `x16`.
def xa_be_a64_load_op_fpr(op, freg, loc_map, vmap, fr, data_map, st):
    return xa_be_a64_load_op_fpr_with_tmp(op, freg, 16, loc_map, vmap, fr, data_map, st)

# Materialize a constant AIR operand into a GPR or memory destination (routing mem stores through `x16`).
def xa_be_a64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st):
    if al_eq(head(dst_xloc), sym("gpr")):
        return xa_be_a64_load_const_reg(op, tail(dst_xloc), box_int_p, data_map, st)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_load_const_reg(op, 16, box_int_p, data_map, __th_1)
        return xa_be_a64_store_gpr(dst_xloc, 16, __th_2)

# Move any AIR operand (vreg or constant) into any resolved AArch64 destination.
def xa_be_a64_move_op_to_xloc(dst_xloc, op, loc_map, vmap, fr, box_int_p, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        sloc = xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr)
        return xa_be_a64_mov_xloc(dst_xloc, sloc, fr, st)
    elif al_eq(head(dst_xloc), sym("fpr")):
        return xa_be_a64_load_op_fpr(op, tail(dst_xloc), loc_map, vmap, fr, data_map, st)
    else:
        return xa_be_a64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st)

def xa_be_a64_mir_use_kind(opstr):
    n = al_len(opstr)
    if ((n < 5) or (not al_num_eq(al_at(opstr, 0), 108))):
        return 0
    else:
        __xar_case_k = al_at(opstr, 2)
        if al_equal(__xar_case_k, 109):
            if (al_equal(opstr, "l.memcpy") or al_equal(opstr, "l.memset")):
                return 1
            else:
                return 0
        elif al_equal(__xar_case_k, 115):
            if al_equal(opstr, "l.sys"):
                return 2
            else:
                return 0
        else:
            return 0

# Bundle per-instruction AArch64 RA use-constraint parameters (op name, arg/ret regs, FP regs, call flag).
def xa_be_a64_mir_mk_use_cfg(opstr, target, fixed_call_p, ret_p):
    ukind = (0 if al_truthy(fixed_call_p) else xa_be_a64_mir_use_kind(opstr))
    arg_regs = ((xa_air_ra_tgt_rets(target) if al_truthy(ret_p) else xa_air_ra_tgt_args(target)) if al_truthy(fixed_call_p) else None)
    n_targs = (0 if (arg_regs is None) else xa_list_len(arg_regs))
    tfp = (xa_air_ra_tgt_fp(target) if al_truthy(fixed_call_p) else None)
    return [ukind, arg_regs, tfp, fixed_call_p, n_targs]

def xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, acc):
    if (raw_args is None):
        return reverse(acc)
    else:
        a = head(raw_args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
        else:
            vid = vmap.get(xa_air_v_op_arg1(a))
            if (vid is None):
                return xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
            else:
                rh = vrep_m.get(vid)
                con = (sym("fp") if ((not (rh is None)) and (al_equal(rh, "f64") or al_equal(rh, "f32") or al_equal(rh, "simd"))) else sym("any"))
                return xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, cons(xa_air_ra_mk_use(vid, con), acc))

# Translate AIR operand uses into AArch64 RA constraints (x0..x7 / d0..d7 for calls/rets,
# x0..x2 for memcpy/memset, x8+x0..x5 for Linux AArch64 syscalls), relaxing duplicate fixed vreg uses.
def xa_be_a64_mir_add_uses_raw(raw_args, raw_idx, vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc):
    if (raw_args is None):
        return reverse(acc)
    else:
        a = head(raw_args)
        if (not al_eq(xa_air_v_op_tag(a), sym("var"))):
            return xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
        else:
            vid = vmap.get(xa_air_v_op_arg1(a))
            if (vid is None):
                return xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
            else:
                rh = vrep_m.get(vid)
                fp_or_simd = (al_bool((not (rh is None))) and (al_equal(rh, "f64") or (al_equal(rh, "f32") or al_equal(rh, "simd"))))
                ukind = nth(0, ucfg)
                targs = nth(1, ucfg)
                tfp = nth(2, ucfg)
                fixed_call_p = nth(3, ucfg)
                n_targs = nth(4, ucfg)
                con_raw = ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_truthy(fp_or_simd) else ([sym("fixed"), nth(gidx, targs)] if (gidx < n_targs) else sym("any"))) if al_truthy(fixed_call_p) else ([sym("fixed"), nth(raw_idx, ["x0", "x1", "x2"])] if (al_num_eq(ukind, 1) and (raw_idx < 3)) else ([sym("fixed"), nth(raw_idx, ["x8", "x0", "x1", "x2", "x3", "x4", "x5"])] if (al_num_eq(ukind, 2) and (raw_idx < 7)) else (sym("fp") if al_truthy(fp_or_simd) else sym("any")))))
                is_fixed = (pairp(con_raw) and al_eq(head(con_raw), sym("fixed")))
                dup_fixed = ((al_bool((not (fixed_seen is None))) and al_bool((vid in fixed_seen))) if al_truthy(is_fixed) else None)
                con = ((sym("fp") if al_truthy(fp_or_simd) else sym("any")) if al_truthy(dup_fixed) else con_raw)
                fseen1 = (map_put(({} if (fixed_seen is None) else fixed_seen), vid, True) if (al_truthy(is_fixed) and (not al_truthy(dup_fixed))) else fixed_seen)
                gidx1 = (al_wrap((gidx + 1)) if (al_truthy(fixed_call_p) and (not al_truthy(fp_or_simd))) else gidx)
                fidx1 = (al_wrap((fidx + 1)) if (al_truthy(fixed_call_p) and al_truthy(fp_or_simd)) else fidx)
                return xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx1, fidx1, fseen1, cons(xa_air_ra_mk_use(vid, con), acc))

# Attach AArch64 RA definition constraints (x0 for `l.sys`, x0..x7 / d0..d7 for calls/rets) to instruction defs.
def xa_be_a64_mir_build_defs_loop(dvids, idx, vrep_m, sys_p, trets, n_trets, tfp, call_or_ret, gidx, fidx, acc):
    if (dvids is None):
        return reverse(acc)
    else:
        vid = head(dvids)
        rh = vrep_m.get(vid)
        fp_or_simd = (al_bool((not (rh is None))) and (al_equal(rh, "f64") or (al_equal(rh, "f32") or al_equal(rh, "simd"))))
        con = ([sym("fixed"), "x0"] if (al_num_eq(idx, 0) and al_truthy(sys_p)) else ((([sym("fixed"), nth(fidx, tfp)] if (fidx < 8) else sym("fp")) if al_truthy(fp_or_simd) else ([sym("fixed"), nth(gidx, trets)] if (gidx < n_trets) else sym("any"))) if al_truthy(call_or_ret) else (sym("fp") if al_truthy(fp_or_simd) else sym("any"))))
        gidx1 = (al_wrap((gidx + 1)) if (al_truthy(call_or_ret) and (not al_truthy(fp_or_simd))) else gidx)
        fidx1 = (al_wrap((fidx + 1)) if (al_truthy(call_or_ret) and al_truthy(fp_or_simd)) else fidx)
        return xa_be_a64_mir_build_defs_loop(tail(dvids), al_wrap((idx + 1)), vrep_m, sys_p, trets, n_trets, tfp, call_or_ret, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc))

def xa_be_a64_mir_build_defs(dvids, idx, vrep_m, opstr, target, call_p, ret_p, gidx, fidx, acc):
    call_or_ret = (call_p if al_truthy(call_p) else ret_p)
    sys_p = (al_bool((not al_truthy(call_or_ret))) and al_equal(opstr, "l.sys"))
    trets = (xa_air_ra_tgt_rets(target) if al_truthy(call_or_ret) else None)
    n_trets = (xa_list_len(trets) if al_truthy(call_or_ret) else 0)
    tfp = (xa_air_ra_tgt_fp(target) if al_truthy(call_or_ret) else None)
    return xa_be_a64_mir_build_defs_loop(dvids, idx, vrep_m, sys_p, trets, n_trets, tfp, call_or_ret, gidx, fidx, acc)

# Lower one AIR instruction into an RA MIR instruction with safepoint/call/arena/catch flags and clobbers.
def xa_be_a64_mir_inst(ins, vmap, vrep_m, target, all_caller_clobs):
    opstr = str(xa_air_inst_op(ins))
    c0 = (al_at(opstr, 0) if (al_len(opstr) > 0) else 0)
    raw_args = xa_air_inst_args(ins)
    def_vids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None)
    if al_num_eq(c0, 108):
        c2 = (al_at(opstr, 2) if (al_len(opstr) > 2) else 0)
        alloc_p = (al_bool(al_num_eq(c2, 97)) and (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")))
        wb_p = (al_bool(al_num_eq(c2, 115)) and al_equal(opstr, "l.store.wb"))
        memset_p = (al_bool(al_num_eq(c2, 109)) and al_equal(opstr, "l.memset"))
        memcpy_p = (al_bool(al_num_eq(c2, 109)) and al_equal(opstr, "l.memcpy"))
        sys_p = (al_bool(al_num_eq(c2, 115)) and al_equal(opstr, "l.sys"))
        flags = (1 if al_truthy(alloc_p) else 0)
        clobbers = (all_caller_clobs if (al_truthy(alloc_p) or al_truthy(wb_p) or al_truthy(memset_p)) else (["x0", "x1", "x2", "x3", "x4", "x5", "x8"] if al_truthy(sys_p) else (["x0", "x1", "x2", "x3"] if al_truthy(memcpy_p) else None)))
        ukind = (1 if (al_truthy(memcpy_p) or al_truthy(memset_p)) else (2 if al_truthy(sys_p) else 0))
        uses = (xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None) if al_num_eq(ukind, 0) else xa_be_a64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, [ukind, None, None, None, 0], 0, 0, None, None))
        defs = (None if ((def_vids is None) or (al_num_eq(c2, 99) and al_equal(opstr, "l.clo.self"))) else xa_be_a64_mir_build_defs_loop(def_vids, 0, vrep_m, sys_p, None, 0, None, None, 0, 0, None))
        return xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    elif al_num_eq(c0, 118):
        uses = xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
        defs = (None if (def_vids is None) else xa_be_a64_mir_build_defs_loop(def_vids, 0, vrep_m, None, None, 0, None, None, 0, 0, None))
        return xa_air_ra_mk_minst(opstr, uses, defs, None, 0)
    else:
        attrs = xa_air_inst_attrs(ins)
        call_p = ((al_equal(opstr, "call") or (al_equal(opstr, "call.u") or (al_equal(opstr, "call.clo") or al_equal(opstr, "call.rt")))) if al_num_eq(c0, 99) else al_equal(opstr, "h.mv.call"))
        clo_call_p = (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call"))
        rt_call_p = (al_bool(al_num_eq(c0, 99)) and al_equal(opstr, "call.rt"))
        rt_callee = (xa_air_v_callee_name(raw_args) if (al_truthy(rt_call_p) and pairp(raw_args)) else None)
        rt_gc_p = (True if (rt_callee is None) else al_bool((not al_truthy(xa_be_a64_rt_nogc_p(rt_callee)))))
        nogc_call_p = (((al_bool((attrs is None)) or al_bool((xa_air_v_has_attr_p(attrs, "safepoint") is None))) if al_truthy((True if (not al_truthy(rt_gc_p)) else ((lambda ng_attr: (al_bool((not (ng_attr is None))) and (al_bool((not (tail(ng_attr) is None))) and al_bool(al_num_eq((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28), 0)))))(xa_air_v_get_attr(attrs, "nogc")) if pairp(attrs) else None))) else None) if al_truthy(rt_call_p) else None)
        arena_enter_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.arena.enter"))
        arena_exit_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.arena.exit"))
        catch_enter_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.catch.enter"))
        catch_exit_p = (al_bool(al_num_eq(c0, 104)) and al_equal(opstr, "h.catch.exit"))
        clo_new_sp_p = (al_bool(al_num_eq(c0, 104)) and (al_equal(opstr, "h.clo.new") and al_bool((xa_list_len(raw_args) > 1))))
        safepoint_p = al_or((al_bool((not al_truthy(nogc_call_p))) if al_truthy(call_p) else None), lambda: (arena_exit_p if al_truthy(arena_exit_p) else (catch_enter_p if al_truthy(catch_enter_p) else (clo_new_sp_p if al_truthy(clo_new_sp_p) else (xa_air_ra_bridge_is_h_gc_op_p(opstr) if al_num_eq(c0, 104) else None)))))
        f0 = (1 if al_truthy(safepoint_p) else 0)
        f1 = ((f0 | 2) if al_truthy(call_p) else f0)
        f4 = ((f1 | 16) if al_truthy(arena_enter_p) else f1)
        f5 = ((f4 | 32) if al_truthy(arena_exit_p) else f4)
        f6 = ((f5 | 64) if al_truthy(catch_enter_p) else f5)
        flags = ((f6 | 128) if al_truthy(catch_exit_p) else f6)
        clobbers = (all_caller_clobs if (al_truthy(call_p) or al_truthy(arena_exit_p) or al_truthy(safepoint_p) or al_truthy(arena_enter_p)) else None)
        var_rt_p = ((xa_be_a64_rt_variadic_p(rt_callee) if (not (rt_callee is None)) else None) if al_truthy(rt_call_p) else None)
        fixed_call_p = ((al_bool((not al_truthy(clo_call_p))) and al_bool((not al_truthy(var_rt_p)))) if al_truthy(call_p) else None)
        uses = ((lambda ucfg: xa_be_a64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, ucfg, 0, 0, None, None))(xa_be_a64_mir_mk_use_cfg(opstr, target, True, None)) if al_truthy(fixed_call_p) else xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None))
        defs = (None if (def_vids is None) else xa_be_a64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, 0, 0, None))
        return xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)

# Collect `l.clo.self` destination vreg ids in one block so closure-self is captured from `x9` at entry.
def xa_be_a64_collect_clo_self_insts(insts, i, n, vmap, acc):
    if (i >= n):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        if (al_eq(op, sym("l.clo.self")) or al_equal(op, "l.clo.self")):
            dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None)
            return xa_be_a64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, xa_rev_prepend(dvids, acc))
        else:
            return xa_be_a64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, acc)

# Scan all blocks for `l.clo.self` destinations to attach them to the entry block's live parameters.
def xa_be_a64_collect_clo_self_blks(blocks, i, n, vmap, acc):
    if (i >= n):
        return reverse(acc)
    else:
        blk = xa_air_v_blk_at(blocks, i)
        insts = xa_air_blk_insts(blk)
        acc1 = xa_be_a64_collect_clo_self_insts(insts, 0, xa_air_v_ninsts(insts), vmap, acc)
        return xa_be_a64_collect_clo_self_blks(blocks, al_wrap((i + 1)), n, vmap, acc1)

# Lower a block's AIR instructions into a list of RA MIR instructions.
def xa_be_a64_mir_insts_loop(insts, i, n, vmap, vrep_m, target, all_caller_clobs, acc):
    if (i >= n):
        return reverse(acc)
    else:
        return xa_be_a64_mir_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(xa_be_a64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs), acc))

def xa_be_a64_mir_insts_rev(insts, i, n, vmap, vrep_m, target, all_caller_clobs, acc, fmask):
    if (i >= n):
        return cons(acc, fmask)
    else:
        mi = xa_be_a64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs)
        return xa_be_a64_mir_insts_rev(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(mi, acc), (fmask | xa_air_ra_minst_flags(mi)))

# Lower all AIR blocks and terminators into RA MIR blocks, marking frame-retaining tailcalls
# (`tailcall.clo`, variadic `tailcall.rt`) as safepoints and attaching abnormal catch edges.
def xa_be_a64_mir_blocks_loop(blocks, i, n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, blk_acc, sp_p, catch_p):
    if (i >= n):
        return [xa_air_list_to_vec(reverse(blk_acc)), sp_p, catch_p]
    else:
        blk = xa_air_v_blk_at(blocks, i)
        bname = xa_air_blk_name(blk)
        battrs = xa_air_blk_attrs(blk)
        cold_p = (xa_air_v_has_attr_p(battrs, "cold") if pairp(battrs) else None)
        handler_p = (xa_air_v_has_attr_p(battrs, "handler") if pairp(battrs) else None)
        params0 = al_vec_ref(bpvids, i)
        params = (xa_append_fast(params0, clo_self_vids) if (al_num_eq(i, 0) and pairp(clo_self_vids)) else params0)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        mi_res = xa_be_a64_mir_insts_rev(insts, 0, ni, vmap, vrep_m, target, all_caller_clobs, None, 0)
        minsts_rev = head(mi_res)
        body_fmask = tail(mi_res)
        tm = xa_air_blk_term(blk)
        tm_op = str(xa_air_term_op(tm))
        tm_args = xa_air_term_args(tm)
        tcall_p = xa_air_v_tailcall_op_p(tm_op)
        clo_tcall_p = al_equal(tm_op, "tailcall.clo")
        ret_p = al_equal(tm_op, "ret")
        cret_p = al_equal(tm_op, "h.catch-ret")
        user_trap_p = (al_equal(tm_op, "trap") and (pairp(tm_args) and al_equal(str(xa_air_v_op_arg1(head(tm_args))), "user")))
        var_trt_p = ((xa_be_a64_rt_variadic_p(xa_air_v_callee_name(tm_args)) if pairp(tm_args) else None) if al_equal(tm_op, "tailcall.rt") else None)
        tm_fixed_call_p = ((al_bool((not al_truthy(clo_tcall_p))) and al_bool((not al_truthy(var_trt_p)))) if al_truthy((ret_p if al_truthy(ret_p) else tcall_p)) else None)
        tm_uses = ((lambda tm_ucfg: xa_be_a64_mir_add_uses_raw(tm_args, 0, vmap, vrep_m, tm_ucfg, 0, 0, None, None))(xa_be_a64_mir_mk_use_cfg(tm_op, target, True, ret_p)) if al_truthy(tm_fixed_call_p) else xa_be_a64_mir_add_uses_nofixed(tm_args, vmap, vrep_m, None))
        tm_flags = ((2 if al_truthy(tcall_p) else 0) | (1 if (al_truthy(clo_tcall_p) or al_truthy(var_trt_p) or al_truthy(cret_p) or al_truthy(user_trap_p)) else 0))
        tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags)
        minsts = reverse(cons(tm_minst, minsts_rev))
        all_fmask = (body_fmask | tm_flags)
        hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, ni, bmap, bpvids, vmap, None, None)
        trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None)
        abn_succs = abn_edges_m.get(i)
        succs = xa_air_ra_iset_from_list(xa_append_fast(abn_succs, xa_append_fast(head(hcase_refs), head(trefs))))
        ecs = xa_append_fast(tail(hcase_refs), tail(trefs))
        blk_catch = (handler_p if al_truthy(handler_p) else (True if (not al_num_eq((all_fmask & 192), 0)) else cret_p))
        blk_sp = (blk_catch if al_truthy(blk_catch) else al_bool((not al_num_eq((all_fmask & 1), 0))))
        mblk = xa_air_ra_mk_mblk_h(i, bname, cold_p, handler_p, params, minsts, succs, ecs)
        return xa_be_a64_mir_blocks_loop(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, cons(mblk, blk_acc), (sp_p if al_truthy(sp_p) else blk_sp), (catch_p if al_truthy(catch_p) else blk_catch))

# Fast pre-check for any `handler` block so catch-reachability worklist is skipped in non-catching functions.
def xa_be_a64_any_handler_blk_p(blocks, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(xa_air_v_blk_at(blocks, i)), "handler")):
        return True
    else:
        return xa_be_a64_any_handler_blk_p(blocks, al_wrap((i + 1)), n)

# Build the AArch64 MIR function, vreg/block maps, representation map, and closure-self vregs for RA.
def xa_be_a64_build_mir(air_fn, target):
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
    clo_self_vids = xa_be_a64_collect_clo_self_blks(blocks, 0, nblks, vmap, None)
    abn_edges_m = ({} if (al_num_eq(nblks, 0) or (not al_truthy(xa_be_a64_any_handler_blk_p(blocks, 0, nblks)))) else xa_air_ra_bridge_catch_wl(xa_air_ra_q_push(0, cons(None, None)), map_put({}, 0, True), blocks, bmap, map_put({}, 0, None), {}))
    all_caller_clobs = xa_append_fast(xa_air_ra_tgt_scratch(target), xa_air_ra_tgt_fp(target))
    bres = xa_be_a64_mir_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, None, None, None)
    return [xa_air_ra_mk_mfn(xa_air_fn_name(air_fn), vregs, nth(0, bres), nth(1, bres), nth(2, bres), xa_air_fn_attrs(air_fn)), vmap, vrep_m, bmap, clo_self_vids]

# Save callee-saved root GPRs into counted GC slots, pairing adjacent slots into `stp-off` when in simm7 range.
def xa_be_a64_save_regs_onto_gc(regs, idx, st):
    if (regs is None):
        return st
    else:
        rid0 = xa_be_a64_gpr_id(head(regs))
        off0 = xa_be_a64_gc_slot_off(idx)
        if pairp(tail(regs)):
            rid1 = xa_be_a64_gpr_id(head(tail(regs)))
            off1 = xa_be_a64_gc_slot_off(al_wrap((idx + 1)))
            if ((off1 >= -512) and (off1 <= 504) and al_num_eq((off1 & 7), 0)):
                return xa_be_a64_save_regs_onto_gc(tail(tail(regs)), al_wrap((idx + 2)), xa_be_a64_emit([sym("stp-off"), rid1, rid0, 29, al_div(off1, 8)], st))
            else:
                return xa_be_a64_save_regs_onto_gc(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_store_off(sym("x"), rid0, 29, off0, 17, st))
        else:
            return xa_be_a64_save_regs_onto_gc(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_store_off(sym("x"), rid0, 29, off0, 17, st))

# Zero-initialize remaining counted GC slots with tagged nil (`x16 = 7`), pairing adjacent stores via `stp-off`.
def xa_be_a64_init_nil_slots_loop(idx, lim, st):
    if (idx >= lim):
        return st
    elif (al_wrap((idx + 1)) < lim):
        off1 = xa_be_a64_gc_slot_off(al_wrap((idx + 1)))
        if ((off1 >= -512) and (off1 <= 504) and al_num_eq((off1 & 7), 0)):
            return xa_be_a64_init_nil_slots_loop(al_wrap((idx + 2)), lim, xa_be_a64_emit([sym("stp-off"), 16, 16, 29, al_div(off1, 8)], st))
        else:
            return xa_be_a64_init_nil_slots_loop(al_wrap((idx + 1)), lim, xa_be_a64_emit_store_off(sym("x"), 16, 29, xa_be_a64_gc_slot_off(idx), 17, st))
    else:
        return xa_be_a64_init_nil_slots_loop(al_wrap((idx + 1)), lim, xa_be_a64_emit_store_off(sym("x"), 16, 29, xa_be_a64_gc_slot_off(idx), 17, st))

# Save raw callee-saved GPRs or FPRs to their frame slots, pairing adjacent GPRs into `stp-off` when in range.
def xa_be_a64_save_raw_pairs(wk, pairs, st):
    if (pairs is None):
        return st
    else:
        p0 = head(pairs)
        r0 = (xa_be_a64_fpr_id(head(p0)) if al_eq(wk, sym("d")) else xa_be_a64_gpr_id(head(p0)))
        off0 = tail(p0)
        if (al_eq(wk, sym("x")) and pairp(tail(pairs))):
            p1 = head(tail(pairs))
            r1 = xa_be_a64_gpr_id(head(p1))
            off1 = tail(p1)
            if (al_num_eq(off1, al_wrap((off0 - 8))) and (off1 >= -512) and (off1 <= 504) and al_num_eq((off1 & 7), 0)):
                return xa_be_a64_save_raw_pairs(wk, tail(tail(pairs)), xa_be_a64_emit([sym("stp-off"), r1, r0, 29, al_div(off1, 8)], st))
            else:
                return xa_be_a64_save_raw_pairs(wk, tail(pairs), xa_be_a64_emit_store_off(wk, r0, 29, off0, 17, st))
        else:
            return xa_be_a64_save_raw_pairs(wk, tail(pairs), xa_be_a64_emit_store_off(wk, r0, 29, off0, 17, st))

# Restore callee-saved root GPRs from counted GC slots, pairing adjacent loads into `ldp-off` when safe.
def xa_be_a64_restore_roots_counted(regs, idx, st):
    if (regs is None):
        return st
    else:
        rid0 = xa_be_a64_gpr_id(head(regs))
        off0 = xa_be_a64_gc_slot_off(idx)
        if pairp(tail(regs)):
            rid1 = xa_be_a64_gpr_id(head(tail(regs)))
            off1 = xa_be_a64_gc_slot_off(al_wrap((idx + 1)))
            if ((not al_num_eq(rid0, rid1)) and (off1 >= -512) and (off1 <= 504) and al_num_eq((off1 & 7), 0)):
                return xa_be_a64_restore_roots_counted(tail(tail(regs)), al_wrap((idx + 2)), xa_be_a64_emit([sym("ldp-off"), rid1, rid0, 29, al_div(off1, 8)], st))
            else:
                return xa_be_a64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_load_off(sym("x"), rid0, 29, off0, 17, st))
        else:
            return xa_be_a64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_a64_emit_load_off(sym("x"), rid0, 29, off0, 17, st))

# Restore raw callee-saved GPRs or FPRs from their frame slots, pairing adjacent GPR loads via `ldp-off`.
def xa_be_a64_restore_raw_pairs(wk, pairs, st):
    if (pairs is None):
        return st
    else:
        p0 = head(pairs)
        r0 = (xa_be_a64_fpr_id(head(p0)) if al_eq(wk, sym("d")) else xa_be_a64_gpr_id(head(p0)))
        off0 = tail(p0)
        if (al_eq(wk, sym("x")) and pairp(tail(pairs))):
            p1 = head(tail(pairs))
            r1 = xa_be_a64_gpr_id(head(p1))
            off1 = tail(p1)
            if ((not al_num_eq(r0, r1)) and al_num_eq(off1, al_wrap((off0 - 8))) and (off1 >= -512) and (off1 <= 504) and al_num_eq((off1 & 7), 0)):
                return xa_be_a64_restore_raw_pairs(wk, tail(tail(pairs)), xa_be_a64_emit([sym("ldp-off"), r1, r0, 29, al_div(off1, 8)], st))
            else:
                return xa_be_a64_restore_raw_pairs(wk, tail(pairs), xa_be_a64_emit_load_off(wk, r0, 29, off0, 17, st))
        else:
            return xa_be_a64_restore_raw_pairs(wk, tail(pairs), xa_be_a64_emit_load_off(wk, r0, 29, off0, 17, st))

# When `(prof-fid N)` is set, increment `xpc_N_c` and record entry `CNTVCT_EL0` counter in the frame.
def xa_be_a64_emit_prof_entry(fr, st):
    fid = xa_be_a64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        clbl = ("xpc_" + str(fid) + "_c")
        poff = xa_be_a64_fr_prof_off(fr)
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("adr-lbl"), 16, clbl], __th_1)
        __th_3 = xa_be_a64_emit([sym("ldr-x"), 17, 16, 0], __th_2)
        __th_4 = xa_be_a64_emit([sym("add-i"), 17, 17, 1], __th_3)
        __th_5 = xa_be_a64_emit([sym("str-x"), 17, 16, 0], __th_4)
        __th_6 = xa_be_a64_emit([sym("mrs-cntvct"), 16], __th_5)
        return xa_be_a64_emit_store_off(sym("x"), 16, 29, poff, 17, __th_6)

# When `(prof-fid N)` is set, add elapsed `CNTVCT_EL0` ticks since entry into `xpc_N_t`.
def xa_be_a64_emit_prof_exit(fr, st):
    fid = xa_be_a64_fr_prof_fid(fr)
    if (fid is None):
        return st
    else:
        tlbl = ("xpc_" + str(fid) + "_t")
        poff = xa_be_a64_fr_prof_off(fr)
        t0 = xa_be_a64_pick_gpr_temp(None)
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("sub-i"), 31, 31, 16], __th_1)
        __th_3 = xa_be_a64_emit([sym("str-x"), t0, 31, 0], __th_2)
        __th_4 = xa_be_a64_emit([sym("mrs-cntvct"), 16], __th_3)
        __th_5 = xa_be_a64_emit_load_off(sym("x"), t0, 29, poff, 17, __th_4)
        __th_6 = xa_be_a64_emit([sym("sub-r"), 16, 16, t0], __th_5)
        __th_7 = xa_be_a64_emit([sym("adr-lbl"), t0, tlbl], __th_6)
        __th_8 = xa_be_a64_emit([sym("ldr-x"), 17, t0, 0], __th_7)
        __th_9 = xa_be_a64_emit([sym("add-r"), 16, 16, 17], __th_8)
        __th_10 = xa_be_a64_emit([sym("str-x"), 16, t0, 0], __th_9)
        __th_11 = xa_be_a64_emit([sym("ldr-x"), t0, 31, 0], __th_10)
        return xa_be_a64_emit([sym("add-i"), 31, 31, 16], __th_11)

# Flatten string/symbol/list entry alias specs into assembly label names.
def xa_be_a64_collect_entry_names(xs, acc):
    if (xs is None):
        return acc
    else:
        x = head(xs)
        if stringp(x):
            return xa_be_a64_collect_entry_names(tail(xs), cons(x, acc))
        elif symbolp(x):
            return xa_be_a64_collect_entry_names(tail(xs), cons(symbol_to_string(x), acc))
        elif pairp(x):
            if al_truthy(xa_air_proper_list_p(x)):
                return xa_be_a64_collect_entry_names(xa_append_fast(x, tail(xs)), acc)
            else:
                return xa_be_a64_collect_entry_names(tail(xs), acc)
        else:
            return xa_be_a64_collect_entry_names(tail(xs), acc)

# Extract additional public entry labels declared via `(entry ...)` function attributes.
def xa_be_a64_fn_entry_aliases(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    else:
        it = head(attrs)
        if (pairp(it) and al_equal(str(head(it)), "entry") and pairp(tail(it))):
            return xa_be_a64_fn_entry_aliases(tail(attrs), xa_be_a64_collect_entry_names(tail(it), acc))
        else:
            return xa_be_a64_fn_entry_aliases(tail(attrs), acc)

# Emit label definitions for all extra function entry aliases.
def xa_be_a64_emit_entry_aliases(aliases, st):
    if (aliases is None):
        return st
    else:
        return xa_be_a64_emit_entry_aliases(tail(aliases), xa_be_a64_emit([sym("lbl"), head(aliases)], st))

# Emit `sp -= nbytes` using imm12, shifted imm12 (`sub-i12`), or `imm64 + sub-ext` for large frames.
def xa_be_a64_sub_sp(nbytes, st):
    if (nbytes <= 0):
        return st
    elif (nbytes <= 4095):
        return xa_be_a64_emit([sym("sub-i"), 31, 31, nbytes], st)
    elif ((nbytes <= 16773120) and al_num_eq((nbytes % 4096), 0)):
        return xa_be_a64_emit([sym("sub-i12"), 31, 31, al_div(nbytes, 4096)], st)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_emit_imm64(16, nbytes, __th_1)
        return xa_be_a64_emit([sym("sub-ext"), 31, 31, 16], __th_2)

# Emit a sandbox fuel decrement on `[x28 + 328]`, trapping to `rt_sandbox_fuel_err` when negative.
def xa_be_a64_emit_sb_fuel(st):
    __th_1 = st
    __th_2 = xa_be_a64_emit([sym("ldr-x"), 16, 28, 328], __th_1)
    __th_3 = xa_be_a64_emit([sym("subs-i"), 16, 16, 1], __th_2)
    __th_4 = xa_be_a64_emit([sym("str-x"), 16, 28, 328], __th_3)
    return xa_be_a64_emit([sym("bcond"), "lt", "rt_sandbox_fuel_err"], __th_4)

# Emit AArch64 function prologue: entry label(s), `[x28 + 504]` stack guard, optional sandbox fuel check,
# counted/uncounted/frameless `stp x29, x30` setup, `[x29 - 8]` GC header, callee saves, and profiler hook.
def xa_be_a64_emit_prologue_opts(fn_lbl, aliases, noguard_p, fr, st):
    counted_p = xa_be_a64_fr_counted_p(fr)
    frameless_p = xa_be_a64_fr_frameless_p(fr)
    n_tot = xa_be_a64_fr_n_tot(fr)
    saved_roots = xa_be_a64_fr_saved_roots(fr)
    k_roots = xa_list_len(saved_roots)
    tot_below = xa_be_a64_fr_tot_below(fr)
    sb_p = (xa_cmod_sandbox_p(nth(2, st)) if (not al_truthy(noguard_p)) else None)
    _sb_fchk = (raise_err("Sandbox frame size limit exceeded") if (al_truthy(sb_p) and (tot_below > 32768)) else True)
    st0 = xa_be_a64_emit_entry_aliases(aliases, xa_be_a64_emit([sym("lbl"), fn_lbl], st))
    st1a = (st0 if al_truthy(noguard_p) else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("bcond"), "ls", "rt_sb_stack_err"], __th_3))(xa_be_a64_emit([sym("cmp-sp"), 31, 16], __th_2)))(xa_be_a64_emit([sym("ldr-x"), 16, 28, 504], __th_1)))(st0))
    st1 = (xa_be_a64_emit_sb_fuel(st1a) if al_truthy(sb_p) else st1a)
    if al_truthy(frameless_p):
        return st1
    else:
        st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_a64_emit([sym("stur-x"), 16, 29, -8], __th_5))(xa_be_a64_emit_imm64(16, (n_tot if al_truthy(counted_p) else 0), __th_4)))(xa_be_a64_sub_sp(tot_below, __th_3)))(xa_be_a64_emit([sym("mov-rr"), 29, 31], __th_2)))(xa_be_a64_emit([sym("stp-pre"), 29, 30, 31, -2], __th_1)))(st1)
        st3 = ((lambda s3a: ((lambda __th_1: (lambda __th_2: xa_be_a64_init_nil_slots_loop(k_roots, n_tot, __th_2))(xa_be_a64_emit([sym("movz"), 16, 7, 0], __th_1)))(s3a) if (n_tot > k_roots) else s3a))(xa_be_a64_save_regs_onto_gc(saved_roots, 0, st2)) if al_truthy(counted_p) else xa_be_a64_save_raw_pairs(sym("x"), xa_be_a64_fr_saved_raw_offs(fr), st2))
        __th_1 = st3
        __th_2 = xa_be_a64_save_raw_pairs(sym("x"), xa_be_a64_fr_saved_rawsave(fr), __th_1)
        __th_3 = xa_be_a64_save_raw_pairs(sym("d"), xa_be_a64_fr_saved_fpsave(fr), __th_2)
        return xa_be_a64_emit_prof_entry(fr, __th_3)

# Restore callee-saved GC/raw/FP registers and tear down the AArch64 frame (`mov sp, x29; ldp x29, x30`).
def xa_be_a64_emit_epilogue(fr, st):
    if al_truthy(xa_be_a64_fr_frameless_p(fr)):
        return st
    else:
        st1 = (xa_be_a64_restore_roots_counted(xa_be_a64_fr_saved_roots(fr), 0, st) if al_truthy(xa_be_a64_fr_counted_p(fr)) else xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_raw_offs(fr), st))
        __th_1 = st1
        __th_2 = xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_rawsave(fr), __th_1)
        __th_3 = xa_be_a64_restore_raw_pairs(sym("d"), xa_be_a64_fr_saved_fpsave(fr), __th_2)
        __th_4 = xa_be_a64_emit([sym("mov-rr"), 31, 29], __th_3)
        return xa_be_a64_emit([sym("ldp-post"), 29, 30, 31, 2], __th_4)

# Bounds-check an overflow parameter/argument slot against the 1024-qword `[x28 + 512..]` buffer.
def xa_be_a64_extra_arg_slot_ok_p(eidx, rk):
    nq = (2 if al_eq(rk, sym("simd")) else 1)
    return al_bool((al_wrap((eidx + nq)) <= 1024))

# Split incoming parameters into AAPCS64 register parcopy pairs (8 GPR, 8 FPR) and `[x28 + 512..]` overflow loads.
def xa_be_a64_entry_param_split(params, gidx, fidx, eidx, loc_map, vmap, live_m, target, reg_pairs, extras):
    if (params is None):
        if (eidx > 1024):
            raise RuntimeError(("A64 entry extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(extras), al_bool((eidx > 0))]
    else:
        p = head(params)
        pname = xa_air_v_param_name(p)
        pty = xa_air_v_param_type(p)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        vh = vmap.get(pname)
        vid = (-1 if (vh is None) else vh)
        live_p = (al_bool((vid >= 0)) and al_bool((vid in live_m)))
        loc_raw = (None if (not al_truthy(live_p)) else loc_map.get(vid))
        loc = ([sym("simd-slot"), nth(1, loc_raw)] if ((not (loc_raw is None)) and al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc_raw))) else loc_raw)
        targs = xa_air_ra_tgt_args(target)
        tfp = xa_air_ra_tgt_fp(target)
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                return xa_be_a64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(fidx, tfp)), reg_pairs)), extras)
            else:
                next_eidx = al_wrap((eidx + (2 if al_truthy(simd_p) else 1)))
                if (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk))):
                    raise RuntimeError(("A64 entry extra-args overflow at slot " + str(eidx)))
                else:
                    return xa_be_a64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), next_eidx, loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))
        elif (gidx < 8):
            return xa_be_a64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, eidx, loc_map, vmap, live_m, target, (reg_pairs if (loc is None) else cons(cons(loc, nth(gidx, targs)), reg_pairs)), extras)
        else:
            if (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("A64 entry extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_a64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), loc_map, vmap, live_m, target, reg_pairs, (extras if (loc is None) else cons([eidx, rk, loc], extras)))

# Load each overflow parameter from `[x28 + 512 + 8*eidx]` into its allocated GPR, FPR, or stack slot.
def xa_be_a64_load_extra_params_loop(extras, fr, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (None if al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk)) else raise_err(("A64 callee extra-args overflow at slot " + str(eidx))))
        xloc = xa_be_a64_resolve_loc_typed(nth(2, it), al_eq(rk, sym("simd")), fr)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = ((xa_be_a64_emit_load_off(sym("q"), tail(xloc), 28, off, 17, st) if al_eq(head(xloc), sym("fpr")) else (lambda __th_1: (lambda __th_2: xa_be_a64_store_fpr(xloc, 30, fr, __th_2))(xa_be_a64_emit_load_off(sym("q"), 30, 28, off, 17, __th_1)))(st)) if al_eq(rk, sym("simd")) else ((xa_be_a64_emit_load_off(sym("d"), tail(xloc), 28, off, 17, st) if al_eq(head(xloc), sym("fpr")) else (lambda __th_1: (lambda __th_2: xa_be_a64_store_gpr(xloc, 16, __th_2))(xa_be_a64_emit_load_off(sym("x"), 16, 28, off, 17, __th_1)))(st)) if al_eq(rk, sym("fp")) else (xa_be_a64_emit_load_off(sym("x"), tail(xloc), 28, off, 17, st) if al_eq(head(xloc), sym("gpr")) else (lambda __th_1: (lambda __th_2: xa_be_a64_store_gpr(xloc, 16, __th_2))(xa_be_a64_emit_load_off(sym("x"), 16, 28, off, 17, __th_1)))(st))))
        return xa_be_a64_load_extra_params_loop(tail(extras), fr, st1)

# Load overflow parameters (>8 GPR / >8 FPR) and clear `[x28 + 200]` (`extra-argc`) via XZR store.
def xa_be_a64_load_extra_params(has_extra_p, extras, fr, st):
    if (not al_truthy(has_extra_p)):
        return st
    else:
        __th_1 = st
        __th_2 = xa_be_a64_load_extra_params_loop(extras, fr, __th_1)
        return xa_be_a64_emit([sym("str-x"), 31, 28, 200], __th_2)

# Build entry parcopy pairs capturing closure-self from `x9` for live `l.clo.self` vregs.
def xa_be_a64_clo_self_pairs(vids, loc_map, live_m, acc):
    if (vids is None):
        return reverse(acc)
    else:
        vid = head(vids)
        live_p = al_bool((vid in live_m))
        lh = (loc_map.get(vid) if al_truthy(live_p) else None)
        return xa_be_a64_clo_self_pairs(tail(vids), loc_map, live_m, (acc if (lh is None) else cons(cons(lh, "x9"), acc)))

# Resolve and emit cycle-free entry parameter and `x9` closure-self copies plus overflow parameter loads.
def xa_be_a64_emit_entry_params(air_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st):
    params = xa_air_fn_params(air_fn)
    live_m = xa_be_a64_fr_live_m(fr)
    sp = xa_be_a64_entry_param_split(params, 0, 0, 0, loc_map, vmap, live_m, target, None, None)
    clo_pairs = xa_be_a64_clo_self_pairs(clo_self_vids, loc_map, live_m, None)
    reg_pairs = xa_append_fast(nth(0, sp), clo_pairs)
    extras = nth(1, sp)
    has_extra_p = nth(2, sp)
    movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "x16"))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("A64 entry parcopy error: " + nth(1, movs)))
    else:
        st1 = xa_be_a64_emit_parcopy_movs(movs, fr, st)
        return xa_be_a64_load_extra_params(has_extra_p, extras, fr, st1)

# Width wrapping on GPR
# Narrow and sign- or zero-extend a GPR via `sbfm`/`ubfm`/`and-bm` for i8, i16, i32, and b1 widths.
def xa_be_a64_wrap_reg_width(reg, wty, signed_p, st):
    if al_equal(wty, "i8"):
        return xa_be_a64_emit([(sym("sbfm") if al_truthy(signed_p) else sym("ubfm")), reg, reg, 0, 7], st)
    elif al_equal(wty, "i16"):
        return xa_be_a64_emit([(sym("sbfm") if al_truthy(signed_p) else sym("ubfm")), reg, reg, 0, 15], st)
    elif al_equal(wty, "i32"):
        return xa_be_a64_emit([(sym("sbfm") if al_truthy(signed_p) else sym("ubfm")), reg, reg, 0, 31], st)
    elif al_equal(wty, "b1"):
        return xa_be_a64_emit([sym("and-bm"), reg, reg, 0, 0], st)
    else:
        return st

# Helper for 3-address GPR ALU
# Lower 3-address GPR ALU ops (`l.add/sub/mul/and/or/xor`), exploiting commuted immediates,
# 12-bit/shifted ADD/SUB immediates, and ARMv8 logical bitmask encodings before falling back to register ops.
def xa_be_a64_emit_alu_gpr(rr_op, kind, dst_xloc, op_a, op_b, dty, loc_map, vmap, fr, data_map, st):
    swap_p = (al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) and (al_bool((not al_eq(xa_air_v_op_tag(op_b), sym("imm-i")))) and (al_eq(kind, sym("add")) or (al_eq(kind, sym("and")) or (al_eq(kind, sym("or")) or al_eq(kind, sym("xor")))))))
    lhs = (op_b if al_truthy(swap_p) else op_a)
    rhs = (op_a if al_truthy(swap_p) else op_b)
    l_var_p = al_eq(xa_air_v_op_tag(lhs), sym("var"))
    r_var_p = al_eq(xa_air_v_op_tag(rhs), sym("var"))
    l_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr) if al_truthy(l_var_p) else None)
    r_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr) if al_truthy(r_var_p) else None)
    dg = xa_be_a64_op_gpr_id(dst_xloc)
    lg = (xa_be_a64_op_gpr_id(l_xloc) if al_truthy(l_var_p) else -1)
    rg = (xa_be_a64_op_gpr_id(r_xloc) if al_truthy(r_var_p) else -1)
    r_imm_p = al_eq(xa_air_v_op_tag(rhs), sym("imm-i"))
    r_imm = (xa_air_v_op_arg1(rhs) if al_truthy(r_imm_p) else 0)
    is_addsub = (al_eq(kind, sym("add")) or al_eq(kind, sym("sub")))
    as_imm = (None if (not (al_truthy(r_imm_p) and al_truthy(is_addsub))) else (cons((sym("add-i") if al_eq(kind, sym("add")) else sym("sub-i")), r_imm) if ((r_imm >= 0) and (r_imm <= 4095)) else (cons((sym("sub-i") if al_eq(kind, sym("add")) else sym("add-i")), (0 - r_imm)) if ((r_imm < 0) and (r_imm >= -4095)) else (cons((sym("add-i12") if al_eq(kind, sym("add")) else sym("sub-i12")), al_div(r_imm, 4096)) if ((r_imm > 0) and (r_imm <= 16773120) and al_num_eq((r_imm % 4096), 0)) else (cons((sym("sub-i12") if al_eq(kind, sym("add")) else sym("add-i12")), al_div((0 - r_imm), 4096)) if ((r_imm < 0) and (r_imm >= -16773120) and al_num_eq(((0 - r_imm) % 4096), 0)) else None)))))
    bm = (xa_be_a64_encode_bitmask(r_imm) if (al_truthy(r_imm_p) and (al_eq(kind, sym("and")) or al_eq(kind, sym("or")) or al_eq(kind, sym("xor")))) else None)
    r_d = (dg if (dg >= 0) else 16)
    if (not (as_imm is None)):
        ra = (lg if (lg >= 0) else 16)
        __th_1 = (st if (lg >= 0) else xa_be_a64_load_op_gpr(lhs, ra, loc_map, vmap, fr, None, data_map, st))
        __th_2 = xa_be_a64_emit([head(as_imm), r_d, ra, tail(as_imm)], __th_1)
        __th_3 = xa_be_a64_wrap_reg_width(r_d, dty, True, __th_2)
        return xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
    elif (not (bm is None)):
        ra = (lg if (lg >= 0) else 16)
        base_bm = (lambda __xar_k: (sym("and-bm") if al_equal(__xar_k, sym("and")) else (sym("orr-bm") if al_equal(__xar_k, sym("or")) else sym("eor-bm"))))(kind)
        bm_op = (base_bm if al_num_eq(nth(0, bm), 1) else xa_be_a64_bm0_op(base_bm))
        __th_1 = (st if (lg >= 0) else xa_be_a64_load_op_gpr(lhs, ra, loc_map, vmap, fr, None, data_map, st))
        __th_2 = xa_be_a64_emit([bm_op, r_d, ra, nth(1, bm), nth(2, bm)], __th_1)
        __th_3 = xa_be_a64_wrap_reg_width(r_d, dty, True, __th_2)
        return xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
    elif ((lg >= 0) and (rg >= 0)):
        __th_1 = st
        __th_2 = xa_be_a64_emit([rr_op, r_d, lg, rg], __th_1)
        __th_3 = xa_be_a64_wrap_reg_width(r_d, dty, True, __th_2)
        return xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
    elif (lg >= 0):
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit([rr_op, r_d, lg, 16], __th_2)
        __th_4 = xa_be_a64_wrap_reg_width(r_d, dty, True, __th_3)
        return xa_be_a64_store_gpr(dst_xloc, r_d, __th_4)
    elif (rg >= 0):
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(lhs, 16, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit([rr_op, r_d, 16, rg], __th_2)
        __th_4 = xa_be_a64_wrap_reg_width(r_d, dty, True, __th_3)
        return xa_be_a64_store_gpr(dst_xloc, r_d, __th_4)
    else:
        t0 = xa_be_a64_pick_gpr_temp(([dg] if (dg >= 0) else None))
        tmp0 = xa_be_a64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1)
        __th_3 = xa_be_a64_load_op_gpr(lhs, t0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_a64_emit([rr_op, r_d, t0, 16], __th_4)
        __th_6 = xa_be_a64_wrap_reg_width(r_d, dty, True, __th_5)
        __th_7 = xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_6)
        return xa_be_a64_store_gpr(dst_xloc, r_d, __th_7)

# Overflow & Carry arithmetic: sets res_dst and NZCV; optionally materializes flag_dst
def xa_be_a64_emit_alu_ovf_core(op_kind, d_res, d_flag, mat_flag_p, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_a64_op_gpr_id(d_res)
    fg = (xa_be_a64_op_gpr_id(d_flag) if al_truthy(mat_flag_p) else 0)
    is_mul = al_eq(op_kind, sym("mul-ovf"))
    comm_p = ((al_eq(op_kind, sym("add-ovf")) or al_eq(op_kind, sym("add-c"))) and (al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) and al_bool((not al_eq(xa_air_v_op_tag(op_b), sym("imm-i"))))))
    lhs = (op_b if al_truthy(comm_p) else op_a)
    rhs = (op_a if al_truthy(comm_p) else op_b)
    a_var_p = al_eq(xa_air_v_op_tag(lhs), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(rhs), sym("var"))
    a_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_a64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_a64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    cc = (lambda __xar_k: ("vs" if al_equal(__xar_k, sym("add-ovf")) or al_equal(__xar_k, sym("sub-ovf")) else ("cs" if al_equal(__xar_k, sym("add-c")) else ("cc" if al_equal(__xar_k, sym("sub-c")) else "ne"))))(op_kind)
    if (not al_truthy(is_mul)):
        is_add = (al_eq(op_kind, sym("add-ovf")) or al_eq(op_kind, sym("add-c")))
        is_ovf = (al_eq(op_kind, sym("add-ovf")) or al_eq(op_kind, sym("sub-ovf")))
        b_imm_p = al_eq(xa_air_v_op_tag(rhs), sym("imm-i"))
        b_imm = (xa_air_v_op_arg1(rhs) if al_truthy(b_imm_p) else 0)
        imm_pair = (None if (not al_truthy(b_imm_p)) else (cons((sym("adds-i") if al_truthy(is_add) else sym("subs-i")), b_imm) if ((b_imm >= 0) and (b_imm <= 4095)) else (cons((sym("subs-i") if al_eq(op_kind, sym("add-ovf")) else sym("adds-i")), (0 - b_imm)) if (al_truthy(is_ovf) and (b_imm < 0) and (b_imm >= -4095)) else None)))
        rr_op = (sym("adds-r") if al_truthy(is_add) else sym("subs-r"))
        r_res = (dg if (dg >= 0) else 16)
        st1 = ((lambda ra: (lambda __th_1: xa_be_a64_emit([head(imm_pair), r_res, ra, tail(imm_pair)], __th_1))((st if (ag >= 0) else xa_be_a64_load_op_gpr(lhs, ra, loc_map, vmap, fr, None, data_map, st))))((ag if (ag >= 0) else 16)) if (not (imm_pair is None)) else (xa_be_a64_emit([rr_op, r_res, ag, bg], st) if ((ag >= 0) and (bg >= 0)) else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([rr_op, r_res, ag, 16], __th_2))(xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (ag >= 0) else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([rr_op, r_res, 16, bg], __th_2))(xa_be_a64_load_op_gpr(lhs, 16, loc_map, vmap, fr, None, data_map, __th_1)))(st) if (bg >= 0) else (lambda t0: (lambda tmp0: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_5))(xa_be_a64_emit([rr_op, r_res, t0, 16], __th_4)))(xa_be_a64_load_op_gpr(rhs, 16, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_a64_load_op_gpr(lhs, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1)))(st))(xa_be_a64_fr_tmp0(fr)))(xa_be_a64_pick_gpr_temp(([dg] if (dg >= 0) else None)))))))
        st2 = (xa_be_a64_store_gpr(d_res, r_res, st1) if (dg < 0) else st1)
        st3 = (st2 if (not al_truthy(mat_flag_p)) else (lambda r_flg: (lambda __th_1: (lambda __th_2: xa_be_a64_store_gpr(d_flag, r_flg, __th_2))(xa_be_a64_emit([sym("cset"), r_flg, cc], __th_1)))(st2))((fg if (fg >= 0) else 16)))
        return cons(cc, st3)
    else:
        tmp0 = xa_be_a64_fr_tmp0(fr)
        tmp1 = xa_be_a64_fr_tmp1(fr)
        forb0 = (lambda f0: (cons(dg, f0) if (dg >= 0) else f0))(([bg] if (bg >= 0) else None))
        t0 = (ag if (ag >= 0) else xa_be_a64_pick_gpr_temp(forb0))
        forb1 = ([t0, dg] if (dg >= 0) else [t0])
        t1 = (bg if (bg >= 0) else xa_be_a64_pick_gpr_temp(forb1))
        save_t0 = al_bool((ag < 0))
        save_t1 = (al_bool((bg < 0)) and al_bool((not al_num_eq(t1, t0))))
        r_res = (dg if (dg >= 0) else 17)
        s0 = (xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, st) if al_truthy(save_t0) else st)
        s1 = (xa_be_a64_emit_store_off(sym("x"), t1, 29, tmp1, 17, s0) if al_truthy(save_t1) else s0)
        s2 = (xa_be_a64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, s1) if al_truthy(save_t0) else s1)
        s3 = (xa_be_a64_load_op_gpr(op_b, t1, loc_map, vmap, fr, None, data_map, s2) if (bg < 0) else s2)
        s4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("cmp-r-asr63"), 16, r_res], __th_3))(xa_be_a64_emit([sym("mul"), r_res, t0, t1], __th_2)))(xa_be_a64_emit([sym("smulh"), 16, t0, t1], __th_1)))(s3)
        s5 = (xa_be_a64_emit_load_off(sym("x"), t1, 29, tmp1, 17, s4) if al_truthy(save_t1) else s4)
        s6 = (xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, s5) if al_truthy(save_t0) else s5)
        s7 = (xa_be_a64_store_gpr(d_res, r_res, s6) if (dg < 0) else s6)
        s8 = (s7 if (not al_truthy(mat_flag_p)) else (lambda r_flg: (lambda __th_1: (lambda __th_2: xa_be_a64_store_gpr(d_flag, r_flg, __th_2))(xa_be_a64_emit([sym("cset"), r_flg, "ne"], __th_1)))(s7))((fg if (fg >= 0) else 16)))
        return cons("ne", s8)

def xa_be_a64_swap_cc(cc):
    if al_equal(cc, "eq"):
        return "eq"
    elif al_equal(cc, "ne"):
        return "ne"
    elif al_equal(cc, "lt"):
        return "gt"
    elif al_equal(cc, "gt"):
        return "lt"
    elif al_equal(cc, "le"):
        return "ge"
    elif al_equal(cc, "ge"):
        return "le"
    elif (al_equal(cc, "lo") or al_equal(cc, "cc")):
        return "hi"
    elif al_equal(cc, "hi"):
        return "lo"
    elif al_equal(cc, "ls"):
        return "hs"
    elif (al_equal(cc, "hs") or al_equal(cc, "cs")):
        return "ls"
    else:
        return None

def xa_be_a64_emit_cmp_flags_cc(cc0, forbid, op_a0, op_b0, loc_map, vmap, fr, data_map, st):
    a_imm0 = (xa_air_v_op_arg1(op_a0) if al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) else None)
    swap_cc = (xa_be_a64_swap_cc(cc0) if ((not (cc0 is None)) and (not (a_imm0 is None)) and numberp(a_imm0) and (not f64p(a_imm0)) and (a_imm0 >= -4095) and (a_imm0 <= 4095) and al_eq(xa_air_v_op_tag(op_b0), sym("var"))) else None)
    cc = (cc0 if (swap_cc is None) else swap_cc)
    op_a = (op_a0 if (swap_cc is None) else op_b0)
    op_b = (op_b0 if (swap_cc is None) else op_a0)
    st1 = xa_be_a64_emit_cmp_flags(forbid, op_a, op_b, loc_map, vmap, fr, data_map, st)
    return cons(cc, st1)

# Emit an integer comparison (`cmp-i`, `cmn-i`, or `cmp-r`) into NZCV flags without clobbering live vregs.
def xa_be_a64_emit_cmp_flags(forbid, op_a, op_b, loc_map, vmap, fr, data_map, st):
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    a_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_truthy(a_var_p) else None)
    b_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    ag = (xa_be_a64_op_gpr_id(a_xloc) if al_truthy(a_var_p) else -1)
    bg = (xa_be_a64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    b_imm_p = al_eq(xa_air_v_op_tag(op_b), sym("imm-i"))
    b_imm = (xa_air_v_op_arg1(op_b) if al_truthy(b_imm_p) else 0)
    if ((ag >= 0) and al_truthy(b_imm_p) and (b_imm >= 0) and (b_imm <= 4095)):
        return xa_be_a64_emit([sym("cmp-i"), ag, b_imm], st)
    elif ((ag >= 0) and al_truthy(b_imm_p) and (b_imm < 0) and (b_imm >= -4095)):
        return xa_be_a64_emit([sym("cmn-i"), ag, (0 - b_imm)], st)
    elif ((ag >= 0) and (bg >= 0)):
        return xa_be_a64_emit([sym("cmp-r"), ag, bg], st)
    elif (ag >= 0):
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(op_b, 16, loc_map, vmap, fr, None, data_map, __th_1)
        return xa_be_a64_emit([sym("cmp-r"), ag, 16], __th_2)
    elif (al_truthy(b_imm_p) and (b_imm >= 0) and (b_imm <= 4095)):
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1)
        return xa_be_a64_emit([sym("cmp-i"), 16, b_imm], __th_2)
    elif (al_truthy(b_imm_p) and (b_imm < 0) and (b_imm >= -4095)):
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1)
        return xa_be_a64_emit([sym("cmn-i"), 16, (0 - b_imm)], __th_2)
    elif (bg >= 0):
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1)
        return xa_be_a64_emit([sym("cmp-r"), 16, bg], __th_2)
    else:
        t0 = xa_be_a64_pick_gpr_temp(forbid)
        tmp0 = xa_be_a64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1)
        __th_3 = xa_be_a64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2)
        __th_4 = xa_be_a64_load_op_gpr(op_b, 16, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_a64_emit([sym("cmp-r"), t0, 16], __th_4)
        return xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_5)

# Emit an integer comparison and materialize a 0/1 boolean via `cset`.
def xa_be_a64_emit_cmp_b1(cc, d_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_a64_op_gpr_id(d_xloc)
    cres = xa_be_a64_emit_cmp_flags_cc(cc, ([dg] if (dg >= 0) else None), op_a, op_b, loc_map, vmap, fr, data_map, st)
    eff_cc = head(cres)
    st1 = tail(cres)
    r_d = (dg if (dg >= 0) else 16)
    __th_1 = st1
    __th_2 = xa_be_a64_emit([sym("cset"), r_d, eff_cc], __th_1)
    return xa_be_a64_store_gpr(d_xloc, r_d, __th_2)

# Lower shifts with direct GPR sources when no input width normalization is needed.
def xa_be_a64_emit_shift(skind, dty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    dg = xa_be_a64_op_gpr_id(dst_xloc)
    r_d = (dg if (dg >= 0) else 16)
    is_shr = al_equal(skind, "shr")
    is_sar = al_equal(skind, "sar")
    sub64_rshift = ((al_equal(dty, "i8") or (al_equal(dty, "i16") or al_equal(dty, "i32"))) if al_truthy((is_shr if al_truthy(is_shr) else is_sar)) else None)
    a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"))
    b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"))
    ag = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) if al_truthy(a_var_p) else -1)
    bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) if al_truthy(b_var_p) else -1)
    if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")):
        cnt = (xa_air_v_op_arg1(op_b) % 64)
        direct = (al_bool((ag >= 0)) and (al_bool((not al_truthy(sub64_rshift))) and al_bool((cnt > 0))))
        ra = (ag if al_truthy(direct) else r_d)
        s0 = (st if al_truthy(direct) else xa_be_a64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st))
        s1 = (xa_be_a64_wrap_reg_width(r_d, dty, is_sar, s0) if al_truthy(sub64_rshift) else s0)
        s2 = (s1 if al_num_eq(cnt, 0) else (xa_be_a64_emit([sym("ubfm"), r_d, ra, al_wrap((64 - cnt)), al_wrap((63 - cnt))], s1) if al_equal(skind, "shl") else (xa_be_a64_emit([sym("ubfm"), r_d, ra, cnt, 63], s1) if al_truthy(is_shr) else xa_be_a64_emit([sym("sbfm"), r_d, ra, cnt, 63], s1))))
        __th_1 = s2
        __th_2 = xa_be_a64_wrap_reg_width(r_d, dty, True, __th_1)
        return xa_be_a64_store_gpr(dst_xloc, r_d, __th_2)
    else:
        vop = (sym("lslv") if al_equal(skind, "shl") else (sym("lsrv") if al_truthy(is_shr) else sym("asrv")))
        rb = (bg if (bg >= 0) else 17)
        s0 = (xa_be_a64_load_op_gpr(op_b, 17, loc_map, vmap, fr, None, data_map, st) if (bg < 0) else st)
        ra = (16 if al_truthy(sub64_rshift) else (ag if (ag >= 0) else 16))
        s1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_wrap_reg_width(16, dty, is_sar, __th_2))(xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, __th_1)))(s0) if al_truthy(sub64_rshift) else (xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, s0) if (ag < 0) else s0))
        s2 = (lambda __th_1: (lambda __th_2: xa_be_a64_wrap_reg_width(r_d, dty, True, __th_2))(xa_be_a64_emit([vop, r_d, ra, rb], __th_1)))(s1)
        return xa_be_a64_store_gpr(dst_xloc, r_d, s2)

# Signed/unsigned div/rem (AArch64 sdiv handles INT64_MIN/-1 -> INT64_MIN directly; must guard div0!)
def xa_be_a64_emit_divrem(opstr, d0_ty, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    signed_p = (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.srem"))
    rem_p = (al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem"))
    wty = str(d0_ty)
    dg = xa_be_a64_op_gpr_id(dst_xloc)
    ag = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_a), sym("var")) else -1)
    bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_b), sym("var")) else -1)
    need_t0 = (rem_p if al_truthy(rem_p) else (al_bool((ag < 0)) or al_bool((bg < 0))))
    forb = (lambda f0: (lambda f1: (cons(bg, f1) if (bg >= 0) else f1))((cons(ag, f0) if (ag >= 0) else f0)))(([dg] if (dg >= 0) else None))
    t0 = xa_be_a64_pick_gpr_temp(forb)
    t1 = xa_be_a64_pick_gpr_temp(cons(t0, forb))
    tmp0 = xa_be_a64_fr_tmp0(fr)
    tmp1 = xa_be_a64_fr_tmp1(fr)
    ra = (ag if ((ag >= 0) and (not (al_equal(wty, "i8") or al_equal(wty, "i16") or al_equal(wty, "i32")))) else t0)
    rb = (bg if ((bg >= 0) and (not (al_equal(wty, "i8") or al_equal(wty, "i16") or al_equal(wty, "i32")))) else t1)
    save_t0 = al_bool((not al_num_eq(ra, ag)))
    save_t1 = al_bool((not al_num_eq(rb, bg)))
    r_d = (dg if (dg >= 0) else 16)
    s0 = (xa_be_a64_emit_store_off(sym("x"), ra, 29, tmp0, 17, st) if al_truthy(save_t0) else st)
    s1 = (xa_be_a64_emit_store_off(sym("x"), rb, 29, tmp1, 17, s0) if al_truthy(save_t1) else s0)
    s2 = ((lambda __th_1: (lambda __th_2: xa_be_a64_wrap_reg_width(ra, wty, signed_p, __th_2))(xa_be_a64_load_op_gpr(op_a, ra, loc_map, vmap, fr, None, data_map, __th_1)))(s1) if al_truthy(save_t0) else s1)
    s3 = ((lambda __th_1: (lambda __th_2: xa_be_a64_wrap_reg_width(rb, wty, signed_p, __th_2))(xa_be_a64_load_op_gpr(op_b, rb, loc_map, vmap, fr, None, data_map, __th_1)))(s2) if al_truthy(save_t1) else s2)
    div_op = (sym("sdiv") if al_truthy(signed_p) else sym("udiv"))
    lz_r = xa_be_a64_new_lbl(".La_divz_", s3)
    ldivz = head(lz_r)
    s4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit_trap_call_cold("rt_div_zero", fr, __th_4))(xa_be_a64_emit_cold([sym("lbl"), ldivz], __th_3)))(xa_be_a64_emit([sym("bcond"), "eq", ldivz], __th_2)))(xa_be_a64_emit([sym("cmp-i"), rb, 0], __th_1)))(tail(lz_r))
    s5 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("msub"), r_d, 16, rb, ra], __th_2))(xa_be_a64_emit([div_op, 16, ra, rb], __th_1)))(s4) if al_truthy(rem_p) else xa_be_a64_emit([div_op, r_d, ra, rb], s4))
    s6 = xa_be_a64_wrap_reg_width(r_d, wty, True, s5)
    s7 = (xa_be_a64_emit_load_off(sym("x"), rb, 29, tmp1, 17, s6) if (al_truthy(save_t1) and (not al_num_eq(rb, r_d))) else s6)
    s8 = (xa_be_a64_emit_load_off(sym("x"), ra, 29, tmp0, 17, s7) if (al_truthy(save_t0) and (not al_num_eq(ra, r_d))) else s7)
    return xa_be_a64_store_gpr(dst_xloc, r_d, s8)

# Compute effective address (base + off) into `addr-reg` (never clobbers addr-reg before reading base/off)
def xa_be_a64_emit_addr_add(addr_reg, op_base, op_off, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    bg = (xa_be_a64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
    imm_off = (xa_air_v_op_arg1(op_off) if al_truthy(off_imm_p) else 0)
    if ((bg >= 0) and al_truthy(off_imm_p)):
        return xa_be_a64_emit_add_off(addr_reg, bg, imm_off, (16 if al_num_eq(addr_reg, 17) else 17), st)
    elif al_truthy(off_imm_p):
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
        return xa_be_a64_emit_add_off(addr_reg, addr_reg, imm_off, (16 if al_num_eq(addr_reg, 17) else 17), __th_2)
    else:
        o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
        og = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) if al_truthy(o_var_p) else -1)
        if (al_truthy(o_var_p) and (og >= 0) and (not al_num_eq(og, addr_reg))):
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_a64_emit([sym("add-r"), addr_reg, addr_reg, og], __th_2)
        else:
            t0 = xa_be_a64_pick_gpr_temp(([addr_reg, bg] if (bg >= 0) else [addr_reg]))
            tmp2 = xa_be_a64_fr_tmp2(fr)
            __th_1 = st
            __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp2, 17, __th_1)
            __th_3 = xa_be_a64_load_op_gpr(op_off, t0, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_a64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_3)
            __th_5 = xa_be_a64_emit([sym("add-r"), addr_reg, addr_reg, t0], __th_4)
            return xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp2, 17, __th_5)

# Load a typed value (f64/f32/b1/i8/i16/i32/i64/val) from `[base + disp]` with sign extension or b1 normalization.
def xa_be_a64_load_from_mem(dst_xloc, ty, base_reg, disp, fr, st):
    if al_equal(ty, "f64"):
        dx = xa_be_a64_op_fpr_id(dst_xloc)
        if (dx >= 0):
            return xa_be_a64_emit_load_off(sym("d"), dx, base_reg, disp, 17, st)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, base_reg, disp, 17, __th_1)
            return xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
    elif al_equal(ty, "f32"):
        dx = xa_be_a64_op_fpr_id(dst_xloc)
        if (dx >= 0):
            return xa_be_a64_emit_load_off(sym("s"), dx, base_reg, disp, 17, st)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_emit_load_off(sym("w"), 16, base_reg, disp, 17, __th_1)
            return xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
    elif al_equal(ty, "b1"):
        dg = xa_be_a64_op_gpr_id(dst_xloc)
        rd = (dg if (dg >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_emit_load_off(sym("b"), rd, base_reg, disp, 17, __th_1)
        __th_3 = xa_be_a64_emit([sym("cmp-i"), rd, 0], __th_2)
        __th_4 = xa_be_a64_emit([sym("cset"), rd, "ne"], __th_3)
        return xa_be_a64_store_gpr(dst_xloc, rd, __th_4)
    elif (al_equal(ty, "i8") or al_equal(ty, "i16") or al_equal(ty, "i32")):
        dg = xa_be_a64_op_gpr_id(dst_xloc)
        rd = (dg if (dg >= 0) else 16)
        wk = (sym("sb") if al_equal(ty, "i8") else (sym("sh") if al_equal(ty, "i16") else sym("sw")))
        __th_1 = st
        __th_2 = xa_be_a64_emit_load_off(wk, rd, base_reg, disp, 17, __th_1)
        return xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
    else:
        dg = xa_be_a64_op_gpr_id(dst_xloc)
        rd = (dg if (dg >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_emit_load_off(sym("x"), rd, base_reg, disp, 17, __th_1)
        return xa_be_a64_store_gpr(dst_xloc, rd, __th_2)

# Lower `l.load*`: emits zero-offset `ldar-*` for acquire/SC atomics, direct `[base + disp]`, or computed address.
def xa_be_a64_emit_load_ex(dst_xloc, args, dty, atom_p, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    bg = (xa_be_a64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) if al_truthy(o_var_p) else -1)
    if al_truthy(atom_p):
        dg = xa_be_a64_op_gpr_id(dst_xloc)
        rd = (dg if (dg >= 0) else 16)
        ldar_op = (sym("ldar-b") if (al_equal(mty, "b1") or al_equal(mty, "i8")) else (sym("ldar-h") if al_equal(mty, "i16") else (sym("ldar-w") if (al_equal(mty, "i32") or al_equal(mty, "f32")) else sym("ldar-x"))))
        s1 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit([ldar_op, rd, 16], __th_2))(xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)))(st)
        s2 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("cset"), rd, "ne"], __th_2))(xa_be_a64_emit([sym("cmp-i"), rd, 0], __th_1)))(s1) if al_equal(mty, "b1") else (xa_be_a64_wrap_reg_width(rd, mty, True, s1) if ((not al_truthy(zext_p)) and (al_equal(mty, "i8") or al_equal(mty, "i16") or al_equal(mty, "i32"))) else s1))
        return xa_be_a64_store_gpr(dst_xloc, rd, s2)
    elif ((bg >= 0) and al_truthy(off_imm_p)):
        disp = xa_air_v_op_arg1(op_off)
        if (al_truthy(zext_p) and (al_equal(mty, "i8") or al_equal(mty, "i16") or al_equal(mty, "i32"))):
            dg = xa_be_a64_op_gpr_id(dst_xloc)
            rd = (dg if (dg >= 0) else 16)
            wk = (sym("b") if al_equal(mty, "i8") else (sym("h") if al_equal(mty, "i16") else sym("w")))
            __th_1 = st
            __th_2 = xa_be_a64_emit_load_off(wk, rd, bg, disp, 17, __th_1)
            return xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        else:
            return xa_be_a64_load_from_mem(dst_xloc, mty, bg, disp, fr, st)
    elif al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, og)):
        if (al_equal(mty, "f64") or al_equal(mty, "f32")):
            dx = xa_be_a64_op_fpr_id(dst_xloc)
            fop = (sym("ldr-rd") if al_equal(mty, "f64") else sym("ldr-rs"))
            gop = (sym("ldr-rx") if al_equal(mty, "f64") else sym("ldr-rw"))
            if (dx >= 0):
                return xa_be_a64_emit([fop, dx, bg, og, 0], st)
            else:
                __th_1 = st
                __th_2 = xa_be_a64_emit([gop, 16, bg, og, 0], __th_1)
                return xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
        elif al_equal(mty, "b1"):
            dg = xa_be_a64_op_gpr_id(dst_xloc)
            rd = (dg if (dg >= 0) else 16)
            __th_1 = st
            __th_2 = xa_be_a64_emit([sym("ldr-rb"), rd, bg, og, 0], __th_1)
            __th_3 = xa_be_a64_emit([sym("cmp-i"), rd, 0], __th_2)
            __th_4 = xa_be_a64_emit([sym("cset"), rd, "ne"], __th_3)
            return xa_be_a64_store_gpr(dst_xloc, rd, __th_4)
        else:
            dg = xa_be_a64_op_gpr_id(dst_xloc)
            rd = (dg if (dg >= 0) else 16)
            lop = ((sym("ldr-rb") if al_truthy(zext_p) else sym("ldrsb-rx")) if al_equal(mty, "i8") else ((sym("ldr-rh") if al_truthy(zext_p) else sym("ldrsh-rx")) if al_equal(mty, "i16") else ((sym("ldr-rw") if al_truthy(zext_p) else sym("ldrsw-rx")) if al_equal(mty, "i32") else sym("ldr-rx"))))
            __th_1 = st
            __th_2 = xa_be_a64_emit([lop, rd, bg, og, 0], __th_1)
            return xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
    else:
        s1 = xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, st)
        if (al_truthy(zext_p) and (al_equal(mty, "i8") or al_equal(mty, "i16") or al_equal(mty, "i32"))):
            dg = xa_be_a64_op_gpr_id(dst_xloc)
            rd = (dg if (dg >= 0) else 16)
            wk = (sym("b") if al_equal(mty, "i8") else (sym("h") if al_equal(mty, "i16") else sym("w")))
            __th_1 = s1
            __th_2 = xa_be_a64_emit_load_off(wk, rd, 16, 0, 17, __th_1)
            return xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        else:
            return xa_be_a64_load_from_mem(dst_xloc, mty, 16, 0, fr, s1)

def xa_be_a64_emit_load(dst_xloc, args, dty, atom_p, loc_map, vmap, fr, data_map, st):
    return xa_be_a64_emit_load_ex(dst_xloc, args, dty, atom_p, None, loc_map, vmap, fr, data_map, st)

# Load an operand into an FPR using `tmp-gpr` for constants, narrowing f64 immediates via `fcvt-sd` for f32.
def xa_be_a64_load_op_fpr_typed_with_tmp(op, ety, freg, tmp_gpr, loc_map, vmap, fr, data_map, st):
    st1 = xa_be_a64_load_op_fpr_with_tmp(op, freg, tmp_gpr, loc_map, vmap, fr, data_map, st)
    if (al_equal(ety, "f32") and (not al_eq(xa_air_v_op_tag(op), sym("var")))):
        return xa_be_a64_emit([sym("fcvt-sd"), freg, freg], st1)
    else:
        return st1

# Load an operand into an FPR with f32 immediate narrowing, using default scratch `x16`.
def xa_be_a64_load_op_fpr_typed(op, ety, freg, loc_map, vmap, fr, data_map, st):
    return xa_be_a64_load_op_fpr_typed_with_tmp(op, ety, freg, 16, loc_map, vmap, fr, data_map, st)

# Store a typed value to `[base + disp]`, emitting `stlr-*` for release/SC atomics without clobbering `base`.
def xa_be_a64_store_to_mem(ty, base_reg, disp, op_val, atom_p, loc_map, vmap, fr, data_map, st):
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    v_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr) if al_truthy(v_var_p) else None)
    vg = (xa_be_a64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    vx = (xa_be_a64_op_fpr_id(v_xloc) if al_truthy(v_var_p) else -1)
    ctmp = (17 if al_num_eq(base_reg, 16) else 16)
    if al_truthy(atom_p):
        areg = (16 if al_num_eq(base_reg, 17) else 17)
        stlr_op = (sym("stlr-b") if (al_equal(ty, "b1") or al_equal(ty, "i8")) else (sym("stlr-h") if al_equal(ty, "i16") else (sym("stlr-w") if (al_equal(ty, "i32") or al_equal(ty, "f32")) else sym("stlr-x"))))
        t0 = xa_be_a64_pick_gpr_temp([base_reg])
        tmp1 = xa_be_a64_fr_tmp1(fr)
        s0 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, st)
        s1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fmov-xs"), t0, 30], __th_2))(xa_be_a64_load_op_fpr_typed_with_tmp(op_val, "f32", 30, ctmp, loc_map, vmap, fr, data_map, __th_1)))(s0) if al_equal(ty, "f32") else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fmov-xd"), t0, 30], __th_2))(xa_be_a64_load_op_fpr_with_tmp(op_val, 30, ctmp, loc_map, vmap, fr, data_map, __th_1)))(s0) if al_equal(ty, "f64") else xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, s0)))
        s2 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("cset"), t0, "ne"], __th_2))(xa_be_a64_emit([sym("cmp-i"), t0, 0], __th_1)))(s1) if al_equal(ty, "b1") else s1)
        __th_1 = s2
        __th_2 = xa_be_a64_emit_add_off(areg, base_reg, disp, (16 if al_num_eq(areg, 17) else 17), __th_1)
        __th_3 = xa_be_a64_emit([stlr_op, t0, areg], __th_2)
        return xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, __th_3)
    elif al_equal(ty, "f64"):
        if (vx >= 0):
            return xa_be_a64_emit_store_off(sym("d"), vx, base_reg, disp, (16 if al_num_eq(base_reg, 17) else 17), st)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_load_op_fpr_with_tmp(op_val, 30, ctmp, loc_map, vmap, fr, data_map, __th_1)
            return xa_be_a64_emit_store_off(sym("d"), 30, base_reg, disp, (16 if al_num_eq(base_reg, 17) else 17), __th_2)
    elif al_equal(ty, "f32"):
        if (vx >= 0):
            return xa_be_a64_emit_store_off(sym("s"), vx, base_reg, disp, (16 if al_num_eq(base_reg, 17) else 17), st)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_load_op_fpr_typed_with_tmp(op_val, "f32", 30, ctmp, loc_map, vmap, fr, data_map, __th_1)
            return xa_be_a64_emit_store_off(sym("s"), 30, base_reg, disp, (16 if al_num_eq(base_reg, 17) else 17), __th_2)
    elif al_equal(ty, "b1"):
        th = (16 if al_num_eq(base_reg, 17) else 17)
        if (not al_num_eq(base_reg, 16)):
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(op_val, 16, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_2)
            __th_4 = xa_be_a64_emit([sym("cset"), 16, "ne"], __th_3)
            return xa_be_a64_emit_store_off(sym("b"), 16, base_reg, disp, 17, __th_4)
        else:
            t0 = xa_be_a64_pick_gpr_temp([base_reg])
            tmp1 = xa_be_a64_fr_tmp1(fr)
            __th_1 = st
            __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, __th_1)
            __th_3 = xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_a64_emit([sym("cmp-i"), t0, 0], __th_3)
            __th_5 = xa_be_a64_emit([sym("cset"), t0, "ne"], __th_4)
            __th_6 = xa_be_a64_emit_store_off(sym("b"), t0, base_reg, disp, th, __th_5)
            return xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, __th_6)
    else:
        wk = (sym("b") if al_equal(ty, "i8") else (sym("h") if al_equal(ty, "i16") else (sym("w") if al_equal(ty, "i32") else sym("x"))))
        th = (16 if al_num_eq(base_reg, 17) else 17)
        if (vg >= 0):
            return xa_be_a64_emit_store_off(wk, vg, base_reg, disp, th, st)
        elif (al_eq(xa_air_v_op_tag(op_val), sym("imm-i")) and al_equal(xa_air_v_op_arg1(op_val), 0)):
            return xa_be_a64_emit_store_off(wk, 31, base_reg, disp, th, st)
        elif (not al_num_eq(base_reg, 16)):
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(op_val, 16, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_a64_emit_store_off(wk, 16, base_reg, disp, 17, __th_2)
        elif (al_truthy(xa_be_a64_off_direct_p(disp, xa_be_a64_wk_scale(wk))) and (al_eq(xa_air_v_op_tag(op_val), sym("imm-i")) or al_eq(xa_air_v_op_tag(op_val), sym("imm-nil")))):
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(op_val, 17, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_a64_emit_store_off(wk, 17, base_reg, disp, 17, __th_2)
        else:
            t0 = xa_be_a64_pick_gpr_temp([base_reg])
            tmp1 = xa_be_a64_fr_tmp1(fr)
            __th_1 = st
            __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, __th_1)
            __th_3 = xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_a64_emit_store_off(wk, t0, base_reg, disp, th, __th_3)
            return xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, __th_4)

# Lower `l.store` / `l.store.rel` / `l.store.sc` via direct `[base + disp]` or computed address in `x16`.
def xa_be_a64_emit_store(args, atom_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else (("val" if (xa_air_v_op_arg1(op_val) in vmap) else "i64") if al_eq(xa_air_v_op_tag(op_val), sym("var")) else "i64")))
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    b_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr) if al_truthy(b_var_p) else None)
    bg = (xa_be_a64_op_gpr_id(b_xloc) if al_truthy(b_var_p) else -1)
    off_imm_p = al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))
    o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"))
    og = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) if al_truthy(o_var_p) else -1)
    if ((bg >= 0) and al_truthy(off_imm_p) and (not al_truthy(atom_p))):
        return xa_be_a64_store_to_mem(mty, bg, xa_air_v_op_arg1(op_off), op_val, None, loc_map, vmap, fr, data_map, st)
    elif ((not al_truthy(atom_p)) and al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, og)) and (not al_equal(mty, "b1")) and (not al_equal(mty, "f64")) and (not al_equal(mty, "f32"))):
        v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
        vg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)) if al_truthy(v_var_p) else -1)
        sop = (sym("str-rb") if al_equal(mty, "i8") else (sym("str-rh") if al_equal(mty, "i16") else (sym("str-rw") if al_equal(mty, "i32") else sym("str-rx"))))
        if (vg >= 0):
            return xa_be_a64_emit([sop, vg, bg, og, 0], st)
        elif (al_eq(xa_air_v_op_tag(op_val), sym("imm-i")) and al_equal(xa_air_v_op_arg1(op_val), 0)):
            return xa_be_a64_emit([sop, 31, bg, og, 0], st)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(op_val, 16, loc_map, vmap, fr, None, data_map, __th_1)
            return xa_be_a64_emit([sop, 16, bg, og, 0], __th_2)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_a64_store_to_mem(mty, 16, 0, op_val, atom_p, loc_map, vmap, fr, data_map, __th_2)

# Compute indexed byte address `base + idx * scale + disp` into `areg` without clobbering live vregs.
def xa_be_a64_emit_idx_addr(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st):
    b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"))
    bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) if al_truthy(b_var_p) else -1)
    sc_var_p = (al_bool((not (op_sc is None))) and al_eq(xa_air_v_op_tag(op_sc), sym("var")))
    sg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr)) if al_truthy(sc_var_p) else -1)
    disp_var_p = (al_bool((not (op_disp is None))) and al_eq(xa_air_v_op_tag(op_disp), sym("var")))
    dg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr)) if al_truthy(disp_var_p) else -1)
    sc_imm_p = (al_bool((not (op_sc is None))) and al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")))
    sc_val = (8 if (op_sc is None) else (xa_air_v_op_arg1(op_sc) if al_truthy(sc_imm_p) else -1))
    disp_imm_p = (al_bool((op_disp is None)) or al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")))
    disp_val = (xa_air_v_op_arg1(op_disp) if ((not (op_disp is None)) and al_truthy(disp_imm_p)) else 0)
    forb0 = ([areg, bg] if (bg >= 0) else [areg])
    forb1 = (cons(sg, forb0) if (sg >= 0) else forb0)
    forb = (cons(dg, forb1) if (dg >= 0) else forb1)
    t0 = xa_be_a64_pick_gpr_temp(forb)
    tmp1 = xa_be_a64_fr_tmp1(fr)
    s0 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp1, 17, st)
    s1 = xa_be_a64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, None, data_map, s0)
    s2 = (s1 if al_num_eq(sc_val, 1) else (xa_be_a64_emit([sym("ubfm"), t0, t0, 63, 62], s1) if al_num_eq(sc_val, 2) else (xa_be_a64_emit([sym("ubfm"), t0, t0, 62, 61], s1) if al_num_eq(sc_val, 4) else (xa_be_a64_emit([sym("ubfm"), t0, t0, 61, 60], s1) if al_num_eq(sc_val, 8) else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("mul"), t0, t0, 17], __th_2))(xa_be_a64_emit_imm64(17, sc_val, __th_1)))(s1) if (sc_val >= 0) else (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("mul"), t0, t0, 17], __th_2))(xa_be_a64_load_op_gpr(op_sc, 17, loc_map, vmap, fr, None, data_map, __th_1)))(s1))))))
    s3 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("add-r"), t0, t0, 17], __th_2))(xa_be_a64_load_op_gpr(op_disp, 17, loc_map, vmap, fr, None, data_map, __th_1)))(s2) if ((not (op_disp is None)) and (not al_truthy(disp_imm_p))) else s2)
    s4 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("add-r"), areg, areg, t0], __th_2))(xa_be_a64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, __th_1)))(s3)
    s5 = (xa_be_a64_emit_add_off(areg, areg, disp_val, 17, s4) if (al_truthy(disp_imm_p) and (not al_equal(disp_val, 0))) else s4)
    return xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp1, 17, s5)

# Test whether an optional indexed-memory displacement operand is absent or immediate zero.
def xa_be_a64_zero_disp_p(op_disp):
    return (al_bool((op_disp is None)) or (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) and al_bool(al_num_eq(xa_air_v_op_arg1(op_disp), 0))))

# Extract an i32-bounded immediate displacement for indexed addressing, or nil if dynamic.
def xa_be_a64_disp_imm(op_disp):
    if (op_disp is None):
        return 0
    elif (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) and al_truthy(xa_be_a64_i32_fits(xa_air_v_op_arg1(op_disp)))):
        return xa_air_v_op_arg1(op_disp)
    else:
        return None

# Extract an immediate index scale factor (defaulting to 8 when omitted), or -1 if dynamic.
def xa_be_a64_imm_scale(op_sc):
    if (op_sc is None):
        return 8
    elif al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")):
        return xa_air_v_op_arg1(op_sc)
    else:
        return -1

# Verify base and index GPRs are valid non-scratch registers (0..30 excluding x16/x17) for register-offset loads/stores.
def xa_be_a64_reg_off_regs_ok_p(bg, ig):
    return (al_bool((bg >= 0)) and (al_bool((bg <= 30)) and (al_bool((not al_num_eq(bg, 16))) and (al_bool((not al_num_eq(bg, 17))) and (al_bool((ig >= 0)) and (al_bool((ig <= 30)) and (al_bool((not al_num_eq(ig, 16))) and al_bool((not al_num_eq(ig, 17))))))))))

# Return the natural byte width (1, 2, 4, or 8) of an AIR scalar memory type.
def xa_be_a64_mty_access_size(mty):
    if (al_equal(mty, "f64") or al_equal(mty, "i64") or al_equal(mty, "val") or al_equal(mty, "ptr")):
        return 8
    elif (al_equal(mty, "f32") or al_equal(mty, "i32")):
        return 4
    elif al_equal(mty, "i16"):
        return 2
    elif (al_equal(mty, "i8") or al_equal(mty, "b1")):
        return 1
    else:
        return 8

# Lower `l.loadx` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset loads when scale is 1 or access-size.
def xa_be_a64_emit_loadx_ex(dst_xloc, args, dty, zext_p, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    mty = str((xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else dty))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_idx = nth(1, rem)
    nrem = xa_list_len(rem)
    op_sc = (nth(2, rem) if (nrem >= 3) else None)
    op_disp = (nth(3, rem) if (nrem >= 4) else None)
    bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_base), sym("var")) else -1)
    ig = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_idx), sym("var")) else -1)
    sc_val = xa_be_a64_imm_scale(op_sc)
    asz = xa_be_a64_mty_access_size(mty)
    disp_val = xa_be_a64_disp_imm(op_disp)
    regoff_ok = ((al_bool((not (disp_val is None))) and (al_bool(al_num_eq(sc_val, 1)) or al_bool(al_num_eq(sc_val, asz)))) if al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, ig)) else None)
    sbit = (0 if al_num_eq(sc_val, 1) else 1)
    if al_truthy(regoff_ok):
        has_disp = al_bool((not al_num_eq(disp_val, 0)))
        base = (16 if al_truthy(has_disp) else bg)
        st0 = (xa_be_a64_emit_add_off(16, bg, disp_val, 17, st) if al_truthy(has_disp) else st)
        if (al_equal(mty, "f64") or al_equal(mty, "f32")):
            dx = xa_be_a64_op_fpr_id(dst_xloc)
            fop = (sym("ldr-rd") if al_equal(mty, "f64") else sym("ldr-rs"))
            gop = (sym("ldr-rx") if al_equal(mty, "f64") else sym("ldr-rw"))
            if (dx >= 0):
                return xa_be_a64_emit([fop, dx, base, ig, sbit], st0)
            else:
                __th_1 = st0
                __th_2 = xa_be_a64_emit([gop, 16, base, ig, sbit], __th_1)
                return xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
        elif al_equal(mty, "b1"):
            dg = xa_be_a64_op_gpr_id(dst_xloc)
            rd = (dg if (dg >= 0) else 16)
            __th_1 = st0
            __th_2 = xa_be_a64_emit([sym("ldr-rb"), rd, base, ig, 0], __th_1)
            __th_3 = xa_be_a64_emit([sym("cmp-i"), rd, 0], __th_2)
            __th_4 = xa_be_a64_emit([sym("cset"), rd, "ne"], __th_3)
            return xa_be_a64_store_gpr(dst_xloc, rd, __th_4)
        else:
            dg = xa_be_a64_op_gpr_id(dst_xloc)
            rd = (dg if (dg >= 0) else 16)
            lop = ((sym("ldr-rb") if al_truthy(zext_p) else sym("ldrsb-rx")) if al_equal(mty, "i8") else ((sym("ldr-rh") if al_truthy(zext_p) else sym("ldrsh-rx")) if al_equal(mty, "i16") else ((sym("ldr-rw") if al_truthy(zext_p) else sym("ldrsw-rx")) if al_equal(mty, "i32") else sym("ldr-rx"))))
            __th_1 = st0
            __th_2 = xa_be_a64_emit([lop, rd, base, ig, sbit], __th_1)
            return xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
    else:
        s1 = xa_be_a64_emit_idx_addr(16, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st)
        if (al_truthy(zext_p) and (al_equal(mty, "i8") or al_equal(mty, "i16") or al_equal(mty, "i32"))):
            dg = xa_be_a64_op_gpr_id(dst_xloc)
            rd = (dg if (dg >= 0) else 16)
            wk = (sym("b") if al_equal(mty, "i8") else (sym("h") if al_equal(mty, "i16") else sym("w")))
            __th_1 = s1
            __th_2 = xa_be_a64_emit_load_off(wk, rd, 16, 0, 17, __th_1)
            return xa_be_a64_store_gpr(dst_xloc, rd, __th_2)
        else:
            return xa_be_a64_load_from_mem(dst_xloc, mty, 16, 0, fr, s1)

def xa_be_a64_emit_loadx(dst_xloc, args, dty, loc_map, vmap, fr, data_map, st):
    return xa_be_a64_emit_loadx_ex(dst_xloc, args, dty, None, loc_map, vmap, fr, data_map, st)

# Lower `l.storex` using native AArch64 `[Xn, Xm, LSL #scale]` register-offset stores when scale is 1 or access-size.
def xa_be_a64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st):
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
    bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_base), sym("var")) else -1)
    ig = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_idx), sym("var")) else -1)
    sc_val = xa_be_a64_imm_scale(op_sc)
    asz = xa_be_a64_mty_access_size(mty)
    disp_val = xa_be_a64_disp_imm(op_disp)
    regoff_ok = ((al_bool((not (disp_val is None))) and (al_bool(al_num_eq(sc_val, 1)) or al_bool(al_num_eq(sc_val, asz)))) if al_truthy(xa_be_a64_reg_off_regs_ok_p(bg, ig)) else None)
    sbit = (0 if al_num_eq(sc_val, 1) else 1)
    if al_truthy(regoff_ok):
        has_disp = al_bool((not al_num_eq(disp_val, 0)))
        base = (16 if al_truthy(has_disp) else bg)
        v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
        v_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr) if al_truthy(v_var_p) else None)
        vg = (xa_be_a64_op_gpr_id(v_xloc) if al_truthy(v_var_p) else -1)
        vx = (xa_be_a64_op_fpr_id(v_xloc) if al_truthy(v_var_p) else -1)
        vtmp = (17 if al_truthy(has_disp) else 16)
        if (al_equal(mty, "f64") or al_equal(mty, "f32")):
            fop = (sym("str-rd") if al_equal(mty, "f64") else sym("str-rs"))
            if (vx >= 0):
                st0 = (xa_be_a64_emit_add_off(16, bg, disp_val, 17, st) if al_truthy(has_disp) else st)
                return xa_be_a64_emit([fop, vx, base, ig, sbit], st0)
            else:
                st0 = xa_be_a64_load_op_fpr_typed_with_tmp(op_val, mty, 30, 16, loc_map, vmap, fr, data_map, st)
                __th_1 = (xa_be_a64_emit_add_off(16, bg, disp_val, 17, st0) if al_truthy(has_disp) else st0)
                return xa_be_a64_emit([fop, 30, base, ig, sbit], __th_1)
        elif al_equal(mty, "b1"):
            st0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("cset"), vtmp, "ne"], __th_3))(xa_be_a64_emit([sym("cmp-i"), vtmp, 0], __th_2)))(xa_be_a64_load_op_gpr(op_val, vtmp, loc_map, vmap, fr, None, data_map, __th_1)))(st)
            __th_1 = (xa_be_a64_emit_add_off(16, bg, disp_val, 17, st0) if al_truthy(has_disp) else st0)
            return xa_be_a64_emit([sym("str-rb"), vtmp, base, ig, 0], __th_1)
        else:
            sop = (sym("str-rb") if al_equal(mty, "i8") else (sym("str-rh") if al_equal(mty, "i16") else (sym("str-rw") if al_equal(mty, "i32") else sym("str-rx"))))
            if (vg >= 0):
                st0 = (xa_be_a64_emit_add_off(16, bg, disp_val, 17, st) if al_truthy(has_disp) else st)
                return xa_be_a64_emit([sop, vg, base, ig, sbit], st0)
            else:
                st0 = xa_be_a64_load_op_gpr(op_val, vtmp, loc_map, vmap, fr, None, data_map, st)
                __th_1 = (xa_be_a64_emit_add_off(16, bg, disp_val, 17, st0) if al_truthy(has_disp) else st0)
                return xa_be_a64_emit([sop, vtmp, base, ig, sbit], __th_1)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_emit_idx_addr(16, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_1)
        return xa_be_a64_store_to_mem(mty, 16, 0, op_val, None, loc_map, vmap, fr, data_map, __th_2)

# Lower `l.store.wb`: write slot, fast-skip fixnums/nil and nursery-only writes when no arena is active,
# and call `rt_rem_slot` only for old-gen or arena-active pointer writes.
def xa_be_a64_emit_store_wb(args, loc_map, vmap, fr, data_map, st):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    op_base = nth(0, rem)
    op_off = nth(1, rem)
    op_val = nth(2, rem)
    v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"))
    vg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)) if al_truthy(v_var_p) else -1)
    tmp0 = xa_be_a64_fr_tmp0(fr)
    lskip_r = xa_be_a64_new_lbl(".Lwbs_", st)
    lskip = head(lskip_r)
    lcall_r = xa_be_a64_new_lbl(".Lwbc_", tail(lskip_r))
    lcall = head(lcall_r)
    st1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_load_off(sym("x"), 1, 29, tmp0, 17, __th_3))(xa_be_a64_emit_addr_add(0, op_base, op_off, loc_map, vmap, fr, data_map, __th_2)))(xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp0, 17, __th_1)))(tail(lcall_r)) if al_num_eq(vg, 0) else (lambda __th_1: (lambda __th_2: xa_be_a64_load_op_gpr(op_val, 1, loc_map, vmap, fr, None, data_map, __th_2))(xa_be_a64_emit_addr_add(0, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)))(tail(lcall_r)))
    __th_1 = st1
    __th_2 = xa_be_a64_emit([sym("str-x"), 1, 0, 0], __th_1)
    __th_3 = xa_be_a64_emit([sym("tst-bm"), 1, 0, 2], __th_2)
    __th_4 = xa_be_a64_emit([sym("bcond"), "eq", lskip], __th_3)
    __th_5 = xa_be_a64_emit([sym("cmp-i"), 1, 7], __th_4)
    __th_6 = xa_be_a64_emit([sym("bcond"), "eq", lskip], __th_5)
    __th_7 = xa_be_a64_emit([sym("ldr-x"), 16, 28, 16], __th_6)
    __th_8 = xa_be_a64_emit([sym("sub-r"), 16, 0, 16], __th_7)
    __th_9 = xa_be_a64_emit([sym("ldr-x"), 17, 28, 32], __th_8)
    __th_10 = xa_be_a64_emit([sym("cmp-r"), 16, 17], __th_9)
    __th_11 = xa_be_a64_emit([sym("bcond"), "cs", lcall], __th_10)
    __th_12 = xa_be_a64_emit_load_off(sym("x"), 16, 28, 65496, 17, __th_11)
    __th_13 = xa_be_a64_emit([sym("cbnz"), 16, lcall], __th_12)
    __th_14 = xa_be_a64_emit([sym("lbl"), lskip], __th_13)
    __th_15 = xa_be_a64_emit_cold([sym("lbl"), lcall], __th_14)
    __th_16 = xa_be_a64_emit_cold([sym("bl"), "rt_rem_slot"], __th_15)
    return xa_be_a64_emit_cold([sym("b"), lskip], __th_16)

# Emit fast bump-pointer allocation (`x27`/`x26`) for constant 8B-aligned sizes, supporting batched
# nursery checks (`alloc-batch-total` / `alloc-batch-member`) and cold `rt_alloc` fallback.
def xa_be_a64_emit_alloc_const_fast(dst_xloc, n, ntot, hdr, batch_member_p, st):
    dg = xa_be_a64_op_gpr_id(dst_xloc)
    r_dst = (dg if (dg >= 0) else 0)
    if al_truthy(batch_member_p):
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("mov-rr"), r_dst, 27], __th_1)
        __th_3 = xa_be_a64_emit_add_off(27, 27, n, 16, __th_2)
        __th_4 = xa_be_a64_emit_imm64(16, hdr, __th_3)
        __th_5 = xa_be_a64_emit([sym("str-x"), 16, r_dst, 0], __th_4)
        return xa_be_a64_store_gpr(dst_xloc, r_dst, __th_5)
    else:
        lslow_r = xa_be_a64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_a64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        st1a = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit([sym("mov-rr"), r_dst, 27], __th_4))(xa_be_a64_emit([sym("bcond"), "hi", lslow], __th_3)))(xa_be_a64_emit([sym("cmp-r"), 16, 26], __th_2)))(xa_be_a64_emit_add_off(16, 27, ntot, 17, __th_1)))(tail(ldone_r))
        st1 = (xa_be_a64_emit([sym("mov-rr"), 27, 16], st1a) if al_num_eq(ntot, n) else xa_be_a64_emit_add_off(27, 27, n, 17, st1a))
        st2 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit_cold([sym("mov-rr"), 0, 27], __th_2))(xa_be_a64_emit_cold([sym("lbl"), lslow], __th_1)))(st1)
        st2b = [nth(0, st2), xa_be_a64_emit_imm64_onto(0, ntot, nth(1, st2)), nth(2, st2)]
        st2c = xa_be_a64_emit_cold([sym("bl"), "rt_alloc"], st2b)
        st3 = ((lambda c3: [nth(0, st2c), c3, nth(2, st2c)])(xa_be_a64_emit_add_off_onto(27, 0, n, 17, nth(1, st2c))) if (ntot > n) else st2c)
        st4 = (st3 if al_num_eq(r_dst, 0) else xa_be_a64_emit_cold([sym("mov-rr"), r_dst, 0], st3))
        st5 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit([sym("str-x"), 16, r_dst, 0], __th_4))(xa_be_a64_emit_imm64(16, hdr, __th_3)))(xa_be_a64_emit([sym("lbl"), ldone], __th_2)))(xa_be_a64_emit_cold([sym("b"), ldone], __th_1)))(st4)
        return xa_be_a64_store_gpr(dst_xloc, r_dst, st5)

# Lower `l.alloc` and `l.alloc.fill`: const bump fast path or dynamic bounds/alignment check,
# cold `rt_alloc` slow path, fill loop, and conditional old-gen/arena write-barrier recording.
def xa_be_a64_emit_alloc(dst_xloc, args, attrs, fill_p, valtbl, loc_map, vmap, fr, data_map, st):
    op_sz = nth(0, args)
    op_hdr = nth(1, args)
    sz_imm_p = (xa_be_a64_i32_fits(xa_air_v_op_arg1(op_sz)) if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i")) else None)
    imm_raw_sz = (xa_air_v_op_arg1(op_sz) if al_truthy(sz_imm_p) else 0)
    imm_oob = ((al_bool((imm_raw_sz < 0)) or al_bool((imm_raw_sz > 536870912))) if al_truthy(sz_imm_p) else None)
    imm_eff_sz = ((lambda a: (8 if (a < 8) else a))(xa_be_a64_align_up(imm_raw_sz, 8)) if (al_truthy(sz_imm_p) and (not al_truthy(imm_oob))) else 0)
    const_fast_p = (((al_bool((not al_truthy(imm_oob))) and (al_bool((imm_raw_sz > 0)) and (al_bool(al_num_eq((imm_raw_sz % 8), 0)) and al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i"))))) if al_truthy(sz_imm_p) else None) if (not al_truthy(fill_p)) else None)
    if al_truthy(const_fast_p):
        batch_member_p = xa_be_a64_attr_flag_p(attrs, "alloc-batch-member")
        bt_h = xa_air_v_get_attr(attrs, "alloc-batch-total")
        ntot = (tail(bt_h) if ((not (bt_h is None)) and numberp(tail(bt_h)) and (tail(bt_h) >= imm_eff_sz) and (tail(bt_h) <= 32768)) else imm_eff_sz)
        return xa_be_a64_emit_alloc_const_fast(dst_xloc, imm_eff_sz, ntot, xa_air_v_op_arg1(op_hdr), batch_member_p, st)
    else:
        op_fill = (nth(2, args) if al_truthy(fill_p) else None)
        val_fill_p = ((lambda ft: ((lambda fty: (al_bool((fty is None)) or al_equal(str(fty), "val")))(xa_air_v_op_type(op_fill, valtbl)) if al_eq(ft, sym("var")) else (al_eq(ft, sym("imm-nil")) or (al_eq(ft, sym("imm-t")) or (al_eq(ft, sym("imm-sym")) or (al_eq(ft, sym("imm-str")) or (al_eq(ft, sym("imm-data")) or al_eq(ft, sym("imm-quote")))))))))(xa_air_v_op_tag(op_fill)) if al_truthy(fill_p) else None)
        lslow_r = xa_be_a64_new_lbl(".Lalslow_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_a64_new_lbl(".Laldon_", tail(lslow_r))
        ldone = head(ldone_r)
        tmp0 = xa_be_a64_fr_tmp0(fr)
        tmp1 = xa_be_a64_fr_tmp1(fr)
        tmp2 = xa_be_a64_fr_tmp2(fr)
        tmp3 = xa_be_a64_fr_tmp3(fr)
        fill_stage_off = xa_be_a64_stage_slot_off(fr, 0)
        fill_slot = (fill_stage_off if al_truthy(val_fill_p) else tmp2)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit_store_off(sym("x"), 16, 29, tmp1, 17, __th_4))(xa_be_a64_load_op_gpr(op_hdr, 16, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_a64_emit_store_off(sym("x"), 16, 29, tmp0, 17, __th_2)))(xa_be_a64_load_op_gpr(op_sz, 16, loc_map, vmap, fr, None, data_map, __th_1)))(tail(ldone_r))
        st2a = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit_store_off(sym("x"), 16, 29, fill_slot, 17, __th_2))(xa_be_a64_load_op_gpr(op_fill, 16, loc_map, vmap, fr, val_fill_p, data_map, __th_1)))(st1) if al_truthy(fill_p) else st1)
        st2 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit_load_off(sym("x"), 1, 29, tmp1, 17, __th_2))(xa_be_a64_emit_load_off(sym("x"), 0, 29, tmp0, 17, __th_1)))(st2a)
        st3 = (xa_be_a64_emit([sym("b"), lslow], st2) if al_truthy(imm_oob) else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_add_off(16, 27, imm_eff_sz, 17, __th_3))(xa_be_a64_emit_store_off(sym("x"), 16, 29, tmp0, 17, __th_2)))(xa_be_a64_emit_imm64(16, imm_eff_sz, __th_1)))(st2) if al_truthy(sz_imm_p) else (lambda lnz_r: (lambda lnz: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: xa_be_a64_emit([sym("add-r"), 16, 27, 0], __th_11))(xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp0, 17, __th_10)))(xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), 0, 0, -8, 16, __th_9)))(xa_be_a64_emit([sym("add-i"), 0, 0, 7], __th_8)))(xa_be_a64_emit([sym("lbl"), lnz], __th_7)))(xa_be_a64_emit([sym("movz"), 0, 8, 0], __th_6)))(xa_be_a64_emit([sym("bcond"), "gt", lnz], __th_5)))(xa_be_a64_emit([sym("cmp-i"), 0, 0], __th_4)))(xa_be_a64_emit([sym("bcond"), "hi", lslow], __th_3)))(xa_be_a64_emit([sym("cmp-r"), 0, 16], __th_2)))(xa_be_a64_emit_imm64(16, 536870912, __th_1)))(tail(lnz_r)))(head(lnz_r)))(xa_be_a64_new_lbl(".Laln0_", st2))))
        st4 = (st3 if al_truthy(imm_oob) else (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_a64_emit([sym("str-x"), 1, 0, 0], __th_5))(xa_be_a64_emit([sym("mov-rr"), 27, 16], __th_4)))(xa_be_a64_emit([sym("mov-rr"), 0, 27], __th_3)))(xa_be_a64_emit([sym("bcond"), "hi", lslow], __th_2)))(xa_be_a64_emit([sym("cmp-r"), 16, 26], __th_1)))(st3))
        c_body = (lambda t_a: t_a)(xa_be_a64_emit_load_off_onto(sym("x"), 0, 29, tmp0, 17, cons([sym("lbl"), lslow], nth(1, st4))))
        st5a = [nth(0, st4), c_body, nth(2, st4)]
        st5b = (lambda __th_1: xa_be_a64_emit_cold([sym("bl"), "rt_alloc"], __th_1))(st5a)
        c_body2 = (lambda l1: (lambda l2: (lambda l3: l3)(cons([sym("b"), ldone], l2)))(cons([sym("str-x"), 1, 0, 0], l1)))(xa_be_a64_emit_load_off_onto(sym("x"), 1, 29, tmp1, 17, nth(1, st5b)))
        st5 = [nth(0, st5b), c_body2, nth(2, st5b)]
        st6 = xa_be_a64_emit([sym("lbl"), ldone], st5)
        if (not al_truthy(fill_p)):
            return xa_be_a64_store_gpr(dst_xloc, 0, st6)
        else:
            lloop_r = xa_be_a64_new_lbl(".Lalfill_", st6)
            lloop = head(lloop_r)
            lfend_r = xa_be_a64_new_lbl(".Lalfdn_", tail(lloop_r))
            lfend = head(lfend_r)
            st7 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: xa_be_a64_emit([sym("lbl"), lfend], __th_11))(xa_be_a64_emit([sym("b"), lloop], __th_10)))(xa_be_a64_emit([sym("add-i"), 3, 3, 8], __th_9)))(xa_be_a64_emit([sym("str-x"), 2, 3, 0], __th_8)))(xa_be_a64_emit([sym("bcond"), "cs", lfend], __th_7)))(xa_be_a64_emit([sym("cmp-r"), 3, 4], __th_6)))(xa_be_a64_emit([sym("lbl"), lloop], __th_5)))(xa_be_a64_emit([sym("add-r"), 4, 0, 1], __th_4)))(xa_be_a64_emit([sym("add-i"), 3, 0, 8], __th_3)))(xa_be_a64_emit_load_off(sym("x"), 2, 29, fill_slot, 17, __th_2)))(xa_be_a64_emit_load_off(sym("x"), 1, 29, tmp0, 17, __th_1)))(tail(lfend_r))
            if ((not al_truthy(val_fill_p)) or (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) and (not al_truthy(xa_air_v_hdr_kind_has_val_p((xa_air_v_op_arg1(op_hdr) % 256)))))):
                return xa_be_a64_store_gpr(dst_xloc, 0, st7)
            else:
                lwb_r = xa_be_a64_new_lbl(".Lalwb_", st7)
                lwb = head(lwb_r)
                lwbn_r = xa_be_a64_new_lbl(".Lalwbn_", tail(lwb_r))
                lwbn = head(lwbn_r)
                lwbdn_r = xa_be_a64_new_lbl(".Lalwbdn_", tail(lwbn_r))
                lwbdn = head(lwbdn_r)
                lskip_r = xa_be_a64_new_lbl(".Lalwbsk_", tail(lwbdn_r))
                lskip = head(lskip_r)
                wb_start = (16 if (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) and al_num_eq((xa_air_v_op_arg1(op_hdr) % 256), 104)) else 8)
                st8 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: (lambda __th_13: (lambda __th_14: (lambda __th_15: (lambda __th_16: (lambda __th_17: (lambda __th_18: (lambda __th_19: (lambda __th_20: (lambda __th_21: (lambda __th_22: (lambda __th_23: (lambda __th_24: (lambda __th_25: (lambda __th_26: (lambda __th_27: (lambda __th_28: (lambda __th_29: (lambda __th_30: (lambda __th_31: (lambda __th_32: (lambda __th_33: (lambda __th_34: (lambda __th_35: xa_be_a64_emit_store_off(sym("x"), 16, 29, fill_stage_off, 17, __th_35))(xa_be_a64_emit([sym("movz"), 16, 7, 0], __th_34)))(xa_be_a64_emit([sym("lbl"), lskip], __th_33)))(xa_be_a64_emit_load_off(sym("x"), 0, 29, tmp1, 17, __th_32)))(xa_be_a64_emit([sym("lbl"), lwbdn], __th_31)))(xa_be_a64_emit([sym("b"), lwbn], __th_30)))(xa_be_a64_emit_store_off(sym("x"), 3, 29, tmp2, 17, __th_29)))(xa_be_a64_emit([sym("add-i"), 3, 3, 8], __th_28)))(xa_be_a64_emit_load_off(sym("x"), 3, 29, tmp2, 17, __th_27)))(xa_be_a64_emit([sym("bl"), "rt_rem_slot"], __th_26)))(xa_be_a64_emit_load_off(sym("x"), 1, 29, fill_stage_off, 17, __th_25)))(xa_be_a64_emit([sym("mov-rr"), 0, 3], __th_24)))(xa_be_a64_emit([sym("bcond"), "cs", lwbdn], __th_23)))(xa_be_a64_emit([sym("cmp-r"), 3, 4], __th_22)))(xa_be_a64_emit_load_off(sym("x"), 4, 29, tmp3, 17, __th_21)))(xa_be_a64_emit_load_off(sym("x"), 3, 29, tmp2, 17, __th_20)))(xa_be_a64_emit([sym("lbl"), lwbn], __th_19)))(xa_be_a64_emit_store_off(sym("x"), 4, 29, tmp3, 17, __th_18)))(xa_be_a64_emit_store_off(sym("x"), 3, 29, tmp2, 17, __th_17)))(xa_be_a64_emit([sym("add-i"), 3, 0, wb_start], __th_16)))(xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp1, 17, __th_15)))(xa_be_a64_emit([sym("lbl"), lwb], __th_14)))(xa_be_a64_emit([sym("b"), lskip], __th_13)))(xa_be_a64_emit([sym("bcond"), "ne", lwb], __th_12)))(xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_11)))(xa_be_a64_emit_load_off(sym("x"), 16, 28, 65496, 17, __th_10)))(xa_be_a64_emit([sym("bcond"), "cs", lwb], __th_9)))(xa_be_a64_emit([sym("cmp-r"), 16, 5], __th_8)))(xa_be_a64_emit([sym("ldr-x"), 5, 28, 32], __th_7)))(xa_be_a64_emit([sym("sub-r"), 16, 0, 5], __th_6)))(xa_be_a64_emit([sym("ldr-x"), 5, 28, 16], __th_5)))(xa_be_a64_emit([sym("bcond"), "eq", lskip], __th_4)))(xa_be_a64_emit([sym("cmp-i"), 2, 7], __th_3)))(xa_be_a64_emit([sym("bcond"), "eq", lskip], __th_2)))(xa_be_a64_emit([sym("tst-bm"), 2, 0, 2], __th_1)))(tail(lskip_r))
                return xa_be_a64_store_gpr(dst_xloc, 0, st8)

# Initialize captured environment slots of a newly allocated closure via `rt_rem_slot` write barriers.
def xa_be_a64_emit_fill_clo_env(envs, idx, fr, st):
    if (envs is None):
        return st
    else:
        clo_off = xa_be_a64_stage_slot_off(fr, 0)
        env_off = xa_be_a64_stage_slot_off(fr, al_wrap((idx + 1)))
        slot_off = al_wrap((36 + al_wrap((8 * idx))))
        return xa_be_a64_emit_fill_clo_env(tail(envs), al_wrap((idx + 1)), fr, (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit([sym("bl"), "rt_rem_slot"], __th_4))(xa_be_a64_emit_load_off(sym("x"), 1, 29, env_off, 17, __th_3)))(xa_be_a64_emit_add_off(0, 0, slot_off, 17, __th_2)))(xa_be_a64_emit_load_off(sym("x"), 0, 29, clo_off, 17, __th_1)))(st))

# Store operands sequentially into GC-rooted staging slots across a safepoint.
def xa_be_a64_stage_args_loop(args, idx, base_slot, loc_map, vmap, fr, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_a64_gc_slot_off(al_wrap((base_slot + idx)))
        return xa_be_a64_stage_args_loop(tail(args), al_wrap((idx + 1)), base_slot, loc_map, vmap, fr, data_map, xa_be_a64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Stage variadic/closure arguments in reverse GC-slot order so `[argv_ptr + 8*j]` ascends with `j`.
def xa_be_a64_stage_argv_loop(args, j, argc, fr, loc_map, vmap, data_map, st):
    if (args is None):
        return st
    else:
        off = xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + al_wrap((al_wrap((argc - 1)) - j)))))
        return xa_be_a64_stage_argv_loop(tail(args), al_wrap((j + 1)), argc, fr, loc_map, vmap, data_map, xa_be_a64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))

# Tail-recursively overwrite staged GC slots with tagged nil (`x16 = 7`).
def xa_be_a64_scrub_stage_slots_loop(idx, cnt, fr, st):
    if (idx >= cnt):
        return st
    else:
        off = xa_be_a64_stage_slot_off(fr, idx)
        return xa_be_a64_scrub_stage_slots_loop(al_wrap((idx + 1)), cnt, fr, xa_be_a64_emit_store_off(sym("x"), 16, 29, off, 17, st))

# Scrub used GC staging slots back to tagged nil after a call so dead pointers are not retained.
def xa_be_a64_scrub_stage_slots(cnt, fr, st):
    if (cnt <= 0):
        return st
    else:
        st1 = xa_be_a64_emit([sym("movz"), 16, 7, 0], st)
        return xa_be_a64_scrub_stage_slots_loop(0, cnt, fr, st1)

# Lower `h.clo.new`: load static tag-4 closure pointer when 0 captures, else stage captures,
# call `rt_alloc_clo`, populate env slots with write barriers, and scrub staging slots.
def xa_be_a64_emit_clo_new(dst_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st):
    fname = xa_air_v_callee_name(args)
    envs = tail(args)
    nenv = xa_list_len(envs)
    if al_num_eq(nenv, 0):
        clbl = xa_be_a64_clo_lbl(fname, fn_lbl_map)
        if (clbl is None):
            raise RuntimeError(("Unknown builtin closure: " + fname))
        else:
            r_d = (xa_be_a64_op_gpr_id(dst_xloc) if (xa_be_a64_op_gpr_id(dst_xloc) >= 0) else 16)
            __th_1 = st
            __th_2 = xa_be_a64_emit([sym("adr-lbl"), r_d, clbl], __th_1)
            __th_3 = xa_be_a64_emit([sym("add-i"), r_d, r_d, 4], __th_2)
            return xa_be_a64_store_gpr(dst_xloc, r_d, __th_3)
    else:
        flbl = xa_be_a64_fn_lbl(fname, fn_lbl_map)
        fh = (None if (fn_lbl_map is None) else fn_lbl_map.get(fname))
        arity = (0 if (fh is None) else nth(2, fh))
        clo_off = xa_be_a64_stage_slot_off(fr, 0)
        st1 = xa_be_a64_stage_args_loop(envs, 1, xa_be_a64_fr_stage_start(fr), loc_map, vmap, fr, data_map, st)
        __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_a64_emit_store_off(sym("x"), 0, 29, clo_off, 17, __th_6))(xa_be_a64_emit([sym("bl"), "rt_alloc_clo"], __th_5)))(xa_be_a64_emit([sym("movz"), 3, 7, 0], __th_4)))(xa_be_a64_emit_imm64(2, nenv, __th_3)))(xa_be_a64_emit_imm64(1, arity, __th_2)))(xa_be_a64_emit([sym("adr-lbl"), 0, flbl], __th_1)))(st1)
        __th_2 = xa_be_a64_emit_fill_clo_env(envs, 0, fr, __th_1)
        __th_3 = xa_be_a64_load_gpr(cons(sym("mem"), clo_off), 0, __th_2)
        __th_4 = xa_be_a64_scrub_stage_slots(al_wrap((1 + nenv)), fr, __th_3)
        return xa_be_a64_store_gpr(dst_xloc, 0, __th_4)

# Direct fixed-arg call setup (a0..a7 -> x0..x7, d0..d7, overflow -> [x28 + 512..])
def xa_be_a64_split_call_args(args, gidx, fidx, eidx, vmap, valtbl, loc_map, reg_pairs, imm_regs, extras):
    if (args is None):
        if (eidx > 1024):
            raise RuntimeError(("A64 call extra-args overflow: max 1024 qwords, got " + str(eidx)))
        else:
            return [reverse(reg_pairs), reverse(imm_regs), reverse(extras), eidx]
    else:
        op = head(args)
        tag = xa_air_v_op_tag(op)
        oty = xa_air_v_op_type(op, valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        simd_p = al_eq(rk, sym("simd"))
        targs = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"]
        tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"]
        if al_truthy(fp_or_simd):
            if (fidx < 8):
                dst_reg = nth(fidx, tfp)
                if al_eq(tag, sym("var")):
                    loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
                    loc = ([sym("simd-slot"), nth(1, loc0)] if (al_truthy(simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc0))) else loc0)
                    return xa_be_a64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
                else:
                    return xa_be_a64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
            elif (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk))):
                raise RuntimeError(("A64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_a64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), al_wrap((eidx + (2 if al_truthy(simd_p) else 1))), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, rk, op], extras))
        elif (gidx < 8):
            dst_reg = nth(gidx, targs)
            if al_eq(tag, sym("var")):
                loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
                return xa_be_a64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
            else:
                return xa_be_a64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
        else:
            if (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, sym("gpr")))):
                raise RuntimeError(("A64 call extra-args overflow at slot " + str(eidx)))
            else:
                return xa_be_a64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons([eidx, sym("gpr"), op], extras))

# Store each overflow call argument (>8 GPR / >8 FPR) into `[x28 + 512 + 8*eidx]`, preserving saved `t0`.
def xa_be_a64_store_extra_call_args_loop(extras, t0, tmp0, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        it = head(extras)
        eidx = nth(0, it)
        rk = nth(1, it)
        _chk = (None if al_truthy(xa_be_a64_extra_arg_slot_ok_p(eidx, rk)) else raise_err(("A64 call extra-args overflow at slot " + str(eidx))))
        op = nth(2, it)
        off = al_wrap((512 + al_wrap((8 * eidx))))
        st1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit_store_off(sym("q"), 30, 28, off, 17, __th_2))(xa_be_a64_load_op_fpr(op, 30, loc_map, vmap, fr, data_map, __th_1)))(st) if al_eq(rk, sym("simd")) else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit_store_off(sym("d"), 30, 28, off, 17, __th_2))(xa_be_a64_load_op_fpr(op, 30, loc_map, vmap, fr, data_map, __th_1)))(st) if al_eq(rk, sym("fp")) else (lambda in_t0_p: (lambda st0: xa_be_a64_emit_store_off(sym("x"), t0, 28, off, 17, st0))((xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, st) if al_truthy(in_t0_p) else xa_be_a64_load_op_gpr(op, t0, loc_map, vmap, fr, None, data_map, st))))((al_eq(xa_air_v_op_tag(op), sym("var")) and al_equal(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), cons(sym("gpr"), t0))))))
        return xa_be_a64_store_extra_call_args_loop(tail(extras), t0, tmp0, loc_map, vmap, fr, data_map, st1)

# Spill overflow call arguments into `[x28 + 512..]` and store the qword count in `[x28 + 200]`.
def xa_be_a64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st):
    if (extras is None):
        return st
    else:
        t0 = xa_be_a64_pick_gpr_temp(None)
        tmp0 = xa_be_a64_fr_tmp0(fr)
        __th_1 = st
        __th_2 = xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1)
        __th_3 = xa_be_a64_store_extra_call_args_loop(extras, t0, tmp0, loc_map, vmap, fr, data_map, __th_2)
        __th_4 = xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_3)
        __th_5 = xa_be_a64_emit_imm64(16, n_qwords, __th_4)
        return xa_be_a64_emit([sym("str-x"), 16, 28, 200], __th_5)

# Load immediate GPR and FPR call arguments after register-to-register parcopies finish.
def xa_be_a64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, st):
    if (imm_regs is None):
        return st
    else:
        it = head(imm_regs)
        rname = head(it)
        op = tail(it)
        gid = xa_be_a64_gpr_id(rname)
        if (gid >= 0):
            return xa_be_a64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_a64_load_const_reg(op, gid, None, data_map, st))
        else:
            fid = xa_be_a64_fpr_id(rname)
            return xa_be_a64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_a64_load_op_fpr(op, fid, loc_map, vmap, fr, data_map, st))

# Prepare arguments for a fixed-arity direct call: overflow args to `[x28 + 512..]`,
# cycle-free parcopy into `x0..x7` / `d0..d7`, then immediate loads.
def xa_be_a64_emit_fixed_args_setup(args, extra_pairs, valtbl, loc_map, vmap, fr, data_map, st):
    sp = xa_be_a64_split_call_args(args, 0, 0, 0, vmap, valtbl, loc_map, None, None, None)
    reg_pairs = xa_append_fast(nth(0, sp), extra_pairs)
    imm_regs = nth(1, sp)
    extras = nth(2, sp)
    n_qwords = nth(3, sp)
    st1 = xa_be_a64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st)
    movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "x16"))
    if (pairp(movs) and al_eq(head(movs), sym("err"))):
        raise RuntimeError(("A64 call parcopy error: " + nth(1, movs)))
    else:
        __th_1 = st1
        __th_2 = xa_be_a64_emit_parcopy_movs(movs, fr, __th_1)
        return xa_be_a64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)

# MV Return / Receive (MV_REG_COUNT = 8 -> x0..x7; overflow 8+ in [x28 + 232..])
# Map multi-value return index 0..7 to its AAPCS64 return GPR (`"x0"`..`"x7"`).
def xa_be_a64_mv_reg_for_idx(i):
    __xar_case_k = i
    if al_equal(__xar_case_k, 0):
        return "x0"
    elif al_equal(__xar_case_k, 1):
        return "x1"
    elif al_equal(__xar_case_k, 2):
        return "x2"
    elif al_equal(__xar_case_k, 3):
        return "x3"
    elif al_equal(__xar_case_k, 4):
        return "x4"
    elif al_equal(__xar_case_k, 5):
        return "x5"
    elif al_equal(__xar_case_k, 6):
        return "x6"
    elif al_equal(__xar_case_k, 7):
        return "x7"
    else:
        return None

# Fill live secondary multi-value destinations with tagged nil when the callee returned a single value.
def xa_be_a64_emit_recv_fill_nil_xlocs(xlocs, lives, st):
    if ((xlocs is None) or (lives is None)):
        return st
    else:
        return xa_be_a64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(lives), (xa_be_a64_store_const_xloc(head(xlocs), [sym("imm-nil")], None, None, st) if al_truthy(head(lives)) else st))

# Build parcopy pairs moving secondary return values (`x1..x7`) into live destination locations.
def xa_be_a64_mv_build_parcopy_1to7(raw_locs, lives, idx, acc):
    if ((raw_locs is None) or (lives is None) or (idx >= 8)):
        return reverse(acc)
    elif al_truthy(head(lives)):
        return xa_be_a64_mv_build_parcopy_1to7(tail(raw_locs), tail(lives), al_wrap((idx + 1)), cons(cons(head(raw_locs), xa_be_a64_mv_reg_for_idx(idx)), acc))
    else:
        return xa_be_a64_mv_build_parcopy_1to7(tail(raw_locs), tail(lives), al_wrap((idx + 1)), acc)

# Clamp unused secondary return registers (`x1..x7`) to tagged nil (`x16 = 7`) using `csel` against `mv-count`.
def xa_be_a64_clamp_mv_regs_loop(idx, n, max_n, st):
    if (idx > max_n):
        return st
    else:
        return xa_be_a64_clamp_mv_regs_loop(al_wrap((idx + 1)), n, max_n, (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("csel"), idx, idx, 16, "gt"], __th_2))(xa_be_a64_emit([sym("cmp-i"), 17, idx], __th_1)))(st))

# Bounds-check multi-value return index >=8 against the 4-qword thread-context mv-roots area (TC 232..263).
def xa_be_a64_mv_off_ok_p(idx):
    return al_bool((al_wrap((232 + al_wrap((8 * al_wrap((idx - 8)))))) < 264))

# Verify FP/SIMD return count fits within `d0..d7` (max 8 registers).
def xa_be_a64_fp_ret_count_ok_p(n):
    return al_bool((n <= 8))

# Receive multi-value return slots 8..11 from `[x28 + 232..256]`, clamping missing values to nil via `mv-count`.
def xa_be_a64_emit_recv_mv_extra_8plus(xlocs, lives, idx, fr, st):
    if ((xlocs is None) or (lives is None)):
        return st
    elif (not al_truthy(xa_be_a64_mv_off_ok_p(idx))):
        raise RuntimeError(("A64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    elif (not al_truthy(head(lives))):
        return xa_be_a64_emit_recv_mv_extra_8plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st)
    else:
        xloc = head(xlocs)
        tmp1 = xa_be_a64_fr_tmp1(fr)
        tc_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 8))))))
        lnil_r = xa_be_a64_new_lbl(".Lmv8n_", st)
        lnil = head(lnil_r)
        ldone_r = xa_be_a64_new_lbl(".Lmv8d_", tail(lnil_r))
        ldone = head(ldone_r)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("bcond"), "le", lnil], __th_3))(xa_be_a64_emit([sym("cmp-i"), 16, idx], __th_2)))(xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp1, 17, __th_1)))(tail(ldone_r))
        st2 = (xa_be_a64_emit_load_off(sym("x"), tail(xloc), 28, tc_off, 17, st1) if al_eq(head(xloc), sym("gpr")) else (lambda __th_1: (lambda __th_2: xa_be_a64_store_gpr(xloc, 16, __th_2))(xa_be_a64_emit_load_off(sym("x"), 16, 28, tc_off, 17, __th_1)))(st1))
        st3 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit([sym("lbl"), ldone], __th_4))(xa_be_a64_store_const_xloc(xloc, [sym("imm-nil")], None, None, __th_3)))(xa_be_a64_emit([sym("lbl"), lnil], __th_2)))(xa_be_a64_emit([sym("b"), ldone], __th_1)))(st2)
        return xa_be_a64_emit_recv_mv_extra_8plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st3)

# Skip the first `n` elements of a list (used to slice return destinations 8+).
def xa_be_a64_drop_first_n(xs, n):
    if ((xs is None) or (n <= 0)):
        return xs
    else:
        return xa_be_a64_drop_first_n(tail(xs), al_wrap((n - 1)))

# Cycle-free multi-value GPR receiver shared by calls and catch handlers: checks `[x28+224] == x29`,
# nil-clamps `x1..x7`, runs parcopy, loads overflow slots 8..11, and clears the MV marker.
def xa_be_a64_emit_mv_gpr_recv_core(ra_locs, xlocs, live_flags, fr, skip_clear_marker_p, st):
    n = xa_list_len(xlocs)
    lsng_r = xa_be_a64_new_lbl(".Lmvsng_", st)
    lsng = head(lsng_r)
    ldone_r = xa_be_a64_new_lbl(".Lmvdon_", tail(lsng_r))
    ldone = head(ldone_r)
    xloc0 = head(xlocs)
    live0 = head(live_flags)
    tmp0 = xa_be_a64_fr_tmp0(fr)
    tmp1 = xa_be_a64_fr_tmp1(fr)
    pairs17 = xa_be_a64_mv_build_parcopy_1to7(tail(ra_locs), tail(live_flags), 1, None)
    movs17 = (None if (pairs17 is None) else xa_air_ra_resolve_parcopy(pairs17, "x16"))
    max_reg = (7 if (n > 8) else al_wrap((n - 1)))
    st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: xa_be_a64_clamp_mv_regs_loop(1, max_reg, 7, __th_8))(xa_be_a64_emit([sym("movz"), 16, 7, 0], __th_7)))(xa_be_a64_emit_store_off(sym("x"), 17, 29, tmp1, 17, __th_6)))(xa_be_a64_emit([sym("ldr-x"), 17, 28, 216], __th_5)))(xa_be_a64_emit_store_off(sym("x"), 0, 29, tmp0, 17, __th_4)))(xa_be_a64_emit([sym("bcond"), "ne", lsng], __th_3)))(xa_be_a64_emit([sym("cmp-r"), 16, 29], __th_2)))(xa_be_a64_emit([sym("ldr-x"), 16, 28, 224], __th_1)))(tail(ldone_r))
    st2 = (raise_err(("A64 MV recv parcopy error: " + nth(1, movs17))) if (pairp(movs17) and al_eq(head(movs17), sym("err"))) else xa_be_a64_emit_parcopy_movs(movs17, fr, st1))
    rest8 = xa_be_a64_drop_first_n(xlocs, 8)
    rest8_l = xa_be_a64_drop_first_n(live_flags, 8)
    st3 = xa_be_a64_emit_recv_mv_extra_8plus(rest8, rest8_l, 8, fr, st2)
    st4 = ((lambda __th_1: (lambda __th_2: xa_be_a64_store_gpr(xloc0, 16, __th_2))(xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp0, 17, __th_1)))(st3) if al_truthy(live0) else st3)
    st5 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("lbl"), lsng], __th_2))(xa_be_a64_emit([sym("b"), ldone], __th_1)))(st4)
    st6 = (xa_be_a64_store_gpr(xloc0, 0, st5) if al_truthy(live0) else st5)
    st7 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("lbl"), ldone], __th_2))(xa_be_a64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(live_flags), __th_1)))(st6)
    if al_truthy(skip_clear_marker_p):
        return st7
    else:
        return xa_be_a64_emit([sym("str-x"), 31, 28, 224], st7)

# Check whether a named vreg is live according to RA intervals.
def xa_be_a64_vname_live_p(vname, vmap, live_m):
    vid = vmap.get(vname)
    return (al_bool((not (vid is None))) and al_bool((vid in live_m)))

# Partition call return destinations into GPR return lanes and `d0..d7` FP/SIMD parcopy pairs.
def xa_be_a64_split_recv_dsts(dsts, loc_map, vmap, fr, fidx, gpr_ra, gpr_xl, gpr_live, fp_pairs):
    if (dsts is None):
        return [reverse(gpr_ra), reverse(gpr_xl), reverse(gpr_live), reverse(fp_pairs)]
    else:
        d = head(dsts)
        dname = xa_air_v_dst_name(d)
        dty = xa_air_v_dst_type(d)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(dty))
        fp_or_simd = (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd")))
        vid = vmap.get(dname)
        live_p = al_bool((vid in xa_be_a64_fr_live_m(fr)))
        loc0 = loc_map.get(vid)
        loc = ([sym("simd-slot"), nth(1, loc0)] if (al_eq(rk, sym("simd")) and al_truthy(xa_air_ra_raw_slot_p(loc0))) else loc0)
        tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"]
        if al_truthy(fp_or_simd):
            if (not al_truthy(xa_be_a64_fp_ret_count_ok_p(al_wrap((fidx + 1))))):
                raise RuntimeError(("A64 recv FP overflow: max 8 FP/SIMD return regs, got idx " + str(fidx)))
            else:
                np = (cons(cons(loc, nth(fidx, tfp)), fp_pairs) if al_truthy(live_p) else fp_pairs)
                return xa_be_a64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, al_wrap((fidx + 1)), gpr_ra, gpr_xl, gpr_live, np)
        else:
            return xa_be_a64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, fidx, cons(loc, gpr_ra), cons(xa_be_a64_resolve_loc(loc, fr), gpr_xl), cons(live_p, gpr_live), fp_pairs)

# Lower single- or multi-value call return reception across both FPR and GPR/TC return lanes.
def xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, st):
    if (dsts is None):
        return st
    else:
        sp = xa_be_a64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None)
        gpr_ra = nth(0, sp)
        gpr_xl = nth(1, sp)
        gpr_live = nth(2, sp)
        fp_pairs = nth(3, sp)
        fp_movs = (None if (fp_pairs is None) else xa_air_ra_resolve_parcopy(fp_pairs, "x16"))
        st1 = (raise_err(("A64 recv FP parcopy error: " + nth(1, fp_movs))) if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err"))) else xa_be_a64_emit_parcopy_movs(fp_movs, fr, st))
        ng = xa_list_len(gpr_xl)
        if al_num_eq(ng, 0):
            return st1
        elif al_num_eq(ng, 1):
            if al_truthy(head(gpr_live)):
                return xa_be_a64_store_gpr(head(gpr_xl), 0, st1)
            else:
                return st1
        else:
            return xa_be_a64_emit_mv_gpr_recv_core(gpr_ra, gpr_xl, gpr_live, fr, None, st1)

# Compute the base pointer to GC-staged argv slots (or 0 when `argc == 0`) into `reg`.
def xa_be_a64_emit_argv_ptr(reg, argc, fr, st):
    if al_num_eq(argc, 0):
        return xa_be_a64_emit([sym("movz"), reg, 0, 0], st)
    else:
        return xa_be_a64_emit_add_off(reg, 29, xa_be_a64_stage_argv_off(fr, argc), 17, st)

# Check whether all closure-call arguments are GPR/val (eligible for the inline direct `blr` fast path).
def xa_be_a64_args_all_gpr_p(args, valtbl):
    if (args is None):
        return True
    else:
        oty = xa_air_v_op_type(head(args), valtbl)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (oty is None) else oty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return None
        else:
            return xa_be_a64_args_all_gpr_p(tail(args), valtbl)

# Lower `call.clo` / `h.mv.call`: inline tag-4 + arity check with direct `blr` for <=8 GPR args,
# falling back to GC-staged argv + `rt_call_clo` for variadic, mismatched, or multi-value calls.
def xa_be_a64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    op_clo = head(args)
    cargs = tail(args)
    argc = xa_list_len(cargs)
    if ((argc <= 8) and (xa_list_len(dsts) <= 1) and al_truthy(xa_be_a64_args_all_gpr_p(cargs, valtbl))):
        lslow_r = xa_be_a64_new_lbl(".Lccslw_", st)
        lslow = head(lslow_r)
        ldone_r = xa_be_a64_new_lbl(".Lccdn_", tail(lslow_r))
        ldone = head(ldone_r)
        st0 = tail(ldone_r)
        st1a = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_a64_emit([sym("ldur-x"), 17, 16, 12], __th_5))(xa_be_a64_emit([sym("bcond"), "ne", lslow], __th_4)))(xa_be_a64_emit([sym("cmp-i"), 17, 4], __th_3)))(xa_be_a64_emit([sym("and-bm"), 17, 16, 0, 2], __th_2)))(xa_be_a64_load_op_gpr(op_clo, 16, loc_map, vmap, fr, None, data_map, __th_1)))(st0)
        st1 = (xa_be_a64_emit([sym("cbnz"), 17, lslow], st1a) if al_num_eq(argc, 0) else (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("bcond"), "ne", lslow], __th_2))(xa_be_a64_emit([sym("cmp-i"), 17, argc], __th_1)))(st1a))
        clo_pair = ([cons("x9", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))] if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else None)
        st2 = xa_be_a64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1)
        st3 = (st2 if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else xa_be_a64_load_op_gpr(op_clo, 9, loc_map, vmap, fr, None, data_map, st2))
        st4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("lbl"), ldone], __th_3))(xa_be_a64_emit([sym("blr"), 16], __th_2)))(xa_be_a64_emit([sym("ldur-x"), 16, 9, 4], __th_1)))(st3)
        st5a = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, [cons([sym("lbl"), lslow], nth(1, st4)), nth(0, st4), nth(2, st4)])
        st5b = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_a64_emit([sym("b"), ldone], __th_6))(xa_be_a64_scrub_stage_slots(argc, fr, __th_5)))(xa_be_a64_emit([sym("bl"), "rt_call_clo"], __th_4)))(xa_be_a64_emit_argv_ptr(2, argc, fr, __th_3)))(xa_be_a64_emit_imm64(1, argc, __th_2)))(xa_be_a64_load_op_gpr(op_clo, 0, loc_map, vmap, fr, None, data_map, __th_1)))(st5a)
        st5 = [nth(1, st5b), nth(0, st5b), nth(2, st5b)]
        return xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, st5)
    else:
        st0 = (xa_be_a64_emit([sym("str-x"), 31, 28, 224], st) if (xa_list_len(dsts) > 1) else st)
        st1 = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        st2 = xa_be_a64_load_op_gpr(op_clo, 0, loc_map, vmap, fr, None, data_map, st1)
        __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("bl"), "rt_call_clo"], __th_3))(xa_be_a64_emit_argv_ptr(2, argc, fr, __th_2)))(xa_be_a64_emit_imm64(1, argc, __th_1)))(st2)
        __th_2 = xa_be_a64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)

# Lower `call.rt` via GC-staged `(argc, argv)` for variadic runtime entries or fixed AAPCS64 register setup.
def xa_be_a64_emit_call_rt(dsts, args, loc_map, vmap, fr, valtbl, data_map, st):
    rt_name = xa_air_v_callee_name(args)
    cargs = tail(args)
    var_p = xa_be_a64_rt_variadic_p(rt_name)
    st0 = (xa_be_a64_emit([sym("str-x"), 31, 28, 224], st) if (xa_list_len(dsts) > 1) else st)
    if al_truthy(var_p):
        argc = xa_list_len(cargs)
        st1 = xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0)
        __th_1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("bl"), rt_name], __th_3))(xa_be_a64_emit_argv_ptr(1, argc, fr, __th_2)))(xa_be_a64_emit_imm64(0, argc, __th_1)))(st1)
        __th_2 = xa_be_a64_scrub_stage_slots(argc, fr, __th_1)
        return xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    else:
        st1 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("bl"), rt_name], __th_2))(xa_be_a64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1)))(st0)
        return xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, st1)

# Write tagged nil into RA-scheduled dead GC slots before arena exit to avoid evacuating dead arena objects.
def xa_be_a64_emit_scrub_list(locs, fr, st):
    if (locs is None):
        return st
    else:
        xloc = xa_be_a64_resolve_loc(head(locs), fr)
        return xa_be_a64_emit_scrub_list(tail(locs), fr, xa_be_a64_store_const_xloc(xloc, [sym("imm-nil")], None, None, st))

# Look up the GC locations scheduled for scrubbing at an arena-exit instruction position.
def xa_be_a64_find_scrub_locs(ae_pos, plan):
    if (plan is None):
        return None
    elif al_num_eq(nth(0, head(plan)), ae_pos):
        return nth(1, head(plan))
    else:
        return xa_be_a64_find_scrub_locs(ae_pos, tail(plan))

# Copy evacuated multi-value results from GC staging slots into `h.arena.exit` destinations.
def xa_be_a64_move_stage_to_dsts(dsts, idx, argc, fr, loc_map, vmap, st):
    if (dsts is None):
        return st
    else:
        d = head(dsts)
        xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(d), loc_map, vmap, fr)
        st1 = (xa_be_a64_mov_xloc(xloc, cons(sym("mem"), xa_be_a64_stage_slot_off(fr, idx)), fr, st) if (idx < argc) else xa_be_a64_store_const_xloc(xloc, [sym("imm-nil")], None, None, st))
        return xa_be_a64_move_stage_to_dsts(tail(dsts), al_wrap((idx + 1)), argc, fr, loc_map, vmap, st1)

# Lower `h.arena.exit`: scrub dead arena slots and call `rt_arena_exit` (single) or stage + `rt_arena_exit_mv` (multi).
def xa_be_a64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st):
    nd = xa_list_len(dsts)
    slocs = xa_be_a64_find_scrub_locs(ipos, xa_air_ra_res_scrub_plan(ra_res))
    if (nd <= 1):
        st1 = (xa_be_a64_load_op_gpr(head(args), 0, loc_map, vmap, fr, None, data_map, st) if pairp(args) else xa_be_a64_emit([sym("movz"), 0, 7, 0], st))
        st2 = xa_be_a64_emit_scrub_list(slocs, fr, st1)
        st3 = xa_be_a64_emit([sym("bl"), "rt_arena_exit"], st2)
        if al_num_eq(nd, 1):
            return xa_be_a64_store_gpr(xa_be_a64_vreg_loc(xa_air_v_dst_name(head(dsts)), loc_map, vmap, fr), 0, st3)
        else:
            return st3
    else:
        argc = xa_list_len(args)
        __th_1 = st
        __th_2 = xa_be_a64_stage_args_loop(args, 0, xa_be_a64_fr_stage_start(fr), loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_a64_emit_scrub_list(slocs, fr, __th_2)
        __th_4 = xa_be_a64_emit([sym("bl"), "rt_arena_exit_mv"], __th_3)
        __th_5 = xa_be_a64_move_stage_to_dsts(dsts, 0, argc, fr, loc_map, vmap, __th_4)
        return xa_be_a64_scrub_stage_slots(argc, fr, __th_5)

# Lower `h.catch.enter`: push a 32-byte catch frame (prev, x29, sp, handler-pc) onto the
# thread-context catch stack (`[x28 + 208]`) with overflow trap to `rt_err_catch_depth`.
def xa_be_a64_emit_catch_enter(args, blk_lbl_map, bmap, st):
    bref = head(args)
    hbid = bmap.get(xa_air_v_op_arg1(bref))
    hlbl = blk_lbl_map.get(hbid)
    lz_r = xa_be_a64_new_lbl(".Lctz_", st)
    lzer = head(lz_r)
    lp_r = xa_be_a64_new_lbl(".Lctp_", tail(lz_r))
    lpush = head(lp_r)
    le_r = xa_be_a64_new_lbl(".Lcte_", tail(lp_r))
    lerr = head(le_r)
    __th_1 = tail(le_r)
    __th_2 = xa_be_a64_emit([sym("ldr-x"), 1, 28, 208], __th_1)
    __th_3 = xa_be_a64_emit([sym("cmp-i"), 1, 0], __th_2)
    __th_4 = xa_be_a64_emit([sym("bcond"), "eq", lzer], __th_3)
    __th_5 = xa_be_a64_emit([sym("add-i"), 2, 1, 32], __th_4)
    __th_6 = xa_be_a64_emit_add_off(0, 28, 63392, 17, __th_5)
    __th_7 = xa_be_a64_emit([sym("cmp-r"), 2, 0], __th_6)
    __th_8 = xa_be_a64_emit([sym("bcond"), "cs", lerr], __th_7)
    __th_9 = xa_be_a64_emit_cold([sym("lbl"), lerr], __th_8)
    __th_10 = xa_be_a64_emit_cold([sym("bl"), "rt_err_catch_depth"], __th_9)
    __th_11 = xa_be_a64_emit_cold([sym("brk"), 0], __th_10)
    __th_12 = xa_be_a64_emit([sym("b"), lpush], __th_11)
    __th_13 = xa_be_a64_emit([sym("lbl"), lzer], __th_12)
    __th_14 = xa_be_a64_emit_add_off(2, 28, 8704, 17, __th_13)
    __th_15 = xa_be_a64_emit([sym("lbl"), lpush], __th_14)
    __th_16 = xa_be_a64_emit([sym("str-x"), 1, 2, 0], __th_15)
    __th_17 = xa_be_a64_emit([sym("str-x"), 29, 2, 8], __th_16)
    __th_18 = xa_be_a64_emit([sym("mov-rr"), 0, 31], __th_17)
    __th_19 = xa_be_a64_emit([sym("str-x"), 0, 2, 16], __th_18)
    __th_20 = xa_be_a64_emit([sym("adr-lbl"), 0, hlbl], __th_19)
    __th_21 = xa_be_a64_emit([sym("str-x"), 0, 2, 24], __th_20)
    return xa_be_a64_emit([sym("str-x"), 2, 28, 208], __th_21)

# Scalar FP & Conversions
# Lower 3-address scalar FP binary ops (`l.fadd/fsub/fmul/fdiv`), promoting f32 through f64 to match x64 semantics.
def xa_be_a64_emit_fpr_binop(ff_op, dst_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, ety, f32_p):
    dx = xa_be_a64_op_fpr_id(dst_xloc)
    a_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr) if al_eq(xa_air_v_op_tag(op_a), sym("var")) else None)
    b_xloc = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr) if al_eq(xa_air_v_op_tag(op_b), sym("var")) else None)
    ax = (-1 if (a_xloc is None) else xa_be_a64_op_fpr_id(a_xloc))
    bx = (-1 if (b_xloc is None) else xa_be_a64_op_fpr_id(b_xloc))
    r_d = (dx if (dx >= 0) else 30)
    same_ab = (al_bool((ax >= 0)) and (al_bool((bx >= 0)) and (al_bool(al_num_eq(ax, bx)) and al_eq(xa_air_v_op_tag(op_a), sym("var")))))
    ra = (ax if ((ax >= 0) and (not al_truthy(f32_p))) else (31 if al_num_eq(r_d, 30) else 30))
    s0 = (st if ((ax >= 0) and (not al_truthy(f32_p))) else xa_be_a64_load_op_fpr_typed(op_a, ety, ra, loc_map, vmap, fr, data_map, st))
    rb = (ra if al_truthy(same_ab) else (bx if ((bx >= 0) and (not al_truthy(f32_p))) else (30 if al_num_eq(ra, 31) else 31)))
    s1 = (s0 if (al_truthy(same_ab) or ((bx >= 0) and (not al_truthy(f32_p)))) else xa_be_a64_load_op_fpr_typed(op_b, ety, rb, loc_map, vmap, fr, data_map, s0))
    s2 = ((lambda s1a: (lambda s1b: (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fcvt-sd"), r_d, r_d], __th_2))(xa_be_a64_emit([ff_op, r_d, ra, rb], __th_1)))(s1b))((s1a if al_truthy(same_ab) else xa_be_a64_emit([sym("fcvt-ds"), rb, rb], s1a))))(xa_be_a64_emit([sym("fcvt-ds"), ra, ra], s1)) if al_truthy(f32_p) else xa_be_a64_emit([ff_op, r_d, ra, rb], s1))
    return xa_be_a64_store_fpr(dst_xloc, r_d, fr, s2)

# Find the allocated FPR of an AIR operand, or report that it needs materialization.
def xa_be_a64_op_fpr_reg(op, loc_map, vmap, fr):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    else:
        return -1

# Feed allocated operands directly to FMADD. Use d30/d31 for missing inputs and borrow
# a third register only when all inputs and the result lack registers.
def xa_be_a64_emit_fma(dst_xloc, d0_ty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    f32_p = al_equal(str(d0_ty), "f32")
    ety = ("f32" if al_truthy(f32_p) else "f64")
    dx = xa_be_a64_op_fpr_id(dst_xloc)
    ax = xa_be_a64_op_fpr_reg(op_a, loc_map, vmap, fr)
    bx = xa_be_a64_op_fpr_reg(op_b, loc_map, vmap, fr)
    cx = xa_be_a64_op_fpr_reg(op_c, loc_map, vmap, fr)
    r_d = (dx if (dx >= 0) else 30)
    ra = (ax if (ax >= 0) else 30)
    rb = (bx if (bx >= 0) else (31 if (ax < 0) else 30))
    borrow_p = (al_bool((cx < 0)) and (al_bool((ax < 0)) and (al_bool((bx < 0)) and al_bool((dx < 0)))))
    rc = (cx if (cx >= 0) else (30 if ((ax >= 0) and (bx >= 0)) else (31 if ((ax >= 0) or (bx >= 0)) else (xa_be_a64_pick_fpr_temp([30, 31]) if al_truthy(borrow_p) else dx))))
    tmp1 = xa_be_a64_fr_tmp1(fr)
    s0 = (xa_be_a64_fpr_save_st(fr, 29, tmp1, rc, st) if al_truthy(borrow_p) else st)
    s1 = (xa_be_a64_load_op_fpr_typed(op_a, ety, ra, loc_map, vmap, fr, data_map, s0) if (ax < 0) else s0)
    s2 = (xa_be_a64_load_op_fpr_typed(op_b, ety, rb, loc_map, vmap, fr, data_map, s1) if (bx < 0) else s1)
    s3 = (xa_be_a64_load_op_fpr_typed(op_c, ety, rc, loc_map, vmap, fr, data_map, s2) if (cx < 0) else s2)
    s4 = xa_be_a64_emit([(sym("fmadd-s") if al_truthy(f32_p) else sym("fmadd-d")), r_d, ra, rb, rc], s3)
    s5 = (xa_be_a64_fpr_rest_st(fr, rc, 29, tmp1, s4) if al_truthy(borrow_p) else s4)
    return xa_be_a64_store_fpr(dst_xloc, r_d, fr, s5)

# Convert directly from an allocated FP source, materializing only spilled or immediate operands.
def xa_be_a64_emit_fcvt(opc, ety, dst, op, loc_map, vmap, fr, data_map, st):
    dx = xa_be_a64_op_fpr_id(dst)
    rd = (dx if (dx >= 0) else 30)
    sx = xa_be_a64_op_fpr_reg(op, loc_map, vmap, fr)
    rs = (sx if (sx >= 0) else rd)
    s0 = (st if (sx >= 0) else xa_be_a64_load_op_fpr_typed(op, ety, rs, loc_map, vmap, fr, data_map, st))
    return xa_be_a64_store_fpr(dst, rd, fr, xa_be_a64_emit([opc, rd, rs], s0))

# Emit `fcmp-d` (promoting f32 operands via `fcvt-ds`) into NZCV flags and return the normalized predicate.
def xa_be_a64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st):
    has_pred = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
    pred0 = (string_downcase(xa_air_v_op_arg1(head(args))) if al_truthy(has_pred) else "eq")
    pred = ("eq" if al_equal(pred0, "==") else ("une" if al_equal(pred0, "!=") else ("olt" if al_equal(pred0, "<") else ("ole" if al_equal(pred0, "<=") else ("ogt" if al_equal(pred0, ">") else ("oge" if al_equal(pred0, ">=") else pred0))))))
    rem = (tail(args) if al_truthy(has_pred) else args)
    op_a = nth(0, rem)
    op_b = nth(1, rem)
    f32_p = al_or(xa_air_v_type_is_p(xa_air_v_op_type(op_a, valtbl), "f32"), lambda: xa_air_v_type_is_p(xa_air_v_op_type(op_b, valtbl), "f32"))
    ax = (xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_a), sym("var")) else -1)
    bx = (xa_be_a64_op_fpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_b), sym("var")) else -1)
    la = (ax if ((ax >= 0) and (not al_truthy(f32_p))) else 30)
    rb = (bx if ((bx >= 0) and (not al_truthy(f32_p))) else 31)
    s0 = (xa_be_a64_load_op_fpr_typed(op_a, ("f32" if al_truthy(f32_p) else "f64"), 30, loc_map, vmap, fr, data_map, st) if al_num_eq(la, 30) else st)
    s0b = (xa_be_a64_emit([sym("fcvt-ds"), 30, 30], s0) if al_truthy(f32_p) else s0)
    s1 = (xa_be_a64_load_op_fpr_typed(op_b, ("f32" if al_truthy(f32_p) else "f64"), 31, loc_map, vmap, fr, data_map, s0b) if al_num_eq(rb, 31) else s0b)
    __th_1 = (xa_be_a64_emit([sym("fcvt-ds"), 31, 31], s1) if al_truthy(f32_p) else s1)
    __th_2 = xa_be_a64_emit([sym("fcmp-d"), la, rb], __th_1)
    return cons(pred, __th_2)

# Map IEEE-754 float predicates representable by a single ARMv8 condition code after `fcmp-d` (all except `ueq`/`one`).
def xa_be_a64_fcmp_single_cc(pred):
    if (al_equal(pred, "oeq") or al_equal(pred, "eq")):
        return "eq"
    elif (al_equal(pred, "une") or al_equal(pred, "ne")):
        return "ne"
    elif (al_equal(pred, "olt") or al_equal(pred, "lt")):
        return "mi"
    elif (al_equal(pred, "ole") or al_equal(pred, "le")):
        return "ls"
    elif (al_equal(pred, "ogt") or al_equal(pred, "gt")):
        return "gt"
    elif (al_equal(pred, "oge") or al_equal(pred, "ge")):
        return "ge"
    elif al_equal(pred, "ult"):
        return "lt"
    elif al_equal(pred, "ule"):
        return "le"
    elif al_equal(pred, "ugt"):
        return "hi"
    elif al_equal(pred, "uge"):
        return "pl"
    elif al_equal(pred, "ord"):
        return "vc"
    elif al_equal(pred, "uno"):
        return "vs"
    else:
        return None

# Materialize an IEEE-754 floating-point comparison to 0/1 via `cset` (combining two `cset`s for `ueq`/`one`).
def xa_be_a64_emit_fcmp(dst_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    res = xa_be_a64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st)
    pred = head(res)
    s0 = tail(res)
    dg = xa_be_a64_op_gpr_id(dst_xloc)
    r_d = (dg if (dg >= 0) else 16)
    cc1 = xa_be_a64_fcmp_single_cc(pred)
    s1 = (xa_be_a64_emit([sym("cset"), r_d, cc1], s0) if (not (cc1 is None)) else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("orr-r"), r_d, r_d, 17], __th_3))(xa_be_a64_emit([sym("cset"), r_d, "vs"], __th_2)))(xa_be_a64_emit([sym("cset"), 17, "eq"], __th_1)))(s0) if al_equal(pred, "ueq") else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("orr-r"), r_d, r_d, 17], __th_3))(xa_be_a64_emit([sym("cset"), r_d, "gt"], __th_2)))(xa_be_a64_emit([sym("cset"), 17, "mi"], __th_1)))(s0)))
    return xa_be_a64_store_gpr(dst_xloc, r_d, s1)

# Atomic ops (<64b or 64b via ldaxr/stlxr)
def xa_be_a64_emit_atomic(kind, mty, dsts, args, loc_map, vmap, fr, data_map, st):
    op_base = nth(0, args)
    op_off = nth(1, args)
    is_cas = al_equal(kind, "cas")
    is_xadd = al_equal(kind, "xadd")
    op_old = (nth(2, args) if al_truthy(is_cas) else None)
    op_val = (nth(3, args) if al_truthy(is_cas) else nth(2, args))
    d0_xloc = (xa_be_a64_vreg_loc(xa_air_v_dst_name(nth(0, dsts)), loc_map, vmap, fr) if pairp(dsts) else None)
    d1_xloc = (xa_be_a64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr) if (al_truthy(is_cas) and (xa_list_len(dsts) >= 2)) else None)
    bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_base), sym("var")) else -1)
    og = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_off), sym("var")) else -1)
    oldg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr)) if (al_truthy(is_cas) and al_eq(xa_air_v_op_tag(op_old), sym("var"))) else -1)
    vg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_val), sym("var")) else -1)
    f0 = ([bg] if (bg >= 0) else None)
    f1 = (cons(og, f0) if (og >= 0) else f0)
    f2 = (cons(oldg, f1) if (oldg >= 0) else f1)
    forb_in = (cons(vg, f2) if (vg >= 0) else f2)
    t0 = xa_be_a64_pick_gpr_temp(forb_in)
    t1 = xa_be_a64_pick_gpr_temp(cons(t0, forb_in))
    t2 = xa_be_a64_pick_gpr_temp(cons(t1, cons(t0, forb_in)))
    t3 = xa_be_a64_pick_gpr_temp(cons(t2, cons(t1, cons(t0, forb_in))))
    tmp0 = xa_be_a64_fr_tmp0(fr)
    tmp1 = xa_be_a64_fr_tmp1(fr)
    tmp2 = xa_be_a64_fr_tmp2(fr)
    tmp3 = xa_be_a64_fr_tmp3(fr)
    ldaxr_op = (sym("ldaxr-b") if (al_equal(mty, "b1") or al_equal(mty, "i8")) else (sym("ldaxr-h") if al_equal(mty, "i16") else (sym("ldaxr-w") if (al_equal(mty, "i32") or al_equal(mty, "f32")) else sym("ldaxr-x"))))
    stlxr_op = (sym("stlxr-b") if (al_equal(mty, "b1") or al_equal(mty, "i8")) else (sym("stlxr-h") if al_equal(mty, "i16") else (sym("stlxr-w") if (al_equal(mty, "i32") or al_equal(mty, "f32")) else sym("stlxr-x"))))
    lloop_r = xa_be_a64_new_lbl(".Latlp_", st)
    lloop = head(lloop_r)
    lfail_r = xa_be_a64_new_lbl(".Latfl_", tail(lloop_r))
    lfail = head(lfail_r)
    ldone_r = xa_be_a64_new_lbl(".Latdn_", tail(lfail_r))
    ldone = head(ldone_r)
    s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_store_off(sym("x"), t1, 29, tmp1, 17, __th_3))(xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_2)))(xa_be_a64_emit([sym("stp-pre"), t2, t3, 31, -2], __th_1)))(tail(ldone_r))
    s1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fmov-xs"), t0, 30], __th_2))(xa_be_a64_load_op_fpr_typed(op_val, "f32", 30, loc_map, vmap, fr, data_map, __th_1)))(s0) if al_equal(mty, "f32") else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fmov-xd"), t0, 30], __th_2))(xa_be_a64_load_op_fpr(op_val, 30, loc_map, vmap, fr, data_map, __th_1)))(s0) if al_equal(mty, "f64") else xa_be_a64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, s0)))
    s1b = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("cset"), t0, "ne"], __th_2))(xa_be_a64_emit([sym("cmp-i"), t0, 0], __th_1)))(s1) if al_equal(mty, "b1") else s1)
    s2 = ((lambda st_o: ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("cset"), t1, "ne"], __th_2))(xa_be_a64_emit([sym("cmp-i"), t1, 0], __th_1)))(st_o) if al_equal(mty, "b1") else (xa_be_a64_emit([sym("and-bm"), t1, t1, 0, 7], st_o) if al_equal(mty, "i8") else (xa_be_a64_emit([sym("and-bm"), t1, t1, 0, 15], st_o) if al_equal(mty, "i16") else (xa_be_a64_emit([sym("and-bm"), t1, t1, 0, 31], st_o) if (al_equal(mty, "i32") or al_equal(mty, "f32")) else st_o)))))(((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fmov-xs"), t1, 30], __th_2))(xa_be_a64_load_op_fpr_typed(op_old, "f32", 30, loc_map, vmap, fr, data_map, __th_1)))(s1b) if al_equal(mty, "f32") else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fmov-xd"), t1, 30], __th_2))(xa_be_a64_load_op_fpr(op_old, 30, loc_map, vmap, fr, data_map, __th_1)))(s1b) if al_equal(mty, "f64") else xa_be_a64_load_op_gpr(op_old, t1, loc_map, vmap, fr, None, data_map, s1b)))) if al_truthy(is_cas) else s1b)
    s3 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([ldaxr_op, 16, t2], __th_3))(xa_be_a64_emit([sym("lbl"), lloop], __th_2)))(xa_be_a64_emit_addr_add(t2, op_base, op_off, loc_map, vmap, fr, data_map, __th_1)))(s2)
    s4 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("mov-rr"), 17, t0], __th_3))(xa_be_a64_emit([sym("bcond"), "ne", lfail], __th_2)))(xa_be_a64_emit([sym("cmp-r"), 16, t1], __th_1)))(s3) if al_truthy(is_cas) else (xa_be_a64_emit([sym("add-r"), 17, 16, t0], s3) if al_truthy(is_xadd) else xa_be_a64_emit([sym("mov-rr"), 17, t0], s3)))
    s5 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: (lambda __th_13: (lambda __th_14: (lambda __th_15: (lambda __th_16: (lambda __th_17: xa_be_a64_emit_load_off(sym("x"), t1, 29, tmp1, 17, __th_17))(xa_be_a64_emit_store_off(sym("x"), t1, 29, tmp0, 17, __th_16)))(xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_15)))(xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp3, 17, __th_14)))(xa_be_a64_emit([sym("mov-rr"), t1, 17], __th_13)))(xa_be_a64_emit([sym("mov-rr"), t0, 16], __th_12)))(xa_be_a64_emit([sym("ldp-post"), t2, t3, 31, 2], __th_11)))(xa_be_a64_emit([sym("dmb-ish")], __th_10)))(xa_be_a64_emit([sym("lbl"), ldone], __th_9)))(xa_be_a64_emit([sym("movz"), 17, 0, 0], __th_8)))(xa_be_a64_emit([sym("clrex")], __th_7)))(xa_be_a64_emit([sym("lbl"), lfail], __th_6)))(xa_be_a64_emit([sym("b"), ldone], __th_5)))(xa_be_a64_emit([sym("movz"), 17, 1, 0], __th_4)))(xa_be_a64_emit([sym("bcond"), "ne", lloop], __th_3)))(xa_be_a64_emit([sym("cmp-i"), t3, 0], __th_2)))(xa_be_a64_emit([stlxr_op, t3, 17, t2], __th_1)))(s4)
    s6 = (s5 if (d0_xloc is None) else (lambda sr: ((lambda __th_1: (lambda __th_2: xa_be_a64_store_fpr(d0_xloc, 30, fr, __th_2))(xa_be_a64_emit([sym("fmov-sx"), 30, 16], __th_1)))(sr) if al_equal(mty, "f32") else ((lambda __th_1: (lambda __th_2: xa_be_a64_store_fpr(d0_xloc, 30, fr, __th_2))(xa_be_a64_emit([sym("fmov-dx"), 30, 16], __th_1)))(sr) if al_equal(mty, "f64") else (lambda __th_1: (lambda __th_2: xa_be_a64_store_gpr(d0_xloc, 16, __th_2))(xa_be_a64_wrap_reg_width(16, mty, al_bool((not al_equal(mty, "b1"))), __th_1)))(sr))))((lambda __th_1: xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp3, 17, __th_1))(s5)))
    if (d1_xloc is None):
        return s6
    else:
        __th_1 = s6
        __th_2 = xa_be_a64_emit_load_off(sym("x"), 16, 29, tmp0, 17, __th_1)
        return xa_be_a64_store_gpr(d1_xloc, 16, __th_2)

# SIMD: AIR-L `v.*` ops lower to AArch64 AdvSIMD (NEON). Vector operands stay in their allocated V registers;
# v30/v31 (never allocated) stage spilled operands and results, x16/x17 are the GPR scratch. Every vector is at
# most 16 bytes (wider ones fail closed in xa-be-a64-v-chk-inst). 4- and 8-byte vectors use the 64-bit
# arrangement (i64/f64 lanes always 2D) and lanes past a vector's own are don't-care. Forms without a NEON
# instruction (i64 multiply, most horizontal reductions) keep the lane-by-lane emulation on [x29+tmp0..tmp2].
# Decode an AIR `(vec elem lanes)` type into `(elem-type lanes elem-bytes total-bytes)`.
def xa_be_a64_vec_info(vty):
    if (pairp(vty) and al_eq(head(vty), sym("vec"))):
        ety = str(nth(1, vty))
        lanes = nth(2, vty)
        eb = xa_air_scalar_type_bytes(ety)
        return [ety, lanes, eb, al_wrap((lanes * eb))]
    else:
        return ["f64", 2, 8, 16]

# NEON arrangement of an AIR vector type: the Q form for vectors over 8 bytes, the 64-bit form otherwise (i64/f64
# lanes are always 2D, whose second lane a narrower vector ignores).
def xa_be_a64_v_arr_of(vty):
    vi = xa_be_a64_vec_info(vty)
    eb = nth(2, vi)
    q = al_bool((nth(3, vi) > 8))
    if al_num_eq(eb, 1):
        if al_truthy(q):
            return sym("b16")
        else:
            return sym("b8")
    elif al_num_eq(eb, 2):
        if al_truthy(q):
            return sym("h8")
        else:
            return sym("h4")
    elif al_num_eq(eb, 4):
        if al_truthy(q):
            return sym("s4")
        else:
            return sym("s2")
    else:
        return sym("d2")

# Load/store width kind for a vector's bytes (4 -> S, 8 -> D, else Q: the 4/8/16-byte forms the backends share).
def xa_be_a64_v_mem_wk(vty):
    tb = nth(3, xa_be_a64_vec_info(vty))
    if (tb <= 4):
        return sym("s")
    elif (tb <= 8):
        return sym("d")
    else:
        return sym("q")

# V register holding a vector operand: its allocated register, else `scratch` after loading it. Returns (reg . st).
def xa_be_a64_v_src(op, scratch, loc_map, vmap, fr, data_map, st):
    r = xa_be_a64_op_fpr_reg(op, loc_map, vmap, fr)
    if (r >= 0):
        return cons(r, st)
    else:
        return cons(scratch, xa_be_a64_load_op_fpr(op, scratch, loc_map, vmap, fr, data_map, st))

# Register a vector result is computed into: its allocated V register, else `scratch` (see xa-be-a64-v-put).
def xa_be_a64_v_dst_reg(d0_xloc, scratch):
    dx = xa_be_a64_op_fpr_id(d0_xloc)
    if (dx >= 0):
        return dx
    else:
        return scratch

# Move a result computed in V register `reg` to its destination unless it already is that register.
def xa_be_a64_v_put(d0_xloc, reg, fr, st):
    if al_num_eq(xa_be_a64_op_fpr_id(d0_xloc), reg):
        return st
    else:
        return xa_be_a64_store_fpr(d0_xloc, reg, fr, st)

# GPR id of an AIR operand when it is a GPR-resident variable, else -1.
def xa_be_a64_op_gpr_reg(op, loc_map, vmap, fr):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    else:
        return -1

# Resolve a `v.load`/`v.store` address: `(base disp nil)` for a GPR base plus an immediate offset, `(base nil off)`
# for a GPR base and GPR offset, else the sum computed into x16 as `(16 0 nil)`. Returns (form . st).
def xa_be_a64_v_addr(op_base, op_off, loc_map, vmap, fr, data_map, st):
    bg = xa_be_a64_op_gpr_reg(op_base, loc_map, vmap, fr)
    og = xa_be_a64_op_gpr_reg(op_off, loc_map, vmap, fr)
    if ((bg >= 0) and al_eq(xa_air_v_op_tag(op_off), sym("imm-i"))):
        return cons([bg, xa_air_v_op_arg1(op_off), None], st)
    elif ((bg >= 0) and (og >= 0)):
        return cons([bg, None, og], st)
    else:
        return cons([16, 0, None], xa_be_a64_emit_addr_add(16, op_base, op_off, loc_map, vmap, fr, data_map, st))

# Lower `v.load` of a 4/8/16-byte vector: one LDR S/D/Q from `[base, #disp]` or `[base, off]` into the result
# register (or v30 for a spilled result).
def xa_be_a64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st):
    wk = xa_be_a64_v_mem_wk(d0_ty)
    rd = xa_be_a64_v_dst_reg(d0_xloc, 30)
    pa = xa_be_a64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, st)
    ad = head(pa)
    return xa_be_a64_v_put(d0_xloc, rd, fr, (xa_be_a64_emit_load_off(wk, rd, nth(0, ad), nth(1, ad), 17, tail(pa)) if (nth(2, ad) is None) else xa_be_a64_emit([(lambda __xar_k: (sym("ldr-rs") if al_equal(__xar_k, sym("s")) else (sym("ldr-rd") if al_equal(__xar_k, sym("d")) else sym("ldr-rq"))))(wk), rd, nth(0, ad), nth(2, ad), 0], tail(pa))))

# Lower `v.store` of a 4/8/16-byte vector: one STR S/D/Q of the value's V register (or v30 when spilled).
def xa_be_a64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st):
    wk = xa_be_a64_v_mem_wk(vty)
    pv = xa_be_a64_v_src(nth(2, rem), 30, loc_map, vmap, fr, data_map, st)
    pa = xa_be_a64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, tail(pv))
    ad = head(pa)
    if (nth(2, ad) is None):
        return xa_be_a64_emit_store_off(wk, head(pv), nth(0, ad), nth(1, ad), 17, tail(pa))
    else:
        return xa_be_a64_emit([(lambda __xar_k: (sym("str-rs") if al_equal(__xar_k, sym("s")) else (sym("str-rd") if al_equal(__xar_k, sym("d")) else sym("str-rq"))))(wk), head(pv), nth(0, ad), nth(2, ad), 0], tail(pa))

# Lower `v.broadcast`: MOVI for a zero literal, DUP from the scalar's V register (float lanes) or GPR (integer
# lanes, truncated to the lane width), staging other sources in v31 (f32 literals narrowed) or x16.
def xa_be_a64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st):
    ety = nth(0, xa_be_a64_vec_info(d0_ty))
    arr = xa_be_a64_v_arr_of(d0_ty)
    tag = xa_air_v_op_tag(src_op)
    zero_p = ((al_eq(tag, sym("imm-i")) and al_equal(xa_air_v_op_arg1(src_op), 0)) or (al_eq(tag, sym("imm-f")) and al_equal(xa_air_v_op_arg1(src_op), "0.0")))
    rd = xa_be_a64_v_dst_reg(d0_xloc, 30)
    return xa_be_a64_v_put(d0_xloc, rd, fr, (xa_be_a64_emit([sym("v-movi0"), rd], st) if al_truthy(zero_p) else ((lambda sx: (lambda rs: (lambda s0: xa_be_a64_emit([sym("v-dup-elt"), arr, rd, rs, 0], s0))((st if (sx >= 0) else xa_be_a64_load_op_fpr_typed(src_op, ety, 31, loc_map, vmap, fr, data_map, st))))((sx if (sx >= 0) else 31)))(xa_be_a64_op_fpr_reg(src_op, loc_map, vmap, fr)) if (al_equal(ety, "f64") or al_equal(ety, "f32")) else (lambda sg: (lambda rs: (lambda s0: xa_be_a64_emit([sym("v-dup-gpr"), arr, rd, rs], s0))((st if (sg >= 0) else xa_be_a64_load_op_gpr(src_op, 16, loc_map, vmap, fr, None, data_map, st))))((sg if (sg >= 0) else 16)))(xa_be_a64_op_gpr_reg(src_op, loc_map, vmap, fr)))))

# Emit the scalar emulation of one i64 lane of `v.mul` / `v.fma` (a*b, or a*b + c, wrapping) in `tmp0..tmp2`.
def xa_be_a64_simd_lane_step(opstr, off, tmp0, tmp1, tmp2, t0, st):
    d_a = al_wrap((tmp0 + off))
    s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("mul"), 16, 16, t0], __th_3))(xa_be_a64_emit_load_off(sym("x"), t0, 29, al_wrap((tmp1 + off)), 17, __th_2)))(xa_be_a64_emit_load_off(sym("x"), 16, 29, d_a, 17, __th_1)))(st)
    s2 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("add-r"), 16, 16, t0], __th_2))(xa_be_a64_emit_load_off(sym("x"), t0, 29, al_wrap((tmp2 + off)), 17, __th_1)))(s1) if al_equal(opstr, "v.fma") else s1)
    return xa_be_a64_emit_store_off(sym("x"), 16, 29, d_a, 17, s2)

# Unroll the i64 lane emulation across lanes `0..lanes-1`.
def xa_be_a64_simd_lane_loop(opstr, idx, lanes, tmp0, tmp1, tmp2, t0, st):
    if (idx >= lanes):
        return st
    else:
        return xa_be_a64_simd_lane_loop(opstr, al_wrap((idx + 1)), lanes, tmp0, tmp1, tmp2, t0, xa_be_a64_simd_lane_step(opstr, al_wrap((idx * 8)), tmp0, tmp1, tmp2, t0, st))

# Lower `v.mul` / `v.fma` on i64 lanes, which NEON lacks: operands staged in `tmp0..tmp2`, lanes multiplied (and
# accumulated) in x16 and a saved GPR temp, the result reloaded from `tmp0`. Raises for any other element type.
def xa_be_a64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    vi = xa_be_a64_vec_info(vty)
    chk = (True if al_equal(nth(0, vi), "i64") else raise_err(("xa_be_a64: no lane emulation for " + opstr + " on " + nth(0, vi))))
    tmp0 = xa_be_a64_fr_tmp0(fr)
    tmp1 = xa_be_a64_fr_tmp1(fr)
    tmp2 = xa_be_a64_fr_tmp2(fr)
    tmp3 = xa_be_a64_fr_tmp3(fr)
    t0 = xa_be_a64_pick_gpr_temp(None)
    s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp1, 17, __th_4))(xa_be_a64_load_op_fpr(op_b, 30, loc_map, vmap, fr, data_map, __th_3)))(xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp0, 17, __th_2)))(xa_be_a64_load_op_fpr(op_a, 30, loc_map, vmap, fr, data_map, __th_1)))(st)
    s1 = (s0 if (op_c is None) else (lambda __th_1: (lambda __th_2: xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp2, 17, __th_2))(xa_be_a64_load_op_fpr(op_c, 30, loc_map, vmap, fr, data_map, __th_1)))(s0))
    s2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp3, 17, __th_3))(xa_be_a64_simd_lane_loop(opstr, 0, nth(1, vi), tmp0, tmp1, tmp2, t0, __th_2)))(xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp3, 17, __th_1)))(s1)
    dx = xa_be_a64_op_fpr_id(d0_xloc)
    if (dx >= 0):
        return xa_be_a64_emit_load_off(sym("q"), dx, 29, tmp0, 17, s2)
    else:
        return xa_be_a64_mov_xloc(d0_xloc, cons(sym("mem-simd"), tmp0), fr, s2)

# Fails closed (raises) when a `v.*` instruction's result or any operand (variable or `imm-type`) is a vector wider
# than 128 bits: the AArch64 lowering stages vectors through 16-byte temps. Returns t otherwise.
def xa_be_a64_v_chk_inst(opstr, args, d0_ty, valtbl):
    if (al_truthy(xa_be_a64_v_wide_ty_p(d0_ty)) or al_truthy(xa_be_a64_v_wide_ops_p(args, valtbl))):
        raise RuntimeError(("xa_be_a64: " + (opstr + " of a vector wider than 128 bits is x86-64 AVX only")))
    else:
        return True

# Whether an AIR type is a vector wider than 16 bytes.
def xa_be_a64_v_wide_ty_p(ty):
    return (pairp(ty) and (al_eq(head(ty), sym("vec")) and al_bool((nth(3, xa_be_a64_vec_info(ty)) > 16))))

# Whether any operand is a vector wider than 16 bytes (an `imm-type` payload or a variable's declared type).
def xa_be_a64_v_wide_ops_p(ops, valtbl):
    if (not pairp(ops)):
        return None
    elif al_truthy((lambda op: (al_or((xa_be_a64_v_wide_ty_p(xa_air_v_op_arg1(op)) if al_eq(xa_air_v_op_tag(op), sym("imm-type")) else None), lambda: (xa_be_a64_v_wide_ty_p(xa_air_v_op_type(op, valtbl)) if al_eq(xa_air_v_op_tag(op), sym("var")) else None)) if pairp(op) else None))(head(ops))):
        return True
    else:
        return xa_be_a64_v_wide_ops_p(tail(ops), valtbl)

# NEON mnemonic for a lane-wise `v.add`/`v.mul`/`v.cmpeq`/`v.fma`/`v.or` on element type `ety`, or nil where
# NEON has no instruction (64-bit integer multiply), which keeps the lane emulation.
def xa_be_a64_v_neon_mn(opstr, ety):
    fl = (al_equal(ety, "f64") or al_equal(ety, "f32"))
    if al_equal(opstr, "v.add"):
        if al_truthy(fl):
            return sym("v-fadd")
        else:
            return sym("v-add")
    elif al_equal(opstr, "v.mul"):
        if al_truthy(fl):
            return sym("v-fmul")
        elif al_equal(ety, "i64"):
            return None
        else:
            return sym("v-mul")
    elif al_equal(opstr, "v.cmpeq"):
        if al_truthy(fl):
            return sym("v-fcmeq")
        else:
            return sym("v-cmeq")
    elif al_equal(opstr, "v.fma"):
        if al_truthy(fl):
            return sym("v-fmla")
        elif al_equal(ety, "i64"):
            return None
        else:
            return sym("v-mla")
    elif al_equal(opstr, "v.or"):
        return sym("v-orr")
    else:
        return None

# Arrangement operand of a lane-wise NEON op: bytes (b8/b16) for the bitwise ORR, else the vector's lanes.
def xa_be_a64_v_op_arr(opstr, vty):
    if al_equal(opstr, "v.or"):
        if (nth(3, xa_be_a64_vec_info(vty)) > 8):
            return sym("b16")
        else:
            return sym("b8")
    else:
        return xa_be_a64_v_arr_of(vty)

# Lower `v.add`/`v.mul`/`v.cmpeq`/`v.or` as one NEON instruction vD = vA op vB (float lanes keep the a op b order,
# so NaN-payload selection matches the scalar FADD/FMUL path); spilled operands stage in v30/v31.
def xa_be_a64_emit_v_neon_bin(mn, arr, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st):
    pa = xa_be_a64_v_src(op_a, 30, loc_map, vmap, fr, data_map, st)
    pb = xa_be_a64_v_src(op_b, 31, loc_map, vmap, fr, data_map, tail(pa))
    rd = xa_be_a64_v_dst_reg(d0_xloc, 30)
    return xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit([mn, arr, rd, head(pa), head(pb)], tail(pb)))

# Lower `v.fma` (a*b + c: FMLA single-rounding for float lanes, MLA wrapping for integer lanes) accumulating into
# c's value: in place when the result shares c's register, else in the result register when it aliases neither
# multiplicand, else in v31. A spilled multiplicand loads into v30; when both are spilled the second borrows a
# caller-saved V register saved below sp.
def xa_be_a64_emit_v_neon_fma(mn, arr, d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st):
    dx = xa_be_a64_op_fpr_id(d0_xloc)
    ax = xa_be_a64_op_fpr_reg(op_a, loc_map, vmap, fr)
    bx = xa_be_a64_op_fpr_reg(op_b, loc_map, vmap, fr)
    cx = xa_be_a64_op_fpr_reg(op_c, loc_map, vmap, fr)
    acc = (dx if ((dx >= 0) and (al_num_eq(dx, cx) or ((not al_num_eq(dx, ax)) and (not al_num_eq(dx, bx))))) else 31)
    s0 = (st if al_num_eq(cx, acc) else (xa_be_a64_emit([sym("v-mov"), acc, cx], st) if (cx >= 0) else xa_be_a64_load_op_fpr(op_c, acc, loc_map, vmap, fr, data_map, st)))
    ra = (ax if (ax >= 0) else 30)
    s1 = (s0 if (ax >= 0) else xa_be_a64_load_op_fpr(op_a, 30, loc_map, vmap, fr, data_map, s0))
    same_ab = (al_bool((ax < 0)) and (al_bool((bx < 0)) and al_equal(op_a, op_b)))
    borrow = (al_bool((ax < 0)) and (al_bool((bx < 0)) and al_bool((not al_truthy(same_ab)))))
    tf = (xa_be_a64_pick_fpr_temp([cx, dx, acc, 30, 31]) if al_truthy(borrow) else -1)
    rb = (bx if (bx >= 0) else ((30 if al_truthy(same_ab) else tf) if (ax < 0) else 30))
    s2 = (s1 if ((bx >= 0) or al_truthy(same_ab)) else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_load_op_fpr(op_b, tf, loc_map, vmap, fr, data_map, __th_3))(xa_be_a64_emit([sym("str-q"), tf, 31, 0], __th_2)))(xa_be_a64_emit([sym("sub-i"), 31, 31, 16], __th_1)))(s1) if al_truthy(borrow) else xa_be_a64_load_op_fpr(op_b, 30, loc_map, vmap, fr, data_map, s1)))
    s3 = xa_be_a64_emit([mn, arr, acc, ra, rb], s2)
    s4 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("add-i"), 31, 31, 16], __th_2))(xa_be_a64_emit([sym("ldr-q"), tf, 31, 0], __th_1)))(s3) if al_truthy(borrow) else s3)
    return xa_be_a64_v_put(d0_xloc, acc, fr, s4)

# Lower `v.widen` of the low lanes: f32 -> f64 exactly with FCVTL, i32 -> i64 sign-extended with SXTL.
def xa_be_a64_emit_v_widen(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st):
    fl = al_equal(nth(0, xa_be_a64_vec_info(d0_ty)), "f64")
    ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st)
    rd = xa_be_a64_v_dst_reg(d0_xloc, 30)
    return xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit([(sym("v-fcvtl") if al_truthy(fl) else sym("v-sxtl")), rd, head(ps)], tail(ps)))

# Lower `v.extract` of lane k (scalar) or of the k-th 4/8/16-byte part (vector): from a V register by SMOV/UMOV
# (integer lanes sign-extended like the scalar loads) or a scalar DUP / register copy; from a spill slot by one load.
def xa_be_a64_emit_v_extract(d0_xloc, d0_ty, src_op, k, valtbl, loc_map, vmap, fr, data_map, st):
    sty = xa_air_v_op_type(src_op, valtbl)
    svi = xa_be_a64_vec_info(sty)
    ety = nth(0, svi)
    eb = nth(2, svi)
    vec_p = (pairp(d0_ty) and al_eq(head(d0_ty), sym("vec")))
    db = (nth(3, xa_be_a64_vec_info(d0_ty)) if al_truthy(vec_p) else eb)
    fp_p = (vec_p if al_truthy(vec_p) else (al_equal(ety, "f64") or al_equal(ety, "f32")))
    chk = (True if ((not al_truthy(fp_p)) or al_num_eq(db, 4) or al_num_eq(db, 8) or al_num_eq(db, 16)) else raise_err(("xa_be_a64: v.extract of a " + (str(db) + "-byte part is unsupported"))))
    sx = xa_be_a64_op_fpr_reg(src_op, loc_map, vmap, fr)
    sxl = (xa_be_a64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr) if al_eq(xa_air_v_op_tag(src_op), sym("var")) else None)
    moff = (tail(sxl) if ((sx < 0) and pairp(sxl) and (al_eq(head(sxl), sym("mem-simd")) or al_eq(head(sxl), sym("mem-16tmp")))) else None)
    if ((not (moff is None)) and al_truthy(fp_p)):
        rd = xa_be_a64_v_dst_reg(d0_xloc, 30)
        return xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit_load_off((sym("q") if al_num_eq(db, 16) else (sym("d") if al_num_eq(db, 8) else sym("s"))), rd, 29, al_wrap((moff + al_wrap((k * db)))), 17, st))
    elif (not (moff is None)):
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        rd = (dg if (dg >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_emit_load_off((sym("sb") if al_num_eq(eb, 1) else (sym("sh") if al_num_eq(eb, 2) else (sym("sw") if al_num_eq(eb, 4) else sym("x")))), rd, 29, al_wrap((moff + al_wrap((k * eb)))), 17, __th_1)
        return xa_be_a64_store_gpr(d0_xloc, rd, __th_2)
    elif al_truthy(fp_p):
        ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st)
        rs = head(ps)
        rd = xa_be_a64_v_dst_reg(d0_xloc, 31)
        return xa_be_a64_v_put(d0_xloc, rd, fr, ((tail(ps) if al_num_eq(rd, rs) else xa_be_a64_emit([sym("v-mov"), rd, rs], tail(ps))) if al_num_eq(db, 16) else (xa_be_a64_emit([sym("v-dup-d"), rd, rs, k], tail(ps)) if al_num_eq(db, 8) else xa_be_a64_emit([sym("v-dup-s"), rd, rs, k], tail(ps)))))
    else:
        ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st)
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        rd = (dg if (dg >= 0) else 16)
        mn = (sym("v-smov-b") if al_num_eq(eb, 1) else (sym("v-smov-h") if al_num_eq(eb, 2) else (sym("v-smov-s") if al_num_eq(eb, 4) else sym("v-umov-d"))))
        __th_1 = tail(ps)
        __th_2 = xa_be_a64_emit([mn, rd, head(ps), k], __th_1)
        return xa_be_a64_store_gpr(d0_xloc, rd, __th_2)

# Fold movemask bits in v31: each step merges adjacent s-byte lanes (each holding s/eb mask bits in its low bits)
# into 2s-byte lanes with USRA by 8s - s/eb, until each 64-bit lane holds its lanes' bits in its low byte.
def xa_be_a64_v_mask_fold_loop(s, eb, q, st):
    if (s >= 8):
        return st
    else:
        s2 = al_wrap((s * 2))
        arr = (sym("d2") if al_num_eq(s2, 8) else ((sym("s4") if al_truthy(q) else sym("s2")) if al_num_eq(s2, 4) else (sym("h8") if al_truthy(q) else sym("h4"))))
        return xa_be_a64_v_mask_fold_loop(s2, eb, q, xa_be_a64_emit([sym("v-usra"), arr, 31, 31, al_wrap((al_wrap((8 * s)) - al_div(s, eb)))], st))

# Lower `v.movemask` (lane sign bits packed into the low bits of a GPR): USHR isolates each sign bit, USRA folds
# lane pairs, then the low bytes of the two 64-bit halves are joined (masked to the vector's lane count).
def xa_be_a64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st):
    vty = xa_air_v_op_type(src_op, valtbl)
    vi = xa_be_a64_vec_info(vty)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    q = al_bool((nth(3, vi) > 8))
    half = al_div(8, eb)
    all = (al_wrap((2 * half)) if al_truthy(q) else half)
    ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st)
    dg = xa_be_a64_op_gpr_id(d0_xloc)
    rd = (dg if (dg >= 0) else 16)
    s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("v-umov-b"), rd, 31, 0], __th_3))(xa_be_a64_v_mask_fold_loop(eb, eb, q, __th_2)))(xa_be_a64_emit([sym("v-ushr"), xa_be_a64_v_arr_of(vty), 31, head(ps), al_wrap((al_wrap((8 * eb)) - 1))], __th_1)))(tail(ps))
    s1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("add-r-lsl"), rd, rd, 17, half], __th_2))(xa_be_a64_emit([sym("v-umov-b"), 17, 31, 8], __th_1)))(s0) if al_truthy(q) else s0)
    s2 = (xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), rd, rd, al_wrap((al_wrap((1 << (lanes & 63))) - 1)), 17, s1) if (lanes < all) else s1)
    return xa_be_a64_store_gpr(d0_xloc, rd, s2)

# Lower `v.reduce` with an across-lanes NEON form where it computes the lane fold's exact value: integer add
# (ADDV; ADDP for i64x2) and signed min/max (SMINV/SMAXV), sign-extended by SMOV; f64x2 add (FADDP); f32x4 add in
# f64 (FCVTL halves, sequential lane order, one final rounding). Returns nil for every other form.
def xa_be_a64_emit_v_neon_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    a0 = head(args)
    has_rop = (pairp(args) and al_eq(xa_air_v_op_tag(a0), sym("imm-sym")))
    rop = (string_downcase(xa_air_v_op_arg1(a0)) if al_truthy(has_rop) else "add")
    rem = (tail(args) if al_truthy(has_rop) else args)
    has_ty = (pairp(rem) and al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")))
    src_op = (nth(1, rem) if al_truthy(has_ty) else head(rem))
    vty = xa_air_v_op_type(src_op, valtbl)
    vi = xa_be_a64_vec_info(vty)
    ety = nth(0, vi)
    eb = nth(2, vi)
    tb = nth(3, vi)
    int_p = al_bool((not (al_equal(ety, "f64") or al_equal(ety, "f32"))))
    across = ((al_bool((eb < 8)) and (al_bool(al_num_eq(tb, 16)) or (al_bool(al_num_eq(tb, 8)) and al_bool((eb < 4))))) if al_truthy(int_p) else None)
    kind = (sym("v-addv") if (al_truthy(across) and al_equal(rop, "add")) else (sym("v-sminv") if (al_truthy(across) and al_equal(rop, "min")) else (sym("v-smaxv") if (al_truthy(across) and al_equal(rop, "max")) else (sym("i64-add") if (al_equal(ety, "i64") and al_num_eq(tb, 16) and al_equal(rop, "add")) else (sym("f64-add") if (al_equal(ety, "f64") and al_num_eq(tb, 16) and al_equal(rop, "add")) else (sym("f32-add") if (al_equal(ety, "f32") and al_num_eq(tb, 16) and al_equal(rop, "add")) else None))))))
    if (kind is None):
        return None
    else:
        ps = xa_be_a64_v_src(src_op, 30, loc_map, vmap, fr, data_map, st)
        rs = head(ps)
        s0 = tail(ps)
        if (al_eq(kind, sym("v-addv")) or al_eq(kind, sym("v-sminv")) or al_eq(kind, sym("v-smaxv")) or al_eq(kind, sym("i64-add"))):
            dg = xa_be_a64_op_gpr_id(d0_xloc)
            rd = (dg if (dg >= 0) else 16)
            s1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("v-umov-d"), rd, 31, 0], __th_2))(xa_be_a64_emit([sym("v-addp-d"), 31, rs], __th_1)))(s0) if al_eq(kind, sym("i64-add")) else (lambda __th_1: (lambda __th_2: xa_be_a64_emit([(sym("v-smov-b") if al_num_eq(eb, 1) else (sym("v-smov-h") if al_num_eq(eb, 2) else sym("v-smov-s"))), rd, 31, 0], __th_2))(xa_be_a64_emit([kind, xa_be_a64_v_arr_of(vty), 31, rs], __th_1)))(s0))
            return xa_be_a64_store_gpr(d0_xloc, rd, s1)
        elif al_eq(kind, sym("f64-add")):
            rd = xa_be_a64_v_dst_reg(d0_xloc, 31)
            return xa_be_a64_v_put(d0_xloc, rd, fr, xa_be_a64_emit([sym("v-faddp-d"), rd, rs], s0))
        else:
            rd = xa_be_a64_v_dst_reg(d0_xloc, 31)
            return xa_be_a64_v_put(d0_xloc, rd, fr, (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: xa_be_a64_emit([sym("fcvt-sd"), rd, 31], __th_7))(xa_be_a64_emit([sym("fadd-d"), 31, 31, 30], __th_6)))(xa_be_a64_emit([sym("v-dup-d"), 30, 30, 1], __th_5)))(xa_be_a64_emit([sym("fadd-d"), 31, 31, 30], __th_4)))(xa_be_a64_emit([sym("v-fcvtl2"), 30, rs], __th_3)))(xa_be_a64_emit([sym("v-faddp-d"), 31, 31], __th_2)))(xa_be_a64_emit([sym("v-fcvtl"), 31, rs], __th_1)))(s0))

# Emit one horizontal float reduction step (add, mul, or NaN-propagating min/max) on FPR accumulators.
def xa_be_a64_simd_red_float_step(rop, ety, d_x, tf, st):
    f32_p = al_equal(ety, "f32")
    s0 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("fcvt-ds"), 31, 31], __th_2))(xa_be_a64_emit_load_off(sym("s"), 31, 29, d_x, 17, __th_1)))(st) if al_truthy(f32_p) else xa_be_a64_emit_load_off(sym("d"), 31, 29, d_x, 17, st))
    if al_equal(rop, "mul"):
        return xa_be_a64_emit([sym("fmul-d"), tf, tf, 31], s0)
    elif (al_equal(rop, "min") or al_equal(rop, "max")):
        lsk_r = xa_be_a64_new_lbl(".Lvrfs_", s0)
        lsk = head(lsk_r)
        lcp_r = xa_be_a64_new_lbl(".Lvrfc_", tail(lsk_r))
        lcp = head(lcp_r)
        cc = ("le" if al_equal(rop, "min") else "ge")
        __th_1 = tail(lcp_r)
        __th_2 = xa_be_a64_emit([sym("fcmp-d"), tf, tf], __th_1)
        __th_3 = xa_be_a64_emit([sym("bcond"), "vs", lsk], __th_2)
        __th_4 = xa_be_a64_emit([sym("fcmp-d"), 31, 31], __th_3)
        __th_5 = xa_be_a64_emit([sym("bcond"), "vs", lcp], __th_4)
        __th_6 = xa_be_a64_emit([sym("fcmp-d"), tf, 31], __th_5)
        __th_7 = xa_be_a64_emit([sym("bcond"), cc, lsk], __th_6)
        __th_8 = xa_be_a64_emit([sym("lbl"), lcp], __th_7)
        __th_9 = xa_be_a64_emit([sym("fmov-dd"), tf, 31], __th_8)
        return xa_be_a64_emit([sym("lbl"), lsk], __th_9)
    else:
        return xa_be_a64_emit([sym("fadd-d"), tf, tf, 31], s0)

# Unroll horizontal floating-point vector reduction across lanes `1..lanes-1`.
def xa_be_a64_simd_red_float_loop(rop, ety, idx, lanes, eb, tmp0, tf, st):
    if (idx >= lanes):
        return st
    else:
        return xa_be_a64_simd_red_float_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tf, xa_be_a64_simd_red_float_step(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tf, st))

# Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes `1..lanes-1`.
def xa_be_a64_simd_red_int_loop(rop, ety, idx, lanes, eb, tmp0, r_acc, st):
    if (idx >= lanes):
        return st
    else:
        d_x = al_wrap((tmp0 + al_wrap((idx * eb))))
        signed_p = (al_equal(rop, "min") or al_equal(rop, "max"))
        wk = ((sym("sb") if al_truthy(signed_p) else sym("b")) if al_equal(ety, "i8") else ((sym("sh") if al_truthy(signed_p) else sym("h")) if al_equal(ety, "i16") else ((sym("sw") if al_truthy(signed_p) else sym("w")) if al_equal(ety, "i32") else sym("x"))))
        s1 = xa_be_a64_emit_load_off(wk, 16, 29, d_x, 17, st)
        s2 = (xa_be_a64_emit([sym("mul"), r_acc, r_acc, 16], s1) if al_equal(rop, "mul") else (xa_be_a64_emit([sym("and-r"), r_acc, r_acc, 16], s1) if al_equal(rop, "and") else (xa_be_a64_emit([sym("orr-r"), r_acc, r_acc, 16], s1) if al_equal(rop, "or") else (xa_be_a64_emit([sym("eor-r"), r_acc, r_acc, 16], s1) if al_equal(rop, "xor") else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("csel"), r_acc, 16, r_acc, "lt"], __th_2))(xa_be_a64_emit([sym("cmp-r"), 16, r_acc], __th_1)))(s1) if al_equal(rop, "min") else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("csel"), r_acc, 16, r_acc, "gt"], __th_2))(xa_be_a64_emit([sym("cmp-r"), 16, r_acc], __th_1)))(s1) if al_equal(rop, "max") else xa_be_a64_emit([sym("add-r"), r_acc, r_acc, 16], s1)))))))
        return xa_be_a64_simd_red_int_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, r_acc, s2)

# Lower `v.reduce` by spilling the vector to `tmp0` and folding all lanes into a scalar GPR or FPR.
def xa_be_a64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st):
    a0 = head(args)
    has_rop = (pairp(args) and al_eq(xa_air_v_op_tag(a0), sym("imm-sym")))
    rop = (string_downcase(xa_air_v_op_arg1(a0)) if al_truthy(has_rop) else "add")
    rem = (tail(args) if al_truthy(has_rop) else args)
    has_ty = (pairp(rem) and al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")))
    src_op = (nth(1, rem) if al_truthy(has_ty) else head(rem))
    vty = xa_air_v_op_type(src_op, valtbl)
    vi = xa_be_a64_vec_info(vty)
    ety = nth(0, vi)
    lanes = nth(1, vi)
    eb = nth(2, vi)
    is_fl = (al_equal(ety, "f64") or al_equal(ety, "f32"))
    tmp0 = xa_be_a64_fr_tmp0(fr)
    tmp1 = xa_be_a64_fr_tmp1(fr)
    if al_truthy(is_fl):
        dx = xa_be_a64_op_fpr_id(d0_xloc)
        tf = (dx if (dx >= 0) else 30)
        s0 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_load_off((sym("s") if al_equal(ety, "f32") else sym("d")), tf, 29, tmp0, 17, __th_3))(xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp0, 17, __th_2)))(xa_be_a64_load_op_fpr(src_op, 30, loc_map, vmap, fr, data_map, __th_1)))(st)
        s1 = (xa_be_a64_emit([sym("fcvt-ds"), tf, tf], s0) if al_equal(ety, "f32") else s0)
        s2 = xa_be_a64_simd_red_float_loop(rop, ety, 1, lanes, eb, tmp0, tf, s1)
        s3 = (xa_be_a64_emit([sym("fcvt-sd"), tf, tf], s2) if al_equal(ety, "f32") else s2)
        return xa_be_a64_store_fpr(d0_xloc, tf, fr, s3)
    else:
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else xa_be_a64_pick_gpr_temp(None))
        signed_p = (al_equal(rop, "min") or al_equal(rop, "max"))
        wk = ((sym("sb") if al_truthy(signed_p) else sym("b")) if al_equal(ety, "i8") else ((sym("sh") if al_truthy(signed_p) else sym("h")) if al_equal(ety, "i16") else ((sym("sw") if al_truthy(signed_p) else sym("w")) if al_equal(ety, "i32") else sym("x"))))
        s0 = (xa_be_a64_emit_store_off(sym("x"), r_d, 29, tmp1, 17, st) if (dg < 0) else st)
        s1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_load_off(wk, r_d, 29, tmp0, 17, __th_3))(xa_be_a64_emit_store_off(sym("q"), 30, 29, tmp0, 17, __th_2)))(xa_be_a64_load_op_fpr(src_op, 30, loc_map, vmap, fr, data_map, __th_1)))(s0)
        s2 = xa_be_a64_simd_red_int_loop(rop, ety, 1, lanes, eb, tmp0, r_d, s1)
        s3 = xa_be_a64_wrap_reg_width(r_d, ety, True, s2)
        s4 = xa_be_a64_store_gpr(d0_xloc, r_d, s3)
        if (dg < 0):
            return xa_be_a64_emit_load_off(sym("x"), r_d, 29, tmp1, 17, s4)
        else:
            return s4

# Linux AArch64 (asm-generic/unistd.h) syscall table
def xa_be_a64_sys_num(sname):
    if al_equal(sname, "getcwd"):
        return 17
    elif al_equal(sname, "dup"):
        return 23
    elif al_equal(sname, "dup3"):
        return 24
    elif al_equal(sname, "fcntl"):
        return 25
    elif al_equal(sname, "ioctl"):
        return 29
    elif al_equal(sname, "flock"):
        return 32
    elif al_equal(sname, "mkdirat"):
        return 34
    elif al_equal(sname, "unlinkat"):
        return 35
    elif al_equal(sname, "renameat"):
        return 38
    elif al_equal(sname, "ftruncate"):
        return 46
    elif al_equal(sname, "chdir"):
        return 49
    elif al_equal(sname, "fchmod"):
        return 52
    elif al_equal(sname, "fchmodat"):
        return 53
    elif al_equal(sname, "openat"):
        return 56
    elif al_equal(sname, "close"):
        return 57
    elif al_equal(sname, "pipe2"):
        return 59
    elif al_equal(sname, "getdents64"):
        return 61
    elif al_equal(sname, "lseek"):
        return 62
    elif al_equal(sname, "read"):
        return 63
    elif al_equal(sname, "write"):
        return 64
    elif al_equal(sname, "readv"):
        return 65
    elif al_equal(sname, "writev"):
        return 66
    elif al_equal(sname, "pread64"):
        return 67
    elif al_equal(sname, "pwrite64"):
        return 68
    elif al_equal(sname, "ppoll"):
        return 73
    elif al_equal(sname, "readlinkat"):
        return 78
    elif al_equal(sname, "newfstatat"):
        return 79
    elif al_equal(sname, "fstat"):
        return 80
    elif al_equal(sname, "fsync"):
        return 82
    elif al_equal(sname, "fdatasync"):
        return 83
    elif al_equal(sname, "exit"):
        return 93
    elif al_equal(sname, "exit_group"):
        return 94
    elif al_equal(sname, "futex"):
        return 98
    elif al_equal(sname, "nanosleep"):
        return 101
    elif al_equal(sname, "clock_gettime"):
        return 113
    elif al_equal(sname, "sched_yield"):
        return 124
    elif al_equal(sname, "kill"):
        return 129
    elif al_equal(sname, "rt_sigaction"):
        return 134
    elif al_equal(sname, "getrlimit"):
        return 163
    elif al_equal(sname, "umask"):
        return 166
    elif al_equal(sname, "prctl"):
        return 167
    elif al_equal(sname, "getpid"):
        return 172
    elif al_equal(sname, "getppid"):
        return 173
    elif al_equal(sname, "getuid"):
        return 174
    elif al_equal(sname, "geteuid"):
        return 175
    elif al_equal(sname, "getgid"):
        return 176
    elif al_equal(sname, "getegid"):
        return 177
    elif al_equal(sname, "gettid"):
        return 178
    elif al_equal(sname, "socket"):
        return 198
    elif al_equal(sname, "bind"):
        return 200
    elif al_equal(sname, "listen"):
        return 201
    elif al_equal(sname, "accept"):
        return 202
    elif al_equal(sname, "connect"):
        return 203
    elif al_equal(sname, "sendto"):
        return 206
    elif al_equal(sname, "recvfrom"):
        return 207
    elif al_equal(sname, "setsockopt"):
        return 208
    elif al_equal(sname, "getsockopt"):
        return 209
    elif al_equal(sname, "shutdown"):
        return 210
    elif al_equal(sname, "brk"):
        return 214
    elif al_equal(sname, "munmap"):
        return 215
    elif al_equal(sname, "clone"):
        return 220
    elif al_equal(sname, "execve"):
        return 221
    elif al_equal(sname, "mmap"):
        return 222
    elif al_equal(sname, "mprotect"):
        return 226
    elif al_equal(sname, "accept4"):
        return 242
    elif al_equal(sname, "wait4"):
        return 260
    elif al_equal(sname, "prlimit64"):
        return 261
    elif al_equal(sname, "renameat2"):
        return 276
    elif al_equal(sname, "seccomp"):
        return 277
    elif al_equal(sname, "getrandom"):
        return 278
    elif al_equal(sname, "statx"):
        return 291
    elif al_equal(sname, "close_range"):
        return 436
    else:
        return None

# Test whether an AIR opcode name is one of the 10 integer comparison ops (`l.eq`..`l.uge`).
def xa_be_a64_cmp_op_p(opstr):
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
            return (al_equal(opstr, "l.ult") or (al_equal(opstr, "l.ule") or (al_equal(opstr, "l.ugt") or al_equal(opstr, "l.uge"))))
        else:
            return None

# Map an AIR integer comparison opcode to its ARMv8 condition code (`eq/ne/lt/le/gt/ge/cc/ls/hi/cs`).
def xa_be_a64_cmp_op_cc(opstr):
    if al_equal(opstr, "l.eq"):
        return "eq"
    elif al_equal(opstr, "l.ne"):
        return "ne"
    elif al_equal(opstr, "l.lt"):
        return "lt"
    elif al_equal(opstr, "l.le"):
        return "le"
    elif al_equal(opstr, "l.gt"):
        return "gt"
    elif al_equal(opstr, "l.ge"):
        return "ge"
    elif al_equal(opstr, "l.ult"):
        return "cc"
    elif al_equal(opstr, "l.ule"):
        return "ls"
    elif al_equal(opstr, "l.ugt"):
        return "hi"
    else:
        return "cs"

# Main per-instruction lowering dispatcher
# Classify a `l.select` arm (`gpr`, `zero` for XZR, `dmem`, `mem`, or `imm`) to choose branchless `csel` vs branch.
def xa_be_a64_sel_arm_kind(op, loc_map, vmap, fr):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        xloc = xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr)
        if al_eq(head(xloc), sym("gpr")):
            return cons(sym("gpr"), tail(xloc))
        elif (al_eq(head(xloc), sym("mem")) and al_truthy(xa_be_a64_off_direct_p(tail(xloc), 8))):
            return cons(sym("dmem"), None)
        else:
            return cons(sym("mem"), None)
    elif (al_eq(xa_air_v_op_tag(op), sym("imm-i")) and al_equal(xa_air_v_op_arg1(op), 0)):
        return cons(sym("zero"), 31)
    else:
        return cons(sym("imm"), None)

# Emit an unrolled 16B (`ldp`/`stp`), 8B, 4B, 2B, 1B copy sequence for constant `l.memcpy` lengths <= 64 bytes.
def xa_be_a64_emit_memcpy_unroll(off, rem, st):
    if (rem <= 0):
        return st
    elif (rem >= 16):
        q = al_div(off, 8)
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("ldp-off"), 16, 17, 1, q], __th_1)
        __th_3 = xa_be_a64_emit([sym("stp-off"), 16, 17, 0, q], __th_2)
        return xa_be_a64_emit_memcpy_unroll(al_wrap((off + 16)), al_wrap((rem - 16)), __th_3)
    elif (rem >= 8):
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("ldr-x"), 16, 1, off], __th_1)
        __th_3 = xa_be_a64_emit([sym("str-x"), 16, 0, off], __th_2)
        return xa_be_a64_emit_memcpy_unroll(al_wrap((off + 8)), al_wrap((rem - 8)), __th_3)
    elif (rem >= 4):
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("ldr-w"), 16, 1, off], __th_1)
        __th_3 = xa_be_a64_emit([sym("str-w"), 16, 0, off], __th_2)
        return xa_be_a64_emit_memcpy_unroll(al_wrap((off + 4)), al_wrap((rem - 4)), __th_3)
    elif (rem >= 2):
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("ldr-h"), 16, 1, off], __th_1)
        __th_3 = xa_be_a64_emit([sym("str-h"), 16, 0, off], __th_2)
        return xa_be_a64_emit_memcpy_unroll(al_wrap((off + 2)), al_wrap((rem - 2)), __th_3)
    else:
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("ldr-b"), 16, 1, off], __th_1)
        __th_3 = xa_be_a64_emit([sym("str-b"), 16, 0, off], __th_2)
        return xa_be_a64_emit_memcpy_unroll(al_wrap((off + 1)), al_wrap((rem - 1)), __th_3)

# Main per-instruction AArch64 lowering dispatcher covering all AIR-L ALU, FP, SIMD, memory,
# atomic, closure, arena, catch, syscall, icache-flush (`dc-cvau`/`ic-ivau`), and call instructions.
def xa_be_a64_lower_inst(ins, ipos, air_fn, ctx, st):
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
    d0_xloc = (xa_be_a64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr) if al_truthy(has_d0) else None)
    if al_num_eq(c0, 99):
        if (al_equal(opstr, "call") or al_equal(opstr, "call.u")):
            cname = xa_air_v_callee_name(args)
            flbl = xa_be_a64_fn_lbl(cname, fn_lbl_map)
            st0 = (xa_be_a64_emit([sym("str-x"), 31, 28, 224], st) if (xa_list_len(dsts) > 1) else st)
            st1 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("bl"), flbl], __th_2))(xa_be_a64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1)))(st0)
            return xa_be_a64_emit_recv_results(dsts, loc_map, vmap, fr, st1)
        elif al_equal(opstr, "call.rt"):
            return xa_be_a64_emit_call_rt(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        elif al_equal(opstr, "call.clo"):
            return xa_be_a64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_a64: " + opstr))
    elif al_num_eq(c0, 104):
        if al_equal(opstr, "h.const"):
            return xa_be_a64_store_const_xloc(d0_xloc, head(args), True, data_map, st)
        elif al_equal(opstr, "h.refine"):
            return xa_be_a64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        elif al_equal(opstr, "h.clo.new"):
            return xa_be_a64_emit_clo_new(d0_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "h.mv.call"):
            return xa_be_a64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        elif al_equal(opstr, "h.arena.enter"):
            return xa_be_a64_emit([sym("bl"), "rt_arena_enter"], st)
        elif al_equal(opstr, "h.arena.exit"):
            return xa_be_a64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "h.catch.enter"):
            return xa_be_a64_emit_catch_enter(args, blk_lbl_map, bmap, st)
        elif al_equal(opstr, "h.catch.exit"):
            __th_1 = st
            __th_2 = xa_be_a64_emit([sym("ldr-x"), 16, 28, 208], __th_1)
            __th_3 = xa_be_a64_emit([sym("ldr-x"), 16, 16, 0], __th_2)
            return xa_be_a64_emit([sym("str-x"), 16, 28, 208], __th_3)
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_a64: " + opstr))
    elif al_num_eq(c0, 118):
        if (not al_truthy(xa_be_a64_v_chk_inst(opstr, args, d0_ty, valtbl))):
            return st
        elif al_equal(opstr, "v.load"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            return xa_be_a64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.store"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            vty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else xa_air_v_op_type(nth(2, rem), valtbl))
            return xa_be_a64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
        elif (al_equal(opstr, "v.add") or al_equal(opstr, "v.mul") or al_equal(opstr, "v.cmpeq") or al_equal(opstr, "v.or")):
            op_a = nth(0, args)
            op_b = nth(1, args)
            vty = xa_air_v_op_type(op_a, valtbl)
            mn = xa_be_a64_v_neon_mn(opstr, nth(0, xa_be_a64_vec_info(vty)))
            if (mn is None):
                return xa_be_a64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, None, loc_map, vmap, fr, data_map, st)
            else:
                return xa_be_a64_emit_v_neon_bin(mn, xa_be_a64_v_op_arr(opstr, vty), d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.fma"):
            op_a = nth(0, args)
            op_b = nth(1, args)
            op_c = nth(2, args)
            vty = xa_air_v_op_type(op_a, valtbl)
            mn = xa_be_a64_v_neon_mn(opstr, nth(0, xa_be_a64_vec_info(vty)))
            if (mn is None):
                return xa_be_a64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
            else:
                return xa_be_a64_emit_v_neon_fma(mn, xa_be_a64_v_arr_of(vty), d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.movemask"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_a64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.broadcast"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_a64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.reduce"):
            r = xa_be_a64_emit_v_neon_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
            if (r is None):
                return xa_be_a64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
            else:
                return r
        elif al_equal(opstr, "v.widen"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
            return xa_be_a64_emit_v_widen(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.extract"):
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            rem = (tail(args) if al_truthy(has_ty) else args)
            return xa_be_a64_emit_v_extract(d0_xloc, d0_ty, nth(0, rem), xa_air_v_op_arg1(nth(1, rem)), valtbl, loc_map, vmap, fr, data_map, st)
        elif al_equal(opstr, "v.zeroupper"):
            return st
        else:
            raise RuntimeError(("Unsupported AIR-L instruction in xa_be_a64: " + opstr))
    elif al_equal(opstr, "l.load"):
        return xa_be_a64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.store"):
        return xa_be_a64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.add"):
        return xa_be_a64_emit_alu_gpr(sym("add-r"), sym("add"), d0_xloc, nth(0, args), nth(1, args), d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.and"):
        return xa_be_a64_emit_alu_gpr(sym("and-r"), sym("and"), d0_xloc, nth(0, args), nth(1, args), d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.sub"):
        return xa_be_a64_emit_alu_gpr(sym("sub-r"), sym("sub"), d0_xloc, nth(0, args), nth(1, args), d0_ty, loc_map, vmap, fr, data_map, st)
    elif al_truthy(xa_be_a64_cmp_op_p(opstr)):
        return xa_be_a64_emit_cmp_b1(xa_be_a64_cmp_op_cc(opstr), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.clo.self"):
        return st
    elif (al_equal(opstr, "l.val.bits") or al_equal(opstr, "l.ptr.to.i64") or al_equal(opstr, "l.i64.to.ptr") or al_equal(opstr, "l.val.from.i64")):
        return xa_be_a64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.ptr.add"):
        return xa_be_a64_emit_alu_gpr(sym("add-r"), sym("add"), d0_xloc, nth(0, args), nth(1, args), "i64", loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.hp.get"):
        return xa_be_a64_store_gpr(d0_xloc, 27, st)
    elif al_equal(opstr, "l.hp.set"):
        return xa_be_a64_load_op_gpr(head(args), 27, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.hl.get"):
        return xa_be_a64_store_gpr(d0_xloc, 26, st)
    elif al_equal(opstr, "l.hl.set"):
        return xa_be_a64_load_op_gpr(head(args), 26, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.fp.get"):
        return xa_be_a64_store_gpr(d0_xloc, 29, st)
    elif al_equal(opstr, "l.alloca"):
        dname = str(xa_air_v_dst_name(d0))
        aoff = xa_be_a64_fr_alloca_map(fr).get(dname)
        if (aoff is None):
            raise RuntimeError(("Missing A64 alloca frame slot for: " + dname))
        else:
            eff_off = (xa_be_a64_fr_alloca_base(fr) + aoff)
            dg = xa_be_a64_op_gpr_id(d0_xloc)
            r_d = (dg if (dg >= 0) else 16)
            st1 = xa_be_a64_emit_add_off(r_d, 29, eff_off, 17, st)
            return xa_be_a64_store_gpr(d0_xloc, r_d, st1)
    elif al_equal(opstr, "l.icache.flush"):
        ldc_r = xa_be_a64_new_lbl(".La_icdc_", st)
        ldc = head(ldc_r)
        ldcd_r = xa_be_a64_new_lbl(".La_icdcd_", tail(ldc_r))
        ldcd = head(ldcd_r)
        lic_r = xa_be_a64_new_lbl(".La_icic_", tail(ldcd_r))
        lic = head(lic_r)
        licd_r = xa_be_a64_new_lbl(".La_icicd_", tail(lic_r))
        licd = head(licd_r)
        ldn_r = xa_be_a64_new_lbl(".La_icdn_", tail(licd_r))
        ldn = head(ldn_r)
        __th_1 = tail(ldn_r)
        __th_2 = xa_be_a64_emit([sym("stp-pre"), 9, 10, 31, -4], __th_1)
        __th_3 = xa_be_a64_emit([sym("stp-off"), 11, 12, 31, 2], __th_2)
        __th_4 = xa_be_a64_load_op_gpr(nth(0, args), 16, loc_map, vmap, fr, None, data_map, __th_3)
        __th_5 = xa_be_a64_load_op_gpr(nth(1, args), 10, loc_map, vmap, fr, None, data_map, __th_4)
        __th_6 = xa_be_a64_emit([sym("mov-rr"), 9, 16], __th_5)
        __th_7 = xa_be_a64_emit([sym("cmp-i"), 10, 0], __th_6)
        __th_8 = xa_be_a64_emit([sym("bcond"), "le", ldn], __th_7)
        __th_9 = xa_be_a64_emit([sym("add-r"), 10, 9, 10], __th_8)
        __th_10 = xa_be_a64_emit([sym("mrs-ctr-el0"), 11], __th_9)
        __th_11 = xa_be_a64_emit([sym("ubfm"), 12, 11, 16, 19], __th_10)
        __th_12 = xa_be_a64_emit([sym("movz"), 16, 4, 0], __th_11)
        __th_13 = xa_be_a64_emit([sym("lslv"), 12, 16, 12], __th_12)
        __th_14 = xa_be_a64_emit([sym("sub-i"), 16, 12, 1], __th_13)
        __th_15 = xa_be_a64_emit([sym("mvn-r"), 16, 16], __th_14)
        __th_16 = xa_be_a64_emit([sym("and-r"), 16, 9, 16], __th_15)
        __th_17 = xa_be_a64_emit([sym("lbl"), ldc], __th_16)
        __th_18 = xa_be_a64_emit([sym("cmp-r"), 16, 10], __th_17)
        __th_19 = xa_be_a64_emit([sym("bcond"), "cs", ldcd], __th_18)
        __th_20 = xa_be_a64_emit([sym("dc-cvau"), 16], __th_19)
        __th_21 = xa_be_a64_emit([sym("add-r"), 16, 16, 12], __th_20)
        __th_22 = xa_be_a64_emit([sym("b"), ldc], __th_21)
        __th_23 = xa_be_a64_emit([sym("lbl"), ldcd], __th_22)
        __th_24 = xa_be_a64_emit([sym("dsb-ish")], __th_23)
        __th_25 = xa_be_a64_emit([sym("and-bm"), 12, 11, 0, 3], __th_24)
        __th_26 = xa_be_a64_emit([sym("movz"), 16, 4, 0], __th_25)
        __th_27 = xa_be_a64_emit([sym("lslv"), 12, 16, 12], __th_26)
        __th_28 = xa_be_a64_emit([sym("sub-i"), 16, 12, 1], __th_27)
        __th_29 = xa_be_a64_emit([sym("mvn-r"), 16, 16], __th_28)
        __th_30 = xa_be_a64_emit([sym("and-r"), 16, 9, 16], __th_29)
        __th_31 = xa_be_a64_emit([sym("lbl"), lic], __th_30)
        __th_32 = xa_be_a64_emit([sym("cmp-r"), 16, 10], __th_31)
        __th_33 = xa_be_a64_emit([sym("bcond"), "cs", licd], __th_32)
        __th_34 = xa_be_a64_emit([sym("ic-ivau"), 16], __th_33)
        __th_35 = xa_be_a64_emit([sym("add-r"), 16, 16, 12], __th_34)
        __th_36 = xa_be_a64_emit([sym("b"), lic], __th_35)
        __th_37 = xa_be_a64_emit([sym("lbl"), licd], __th_36)
        __th_38 = xa_be_a64_emit([sym("dsb-ish")], __th_37)
        __th_39 = xa_be_a64_emit([sym("isb")], __th_38)
        __th_40 = xa_be_a64_emit([sym("lbl"), ldn], __th_39)
        __th_41 = xa_be_a64_emit([sym("ldp-off"), 11, 12, 31, 2], __th_40)
        return xa_be_a64_emit([sym("ldp-post"), 9, 10, 31, 4], __th_41)
    elif al_equal(opstr, "l.sym.addr"):
        lbl = str(xa_air_v_op_arg1(nth(0, args)))
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("adr-lbl"), r_d, lbl], __th_1)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.fix.word"):
        if al_truthy(xa_be_a64_attr_flag_p(xa_air_inst_attrs(ins), "tag0")):
            return xa_be_a64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        else:
            r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), r_d, r_d, -8, 17, __th_2)
            return xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.bitcast"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        dty = str(d0_ty)
        if (al_equal(dty, "f32") and al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))):
            dx = xa_be_a64_op_fpr_id(d0_xloc)
            tx = (dx if (dx >= 0) else 30)
            __th_1 = st
            __th_2 = xa_be_a64_load_op_fpr_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1)
            return xa_be_a64_store_fpr(d0_xloc, tx, fr, __th_2)
        elif al_equal(dty, "i32"):
            s1 = xa_be_a64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
            dg = xa_be_a64_op_gpr_id(d0_xloc)
            if (dg >= 0):
                return xa_be_a64_wrap_reg_width(dg, "i32", True, s1)
            else:
                __th_1 = s1
                __th_2 = xa_be_a64_load_gpr(d0_xloc, 16, __th_1)
                __th_3 = xa_be_a64_wrap_reg_width(16, "i32", True, __th_2)
                return xa_be_a64_store_gpr(d0_xloc, 16, __th_3)
        else:
            return xa_be_a64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
    elif al_equal(opstr, "l.zext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        st1 = xa_be_a64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st)
        __th_1 = (xa_be_a64_wrap_reg_width(r_d, sty, None, st1) if (not al_equal(sty, "b1")) else (st1 if al_truthy(xa_air_opt_l_cmp_result_p(src_op, valtbl)) else xa_be_a64_emit([sym("and-bm"), r_d, r_d, 0, 0], st1)))
        __th_2 = xa_be_a64_wrap_reg_width(r_d, str(d0_ty), True, __th_1)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.sext"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        sty = str(xa_air_v_op_type(src_op, valtbl))
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_wrap_reg_width(r_d, sty, True, __th_2)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.trunc"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = (nth(1, args) if al_truthy(has_ty) else head(args))
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_wrap_reg_width(r_d, str(d0_ty), True, __th_2)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.mul"):
        return xa_be_a64_emit_alu_gpr(sym("mul"), sym("mul"), d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.or"):
        return xa_be_a64_emit_alu_gpr(sym("orr-r"), sym("or"), d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.xor"):
        return xa_be_a64_emit_alu_gpr(sym("eor-r"), sym("xor"), d0_xloc, nth(0, args), nth(1, args), str(d0_ty), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.not"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("mvn-r"), r_d, r_d], __th_2)
        __th_4 = xa_be_a64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
    elif al_equal(opstr, "l.neg"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("neg-r"), r_d, r_d], __th_2)
        __th_4 = xa_be_a64_wrap_reg_width(r_d, str(d0_ty), True, __th_3)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
    elif (al_equal(opstr, "l.add.ovf") or al_equal(opstr, "l.sub.ovf") or al_equal(opstr, "l.mul.ovf") or al_equal(opstr, "l.add.c") or al_equal(opstr, "l.sub.c")):
        d1_xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
        kind = (sym("add-ovf") if al_equal(opstr, "l.add.ovf") else (sym("sub-ovf") if al_equal(opstr, "l.sub.ovf") else (sym("add-c") if al_equal(opstr, "l.add.c") else (sym("sub-c") if al_equal(opstr, "l.sub.c") else sym("mul-ovf")))))
        return tail(xa_be_a64_emit_alu_ovf_core(kind, d0_xloc, d1_xloc, True, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st))
    elif al_equal(opstr, "l.shl"):
        return xa_be_a64_emit_shift("shl", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.shr"):
        return xa_be_a64_emit_shift("shr", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.sar"):
        return xa_be_a64_emit_shift("sar", str(d0_ty), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.sdiv") or al_equal(opstr, "l.udiv") or al_equal(opstr, "l.srem") or al_equal(opstr, "l.urem")):
        return xa_be_a64_emit_divrem(opstr, d0_ty, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.mulh") or al_equal(opstr, "l.umulh")):
        op_a = nth(0, args)
        op_b = nth(1, args)
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        ag = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_a), sym("var")) else -1)
        bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_b), sym("var")) else -1)
        r_d = (dg if (dg >= 0) else 16)
        ra = (ag if (ag >= 0) else 16)
        rb = (bg if (bg >= 0) else 17)
        mulh_op = (sym("smulh") if al_equal(opstr, "l.mulh") else sym("umulh"))
        st1 = (st if (ag >= 0) else xa_be_a64_load_op_gpr(op_a, 16, loc_map, vmap, fr, None, data_map, st))
        st2 = (st1 if (bg >= 0) else xa_be_a64_load_op_gpr(op_b, 17, loc_map, vmap, fr, None, data_map, st1))
        __th_1 = st2
        __th_2 = xa_be_a64_emit([mulh_op, r_d, ra, rb], __th_1)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.select"):
        op_c = nth(0, args)
        op_t = nth(1, args)
        op_f = nth(2, args)
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        kt = (xa_be_a64_sel_arm_kind(op_t, loc_map, vmap, fr) if (dg >= 0) else None)
        kf = (xa_be_a64_sel_arm_kind(op_f, loc_map, vmap, fr) if (dg >= 0) else None)
        if ((dg >= 0) and (not al_truthy(xa_air_v_float_type_p(d0_ty))) and (not (al_eq(head(kt), sym("mem")) and al_eq(head(kf), sym("mem"))))):
            cg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_c), sym("var")) else -1)
            st1 = (xa_be_a64_emit([sym("cmp-i"), cg, 0], st) if (cg >= 0) else (lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_2))(xa_be_a64_load_op_gpr(op_c, 16, loc_map, vmap, fr, None, data_map, __th_1)))(st))
            rt = (tail(kt) if al_eq(head(kt), sym("gpr")) else (31 if al_eq(head(kt), sym("zero")) else 16))
            rf = (tail(kf) if al_eq(head(kf), sym("gpr")) else (31 if al_eq(head(kf), sym("zero")) else 17))
            st2 = ((lambda s_f: (xa_be_a64_load_op_gpr(op_t, 16, loc_map, vmap, fr, None, data_map, s_f) if al_num_eq(rt, 16) else s_f))(xa_be_a64_load_op_gpr(op_f, 17, loc_map, vmap, fr, None, data_map, st1)) if al_eq(head(kf), sym("mem")) else (lambda s_t: (xa_be_a64_load_op_gpr(op_f, 17, loc_map, vmap, fr, None, data_map, s_t) if al_num_eq(rf, 17) else s_t))((xa_be_a64_load_op_gpr(op_t, 16, loc_map, vmap, fr, None, data_map, st1) if al_num_eq(rt, 16) else st1)))
            return xa_be_a64_emit([sym("csel"), dg, rt, rf, "ne"], st2)
        else:
            lf_r = xa_be_a64_new_lbl(".Lself_", st)
            lf = head(lf_r)
            ldn_r = xa_be_a64_new_lbl(".Lseldn_", tail(lf_r))
            ldn = head(ldn_r)
            __th_1 = tail(ldn_r)
            __th_2 = xa_be_a64_load_op_gpr(op_c, 16, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_2)
            __th_4 = xa_be_a64_emit([sym("bcond"), "eq", lf], __th_3)
            __th_5 = xa_be_a64_move_op_to_xloc(d0_xloc, op_t, loc_map, vmap, fr, None, data_map, __th_4)
            __th_6 = xa_be_a64_emit([sym("b"), ldn], __th_5)
            __th_7 = xa_be_a64_emit([sym("lbl"), lf], __th_6)
            __th_8 = xa_be_a64_move_op_to_xloc(d0_xloc, op_f, loc_map, vmap, fr, None, data_map, __th_7)
            return xa_be_a64_emit([sym("lbl"), ldn], __th_8)
    elif al_equal(opstr, "l.alloc"):
        return xa_be_a64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.alloc.fill"):
        return xa_be_a64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), True, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.tag"):
        tg = xa_air_v_op_arg1(nth(1, args))
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit_add_off(r_d, r_d, tg, 17, __th_2)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.addr"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit_bitm(sym("and-bm"), sym("and-r"), r_d, r_d, -8, 17, __th_2)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    elif (al_equal(opstr, "l.load.imm") or al_equal(opstr, "l.load.vol") or al_equal(opstr, "l.load.acq") or al_equal(opstr, "l.load.sc")):
        return xa_be_a64_emit_load(d0_xloc, args, d0_ty, (al_equal(opstr, "l.load.acq") or al_equal(opstr, "l.load.sc")), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.loadx"):
        return xa_be_a64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    elif (al_equal(opstr, "l.store.rel") or al_equal(opstr, "l.store.sc")):
        return xa_be_a64_emit_store(args, (al_equal(opstr, "l.store.rel") or al_equal(opstr, "l.store.sc")), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.storex"):
        return xa_be_a64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.store.wb"):
        return xa_be_a64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.tc.load"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        rem = (tail(args) if al_truthy(has_ty) else args)
        sname = xa_air_v_tc_slot_name(head(rem))
        sinfo = xa_air_tc_slot_info(sname)
        off = nth(0, sinfo)
        has_idx = al_bool((xa_list_len(rem) >= 2))
        op_idx = (nth(1, rem) if al_truthy(has_idx) else None)
        idx_imm = (al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) if al_truthy(has_idx) else None)
        eff_off = ((off + (8 * xa_air_v_op_arg1(op_idx))) if al_truthy(idx_imm) else off)
        mty = ("f64" if al_truthy(xa_air_v_float_type_p(d0_ty)) else "i64")
        if ((not al_truthy(has_idx)) or al_truthy(idx_imm)):
            return xa_be_a64_load_from_mem(d0_xloc, mty, 28, eff_off, fr, st)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(op_idx, 16, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_emit([sym("add-r-lsl"), 16, 28, 16, 3], __th_2)
            return xa_be_a64_load_from_mem(d0_xloc, mty, 16, off, fr, __th_3)
    elif al_equal(opstr, "l.tc.store"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        rem = (tail(args) if al_truthy(has_ty) else args)
        sname = xa_air_v_tc_slot_name(head(rem))
        sinfo = xa_air_tc_slot_info(sname)
        off = nth(0, sinfo)
        nrem = xa_list_len(rem)
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else "i64")
        if al_num_eq(nrem, 2):
            return xa_be_a64_store_to_mem(mty, 28, off, nth(1, rem), None, loc_map, vmap, fr, data_map, st)
        else:
            op_idx = nth(1, rem)
            op_v = nth(2, rem)
            if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")):
                return xa_be_a64_store_to_mem(mty, 28, (off + (8 * xa_air_v_op_arg1(op_idx))), op_v, None, loc_map, vmap, fr, data_map, st)
            else:
                __th_1 = st
                __th_2 = xa_be_a64_load_op_gpr(op_idx, 16, loc_map, vmap, fr, None, data_map, __th_1)
                __th_3 = xa_be_a64_emit([sym("add-r-lsl"), 16, 28, 16, 3], __th_2)
                return xa_be_a64_store_to_mem(mty, 16, off, op_v, None, loc_map, vmap, fr, data_map, __th_3)
    elif al_equal(opstr, "l.memcpy"):
        op_len = nth(2, args)
        imm_p = (al_eq(xa_air_v_op_tag(op_len), sym("imm-i")) and (numberp(xa_air_v_op_arg1(op_len)) and al_bool((not f64p(xa_air_v_op_arg1(op_len))))))
        imm_n = (xa_air_v_op_arg1(op_len) if al_truthy(imm_p) else -1)
        if (al_truthy(imm_p) and (imm_n <= 0)):
            return st
        elif (al_truthy(imm_p) and (imm_n <= 64)):
            __th_1 = st
            __th_2 = xa_be_a64_emit_fixed_args_setup([nth(0, args), nth(1, args)], None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            return xa_be_a64_emit_memcpy_unroll(0, imm_n, __th_2)
        else:
            l8_r = xa_be_a64_new_lbl(".Lmcp8_", st)
            l8 = head(l8_r)
            lt_r = xa_be_a64_new_lbl(".Lmcpt_", tail(l8_r))
            lt = head(lt_r)
            ltl_r = xa_be_a64_new_lbl(".Lmcptl_", tail(lt_r))
            ltl = head(ltl_r)
            ldn_r = xa_be_a64_new_lbl(".Lmcdn_", tail(ltl_r))
            ldn = head(ldn_r)
            __th_1 = tail(ldn_r)
            __th_2 = xa_be_a64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
            __th_3 = xa_be_a64_emit([sym("cmp-i"), 2, 0], __th_2)
            __th_4 = xa_be_a64_emit([sym("bcond"), "le", ldn], __th_3)
            __th_5 = xa_be_a64_emit([sym("cmp-i"), 2, 8], __th_4)
            __th_6 = xa_be_a64_emit([sym("bcond"), "lo", lt], __th_5)
            __th_7 = xa_be_a64_emit([sym("lbl"), l8], __th_6)
            __th_8 = xa_be_a64_emit([sym("ldr-x"), 16, 1, 0], __th_7)
            __th_9 = xa_be_a64_emit([sym("str-x"), 16, 0, 0], __th_8)
            __th_10 = xa_be_a64_emit([sym("add-i"), 1, 1, 8], __th_9)
            __th_11 = xa_be_a64_emit([sym("add-i"), 0, 0, 8], __th_10)
            __th_12 = xa_be_a64_emit([sym("sub-i"), 2, 2, 8], __th_11)
            __th_13 = xa_be_a64_emit([sym("cmp-i"), 2, 8], __th_12)
            __th_14 = xa_be_a64_emit([sym("bcond"), "cs", l8], __th_13)
            __th_15 = xa_be_a64_emit([sym("lbl"), lt], __th_14)
            __th_16 = xa_be_a64_emit([sym("cbz"), 2, ldn], __th_15)
            __th_17 = xa_be_a64_emit([sym("lbl"), ltl], __th_16)
            __th_18 = xa_be_a64_emit([sym("ldr-b"), 16, 1, 0], __th_17)
            __th_19 = xa_be_a64_emit([sym("str-b"), 16, 0, 0], __th_18)
            __th_20 = xa_be_a64_emit([sym("add-i"), 1, 1, 1], __th_19)
            __th_21 = xa_be_a64_emit([sym("add-i"), 0, 0, 1], __th_20)
            __th_22 = xa_be_a64_emit([sym("subs-i"), 2, 2, 1], __th_21)
            __th_23 = xa_be_a64_emit([sym("bcond"), "ne", ltl], __th_22)
            return xa_be_a64_emit([sym("lbl"), ldn], __th_23)
    elif al_equal(opstr, "l.memset"):
        l8_r = xa_be_a64_new_lbl(".Lmset8_", st)
        l8 = head(l8_r)
        lt_r = xa_be_a64_new_lbl(".Lmsett_", tail(l8_r))
        lt = head(lt_r)
        ltl_r = xa_be_a64_new_lbl(".Lmsettl_", tail(lt_r))
        ltl = head(ltl_r)
        ldn_r = xa_be_a64_new_lbl(".Lmsdn_", tail(ltl_r))
        ldn = head(ldn_r)
        __th_1 = tail(ldn_r)
        __th_2 = xa_be_a64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("cmp-i"), 2, 0], __th_2)
        __th_4 = xa_be_a64_emit([sym("bcond"), "le", ldn], __th_3)
        __th_5 = xa_be_a64_emit([sym("cmp-i"), 2, 8], __th_4)
        __th_6 = xa_be_a64_emit([sym("bcond"), "lo", lt], __th_5)
        __th_7 = xa_be_a64_emit([sym("and-bm"), 1, 1, 0, 7], __th_6)
        __th_8 = xa_be_a64_emit_imm64(16, 72340172838076673, __th_7)
        __th_9 = xa_be_a64_emit([sym("mul"), 3, 1, 16], __th_8)
        __th_10 = xa_be_a64_emit([sym("lbl"), l8], __th_9)
        __th_11 = xa_be_a64_emit([sym("str-x"), 3, 0, 0], __th_10)
        __th_12 = xa_be_a64_emit([sym("add-i"), 0, 0, 8], __th_11)
        __th_13 = xa_be_a64_emit([sym("sub-i"), 2, 2, 8], __th_12)
        __th_14 = xa_be_a64_emit([sym("cmp-i"), 2, 8], __th_13)
        __th_15 = xa_be_a64_emit([sym("bcond"), "cs", l8], __th_14)
        __th_16 = xa_be_a64_emit([sym("lbl"), lt], __th_15)
        __th_17 = xa_be_a64_emit([sym("cbz"), 2, ldn], __th_16)
        __th_18 = xa_be_a64_emit([sym("lbl"), ltl], __th_17)
        __th_19 = xa_be_a64_emit([sym("str-b"), 1, 0, 0], __th_18)
        __th_20 = xa_be_a64_emit([sym("add-i"), 0, 0, 1], __th_19)
        __th_21 = xa_be_a64_emit([sym("subs-i"), 2, 2, 1], __th_20)
        __th_22 = xa_be_a64_emit([sym("bcond"), "ne", ltl], __th_21)
        return xa_be_a64_emit([sym("lbl"), ldn], __th_22)
    elif (al_equal(opstr, "l.fadd") or al_equal(opstr, "l.fsub") or al_equal(opstr, "l.fmul") or al_equal(opstr, "l.fdiv")):
        f32_p = al_equal(str(d0_ty), "f32")
        fop = (sym("fadd-d") if al_equal(opstr, "l.fadd") else (sym("fsub-d") if al_equal(opstr, "l.fsub") else (sym("fmul-d") if al_equal(opstr, "l.fmul") else sym("fdiv-d"))))
        return xa_be_a64_emit_fpr_binop(fop, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, ("f32" if al_truthy(f32_p) else "f64"), f32_p)
    elif al_equal(opstr, "l.fsqrt"):
        f32_p = al_equal(str(d0_ty), "f32")
        ety = ("f32" if al_truthy(f32_p) else "f64")
        dx = xa_be_a64_op_fpr_id(d0_xloc)
        tx = (dx if (dx >= 0) else 30)
        s0 = xa_be_a64_load_op_fpr_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, st)
        s1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("fcvt-sd"), tx, tx], __th_3))(xa_be_a64_emit([sym("fsqrt-d"), tx, tx], __th_2)))(xa_be_a64_emit([sym("fcvt-ds"), tx, tx], __th_1)))(s0) if al_truthy(f32_p) else xa_be_a64_emit([sym("fsqrt-d"), tx, tx], s0))
        return xa_be_a64_store_fpr(d0_xloc, tx, fr, s1)
    elif al_equal(opstr, "l.fma"):
        return xa_be_a64_emit_fma(d0_xloc, d0_ty, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.fcmp"):
        return xa_be_a64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.cvt.i64.f64"):
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 17)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_fpr(head(args), 30, loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("fcvtzs-xd"), r_d, 30], __th_2)
        __th_4 = xa_be_a64_emit([sym("movz"), 16, 32768, 3], __th_3)
        __th_5 = xa_be_a64_emit([sym("adds-i"), 31, r_d, 1], __th_4)
        __th_6 = xa_be_a64_emit([sym("csel"), r_d, 16, r_d, "vs"], __th_5)
        __th_7 = xa_be_a64_emit([sym("fcmp-d"), 30, 30], __th_6)
        __th_8 = xa_be_a64_emit([sym("csel"), r_d, 16, r_d, "vs"], __th_7)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_8)
    elif al_equal(opstr, "l.cvt.f64.i64"):
        dx = xa_be_a64_op_fpr_id(d0_xloc)
        tx = (dx if (dx >= 0) else 30)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(head(args), 16, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("scvtf-dx"), tx, 16], __th_2)
        return xa_be_a64_store_fpr(d0_xloc, tx, fr, __th_3)
    elif al_equal(opstr, "l.cvt.f32.f64"):
        return xa_be_a64_emit_fcvt(sym("fcvt-sd"), "f64", d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.cvt.f64.f32"):
        return xa_be_a64_emit_fcvt(sym("fcvt-ds"), "f32", d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    elif al_equal(opstr, "l.popcnt"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        dty = str(d0_ty)
        s0 = xa_be_a64_load_op_gpr(head(args), 16, loc_map, vmap, fr, None, data_map, st)
        s1 = (xa_be_a64_emit([sym("and-bm"), 16, 16, 0, 7], s0) if al_equal(dty, "i8") else (xa_be_a64_emit([sym("and-bm"), 16, 16, 0, 15], s0) if al_equal(dty, "i16") else (xa_be_a64_emit([sym("and-bm"), 16, 16, 0, 31], s0) if al_equal(dty, "i32") else s0)))
        __th_1 = s1
        __th_2 = xa_be_a64_emit([sym("fmov-dx"), 31, 16], __th_1)
        __th_3 = xa_be_a64_emit([sym("cnt-8b"), 31, 31], __th_2)
        __th_4 = xa_be_a64_emit([sym("addv-8b"), 31, 31], __th_3)
        __th_5 = xa_be_a64_emit([sym("fmov-xd"), r_d, 31], __th_4)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_5)
    elif al_equal(opstr, "l.ctz"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("rbit"), r_d, r_d], __th_2)
        __th_4 = xa_be_a64_emit([sym("clz"), r_d, r_d], __th_3)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
    elif al_equal(opstr, "l.clz"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("clz"), r_d, r_d], __th_2)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.bswap"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        dty = str(d0_ty)
        s0 = xa_be_a64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, st)
        s1 = (xa_be_a64_wrap_reg_width(r_d, "i8", True, s0) if al_equal(dty, "i8") else ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_wrap_reg_width(r_d, "i16", True, __th_3))(xa_be_a64_emit([sym("ubfm"), r_d, r_d, 48, 63], __th_2)))(xa_be_a64_emit([sym("rev"), r_d, r_d], __th_1)))(s0) if al_equal(dty, "i16") else ((lambda __th_1: (lambda __th_2: xa_be_a64_wrap_reg_width(r_d, "i32", True, __th_2))(xa_be_a64_emit([sym("rev32"), r_d, r_d], __th_1)))(s0) if al_equal(dty, "i32") else xa_be_a64_emit([sym("rev"), r_d, r_d], s0))))
        return xa_be_a64_store_gpr(d0_xloc, r_d, s1)
    elif al_equal(opstr, "l.rotr32"):
        dg = xa_be_a64_op_gpr_id(d0_xloc)
        r_d = (dg if (dg >= 0) else 16)
        wrap_ty = ("i32" if al_equal(str(d0_ty), "i32") else "i64")
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")):
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_emit([sym("ror-i32"), r_d, r_d, (xa_air_v_op_arg1(nth(1, args)) % 32)], __th_2)
            __th_4 = xa_be_a64_wrap_reg_width(r_d, wrap_ty, True, __th_3)
            return xa_be_a64_store_gpr(d0_xloc, r_d, __th_4)
        else:
            ag = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) else -1)
            bg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) else -1)
            ra = (ag if (ag >= 0) else 16)
            rb = (bg if (bg >= 0) else 17)
            s0 = (xa_be_a64_load_op_gpr(nth(0, args), ra, loc_map, vmap, fr, None, data_map, st) if (ag < 0) else st)
            s1 = (xa_be_a64_load_op_gpr(nth(1, args), rb, loc_map, vmap, fr, None, data_map, s0) if (bg < 0) else s0)
            __th_1 = s1
            __th_2 = xa_be_a64_emit([sym("rorv32"), r_d, ra, rb], __th_1)
            __th_3 = xa_be_a64_wrap_reg_width(r_d, wrap_ty, True, __th_2)
            return xa_be_a64_store_gpr(d0_xloc, r_d, __th_3)
    elif al_equal(opstr, "l.cycles"):
        r_d = (xa_be_a64_op_gpr_id(d0_xloc) if (xa_be_a64_op_gpr_id(d0_xloc) >= 0) else 16)
        __th_1 = st
        __th_2 = xa_be_a64_emit([sym("mrs-cntvct"), r_d], __th_1)
        return xa_be_a64_store_gpr(d0_xloc, r_d, __th_2)
    elif al_equal(opstr, "l.cpu.has"):
        a0 = (head(args) if pairp(args) else None)
        raw = (string_downcase(xa_air_v_op_arg1(a0)) if ((not (a0 is None)) and stringp(xa_air_v_op_arg1(a0))) else "")
        v = (1 if (al_equal(raw, "asimd") or al_equal(raw, "neon") or al_equal(raw, "fp")) else 0)
        return xa_be_a64_store_const_xloc(d0_xloc, [sym("imm-i"), v], None, None, st)
    elif al_equal(opstr, "l.sys"):
        sys_regs = ["x8", "x0", "x1", "x2", "x3", "x4", "x5"]
        a0 = head(args)
        sys_args = ((lambda sname: (lambda snum: (raise_err(("Unknown Linux AArch64 syscall name in l.sys: " + sname)) if (snum is None) else cons([sym("imm-i"), snum], tail(args))))(xa_be_a64_sys_num(sname)))(string_downcase(xa_air_v_op_arg1(a0))) if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) else args)
        sp = xa_be_a64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None)
        movs = (None if (head(sp) is None) else xa_air_ra_resolve_parcopy(head(sp), "x16"))
        __th_1 = (raise_err(("A64 syscall parcopy error: " + nth(1, movs))) if (pairp(movs) and al_eq(head(movs), sym("err"))) else xa_be_a64_emit_parcopy_movs(movs, fr, st))
        __th_2 = xa_be_a64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("svc"), 0], __th_2)
        return xa_be_a64_store_gpr(d0_xloc, 0, __th_3)
    elif al_equal(opstr, "l.fence"):
        ord = (lambda h: ("sc" if (h is None) else str(tail(h))))(xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord"))
        if (al_equal(ord, "sc") or al_equal(ord, "acqrel")):
            return xa_be_a64_emit([sym("dmb-ish")], st)
        else:
            return st
    elif al_equal(opstr, "l.spin-hint"):
        return xa_be_a64_emit([sym("yield")], st)
    elif (al_equal(opstr, "l.xchg") or al_equal(opstr, "l.xadd") or al_equal(opstr, "l.cas")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (str(xa_air_v_op_arg1(head(args))) if al_truthy(has_ty) else str(d0_ty))
        rem = (tail(args) if al_truthy(has_ty) else args)
        kind = ("cas" if al_equal(opstr, "l.cas") else ("xadd" if al_equal(opstr, "l.xadd") else "xchg"))
        return xa_be_a64_emit_atomic(kind, mty, dsts, rem, loc_map, vmap, fr, data_map, st)
    else:
        raise RuntimeError(("Unsupported AIR-L instruction in xa_be_a64: " + opstr))

# Collect `(dst-param-loc . src-arg-loc)` parallel-copy pairs for variable arguments on a CFG edge.
def xa_be_a64_bref_var_pairs(bparams, arg_ops, vmap, loc_map, vrep_m, acc):
    if ((bparams is None) or (arg_ops is None)):
        return reverse(acc)
    else:
        p = head(bparams)
        aop = head(arg_ops)
        if (not al_eq(xa_air_v_op_tag(aop), sym("var"))):
            return xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
        else:
            dvid = vmap.get(xa_air_v_param_name(p))
            svid = vmap.get(xa_air_v_op_arg1(aop))
            if ((dvid is None) or (svid is None)):
                return xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
            else:
                dl = loc_map.get(dvid)
                sl = loc_map.get(svid)
                if ((dl is None) or (sl is None)):
                    return xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
                else:
                    return xa_be_a64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, cons(cons(xa_air_ra_parcopy_tag_loc(dvid, dl, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sl, vrep_m)), acc))

# Resolve variable SSA block-argument transfers on a CFG edge into cycle-free moves using `x16` as cycle temp.
def xa_be_a64_bref_edge_movs(bref, air_fn, ctx):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return None
    else:
        dst_bid = (al_at(ctx, 7)).get(bname)
        dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
        loc_map = al_at(ctx, 2)
        vmap = al_at(ctx, 3)
        vrep_m = xa_be_a64_fr_vrep_m(al_at(ctx, 4))
        pairs = xa_be_a64_bref_var_pairs(xa_air_blk_params(dblk), bargs, vmap, loc_map, vrep_m, None)
        if (pairs is None):
            return None
        else:
            movs = xa_air_ra_resolve_parcopy(pairs, "x16")
            if (pairp(movs) and al_eq(head(movs), sym("err"))):
                raise RuntimeError(("A64 edge parcopy error: " + nth(1, movs)))
            else:
                return movs

# Materialize constant block arguments into target block-parameter locations on an outgoing edge.
def xa_be_a64_const_edge_args(bparams, arg_ops, loc_map, vmap, fr, data_map, st):
    if ((bparams is None) or (arg_ops is None)):
        return st
    else:
        p = head(bparams)
        op = head(arg_ops)
        return xa_be_a64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, (st if al_eq(xa_air_v_op_tag(op), sym("var")) else (lambda d_xloc, box_p: xa_be_a64_move_op_to_xloc(d_xloc, op, loc_map, vmap, fr, box_p, data_map, st))(xa_be_a64_vreg_loc(xa_air_v_param_name(p), loc_map, vmap, fr), al_equal(str(xa_air_v_param_type(p)), "val"))))

# Return true if a block reference carries any non-variable (constant) edge argument.
def xa_be_a64_edge_has_const_p(arg_ops):
    if (arg_ops is None):
        return None
    elif (not al_eq(xa_air_v_op_tag(head(arg_ops)), sym("var"))):
        return True
    else:
        return xa_be_a64_edge_has_const_p(tail(arg_ops))

# Emit pre-resolved variable parcopies followed by constant edge argument materializations.
def xa_be_a64_emit_edge_copies_movs(movs, bref, air_fn, ctx, st):
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    data_map = al_at(ctx, 1)
    bmap = al_at(ctx, 7)
    bname = xa_air_v_op_arg1(bref)
    dst_bid = bmap.get(bname)
    bparams = xa_air_blk_params(xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid))
    __th_1 = st
    __th_2 = xa_be_a64_emit_parcopy_movs(movs, fr, __th_1)
    return xa_be_a64_const_edge_args(bparams, xa_air_v_op_arg2(bref), loc_map, vmap, fr, data_map, __th_2)

# Resolve and emit all SSA block-argument transfers for one outgoing CFG edge.
def xa_be_a64_emit_edge_copies(src_bid, bref, air_fn, ctx, st):
    return xa_be_a64_emit_edge_copies_movs(xa_be_a64_bref_edge_movs(bref, air_fn, ctx), bref, air_fn, ctx, st)

# Emit edge copies for a block reference and branch to it unless it falls through to `next-bid`.
def xa_be_a64_emit_jump_to_bref(src_bid, bref0, next_bid, air_fn, ctx, st):
    bjoin_m = al_at(ctx, 9)
    bref = (bref0 if (bjoin_m is None) else xa_be_a64_resolve_bref(bref0, bjoin_m, 6))
    bmap = al_at(ctx, 7)
    blk_lbl_map = al_at(ctx, 6)
    dst_bid = bmap.get(xa_air_v_op_arg1(bref))
    dst_lbl = blk_lbl_map.get(dst_bid)
    st1 = xa_be_a64_emit_edge_copies(src_bid, bref, air_fn, ctx, st)
    if ((not (next_bid is None)) and al_num_eq(dst_bid, next_bid)):
        return st1
    else:
        return xa_be_a64_emit([sym("b"), dst_lbl], st1)

# Materialize typed immediate operands (GPR with optional boxing, or f32/f64 FPR) into target registers.
def xa_be_a64_load_imm_typed_args(items, loc_map, vmap, fr, data_map, st):
    if (items is None):
        return st
    else:
        it = head(items)
        rname = nth(0, it)
        op = nth(1, it)
        box_p = nth(2, it)
        rk = nth(3, it)
        gid = xa_be_a64_gpr_id(rname)
        if (gid >= 0):
            return xa_be_a64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_a64_load_op_gpr(op, gid, loc_map, vmap, fr, box_p, data_map, st))
        else:
            fid = xa_be_a64_fpr_id(rname)
            return xa_be_a64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_a64_load_op_fpr_typed(op, str(rk), fid, loc_map, vmap, fr, data_map, st))

# Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
def xa_be_a64_partition_ret_args(args, rets, valtbl, gacc, facc):
    if (args is None):
        return cons(reverse(gacc), reverse(facc))
    else:
        op = head(args)
        rty = (head(rets) if pairp(rets) else xa_air_v_op_type(op, valtbl))
        nrets = (tail(rets) if pairp(rets) else None)
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (rty is None) else rty)))
        if (al_eq(rk, sym("fp")) or al_eq(rk, sym("simd"))):
            return xa_be_a64_partition_ret_args(tail(args), nrets, valtbl, gacc, cons(cons(op, rty), facc))
        else:
            return xa_be_a64_partition_ret_args(tail(args), nrets, valtbl, cons(cons(op, rty), gacc), facc)

# Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
def xa_be_a64_typed_reg_pairs(items, regs, rk_simd_p, vmap, loc_map, reg_acc, imm_acc):
    if ((items is None) or (regs is None)):
        return cons(reverse(reg_acc), reverse(imm_acc))
    else:
        it = head(items)
        op = head(it)
        ty = tail(it)
        box_p = al_equal(str(ty), "val")
        rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(("val" if (ty is None) else ty)))
        item_simd_p = (al_eq(rk, sym("simd")) if al_truthy(rk_simd_p) else None)
        rname = head(regs)
        if al_eq(xa_air_v_op_tag(op), sym("var")):
            loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
            loc = ([sym("simd-slot"), nth(1, loc0)] if (al_truthy(item_simd_p) and al_truthy(xa_air_ra_raw_slot_p(loc0))) else loc0)
            return xa_be_a64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, cons(cons(rname, loc), reg_acc), imm_acc)
        else:
            return xa_be_a64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, reg_acc, cons([rname, op, box_p, ty], imm_acc))

# Store multi-value GPR return values at indices 8..11 into thread-context mv-roots (`[x28 + 232..256]`).
def xa_be_a64_store_mv_extra_typed(items, idx, loc_map, vmap, fr, data_map, st):
    if (items is None):
        return st
    elif (idx < 8):
        return xa_be_a64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, st)
    elif (not al_truthy(xa_be_a64_mv_off_ok_p(idx))):
        raise RuntimeError(("A64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    else:
        it = head(items)
        op = head(it)
        box_p = al_equal(str(tail(it)), "val")
        tc_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 8))))))
        return xa_be_a64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, (lambda __th_1: (lambda __th_2: xa_be_a64_emit_store_off(sym("x"), 16, 28, tc_off, 17, __th_2))(xa_be_a64_load_op_gpr(op, 16, loc_map, vmap, fr, box_p, data_map, __th_1)))(st))

# Lower `ret`: populate `d0..d7` and `x0..x7` (setting `[x28+216]`/`[x28+224]` for MV returns
# or clearing `[x28+224]` with XZR for single returns), run profiler exit + epilogue, and emit `ret`.
def xa_be_a64_emit_ret(args, air_fn, ctx, st):
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    data_map = al_at(ctx, 1)
    valtbl = xa_air_fn_valtbl(air_fn)
    part = xa_be_a64_partition_ret_args(args, xa_air_fn_rets(air_fn), valtbl, None, None)
    gpr_items = head(part)
    fp_items = tail(part)
    _fp_chk = (None if al_truthy(xa_be_a64_fp_ret_count_ok_p(xa_list_len(fp_items))) else raise_err(("A64 ret FP overflow: max 8 FP/SIMD return regs, got " + str(xa_list_len(fp_items)))))
    tfp = ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7"]
    fp_sp = (cons(None, None) if (fp_items is None) else xa_be_a64_typed_reg_pairs(fp_items, tfp, True, vmap, loc_map, None, None))
    fp_movs = (None if (head(fp_sp) is None) else xa_air_ra_resolve_parcopy(head(fp_sp), "x16"))
    st_fp = (raise_err(("A64 ret FP parcopy error: " + nth(1, fp_movs))) if (pairp(fp_movs) and al_eq(head(fp_movs), sym("err"))) else (lambda __th_1: (lambda __th_2: xa_be_a64_load_imm_typed_args(tail(fp_sp), loc_map, vmap, fr, data_map, __th_2))(xa_be_a64_emit_parcopy_movs(fp_movs, fr, __th_1)))(st))
    ng = xa_list_len(gpr_items)
    if al_num_eq(ng, 0):
        __th_1 = st_fp
        __th_2 = xa_be_a64_emit([sym("movz"), 0, 7, 0], __th_1)
        __th_3 = xa_be_a64_emit([sym("str-x"), 31, 28, 224], __th_2)
        __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_a64_emit_epilogue(fr, __th_4)
        return xa_be_a64_emit([sym("ret")], __th_5)
    elif al_num_eq(ng, 1):
        it0 = head(gpr_items)
        a0 = head(it0)
        box0 = al_equal(str(tail(it0)), "val")
        __th_1 = st_fp
        __th_2 = xa_be_a64_load_op_gpr(a0, 0, loc_map, vmap, fr, box0, data_map, __th_1)
        __th_3 = xa_be_a64_emit([sym("str-x"), 31, 28, 224], __th_2)
        __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_a64_emit_epilogue(fr, __th_4)
        return xa_be_a64_emit([sym("ret")], __th_5)
    else:
        st1 = xa_be_a64_store_mv_extra_typed(gpr_items, 0, loc_map, vmap, fr, data_map, st_fp)
        tret = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"]
        mv_pairs = xa_be_a64_typed_reg_pairs(gpr_items, tret, None, vmap, loc_map, None, None)
        reg_pairs = head(mv_pairs)
        imm_items = tail(mv_pairs)
        movs = (None if (reg_pairs is None) else xa_air_ra_resolve_parcopy(reg_pairs, "x16"))
        st2 = (raise_err(("A64 ret MV parcopy error: " + nth(1, movs))) if (pairp(movs) and al_eq(head(movs), sym("err"))) else xa_be_a64_emit_parcopy_movs(movs, fr, st1))
        st3 = xa_be_a64_load_imm_typed_args(imm_items, loc_map, vmap, fr, data_map, st2)
        frameless_p = xa_be_a64_fr_frameless_p(fr)
        st4 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit([sym("str-x"), 16, 28, 224], __th_4))(xa_be_a64_emit(([sym("mov-rr"), 16, 29] if al_truthy(frameless_p) else [sym("ldr-x"), 16, 29, 0]), __th_3)))(xa_be_a64_emit([sym("str-x"), 16, 28, 216], __th_2)))(xa_be_a64_emit_imm64(16, ng, __th_1)))(st3)
        __th_1 = st4
        __th_2 = xa_be_a64_emit_prof_exit(fr, __th_1)
        __th_3 = xa_be_a64_emit_epilogue(fr, __th_2)
        return xa_be_a64_emit([sym("ret")], __th_3)

# Store extra multi-value `h.catch-ret` operands (indices 8..11) into `[x28 + 232..256]`.
def xa_be_a64_store_mv_extra(args, idx, box_p, loc_map, vmap, fr, data_map, st):
    if (args is None):
        return st
    elif (idx < 8):
        return xa_be_a64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, st)
    elif (not al_truthy(xa_be_a64_mv_off_ok_p(idx))):
        raise RuntimeError(("A64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx " + str(idx)))
    else:
        tc_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 8))))))
        return xa_be_a64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, (lambda __th_1: (lambda __th_2: xa_be_a64_emit_store_off(sym("x"), 16, 28, tc_off, 17, __th_2))(xa_be_a64_load_op_gpr(head(args), 16, loc_map, vmap, fr, box_p, data_map, __th_1)))(st))

# Split operands for MV `h.catch-ret` or `l.sys` into fixed-register parcopy pairs and immediate items.
def xa_be_a64_mv_reg_pairs_typed(args, regs, box_p, loc_map, vmap, reg_acc, imm_acc):
    if ((args is None) or (regs is None)):
        return cons(reverse(reg_acc), reverse(imm_acc))
    else:
        op = head(args)
        rname = head(regs)
        if al_eq(xa_air_v_op_tag(op), sym("var")):
            loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)))
            return xa_be_a64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, cons(cons(rname, loc), reg_acc), imm_acc)
        else:
            return xa_be_a64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, reg_acc, cons([rname, op, box_p, "val"], imm_acc))

# Forward an active multi-value return across a frame-retaining tailcall by updating `[x28+224]`
# from `x29` to caller's saved `fp` (`[x29]`) before running epilogue and `ret`.
def xa_be_a64_emit_mv_fwd_epilogue(fr, st):
    lskip_r = xa_be_a64_new_lbl(".Lmvfw_", st)
    lskip = head(lskip_r)
    __th_1 = tail(lskip_r)
    __th_2 = xa_be_a64_emit([sym("ldr-x"), 16, 28, 224], __th_1)
    __th_3 = xa_be_a64_emit([sym("cmp-r"), 16, 29], __th_2)
    __th_4 = xa_be_a64_emit([sym("bcond"), "ne", lskip], __th_3)
    __th_5 = xa_be_a64_emit([sym("ldr-x"), 16, 29, 0], __th_4)
    __th_6 = xa_be_a64_emit([sym("str-x"), 16, 28, 224], __th_5)
    __th_7 = xa_be_a64_emit([sym("lbl"), lskip], __th_6)
    __th_8 = xa_be_a64_emit_prof_exit(fr, __th_7)
    __th_9 = xa_be_a64_emit_epilogue(fr, __th_8)
    return xa_be_a64_emit([sym("ret")], __th_9)

# Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its AArch64 `rt_tail_guard` descriptor code (0..21), or nil.
def xa_be_a64_retguard_code(attrs):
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

# Lower `tailcall.clo`: inline tag-4/arity check + true tail `br x16` (or `rt_tail_guard`) for matching closures,
# falling back to GC-staged `rt_call_clo` + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
def xa_be_a64_emit_tailcall_clo(args, attrs, air_fn, ctx, st):
    op_clo = head(args)
    cargs = tail(args)
    argc = xa_list_len(cargs)
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    data_map = al_at(ctx, 1)
    valtbl = xa_air_fn_valtbl(air_fn)
    tg = xa_be_a64_retguard_code(attrs)
    lslow_r = xa_be_a64_new_lbl(".Ltcslw_", st)
    lslow = head(lslow_r)
    st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: xa_be_a64_emit([sym("bcond"), "ne", lslow], __th_8))(xa_be_a64_emit([sym("cmp-r"), 17, 16], __th_7)))(xa_be_a64_emit_imm64(16, argc, __th_6)))(xa_be_a64_emit([sym("ldur-x"), 17, 16, 12], __th_5)))(xa_be_a64_emit([sym("bcond"), "ne", lslow], __th_4)))(xa_be_a64_emit([sym("cmp-i"), 17, 4], __th_3)))(xa_be_a64_emit([sym("and-bm"), 17, 16, 0, 2], __th_2)))(xa_be_a64_load_op_gpr(op_clo, 16, loc_map, vmap, fr, None, data_map, __th_1)))(tail(lslow_r))
    clo_pair = ([cons("x9", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))] if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else None)
    st2 = xa_be_a64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1)
    st3 = (st2 if al_eq(xa_air_v_op_tag(op_clo), sym("var")) else xa_be_a64_load_op_gpr(op_clo, 9, loc_map, vmap, fr, None, data_map, st2))
    st4a = (lambda __th_1: (lambda __th_2: xa_be_a64_emit_epilogue(fr, __th_2))(xa_be_a64_emit_prof_exit(fr, __th_1)))(st3)
    st4 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("br"), 16], __th_2))(xa_be_a64_emit([sym("ldur-x"), 16, 9, 4], __th_1)))(st4a) if (tg is None) else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("b"), "rt_tail_guard"], __th_3))(xa_be_a64_emit([sym("movz"), 11, tg, 0], __th_2)))(xa_be_a64_emit([sym("ldur-x"), 10, 9, 4], __th_1)))(st4a))
    st5 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: xa_be_a64_scrub_stage_slots(argc, fr, __th_8))(xa_be_a64_emit([sym("bl"), "rt_call_clo"], __th_7)))(xa_be_a64_emit([sym("str-x"), 31, 28, 224], __th_6)))(xa_be_a64_emit_argv_ptr(2, argc, fr, __th_5)))(xa_be_a64_emit_imm64(1, argc, __th_4)))(xa_be_a64_load_op_gpr(op_clo, 0, loc_map, vmap, fr, None, data_map, __th_3)))(xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_2)))(xa_be_a64_emit([sym("lbl"), lslow], __th_1)))(st4)
    if (tg is None):
        return xa_be_a64_emit_mv_fwd_epilogue(fr, st5)
    else:
        __th_1 = st5
        __th_2 = xa_be_a64_emit([sym("movz"), 11, tg, 0], __th_1)
        __th_3 = xa_be_a64_emit([sym("bl"), "rt_tail_guard_chk"], __th_2)
        __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3)
        __th_5 = xa_be_a64_emit_epilogue(fr, __th_4)
        return xa_be_a64_emit([sym("ret")], __th_5)

# Lower a sparse `switch` terminator as a linear chain of `cmp` + `b.eq` arm checks.
def xa_be_a64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st):
    if (arms is None):
        return xa_be_a64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st)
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
        key_op = ([sym("imm-sym"), key] if stringp(key) else [sym("imm-i"), key])
        sg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_scrut), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_scrut), sym("var")) else -1)
        movs = xa_be_a64_bref_edge_movs(bref, air_fn, ctx)
        has_ec = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(bref)), lambda: pairp(movs))
        st_cmp = (xa_be_a64_emit([sym("cmp-i"), sg, ((key * 8) if al_truthy(scrut_val_p) else key)], st) if ((sg >= 0) and numberp(key) and al_truthy((lambda kval: (al_bool((not (kval is None))) and (al_bool((kval >= 0)) and al_bool((kval <= 4095)))))((((key * 8) if al_truthy(xa_be_a64_fixnum_fits(key)) else None) if al_truthy(scrut_val_p) else key)))) else ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("cmp-r"), sg, 16], __th_2))(xa_be_a64_load_const_reg(key_op, 16, scrut_val_p, data_map, __th_1)))(st) if (sg >= 0) else (lambda t0, tmp0: (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_5))(xa_be_a64_emit([sym("cmp-r"), t0, 16], __th_4)))(xa_be_a64_load_const_reg(key_op, 16, scrut_val_p, data_map, __th_3)))(xa_be_a64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2)))(xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1)))(st))(xa_be_a64_pick_gpr_temp(None), xa_be_a64_fr_tmp0(fr))))
        if (not al_truthy(has_ec)):
            return xa_be_a64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, xa_be_a64_emit([sym("bcond"), "eq", dst_lbl], st_cmp))
        else:
            lnxt_r = xa_be_a64_new_lbl(".Lswn_", st_cmp)
            lnxt = head(lnxt_r)
            st2 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit([sym("lbl"), lnxt], __th_4))(xa_be_a64_emit([sym("b"), dst_lbl], __th_3)))(xa_be_a64_emit_edge_copies_movs(movs, bref, air_fn, ctx, __th_2)))(xa_be_a64_emit([sym("bcond"), "ne", lnxt], __th_1)))(tail(lnxt_r))
            return xa_be_a64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, st2)

# Assign unique trampoline labels for each distinct jump-table switch key (preserving first arm on duplicates).
def xa_be_a64_jtbl_prep_arms(src_bid, arms, kmap, tramps, ctx, st):
    if (arms is None):
        return [kmap, reverse(tramps), st]
    else:
        arm = head(arms)
        key = xa_air_v_op_arg1(arm)
        bref = xa_air_v_op_arg2(arm)
        if (key in kmap):
            return xa_be_a64_jtbl_prep_arms(src_bid, tail(arms), kmap, tramps, ctx, st)
        else:
            bname = xa_air_v_op_arg1(bref)
            dst_bid = (al_at(ctx, 7)).get(bname)
            dst_lbl = (al_at(ctx, 6)).get(dst_bid)
            lp = xa_be_a64_new_data_lbl("xjta_", st)
            tlbl = head(lp)
            return xa_be_a64_jtbl_prep_arms(src_bid, tail(arms), map_put(kmap, key, tlbl), cons([tlbl, bref, dst_lbl], tramps), ctx, tail(lp))

# Emit contiguous 8-byte label address entries in `.data` for a dense switch jump table.
def xa_be_a64_emit_jtbl_data(cur, lim, kmap, def_target, cm):
    if (cur >= lim):
        return cm
    else:
        hit = kmap.get(cur)
        return xa_be_a64_emit_jtbl_data((cur + 1), lim, kmap, def_target, xa_cmod_emit_data([47, (def_target if (hit is None) else hit)], cm))

# Emit per-arm jump-table landing pads that run SSA edge copies before branching to the target block.
def xa_be_a64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, st):
    if (tramps is None):
        return st
    else:
        tr = head(tramps)
        tlbl = nth(0, tr)
        bref = nth(1, tr)
        dst_lbl = nth(2, tr)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("b"), dst_lbl], __th_3))(xa_be_a64_emit_edge_copies(src_bid, bref, air_fn, ctx, __th_2)))(xa_be_a64_emit([sym("lbl"), tlbl], __th_1)))(st)
        return xa_be_a64_emit_jtbl_tramps(src_bid, tail(tramps), air_fn, ctx, st1)

# Lower a dense integer `switch` into an O(1) bounds-checked jump table (`adr-lbl`, `add-r-lsl`, `br x16`),
# handling fixnum tag checks for `val` scrutinees and restoring temp `t0` on both arm and default paths.
def xa_be_a64_emit_switch_jtbl(src_bid, info, next_bid, air_fn, ctx, st):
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
    dl_r = xa_be_a64_new_lbl(".Lswdr_", st)
    def_entry = head(dl_r)
    dt_r = xa_be_a64_new_data_lbl("xjtd_", tail(dl_r))
    def_target = head(dt_r)
    pr = xa_be_a64_jtbl_prep_arms(src_bid, arms, {}, None, ctx, tail(dt_r))
    kmap = nth(0, pr)
    tramps = nth(1, pr)
    st1 = nth(2, pr)
    jlp = xa_be_a64_new_data_lbl("xjtbl_", st1)
    jtbl_lbl = head(jlp)
    st2 = tail(jlp)
    cm1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_jtbl_data(mn, (mn + span), kmap, def_target, __th_3))(xa_cmod_emit_data([0, jtbl_lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(nth(2, st2))
    st3 = [nth(0, st2), nth(1, st2), cm1]
    t0 = xa_be_a64_pick_gpr_temp(None)
    tmp0 = xa_be_a64_fr_tmp0(fr)
    st4 = (lambda __th_1: (lambda __th_2: xa_be_a64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2))(xa_be_a64_emit_store_off(sym("x"), t0, 29, tmp0, 17, __th_1)))(st3)
    st5 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit([sym("sbfm"), t0, t0, 3, 63], __th_4))(xa_be_a64_emit([sym("bcond"), "ne", def_entry], __th_3)))(xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_2)))(xa_be_a64_emit([sym("and-bm"), 16, t0, 0, 2], __th_1)))(st4) if al_truthy(scrut_val_p) else st4)
    st6 = (st5 if al_equal(mn, 0) else xa_be_a64_emit_add_off(t0, t0, (0 - mn), 16, st5))
    st7 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: xa_be_a64_emit([sym("lbl"), def_target], __th_12))(xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_11)))(xa_be_a64_emit([sym("lbl"), def_entry], __th_10)))(xa_be_a64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, __th_9)))(xa_be_a64_emit([sym("br"), 16], __th_8)))(xa_be_a64_emit_load_off(sym("x"), t0, 29, tmp0, 17, __th_7)))(xa_be_a64_emit([sym("ldr-x"), 16, 16, 0], __th_6)))(xa_be_a64_emit([sym("add-r-lsl"), 16, 16, t0, 3], __th_5)))(xa_be_a64_emit([sym("adr-lbl"), 16, jtbl_lbl], __th_4)))(xa_be_a64_emit([sym("bcond"), "cs", def_entry], __th_3)))(xa_be_a64_emit([sym("cmp-r"), t0, 16], __th_2)))(xa_be_a64_emit_imm64(16, span, __th_1)))(st6)
    return xa_be_a64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st7)

# Construct a `bcond`, `cbz`/`cbnz`, or `tbz`/`tbnz` branch instruction depending on `zreg`.
def xa_be_a64_mk_cond_br(cc, zreg, lbl):
    if (zreg is None):
        return [sym("bcond"), cc, lbl]
    elif pairp(zreg):
        return [(sym("tbz") if al_equal(cc, "eq") else sym("tbnz")), head(zreg), tail(zreg), lbl]
    else:
        return [(sym("cbz") if al_equal(cc, "eq") else sym("cbnz")), zreg, lbl]

# Emit a conditional branch (`bcond`/`cbz`/`tbz`) with fallthrough optimization and minimal edge-copy blocks.
def xa_be_a64_emit_cond_br_core(cc, zreg, bid, tbref0, fbref0, next_bid, air_fn, ctx, st):
    blk_lbl_map = al_at(ctx, 6)
    bmap = al_at(ctx, 7)
    bjoin_m = al_at(ctx, 9)
    tbref = (tbref0 if (bjoin_m is None) else xa_be_a64_resolve_bref(tbref0, bjoin_m, 6))
    fbref = (fbref0 if (bjoin_m is None) else xa_be_a64_resolve_bref(fbref0, bjoin_m, 6))
    tbid = bmap.get(xa_air_v_op_arg1(tbref))
    fbid = bmap.get(xa_air_v_op_arg1(fbref))
    tlbl = blk_lbl_map.get(tbid)
    flbl = blk_lbl_map.get(fbid)
    tmovs = xa_be_a64_bref_edge_movs(tbref, air_fn, ctx)
    fmovs = xa_be_a64_bref_edge_movs(fbref, air_fn, ctx)
    tec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(tbref)), lambda: pairp(tmovs))
    fec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(fbref)), lambda: pairp(fmovs))
    inv_cc = xa_be_a64_invert_cc(cc)
    if ((not al_truthy(tec_p)) and (not al_truthy(fec_p))):
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return xa_be_a64_emit(xa_be_a64_mk_cond_br(cc, zreg, tlbl), st)
        elif ((not (next_bid is None)) and al_num_eq(tbid, next_bid)):
            return xa_be_a64_emit(xa_be_a64_mk_cond_br(inv_cc, zreg, flbl), st)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_emit(xa_be_a64_mk_cond_br(cc, zreg, tlbl), __th_1)
            return xa_be_a64_emit([sym("b"), flbl], __th_2)
    elif (al_truthy(tec_p) and (not al_truthy(fec_p))):
        st1 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2))(xa_be_a64_emit(xa_be_a64_mk_cond_br(inv_cc, zreg, flbl), __th_1)))(st)
        if ((not (next_bid is None)) and al_num_eq(tbid, next_bid)):
            return st1
        else:
            return xa_be_a64_emit([sym("b"), tlbl], st1)
    elif ((not al_truthy(tec_p)) and al_truthy(fec_p)):
        st1 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2))(xa_be_a64_emit(xa_be_a64_mk_cond_br(cc, zreg, tlbl), __th_1)))(st)
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return st1
        else:
            return xa_be_a64_emit([sym("b"), flbl], st1)
    else:
        lf_r = xa_be_a64_new_lbl(".Lbrf_", st)
        lf = head(lf_r)
        st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: xa_be_a64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_5))(xa_be_a64_emit([sym("lbl"), lf], __th_4)))(xa_be_a64_emit([sym("b"), tlbl], __th_3)))(xa_be_a64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)))(xa_be_a64_emit(xa_be_a64_mk_cond_br(inv_cc, zreg, lf), __th_1)))(tail(lf_r))
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return st1
        else:
            return xa_be_a64_emit([sym("b"), flbl], st1)

# Emit a flag-based conditional branch (`bcond`) with edge copies and fallthrough handling.
def xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st):
    return xa_be_a64_emit_cond_br_core(cc, None, bid, tbref, fbref, next_bid, air_fn, ctx, st)

# Emit a zero-test (`cbz`/`cbnz`) or bit-test (`tbz`/`tbnz`) conditional branch with edge copies.
def xa_be_a64_emit_z_br(cc, zreg, bid, tbref, fbref, next_bid, air_fn, ctx, st):
    return xa_be_a64_emit_cond_br_core(cc, zreg, bid, tbref, fbref, next_bid, air_fn, ctx, st)

# Emit the 2-branch NZCV sequence required for compound AArch64 float predicates (`ueq`, `one`) after `fcmp-d`.
def xa_be_a64_emit_fcmp2_br(pred, bid, tbref0, fbref0, next_bid, air_fn, ctx, st):
    blk_lbl_map = al_at(ctx, 6)
    bmap = al_at(ctx, 7)
    bjoin_m = al_at(ctx, 9)
    tbref = (tbref0 if (bjoin_m is None) else xa_be_a64_resolve_bref(tbref0, bjoin_m, 6))
    fbref = (fbref0 if (bjoin_m is None) else xa_be_a64_resolve_bref(fbref0, bjoin_m, 6))
    tbid = bmap.get(xa_air_v_op_arg1(tbref))
    fbid = bmap.get(xa_air_v_op_arg1(fbref))
    tlbl = blk_lbl_map.get(tbid)
    flbl = blk_lbl_map.get(fbid)
    tmovs = xa_be_a64_bref_edge_movs(tbref, air_fn, ctx)
    fmovs = xa_be_a64_bref_edge_movs(fbref, air_fn, ctx)
    tec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(tbref)), lambda: pairp(tmovs))
    fec_p = al_or(xa_be_a64_edge_has_const_p(xa_air_v_op_arg2(fbref)), lambda: pairp(fmovs))
    tr_r = (xa_be_a64_new_lbl(".Lft_", st) if al_truthy(tec_p) else cons(tlbl, st))
    t_edge = head(tr_r)
    fr_r = (xa_be_a64_new_lbl(".Lff_", tail(tr_r)) if al_truthy(fec_p) else cons(flbl, tail(tr_r)))
    f_edge = head(fr_r)
    s0 = tail(fr_r)
    s1 = ((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("b"), f_edge], __th_3))(xa_be_a64_emit([sym("bcond"), "vs", t_edge], __th_2)))(xa_be_a64_emit([sym("bcond"), "eq", t_edge], __th_1)))(s0) if al_equal(pred, "ueq") else (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("b"), f_edge], __th_3))(xa_be_a64_emit([sym("bcond"), "gt", t_edge], __th_2)))(xa_be_a64_emit([sym("bcond"), "mi", t_edge], __th_1)))(s0))
    s2 = ((lambda st1: (st1 if ((not (next_bid is None)) and al_num_eq(tbid, next_bid) and (not al_truthy(fec_p))) else xa_be_a64_emit([sym("b"), tlbl], st1)))((lambda __th_1: (lambda __th_2: xa_be_a64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2))(xa_be_a64_emit([sym("lbl"), t_edge], __th_1)))(s1)) if al_truthy(tec_p) else s1)
    if al_truthy(fec_p):
        st2 = (lambda __th_1: (lambda __th_2: xa_be_a64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2))(xa_be_a64_emit([sym("lbl"), f_edge], __th_1)))(s2)
        if ((not (next_bid is None)) and al_num_eq(fbid, next_bid)):
            return st2
        else:
            return xa_be_a64_emit([sym("b"), flbl], st2)
    else:
        return s2

# Worklist traversal counting vreg uses across operands, block refs, and switch arms.
def xa_be_a64_count_ops_wl(wl, m):
    if (wl is None):
        return m
    else:
        op = head(wl)
        rest = tail(wl)
        tag = xa_air_v_op_tag(op)
        if al_eq(tag, sym("var")):
            vn = xa_air_v_op_arg1(op)
            cnt = m.get(vn)
            return xa_be_a64_count_ops_wl(rest, map_put(m, vn, (1 if (cnt is None) else al_wrap((cnt + 1)))))
        elif al_eq(tag, sym("blk-ref")):
            return xa_be_a64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(op), rest), m)
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(op)
            return xa_be_a64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(bref), rest), m)
        else:
            return xa_be_a64_count_ops_wl(rest, m)

# Accumulate vreg use counts across all instructions in a block.
def xa_be_a64_count_insts_uses(insts, i, n, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        return xa_be_a64_count_insts_uses(insts, al_wrap((i + 1)), n, xa_be_a64_count_ops_wl(xa_air_inst_args(ins), m))

# Compute per-vreg use counts across a function to enable `tbz`/`tst`/`cbz`/compare+branch fusion.
def xa_be_a64_count_fn_uses_blks(blks, i, n, m):
    if (i >= n):
        return m
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        m1 = xa_be_a64_count_insts_uses(insts, 0, xa_air_v_ninsts(insts), m)
        tm = xa_air_blk_term(blk)
        m2 = (m1 if (tm is None) else xa_be_a64_count_ops_wl(xa_air_term_args(tm), m1))
        return xa_be_a64_count_fn_uses_blks(blks, al_wrap((i + 1)), n, m2)

# Find the bit index `k` of a power-of-two unsigned integer, or nil if not a single set bit.
def xa_be_a64_pow2_bit_loop(u, k):
    if (k >= 64):
        return None
    elif al_equal(u, 1):
        return k
    elif al_num_eq((u % 2), 1):
        return None
    else:
        return xa_be_a64_pow2_bit_loop(al_div(u, 2), al_wrap((k + 1)))

# Return the bit position `0..63` if an integer constant is a single power of two (eligible for `tbz`/`tbnz`), else nil.
def xa_be_a64_pow2_bit(val):
    if ((not numberp(val)) or f64p(val)):
        return None
    else:
        u = (val % 18446744073709551616)
        if (u <= 0):
            return None
        else:
            return xa_be_a64_pow2_bit_loop(u, 0)

# Map an AIR integer type (`i8`/`i16`/`i32`/`i64`) to its bit width for masking and bit-test fusion guards.
def xa_be_a64_type_bit_width(ty):
    s = str(ty)
    if al_equal(s, "i8"):
        return 8
    elif al_equal(s, "i16"):
        return 16
    elif al_equal(s, "i32"):
        return 32
    else:
        return 64

# Pattern-match `m = l.and x, (1<<k); c = l.eq/ne m, (0|1<<k); br c` for 3-op fusion into a single `tbz`/`tbnz`.
def xa_be_a64_bref_var_count_loop(cname, ops, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        return xa_be_a64_bref_var_count_loop(cname, tail(ops), (al_wrap((acc + 1)) if (al_eq(xa_air_v_op_tag(op), sym("var")) and al_equal(xa_air_v_op_arg1(op), cname)) else acc))

def xa_be_a64_bref_subst_safe_loop(cname, bparams, ops):
    if ((bparams is None) or (ops is None)):
        return True
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and al_equal(xa_air_v_op_arg1(head(ops)), cname) and al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(head(bparams)), "val"))):
        return None
    else:
        return xa_be_a64_bref_subst_safe_loop(cname, tail(bparams), tail(ops))

def xa_be_a64_bref_subst_safe_p(cname, bref, air_fn, bmap):
    bname = xa_air_v_op_arg1(bref)
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return True
    else:
        dst_bid = bmap.get(bname)
        dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid)
        return xa_be_a64_bref_subst_safe_loop(cname, xa_air_blk_params(dblk), bargs)

def xa_be_a64_bref_subst_args(cname, imm_val, ops, acc):
    if (ops is None):
        return reverse(acc)
    else:
        op = head(ops)
        return xa_be_a64_bref_subst_args(cname, imm_val, tail(ops), cons(([sym("imm-i"), imm_val] if (al_eq(xa_air_v_op_tag(op), sym("var")) and al_equal(xa_air_v_op_arg1(op), cname)) else op), acc))

def xa_be_a64_bref_subst(cname, imm_val, bref):
    bargs = xa_air_v_op_arg2(bref)
    if (bargs is None):
        return bref
    else:
        return [sym("blk-ref"), xa_air_v_op_arg1(bref), xa_be_a64_bref_subst_args(cname, imm_val, bargs, None)]

def xa_be_a64_br_cond_only_in_term_p(cname, targs, use_cnt_m, air_fn, bmap, from_bjoin_p):
    uc = use_cnt_m.get(cname)
    tbref = nth(1, targs)
    fbref = nth(2, targs)
    nt = (0 if al_truthy(from_bjoin_p) else xa_be_a64_bref_var_count_loop(cname, xa_air_v_op_arg2(tbref), 0))
    nf = (0 if al_truthy(from_bjoin_p) else xa_be_a64_bref_var_count_loop(cname, xa_air_v_op_arg2(fbref), 0))
    ne = al_wrap((nt + nf))
    return (((True if al_num_eq(ne, 0) else ((xa_be_a64_bref_subst_safe_p(cname, fbref, air_fn, bmap) if al_truthy(xa_be_a64_bref_subst_safe_p(cname, tbref, air_fn, bmap)) else None) if (not (air_fn is None)) else None)) if al_num_eq(uc, al_wrap((1 + ne))) else None) if (not (uc is None)) else None)

def xa_be_a64_match_tbz_br_ex(insts, ni, term, use_cnt_m, air_fn, bmap, from_bjoin_p):
    if ((ni < 2) or (term is None) or (not al_equal(str(xa_air_term_op(term)), "br"))):
        return None
    else:
        targs = xa_air_term_args(term)
        if ((targs is None) or (not al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
            return None
        else:
            cname = xa_air_v_op_arg1(head(targs))
            last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
            lop = str(xa_air_inst_op(last_ins))
            ldsts = xa_air_inst_dsts(last_ins)
            if ((not al_truthy(xa_be_a64_br_cond_only_in_term_p(cname, targs, use_cnt_m, air_fn, bmap, from_bjoin_p))) or (not (al_equal(lop, "l.eq") or al_equal(lop, "l.ne"))) or (not pairp(ldsts)) or (not (tail(ldsts) is None)) or (not al_equal(xa_air_v_dst_name(head(ldsts)), cname))):
                return None
            else:
                prev_ins = xa_air_v_inst_at(insts, al_wrap((ni - 2)))
                pop = str(xa_air_inst_op(prev_ins))
                pdsts = xa_air_inst_dsts(prev_ins)
                if ((not al_equal(pop, "l.and")) or (not pairp(pdsts)) or (not (tail(pdsts) is None))):
                    return None
                else:
                    mname = xa_air_v_dst_name(head(pdsts))
                    muc = use_cnt_m.get(mname)
                    largs = xa_air_inst_args(last_ins)
                    la0 = nth(0, largs)
                    la1 = nth(1, largs)
                    cmp_val = (xa_air_v_op_arg1(la1) if (al_eq(xa_air_v_op_tag(la0), sym("var")) and al_equal(xa_air_v_op_arg1(la0), mname) and al_eq(xa_air_v_op_tag(la1), sym("imm-i"))) else (xa_air_v_op_arg1(la0) if (al_eq(xa_air_v_op_tag(la1), sym("var")) and al_equal(xa_air_v_op_arg1(la1), mname) and al_eq(xa_air_v_op_tag(la0), sym("imm-i"))) else None))
                    if ((muc is None) or (not al_num_eq(muc, 1)) or (cmp_val is None) or (not numberp(cmp_val)) or f64p(cmp_val)):
                        return None
                    else:
                        pargs = xa_air_inst_args(prev_ins)
                        pa0 = nth(0, pargs)
                        pa1 = nth(1, pargs)
                        b0 = (xa_be_a64_pow2_bit(xa_air_v_op_arg1(pa1)) if al_eq(xa_air_v_op_tag(pa1), sym("imm-i")) else None)
                        b1 = (xa_be_a64_pow2_bit(xa_air_v_op_arg1(pa0)) if ((b0 is None) and al_eq(xa_air_v_op_tag(pa0), sym("imm-i"))) else None)
                        bit = (b0 if (not (b0 is None)) else b1)
                        mask_val = (xa_air_v_op_arg1(pa1) if (not (b0 is None)) else (xa_air_v_op_arg1(pa0) if (not (b1 is None)) else None))
                        src_op = (pa0 if (not (b0 is None)) else pa1)
                        bw = xa_be_a64_type_bit_width(xa_air_v_dst_type(head(pdsts)))
                        if ((bit is None) or (bit >= bw)):
                            return None
                        else:
                            wmod = (lambda __xar_k: (256 if al_equal(__xar_k, 8) else (65536 if al_equal(__xar_k, 16) else (4294967296 if al_equal(__xar_k, 32) else 18446744073709551616))))(bw)
                            ucmp = (cmp_val % wmod)
                            umsk = (mask_val % wmod)
                            if al_equal(ucmp, 0):
                                return [("eq" if al_equal(lop, "l.eq") else "ne"), src_op, bit]
                            elif al_equal(ucmp, umsk):
                                return [("ne" if al_equal(lop, "l.eq") else "eq"), src_op, bit]
                            else:
                                return None

def xa_be_a64_match_tbz_br(insts, ni, term, use_cnt_m):
    return xa_be_a64_match_tbz_br_ex(insts, ni, term, use_cnt_m, None, None, None)

# Lower a matched single-bit mask+compare+branch directly into `tbz`/`tbnz`.
def xa_be_a64_lower_tbz_br(cc, src_op, bit, bid, term, next_bid, air_fn, ctx, st):
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_a64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_a64_bref_subst(cname, 0, nth(2, targs))
    data_map = al_at(ctx, 1)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    fr = al_at(ctx, 4)
    sg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(src_op), sym("var")) else -1)
    treg = (sg if (sg >= 0) else 16)
    st1 = (st if (sg >= 0) else xa_be_a64_load_op_gpr(src_op, 16, loc_map, vmap, fr, None, data_map, st))
    return xa_be_a64_emit_z_br(cc, cons(treg, bit), bid, tbref, fbref, next_bid, air_fn, ctx, st1)

# Pattern-match `m = l.and x, mask; c = l.eq/ne m, 0; br c` for fusion into `tst-bm`/`tst-r` + `bcond`.
def xa_be_a64_match_tst_br_ex(insts, ni, term, use_cnt_m, ctx, air_fn, from_bjoin_p):
    if ((ni < 2) or (term is None) or (not al_equal(str(xa_air_term_op(term)), "br"))):
        return None
    else:
        targs = xa_air_term_args(term)
        if ((targs is None) or (not al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
            return None
        else:
            cname = xa_air_v_op_arg1(head(targs))
            last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
            lop = str(xa_air_inst_op(last_ins))
            ldsts = xa_air_inst_dsts(last_ins)
            if ((not al_truthy(xa_be_a64_br_cond_only_in_term_p(cname, targs, use_cnt_m, air_fn, al_at(ctx, 7), from_bjoin_p))) or (not (al_equal(lop, "l.eq") or al_equal(lop, "l.ne"))) or (not pairp(ldsts)) or (not (tail(ldsts) is None)) or (not al_equal(xa_air_v_dst_name(head(ldsts)), cname))):
                return None
            else:
                prev_ins = xa_air_v_inst_at(insts, al_wrap((ni - 2)))
                pop = str(xa_air_inst_op(prev_ins))
                pdsts = xa_air_inst_dsts(prev_ins)
                if ((not al_equal(pop, "l.and")) or (not pairp(pdsts)) or (not (tail(pdsts) is None))):
                    return None
                else:
                    mname = xa_air_v_dst_name(head(pdsts))
                    muc = use_cnt_m.get(mname)
                    largs = xa_air_inst_args(last_ins)
                    la0 = nth(0, largs)
                    la1 = nth(1, largs)
                    z_p = ((al_eq(xa_air_v_op_tag(la0), sym("var")) and (al_equal(xa_air_v_op_arg1(la0), mname) and (al_eq(xa_air_v_op_tag(la1), sym("imm-i")) and al_equal(xa_air_v_op_arg1(la1), 0)))) or (al_eq(xa_air_v_op_tag(la1), sym("var")) and (al_equal(xa_air_v_op_arg1(la1), mname) and (al_eq(xa_air_v_op_tag(la0), sym("imm-i")) and al_equal(xa_air_v_op_arg1(la0), 0)))))
                    if ((muc is None) or (not al_num_eq(muc, 1)) or (not al_truthy(z_p))):
                        return None
                    else:
                        pargs = xa_air_inst_args(prev_ins)
                        pa0 = nth(0, pargs)
                        pa1 = nth(1, pargs)
                        cc = ("eq" if al_equal(lop, "l.eq") else "ne")
                        bw = xa_be_a64_type_bit_width(xa_air_v_dst_type(head(pdsts)))
                        wmod = (lambda __xar_k: (256 if al_equal(__xar_k, 8) else (65536 if al_equal(__xar_k, 16) else (4294967296 if al_equal(__xar_k, 32) else 18446744073709551616))))(bw)
                        i1_p = (al_eq(xa_air_v_op_tag(pa1), sym("imm-i")) and (numberp(xa_air_v_op_arg1(pa1)) and al_bool((not f64p(xa_air_v_op_arg1(pa1))))))
                        i0_p = (al_bool((not al_truthy(i1_p))) and (al_eq(xa_air_v_op_tag(pa0), sym("imm-i")) and (numberp(xa_air_v_op_arg1(pa0)) and al_bool((not f64p(xa_air_v_op_arg1(pa0)))))))
                        src_op = (pa0 if al_truthy(i1_p) else (pa1 if al_truthy(i0_p) else None))
                        raw_mask = (xa_air_v_op_arg1(pa1) if al_truthy(i1_p) else (xa_air_v_op_arg1(pa0) if al_truthy(i0_p) else None))
                        umsk = (None if (raw_mask is None) else (raw_mask % wmod))
                        bm = (None if ((umsk is None) or al_equal(umsk, 0)) else xa_be_a64_encode_bitmask(umsk))
                        if (not (bm is None)):
                            return [sym("bm"), cc, src_op, bm]
                        elif al_num_eq(bw, 64):
                            loc_map = al_at(ctx, 2)
                            vmap = al_at(ctx, 3)
                            fr = al_at(ctx, 4)
                            g0 = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(pa0), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(pa0), sym("var")) else -1)
                            g1 = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(pa1), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(pa1), sym("var")) else -1)
                            if ((g0 >= 0) or (g1 >= 0) or al_truthy(i0_p) or al_truthy(i1_p)):
                                return [sym("rr"), cc, pa0, pa1, g0, g1]
                            else:
                                return None
                        else:
                            return None

def xa_be_a64_match_tst_br(insts, ni, term, use_cnt_m, ctx):
    return xa_be_a64_match_tst_br_ex(insts, ni, term, use_cnt_m, ctx, None, None)

# Lower a matched bitmask-test+branch into `tst-bm`/`tst-bm0`/`tst-r` followed by conditional branch.
def xa_be_a64_lower_tst_br(m, bid, term, next_bid, air_fn, ctx, st):
    kind = nth(0, m)
    cc = nth(1, m)
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_a64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_a64_bref_subst(cname, 0, nth(2, targs))
    data_map = al_at(ctx, 1)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    fr = al_at(ctx, 4)
    if al_eq(kind, sym("bm")):
        src_op = nth(2, m)
        bm = nth(3, m)
        sg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(src_op), sym("var")) else -1)
        r0 = (sg if (sg >= 0) else 16)
        st1 = (st if (sg >= 0) else xa_be_a64_load_op_gpr(src_op, 16, loc_map, vmap, fr, None, data_map, st))
        top = (sym("tst-bm") if al_num_eq(nth(0, bm), 1) else sym("tst-bm0"))
        st2 = xa_be_a64_emit([top, r0, nth(1, bm), nth(2, bm)], st1)
        return xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st2)
    else:
        pa0 = nth(2, m)
        pa1 = nth(3, m)
        g0 = nth(4, m)
        g1 = nth(5, m)
        if (g0 >= 0):
            r1 = (g1 if (g1 >= 0) else 17)
            __th_1 = (st if (g1 >= 0) else xa_be_a64_load_op_gpr(pa1, 17, loc_map, vmap, fr, None, data_map, st))
            __th_2 = xa_be_a64_emit([sym("tst-r"), g0, r1], __th_1)
            return xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_2)
        elif (g1 >= 0):
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(pa0, 16, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_emit([sym("tst-r"), 16, g1], __th_2)
            return xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_3)
        elif al_eq(xa_air_v_op_tag(pa1), sym("imm-i")):
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(pa0, 16, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_load_op_gpr(pa1, 17, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_a64_emit([sym("tst-r"), 16, 17], __th_3)
            return xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_4)
        else:
            __th_1 = st
            __th_2 = xa_be_a64_load_op_gpr(pa1, 16, loc_map, vmap, fr, None, data_map, __th_1)
            __th_3 = xa_be_a64_load_op_gpr(pa0, 17, loc_map, vmap, fr, None, data_map, __th_2)
            __th_4 = xa_be_a64_emit([sym("tst-r"), 16, 17], __th_3)
            return xa_be_a64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, __th_4)

# Check if a block's `br` consumes a single-use flag from the immediately preceding cmp/fcmp/ovf instruction.
def xa_be_a64_fusible_br_p_ex(insts, ni, term, use_cnt_m, air_fn, bmap, from_bjoin_p):
    if ((ni <= 0) or (term is None) or (not al_equal(str(xa_air_term_op(term)), "br"))):
        return None
    else:
        targs = xa_air_term_args(term)
        if ((targs is None) or (not al_eq(xa_air_v_op_tag(head(targs)), sym("var")))):
            return None
        else:
            cname = xa_air_v_op_arg1(head(targs))
            if (not al_truthy(xa_be_a64_br_cond_only_in_term_p(cname, targs, use_cnt_m, air_fn, bmap, from_bjoin_p))):
                return None
            else:
                last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
                lop = str(xa_air_inst_op(last_ins))
                ldsts = xa_air_inst_dsts(last_ins)
                if (al_truthy(xa_be_a64_cmp_op_p(lop)) or al_equal(lop, "l.fcmp")):
                    return (pairp(ldsts) and (al_bool((tail(ldsts) is None)) and al_equal(xa_air_v_dst_name(head(ldsts)), cname)))
                elif (al_equal(lop, "l.add.ovf") or al_equal(lop, "l.sub.ovf") or al_equal(lop, "l.mul.ovf") or al_equal(lop, "l.add.c") or al_equal(lop, "l.sub.c")):
                    return (pairp(ldsts) and (pairp(tail(ldsts)) and al_equal(xa_air_v_dst_name(nth(1, ldsts)), cname)))
                else:
                    return None

def xa_be_a64_fusible_br_p(insts, ni, term, use_cnt_m):
    return xa_be_a64_fusible_br_p_ex(insts, ni, term, use_cnt_m, None, None, None)

# Return the non-zero operand when a comparison tests against immediate 0 (eligible for `cbz`/`cbnz` fusion).
def xa_be_a64_cmp_zero_arg(op_a, op_b):
    if (al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) and al_equal(xa_air_v_op_arg1(op_b), 0)):
        return op_a
    elif (al_eq(xa_air_v_op_tag(op_a), sym("imm-i")) and al_equal(xa_air_v_op_arg1(op_a), 0)):
        return op_b
    else:
        return None

# Lower a fused compare/fcmp/ovf + `br` pair using `cbz`/`cbnz` or direct NZCV `bcond` without `cset`.
def xa_be_a64_lower_fused_br(bid, last_ins, term, next_bid, air_fn, ctx, st):
    lop = str(xa_air_inst_op(last_ins))
    largs = xa_air_inst_args(last_ins)
    ldsts = xa_air_inst_dsts(last_ins)
    targs = xa_air_term_args(term)
    cname = xa_air_v_op_arg1(head(targs))
    tbref = xa_be_a64_bref_subst(cname, 1, nth(1, targs))
    fbref = xa_be_a64_bref_subst(cname, 0, nth(2, targs))
    data_map = al_at(ctx, 1)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    fr = al_at(ctx, 4)
    valtbl = xa_air_fn_valtbl(air_fn)
    if al_truthy(xa_be_a64_cmp_op_p(lop)):
        zarg = (xa_be_a64_cmp_zero_arg(nth(0, largs), nth(1, largs)) if (al_equal(lop, "l.eq") or al_equal(lop, "l.ne")) else None)
        if (not (zarg is None)):
            zg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(zarg), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(zarg), sym("var")) else -1)
            zreg = (zg if (zg >= 0) else 16)
            st1 = (st if (zg >= 0) else xa_be_a64_load_op_gpr(zarg, 16, loc_map, vmap, fr, None, data_map, st))
            return xa_be_a64_emit_z_br(xa_be_a64_cmp_op_cc(lop), zreg, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        else:
            cres = xa_be_a64_emit_cmp_flags_cc(xa_be_a64_cmp_op_cc(lop), None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st)
            return xa_be_a64_emit_cc_br(head(cres), bid, tbref, fbref, next_bid, air_fn, ctx, tail(cres))
    elif al_equal(lop, "l.fcmp"):
        fres = xa_be_a64_emit_fcmp_flags(largs, valtbl, loc_map, vmap, fr, data_map, st)
        pred = head(fres)
        st1 = tail(fres)
        cc1 = xa_be_a64_fcmp_single_cc(pred)
        if (not (cc1 is None)):
            return xa_be_a64_emit_cc_br(cc1, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        else:
            return xa_be_a64_emit_fcmp2_br(pred, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
    else:
        d0_xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(head(ldsts)), loc_map, vmap, fr)
        kind = (sym("add-ovf") if al_equal(lop, "l.add.ovf") else (sym("sub-ovf") if al_equal(lop, "l.sub.ovf") else (sym("add-c") if al_equal(lop, "l.add.c") else (sym("sub-c") if al_equal(lop, "l.sub.c") else sym("mul-ovf")))))
        res = xa_be_a64_emit_alu_ovf_core(kind, d0_xloc, None, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st)
        return xa_be_a64_emit_cc_br(head(res), bid, tbref, fbref, next_bid, air_fn, ctx, tail(res))

# Emit an inline trap call on AArch64, setting up an x29/x30 frame first when the enclosing function is frameless.
def xa_be_a64_emit_trap_call(lbl, fr, st):
    st1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit([sym("mov-rr"), 29, 31], __th_2))(xa_be_a64_emit([sym("stp-pre"), 29, 30, 31, -2], __th_1)))(st) if al_truthy(xa_be_a64_fr_frameless_p(fr)) else st)
    __th_1 = st1
    __th_2 = xa_be_a64_emit([sym("bl"), lbl], __th_1)
    return xa_be_a64_emit([sym("brk"), 0], __th_2)

# Emit a cold-path AArch64 trap call with a minimal frame when frameless so backtraces include the trapping leaf.
def xa_be_a64_emit_trap_call_cold(lbl, fr, st):
    st1 = ((lambda __th_1: (lambda __th_2: xa_be_a64_emit_cold([sym("mov-rr"), 29, 31], __th_2))(xa_be_a64_emit_cold([sym("stp-pre"), 29, 30, 31, -2], __th_1)))(st) if al_truthy(xa_be_a64_fr_frameless_p(fr)) else st)
    __th_1 = st1
    __th_2 = xa_be_a64_emit_cold([sym("bl"), lbl], __th_1)
    return xa_be_a64_emit_cold([sym("brk"), 0], __th_2)

# Map an AIR trap kind (`type`, `bounds`, `div0`, `arity`, `overflow`, `cap`, `stack`, `fuel`, `oom`, etc.) to its runtime label.
def xa_be_a64_trap_label(kind):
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

# Lower all AIR block terminators (`jump`, `br` via `cbz`/`cbnz`, `switch`, `ret`, `tailcall/*`,
# `h.catch-ret` with arena unwind, `trap`, and `unreachable`).
def xa_be_a64_lower_term(bid, term, next_bid, air_fn, ctx, st):
    if (term is None):
        return st
    else:
        opstr = str(xa_air_term_op(term))
        args = xa_air_term_args(term)
        fn_lbl_map = al_at(ctx, 0)
        data_map = al_at(ctx, 1)
        loc_map = al_at(ctx, 2)
        vmap = al_at(ctx, 3)
        fr = al_at(ctx, 4)
        valtbl = xa_air_fn_valtbl(air_fn)
        if al_equal(opstr, "jump"):
            return xa_be_a64_emit_jump_to_bref(bid, head(args), next_bid, air_fn, ctx, st)
        elif al_equal(opstr, "br"):
            op_c = nth(0, args)
            tbref = nth(1, args)
            fbref = nth(2, args)
            cg = (xa_be_a64_op_gpr_id(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr)) if al_eq(xa_air_v_op_tag(op_c), sym("var")) else -1)
            zreg = (cg if (cg >= 0) else 16)
            st_tst = (st if (cg >= 0) else xa_be_a64_load_op_gpr(op_c, 16, loc_map, vmap, fr, None, data_map, st))
            return xa_be_a64_emit_z_br("ne", zreg, bid, tbref, fbref, next_bid, air_fn, ctx, st_tst)
        elif al_equal(opstr, "switch"):
            jinfo = xa_be_a64_switch_jtbl_info(args, valtbl)
            if (not (jinfo is None)):
                return xa_be_a64_emit_switch_jtbl(bid, jinfo, next_bid, air_fn, ctx, st)
            else:
                op_scrut = head(args)
                sty = xa_air_v_op_type(op_scrut, valtbl)
                scrut_val_p = xa_air_v_type_is_p(sty, "val")
                rev_rest = reverse(tail(args))
                def_bref = head(rev_rest)
                arms = reverse(tail(rev_rest))
                return xa_be_a64_emit_switch_arms(bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st)
        elif al_equal(opstr, "ret"):
            return xa_be_a64_emit_ret(args, air_fn, ctx, st)
        elif (al_equal(opstr, "tailcall") or al_equal(opstr, "tailcall.u")):
            cname = xa_air_v_callee_name(args)
            flbl = xa_be_a64_fn_lbl(cname, fn_lbl_map)
            tg = xa_be_a64_retguard_code(xa_air_term_attrs(term))
            st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_epilogue(fr, __th_3))(xa_be_a64_emit_prof_exit(fr, __th_2)))(xa_be_a64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1)))(st)
            if (tg is None):
                return xa_be_a64_emit([sym("b"), flbl], st1)
            else:
                __th_1 = st1
                __th_2 = xa_be_a64_emit([sym("adr-lbl"), 10, flbl], __th_1)
                __th_3 = xa_be_a64_emit([sym("movz"), 11, tg, 0], __th_2)
                return xa_be_a64_emit([sym("b"), "rt_tail_guard"], __th_3)
        elif al_equal(opstr, "tailcall.clo"):
            return xa_be_a64_emit_tailcall_clo(args, xa_air_term_attrs(term), air_fn, ctx, st)
        elif al_equal(opstr, "tailcall.rt"):
            rt_name = xa_air_v_callee_name(args)
            cargs = tail(args)
            var_p = xa_be_a64_rt_variadic_p(rt_name)
            tg = xa_be_a64_retguard_code(xa_air_term_attrs(term))
            if al_truthy(var_p):
                argc = xa_list_len(cargs)
                st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_a64_scrub_stage_slots(argc, fr, __th_6))(xa_be_a64_emit([sym("bl"), rt_name], __th_5)))(xa_be_a64_emit([sym("str-x"), 31, 28, 224], __th_4)))(xa_be_a64_emit_argv_ptr(1, argc, fr, __th_3)))(xa_be_a64_emit_imm64(0, argc, __th_2)))(xa_be_a64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_1)))(st)
                if (tg is None):
                    return xa_be_a64_emit_mv_fwd_epilogue(fr, st1)
                else:
                    __th_1 = st1
                    __th_2 = xa_be_a64_emit([sym("movz"), 11, tg, 0], __th_1)
                    __th_3 = xa_be_a64_emit([sym("bl"), "rt_tail_guard_chk"], __th_2)
                    __th_4 = xa_be_a64_emit_prof_exit(fr, __th_3)
                    __th_5 = xa_be_a64_emit_epilogue(fr, __th_4)
                    return xa_be_a64_emit([sym("ret")], __th_5)
            else:
                st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit_epilogue(fr, __th_3))(xa_be_a64_emit_prof_exit(fr, __th_2)))(xa_be_a64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1)))(st)
                if (tg is None):
                    return xa_be_a64_emit([sym("b"), rt_name], st1)
                else:
                    __th_1 = st1
                    __th_2 = xa_be_a64_emit([sym("adr-lbl"), 10, rt_name], __th_1)
                    __th_3 = xa_be_a64_emit([sym("movz"), 11, tg, 0], __th_2)
                    return xa_be_a64_emit([sym("b"), "rt_tail_guard"], __th_3)
        elif al_equal(opstr, "h.catch-ret"):
            m = xa_list_len(args)
            if al_num_eq(m, 0):
                __th_1 = st
                __th_2 = xa_be_a64_emit([sym("str-x"), 31, 28, 224], __th_1)
                __th_3 = xa_be_a64_emit([sym("movz"), 0, 7, 0], __th_2)
                return xa_be_a64_emit([sym("b"), "rt_unwind_return"], __th_3)
            elif al_num_eq(m, 1):
                __th_1 = st
                __th_2 = xa_be_a64_emit([sym("str-x"), 31, 28, 224], __th_1)
                __th_3 = xa_be_a64_load_op_gpr(head(args), 0, loc_map, vmap, fr, True, data_map, __th_2)
                return xa_be_a64_emit([sym("b"), "rt_unwind_return"], __th_3)
            else:
                lnoa_r = xa_be_a64_new_lbl(".Lcrna_", st)
                lnoa = head(lnoa_r)
                st1 = xa_be_a64_store_mv_extra(args, 0, True, loc_map, vmap, fr, data_map, tail(lnoa_r))
                tret = ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"]
                mv_pairs = xa_be_a64_mv_reg_pairs_typed(args, tret, True, loc_map, vmap, None, None)
                movs = (None if (head(mv_pairs) is None) else xa_air_ra_resolve_parcopy(head(mv_pairs), "x16"))
                __th_1 = (raise_err(("A64 catch-ret parcopy err: " + nth(1, movs))) if (pairp(movs) and al_eq(head(movs), sym("err"))) else xa_be_a64_emit_parcopy_movs(movs, fr, st1))
                __th_2 = xa_be_a64_load_imm_typed_args(tail(mv_pairs), loc_map, vmap, fr, data_map, __th_1)
                __th_3 = xa_be_a64_emit([sym("ldr-x"), 9, 28, 208], __th_2)
                __th_4 = xa_be_a64_emit([sym("cmp-i"), 9, 0], __th_3)
                __th_5 = xa_be_a64_emit([sym("bcond"), "eq", "rt_unwind_return"], __th_4)
                __th_6 = xa_be_a64_emit_load_off(sym("x"), 16, 28, 65496, 17, __th_5)
                __th_7 = xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_6)
                __th_8 = xa_be_a64_emit([sym("bcond"), "eq", lnoa], __th_7)
                __th_9 = xa_be_a64_emit([sym("stp-pre"), 0, 1, 31, -2], __th_8)
                __th_10 = xa_be_a64_emit([sym("stp-pre"), 2, 3, 31, -2], __th_9)
                __th_11 = xa_be_a64_emit([sym("stp-pre"), 4, 5, 31, -2], __th_10)
                __th_12 = xa_be_a64_emit([sym("stp-pre"), 6, 7, 31, -2], __th_11)
                __th_13 = xa_be_a64_emit([sym("stp-pre"), 9, 30, 31, -2], __th_12)
                __th_14 = xa_be_a64_emit([sym("ldr-x"), 0, 9, 8], __th_13)
                __th_15 = xa_be_a64_emit([sym("mov-rr"), 1, 9], __th_14)
                __th_16 = xa_be_a64_emit([sym("bl"), "rt_arena_unwind_to"], __th_15)
                __th_17 = xa_be_a64_emit([sym("ldp-post"), 9, 30, 31, 2], __th_16)
                __th_18 = xa_be_a64_emit([sym("ldp-post"), 6, 7, 31, 2], __th_17)
                __th_19 = xa_be_a64_emit([sym("ldp-post"), 4, 5, 31, 2], __th_18)
                __th_20 = xa_be_a64_emit([sym("ldp-post"), 2, 3, 31, 2], __th_19)
                __th_21 = xa_be_a64_emit([sym("ldp-post"), 0, 1, 31, 2], __th_20)
                __th_22 = xa_be_a64_emit([sym("lbl"), lnoa], __th_21)
                __th_23 = xa_be_a64_emit_imm64(16, m, __th_22)
                __th_24 = xa_be_a64_emit([sym("str-x"), 16, 28, 216], __th_23)
                __th_25 = xa_be_a64_emit([sym("ldr-x"), 16, 9, 8], __th_24)
                __th_26 = xa_be_a64_emit([sym("str-x"), 16, 28, 224], __th_25)
                __th_27 = xa_be_a64_emit([sym("ldr-x"), 16, 9, 0], __th_26)
                __th_28 = xa_be_a64_emit([sym("str-x"), 16, 28, 208], __th_27)
                __th_29 = xa_be_a64_emit([sym("ldr-x"), 29, 9, 8], __th_28)
                __th_30 = xa_be_a64_emit([sym("ldr-x"), 16, 9, 16], __th_29)
                __th_31 = xa_be_a64_emit([sym("mov-rr"), 31, 16], __th_30)
                __th_32 = xa_be_a64_emit([sym("ldr-x"), 16, 9, 24], __th_31)
                return xa_be_a64_emit([sym("br"), 16], __th_32)
        elif al_equal(opstr, "trap"):
            kind = str(xa_air_v_op_arg1(head(args)))
            if al_equal(kind, "user"):
                targs = tail(args)
                argc = xa_list_len(targs)
                __th_1 = st
                __th_2 = xa_be_a64_stage_argv_loop(targs, 0, argc, fr, loc_map, vmap, data_map, __th_1)
                __th_3 = xa_be_a64_emit_imm64(0, argc, __th_2)
                __th_4 = xa_be_a64_emit_argv_ptr(1, argc, fr, __th_3)
                __th_5 = xa_be_a64_emit([sym("bl"), "rt_b_error"], __th_4)
                __th_6 = xa_be_a64_scrub_stage_slots(argc, fr, __th_5)
                return xa_be_a64_emit_mv_fwd_epilogue(fr, __th_6)
            elif (al_equal(kind, "i64") and pairp(tail(args))):
                __th_1 = st
                __th_2 = xa_be_a64_load_op_gpr(nth(1, args), 0, loc_map, vmap, fr, None, data_map, __th_1)
                return xa_be_a64_emit_trap_call(xa_be_a64_trap_label(kind), fr, __th_2)
            else:
                return xa_be_a64_emit_trap_call(xa_be_a64_trap_label(kind), fr, st)
        elif al_equal(opstr, "unreachable"):
            return xa_be_a64_emit_trap_call("rt_err_type", fr, st)
        else:
            raise RuntimeError(("Unknown AIR terminator in xa_be_a64: " + opstr))

# Gather RA locations, resolved AArch64 operands, and liveness flags for a catch handler block's parameters.
def xa_be_a64_collect_handler_params(params, loc_map, vmap, fr, ra_acc, xl_acc, live_acc):
    if (params is None):
        return [reverse(ra_acc), reverse(xl_acc), reverse(live_acc)]
    else:
        pname = xa_air_v_param_name(head(params))
        vid = vmap.get(pname)
        live_p = al_bool((vid in xa_be_a64_fr_live_m(fr)))
        raloc = loc_map.get(vid)
        xloc = xa_be_a64_resolve_loc(raloc, fr)
        return xa_be_a64_collect_handler_params(tail(params), loc_map, vmap, fr, cons(raloc, ra_acc), cons(xloc, xl_acc), cons(live_p, live_acc))

# Emit catch-handler landing-pad entry: restore all callee-saved GC/raw/FP registers and receive
# single- or multi-value caught payloads while clearing `[x28 + 224]`.
def xa_be_a64_emit_handler_entry(blk, ctx, st):
    fr = al_at(ctx, 4)
    loc_map = al_at(ctx, 2)
    vmap = al_at(ctx, 3)
    params = xa_air_blk_params(blk)
    np = xa_list_len(params)
    s0 = (xa_be_a64_restore_roots_counted(xa_be_a64_fr_saved_roots(fr), 0, st) if al_truthy(xa_be_a64_fr_counted_p(fr)) else xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_raw_offs(fr), st))
    st1 = (lambda __th_1: (lambda __th_2: xa_be_a64_restore_raw_pairs(sym("d"), xa_be_a64_fr_saved_fpsave(fr), __th_2))(xa_be_a64_restore_raw_pairs(sym("x"), xa_be_a64_fr_saved_rawsave(fr), __th_1)))(s0)
    if al_num_eq(np, 0):
        return xa_be_a64_emit([sym("str-x"), 31, 28, 224], st1)
    elif al_num_eq(np, 1):
        p0 = head(params)
        pname = xa_air_v_param_name(p0)
        live0 = xa_be_a64_vname_live_p(pname, vmap, xa_be_a64_fr_live_m(fr))
        st2 = (xa_be_a64_store_gpr(xa_be_a64_vreg_loc(pname, loc_map, vmap, fr), 0, st1) if al_truthy(live0) else st1)
        return xa_be_a64_emit([sym("str-x"), 31, 28, 224], st2)
    else:
        hp = xa_be_a64_collect_handler_params(params, loc_map, vmap, fr, None, None, None)
        return xa_be_a64_emit_mv_gpr_recv_core(nth(0, hp), nth(1, hp), nth(2, hp), fr, None, st1)

def xa_be_a64_bool_join_info(blk, bid, use_cnt_m):
    if al_num_eq(bid, 0):
        return None
    else:
        battrs = xa_air_blk_attrs(blk)
        if (pairp(battrs) and (al_truthy(xa_air_v_has_attr_p(battrs, "handler")) or al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")))):
            return None
        else:
            params = xa_air_blk_params(blk)
            tm = xa_air_blk_term(blk)
            if ((params is None) or pairp(tail(params)) or (tm is None) or (not al_equal(str(xa_air_term_op(tm)), "br"))):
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
                if (al_truthy(xa_air_v_type_is_p(pty, "val")) or (not al_eq(xa_air_v_op_tag(tc), sym("var"))) or (not al_equal(use_cnt_m.get(pname), 1)) or al_equal(xa_air_v_op_arg1(tbref), bname) or al_equal(xa_air_v_op_arg1(fbref), bname)):
                    return None
                else:
                    cname = xa_air_v_op_arg1(tc)
                    if (al_num_eq(ni, 0) and al_equal(cname, pname)):
                        return [tbref, fbref]
                    elif al_num_eq(ni, 1):
                        ins0 = xa_air_v_inst_at(insts, 0)
                        op0 = str(xa_air_inst_op(ins0))
                        d0s = xa_air_inst_dsts(ins0)
                        a0s = xa_air_inst_args(ins0)
                        if (not (pairp(d0s) and (tail(d0s) is None) and al_equal(xa_air_v_dst_name(head(d0s)), cname) and al_equal(use_cnt_m.get(cname), 1))):
                            return None
                        elif ((al_equal(op0, "l.ne") or al_equal(op0, "l.eq")) and al_truthy((lambda x0, x1: ((al_eq(xa_air_v_op_tag(x0), sym("var")) and (al_equal(xa_air_v_op_arg1(x0), pname) and (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x1), 0)))) or (al_eq(xa_air_v_op_tag(x1), sym("var")) and (al_equal(xa_air_v_op_arg1(x1), pname) and (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x0), 0))))))(nth(0, a0s), nth(1, a0s)))):
                            if al_equal(op0, "l.eq"):
                                return [fbref, tbref]
                            else:
                                return [tbref, fbref]
                        elif (al_truthy(xa_air_v_type_is_p(pty, "b1")) and al_equal(op0, "l.and") and al_truthy((lambda x0, x1: ((al_eq(xa_air_v_op_tag(x0), sym("var")) and (al_equal(xa_air_v_op_arg1(x0), pname) and (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x1), 1)))) or (al_eq(xa_air_v_op_tag(x1), sym("var")) and (al_equal(xa_air_v_op_arg1(x1), pname) and (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) and al_equal(xa_air_v_op_arg1(x0), 1))))))(nth(0, a0s), nth(1, a0s)))):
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

def xa_be_a64_build_bool_joins(blks, i, n, use_cnt_m, m):
    if (i >= n):
        return m
    else:
        blk = xa_air_v_blk_at(blks, i)
        info = xa_be_a64_bool_join_info(blk, i, use_cnt_m)
        return xa_be_a64_build_bool_joins(blks, al_wrap((i + 1)), n, use_cnt_m, (m if (info is None) else map_put(m, xa_air_blk_name(blk), info)))

def xa_be_a64_resolve_bref(bref, bjoin_m, hops):
    if ((hops <= 0) or (bjoin_m is None)):
        return bref
    else:
        bname = xa_air_v_op_arg1(bref)
        bargs = xa_air_v_op_arg2(bref)
        ent = (bjoin_m.get(bname) if (pairp(bargs) and (tail(bargs) is None)) else None)
        if ((not (ent is None)) and al_eq(xa_air_v_op_tag(head(bargs)), sym("imm-i"))):
            nxt = (nth(1, ent) if al_equal(xa_air_v_op_arg1(head(bargs)), 0) else nth(0, ent))
            return xa_be_a64_resolve_bref(nxt, bjoin_m, al_wrap((hops - 1)))
        else:
            return bref

def xa_be_a64_norm_term_bjoin(term, bjoin_m):
    if ((term is None) or (bjoin_m is None) or (not al_equal(str(xa_air_term_op(term)), "jump"))):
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
                return xa_air_mk_term(sym("br"), [a0, xa_be_a64_resolve_bref(nth(0, ent), bjoin_m, 5), xa_be_a64_resolve_bref(nth(1, ent), bjoin_m, 5)], None, None)
            elif al_eq(xa_air_v_op_tag(a0), sym("imm-i")):
                return xa_air_mk_term(sym("jump"), [xa_be_a64_resolve_bref(bref, bjoin_m, 6)], None, None)
            else:
                return term

def xa_be_a64_fusible_load_zext_p(ins0, ins1, use_cnt_m):
    op1 = str(xa_air_inst_op(ins1))
    if (not al_equal(op1, "l.zext")):
        return None
    else:
        op0 = str(xa_air_inst_op(ins0))
        if (not (al_equal(op0, "l.load") or al_equal(op0, "l.load.imm") or al_equal(op0, "l.load.vol") or al_equal(op0, "l.load.acq") or al_equal(op0, "l.load.sc") or al_equal(op0, "l.loadx"))):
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
                return (al_equal(use_cnt_m.get(vname), 1) and (al_eq(xa_air_v_op_tag(src1), sym("var")) and (al_equal(xa_air_v_op_arg1(src1), vname) and ((al_equal(mty0, "i8") and (al_equal(dty0, "i8") and (al_equal(dty1, "i64") or (al_equal(dty1, "i32") or al_equal(dty1, "i16"))))) or ((al_equal(mty0, "i16") and (al_equal(dty0, "i16") and (al_equal(dty1, "i64") or al_equal(dty1, "i32")))) or (al_equal(mty0, "i32") and (al_equal(dty0, "i32") and al_equal(dty1, "i64"))))))))

# Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
def xa_be_a64_lower_blk_insts(insts, i, n, bstart, air_fn, ctx, st):
    if (i >= n):
        return st
    else:
        ins = xa_air_v_inst_at(insts, i)
        if ((al_wrap((i + 1)) < n) and al_truthy(xa_be_a64_fusible_load_zext_p(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), al_at(ctx, 8)))):
            ins1 = xa_air_v_inst_at(insts, al_wrap((i + 1)))
            op0 = str(xa_air_inst_op(ins))
            zd0 = head(xa_air_inst_dsts(ins1))
            zd0_xloc = xa_be_a64_vreg_loc(xa_air_v_dst_name(zd0), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4))
            dty0 = xa_air_v_dst_type(head(xa_air_inst_dsts(ins)))
            st1 = (xa_be_a64_emit_loadx_ex(zd0_xloc, xa_air_inst_args(ins), dty0, True, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st) if al_equal(op0, "l.loadx") else xa_be_a64_emit_load_ex(zd0_xloc, xa_air_inst_args(ins), dty0, (al_equal(op0, "l.load.acq") or al_equal(op0, "l.load.sc")), True, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st))
            return xa_be_a64_lower_blk_insts(insts, al_wrap((i + 2)), n, bstart, air_fn, ctx, st1)
        else:
            ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))))
            st1 = xa_be_a64_lower_inst(ins, ipos, air_fn, ctx, st)
            return xa_be_a64_lower_blk_insts(insts, al_wrap((i + 1)), n, bstart, air_fn, ctx, st1)

# Emit all blocks in hot-before-cold order with sandbox loop-header fuel checks, handler entries, and branch fusion.
def xa_be_a64_lower_blks_loop(ord, air_fn, ctx, st):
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
        st0 = xa_be_a64_emit([sym("lbl"), blbl], st)
        battrs = xa_air_blk_attrs(blk)
        lh_tick_p = (((al_bool((not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "noguard")))) if al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")) else None) if pairp(battrs) else None) if al_truthy(xa_cmod_sandbox_p(nth(2, st0))) else None)
        st0b = (xa_be_a64_emit_sb_fuel(st0) if al_truthy(lh_tick_p) else st0)
        handler_p = (xa_air_v_has_attr_p(battrs, "handler") if pairp(battrs) else None)
        st1 = (xa_be_a64_emit_handler_entry(blk, ctx, st0b) if al_truthy(handler_p) else st0b)
        insts = xa_air_blk_insts(blk)
        ni = xa_air_v_ninsts(insts)
        orig_term = xa_air_blk_term(blk)
        term = xa_be_a64_norm_term_bjoin(orig_term, al_at(ctx, 9))
        from_bjoin_p = al_bool((not al_eq(term, orig_term)))
        tbz_m = xa_be_a64_match_tbz_br_ex(insts, ni, term, al_at(ctx, 8), air_fn, al_at(ctx, 7), from_bjoin_p)
        tst_m = (xa_be_a64_match_tst_br_ex(insts, ni, term, al_at(ctx, 8), ctx, air_fn, from_bjoin_p) if (tbz_m is None) else None)
        fuse_p = (xa_be_a64_fusible_br_p_ex(insts, ni, term, al_at(ctx, 8), air_fn, al_at(ctx, 7), from_bjoin_p) if ((tbz_m is None) and (tst_m is None)) else None)
        emit_n = (al_wrap((ni - 2)) if ((not (tbz_m is None)) or (not (tst_m is None))) else (al_wrap((ni - 1)) if al_truthy(fuse_p) else ni))
        st2 = xa_be_a64_lower_blk_insts(insts, 0, emit_n, bstart, air_fn, ctx, st1)
        st3 = (xa_be_a64_lower_tbz_br(nth(0, tbz_m), nth(1, tbz_m), nth(2, tbz_m), bid, term, next_bid, air_fn, ctx, st2) if (not (tbz_m is None)) else (xa_be_a64_lower_tst_br(tst_m, bid, term, next_bid, air_fn, ctx, st2) if (not (tst_m is None)) else (xa_be_a64_lower_fused_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) if al_truthy(fuse_p) else xa_be_a64_lower_term(bid, term, next_bid, air_fn, ctx, st2))))
        return xa_be_a64_lower_blks_loop(tail(ord), air_fn, ctx, st3)

# Defer non-entry `cold` blocks after hot blocks to improve I-cache locality and keep branches short.
def xa_be_a64_partition_cold_order_ex(ord, blks, bjoin_m, hot_acc, cold_acc):
    if (ord is None):
        return xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    else:
        bid = head(ord)
        blk = xa_air_v_blk_at(blks, bid)
        cold_p = (al_or((xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold") if pairp(xa_air_blk_attrs(blk)) else None), lambda: (al_bool((not (bjoin_m is None))) and al_bool((xa_air_blk_name(blk) in bjoin_m)))) if (not al_num_eq(bid, 0)) else None)
        if al_truthy(cold_p):
            return xa_be_a64_partition_cold_order_ex(tail(ord), blks, bjoin_m, hot_acc, cons(bid, cold_acc))
        else:
            return xa_be_a64_partition_cold_order_ex(tail(ord), blks, bjoin_m, cons(bid, hot_acc), cold_acc)

def xa_be_a64_partition_cold_order(ord, blks, hot_acc, cold_acc):
    return xa_be_a64_partition_cold_order_ex(ord, blks, None, hot_acc, cold_acc)

# Pre-allocate a unique local label for every block id in the function.
def xa_be_a64_alloc_blk_lbls(i, n, lbl_map, cmod):
    if (i >= n):
        return cons(lbl_map, cmod)
    else:
        lp = xa_cmod_label(".Lb_", cmod)
        return xa_be_a64_alloc_blk_lbls(al_wrap((i + 1)), n, map_put(lbl_map, i, head(lp)), tail(lp))

# Check that an IR immediate operand is an exact fixnum (rejecting floats and out-of-range BigInts).
def xa_be_a64_chk_fx_p(x):
    return ((xa_be_a64_fixnum_fits(x) if (not f64p(x)) else None) if numberp(x) else None)

# Validate that an IR register operand is an integer in 0..31.
def xa_be_a64_chk_reg31_p(r):
    return ((al_bool((r >= 0)) and al_bool((r <= 31))) if al_truthy(xa_be_a64_chk_fx_p(r)) else None)

# Validate that an IR GPR operand is in 0..30 (rejecting SP/XZR=31 where disallowed, e.g. `cbz`/`tbz`).
def xa_be_a64_chk_gpr30_p(r):
    return ((al_bool((r >= 0)) and al_bool((r <= 30))) if al_truthy(xa_be_a64_chk_fx_p(r)) else None)

# Validate that a condition code string is a legal ARMv8 condition mnemonic.
def xa_be_a64_chk_cc_p(cc):
    return (stringp(cc) and (al_equal(cc, "eq") or (al_equal(cc, "e") or (al_equal(cc, "ne") or (al_equal(cc, "cs") or (al_equal(cc, "hs") or (al_equal(cc, "ae") or (al_equal(cc, "cc") or (al_equal(cc, "lo") or (al_equal(cc, "b") or (al_equal(cc, "mi") or (al_equal(cc, "s") or (al_equal(cc, "pl") or (al_equal(cc, "ns") or (al_equal(cc, "vs") or (al_equal(cc, "o") or (al_equal(cc, "vc") or (al_equal(cc, "no") or (al_equal(cc, "hi") or (al_equal(cc, "a") or (al_equal(cc, "ls") or (al_equal(cc, "be") or (al_equal(cc, "ge") or (al_equal(cc, "lt") or (al_equal(cc, "l") or (al_equal(cc, "gt") or (al_equal(cc, "g") or (al_equal(cc, "le") or al_equal(cc, "al")))))))))))))))))))))))))))))

# Validate one emitted AArch64 IR instruction's mnemonic, register ranges, immediate widths,
# scaled alignment, and ARMv8 constraints (such as `stlxr` status reg != value/base reg).
def xa_be_a64_chk_one_inst(ins, idx, errs):
    if (not pairp(ins)):
        return cons(("non-pair A64 IR instruction at #" + str(idx)), errs)
    else:
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")):
            if (nth(1, ins) is None):
                return cons(("missing label name at #" + str(idx)), errs)
            else:
                return errs
        elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("movn")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) and (nth(2, ins) >= 0) and (nth(2, ins) <= 65535) and al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) and (nth(3, ins) >= 0) and (nth(3, ins) <= 3)):
                return errs
            else:
                return cons(("invalid movw operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("cnt-8b")) or al_equal(__xar_case_k, sym("addv-8b")) or al_equal(__xar_case_k, sym("ldar-x")) or al_equal(__xar_case_k, sym("stlr-x")) or al_equal(__xar_case_k, sym("ldar-w")) or al_equal(__xar_case_k, sym("stlr-w")) or al_equal(__xar_case_k, sym("ldar-h")) or al_equal(__xar_case_k, sym("stlr-h")) or al_equal(__xar_case_k, sym("ldar-b")) or al_equal(__xar_case_k, sym("stlr-b")) or al_equal(__xar_case_k, sym("ldaxr-x")) or al_equal(__xar_case_k, sym("ldaxr-w")) or al_equal(__xar_case_k, sym("ldaxr-h")) or al_equal(__xar_case_k, sym("ldaxr-b")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("cmp-r-asr63")) or al_equal(__xar_case_k, sym("tst-r")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid 2-reg operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("stlxr-x")) or al_equal(__xar_case_k, sym("stlxr-w")) or al_equal(__xar_case_k, sym("stlxr-h")) or al_equal(__xar_case_k, sym("stlxr-b")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and (not al_num_eq(nth(1, ins), nth(2, ins))) and (not al_num_eq(nth(1, ins), nth(3, ins)))):
                return errs
            else:
                return cons(("invalid stlxr operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-ext")) or al_equal(__xar_case_k, sym("sub-ext")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid 3-reg operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsl")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) and (nth(4, ins) >= 0) and (nth(4, ins) <= 63)):
                return errs
            else:
                return cons(("invalid shifted 3-reg operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmadd-s")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(4, ins)))):
                return errs
            else:
                return cons(("invalid 4-reg operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("subs-i")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) and (nth(3, ins) >= 0) and (nth(3, ins) <= 4095)):
                return errs
            else:
                return cons(("invalid imm12 operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmn-i")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) and (nth(2, ins) >= 0) and (nth(2, ins) <= 4095)):
                return errs
            else:
                return cons(("invalid cmp-i operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("ror-i32")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) and (nth(3, ins) >= 0) and (nth(3, ins) <= 31)):
                return errs
            else:
                return cons(("invalid ror-i32 operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) and (nth(3, ins) >= 0) and (nth(3, ins) <= 63) and al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) and (nth(4, ins) >= 0) and (nth(4, ins) <= 63)):
                return errs
            else:
                return cons(("invalid bitfield operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) and (nth(2, ins) >= 0) and (nth(2, ins) <= 63) and al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) and (nth(3, ins) >= 0) and (nth(3, ins) <= 63)):
                return errs
            else:
                return cons(("invalid tst-bm operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("csel")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_cc_p(nth(4, ins)))):
                return errs
            else:
                return cons(("invalid csel operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("cset")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_cc_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid cset operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("stur-q")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) and (nth(3, ins) >= -256) and (nth(3, ins) <= 255)):
                return errs
            else:
                return cons(("invalid unscaled mem simm9 operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("str-q")):
            sc = (8 if (al_eq(op, sym("ldr-x")) or al_eq(op, sym("str-x")) or al_eq(op, sym("ldr-d")) or al_eq(op, sym("str-d"))) else (4 if (al_eq(op, sym("ldr-w")) or al_eq(op, sym("str-w")) or al_eq(op, sym("ldrsw-x")) or al_eq(op, sym("ldr-s")) or al_eq(op, sym("str-s"))) else (2 if (al_eq(op, sym("ldr-h")) or al_eq(op, sym("str-h")) or al_eq(op, sym("ldrsh-x"))) else (16 if (al_eq(op, sym("ldr-q")) or al_eq(op, sym("str-q"))) else 1))))
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) and (nth(3, ins) >= 0) and (nth(3, ins) <= al_wrap((4095 * sc))) and al_num_eq((nth(3, ins) % sc), 0)):
                return errs
            else:
                return cons(("invalid scaled mem operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("str-rq")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) and (al_num_eq(nth(4, ins), 0) or al_num_eq(nth(4, ins), 1))):
                return errs
            else:
                return cons(("invalid reg-offset mem operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("stp-pre")) or al_equal(__xar_case_k, sym("ldp-post")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("ldp-off")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) and (nth(4, ins) >= -64) and (nth(4, ins) <= 63)):
                return errs
            else:
                return cons(("invalid stp/ldp pair operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bl")):
            if (nth(1, ins) is None):
                return cons(("missing branch target at #" + str(idx)), errs)
            else:
                return errs
        elif al_equal(__xar_case_k, sym("bcond")):
            if (al_truthy(xa_be_a64_chk_cc_p(nth(1, ins))) and (not (nth(2, ins) is None))):
                return errs
            else:
                return cons(("invalid bcond operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")):
            if (al_truthy(xa_be_a64_chk_gpr30_p(nth(1, ins))) and (not (nth(2, ins) is None))):
                return errs
            else:
                return cons(("invalid cbz/cbnz operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
            if (al_truthy(xa_be_a64_chk_gpr30_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(2, ins))) and (nth(2, ins) >= 0) and (nth(2, ins) <= 63) and (not (nth(3, ins) is None))):
                return errs
            else:
                return cons(("invalid tbz/tbnz operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("adr-lbl")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and (not (nth(2, ins) is None))):
                return errs
            else:
                return cons(("invalid adr-lbl operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("msr-tpidr")) or al_equal(__xar_case_k, sym("mrs-tpidr")) or al_equal(__xar_case_k, sym("mrs-cntvct")) or al_equal(__xar_case_k, sym("dc-cvau")) or al_equal(__xar_case_k, sym("ic-ivau")) or al_equal(__xar_case_k, sym("mrs-ctr-el0")):
            if al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))):
                return errs
            else:
                return cons(("invalid single-reg operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("nop")) or al_equal(__xar_case_k, sym("dmb-ish")) or al_equal(__xar_case_k, sym("dsb-ish")) or al_equal(__xar_case_k, sym("isb")) or al_equal(__xar_case_k, sym("yield")) or al_equal(__xar_case_k, sym("clrex")):
            return errs
        elif al_equal(__xar_case_k, sym("svc")) or al_equal(__xar_case_k, sym("brk")):
            if (al_truthy(xa_be_a64_chk_fx_p(nth(1, ins))) and (nth(1, ins) >= 0) and (nth(1, ins) <= 65535)):
                return errs
            else:
                return cons(("invalid svc/brk imm at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("v-add")) or al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")) or al_equal(__xar_case_k, sym("v-cmeq")) or al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-orr")):
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(4, ins)))):
                return errs
            else:
                return cons(("invalid NEON 3-reg operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("v-mov")) or al_equal(__xar_case_k, sym("v-fcvtl")) or al_equal(__xar_case_k, sym("v-fcvtl2")) or al_equal(__xar_case_k, sym("v-sxtl")) or al_equal(__xar_case_k, sym("v-addp-d")) or al_equal(__xar_case_k, sym("v-faddp-d")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins)))):
                return errs
            else:
                return cons(("invalid NEON 2-reg operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")) or al_equal(__xar_case_k, sym("v-dup-gpr")):
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins)))):
                return errs
            else:
                return cons(("invalid NEON arrangement/register operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("v-ushr")) or al_equal(__xar_case_k, sym("v-usra")):
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) and (nth(4, ins) >= 1) and (nth(4, ins) <= xa_be_a64_v_arr_ebits(nth(1, ins)))):
                return errs
            else:
                return cons(("invalid NEON shift operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("v-dup-elt")):
            if (al_truthy(xa_be_a64_chk_v_arr_p(op, nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(3, ins))) and al_truthy(xa_be_a64_chk_v_lane_p(xa_be_a64_v_arr_ebits(nth(1, ins)), nth(4, ins)))):
                return errs
            else:
                return cons(("invalid NEON dup-element operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("v-dup-s")) or al_equal(__xar_case_k, sym("v-dup-d")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")):
            if (al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))) and al_truthy(xa_be_a64_chk_reg31_p(nth(2, ins))) and al_truthy(xa_be_a64_chk_v_lane_p((lambda __xar_k: (8 if al_equal(__xar_k, sym("v-umov-b")) or al_equal(__xar_k, sym("v-smov-b")) else (16 if al_equal(__xar_k, sym("v-umov-h")) or al_equal(__xar_k, sym("v-smov-h")) else (32 if al_equal(__xar_k, sym("v-dup-s")) or al_equal(__xar_k, sym("v-umov-s")) or al_equal(__xar_k, sym("v-smov-s")) else 64))))(op), nth(3, ins)))):
                return errs
            else:
                return cons(("invalid NEON lane-move operand at #" + str(idx)), errs)
        elif al_equal(__xar_case_k, sym("v-movi0")):
            if al_truthy(xa_be_a64_chk_reg31_p(nth(1, ins))):
                return errs
            else:
                return cons(("invalid NEON movi operand at #" + str(idx)), errs)
        else:
            return cons(("unknown A64 mnemonic at #" + str(idx) + ": " + str(op)), errs)

# Whether `arr` is a NEON arrangement symbol the vector mnemonic `op` accepts (the encodable forms of
# xa-be-a64-inst-word: FP ops s2/s4/d2, MUL/MLA no d2, across-lanes no s2/d2, ORR b8/b16).
def xa_be_a64_chk_v_arr_p(op, arr):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fcmeq")):
        return (al_eq(arr, sym("s2")) or (al_eq(arr, sym("s4")) or al_eq(arr, sym("d2"))))
    elif al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")):
        return (al_eq(arr, sym("b8")) or (al_eq(arr, sym("b16")) or (al_eq(arr, sym("h4")) or (al_eq(arr, sym("h8")) or (al_eq(arr, sym("s2")) or al_eq(arr, sym("s4")))))))
    elif al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")):
        return (al_eq(arr, sym("b8")) or (al_eq(arr, sym("b16")) or (al_eq(arr, sym("h4")) or (al_eq(arr, sym("h8")) or al_eq(arr, sym("s4"))))))
    elif al_equal(__xar_case_k, sym("v-orr")):
        return (al_eq(arr, sym("b8")) or al_eq(arr, sym("b16")))
    else:
        return (al_eq(arr, sym("b8")) or (al_eq(arr, sym("b16")) or (al_eq(arr, sym("h4")) or (al_eq(arr, sym("h8")) or (al_eq(arr, sym("s2")) or (al_eq(arr, sym("s4")) or al_eq(arr, sym("d2"))))))))

# Whether `idx` is a valid lane index of a 128-bit register for `ebits`-wide elements (compared directly against
# the last lane, so no product can wrap).
def xa_be_a64_chk_v_lane_p(ebits, idx):
    return ((al_bool((idx >= 0)) and al_bool((idx <= (lambda __xar_k: (15 if al_equal(__xar_k, 8) else (7 if al_equal(__xar_k, 16) else (3 if al_equal(__xar_k, 32) else (1 if al_equal(__xar_k, 64) else -1)))))(ebits)))) if al_truthy(xa_be_a64_chk_fx_p(idx)) else None)

# Detect negative `[x29 - k]` frame accesses or `sub x29` instructions (illegal in frameless leaves).
def xa_be_a64_chk_neg_fp_p(ins):
    if (not pairp(ins)):
        return None
    else:
        op = head(ins)
        return al_or((((al_bool((nth(3, ins) < 0)) if al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) else None) if al_equal(nth(2, ins), 29) else None) if (al_eq(op, sym("ldur-x")) or al_eq(op, sym("stur-x")) or al_eq(op, sym("ldur-w")) or al_eq(op, sym("stur-w")) or al_eq(op, sym("ldursw-x")) or al_eq(op, sym("ldur-h")) or al_eq(op, sym("stur-h")) or al_eq(op, sym("ldursh-x")) or al_eq(op, sym("ldur-b")) or al_eq(op, sym("stur-b")) or al_eq(op, sym("ldursb-x")) or al_eq(op, sym("ldur-d")) or al_eq(op, sym("stur-d")) or al_eq(op, sym("ldur-s")) or al_eq(op, sym("stur-s")) or al_eq(op, sym("ldur-q")) or al_eq(op, sym("stur-q"))) else None), lambda: ((al_eq(op, sym("sub-i")) or al_eq(op, sym("sub-i12"))) and al_equal(nth(2, ins), 29)))

# Scan an emitted AArch64 IR list for negative `x29` frame accesses to trigger 2-pass frameless retry.
def xa_be_a64_ir_uses_neg_fp_p(ir):
    if (ir is None):
        return None
    elif al_truthy(xa_be_a64_chk_neg_fp_p(head(ir))):
        return True
    else:
        return xa_be_a64_ir_uses_neg_fp_p(tail(ir))

# Track constant `movz`/`movk` values loaded into `x16` so the checker can verify the `[x29 - 8]` GC slot count.
def xa_be_a64_chk_update_x16(ins, cur_x16):
    op = (head(ins) if pairp(ins) else None)
    if (al_eq(op, sym("movz")) and al_equal(nth(1, ins), 16) and numberp(nth(2, ins)) and (not f64p(nth(2, ins))) and numberp(nth(3, ins)) and (not f64p(nth(3, ins)))):
        return (nth(2, ins) * (lambda __xar_k: (1 if al_equal(__xar_k, 0) else (65536 if al_equal(__xar_k, 1) else (4294967296 if al_equal(__xar_k, 2) else 281474976710656))))(nth(3, ins)))
    elif (al_eq(op, sym("movk")) and al_equal(nth(1, ins), 16) and numberp(cur_x16) and (not f64p(cur_x16)) and numberp(nth(2, ins)) and (not f64p(nth(2, ins))) and numberp(nth(3, ins)) and (not f64p(nth(3, ins)))):
        return (cur_x16 + (nth(2, ins) * (lambda __xar_k: (1 if al_equal(__xar_k, 0) else (65536 if al_equal(__xar_k, 1) else (4294967296 if al_equal(__xar_k, 2) else 281474976710656))))(nth(3, ins))))
    elif (al_eq(op, sym("movn")) and al_equal(nth(1, ins), 16)):
        return -1
    elif ((al_eq(op, sym("mov-rr")) or al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x")) or al_eq(op, sym("add-i")) or al_eq(op, sym("sub-i")) or al_eq(op, sym("add-r")) or al_eq(op, sym("sub-r")) or al_eq(op, sym("adr-lbl"))) and al_equal(nth(1, ins), 16)):
        return None
    else:
        return cur_x16

# Single-pass IR scanner verifying instruction legality, `[x28+504]` stack guard, `stp`/`mov x29, sp` order,
# counted `[x29-8]` header value, negative-fp accesses, and local label definitions/references.
def xa_be_a64_chk_scan_loop(xs, idx, has_guard, has_stp, has_movfp, x16_val, n_hdr, uses_neg_fp, defined_lbls, ref_lbls, errs):
    if (xs is None):
        return [has_guard, has_stp, has_movfp, n_hdr, defined_lbls, ref_lbls, errs, uses_neg_fp]
    else:
        ins = head(xs)
        op = (head(ins) if pairp(ins) else None)
        e1 = xa_be_a64_chk_one_inst(ins, idx, errs)
        hg1 = (has_guard if al_truthy(has_guard) else (pairp(tail(xs)) and (pairp(tail(tail(xs))) and (al_equal(ins, [sym("ldr-x"), 16, 28, 504]) and (al_equal(head(tail(xs)), [sym("cmp-sp"), 31, 16]) and al_equal(head(tail(tail(xs))), [sym("bcond"), "ls", "rt_sb_stack_err"]))))))
        hstp = (has_stp if al_truthy(has_stp) else al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2]))
        hmfp = (has_movfp if al_truthy(has_movfp) else (al_equal(ins, [sym("mov-rr"), 29, 31]) if al_truthy(has_stp) else None))
        unfp = (uses_neg_fp if al_truthy(uses_neg_fp) else xa_be_a64_chk_neg_fp_p(ins))
        nx16 = xa_be_a64_chk_update_x16(ins, x16_val)
        n1 = (x16_val if ((n_hdr is None) and al_equal(ins, [sym("stur-x"), 16, 29, -8]) and numberp(x16_val)) else n_hdr)
        dl1 = (map_put(defined_lbls, nth(1, ins), True) if al_eq(op, sym("lbl")) else defined_lbls)
        rl1 = (cons(nth(1, ins), ref_lbls) if (al_eq(op, sym("b")) or al_eq(op, sym("bl"))) else (cons(nth(2, ins), ref_lbls) if (al_eq(op, sym("bcond")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))) else (cons(nth(3, ins), ref_lbls) if (al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) else ref_lbls)))
        return xa_be_a64_chk_scan_loop(tail(xs), al_wrap((idx + 1)), hg1, hstp, hmfp, nx16, n1, unfp, dl1, rl1, e1)

# Verify that every numeric or `.La_*` local branch target referenced in the IR is defined.
def xa_be_a64_chk_local_refs(refs, defined_lbls, errs):
    if (refs is None):
        return errs
    else:
        lbl = head(refs)
        if ((numberp(lbl) or (stringp(lbl) and (al_len(lbl) >= 4) and al_equal(al_sub(lbl, 0, 4), ".La_"))) and (not (lbl in defined_lbls))):
            return xa_be_a64_chk_local_refs(tail(refs), defined_lbls, cons(("undefined local A64 label: " + str(lbl)), errs))
        else:
            return xa_be_a64_chk_local_refs(tail(refs), defined_lbls, errs)

# Run post-emission structural verification on a compiled AArch64 IR function.
def xa_be_a64_check_ir_opts(a64_ir_list, counted_p, n_gc_slots, noguard_p):
    if ((a64_ir_list is None) or (not pairp(head(a64_ir_list))) or (not al_eq(head(head(a64_ir_list)), sym("lbl")))):
        return cons(None, ["a64-ir-list must start with (lbl fn-lbl)"])
    else:
        sr = xa_be_a64_chk_scan_loop(a64_ir_list, 0, None, None, None, None, None, None, {}, None, None)
        has_guard = nth(0, sr)
        has_stp = nth(1, sr)
        has_movfp = nth(2, sr)
        n_hdr = nth(3, sr)
        def_lbls = nth(4, sr)
        ref_lbls = nth(5, sr)
        e0 = nth(6, sr)
        uses_neg_fp = nth(7, sr)
        e1 = (e0 if (al_truthy(noguard_p) or al_truthy(has_guard)) else cons("missing entry stack guard ([x28 + 504])", e0))
        e1b = (cons("frameless function accesses negative [x29 - k] frame offset", e1) if (al_truthy(uses_neg_fp) and (not (al_truthy(has_stp) and al_truthy(has_movfp)))) else e1)
        e2 = ((cons("counted frame missing stp x29,x30,[sp,#-16]!; mov x29,sp", e1b) if (not (al_truthy(has_stp) and al_truthy(has_movfp))) else (cons("counted frame [x29-8] header missing or smaller than n-gc-slots", e1b) if ((n_hdr is None) or (n_hdr < n_gc_slots)) else e1b)) if al_truthy(counted_p) else e1b)
        e3 = xa_be_a64_chk_local_refs(ref_lbls, def_lbls, e2)
        final_errs = reverse(e3)
        return cons(al_bool((final_errs is None)), final_errs)

# Run post-emission AArch64 IR verification with stack-guard checking enabled.
def xa_be_a64_check_ir(a64_ir_list, counted_p, n_gc_slots):
    return xa_be_a64_check_ir_opts(a64_ir_list, counted_p, n_gc_slots, None)

# Emit prologue, entry parameter setup, and lowered hot+cold blocks into one AArch64 IR list.
def xa_be_a64_blk_has_fp_get_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy((lambda op: (al_eq(op, sym("l.fp.get")) or al_equal(op, "l.fp.get")))(xa_air_inst_op(xa_air_v_inst_at(insts, i)))):
        return True
    else:
        return xa_be_a64_blk_has_fp_get_p(insts, al_wrap((i + 1)), n)

def xa_be_a64_fn_has_jtbl_or_fp_p(blks, i, n, has_sw, has_fp):
    if (i >= n):
        return cons(has_sw, has_fp)
    else:
        blk = xa_air_v_blk_at(blks, i)
        tm = xa_air_blk_term(blk)
        sw1 = (has_sw if al_truthy(has_sw) else (al_bool((not (tm is None))) and al_equal(str(xa_air_term_op(tm)), "switch")))
        insts = xa_air_blk_insts(blk)
        fp1 = (has_fp if al_truthy(has_fp) else xa_be_a64_blk_has_fp_get_p(insts, 0, xa_air_v_ninsts(insts)))
        return xa_be_a64_fn_has_jtbl_or_fp_p(blks, al_wrap((i + 1)), n, sw1, fp1)

def xa_be_a64_ins_fp_below_p(ins, limit):
    if (not pairp(ins)):
        return None
    else:
        op = head(ins)
        if (al_eq(op, sym("ldur-x")) or al_eq(op, sym("stur-x")) or al_eq(op, sym("ldur-w")) or al_eq(op, sym("stur-w")) or al_eq(op, sym("ldursw-x")) or al_eq(op, sym("ldur-h")) or al_eq(op, sym("stur-h")) or al_eq(op, sym("ldursh-x")) or al_eq(op, sym("ldur-b")) or al_eq(op, sym("stur-b")) or al_eq(op, sym("ldursb-x")) or al_eq(op, sym("ldur-d")) or al_eq(op, sym("stur-d")) or al_eq(op, sym("ldur-s")) or al_eq(op, sym("stur-s")) or al_eq(op, sym("ldur-q")) or al_eq(op, sym("stur-q"))):
            return ((al_bool((nth(3, ins) < limit)) if al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) else None) if al_equal(nth(2, ins), 29) else None)
        elif (al_eq(op, sym("stp-off")) or al_eq(op, sym("ldp-off"))):
            return ((al_bool((al_wrap((nth(4, ins) * 8)) < limit)) if al_truthy(xa_be_a64_chk_fx_p(nth(4, ins))) else None) if al_equal(nth(3, ins), 29) else None)
        elif al_eq(op, sym("sub-i")):
            return ((al_bool((al_wrap((0 - nth(3, ins))) < limit)) if al_truthy(xa_be_a64_chk_fx_p(nth(3, ins))) else None) if al_equal(nth(2, ins), 29) else None)
        elif (al_eq(op, sym("sub-i12")) or al_eq(op, sym("sub-r")) or al_eq(op, sym("add-r"))):
            return al_equal(nth(2, ins), 29)
        else:
            return None

def xa_be_a64_ir_uses_fp_below_p(ir, limit):
    if (ir is None):
        return None
    elif al_truthy(xa_be_a64_ins_fp_below_p(head(ir), limit)):
        return True
    else:
        return xa_be_a64_ir_uses_fp_below_p(tail(ir), limit)

def xa_be_a64_patch_prologue_sub_sp(xs, old_tot, new_tot, seen_fp, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_truthy(seen_fp) and al_eq(op, sym("sub-i")) and al_equal(nth(1, ins), 31) and al_equal(nth(2, ins), 31) and al_equal(nth(3, ins), old_tot)):
            if (new_tot > 0):
                return xa_rev_prepend(acc, cons([sym("sub-i"), 31, 31, new_tot], tail(xs)))
            else:
                return xa_rev_prepend(acc, tail(xs))
        elif (al_truthy(seen_fp) and al_eq(op, sym("lbl"))):
            return xa_rev_prepend(acc, xs)
        else:
            return xa_be_a64_patch_prologue_sub_sp(tail(xs), old_tot, new_tot, (seen_fp if al_truthy(seen_fp) else (al_eq(op, sym("mov-rr")) and (al_equal(nth(1, ins), 29) and al_equal(nth(2, ins), 31)))), cons(ins, acc))

def xa_be_a64_trim_frame(ir_list, fr):
    pos_prof = xa_be_a64_fr_pos_after_prof(fr)
    old_tot = xa_be_a64_fr_tot_below(fr)
    if (al_truthy(xa_be_a64_fr_frameless_p(fr)) or (xa_be_a64_fr_alloca_base(fr) < 0) or (pos_prof is None) or (old_tot > 4095)):
        return ir_list
    else:
        new_tot = xa_be_a64_align_up(pos_prof, 16)
        if ((new_tot >= 16) and (new_tot < old_tot) and (not al_truthy(xa_be_a64_ir_uses_fp_below_p(ir_list, al_wrap((0 - pos_prof)))))):
            return xa_be_a64_patch_prologue_sub_sp(ir_list, old_tot, new_tot, None, None)
        else:
            return ir_list

def xa_be_a64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, cmod1):
    fname = xa_air_fn_name(air_l_fn)
    fn_lbl = xa_be_a64_fn_lbl(fname, fn_lbl_map)
    fattrs = xa_air_fn_attrs(air_l_fn)
    noguard_p = xa_air_v_has_attr_p(fattrs, "noguard")
    entry_aliases = xa_be_a64_fn_entry_aliases(fattrs, None)
    ctx = [fn_lbl_map, data_map, loc_map, vmap, fr, ra_res, blk_lbl_map, bmap, use_cnt_m, bjoin_m]
    st0 = [None, None, cmod1]
    st1 = xa_be_a64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0)
    st2 = xa_be_a64_emit_entry_params(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st1)
    st3 = xa_be_a64_lower_blks_loop(emit_ord, air_l_fn, ctx, st2)
    ir_list = xa_append_fast(reverse(nth(0, st3)), reverse(nth(1, st3)))
    return cons(ir_list, nth(2, st3))

def xa_be_a64_emit_fn_body(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, emit_ord, cmod1):
    return xa_be_a64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, None, emit_ord, cmod1)

# Compile one AIR-L function to peephole-optimized AArch64 IR using a prebuilt RA target: MIR build,
# full or fast RA, optimistic frameless emission with automatic framed retry, and optional IR check.
def xa_be_a64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target):
    mir_res = xa_be_a64_build_mir(air_l_fn, target)
    mfn = nth(0, mir_res)
    vmap = nth(1, mir_res)
    bmap = nth(3, mir_res)
    clo_self_vids = nth(4, mir_res)
    ra_res = (xa_air_ra_allocate_fast_opts(mfn, target, check_p) if al_truthy(fast_ra_p) else xa_air_ra_allocate_opts(mfn, target, check_p))
    ra_chk = (xa_air_ra_check_result(mfn, target, ra_res) if al_truthy(check_p) else [True, None])
    if (nth(0, ra_chk) is None):
        return xa_air_err(("Post-RA check failed in " + (xa_air_fn_name(air_l_fn) + (": " + xa_be_a64_join_errs(nth(1, ra_chk))))))
    else:
        fname = xa_air_fn_name(air_l_fn)
        noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn), "noguard")
        blks = xa_air_fn_blocks(air_l_fn)
        nblks = xa_air_v_nblks(blks)
        bl_res = xa_be_a64_alloc_blk_lbls(0, nblks, {}, cmod)
        blk_lbl_map = head(bl_res)
        cmod1 = tail(bl_res)
        loc_map = xa_air_ra_res_loc_map(ra_res)
        use_cnt_m = xa_be_a64_count_fn_uses_blks(blks, 0, nblks, {})
        bjoin_m = xa_be_a64_build_bool_joins(blks, 0, nblks, use_cnt_m, {})
        emit_ord0 = xa_be_a64_partition_cold_order_ex(xa_air_ra_res_order(ra_res), blks, bjoin_m, None, None)
        emit_ord = head(xa_air_opt_loop_layout(emit_ord0, blks, bmap, None, None))
        fr0 = xa_be_a64_build_frame_opts(air_l_fn, mfn, ra_res, nth(2, mir_res), None)
        em0 = xa_be_a64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr0, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, cmod1)
        need_retry = (xa_be_a64_ir_uses_neg_fp_p(head(em0)) if al_truthy(xa_be_a64_fr_frameless_p(fr0)) else None)
        fr = (xa_be_a64_build_frame_opts(air_l_fn, mfn, ra_res, nth(2, mir_res), True) if al_truthy(need_retry) else fr0)
        em = (xa_be_a64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, fn_lbl_map, data_map, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, cmod1) if al_truthy(need_retry) else em0)
        sf = xa_be_a64_fn_has_jtbl_or_fp_p(blks, 0, nblks, None, None)
        safe_slot_min = (0 if al_truthy(tail(sf)) else (xa_be_a64_fr_tmp3(fr) if (xa_be_a64_fr_alloca_base(fr) < 0) else -1000000000))
        ir_peep = xa_be_a64_peephole_ex(head(em), safe_slot_min, head(sf))
        ir_list = xa_be_a64_trim_frame(ir_peep, fr)
        new_cmod = tail(em)
        n_vregs = al_len(xa_air_ra_mfn_vregs(mfn))
        n_gc_slots = xa_be_a64_fr_n_tot(fr)
        tot_bytes = xa_be_a64_fr_tot_below(fr)
        chk = (xa_be_a64_check_ir_opts(ir_list, xa_be_a64_fr_counted_p(fr), n_gc_slots, noguard_p) if al_truthy(check_p) else cons(True, None))
        if (head(chk) is None):
            return xa_air_err(("Post-emission A64 IR check failed in " + (fname + (": " + xa_be_a64_join_errs(tail(chk))))))
        else:
            return xa_air_ok([ir_list, new_cmod, [n_vregs, n_gc_slots, tot_bytes, xa_air_ra_res_mode(ra_res)]])

# Compile one AIR-L function to peephole-optimized AArch64 IR using a fresh AArch64 RA target.
def xa_be_a64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p):
    return xa_be_a64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64())

# Compile one AIR-L function to AArch64 IR with post-RA and post-emission checks enabled.
def xa_be_a64_compile_fn(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p):
    return xa_be_a64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, True)

# Build a lookup map from AIR module `(data name kind payload)` declarations.
def xa_be_a64_build_data_map_loop(entries, dm):
    if (entries is None):
        return dm
    else:
        d = head(entries)
        return xa_be_a64_build_data_map_loop(tail(entries), map_put(dm, str(nth(0, d)), [str(nth(1, d)), nth(2, d)]))

# Compile a list of AIR-L functions sequentially with a hoisted RA target while threading `cmod`.
def xa_be_a64_compile_mod_loop_with_tgt(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, acc):
    if (funcs is None):
        return xa_air_ok([reverse(acc), cmod])
    else:
        res = xa_be_a64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target)
        if al_truthy(xa_air_err_p(res)):
            return res
        else:
            payload = tail(res)
            fn_ir = nth(0, payload)
            cmod1 = nth(1, payload)
            return xa_be_a64_compile_mod_loop_with_tgt(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, cons(fn_ir, acc))

# Compile a list of AIR-L functions sequentially while hoisting the AArch64 RA target once.
def xa_be_a64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, acc):
    return xa_be_a64_compile_mod_loop_with_tgt(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64(), acc)

# Compile a module's functions sequentially with post-RA and post-emission checks enabled.
def xa_be_a64_compile_mod_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, acc):
    return xa_be_a64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, True, acc)

# Fork a clean per-worker `cmod` with a disjoint label-id base and empty local intern logs for parallel compilation.
def xa_be_a64_cmod_chunk_init(mod, base_id):
    v = tail(tail(tail(mod)))
    nv = map_put(map_put(map_put(map_put(map_put(map_put(v, 5, None), 7, None), 9, None), 11, None), 12, None), 13, None)
    return cons(None, cons(None, cons(base_id, nv)))

# Write merged symbol/string/bigint/quote/data intern tables and advanced id counter back into `cmod`.
def xa_be_a64_cmod_merge_final(mod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data):
    v = tail(tail(tail(mod)))
    v1 = map_put(map_put(map_put(map_put(v, 6, syms), 7, symord), 8, strs), 9, strord)
    v2 = map_put(map_put(map_put(map_put(v1, 10, bigs), 11, bigord), 12, quos), 13, data)
    return cons(None, cons(None, cons(new_id, map_put(v2, 5, None))))

# Split the first `k` items off a work list to partition functions across parallel compiler workers.
def xa_be_a64_par_take_drop(xs, k, acc):
    if ((k <= 0) or (xs is None)):
        return cons(reverse(acc), xs)
    else:
        return xa_be_a64_par_take_drop(tail(xs), (k - 1), cons(head(xs), acc))

# Merge a worker's newly interned symbol, string, or bigint entries into the master lookup map.
def xa_be_a64_par_merge_intern(ord, tbl):
    if (ord is None):
        return tbl
    else:
        it = head(ord)
        t0 = ({} if (tbl is None) else tbl)
        if (not (tail(it) in t0)):
            return xa_be_a64_par_merge_intern(tail(ord), map_put(t0, tail(it), head(it)))
        else:
            return xa_be_a64_par_merge_intern(tail(ord), t0)

# Partition a function list into `nworkers` balanced worker tasks with disjoint `cmod` id ranges.
def xa_be_a64_par_split_tasks(funcs, k, nworkers, q, r, id0, id_step, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ck = (q + (1 if (k < r) else 0))
        pr = xa_be_a64_par_take_drop(funcs, ck, None)
        task = [(id0 + ((k + 1) * id_step)), head(pr), cmod, fn_lbl_map, data_map, fast_ra_p, check_p]
        return xa_be_a64_par_split_tasks(tail(pr), (k + 1), nworkers, q, r, id0, id_step, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, cons(task, acc))

# Worker entry point compiling one chunk of AIR-L functions to AArch64 IR lists.
def xa_be_a64_par_compile_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    cmod = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    fast_ra_p = nth(5, task)
    check_p = nth(6, task)
    m0 = xa_be_a64_cmod_chunk_init(cmod, base_id)
    return xa_be_a64_compile_mod_loop_opts(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, check_p, None)

# Merge parallel worker IR lists and intern tables back into deterministic order.
def xa_be_a64_par_merge_res(res_vec, idx, nchunks, cmod, new_id, irs_rev, syms, symord, strs, strord, bigs, bigord, quos, data):
    if (idx >= nchunks):
        return xa_air_ok([reverse(irs_rev), xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data)])
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            pl = tail(cr)
            cirs = nth(0, pl)
            cm = nth(1, pl)
            csymord = xa_cmod_xcmsymord(cm)
            cstrord = xa_cmod_xcmstrord(cm)
            cbigord = xa_cmod_xcmbigord(cm)
            cquos = xa_cmod_xcmquos(cm)
            cdata = xa_cmod_xcmdata(cm)
            return xa_be_a64_par_merge_res(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, xa_rev_prepend(cirs, irs_rev), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))

# Compile an AIR-L function list using 8 parallel `pmap-vec` workers when `nfuncs >= 32`, else sequentially.
def xa_be_a64_compile_mod_par(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p):
    nfuncs = xa_list_len(funcs)
    if (nfuncs < 32):
        return xa_be_a64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, None)
    else:
        nworkers = 8
        q = al_div(nfuncs, nworkers)
        r = (nfuncs % nworkers)
        id0 = xa_cmod_xcmid(cmod)
        id_step = 10000000
        tasks = xa_be_a64_par_split_tasks(funcs, 0, nworkers, q, r, id0, id_step, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, None)
        res_vec = pmap_vec(xa_be_a64_par_compile_chunk, tasks)
        new_id = (id0 + ((nworkers + 1) * id_step))
        return xa_be_a64_par_merge_res(res_vec, 0, nworkers, cmod, new_id, None, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod))

# Compile and immediately stream-assemble functions into one packed `i64-vec` code chunk to bound peak memory.
def xa_be_a64_compile_fns_packed_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sst):
    if (funcs is None):
        return xa_air_ok([xa_be_a64_stream_finish_chunk(sst), cmod])
    else:
        res = xa_be_a64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target)
        if al_truthy(xa_air_err_p(res)):
            return res
        else:
            payload = tail(res)
            fn_ir = nth(0, payload)
            cmod1 = nth(1, payload)
            sst1 = xa_be_a64_stream_add_fn_ir(fn_ir, 0, sst)
            return xa_be_a64_compile_fns_packed_loop(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, sst1)

# Worker entry point compiling and stream-assembling a chunk of functions into a packed code chunk.
def xa_be_a64_par_compile_packed_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    cmod = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    fast_ra_p = nth(5, task)
    check_p = nth(6, task)
    m0 = xa_be_a64_cmod_chunk_init(cmod, base_id)
    return xa_be_a64_compile_fns_packed_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, check_p, xa_air_ra_target_a64(), xa_be_a64_stream_new(0, None))

# Merge parallel-assembled packed code chunks and intern tables in deterministic worker order.
def xa_be_a64_par_merge_packed_res(res_vec, idx, nchunks, cmod, new_id, chunks_rev, syms, symord, strs, strord, bigs, bigord, quos, data):
    if (idx >= nchunks):
        return xa_air_ok([reverse(chunks_rev), xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data)])
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            pl = tail(cr)
            ch = nth(0, pl)
            cm = nth(1, pl)
            csymord = xa_cmod_xcmsymord(cm)
            cstrord = xa_cmod_xcmstrord(cm)
            cbigord = xa_cmod_xcmbigord(cm)
            cquos = xa_cmod_xcmquos(cm)
            cdata = xa_cmod_xcmdata(cm)
            return xa_be_a64_par_merge_packed_res(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, cons(ch, chunks_rev), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))

# Compile and stream-assemble a module into packed code chunks using 8 parallel workers for `nfuncs >= 32`.
def xa_be_a64_compile_mod_packed_par(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p):
    nfuncs = xa_list_len(funcs)
    if (nfuncs < 32):
        r = xa_be_a64_compile_fns_packed_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_a64(), xa_be_a64_stream_new(0, None))
        if al_truthy(xa_air_err_p(r)):
            return r
        else:
            return xa_air_ok([[nth(0, tail(r))], nth(1, tail(r))])
    else:
        nworkers = 8
        q = al_div(nfuncs, nworkers)
        r = (nfuncs % nworkers)
        id0 = xa_cmod_xcmid(cmod)
        id_step = 10000000
        tasks = xa_be_a64_par_split_tasks(funcs, 0, nworkers, q, r, id0, id_step, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, None)
        res_vec = pmap_vec(xa_be_a64_par_compile_packed_chunk, tasks)
        new_id = (id0 + ((nworkers + 1) * id_step))
        return xa_be_a64_par_merge_packed_res(res_vec, 0, nworkers, cmod, new_id, None, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod))

# Partition top-level AST definitions into 8 parallel tasks with disjoint label-id and data-id ranges
# for the fused AST -> AIR-H -> AIR-L -> AArch64 packed pipeline (`prof` rides along for `--profile`).
def xa_be_a64_split_fused_chunks_loop(items, k, nworkers, q, r, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ck = (q + (1 if (k < r) else 0))
        pr = xa_be_a64_par_take_drop(items, ck, None)
        task = [k, (id0 + ((k + 1) * 10000000)), ((k + 1) * 1000000), head(pr), cmodp, fn_sigs, fn_lbl_map0, top_fn, prof]
        return xa_be_a64_split_fused_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, cons(task, acc))

# Deduplicate string runtime references incrementally into `(seen . acc)` while streaming fused chunks.
def xa_be_a64_dedup_refs_loop(xs, seen, acc):
    if (xs is None):
        return cons(seen, acc)
    else:
        x = head(xs)
        if (stringp(x) and (not (x in seen))):
            return xa_be_a64_dedup_refs_loop(tail(xs), map_put(seen, x, True), cons(x, acc))
        else:
            return xa_be_a64_dedup_refs_loop(tail(xs), seen, acc)

# Run per-function AIR-H opt, H2L lowering, AIR-L opt, optional `--profile` fid tagging, incremental ref/bclo/JIT
# scanning, AArch64 codegen, and streaming assembly in one fused pass without retaining lowered AIR-L functions.
def xa_be_a64_par_fused_chunk_loop(hfuncs, data_kinds, funs, top_fn, prof, fn_lbl_map, data_map, bclo_tbl, mod, sst, target, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc):
    if (hfuncs is None):
        return [mod, sst, jit_p, bclo_seen, bclo_acc, rt_acc]
    else:
        afn1 = xa_air_opt_h_fn(head(hfuncs))
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        afn4 = (afn3 if (prof is None) else xa_air_attach_prof_fid_one(afn3, funs, top_fn))
        blks = xa_air_fn_blocks(afn4)
        nb = xa_air_v_nblks(blks)
        fn_refs = (None if al_truthy(jit_p) else xa_air_rt_shake_scan_blks(blks, 0, nb, None))
        br = (cons(bclo_seen, bclo_acc) if al_truthy(jit_p) else xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc))
        nb_seen = head(br)
        nb_acc = tail(br)
        jit1 = (jit_p if al_truthy(jit_p) else al_or(xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn4)), lambda: al_or(xa_air_rt_any_jit_ref_p(fn_refs), lambda: (xa_air_rt_any_jit_ref_p(nb_acc) if (not al_eq(nb_acc, bclo_acc)) else None))))
        rr = (cons(rt_seen, rt_acc) if al_truthy(jit1) else xa_be_a64_dedup_refs_loop(fn_refs, rt_seen, rt_acc))
        res = xa_be_a64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod, None, None, target)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            fn_ir = nth(0, payload)
            new_mod = nth(1, payload)
            nsst = xa_be_a64_stream_add_fn_ir(fn_ir, 0, sst)
            return xa_be_a64_par_fused_chunk_loop(tail(hfuncs), data_kinds, funs, top_fn, prof, fn_lbl_map, data_map, bclo_tbl, xa_be_a64_cmod_reset_code(new_mod), nsst, target, jit1, nb_seen, nb_acc, head(rr), tail(rr))

# Worker entry point for large programs (>=64 defs): lowers AST defs through AIR to a packed AArch64 chunk
# and streams runtime shaker references, builtin closure refs, and JIT usage flags incrementally.
def xa_be_a64_par_fused_chunk(task):
    k = nth(0, task)
    base_id = nth(1, task)
    base_did = nth(2, task)
    chunk_defs = nth(3, task)
    cmodp = nth(4, task)
    fn_sigs = nth(5, task)
    fn_lbl_map0 = nth(6, task)
    top_fn = nth(7, task)
    prof = nth(8, task)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, True, None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_map = xa_air_build_data_map_loop(chunk_data, {})
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        objpfx = ("_c" + (str(k) + "_"))
        fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs, fn_lbl_map0, objpfx, 0)
        m0a = xa_be_a64_cmod_chunk_init(cmodp, base_id)
        m0 = xa_be_a64_cmod_set_data(m0a, xa_air_emit_lam_clos_loop(hfuncs, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a)))
        bclo_tbl = xa_air_rt_bclo_table()
        target = xa_air_ra_target_a64()
        res = xa_be_a64_par_fused_chunk_loop(hfuncs, data_kinds, xa_cmod_xcmfuns(m0), top_fn, prof, fn_lbl_map, data_map, bclo_tbl, m0, xa_be_a64_stream_new(0, None), target, None, {}, None, {}, None)
        mf = nth(0, res)
        csst = nth(1, res)
        jit0 = nth(2, res)
        bseen0 = nth(3, res)
        bacc0 = nth(4, res)
        rt_refs = nth(5, res)
        chunk = xa_be_a64_stream_finish_chunk(csst)
        b1 = (cons(bseen0, bacc0) if al_truthy(jit0) else xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0))
        b2 = (b1 if al_truthy(jit0) else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, head(b1), tail(b1)))
        b3 = (b2 if al_truthy(jit0) else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2)))
        bclo_refs = (None if al_truthy(jit0) else reverse(tail(b3)))
        uses_jit_p = (jit0 if al_truthy(jit0) else xa_air_rt_any_jit_ref_p(bclo_refs))
        u_refs = (None if al_truthy(uses_jit_p) else rt_refs)
        return xa_air_ok([chunk, mf, u_refs, bclo_refs, uses_jit_p])

# Merge results of fused parallel workers (packed chunks, cmod interns, runtime refs, bclo refs, JIT flag).
def xa_be_a64_par_merge_fused_res(res_vec, idx, nchunks, cmod, new_id, chunks_rev, urefs_rev, bclo_refs, uses_jit_p, syms, symord, strs, strord, bigs, bigord, quos, data):
    if (idx >= nchunks):
        return xa_air_ok([reverse(chunks_rev), xa_be_a64_cmod_merge_final(cmod, new_id, syms, symord, strs, strord, bigs, bigord, quos, data), reverse(urefs_rev), bclo_refs, uses_jit_p])
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            pl = tail(cr)
            ch = nth(0, pl)
            cm = nth(1, pl)
            curefs = nth(2, pl)
            cbclos = nth(3, pl)
            cjit = nth(4, pl)
            csymord = xa_cmod_xcmsymord(cm)
            cstrord = xa_cmod_xcmstrord(cm)
            cbigord = xa_cmod_xcmbigord(cm)
            cquos = xa_cmod_xcmquos(cm)
            cdata = xa_cmod_xcmdata(cm)
            return xa_be_a64_par_merge_fused_res(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, cons(ch, chunks_rev), xa_rev_prepend(curefs, urefs_rev), xa_be_a64_merge_bclos(bclo_refs, cbclos), (uses_jit_p if al_truthy(uses_jit_p) else cjit), xa_be_a64_par_merge_intern(csymord, syms), xa_append_fast(csymord, symord), xa_be_a64_par_merge_intern(cstrord, strs), xa_append_fast(cstrord, strord), xa_be_a64_par_merge_intern(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(cquos, quos), xa_append_fast(cdata, data))

# Verify and parallel-compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
def xa_be_a64_compile_mod_par_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, verify_p, check_p):
    vres = (xa_air_verify_mod_opts(air_l_mod, allow_priv_p) if al_truthy(verify_p) else [True, None])
    if (nth(0, vres) is None):
        return xa_air_err(("AIR module verification failed: " + xa_be_a64_join_errs(nth(1, vres))))
    else:
        dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(air_l_mod), {})
        return xa_be_a64_compile_mod_par(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p)

# Verify and sequentially compile an AIR-L module to AArch64 IR lists with explicit privilege/check flags.
def xa_be_a64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, verify_p, check_p):
    vres = (xa_air_verify_mod_opts(air_l_mod, allow_priv_p) if al_truthy(verify_p) else [True, None])
    if (nth(0, vres) is None):
        return xa_air_err(("AIR module verification failed: " + xa_be_a64_join_errs(nth(1, vres))))
    else:
        dm = xa_be_a64_build_data_map_loop(xa_air_mod_data(air_l_mod), {})
        return xa_be_a64_compile_mod_loop_opts(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p, None)

# Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
def xa_be_a64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p):
    return xa_be_a64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, True, True)

# Public entry point to verify and compile a standard AIR-L module to AArch64 IR lists.
def xa_be_a64_compile_mod(air_l_mod, fn_lbl_map, cmod, fast_ra_p):
    return xa_be_a64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, None)

# Update cmod :data slot (index 16) cleanly without forward macro xa-cmod-upd
def xa_be_a64_cmod_set_data(mod, dacc):
    v = tail(tail(tail(mod)))
    return xa_cmod_with_v(mod, map_put(v, 13, dacc))

# Clear hot/cold code accumulators on `cmod` while keeping interned symbols, strings, quotes, and data.
def xa_be_a64_cmod_reset_code(mod):
    return cons(None, cons(None, tail(tail(mod))))

# Convert x86 assembler data ops (0, 46..51) or AArch64 forms into AArch64 data forms
def xa_be_a64_x86data_to_a64_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        f = head(xs)
        op = (head(f) if pairp(f) else None)
        nf = ((lambda __xar_k: ([sym("lbl"), nth(1, f)] if al_equal(__xar_k, 0) else ([sym("u64"), nth(1, f)] if al_equal(__xar_k, 46) else ([sym("addr"), nth(1, f)] if al_equal(__xar_k, 47) else ([sym("bytes"), nth(1, f)] if al_equal(__xar_k, 48) else ([sym("zeros"), nth(1, f)] if al_equal(__xar_k, 49) else ([sym("align8")] if al_equal(__xar_k, 50) else ([sym("align16")] if al_equal(__xar_k, 51) else raise_err(("Unsupported x86 data opcode for A64: " + str(op)))))))))))(op) if numberp(op) else f)
        return xa_be_a64_x86data_to_a64_loop(tail(xs), cons(nf, acc))

# Concatenate a list of IR instruction lists in reverse accumulator order.
def xa_be_a64_flatten_irs(irs, acc):
    if (irs is None):
        return acc
    else:
        return xa_be_a64_flatten_irs(tail(irs), xa_rev_prepend(head(irs), acc))

# Build static AArch64 data forms for an Alien heap-formatted string object (header + len + bytes + 8B pad).
def xa_be_a64_rt_str_data(lbl, s):
    n = al_len(s)
    aligned = xa_be_a64_align_up((17 + n), 8)
    hdr = (16 + (aligned * 256))
    pad = (aligned - (16 + n))
    return [[sym("lbl"), lbl], [sym("u64"), hdr], [sym("u64"), n], [sym("bytes"), s], [sym("zeros"), pad]]

# Build static AArch64 data forms for an 8B-aligned NUL-terminated C string.
def xa_be_a64_rt_cstr_data(lbl, s):
    n = al_len(s)
    pad = al_wrap((xa_be_a64_align_up((n + 1), 8) - n))
    return [[sym("lbl"), lbl], [sym("bytes"), s], [sym("zeros"), pad]]

# Emit static 40-byte builtin closure structs (header 10272, fn addr, arity, 0 env, nil) for referenced builtins.
def xa_be_a64_rt_bclo_data_loop(refs, bclo_tbl, seen, acc):
    if (refs is None):
        return reverse(acc)
    else:
        clbl = head(refs)
        if (clbl in seen):
            return xa_be_a64_rt_bclo_data_loop(tail(refs), bclo_tbl, seen, acc)
        else:
            info = bclo_tbl.get(clbl)
            if (info is None):
                return xa_be_a64_rt_bclo_data_loop(tail(refs), bclo_tbl, map_put(seen, clbl, True), acc)
            else:
                flbl = nth(0, info)
                arity = nth(1, info)
                acc1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: cons([sym("u64"), 7], __th_7))(cons([sym("u64"), 0], __th_6)))(cons([sym("u64"), arity], __th_5)))(cons([sym("addr"), flbl], __th_4)))(cons([sym("u64"), 10272], __th_3)))(cons([sym("lbl"), clbl], __th_2)))(cons([sym("align8")], __th_1)))(acc)
                return xa_be_a64_rt_bclo_data_loop(tail(refs), bclo_tbl, map_put(seen, clbl, True), acc1)

# Emit static runtime error messages, CLI flag strings, and benchmark/GC-stats formatting labels.
def xa_be_a64_rt_data_strs():
    return reverse(xa_be_a64_flatten_irs([xa_be_a64_rt_str_data("a64_d_msg_bad_try", "xa-try expects a 0-arg closure\n"), xa_be_a64_rt_str_data("a64_d_msg_sb_try", "xa-try is not available inside a sandbox"), xa_be_a64_rt_str_data("a64_d_msg_bad_ret", "return-val outside catch-return\n"), xa_be_a64_rt_cstr_data("a64_fl_sbworker", "--sandbox-worker"), xa_be_a64_rt_cstr_data("a64_fl_gcsize", "--gc-size"), xa_be_a64_rt_cstr_data("a64_fl_gcthresh", "--gc-thresh"), xa_be_a64_rt_cstr_data("a64_fl_call", "--call"), xa_be_a64_rt_cstr_data("a64_fl_arg", "--arg"), xa_be_a64_rt_cstr_data("a64_fl_intarg", "--int-arg"), xa_be_a64_rt_cstr_data("a64_fl_args", "--args"), xa_be_a64_rt_cstr_data("a64_fl_filearg", "--file-arg"), xa_be_a64_rt_cstr_data("a64_fl_filearg2", "--file-arg2"), xa_be_a64_rt_cstr_data("a64_fl_alnfilearg", "--aln-file-arg"), xa_be_a64_rt_cstr_data("a64_fl_alnmanifest", "--aln-manifest"), xa_be_a64_rt_cstr_data("a64_fl_out", "--out"), xa_be_a64_rt_cstr_data("a64_fl_outelf", "--out-elf"), xa_be_a64_rt_cstr_data("a64_fl_outelfhex", "--out-elf-hex"), xa_be_a64_rt_cstr_data("a64_fl_jitaln", "--jit-aln"), xa_be_a64_rt_cstr_data("a64_fl_bench", "--bench"), xa_be_a64_rt_cstr_data("a64_fl_gcstats", "--gc-stats"), xa_be_a64_rt_cstr_data("a64_fl_raw", "--raw"), xa_be_a64_rt_cstr_data("a64_fl_fmtprog", "--format-program"), xa_be_a64_rt_cstr_data("a64_fl_profile", "--profile"), xa_be_a64_rt_cstr_data("a64_fl_profjson", "--profile-json"), xa_be_a64_rt_cstr_data("a64_fl_compd", "--compile-daemon"), xa_be_a64_rt_cstr_data("a64_fl_rinit", "--repl-init"), xa_be_a64_rt_cstr_data("a64_fl_rstep", "--repl-step"), xa_be_a64_rt_cstr_data("a64_fl_rreply", "--repl-reply"), xa_be_a64_rt_cstr_data("a64_fl_tsep", "--turn-sep"), xa_be_a64_rt_cstr_data("a64_fl_sfile", "--script-file"), xa_be_a64_rt_cstr_data("a64_fl_dashdash", "--"), xa_be_a64_rt_cstr_data("a64_cstr_xa_cli_main", "xa-cli-main"), xa_be_a64_rt_cstr_data("a64_msg_bench_pfx", "BENCH_MS="), xa_be_a64_rt_cstr_data("a64_msg_gccoll_pfx", "GC_COLLECTIONS="), xa_be_a64_rt_cstr_data("a64_msg_gc_minor", " MINOR="), xa_be_a64_rt_cstr_data("a64_msg_gc_major", " MAJOR="), xa_be_a64_rt_cstr_data("a64_msg_gc_alloc", " ALLOC_BYTES="), xa_be_a64_rt_cstr_data("a64_msg_gc_live", " LIVE_BYTES="), xa_be_a64_rt_cstr_data("a64_msg_gc_wswept", " WEAK_SWEPT="), xa_be_a64_rt_cstr_data("a64_msg_dot", "."), xa_be_a64_rt_cstr_data("a64_msg_nl", "\n"), xa_be_a64_rt_cstr_data("a64_msg_bad_call", "Unknown --call function\n"), xa_be_a64_rt_cstr_data("a64_msg_bad_cli", "Invalid CLI option\n")], None))

# Emit the core RW runtime data layout: GC-scanned static root slots (`rt_static_roots_start..end`),
# symbol/actor/peer/unix-fd tables, thread-pool state, and CLI option globals.
def xa_be_a64_rt_data_globals_base():
    return [[sym("align8")], [sym("lbl"), "a64_static_roots_start"], [sym("lbl"), "rt_static_roots_start"], [sym("lbl"), "rt_val_t"], [sym("u64"), 7], [sym("lbl"), "rt_user_cli_list"], [sym("u64"), 7], [sym("lbl"), "rt_cli_call_args"], [sym("u64"), 7], [sym("lbl"), "rt_static_roots_end"], [sym("lbl"), "rt_cli_argc"], [sym("u64"), 0], [sym("lbl"), "rt_cli_argv"], [sym("u64"), 0], [sym("lbl"), "rt_cli_envp"], [sym("u64"), 0], [sym("lbl"), "rt_main_stk_limit"], [sym("u64"), 0], [sym("lbl"), "rt_nur_rsv_base"], [sym("u64"), 0], [sym("lbl"), "rt_nur_rsv_end"], [sym("u64"), 0], [sym("lbl"), "rt_const_frozen"], [sym("u64"), 0], [sym("lbl"), "rt_perm_lock"], [sym("u64"), 0], [sym("lbl"), "rt_perm_ptr"], [sym("u64"), 0], [sym("lbl"), "rt_perm_end"], [sym("u64"), 0], [sym("lbl"), "rt_sym_lock"], [sym("u64"), 0], [sym("lbl"), "rt_sym_buckets"], [sym("u64"), 0], [sym("lbl"), "rt_hash_seed"], [sym("u64"), 0], [sym("lbl"), "rt_semi_size"], [sym("u64"), 33554432], [sym("lbl"), "rt_multicore_active"], [sym("u64"), 0], [sym("lbl"), "rt_weak_swept"], [sym("u64"), 0], [sym("lbl"), "rt_node_id"], [sym("u64"), 0], [sym("lbl"), "rt_next_local_id"], [sym("u64"), 2], [sym("lbl"), "rt_actor_lock"], [sym("u64"), 0], [sym("lbl"), "rt_actor_buckets"], [sym("zeros"), 8192], [sym("lbl"), "rt_mon_fl_lock"], [sym("u64"), 0], [sym("lbl"), "rt_mon_freelist"], [sym("u64"), 0], [sym("lbl"), "rt_msg_slab_lock"], [sym("u64"), 0], [sym("lbl"), "rt_msg_slab_head"], [sym("u64"), 0], [sym("lbl"), "rt_msg_slab_cnt"], [sym("u64"), 0], [sym("lbl"), "rt_xf_blk_lock"], [sym("u64"), 0], [sym("lbl"), "rt_xf_blk_head"], [sym("zeros"), 40], [sym("lbl"), "rt_xf_blk_cnt"], [sym("zeros"), 40], [sym("lbl"), "rt_dead_thr_lock"], [sym("u64"), 0], [sym("lbl"), "rt_dead_thr_head"], [sym("u64"), 0], [sym("lbl"), "rt_pool_lock"], [sym("u64"), 0], [sym("lbl"), "rt_pool_inited"], [sym("u64"), 0], [sym("lbl"), "rt_pool_nworkers"], [sym("u64"), 0], [sym("lbl"), "rt_pool_wake_seq"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l0_lock"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l0_job"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l0_gen"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l0_done"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l0_scratch"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l0_inline_job"], [sym("zeros"), 2112], [sym("lbl"), "rt_pool_l1_lock"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l1_job"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l1_done"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l1_helpers"], [sym("u64"), 0], [sym("lbl"), "rt_pool_l1_inline_job"], [sym("zeros"), 320], [sym("lbl"), "rt_pool_fut_lock"], [sym("u64"), 0], [sym("lbl"), "rt_pool_fut_ring"], [sym("u64"), 0], [sym("lbl"), "rt_pool_fut_head"], [sym("u64"), 0], [sym("lbl"), "rt_pool_fut_tail"], [sym("u64"), 0], [sym("lbl"), "rt_peer_lock"], [sym("u64"), 0], [sym("lbl"), "rt_peer_buckets"], [sym("zeros"), 2048], [sym("lbl"), "rt_listen_fd"], [sym("u64"), -1], [sym("lbl"), "rt_listen_port"], [sym("u64"), 0], [sym("lbl"), "rt_tcp_conn_cnt"], [sym("u64"), 0], [sym("lbl"), "rt_remote_pend"], [sym("u64"), 0], [sym("lbl"), "rt_cpend_next"], [sym("u64"), 0], [sym("lbl"), "rt_conn_pend"], [sym("zeros"), 2048], [sym("lbl"), "rt_hs_next"], [sym("u64"), 0], [sym("lbl"), "rt_hs_slots"], [sym("zeros"), 256], [sym("lbl"), "rt_ux_fd_lock"], [sym("u64"), 0], [sym("lbl"), "rt_ux_fd_generation"], [sym("u64"), 0], [sym("lbl"), "rt_unix_fd_tab"], [sym("zeros"), 32768], [sym("lbl"), "rt_proc_lock"], [sym("u64"), 0], [sym("lbl"), "rt_proc_generation"], [sym("u64"), 0], [sym("lbl"), "rt_rl_stdin_poison"], [sym("u64"), 0], [sym("lbl"), "rt_proc_tab"], [sym("zeros"), 2048], [sym("lbl"), "rt_opt_sbworker"], [sym("u64"), 0], [sym("lbl"), "a64_opt_call_cstr"], [sym("u64"), 0], [sym("lbl"), "a64_opt_out_cstr"], [sym("u64"), 0], [sym("lbl"), "a64_opt_outelf_cstr"], [sym("u64"), 0], [sym("lbl"), "a64_opt_outelfhex_cstr"], [sym("u64"), 0], [sym("lbl"), "a64_opt_jit_cstr"], [sym("u64"), 0], [sym("lbl"), "a64_opt_bench"], [sym("u64"), 0], [sym("lbl"), "a64_opt_gcstats"], [sym("u64"), 0], [sym("lbl"), "a64_opt_raw"], [sym("u64"), 0], [sym("lbl"), "a64_opt_fmtprog"], [sym("u64"), 0], [sym("lbl"), "a64_opt_profile"], [sym("u64"), 0], [sym("lbl"), "a64_opt_profjson"], [sym("u64"), 0], [sym("lbl"), "a64_opt_compd"], [sym("u64"), 0], [sym("lbl"), "a64_opt_rinit"], [sym("u64"), 0], [sym("lbl"), "a64_opt_rstep"], [sym("u64"), 0], [sym("lbl"), "a64_opt_rreply"], [sym("u64"), 0], [sym("lbl"), "a64_opt_tsep"], [sym("u64"), 0], [sym("lbl"), "a64_opt_sfile"], [sym("u64"), 0], [sym("lbl"), "a64_bench_t0"], [sym("zeros"), 16], [sym("lbl"), "a64_bench_t1"], [sym("zeros"), 16], [sym("lbl"), "rt_has_avx2_fma"], [sym("u64"), 1], [sym("lbl"), "rt_has_sha_ni"], [sym("u64"), 0]]

# Emit core runtime globals followed by an empty `rt_jit_symtab` terminator.
def xa_be_a64_rt_data_globals():
    return xa_append_fast(xa_be_a64_rt_data_globals_base(), [[sym("lbl"), "rt_jit_symtab"], [sym("u64"), 0], [sym("u64"), 0]])

# Emit NUL-terminated C string names for every exported symbol in `rt_jit_symtab`.
def xa_be_a64_rt_jsym_strs_loop(syms, idx, acc):
    if (syms is None):
        return acc
    else:
        cstr = xa_be_a64_rt_cstr_data((".La_jsym_" + str(idx)), head(syms))
        return xa_be_a64_rt_jsym_strs_loop(tail(syms), al_wrap((idx + 1)), xa_rev_prepend(cstr, acc))

# Emit `(name-ptr, symbol-addr)` pairs terminated by `(0, 0)` for the in-process AArch64 JIT symbol table.
def xa_be_a64_rt_jsym_ents_loop(syms, idx, acc):
    if (syms is None):
        return reverse(cons([sym("u64"), 0], cons([sym("u64"), 0], acc)))
    else:
        clbl = (".La_jsym_" + str(idx))
        return xa_be_a64_rt_jsym_ents_loop(tail(syms), al_wrap((idx + 1)), cons([sym("addr"), head(syms)], cons([sym("addr"), clbl], acc)))

# Build the complete `rt_jit_symtab` data section prefixed with the `__xa_arch_a64` architecture sentinel.
def xa_be_a64_rt_jit_symtab_data(syms):
    s0 = xa_rev_prepend(xa_be_a64_rt_cstr_data(".La_jsym_arch", "__xa_arch_a64"), None)
    s1 = reverse(xa_be_a64_rt_jsym_strs_loop(syms, 0, s0))
    hdr = [[sym("align8")], [sym("lbl"), "rt_jit_symtab"], [sym("addr"), ".La_jsym_arch"], [sym("u64"), 1]]
    ents = xa_be_a64_rt_jsym_ents_loop(syms, 0, None)
    return xa_append_fast(s1, xa_append_fast(hdr, ents))

# Assemble all static runtime `.data` forms (core strings, empty string, globals, builtin closures, and JIT symtab).
def xa_be_a64_rt_data_for_opts(bclo_refs, jit_syms):
    bclo_data = (None if (bclo_refs is None) else xa_be_a64_rt_bclo_data_loop(bclo_refs, xa_air_rt_bclo_table(), {}, None))
    symtab_data = ([[sym("lbl"), "rt_jit_symtab"], [sym("u64"), 0], [sym("u64"), 0]] if (jit_syms is None) else xa_be_a64_rt_jit_symtab_data(jit_syms))
    return xa_append_fast([[sym("align8")], [sym("lbl"), "a64_str_t_raw"], [sym("bytes"), "t"], [sym("zeros"), 7], [sym("lbl"), "a64_str_ok_raw"], [sym("bytes"), "ok"], [sym("zeros"), 6], [sym("lbl"), "a64_str_err_raw"], [sym("bytes"), "err"], [sym("zeros"), 5], [sym("lbl"), "rt_str_empty"], [sym("u64"), 6160], [sym("u64"), 0], [sym("u64"), 0], [sym("lbl"), "rt_val_empty_str"], [sym("u64"), 7]], xa_append_fast(xa_be_a64_rt_data_strs(), xa_append_fast(xa_be_a64_rt_data_globals_base(), xa_append_fast(bclo_data, symtab_data))))

# Assemble static runtime `.data` forms for a given builtin closure set without JIT symbols.
def xa_be_a64_rt_data_for(bclo_refs):
    return xa_be_a64_rt_data_for_opts(bclo_refs, None)

# Assemble minimal static runtime `.data` forms with no extra builtin closures or JIT symbols.
def xa_be_a64_rt_data():
    return xa_be_a64_rt_data_for(None)

# Emit the Linux AArch64 `_start` entrypoint and raw CLI helpers: parses `--gc-size`/`--sandbox-worker`,
# mmaps TC (`x28`/TPIDR_EL0) and 4 MiB nursery, runs `xa_init_program`, and dispatches `xa-cli-main` or `--call`/`--jit-aln`/`--bench`/`--gc-stats`.
def xa_be_a64_tramp_start_ir():
    return [[sym("lbl"), "a64_cstr_eq"], [sym("movz"), 2, 0, 0], [sym("lbl"), ".La_ceq_lp"], [sym("add-r"), 16, 0, 2], [sym("ldr-b"), 3, 16, 0], [sym("add-r"), 16, 1, 2], [sym("ldr-b"), 4, 16, 0], [sym("cmp-r"), 3, 4], [sym("bcond"), "ne", ".La_ceq_no"], [sym("cmp-i"), 3, 0], [sym("bcond"), "eq", ".La_ceq_yes"], [sym("add-i"), 2, 2, 1], [sym("b"), ".La_ceq_lp"], [sym("lbl"), ".La_ceq_yes"], [sym("movz"), 0, 1, 0], [sym("ret")], [sym("lbl"), ".La_ceq_no"], [sym("movz"), 0, 0, 0], [sym("ret")], [sym("lbl"), "a64_write_cstr_raw"], [sym("movz"), 2, 0, 0], [sym("lbl"), ".La_wcr_lp"], [sym("add-r"), 16, 1, 2], [sym("ldr-b"), 3, 16, 0], [sym("cmp-i"), 3, 0], [sym("bcond"), "eq", ".La_wcr_go"], [sym("add-i"), 2, 2, 1], [sym("b"), ".La_wcr_lp"], [sym("lbl"), ".La_wcr_go"], [sym("movz"), 8, 64, 0], [sym("svc"), 0], [sym("ret")], [sym("lbl"), "a64_write_u64"], [sym("stp-pre"), 29, 30, 31, -2], [sym("mov-rr"), 29, 31], [sym("sub-i"), 31, 31, 48], [sym("str-x"), 0, 31, 0], [sym("mov-rr"), 3, 29], [sym("movz"), 4, 10, 0], [sym("movz"), 5, 0, 0], [sym("lbl"), ".La_wu_lp"], [sym("udiv"), 6, 1, 4], [sym("msub"), 7, 6, 4, 1], [sym("add-i"), 7, 7, 48], [sym("sub-i"), 3, 3, 1], [sym("str-b"), 7, 3, 0], [sym("add-i"), 5, 5, 1], [sym("mov-rr"), 1, 6], [sym("cmp-i"), 1, 0], [sym("bcond"), "ne", ".La_wu_lp"], [sym("lbl"), ".La_wu_pad"], [sym("cmp-r"), 5, 2], [sym("bcond"), "ge", ".La_wu_wr"], [sym("movz"), 7, 48, 0], [sym("sub-i"), 3, 3, 1], [sym("str-b"), 7, 3, 0], [sym("add-i"), 5, 5, 1], [sym("b"), ".La_wu_pad"], [sym("lbl"), ".La_wu_wr"], [sym("ldr-x"), 0, 31, 0], [sym("mov-rr"), 1, 3], [sym("mov-rr"), 2, 5], [sym("movz"), 8, 64, 0], [sym("svc"), 0], [sym("mov-rr"), 31, 29], [sym("ldp-post"), 29, 30, 31, 2], [sym("ret")], [sym("lbl"), "_start"], [sym("ldr-x"), 19, 31, 0], [sym("add-i"), 20, 31, 8], [sym("adr-lbl"), 16, "rt_cli_argc"], [sym("str-x"), 19, 16, 0], [sym("adr-lbl"), 16, "rt_cli_argv"], [sym("str-x"), 20, 16, 0], [sym("add-i"), 0, 19, 1], [sym("add-r-lsl"), 0, 20, 0, 3], [sym("adr-lbl"), 16, "rt_cli_envp"], [sym("str-x"), 0, 16, 0], [sym("movz"), 21, 64, 1], [sym("movz"), 23, 0, 0], [sym("movz"), 22, 1, 0], [sym("lbl"), ".La_m4a_arg_lp"], [sym("cmp-r"), 22, 19], [sym("bcond"), "ge", ".La_m4a_arg_dn"], [sym("add-r-lsl"), 9, 20, 22, 3], [sym("ldr-x"), 9, 9, 0], [sym("cmp-i"), 9, 0], [sym("bcond"), "eq", ".La_m4a_arg_dn"], [sym("ldr-b"), 0, 9, 0], [sym("cmp-i"), 0, 45], [sym("bcond"), "ne", ".La_m4a_arg_nx"], [sym("ldr-b"), 0, 9, 1], [sym("cmp-i"), 0, 45], [sym("bcond"), "eq", ".La_m4a_arg_dd"], [sym("cmp-i"), 0, 115], [sym("bcond"), "ne", ".La_m4a_arg_nx"], [sym("ldr-b"), 0, 9, 2], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_m4a_arg_sz"], [sym("b"), ".La_m4a_arg_nx"], [sym("lbl"), ".La_m4a_arg_dd"], [sym("ldr-b"), 0, 9, 2], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_m4a_arg_dn"], [sym("mov-rr"), 0, 9], [sym("adr-lbl"), 1, "a64_fl_sbworker"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_m4a_chk_gcsz"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "rt_opt_sbworker"], [sym("str-x"), 16, 17, 0], [sym("b"), ".La_m4a_arg_nx"], [sym("lbl"), ".La_m4a_chk_gcsz"], [sym("mov-rr"), 0, 9], [sym("adr-lbl"), 1, "a64_fl_gcsize"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "ne", ".La_m4a_arg_sz"], [sym("mov-rr"), 0, 9], [sym("adr-lbl"), 1, "a64_fl_gcthresh"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "ne", ".La_m4a_arg_sz"], [sym("b"), ".La_m4a_arg_nx"], [sym("lbl"), ".La_m4a_arg_sz"], [sym("add-i"), 22, 22, 1], [sym("cmp-r"), 22, 19], [sym("bcond"), "ge", ".La_m4a_arg_dn"], [sym("add-r-lsl"), 9, 20, 22, 3], [sym("ldr-x"), 9, 9, 0], [sym("cmp-i"), 9, 0], [sym("bcond"), "eq", ".La_m4a_arg_dn"], [sym("movz"), 0, 0, 0], [sym("movz"), 1, 0, 0], [sym("movz"), 3, 10, 0], [sym("movz"), 4, 16384, 1], [sym("lbl"), ".La_m4a_num_lp"], [sym("add-r"), 16, 9, 1], [sym("ldr-b"), 2, 16, 0], [sym("cmp-i"), 2, 48], [sym("bcond"), "lt", ".La_m4a_num_dn"], [sym("cmp-i"), 2, 57], [sym("bcond"), "gt", ".La_m4a_num_dn"], [sym("cmp-i"), 1, 18], [sym("bcond"), "lt", ".La_m4a_num_dig"], [sym("mov-rr"), 0, 4], [sym("b"), ".La_m4a_num_nx"], [sym("lbl"), ".La_m4a_num_dig"], [sym("sub-i"), 2, 2, 48], [sym("mul"), 0, 0, 3], [sym("add-r"), 0, 0, 2], [sym("cmp-r"), 0, 4], [sym("bcond"), "le", ".La_m4a_num_nx"], [sym("mov-rr"), 0, 4], [sym("lbl"), ".La_m4a_num_nx"], [sym("add-i"), 1, 1, 1], [sym("b"), ".La_m4a_num_lp"], [sym("lbl"), ".La_m4a_num_dn"], [sym("cmp-i"), 1, 0], [sym("bcond"), "eq", ".La_m4a_arg_nx"], [sym("movz"), 3, 1, 1], [sym("cmp-r"), 0, 3], [sym("bcond"), "cs", ".La_m4a_num_ok"], [sym("mov-rr"), 0, 3], [sym("lbl"), ".La_m4a_num_ok"], [sym("add-i"), 0, 0, 4095], [sym("and-bm"), 21, 0, 52, 51], [sym("movz"), 23, 1, 0], [sym("lbl"), ".La_m4a_arg_nx"], [sym("add-i"), 22, 22, 1], [sym("b"), ".La_m4a_arg_lp"], [sym("lbl"), ".La_m4a_arg_dn"], [sym("movz"), 0, 0, 0], [sym("movz"), 1, 2, 1], [sym("movz"), 2, 3, 0], [sym("movz"), 3, 34, 0], [sym("movn"), 4, 0, 0], [sym("movz"), 5, 0, 0], [sym("movz"), 8, 222, 0], [sym("svc"), 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "le", ".La_m4a_oom"], [sym("mov-rr"), 28, 0], [sym("str-x"), 28, 28, 0], [sym("msr-tpidr"), 28], [sym("add-i12"), 16, 28, 15], [sym("movz"), 17, 7, 0], [sym("str-x"), 17, 16, 4040], [sym("mov-rr"), 0, 21], [sym("bl"), "rt_w1s_init_heap"], [sym("cmp-i"), 0, 0], [sym("bcond"), "le", ".La_m4a_oom"], [sym("add-r"), 1, 0, 21], [sym("str-x"), 0, 28, 16], [sym("str-x"), 1, 28, 24], [sym("str-x"), 21, 28, 32], [sym("mov-rr"), 27, 0], [sym("mov-rr"), 26, 1], [sym("cmp-i"), 23, 0], [sym("bcond"), "eq", ".La_m4a_semi_ok"], [sym("adr-lbl"), 16, "rt_semi_size"], [sym("str-x"), 21, 16, 0], [sym("lbl"), ".La_m4a_semi_ok"], [sym("mov-rr"), 0, 31], [sym("sub-i12"), 0, 0, 1536], [sym("str-x"), 0, 28, 504], [sym("adr-lbl"), 0, "rt_str_empty"], [sym("add-i"), 0, 0, 2], [sym("adr-lbl"), 16, "rt_val_empty_str"], [sym("str-x"), 0, 16, 0], [sym("movz"), 29, 0, 0], [sym("movz"), 30, 0, 0], [sym("stp-pre"), 29, 30, 31, -2], [sym("mov-rr"), 29, 31], [sym("sub-i"), 31, 31, 48], [sym("movz"), 16, 4, 0], [sym("stur-x"), 16, 29, -8], [sym("movz"), 16, 7, 0], [sym("stur-x"), 16, 29, -16], [sym("stur-x"), 16, 29, -24], [sym("stur-x"), 16, 29, -32], [sym("stur-x"), 16, 29, -40], [sym("movz"), 19, 7, 0], [sym("movz"), 20, 7, 0], [sym("movz"), 21, 7, 0], [sym("movz"), 22, 7, 0], [sym("bl"), "rt_sigaction_ign_pipe"], [sym("bl"), "rt_init_main_stk"], [sym("bl"), "rt_cli_env_telemetry"], [sym("tbz"), 0, 0, ".La_env_nogc"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_gcstats"], [sym("str-x"), 16, 17, 0], [sym("lbl"), ".La_env_nogc"], [sym("tbz"), 0, 1, ".La_env_noprof"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_profile"], [sym("str-x"), 16, 17, 0], [sym("adr-lbl"), 17, "a64_opt_profjson"], [sym("str-x"), 16, 17, 0], [sym("lbl"), ".La_env_noprof"], [sym("adr-lbl"), 0, "a64_str_t_raw"], [sym("movz"), 1, 1, 0], [sym("bl"), "rt_intern_buf"], [sym("adr-lbl"), 16, "rt_val_t"], [sym("str-x"), 0, 16, 0], [sym("bl"), "xa_init_program"], [sym("bl"), "rt_freeze_const_globals"], [sym("movz"), 23, 1, 0], [sym("adr-lbl"), 16, "rt_cli_argc"], [sym("ldr-x"), 24, 16, 0], [sym("adr-lbl"), 16, "rt_cli_argv"], [sym("ldr-x"), 25, 16, 0], [sym("lbl"), ".La_cli_dd_find"], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_dd_done"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_dd_done"], [sym("adr-lbl"), 1, "a64_fl_dashdash"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "ne", ".La_cli_dd_found"], [sym("add-i"), 23, 23, 1], [sym("b"), ".La_cli_dd_find"], [sym("lbl"), ".La_cli_dd_found"], [sym("add-i"), 23, 23, 1], [sym("sub-i"), 24, 24, 1], [sym("lbl"), ".La_cli_dd_build"], [sym("cmp-r"), 24, 23], [sym("bcond"), "lt", ".La_cli_dd_done"], [sym("add-r-lsl"), 16, 25, 24, 3], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_w1s_str_from_cstr"], [sym("adr-lbl"), 16, "rt_user_cli_list"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_b_cons"], [sym("adr-lbl"), 16, "rt_user_cli_list"], [sym("str-x"), 0, 16, 0], [sym("sub-i"), 24, 24, 1], [sym("b"), ".La_cli_dd_build"], [sym("lbl"), ".La_cli_dd_done"], [sym("adr-lbl"), 16, "rt_opt_sbworker"], [sym("ldr-x"), 16, 16, 0], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_cli_sbw_done"], [sym("bl"), "rt_sandbox_worker_main"], [sym("b"), ".La_cli_exit0"], [sym("lbl"), ".La_cli_sbw_done"], [sym("adr-lbl"), 0, "xa_exports_table"], [sym("adr-lbl"), 1, "a64_cstr_xa_cli_main"], [sym("bl"), "rt_find_export"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_nocli"], [sym("movz"), 1, 0, 0], [sym("mov-rr"), 2, 31], [sym("bl"), "rt_call_clo"], [sym("mov-rr"), 25, 0], [sym("b"), ".La_cli_after_call"], [sym("lbl"), ".La_cli_nocli"], [sym("bl"), "rt_cli_validate_flags"], [sym("movz"), 23, 1, 0], [sym("adr-lbl"), 16, "rt_cli_argc"], [sym("ldr-x"), 24, 16, 0], [sym("adr-lbl"), 16, "rt_cli_argv"], [sym("ldr-x"), 25, 16, 0], [sym("lbl"), ".La_cli_fl_lp"], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_fl_dn"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_fl_dn"], [sym("adr-lbl"), 1, "a64_fl_dashdash"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "ne", ".La_cli_fl_dn"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_gcstats"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_gcsz"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_gcstats"], [sym("str-x"), 16, 17, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_gcsz"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 9, 16, 0], [sym("ldr-b"), 0, 9, 0], [sym("cmp-i"), 0, 45], [sym("bcond"), "ne", ".La_cli_chk_raw"], [sym("ldr-b"), 0, 9, 1], [sym("cmp-i"), 0, 115], [sym("bcond"), "ne", ".La_cli_chk_gcsz2"], [sym("ldr-b"), 0, 9, 2], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_skip_val"], [sym("b"), ".La_cli_chk_raw"], [sym("lbl"), ".La_cli_chk_gcsz2"], [sym("mov-rr"), 0, 9], [sym("adr-lbl"), 1, "a64_fl_gcsize"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "ne", ".La_cli_skip_val"], [sym("mov-rr"), 0, 9], [sym("adr-lbl"), 1, "a64_fl_gcthresh"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_raw"], [sym("lbl"), ".La_cli_skip_val"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_raw"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_raw"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_call"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_raw"], [sym("str-x"), 16, 17, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_call"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_call"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_arg"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_call_cstr"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_arg"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_arg"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_iarg"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_w1s_str_from_cstr"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_b_cons"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_iarg"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_intarg"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_args"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_w1s_str_from_cstr"], [sym("bl"), "rt_b_string_to_number"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_b_cons"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_args"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_args"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_bench"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_w1s_str_from_cstr"], [sym("bl"), "rt_b_parse_lisp"], [sym("bl"), "rt_cli_args_list"], [sym("stur-x"), 0, 29, -32], [sym("lbl"), ".La_cli_args_lp"], [sym("ldur-x"), 0, 29, -32], [sym("and-bm"), 16, 0, 0, 2], [sym("cmp-i"), 16, 1], [sym("bcond"), "ne", ".La_cli_fl_nx"], [sym("bl"), "rt_b_car"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_b_cons"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("str-x"), 0, 16, 0], [sym("ldur-x"), 0, 29, -32], [sym("bl"), "rt_b_cdr"], [sym("stur-x"), 0, 29, -32], [sym("b"), ".La_cli_args_lp"], [sym("lbl"), ".La_cli_chk_bench"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_bench"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_filearg"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 9, 16, 0], [sym("movz"), 0, 0, 0], [sym("movz"), 1, 0, 0], [sym("movz"), 3, 10, 0], [sym("lbl"), ".La_cli_bn_lp"], [sym("add-r"), 16, 9, 1], [sym("ldr-b"), 2, 16, 0], [sym("cmp-i"), 2, 0], [sym("bcond"), "eq", ".La_cli_bn_dn"], [sym("sub-i"), 2, 2, 48], [sym("cmp-i"), 2, 9], [sym("bcond"), "hi", ".La_cli_bad"], [sym("mul"), 0, 0, 3], [sym("add-r"), 0, 0, 2], [sym("add-i"), 1, 1, 1], [sym("cmp-i"), 1, 18], [sym("bcond"), "hi", ".La_cli_bad"], [sym("b"), ".La_cli_bn_lp"], [sym("lbl"), ".La_cli_bn_dn"], [sym("cmp-i"), 1, 0], [sym("bcond"), "eq", ".La_cli_bad"], [sym("adr-lbl"), 16, "a64_opt_bench"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_filearg"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_filearg"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "ne", ".La_cli_do_filearg"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_filearg2"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_alnfilearg"], [sym("lbl"), ".La_cli_do_filearg"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_cli_file_arg"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_b_cons"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_alnfilearg"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_alnfilearg"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_alnmanifest"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_cli_aln_file_arg"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_b_cons"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_alnmanifest"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_alnmanifest"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_out"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_cli_aln_manifest"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_b_cons"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_out"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_out"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_outelf"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_out_cstr"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_outelf"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_outelf"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_outelfhex"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_outelf_cstr"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_outelfhex"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_outelfhex"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_jitaln"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_outelfhex_cstr"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_jitaln"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_jitaln"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_prof"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_jit_cstr"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_prof"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_profile"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_profj"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_profile"], [sym("str-x"), 16, 17, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_profj"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_profjson"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_fmtprog"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_profile"], [sym("str-x"), 16, 17, 0], [sym("adr-lbl"), 17, "a64_opt_profjson"], [sym("str-x"), 16, 17, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_fmtprog"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_fmtprog"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_compd"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_fmtprog"], [sym("str-x"), 16, 17, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_compd"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_compd"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_rinit"], [sym("movz"), 16, 1, 0], [sym("adr-lbl"), 17, "a64_opt_compd"], [sym("str-x"), 16, 17, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_rinit"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_rinit"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_rstep"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_rinit"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_rstep"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_rstep"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_rreply"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_rstep"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_rreply"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_rreply"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_tsep"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_rreply"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_tsep"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_tsep"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_sfile"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_tsep"], [sym("str-x"), 0, 16, 0], [sym("b"), ".La_cli_fl_nx"], [sym("lbl"), ".La_cli_chk_sfile"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 1, "a64_fl_sfile"], [sym("bl"), "a64_cstr_eq"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_fl_nx"], [sym("add-i"), 23, 23, 1], [sym("cmp-r"), 23, 24], [sym("bcond"), "ge", ".La_cli_bad"], [sym("add-r-lsl"), 16, 25, 23, 3], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_sfile"], [sym("str-x"), 0, 16, 0], [sym("lbl"), ".La_cli_fl_nx"], [sym("add-i"), 23, 23, 1], [sym("b"), ".La_cli_fl_lp"], [sym("lbl"), ".La_cli_fl_dn"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 0, 16, 0], [sym("bl"), "rt_b_reverse"], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("str-x"), 0, 16, 0], [sym("movz"), 25, 7, 0], [sym("adr-lbl"), 16, "a64_opt_compd"], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_dorepl"], [sym("bl"), "rt_cli_run_comp_daemon"], [sym("b"), ".La_cli_after_call"], [sym("lbl"), ".La_cli_chk_dorepl"], [sym("adr-lbl"), 16, "a64_opt_rinit"], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_dojit"], [sym("adr-lbl"), 16, "a64_opt_rstep"], [sym("ldr-x"), 1, 16, 0], [sym("adr-lbl"), 16, "a64_opt_rreply"], [sym("ldr-x"), 2, 16, 0], [sym("adr-lbl"), 16, "a64_opt_tsep"], [sym("ldr-x"), 3, 16, 0], [sym("adr-lbl"), 16, "a64_opt_sfile"], [sym("ldr-x"), 4, 16, 0], [sym("adr-lbl"), 16, "a64_opt_raw"], [sym("ldr-x"), 5, 16, 0], [sym("bl"), "rt_cli_run_repl"], [sym("b"), ".La_cli_after_call"], [sym("lbl"), ".La_cli_chk_dojit"], [sym("adr-lbl"), 16, "a64_opt_jit_cstr"], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_chk_docall"], [sym("bl"), "rt_cli_aln_file_arg"], [sym("adr-lbl"), 16, "a64_opt_call_cstr"], [sym("ldr-x"), 1, 16, 0], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 2, 16, 0], [sym("bl"), "rt_w2s_jit_cli_exec"], [sym("stur-x"), 0, 29, -24], [sym("adr-lbl"), 16, "a64_opt_call_cstr"], [sym("ldr-x"), 1, 16, 0], [sym("cmp-i"), 1, 0], [sym("bcond"), "eq", ".La_cli_after_call"], [sym("b"), ".La_cli_print_res"], [sym("lbl"), ".La_cli_chk_docall"], [sym("adr-lbl"), 16, "a64_opt_call_cstr"], [sym("ldr-x"), 1, 16, 0], [sym("cmp-i"), 1, 0], [sym("bcond"), "eq", ".La_cli_after_call"], [sym("adr-lbl"), 0, "xa_exports_table"], [sym("bl"), "rt_find_export"], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_bad_call"], [sym("stur-x"), 0, 29, -16], [sym("adr-lbl"), 16, "a64_opt_bench"], [sym("ldr-x"), 23, 16, 0], [sym("cmp-i"), 23, 0], [sym("bcond"), "gt", ".La_cli_have_it"], [sym("movz"), 23, 1, 0], [sym("lbl"), ".La_cli_have_it"], [sym("mov-rr"), 24, 23], [sym("adr-lbl"), 16, "a64_opt_bench"], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "le", ".La_cli_blp"], [sym("movz"), 0, 1, 0], [sym("adr-lbl"), 1, "a64_bench_t0"], [sym("movz"), 8, 113, 0], [sym("svc"), 0], [sym("lbl"), ".La_cli_blp"], [sym("ldur-x"), 0, 29, -16], [sym("adr-lbl"), 16, "rt_cli_call_args"], [sym("ldr-x"), 1, 16, 0], [sym("bl"), "rt_apply_list"], [sym("stur-x"), 0, 29, -24], [sym("sub-i"), 23, 23, 1], [sym("cmp-i"), 23, 0], [sym("bcond"), "gt", ".La_cli_blp"], [sym("adr-lbl"), 16, "a64_opt_bench"], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "le", ".La_cli_print_res"], [sym("movz"), 0, 1, 0], [sym("adr-lbl"), 1, "a64_bench_t1"], [sym("movz"), 8, 113, 0], [sym("svc"), 0], [sym("adr-lbl"), 16, "a64_bench_t0"], [sym("adr-lbl"), 17, "a64_bench_t1"], [sym("ldr-x"), 0, 17, 0], [sym("ldr-x"), 1, 16, 0], [sym("sub-r"), 0, 0, 1], [sym("movz"), 2, 51712, 0], [sym("movk"), 2, 15258, 1], [sym("mul"), 0, 0, 2], [sym("ldr-x"), 1, 17, 8], [sym("ldr-x"), 2, 16, 8], [sym("sub-r"), 1, 1, 2], [sym("add-r"), 0, 0, 1], [sym("movz"), 2, 1000, 0], [sym("mul"), 1, 24, 2], [sym("udiv"), 0, 0, 1], [sym("udiv"), 23, 0, 2], [sym("msub"), 24, 23, 2, 0], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_bench_pfx"], [sym("bl"), "a64_write_cstr_raw"], [sym("movz"), 0, 2, 0], [sym("mov-rr"), 1, 23], [sym("movz"), 2, 1, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_dot"], [sym("bl"), "a64_write_cstr_raw"], [sym("movz"), 0, 2, 0], [sym("mov-rr"), 1, 24], [sym("movz"), 2, 3, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_nl"], [sym("bl"), "a64_write_cstr_raw"], [sym("lbl"), ".La_cli_print_res"], [sym("ldur-x"), 0, 29, -24], [sym("adr-lbl"), 16, "a64_opt_fmtprog"], [sym("ldr-x"), 1, 16, 0], [sym("cmp-i"), 1, 0], [sym("bcond"), "eq", ".La_cli_use_raw"], [sym("movz"), 1, 2, 0], [sym("b"), ".La_cli_raw_ok"], [sym("lbl"), ".La_cli_use_raw"], [sym("adr-lbl"), 16, "a64_opt_raw"], [sym("ldr-x"), 1, 16, 0], [sym("lbl"), ".La_cli_raw_ok"], [sym("adr-lbl"), 16, "a64_opt_out_cstr"], [sym("ldr-x"), 2, 16, 0], [sym("adr-lbl"), 16, "a64_opt_outelf_cstr"], [sym("ldr-x"), 3, 16, 0], [sym("adr-lbl"), 16, "a64_opt_outelfhex_cstr"], [sym("ldr-x"), 4, 16, 0], [sym("bl"), "rt_cli_emit_result"], [sym("bl"), "rt_w2s_jit_cli_cleanup"], [sym("lbl"), ".La_cli_after_call"], [sym("adr-lbl"), 16, "a64_opt_profile"], [sym("ldr-x"), 0, 16, 0], [sym("adr-lbl"), 16, "a64_opt_profjson"], [sym("ldr-x"), 1, 16, 0], [sym("orr-r"), 16, 0, 1], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_cli_chk_gcst"], [sym("mov-rr"), 0, 1], [sym("bl"), "rt_print_profile"], [sym("lbl"), ".La_cli_chk_gcst"], [sym("adr-lbl"), 16, "a64_opt_gcstats"], [sym("ldr-x"), 0, 16, 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_cli_exit_ret"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_gccoll_pfx"], [sym("bl"), "a64_write_cstr_raw"], [sym("ldr-x"), 1, 28, 144], [sym("ldr-x"), 2, 28, 152], [sym("add-r"), 1, 1, 2], [sym("movz"), 0, 2, 0], [sym("movz"), 2, 1, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_gc_minor"], [sym("bl"), "a64_write_cstr_raw"], [sym("movz"), 0, 2, 0], [sym("ldr-x"), 1, 28, 144], [sym("movz"), 2, 1, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_gc_major"], [sym("bl"), "a64_write_cstr_raw"], [sym("movz"), 0, 2, 0], [sym("ldr-x"), 1, 28, 152], [sym("movz"), 2, 1, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_gc_alloc"], [sym("bl"), "a64_write_cstr_raw"], [sym("ldr-x"), 1, 28, 160], [sym("ldr-x"), 2, 28, 16], [sym("sub-r"), 3, 27, 2], [sym("add-r"), 1, 1, 3], [sym("movz"), 0, 2, 0], [sym("movz"), 2, 1, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_gc_live"], [sym("bl"), "a64_write_cstr_raw"], [sym("movz"), 0, 2, 0], [sym("ldr-x"), 1, 28, 168], [sym("movz"), 2, 1, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_gc_wswept"], [sym("bl"), "a64_write_cstr_raw"], [sym("adr-lbl"), 16, "rt_weak_swept"], [sym("ldr-x"), 1, 16, 0], [sym("movz"), 0, 2, 0], [sym("movz"), 2, 1, 0], [sym("bl"), "a64_write_u64"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_nl"], [sym("bl"), "a64_write_cstr_raw"], [sym("lbl"), ".La_cli_exit_ret"], [sym("and-bm"), 16, 25, 0, 2], [sym("cmp-i"), 16, 0], [sym("bcond"), "ne", ".La_cli_exit0"], [sym("movz"), 16, 3, 0], [sym("asrv"), 0, 25, 16], [sym("movz"), 8, 94, 0], [sym("svc"), 0], [sym("lbl"), ".La_cli_exit0"], [sym("movz"), 0, 0, 0], [sym("movz"), 8, 94, 0], [sym("svc"), 0], [sym("lbl"), ".La_cli_bad_call"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_bad_call"], [sym("bl"), "a64_write_cstr_raw"], [sym("movz"), 0, 1, 0], [sym("movz"), 8, 94, 0], [sym("svc"), 0], [sym("lbl"), ".La_cli_bad"], [sym("movz"), 0, 2, 0], [sym("adr-lbl"), 1, "a64_msg_bad_cli"], [sym("bl"), "a64_write_cstr_raw"], [sym("movz"), 0, 2, 0], [sym("movz"), 8, 94, 0], [sym("svc"), 0], [sym("lbl"), ".La_m4a_oom"], [sym("movz"), 0, 1, 0], [sym("movz"), 8, 94, 0], [sym("svc"), 0]]

# Emit hand-written AArch64 low-level runtime trampolines: `rt_gc_entry`, `rt_call_clo`,
# `rt_call_clo_vec` (fixed tail-jump + variadic counted frame), and `rt_clone_thread` (Linux clone syscall 220).
def xa_be_a64_tramp_core_ir():
    return [[sym("lbl"), "rt_gc_entry"], [sym("stp-pre"), 29, 30, 31, -2], [sym("mov-rr"), 29, 31], [sym("sub-i"), 31, 31, 48], [sym("movz"), 16, 4, 0], [sym("stur-x"), 16, 29, -8], [sym("stur-x"), 19, 29, -16], [sym("stur-x"), 20, 29, -24], [sym("stur-x"), 21, 29, -32], [sym("stur-x"), 22, 29, -40], [sym("bl"), "rt_gc_run"], [sym("ldur-x"), 19, 29, -16], [sym("ldur-x"), 20, 29, -24], [sym("ldur-x"), 21, 29, -32], [sym("ldur-x"), 22, 29, -40], [sym("mov-rr"), 31, 29], [sym("ldp-post"), 29, 30, 31, 2], [sym("ret")], [sym("lbl"), "rt_call_clo"], [sym("and-bm"), 16, 0, 0, 2], [sym("cmp-i"), 16, 4], [sym("bcond"), "ne", "rt_err_notfn"], [sym("ldur-x"), 10, 0, 4], [sym("ldur-x"), 11, 0, 12], [sym("cmn-i"), 11, 1], [sym("bcond"), "ne", ".La_cclo_fixed"], [sym("mov-rr"), 9, 0], [sym("mov-rr"), 0, 1], [sym("mov-rr"), 1, 2], [sym("br"), 10], [sym("lbl"), ".La_cclo_fixed"], [sym("cmp-r"), 1, 11], [sym("bcond"), "ne", "rt_err_arity_clo"], [sym("mov-rr"), 9, 0], [sym("cmp-i"), 1, 8], [sym("bcond"), "le", ".La_cclo_regs"], [sym("sub-i"), 12, 1, 8], [sym("cmp-i"), 12, 1024], [sym("bcond"), "hi", "rt_err_arity"], [sym("str-x"), 12, 28, 200], [sym("add-i"), 13, 28, 512], [sym("add-i"), 14, 2, 64], [sym("movz"), 15, 0, 0], [sym("lbl"), ".La_cclo_xloop"], [sym("cmp-r"), 15, 12], [sym("bcond"), "cs", ".La_cclo_regs"], [sym("add-r-lsl"), 16, 14, 15, 3], [sym("ldr-x"), 17, 16, 0], [sym("add-r-lsl"), 16, 13, 15, 3], [sym("str-x"), 17, 16, 0], [sym("add-i"), 15, 15, 1], [sym("b"), ".La_cclo_xloop"], [sym("lbl"), ".La_cclo_regs"], [sym("mov-rr"), 12, 2], [sym("mov-rr"), 13, 1], [sym("cmp-i"), 13, 1], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 0, 12, 0], [sym("cmp-i"), 13, 2], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 1, 12, 8], [sym("cmp-i"), 13, 3], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 2, 12, 16], [sym("cmp-i"), 13, 4], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 3, 12, 24], [sym("cmp-i"), 13, 5], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 4, 12, 32], [sym("cmp-i"), 13, 6], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 5, 12, 40], [sym("cmp-i"), 13, 7], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 6, 12, 48], [sym("cmp-i"), 13, 8], [sym("bcond"), "lt", ".La_cclo_go"], [sym("ldr-x"), 7, 12, 56], [sym("lbl"), ".La_cclo_go"], [sym("br"), 10], [sym("lbl"), "rt_tail_guard"], [sym("adr-lbl"), 12, "rt_tail_guard_ret"], [sym("cmp-r"), 30, 12], [sym("bcond"), "ne", ".La_tg_push_new"], [sym("cbz"), 11, ".La_tg_go"], [sym("cmp-i"), 11, 1], [sym("bcond"), "ne", ".La_tg_upd_b"], [sym("ldur-x"), 14, 29, -16], [sym("movz"), 15, 65532, 0], [sym("movk"), 15, 63, 1], [sym("and-r"), 13, 14, 15], [sym("ubfm"), 13, 13, 41, 40], [sym("ubfm"), 14, 14, 22, 63], [sym("ubfm"), 14, 14, 42, 41], [sym("orr-r"), 14, 14, 13], [sym("movz"), 15, 64, 1], [sym("orr-r"), 14, 14, 15], [sym("stur-x"), 14, 29, -16], [sym("b"), ".La_tg_go"], [sym("lbl"), ".La_tg_upd_b"], [sym("movz"), 13, 1, 0], [sym("lslv"), 13, 13, 11], [sym("ldur-x"), 14, 29, -16], [sym("orr-r"), 14, 14, 13], [sym("stur-x"), 14, 29, -16], [sym("lbl"), ".La_tg_go"], [sym("br"), 10], [sym("lbl"), ".La_tg_push_new"], [sym("cbz"), 11, ".La_tg_push"], [sym("cmp-i"), 11, 1], [sym("bcond"), "ne", ".La_tg_init_b"], [sym("movz"), 11, 64, 1], [sym("b"), ".La_tg_push"], [sym("lbl"), ".La_tg_init_b"], [sym("movz"), 13, 1, 0], [sym("lslv"), 11, 13, 11], [sym("lbl"), ".La_tg_push"], [sym("stp-pre"), 29, 30, 31, -2], [sym("mov-rr"), 29, 31], [sym("sub-i"), 31, 31, 16], [sym("movz"), 16, 0, 0], [sym("stur-x"), 16, 29, -8], [sym("stur-x"), 11, 29, -16], [sym("blr"), 10], [sym("lbl"), "rt_tail_guard_ret"], [sym("ldur-x"), 14, 29, -16], [sym("movz"), 15, 65532, 0], [sym("movk"), 15, 63, 1], [sym("and-r"), 12, 14, 15], [sym("movz"), 11, 0, 0], [sym("lbl"), ".La_tg_p1_lp"], [sym("cbz"), 12, ".La_tg_p2"], [sym("tbz"), 12, 0, ".La_tg_p1_sk"], [sym("bl"), "rt_tail_guard_chk"], [sym("lbl"), ".La_tg_p1_sk"], [sym("ubfm"), 12, 12, 1, 63], [sym("add-i"), 11, 11, 1], [sym("b"), ".La_tg_p1_lp"], [sym("lbl"), ".La_tg_p2"], [sym("tbz"), 14, 22, ".La_tg_p3"], [sym("movz"), 11, 1, 0], [sym("bl"), "rt_tail_guard_chk"], [sym("lbl"), ".La_tg_p3"], [sym("ubfm"), 12, 14, 23, 63], [sym("movz"), 11, 0, 0], [sym("lbl"), ".La_tg_p3_lp"], [sym("cbz"), 12, ".La_tg_done"], [sym("tbz"), 12, 0, ".La_tg_p3_sk"], [sym("bl"), "rt_tail_guard_chk"], [sym("lbl"), ".La_tg_p3_sk"], [sym("ubfm"), 12, 12, 1, 63], [sym("add-i"), 11, 11, 1], [sym("b"), ".La_tg_p3_lp"], [sym("lbl"), ".La_tg_done"], [sym("str-x"), 31, 28, 224], [sym("mov-rr"), 31, 29], [sym("ldp-post"), 29, 30, 31, 2], [sym("ret")], [sym("lbl"), "rt_tail_guard_chk"], [sym("str-x"), 31, 28, 224], [sym("cbz"), 11, ".La_tg_ok"], [sym("cmp-i"), 11, 1], [sym("bcond"), "ne", ".La_tg_c6"], [sym("and-bm"), 17, 0, 0, 2], [sym("cbz"), 17, ".La_tg_ok"], [sym("b"), "rt_err_i64_val"], [sym("lbl"), ".La_tg_c6"], [sym("cmp-i"), 11, 6], [sym("bcond"), "ne", ".La_tg_c17"], [sym("cmp-i"), 0, 7], [sym("bcond"), "eq", ".La_tg_ok"], [sym("and-bm"), 17, 0, 0, 2], [sym("cmp-i"), 17, 1], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_c17"], [sym("cmp-i"), 11, 17], [sym("bcond"), "ne", ".La_tg_c7"], [sym("and-bm"), 17, 0, 0, 2], [sym("cbz"), 17, ".La_tg_ok"], [sym("cmp-i"), 17, 6], [sym("bcond"), "eq", ".La_tg_ok"], [sym("cmp-i"), 17, 5], [sym("bcond"), "ne", "rt_err_type"], [sym("ldur-x"), 17, 0, -5], [sym("and-bm"), 17, 17, 61, 4], [sym("cmp-i"), 17, 216], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_c7"], [sym("cmp-i"), 11, 7], [sym("bcond"), "ne", ".La_tg_tags"], [sym("and-bm"), 17, 0, 0, 2], [sym("cmp-i"), 17, 5], [sym("bcond"), "ne", "rt_err_type"], [sym("ldur-x"), 17, 0, -5], [sym("and-bm"), 17, 17, 61, 4], [sym("cmp-i"), 17, 104], [sym("bcond"), "eq", ".La_tg_ok"], [sym("cmp-i"), 17, 120], [sym("bcond"), "eq", ".La_tg_ok"], [sym("cmp-i"), 17, 152], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_tags"], [sym("and-bm"), 17, 0, 0, 2], [sym("cmp-i"), 11, 3], [sym("bcond"), "ne", ".La_tg_t4"], [sym("cmp-i"), 17, 2], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_t4"], [sym("cmp-i"), 11, 4], [sym("bcond"), "ne", ".La_tg_t5"], [sym("cmp-i"), 17, 3], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_t5"], [sym("cmp-i"), 11, 5], [sym("bcond"), "ne", ".La_tg_t9"], [sym("cmp-i"), 17, 1], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_t9"], [sym("cmp-i"), 11, 9], [sym("bcond"), "ne", ".La_tg_t18"], [sym("cmp-i"), 17, 4], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_t18"], [sym("cmp-i"), 11, 18], [sym("bcond"), "ne", ".La_tg_sub"], [sym("cmp-i"), 17, 6], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_sub"], [sym("cmp-i"), 17, 5], [sym("bcond"), "ne", "rt_err_type"], [sym("ldur-x"), 17, 0, -5], [sym("and-bm"), 17, 17, 61, 4], [sym("cmp-i"), 11, 2], [sym("bcond"), "ne", ".La_tg_s8"], [sym("cmp-i"), 17, 216], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s8"], [sym("cmp-i"), 11, 8], [sym("bcond"), "ne", ".La_tg_s10"], [sym("cmp-i"), 17, 168], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s10"], [sym("cmp-i"), 11, 10], [sym("bcond"), "ne", ".La_tg_s11"], [sym("cmp-i"), 17, 200], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s11"], [sym("cmp-i"), 11, 11], [sym("bcond"), "ne", ".La_tg_s12"], [sym("cmp-i"), 17, 72], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s12"], [sym("cmp-i"), 11, 12], [sym("bcond"), "ne", ".La_tg_s13"], [sym("cmp-i"), 17, 136], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s13"], [sym("cmp-i"), 11, 13], [sym("bcond"), "ne", ".La_tg_s14"], [sym("cmp-i"), 17, 56], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s14"], [sym("cmp-i"), 11, 14], [sym("bcond"), "ne", ".La_tg_s15"], [sym("cmp-i"), 17, 88], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s15"], [sym("cmp-i"), 11, 15], [sym("bcond"), "ne", ".La_tg_s16"], [sym("cmp-i"), 17, 184], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s16"], [sym("cmp-i"), 11, 16], [sym("bcond"), "ne", ".La_tg_s19"], [sym("cmp-i"), 17, 248], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s19"], [sym("cmp-i"), 11, 19], [sym("bcond"), "ne", ".La_tg_s20"], [sym("cmp-i"), 17, 176], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s20"], [sym("cmp-i"), 11, 20], [sym("bcond"), "ne", ".La_tg_s21"], [sym("cmp-i"), 17, 120], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_s21"], [sym("cmp-i"), 11, 21], [sym("bcond"), "ne", "rt_err_type"], [sym("cmp-i"), 17, 152], [sym("bcond"), "eq", ".La_tg_ok"], [sym("b"), "rt_err_type"], [sym("lbl"), ".La_tg_ok"], [sym("ret")], [sym("lbl"), "rt_call_clo_vec"], [sym("and-bm"), 16, 0, 0, 2], [sym("cmp-i"), 16, 4], [sym("bcond"), "ne", "rt_err_notfn"], [sym("and-bm"), 16, 1, 0, 2], [sym("cmp-i"), 16, 5], [sym("bcond"), "ne", "rt_err_not_vec"], [sym("ldur-x"), 16, 1, -5], [sym("and-bm"), 16, 16, 61, 4], [sym("cmp-i"), 16, 104], [sym("bcond"), "ne", "rt_err_not_vec"], [sym("ldur-x"), 10, 0, 4], [sym("ldur-x"), 11, 0, 12], [sym("ldur-x"), 12, 1, 3], [sym("add-i"), 13, 1, 11], [sym("cmp-i"), 12, 1032], [sym("bcond"), "hi", "rt_err_arity"], [sym("cmn-i"), 11, 1], [sym("bcond"), "eq", ".La_ccv_var"], [sym("cmp-r"), 12, 11], [sym("bcond"), "ne", ".La_ccv_arerr"], [sym("mov-rr"), 9, 0], [sym("cmp-i"), 12, 8], [sym("bcond"), "le", ".La_ccv_regs"], [sym("sub-i"), 14, 12, 8], [sym("str-x"), 14, 28, 200], [sym("add-i"), 15, 28, 512], [sym("add-i"), 16, 13, 64], [sym("movz"), 17, 0, 0], [sym("lbl"), ".La_ccv_xlp"], [sym("cmp-r"), 17, 14], [sym("bcond"), "cs", ".La_ccv_regs"], [sym("add-r-lsl"), 0, 16, 17, 3], [sym("ldr-x"), 1, 0, 0], [sym("add-r-lsl"), 0, 15, 17, 3], [sym("str-x"), 1, 0, 0], [sym("add-i"), 17, 17, 1], [sym("b"), ".La_ccv_xlp"], [sym("lbl"), ".La_ccv_regs"], [sym("cmp-i"), 12, 1], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 0, 13, 0], [sym("cmp-i"), 12, 2], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 1, 13, 8], [sym("cmp-i"), 12, 3], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 2, 13, 16], [sym("cmp-i"), 12, 4], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 3, 13, 24], [sym("cmp-i"), 12, 5], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 4, 13, 32], [sym("cmp-i"), 12, 6], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 5, 13, 40], [sym("cmp-i"), 12, 7], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 6, 13, 48], [sym("cmp-i"), 12, 8], [sym("bcond"), "lt", ".La_ccv_go"], [sym("ldr-x"), 7, 13, 56], [sym("lbl"), ".La_ccv_go"], [sym("br"), 10], [sym("lbl"), ".La_ccv_arerr"], [sym("mov-rr"), 1, 12], [sym("b"), "rt_err_arity_clo"], [sym("lbl"), ".La_ccv_var"], [sym("orr-bm"), 14, 12, 0, 0], [sym("add-i"), 15, 14, 1], [sym("movz"), 16, 3, 0], [sym("lslv"), 15, 15, 16], [sym("ldr-x"), 16, 28, 504], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_ccv_stk_ok"], [sym("add-i"), 16, 16, 16], [sym("add-r"), 16, 16, 15], [sym("cmp-sp"), 31, 16], [sym("bcond"), "ls", "rt_sb_stack_err"], [sym("lbl"), ".La_ccv_stk_ok"], [sym("stp-pre"), 29, 30, 31, -2], [sym("mov-rr"), 29, 31], [sym("sub-ext"), 31, 31, 15], [sym("stur-x"), 14, 29, -8], [sym("movz"), 16, 7, 0], [sym("stur-x"), 16, 29, -16], [sym("movz"), 15, 0, 0], [sym("lbl"), ".La_ccv_vlp"], [sym("cmp-r"), 15, 12], [sym("bcond"), "cs", ".La_ccv_vcall"], [sym("add-r-lsl"), 16, 13, 15, 3], [sym("ldr-x"), 17, 16, 0], [sym("movz"), 16, 3, 0], [sym("lslv"), 16, 15, 16], [sym("add-ext"), 16, 31, 16], [sym("str-x"), 17, 16, 0], [sym("add-i"), 15, 15, 1], [sym("b"), ".La_ccv_vlp"], [sym("lbl"), ".La_ccv_vcall"], [sym("mov-rr"), 9, 0], [sym("mov-rr"), 0, 12], [sym("mov-rr"), 1, 31], [sym("blr"), 10], [sym("ldr-x"), 16, 28, 224], [sym("cmp-r"), 16, 29], [sym("bcond"), "ne", ".La_ccv_nomv"], [sym("ldr-x"), 16, 29, 0], [sym("str-x"), 16, 28, 224], [sym("lbl"), ".La_ccv_nomv"], [sym("mov-rr"), 31, 29], [sym("ldp-post"), 29, 30, 31, 2], [sym("ret")], [sym("lbl"), "rt_clone_thread"], [sym("and-bm"), 2, 2, 60, 59], [sym("sub-i"), 9, 2, 32], [sym("str-x"), 0, 9, 0], [sym("str-x"), 1, 9, 8], [sym("str-x"), 3, 9, 16], [sym("str-x"), 31, 9, 24], [sym("movz"), 0, 3840, 0], [sym("movk"), 0, 5, 1], [sym("mov-rr"), 1, 9], [sym("movz"), 2, 0, 0], [sym("movz"), 3, 0, 0], [sym("movz"), 4, 0, 0], [sym("movz"), 8, 220, 0], [sym("svc"), 0], [sym("cmp-i"), 0, 0], [sym("bcond"), "eq", ".La_clone_child"], [sym("ret")], [sym("lbl"), ".La_clone_child"], [sym("ldr-x"), 9, 31, 0], [sym("ldr-x"), 0, 31, 8], [sym("ldr-x"), 28, 31, 16], [sym("add-i"), 31, 31, 32], [sym("msr-tpidr"), 28], [sym("str-x"), 28, 28, 0], [sym("movz"), 29, 0, 0], [sym("movz"), 19, 7, 0], [sym("movz"), 20, 7, 0], [sym("movz"), 21, 7, 0], [sym("movz"), 22, 7, 0], [sym("ldr-x"), 27, 28, 16], [sym("ldr-x"), 26, 28, 24], [sym("ldr-x"), 16, 28, 504], [sym("cmp-i"), 16, 0], [sym("bcond"), "ne", ".La_clone_sg_ok"], [sym("sub-i12"), 16, 31, 64], [sym("str-x"), 16, 28, 504], [sym("lbl"), ".La_clone_sg_ok"], [sym("blr"), 9], [sym("movz"), 0, 0, 0], [sym("movz"), 8, 93, 0], [sym("svc"), 0]]

# Emit AArch64 error-boundary and non-local return trampolines: `rt_b_xa_try`, `rt_try_catch`,
# `rt_bad_ret`, and `rt_unwind_return` (saving/restoring callee regs, catch barrier, and arena depth).
def xa_be_a64_tramp_try_ir():
    return [[sym("lbl"), "rt_b_xa_try"], [sym("ldr-x"), 16, 28, 320], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_try_mok"], [sym("cmp-i"), 16, 3], [sym("bcond"), "ne", ".La_try_nested_err"], [sym("lbl"), ".La_try_mok"], [sym("and-bm"), 16, 0, 0, 2], [sym("cmp-i"), 16, 4], [sym("bcond"), "ne", ".La_try_notfn"], [sym("ldr-x"), 16, 28, 504], [sym("cmp-sp"), 31, 16], [sym("bcond"), "ls", "rt_sb_stack_err"], [sym("stp-pre"), 29, 30, 31, -2], [sym("mov-rr"), 29, 31], [sym("sub-i"), 31, 31, 320], [sym("movz"), 16, 6, 0], [sym("stur-x"), 16, 29, -8], [sym("stur-x"), 19, 29, -16], [sym("stur-x"), 20, 29, -24], [sym("stur-x"), 21, 29, -32], [sym("stur-x"), 22, 29, -40], [sym("stur-x"), 0, 29, -48], [sym("movz"), 16, 7, 0], [sym("stur-x"), 16, 29, -56], [sym("stur-x"), 23, 29, -64], [sym("stur-x"), 24, 29, -72], [sym("stur-x"), 25, 29, -80], [sym("stur-d"), 8, 29, -88], [sym("stur-d"), 9, 29, -96], [sym("stur-d"), 10, 29, -104], [sym("stur-d"), 11, 29, -112], [sym("stur-d"), 12, 29, -120], [sym("stur-d"), 13, 29, -128], [sym("stur-d"), 14, 29, -136], [sym("stur-d"), 15, 29, -144], [sym("ldr-x"), 16, 28, 320], [sym("stur-x"), 16, 29, -152], [sym("ldr-x"), 16, 28, 344], [sym("stur-x"), 16, 29, -160], [sym("ldr-x"), 16, 28, 352], [sym("stur-x"), 16, 29, -168], [sym("ldr-x"), 16, 28, 360], [sym("stur-x"), 16, 29, -176], [sym("ldr-x"), 16, 28, 376], [sym("stur-x"), 16, 29, -184], [sym("ldr-x"), 16, 28, 384], [sym("stur-x"), 16, 29, -192], [sym("ldr-x"), 16, 28, 392], [sym("stur-x"), 16, 29, -200], [sym("ldr-x"), 16, 28, 208], [sym("stur-x"), 16, 29, -208], [sym("ldr-x"), 16, 28, 224], [sym("stur-x"), 16, 29, -216], [sym("ldr-x"), 16, 28, 504], [sym("stur-x"), 16, 29, -224], [sym("ldr-x"), 16, 28, 496], [sym("stur-x"), 16, 29, -240], [sym("add-i12"), 17, 28, 15], [sym("ldr-x"), 16, 17, 4056], [sym("stur-x"), 16, 29, -232], [sym("ldr-x"), 16, 17, 1960], [sym("str-x"), 16, 31, 0], [sym("ldr-x"), 16, 17, 4088], [sym("str-x"), 16, 31, 8], [sym("ldr-x"), 16, 17, 1968], [sym("str-x"), 16, 31, 24], [sym("add-i12"), 17, 28, 17], [sym("ldr-x"), 16, 17, 64], [sym("str-x"), 16, 31, 16], [sym("ldr-x"), 16, 17, 24], [sym("str-x"), 16, 31, 32], [sym("ldr-x"), 16, 17, 32], [sym("str-x"), 16, 31, 40], [sym("ldr-x"), 16, 17, 40], [sym("str-x"), 16, 31, 48], [sym("ldr-x"), 16, 17, 48], [sym("str-x"), 16, 31, 56], [sym("ldr-x"), 16, 17, 56], [sym("str-x"), 16, 31, 64], [sym("ldr-x"), 9, 28, 208], [sym("cmp-i"), 9, 0], [sym("bcond"), "eq", ".La_try_cb_zero"], [sym("add-i"), 10, 9, 32], [sym("add-i12"), 11, 28, 15], [sym("add-i"), 11, 11, 1952], [sym("cmp-r"), 10, 11], [sym("bcond"), "ne", ".La_try_cb_nj"], [sym("add-i12"), 10, 28, 16], [sym("add-i"), 10, 10, 1088], [sym("b"), ".La_try_cb_push"], [sym("lbl"), ".La_try_cb_nj"], [sym("add-i12"), 11, 28, 17], [sym("cmp-r"), 10, 11], [sym("bcond"), "cs", "rt_err_catch_depth"], [sym("b"), ".La_try_cb_push"], [sym("lbl"), ".La_try_cb_zero"], [sym("add-i12"), 10, 28, 2], [sym("add-i"), 10, 10, 512], [sym("lbl"), ".La_try_cb_push"], [sym("str-x"), 9, 10, 0], [sym("str-x"), 29, 10, 8], [sym("mov-rr"), 16, 31], [sym("str-x"), 16, 10, 16], [sym("adr-lbl"), 16, "rt_bad_ret"], [sym("str-x"), 16, 10, 24], [sym("str-x"), 10, 28, 208], [sym("str-x"), 29, 28, 344], [sym("mov-rr"), 16, 31], [sym("str-x"), 16, 28, 352], [sym("adr-lbl"), 16, "rt_try_catch"], [sym("str-x"), 16, 28, 360], [sym("str-x"), 23, 28, 376], [sym("str-x"), 24, 28, 384], [sym("str-x"), 25, 28, 392], [sym("add-i12"), 17, 28, 17], [sym("str-x"), 31, 17, 24], [sym("str-x"), 31, 17, 32], [sym("str-x"), 31, 17, 40], [sym("str-x"), 31, 17, 48], [sym("str-x"), 31, 17, 56], [sym("str-x"), 31, 17, 64], [sym("ldr-x"), 16, 28, 400], [sym("add-i12"), 17, 28, 15], [sym("str-x"), 16, 17, 1968], [sym("sub-i12"), 16, 31, 256], [sym("mov-rr"), 17, 31], [sym("cmp-r"), 16, 17], [sym("bcond"), "cc", ".La_try_nw"], [sym("movz"), 16, 0, 0], [sym("lbl"), ".La_try_nw"], [sym("ldr-x"), 17, 28, 504], [sym("cmp-i"), 17, 0], [sym("bcond"), "eq", ".La_try_fok"], [sym("cmp-r"), 16, 17], [sym("bcond"), "cs", ".La_try_fok"], [sym("mov-rr"), 16, 17], [sym("lbl"), ".La_try_fok"], [sym("str-x"), 16, 28, 504], [sym("movz"), 16, 3, 0], [sym("str-x"), 16, 28, 320], [sym("ldur-x"), 0, 29, -48], [sym("movz"), 1, 0, 0], [sym("mov-rr"), 2, 31], [sym("bl"), "rt_call_clo"], [sym("stur-x"), 0, 29, -48], [sym("ldur-x"), 16, 29, -152], [sym("str-x"), 16, 28, 320], [sym("ldur-x"), 16, 29, -160], [sym("str-x"), 16, 28, 344], [sym("ldur-x"), 16, 29, -168], [sym("str-x"), 16, 28, 352], [sym("ldur-x"), 16, 29, -176], [sym("str-x"), 16, 28, 360], [sym("ldur-x"), 16, 29, -184], [sym("str-x"), 16, 28, 376], [sym("ldur-x"), 16, 29, -192], [sym("str-x"), 16, 28, 384], [sym("ldur-x"), 16, 29, -200], [sym("str-x"), 16, 28, 392], [sym("ldur-x"), 16, 29, -208], [sym("str-x"), 16, 28, 208], [sym("ldur-x"), 16, 29, -216], [sym("str-x"), 16, 28, 224], [sym("ldur-x"), 16, 29, -224], [sym("str-x"), 16, 28, 504], [sym("ldur-x"), 16, 29, -240], [sym("str-x"), 16, 28, 496], [sym("add-i12"), 17, 28, 15], [sym("ldr-x"), 16, 31, 0], [sym("str-x"), 16, 17, 1960], [sym("ldr-x"), 16, 31, 8], [sym("str-x"), 16, 17, 4088], [sym("ldr-x"), 16, 31, 24], [sym("str-x"), 16, 17, 1968], [sym("add-i12"), 17, 28, 17], [sym("ldr-x"), 16, 31, 16], [sym("str-x"), 16, 17, 64], [sym("ldr-x"), 16, 31, 32], [sym("str-x"), 16, 17, 24], [sym("ldr-x"), 16, 31, 40], [sym("str-x"), 16, 17, 32], [sym("ldr-x"), 16, 31, 48], [sym("str-x"), 16, 17, 40], [sym("ldr-x"), 16, 31, 56], [sym("str-x"), 16, 17, 48], [sym("ldr-x"), 16, 31, 64], [sym("str-x"), 16, 17, 56], [sym("str-x"), 31, 28, 200], [sym("adr-lbl"), 0, "a64_str_ok_raw"], [sym("movz"), 1, 2, 0], [sym("bl"), "rt_intern_buf"], [sym("stur-x"), 0, 29, -56], [sym("b"), ".La_try_mkvec"], [sym("lbl"), "rt_try_catch"], [sym("ldr-x"), 29, 28, 344], [sym("ldr-x"), 16, 28, 352], [sym("mov-rr"), 31, 16], [sym("ldur-x"), 19, 29, -16], [sym("ldur-x"), 20, 29, -24], [sym("ldur-x"), 21, 29, -32], [sym("ldur-x"), 22, 29, -40], [sym("stur-x"), 0, 29, -48], [sym("ldur-x"), 16, 29, -152], [sym("str-x"), 16, 28, 320], [sym("ldur-x"), 16, 29, -160], [sym("str-x"), 16, 28, 344], [sym("ldur-x"), 16, 29, -168], [sym("str-x"), 16, 28, 352], [sym("ldur-x"), 16, 29, -176], [sym("str-x"), 16, 28, 360], [sym("ldur-x"), 16, 29, -184], [sym("str-x"), 16, 28, 376], [sym("ldur-x"), 16, 29, -192], [sym("str-x"), 16, 28, 384], [sym("ldur-x"), 16, 29, -200], [sym("str-x"), 16, 28, 392], [sym("ldur-x"), 16, 29, -208], [sym("str-x"), 16, 28, 208], [sym("ldur-x"), 16, 29, -216], [sym("str-x"), 16, 28, 224], [sym("ldur-x"), 16, 29, -224], [sym("str-x"), 16, 28, 504], [sym("ldur-x"), 16, 29, -240], [sym("str-x"), 16, 28, 496], [sym("add-i12"), 17, 28, 15], [sym("ldr-x"), 16, 31, 0], [sym("str-x"), 16, 17, 1960], [sym("ldr-x"), 16, 31, 8], [sym("str-x"), 16, 17, 4088], [sym("ldr-x"), 16, 31, 24], [sym("str-x"), 16, 17, 1968], [sym("add-i12"), 17, 28, 17], [sym("ldr-x"), 16, 31, 16], [sym("str-x"), 16, 17, 64], [sym("ldr-x"), 16, 31, 32], [sym("str-x"), 16, 17, 24], [sym("ldr-x"), 16, 31, 40], [sym("str-x"), 16, 17, 32], [sym("ldr-x"), 16, 31, 48], [sym("str-x"), 16, 17, 40], [sym("ldr-x"), 16, 31, 56], [sym("str-x"), 16, 17, 48], [sym("ldr-x"), 16, 31, 64], [sym("str-x"), 16, 17, 56], [sym("str-x"), 31, 28, 200], [sym("add-i12"), 16, 28, 15], [sym("ldr-x"), 16, 16, 4056], [sym("ldur-x"), 17, 29, -232], [sym("cmp-r"), 16, 17], [sym("bcond"), "ls", ".La_try_noar"], [sym("mov-rr"), 0, 29], [sym("movz"), 1, 0, 0], [sym("bl"), "rt_arena_unwind_to"], [sym("lbl"), ".La_try_noar"], [sym("adr-lbl"), 0, "a64_str_err_raw"], [sym("movz"), 1, 3, 0], [sym("bl"), "rt_intern_buf"], [sym("stur-x"), 0, 29, -56], [sym("lbl"), ".La_try_mkvec"], [sym("movz"), 0, 2, 0], [sym("sub-i"), 1, 29, 56], [sym("bl"), "rt_b_vec"], [sym("ldur-x"), 19, 29, -16], [sym("ldur-x"), 20, 29, -24], [sym("ldur-x"), 21, 29, -32], [sym("ldur-x"), 22, 29, -40], [sym("ldur-x"), 23, 29, -64], [sym("ldur-x"), 24, 29, -72], [sym("ldur-x"), 25, 29, -80], [sym("ldur-d"), 8, 29, -88], [sym("ldur-d"), 9, 29, -96], [sym("ldur-d"), 10, 29, -104], [sym("ldur-d"), 11, 29, -112], [sym("ldur-d"), 12, 29, -120], [sym("ldur-d"), 13, 29, -128], [sym("ldur-d"), 14, 29, -136], [sym("ldur-d"), 15, 29, -144], [sym("mov-rr"), 31, 29], [sym("ldp-post"), 29, 30, 31, 2], [sym("ret")], [sym("lbl"), ".La_try_notfn"], [sym("adr-lbl"), 0, "a64_d_msg_bad_try"], [sym("add-i"), 0, 0, 2], [sym("b"), "rt_fatal_str"], [sym("lbl"), ".La_try_nested_err"], [sym("adr-lbl"), 0, "a64_d_msg_sb_try"], [sym("add-i"), 0, 0, 2], [sym("b"), "rt_fatal_str"], [sym("lbl"), "rt_bad_ret"], [sym("adr-lbl"), 0, "a64_d_msg_bad_ret"], [sym("add-i"), 0, 0, 2], [sym("b"), "rt_fatal_str"], [sym("lbl"), "rt_unwind_return"], [sym("ldr-x"), 9, 28, 208], [sym("cmp-i"), 9, 0], [sym("bcond"), "eq", "rt_bad_ret"], [sym("add-i12"), 16, 28, 15], [sym("ldr-x"), 16, 16, 4056], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_ur_noarena"], [sym("stp-pre"), 0, 9, 31, -2], [sym("ldr-x"), 0, 9, 8], [sym("mov-rr"), 1, 9], [sym("bl"), "rt_arena_unwind_to"], [sym("ldp-post"), 0, 9, 31, 2], [sym("lbl"), ".La_ur_noarena"], [sym("ldr-x"), 10, 9, 0], [sym("str-x"), 10, 28, 208], [sym("ldr-x"), 29, 9, 8], [sym("ldr-x"), 16, 9, 16], [sym("mov-rr"), 31, 16], [sym("str-x"), 31, 28, 224], [sym("ldr-x"), 16, 9, 24], [sym("br"), 16]]

# Emit AArch64 JIT/sandbox invocation and unwind trampolines: `rt_jit_invoke_tramp` (raw + sandboxed modes
# with fuel/memory/stack isolation), `rt_sb_catch_a64`, and `rt_sb_longjmp`.
def xa_be_a64_tramp_sb_ir():
    return [[sym("lbl"), "rt_jit_invoke_tramp"], [sym("cmp-i"), 3, 0], [sym("bcond"), "ne", ".La_jit_sb"], [sym("mov-rr"), 9, 0], [sym("mov-rr"), 13, 1], [sym("mov-rr"), 12, 2], [sym("cmp-i"), 13, 8], [sym("bcond"), "le", ".La_jit0_regs"], [sym("sub-i"), 14, 13, 8], [sym("cmp-i"), 14, 1024], [sym("bcond"), "hi", "rt_err_arity"], [sym("str-x"), 14, 28, 200], [sym("add-i"), 15, 28, 512], [sym("add-i"), 16, 12, 64], [sym("movz"), 17, 0, 0], [sym("lbl"), ".La_jit0_xlp"], [sym("cmp-r"), 17, 14], [sym("bcond"), "cs", ".La_jit0_regs"], [sym("add-r-lsl"), 0, 16, 17, 3], [sym("ldr-x"), 1, 0, 0], [sym("add-r-lsl"), 0, 15, 17, 3], [sym("str-x"), 1, 0, 0], [sym("add-i"), 17, 17, 1], [sym("b"), ".La_jit0_xlp"], [sym("lbl"), ".La_jit0_regs"], [sym("cmp-i"), 13, 1], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 0, 12, 0], [sym("cmp-i"), 13, 2], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 1, 12, 8], [sym("cmp-i"), 13, 3], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 2, 12, 16], [sym("cmp-i"), 13, 4], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 3, 12, 24], [sym("cmp-i"), 13, 5], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 4, 12, 32], [sym("cmp-i"), 13, 6], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 5, 12, 40], [sym("cmp-i"), 13, 7], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 6, 12, 48], [sym("cmp-i"), 13, 8], [sym("bcond"), "lt", ".La_jit0_go"], [sym("ldr-x"), 7, 12, 56], [sym("lbl"), ".La_jit0_go"], [sym("br"), 9], [sym("lbl"), ".La_jit_sb"], [sym("ldr-x"), 16, 28, 504], [sym("cmp-sp"), 31, 16], [sym("bcond"), "ls", "rt_sb_stack_err"], [sym("stp-pre"), 29, 30, 31, -2], [sym("mov-rr"), 29, 31], [sym("sub-i"), 31, 31, 336], [sym("movz"), 16, 6, 0], [sym("stur-x"), 16, 29, -8], [sym("stur-x"), 19, 29, -16], [sym("stur-x"), 20, 29, -24], [sym("stur-x"), 21, 29, -32], [sym("stur-x"), 22, 29, -40], [sym("movz"), 16, 7, 0], [sym("stur-x"), 16, 29, -48], [sym("stur-x"), 16, 29, -56], [sym("stur-x"), 23, 29, -64], [sym("stur-x"), 24, 29, -72], [sym("stur-x"), 25, 29, -80], [sym("stur-d"), 8, 29, -88], [sym("stur-d"), 9, 29, -96], [sym("stur-d"), 10, 29, -104], [sym("stur-d"), 11, 29, -112], [sym("stur-d"), 12, 29, -120], [sym("stur-d"), 13, 29, -128], [sym("stur-d"), 14, 29, -136], [sym("stur-d"), 15, 29, -144], [sym("ldr-x"), 16, 28, 320], [sym("stur-x"), 16, 29, -152], [sym("ldr-x"), 16, 28, 344], [sym("stur-x"), 16, 29, -160], [sym("ldr-x"), 16, 28, 352], [sym("stur-x"), 16, 29, -168], [sym("ldr-x"), 16, 28, 360], [sym("stur-x"), 16, 29, -176], [sym("ldr-x"), 16, 28, 376], [sym("stur-x"), 16, 29, -184], [sym("ldr-x"), 16, 28, 384], [sym("stur-x"), 16, 29, -192], [sym("ldr-x"), 16, 28, 392], [sym("stur-x"), 16, 29, -200], [sym("ldr-x"), 16, 28, 208], [sym("stur-x"), 16, 29, -208], [sym("ldr-x"), 16, 28, 224], [sym("stur-x"), 16, 29, -216], [sym("ldr-x"), 16, 28, 496], [sym("stur-x"), 16, 29, -224], [sym("ldr-x"), 16, 28, 504], [sym("stur-x"), 16, 29, -232], [sym("add-i12"), 16, 28, 15], [sym("ldr-x"), 16, 16, 4056], [sym("stur-x"), 16, 29, -240], [sym("ldr-x"), 16, 28, 368], [sym("stur-x"), 16, 29, -248], [sym("str-x"), 0, 31, 0], [sym("str-x"), 1, 31, 8], [sym("str-x"), 2, 31, 16], [sym("str-x"), 3, 31, 24], [sym("ldr-x"), 16, 28, 408], [sym("str-x"), 16, 31, 32], [sym("ldr-x"), 16, 28, 416], [sym("str-x"), 16, 31, 40], [sym("ldr-x"), 16, 28, 424], [sym("str-x"), 16, 31, 48], [sym("str-x"), 4, 31, 56], [sym("str-x"), 5, 31, 64], [sym("str-x"), 6, 31, 72], [sym("ldr-x"), 9, 28, 208], [sym("cmp-i"), 9, 0], [sym("bcond"), "eq", ".La_jit_cb_zero"], [sym("add-i"), 10, 9, 32], [sym("add-i12"), 11, 28, 15], [sym("add-i"), 11, 11, 1952], [sym("cmp-r"), 10, 11], [sym("bcond"), "cs", "rt_err_catch_depth"], [sym("b"), ".La_jit_cb_push"], [sym("lbl"), ".La_jit_cb_zero"], [sym("add-i12"), 10, 28, 2], [sym("add-i"), 10, 10, 512], [sym("lbl"), ".La_jit_cb_push"], [sym("str-x"), 9, 10, 0], [sym("str-x"), 29, 10, 8], [sym("mov-rr"), 16, 31], [sym("str-x"), 16, 10, 16], [sym("adr-lbl"), 16, "rt_bad_ret"], [sym("str-x"), 16, 10, 24], [sym("str-x"), 10, 28, 208], [sym("str-x"), 29, 28, 344], [sym("mov-rr"), 16, 31], [sym("str-x"), 16, 28, 352], [sym("adr-lbl"), 16, "rt_sb_catch_a64"], [sym("str-x"), 16, 28, 360], [sym("str-x"), 23, 28, 376], [sym("str-x"), 24, 28, 384], [sym("str-x"), 25, 28, 392], [sym("ldr-x"), 16, 31, 56], [sym("str-x"), 16, 28, 328], [sym("ldr-x"), 16, 31, 64], [sym("str-x"), 16, 28, 336], [sym("ldr-x"), 16, 31, 72], [sym("str-x"), 16, 28, 496], [sym("ldr-x"), 16, 31, 24], [sym("str-x"), 16, 28, 320], [sym("cmp-i"), 16, 2], [sym("bcond"), "ne", ".La_jit_no_m2"], [sym("str-x"), 27, 28, 408], [sym("str-x"), 26, 28, 368], [sym("str-x"), 31, 28, 416], [sym("str-x"), 31, 28, 424], [sym("ldr-x"), 16, 31, 64], [sym("add-r"), 17, 27, 16], [sym("cmp-r"), 17, 27], [sym("bcond"), "cc", ".La_jit_no_m2"], [sym("cmp-r"), 17, 26], [sym("bcond"), "cs", ".La_jit_no_m2"], [sym("mov-rr"), 26, 17], [sym("lbl"), ".La_jit_no_m2"], [sym("ldr-x"), 9, 31, 0], [sym("ldr-x"), 13, 31, 8], [sym("ldr-x"), 12, 31, 16], [sym("add-i12"), 16, 28, 15], [sym("ldr-x"), 16, 16, 4032], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_jit_nosbstk"], [sym("str-x"), 16, 28, 504], [sym("movz"), 17, 65520, 0], [sym("movk"), 17, 253, 1], [sym("add-r"), 16, 16, 17], [sym("mov-rr"), 31, 16], [sym("b"), ".La_jit_stk_ok"], [sym("lbl"), ".La_jit_nosbstk"], [sym("mov-rr"), 16, 31], [sym("sub-i12"), 16, 16, 256], [sym("cmp-sp"), 31, 16], [sym("bcond"), "hi", ".La_jit_nw"], [sym("movz"), 16, 0, 0], [sym("lbl"), ".La_jit_nw"], [sym("ldr-x"), 17, 28, 504], [sym("cmp-i"), 17, 0], [sym("bcond"), "eq", ".La_jit_set_sg"], [sym("cmp-r"), 16, 17], [sym("bcond"), "ls", ".La_jit_stk_ok"], [sym("lbl"), ".La_jit_set_sg"], [sym("str-x"), 16, 28, 504], [sym("lbl"), ".La_jit_stk_ok"], [sym("cmp-i"), 13, 8], [sym("bcond"), "le", ".La_jit_regs"], [sym("sub-i"), 14, 13, 8], [sym("cmp-i"), 14, 1024], [sym("bcond"), "hi", "rt_err_arity"], [sym("str-x"), 14, 28, 200], [sym("add-i"), 15, 28, 512], [sym("add-i"), 16, 12, 64], [sym("movz"), 17, 0, 0], [sym("lbl"), ".La_jit_xlp"], [sym("cmp-r"), 17, 14], [sym("bcond"), "cs", ".La_jit_regs"], [sym("add-r-lsl"), 0, 16, 17, 3], [sym("ldr-x"), 1, 0, 0], [sym("add-r-lsl"), 0, 15, 17, 3], [sym("str-x"), 1, 0, 0], [sym("add-i"), 17, 17, 1], [sym("b"), ".La_jit_xlp"], [sym("lbl"), ".La_jit_regs"], [sym("cmp-i"), 13, 1], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 0, 12, 0], [sym("cmp-i"), 13, 2], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 1, 12, 8], [sym("cmp-i"), 13, 3], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 2, 12, 16], [sym("cmp-i"), 13, 4], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 3, 12, 24], [sym("cmp-i"), 13, 5], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 4, 12, 32], [sym("cmp-i"), 13, 6], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 5, 12, 40], [sym("cmp-i"), 13, 7], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 6, 12, 48], [sym("cmp-i"), 13, 8], [sym("bcond"), "lt", ".La_jit_go"], [sym("ldr-x"), 7, 12, 56], [sym("lbl"), ".La_jit_go"], [sym("blr"), 9], [sym("ldr-x"), 16, 28, 352], [sym("mov-rr"), 31, 16], [sym("stur-x"), 0, 29, -48], [sym("ldr-x"), 16, 31, 24], [sym("cmp-i"), 16, 2], [sym("bcond"), "ne", ".La_jit_n2"], [sym("ldr-x"), 16, 28, 368], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_jit_n2"], [sym("mov-rr"), 26, 16], [sym("lbl"), ".La_jit_n2"], [sym("ldur-x"), 16, 29, -152], [sym("str-x"), 16, 28, 320], [sym("ldur-x"), 16, 29, -160], [sym("str-x"), 16, 28, 344], [sym("ldur-x"), 16, 29, -168], [sym("str-x"), 16, 28, 352], [sym("ldur-x"), 16, 29, -176], [sym("str-x"), 16, 28, 360], [sym("ldur-x"), 16, 29, -184], [sym("str-x"), 16, 28, 376], [sym("ldur-x"), 16, 29, -192], [sym("str-x"), 16, 28, 384], [sym("ldur-x"), 16, 29, -200], [sym("str-x"), 16, 28, 392], [sym("ldur-x"), 16, 29, -208], [sym("str-x"), 16, 28, 208], [sym("ldur-x"), 16, 29, -216], [sym("str-x"), 16, 28, 224], [sym("ldur-x"), 16, 29, -224], [sym("str-x"), 16, 28, 496], [sym("ldur-x"), 16, 29, -232], [sym("str-x"), 16, 28, 504], [sym("ldur-x"), 16, 29, -248], [sym("str-x"), 16, 28, 368], [sym("str-x"), 31, 28, 200], [sym("add-i12"), 16, 28, 15], [sym("ldr-x"), 16, 16, 4056], [sym("ldur-x"), 17, 29, -240], [sym("cmp-r"), 16, 17], [sym("bcond"), "ls", ".La_jit_noar1"], [sym("ldur-x"), 0, 29, -240], [sym("movz"), 1, 0, 0], [sym("bl"), "rt_arena_unwind_to_depth"], [sym("lbl"), ".La_jit_noar1"], [sym("adr-lbl"), 0, "a64_str_ok_raw"], [sym("movz"), 1, 2, 0], [sym("bl"), "rt_intern_buf"], [sym("stur-x"), 0, 29, -56], [sym("b"), ".La_jit_mkvec"], [sym("lbl"), "rt_sb_catch_a64"], [sym("stur-x"), 0, 29, -48], [sym("ldr-x"), 16, 31, 24], [sym("cmp-i"), 16, 2], [sym("bcond"), "ne", ".La_jit_c2"], [sym("ldr-x"), 16, 28, 368], [sym("cmp-i"), 16, 0], [sym("bcond"), "eq", ".La_jit_c2"], [sym("mov-rr"), 26, 16], [sym("lbl"), ".La_jit_c2"], [sym("ldur-x"), 16, 29, -152], [sym("str-x"), 16, 28, 320], [sym("ldur-x"), 16, 29, -160], [sym("str-x"), 16, 28, 344], [sym("ldur-x"), 16, 29, -168], [sym("str-x"), 16, 28, 352], [sym("ldur-x"), 16, 29, -176], [sym("str-x"), 16, 28, 360], [sym("ldur-x"), 16, 29, -184], [sym("str-x"), 16, 28, 376], [sym("ldur-x"), 16, 29, -192], [sym("str-x"), 16, 28, 384], [sym("ldur-x"), 16, 29, -200], [sym("str-x"), 16, 28, 392], [sym("ldur-x"), 16, 29, -208], [sym("str-x"), 16, 28, 208], [sym("ldur-x"), 16, 29, -216], [sym("str-x"), 16, 28, 224], [sym("ldur-x"), 16, 29, -224], [sym("str-x"), 16, 28, 496], [sym("ldur-x"), 16, 29, -232], [sym("str-x"), 16, 28, 504], [sym("ldur-x"), 16, 29, -248], [sym("str-x"), 16, 28, 368], [sym("str-x"), 31, 28, 200], [sym("add-i12"), 16, 28, 15], [sym("ldr-x"), 16, 16, 4056], [sym("ldur-x"), 17, 29, -240], [sym("cmp-r"), 16, 17], [sym("bcond"), "ls", ".La_jit_noar2"], [sym("ldur-x"), 0, 29, -240], [sym("movz"), 1, 0, 0], [sym("bl"), "rt_arena_unwind_to_depth"], [sym("lbl"), ".La_jit_noar2"], [sym("adr-lbl"), 0, "a64_str_err_raw"], [sym("movz"), 1, 3, 0], [sym("bl"), "rt_intern_buf"], [sym("stur-x"), 0, 29, -56], [sym("lbl"), ".La_jit_mkvec"], [sym("movz"), 0, 2, 0], [sym("sub-i"), 1, 29, 56], [sym("bl"), "rt_b_vec"], [sym("ldur-x"), 19, 29, -16], [sym("ldur-x"), 20, 29, -24], [sym("ldur-x"), 21, 29, -32], [sym("ldur-x"), 22, 29, -40], [sym("ldur-x"), 23, 29, -64], [sym("ldur-x"), 24, 29, -72], [sym("ldur-x"), 25, 29, -80], [sym("ldur-d"), 8, 29, -88], [sym("ldur-d"), 9, 29, -96], [sym("ldur-d"), 10, 29, -104], [sym("ldur-d"), 11, 29, -112], [sym("ldur-d"), 12, 29, -120], [sym("ldur-d"), 13, 29, -128], [sym("ldur-d"), 14, 29, -136], [sym("ldur-d"), 15, 29, -144], [sym("mov-rr"), 31, 29], [sym("ldp-post"), 29, 30, 31, 2], [sym("ret")], [sym("lbl"), "rt_sb_longjmp"], [sym("ldr-x"), 29, 28, 344], [sym("ldr-x"), 16, 28, 352], [sym("mov-rr"), 31, 16], [sym("ldr-x"), 23, 28, 376], [sym("ldr-x"), 24, 28, 384], [sym("ldr-x"), 25, 28, 392], [sym("ldr-x"), 16, 28, 360], [sym("br"), 16], [sym("lbl"), "rt_sha256_blocks_shani"], [sym("ret")]]

# Concatenate all hand-written AArch64 startup, GC, closure, thread, try/catch, and sandbox trampolines.
def xa_be_a64_trampoline_ir():
    return xa_append_fast(xa_be_a64_tramp_start_ir(), xa_append_fast(xa_be_a64_tramp_core_ir(), xa_append_fast(xa_be_a64_tramp_try_ir(), xa_be_a64_tramp_sb_ir())))

# Pure AArch64 initializer helpers (syms, bigs, quotes) without x86 codegen
# Emit startup code interning every static symbol literal via `rt_intern_buf` into its `xsym_*` global.
def xa_be_a64_init_syms_loop(symord, cmod, acc):
    if (symord is None):
        return acc
    else:
        ent = head(symord)
        sid = head(ent)
        nm = tail(ent)
        slbl = xa_obj_sym("xsym_", sid, cmod)
        nlbl = xa_obj_sym("xsymn_", sid, cmod)
        __th_1 = acc
        __th_2 = cons([sym("adr-lbl"), 0, nlbl], __th_1)
        __th_3 = xa_be_a64_emit_imm64_onto(1, al_len(nm), __th_2)
        __th_4 = cons([sym("bl"), "rt_intern_buf"], __th_3)
        __th_5 = cons([sym("adr-lbl"), 16, slbl], __th_4)
        __th_6 = cons([sym("str-x"), 0, 16, 0], __th_5)
        return xa_be_a64_init_syms_loop(tail(symord), cmod, __th_6)

# Emit startup code parsing every static bigint decimal literal via `rt_cstr_to_num` into its `xbig_*` global.
def xa_be_a64_init_bigs_loop(bigord, cmod, acc):
    if (bigord is None):
        return acc
    else:
        ent = head(bigord)
        bid = head(ent)
        dec = tail(ent)
        blbl = xa_obj_sym("xbig_", bid, cmod)
        nlbl = xa_obj_sym("xbign_", bid, cmod)
        __th_1 = acc
        __th_2 = cons([sym("adr-lbl"), 0, nlbl], __th_1)
        __th_3 = xa_be_a64_emit_imm64_onto(1, al_len(dec), __th_2)
        __th_4 = cons([sym("bl"), "rt_cstr_to_num"], __th_3)
        __th_5 = cons([sym("adr-lbl"), 16, blbl], __th_4)
        __th_6 = cons([sym("str-x"), 0, 16, 0], __th_5)
        return xa_be_a64_init_bigs_loop(tail(bigord), cmod, __th_6)

# Split a quoted list into reversed head elements and tail (stopping before `__xa_vec_lit`/`__xa_map_lit` markers).
def xa_be_a64_q_list_split(xs, acc):
    if (pairp(xs) is None):
        return cons(acc, xs)
    elif (symbolp(head(xs)) and (al_equal(str(head(xs)), "__xa_vec_lit") or al_equal(str(head(xs)), "__xa_map_lit"))):
        return cons(acc, xs)
    else:
        return xa_be_a64_q_list_split(tail(xs), cons(head(xs), acc))

# Return `2^64` as an f64 constant for pure-Lisp IEEE-754 exponent scaling.
def xa_be_a64_f64_two64():
    return (f64(4294967296) * f64(4294967296))

# Multiply an f64 by `2^k` in 64-bit and 1-bit steps without relying on C `libm` `ldexp`.
def xa_be_a64_f64_ldexp(x, k):
    if al_num_eq(k, 0):
        return x
    elif (k >= 64):
        return xa_be_a64_f64_ldexp((x * xa_be_a64_f64_two64()), al_wrap((k - 64)))
    elif (k >= 1):
        return xa_be_a64_f64_ldexp((x * f64(2)), al_wrap((k - 1)))
    elif (k <= -64):
        return xa_be_a64_f64_ldexp((x / xa_be_a64_f64_two64()), al_wrap((k + 64)))
    else:
        return xa_be_a64_f64_ldexp((x / f64(2)), al_wrap((k + 1)))

# Normalize a positive normal f64 into `[2^52, 2^53)` while tracking its biased IEEE-754 exponent.
def xa_be_a64_f64_scale_step(ax, e, lo, hi):
    if (ax < lo):
        return xa_be_a64_f64_scale_step((ax * f64(2)), al_wrap((e - 1)), lo, hi)
    elif (not (ax < hi)):
        return xa_be_a64_f64_scale_step((ax / f64(2)), al_wrap((e + 1)), lo, hi)
    else:
        return cons(ax, e)

# Pure-Lisp IEEE-754 binary64 serializer converting an f64 (including NaN, ±inf, -0.0, subnormals) to signed i64 bits.
def xa_be_a64_f64_to_bits(x):
    if (not al_num_eq(x, x)):
        return 9221120237041090560
    elif al_num_eq(x, f64("inf")):
        return 9218868437227405312
    elif al_num_eq(x, f64("-inf")):
        return -4503599627370496
    elif al_num_eq(x, f64(0)):
        if ((f64(1) / x) < f64(0)):
            return xa_be_a64_u64_to_i64(9223372036854775808)
        else:
            return 0
    else:
        sign = (1 if (x < f64(0)) else 0)
        ax = ((x * f64(-1)) if al_num_eq(sign, 1) else x)
        p52 = 4503599627370496
        min_norm = xa_be_a64_f64_ldexp(f64(1), -1022)
        sign_bit = (9223372036854775808 if al_num_eq(sign, 1) else 0)
        if (ax < min_norm):
            return xa_be_a64_u64_to_i64((sign_bit + f64_to_int(xa_be_a64_f64_ldexp(ax, 1074))))
        else:
            lo = f64(p52)
            hi = f64((p52 * 2))
            sc = xa_be_a64_f64_scale_step(ax, 1075, lo, hi)
            mant = f64_to_int(head(sc))
            exp = tail(sc)
            frac = (mant - p52)
            return xa_be_a64_u64_to_i64((sign_bit + ((exp * p52) + frac)))

# Emit startup code evaluating each element of a quoted vector into reverse-ordered GC slots.
def xa_be_a64_q_init_vec_loop(elems, slot, sub_slot, max_slot, cmod, acc):
    if (elems is None):
        return [max_slot, cmod, acc]
    else:
        r0 = xa_be_a64_init_qval(head(elems), sub_slot, max_slot, cmod, acc)
        m1 = nth(0, r0)
        cm1 = nth(1, r0)
        a1 = nth(2, r0)
        off = xa_be_a64_gc_slot_off(slot)
        a2 = xa_be_a64_emit_store_off_onto(sym("x"), 0, 29, off, 17, a1)
        return xa_be_a64_q_init_vec_loop(tail(elems), al_wrap((slot - 1)), sub_slot, m1, cm1, a2)

# Emit startup code building a quoted cons list right-to-left via `rt_b_cons` with GC-rooted tail.
def xa_be_a64_q_init_list_loop(revs, stail, slot, max_slot, cmod, acc):
    if (revs is None):
        return [max_slot, cmod, acc]
    else:
        r0 = xa_be_a64_init_qval(head(revs), slot, max_slot, cmod, acc)
        m1 = nth(0, r0)
        cm1 = nth(1, r0)
        a1 = nth(2, r0)
        toff = xa_be_a64_gc_slot_off(stail)
        a2 = xa_be_a64_emit_load_off_onto(sym("x"), 1, 29, toff, 17, a1)
        a3 = cons([sym("bl"), "rt_b_cons"], a2)
        if (tail(revs) is None):
            return [m1, cm1, a3]
        else:
            a4 = xa_be_a64_emit_store_off_onto(sym("x"), 0, 29, toff, 17, a3)
            return xa_be_a64_q_init_list_loop(tail(revs), stail, slot, m1, cm1, a4)

# Emit startup code constructing a quoted map literal from its pair alist via `rt_b_map_from_pairs`.
def xa_be_a64_init_qmap(qv, next_slot, max_slot, cmod, acc):
    r0 = xa_be_a64_init_qval(tail(qv), next_slot, max_slot, cmod, acc)
    return [nth(0, r0), nth(1, r0), cons([sym("bl"), "rt_b_map_from_pairs"], nth(2, r0))]

# Emit startup code constructing a quoted proper or dotted list in GC-rooted initializer slots.
def xa_be_a64_init_qlist(qv, next_slot, max_slot, cmod, acc):
    sp = xa_be_a64_q_list_split(qv, None)
    revs = head(sp)
    tail_2 = tail(sp)
    m0 = xa_be_a64_max2(max_slot, al_wrap((next_slot + 1)))
    rt = xa_be_a64_init_qval(tail_2, al_wrap((next_slot + 1)), m0, cmod, acc)
    toff = xa_be_a64_gc_slot_off(next_slot)
    a1 = xa_be_a64_emit_store_off_onto(sym("x"), 0, 29, toff, 17, nth(2, rt))
    return xa_be_a64_q_init_list_loop(revs, next_slot, al_wrap((next_slot + 1)), nth(0, rt), nth(1, rt), a1)

# Emit pure AArch64 startup IR materializing any quoted datum (nil, f64, fixnum/bigint, string, sym, vec, map, pair).
def xa_be_a64_init_qval(qv, next_slot, max_slot, cmod, acc):
    if (qv is None):
        return [max_slot, cmod, cons([sym("movz"), 0, 7, 0], acc)]
    elif f64p(qv):
        bits = xa_be_a64_f64_to_bits(qv)
        lp = xa_cmod_next_id(cmod)
        cm0 = tail(lp)
        lbl = xa_obj_sym("xba_df64_", head(lp), cm0)
        cm1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_cmod_emit_data([46, bits], __th_4))(xa_cmod_emit_data([46, 4312], __th_3)))(xa_cmod_emit_data([0, lbl], __th_2)))(xa_cmod_emit_data([50], __th_1)))(cm0)
        a1 = cons([sym("add-i"), 0, 0, 5], cons([sym("adr-lbl"), 0, lbl], acc))
        return [max_slot, cm1, a1]
    elif numberp(qv):
        if al_truthy(xa_be_a64_fixnum_fits(qv)):
            return [max_slot, cmod, xa_be_a64_emit_imm64_onto(0, (qv * 8), acc)]
        else:
            pr = xa_cmod_intern_big(number_to_string(qv), cmod)
            cm1 = tail(pr)
            lbl = xa_obj_sym("xbig_", head(pr), cm1)
            a1 = cons([sym("ldr-x"), 0, 0, 0], cons([sym("adr-lbl"), 0, lbl], acc))
            return [max_slot, cm1, a1]
    elif stringp(qv):
        if al_num_eq(al_len(qv), 0):
            return [max_slot, cmod, cons([sym("ldr-x"), 0, 0, 0], cons([sym("adr-lbl"), 0, "rt_val_empty_str"], acc))]
        else:
            pr = xa_cmod_intern_str(qv, cmod)
            cm1 = tail(pr)
            lbl = xa_obj_sym("xstr_", head(pr), cm1)
            a1 = cons([sym("add-i"), 0, 0, 2], cons([sym("adr-lbl"), 0, lbl], acc))
            return [max_slot, cm1, a1]
    elif symbolp(qv):
        low = string_downcase(str(qv))
        if al_equal(low, "t"):
            return [max_slot, cmod, cons([sym("ldr-x"), 0, 0, 0], cons([sym("adr-lbl"), 0, "rt_val_t"], acc))]
        else:
            pr = xa_cmod_intern_sym(low, cmod)
            cm1 = tail(pr)
            lbl = xa_obj_sym("xsym_", head(pr), cm1)
            a1 = cons([sym("ldr-x"), 0, 0, 0], cons([sym("adr-lbl"), 0, lbl], acc))
            return [max_slot, cm1, a1]
    elif (not pairp(qv)):
        raise RuntimeError(("Unsupported A64 quoted literal: " + format_sexp(qv)))
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
        elems = tail(qv)
        n = xa_list_len(elems)
        if al_num_eq(n, 0):
            return [max_slot, cmod, (lambda __th_1: (lambda __th_2: (lambda __th_3: cons([sym("bl"), "rt_b_vec"], __th_3))(cons([sym("movz"), 1, 0, 0], __th_2)))(cons([sym("movz"), 0, 0, 0], __th_1)))(acc)]
        else:
            sub_slot = al_wrap((next_slot + n))
            topsl = al_wrap((sub_slot - 1))
            m1 = xa_be_a64_max2(max_slot, sub_slot)
            rv = xa_be_a64_q_init_vec_loop(elems, topsl, sub_slot, m1, cmod, acc)
            toff = xa_be_a64_gc_slot_off(topsl)
            __th_1 = rv
            __th_2 = nth(2, __th_1)
            __th_3 = xa_be_a64_emit_imm64_onto(0, n, __th_2)
            __th_4 = xa_be_a64_emit_add_off_onto(1, 29, toff, 17, __th_3)
            __th_5 = cons([sym("bl"), "rt_b_vec"], __th_4)
            return [nth(0, rv), nth(1, rv), __th_5]
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_map_lit")):
        return xa_be_a64_init_qmap(qv, next_slot, max_slot, cmod, acc)
    else:
        return xa_be_a64_init_qlist(qv, next_slot, max_slot, cmod, acc)

# Emit startup code initializing every `xq_*` quoted constant global while tracking peak GC slot depth.
def xa_be_a64_init_quotes_loop(quos, max_slot, cmod, acc):
    if (quos is None):
        return [max_slot, cmod, acc]
    else:
        ent = head(quos)
        qid = head(ent)
        qv = tail(ent)
        r0 = xa_be_a64_init_qval(qv, 0, max_slot, cmod, acc)
        m1 = nth(0, r0)
        cm1 = nth(1, r0)
        qlbl = xa_obj_sym("xq_", qid, cm1)
        __th_1 = cons([sym("adr-lbl"), 16, qlbl], nth(2, r0))
        __th_2 = cons([sym("str-x"), 0, 16, 0], __th_1)
        return xa_be_a64_init_quotes_loop(tail(quos), m1, cm1, __th_2)

# Synthesize module init IR under `initlbl` (counted GC frame, symbol/bigint/quote init, optional sandbox guard);
# for XAO units, split `top-fn` invocation into `xa_top_<objid>` so the linker freezes all units' constants first.
def xa_be_a64_init_program_ir_as(initlbl, allowskip, cmod, top_fn, fn_lbl_map):
    qr = xa_be_a64_init_quotes_loop(reverse(xa_cmod_xcmquos(cmod)), 0, cmod, None)
    nq0 = nth(0, qr)
    cmod1 = nth(1, qr)
    quocode_rev = nth(2, qr)
    nslots = (al_wrap((nq0 + 1)) if al_num_eq((al_wrap((1 + nq0)) % 2), 1) else nq0)
    tot_below = al_wrap((8 * al_wrap((1 + nslots))))
    sb_p = xa_cmod_sandbox_p(cmod1)
    _sb_fchk = (raise_err("Sandbox frame size limit exceeded") if (al_truthy(sb_p) and (tot_below > 32768)) else True)
    symbig_rev = (lambda __th_1: (lambda __th_2: xa_be_a64_init_bigs_loop(reverse(xa_cmod_xcmbigord(cmod1)), cmod1, __th_2))(xa_be_a64_init_syms_loop(reverse(xa_cmod_xcmsymord(cmod1)), cmod1, __th_1)))(None)
    st0 = [None, None, cmod1]
    st0a = xa_be_a64_emit([sym("lbl"), initlbl], st0)
    st0b = ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: xa_be_a64_emit_sb_fuel(__th_4))(xa_be_a64_emit([sym("bcond"), "ls", "rt_sb_stack_err"], __th_3)))(xa_be_a64_emit([sym("cmp-sp"), 31, 16], __th_2)))(xa_be_a64_emit([sym("ldr-x"), 16, 28, 504], __th_1)))(st0a) if al_truthy(sb_p) else st0a)
    st1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: xa_be_a64_init_nil_slots_loop(0, nslots, __th_7))(xa_be_a64_emit([sym("movz"), 16, 7, 0], __th_6)))(xa_be_a64_emit([sym("stur-x"), 16, 29, -8], __th_5)))(xa_be_a64_emit_imm64(16, nslots, __th_4)))(xa_be_a64_sub_sp(tot_below, __th_3)))(xa_be_a64_emit([sym("mov-rr"), 29, 31], __th_2)))(xa_be_a64_emit([sym("stp-pre"), 29, 30, 31, -2], __th_1)))(st0b)
    st2 = [xa_rev_prepend(reverse(quocode_rev), xa_rev_prepend(reverse(symbig_rev), nth(0, st1))), None, cmod1]
    split_xao = ((al_bool((sb_p is None)) and al_bool((not al_equal(initlbl, "xa_init_program")))) if al_truthy(allowskip) else None)
    has_top = (al_bool((not (xa_cmod_xcmtops(cmod1) is None))) or (al_bool((not (fn_lbl_map is None))) and al_bool((top_fn in fn_lbl_map))))
    skip_lbl = (".La_skip_top" if al_equal(al_len(xa_cmod_xcmobjpfx(cmod1)), 0) else (".La_skip_top_" + xa_cmod_xcmobjpfx(cmod1)))
    st4 = ((lambda st_end: ((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: (lambda __th_7: (lambda __th_8: (lambda __th_9: (lambda __th_10: (lambda __th_11: (lambda __th_12: (lambda __th_13: (lambda __th_14: (lambda __th_15: xa_be_a64_emit([sym("ret")], __th_15))(xa_be_a64_emit([sym("ldp-post"), 29, 30, 31, 2], __th_14)))(xa_be_a64_emit([sym("mov-rr"), 31, 29], __th_13)))(xa_be_a64_emit([sym("lbl"), skip_lbl], __th_12)))(xa_be_a64_emit([sym("bl"), xa_be_a64_fn_lbl(top_fn, fn_lbl_map)], __th_11)))(xa_be_a64_emit([sym("bcond"), "ne", skip_lbl], __th_10)))(xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_9)))(xa_be_a64_emit([sym("ldr-x"), 16, 16, 0], __th_8)))(xa_be_a64_emit([sym("adr-lbl"), 16, "rt_opt_sbworker"], __th_7)))(xa_be_a64_emit([sym("stur-x"), 16, 29, -8], __th_6)))(xa_be_a64_emit([sym("movz"), 16, 0, 0], __th_5)))(xa_be_a64_emit([sym("sub-i"), 31, 31, 16], __th_4)))(xa_be_a64_emit([sym("mov-rr"), 29, 31], __th_3)))(xa_be_a64_emit([sym("stp-pre"), 29, 30, 31, -2], __th_2)))(xa_be_a64_emit([sym("lbl"), ("xa_top_" + xa_cmod_xcmobjpfx(cmod1))], __th_1)))(st_end) if al_truthy(has_top) else st_end))((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("ret")], __th_3))(xa_be_a64_emit([sym("ldp-post"), 29, 30, 31, 2], __th_2)))(xa_be_a64_emit([sym("mov-rr"), 31, 29], __th_1)))(st2)) if al_truthy(split_xao) else (lambda st2b: (lambda st3: (lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_emit([sym("ret")], __th_3))(xa_be_a64_emit([sym("ldp-post"), 29, 30, 31, 2], __th_2)))(xa_be_a64_emit([sym("mov-rr"), 31, 29], __th_1)))(st3))((((lambda __th_1: (lambda __th_2: (lambda __th_3: (lambda __th_4: (lambda __th_5: (lambda __th_6: xa_be_a64_emit([sym("lbl"), skip_lbl], __th_6))(xa_be_a64_emit([sym("bl"), xa_be_a64_fn_lbl(top_fn, fn_lbl_map)], __th_5)))(xa_be_a64_emit([sym("bcond"), "ne", skip_lbl], __th_4)))(xa_be_a64_emit([sym("cmp-i"), 16, 0], __th_3)))(xa_be_a64_emit([sym("ldr-x"), 16, 16, 0], __th_2)))(xa_be_a64_emit([sym("adr-lbl"), 16, "rt_opt_sbworker"], __th_1)))(st2b) if (al_truthy(allowskip) and (sb_p is None)) else xa_be_a64_emit([sym("bl"), xa_be_a64_fn_lbl(top_fn, fn_lbl_map)], st2b)) if al_truthy(has_top) else st2b)))((xa_be_a64_emit([sym("bl"), "rt_freeze_const_globals"], st2) if (al_truthy(allowskip) and (sb_p is None) and al_equal(initlbl, "xa_init_program")) else st2)))
    return cons(cmod1, reverse(nth(0, st4)))

# Synthesize the standard `xa_init_program` initializer with sandbox-worker top-level skip enabled.
def xa_be_a64_init_program_ir(cmod, top_fn, fn_lbl_map):
    return xa_be_a64_init_program_ir_as("xa_init_program", True, cmod, top_fn, fn_lbl_map)

# Demand-driven runtime call-graph shaker: keeps only rt-mod functions reachable from
# user-lmod + extra-roots + core GC/error/string/symbol runtime routines.
# Resolve a `h.clo.new` target (including `__xa_b_*` builtins) into its runtime function and closure labels for shaking.
def xa_be_a64_shake_add_clo_ref(cname, acc):
    subnm = (al_sub(cname, 7, al_len(cname)) if ((al_len(cname) >= 7) and al_equal(al_sub(cname, 0, 7), "__xa_b_")) else cname)
    bi = xa_builtin_info(subnm)
    if (bi is None):
        return cons(cname, acc)
    else:
        return cons(nth(1, bi), cons(nth(2, bi), acc))

# Extract all runtime symbol references implied by one AIR instruction (calls, closures, allocs, traps, ryu).
def xa_be_a64_shake_fn_refs_inst(ins, acc):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")):
        cn = xa_air_v_callee_name(args)
        if al_equal(cn, "rt_f64_to_str_raw"):
            return cons("rt_ryu_format", cons(cn, acc))
        else:
            return cons(cn, acc)
    elif al_equal(op, "l.sym.addr"):
        return cons(str(xa_air_v_op_arg1(nth(0, args))), acc)
    elif al_equal(op, "h.clo.new"):
        acc1 = (cons("rt_alloc_clo", acc) if (xa_list_len(args) > 1) else acc)
        return xa_be_a64_shake_add_clo_ref(xa_air_v_callee_name(args), acc1)
    elif al_equal(op, "h.const"):
        if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))):
            return cons(str(xa_air_v_op_arg1(head(args))), acc)
        else:
            return acc
    elif al_equal(op, "h.arena.enter"):
        return cons("rt_arena_enter", acc)
    elif al_equal(op, "h.arena.exit"):
        return cons("rt_arena_exit", cons("rt_arena_exit_mv", acc))
    elif al_equal(op, "h.catch.enter"):
        return cons("rt_err_catch_depth", acc)
    elif (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")):
        return cons("rt_call_clo", acc)
    elif (al_equal(op, "l.alloc") or al_equal(op, "l.alloc.fill")):
        return cons("rt_alloc", cons("rt_alloc_slow", cons("rt_rem_slot", acc)))
    elif al_equal(op, "l.store.wb"):
        return cons("rt_rem_slot", acc)
    elif (al_equal(op, "l.sdiv") or al_equal(op, "l.udiv") or al_equal(op, "l.srem") or al_equal(op, "l.urem")):
        return cons("rt_div_zero", acc)
    else:
        return acc

# Extract all runtime symbol references implied by one AIR terminator (tailcalls, catch-ret, traps, unreachable).
def xa_be_a64_shake_fn_refs_term(tm, acc):
    if (tm is None):
        return acc
    else:
        op = str(xa_air_term_op(tm))
        args = xa_air_term_args(tm)
        if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt")):
            cn = xa_air_v_callee_name(args)
            if al_equal(cn, "rt_f64_to_str_raw"):
                return cons("rt_ryu_format", cons(cn, acc))
            else:
                return cons(cn, acc)
        elif al_equal(op, "tailcall.clo"):
            return cons("rt_call_clo", acc)
        elif al_equal(op, "h.catch-ret"):
            return cons("rt_arena_unwind_to", cons("rt_unwind_return", acc))
        elif al_equal(op, "trap"):
            if pairp(args):
                kind = str(xa_air_v_op_arg1(head(args)))
                return cons(("rt_b_error" if al_equal(kind, "user") else xa_be_a64_trap_label(kind)), acc)
            else:
                return acc
        elif al_equal(op, "unreachable"):
            return cons("rt_err_type", acc)
        else:
            return acc

# Scan all instructions in a block and accumulate referenced runtime symbols.
def xa_be_a64_shake_scan_insts(insts, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_be_a64_shake_scan_insts(insts, al_wrap((i + 1)), n, xa_be_a64_shake_fn_refs_inst(xa_air_v_inst_at(insts, i), acc))

# Scan all blocks and terminators of a function to gather outgoing runtime symbol references.
def xa_be_a64_shake_scan_blks(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        blk = xa_air_v_blk_at(blks, i)
        insts = xa_air_blk_insts(blk)
        __th_1 = acc
        __th_2 = xa_be_a64_shake_scan_insts(insts, 0, xa_air_v_ninsts(insts), __th_1)
        __th_3 = xa_be_a64_shake_fn_refs_term(xa_air_blk_term(blk), __th_2)
        return xa_be_a64_shake_scan_blks(blks, al_wrap((i + 1)), n, __th_3)

# Collect all runtime symbol references across every function in a module.
def xa_be_a64_shake_scan_mod_fns(fns, acc):
    if (fns is None):
        return acc
    else:
        return xa_be_a64_shake_scan_mod_fns(tail(fns), xa_be_a64_shake_scan_blks(xa_air_fn_blocks(head(fns)), 0, xa_air_v_nblks(xa_air_fn_blocks(head(fns))), acc))

# Map each `(entry ...)` alias of a runtime function back to its canonical function name.
def xa_be_a64_shake_reg_aliases(aliases, canon, alias_m):
    if (aliases is None):
        return alias_m
    else:
        return xa_be_a64_shake_reg_aliases(tail(aliases), canon, map_put(alias_m, head(aliases), canon))

# Index runtime functions by name and entry alias, and collect all `rt_err_*` handlers as permanent roots.
def xa_be_a64_shake_build_rt_maps(fns, fn_m, alias_m, always_acc):
    if (fns is None):
        return [fn_m, alias_m, always_acc]
    else:
        fn = head(fns)
        nm = xa_air_fn_name(fn)
        aliases = xa_be_a64_fn_entry_aliases(xa_air_fn_attrs(fn), None)
        fn_m1 = map_put(fn_m, nm, fn)
        alias_m1 = xa_be_a64_shake_reg_aliases(aliases, nm, map_put(alias_m, nm, nm))
        alw1 = (cons(nm, always_acc) if ((al_len(nm) >= 7) and al_equal(al_sub(nm, 0, 7), "rt_err_")) else always_acc)
        return xa_be_a64_shake_build_rt_maps(tail(fns), fn_m1, alias_m1, alw1)

# BFS/worklist reachability closure over runtime functions starting from user/core/extra roots.
def xa_be_a64_shake_worklist(wl, visited, alias_m, fn_m):
    if (wl is None):
        return visited
    else:
        sym_2 = head(wl)
        rest = tail(wl)
        cname = (alias_m.get(sym_2) if stringp(sym_2) else None)
        if (cname is None):
            return xa_be_a64_shake_worklist(rest, visited, alias_m, fn_m)
        elif (cname in visited):
            return xa_be_a64_shake_worklist(rest, visited, alias_m, fn_m)
        else:
            visited1 = map_put(visited, cname, True)
            fn = fn_m.get(cname)
            blks = (None if (fn is None) else xa_air_fn_blocks(fn))
            refs = (None if (blks is None) else xa_be_a64_shake_scan_blks(blks, 0, xa_air_v_nblks(blks), None))
            return xa_be_a64_shake_worklist(xa_rev_prepend(refs, rest), visited1, alias_m, fn_m)

# Filter a runtime module's function list down to those marked reachable in `visited`.
def xa_be_a64_shake_filter_fns(fns, visited, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        return xa_be_a64_shake_filter_fns(tail(fns), visited, (cons(fn, acc) if (xa_air_fn_name(fn) in visited) else acc))

# Tree-shake the AArch64 AIR runtime module, retaining only functions reachable from user code and core roots.
def xa_be_a64_shake_rt_fns(user_lmod, rt_mod, extra_roots):
    rt_fns = xa_air_mod_funcs(rt_mod)
    maps = xa_be_a64_shake_build_rt_maps(rt_fns, {}, {}, None)
    fn_m = nth(0, maps)
    alias_m = nth(1, maps)
    err_roots = nth(2, maps)
    core_roots = ["rt_alloc_slow", "rt_gc_run", "rt_gc_copy", "rt_gc_scan_obj", "rt_gc_scan_range", "rt_gc_sweep_syms", "rt_gc_grow_for", "rt_intern_buf", "rt_b_string_to_symbol", "rt_str_alloc", "rt_sb_stack_err", "rt_div_zero", "rt_prim_oob", "rt_b_error", "rt_fatal_str", "rt_err_notfn", "rt_err_arity", "rt_err_arity_clo", "rt_err_type", "rt_err_i64_val", "rt_err_catch_depth"]
    u_refs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(user_lmod), None)
    wl0 = xa_rev_prepend(err_roots, xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs)))
    visited = xa_be_a64_shake_worklist(wl0, {}, alias_m, fn_m)
    kept_fns = xa_be_a64_shake_filter_fns(rt_fns, visited, None)
    return xa_air_mk_mod(xa_air_mod_name(rt_mod), xa_air_mod_data(rt_mod), kept_fns, xa_air_mod_attrs(rt_mod))

# Map referenced builtin closure labels to their underlying runtime implementation function labels.
def xa_be_a64_collect_bclo_flbls(refs, bclo_tbl, acc):
    if (refs is None):
        return acc
    else:
        ent = bclo_tbl.get(head(refs))
        if (ent is None):
            return xa_be_a64_collect_bclo_flbls(tail(refs), bclo_tbl, acc)
        else:
            return xa_be_a64_collect_bclo_flbls(tail(refs), bclo_tbl, cons(nth(0, ent), acc))

# Deduplicate a list of builtin closure labels while preserving first-seen order.
def xa_be_a64_merge_bclos_loop(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if (not (x in seen)):
            return xa_be_a64_merge_bclos_loop(tail(xs), map_put(seen, x, True), cons(x, acc))
        else:
            return xa_be_a64_merge_bclos_loop(tail(xs), seen, acc)

# Union and deduplicate two lists of referenced builtin closure labels.
def xa_be_a64_merge_bclos(a, b):
    return xa_be_a64_merge_bclos_loop(xa_append_fast(a, b), {}, None)

# Insert every `'lbl` definition from an AArch64 code/data form list into a symbol set.
def xa_be_a64_collect_lbls_into(forms, tbl):
    if (forms is None):
        return tbl
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("lbl")) and (not (nth(1, f) is None))):
            return xa_be_a64_collect_lbls_into(tail(forms), map_put(tbl, nth(1, f), True))
        else:
            return xa_be_a64_collect_lbls_into(tail(forms), tbl)

# Assemble the required runtime shaker roots for `_start`/trampolines, builtin closures, quotes/bigints, and optional JIT.
def xa_be_a64_extra_roots(cmod0c, bclo_flbls, uses_jit_p):
    base_roots = ["rt_gc_run", "rt_intern_buf", "rt_err_notfn", "rt_err_arity", "rt_err_arity_clo", "rt_err_type", "rt_err_i64_val", "rt_err_catch_depth", "rt_err_not_vec", "rt_fatal_str", "rt_b_vec", "rt_arena_unwind_to", "rt_arena_unwind_to_depth", "rt_sigaction_ign_pipe", "rt_init_main_stk", "rt_w1s_init_heap", "rt_freeze_const_globals", "rt_find_export", "rt_b_format_sexp", "rt_write_cstr", "rt_b_string_to_number", "rt_w1s_str_from_cstr", "rt_b_cons", "rt_b_reverse", "rt_b_parse_lisp", "rt_cli_args_list", "rt_b_car", "rt_b_cdr", "rt_apply_list", "rt_sb_stack_err", "rt_cli_file_arg", "rt_cli_aln_file_arg", "rt_cli_aln_manifest", "rt_cli_env_telemetry", "rt_cli_validate_flags", "rt_cli_run_repl", "rt_cli_run_comp_daemon", "rt_cli_emit_result", "rt_print_profile"]
    jit_roots = (cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", base_roots))) if al_truthy(uses_jit_p) else base_roots)
    r0 = xa_rev_prepend(bclo_flbls, jit_roots)
    r1 = (r0 if (xa_cmod_xcmbigord(cmod0c) is None) else cons("rt_cstr_to_num", r0))
    r2 = (r1 if (xa_cmod_xcmquos(cmod0c) is None) else cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_cstr_to_num", r1))))
    return r2

# Emit minimal exit/ret stubs for `rt_sandbox_worker_main` / `rt_w2s_jit_cli_*` when JIT was shaken out.
def xa_be_a64_unused_jit_cli_stubs(rt_mod):
    fns = xa_air_mod_funcs(rt_mod)
    s0 = ([[sym("lbl"), "rt_sandbox_worker_main"], [sym("movz"), 0, 1, 0], [sym("movz"), 8, 94, 0], [sym("svc"), 0]] if (xa_air_rt_find_fn(fns, "rt_sandbox_worker_main") is None) else None)
    s1 = (cons([sym("lbl"), "rt_w2s_jit_cli_exec"], cons([sym("movz"), 0, 1, 0], cons([sym("movz"), 8, 94, 0], cons([sym("svc"), 0], s0)))) if (xa_air_rt_find_fn(fns, "rt_w2s_jit_cli_exec") is None) else s0)
    s2 = (cons([sym("lbl"), "rt_w2s_jit_cli_cleanup"], cons([sym("ret")], s1)) if (xa_air_rt_find_fn(fns, "rt_w2s_jit_cli_cleanup") is None) else s1)
    return s2

# Insert a chunk's string symbol definitions into a defined-label lookup set.
def xa_be_a64_collect_sdefs_into(sdefs, tbl):
    if (sdefs is None):
        return tbl
    else:
        return xa_be_a64_collect_sdefs_into(tail(sdefs), map_put(tbl, head(head(sdefs)), True))

# Gather all string symbol definitions across a list of packed code chunks.
def xa_be_a64_collect_chunks_lbls(chunks, tbl):
    if (chunks is None):
        return tbl
    else:
        return xa_be_a64_collect_chunks_lbls(tail(chunks), xa_be_a64_collect_sdefs_into(nth(3, head(chunks)), tbl))

# Compile the shaken runtime, synthesize `xa_init_program` and JIT symtab, and link user+runtime+top chunks into ELF64.
def xa_be_a64_finish_elf_from_user_opts(u_chunks, top_chunks, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map0):
    bclo_tbl = xa_air_rt_bclo_table()
    rt_mod = head(rt_pr)
    rt_fn_lbl_map = tail(rt_pr)
    bclo_refs = (map_keys(bclo_tbl) if al_truthy(uses_jit_p) else xa_be_a64_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod0c)))
    rt_mod_data = xa_air_mod_data(rt_mod)
    rt_dm = xa_be_a64_build_data_map_loop(rt_mod_data, {})
    cmod0p = xa_air_preintern_data_loop(rt_mod_data, cmod0c)
    rt_res = xa_be_a64_compile_mod_packed_par(xa_air_mod_funcs(rt_mod), rt_fn_lbl_map, rt_dm, cmod0p, None, None)
    rt_pl = (raise_err(tail(rt_res)) if al_truthy(xa_air_err_p(rt_res)) else tail(rt_res))
    rt_chunks = nth(0, rt_pl)
    cmod1 = xa_be_a64_cmod_reset_code(nth(1, rt_pl))
    ipr = xa_be_a64_init_program_ir(cmod1, top_fn, fn_lbl_map0)
    modf = head(ipr)
    init_ir = tail(ipr)
    bclo_refs_f = (bclo_refs if al_truthy(uses_jit_p) else xa_be_a64_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf)))
    jit_stubs = xa_be_a64_unused_jit_cli_stubs(rt_mod)
    pfx_ir = xa_append_fast(xa_be_a64_trampoline_ir(), jit_stubs)
    pfx_chunk = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(pfx_ir, 0, xa_be_a64_stream_new(0, None)))
    init_chunk = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(init_ir, 0, xa_be_a64_stream_new(0, None)))
    jit_syms = ((lambda rt_data0: (lambda def_lbls: xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None))((lambda __th_1: (lambda __th_2: (lambda __th_3: xa_be_a64_collect_lbls_into(rt_data0, __th_3))(xa_be_a64_collect_chunks_lbls(rt_chunks, __th_2)))(xa_be_a64_collect_sdefs_into(nth(3, pfx_chunk), __th_1)))(map_put({}, "xa_bss_base", True))))(xa_be_a64_rt_data_for_opts(bclo_refs_f, None)) if al_truthy(uses_jit_p) else None)
    code_chunks = cons(pfx_chunk, xa_append_fast(rt_chunks, xa_append_fast(u_chunks, cons(init_chunk, top_chunks))))
    udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(modf), None)
    data_forms = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs_f, jit_syms), udata)
    jit_note_p = (xa_str_in_list_p("xa-jit-compile", xa_export_names_for(modf)) if al_truthy(uses_jit_p) else None)
    return xa_be_a64_par_merge_packed_opts(code_chunks, data_forms, 0, jit_note_p)

# Link compiled user chunks into an AArch64 ELF64 binary with no separate post-init top chunks.
def xa_be_a64_finish_elf_from_user(u_chunks, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map0):
    return xa_be_a64_finish_elf_from_user_opts(u_chunks, None, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map0)

# Merge the top-init fused worker result into the main AArch64 fused payload while keeping its code chunks separate.
def xa_be_a64_merge_top_fused(top_res, mpl, new_id):
    if (top_res is None):
        return [None, nth(1, mpl), nth(2, mpl), nth(3, mpl), nth(4, mpl)]
    elif al_truthy(xa_air_err_p(top_res)):
        raise RuntimeError(tail(top_res))
    else:
        cmod = nth(1, mpl)
        m2 = xa_be_a64_par_merge_fused_res([top_res], 0, 1, cmod, new_id, None, reverse(nth(2, mpl)), nth(3, mpl), nth(4, mpl), xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod))
        if al_truthy(xa_air_err_p(m2)):
            raise RuntimeError(tail(m2))
        else:
            return tail(m2)

# Select the full AArch64 runtime when JIT is used, else tree-shake it (re-including sandbox worker if isolated sandbox is live).
def xa_be_a64_shake_rt_for(uses_jit_p, lmod, extra_roots):
    if al_truthy(uses_jit_p):
        return xa_air_rt_full_mod_and_lbl_map("aarch64")
    else:
        pr1 = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", lmod, extra_roots, None)
        if ((not (xa_air_rt_find_fn(xa_air_mod_funcs(head(pr1)), "rt_b_xa_jit_sandbox_isolated") is None)) and (xa_air_rt_find_fn(xa_air_mod_funcs(head(pr1)), "rt_sandbox_worker_main") is None)):
            return xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", lmod, cons("rt_sandbox_worker_main", extra_roots), None)
        else:
            return pr1

# End-to-end Linux AArch64 static ELF64 compiler from Alien AST forms (fused parallel pipeline for >=64 defs)
# honoring `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
# !caps: (!jit !io !try)
def xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    cmod0 = xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, True)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    sb = xa_cmod_sandbox_p(cmod0)
    bclo_tbl = xa_air_rt_bclo_table()
    if ((sb is None) and (n_f0 >= 64)):
        sr = xa_air_l_scan_cmod(cmod0, top_fn, None)
        if al_truthy(xa_air_err_p(sr)):
            raise RuntimeError(tail(sr))
        else:
            fn_sigs = nth(0, tail(sr))
            d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None)
            defs = head(d_sp)
            top_defs = tail(d_sp)
            n_defs = xa_list_len(defs)
            nworkers = (8 if (n_f0 >= 160) else 4)
            qd = al_div(n_defs, nworkers)
            rd = (n_defs % nworkers)
            cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0))
            cmodw = xa_be_a64_cmod_chunk_init(cmodp, 0)
            id0 = xa_cmod_xcmid(cmodp)
            tasks = xa_be_a64_split_fused_chunks_loop(defs, 0, nworkers, qd, rd, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, prof, None)
            res_vec = pmap_vec(xa_be_a64_par_fused_chunk, tasks)
            top_res = (None if (top_defs is None) else xa_be_a64_par_fused_chunk([nworkers, (id0 + ((nworkers + 1) * 10000000)), ((nworkers + 1) * 1000000), top_defs, cmodw, fn_sigs, fn_lbl_map0, top_fn, prof]))
            new_id = (id0 + ((nworkers + 2) * 10000000))
            mres = xa_be_a64_par_merge_fused_res(res_vec, 0, nworkers, cmodp, new_id, None, None, None, None, xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp))
            mpl0 = (raise_err(tail(mres)) if al_truthy(xa_air_err_p(mres)) else tail(mres))
            mpl = xa_be_a64_merge_top_fused(top_res, mpl0, new_id)
            u_chunks = nth(0, mpl0)
            top_chunks = nth(0, mpl)
            cmod0c = nth(1, mpl)
            u_refs = nth(2, mpl)
            bclo_refs0 = nth(3, mpl)
            uses_jit_p = nth(4, mpl)
            bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None)
            extra_roots = xa_append_fast(u_refs, xa_be_a64_extra_roots(cmod0c, bclo_flbls, uses_jit_p))
            rt_pr = xa_be_a64_shake_rt_for(uses_jit_p, None, extra_roots)
            return xa_be_a64_finish_elf_from_user_opts(u_chunks, top_chunks, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map0)
    else:
        lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
        hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
        hfuncs0 = xa_air_mod_funcs(hmod)
        mod_data = xa_air_mod_data(hmod)
        fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
        lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod0), xa_cmod_xcmdata(cmod0))
        cmod0b = xa_be_a64_cmod_set_data(cmod0, lam_dacc)
        cmod0p = xa_air_preintern_data_loop(mod_data, cmod0b)
        data_map = xa_be_a64_build_data_map_loop(mod_data, {})
        no_inl = (al_bool((not (prof is None))) or al_bool((not (xa_cmod_trace_fn(cmod0) is None))))
        lmod = xa_air_opt_compile_hmod_opts(None, hmod, no_inl)
        lfuncs0 = xa_air_mod_funcs(lmod)
        lfuncs = (lfuncs0 if (prof is None) else xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0p), top_fn, None))
        f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0p), None, None)
        u_res = xa_be_a64_compile_mod_packed_par(head(f_sp), fn_lbl_map, data_map, cmod0p, None, None)
        u_pl = (raise_err(tail(u_res)) if al_truthy(xa_air_err_p(u_res)) else tail(u_res))
        u_chunks = nth(0, u_pl)
        cmod0c1 = nth(1, u_pl)
        t_res = (xa_air_ok([None, cmod0c1]) if (tail(f_sp) is None) else xa_be_a64_compile_mod_packed_par(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None))
        t_pl = (raise_err(tail(t_res)) if al_truthy(xa_air_err_p(t_res)) else tail(t_res))
        top_chunks = nth(0, t_pl)
        cmod0c = nth(1, t_pl)
        uses_jit_p = xa_air_rt_mod_uses_jit_p(lmod)
        bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0c)
        bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None)
        extra_roots = xa_be_a64_extra_roots(cmod0c, bclo_flbls, uses_jit_p)
        rt_pr = xa_be_a64_shake_rt_for(uses_jit_p, lmod, extra_roots)
        return xa_be_a64_finish_elf_from_user_opts(u_chunks, top_chunks, cmod0c, uses_jit_p, bclo_refs0, rt_pr, top_fn, fn_lbl_map)

# Default-option AArch64 AIR ELF64 build (no profiling, contracts, or tracing).
# !caps: (!jit !io !try)
def xa_be_a64_build_elf_from_air(forms, caps_str, shk, pure, o2):
    return xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, None, pure, o2, None, None)

# Compile Alien AST forms to a packed Linux AArch64 ELF64 image with default full-caps, shaken, pure settings.
# !caps: (!jit !io !try)
def xa_be_a64_compile_elf_packed(forms):
    return xa_be_a64_build_elf_from_air(forms, "all", True, True, None)

# Read an `.aln` source file, compile it to a standalone Linux AArch64 ELF64 binary, and write it to disk.
# !caps: (!jit !fs !io !try)
def xa_be_a64_compile_to_elf_file(aln_path, out_elf_path):
    src = read_file(aln_path)
    forms = xa_std_parse_lisp(src)
    packed = xa_be_a64_build_elf_from_air(forms, "all", True, True, None)
    return xa_write_elf_raw(out_elf_path, packed)

# Build a fast lookup map from host runtime symbol names to absolute 64-bit addresses for JIT linking.
def xa_be_a64_jit_ext_tbl(symalist, tbl):
    if (symalist is None):
        return tbl
    else:
        ent = head(symalist)
        return xa_be_a64_jit_ext_tbl(tail(symalist), map_put(tbl, head(ent), tail(ent)))

# Look up an external host runtime symbol address in `ext-tbl`, erroring if unresolved.
def xa_be_a64_jit_lookup_ext(sym_2, ext_tbl):
    hit = ext_tbl.get(sym_2)
    if (hit is None):
        raise RuntimeError(("Unknown AArch64 JIT symbol: " + str(sym_2)))
    else:
        return hit

# Emit a fixed `movz`/`movk` sequence materializing a 48/64-bit absolute host address into `rd`.
def xa_be_a64_jit_emit_mov64_onto(rd, addr, acc):
    w0 = (addr & 65535)
    w1 = ((addr >> 16) & 65535)
    w2 = ((addr >> 32) & 65535)
    w3 = ((addr >> 48) & 65535)
    a1 = (lambda __th_1: (lambda __th_2: (lambda __th_3: cons([sym("movk"), rd, w2, 2], __th_3))(cons([sym("movk"), rd, w1, 1], __th_2)))(cons([sym("movz"), rd, w0, 0], __th_1)))(acc)
    if al_num_eq(w3, 0):
        return a1
    else:
        return cons([sym("movk"), rd, w3, 3], a1)

# Deduplicate and append a `movz/movk x16, #addr; br x16` trampoline veneer for out-of-range JIT calls/branches.
def xa_be_a64_jit_add_veneer(sym_2, ext_tbl, next_id, ven_map, ven_rev):
    hit = ven_map.get(sym_2)
    if (not (hit is None)):
        return [hit, next_id, ven_map, ven_rev]
    else:
        addr = xa_be_a64_jit_lookup_ext(sym_2, ext_tbl)
        vlbl = (".Ljit_ven_" + str(next_id))
        vforms = xa_be_a64_jit_emit_mov64_onto(16, addr, [[sym("lbl"), vlbl]])
        vforms2 = cons([sym("br"), 16], vforms)
        return [vlbl, al_wrap((next_id + 1)), map_put(ven_map, sym_2, vlbl), xa_append_fast(vforms2, ven_rev)]

# Rewrite external branches in JIT code to target local veneers and external `adr-lbl` to absolute 64-bit loads.
def xa_be_a64_jit_rewrite_code(forms, local_lbls, ext_tbl, next_id, ven_map, ven_rev, acc):
    if (forms is None):
        return xa_append_fast(reverse(acc), reverse(ven_rev))
    else:
        ins = head(forms)
        op = head(ins)
        if ((al_eq(op, sym("bl")) or al_eq(op, sym("b"))) and (not (nth(1, ins) in local_lbls))):
            vr = xa_be_a64_jit_add_veneer(nth(1, ins), ext_tbl, next_id, ven_map, ven_rev)
            return xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, nth(1, vr), nth(2, vr), nth(3, vr), cons([op, nth(0, vr)], acc))
        elif ((al_eq(op, sym("bcond")) or al_eq(op, sym("bcond-far")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz")) or al_eq(op, sym("cbz-far")) or al_eq(op, sym("cbnz-far"))) and (not (nth(2, ins) in local_lbls))):
            vr = xa_be_a64_jit_add_veneer(nth(2, ins), ext_tbl, next_id, ven_map, ven_rev)
            return xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, nth(1, vr), nth(2, vr), nth(3, vr), cons([op, nth(1, ins), nth(0, vr)], acc))
        elif ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz")) or al_eq(op, sym("tbz-far")) or al_eq(op, sym("tbnz-far"))) and (not (nth(3, ins) in local_lbls))):
            vr = xa_be_a64_jit_add_veneer(nth(3, ins), ext_tbl, next_id, ven_map, ven_rev)
            return xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, nth(1, vr), nth(2, vr), nth(3, vr), cons([op, nth(1, ins), nth(2, ins), nth(0, vr)], acc))
        elif (al_eq(op, sym("adr-lbl")) and (not (nth(2, ins) in local_lbls))):
            addr = xa_be_a64_jit_lookup_ext(nth(2, ins), ext_tbl)
            acc1 = xa_be_a64_jit_emit_mov64_onto(nth(1, ins), addr, acc)
            return xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, next_id, ven_map, ven_rev, acc1)
        else:
            return xa_be_a64_jit_rewrite_code(tail(forms), local_lbls, ext_tbl, next_id, ven_map, ven_rev, cons(ins, acc))

# Resolve external `addr`/`u64-lbl` relocations in JIT data forms to absolute `u64` host addresses.
def xa_be_a64_jit_rewrite_data(forms, local_lbls, ext_tbl, acc):
    if (forms is None):
        return reverse(acc)
    else:
        form = head(forms)
        op = head(form)
        if ((al_eq(op, sym("addr")) or al_eq(op, sym("u64-lbl"))) and (not (nth(1, form) in local_lbls))):
            addr = xa_be_a64_jit_lookup_ext(nth(1, form), ext_tbl)
            addend = (nth(2, form) if (xa_list_len(form) >= 3) else 0)
            return xa_be_a64_jit_rewrite_data(tail(forms), local_lbls, ext_tbl, cons([sym("u64"), (addr + addend)], acc))
        else:
            return xa_be_a64_jit_rewrite_data(tail(forms), local_lbls, ext_tbl, cons(form, acc))

# Assemble and relocate AArch64 code and data into an in-process W^X JIT image at `jitvbase`
# (64KiB-aligned RX code + RW data, returning entry/export/global addresses and packed bytes).
def xa_be_a64_emit_jit(code_forms, data_forms, ext_tbl, jitvbase):
    local_lbls = xa_be_a64_collect_lbls_into(data_forms, xa_be_a64_collect_lbls_into(code_forms, {}))
    code_forms2 = xa_be_a64_jit_rewrite_code(code_forms, local_lbls, ext_tbl, 0, {}, None, None)
    data_forms2 = xa_be_a64_jit_rewrite_data(data_forms, local_lbls, ext_tbl, None)
    cinfo = xa_be_a64_layout_code_fixpoint(code_forms2, 0, jitvbase)
    codeend = nth(0, cinfo)
    tbl1 = nth(1, cinfo)
    wcode = nth(2, cinfo)
    dataoff = xa_be_a64_align_up(codeend, 65536)
    datavaddr = (jitvbase + dataoff)
    dlay = xa_be_a64_layout_loop(data_forms2, 0, datavaddr, None, tbl1)
    datasz = head(dlay)
    tbl2 = tail(dlay)
    initaddr = xa_be_a64_lookup_lbl("xa_init_program", tbl2, True)
    expaddr = xa_be_a64_lookup_lbl("xa_exports_table", tbl2, None)
    gsaddr = xa_be_a64_lookup_lbl("xa_user_globals_start", tbl2, None)
    geaddr = xa_be_a64_lookup_lbl("xa_user_globals_end", tbl2, None)
    r1 = xa_be_a64_encode_loop(wcode, 0, jitvbase, tbl2, None)
    padlen = (dataoff - codeend)
    r2 = xa_push_zeros_raw(padlen, r1)
    r3 = xa_be_a64_encode_loop(data_forms2, 0, datavaddr, tbl2, r2)
    chunks = reverse(r3)
    totbytes = (dataoff + datasz)
    return [totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks]

# Lower a prepared `cmod` through AIR to AArch64 IR and emit a relocated in-process W^X JIT image.
def xa_be_a64_compile_jit_from_cmod(cmod0, symalist, jitvbase):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["jit", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod0), xa_cmod_xcmdata(cmod0))
    cmod0b = xa_be_a64_cmod_set_data(cmod0, lam_dacc)
    data_map = xa_be_a64_build_data_map_loop(mod_data, {})
    sb = xa_cmod_sandbox_p(cmod0b)
    lmod = (xa_air_opt_verify_hmod(True, hmod) if al_truthy(sb) else xa_air_opt_compile_hmod(None, hmod))
    f_sp = xa_air_split_top_fn(xa_air_mod_funcs(lmod), top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    u_res = (xa_be_a64_compile_mod_loop_opts(head(f_sp), fn_lbl_map, data_map, cmod0b, None, True, None) if al_truthy(sb) else xa_be_a64_compile_mod_par(head(f_sp), fn_lbl_map, data_map, cmod0b, None, None))
    u_pl = (raise_err(tail(u_res)) if al_truthy(xa_air_err_p(u_res)) else tail(u_res))
    u_irs = nth(0, u_pl)
    cmod0c1 = xa_be_a64_cmod_reset_code(nth(1, u_pl))
    t_res = (xa_air_ok([None, cmod0c1]) if (tail(f_sp) is None) else (xa_be_a64_compile_mod_loop_opts(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, True, None) if al_truthy(sb) else xa_be_a64_compile_mod_par(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None)))
    t_pl = (raise_err(tail(t_res)) if al_truthy(xa_air_err_p(t_res)) else tail(t_res))
    top_irs = nth(0, t_pl)
    cmod0c = xa_be_a64_cmod_reset_code(nth(1, t_pl))
    ipr = xa_be_a64_init_program_ir_as("xa_init_program", None, cmod0c, top_fn, fn_lbl_map)
    modf = head(ipr)
    init_ir = tail(ipr)
    code_forms = reverse(xa_be_a64_flatten_irs(top_irs, xa_rev_prepend(init_ir, xa_be_a64_flatten_irs(u_irs, None))))
    udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(modf), None)
    ext_tbl = xa_be_a64_jit_ext_tbl(symalist, {})
    return xa_be_a64_emit_jit(code_forms, udata, ext_tbl, jitvbase)

# Compile raw Alien AST forms (with macro/std expansion and type inference) into an in-process AArch64 JIT image.
# !caps: (!jit !io !try)
def xa_be_a64_compile_jit(forms, symalist, jitvbase):
    uforms = xa_expand_user_macros(forms)
    mforms = xa_prep_forms_with(uforms, xa_forms_use_std_p([uforms]))
    no_tc = xa_cli_no_typecheck_p()
    mod0a = xa_cmod_new()
    mod0 = (xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_no_tc(None, True)]) if al_truthy(no_tc) else mod0a)
    mod1 = xa_scan_top_loop(mforms, mod0)
    mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None)
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_infer_types_mod(mod1f)
    return xa_be_a64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)

# Validate AST depth/purity/capabilities and compile untrusted forms into a fuel-checked AArch64 sandbox JIT image.
# !caps: !io
def xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps):
    forms = xa_norm_vec_lits(forms0)
    _dchk = xa_sbx_check_depth(forms)
    _chk = xa_check_no_internal_ops(forms)
    _pchk = xa_check_pure_syntax(forms)
    _sbok = xa_sb_validate_ast(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    mforms = (xa_expand_modules(forms) if al_truthy(xa_mod_has_forms_p(forms)) else forms)
    _nomac = (raise_err("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first") if al_truthy(xa_umac_has_defmacro_p(mforms)) else True)
    expanded = xa_expand_macros_lim(mforms, 20000)
    _dchk2 = xa_sbx_check_depth(expanded)
    _nstd = xa_sb_check_no_std_redef(expanded)
    pforms = xa_append_fast(xa_prep_std_forms(expanded), expanded)
    cspec = xa_sandbox_caps_spec(caps)
    cf = xa_cflags_with_no_tc([None, cspec, True], xa_cli_no_typecheck_direct_p())
    mod0a = xa_cmod_new()
    mod0 = xa_cmod_upd(mod0a, _pure, True, _o2, [None, None, None, cf])
    mod1 = xa_scan_top_loop(pforms, mod0)
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), True))
    mod1s = xa_shake_mod(mod1u, None)
    mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(mod1s, True))
    mod1f = xa_infer_fixparams(mod1c)
    mod1ty = xa_infer_types_mod(mod1f)
    return xa_be_a64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)

# Pre-widen conditional branches targeting external symbols to `*-far` so XAO1 only emits 26-bit text relocations.
def xa_be_a64_xao_widen_ext_bcond(forms, local_lbls, acc):
    if (forms is None):
        return reverse(acc)
    else:
        ins = head(forms)
        op = head(ins)
        nins = ([(lambda __xar_k: (sym("bcond-far") if al_equal(__xar_k, sym("bcond")) else (sym("cbz-far") if al_equal(__xar_k, sym("cbz")) else sym("cbnz-far"))))(op), nth(1, ins), nth(2, ins)] if ((al_eq(op, sym("bcond")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))) and (not (nth(2, ins) in local_lbls))) else ([(sym("tbz-far") if al_eq(op, sym("tbz")) else sym("tbnz-far")), nth(1, ins), nth(2, ins), nth(3, ins)] if ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and (not (nth(3, ins) in local_lbls))) else ins))
        return xa_be_a64_xao_widen_ext_bcond(tail(forms), local_lbls, cons(nins, acc))

# Encode `bcond-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when the target is external.
def xa_be_a64_enc_text_xao_bcond_far(cc, sym_2, pos, tbl, chs, rels):
    if (sym_2 in tbl):
        ws = xa_be_a64_bcond_far_words(cc, sym_2, pos, tbl)
        return [cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), chs)), rels]
    else:
        c = xa_be_a64_cc_code(cc)
        if (c >= 14):
            return [cons(xa_pk_u32(3573751839), cons(xa_pk_u32(335544320), chs)), cons(["TEXT_REL_A64_JUMP26", pos, sym_2], rels)]
        else:
            inv = xa_be_a64_cc_code(xa_be_a64_invert_cc(cc))
            w0 = xa_be_a64_u32((1409286144 | (al_wrap((2 << 5)) | inv)))
            return [cons(xa_pk_u32(335544320), cons(xa_pk_u32(w0), chs)), cons(["TEXT_REL_A64_JUMP26", (pos + 4), sym_2], rels)]

# Encode `cbz-far`/`cbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
def xa_be_a64_enc_text_xao_cbz_far(is_nz, rt, sym_2, pos, tbl, chs, rels):
    if (sym_2 in tbl):
        ws = xa_be_a64_cbz_far_words(is_nz, rt, sym_2, pos, tbl)
        return [cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), chs)), rels]
    else:
        inv_base = (3019898880 if al_truthy(is_nz) else 3036676096)
        r = xa_be_a64_chk_reg31(rt, "cbz rt")
        w0 = xa_be_a64_u32((inv_base | (al_wrap((2 << 5)) | r)))
        return [cons(xa_pk_u32(335544320), cons(xa_pk_u32(w0), chs)), cons(["TEXT_REL_A64_JUMP26", (pos + 4), sym_2], rels)]

# Encode `tbz-far`/`tbnz-far` for XAO1 `.text`, emitting a `TEXT_REL_A64_JUMP26` relocation when external.
def xa_be_a64_enc_text_xao_tbz_far(is_nz, rt, bit, sym_2, pos, tbl, chs, rels):
    if (sym_2 in tbl):
        ws = xa_be_a64_tbz_far_words(is_nz, rt, bit, sym_2, pos, tbl)
        return [cons(xa_pk_u32(tail(ws)), cons(xa_pk_u32(head(ws)), chs)), rels]
    else:
        inv_base = (905969664 if al_truthy(is_nz) else 922746880)
        b = xa_be_a64_chk_u(bit, 63, "tbz bit")
        b5 = (b >> 5)
        b40 = (b & 31)
        r = xa_be_a64_chk_reg31(rt, "tbz rt")
        w0 = xa_be_a64_u32((inv_base | (al_wrap((b5 << 31)) | (al_wrap((b40 << 19)) | (al_wrap((2 << 5)) | r)))))
        return [cons(xa_pk_u32(335544320), cons(xa_pk_u32(w0), chs)), cons(["TEXT_REL_A64_JUMP26", (pos + 4), sym_2], rels)]

# Encode AArch64 code forms into XAO1 `.text` chunks, collecting string symbol defs and CALL26/JUMP26/ADR21 relocs.
def xa_be_a64_enc_text_xao_loop(forms, pos, tbl, chs, defs, rels):
    if (forms is None):
        return [pos, reverse(chs), reverse(defs), reverse(rels)]
    else:
        ins = head(forms)
        op = head(ins)
        rem = tail(forms)
        if al_eq(op, sym("lbl")):
            nm = nth(1, ins)
            return xa_be_a64_enc_text_xao_loop(rem, pos, tbl, chs, (cons(cons(nm, pos), defs) if stringp(nm) else defs), rels)
        elif (al_eq(op, sym("bl")) and (not (nth(1, ins) in tbl))):
            return xa_be_a64_enc_text_xao_loop(rem, (pos + 4), tbl, cons(xa_pk_u32(2483027968), chs), defs, cons(["TEXT_REL_A64_CALL26", pos, nth(1, ins)], rels))
        elif (al_eq(op, sym("b")) and (not (nth(1, ins) in tbl))):
            return xa_be_a64_enc_text_xao_loop(rem, (pos + 4), tbl, cons(xa_pk_u32(335544320), chs), defs, cons(["TEXT_REL_A64_JUMP26", pos, nth(1, ins)], rels))
        elif al_eq(op, sym("adr-lbl")):
            rd = nth(1, ins)
            w0 = xa_be_a64_u32((2415919104 | xa_be_a64_chk_reg31(rd, "adrp rd")))
            w1 = xa_be_a64_imm12_word(2432696320, rd, rd, 0)
            return xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, cons(xa_pk_u32(w1), cons(xa_pk_u32(w0), chs)), defs, cons(["TEXT_REL_A64_ADR21", pos, nth(2, ins)], rels))
        elif al_eq(op, sym("bcond-far")):
            r = xa_be_a64_enc_text_xao_bcond_far(nth(1, ins), nth(2, ins), pos, tbl, chs, rels)
            return xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
        elif (al_eq(op, sym("cbz-far")) or al_eq(op, sym("cbnz-far"))):
            r = xa_be_a64_enc_text_xao_cbz_far(al_eq(op, sym("cbnz-far")), nth(1, ins), nth(2, ins), pos, tbl, chs, rels)
            return xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
        elif (al_eq(op, sym("tbz-far")) or al_eq(op, sym("tbnz-far"))):
            r = xa_be_a64_enc_text_xao_tbz_far(al_eq(op, sym("tbnz-far")), nth(1, ins), nth(2, ins), nth(3, ins), pos, tbl, chs, rels)
            return xa_be_a64_enc_text_xao_loop(rem, (pos + 8), tbl, nth(0, r), defs, nth(1, r))
        elif ((al_eq(op, sym("bcond")) or al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz"))) and (not (nth(2, ins) in tbl))):
            raise RuntimeError(("AArch64 XAO1 conditional branch to external symbol: " + str(nth(2, ins))))
        elif ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and (not (nth(3, ins) in tbl))):
            raise RuntimeError(("AArch64 XAO1 tbz/tbnz branch to external symbol: " + str(nth(3, ins))))
        else:
            w = xa_be_a64_inst_word(ins, pos, tbl)
            return xa_be_a64_enc_text_xao_loop(rem, (pos + 4), tbl, cons(xa_pk_u32(w), chs), defs, rels)

# Lay out and encode an AArch64 code stream into raw XAO1 `.text` chunks, symbol defs, and relocations.
def xa_be_a64_enc_text_xao_chs(code_forms):
    local_lbls = xa_be_a64_collect_lbls_into(code_forms, {})
    forms0 = xa_be_a64_xao_widen_ext_bcond(code_forms, local_lbls, None)
    cinfo = xa_be_a64_layout_code_fixpoint(forms0, 0, 0)
    tbl = nth(1, cinfo)
    wcode = nth(2, cinfo)
    return xa_be_a64_enc_text_xao_loop(wcode, 0, tbl, None, None, None)

# Encode AArch64 code forms into a hex-string XAO1 `.text` payload for text-based object files.
def xa_be_a64_enc_text_xao(code_forms):
    r = xa_be_a64_enc_text_xao_chs(code_forms)
    return [nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]

# Encode AArch64 code forms into a binary-bytes XAO1 `.text` payload.
def xa_be_a64_enc_text_xao_bin(code_forms):
    r = xa_be_a64_enc_text_xao_chs(code_forms)
    return [nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]

# Encode AArch64 data forms into XAO1 `.data` chunks, emitting 64-bit `CDATA_REL64` relocations for symbol addresses.
def xa_be_a64_enc_data_xao_loop(forms, pos, chs, defs, rel64s):
    if (forms is None):
        return [pos, reverse(chs), reverse(defs), reverse(rel64s)]
    else:
        form = head(forms)
        op = head(form)
        rem = tail(forms)
        __xar_case_k = op
        if al_equal(__xar_case_k, sym("lbl")):
            nm = nth(1, form)
            return xa_be_a64_enc_data_xao_loop(rem, pos, chs, (cons(cons(nm, pos), defs) if stringp(nm) else defs), rel64s)
        elif al_equal(__xar_case_k, sym("align8")) or al_equal(__xar_case_k, sym("align16")):
            pad = xa_be_a64_align_pad(pos, (16 if al_eq(op, sym("align16")) else 8))
            return xa_be_a64_enc_data_xao_loop(rem, (pos + pad), xa_push_zeros_raw(pad, chs), defs, rel64s)
        elif al_equal(__xar_case_k, sym("zeros")):
            cnt = nth(1, form)
            if (cnt > 0):
                return xa_be_a64_enc_data_xao_loop(rem, (pos + cnt), xa_push_zeros_raw(cnt, chs), defs, rel64s)
            else:
                return xa_be_a64_enc_data_xao_loop(rem, pos, chs, defs, rel64s)
        elif al_equal(__xar_case_k, sym("bytes")):
            s = nth(1, form)
            return xa_be_a64_enc_data_xao_loop(rem, (pos + al_len(s)), xa_push_ascii_raw(s, chs), defs, rel64s)
        elif al_equal(__xar_case_k, sym("u64")):
            return xa_be_a64_enc_data_xao_loop(rem, (pos + 8), xa_push_u64_raw(nth(1, form), chs), defs, rel64s)
        elif al_equal(__xar_case_k, sym("addr")) or al_equal(__xar_case_k, sym("u64-lbl")):
            if ((xa_list_len(form) >= 3) and (not al_equal(nth(2, form), 0))):
                raise RuntimeError(("AArch64 XAO1 CDATA_REL64 does not support non-zero addend for: " + nth(1, form)))
            else:
                return xa_be_a64_enc_data_xao_loop(rem, (pos + 8), xa_push_zeros_raw(8, chs), defs, cons(cons(pos, nth(1, form)), rel64s))
        else:
            raise RuntimeError(("Unsupported AArch64 XAO1 data form: " + str(op)))

# Encode AArch64 data forms into a hex-string XAO1 `.data` payload.
def xa_be_a64_enc_data_xao(data_forms):
    r = xa_be_a64_enc_data_xao_loop(data_forms, 0, None, None, None)
    return [nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]

# Encode AArch64 data forms into a binary-bytes XAO1 `.data` payload.
def xa_be_a64_enc_data_xao_bin(data_forms):
    r = xa_be_a64_enc_data_xao_loop(data_forms, 0, None, None, None)
    return [nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]

# Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`.
def xa_be_a64_ir_has_op_p(ir, op):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_eq(head(head(ir)), op)):
        return True
    else:
        return xa_be_a64_ir_has_op_p(tail(ir), op)

# Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple.
def xa_be_a64_ir_has_exact_op_p(ir, pat):
    if (ir is None):
        return None
    elif al_equal(head(ir), pat):
        return True
    else:
        return xa_be_a64_ir_has_exact_op_p(tail(ir), pat)

# Selftest helper: return the 0-based index of the first AArch64 IR instruction matching `pat`, or -1 if absent.
def xa_be_a64_ir_index_exact(ir, pat, idx):
    if (ir is None):
        return -1
    elif al_equal(head(ir), pat):
        return idx
    else:
        return xa_be_a64_ir_index_exact(tail(ir), pat, al_wrap((idx + 1)))

# Selftest helper: return the 0-based index of the first AArch64 IR instruction with mnemonic `op`, or -1 if absent.
def xa_be_a64_ir_index_op(ir, op, idx):
    if (ir is None):
        return -1
    elif (pairp(head(ir)) and al_eq(head(head(ir)), op)):
        return idx
    else:
        return xa_be_a64_ir_index_op(tail(ir), op, al_wrap((idx + 1)))

# Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list.
def xa_be_a64_ir_count_op_loop(ir, op, acc):
    if (ir is None):
        return acc
    elif (pairp(head(ir)) and al_eq(head(head(ir)), op)):
        return xa_be_a64_ir_count_op_loop(tail(ir), op, al_wrap((acc + 1)))
    else:
        return xa_be_a64_ir_count_op_loop(tail(ir), op, acc)

# Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`.
def xa_be_a64_ir_has_lbl_def_p(ir, lbl):
    if (ir is None):
        return None
    elif al_equal(head(ir), [sym("lbl"), lbl]):
        return True
    else:
        return xa_be_a64_ir_has_lbl_def_p(tail(ir), lbl)

# Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`.
def xa_be_a64_ir_has_lbl_ref_p(ir, lbl):
    if (ir is None):
        return None
    elif (pairp(head(ir)) and al_truthy((lambda op: (((al_eq(op, sym("b")) or al_eq(op, sym("bl"))) and al_equal(nth(1, head(ir)), lbl)) or (((al_eq(op, sym("bcond")) or (al_eq(op, sym("cbz")) or al_eq(op, sym("cbnz")))) and al_equal(nth(2, head(ir)), lbl)) or ((al_eq(op, sym("tbz")) or al_eq(op, sym("tbnz"))) and al_equal(nth(3, head(ir)), lbl)))))(head(head(ir))))):
        return True
    else:
        return xa_be_a64_ir_has_lbl_ref_p(tail(ir), lbl)

# Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc.
def xa_be_a64_selftest_src():
    return "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f 1.5))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))"

# Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases.
def xa_be_a64_selftest_priv_src():
    return "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))"

# Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1.
def xa_be_a64_far_unconditional_selftest():
    tbl = map_put({}, "far", cons(1048584, True))
    expected = cons(335806466, 3573751839)
    local = xa_be_a64_enc_text_xao_bcond_far("nv", "far", 0, tbl, None, None)
    external = xa_be_a64_enc_text_xao_bcond_far(15, "external", 0, tbl, None, None)
    if (al_equal(expected, xa_be_a64_bcond_far_words("al", "far", 0, tbl)) and al_equal(expected, xa_be_a64_bcond_far_words(15, "far", 0, tbl)) and al_equal(local, [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], None]) and al_equal(external, [[xa_pk_u32(3573751839), xa_pk_u32(335544320)], [["TEXT_REL_A64_JUMP26", 0, "external"]]])):
        return True
    else:
        raise RuntimeError("AArch64 far AL/NV branch encoding failed")

# Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly.
def xa_be_a64_packed_far_unconditional_selftest():
    ltbl = map_put({}, 1, cons(1048584, True))
    local = xa_be_a64_fn_encode_loop([[sym("bcond-far"), "nv", 1]], 0, 0, ltbl, {}, None, None, 0)
    external = xa_be_a64_fn_encode_loop([[sym("bcond-far"), 15, "external"]], 0, 0, ltbl, {}, None, None, 0)
    if (al_equal(local, [[xa_pk_u32(3573751839), xa_pk_u32(335806466)], None, 2]) and al_equal(external, [[xa_pk_u32(3573751839), xa_pk_u32(0)], [[sym("b26"), 0, "external", 335544320]], 2])):
        return True
    else:
        raise RuntimeError("AArch64 packed far NV branch encoding failed")

# LLVM-sourced (clang --target=aarch64-linux-gnu, objdump) words for the NEON forms of xa-be-a64-inst-word, covering
# every mnemonic, arrangement class, shift/lane limit and register extreme the lowering emits.
def xa_be_a64_neon_enc_table():
    return [[[sym("v-add"), sym("b8"), 0, 1, 2], 237143072], [[sym("v-add"), sym("b16"), 3, 4, 5], 1311081603], [[sym("v-add"), sym("h4"), 6, 7, 8], 241730790], [[sym("v-add"), sym("h8"), 9, 10, 11], 1315669321], [[sym("v-add"), sym("s2"), 12, 13, 14], 246318508], [[sym("v-add"), sym("s4"), 15, 16, 17], 1320257039], [[sym("v-add"), sym("d2"), 29, 30, 31], 1325369309], [[sym("v-mul"), sym("b16"), 0, 1, 2], 1310891040], [[sym("v-mul"), sym("h8"), 3, 4, 5], 1315282051], [[sym("v-mul"), sym("s2"), 6, 7, 8], 245931238], [[sym("v-mul"), sym("s4"), 30, 31, 0], 1319149566], [[sym("v-mla"), sym("h4"), 1, 2, 3], 241407041], [[sym("v-mla"), sym("s4"), 31, 30, 29], 1321048031], [[sym("v-cmeq"), sym("b16"), 0, 1, 2], 1847757856], [[sym("v-cmeq"), sym("s2"), 3, 4, 5], 782601347], [[sym("v-cmeq"), sym("d2"), 6, 7, 8], 1860734182], [[sym("v-fadd"), sym("s2"), 0, 1, 2], 237163552], [[sym("v-fadd"), sym("s4"), 3, 4, 5], 1311102083], [[sym("v-fadd"), sym("d2"), 30, 31, 29], 1316870142], [[sym("v-fmul"), sym("s4"), 6, 7, 8], 1848171750], [[sym("v-fmul"), sym("d2"), 9, 10, 11], 1852562761], [[sym("v-fmla"), sym("s2"), 12, 13, 14], 237948332], [[sym("v-fmla"), sym("s4"), 15, 16, 17], 1311886863], [[sym("v-fmla"), sym("d2"), 31, 30, 0], 1314967519], [[sym("v-fcmeq"), sym("s4"), 1, 2, 3], 1310975041], [[sym("v-fcmeq"), sym("d2"), 4, 5, 6], 1315366052], [[sym("v-orr"), sym("b8"), 7, 8, 9], 245964039], [[sym("v-orr"), sym("b16"), 10, 11, 12], 1319902570], [[sym("v-mov"), 30, 7], 1319574782], [[sym("v-mov"), 0, 31], 1321148384], [[sym("v-fcvtl"), 1, 2], 241268801], [[sym("v-fcvtl2"), 30, 31], 1315011582], [[sym("v-sxtl"), 3, 4], 253797507], [[sym("v-ushr"), sym("b8"), 0, 1, 1], 789513248], [[sym("v-ushr"), sym("b16"), 31, 30, 7], 1862862815], [[sym("v-ushr"), sym("h4"), 2, 3, 15], 789644386], [[sym("v-ushr"), sym("h8"), 4, 5, 16], 1863320740], [[sym("v-ushr"), sym("s2"), 6, 7, 31], 790693094], [[sym("v-ushr"), sym("s4"), 8, 9, 32], 1864369448], [[sym("v-ushr"), sym("d2"), 10, 11, 63], 1866532202], [[sym("v-ushr"), sym("d2"), 12, 13, 64], 1866466732], [[sym("v-usra"), sym("h4"), 31, 31, 7], 790173695], [[sym("v-usra"), sym("h8"), 31, 31, 7], 1863915519], [[sym("v-usra"), sym("s2"), 31, 31, 14], 791812095], [[sym("v-usra"), sym("s4"), 31, 31, 14], 1865553919], [[sym("v-usra"), sym("s4"), 31, 31, 15], 1865488383], [[sym("v-usra"), sym("d2"), 31, 31, 28], 1868830719], [[sym("v-usra"), sym("d2"), 31, 31, 31], 1868634111], [[sym("v-addv"), sym("b8"), 0, 1], 238139424], [[sym("v-addv"), sym("b16"), 2, 3], 1311881314], [[sym("v-addv"), sym("h4"), 4, 5], 242333860], [[sym("v-addv"), sym("h8"), 6, 7], 1316075750], [[sym("v-addv"), sym("s4"), 31, 30], 1320270815], [[sym("v-sminv"), sym("b16"), 0, 1], 1311877152], [[sym("v-sminv"), sym("h8"), 2, 3], 1316071522], [[sym("v-sminv"), sym("s4"), 4, 5], 1320265892], [[sym("v-sminv"), sym("b8"), 6, 7], 238135526], [[sym("v-smaxv"), sym("b16"), 31, 30], 1311812575], [[sym("v-smaxv"), sym("h4"), 8, 9], 242264360], [[sym("v-smaxv"), sym("s4"), 10, 11], 1320200554], [[sym("v-addp-d"), 31, 30], 1592900575], [[sym("v-faddp-d"), 1, 2], 2121324609], [[sym("v-dup-gpr"), sym("b8"), 0, 16], 234950144], [[sym("v-dup-gpr"), sym("b16"), 1, 17], 1308692001], [[sym("v-dup-gpr"), sym("h4"), 2, 3], 235015266], [[sym("v-dup-gpr"), sym("h8"), 4, 5], 1308757156], [[sym("v-dup-gpr"), sym("s2"), 6, 7], 235146470], [[sym("v-dup-gpr"), sym("s4"), 30, 0], 1308888094], [[sym("v-dup-gpr"), sym("d2"), 31, 16], 1309150751], [[sym("v-dup-elt"), sym("d2"), 0, 31, 0], 1309149152], [[sym("v-dup-elt"), sym("d2"), 1, 2, 1], 1310196801], [[sym("v-dup-elt"), sym("s4"), 3, 4, 3], 1310459011], [[sym("v-dup-elt"), sym("s2"), 5, 6, 0], 235144389], [[sym("v-dup-s"), 0, 1, 3], 1578894368], [[sym("v-dup-s"), 30, 31, 0], 1577322494], [[sym("v-dup-d"), 2, 3, 1], 1578632290], [[sym("v-dup-d"), 31, 30, 0], 1577584607], [[sym("v-umov-b"), 0, 1, 15], 236928032], [[sym("v-umov-b"), 16, 31, 0], 234962928], [[sym("v-umov-b"), 17, 31, 8], 236011505], [[sym("v-umov-h"), 2, 3, 7], 236862562], [[sym("v-umov-s"), 4, 5, 3], 236731556], [[sym("v-umov-d"), 6, 7, 1], 1310211302], [[sym("v-umov-d"), 16, 31, 0], 1309163504], [[sym("v-smov-b"), 0, 1, 15], 1310665760], [[sym("v-smov-b"), 16, 31, 0], 1308700656], [[sym("v-smov-h"), 2, 3, 7], 1310600290], [[sym("v-smov-s"), 4, 5, 3], 1310469284], [[sym("v-movi0"), 31], 1862329375], [[sym("v-movi0"), 0], 1862329344], [[sym("ldr-rq"), 0, 1, 2, 0], 1021470752], [[sym("ldr-rq"), 3, 4, 5, 1], 1021671555], [[sym("str-rq"), 6, 7, 8, 0], 1017669862], [[sym("str-rq"), 30, 16, 17, 1], 1018264094]]

# NEON forms the A64 IR checker must reject: reserved or unknown arrangements, registers past 31, shifts outside
# 1..esize, lane indices past the 128-bit register (including ones whose product with the lane width would wrap a
# fixnum) and register-offset scales other than 0/1.
def xa_be_a64_neon_bad_forms():
    return [[sym("v-mul"), sym("d2"), 0, 1, 2], [sym("v-mla"), sym("d2"), 0, 1, 2], [sym("v-addv"), sym("s2"), 0, 1], [sym("v-addv"), sym("d2"), 0, 1], [sym("v-sminv"), sym("d2"), 0, 1], [sym("v-orr"), sym("s4"), 0, 1, 2], [sym("v-fadd"), sym("b16"), 0, 1, 2], [sym("v-fmla"), sym("h8"), 0, 1, 2], [sym("v-add"), sym("q4"), 0, 1, 2], [sym("v-add"), sym("s4"), 32, 0, 0], [sym("v-ushr"), sym("b16"), 0, 1, 0], [sym("v-ushr"), sym("b16"), 0, 1, 9], [sym("v-usra"), sym("d2"), 0, 1, 65], [sym("v-dup-elt"), sym("d2"), 0, 1, 2], [sym("v-dup-elt"), sym("b16"), 0, 1, 16], [sym("v-umov-b"), 0, 1, 16], [sym("v-smov-s"), 0, 1, 4], [sym("v-dup-d"), 0, 1, 2], [sym("v-movi0"), 32], [sym("ldr-rq"), 0, 1, 2, 2], [sym("v-dup-gpr"), sym("x2"), 0, 1], [sym("v-mov"), 0, 32], [sym("v-umov-d"), 0, 1, 18014398509481984], [sym("v-umov-b"), 0, 1, 144115188075855872], [sym("v-dup-elt"), sym("d2"), 0, 1, 1152921504606846975]]

# Collect the table entries whose encoding differs from LLVM or which the checker rejects.
def xa_be_a64_neon_enc_loop(tbl, acc):
    if (tbl is None):
        return reverse(acc)
    else:
        ins = head(head(tbl))
        want = nth(1, head(tbl))
        got = xa_be_a64_inst_word(ins, 0, {})
        errs = xa_be_a64_chk_one_inst(ins, 0, None)
        return xa_be_a64_neon_enc_loop(tail(tbl), (acc if (al_equal(got, want) and (errs is None)) else cons([ins, want, got, errs], acc)))

# Collect the forms of `forms` that the checker wrongly accepts.
def xa_be_a64_neon_bad_loop(forms, acc):
    if (forms is None):
        return reverse(acc)
    else:
        return xa_be_a64_neon_bad_loop(tail(forms), (cons(head(forms), acc) if (xa_be_a64_chk_one_inst(head(forms), 0, None) is None) else acc))

# Whether instruction `ins` matches `pat` element-wise, the symbol `_` matching any element.
def xa_be_a64_ins_match_p(ins, pat):
    if (pat is None):
        return al_bool((ins is None))
    elif (not pairp(ins)):
        return None
    elif (al_eq(head(pat), sym("_")) or al_equal(head(pat), head(ins))):
        return xa_be_a64_ins_match_p(tail(ins), tail(pat))
    else:
        return None

# Whether some instruction of `ir` matches `pat` (see xa-be-a64-ins-match-p).
def xa_be_a64_ir_match_p(ir, pat):
    if (ir is None):
        return None
    elif al_truthy(xa_be_a64_ins_match_p(head(ir), pat)):
        return True
    else:
        return xa_be_a64_ir_match_p(tail(ir), pat)

# Concatenate a module's per-function IR lists.
def xa_be_a64_neon_cat_irs(irs, acc):
    if (irs is None):
        return acc
    else:
        return xa_be_a64_neon_cat_irs(tail(irs), xa_append_fast(acc, head(irs)))

# Collect the patterns no instruction of `ir` matches.
def xa_be_a64_neon_missing_loop(ir, pats, acc):
    if (pats is None):
        return reverse(acc)
    else:
        return xa_be_a64_neon_missing_loop(ir, tail(pats), (acc if al_truthy(xa_be_a64_ir_match_p(ir, head(pats))) else cons(head(pats), acc)))

# AIR module whose f64x2/f32x4/i32x4/u8x16 `v.*` ops must take their NEON forms (i64x2 multiply and multiply-add keep
# the lane emulation); its execution counterpart is the NEON step of tests/run_air_m5a_selftest.aln.
def xa_be_a64_neon_selftest_src():
    return "(air-module a64_neon (attrs privileged)\n     (func n_f64 ((p ptr)) -> (f64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n         (= (b (vec f64 2)) (v.load (type (vec f64 2)) p (i 16)))\n         (= (c (vec f64 2)) (v.fma a b a))\n         (= (d (vec f64 2)) (v.mul c b))\n         (= (e (vec f64 2)) (v.add d a))\n         (= (z (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 0.0)))\n         (= (q (vec f64 2)) (v.cmpeq e z))\n         (v.store (type (vec f64 2)) p (i 32) q)\n         (= (k (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n         (v.store (type (vec f64 2)) p (i 48) k)\n         (= (h f64) (v.extract (type f64) e (i 1)))\n         (= (s f64) (v.reduce (sym add) (type (vec f64 2)) e))\n         (= (r f64) (l.fadd s h))\n         (ret r)))\n     (func n_f32 ((p ptr)) -> (f32)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n         (= (b (vec f32 4)) (v.fma a a a))\n         (= (w (vec f64 2)) (v.widen (type (vec f64 2)) b))\n         (v.store (type (vec f64 2)) p (i 16) w)\n         (= (s f32) (v.reduce (sym add) (type (vec f32 4)) b))\n         (ret s)))\n     (func n_i32 ((p ptr) (k i64)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr) (k i64))\n         (= (a (vec i32 4)) (v.load (type (vec i32 4)) p k))\n         (= (b (vec i32 4)) (v.mul a a))\n         (= (c (vec i32 4)) (v.fma a b a))\n         (= (d (vec i32 4)) (v.add c b))\n         (= (w (vec i64 2)) (v.widen (type (vec i64 2)) d))\n         (v.store (type (vec i64 2)) p k w)\n         (= (e i32) (v.extract (type i32) d (i 2)))\n         (= (s i32) (v.reduce (sym add) (type (vec i32 4)) d))\n         (= (s64 i64) (l.sext (type i64) s))\n         (= (e64 i64) (l.sext (type i64) e))\n         (= (r i64) (l.add s64 e64))\n         (ret r)))\n     (func n_u8 ((p ptr) (tg i64)) -> (i64)\n       (attrs (effects read) noguard)\n       (block b0 ((p ptr) (tg i64))\n         (= (tv (vec i8 16)) (v.broadcast (type (vec i8 16)) tg))\n         (= (a (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n         (= (e (vec i8 16)) (v.cmpeq a tv))\n         (= (o (vec i8 16)) (v.or e a))\n         (= (m i64) (v.movemask (type (vec i8 16)) o))\n         (= (lo i8) (v.reduce (sym min) (type (vec i8 16)) e))\n         (= (hi i8) (v.reduce (sym max) (type (vec i8 16)) e))\n         (= (lo64 i64) (l.sext (type i64) lo))\n         (= (hi64 i64) (l.sext (type i64) hi))\n         (= (r1 i64) (l.add m lo64))\n         (= (r i64) (l.add r1 hi64))\n         (ret r)))\n     (func n_i64 ((p ptr)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n         (= (b (vec i64 2)) (v.mul a a))\n         (v.store (type (vec i64 2)) p (i 16) b)\n         (= (c (vec i64 2)) (v.fma a b a))\n         (v.store (type (vec i64 2)) p (i 32) c)\n         (= (x i64) (v.extract (type i64) b (i 1)))\n         (= (s i64) (v.reduce (sym add) (type (vec i64 2)) a))\n         (= (r i64) (l.add s x))\n         (ret r))))"

# NEON instruction shapes the lowering of xa-be-a64-neon-selftest-src must produce (`_` = any operand).
def xa_be_a64_neon_lower_pats():
    return [[sym("v-fmla"), sym("d2"), sym("_"), sym("_"), sym("_")], [sym("v-fmul"), sym("d2"), sym("_"), sym("_"), sym("_")], [sym("v-fadd"), sym("d2"), sym("_"), sym("_"), sym("_")], [sym("v-fcmeq"), sym("d2"), sym("_"), sym("_"), sym("_")], [sym("v-movi0"), sym("_")], [sym("v-dup-d"), sym("_"), sym("_"), 1], [sym("v-dup-elt"), sym("d2"), sym("_"), 31, 0], [sym("v-faddp-d"), sym("_"), sym("_")], [sym("v-fmla"), sym("s4"), sym("_"), sym("_"), sym("_")], [sym("v-fcvtl"), sym("_"), sym("_")], [sym("v-fcvtl2"), 30, sym("_")], [sym("fcvt-sd"), sym("_"), 31], [sym("v-mul"), sym("s4"), sym("_"), sym("_"), sym("_")], [sym("v-mla"), sym("s4"), sym("_"), sym("_"), sym("_")], [sym("v-add"), sym("s4"), sym("_"), sym("_"), sym("_")], [sym("v-sxtl"), sym("_"), sym("_")], [sym("v-smov-s"), sym("_"), sym("_"), 2], [sym("v-addv"), sym("s4"), 31, sym("_")], [sym("v-smov-s"), sym("_"), 31, 0], [sym("v-dup-gpr"), sym("b16"), sym("_"), sym("_")], [sym("v-cmeq"), sym("b16"), sym("_"), sym("_"), sym("_")], [sym("v-orr"), sym("b16"), sym("_"), sym("_"), sym("_")], [sym("v-ushr"), sym("b16"), 31, sym("_"), 7], [sym("v-usra"), sym("h8"), 31, 31, 7], [sym("v-usra"), sym("s4"), 31, 31, 14], [sym("v-usra"), sym("d2"), 31, 31, 28], [sym("v-umov-b"), sym("_"), 31, 0], [sym("v-umov-b"), 17, 31, 8], [sym("add-r-lsl"), sym("_"), sym("_"), 17, 8], [sym("v-sminv"), sym("b16"), 31, sym("_")], [sym("v-smaxv"), sym("b16"), 31, sym("_")], [sym("v-smov-b"), sym("_"), 31, 0], [sym("v-addp-d"), 31, sym("_")], [sym("v-umov-d"), sym("_"), 31, 0], [sym("v-umov-d"), sym("_"), sym("_"), 1]]

# Compile the NEON self-test module (full or fast RA) and return the problems: a compile error, the lowering shapes
# it lacks, or an i64x2 multiply / multiply-add that left the lane emulation.
def xa_be_a64_neon_lower_check(fast_p):
    pr = xa_air_parse_str(xa_be_a64_neon_selftest_src())
    cr = (xa_be_a64_compile_mod_opts(tail(pr), {}, xa_cmod_new(), fast_p, True) if al_truthy(head(pr)) else xa_air_err(("parse: " + str(tail(pr)))))
    ir = (None if al_truthy(xa_air_err_p(cr)) else xa_be_a64_neon_cat_irs(nth(0, tail(cr)), None))
    if al_truthy(xa_air_err_p(cr)):
        return [sym("compile"), tail(cr)]
    elif (al_truthy(xa_be_a64_ir_match_p(ir, [sym("v-mul"), sym("d2"), sym("_"), sym("_"), sym("_")])) or al_truthy(xa_be_a64_ir_match_p(ir, [sym("v-mla"), sym("d2"), sym("_"), sym("_"), sym("_")]))):
        return [sym("i64-mul-not-emulated")]
    else:
        return xa_be_a64_neon_missing_loop(ir, (xa_be_a64_neon_lower_pats() if al_truthy(fast_p) else cons([sym("ldr-rq"), sym("_"), sym("_"), sym("_"), 0], cons([sym("str-rq"), sym("_"), sym("_"), sym("_"), 0], xa_be_a64_neon_lower_pats()))), None)

# AArch64 NEON self-test: LLVM-checked encodings, checker rejections, and the NEON shapes of the v.* lowering under
# both register allocators (i64x2 multiply stays emulated). Returns t or raises with the failures.
def xa_be_a64_neon_selftest():
    enc_bad = xa_be_a64_neon_enc_loop(xa_be_a64_neon_enc_table(), None)
    chk_bad = xa_be_a64_neon_bad_loop(xa_be_a64_neon_bad_forms(), None)
    full_bad = xa_be_a64_neon_lower_check(None)
    fast_bad = xa_be_a64_neon_lower_check(True)
    if ((enc_bad is None) and (chk_bad is None) and (full_bad is None) and (fast_bad is None)):
        return True
    else:
        raise RuntimeError(("a64 NEON selftest failed: " + format_sexp([sym("enc"), enc_bad, sym("chk"), chk_bad, sym("full"), full_bad, sym("fast"), fast_bad])))

# Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
# full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
def xa_be_a64_selftest():
    _tail_frame_check = xa_be_x64_tail_frame_selftest(True)
    w_ret = xa_be_a64_inst_word([sym("ret")], 4194480, None)
    w_svc = xa_be_a64_inst_word([sym("svc"), 0], 4194480, None)
    w_cmp_asr63 = xa_be_a64_inst_word([sym("cmp-r-asr63"), 16, 0], 4194480, None)
    w_cmpsp = xa_be_a64_inst_word([sym("cmp-sp"), 31, 16], 4194480, None)
    w_cnt = xa_be_a64_inst_word([sym("cnt-8b"), 31, 31], 4194480, None)
    w_addext = xa_be_a64_inst_word([sym("add-ext"), 31, 31, 16], 4194480, None)
    w_subext = xa_be_a64_inst_word([sym("sub-ext"), 31, 31, 16], 4194480, None)
    w_brk = xa_be_a64_inst_word([sym("brk"), 1], 4194480, None)
    w_dccvau = xa_be_a64_inst_word([sym("dc-cvau"), 16], 4194480, None)
    w_icivau = xa_be_a64_inst_word([sym("ic-ivau"), 16], 4194480, None)
    w_ctr = xa_be_a64_inst_word([sym("mrs-ctr-el0"), 11], 4194480, None)
    lbls_t = map_put({}, "t", cons(4259840, None))
    w_adrp = xa_be_a64_adrp_words(0, "t", 4194480, lbls_t)
    enc_ok = (al_bool(al_num_eq(w_ret, 3596551104)) and (al_bool(al_num_eq(w_svc, 3556769793)) and (al_bool(al_num_eq(w_cmp_asr63, 3951099423)) and (al_bool(al_num_eq(w_cmpsp, 3945817087)) and (al_bool(al_num_eq(w_cnt, 237001727)) and (al_bool(al_num_eq(w_addext, 2335204351)) and (al_bool(al_num_eq(w_subext, 3408946175)) and (al_bool(al_num_eq(w_brk, 3558866976)) and (al_bool(al_num_eq(w_dccvau, 3574299440)) and (al_bool(al_num_eq(w_icivau, 3574297904)) and (al_bool(al_num_eq(w_ctr, 3577413675)) and (al_bool(al_num_eq(head(w_adrp), 2415919232)) and al_bool(al_num_eq(tail(w_adrp), 2432696320))))))))))))))
    _e1 = (None if al_truthy(enc_ok) else raise_err(("enc-ok failed: cmp-asr63=" + str(w_cmp_asr63))))
    raw_elf = xa_be_a64_emit_raw_elf([[sym("label"), "_start"], [sym("movz"), 0, 42, 0], [sym("movz"), 8, 93, 0], [sym("svc"), 0], [sym("ret")]])
    seg2_elf = xa_be_a64_emit_elf([[sym("lbl"), "_start"], [sym("adr-lbl"), 0, "msg"], [sym("movz"), 0, 0, 0], [sym("movz"), 8, 94, 0], [sym("svc"), 0]], [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6]], 0)
    _e2 = (None if ((head(raw_elf) > 120) and (head(seg2_elf) > 65536)) else raise_err("elf size check failed"))
    pr = xa_air_parse_str(xa_be_a64_selftest_src())
    hmod = (tail(pr) if al_truthy(head(pr)) else raise_err(("selftest parse error: " + tail(pr))))
    lr = xa_air_h2l_mod(hmod)
    lmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    cmod0 = xa_cmod_new()
    fmap = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put({}, "reg_fixes", ["xfn_reg_fixes", "xclo_reg_fixes", 3]), "m3_features", ["xfn_m3_features", "xclo_m3_features", 2]), "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]), "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2]), "sys_demo", ["xfn_sys_demo", "xclo_sys_demo", 3]), "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]), "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2]), "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11]), "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4]), "helper", ["xfn_helper", "xclo_helper", 7])
    cr_full = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, None, None)
    cr_fast = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, True, None)
    _full_chk = (raise_err(tail(cr_full)) if al_truthy(xa_air_err_p(cr_full)) else None)
    _fast_chk = (raise_err(tail(cr_fast)) if al_truthy(xa_air_err_p(cr_fast)) else None)
    pr_priv = xa_air_parse_str(xa_be_a64_selftest_priv_src())
    priv_mod = (tail(pr_priv) if al_truthy(head(pr_priv)) else raise_err(("priv parse error: " + tail(pr_priv))))
    cr_priv = xa_be_a64_compile_mod_opts(priv_mod, fmap, cmod0, None, True)
    _priv_chk = (raise_err(tail(cr_priv)) if al_truthy(xa_air_err_p(cr_priv)) else None)
    irs = nth(0, tail(cr_full))
    pirs = nth(0, tail(cr_priv))
    ir_arith = nth(1, irs)
    ir_reg = nth(8, irs)
    ir_sys = nth(0, pirs)
    ir_ok = ((((((((((al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(ir_reg, [sym("fmov-dx"), 30, 16])))) and al_bool(al_num_eq(xa_be_a64_ir_count_op_loop(ir_reg, sym("fcvt-ds"), 0), 1))) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_reg, [sym("fmov-dx"), 30, 17])) else None) if (not al_truthy(xa_be_a64_ir_has_lbl_ref_p(ir_sys, "rt_sb_stack_err"))) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(ir_sys, "my_sys_alias")) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_sys, sym("svc"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("fcvtzs-xd"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("fadd-d"))) else None) if al_truthy(xa_be_a64_ir_has_lbl_ref_p(ir_arith, "rt_sb_stack_err")) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("cmp-r-asr63"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("smulh"))) else None)
    _e3 = (None if al_truthy(ir_ok) else raise_err("ir-ok check failed"))
    mfr = [sym("a64-frame"), None, None, 0, 0, 0, 0, None, None, None, None, map_put({}, 0, -32), -48, -64, -80, -96, 96, {}, None, {}, None, 0, 0, {}, None, {}]
    mfn = xa_air_mk_fn("m", None, None, None, None, None, {}, None, {}, None)
    cvt_vm = map_put(map_put({}, "fx", 1), "d", 0)
    cvt_lm = map_put(map_put({}, 1, "d0"), 0, [sym("raw-slot"), 0])
    cvt_ctx = [fmap, {}, cvt_lm, cvt_vm, mfr, None, {}, {}, {}, None]
    cvt_ins = xa_air_mk_inst([["d", "i64"]], "l.cvt.i64.f64", [[sym("var"), "fx"]], None, None, None)
    cvt_ir = reverse(nth(0, xa_be_a64_lower_inst(cvt_ins, 0, mfn, cvt_ctx, [None, None, cmod0])))
    cvt_ok = (al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cvt_ir, [sym("adds-i"), 17, 17, 1])))) if al_truthy(xa_be_a64_ir_has_exact_op_p(cvt_ir, [sym("adds-i"), 31, 17, 1])) else None)
    _e4a = (None if al_truthy(cvt_ok) else raise_err("l.cvt.i64.f64 spilled dst check failed"))
    cas_vm = map_put(map_put(map_put(map_put(map_put({}, "n", 4), "o", 3), "p", 2), "ok", 1), "d", 0)
    cas_lm = map_put(map_put(map_put(map_put(map_put({}, 4, "x3"), 3, "x2"), 2, "x11"), 1, "x1"), 0, "x0")
    cas_ir = reverse(nth(0, xa_be_a64_emit_atomic("cas", "i64", [["d", "i64"], ["ok", "b1"]], [[sym("var"), "p"], [sym("i"), 0], [sym("var"), "o"], [sym("var"), "n"]], cas_lm, cas_vm, mfr, {}, [None, None, cmod0])))
    cas_ok = (al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 11, 29, -48])))) and (al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 11, 29, -64])))) and (al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 11, 29, -80])))) and al_bool((not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("str-x"), 11, 31, 0])))))))
    _e4b = (None if al_truthy(cas_ok) else raise_err("l.cas x11 preservation check failed"))
    lep_st = xa_be_a64_load_extra_params(True, None, mfr, [None, None, cmod0])
    _e4c = (None if al_truthy(xa_be_a64_ir_has_exact_op_p(nth(0, lep_st), [sym("str-x"), 31, 28, 200])) else raise_err("load-extra-params stale [x28+200] check failed"))
    qf_r = xa_be_a64_init_qval(f64(1.5), 0, 0, cmod0, None)
    qv_r = xa_be_a64_init_qval(xa_be_a64_norm_qval([10, [20, 30]]), 0, 0, cmod0, None)
    _e4d = (None if (al_truthy(xa_be_a64_ir_has_exact_op_p(nth(2, qf_r), [sym("add-i"), 0, 0, 5])) and (nth(0, qv_r) >= 4)) else raise_err("init-qval f64/nested-vec check failed"))
    sg17_ir = reverse(nth(0, xa_be_a64_store_gpr(cons(sym("mem"), -300), 17, [None, None, cmod0])))
    _e4e = (None if (al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, [sym("str-x"), 16, 31, 0])) and al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, [sym("ldr-x"), 16, 31, 0])) and al_truthy(xa_be_a64_ir_has_exact_op_p(sg17_ir, [sym("str-x"), 17, 16, 0]))) else raise_err("store-gpr x17 deep-slot x16 save/restore check failed"))
    _e4f = (None if (al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stp-pre"), 14, 15, 31, -2])) and al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("ldp-post"), 14, 15, 31, 2])) and (not al_truthy(xa_be_a64_ir_has_exact_op_p(cas_ir, [sym("stur-x"), 14, 29, -80])))) else raise_err("emit-atomic t2/t3 stack save check failed"))
    sp_off_ir = reverse(xa_be_a64_emit_store_off_onto(sym("x"), 17, 31, -300, 31, None))
    _e4g = (None if al_truthy(xa_be_a64_ir_has_exact_op_p(sp_off_ir, [sym("sub-i"), 15, 31, 284])) else raise_err("emit-store-off-onto rn=31 offset adjust check failed"))
    _e4h = (None if (al_truthy(xa_be_a64_raw_str_align_ok_p(24)) and al_truthy(xa_be_a64_bclo_align_ok_p())) else raise_err("raw string / static closure .data 8-byte alignment check failed"))
    bad_chk = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("ret")]], None, 0, None)
    bad_big = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("movz"), 0, 184467440737095516160, 0], [sym("ret")]], None, 0, True)
    bad_stl = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("stlxr-x"), 8, 8, 9], [sym("ret")]], None, 0, True)
    bad_ord = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("mov-rr"), 29, 31], [sym("stp-pre"), 29, 30, 31, -2], [sym("ret")]], True, 0, True)
    m4b_sys_ok = (al_equal(xa_be_a64_sys_num("fchmod"), 52) and (al_equal(xa_be_a64_sys_num("fchmodat"), 53) and (al_equal(xa_be_a64_sys_num("prctl"), 167) and (al_equal(xa_be_a64_sys_num("accept4"), 242) and (al_equal(xa_be_a64_sys_num("prlimit64"), 261) and (al_equal(xa_be_a64_sys_num("seccomp"), 277) and (al_equal(xa_be_a64_sys_num("statx"), 291) and al_equal(xa_be_a64_sys_num("close_range"), 436))))))))
    m4b_src = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))"
    m4b_pr = xa_air_parse_str(m4b_src)
    m4b_mod = (tail(m4b_pr) if al_truthy(head(m4b_pr)) else raise_err(("m4b a64 parse: " + tail(m4b_pr))))
    m4b_cr = xa_be_a64_compile_mod_opts(m4b_mod, fmap, cmod0, None, True)
    _m4b_chk = (raise_err(tail(m4b_cr)) if al_truthy(xa_air_err_p(m4b_cr)) else None)
    m4b_irs = nth(0, tail(m4b_cr))
    ir_al = nth(0, m4b_irs)
    ir_fl = nth(1, m4b_irs)
    ir_sy = nth(2, m4b_irs)
    tr_ir = xa_be_a64_trampoline_ir()
    tr_stubs = [[sym("lbl"), "rt_sigaction_ign_pipe"], [sym("ret")], [sym("lbl"), "rt_init_main_stk"], [sym("ret")], [sym("lbl"), "rt_w1s_init_heap"], [sym("ret")], [sym("lbl"), "rt_intern_buf"], [sym("ret")], [sym("lbl"), "xa_init_program"], [sym("ret")], [sym("lbl"), "rt_freeze_const_globals"], [sym("ret")], [sym("lbl"), "rt_w1s_str_from_cstr"], [sym("ret")], [sym("lbl"), "rt_b_cons"], [sym("ret")], [sym("lbl"), "rt_sandbox_worker_main"], [sym("ret")], [sym("lbl"), "rt_find_export"], [sym("ret")], [sym("lbl"), "rt_b_string_to_number"], [sym("ret")], [sym("lbl"), "rt_b_parse_lisp"], [sym("ret")], [sym("lbl"), "rt_cli_args_list"], [sym("ret")], [sym("lbl"), "rt_b_car"], [sym("ret")], [sym("lbl"), "rt_b_cdr"], [sym("ret")], [sym("lbl"), "rt_b_reverse"], [sym("ret")], [sym("lbl"), "rt_apply_list"], [sym("ret")], [sym("lbl"), "rt_b_format_sexp"], [sym("ret")], [sym("lbl"), "rt_write_cstr"], [sym("ret")], [sym("lbl"), "rt_gc_run"], [sym("ret")], [sym("lbl"), "rt_err_notfn"], [sym("ret")], [sym("lbl"), "rt_err_arity"], [sym("ret")], [sym("lbl"), "rt_err_arity_clo"], [sym("ret")], [sym("lbl"), "rt_err_type"], [sym("ret")], [sym("lbl"), "rt_err_i64_val"], [sym("ret")], [sym("lbl"), "rt_err_not_vec"], [sym("ret")], [sym("lbl"), "rt_sb_stack_err"], [sym("ret")], [sym("lbl"), "rt_err_catch_depth"], [sym("ret")], [sym("lbl"), "rt_arena_unwind_to"], [sym("ret")], [sym("lbl"), "rt_arena_unwind_to_depth"], [sym("ret")], [sym("lbl"), "rt_b_vec"], [sym("ret")], [sym("lbl"), "rt_fatal_str"], [sym("ret")], [sym("lbl"), "rt_cli_file_arg"], [sym("ret")], [sym("lbl"), "rt_cli_aln_file_arg"], [sym("ret")], [sym("lbl"), "rt_cli_aln_manifest"], [sym("ret")], [sym("lbl"), "rt_cli_env_telemetry"], [sym("ret")], [sym("lbl"), "rt_cli_validate_flags"], [sym("ret")], [sym("lbl"), "rt_cli_run_repl"], [sym("ret")], [sym("lbl"), "rt_cli_run_comp_daemon"], [sym("ret")], [sym("lbl"), "rt_cli_emit_result"], [sym("ret")], [sym("lbl"), "rt_print_profile"], [sym("ret")], [sym("lbl"), "rt_w2s_jit_cli_exec"], [sym("ret")], [sym("lbl"), "rt_w2s_jit_cli_cleanup"], [sym("ret")]]
    tr_elf = xa_be_a64_emit_elf(xa_append_fast(tr_ir, tr_stubs), xa_append_fast(xa_be_a64_rt_data_for(None), [[sym("lbl"), "xa_exports_table"], [sym("u64"), 0], [sym("u64"), 0], [sym("u64"), 0], [sym("lbl"), "xa_prof_table"], [sym("u64"), 0]]), 0)
    shk_u_pr = xa_air_parse_str("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))")
    shk_u = (tail(shk_u_pr) if al_truthy(head(shk_u_pr)) else raise_err("shk_u parse"))
    shk_rt = xa_be_a64_shake_rt_fns(shk_u, xa_air_rt_core_mod("aarch64"), None)
    shk_fns = xa_air_mod_funcs(shk_rt)
    m4b_ok = (((((((((((((((((((((((((((((((((((((((((xa_be_a64_ir_has_exact_op_p(tail(xa_be_a64_init_program_ir(cmod0, "helper", fmap)), [sym("bcond"), "ne", ".La_skip_top"]) if al_truthy(xa_be_a64_ir_has_lbl_def_p(xa_be_a64_rt_data_for(None), "rt_opt_sbworker")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_cli_chk_raw")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_stk_ok")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_nomv")) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("cmp-r"), 16, 31]))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("cmp-r"), 16, 17])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("mov-rr"), 17, 31])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("str-x"), 17, 16, 4040])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("movk"), 17, 253, 1])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("movz"), 17, 65520, 0])) else None) if (xa_air_rt_find_fn(shk_fns, "rt_b_reverse") is None) else None) if (not (xa_air_rt_find_fn(shk_fns, "rt_gc_run") is None)) else None) if (not (xa_air_rt_find_fn(shk_fns, "rt_b_cons") is None)) else None) if al_equal(nth(1, xa_be_a64_rt_abi("rt_sb_longjmp")), 1) else None) if al_equal(nth(1, xa_be_a64_rt_abi("rt_jit_invoke_tramp")), 7) else None) if al_equal(nth(1, xa_be_a64_rt_abi("rt_clone_thread")), 4) else None) if al_equal(nth(1, xa_be_a64_rt_abi("rt_call_clo_vec")), 2) else None) if al_truthy(nth(3, xa_be_a64_rt_abi("rt_b_i64_vec_ref"))) else None) if (head(tr_elf) > 65536) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_unwind_return")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_try_catch")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_b_xa_try")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_sb_longjmp")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_jit_invoke_tramp")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_clone_thread")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo_vec")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard_chk")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo")) else None) if al_truthy(head(xa_be_a64_check_ir_opts(ir_sy, None, 0, None))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_sy, sym("svc"))) else None) if al_truthy(head(xa_be_a64_check_ir_opts(ir_fl, None, 0, None))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("isb"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("ic-ivau"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("dsb-ish"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("dc-cvau"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_fl, sym("mrs-ctr-el0"))) else None) if al_truthy(head(xa_be_a64_check_ir_opts(ir_al, None, 0, None))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_al, sym("sub-i"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_al, sym("stp-pre"))) else None) if al_truthy(m4b_sys_ok) else None)
    lim_ok = (((((((al_bool((not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, sym("simd"))))) if al_truthy(xa_be_a64_extra_arg_slot_ok_p(1022, sym("simd"))) else None) if (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1024, sym("gpr")))) else None) if al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, sym("gpr"))) else None) if (not al_truthy(xa_be_a64_fp_ret_count_ok_p(9))) else None) if al_truthy(xa_be_a64_fp_ret_count_ok_p(8)) else None) if (not al_truthy(xa_be_a64_mv_off_ok_p(12))) else None) if al_truthy(xa_be_a64_mv_off_ok_p(11)) else None)
    er_nojit = xa_be_a64_extra_roots(cmod0, None, None)
    er_jit = xa_be_a64_extra_roots(cmod0, None, True)
    stubs_nj = xa_be_a64_unused_jit_cli_stubs(shk_rt)
    gate_ok = ((((((((((((((xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_cleanup") if al_truthy(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_exec")) else None) if al_truthy(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_sandbox_worker_main")) else None) if al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_jit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_jit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_jit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_cli_args_list", er_nojit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_b_parse_lisp", er_nojit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_b_format_sexp", er_nojit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_cli_emit_result", er_nojit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_cli_aln_file_arg", er_nojit)) else None) if al_truthy(xa_be_a64_in_list_p("rt_cli_file_arg", er_nojit)) else None) if (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_nojit))) else None) if (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_nojit))) else None) if (not al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_nojit))) else None)
    rx_vm = map_put(map_put(map_put({}, "v", 2), "i", 1), "b", 0)
    rx_lm = map_put(map_put(map_put({}, 2, "x2"), 1, "x1"), 0, "x0")
    rx_l64 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 0]], "i64", rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    rx_l32 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i32"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 4], [sym("imm-i"), 0]], "i32", rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    rx_l1 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 1], [sym("imm-i"), 0]], "i64", rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    rx_lf64 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("fpr"), 0), [[sym("imm-type"), "f64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 0]], "f64", rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    rx_s64 = reverse(nth(0, xa_be_a64_emit_storex([[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 0], [sym("var"), "v"]], {}, rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    rx_s32 = reverse(nth(0, xa_be_a64_emit_storex([[sym("imm-type"), "i32"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 4], [sym("imm-i"), 0], [sym("var"), "v"]], {}, rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    rx_d16 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 16]], "i64", rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    rx_sc3 = reverse(nth(0, xa_be_a64_emit_loadx(cons(sym("gpr"), 2), [[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 3], [sym("imm-i"), 0]], "i64", rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    shift_b = [sym("var"), "b"]
    shift_d = cons(sym("gpr"), 2)
    shift_5 = [sym("imm-i"), 5]
    shift_st = [None, None, cmod0]
    shift_ok = (al_equal(head(xa_be_a64_emit_shift("shl", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("ubfm"), 2, 0, 59, 58]]) and (al_equal(head(xa_be_a64_emit_shift("shr", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("ubfm"), 2, 0, 5, 63]]) and (al_equal(head(xa_be_a64_emit_shift("sar", "i64", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("sbfm"), 2, 0, 5, 63]]) and (al_equal(head(xa_be_a64_emit_shift("sar", "i8", shift_d, shift_b, shift_5, rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("sbfm"), 2, 2, 0, 7], [sym("sbfm"), 2, 2, 5, 63], [sym("sbfm"), 2, 2, 0, 7], [sym("mov-rr"), 2, 0]]) and al_equal(head(xa_be_a64_emit_shift("shl", "i64", shift_d, shift_b, [sym("imm-i"), 64], rx_lm, rx_vm, mfr, {}, shift_st)), [[sym("mov-rr"), 2, 0]])))))
    rx_ok = ((((((((((((((((((head(xa_be_a64_check_ir_opts(cons([sym("lbl"), "f"], xa_append_fast(rx_s64, [[sym("ret")]])), None, 0, True)) if al_truthy(head(xa_be_a64_check_ir_opts(cons([sym("lbl"), "f"], xa_append_fast(rx_l32, [[sym("ret")]])), None, 0, True))) else None) if al_truthy(head(xa_be_a64_check_ir_opts(cons([sym("lbl"), "f"], xa_append_fast(rx_l64, [[sym("ret")]])), None, 0, True))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(rx_sc3, sym("ldr-rx")))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_d16, [sym("ldr-rx"), 2, 16, 1, 1])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_d16, [sym("add-i"), 16, 0, 16])) else None) if al_num_eq(xa_list_len(rx_s32), 1) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_s32, [sym("str-rw"), 2, 0, 1, 1])) else None) if al_num_eq(xa_list_len(rx_s64), 1) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_s64, [sym("str-rx"), 2, 0, 1, 1])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_lf64, [sym("ldr-rd"), 0, 0, 1, 1])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l1, [sym("ldr-rx"), 2, 0, 1, 0])) else None) if al_num_eq(xa_be_a64_ir_count_op_loop(rx_l32, sym("sbfm"), 0), 0) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l32, [sym("ldrsw-rx"), 2, 0, 1, 1])) else None) if al_num_eq(xa_list_len(rx_l64), 1) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(rx_l64, [sym("ldr-rx"), 2, 0, 1, 1])) else None) if al_equal(xa_be_a64_inst_word([sym("str-rx"), 0, 1, 2, 0], 0, {}), 4163004448) else None) if al_equal(xa_be_a64_inst_word([sym("ldrsw-rx"), 0, 1, 2, 1], 0, {}), 3097655328) else None) if al_equal(xa_be_a64_inst_word([sym("ldr-rx"), 0, 1, 2, 1], 0, {}), 4167202848) else None)
    cbz_lbls = map_put({}, "t", cons(4194488, True))
    w_cbz = xa_be_a64_inst_word([sym("cbz"), 0, "t"], 4194480, cbz_lbls)
    w_cbnz = xa_be_a64_inst_word([sym("cbnz"), 1, "t"], 4194480, cbz_lbls)
    w_cbz_far = xa_be_a64_cbz_far_words(None, 0, "t", 4194480, cbz_lbls)
    bad_cbz = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("cbz"), 31, "f"], [sym("ret")]], None, 0, True)
    widen_cbz = xa_be_a64_layout_code_fixpoint([[sym("lbl"), "s"], [sym("cbz"), 0, "far"], [sym("zeros"), 1048580], [sym("lbl"), "far"], [sym("ret")]], 0, 0)
    rt_full_pr = xa_air_rt_full_mod_and_lbl_map("aarch64")
    rt_shk_pr = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", shk_u, None, None)
    r3_src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= ((h i64) (ov b1)) (l.mul.ovf x (i 3)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))"
    r3_pr = xa_air_parse_str(r3_src)
    r3_mod = (tail(r3_pr) if al_truthy(head(r3_pr)) else raise_err(("r3 parse: " + tail(r3_pr))))
    r3_fmap = map_put(map_put(map_put(map_put(map_put({}, "mem_ops", ["xfn_mem_ops", "xclo_mem_ops", 3]), "tbz_demo", ["xfn_tbz_demo", "xclo_tbz_demo", 2]), "leaf_mulh", ["xfn_leaf_mulh", "xclo_leaf_mulh", 2]), "leaf_need_frame", ["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2]), "leaf_ok", ["xfn_leaf_ok", "xclo_leaf_ok", 3])
    r3_cr = xa_be_a64_compile_mod_opts(r3_mod, r3_fmap, cmod0, None, True)
    _r3_chk = (raise_err(tail(r3_cr)) if al_truthy(xa_air_err_p(r3_cr)) else None)
    r3_irs = nth(0, tail(r3_cr))
    ir_leaf_ok = nth(0, r3_irs)
    ir_leaf_fr = nth(1, r3_irs)
    ir_leaf_mulh = nth(2, r3_irs)
    ir_tbz = nth(3, r3_irs)
    ir_mem = nth(4, r3_irs)
    lf_fn = nth(1, xa_air_mod_funcs(r3_mod))
    lf_2p = xa_be_a64_compile_fn_opts(lf_fn, r3_fmap, {}, cmod0, None, True)
    lf_id_2p = xa_cmod_xcmid(nth(1, tail(lf_2p)))
    ir_helper = nth(0, irs)
    skip_forms = [[sym("lbl"), "s"], [sym("bcond"), "eq", "e"], [sym("zeros"), 4096], [sym("lbl"), "e"], [sym("ret")]]
    skip_lay = xa_be_a64_layout_code_fixpoint(skip_forms, 0, 0)
    w_tbz = xa_be_a64_inst_word([sym("tbz"), 0, 3, "t"], 4194480, cbz_lbls)
    w_tbnz = xa_be_a64_inst_word([sym("tbnz"), 1, 35, "t"], 4194480, cbz_lbls)
    w_tbz_far = xa_be_a64_tbz_far_words(None, 0, 3, "t", 4194480, cbz_lbls)
    bad_tbz = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("tbz"), 0, 64, "f"], [sym("ret")]], None, 0, True)
    bad_numlbl = xa_be_a64_check_ir_opts([[sym("lbl"), "f"], [sym("b"), 999999], [sym("ret")]], None, 0, True)
    widen_tbz = xa_be_a64_layout_code_fixpoint([[sym("lbl"), "s"], [sym("tbz"), 0, 3, "far"], [sym("zeros"), 32772], [sym("lbl"), "far"], [sym("ret")]], 0, 0)
    lbl_new_r = xa_be_a64_new_lbl(".Ltst_", [None, None, cmod0])
    blk_lbl_r = xa_be_a64_alloc_blk_lbls(0, 2, {}, cmod0)
    xao_tbz_loc = xa_be_a64_enc_text_xao([[sym("lbl"), "fn_t"], [sym("lbl"), 12345], [sym("tbz"), 0, 3, 12345], [sym("ret")]])
    xao_tbz_ext = xa_be_a64_enc_text_xao([[sym("lbl"), "fn_e"], [sym("tbnz"), 1, 33, "ext_tgt"], [sym("ret")]])
    mh_vm = map_put(map_put(map_put({}, "b", 2), "a", 1), "d", 0)
    mh_lm = map_put(map_put(map_put({}, 2, [sym("raw-slot"), 2]), 1, [sym("raw-slot"), 1]), 0, [sym("raw-slot"), 0])
    mh_fr = [sym("a64-frame"), None, None, 0, 0, 0, 0, None, None, None, None, map_put(map_put(map_put({}, 2, -32), 1, -24), 0, -16), -48, -64, -80, -96, 96, {}, None, {}, None, 0, 0, {}, None, {}]
    mh_ctx = [fmap, {}, mh_lm, mh_vm, mh_fr, None, {}, {}, {}, None]
    mh_ins = xa_air_mk_inst([["d", "i64"]], "l.umulh", [[sym("var"), "a"], [sym("var"), "b"]], None, None, None)
    mh_ir = reverse(nth(0, xa_be_a64_lower_inst(mh_ins, 0, mfn, mh_ctx, [None, None, cmod0])))
    mir_no_hnd = xa_be_a64_build_mir(nth(0, xa_air_mod_funcs(r3_mod)), xa_air_ra_target_a64())
    mir_w_hnd = xa_be_a64_build_mir(nth(4, xa_air_mod_funcs(lmod)), xa_air_ra_target_a64())
    r4_ok = (((((((((((((((((((((((((((((((((al_bool((not (nth(0, mir_no_hnd) is None))) and al_bool((not (nth(0, mir_w_hnd) is None)))) if al_truthy(xa_be_a64_ir_has_exact_op_p(tr_ir, [sym("movz"), 21, 64, 1])) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbz"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbnz"))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(ir_tbz, sym("and-bm")))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_helper, sym("ldp-off"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_helper, sym("stp-off"))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_helper, [sym("str-x"), 16, 28, 224])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, [sym("str-x"), 31, 28, 224])) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("stur-x"), 11, 29, -48]))) else None) if al_num_eq(xa_list_len(mh_ir), 4) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("stur-x"), 16, 29, -16])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("umulh"), 16, 16, 17])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("ldur-x"), 17, 29, -32])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(mh_ir, [sym("ldur-x"), 16, 29, -24])) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stur-x")))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("umulh"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("smulh"))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stp-pre")))) else None) if al_truthy(xa_be_a64_ir_has_op_p(nth(2, widen_tbz), sym("tbz-far"))) else None) if al_num_eq(tail(w_tbz_far), 335544321) else None) if al_num_eq(head(w_tbz_far), 924319808) else None) if al_num_eq(w_tbnz, 3071803457) else None) if al_num_eq(w_tbz, 907542592) else None) if (head(bad_numlbl) is None) else None) if (head(bad_tbz) is None) else None) if al_equal(nth(3, xao_tbz_ext), [["TEXT_REL_A64_JUMP26", 4, "ext_tgt"]]) else None) if (nth(3, xao_tbz_loc) is None) else None) if al_equal(nth(2, xao_tbz_loc), [cons("fn_t", 0)]) else None) if numberp(head(blk_lbl_r).get(1)) else None) if numberp(head(blk_lbl_r).get(0)) else None) if numberp(head(lbl_new_r)) else None) if al_eq(nth(2, skip_lay), skip_forms) else None)
    r3_ok = ((((((((((((((((((((((((((((((((((al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_int")))) and (al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_to_int")))) and (al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_to_number")))) and (al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_ref")))) and al_bool((not al_truthy(xa_be_a64_rt_nogc_p("rt_b_elt")))))))) if al_truthy(xa_be_a64_rt_nogc_p("rt_ryu_ent_mv")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_el_core")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_big_cmp_abs")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_f64_both")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_b_nth")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_b_num_eq")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_b_ge")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_b_le")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_b_gt")) else None) if al_truthy(xa_be_a64_rt_nogc_p("rt_b_lt")) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("str-b"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-b"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("subs-i"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("cbz"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("str-x"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-x"))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, [sym("csel"), 2, 16, 31, "ne"])) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_arith, sym("csel"))) else None) if al_truthy(al_or(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbz")), lambda: xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbnz")))) else None) if al_num_eq(lf_id_2p, (xa_cmod_xcmid(cmod0) + 3)) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre"))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre")))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre")))) else None) if ("rt_gc_entry" in tail(rt_shk_pr)) else None) if (not (xa_air_rt_find_fn(xa_air_mod_funcs(head(rt_shk_pr)), "rt_b_cons") is None)) else None) if ("rt_call_clo_vec" in tail(rt_full_pr)) else None) if al_truthy(xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far"))) else None) if (head(bad_cbz) is None) else None) if al_num_eq(tail(w_cbz_far), 335544321) else None) if al_num_eq(head(w_cbz_far), 3036676160) else None) if al_num_eq(w_cbnz, 3036676161) else None) if al_num_eq(w_cbz, 3019898944) else None)
    sb_tr_ir = xa_be_a64_tramp_sb_ir()
    ir_clo = nth(4, irs)
    abi_f64str = xa_be_a64_rt_abi("rt_f64_to_str_raw")
    bm0 = xa_be_a64_encode_bitmask(6148914691236517205)
    imm_bm0 = reverse(xa_be_a64_emit_imm64_onto(0, 6148914691236517205, None))
    peep_in = [[sym("lbl"), "fn"], [sym("mov-rr"), 0, 0], [sym("add-i"), 1, 1, 0], [sym("sub-i"), 2, 2, 0], [sym("b"), 10], [sym("lbl"), 10], [sym("stur-x"), 2, 29, -16], [sym("ldur-x"), 3, 29, -16], [sym("mov-rr"), 3, 2], [sym("mov-rr"), 2, 3], [sym("stur-x"), 4, 29, -24], [sym("ldur-x"), 4, 29, -24], [sym("stur-x"), 31, 29, -16], [sym("ldur-x"), 0, 29, -16], [sym("ret")]]
    peep_out = xa_be_a64_peephole(peep_in)
    sd16_ir = reverse(nth(0, xa_be_a64_emit_storex([[sym("imm-type"), "i64"], [sym("var"), "b"], [sym("var"), "i"], [sym("imm-i"), 8], [sym("imm-i"), 16], [sym("var"), "v"]], {}, rx_lm, rx_vm, mfr, {}, [None, None, cmod0])))
    ovf_add_r = xa_be_a64_emit_alu_ovf_core(sym("add-ovf"), cons(sym("gpr"), 0), None, None, [sym("var"), "b"], [sym("imm-i"), 42], rx_lm, rx_vm, mfr, {}, [None, None, cmod0])
    addc_neg_r = xa_be_a64_emit_alu_ovf_core(sym("add-c"), cons(sym("gpr"), 0), None, None, [sym("var"), "b"], [sym("imm-i"), -1], rx_lm, rx_vm, mfr, {}, [None, None, cmod0])
    fma_vm = map_put(map_put(map_put(map_put({}, "c", 3), "b", 2), "a", 1), "d", 0)
    fma_lm = map_put(map_put(map_put(map_put({}, 3, [sym("raw-slot"), 0]), 2, "d2"), 1, "d1"), 0, "d0")
    fma_ir = reverse(nth(0, xa_be_a64_emit_fma(cons(sym("gpr"), -1), "f64", [sym("var"), "a"], [sym("var"), "b"], [sym("var"), "c"], fma_lm, fma_vm, mfr, {}, [None, None, cmod0])))
    r5_src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))"
    r5_pr = xa_air_parse_str(r5_src)
    r5_mod = (tail(r5_pr) if al_truthy(head(r5_pr)) else raise_err(("r5 parse: " + tail(r5_pr))))
    r5_fmap = map_put(map_put(map_put(map_put(map_put({}, "r5_trap_leaf", ["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1]), "r5_f64str", ["xfn_r5_f64str", "xclo_r5_f64str", 1]), "r5_mcp_big", ["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2]), "r5_mcp24", ["xfn_r5_mcp24", "xclo_r5_mcp24", 2]), "r5_tst", ["xfn_r5_tst", "xclo_r5_tst", 1])
    r5_cr = xa_be_a64_compile_mod_opts(r5_mod, r5_fmap, cmod0, None, True)
    _r5_chk = (raise_err(tail(r5_cr)) if al_truthy(xa_air_err_p(r5_cr)) else None)
    r5_irs = nth(0, tail(r5_cr))
    ir_r5_tst = nth(0, r5_irs)
    ir_r5_mcp = nth(1, r5_irs)
    ir_r5_mcp_big = nth(2, r5_irs)
    ir_r5_f64 = nth(3, r5_irs)
    ir_r5_trap = nth(4, r5_irs)
    shk_f64 = xa_be_a64_shake_rt_fns(r5_mod, xa_air_rt_full_mod("aarch64"), None)
    r1_src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))"
    r1_pr = xa_air_parse_str(r1_src)
    r1_mod = (tail(r1_pr) if al_truthy(head(r1_pr)) else raise_err(("r1 parse: " + tail(r1_pr))))
    r1_fmap = map_put(map_put(map_put(map_put({}, "r1_udiv32", ["xfn_r1_udiv32", "xclo_r1_udiv32", 2]), "r1_urem16", ["xfn_r1_urem16", "xclo_r1_urem16", 2]), "r1_udiv8", ["xfn_r1_udiv8", "xclo_r1_udiv8", 2]), "r1_cret", ["xfn_r1_cret", "xclo_r1_cret", 2])
    r1_cr = xa_be_a64_compile_mod_opts(r1_mod, r1_fmap, cmod0, None, True)
    _r1_chk = (raise_err(tail(r1_cr)) if al_truthy(xa_air_err_p(r1_cr)) else None)
    r1_irs = nth(0, tail(r1_cr))
    ir_r1_cr = nth(0, r1_irs)
    ir_r1_u8 = nth(1, r1_irs)
    ir_r1_r16 = nth(2, r1_irs)
    ir_r1_u32 = nth(3, r1_irs)
    r1_auw_idx = xa_be_a64_ir_index_exact(ir_r1_cr, [sym("bl"), "rt_arena_unwind_to"], 0)
    r1_mvc_idx = xa_be_a64_ir_index_exact(ir_r1_cr, [sym("str-x"), 16, 28, 216], 0)
    r1_mvm_idx = xa_be_a64_ir_index_exact(ir_r1_cr, [sym("str-x"), 16, 28, 224], 0)
    wb_only_pr = xa_air_parse_str("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))")
    wb_only_mod = (tail(wb_only_pr) if al_truthy(head(wb_only_pr)) else raise_err(("wb parse: " + tail(wb_only_pr))))
    wb_only_refs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(wb_only_mod), None)
    r1_ok = (((((al_bool((xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) >= 0)) and (al_bool((xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u8, sym("sbfm"), 0))) and (al_bool((xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) >= 0)) and (al_bool((xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) < xa_be_a64_ir_index_op(ir_r1_r16, sym("sbfm"), 0))) and (al_bool((xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) >= 0)) and al_bool((xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u32, sym("sbfm"), 0)))))))) if al_truthy(xa_be_a64_in_list_p("rt_rem_slot", wb_only_refs)) else None) if (r1_auw_idx < r1_mvm_idx) else None) if (r1_auw_idx < r1_mvc_idx) else None) if (r1_auw_idx >= 0) else None)
    btbl_a64 = xa_be_a64_x86data_to_a64_loop([[0, "xa_exports_table"], [46, 0], [46, 1112817986], [46, 0]], None)
    pk_sst = xa_be_a64_stream_add_fn_ir([[sym("lbl"), "_start"], [sym("lbl"), 1], [sym("adr-lbl"), 0, "msg"], [sym("cbz"), 0, 1], [sym("bcond"), "eq", "ext_miss"], [sym("movz"), 8, 93, 0], [sym("svc"), 0]], 0, xa_be_a64_stream_new(0, None))
    pk_ch0 = xa_be_a64_stream_finish_chunk(pk_sst)
    pk_ch1 = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir([[sym("lbl"), "ext_miss"], [sym("ret")]], 0, xa_be_a64_stream_new(0, None)))
    pk_elf = xa_be_a64_par_merge_packed([pk_ch0, pk_ch1], [[sym("lbl"), "msg"], [sym("bytes"), "ok"], [sym("zeros"), 6]], 0)
    r5_ok = (((((((((((((((((((((((((((((((((((((((((((((((((r1_ok if (head(pk_elf) > 65536) else None) if al_equal(nth(2, btbl_a64), [sym("u64"), 1112817986]) else None) if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_tbl") is None)) else None) if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_any") is None)) else None) if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_print_backtrace") is None)) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("brk"), 0])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("bl"), "rt_err_i64_val"])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("mov-rr"), 29, 31])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, [sym("stp-pre"), 29, 30, 31, -2])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_r5_f64, [sym("bl"), "rt_f64_to_str_raw"])) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp_big, sym("cmp-i"))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("cmp-i")))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("str-x"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldr-x"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("stp-off"))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldp-off"))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("and-bm")))) else None) if al_truthy(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("tst-bm"))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(fma_ir, [sym("fmadd-d"), 30, 1, 2, 30])) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(fma_ir, sym("stur-d")))) else None) if (not al_truthy(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(addc_neg_r))), sym("subs-i")))) else None) if al_truthy(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(ovf_add_r))), sym("adds-i"))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(sd16_ir, [sym("str-rx"), 2, 16, 1, 1])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(sd16_ir, [sym("add-i"), 16, 0, 16])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("ldur-x"), 0, 29, -16])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("stur-x"), 31, 29, -16])) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("ldur-x"), 4, 29, -24]))) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("b"), 10]))) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("add-i"), 1, 1, 0]))) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("mov-rr"), 2, 3]))) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("mov-rr"), 0, 0]))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(peep_out, [sym("mov-rr"), 3, 2])) else None) if al_truthy(xa_be_a64_ir_has_op_p(imm_bm0, sym("orr-bm0"))) else None) if al_num_eq(xa_list_len(imm_bm0), 1) else None) if al_num_eq(nth(0, bm0), 0) else None) if (not (bm0 is None)) else None) if al_equal(xa_be_a64_inst_word([sym("madd"), 0, 1, 2, 3], 0, {}), 2600602656) else None) if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_ryu_format") is None)) else None) if (not (xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_f64_to_str_raw") is None)) else None) if al_equal(nth(3, abi_f64str), True) else None) if (nth(2, abi_f64str) is None) else None) if al_equal(nth(1, abi_f64str), 1) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_clo, [sym("bl"), "rt_call_clo"])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(ir_clo, [sym("blr"), 16])) else None) if al_truthy(xa_be_a64_in_list_p("rt_arena_unwind_to_depth", er_nojit)) else None) if (not al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("bl"), "rt_arena_unwind_to"]))) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("bl"), "rt_arena_unwind_to_depth"])) else None) if al_truthy(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, [sym("ldur-x"), 0, 29, -240])) else None) if al_truthy(xa_be_a64_packed_far_unconditional_selftest()) else None)
    bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))")
    bj_mod = (tail(bj_pr) if al_truthy(head(bj_pr)) else raise_err(("a64 bj parse: " + tail(bj_pr))))
    bj_fmap = map_put({}, "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2])
    bj_cr = xa_be_a64_compile_mod_opts(bj_mod, bj_fmap, cmod0, None, True)
    bj_ir = (None if al_truthy(xa_air_err_p(bj_cr)) else nth(0, nth(0, tail(bj_cr))))
    fl_peep = xa_be_a64_peephole([[sym("cmp-i"), 0, 0], [sym("bcond"), "eq", 10], [sym("mov-rr"), 2, 3], [sym("csel"), 2, 1, 0, "eq"], [sym("lbl"), 10]])
    adv_ok = ((xa_be_a64_ir_has_exact_op_p(fl_peep, [sym("cmp-i"), 0, 0]) if al_truthy(xa_be_a64_ir_has_op_p(bj_ir, sym("cset"))) else None) if (not al_truthy(xa_air_err_p(bj_cr))) else None)
    if (al_truthy(xa_be_a64_far_unconditional_selftest()) and al_truthy(xa_be_a64_neon_selftest()) and (head(bad_chk) is None) and (head(bad_big) is None) and (head(bad_stl) is None) and (head(bad_ord) is None) and al_truthy(m4b_ok) and al_truthy(lim_ok) and al_truthy(gate_ok) and al_truthy(rx_ok) and al_truthy(shift_ok) and al_truthy(r3_ok) and al_truthy(r4_ok) and al_truthy(r5_ok) and al_truthy(adv_ok)):
        return True
    else:
        raise RuntimeError(("a64 selftest failed: " + format_sexp([sym("m4b"), m4b_ok, sym("lim"), lim_ok, sym("gate"), gate_ok, sym("rx"), rx_ok, sym("shift"), shift_ok, sym("r3"), r3_ok, sym("r4"), r4_ok, sym("r5"), r5_ok, sym("wcbz"), w_cbz, sym("wcbnz"), w_cbnz, sym("wcfar"), w_cbz_far, sym("badcbz"), head(bad_cbz), sym("widen"), xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far")), sym("reg-stp"), xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre")), sym("leaf-stp"), xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre")), sym("lfr-stp"), xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre")), sym("lfid"), lf_id_2p, sym("c0id"), xa_cmod_xcmid(cmod0), sym("arith-csel"), xa_be_a64_ir_has_op_p(ir_arith, sym("csel")), sym("leaf-csel"), xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel")), sym("leaf-ir"), ir_leaf_ok, sym("mem-ir"), ir_mem, sym("w64"), xa_be_a64_inst_word([sym("ldr-rx"), 0, 1, 2, 1], 0, {}), sym("w32"), xa_be_a64_inst_word([sym("ldrsw-rx"), 0, 1, 2, 1], 0, {}), sym("ws64"), xa_be_a64_inst_word([sym("str-rx"), 0, 1, 2, 0], 0, {}), sym("l64"), rx_l64, sym("l32"), rx_l32, sym("l1"), rx_l1, sym("lf64"), rx_lf64, sym("s64"), rx_s64, sym("s32"), rx_s32, sym("d16"), rx_d16, sym("sc3"), rx_sc3])))

