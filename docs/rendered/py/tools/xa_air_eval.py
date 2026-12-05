# [Alien pure view (python) | 475 fns, 0 structs | 33 effectful]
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
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Homogeneous list of strings (formatted tokens, function order, CLI args).
type XaaeStrList = list[str]

# Homogeneous list of fixnum integers (0..255 byte lists, kind metadata, unpacked float parts).
type XaaeIntList = list[int]

# Set of exited/dead arena generation ids (`gen -> bool`).
type XaaeGenSet = dict[int, bool]

# Map from virtual addresses to fixnum metadata (arena generation ids or allocation byte sizes).
type XaaeIntMap = dict[int, int]

# Sparse word-addressed virtual memory and Thread Context slot map (`addr/offset -> word/val`).
type XaaeMemMap = dict[int, Any]

# String-keyed metadata table (blocks, functions, data labels, SSA valtypes, CLI config).
type XaaeStrMap = dict[str, Any]

# Runtime SSA environment mapping string var names and symbol MV-count tags to values.
type XaaeEnvMap = dict[Any, Any]

# Stack of active arena frames pairing `(gen-id . owner-frame-id)`.
type XaaeArenaStack = list[tuple[int, int]]

# Explicit tail-recursive formatter stack of `(0 . literal-str)` and `(1 . runtime-val)` entries.
type XaaeFmtStk = list[tuple[int, Any]]

# Parser result pair `(t . value)` on success or `(nil . error-msg)` on failure.
type XaaeParseRes = tuple[bool, Any]

# Homogeneous list of key-value or element pairs.
type XaaePairList[A, B] = list[tuple[A, B]]

# Unary predicate function type.
type XaaePred[A] = Callable[[A], bool]

# Homogeneous list of arbitrary runtime or AST values.
type XaaeAnyList = list[Any]

# Homogeneous flat vector of arbitrary runtime or AST values.
type XaaeAnyVec = list[Any]

# Self-test case outcome #(name passed-p got-str expected-str).
type XaaeStResult = tuple[str, bool, str, str]

# List of recorded self-test case outcomes.
type XaaeStList = list[XaaeStResult]

# Minimum signed 61-bit Alien fixnum (-2^60), lower bound for unboxed fixnum arithmetic.
def xaire_fx_min():
    return -1152921504606846976

# Maximum signed 61-bit Alien fixnum (2^60 - 1), upper bound before BigInt promotion.
def xaire_fx_max():
    return 1152921504606846975

# Half-modulus (2^60) used for two's-complement sign folding of 61-bit fixnums.
def xaire_fx_half():
    return 1152921504606846976

# Full 61-bit wraparound modulus (2^61) for h.fx.* wrapping arithmetic.
def xaire_fx_mod():
    return 2305843009213693952

# Signed 64-bit minimum (-2^63), also used as the IEEE-754 f64->i64 overflow/NaN sentinel.
def xaire_i64_min():
    return -9223372036854775808

# Signed 64-bit maximum (2^63 - 1) for AIR-L i64 bounds and overflow checks.
def xaire_i64_max():
    return 9223372036854775807

# Unsigned 64-bit sign-bit threshold (2^63) for two's-complement wrapping and f64 sign bits.
def xaire_i64_half():
    return 9223372036854775808

# Full 64-bit modulus (2^64) for AIR-L unsigned wrapping and high-half multiply scaling.
def xaire_u64_mod():
    return 18446744073709551616

# Full 32-bit modulus (2^32) for splitting 64-bit bitwise ops into fixnum-safe halves.
def xaire_u32_mod():
    return 4294967296

# Checks whether a runtime value is a non-float integer within the signed 61-bit fixnum range.
def xaire_fixnum_p(v: Any) -> bool:
    return (numberp(v) and (al_bool((v >= -1152921504606846976)) and al_bool((v <= 1152921504606846975))))

# Wraps an arbitrary integer into signed 61-bit two's-complement range for h.fx.* ops.
def xaire_fx_wrap(n):
    r = (n % xaire_fx_mod())
    if (r >= xaire_fx_half()):
        return (r - xaire_fx_mod())
    else:
        return r

# Host fixnums fit in signed i64. Keep the original modulo path for boxed integers.
def xaire_i64_wrap(n):
    if al_truthy(xaire_fixnum_p(n)):
        return n
    else:
        r = (n % xaire_u64_mod())
        if (r >= xaire_i64_half()):
            return (r - xaire_u64_mod())
        else:
            return r

# Tail-recursive accumulator for computing 2^k in chunked 16/4/1-bit steps.
def xaire_pow2_loop(k, acc):
    if (k <= 0):
        return acc
    elif (k >= 16):
        return xaire_pow2_loop((k - 16), (acc * 65536))
    elif (k >= 4):
        return xaire_pow2_loop((k - 4), (acc * 16))
    else:
        return xaire_pow2_loop((k - 1), (acc * 2))

# Computes exact integer 2^k (clamping non-positive exponents to 1) for bit-width masks and shifts.
def xaire_pow2(k):
    if (k <= 0):
        return 1
    else:
        return xaire_pow2_loop(k, 1)

# Maps an AIR scalar type name to its bit width (1..64) for integer wrapping and sign/zero extension.
def xaire_type_bits(ty: Any) -> int:
    if al_equal(ty, "i8"):
        return 8
    elif al_equal(ty, "i16"):
        return 16
    elif al_equal(ty, "i32"):
        return 32
    elif al_equal(ty, "i64"):
        return 64
    elif al_equal(ty, "f32"):
        return 32
    elif al_equal(ty, "f64"):
        return 64
    elif al_equal(ty, "ptr"):
        return 64
    elif al_equal(ty, "val"):
        return 64
    elif al_equal(ty, "b1"):
        return 1
    else:
        return 64

# Computes byte size of an AIR scalar or SIMD vector type for memory alignment and stride calculations.
def xaire_type_bytes(ty: Any) -> int:
    if stringp(ty):
        if al_equal(ty, "i8"):
            return 1
        elif al_equal(ty, "i16"):
            return 2
        elif al_equal(ty, "i32"):
            return 4
        elif al_equal(ty, "f32"):
            return 4
        elif al_equal(ty, "b1"):
            return 1
        elif (al_equal(ty, "i64") or al_equal(ty, "f64") or al_equal(ty, "ptr") or al_equal(ty, "val")):
            return 8
        else:
            return 8
    elif (pairp(ty) and al_equal(head(ty), sym("vec"))):
        return (xaire_type_bytes(nth(1, ty)) * nth(2, ty))
    else:
        return 8

# Wraps an integer into signed two's-complement range for an arbitrary AIR integer bit width.
def xaire_int_wrap(n, w):
    if al_num_eq(w, 64):
        return xaire_i64_wrap(n)
    else:
        m = xaire_pow2(w)
        h = xaire_pow2((w - 1))
        r = (n % m)
        if (r >= h):
            return (r - m)
        else:
            return r

# Masks an integer into unsigned [0, 2^w) range for bitwise, shift, and unsigned AIR-L operations.
def xaire_uwrap(n, w):
    if al_num_eq(w, 64):
        return (n % xaire_u64_mod())
    else:
        return (n % xaire_pow2(w))

# Splits 64-bit values into 32-bit halves so bitwise AND/OR/XOR stay within 61-bit host fixnums.
def xaire_u64_binop(a, b, kind):
    ua = xaire_uwrap(a, 64)
    ub = xaire_uwrap(b, 64)
    m = xaire_u32_mod()
    alo = (ua % m)
    ahi = al_div(ua, m)
    blo = (ub % m)
    bhi = al_div(ub, m)
    rlo = (lambda __xar_k: ((alo & blo) if al_equal(__xar_k, 0) else ((alo | blo) if al_equal(__xar_k, 1) else (alo ^ blo))))(kind)
    rhi = (lambda __xar_k: ((ahi & bhi) if al_equal(__xar_k, 0) else ((ahi | bhi) if al_equal(__xar_k, 1) else (ahi ^ bhi))))(kind)
    return ((rhi * m) + rlo)

# Exact 64-bit unsigned bitwise AND implemented via 32-bit fixnum half-words.
def xaire_u64_and(a, b):
    return xaire_u64_binop(a, b, 0)

# Exact 64-bit unsigned bitwise OR implemented via 32-bit fixnum half-words.
def xaire_u64_or(a, b):
    return xaire_u64_binop(a, b, 1)

# Exact 64-bit unsigned bitwise XOR implemented via 32-bit fixnum half-words.
def xaire_u64_xor(a, b):
    return xaire_u64_binop(a, b, 2)

# Computes width-masked bitwise complement by subtracting from 2^w - 1.
def xaire_u64_not(a, w):
    u = xaire_uwrap(a, w)
    m = (xaire_u64_mod() if al_num_eq(w, 64) else xaire_pow2(w))
    return ((m - 1) - u)

# Tail-recursive bit-counting loop over an unsigned integer for l.popcnt.
def xaire_popcnt_loop(u, acc):
    if (u <= 0):
        return acc
    else:
        return xaire_popcnt_loop(al_div(u, 2), (acc + (u % 2)))

# Counts set bits in a width-masked integer for the AIR-L l.popcnt instruction.
def xaire_popcnt(a, w):
    return xaire_popcnt_loop(xaire_uwrap(a, w), 0)

# Tail-recursive bit-length counter used by l.clz and dyadic float normalization.
def xaire_bitlen_loop(u, acc):
    if (u <= 0):
        return acc
    else:
        return xaire_bitlen_loop(al_div(u, 2), (acc + 1))

# Counts leading zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.clz.
def xaire_clz64(a):
    u = xaire_uwrap(a, 64)
    if al_num_eq(u, 0):
        return 64
    else:
        return (64 - xaire_bitlen_loop(u, 0))

# Tail-recursive trailing-zero counter that halts at the lowest set bit.
def xaire_ctz_loop(u, acc):
    if ((u <= 0) or al_num_eq((u % 2), 1)):
        return acc
    else:
        return xaire_ctz_loop(al_div(u, 2), (acc + 1))

# Counts trailing zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.ctz.
def xaire_ctz64(a):
    u = xaire_uwrap(a, 64)
    if al_num_eq(u, 0):
        return 64
    else:
        return xaire_ctz_loop(u, 0)

# Tail-recursive byte-reversal loop shifting one octet per step for l.bswap.
def xaire_bswap_loop(u, nbytes, acc):
    if (nbytes <= 0):
        return acc
    else:
        return xaire_bswap_loop(al_div(u, 256), (nbytes - 1), ((acc * 256) + (u % 256)))

# Reverses byte order of a w-bit integer and re-wraps as signed for AIR-L l.bswap.
def xaire_bswap(a, w):
    nb = al_div(w, 8)
    return xaire_int_wrap(xaire_bswap_loop(xaire_uwrap(a, w), nb, 0), w)

# Performs 32-bit right rotation modulo 32, wrapping signed only when the destination width is i32.
def xaire_rotr32(a, k, w):
    u = xaire_uwrap(a, 32)
    r = (k % 32)
    res = (
        u
        if al_num_eq(r, 0)
        else (
            lambda p:
                (
                    lambda p2:
                        (lambda lo: (lambda hi: ((lo * p2) + hi))(al_div(u, p)))((u % p))
                )(xaire_pow2((32 - r)))
        )(xaire_pow2(r))
    )
    if al_num_eq(w, 32):
        return xaire_int_wrap(res, 32)
    else:
        return res

# Truncated-toward-zero integer division matching x86-64 IDIV/AIR-L l.sdiv semantics.
def xaire_trunc_div(a, b):
    neg = al_bool((not al_equal(al_bool((a < 0)), al_bool((b < 0)))))
    aa = ((0 - a) if (a < 0) else a)
    bb = ((0 - b) if (b < 0) else b)
    q = al_div(aa, bb)
    if al_truthy(neg):
        return (0 - q)
    else:
        return q

# Truncated-toward-zero integer remainder whose sign matches the dividend for AIR-L l.srem.
def xaire_trunc_rem(a, b):
    return (a - (xaire_trunc_div(a, b) * b))

# Tail-recursive counter for computing proper-list length without host stack growth.
def xaire_list_len_loop[A](xs: list[A], n: int) -> int:
    if (xs is None):
        return n
    else:
        return xaire_list_len_loop(tail(xs), al_wrap((n + 1)))

# Computes the length of a proper list in O(n) tail-recursively.
def xaire_list_len[A](xs: list[A]) -> int:
    return xaire_list_len_loop(xs, 0)

# Verifies that a host value is a nil-terminated proper list (rejecting dotted pairs).
def xaire_proper_list_p(xs: Any) -> bool:
    if (xs is None):
        return True
    elif pairp(xs):
        return xaire_proper_list_p(tail(xs))
    else:
        return None

# Tail-recursively reverses a prefix list onto a tail list.
def xaire_rev_append[A](rxs: list[A], tail_2: list[A]) -> list[A]:
    if (rxs is None):
        return tail_2
    else:
        return xaire_rev_append(tail(rxs), cons(head(rxs), tail_2))

# Tail-recursive list concatenation built on reverse and xaire-rev-append.
def xaire_append[A](xs: list[A], ys: list[A]) -> list[A]:
    return xaire_rev_append(reverse(xs), ys)

# Tail-recursive loop rebuilding a list with one indexed element replaced.
def xaire_list_set_loop[A](xs: list[A], idx: int, v: A, i: int, acc: list[A]) -> list[A]:
    if (xs is None):
        return reverse(acc)
    else:
        return xaire_list_set_loop(tail(xs), idx, v, (i + 1), cons((v if al_num_eq(i, idx) else head(xs)), acc))

# Functional indexed update for struct field lists without mutating host state.
def xaire_list_set[A](xs: list[A], idx: int, v: A) -> list[A]:
    return xaire_list_set_loop(xs, idx, v, 0, None)

# Tail-recursively checks whether every element of a list satisfies an effect-polymorphic unary predicate.
# !caps: !e
def xaire_list_every[A](pred: Callable[[A], bool], xs: list[A]) -> bool:
    if (xs is None):
        return True
    elif al_truthy(pred(head(xs))):
        return xaire_list_every(pred, tail(xs))
    else:
        return None

# Tail-recursively maps an effect-polymorphic unary function over a list, preserving element order.
# !caps: !e
def xaire_list_map_loop[A, B](f: Callable[[A], B], xs: list[A], acc: list[B]) -> list[B]:
    if (xs is None):
        return reverse(acc)
    else:
        return xaire_list_map_loop(f, tail(xs), cons(f(head(xs)), acc))

# Tail-recursive loop interspersing single spaces between string fragments.
def xaire_join_sp_loop(xs: XaaeStrList, acc: XaaeStrList) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        nxt = tail(xs)
        if (nxt is None):
            return bytes_concat(reverse(cons(head(xs), acc)))
        else:
            return xaire_join_sp_loop(nxt, cons(" ", cons(head(xs), acc)))

# Joins a list of formatted strings with spaces for multi-value and trap output.
def xaire_join_sp(xs: XaaeStrList) -> str:
    if (xs is None):
        return ""
    else:
        return xaire_join_sp_loop(xs, None)

# Decodes an ASCII hex digit code point to 0..15, returning -1 on invalid characters.
def xaire_hex_val(cc: int) -> int:
    if ((cc >= 48) and (cc <= 57)):
        return al_wrap((cc - 48))
    elif ((cc >= 97) and (cc <= 102)):
        return al_wrap((cc - 87))
    elif ((cc >= 65) and (cc <= 70)):
        return al_wrap((cc - 55))
    else:
        return -1

# Tail-recursive hex accumulator returning nil if any character is non-hexadecimal.
def xaire_parse_hex_loop(s: str, i: int, n: int, acc: Any):
    if (i >= n):
        return acc
    else:
        d = xaire_hex_val(al_at(s, i))
        if (d < 0):
            return None
        else:
            return xaire_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))

# Parses an unsigned hexadecimal string for #x... IEEE-754 bit-pattern float literals.
def xaire_parse_hex(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    else:
        return xaire_parse_hex_loop(s, 0, n, 0)

# Checks that every character in a string slice is an ASCII decimal digit.
def xaire_all_digits_p(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        cc = al_at(s, i)
        if ((cc >= 48) and (cc <= 57)):
            return xaire_all_digits_p(s, al_wrap((i + 1)), n)
        else:
            return None

# Safely parses an optional-sign decimal integer string (e.g., --fuel), returning nil on invalid text.
def xaire_parse_int_str(s: str):
    n = al_len(s)
    if al_num_eq(n, 0):
        return None
    elif ((n > 1) and al_num_eq(al_at(s, 0), 45) and al_truthy(xaire_all_digits_p(s, 1, n))):
        return al_int(s)
    elif al_truthy(xaire_all_digits_p(s, 0, n)):
        return al_int(s)
    else:
        return None

# Converts a nibble 0..15 to its lowercase ASCII hexadecimal single-byte string.
def xaire_hex_digit_ch(d: int) -> str:
    if (d < 10):
        return bytes_byte(al_wrap((48 + d)))
    else:
        return bytes_byte(al_wrap((87 + d)))

# Tail-recursive unsigned integer to lowercase hex digit accumulator.
def xaire_to_hex_loop(u: Any, acc: XaaeStrList) -> str:
    if al_num_eq(u, 0):
        if (acc is None):
            return "0"
        else:
            return bytes_concat(acc)
    else:
        return xaire_to_hex_loop(al_div(u, 16), cons(xaire_hex_digit_ch((u % 16)), acc))

# Formats a 64-bit unsigned address or value in lowercase hexadecimal for diagnostics and ptr printing.
def xaire_to_hex(u: Any) -> str:
    return xaire_to_hex_loop(xaire_uwrap(u, 64), None)

# Normalizes an AIR symbol or string token to a non-empty identifier string (lowercasing strings).
def xaire_ident_str(x: Any) -> str | None:
    if symbolp(x):
        s = symbol_to_string(x)
        if (al_len(s) > 0):
            return s
        else:
            return None
    elif stringp(x):
        if (al_len(x) > 0):
            return string_downcase(x)
        else:
            return None
    else:
        return None

# Extracts a valid AIR SSA variable or parameter identifier, rejecting the reserved boolean symbol t.
def xaire_val_ident_str(x: Any) -> str | None:
    s = xaire_ident_str(x)
    if ((s is None) or al_equal(s, "t")):
        return None
    else:
        return s

# Converts a host list to a host vector, handling the empty-list case cleanly.
def xaire_list_to_vec[A](xs: list[A]) -> list[A]:
    if (xs is None):
        return []
    else:
        return vec(*xs)

# Tail-recursive reverse-index traversal converting a host vector into a list.
def xaire_vec_to_list_loop[A](v: list[A], i: int, acc: list[A]) -> list[A]:
    if (i < 0):
        return acc
    else:
        return xaire_vec_to_list_loop(v, al_wrap((i - 1)), cons(al_vec_ref(v, i), acc))

# Materializes a host vector's elements as a list for uniform traversal and formatting.
def xaire_vec_to_list[A](v: list[A]) -> list[A]:
    return xaire_vec_to_list_loop(v, al_wrap((al_len(v) - 1)), None)

# Constant f64 value 2^64 used to accelerate large-exponent ldexp scaling.
def xaire_f64_two64() -> float:
    return (f64(4294967296) * f64(4294967296))

# Constructs IEEE-754 negative zero (-0.0) to preserve signed-zero rounding rules.
def xaire_f64_neg_zero() -> float:
    return (f64(0) * f64(-1))

# Constructs a canonical IEEE-754 quiet NaN via 0.0 / 0.0.
def xaire_f64_nan() -> float:
    return al_div(float(f64(0)), float(f64(0)))

# Constructs IEEE-754 positive infinity (+inf).
def xaire_f64_inf() -> float:
    return f64("inf")

# Constructs IEEE-754 negative infinity (-inf).
def xaire_f64_ninf() -> float:
    return f64("-inf")

# Tests IEEE-754 NaN via reflexivity failure (x != x).
def xaire_f64_nan_p(x: float) -> bool:
    return al_bool((not al_num_eq(x, x)))

# Distinguishes -0.0 from +0.0 using the sign of 1.0 / x.
def xaire_f64_neg_zero_p(x: float) -> bool:
    return (al_bool(al_num_eq(x, f64(0))) and al_bool((al_div(float(f64(1)), float(x)) < f64(0))))

# Tail-recursive power-of-two scaling (x * 2^k) in 64-bit and 1-bit steps without libm.
def xaire_f64_ldexp(x: float, k: int) -> float:
    if al_num_eq(k, 0):
        return x
    elif (k >= 64):
        return xaire_f64_ldexp((x * xaire_f64_two64()), (k - 64))
    elif (k >= 1):
        return xaire_f64_ldexp((x * f64(2)), (k - 1))
    elif (k <= -64):
        return xaire_f64_ldexp(al_div(float(x), float(xaire_f64_two64())), (k + 64))
    else:
        return xaire_f64_ldexp(al_div(float(x), float(f64(2))), (k + 1))

# Decodes a raw 64-bit IEEE-754 bit pattern (normals, subnormals, inf, NaN, -0.0) into an f64.
def xaire_bits_to_f64(u64: Any) -> float:
    u = xaire_uwrap(u64, 64)
    sign = al_div(u, xaire_i64_half())
    rem1 = (u % xaire_i64_half())
    p52 = 4503599627370496
    exp = al_div(rem1, p52)
    frac = (rem1 % p52)
    mag = ((xaire_f64_inf() if al_num_eq(frac, 0) else xaire_f64_nan()) if al_num_eq(exp, 2047) else ((f64(0) if al_num_eq(frac, 0) else xaire_f64_ldexp(f64(frac), -1074)) if al_num_eq(exp, 0) else xaire_f64_ldexp(f64((p52 + frac)), (exp - 1075))))
    if al_truthy(xaire_f64_nan_p(mag)):
        return mag
    elif al_num_eq(sign, 1):
        return (mag * f64(-1))
    else:
        return mag

# Normalizes a positive f64 into [2^52, 2^53) while tracking its biased IEEE-754 exponent.
def xaire_f64_scale_step(ax: float, e: int, lo: float, hi: float) -> tuple[float, int]:
    if (ax < lo):
        return xaire_f64_scale_step((ax * f64(2)), (e - 1), lo, hi)
    elif (not (ax < hi)):
        return xaire_f64_scale_step(al_div(float(ax), float(f64(2))), (e + 1), lo, hi)
    else:
        return cons(ax, e)

# Encodes an f64 into its exact 64-bit IEEE-754 bit pattern (canonical qNaN for NaN, preserving -0.0).
def xaire_f64_to_bits(x: float):
    if al_truthy(xaire_f64_nan_p(x)):
        return 9221120237041090560
    elif al_num_eq(x, xaire_f64_inf()):
        return 9218868437227405312
    elif al_num_eq(x, xaire_f64_ninf()):
        return 18442240474082181120
    elif al_num_eq(x, f64(0)):
        if al_truthy(xaire_f64_neg_zero_p(x)):
            return xaire_i64_half()
        else:
            return 0
    else:
        sign = (1 if (x < f64(0)) else 0)
        ax = ((x * f64(-1)) if al_num_eq(sign, 1) else x)
        p52 = 4503599627370496
        min_norm = xaire_f64_ldexp(f64(1), -1022)
        sign_bit = (sign * xaire_i64_half())
        if (ax < min_norm):
            frac = f64_to_int(xaire_f64_ldexp(ax, 1074))
            return (sign_bit + frac)
        else:
            lo = f64(p52)
            hi = f64((p52 * 2))
            sc = xaire_f64_scale_step(ax, 1075, lo, hi)
            mant = f64_to_int(head(sc))
            exp = tail(sc)
            frac = (mant - p52)
            return (sign_bit + ((exp * p52) + frac))

# Decodes a 32-bit IEEE-754 binary32 bit pattern into an exact f64 representation.
def xaire_bits32_to_f64(u32: Any) -> float:
    u = xaire_uwrap(u32, 32)
    p31 = 2147483648
    p23 = 8388608
    sign = al_div(u, p31)
    rem1 = (u % p31)
    exp = al_div(rem1, p23)
    frac = (rem1 % p23)
    mag = ((xaire_f64_inf() if al_num_eq(frac, 0) else xaire_f64_nan()) if al_num_eq(exp, 255) else ((f64(0) if al_num_eq(frac, 0) else xaire_f64_ldexp(f64(frac), -149)) if al_num_eq(exp, 0) else xaire_f64_ldexp(f64((p23 + frac)), (exp - 150))))
    if al_truthy(xaire_f64_nan_p(mag)):
        return mag
    elif al_num_eq(sign, 1):
        return (mag * f64(-1))
    else:
        return mag

# Rounds an f64 to IEEE-754 binary32 bits using exact round-to-nearest-even across normal and subnormal ranges.
def xaire_f64_to_bits32(x: float) -> int:
    if al_truthy(xaire_f64_nan_p(x)):
        return 2143289344
    elif al_num_eq(x, xaire_f64_inf()):
        return 2139095040
    elif al_num_eq(x, xaire_f64_ninf()):
        return 4286578688
    elif al_num_eq(x, f64(0)):
        if al_truthy(xaire_f64_neg_zero_p(x)):
            return 2147483648
        else:
            return 0
    else:
        u64 = xaire_f64_to_bits(x)
        p52 = 4503599627370496
        sign = al_div(u64, xaire_i64_half())
        rem1 = (u64 % xaire_i64_half())
        exp64 = al_div(rem1, p52)
        frac64 = (rem1 % p52)
        mant53 = (p52 + frac64)
        e64 = (exp64 - 1075)
        sb32 = (sign * 2147483648)
        if (e64 <= -203):
            return sb32
        else:
            shift = (-126 - (e64 + 52))
            total_r = ((29 + shift) if (shift > 0) else 29)
            den = xaire_pow2(total_r)
            q = al_div(mant53, den)
            rem = (mant53 % den)
            half = al_div(den, 2)
            up = (al_bool((rem > half)) or (al_bool(al_num_eq(rem, half)) and al_bool(al_num_eq((q % 2), 1))))
            q1 = ((q + 1) if al_truthy(up) else q)
            if (shift > 0):
                if (q1 >= 8388608):
                    return (sb32 + 8388608)
                else:
                    return (sb32 + q1)
            else:
                exp32 = ((exp64 - 896) + (1 if (q1 >= 16777216) else 0))
                q2 = (al_div(q1, 2) if (q1 >= 16777216) else q1)
                if (exp32 >= 255):
                    return (sb32 + 2139095040)
                else:
                    return (sb32 + ((exp32 * 8388608) + (q2 - 8388608)))

# Rounds an f64 value to single-precision binary32 semantics via binary32 bit round-trip.
def xaire_round_f32(x: float) -> float:
    return xaire_bits32_to_f64(xaire_f64_to_bits32(x))

# Implements AIR-L l.cvt.i64.f64 truncating toward zero and returning INT64_MIN on NaN, inf, or |x| >= 2^63.
def xaire_cvt_f64_to_i64(x: float):
    u = xaire_f64_to_bits(x)
    p52 = 4503599627370496
    sign = al_div(u, xaire_i64_half())
    rem1 = (u % xaire_i64_half())
    exp = al_div(rem1, p52)
    frac = (rem1 % p52)
    if al_num_eq(exp, 2047):
        return xaire_i64_min()
    elif (exp < 1023):
        return 0
    else:
        ub = (exp - 1023)
        if (ub >= 63):
            return xaire_i64_min()
        else:
            m = (p52 + frac)
            mag = ((m * xaire_pow2((ub - 52))) if (ub >= 52) else al_div(m, xaire_pow2((52 - ub))))
            if al_num_eq(sign, 1):
                return (0 - mag)
            else:
                return mag

# Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) to binary64 round-to-nearest-even.
def xaire_round_dyadic_f64(mag: Any, exp: int, sign: int) -> float:
    if al_num_eq(mag, 0):
        if al_num_eq(sign, 1):
            return xaire_f64_neg_zero()
        else:
            return f64(0)
    else:
        bl = xaire_bitlen_loop(mag, 0)
        sh = (bl - 53)
        e_top = (exp + (bl - 1))
        if (e_top > 1023):
            if al_num_eq(sign, 1):
                return xaire_f64_ninf()
            else:
                return xaire_f64_inf()
        elif (e_top < -1075):
            if al_num_eq(sign, 1):
                return xaire_f64_neg_zero()
            else:
                return f64(0)
        else:
            sh1 = ((-1074 - exp) if (e_top < -1022) else sh)
            mant = (
                (mag * xaire_pow2((0 - sh1)))
                if (sh1 <= 0)
                else (
                    lambda d:
                        (
                            lambda q:
                                (
                                    lambda rem:
                                        (
                                            lambda half:
                                                (
                                                    lambda up:
                                                        ((q + 1) if al_truthy(up) else q)
                                                )((al_bool((rem > half)) or (al_bool(al_num_eq(rem, half)) and al_bool(al_num_eq((q % 2), 1)))))
                                        )(al_div(d, 2))
                                )((mag % d))
                        )(al_div(mag, d))
                )(xaire_pow2(sh1))
            )
            exp1 = (exp + sh1)
            p52 = 4503599627370496
            p53 = 9007199254740992
            norm_mant = (al_div(mant, 2) if (mant >= p53) else mant)
            norm_exp = ((exp1 + 1) if (mant >= p53) else exp1)
            top_e = (norm_exp + 52)
            if (top_e > 1023):
                if al_num_eq(sign, 1):
                    return xaire_f64_ninf()
                else:
                    return xaire_f64_inf()
            elif (norm_mant < p52):
                return xaire_bits_to_f64(((sign * xaire_i64_half()) + norm_mant))
            else:
                biased = (top_e + 1023)
                return xaire_bits_to_f64(((sign * xaire_i64_half()) + ((biased * p52) + (norm_mant - p52))))

# Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) directly to binary32 without double rounding.
def xaire_round_dyadic_f32(mag: Any, exp: int, sign: int) -> float:
    if al_num_eq(mag, 0):
        if al_num_eq(sign, 1):
            return xaire_f64_neg_zero()
        else:
            return f64(0)
    else:
        bl = xaire_bitlen_loop(mag, 0)
        sh = (bl - 24)
        e_top = (exp + (bl - 1))
        if (e_top > 127):
            if al_num_eq(sign, 1):
                return xaire_f64_ninf()
            else:
                return xaire_f64_inf()
        elif (e_top < -150):
            if al_num_eq(sign, 1):
                return xaire_f64_neg_zero()
            else:
                return f64(0)
        else:
            sh1 = ((-149 - exp) if (e_top < -126) else sh)
            mant = (
                (mag * xaire_pow2((0 - sh1)))
                if (sh1 <= 0)
                else (
                    lambda d:
                        (
                            lambda q:
                                (
                                    lambda rem:
                                        (
                                            lambda half:
                                                (
                                                    lambda up:
                                                        ((q + 1) if al_truthy(up) else q)
                                                )((al_bool((rem > half)) or (al_bool(al_num_eq(rem, half)) and al_bool(al_num_eq((q % 2), 1)))))
                                        )(al_div(d, 2))
                                )((mag % d))
                        )(al_div(mag, d))
                )(xaire_pow2(sh1))
            )
            exp1 = (exp + sh1)
            p23 = 8388608
            p24 = 16777216
            norm_mant = (al_div(mant, 2) if (mant >= p24) else mant)
            norm_exp = ((exp1 + 1) if (mant >= p24) else exp1)
            top_e = (norm_exp + 23)
            if (top_e > 127):
                if al_num_eq(sign, 1):
                    return xaire_f64_ninf()
                else:
                    return xaire_f64_inf()
            elif (norm_mant < p23):
                return xaire_bits32_to_f64(((sign * 2147483648) + norm_mant))
            else:
                biased = (top_e + 127)
                return xaire_bits32_to_f64(((sign * 2147483648) + ((biased * p23) + (norm_mant - p23))))

# Unpacks a finite f64 into exact integer components (list sign significand exponent) for software FMA.
def xaire_f64_unpack_fin(x: float) -> XaaeIntList:
    u = xaire_f64_to_bits(x)
    p52 = 4503599627370496
    sign = al_div(u, xaire_i64_half())
    rem1 = (u % xaire_i64_half())
    exp = al_div(rem1, p52)
    frac = (rem1 % p52)
    if (al_num_eq(exp, 0) and al_num_eq(frac, 0)):
        return [sign, 0, 0]
    elif al_num_eq(exp, 0):
        return [sign, frac, -1074]
    else:
        return [sign, (p52 + frac), (exp - 1075)]

# Computes single-rounding IEEE-754 fused multiply-add (a*b + c) for f64/f32 using exact BigInt arithmetic and sticky bits.
def xaire_fma_core(a: float, b: float, c: float, is_f32: bool) -> float:
    if (al_truthy(xaire_f64_nan_p(a)) or
        al_truthy(xaire_f64_nan_p(b)) or
        al_truthy(xaire_f64_nan_p(c))):
        return xaire_f64_nan()
    elif (al_num_eq(a, xaire_f64_inf()) or
        al_num_eq(a, xaire_f64_ninf()) or
        al_num_eq(b, xaire_f64_inf()) or
        al_num_eq(b, xaire_f64_ninf())):
        if (al_num_eq(a, f64(0)) or al_num_eq(b, f64(0))):
            return xaire_f64_nan()
        else:
            p = (a * b)
            pneg = al_bool((p < f64(0)))
            if (al_num_eq(c, xaire_f64_inf()) and al_truthy(pneg)):
                return xaire_f64_nan()
            elif (al_num_eq(c, xaire_f64_ninf()) and (not al_truthy(pneg))):
                return xaire_f64_nan()
            else:
                return p
    elif (al_num_eq(c, xaire_f64_inf()) or al_num_eq(c, xaire_f64_ninf())):
        return c
    else:
        ua = xaire_f64_unpack_fin(a)
        ub = xaire_f64_unpack_fin(b)
        uc = xaire_f64_unpack_fin(c)
        sa = nth(0, ua)
        ma = nth(1, ua)
        ea = nth(2, ua)
        sb = nth(0, ub)
        mb = nth(1, ub)
        eb = nth(2, ub)
        sc = nth(0, uc)
        mc = nth(1, uc)
        ec = nth(2, uc)
        psign = (0 if al_num_eq(sa, sb) else 1)
        pmag = (ma * mb)
        pexp = (ea + eb)
        if (al_num_eq(pmag, 0) and al_num_eq(mc, 0)):
            if (al_num_eq(psign, 1) and al_num_eq(sc, 1)):
                return xaire_f64_neg_zero()
            else:
                return f64(0)
        elif al_num_eq(pmag, 0):
            if al_truthy(is_f32):
                return xaire_round_f32(c)
            else:
                return c
        elif al_num_eq(mc, 0):
            if al_truthy(is_f32):
                return xaire_round_dyadic_f32(pmag, pexp, psign)
            else:
                return xaire_round_dyadic_f64(pmag, pexp, psign)
        else:
            p_signed = ((0 - pmag) if al_num_eq(psign, 1) else pmag)
            c_signed = ((0 - mc) if al_num_eq(sc, 1) else mc)
            diff = (pexp - ec)
            if (diff > 120):
                sh = (diff - 120)
                d = xaire_pow2(sh)
                c_hi = xaire_trunc_div(c_signed, d)
                c_stk = (0 if al_num_eq((c_signed % d), 0) else (-1 if (c_signed < 0) else 1))
                p_sc = (p_signed * xaire_pow2(120))
                tot = (p_sc + (c_hi + c_stk))
                tsign = (1 if (tot < 0) else 0)
                tmag = ((0 - tot) if (tot < 0) else tot)
                if al_num_eq(tot, 0):
                    return f64(0)
                elif al_truthy(is_f32):
                    return xaire_round_dyadic_f32(tmag, (pexp - 120), tsign)
                else:
                    return xaire_round_dyadic_f64(tmag, (pexp - 120), tsign)
            elif (diff < -120):
                sh = (-120 - diff)
                d = xaire_pow2(sh)
                p_hi = xaire_trunc_div(p_signed, d)
                p_stk = (0 if al_num_eq((p_signed % d), 0) else (-1 if (p_signed < 0) else 1))
                c_sc = (c_signed * xaire_pow2(120))
                tot = (c_sc + (p_hi + p_stk))
                tsign = (1 if (tot < 0) else 0)
                tmag = ((0 - tot) if (tot < 0) else tot)
                if al_num_eq(tot, 0):
                    return f64(0)
                elif al_truthy(is_f32):
                    return xaire_round_dyadic_f32(tmag, (ec - 120), tsign)
                else:
                    return xaire_round_dyadic_f64(tmag, (ec - 120), tsign)
            else:
                base_e = (pexp if (pexp < ec) else ec)
                p_sc = (p_signed * xaire_pow2((pexp - base_e)))
                c_sc = (c_signed * xaire_pow2((ec - base_e)))
                tot = (p_sc + c_sc)
                if al_num_eq(tot, 0):
                    return f64(0)
                else:
                    tsign = (1 if (tot < 0) else 0)
                    tmag = ((0 - tot) if (tot < 0) else tot)
                    if al_truthy(is_f32):
                        return xaire_round_dyadic_f32(tmag, base_e, tsign)
                    else:
                        return xaire_round_dyadic_f64(tmag, base_e, tsign)

# Double-precision single-rounding FMA wrapper for AIR-L l.fma and SIMD f64 v.fma.
def xaire_f64_fma(a: float, b: float, c: float) -> float:
    return xaire_fma_core(a, b, c, None)

# Single-precision single-rounding FMA wrapper avoiding double rounding via direct binary32 rounding.
def xaire_f32_fma(a: float, b: float, c: float) -> float:
    return xaire_fma_core(a, b, c, True)

# Evaluates ordered and unordered IEEE-754 floating-point comparison predicates for AIR-L l.fcmp.
def xaire_fcmp(pred: str, a: float, b: float) -> bool:
    ord = (al_bool(al_num_eq(a, a)) and al_bool(al_num_eq(b, b)))
    if (al_equal(pred, "eq") or al_equal(pred, "oeq") or al_equal(pred, "==")):
        return (al_bool(al_num_eq(a, b)) if al_truthy(ord) else None)
    elif (al_equal(pred, "ne") or al_equal(pred, "une") or al_equal(pred, "!=")):
        return (al_bool((not al_truthy(ord))) or al_bool((not al_num_eq(a, b))))
    elif al_equal(pred, "one"):
        return (al_bool((not al_num_eq(a, b))) if al_truthy(ord) else None)
    elif al_equal(pred, "ueq"):
        return (al_bool((not al_truthy(ord))) or al_bool(al_num_eq(a, b)))
    elif (al_equal(pred, "lt") or al_equal(pred, "olt") or al_equal(pred, "<")):
        return (al_bool((a < b)) if al_truthy(ord) else None)
    elif (al_equal(pred, "le") or al_equal(pred, "ole") or al_equal(pred, "<=")):
        return ((al_bool((a < b)) or al_bool(al_num_eq(a, b))) if al_truthy(ord) else None)
    elif (al_equal(pred, "gt") or al_equal(pred, "ogt") or al_equal(pred, ">")):
        return (al_bool((a > b)) if al_truthy(ord) else None)
    elif (al_equal(pred, "ge") or al_equal(pred, "oge") or al_equal(pred, ">=")):
        return ((al_bool((a > b)) or al_bool(al_num_eq(a, b))) if al_truthy(ord) else None)
    elif al_equal(pred, "ult"):
        return (al_bool((not al_truthy(ord))) or al_bool((a < b)))
    elif al_equal(pred, "ule"):
        return (al_bool((not al_truthy(ord))) or (al_bool((a < b)) or al_bool(al_num_eq(a, b))))
    elif al_equal(pred, "ugt"):
        return (al_bool((not al_truthy(ord))) or al_bool((a > b)))
    elif al_equal(pred, "uge"):
        return (al_bool((not al_truthy(ord))) or (al_bool((a > b)) or al_bool(al_num_eq(a, b))))
    elif al_equal(pred, "ord"):
        return ord
    elif al_equal(pred, "uno"):
        return al_bool((not al_truthy(ord)))
    else:
        return (al_bool(al_num_eq(a, b)) if al_truthy(ord) else None)

# Wraps a signed 64-bit wrapped integer as a tagged AIR-L raw i64 runtime value.
def xaire_mk_i64(n):
    return [sym("xaire-i64"), xaire_i64_wrap(n)]

# Wraps an integer masked to the signed bit width of an AIR integer type as a raw i64 value.
def xaire_mk_int_typed(n, ty):
    return [sym("xaire-i64"), xaire_int_wrap(n, xaire_type_bits(ty))]

# Wraps an unboxed host f64 as a tagged AIR-L raw float value.
def xaire_mk_f64(x):
    return [sym("xaire-f64"), x]

# Wraps an unsigned 64-bit address as a tagged AIR-L raw pointer value.
def xaire_mk_ptr(addr):
    return [sym("xaire-ptr"), xaire_uwrap(addr, 64)]

# Wraps a boolean condition as a tagged AIR b1 value using pre-allocated singleton pairs.
def xaire_mk_b1(b):
    if (b is None):
        return [sym("xaire-b1"), None]
    else:
        return [sym("xaire-b1"), True]

# Constructs a tagged SIMD vector value pairing its element type name with a list of raw lane values.
def xaire_mk_vec(ety, elems):
    return [sym("xaire-vec"), ety, elems]

# Constructs a tagged AIR-L heap reference pairing a 64-bit aligned base address with a 3-bit Alien value tag.
def xaire_mk_href(addr, tag):
    return [sym("xaire-href"), xaire_uwrap(addr, 64), tag]

# Constructs a tagged AIR-H closure value holding the target function name and captured environment list.
def xaire_mk_clo(fn_name, caps):
    return [sym("xaire-clo"), fn_name, caps]

# Constructs a tagged AIR-H struct value pairing its kind name with an ordered field list.
def xaire_mk_struct(kind, fields):
    return [sym("xaire-struct"), kind, fields]

# Wraps an arena-allocated value with its generation id so use-after-free can be detected after arena exit.
def xaire_mk_aobj(gen, payload):
    return [sym("xaire-aobj"), gen, payload]

# Checks whether a runtime value is an internal tagged record with a specific symbol head.
def xaire_tag_head_p(v: Any, tag: str) -> bool:
    return (pairp(v) and al_eq(head(v), tag))

# Recognizes unboxed AIR-L raw values (i64, f64, ptr, b1, SIMD vec) distinct from boxed val objects.
def xaire_raw_p(v: Any) -> bool:
    return (
        pairp(v) and
        (
            al_eq(head(v), sym("xaire-i64")) or
            (
                al_eq(head(v), sym("xaire-f64")) or
                (
                    al_eq(head(v), sym("xaire-ptr")) or
                    (al_eq(head(v), sym("xaire-b1")) or al_eq(head(v), sym("xaire-vec")))
                )
            )
        )
    )

# Wraps a closure thunk as an interpreter future value for `rt_b_future`/`rt_b_force`.
def xaire_mk_fut(clo):
    return [sym("xaire-fut"), clo]

# Recognizes interpreter-internal boxed wrapper records that must not be treated as user cons pairs.
def xaire_special_val_p(v: Any) -> bool:
    return (
        pairp(v) and
        (
            al_eq(head(v), sym("xaire-href")) or
            (
                al_eq(head(v), sym("xaire-clo")) or
                (
                    al_eq(head(v), sym("xaire-fut")) or
                    (
                        al_eq(head(v), sym("xaire-struct")) or
                        (al_eq(head(v), sym("xaire-aobj")) or al_eq(head(v), sym("xaire-hamt-fallback")))
                    )
                )
            )
        )
    )

# Extracts an integer from raw i64/ptr/b1 or boxed integer values for permissive AIR-L integer consumers.
def xaire_unwrap_int(v):
    if al_truthy(xaire_tag_head_p(v, sym("xaire-i64"))):
        return nth(1, v)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-ptr"))):
        return nth(1, v)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-b1"))):
        if al_truthy(nth(1, v)):
            return 1
        else:
            return 0
    elif numberp(v):
        return v
    else:
        return None

# Extracts an integer only from raw i64 or boxed integer values, rejecting pointers and b1 booleans.
def xaire_unwrap_strict_int(v):
    if al_truthy(xaire_tag_head_p(v, sym("xaire-i64"))):
        return nth(1, v)
    elif numberp(v):
        return v
    else:
        return None

# Extracts a host f64 from either a raw xaire-f64 wrapper or a boxed host f64.
def xaire_unwrap_f64(v):
    if al_truthy(xaire_tag_head_p(v, sym("xaire-f64"))):
        return nth(1, v)
    elif f64p(v):
        return v
    else:
        return None

# Interprets a b1, raw i64 (nonzero), or boxed val (non-nil) as a branch/select truth value.
def xaire_b1_true_p(v: Any) -> bool:
    if pairp(v):
        h = head(v)
        if al_eq(h, sym("xaire-b1")):
            return al_bool((not (head(tail(v)) is None)))
        elif al_eq(h, sym("xaire-i64")):
            return al_bool((not al_num_eq(head(tail(v)), 0)))
        else:
            return True
    else:
        return al_bool((not (v is None)))

# Dereference arena wrapper (checking dead_gens). Returns (values ok v-or-trap).
def xaire_deref(v: Any, dead_gens: XaaeGenSet) -> tuple[bool, Any]:
    if (pairp(v) and al_eq(head(v), sym("xaire-aobj"))):
        gen = head(tail(v))
        payload = head(tail(tail(v)))
        if (gen in dead_gens):
            return (None, [sym("trap"), "arena-use-after-free", ("deref of dead arena generation " + str(gen))])
        else:
            return xaire_deref(payload, dead_gens)
    else:
        return (True, v)

# Tags a newly allocated value with the innermost active arena generation, or leaves it bare outside arenas.
def xaire_wrap_arena(v: Any, arena_stack: XaaeArenaStack):
    if (arena_stack is None):
        return v
    else:
        return xaire_mk_aobj(head(head(arena_stack)), v)

# Tail-recursive deep check ensuring no nested dead arena objects exist
# Prepends a list of values onto the dead-arena traversal worklist.
def xaire_push_all_wl[A](xs: list[A], wl: list[A]) -> list[A]:
    if (xs is None):
        return wl
    else:
        return xaire_push_all_wl(tail(xs), cons(head(xs), wl))

# Pushes all keys and values of a map onto the dead-arena traversal worklist.
def xaire_push_map_wl[Kt, Vt](ks: list[Kt], m: dict[Kt, Vt], wl: XaaeAnyList) -> XaaeAnyList:
    if (ks is None):
        return wl
    else:
        k = head(ks)
        return xaire_push_map_wl(tail(ks), m, cons(k, cons(m.get(k), wl)))

# Iteratively walks nested values and hrefs via an explicit worklist, trapping on any dead arena generation.
def xaire_check_no_dead_wl(wl: XaaeAnyList, dead_gens: XaaeGenSet, agen: XaaeIntMap) -> tuple[bool, Any]:
    if (wl is None):
        return (True, None)
    else:
        cur = head(wl)
        rem = tail(wl)
        ok, dv = xaire_deref(cur, dead_gens)
        if (ok is None):
            return (None, dv)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))):
            addr = nth(1, dv)
            g = agen.get(addr)
            if (numberp(g) and (g in dead_gens)):
                return (None, [sym("trap"), "arena-use-after-free", ("dead arena href 0x" + xaire_to_hex(addr))])
            else:
                return xaire_check_no_dead_wl(rem, dead_gens, agen)
        elif al_truthy(xaire_raw_p(dv)):
            return xaire_check_no_dead_wl(rem, dead_gens, agen)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))):
            return xaire_check_no_dead_wl(xaire_push_all_wl(nth(2, dv), rem), dead_gens, agen)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-fut"))):
            return xaire_check_no_dead_wl(cons(nth(1, dv), rem), dead_gens, agen)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
            return xaire_check_no_dead_wl(xaire_push_all_wl(nth(2, dv), rem), dead_gens, agen)
        elif pairp(dv):
            return xaire_check_no_dead_wl(cons(head(dv), cons(tail(dv), rem)), dead_gens, agen)
        elif vecp(dv):
            return xaire_check_no_dead_wl(xaire_push_all_wl(xaire_vec_to_list(dv), rem), dead_gens, agen)
        elif mapp(dv):
            return xaire_check_no_dead_wl(xaire_push_map_wl(map_keys(dv), dv, rem), dead_gens, agen)
        else:
            return xaire_check_no_dead_wl(rem, dead_gens, agen)

# Tail-recursive deep structural equality (checking dead-gens at every level; closures compared by eq)
# Pushes element-wise pairs from two lists onto the deep structural-equality worklist.
def xaire_push_zip_wl[A, B](xs: list[A], ys: list[B], wl: XaaePairList[A, B]) -> XaaePairList[A, B]:
    if ((xs is None) or (ys is None)):
        return wl
    else:
        return xaire_push_zip_wl(tail(xs), tail(ys), cons(cons(head(xs), head(ys)), wl))

# Verifies matching map keys and pushes corresponding value pairs onto the deep equality worklist.
def xaire_push_map_cmp_wl[Kt, Vt](ks: list[Kt], m1: dict[Kt, Vt], m2: dict[Kt, Vt], wl: XaaePairList[Vt, Vt]) -> tuple[bool, XaaePairList[Vt, Vt]]:
    if (ks is None):
        return (True, wl)
    else:
        k = head(ks)
        if (not (k in m2)):
            return (None, None)
        else:
            return xaire_push_map_cmp_wl(tail(ks), m1, m2, cons(cons(m1.get(k), m2.get(k)), wl))

# Accumulates 32-bit little-endian unsigned limbs of a tag-6 heap BigInt href from highest to lowest limb.
def xaire_href_bigint_mag(mem: XaaeMemMap, addr: Any, i: int, acc: Any):
    if (i < 0):
        return acc
    else:
        limb = xaire_read_bytes_le_loop(mem, (addr + 24 + (i * 4)), 0, 4, 0)
        return xaire_href_bigint_mag(mem, addr, (i - 1), ((acc * 4294967296) + limb))

# Reconstructs the signed host integer value of a tag-6 heap BigInt href (header kind 48, sign at +8, nlimbs at +16, u32 limbs at +24).
def xaire_href_bigint_val(addr: Any, mem: XaaeMemMap):
    hk = xaire_href_hdr_kind(addr, mem)
    sign = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
    nl = xaire_unwrap_int(xaire_mem_load(mem, (addr + 16), "i64"))
    if (numberp(hk) and
        al_num_eq(hk, 48) and
        numberp(sign) and
        numberp(nl) and
        (nl >= 0) and
        (nl <= 16384)):
        mag = xaire_href_bigint_mag(mem, addr, (nl - 1), 0)
        if (sign < 0):
            return (0 - mag)
        else:
            return mag
    else:
        return None

# Reads raw f64 or i64 fields from a kind-120/152 heap struct href (starting at offset 16 up to totb) as host values.
def xaire_href_raw_struct_fields(mem: XaaeMemMap, addr: Any, off: int, totb: int, is_f64: bool, acc: XaaeAnyList) -> XaaeAnyList:
    if (off >= totb):
        return reverse(acc)
    else:
        el = (
            xaire_unwrap_f64(xaire_mem_load(mem, (addr + off), "f64"))
            if al_truthy(is_f64)
            else xaire_unwrap_int(xaire_mem_load(mem, (addr + off), "i64"))
        )
        return xaire_href_raw_struct_fields(mem, addr, (off + 8), totb, is_f64, cons(el, acc))

# Dereferences arena wrappers and reifies single-level heap hrefs (pairs, vecs, boxed f64, BigInt) from virtual memory.
def xaire_deref_mem(v: Any, dead_gens: XaaeGenSet, mem: XaaeMemMap) -> tuple[bool, Any]:
    if (not pairp(v)):
        return (True, v)
    else:
        ok, dv = xaire_deref(v, dead_gens)
        if (ok is None):
            return (None, dv)
        elif (pairp(dv) and al_eq(head(dv), sym("xaire-href")) and (not (mem is None))):
            addr = head(tail(dv))
            htag = head(tail(tail(dv)))
            if al_num_eq(htag, 1):
                return (True, cons(xaire_mem_load(mem, (addr + 8), "val"), xaire_mem_load(mem, (addr + 16), "val")))
            elif al_num_eq(htag, 5):
                hk = xaire_href_hdr_kind(addr, mem)
                if (numberp(hk) and al_num_eq(hk, 104)):
                    vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
                    return (True, xaire_list_to_vec(xaire_href_vec_to_list(mem, addr, 0, vlen, None)))
                elif (numberp(hk) and al_num_eq(hk, 216)):
                    return (True, xaire_unwrap_f64(xaire_mem_load(mem, (addr + 8), "f64")))
                else:
                    return (True, dv)
            elif al_num_eq(htag, 6):
                iv = xaire_href_bigint_val(addr, mem)
                if numberp(iv):
                    return (True, iv)
                else:
                    return (True, dv)
            else:
                return (True, dv)
        else:
            return (True, dv)

# Walks a cons spine (unwrapping arena wrappers and tag-1 heap hrefs) for top-level result reification.
def xaire_reify_mem_collect_spine(cur: Any, mem: XaaeMemMap, rev_acc: XaaeAnyList):
    if al_truthy(xaire_tag_head_p(cur, sym("xaire-aobj"))):
        return xaire_reify_mem_collect_spine(nth(2, cur), mem, rev_acc)
    elif (cur is None):
        return (reverse(rev_acc), None)
    elif (al_truthy(xaire_tag_head_p(cur, sym("xaire-href"))) and
        al_num_eq(nth(2, cur), 1) and
        (not (mem is None))):
        addr = nth(1, cur)
        return xaire_reify_mem_collect_spine(xaire_mem_load(mem, (addr + 16), "val"), mem, cons(xaire_mem_load(mem, (addr + 8), "val"), rev_acc))
    elif (pairp(cur) and (not al_truthy(xaire_raw_p(cur))) and (not al_truthy(xaire_special_val_p(cur)))):
        return xaire_reify_mem_collect_spine(tail(cur), mem, cons(head(cur), rev_acc))
    else:
        return (reverse(rev_acc), cur)

# Explicit-stack iterative loop materializing AIR-L heap hrefs and arena wrappers at arbitrary nesting depth.
def xaire_reify_mem_loop(mode: str, v: Any, stk: XaaeAnyList, mem: XaaeMemMap):
    if al_eq(mode, sym("enter")):
        if al_truthy(xaire_tag_head_p(v, sym("xaire-aobj"))):
            return xaire_reify_mem_loop(sym("enter"), nth(2, v), stk, mem)
        elif (al_truthy(xaire_tag_head_p(v, sym("xaire-href"))) and (not (mem is None))):
            addr = nth(1, v)
            htag = nth(2, v)
            if al_num_eq(htag, 1):
                elems, tail_2 = xaire_reify_mem_collect_spine(v, mem, None)
                return xaire_reify_mem_loop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), None, al_bool((not (tail_2 is None))), tail_2], stk), mem)
            elif al_num_eq(htag, 5):
                hk = xaire_href_hdr_kind(addr, mem)
                if (numberp(hk) and al_num_eq(hk, 104)):
                    vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
                    if (numberp(vlen) and (vlen >= 0)):
                        items = xaire_href_vec_to_list(mem, addr, 0, vlen, None)
                        if (items is None):
                            return xaire_reify_mem_loop(sym("ret"), [], stk, mem)
                        else:
                            return xaire_reify_mem_loop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), None], stk), mem)
                    else:
                        return xaire_reify_mem_loop(sym("ret"), v, stk, mem)
                elif (numberp(hk) and (al_num_eq(hk, 120) or al_num_eq(hk, 152))):
                    totb = xaire_href_totb(addr, mem)
                    if (totb >= 16):
                        fs = xaire_href_raw_struct_fields(mem, addr, 16, totb, al_bool(al_num_eq(hk, 120)), None)
                        return xaire_reify_mem_loop(sym("enter"), xaire_mem_load(mem, (addr + 8), "val"), cons([sym("raw-struct"), fs], stk), mem)
                    else:
                        return xaire_reify_mem_loop(sym("ret"), v, stk, mem)
                elif (numberp(hk) and al_num_eq(hk, 216)):
                    return xaire_reify_mem_loop(sym("ret"), xaire_unwrap_f64(xaire_mem_load(mem, (addr + 8), "f64")), stk, mem)
                else:
                    return xaire_reify_mem_loop(sym("ret"), v, stk, mem)
            elif al_num_eq(htag, 6):
                iv = xaire_href_bigint_val(addr, mem)
                return xaire_reify_mem_loop(sym("ret"), (iv if numberp(iv) else v), stk, mem)
            else:
                return xaire_reify_mem_loop(sym("ret"), v, stk, mem)
        elif (pairp(v) and (not al_truthy(xaire_raw_p(v))) and (not al_truthy(xaire_special_val_p(v)))):
            elems, tail_2 = xaire_reify_mem_collect_spine(v, mem, None)
            return xaire_reify_mem_loop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), None, al_bool((not (tail_2 is None))), tail_2], stk), mem)
        elif vecp(v):
            items = xaire_vec_to_list(v)
            if (items is None):
                return xaire_reify_mem_loop(sym("ret"), [], stk, mem)
            else:
                return xaire_reify_mem_loop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), None], stk), mem)
        elif mapp(v):
            kvs = xaire_map_plain_pairs(v)
            if (kvs is None):
                return xaire_reify_mem_loop(sym("ret"), {}, stk, mem)
            else:
                return xaire_reify_mem_loop(sym("enter"), head(head(kvs)), cons([sym("map-kvs"), tail(kvs), None, sym("key"), tail(head(kvs)), None], stk), mem)
        else:
            return xaire_reify_mem_loop(sym("ret"), v, stk, mem)
    elif (stk is None):
        return v
    else:
        fr = head(stk)
        rest = tail(stk)
        ftag = head(fr)
        if al_eq(ftag, sym("vec-items")):
            rem = nth(1, fr)
            ndone = cons(v, nth(2, fr))
            if (rem is None):
                return xaire_reify_mem_loop(sym("ret"), xaire_list_to_vec(reverse(ndone)), rest, mem)
            else:
                return xaire_reify_mem_loop(sym("enter"), head(rem), cons([sym("vec-items"), tail(rem), ndone], rest), mem)
        elif al_eq(ftag, sym("raw-struct")):
            return xaire_reify_mem_loop(sym("ret"), xaire_list_to_vec(cons(v, nth(1, fr))), rest, mem)
        elif al_eq(ftag, sym("list-elems")):
            rem = nth(1, fr)
            ndone = cons(v, nth(2, fr))
            has_tail = nth(3, fr)
            raw_tail = nth(4, fr)
            if (not (rem is None)):
                return xaire_reify_mem_loop(sym("enter"), head(rem), cons([sym("list-elems"), tail(rem), ndone, has_tail, raw_tail], rest), mem)
            elif al_truthy(has_tail):
                return xaire_reify_mem_loop(sym("enter"), raw_tail, cons([sym("list-tail"), ndone], rest), mem)
            else:
                return xaire_reify_mem_loop(sym("ret"), reverse(ndone), rest, mem)
        elif al_eq(ftag, sym("list-tail")):
            return xaire_reify_mem_loop(sym("ret"), xaire_rt_append_prefix(nth(1, fr), v), rest, mem)
        else:
            rem_kvs = nth(1, fr)
            phase = nth(3, fr)
            slot = nth(4, fr)
            rpairs = nth(5, fr)
            if al_eq(phase, sym("key")):
                return xaire_reify_mem_loop(sym("enter"), slot, cons([sym("map-kvs"), rem_kvs, None, sym("val"), v, rpairs], rest), mem)
            else:
                np = cons(cons(slot, v), rpairs)
                if (rem_kvs is None):
                    return xaire_reify_mem_loop(sym("ret"), xaire_map_from_reified(np, {}), rest, mem)
                else:
                    return xaire_reify_mem_loop(sym("enter"), head(head(rem_kvs)), cons([sym("map-kvs"), tail(rem_kvs), None, sym("key"), tail(head(rem_kvs)), np], rest), mem)

# Host map of reified (key . value) entries; a key containing NaN gets its own entry with its value kept in the map's
# registry (as xaire-map-put-key does), so displaying the reified map still shows it.
def xaire_map_from_reified(ps: XaaePairList[Any, Any], m: XaaeEnvMap) -> XaaeEnvMap:
    if (ps is None):
        return m
    else:
        k = head(head(ps))
        v = tail(head(ps))
        return xaire_map_from_reified(tail(ps), (
            map_put(m, k, v)
            if al_equal(k, k)
            else map_put(map_put(m, k, xaire_mkv_tag), xaire_nanreg_key(), cons([xaire_mkv_tag, k, v, k], xaire_map_nanreg(m)))
        ))

# Converts AIR-L heap hrefs (pairs, vecs, raw structs, boxed f64, BigInt) and arena wrappers into host values iteratively.
def xaire_reify_mem_val(v: Any, mem: XaaeMemMap):
    return xaire_reify_mem_loop(sym("enter"), v, None, mem)

# Worklist walk: true when a (dereferenced) map key is an AIR-L heap href, or reaches an href, arena wrapper, or
# internal map-entry box (xaire-mkv / nanreg) through pairs, vectors, structs or maps; such keys need a canonical form
# because host `equal` would compare their addresses, generations, or internal wrapper boxes.
def xaire_key_canon_loop(wl: XaaeAnyList, top: bool) -> bool:
    if (wl is None):
        return None
    else:
        v = head(wl)
        rem = tail(wl)
        if al_truthy(xaire_tag_head_p(v, sym("xaire-href"))):
            return True
        elif al_truthy(xaire_tag_head_p(v, sym("xaire-aobj"))):
            if al_truthy(top):
                return xaire_key_canon_loop(cons(nth(2, v), rem), None)
            else:
                return True
        elif al_truthy(xaire_tag_head_p(v, sym("xaire-struct"))):
            return xaire_key_canon_loop(append(nth(2, v), rem), None)
        elif (al_truthy(xaire_mkv_p(v)) or al_truthy(xaire_nanreg_key_p(v))):
            return True
        elif (pairp(v) and (not al_truthy(xaire_raw_p(v))) and (not al_truthy(xaire_special_val_p(v)))):
            return xaire_key_canon_loop(cons(head(v), cons(tail(v), rem)), None)
        elif vecp(v):
            return xaire_key_canon_loop(append(xaire_vec_to_list(v), rem), None)
        elif mapp(v):
            return xaire_key_canon_loop(xaire_push_map_wl(map_keys(v), v, rem), None)
        else:
            return xaire_key_canon_loop(rem, None)

# Canonical host map key: a key reaching AIR-L heap hrefs (raw structs, pairs, vecs, boxed f64, BigInt) is reified to a
# host value, so lookups use the same structural `equal` (and map-keys the same order) as native code and alien-eval
# instead of the virtual address of one particular copy; other keys are used as-is.
def xaire_map_key(dk, mem: XaaeMemMap):
    if ((not (mem is None)) and al_truthy(xaire_key_canon_loop([dk], True))):
        return xaire_reify_mem_val(dk, mem)
    else:
        return dk

# Unforgeable private tag of a map entry stored under a canonical key: #(tag original-key value), or
# #(tag original-key value canonical-key) for an entry whose key contains NaN (see xaire-map-put-key).
def xaire_mkv_tag(x):
    return x

# True when a stored map value is a canonical-key entry box.
def xaire_mkv_p(v) -> bool:
    return (
        vecp(v) and
        (
            al_bool((al_len(v) >= 3)) and
            (al_bool((al_len(v) <= 4)) and al_eq(al_at(v, 0), xaire_mkv_tag))
        )
    )

# Stored map value -> program value (unboxing a canonical-key entry).
def xaire_mkv_val(v):
    if al_truthy(xaire_mkv_p(v)):
        return al_at(v, 2)
    else:
        return v

# Stored map key/value -> the key object the program inserted (raw-struct hrefs stay usable by accessors).
def xaire_mkv_key(k, v):
    if al_truthy(xaire_mkv_p(v)):
        return al_at(v, 1)
    else:
        return k

# Host key of a map's NaN-key registry: it holds a private host closure, so no program key is ever equal to it.
def xaire_nanreg_key():
    return [xaire_mkv_tag, sym("nanreg")]

# True for the registry key in a host key list.
def xaire_nanreg_key_p(k) -> bool:
    return (vecp(k) and (al_bool(al_num_eq(al_len(k), 2)) and al_eq(al_at(k, 0), xaire_mkv_tag)))

# The NaN-key entry boxes #(tag original-key value canonical-key) of a host map (nil when it has none).
def xaire_map_nanreg(m: XaaeEnvMap) -> XaaeAnyList:
    return al_map_get_or(m, xaire_nanreg_key(), None)

# Insert KEY -> VAL with structural key semantics. A key needing canonicalization is stored under its reified form with
# the value boxed together with the original key object, so map-keys returns what the program put. A key containing
# NaN never equals itself, so (exactly as natively) each such put adds an entry that no get/has/del can find; its host
# entry only orders it among the keys, and its data lives in the map's registry, matched back by xaire-map-entries.
def xaire_map_put_key(m: XaaeEnvMap, k, v, mem: XaaeMemMap) -> XaaeEnvMap:
    ck = xaire_map_key(k, mem)
    if (not al_equal(ck, ck)):
        return map_put(map_put(m, ck, xaire_mkv_tag), xaire_nanreg_key(), cons([xaire_mkv_tag, k, v, ck], xaire_map_nanreg(m)))
    elif al_eq(ck, k):
        return map_put(m, k, v)
    else:
        return map_put(m, ck, [xaire_mkv_tag, k, v])

# Look up KEY with structural key semantics, unboxing canonical-key entries (nil when absent).
def xaire_map_get_key(m: XaaeEnvMap, k, mem: XaaeMemMap):
    return xaire_mkv_val(m.get(xaire_map_key(k, mem)))

# Number of program entries of a host map (the NaN-key registry is not one).
def xaire_map_count(m: XaaeEnvMap) -> int:
    if (xaire_nanreg_key() in m):
        return (al_len(m) - 1)
    else:
        return al_len(m)

# Merge two host maps like map-merge: NaN-key entries never collide, so both registries survive.
def xaire_map_merge(a: XaaeEnvMap, b: XaaeEnvMap) -> XaaeEnvMap:
    ra = xaire_map_nanreg(a)
    rb = xaire_map_nanreg(b)
    m = map_merge(a, b)
    if ((ra is None) or (rb is None)):
        return m
    else:
        return map_put(m, xaire_nanreg_key(), append(rb, ra))

# Element-wise equality of two f64-vec or f32-vec values treating two NaNs as equal.
def xaire_fvec_nan_eq_p(a, b, i: int, n: int, is_f32: bool) -> bool:
    if (i >= n):
        return True
    else:
        x = (al_vec_ref(a, i) if al_truthy(is_f32) else al_vec_ref(a, i))
        y = (al_vec_ref(b, i) if al_truthy(is_f32) else al_vec_ref(b, i))
        if ((al_truthy(xaire_f64_nan_p(x)) and al_truthy(xaire_f64_nan_p(y))) or al_equal(x, y)):
            return xaire_fvec_nan_eq_p(a, b, (i + 1), n, is_f32)
        else:
            return None

# Structural equality treating two NaNs as equal (worklist of pairs), used to match a NaN host key to its registry box.
def xaire_nan_equal_wl(wl: XaaePairList[Any, Any]) -> bool:
    if (wl is None):
        return True
    else:
        a = head(head(wl))
        b = tail(head(wl))
        rem = tail(wl)
        if (f64p(a) and f64p(b)):
            if ((al_truthy(xaire_f64_nan_p(a)) and al_truthy(xaire_f64_nan_p(b))) or al_equal(a, b)):
                return xaire_nan_equal_wl(rem)
            else:
                return None
        elif (pairp(a) and pairp(b)):
            return xaire_nan_equal_wl(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)))
        elif (vecp(a) and vecp(b)):
            if al_num_eq(al_len(a), al_len(b)):
                return xaire_nan_equal_wl(xaire_push_zip_wl(xaire_vec_to_list(a), xaire_vec_to_list(b), rem))
            else:
                return None
        elif (mapp(a) and mapp(b)):
            if al_num_eq(xaire_map_count(a), xaire_map_count(b)):
                return xaire_nan_equal_wl(xaire_push_zip_wl(xaire_map_plain_pairs(a), xaire_map_plain_pairs(b), rem))
            else:
                return None
        elif (isinstance(a, list) and isinstance(b, list)):
            if (al_num_eq(al_len(a), al_len(b)) and al_truthy(xaire_fvec_nan_eq_p(a, b, 0, al_len(a), None))):
                return xaire_nan_equal_wl(rem)
            else:
                return None
        elif (isinstance(a, list) and isinstance(b, list)):
            if (al_num_eq(al_len(a), al_len(b)) and al_truthy(xaire_fvec_nan_eq_p(a, b, 0, al_len(a), True))):
                return xaire_nan_equal_wl(rem)
            else:
                return None
        elif al_equal(a, b):
            return xaire_nan_equal_wl(rem)
        else:
            return None

# Remove and return the first registry box whose canonical key matches CK up to NaN: (values box rest-of-registry).
def xaire_nanreg_take(reg: XaaeAnyList, ck, acc: XaaeAnyList):
    if (reg is None):
        return (None, reverse(acc))
    elif al_truthy(xaire_nan_equal_wl([cons(al_at(head(reg), 3), ck)])):
        return (head(reg), append(reverse(acc), tail(reg)))
    else:
        return xaire_nanreg_take(tail(reg), ck, cons(head(reg), acc))

# (host-key . stored-value) entries of a host map in its (canonical, native-matching) key order, without the registry;
# each NaN key takes one matching registry box (entries with equal-up-to-NaN keys are indistinguishable natively).
def xaire_map_entries_loop(ks: XaaeAnyList, m: XaaeEnvMap, reg: XaaeAnyList, acc: XaaePairList[Any, Any]) -> XaaePairList[Any, Any]:
    if (ks is None):
        return reverse(acc)
    elif al_truthy(xaire_nanreg_key_p(head(ks))):
        return xaire_map_entries_loop(tail(ks), m, reg, acc)
    elif al_equal(head(ks), head(ks)):
        return xaire_map_entries_loop(tail(ks), m, reg, cons(cons(head(ks), m.get(head(ks))), acc))
    else:
        box, reg1 = xaire_nanreg_take(reg, head(ks), None)
        return xaire_map_entries_loop(tail(ks), m, reg1, cons(cons(head(ks), box), acc))

# All program entries of a host map as (host-key . stored-value), in key order.
def xaire_map_entries(m: XaaeEnvMap) -> XaaePairList[Any, Any]:
    return xaire_map_entries_loop(map_keys(m), m, xaire_map_nanreg(m), None)

# Original key objects of a host map in its (canonical, native-matching) key order.
def xaire_map_orig_keys(m: XaaeEnvMap) -> XaaeAnyList:
    return xaire_entries_orig_keys(xaire_map_entries(m), None)

# Original key objects of host-map entries.
def xaire_entries_orig_keys(es: XaaePairList[Any, Any], acc: XaaeAnyList) -> XaaeAnyList:
    if (es is None):
        return reverse(acc)
    else:
        return xaire_entries_orig_keys(tail(es), cons(xaire_mkv_key(head(head(es)), tail(head(es))), acc))

# True when any stored value of the map is a canonical-key entry box.
def xaire_map_has_mkv_p(ks: XaaeAnyList, m: XaaeEnvMap) -> bool:
    if (ks is None):
        return None
    elif al_truthy(xaire_mkv_p(m.get(head(ks)))):
        return True
    else:
        return xaire_map_has_mkv_p(tail(ks), m)

# Rebuild a host map with canonical-key entry boxes replaced by their values and no registry (for printing, equality
# and reification, where the canonical key prints and compares exactly like the original object).
def xaire_map_plain(m: XaaeEnvMap) -> XaaeEnvMap:
    if ((not (xaire_nanreg_key() in m)) and (not al_truthy(xaire_map_has_mkv_p(map_keys(m), m)))):
        return m
    else:
        return xaire_plain_from_entries(xaire_map_entries(m), {})

# Host map of (host-key -> program-value) from entries (a NaN key is re-added as its own entry, as natively).
def xaire_plain_from_entries(es: XaaePairList[Any, Any], acc: XaaeEnvMap) -> XaaeEnvMap:
    if (es is None):
        return acc
    else:
        return xaire_plain_from_entries(tail(es), map_put(acc, head(head(es)), xaire_mkv_val(tail(head(es)))))

# (canonical-key . program-value) pairs of a host map in key order, unboxing canonical-key entries.
def xaire_map_plain_pairs(m: XaaeEnvMap) -> XaaePairList[Any, Any]:
    return xaire_entries_plain_pairs(xaire_map_entries(m), None)

# (host-key . program-value) pairs of host-map entries.
def xaire_entries_plain_pairs(es: XaaePairList[Any, Any], acc: XaaePairList[Any, Any]) -> XaaePairList[Any, Any]:
    if (es is None):
        return reverse(acc)
    else:
        return xaire_entries_plain_pairs(tail(es), cons(cons(head(head(es)), xaire_mkv_val(tail(head(es)))), acc))

# Reifies a list of return values from virtual memory before finalizing interpreter output.
def xaire_reify_mem_list(vals: XaaeAnyList, mem: XaaeMemMap, dgen: XaaeGenSet, acc: XaaeAnyList) -> XaaeAnyList:
    if (vals is None):
        return reverse(acc)
    else:
        return xaire_reify_mem_list(tail(vals), mem, dgen, cons(xaire_reify_mem_val(head(vals), mem), acc))

# Compares raw f64 or i64 payload words of two raw-struct heap objects word-by-word.
def xaire_href_raw_payload_eq(a1: Any, a2: Any, off: int, totb: int, is_f64: bool, mem: XaaeMemMap) -> bool:
    if (off >= totb):
        return True
    elif al_truthy(is_f64):
        f1 = xaire_unwrap_f64(xaire_mem_load(mem, (a1 + off), "f64"))
        f2 = xaire_unwrap_f64(xaire_mem_load(mem, (a2 + off), "f64"))
        if (f64p(f1) and f64p(f2) and al_num_eq(f1, f2)):
            return xaire_href_raw_payload_eq(a1, a2, (off + 8), totb, is_f64, mem)
        else:
            return None
    else:
        i1 = xaire_unwrap_int(xaire_mem_load(mem, (a1 + off), "i64"))
        i2 = xaire_unwrap_int(xaire_mem_load(mem, (a2 + off), "i64"))
        if (numberp(i1) and numberp(i2) and al_num_eq(i1, i2)):
            return xaire_href_raw_payload_eq(a1, a2, (off + 8), totb, is_f64, mem)
        else:
            return None

# Pushes element pairs of two heap-allocated vec hrefs onto the structural-equality worklist.
def xaire_href_vec_push_wl(a1: Any, a2: Any, i: int, n: int, wl: XaaePairList[Any, Any], mem: XaaeMemMap) -> XaaePairList[Any, Any]:
    if (i >= n):
        return wl
    else:
        e1 = xaire_mem_load(mem, (a1 + 16 + (i * 8)), "val")
        e2 = xaire_mem_load(mem, (a2 + 16 + (i * 8)), "val")
        return xaire_href_vec_push_wl(a1, a2, (i + 1), n, cons(cons(e1, e2), wl), mem)

# Compares raw-f64/raw-i64 heap struct payload fields against a host vector's boxed elements.
def xaire_href_raw_vs_vec_eq(a1: Any, v2: XaaeAnyVec, i: int, k: int, is_f64: bool, dead_gens: XaaeGenSet, mem: XaaeMemMap):
    if (i > k):
        return (True, True)
    else:
        ok2, el2 = xaire_deref_mem(al_vec_ref(v2, i), dead_gens, mem)
        if (ok2 is None):
            return (None, el2)
        elif al_truthy(is_f64):
            f1 = xaire_unwrap_f64(xaire_mem_load(mem, (a1 + 8 + (i * 8)), "f64"))
            f2 = xaire_unwrap_f64(el2)
            if (f64p(f1) and f64p(f2) and al_num_eq(f1, f2)):
                return xaire_href_raw_vs_vec_eq(a1, v2, (i + 1), k, is_f64, dead_gens, mem)
            else:
                return (True, None)
        else:
            i1 = xaire_unwrap_int(xaire_mem_load(mem, (a1 + 8 + (i * 8)), "i64"))
            i2 = xaire_unwrap_strict_int(el2)
            if (numberp(i1) and numberp(i2) and al_num_eq(i1, i2)):
                return xaire_href_raw_vs_vec_eq(a1, v2, (i + 1), k, is_f64, dead_gens, mem)
            else:
                return (True, None)

# Tail-recursive structural equality across host values and heap hrefs, checking dead arenas and comparing closures by eq.
def xaire_deep_equal_wl(wl: XaaePairList[Any, Any], dead_gens: XaaeGenSet, mem: XaaeMemMap):
    if (wl is None):
        return (True, True)
    else:
        pr = head(wl)
        rem = tail(wl)
        ok1, dx = xaire_deref_mem(head(pr), dead_gens, mem)
        if (ok1 is None):
            return (None, dx)
        else:
            ok2, dy = xaire_deref_mem(tail(pr), dead_gens, mem)
            if (ok2 is None):
                return (None, dy)
            elif (al_truthy(xaire_tag_head_p(dx, sym("xaire-clo"))) and
                al_truthy(xaire_tag_head_p(dy, sym("xaire-clo")))):
                if al_eq(dx, dy):
                    return xaire_deep_equal_wl(rem, dead_gens, mem)
                else:
                    return (True, None)
            elif (al_truthy(xaire_tag_head_p(dx, sym("xaire-clo"))) or
                al_truthy(xaire_tag_head_p(dy, sym("xaire-clo")))):
                return (True, None)
            elif (al_truthy(xaire_tag_head_p(dx, sym("xaire-fut"))) and
                al_truthy(xaire_tag_head_p(dy, sym("xaire-fut")))):
                if al_eq(dx, dy):
                    return xaire_deep_equal_wl(rem, dead_gens, mem)
                else:
                    return (True, None)
            elif (al_truthy(xaire_tag_head_p(dx, sym("xaire-fut"))) or
                al_truthy(xaire_tag_head_p(dy, sym("xaire-fut")))):
                return (True, None)
            elif (al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) and
                al_truthy(xaire_tag_head_p(dy, sym("xaire-href")))):
                if (al_num_eq(nth(1, dx), nth(1, dy)) and
                    al_num_eq(nth(2, dx), nth(2, dy)) and
                    (not (al_num_eq(nth(2, dx), 5) and
                        (not (mem is None)) and
                        al_equal(xaire_href_hdr_kind(nth(1, dx), mem), 120)))):
                    return xaire_deep_equal_wl(rem, dead_gens, mem)
                elif (al_num_eq(nth(2, dx), 5) and al_num_eq(nth(2, dy), 5) and (not (mem is None))):
                    a1 = nth(1, dx)
                    a2 = nth(1, dy)
                    hk1 = xaire_href_hdr_kind(a1, mem)
                    hk2 = xaire_href_hdr_kind(a2, mem)
                    tb1 = xaire_href_totb(a1, mem)
                    tb2 = xaire_href_totb(a2, mem)
                    if (numberp(hk1) and
                        numberp(hk2) and
                        al_num_eq(hk1, hk2) and
                        (al_num_eq(hk1, 120) or al_num_eq(hk1, 152)) and
                        al_num_eq(tb1, tb2) and
                        (tb1 >= 16)):
                        if al_truthy(xaire_href_raw_payload_eq(a1, a2, 16, tb1, al_bool(al_num_eq(hk1, 120)), mem)):
                            t1 = xaire_mem_load(mem, (a1 + 8), "val")
                            t2 = xaire_mem_load(mem, (a2 + 8), "val")
                            return xaire_deep_equal_wl(cons(cons(t1, t2), rem), dead_gens, mem)
                        else:
                            return (True, None)
                    elif (numberp(hk1) and numberp(hk2) and al_num_eq(hk1, 104) and al_num_eq(hk2, 104)):
                        n1 = xaire_unwrap_int(xaire_mem_load(mem, (a1 + 8), "i64"))
                        n2 = xaire_unwrap_int(xaire_mem_load(mem, (a2 + 8), "i64"))
                        if (numberp(n1) and numberp(n2) and al_num_eq(n1, n2)):
                            return xaire_deep_equal_wl(xaire_href_vec_push_wl(a1, a2, 0, n1, rem, mem), dead_gens, mem)
                        else:
                            return (True, None)
                    else:
                        return (True, None)
                else:
                    return (True, None)
            elif (((al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) and al_num_eq(nth(2, dx), 5) and vecp(dy)) or
                    (al_truthy(xaire_tag_head_p(dy, sym("xaire-href"))) and al_num_eq(nth(2, dy), 5) and vecp(dx))) and
                (not (mem is None))):
                hv = (dx if al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) else dy)
                vv = (dy if al_truthy(xaire_tag_head_p(dx, sym("xaire-href"))) else dx)
                a1 = nth(1, hv)
                hk = xaire_href_hdr_kind(a1, mem)
                tb = xaire_href_totb(a1, mem)
                if (numberp(hk) and
                    (al_num_eq(hk, 120) or al_num_eq(hk, 152)) and
                    (tb >= 16) and
                    al_num_eq(al_len(vv), al_div((tb - 8), 8))):
                    k = al_div((tb - 16), 8)
                    okc, eqp = xaire_href_raw_vs_vec_eq(a1, vv, 1, k, al_bool(al_num_eq(hk, 120)), dead_gens, mem)
                    if (okc is None):
                        return (None, eqp)
                    elif (eqp is None):
                        return (True, None)
                    else:
                        t1 = xaire_mem_load(mem, (a1 + 8), "val")
                        return xaire_deep_equal_wl(cons(cons(t1, vv[0]), rem), dead_gens, mem)
                else:
                    return (True, None)
            elif (al_truthy(xaire_tag_head_p(dx, sym("xaire-struct"))) and
                al_truthy(xaire_tag_head_p(dy, sym("xaire-struct")))):
                fx = nth(2, dx)
                fy = nth(2, dy)
                if (al_equal(nth(1, dx), nth(1, dy)) and al_num_eq(xaire_list_len(fx), xaire_list_len(fy))):
                    return xaire_deep_equal_wl(xaire_push_zip_wl(fx, fy, rem), dead_gens, mem)
                else:
                    return (True, None)
            elif (pairp(dx) and
                (not al_truthy(xaire_raw_p(dx))) and
                (not al_truthy(xaire_special_val_p(dx))) and
                pairp(dy) and
                (not al_truthy(xaire_raw_p(dy))) and
                (not al_truthy(xaire_special_val_p(dy)))):
                return xaire_deep_equal_wl(cons(cons(head(dx), head(dy)), cons(cons(tail(dx), tail(dy)), rem)), dead_gens, mem)
            elif (vecp(dx) and vecp(dy)):
                if al_num_eq(al_len(dx), al_len(dy)):
                    return xaire_deep_equal_wl(xaire_push_zip_wl(xaire_vec_to_list(dx), xaire_vec_to_list(dy), rem), dead_gens, mem)
                else:
                    return (True, None)
            elif (mapp(dx) and mapp(dy)):
                if (not al_num_eq(xaire_map_count(dx), xaire_map_count(dy))):
                    return (True, None)
                else:
                    okm, nwl = xaire_push_map_cmp_wl(map_keys(xaire_map_plain(dx)), xaire_map_plain(dx), xaire_map_plain(dy), rem)
                    if (okm is None):
                        return (True, None)
                    else:
                        return xaire_deep_equal_wl(nwl, dead_gens, mem)
            elif al_equal(dx, dy):
                return xaire_deep_equal_wl(rem, dead_gens, mem)
            else:
                return (True, None)

# Computes proper-list length while dereferencing each cons link against dead-arena generations.
def xaire_list_len_deref(xs: Any, dead_gens: XaaeGenSet, n: int):
    ok, dv = xaire_deref(xs, dead_gens)
    if (ok is None):
        return (None, dv)
    elif (dv is None):
        return (True, n)
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        return xaire_list_len_deref(tail(dv), dead_gens, al_wrap((n + 1)))
    else:
        return (True, None)

# Computes runtime list length across both host cons lists and tag-1 heap pair hrefs for rt_b_length.
def xaire_rt_list_length(xs: Any, dead_gens: XaaeGenSet, mem: XaaeMemMap, n: int):
    ok, dv = xaire_deref(xs, dead_gens)
    if (ok is None):
        return (None, dv)
    elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and al_num_eq(nth(2, dv), 1)):
        return xaire_rt_list_length(xaire_mem_load(mem, (nth(1, dv) + 16), "val"), dead_gens, mem, al_wrap((n + 1)))
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        return xaire_rt_list_length(tail(dv), dead_gens, mem, al_wrap((n + 1)))
    else:
        return (True, [n])

# Reverses a list (host pairs or tag-1 hrefs) onto a tail while checking arena liveness; traps on improper lists.
def xaire_rev_append_deref(xs: Any, tail_2: XaaeAnyList, dead_gens: XaaeGenSet, mem: XaaeMemMap):
    ok, dv = xaire_deref_mem(xs, dead_gens, mem)
    if (ok is None):
        return (None, dv)
    elif (dv is None):
        return (True, tail_2)
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        return xaire_rev_append_deref(tail(dv), cons(head(dv), tail_2), dead_gens, mem)
    else:
        return (None, [sym("trap"), "type", "h.rev.reuse expects proper list"])

# Marks every 8-byte aligned word of a heap allocation with its owning arena generation for UAF checks.
def xaire_record_alloc_gen(agen: XaaeIntMap, base: Any, off: int, limit: int, gen: int) -> XaaeIntMap:
    if (off >= limit):
        return agen
    else:
        return xaire_record_alloc_gen(map_put(agen, (base + off), gen), base, (off + 8), limit, gen)

# Tail-recursive explicit-stack evacuator for h.arena.exit and h.catch-ret.
# evst = (list mem hp agen asize)
def xaire_evac_href_step(src_addr: Any, dst_base: Any, off: int, limit: int, tag: int, stk: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: int, evst: XaaeAnyList):
    if (off >= limit):
        return xaire_evac_finish(xaire_mk_href(dst_base, tag), stk, dead_gens, outer_gen, evst)
    else:
        mem = nth(0, evst)
        sw = mem.get((src_addr + off))
        if al_truthy(xaire_tag_head_p(sw, sym("wval"))):
            return xaire_evac_push(nth(1, sw), cons([sym("ev-href-slot"), src_addr, dst_base, off, limit, tag], stk), dead_gens, outer_gen, evst)
        elif (sw is None):
            return xaire_evac_href_step(src_addr, dst_base, (off + 8), limit, tag, stk, dead_gens, outer_gen, evst)
        else:
            nm = map_put(mem, (dst_base + off), sw)
            return xaire_evac_href_step(src_addr, dst_base, (off + 8), limit, tag, stk, dead_gens, outer_gen, [nm, nth(1, evst), nth(2, evst), nth(3, evst)])

# Unwinds explicit evacuation continuation frames, rebuilding copied values in the surviving outer generation.
def xaire_evac_finish(val: Any, stk: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: int, evst: XaaeAnyList):
    if (stk is None):
        return (True, cons(val, evst))
    else:
        fr = head(stk)
        rem = tail(stk)
        tag = nth(0, fr)
        if al_eq(tag, sym("ev-aobj")):
            og = nth(1, fr)
            return xaire_evac_finish((val if al_num_eq(og, 0) else xaire_mk_aobj(og, val)), rem, dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-href-slot")):
            src_addr = nth(1, fr)
            dst_base = nth(2, fr)
            off = nth(3, fr)
            limit = nth(4, fr)
            htag = nth(5, fr)
            nm = map_put(nth(0, evst), (dst_base + off), [sym("wval"), val])
            nev = [nm, nth(1, evst), nth(2, evst), nth(3, evst)]
            return xaire_evac_href_step(src_addr, dst_base, (off + 8), limit, htag, rem, dead_gens, outer_gen, nev)
        elif al_eq(tag, sym("ev-cons-l")):
            return xaire_evac_push(nth(2, fr), cons([sym("ev-cons-r"), nth(1, fr), val], rem), dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-cons-r")):
            p = cons(nth(2, fr), val)
            return xaire_evac_finish(p, rem, dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-vec")):
            done = cons(val, nth(2, fr))
            todo = nth(3, fr)
            if (todo is None):
                return xaire_evac_finish(xaire_list_to_vec(reverse(done)), rem, dead_gens, outer_gen, evst)
            else:
                return xaire_evac_push(head(todo), cons([sym("ev-vec"), nth(1, fr), done, tail(todo)], rem), dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-struct")):
            done = cons(val, nth(3, fr))
            todo = nth(4, fr)
            if (todo is None):
                return xaire_evac_finish(xaire_mk_struct(nth(2, fr), reverse(done)), rem, dead_gens, outer_gen, evst)
            else:
                return xaire_evac_push(head(todo), cons([sym("ev-struct"), nth(1, fr), nth(2, fr), done, tail(todo)], rem), dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-clo")):
            done = cons(val, nth(3, fr))
            todo = nth(4, fr)
            if (todo is None):
                return xaire_evac_finish(xaire_mk_clo(nth(2, fr), reverse(done)), rem, dead_gens, outer_gen, evst)
            else:
                return xaire_evac_push(head(todo), cons([sym("ev-clo"), nth(1, fr), nth(2, fr), done, tail(todo)], rem), dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-fut")):
            return xaire_evac_finish(xaire_mk_fut(val), rem, dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-map-k")):
            cur_pair = nth(1, fr)
            return xaire_evac_push(tail(cur_pair), cons([sym("ev-map-v"), val, nth(2, fr), nth(3, fr)], rem), dead_gens, outer_gen, evst)
        elif al_eq(tag, sym("ev-map-v")):
            done = cons(cons(nth(1, fr), val), nth(3, fr))
            todo = nth(2, fr)
            if (todo is None):
                return xaire_evac_finish(map_from_pairs(reverse(done)), rem, dead_gens, outer_gen, evst)
            else:
                return xaire_evac_push(head(head(todo)), cons([sym("ev-map-k"), head(todo), tail(todo), done], rem), dead_gens, outer_gen, evst)
        else:
            return xaire_evac_finish(val, rem, dead_gens, outer_gen, evst)

# Extracts a map's entries into an explicit (key . val) list for tail-recursive evacuation and formatting.
def xaire_evac_map_pairs[Kt, Vt](ks: list[Kt], m: dict[Kt, Vt], acc: XaaePairList[Kt, Vt]) -> XaaePairList[Kt, Vt]:
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return xaire_evac_map_pairs(tail(ks), m, cons(cons(k, m.get(k)), acc))

# Inspects a value during arena evacuation, deep-copying younger-generation aobj/href allocations into outer-gen.
def xaire_evac_push(v: Any, stk: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: int, evst: XaaeAnyList):
    if al_truthy(xaire_tag_head_p(v, sym("xaire-aobj"))):
        gen = nth(1, v)
        pl = nth(2, v)
        if (gen in dead_gens):
            return (None, [sym("trap"), "arena-use-after-free", ("evacuate dead arena generation " + str(gen))])
        elif (gen > outer_gen):
            return xaire_evac_push(pl, cons([sym("ev-aobj"), outer_gen], stk), dead_gens, outer_gen, evst)
        else:
            return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
    elif al_truthy(xaire_raw_p(v)):
        return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-href"))):
        addr = nth(1, v)
        htag = nth(2, v)
        agen = nth(2, evst)
        g = agen.get(addr)
        if (numberp(g) and (g in dead_gens)):
            return (None, [sym("trap"), "arena-use-after-free", ("evacuate dead arena href 0x" + xaire_to_hex(addr))])
        elif (numberp(g) and (g > outer_gen)):
            asize = nth(3, evst)
            asz = al_map_get_or(asize, addr, 8)
            hp = nth(1, evst)
            nhp = (hp + asz)
            agen1 = (xaire_record_alloc_gen(agen, hp, 0, asz, outer_gen) if (outer_gen > 0) else agen)
            __th_1 = asz
            __th_2 = map_put(asize, hp, __th_1)
            __th_3 = [nth(0, evst), nhp, agen1, __th_2]
            return xaire_evac_href_step(addr, hp, 0, asz, htag, stk, dead_gens, outer_gen, __th_3)
        else:
            return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-clo"))):
        caps = nth(2, v)
        if (caps is None):
            return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        else:
            return xaire_evac_push(head(caps), cons([sym("ev-clo"), 0, nth(1, v), None, tail(caps)], stk), dead_gens, outer_gen, evst)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-fut"))):
        return xaire_evac_push(nth(1, v), cons([sym("ev-fut")], stk), dead_gens, outer_gen, evst)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-struct"))):
        fs = nth(2, v)
        if (fs is None):
            return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        else:
            return xaire_evac_push(head(fs), cons([sym("ev-struct"), 0, nth(1, v), None, tail(fs)], stk), dead_gens, outer_gen, evst)
    elif pairp(v):
        return xaire_evac_push(head(v), cons([sym("ev-cons-l"), 0, tail(v)], stk), dead_gens, outer_gen, evst)
    elif vecp(v):
        xs = xaire_vec_to_list(v)
        if (xs is None):
            return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        else:
            return xaire_evac_push(head(xs), cons([sym("ev-vec"), 0, None, tail(xs)], stk), dead_gens, outer_gen, evst)
    elif mapp(v):
        ks = map_keys(v)
        if (ks is None):
            return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)
        else:
            kvs = xaire_evac_map_pairs(ks, v, None)
            return xaire_evac_push(head(head(kvs)), cons([sym("ev-map-k"), head(kvs), tail(kvs), None], stk), dead_gens, outer_gen, evst)
    else:
        return xaire_evac_finish(v, stk, dead_gens, outer_gen, evst)

# Evacuates a list of escaping values (from h.arena.exit or h.catch-ret) out of dying arena generations.
def xaire_evacuate_list(vals: XaaeAnyList, dead_gens: XaaeGenSet, outer_gen: int, evst: XaaeAnyList, acc: XaaeAnyList):
    if (vals is None):
        return (True, cons(reverse(acc), evst))
    else:
        ok, res = xaire_evac_push(head(vals), None, dead_gens, outer_gen, evst)
        if (ok is None):
            return (None, res)
        else:
            return xaire_evacuate_list(tail(vals), dead_gens, outer_gen, tail(res), cons(head(res), acc))

# Canonical formatter (tail-recursive explicit stack)
# Formats a host f64 using canonical lowercase nan, inf, and -inf spellings for non-finite values.
def xaire_fmt_f64(x: float) -> str:
    if al_truthy(xaire_f64_nan_p(x)):
        return "nan"
    elif al_num_eq(x, xaire_f64_inf()):
        return "inf"
    elif al_num_eq(x, xaire_f64_ninf()):
        return "-inf"
    else:
        return f64_to_str(x)

# Joins a list of strings with a separator string using tail-recursive accumulation.
def xaire_fmt_list_join(xs: XaaeStrList, sep: str, acc: XaaeStrList) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        nxt = tail(xs)
        if (nxt is None):
            return bytes_concat(reverse(cons(head(xs), acc)))
        else:
            return xaire_fmt_list_join(nxt, sep, cons(sep, cons(head(xs), acc)))

# Schedules reversed map key:value entries onto the explicit formatter stack.
def xaire_push_map_fmt_rev(rkvs: XaaePairList[Any, Any], stk: XaaeFmtStk) -> XaaeFmtStk:
    if (rkvs is None):
        return stk
    else:
        kv = head(rkvs)
        nxt = tail(rkvs)
        s1 = cons(cons(1, head(kv)), cons(cons(0, ":"), cons(cons(1, tail(kv)), stk)))
        if (nxt is None):
            return s1
        else:
            return xaire_push_map_fmt_rev(nxt, cons(cons(0, " "), s1))

# Decodes raw f64/f32 bit lanes of a SIMD vector into printable floats before formatting.
def xaire_fmt_vec_elems(ety: str, elems: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList:
    if (elems is None):
        return reverse(acc)
    else:
        el = head(elems)
        return xaire_fmt_vec_elems(ety, tail(elems), cons(
            (xaire_bits_to_f64(el) if al_equal(ety, "f64") else (xaire_bits32_to_f64(el) if al_equal(ety, "f32") else el)),
            acc
        ))

# Tail-recursive explicit-stack value printer handling raw AIR values, hrefs, closures, structs, lists, vecs, and maps.
def xaire_fmt_loop(stk: XaaeFmtStk, out: XaaeStrList) -> str:
    if (stk is None):
        return bytes_concat(reverse(out))
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        item = tail(top)
        if al_num_eq(tag, 0):
            return xaire_fmt_loop(rem, cons(item, out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-aobj"))):
            return xaire_fmt_loop(cons(cons(1, nth(2, item)), rem), out)
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-i64"))):
            return xaire_fmt_loop(rem, cons(str(nth(1, item)), out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-f64"))):
            return xaire_fmt_loop(rem, cons(xaire_fmt_f64(nth(1, item)), out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-b1"))):
            return xaire_fmt_loop(rem, cons(("t" if al_truthy(nth(1, item)) else "nil"), out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-ptr"))):
            return xaire_fmt_loop(rem, cons(("#<ptr 0x" + (xaire_to_hex(nth(1, item)) + ">")), out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-href"))):
            return xaire_fmt_loop(rem, cons(("#<href 0x" + (xaire_to_hex((nth(1, item) + nth(2, item))) + ">")), out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-clo"))):
            return xaire_fmt_loop(rem, cons(("#<closure " + (nth(1, item) + ">")), out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-fut"))):
            return xaire_fmt_loop(rem, cons("#<future>", out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-hamt-fallback"))):
            return xaire_fmt_loop(rem, cons("#<hamt-fallback>", out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-struct"))):
            fs = nth(2, item)
            return xaire_fmt_loop(xaire_push_sep_items(fs, cons(cons(0, ">"), rem)), cons(("#<struct " + (nth(1, item) + " ")), out))
        elif al_truthy(xaire_tag_head_p(item, sym("xaire-vec"))):
            es = xaire_fmt_vec_elems(nth(1, item), nth(2, item), None)
            return xaire_fmt_loop(xaire_push_sep_items(es, cons(cons(0, ")"), rem)), cons("#(", out))
        elif pairp(item):
            col = xaire_collect_pair(item, None)
            if ((tail(col) is None) and al_truthy(xaire_quote_form_rev_p(head(col)))):
                return xaire_fmt_loop(cons(cons(1, head(head(col))), rem), cons("'", out))
            else:
                return xaire_fmt_loop(xaire_push_sep_items(reverse(head(col)), (
                    cons(cons(0, ")"), rem)
                    if (tail(col) is None)
                    else cons(cons(0, " . "), cons(cons(1, tail(col)), cons(cons(0, ")"), rem)))
                )), cons("(", out))
        elif vecp(item):
            es = xaire_vec_to_list(item)
            return xaire_fmt_loop(xaire_push_sep_items(es, cons(cons(0, ")"), rem)), cons("#(", out))
        elif mapp(item):
            ks = map_keys(item)
            if (ks is None):
                return xaire_fmt_loop(rem, cons("#{}", out))
            else:
                kvs = xaire_map_plain_pairs(item)
                return xaire_fmt_loop(xaire_push_map_fmt_rev(reverse(kvs), cons(cons(0, "}"), rem)), cons("#{", out))
        elif f64p(item):
            return xaire_fmt_loop(rem, cons(xaire_fmt_f64(item), out))
        else:
            return xaire_fmt_loop(rem, cons(format_sexp(item), out))

# True when reversed proper-list elements spell `(quote x)`, which the native printer abbreviates as `'x`.
def xaire_quote_form_rev_p(ritems: XaaeAnyList) -> bool:
    return (
        pairp(ritems) and
        (
            pairp(tail(ritems)) and
            (al_bool((tail(tail(ritems)) is None)) and al_eq(head(tail(ritems)), sym("quote")))
        )
    )

# Walks a cons spine (unwrapping arena objects) to separate list elements from any non-nil dotted tail.
def xaire_collect_pair(p: Any, acc: XaaeAnyList) -> tuple[XaaeAnyList, Any]:
    if al_truthy(xaire_tag_head_p(p, sym("xaire-aobj"))):
        return xaire_collect_pair(nth(2, p), acc)
    elif (pairp(p) and (not al_truthy(xaire_raw_p(p))) and (not al_truthy(xaire_special_val_p(p)))):
        return xaire_collect_pair(tail(p), cons(head(p), acc))
    else:
        return cons(acc, p)

# Pushes reversed items separated by space tokens onto the explicit formatter stack.
def xaire_push_sep_items_rev(ritems: XaaeAnyList, stk: XaaeFmtStk) -> XaaeFmtStk:
    if (ritems is None):
        return stk
    else:
        it = head(ritems)
        nxt = tail(ritems)
        s1 = cons(cons(1, it), stk)
        if (nxt is None):
            return s1
        else:
            return xaire_push_sep_items_rev(nxt, cons(cons(0, " "), s1))

# Schedules a sequence of values onto the formatter stack in forward order with space separators.
def xaire_push_sep_items(items: XaaeAnyList, stk: XaaeFmtStk) -> XaaeFmtStk:
    return xaire_push_sep_items_rev(reverse(items), stk)

# Formats any interpreter runtime value into its canonical printable string representation.
def xaire_format_val(v: Any) -> str:
    return xaire_fmt_loop([cons(1, v)], None)

# Kind info: (list kind-num tag)
def xaire_kind_info(name: str) -> XaaeIntList:
    if al_equal(name, "pair"):
        return [8, 1]
    elif al_equal(name, "string"):
        return [16, 2]
    elif al_equal(name, "symbol"):
        return [24, 3]
    elif al_equal(name, "closure"):
        return [32, 4]
    elif al_equal(name, "cell"):
        return [40, 5]
    elif al_equal(name, "bigint"):
        return [48, 6]
    elif al_equal(name, "f64-vec"):
        return [56, 5]
    elif al_equal(name, "pid"):
        return [72, 5]
    elif al_equal(name, "f32-vec"):
        return [88, 5]
    elif al_equal(name, "vec"):
        return [104, 5]
    elif al_equal(name, "raw-f64-struct"):
        return [120, 5]
    elif al_equal(name, "i64-vec"):
        return [136, 5]
    elif al_equal(name, "raw-i64-struct"):
        return [152, 5]
    elif al_equal(name, "map"):
        return [168, 5]
    elif al_equal(name, "future"):
        return [176, 5]
    elif al_equal(name, "i32-vec"):
        return [184, 5]
    elif al_equal(name, "slice"):
        return [200, 5]
    elif al_equal(name, "strbuf"):
        return [208, 5]
    elif al_equal(name, "f64"):
        return [216, 5]
    elif al_equal(name, "hnode"):
        return [232, 5]
    elif al_equal(name, "u8-vec"):
        return [248, 5]
    else:
        return None

# Maps a Thread Context (TC) slot name to its byte offset and GC-root boolean flag per the Alien runtime ABI.
def xaire_tc_slot_info(name: str) -> XaaeAnyList:
    if al_equal(name, "base"):
        return [0, None]
    elif al_equal(name, "thread-kind"):
        return [8, None]
    elif al_equal(name, "nursery-start"):
        return [16, None]
    elif al_equal(name, "nursery-end"):
        return [24, None]
    elif al_equal(name, "nursery-size"):
        return [32, None]
    elif al_equal(name, "old-start"):
        return [40, None]
    elif al_equal(name, "old-end"):
        return [48, None]
    elif al_equal(name, "old-bump"):
        return [56, None]
    elif al_equal(name, "old-alt-start"):
        return [64, None]
    elif al_equal(name, "old-alt-end"):
        return [72, None]
    elif al_equal(name, "semi-size"):
        return [80, None]
    elif al_equal(name, "is-major"):
        return [96, None]
    elif al_equal(name, "weak-sym-head"):
        return [104, None]
    elif al_equal(name, "weak-sym-dirty"):
        return [112, None]
    elif al_equal(name, "remset-buf"):
        return [120, None]
    elif al_equal(name, "remset-count"):
        return [128, None]
    elif al_equal(name, "remset-cap"):
        return [136, None]
    elif al_equal(name, "gc-minor-cnt"):
        return [144, None]
    elif al_equal(name, "gc-major-cnt"):
        return [152, None]
    elif al_equal(name, "gc-bytes-alloc"):
        return [160, None]
    elif al_equal(name, "gc-bytes-live"):
        return [168, None]
    elif al_equal(name, "extra-argc"):
        return [200, None]
    elif al_equal(name, "catch-top"):
        return [208, None]
    elif al_equal(name, "mv-count"):
        return [216, None]
    elif al_equal(name, "mv-marker"):
        return [224, None]
    elif al_equal(name, "mv-roots"):
        return [232, True]
    elif al_equal(name, "non-main"):
        return [272, None]
    elif al_equal(name, "jit-roots"):
        return [280, True]
    elif al_equal(name, "sandbox"):
        return [320, None]
    elif al_equal(name, "jit-chain"):
        return [400, True]
    elif al_equal(name, "equal-depth"):
        return [440, None]
    elif al_equal(name, "fmt-depth"):
        return [448, None]
    elif al_equal(name, "caps-mask"):
        return [496, None]
    elif al_equal(name, "stack-limit"):
        return [504, None]
    elif al_equal(name, "extra-args"):
        return [512, True]
    elif al_equal(name, "catch-records"):
        return [8704, None]
    elif al_equal(name, "arena-stack"):
        return [63424, None]
    elif al_equal(name, "sb-stack-limit"):
        return [65472, None]
    elif al_equal(name, "root-stash"):
        return [65480, True]
    elif al_equal(name, "arena-base"):
        return [65488, None]
    elif al_equal(name, "arena-depth"):
        return [65496, None]
    elif al_equal(name, "errbuf"):
        return [65536, None]
    elif al_equal(name, "efw"):
        return [66560, None]
    elif al_equal(name, "ffi-saved-hp"):
        return [70016, None]
    elif al_equal(name, "ffi-saved-hl"):
        return [70024, None]
    elif al_equal(name, "ffi-host-gs"):
        return [70032, None]
    elif al_equal(name, "ffi-depth"):
        return [70040, None]
    elif al_equal(name, "ffi-last-err"):
        return [70048, None]
    elif al_equal(name, "ffi-saved-fp"):
        return [70056, None]
    elif al_equal(name, "ffi-cleanup-top"):
        return [70064, None]
    elif al_equal(name, "ffi-tramp-prev"):
        return [70072, None]
    else:
        return None

# Returns the qword array capacity of a named TC slot for bounds-checking indexed l.tc.load/l.tc.store.
def xaire_tc_slot_qwords(name: str) -> int:
    if al_equal(name, "mv-roots"):
        return 4
    elif al_equal(name, "extra-args"):
        return 1024
    elif al_equal(name, "jit-roots"):
        return 2
    elif al_equal(name, "sandbox"):
        return 10
    elif al_equal(name, "catch-records"):
        return 6836
    elif al_equal(name, "arena-stack"):
        return 256
    elif al_equal(name, "errbuf"):
        return 128
    elif al_equal(name, "efw"):
        return 8
    elif (not (xaire_tc_slot_info(name) is None)):
        return 1
    else:
        return 0

# Computes the 3-bit Alien runtime tag (0..7, or -1 for raw values) of a dereferenced value for (tag N) fact checks.
def xaire_val_tag(v: Any, dead_gens: XaaeGenSet, mem: XaaeMemMap):
    ok, dv = xaire_deref(v, dead_gens)
    if (ok is None):
        return (None, dv)
    else:
        return (True, (-1 if al_truthy(xaire_raw_p(dv)) else (nth(2, dv) if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) else (0 if al_truthy(xaire_fixnum_p(dv)) else (6 if numberp(dv) else (7 if (dv is None) else (2 if stringp(dv) else (3 if symbolp(dv) else (4 if al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))) else (5 if al_truthy(xaire_tag_head_p(dv, sym("xaire-fut"))) else (5 if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) else (5 if al_truthy(xaire_tag_head_p(dv, sym("xaire-hamt-fallback"))) else (1 if pairp(dv) else (5 if (vecp(dv) or
            mapp(dv) or
            f64p(dv) or
            isinstance(dv, list) or
            isinstance(dv, list) or
            isinstance(dv, list) or
            isinstance(dv, list) or
            isinstance(dv, list) or
            al_truthy(slicep(dv)) or
            al_truthy(strbufp(dv)) or
            al_truthy(pidp(dv)) or
            al_truthy(futurep(dv))) else -1))))))))))))))

# Reads the masked object-kind subtag (bits 3..7) from an AIR-L heap object's header word at its base address.
def xaire_href_hdr_kind(addr: Any, mem: XaaeMemMap):
    w = mem.get(addr)
    if (w is None):
        return None
    elif al_truthy(xaire_tag_head_p(w, sym("wraw"))):
        return ((nth(1, w) % 256) & 248)
    elif numberp(w):
        return ((w % 256) & 248)
    else:
        return None

# Recognizes special guard categories (fix, nil, number, list) alongside heap-header kinds.
def xaire_guard_kind_p(k: Any) -> bool:
    return (
        stringp(k) and
        (
            al_bool((not (xaire_kind_info(k) is None))) or
            (al_equal(k, "fix") or (al_equal(k, "nil") or (al_equal(k, "number") or al_equal(k, "list"))))
        )
    )

# Checks whether a dereferenced value or heap href matches an AIR kind name (fix, nil, number, list, pair, vec, etc.).
def xaire_val_is_kind_p(v: Any, kname: str, dead_gens: XaaeGenSet, mem: XaaeMemMap):
    ok, dv = xaire_deref(v, dead_gens)
    if (ok is None):
        return (None, dv)
    elif al_equal(kname, "fix"):
        return (True, xaire_fixnum_p(dv))
    elif al_equal(kname, "nil"):
        return (True, al_bool((dv is None)))
    elif al_equal(kname, "number"):
        return (True, ((
            lambda tg, hk:
                (
                    al_bool(al_num_eq(tg, 6)) or
                    (al_bool(al_num_eq(tg, 5)) and (numberp(hk) and al_bool(al_num_eq(hk, 216))))
                )
        )(nth(2, dv), xaire_href_hdr_kind(nth(1, dv), mem)) if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) else (numberp(dv) or f64p(dv))))
    elif al_equal(kname, "list"):
        return (True, (al_bool(al_num_eq(nth(2, dv), 1)) if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) else (
            al_bool((dv is None)) or
            (
                pairp(dv) and
                (
                    al_bool((not al_truthy(xaire_raw_p(dv)))) and
                    al_bool((not al_truthy(xaire_special_val_p(dv))))
                )
            )
        )))
    elif al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))):
        ki = xaire_kind_info(kname)
        addr = nth(1, dv)
        tg = nth(2, dv)
        hk = xaire_href_hdr_kind(addr, mem)
        return (True, (
            (
                al_bool(al_num_eq(tg, 5)) and
                (
                    numberp(hk) and
                    (al_bool(al_num_eq(hk, 104)) or (al_bool(al_num_eq(hk, 120)) or al_bool(al_num_eq(hk, 152))))
                )
            )
            if al_equal(kname, "vec")
            else (
                al_bool((not (ki is None))) and
                (al_bool(al_num_eq(tg, nth(1, ki))) and (numberp(hk) and al_bool(al_num_eq(hk, nth(0, ki)))))
            )
        ))
    else:
        return (True, (None if al_truthy(xaire_raw_p(dv)) else ((pairp(dv) and al_bool((not al_truthy(xaire_special_val_p(dv))))) if al_equal(kname, "pair") else (stringp(dv) if al_equal(kname, "string") else ((al_bool((not (dv is None))) and symbolp(dv)) if al_equal(kname, "symbol") else (xaire_tag_head_p(dv, sym("xaire-clo")) if al_equal(kname, "closure") else ((numberp(dv) and al_bool((not al_truthy(xaire_fixnum_p(dv))))) if al_equal(kname, "bigint") else (al_bool(isinstance(dv, list)) if al_equal(kname, "f64-vec") else (pidp(dv) if al_equal(kname, "pid") else (al_bool(isinstance(dv, list)) if al_equal(kname, "f32-vec") else ((
            True
            if vecp(dv)
            else (
                (
                    al_equal(nth(1, dv), "vec") or
                    (al_equal(nth(1, dv), "raw-f64-struct") or al_equal(nth(1, dv), "raw-i64-struct"))
                )
                if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct")))
                else None
            )
        ) if al_equal(kname, "vec") else ((
            al_equal(nth(1, dv), "raw-f64-struct")
            if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct")))
            else None
        ) if al_equal(kname, "raw-f64-struct") else (al_bool(isinstance(dv, list)) if al_equal(kname, "i64-vec") else ((
            al_equal(nth(1, dv), "raw-i64-struct")
            if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct")))
            else None
        ) if al_equal(kname, "raw-i64-struct") else (mapp(dv) if al_equal(kname, "map") else (al_or(futurep(dv), lambda: xaire_tag_head_p(dv, sym("xaire-fut"))) if al_equal(kname, "future") else (al_bool(isinstance(dv, list)) if al_equal(kname, "i32-vec") else (slicep(dv) if al_equal(kname, "slice") else (strbufp(dv) if al_equal(kname, "strbuf") else (f64p(dv) if al_equal(kname, "f64") else (al_bool(isinstance(dv, list)) if al_equal(kname, "u8-vec") else ((al_equal(nth(1, dv), "cell") if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) else None) if al_equal(kname, "cell") else ((
            al_equal(nth(1, dv), "hnode")
            if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct")))
            else None
        ) if al_equal(kname, "hnode") else None)))))))))))))))))))))))

# Computes logical length of a collection, string, struct, href, or list for dynamic (len-of ...) fact verification.
def xaire_val_len(v: Any, dead_gens: XaaeGenSet, mem: XaaeMemMap):
    ok, dv = xaire_deref(v, dead_gens)
    if (ok is None):
        return (None, dv)
    elif vecp(dv):
        return (True, al_len(dv))
    elif stringp(dv):
        return (True, al_len(dv))
    elif mapp(dv):
        return (True, xaire_map_count(dv))
    elif isinstance(dv, list):
        return (True, al_len(dv))
    elif isinstance(dv, list):
        return (True, al_len(dv))
    elif isinstance(dv, list):
        return (True, al_len(dv))
    elif isinstance(dv, list):
        return (True, al_len(dv))
    elif isinstance(dv, list):
        return (True, al_len(dv))
    elif al_truthy(slicep(dv)):
        return (True, al_len(dv))
    elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
        return (True, xaire_list_len(nth(2, dv)))
    elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and (not (mem is None))):
        addr = nth(1, dv)
        htag = nth(2, dv)
        if al_num_eq(htag, 1):
            okl, rlen = xaire_rt_list_length(dv, dead_gens, mem, 0)
            if (okl is None):
                return (None, rlen)
            else:
                return (True, head(rlen))
        elif al_num_eq(htag, 5):
            hk = xaire_href_hdr_kind(addr, mem)
            if (al_equal(hk, 104) or
                al_equal(hk, 168) or
                al_equal(hk, 56) or
                al_equal(hk, 88) or
                al_equal(hk, 136) or
                al_equal(hk, 184) or
                al_equal(hk, 248)):
                return (True, xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64")))
            elif (al_equal(hk, 120) or al_equal(hk, 152)):
                return (True, al_div((xaire_href_totb(addr, mem) - 8), 8))
            elif al_equal(hk, 200):
                return (True, xaire_unwrap_int(xaire_mem_load(mem, (addr + 24), "i64")))
            else:
                return (True, None)
        else:
            return (True, None)
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        return xaire_list_len_deref(dv, dead_gens, 0)
    elif (dv is None):
        return (True, 0)
    else:
        return (True, None)

# Dynamically verifies a single AIR §4.2 fact (fix, nonzero, kind, tag, range, len-of) under --check-facts.
def xaire_check_fact(v: Any, fact: Any, env: XaaeEnvMap, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: str):
    ok0, dv = xaire_deref(v, dead_gens)
    if (ok0 is None):
        return (None, dv)
    elif stringp(fact):
        if al_equal(fact, "fix"):
            if al_truthy(xaire_fixnum_p(dv)):
                return (True, None)
            else:
                return (None, [sym("fact-fail"), (ctx + ": expected fix, got " + xaire_format_val(v))])
        elif al_equal(fact, "nonzero"):
            nv = xaire_unwrap_strict_int(dv)
            fv = xaire_unwrap_f64(dv)
            if numberp(nv):
                if (not al_num_eq(nv, 0)):
                    return (True, None)
                else:
                    return (None, [sym("fact-fail"), (ctx + ": expected nonzero, got 0")])
            elif f64p(fv):
                if (not al_num_eq(fv, f64(0))):
                    return (True, None)
                else:
                    return (None, [sym("fact-fail"), (ctx + ": expected nonzero f64, got 0.0")])
            else:
                return (None, [sym("fact-fail"), (ctx + ": nonzero on non-numeric " + xaire_format_val(v))])
        else:
            return (True, None)
    elif pairp(fact):
        hd = head(fact)
        if al_equal(hd, "kind"):
            k = nth(1, fact)
            ok, res = xaire_val_is_kind_p(dv, k, dead_gens, mem)
            if (ok is None):
                return (None, res)
            elif al_truthy(res):
                return (True, None)
            else:
                return (None, [sym("fact-fail"), (ctx + ": expected (kind " + (k + ("), got " + xaire_format_val(v))))])
        elif al_equal(hd, "tag"):
            tg = nth(1, fact)
            ok, actual = xaire_val_tag(dv, dead_gens, mem)
            if (ok is None):
                return (None, actual)
            elif al_num_eq(actual, tg):
                return (True, None)
            else:
                return (None, [sym("fact-fail"), (ctx + ": expected (tag " + (str(tg) + ("), got tag " + str(actual))))])
        elif al_equal(hd, "range"):
            lo = nth(1, fact)
            hi = nth(2, fact)
            nv = xaire_unwrap_strict_int(dv)
            if (numberp(nv) and (nv >= lo) and (nv <= hi)):
                return (True, None)
            else:
                return (None, [
                    sym("fact-fail"),
                    (ctx + ": expected (range " + (str(lo) + (" " + (str(hi) + ("), got " + xaire_format_val(v))))))
                ])
        elif al_equal(hd, "len-of"):
            tname = nth(1, fact)
            nv = xaire_unwrap_strict_int(dv)
            th = al_bool((tname in env))
            if (not al_truthy(th)):
                return (None, [sym("fact-fail"), (ctx + ": len-of target not in scope: " + tname)])
            else:
                ok, tlen = xaire_val_len(env.get(tname), dead_gens, mem)
                if (ok is None):
                    return (None, tlen)
                elif (numberp(nv) and numberp(tlen) and al_num_eq(nv, tlen)):
                    return (True, None)
                else:
                    return (None, [
                        sym("fact-fail"),
                        (ctx + ": expected (len-of " + (tname + (")=" + (str(tlen) + (", got " + xaire_format_val(v))))))
                    ])
        else:
            return (True, None)
    else:
        return (True, None)

# Checks a list of AIR facts against a value, halting on the first fact-fail or dead-arena trap.
def xaire_check_facts_list(v: Any, facts: XaaeAnyList, env: XaaeEnvMap, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: str):
    if (facts is None):
        return (True, None)
    else:
        ok, err = xaire_check_fact(v, head(facts), env, dead_gens, mem, ctx)
        if (ok is None):
            return (None, err)
        else:
            return xaire_check_facts_list(v, tail(facts), env, dead_gens, mem, ctx)

# Initial virtual heap bump pointer (0x10000000) above the raw data segment.
def xaire_hp_init() -> int:
    return 268435456

# Initializes the simulated Thread Context map with nursery bounds, caps-mask, and virtual stack pointer.
def xaire_tc_init() -> XaaeMemMap:
    tc = {}
    tc_2 = map_put(tc, 0, 0)
    tc_3 = map_put(tc_2, 16, 268435456)
    tc_4 = map_put(tc_3, 24, 268500992)
    tc_5 = map_put(tc_4, 32, 65536)
    tc_6 = map_put(tc_5, 200, 0)
    tc_7 = map_put(tc_6, 208, 0)
    tc_8 = map_put(tc_7, 216, 0)
    tc_9 = map_put(tc_8, 496, 1023)
    tc_10 = map_put(tc_9, 65496, 0)
    tc_11 = map_put(tc_10, -1, 268500992)
    tc_12 = map_put(tc_11, -2, 536870912)
    return tc_12

# Encodes a runtime value into its 64-bit tagged Alien machine word representation (nil=7, t=19, fixnum<<3, href|tag).
def xaire_val_to_word64(v):
    if al_truthy(xaire_tag_head_p(v, sym("xaire-href"))):
        return xaire_uwrap((nth(1, v) + nth(2, v)), 64)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-ptr"))):
        return nth(1, v)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-i64"))):
        return xaire_uwrap(nth(1, v), 64)
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-f64"))):
        return xaire_f64_to_bits(nth(1, v))
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-b1"))):
        if al_truthy(nth(1, v)):
            return 1
        else:
            return 0
    elif (v is None):
        return 7
    elif al_eq(v, True):
        return 19
    elif al_truthy(xaire_fixnum_p(v)):
        return xaire_uwrap((v * 8), 64)
    elif f64p(v):
        return xaire_f64_to_bits(v)
    else:
        return 0

# Decodes a 64-bit tagged Alien machine word back into nil, t, a signed fixnum, or a tagged heap href.
def xaire_word64_to_val(u64):
    tg = (u64 % 8)
    if al_num_eq(u64, 7):
        return None
    elif al_num_eq(u64, 19):
        return True
    elif al_num_eq(tg, 0):
        return al_div(xaire_i64_wrap(u64), 8)
    else:
        return xaire_mk_href((u64 - tg), tg)

# Decode as a signed word, then arithmetically shift past the three tag bits.
# This also discards nonzero tag bits on inputs that were not already aligned.
def xaire_fix_word_to_val(w):
    n = xaire_i64_wrap(w)
    if al_truthy(xaire_fixnum_p(n)):
        return (n >> 3)
    else:
        return al_div(n, 8)

# Extracts a 64-bit unsigned integer from a virtual-memory word cell (wraw, wval, or bare int).
def xaire_word_as_u64(w):
    if (w is None):
        return 0
    elif al_truthy(xaire_tag_head_p(w, sym("wraw"))):
        return nth(1, w)
    elif al_truthy(xaire_tag_head_p(w, sym("wval"))):
        return xaire_val_to_word64(nth(1, w))
    elif numberp(w):
        return xaire_uwrap(w, 64)
    else:
        return 0

# Extracts a boxed runtime value from a virtual-memory word cell, preserving host objects stored as wval.
def xaire_word_as_val(w):
    if (w is None):
        return None
    elif al_truthy(xaire_tag_head_p(w, sym("wval"))):
        return nth(1, w)
    elif al_truthy(xaire_tag_head_p(w, sym("wraw"))):
        return xaire_word64_to_val(nth(1, w))
    elif numberp(w):
        return xaire_word64_to_val(xaire_uwrap(w, 64))
    else:
        return w

# Reads a single byte from an arbitrary byte address inside the 8-byte-aligned word memory map.
def xaire_read_byte(mem: XaaeMemMap, addr: Any) -> int:
    off = (addr % 8)
    waddr = (addr - off)
    u = xaire_word_as_u64(mem.get(waddr))
    return (al_div(u, xaire_pow2((off * 8))) % 256)

# Updates a single byte inside an 8-byte word cell, converting the touched word into raw wraw bits.
def xaire_write_byte(mem: XaaeMemMap, addr: Any, b: Any) -> XaaeMemMap:
    off = (addr % 8)
    waddr = (addr - off)
    u = xaire_word_as_u64(mem.get(waddr))
    sh = xaire_pow2((off * 8))
    oldb = (al_div(u, sh) % 256)
    nu = ((u - (oldb * sh)) + ((b % 256) * sh))
    return map_put(mem, waddr, [sym("wraw"), nu])

# Tail-recursively reads n little-endian bytes from virtual memory into an unsigned integer.
def xaire_read_bytes_le_loop(mem: XaaeMemMap, addr: Any, i: int, n: int, acc: Any):
    if (i >= n):
        return acc
    else:
        b = xaire_read_byte(mem, (addr + i))
        return xaire_read_bytes_le_loop(mem, addr, al_wrap((i + 1)), n, (acc + (b * xaire_pow2((i * 8)))))

# Tail-recursively writes the low n little-endian bytes of an unsigned integer into virtual memory.
def xaire_write_bytes_le_loop(mem: XaaeMemMap, addr: Any, u: Any, i: int, n: int) -> XaaeMemMap:
    if (i >= n):
        return mem
    else:
        return xaire_write_bytes_le_loop(xaire_write_byte(mem, (addr + i), (u % 256)), addr, al_div(u, 256), al_wrap((i + 1)), n)

# Loads a typed AIR value (val, ptr, f64, f32, b1, i64..i8) from virtual memory, preserving wval on aligned val loads.
def xaire_mem_load(mem: XaaeMemMap, addr: Any, ty: Any):
    if (al_equal(ty, "val") and al_num_eq((addr % 8), 0)):
        return xaire_word_as_val(mem.get(addr))
    elif al_equal(ty, "val"):
        return xaire_word64_to_val(xaire_read_bytes_le_loop(mem, addr, 0, 8, 0))
    elif al_equal(ty, "ptr"):
        u = (
            xaire_word_as_u64(mem.get(addr))
            if al_num_eq((addr % 8), 0)
            else xaire_read_bytes_le_loop(mem, addr, 0, 8, 0)
        )
        return xaire_mk_ptr(u)
    elif al_equal(ty, "f64"):
        u = (
            xaire_word_as_u64(mem.get(addr))
            if al_num_eq((addr % 8), 0)
            else xaire_read_bytes_le_loop(mem, addr, 0, 8, 0)
        )
        return xaire_mk_f64(xaire_bits_to_f64(u))
    elif al_equal(ty, "f32"):
        u = xaire_read_bytes_le_loop(mem, addr, 0, 4, 0)
        return xaire_mk_f64(xaire_bits32_to_f64(u))
    elif al_equal(ty, "b1"):
        b = xaire_read_byte(mem, addr)
        return xaire_mk_b1(al_bool((not al_num_eq(b, 0))))
    elif al_equal(ty, "i64"):
        u = (
            xaire_word_as_u64(mem.get(addr))
            if al_num_eq((addr % 8), 0)
            else xaire_read_bytes_le_loop(mem, addr, 0, 8, 0)
        )
        return xaire_mk_i64(u)
    elif (al_equal(ty, "i32") or al_equal(ty, "i16") or al_equal(ty, "i8")):
        w = xaire_type_bits(ty)
        nb = al_div(w, 8)
        u = xaire_read_bytes_le_loop(mem, addr, 0, nb, 0)
        return xaire_mk_int_typed(u, ty)
    else:
        return xaire_mk_i64(xaire_read_bytes_le_loop(mem, addr, 0, 8, 0))

# Stores a typed AIR value into virtual memory, using wval for aligned val stores and little-endian bytes otherwise.
def xaire_mem_store(mem: XaaeMemMap, addr: Any, ty: Any, v: Any) -> XaaeMemMap:
    if (al_equal(ty, "val") and al_num_eq((addr % 8), 0)):
        return map_put(mem, addr, [sym("wval"), v])
    elif al_equal(ty, "val"):
        return xaire_write_bytes_le_loop(mem, addr, xaire_val_to_word64(v), 0, 8)
    elif al_equal(ty, "ptr"):
        u = xaire_uwrap(xaire_unwrap_int(v), 64)
        if al_num_eq((addr % 8), 0):
            return map_put(mem, addr, [sym("wraw"), u])
        else:
            return xaire_write_bytes_le_loop(mem, addr, u, 0, 8)
    elif al_equal(ty, "f64"):
        u = xaire_f64_to_bits(xaire_unwrap_f64(v))
        if al_num_eq((addr % 8), 0):
            return map_put(mem, addr, [sym("wraw"), u])
        else:
            return xaire_write_bytes_le_loop(mem, addr, u, 0, 8)
    elif al_equal(ty, "f32"):
        u = xaire_f64_to_bits32(xaire_unwrap_f64(v))
        return xaire_write_bytes_le_loop(mem, addr, u, 0, 4)
    elif al_equal(ty, "b1"):
        return xaire_write_byte(mem, addr, (1 if al_truthy(xaire_b1_true_p(v)) else 0))
    elif al_equal(ty, "i64"):
        u = xaire_uwrap(xaire_unwrap_int(v), 64)
        if al_num_eq((addr % 8), 0):
            return map_put(mem, addr, [sym("wraw"), u])
        else:
            return xaire_write_bytes_le_loop(mem, addr, u, 0, 8)
    elif (al_equal(ty, "i32") or al_equal(ty, "i16") or al_equal(ty, "i8")):
        w = xaire_type_bits(ty)
        nb = al_div(w, 8)
        u = xaire_uwrap(xaire_unwrap_int(v), w)
        return xaire_write_bytes_le_loop(mem, addr, u, 0, nb)
    else:
        return xaire_write_bytes_le_loop(mem, addr, xaire_uwrap(xaire_unwrap_int(v), 64), 0, 8)

# Validates that the stored value matches the float or integer/pointer memory type before calling xaire-mem-store.
def xaire_mem_store_safe(mem: XaaeMemMap, addr: Any, ty: Any, v: Any, op: str):
    if (al_equal(ty, "f64") or al_equal(ty, "f32")):
        fv = xaire_unwrap_f64(v)
        if f64p(fv):
            return (True, xaire_mem_store(mem, addr, ty, v))
        else:
            return (None, [sym("trap"), "type", (op + ": expected f64 for " + (ty + " store"))])
    elif (al_equal(ty, "ptr") or
        al_equal(ty, "i64") or
        al_equal(ty, "i32") or
        al_equal(ty, "i16") or
        al_equal(ty, "i8")):
        iv = xaire_unwrap_int(v)
        if numberp(iv):
            return (True, xaire_mem_store(mem, addr, ty, v))
        else:
            return (None, [sym("trap"), "type", (op + ": expected int/ptr for " + (ty + " store"))])
    else:
        return (True, xaire_mem_store(mem, addr, ty, v))

# Checks whether the 8-byte word containing an address belongs to a dead arena generation, trapping on UAF.
def xaire_check_addr_live(addr: Any, dead_gens: XaaeGenSet, alloc_gens: XaaeIntMap):
    aligned = (addr - (addr % 8))
    agen = alloc_gens.get(aligned)
    if (numberp(agen) and (agen in dead_gens)):
        return (None, [sym("trap"), "arena-use-after-free", ("access to dead arena address 0x" + xaire_to_hex(addr))])
    else:
        return (True, addr)

# Extracts an effective base address from a ptr, tag-folded href (base + tag), or int and verifies arena liveness.
def xaire_base_addr(base: Any, dead_gens: XaaeGenSet, alloc_gens: XaaeIntMap):
    ok, dv = xaire_deref(base, dead_gens)
    if (ok is None):
        return (None, dv)
    else:
        addr = (nth(1, dv) if al_truthy(xaire_tag_head_p(dv, sym("xaire-ptr"))) else ((nth(1, dv) + nth(2, dv)) if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) else (dv if numberp(dv) else None)))
        if (addr is None):
            return (None, [sym("trap"), "type", ("expected ptr/val address, got " + xaire_format_val(base))])
        else:
            return xaire_check_addr_live(addr, dead_gens, alloc_gens)

# Forward word-granularity copy loop preserving wval boxed entries when src, dst, and length are 8-byte aligned.
def xaire_memcpy_words_loop(mem: XaaeMemMap, dst: Any, src: Any, i: Any, n: Any) -> XaaeMemMap:
    if (i >= n):
        return mem
    else:
        w = mem.get((src + i))
        nm = (map_del(mem, (dst + i)) if (w is None) else map_put(mem, (dst + i), w))
        return xaire_memcpy_words_loop(nm, dst, src, (i + 8), n)

# Zero-initializes 8-byte words across an allocated stack buffer for l.alloca.
def xaire_zero_mem_loop(mem: XaaeMemMap, base: Any, off: int, limit: int) -> XaaeMemMap:
    if (off >= limit):
        return mem
    else:
        return xaire_zero_mem_loop(map_put(mem, (base + off), [sym("wraw"), 0]), base, (off + 8), limit)

# Backward word-granularity copy loop preserving wval entries for overlapping aligned regions.
def xaire_memcpy_words_rev_loop(mem: XaaeMemMap, dst: Any, src: Any, i: Any) -> XaaeMemMap:
    if (i < 0):
        return mem
    else:
        w = mem.get((src + i))
        nm = (map_del(mem, (dst + i)) if (w is None) else map_put(mem, (dst + i), w))
        return xaire_memcpy_words_rev_loop(nm, dst, src, (i - 8))

# Forward byte-by-byte memory copy loop for unaligned transfers.
def xaire_memcpy_loop(mem: XaaeMemMap, dst: Any, src: Any, i: Any, n: Any) -> XaaeMemMap:
    if (i >= n):
        return mem
    else:
        b = xaire_read_byte(mem, (src + i))
        return xaire_memcpy_loop(xaire_write_byte(mem, (dst + i), b), dst, src, (i + 1), n)

# Backward byte-by-byte memory copy loop handling overlapping unaligned transfers safely.
def xaire_memcpy_rev_loop(mem: XaaeMemMap, dst: Any, src: Any, i: Any) -> XaaeMemMap:
    if (i < 0):
        return mem
    else:
        b = xaire_read_byte(mem, (src + i))
        return xaire_memcpy_rev_loop(xaire_write_byte(mem, (dst + i), b), dst, src, (i - 1))

# Copies n bytes in virtual memory, preserving wval objects on aligned copies and handling overlap safely.
def xaire_memcpy(mem: XaaeMemMap, dst: Any, src: Any, n: Any) -> XaaeMemMap:
    if (n <= 0):
        return mem
    elif (al_num_eq((dst % 8), 0) and al_num_eq((src % 8), 0) and al_num_eq((n % 8), 0)):
        if ((dst > src) and (dst < (src + n))):
            return xaire_memcpy_words_rev_loop(mem, dst, src, (n - 8))
        else:
            return xaire_memcpy_words_loop(mem, dst, src, 0, n)
    elif ((dst > src) and (dst < (src + n))):
        return xaire_memcpy_rev_loop(mem, dst, src, (n - 1))
    else:
        return xaire_memcpy_loop(mem, dst, src, 0, n)

# Tail-recursive byte fill loop implementing AIR-L l.memset.
def xaire_memset_loop(mem: XaaeMemMap, dst: Any, bytev: Any, i: Any, n: Any) -> XaaeMemMap:
    if (i >= n):
        return mem
    else:
        return xaire_memset_loop(xaire_write_byte(mem, (dst + i), bytev), dst, bytev, (i + 1), n)

# Wraps a successful parser result as (t . value).
def xaire_ok(v: Any) -> XaaeParseRes:
    return cons(True, v)

# Wraps a parser failure diagnostic as (nil . message).
def xaire_err(msg: str) -> XaaeParseRes:
    return cons(None, msg)

# Tests whether a parser result pair represents an error.
def xaire_err_p(r: XaaeParseRes) -> bool:
    return al_bool((head(r) is None))

# Tail-recursively maps an effect-polymorphic fallible parser function over a list, short-circuiting on the first error.
# !caps: !e
def xaire_parse_map_loop[A](parse_fn: Callable[[A], XaaeParseRes], xs: list[A], acc: XaaeAnyList) -> XaaeParseRes:
    if (xs is None):
        return xaire_ok(reverse(acc))
    else:
        r = parse_fn(head(xs))
        if al_truthy(xaire_err_p(r)):
            return r
        else:
            return xaire_parse_map_loop(parse_fn, tail(xs), cons(tail(r), acc))

# Parses S-expressions non-trappingly via `try-parse-lisp` (skipping an optional `#!` shebang),
# returning `(t . forms)` on success or `(nil . msg)` on syntax error.
def xaire_safe_parse_lisp(src: str) -> XaaeParseRes:
    r = try_parse_lisp(src)
    if al_eq(r[0], sym("ok")):
        return xaire_ok(r[1])
    else:
        return xaire_err(r[1])

# Recognizes valid AIR scalar type names (val, i64/i32/i16/i8, f64/f32, ptr, b1).
def xaire_scalar_type_p(ty: Any) -> bool:
    return (
        al_equal(ty, "val") or
        (
            al_equal(ty, "i64") or
            (
                al_equal(ty, "i32") or
                (
                    al_equal(ty, "i16") or
                    (
                        al_equal(ty, "i8") or
                        (al_equal(ty, "f64") or (al_equal(ty, "f32") or (al_equal(ty, "ptr") or al_equal(ty, "b1"))))
                    )
                )
            )
        )
    )

# Recognizes valid SIMD vector lane element types (i64..i8, f64, f32).
def xaire_vec_elem_p(ty: Any) -> bool:
    return (
        al_equal(ty, "i64") or
        (
            al_equal(ty, "i32") or
            (al_equal(ty, "i16") or (al_equal(ty, "i8") or (al_equal(ty, "f64") or al_equal(ty, "f32"))))
        )
    )

# Parses an AIR scalar type name or SIMD vector type form `(v|vec ELEM LANES)`.
def xaire_parse_type(form: Any) -> XaaeParseRes:
    if symbolp(form):
        s = symbol_to_string(form)
        if al_truthy(xaire_scalar_type_p(s)):
            return xaire_ok(s)
        else:
            return xaire_err(("invalid type " + s))
    elif stringp(form):
        if al_truthy(xaire_scalar_type_p(form)):
            return xaire_ok(form)
        else:
            return xaire_err(("invalid type " + form))
    elif (pairp(form) and al_truthy(xaire_proper_list_p(form)) and al_num_eq(xaire_list_len(form), 3)):
        hd = xaire_ident_str(head(form))
        el = xaire_ident_str(nth(1, form))
        lanes = nth(2, form)
        if ((al_equal(hd, "v") or al_equal(hd, "vec")) and
            stringp(el) and
            al_truthy(xaire_vec_elem_p(el)) and
            numberp(lanes) and
            (lanes >= 1) and
            (lanes <= 65536)):
            return xaire_ok([sym("vec"), el, lanes])
        else:
            return xaire_err("invalid vector type")
    else:
        return xaire_err("invalid type form")

# Recognizes valid bare symbolic AIR §4.2 fact names (fix, nonzero, immutable, unique, young, noescape).
def xaire_fact_valid_str_p(s: Any) -> bool:
    return (
        al_equal(s, "fix") or
        (
            al_equal(s, "nonzero") or
            (
                al_equal(s, "immutable") or
                (al_equal(s, "unique") or (al_equal(s, "young") or al_equal(s, "noescape")))
            )
        )
    )

# Parses a single AIR fact annotation: bare fact name or structured `(kind K)`, `(tag N)`, `(range LO HI)`, `(len-of V)`.
def xaire_parse_fact(form: Any) -> XaaeParseRes:
    if symbolp(form):
        s = symbol_to_string(form)
        if al_truthy(xaire_fact_valid_str_p(s)):
            return xaire_ok(s)
        else:
            return xaire_err(("invalid fact " + s))
    elif stringp(form):
        if al_truthy(xaire_fact_valid_str_p(form)):
            return xaire_ok(form)
        else:
            return xaire_err(("invalid fact " + form))
    elif (pairp(form) and al_truthy(xaire_proper_list_p(form))):
        hd = xaire_ident_str(head(form))
        n = xaire_list_len(form)
        if (al_equal(hd, "kind") and al_num_eq(n, 2)):
            k = xaire_ident_str(nth(1, form))
            if (stringp(k) and (not (xaire_kind_info(k) is None))):
                return xaire_ok(["kind", k])
            else:
                return xaire_err("invalid kind in fact")
        elif (al_equal(hd, "tag") and al_num_eq(n, 2)):
            tg = nth(1, form)
            if (numberp(tg) and (tg >= 0) and (tg <= 7)):
                return xaire_ok(["tag", tg])
            else:
                return xaire_err("invalid tag in fact")
        elif (al_equal(hd, "range") and al_num_eq(n, 3)):
            lo = nth(1, form)
            hi = nth(2, form)
            if (numberp(lo) and numberp(hi) and (lo <= hi)):
                return xaire_ok(["range", lo, hi])
            else:
                return xaire_err("invalid range in fact")
        elif (al_equal(hd, "len-of") and al_num_eq(n, 2)):
            vn = xaire_val_ident_str(nth(1, form))
            if stringp(vn):
                return xaire_ok(["len-of", vn])
            else:
                return xaire_err("invalid len-of in fact")
        else:
            return xaire_err("invalid fact form")
    else:
        return xaire_err("invalid fact form")

# Tail-recursively parses a list of AIR fact annotations, short-circuiting on the first error.
def xaire_parse_facts_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    return xaire_parse_map_loop(xaire_parse_fact, xs, acc)

# Parses a function or block parameter as bare `name` (default val) or `(name type [facts...])`.
def xaire_parse_param(form: Any) -> XaaeParseRes:
    if symbolp(form):
        nm = xaire_val_ident_str(form)
        if (nm is None):
            return xaire_err("invalid param name")
        else:
            return xaire_ok([nm, "val", None])
    elif (pairp(form) and al_truthy(xaire_proper_list_p(form)) and (xaire_list_len(form) >= 2)):
        nm = xaire_val_ident_str(head(form))
        if (nm is None):
            return xaire_err("invalid param name")
        else:
            tr = xaire_parse_type(nth(1, form))
            if al_truthy(xaire_err_p(tr)):
                return tr
            else:
                rest = tail(tail(form))
                if (rest is None):
                    return xaire_ok([nm, tail(tr), None])
                elif (tail(rest) is None):
                    f1 = head(rest)
                    if (f1 is None):
                        return xaire_ok([nm, tail(tr), None])
                    else:
                        sfr = xaire_parse_fact(f1)
                        if (not al_truthy(xaire_err_p(sfr))):
                            return xaire_ok([nm, tail(tr), [tail(sfr)]])
                        elif (pairp(f1) and al_truthy(xaire_proper_list_p(f1))):
                            lfr = xaire_parse_facts_loop(f1, None)
                            if al_truthy(xaire_err_p(lfr)):
                                return lfr
                            else:
                                return xaire_ok([nm, tail(tr), tail(lfr)])
                        else:
                            return sfr
                else:
                    fr = xaire_parse_facts_loop(rest, None)
                    if al_truthy(xaire_err_p(fr)):
                        return fr
                    else:
                        return xaire_ok([nm, tail(tr), tail(fr)])
    else:
        return xaire_err("malformed parameter")

# Parses a parameter list into `(name type facts)` triples.
def xaire_parse_params_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    return xaire_parse_map_loop(xaire_parse_param, xs, acc)

# Parses the return type list following `->` in a function signature.
def xaire_parse_rets_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    return xaire_parse_map_loop(xaire_parse_type, xs, acc)

# Checks whether a string uses the `#x...` / `#X...` 64-bit IEEE-754 hex float literal prefix.
def xaire_hex_imm_p(s: str) -> bool:
    n = al_len(s)
    if ((n < 3) or (n > 18)):
        return None
    else:
        return (
            al_bool(al_num_eq(al_at(s, 0), 35)) and
            (al_bool(al_num_eq(al_at(s, 1), 120)) or al_bool(al_num_eq(al_at(s, 1), 88)))
        )

# Advances an index past contiguous ASCII decimal digits for float literal validation.
def xaire_scan_digits(s: str, i: int, n: int) -> int:
    if ((i >= n) or (al_at(s, i) < 48) or (al_at(s, i) > 57)):
        return i
    else:
        return xaire_scan_digits(s, al_wrap((i + 1)), n)

# Validates decimal/scientific float literal syntax so invalid text traps cleanly before calling host `f64`.
def xaire_fl_lit_valid_p(s: str) -> bool:
    n = al_len(s)
    c0 = (al_at(s, 0) if (n > 0) else 0)
    i1 = (1 if (al_num_eq(c0, 45) or al_num_eq(c0, 43)) else 0)
    e1 = xaire_scan_digits(s, i1, n)
    if al_num_eq(e1, i1):
        return None
    else:
        dot = (al_bool((e1 < n)) and al_bool(al_num_eq(al_at(s, e1), 46)))
        e2 = (xaire_scan_digits(s, al_wrap((e1 + 1)), n) if al_truthy(dot) else e1)
        if (al_truthy(dot) and al_num_eq(e2, al_wrap((e1 + 1)))):
            return None
        else:
            e3 = (
                (
                    lambda j:
                        (lambda k: (-1 if al_num_eq(k, j) else k))(xaire_scan_digits(s, j, n))
                )((
                        al_wrap((e2 + 2))
                        if ((al_wrap((e2 + 1)) < n) and
                            (al_num_eq(al_at(s, al_wrap((e2 + 1))), 45) or al_num_eq(al_at(s, al_wrap((e2 + 1))), 43)))
                        else al_wrap((e2 + 1))
                    ))
                if ((e2 < n) and (al_num_eq(al_at(s, e2), 101) or al_num_eq(al_at(s, e2), 69)))
                else e2
            )
            return al_bool(al_num_eq(e3, n))

# Parses a float token string supporting `#x` IEEE-754 bit patterns, +/-inf, nan, and validated decimal literals.
def xaire_parse_f64_str(s: str):
    low = string_downcase(s)
    if al_truthy(xaire_hex_imm_p(s)):
        u = xaire_parse_hex(al_sub(s, 2, al_len(s)))
        if (u is None):
            return None
        else:
            return xaire_bits_to_f64(u)
    elif (al_equal(low, "inf") or al_equal(low, "+inf")):
        return xaire_f64_inf()
    elif al_equal(low, "-inf"):
        return xaire_f64_ninf()
    elif al_equal(low, "nan"):
        return xaire_f64_nan()
    elif al_truthy(xaire_fl_lit_valid_p(s)):
        return f64(s)
    else:
        return None

# Parses the argument of an `(f ...)` immediate float operand into an `imm-f` AST node.
def xaire_parse_f_operand(v: Any) -> XaaeParseRes:
    if f64p(v):
        return xaire_ok([sym("imm-f"), v])
    elif numberp(v):
        return xaire_ok([sym("imm-f"), f64(v)])
    elif (symbolp(v) or stringp(v)):
        s = (symbol_to_string(v) if symbolp(v) else v)
        fv = xaire_parse_f64_str(s)
        if f64p(fv):
            return xaire_ok([sym("imm-f"), fv])
        else:
            return xaire_err(("invalid float literal " + s))
    else:
        return xaire_err("invalid (f ...) operand")

# Parses a non-block AIR operand: variable, literal, or tagged form (quote, i, f, sym, str, data, type, kind, fact, vec).
def xaire_parse_simple_op(form: Any) -> XaaeParseRes:
    if (form is None):
        return xaire_ok([sym("imm-nil")])
    elif al_equal(form, True):
        return xaire_ok([sym("imm-t")])
    elif symbolp(form):
        s = symbol_to_string(form)
        if (al_len(s) > 0):
            return xaire_ok([sym("var"), s])
        else:
            return xaire_err("empty var name")
    elif numberp(form):
        return xaire_ok([sym("imm-i"), form])
    elif f64p(form):
        return xaire_ok([sym("imm-f"), form])
    elif stringp(form):
        return xaire_ok([sym("imm-str"), form])
    elif (pairp(form) and al_truthy(xaire_proper_list_p(form))):
        hd = xaire_ident_str(head(form))
        n = xaire_list_len(form)
        if (al_equal(hd, "quote") and al_num_eq(n, 2)):
            return xaire_ok([sym("imm-quote"), nth(1, form)])
        elif (al_equal(hd, "i") and al_num_eq(n, 2) and numberp(nth(1, form))):
            return xaire_ok([sym("imm-i"), nth(1, form)])
        elif (al_equal(hd, "f") and al_num_eq(n, 2)):
            return xaire_parse_f_operand(nth(1, form))
        elif (al_equal(hd, "sym") and al_num_eq(n, 2)):
            v = nth(1, form)
            if symbolp(v):
                return xaire_ok([sym("imm-sym"), symbol_to_string(v)])
            elif stringp(v):
                return xaire_ok([sym("imm-sym"), string_downcase(v)])
            else:
                return xaire_err("invalid (sym ...)")
        elif (al_equal(hd, "str") and al_num_eq(n, 2) and stringp(nth(1, form))):
            return xaire_ok([sym("imm-str"), nth(1, form)])
        elif (al_equal(hd, "data") and al_num_eq(n, 2)):
            lbl = xaire_ident_str(nth(1, form))
            if (lbl is None):
                return xaire_err("invalid (data ...)")
            else:
                return xaire_ok([sym("imm-data"), lbl])
        elif (al_equal(hd, "type") and al_num_eq(n, 2)):
            tr = xaire_parse_type(nth(1, form))
            if al_truthy(xaire_err_p(tr)):
                return tr
            else:
                return xaire_ok([sym("imm-type"), tail(tr)])
        elif (al_equal(hd, "kind") and al_num_eq(n, 2)):
            k = xaire_ident_str(nth(1, form))
            if al_truthy(xaire_guard_kind_p(k)):
                return xaire_ok([sym("imm-kind"), k])
            else:
                return xaire_err("unknown kind")
        elif (al_equal(hd, "fact") and al_num_eq(n, 2)):
            fr = xaire_parse_fact(nth(1, form))
            if al_truthy(xaire_err_p(fr)):
                return fr
            else:
                return xaire_ok([sym("imm-fact"), tail(fr)])
        elif (al_equal(hd, "v") or al_equal(hd, "vec")):
            tr = xaire_parse_type(form)
            if al_truthy(xaire_err_p(tr)):
                return tr
            else:
                return xaire_ok([sym("imm-type"), tail(tr)])
        else:
            return xaire_err("malformed operand form")
    else:
        return xaire_err("malformed operand")

# Parses the edge-argument operand list of a block target reference.
def xaire_parse_blk_ref_args(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    return xaire_parse_map_loop(xaire_parse_simple_op, xs, acc)

# Parses a block target reference `bname` or `(bname arg...)` into a `blk-ref` AST node.
def xaire_parse_blk_ref(form: Any) -> XaaeParseRes:
    if (symbolp(form) or stringp(form)):
        bn = xaire_ident_str(form)
        if (bn is None):
            return xaire_err("empty block ref")
        else:
            return xaire_ok([sym("blk-ref"), bn, None])
    elif (pairp(form) and al_truthy(xaire_proper_list_p(form))):
        bn = xaire_ident_str(head(form))
        if (bn is None):
            return xaire_err("empty block ref")
        else:
            ar = xaire_parse_blk_ref_args(tail(form), None)
            if al_truthy(xaire_err_p(ar)):
                return ar
            else:
                return xaire_ok([sym("blk-ref"), bn, tail(ar)])
    else:
        return xaire_err("malformed block ref")

# Parse `(blk name ...)` specially; avoid walking other operand lists twice.
def xaire_parse_operand(form: Any) -> XaaeParseRes:
    if (pairp(form) and
        pairp(tail(form)) and
        al_equal(xaire_ident_str(head(form)), "blk") and
        al_truthy(xaire_proper_list_p(tail(form)))):
        return xaire_parse_blk_ref(tail(form))
    else:
        return xaire_parse_simple_op(form)

# Tail-recursively parses a sequence of general AIR operands.
def xaire_parse_op_list(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    return xaire_parse_map_loop(xaire_parse_operand, xs, acc)

# Identifies memory, atomic, and SIMD load/store ops that accept an optional leading type operand.
def xaire_op_takes_type0_p(op: str) -> bool:
    return (
        al_equal(op, "l.load") or
        (
            al_equal(op, "l.load.imm") or
            (
                al_equal(op, "l.load.vol") or
                (
                    al_equal(op, "l.store") or
                    (
                        al_equal(op, "l.loadx") or
                        (
                            al_equal(op, "l.storex") or
                            (
                                al_equal(op, "l.load.acq") or
                                (
                                    al_equal(op, "l.load.sc") or
                                    (
                                        al_equal(op, "l.store.rel") or
                                        (
                                            al_equal(op, "l.store.sc") or
                                            (
                                                al_equal(op, "l.cas") or
                                                (
                                                    al_equal(op, "l.xchg") or
                                                    (al_equal(op, "l.xadd") or (al_equal(op, "v.load") or al_equal(op, "v.store")))
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Identifies call, closure, CPU, syscall, symbol-address, and trap ops whose first operand is a bare symbol name.
def xaire_op_takes_sym0_p(op: str) -> bool:
    return (
        al_equal(op, "call") or
        (
            al_equal(op, "call.u") or
            (
                al_equal(op, "call.rt") or
                (
                    al_equal(op, "call.ext") or
                    (
                        al_equal(op, "call.ext.raw") or
                        (
                            al_equal(op, "tailcall") or
                            (
                                al_equal(op, "tailcall.u") or
                                (
                                    al_equal(op, "tailcall.rt") or
                                    (
                                        al_equal(op, "h.clo.new") or
                                        (
                                            al_equal(op, "l.cpu.has") or
                                            (al_equal(op, "l.sys") or (al_equal(op, "l.sym.addr") or al_equal(op, "trap")))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Tests whether a raw S-expression form is an explicit `(type ...)` wrapper or valid bare AIR type.
def xaire_type_form_p(x: Any) -> bool:
    return al_or(
        (
            (al_equal(xaire_ident_str(head(x)), "type") if al_truthy(xaire_proper_list_p(x)) else None)
            if pairp(x)
            else None
        ),
        lambda: al_bool((not al_truthy(xaire_err_p(xaire_parse_type(x)))))
    )

# Parses a leading type operand (explicit `(type T)` or bare `T`) into an `imm-type` node.
def xaire_parse_type_arg0(a0: Any) -> XaaeParseRes:
    if (pairp(a0) and
        al_truthy(xaire_proper_list_p(a0)) and
        al_equal(xaire_ident_str(head(a0)), "type")):
        return xaire_parse_simple_op(a0)
    else:
        tr = xaire_parse_type(a0)
        if al_truthy(xaire_err_p(tr)):
            return tr
        else:
            return xaire_ok([sym("imm-type"), tail(tr)])

# Parses a leading bare symbol or string name as an `imm-sym` node, falling back to general operand parsing.
def xaire_parse_sym_arg0(a0: Any) -> XaaeParseRes:
    if (symbolp(a0) and (not al_equal(a0, True))):
        s = symbol_to_string(a0)
        if (al_len(s) > 0):
            return xaire_ok([sym("imm-sym"), s])
        else:
            return xaire_err("empty sym arg0")
    elif stringp(a0):
        if (al_len(a0) > 0):
            return xaire_ok([sym("imm-sym"), a0])
        else:
            return xaire_err("empty str arg0")
    else:
        return xaire_parse_operand(a0)

# Parses the kind operand of `h.is` / `h.check` (bare kind or `(kind K)`), including `fix`, `nil`, `number`, and `list`.
def xaire_parse_kind_arg0(a0: Any) -> XaaeParseRes:
    if (pairp(a0) and
        al_truthy(xaire_proper_list_p(a0)) and
        al_equal(xaire_ident_str(head(a0)), "kind")):
        return xaire_parse_simple_op(a0)
    else:
        k = xaire_ident_str(a0)
        if al_truthy(xaire_guard_kind_p(k)):
            return xaire_ok([sym("imm-kind"), k])
        else:
            return xaire_err("unknown kind")

# Parses the fact operand of `h.refine` (bare fact or `(fact F)`) into an `imm-fact` node.
def xaire_parse_fact_arg(a1: Any) -> XaaeParseRes:
    if (pairp(a1) and
        al_truthy(xaire_proper_list_p(a1)) and
        al_equal(xaire_ident_str(head(a1)), "fact")):
        return xaire_parse_simple_op(a1)
    else:
        fr = xaire_parse_fact(a1)
        if al_truthy(xaire_err_p(fr)):
            return fr
        else:
            return xaire_ok([sym("imm-fact"), tail(fr)])

# Parses a `switch` / `h.case` dispatch key (nil, t, int, symbol, string, or tagged `(i|sym|str ...)`).
def xaire_parse_sw_key(k: Any) -> XaaeParseRes:
    if (k is None):
        return xaire_ok([sym("k-nil")])
    elif al_eq(k, True):
        return xaire_ok([sym("k-t")])
    elif numberp(k):
        return xaire_ok([sym("k-int"), k])
    elif symbolp(k):
        return xaire_ok([sym("k-sym"), symbol_to_string(k)])
    elif stringp(k):
        return xaire_ok([sym("k-str"), k])
    elif (pairp(k) and al_truthy(xaire_proper_list_p(k)) and al_num_eq(xaire_list_len(k), 2)):
        hd = xaire_ident_str(head(k))
        if (al_equal(hd, "i") and numberp(nth(1, k))):
            return xaire_ok([sym("k-int"), nth(1, k)])
        elif al_equal(hd, "sym"):
            s = xaire_ident_str(nth(1, k))
            if stringp(s):
                return xaire_ok([sym("k-sym"), s])
            else:
                return xaire_err("invalid switch key")
        elif (al_equal(hd, "str") and stringp(nth(1, k))):
            return xaire_ok([sym("k-str"), nth(1, k)])
        else:
            return xaire_err("invalid switch key")
    else:
        return xaire_err("invalid switch key")

# Distinguishes a single tagged switch key `(i|sym|str V)` from a grouped list of multiple keys sharing one arm.
def xaire_sw_key_tag_list_p(k: Any) -> bool:
    return (
        (
            (
                (
                    lambda hd:
                        (al_equal(hd, "i") or (al_equal(hd, "sym") or al_equal(hd, "str")))
                )(xaire_ident_str(head(k)))
                if al_num_eq(xaire_list_len(k), 2)
                else None
            )
            if al_truthy(xaire_proper_list_p(k))
            else None
        )
        if pairp(k)
        else None
    )

# Expands a multi-key arm `((k1 k2 ...) target)` into individual `sw-arm` nodes targeting the same block.
def xaire_parse_sw_key_group(ks: XaaeAnyList, bref: Any, acc: XaaeAnyList) -> XaaeParseRes:
    if (ks is None):
        return xaire_ok(reverse(acc))
    else:
        kr = xaire_parse_sw_key(head(ks))
        if al_truthy(xaire_err_p(kr)):
            return kr
        else:
            return xaire_parse_sw_key_group(tail(ks), bref, cons([sym("sw-arm"), tail(kr), bref], acc))

# Parses a single `(key-or-keys target)` arm of a `switch` or `h.case` dispatch.
def xaire_parse_sw_arm(arm: Any) -> XaaeParseRes:
    if (not (pairp(arm) and al_truthy(xaire_proper_list_p(arm)) and al_num_eq(xaire_list_len(arm), 2))):
        return xaire_err("malformed switch arm")
    else:
        kform = head(arm)
        br = xaire_parse_blk_ref(nth(1, arm))
        if al_truthy(xaire_err_p(br)):
            return br
        elif (pairp(kform) and
            al_truthy(xaire_proper_list_p(kform)) and
            (not al_truthy(xaire_sw_key_tag_list_p(kform)))):
            return xaire_parse_sw_key_group(kform, tail(br), None)
        else:
            kr = xaire_parse_sw_key(kform)
            if al_truthy(xaire_err_p(kr)):
                return kr
            else:
                return xaire_ok([[sym("sw-arm"), tail(kr), tail(br)]])

# Parses switch arms in order and accumulates their flattened keys in reverse for a single final reversal.
def xaire_parse_sw_arms(xs: XaaeAnyList, rev_arms: XaaeAnyList) -> XaaeParseRes:
    if (xs is None):
        return xaire_ok(reverse(rev_arms))
    else:
        ar = xaire_parse_sw_arm(head(xs))
        if al_truthy(xaire_err_p(ar)):
            return ar
        else:
            return xaire_parse_sw_arms(tail(xs), xaire_rev_append(tail(ar), rev_arms))

# Checks whether every element of a list has the 2-element shape of a switch arm.
def xaire_all_sw_arms_p(xs: XaaeAnyList) -> bool:
    return xaire_list_every((lambda x: (
        (al_bool(al_num_eq(xaire_list_len(x), 2)) if al_truthy(xaire_proper_list_p(x)) else None)
        if pairp(x)
        else None
    )), xs)

# Detects grouped `((k1 b1) (k2 b2) ...)` switch-arm syntax without misclassifying a tagged `(i|sym|str ...)` operand.
def xaire_grouped_sw_arms_p(r1: Any) -> bool:
    if (r1 is None):
        return True
    elif (pairp(r1) and al_truthy(xaire_proper_list_p(r1)) and al_truthy(xaire_all_sw_arms_p(r1))):
        a0 = head(r1)
        hd = xaire_ident_str(head(a0))
        return (
            (
                al_bool((not al_equal(hd, "i"))) and
                (al_bool((not al_equal(hd, "sym"))) and al_bool((not al_equal(hd, "str"))))
            ) or
            pairp(nth(1, a0))
        )
    else:
        return None

# Recognizes a `(default target)` clause in `switch` and `h.case`.
def xaire_default_clause_p(x: Any) -> bool:
    return (
        (
            (al_bool(al_num_eq(xaire_list_len(x), 2)) and al_equal(xaire_ident_str(head(x)), "default"))
            if al_truthy(xaire_proper_list_p(x))
            else None
        )
        if pairp(x)
        else None
    )

# Recognizes head tags of structured operands (i, f, sym, str, data, type, kind, fact, blk) to disambiguate flat `h.case` arms.
def xaire_op_tag_hd_p(hd: Any) -> bool:
    return (
        al_equal(hd, "i") or
        (
            al_equal(hd, "f") or
            (
                al_equal(hd, "sym") or
                (
                    al_equal(hd, "str") or
                    (
                        al_equal(hd, "data") or
                        (
                            al_equal(hd, "type") or
                            (al_equal(hd, "kind") or (al_equal(hd, "fact") or al_equal(hd, "blk")))
                        )
                    )
                )
            )
        )
    )

# Parses ungrouped `h.case` tail entries supporting `(default ...)`, `(key target)` arms, and bare trailing default targets.
def xaire_parse_hcase_flat(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    if (xs is None):
        return xaire_ok(acc)
    else:
        x = head(xs)
        rem = tail(xs)
        if (pairp(x) and al_truthy(xaire_proper_list_p(x)) and al_num_eq(xaire_list_len(x), 2)):
            hd = xaire_ident_str(head(x))
            x1 = nth(1, x)
            if al_equal(hd, "default"):
                dr = xaire_parse_blk_ref(x1)
                if al_truthy(xaire_err_p(dr)):
                    return dr
                else:
                    return xaire_parse_hcase_flat(rem, xaire_append(acc, [tail(dr)]))
            elif (al_truthy(xaire_op_tag_hd_p(hd)) and (not pairp(x1))):
                or1 = xaire_parse_operand(x)
                if al_truthy(xaire_err_p(or1)):
                    return or1
                else:
                    return xaire_parse_hcase_flat(rem, xaire_append(acc, [tail(or1)]))
            else:
                ar = xaire_parse_sw_arm(x)
                if al_truthy(xaire_err_p(ar)):
                    return ar
                else:
                    return xaire_parse_hcase_flat(rem, xaire_append(acc, tail(ar)))
        elif ((rem is None) and (symbolp(x) or stringp(x))):
            dr = xaire_parse_blk_ref(x)
            if al_truthy(xaire_err_p(dr)):
                return dr
            else:
                return xaire_parse_hcase_flat(rem, xaire_append(acc, [tail(dr)]))
        else:
            or1 = xaire_parse_operand(x)
            if al_truthy(xaire_err_p(or1)):
                return or1
            else:
                return xaire_parse_hcase_flat(rem, xaire_append(acc, [tail(or1)]))

# Parses the arm list and optional `(default ...)` clause of an `h.case` instruction or terminator.
def xaire_parse_hcase_tail(rest: XaaeAnyList) -> XaaeParseRes:
    if (rest is None):
        return xaire_ok(None)
    else:
        r1 = head(rest)
        tail_2 = tail(rest)
        if (al_truthy(xaire_grouped_sw_arms_p(r1)) and
            ((tail_2 is None) or al_truthy(xaire_default_clause_p(head(tail_2))))):
            ar = xaire_parse_sw_arms(r1, None)
            if al_truthy(xaire_err_p(ar)):
                return ar
            elif (tail_2 is None):
                return xaire_ok(tail(ar))
            else:
                dr = xaire_parse_blk_ref(nth(1, head(tail_2)))
                rr = xaire_parse_op_list(tail(tail_2), None)
                if al_truthy(xaire_err_p(dr)):
                    return dr
                elif al_truthy(xaire_err_p(rr)):
                    return rr
                else:
                    return xaire_ok(xaire_append(tail(ar), cons(tail(dr), tail(rr))))
        else:
            return xaire_parse_hcase_flat(rest, None)

# Parses a leading type operand followed by ordinary operands for typed AIR-L instructions.
def xaire_parse_typed0_rest(a0: Any, rest: XaaeAnyList) -> XaaeParseRes:
    r0 = xaire_parse_type_arg0(a0)
    if al_truthy(xaire_err_p(r0)):
        return r0
    else:
        rr = xaire_parse_op_list(rest, None)
        if al_truthy(xaire_err_p(rr)):
            return rr
        else:
            return xaire_ok(cons(tail(r0), tail(rr)))

# Parses a leading symbol operand followed by ordinary operands for named-target instructions.
def xaire_parse_sym0_rest(a0: Any, rest: XaaeAnyList) -> XaaeParseRes:
    r0 = xaire_parse_sym_arg0(a0)
    if al_truthy(xaire_err_p(r0)):
        return r0
    else:
        rr = xaire_parse_op_list(rest, None)
        if al_truthy(xaire_err_p(rr)):
            return rr
        else:
            return xaire_ok(cons(tail(r0), tail(rr)))

# Dispatches op-specific argument parsing rules (types, symbols, kinds, facts, TC slots, predicates, and `h.case`).
def xaire_parse_op_args(op: str, raw_args: XaaeAnyList) -> XaaeParseRes:
    if (raw_args is None):
        return xaire_ok(None)
    else:
        a0 = head(raw_args)
        rest = tail(raw_args)
        n = xaire_list_len(raw_args)
        if al_truthy(xaire_op_takes_type0_p(op)):
            if al_truthy(xaire_type_form_p(a0)):
                return xaire_parse_typed0_rest(a0, rest)
            else:
                return xaire_parse_op_list(raw_args, None)
        elif (al_equal(op, "l.tc.load") or al_equal(op, "l.tc.store")):
            if (((al_equal(op, "l.tc.load") and (n >= 2)) or (al_equal(op, "l.tc.store") and (n >= 3))) and
                al_truthy(xaire_type_form_p(a0))):
                r0 = xaire_parse_type_arg0(a0)
                r1 = xaire_parse_sym_arg0(head(rest))
                rr = xaire_parse_op_list(tail(rest), None)
                if al_truthy(xaire_err_p(r0)):
                    return r0
                elif al_truthy(xaire_err_p(r1)):
                    return r1
                elif al_truthy(xaire_err_p(rr)):
                    return rr
                else:
                    return xaire_ok(cons(tail(r0), cons(tail(r1), tail(rr))))
            else:
                return xaire_parse_sym0_rest(a0, rest)
        elif (al_equal(op, "l.store.wb") and al_num_eq(n, 4) and al_truthy(xaire_type_form_p(a0))):
            return xaire_parse_typed0_rest(a0, rest)
        elif ((al_equal(op, "l.zext") or
                al_equal(op, "l.sext") or
                al_equal(op, "l.trunc") or
                al_equal(op, "l.bitcast") or
                al_equal(op, "v.broadcast") or
                al_equal(op, "v.movemask") or
                al_equal(op, "v.widen")) and
            al_num_eq(n, 2) and
            al_truthy(xaire_type_form_p(a0))):
            return xaire_parse_typed0_rest(a0, rest)
        elif (al_equal(op, "v.extract") and al_num_eq(n, 3) and al_truthy(xaire_type_form_p(a0))):
            return xaire_parse_typed0_rest(a0, rest)
        elif al_truthy(xaire_op_takes_sym0_p(op)):
            return xaire_parse_sym0_rest(a0, rest)
        elif (al_equal(op, "h.is") or al_equal(op, "h.check")):
            r0 = xaire_parse_kind_arg0(a0)
            rr = xaire_parse_op_list(rest, None)
            if al_truthy(xaire_err_p(r0)):
                return r0
            elif al_truthy(xaire_err_p(rr)):
                return rr
            else:
                return xaire_ok(cons(tail(r0), tail(rr)))
        elif (al_equal(op, "h.refine") and al_num_eq(n, 2)):
            r0 = xaire_parse_operand(a0)
            r1 = xaire_parse_fact_arg(nth(1, raw_args))
            if al_truthy(xaire_err_p(r0)):
                return r0
            elif al_truthy(xaire_err_p(r1)):
                return r1
            else:
                return xaire_ok([tail(r0), tail(r1)])
        elif (al_equal(op, "h.catch.enter") and al_num_eq(n, 1)):
            br1 = (
                xaire_parse_blk_ref(tail(a0))
                if (pairp(a0) and
                    al_truthy(xaire_proper_list_p(a0)) and
                    al_equal(xaire_ident_str(head(a0)), "blk"))
                else xaire_parse_blk_ref(a0)
            )
            if al_truthy(xaire_err_p(br1)):
                return br1
            else:
                return xaire_ok([tail(br1)])
        elif (al_equal(op, "l.fcmp") and
            al_num_eq(n, 3) and
            (symbolp(a0) or
                stringp(a0) or
                (pairp(a0) and
                    al_truthy(xaire_proper_list_p(a0)) and
                    al_equal(xaire_ident_str(head(a0)), "sym")))):
            return xaire_parse_sym0_rest(a0, rest)
        elif (al_equal(op, "v.reduce") and
            (al_num_eq(n, 2) or al_num_eq(n, 3)) and
            (symbolp(a0) or
                stringp(a0) or
                (pairp(a0) and
                    al_truthy(xaire_proper_list_p(a0)) and
                    al_equal(xaire_ident_str(head(a0)), "sym")))):
            return xaire_parse_sym0_rest(a0, rest)
        elif (al_equal(op, "l.fence") and al_num_eq(n, 1) and symbolp(a0)):
            return xaire_ok([[sym("imm-sym"), symbol_to_string(a0)]])
        elif (al_equal(op, "h.struct.new") or (al_equal(op, "h.struct.get") and al_num_eq(n, 3))):
            k0 = xaire_ident_str(a0)
            if (stringp(k0) and (not (xaire_kind_info(k0) is None))):
                rr = xaire_parse_op_list(rest, None)
                if al_truthy(xaire_err_p(rr)):
                    return rr
                else:
                    return xaire_ok(cons([sym("imm-kind"), k0], tail(rr)))
            else:
                return xaire_parse_op_list(raw_args, None)
        elif al_equal(op, "h.case"):
            r0 = xaire_parse_operand(a0)
            rr = xaire_parse_hcase_tail(rest)
            if al_truthy(xaire_err_p(r0)):
                return r0
            elif al_truthy(xaire_err_p(rr)):
                return rr
            else:
                return xaire_ok(cons(tail(r0), tail(rr)))
        else:
            return xaire_parse_op_list(raw_args, None)

# Identifies trailing instruction metadata clauses: `facts`, `src`, `ord`, `reuse`, `cap`, `eff`, `attr`.
def xaire_clause_head_p(x: Any) -> bool:
    if (pairp(x) and al_truthy(xaire_proper_list_p(x))):
        hd = xaire_ident_str(head(x))
        return (
            al_equal(hd, "facts") or
            (
                al_equal(hd, "src") or
                (
                    al_equal(hd, "ord") or
                    (
                        al_equal(hd, "reuse") or
                        (al_equal(hd, "cap") or (al_equal(hd, "eff") or al_equal(hd, "attr")))
                    )
                )
            )
        )
    else:
        return None

# Peels recognized trailing metadata clauses off a reversed argument list, preserving operand order.
def xaire_split_tail_clauses(rev_xs: XaaeAnyList, clauses: XaaeAnyList) -> tuple[XaaeAnyList, XaaeAnyList]:
    if (pairp(rev_xs) and al_truthy(xaire_clause_head_p(head(rev_xs)))):
        return xaire_split_tail_clauses(tail(rev_xs), cons(head(rev_xs), clauses))
    else:
        return cons(reverse(rev_xs), clauses)

# Parses trailing metadata clauses into `(facts src attrs)` for instructions and terminators.
def xaire_parse_clauses(xs: XaaeAnyList, facts: XaaeAnyList, src: Any, attrs: XaaeAnyList) -> XaaeParseRes:
    if (xs is None):
        return xaire_ok([facts, src, reverse(attrs)])
    else:
        cl = head(xs)
        if (not (pairp(cl) and al_truthy(xaire_proper_list_p(cl)))):
            return xaire_err("malformed trailing clause")
        else:
            hd = xaire_ident_str(head(cl))
            if al_equal(hd, "facts"):
                fr = xaire_parse_facts_loop(tail(cl), None)
                if al_truthy(xaire_err_p(fr)):
                    return fr
                else:
                    return xaire_parse_clauses(tail(xs), xaire_append(facts, tail(fr)), src, attrs)
            elif al_equal(hd, "src"):
                return xaire_parse_clauses(tail(xs), facts, nth(1, cl), attrs)
            elif al_equal(hd, "ord"):
                return xaire_parse_clauses(tail(xs), facts, src, cons(["ord", xaire_ident_str(nth(1, cl))], attrs))
            elif al_equal(hd, "reuse"):
                rv = (nth(1, cl) if al_num_eq(xaire_list_len(cl), 2) else True)
                return xaire_parse_clauses(tail(xs), facts, src, cons(["reuse", al_bool((not (rv is None)))], attrs))
            elif al_equal(hd, "attr"):
                return xaire_parse_clauses(tail(xs), facts, src, cons([xaire_ident_str(nth(1, cl)), nth(2, cl)], attrs))
            else:
                return xaire_parse_clauses(tail(xs), facts, src, attrs)

# Parses one SSA destination binding as `name` (default val) or `(name type)`.
def xaire_parse_dst_spec(spec: Any) -> XaaeParseRes:
    if (symbolp(spec) or stringp(spec)):
        nm = xaire_val_ident_str(spec)
        if (nm is None):
            return xaire_err("invalid dst name")
        else:
            return xaire_ok([nm, "val"])
    elif (pairp(spec) and al_truthy(xaire_proper_list_p(spec)) and al_num_eq(xaire_list_len(spec), 2)):
        nm = xaire_val_ident_str(head(spec))
        tr = xaire_parse_type(nth(1, spec))
        if (nm is None):
            return xaire_err("invalid dst name")
        elif al_truthy(xaire_err_p(tr)):
            return tr
        else:
            return xaire_ok([nm, tail(tr)])
    else:
        return xaire_err("malformed dst spec")

# Parses a list of SSA destination specifications for multi-result instructions.
def xaire_parse_dsts_loop(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    return xaire_parse_map_loop(xaire_parse_dst_spec, xs, acc)

# Disambiguates a single typed destination `(x i64)` from a 2-destination list `(x y)` where `y` is not a type.
def xaire_single_typed_dst_p(dst_form: Any) -> bool:
    return (
        (
            (
                al_bool(al_num_eq(xaire_list_len(dst_form), 2)) and
                (
                    al_bool((not (xaire_val_ident_str(head(dst_form)) is None))) and
                    al_bool((not al_truthy(xaire_err_p(xaire_parse_type(nth(1, dst_form))))))
                )
            )
            if al_truthy(xaire_proper_list_p(dst_form))
            else None
        )
        if pairp(dst_form)
        else None
    )

# Parses the LHS destination specification of `(= dsts (op ...))` (empty, single bare/typed, or multi-result list).
def xaire_parse_dsts(dst_form: Any) -> XaaeParseRes:
    if (dst_form is None):
        return xaire_ok(None)
    elif symbolp(dst_form):
        nm = xaire_val_ident_str(dst_form)
        if (nm is None):
            return xaire_err("invalid dst")
        else:
            return xaire_ok([[nm, "val"]])
    elif al_truthy(xaire_single_typed_dst_p(dst_form)):
        tr = xaire_parse_type(nth(1, dst_form))
        return xaire_ok([[xaire_val_ident_str(head(dst_form)), tail(tr)]])
    elif (pairp(dst_form) and al_truthy(xaire_proper_list_p(dst_form))):
        return xaire_parse_dsts_loop(dst_form, None)
    else:
        return xaire_err("malformed dst list")

# Cache the opcode for case dispatch while retaining the spelling for traps and sub-operations.
# local
def xaire_inst_tag(head_2, op: str | None):
    if symbolp(head_2):
        return head_2
    elif (op is None):
        return None
    else:
        tag = string_to_symbol(op)
        if al_equal(str(tag), op):
            return tag
        else:
            return None

# Parses a non-terminator AIR instruction (`(= dsts (op ...))` or void `(op ...)`) with trailing clauses.
def xaire_parse_inst(form: Any) -> XaaeParseRes:
    if (not (pairp(form) and al_truthy(xaire_proper_list_p(form)))):
        return xaire_err("malformed instruction")
    else:
        hd = xaire_ident_str(head(form))
        if al_equal(hd, "="):
            if (xaire_list_len(form) < 3):
                return xaire_err("(= dst (op ...)) requires dst and op")
            else:
                dr = xaire_parse_dsts(nth(1, form))
                opform = nth(2, form)
                clauses = tail(tail(tail(form)))
                if al_truthy(xaire_err_p(dr)):
                    return dr
                elif (not (pairp(opform) and al_truthy(xaire_proper_list_p(opform)))):
                    return xaire_err("expected (op ...) in =")
                else:
                    op = xaire_ident_str(head(opform))
                    ar = (xaire_err("empty op") if (op is None) else xaire_parse_op_args(op, tail(opform)))
                    cr = xaire_parse_clauses(clauses, None, None, None)
                    if al_truthy(xaire_err_p(ar)):
                        return ar
                    elif al_truthy(xaire_err_p(cr)):
                        return cr
                    else:
                        ci = tail(cr)
                        return xaire_ok([xaire_inst_tag(head(opform), op), tail(dr), op, tail(ar), nth(0, ci), nth(1, ci), nth(2, ci)])
        else:
            split = xaire_split_tail_clauses(reverse(tail(form)), None)
            raw_args = head(split)
            clauses = tail(split)
            ar = (xaire_err("empty op") if (hd is None) else xaire_parse_op_args(hd, raw_args))
            cr = xaire_parse_clauses(clauses, None, None, None)
            if al_truthy(xaire_err_p(ar)):
                return ar
            elif al_truthy(xaire_err_p(cr)):
                return cr
            else:
                ci = tail(cr)
                return xaire_ok([xaire_inst_tag(head(form), hd), None, hd, tail(ar), nth(0, ci), nth(1, ci), nth(2, ci)])

# Splits flat ungrouped `switch` arms from the mandatory `(default target)` clause.
def xaire_split_switch_flat(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    if (xs is None):
        return xaire_err("switch missing (default ...)")
    elif al_truthy(xaire_default_clause_p(head(xs))):
        return xaire_ok([reverse(acc), head(xs), tail(xs)])
    else:
        return xaire_split_switch_flat(tail(xs), cons(head(xs), acc))

# Parses a block terminator (`br`, `jump`, `switch`, `ret`, `tailcall*`, `h.catch-ret`, `trap`, `h.case`, `unreachable`).
def xaire_parse_term(form: Any) -> XaaeParseRes:
    if (not (pairp(form) and al_truthy(xaire_proper_list_p(form)))):
        return xaire_err("malformed terminator")
    else:
        op = xaire_ident_str(head(form))
        if (op is None):
            return xaire_err("empty terminator op")
        elif al_equal(op, "br"):
            raw = tail(form)
            if (xaire_list_len(raw) < 3):
                return xaire_err("br requires cond and 2 targets")
            else:
                cnd = xaire_parse_operand(nth(0, raw))
                b1 = xaire_parse_blk_ref(nth(1, raw))
                b2 = xaire_parse_blk_ref(nth(2, raw))
                cr = xaire_parse_clauses(tail(tail(tail(raw))), None, None, None)
                if al_truthy(xaire_err_p(cnd)):
                    return cnd
                elif al_truthy(xaire_err_p(b1)):
                    return b1
                elif al_truthy(xaire_err_p(b2)):
                    return b2
                elif al_truthy(xaire_err_p(cr)):
                    return cr
                else:
                    return xaire_ok([xaire_inst_tag(head(form), op), op, [tail(cnd), tail(b1), tail(b2)]])
        elif al_equal(op, "jump"):
            raw = tail(form)
            if (raw is None):
                return xaire_err("jump requires target")
            else:
                split = xaire_split_tail_clauses(reverse(tail(raw)), None)
                ra = cons(head(raw), head(split))
                cr = xaire_parse_clauses(tail(split), None, None, None)
                br1 = (
                    xaire_parse_blk_ref(head(ra))
                    if (al_num_eq(xaire_list_len(ra), 1) and pairp(head(ra)))
                    else (
                        lambda bn, ar:
                            (xaire_err("invalid jump target") if (bn is None) else (ar if al_truthy(xaire_err_p(ar)) else xaire_ok([sym("blk-ref"), bn, tail(ar)])))
                    )(xaire_ident_str(head(ra)), xaire_parse_blk_ref_args(tail(ra), None))
                )
                if al_truthy(xaire_err_p(br1)):
                    return br1
                elif al_truthy(xaire_err_p(cr)):
                    return cr
                else:
                    return xaire_ok([xaire_inst_tag(head(form), op), op, [tail(br1)], nth(2, tail(cr))])
        elif al_equal(op, "switch"):
            raw = tail(form)
            if (xaire_list_len(raw) < 2):
                return xaire_err("switch requires value, arms, default")
            else:
                vr = xaire_parse_operand(head(raw))
                rest = tail(raw)
                if al_truthy(xaire_err_p(vr)):
                    return vr
                else:
                    r1 = head(rest)
                    if (al_truthy(xaire_grouped_sw_arms_p(r1)) and
                        (xaire_list_len(rest) >= 2) and
                        al_truthy(xaire_default_clause_p(nth(1, rest)))):
                        ar = xaire_parse_sw_arms(r1, None)
                        dr = xaire_parse_blk_ref(nth(1, nth(1, rest)))
                        if al_truthy(xaire_err_p(ar)):
                            return ar
                        elif al_truthy(xaire_err_p(dr)):
                            return dr
                        else:
                            return xaire_ok([xaire_inst_tag(head(form), op), op, cons(tail(vr), xaire_append(tail(ar), [tail(dr)]))])
                    else:
                        sr = xaire_split_switch_flat(rest, None)
                        if al_truthy(xaire_err_p(sr)):
                            return sr
                        else:
                            si = tail(sr)
                            ar = xaire_parse_sw_arms(nth(0, si), None)
                            dr = xaire_parse_blk_ref(nth(1, nth(1, si)))
                            if al_truthy(xaire_err_p(ar)):
                                return ar
                            elif al_truthy(xaire_err_p(dr)):
                                return dr
                            else:
                                return xaire_ok([xaire_inst_tag(head(form), op), op, cons(tail(vr), xaire_append(tail(ar), [tail(dr)]))])
        else:
            split = xaire_split_tail_clauses(reverse(tail(form)), None)
            ar = xaire_parse_op_args(op, head(split))
            cr = xaire_parse_clauses(tail(split), None, None, None)
            if al_truthy(xaire_err_p(ar)):
                return ar
            elif al_truthy(xaire_err_p(cr)):
                return cr
            else:
                return xaire_ok([xaire_inst_tag(head(form), op), op, tail(ar), nth(2, tail(cr))])

# Parses a block's instruction sequence and final terminator, rejecting empty blocks without a terminator.
def xaire_parse_blk_body(xs: XaaeAnyList, acc: XaaeAnyList) -> XaaeParseRes:
    if (xs is None):
        return xaire_err("block missing terminator")
    elif (tail(xs) is None):
        tr = xaire_parse_term(head(xs))
        if al_truthy(xaire_err_p(tr)):
            return tr
        else:
            return xaire_ok(cons(reverse(acc), tail(tr)))
    else:
        ir = xaire_parse_inst(head(xs))
        if al_truthy(xaire_err_p(ir)):
            return ir
        else:
            return xaire_parse_blk_body(tail(xs), cons(tail(ir), acc))

# Parses `(block name (params...) [(attrs ...)] insts... term)` into a `blk` record with a vector of instructions.
def xaire_parse_block(form: Any) -> XaaeParseRes:
    if (not (pairp(form) and al_truthy(xaire_proper_list_p(form)) and (xaire_list_len(form) >= 4))):
        return xaire_err("malformed block")
    else:
        hd = xaire_ident_str(head(form))
        bname = xaire_ident_str(nth(1, form))
        pforms = nth(2, form)
        rest = tail(tail(tail(form)))
        if (not al_equal(hd, "block")):
            return xaire_err("expected (block ...)")
        elif (bname is None):
            return xaire_err("invalid block name")
        elif (not al_truthy(xaire_proper_list_p(pforms))):
            return xaire_err("block params must be list")
        else:
            pr = xaire_parse_params_loop(pforms, None)
            if al_truthy(xaire_err_p(pr)):
                return pr
            else:
                has_attrs = (
                    (
                        (
                            al_equal(xaire_ident_str(head(head(rest))), "attrs")
                            if al_truthy(xaire_proper_list_p(head(rest)))
                            else None
                        )
                        if pairp(head(rest))
                        else None
                    )
                    if pairp(rest)
                    else None
                )
                body = (tail(rest) if al_truthy(has_attrs) else rest)
                br1 = xaire_parse_blk_body(body, None)
                if al_truthy(xaire_err_p(br1)):
                    return br1
                else:
                    return xaire_ok([sym("blk"), bname, tail(pr), xaire_list_to_vec(head(tail(br1))), tail(tail(br1))])

# Records declared parameter types into a function's `valtypes` map for width-sensitive AIR-L ops.
def xaire_reg_params_types(params: XaaeAnyList, valtypes: XaaeStrMap) -> XaaeStrMap:
    if (params is None):
        return valtypes
    else:
        p = head(params)
        return xaire_reg_params_types(tail(params), map_put(valtypes, nth(0, p), nth(1, p)))

# Records declared SSA destination types into a function's `valtypes` map.
def xaire_reg_dsts_types(dsts: XaaeAnyList, op: str, args: XaaeAnyList, valtypes: XaaeStrMap) -> XaaeStrMap:
    if (dsts is None):
        return valtypes
    else:
        d = head(dsts)
        dname = nth(0, d)
        __th_1 = d
        __th_2 = nth(1, __th_1)
        __th_3 = map_put(valtypes, dname, __th_2)
        return xaire_reg_dsts_types(tail(dsts), op, args, __th_3)

# Walks a block's instruction vector to register all SSA destination types in `valtypes`.
def xaire_reg_insts_types(insts: XaaeAnyVec, i: int, n: int, valtypes: XaaeStrMap) -> XaaeStrMap:
    if (i >= n):
        return valtypes
    else:
        ins = al_vec_ref(insts, i)
        return xaire_reg_insts_types(insts, al_wrap((i + 1)), n, xaire_reg_dsts_types(nth(1, ins), nth(2, ins), nth(3, ins), valtypes))

# Parses all basic blocks of a function into a block map, tracking the entry block name and accumulated `valtypes`.
def xaire_parse_blocks_loop(bforms: XaaeAnyList, blk_map: XaaeStrMap, first_blk: Any, valtypes: XaaeStrMap) -> XaaeParseRes:
    if (bforms is None):
        return xaire_ok([blk_map, first_blk, valtypes])
    else:
        br1 = xaire_parse_block(head(bforms))
        if al_truthy(xaire_err_p(br1)):
            return br1
        else:
            blk = tail(br1)
            bn = nth(1, blk)
            fb = (bn if (first_blk is None) else first_blk)
            vt1 = xaire_reg_params_types(nth(2, blk), valtypes)
            insts = nth(3, blk)
            vt2 = xaire_reg_insts_types(insts, 0, al_len(insts), vt1)
            return xaire_parse_blocks_loop(tail(bforms), map_put(blk_map, bn, blk), fb, vt2)

# Parses `(func name (params...) [-> (rets...)] [(attrs ...)] blocks...)` into an executable `fn` record.
def xaire_parse_func(form: Any) -> XaaeParseRes:
    if (not (pairp(form) and al_truthy(xaire_proper_list_p(form)) and (xaire_list_len(form) >= 4))):
        return xaire_err("malformed func")
    else:
        hd = xaire_ident_str(head(form))
        fname = xaire_ident_str(nth(1, form))
        pforms = nth(2, form)
        after_p = tail(tail(tail(form)))
        if (not al_equal(hd, "func")):
            return xaire_err("expected (func ...)")
        elif (fname is None):
            return xaire_err("invalid func name")
        elif (not al_truthy(xaire_proper_list_p(pforms))):
            return xaire_err("func params must be list")
        else:
            pr = xaire_parse_params_loop(pforms, None)
            if al_truthy(xaire_err_p(pr)):
                return pr
            else:
                has_arrow = (pairp(after_p) and al_equal(xaire_ident_str(head(after_p)), "->"))
                rr = (
                    (
                        xaire_parse_rets_loop(nth(1, after_p), None)
                        if (pairp(tail(after_p)) and al_truthy(xaire_proper_list_p(nth(1, after_p))))
                        else xaire_err("-> must be followed by return types")
                    )
                    if al_truthy(has_arrow)
                    else xaire_ok(None)
                )
                body0 = (tail(tail(after_p)) if al_truthy(has_arrow) else after_p)
                if al_truthy(xaire_err_p(rr)):
                    return rr
                else:
                    has_attrs = (
                        (
                            (
                                al_equal(xaire_ident_str(head(head(body0))), "attrs")
                                if al_truthy(xaire_proper_list_p(head(body0)))
                                else None
                            )
                            if pairp(head(body0))
                            else None
                        )
                        if pairp(body0)
                        else None
                    )
                    bforms = (tail(body0) if al_truthy(has_attrs) else body0)
                    if (bforms is None):
                        return xaire_err("func requires at least one block")
                    else:
                        br1 = xaire_parse_blocks_loop(bforms, {}, None, xaire_reg_params_types(tail(pr), {}))
                        if al_truthy(xaire_err_p(br1)):
                            return br1
                        else:
                            bi = tail(br1)
                            return xaire_ok([
                                sym("fn"),
                                fname,
                                tail(pr),
                                tail(rr),
                                nth(0, bi),
                                nth(1, bi),
                                nth(2, bi),
                                (tail(head(body0)) if al_truthy(has_attrs) else None)
                            ])

# Checks that a data payload element is an integer byte in 0..255.
def xaire_byte_int_p(x: Any) -> bool:
    return (numberp(x) and (al_bool((not f64p(x))) and (al_bool((x >= 0)) and al_bool((x <= 255)))))

# Validates that a list contains only integer byte values 0..255.
def xaire_byte_list_ok_p(xs: Any) -> bool:
    if (xs is None):
        return True
    elif pairp(xs):
        if al_truthy(xaire_byte_int_p(head(xs))):
            return xaire_byte_list_ok_p(tail(xs))
        else:
            return None
    else:
        return None

# Validates and extracts byte elements 0..255 from a vector data payload.
def xaire_byte_vec_to_list(v: XaaeAnyVec, i: int, n: int, acc: XaaeIntList):
    if (i >= n):
        return (True, reverse(acc))
    else:
        b = al_vec_ref(v, i)
        if al_truthy(xaire_byte_int_p(b)):
            return xaire_byte_vec_to_list(v, al_wrap((i + 1)), n, cons(b, acc))
        else:
            return (None, "invalid byte in vector")

# Accepts either a list or vector of bytes 0..255 for `bytes` and `raw` data declarations.
def xaire_extract_byte_list(payload: Any):
    if al_truthy(xaire_byte_list_ok_p(payload)):
        return (True, payload)
    elif vecp(payload):
        return xaire_byte_vec_to_list(payload, 0, al_len(payload), None)
    else:
        return (None, "expected list or vector of bytes 0..255")

# Converts a list of byte integers into a host byte-string.
def xaire_byte_list_to_str_loop(bs: XaaeIntList, acc: XaaeStrList) -> str:
    if (bs is None):
        return bytes_concat(reverse(acc))
    else:
        return xaire_byte_list_to_str_loop(tail(bs), cons(bytes_byte(head(bs)), acc))

# Encodes a host string as a NUL-terminated list of byte integers for `raw` data materialization.
def xaire_str_to_cbytes_loop(s: str, i: int, n: int, acc: XaaeIntList) -> XaaeIntList:
    if (i >= n):
        return reverse(cons(0, acc))
    else:
        return xaire_str_to_cbytes_loop(s, al_wrap((i + 1)), n, cons(al_at(s, i), acc))

# Resolves a `(data label kind payload)` declaration into its runtime value or deferred `xaire-raw-bytes` buffer.
def xaire_resolve_data_val(kind: str, payload: Any):
    if al_equal(kind, "string"):
        return (True, (payload if stringp(payload) else str(payload)))
    elif al_equal(kind, "bytes"):
        if stringp(payload):
            return (True, payload)
        else:
            ok, bs = xaire_extract_byte_list(payload)
            if (ok is None):
                return (None, ("invalid bytes payload: " + bs))
            else:
                return (True, xaire_byte_list_to_str_loop(bs, None))
    elif al_equal(kind, "raw"):
        if (numberp(payload) and (not f64p(payload))):
            return (True, xaire_mk_i64(payload))
        elif stringp(payload):
            return (True, [sym("xaire-raw-bytes"), xaire_str_to_cbytes_loop(payload, 0, al_len(payload), None)])
        else:
            ok, bs = xaire_extract_byte_list(payload)
            if (ok is None):
                return (None, ("invalid raw payload: " + bs))
            else:
                return (True, [sym("xaire-raw-bytes"), bs])
    elif al_equal(kind, "symbol"):
        return (True, (payload if symbolp(payload) else string_to_symbol(str(payload))))
    elif al_equal(kind, "bigint"):
        return (True, (payload if numberp(payload) else (al_int(payload) if stringp(payload) else al_int(str(payload)))))
    elif al_equal(kind, "f64"):
        return (True, (payload if f64p(payload) else (f64(payload) if numberp(payload) else ((lambda fv: (fv if f64p(fv) else f64(0)))(xaire_parse_f64_str(payload)) if stringp(payload) else f64(0)))))
    elif al_equal(kind, "vec"):
        return (True, (payload if vecp(payload) else ([] if (payload is None) else (xaire_list_to_vec(payload) if al_truthy(xaire_proper_list_p(payload)) else [payload]))))
    elif al_equal(kind, "pair"):
        return (True, payload)
    else:
        return (True, payload)

# Parses top-level `(air-module ...)` items (`attrs`, `data`, `func`) into data/function maps and declaration order.
def xaire_parse_mod_items(items: XaaeAnyList, data_map: XaaeStrMap, fn_map: XaaeStrMap, fn_order: XaaeStrList) -> XaaeParseRes:
    if (items is None):
        return xaire_ok([data_map, fn_map, reverse(fn_order)])
    else:
        it = head(items)
        if (not (pairp(it) and al_truthy(xaire_proper_list_p(it)))):
            return xaire_err("malformed module item")
        else:
            hd = xaire_ident_str(head(it))
            if al_equal(hd, "attrs"):
                return xaire_parse_mod_items(tail(items), data_map, fn_map, fn_order)
            elif al_equal(hd, "data"):
                if (not al_num_eq(xaire_list_len(it), 4)):
                    return xaire_err("(data LABEL KIND PAYLOAD) expects 3 args")
                else:
                    lbl = xaire_ident_str(nth(1, it))
                    kind = xaire_ident_str(nth(2, it))
                    pl = nth(3, it)
                    if ((lbl is None) or (kind is None)):
                        return xaire_err("invalid data label/kind")
                    else:
                        ok, dv = xaire_resolve_data_val(kind, pl)
                        if (ok is None):
                            return xaire_err(dv)
                        else:
                            return xaire_parse_mod_items(tail(items), map_put(data_map, lbl, dv), fn_map, fn_order)
            elif al_equal(hd, "func"):
                fr = xaire_parse_func(it)
                if al_truthy(xaire_err_p(fr)):
                    return fr
                else:
                    fn = tail(fr)
                    return xaire_parse_mod_items(tail(items), data_map, map_put(fn_map, nth(1, fn), fn), cons(nth(1, fn), fn_order))
            else:
                return xaire_err(("unknown module item " + (hd if stringp(hd) else "")))

# Parses a full AIR-H/AIR-L module string into a `mod` record, reporting syntax or schema errors without crashing.
def xaire_parse_module(src: Any) -> XaaeParseRes:
    if (not stringp(src)):
        return xaire_err("expected string AIR source")
    else:
        pr = xaire_safe_parse_lisp(src)
        if al_truthy(xaire_err_p(pr)):
            return pr
        else:
            forms = tail(pr)
            if (forms is None):
                return xaire_err("empty AIR source")
            elif pairp(tail(forms)):
                return xaire_err("expected single (air-module ...) form")
            else:
                m = head(forms)
                if (not (pairp(m) and
                    al_truthy(xaire_proper_list_p(m)) and
                    (xaire_list_len(m) >= 2) and
                    al_equal(xaire_ident_str(head(m)), "air-module"))):
                    return xaire_err("expected (air-module NAME ...)")
                else:
                    ir = xaire_parse_mod_items(tail(tail(m)), {}, {}, None)
                    if al_truthy(xaire_err_p(ir)):
                        return ir
                    else:
                        info = tail(ir)
                        return xaire_ok([sym("mod"), xaire_ident_str(nth(1, m)), nth(0, info), nth(1, info), nth(2, info)])

# Engine state is private to the interpreter; AIR values never observe this representation.
type XaaeState = list[Any]

# Reads slot 0 of engine state: the currently executing function record.
# macro
def xaire_st_fn(st):
    return [sym("vec-ref"), st, 0]

# Reads slot 1 of engine state: the currently executing basic block record.
# macro
def xaire_st_blk(st):
    return [sym("vec-ref"), st, 1]

# Reads slot 2 of engine state: the instruction index within the current block.
# macro
def xaire_st_pc(st):
    return [sym("vec-ref"), st, 2]

# Reads slot 3 of engine state: the SSA variable environment map (plus symbol-keyed MV result-count tables).
# macro
def xaire_st_env(st):
    return [sym("vec-ref"), st, 3]

# Reads slot 4 of engine state: the explicit call-return frame stack.
# local
def xaire_st_cstk(st: XaaeState) -> XaaeAnyList:
    return st[4]

# Reads slot 5 of engine state: the dynamic `h.catch.enter` handler stack.
# local
def xaire_st_kstk(st: XaaeState) -> XaaeAnyList:
    return st[5]

# Reads slot 6 of engine state: the active arena stack of `(gen-id . owner-fid)` pairs.
# macro
def xaire_st_astk(st):
    return [sym("vec-ref"), st, 6]

# Reads slot 7 of engine state: the next monotonic arena generation counter.
# macro
def xaire_st_ngen(st):
    return [sym("vec-ref"), st, 7]

# Reads slot 8 of engine state: the map of exited/dead arena generations for UAF detection.
# macro
def xaire_st_dgen(st):
    return [sym("vec-ref"), st, 8]

# Reads slot 9 of engine state: the map from 8-byte aligned heap addresses to owning arena generations.
# local
def xaire_st_agen(st: XaaeState) -> XaaeIntMap:
    return st[9]

# Reads slot 10 of engine state: the virtual memory map of 8-byte aligned addresses to words.
# macro
def xaire_st_mem(st):
    return [sym("vec-ref"), st, 10]

# Reads slot 11 of engine state: the virtual heap bump pointer.
# local
def xaire_st_hp(st: XaaeState):
    return st[11]

# Reads slot 12 of engine state: the simulated Thread Context slot map.
# macro
def xaire_st_tc(st):
    return [sym("vec-ref"), st, 12]

# Reads slot 13 of engine state: remaining execution fuel before trapping with `fuel`.
# macro
def xaire_st_fuel(st):
    return [sym("vec-ref"), st, 13]

# Reads slot 14 of engine state: the monotonic cycle counter returned by `l.cycles`.
# local
def xaire_st_cyc(st: XaaeState):
    return st[14]

# Reads slot 15 of engine state: the module `(data ...)` label-to-value map.
# macro
def xaire_st_data(st):
    return [sym("vec-ref"), st, 15]

# Reads slot 16 of engine state: the module function-name-to-record map.
# macro
def xaire_st_fmap(st):
    return [sym("vec-ref"), st, 16]

# Reads slot 17 of engine state: the `--check-facts` dynamic verification toggle.
# macro
def xaire_st_chkf(st):
    return [sym("vec-ref"), st, 17]

# Reads slot 18 of engine state: the next monotonic call frame id counter.
# local
def xaire_st_nfid(st: XaaeState) -> int:
    return st[18]

# Reads slot 19 of engine state: the current call frame id used to scope catch/arena frames and O(1) TCO.
# local
def xaire_st_cfid(st: XaaeState) -> int:
    return st[19]

# Reads slot 20 of engine state: the map from heap allocation base addresses to byte sizes for evacuation.
# local
def xaire_st_asize(st: XaaeState) -> XaaeIntMap:
    return st[20]

# Reads slot 21 of engine state: the active closure value exposed by `l.clo.self`.
# local
def xaire_st_cur_clo(st: XaaeState):
    return st[21]

# Advances engine state to the next block/PC/environment while decrementing fuel and incrementing cycles by 1.
# local
def xaire_st_with_pc(st: XaaeState, fn: XaaeAnyList, blk: XaaeAnyList, pc: int, env: XaaeEnvMap) -> XaaeState:
    return [
        fn,
        blk,
        pc,
        env,
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        st[9],
        st[10],
        st[11],
        st[12],
        (st[13] - 1),
        (st[14] + 1),
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        st[20],
        st[21]
    ]

# Updates engine state after a memory, heap, or TC mutation while charging the operation's fuel cost.
# local
def xaire_st_with_mem(st: XaaeState, pc: int, env: XaaeEnvMap, agen: XaaeIntMap, mem: XaaeMemMap, hp: Any, tc: XaaeMemMap, fuel_cost: Any, asize: XaaeIntMap) -> XaaeState:
    return [
        st[0],
        st[1],
        pc,
        env,
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        agen,
        mem,
        hp,
        tc,
        (st[13] - fuel_cost),
        (st[14] + fuel_cost),
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        asize,
        st[21]
    ]

# Unwraps an integer/pointer operand or returns a `type` trap naming the instruction.
def xaire_req_int(v: Any, op: str):
    n = xaire_unwrap_int(v)
    if numberp(n):
        return (True, n)
    else:
        return (None, [sym("trap"), "type", (op + ": expected integer/ptr, got " + xaire_format_val(v))])

# Unwraps an f64 operand or returns a `type` trap naming the instruction.
def xaire_req_f64(v: Any, op: str):
    x = xaire_unwrap_f64(v)
    if f64p(x):
        return (True, x)
    else:
        return (None, [sym("trap"), "type", (op + ": expected f64, got " + xaire_format_val(v))])

# Marks a failed environment lookup without confusing it with a bound AIR nil value.
# local
def xaire_missing_operand():
    return None

# Evaluates a parsed AIR operand using one environment lookup, preserving bound nil and operand traps.
# local
def xaire_eval_op(op: XaaeAnyList, env: XaaeEnvMap, mod_data: XaaeStrMap, valtypes: XaaeStrMap):
    __xar_case_k = head(op)
    if al_equal(__xar_case_k, sym("var")):
        nm = head(tail(op))
        v = al_map_get_or(env, nm, xaire_missing_operand)
        if al_eq(v, xaire_missing_operand):
            return (None, [sym("trap"), "user", ("undefined SSA variable: " + nm)])
        else:
            return (True, v)
    elif al_equal(__xar_case_k, sym("imm-i")):
        return (True, xaire_mk_i64(head(tail(op))))
    elif al_equal(__xar_case_k, sym("imm-f")):
        return (True, xaire_mk_f64(head(tail(op))))
    elif al_equal(__xar_case_k, sym("imm-nil")):
        return (True, None)
    elif al_equal(__xar_case_k, sym("imm-t")):
        return (True, True)
    elif al_equal(__xar_case_k, sym("imm-sym")):
        return (True, string_to_symbol(head(tail(op))))
    elif al_equal(__xar_case_k, sym("imm-str")) or al_equal(__xar_case_k, sym("imm-quote")):
        return (True, head(tail(op)))
    elif al_equal(__xar_case_k, sym("imm-data")):
        lbl = head(tail(op))
        v = al_map_get_or(mod_data, lbl, xaire_missing_operand)
        if al_eq(v, xaire_missing_operand):
            return (None, [sym("trap"), "user", ("unknown data label: " + lbl)])
        else:
            return (True, v)
    else:
        return (None, [sym("trap"), "user", ("cannot evaluate operand " + format_sexp(op))])

# Collects long operand lists without growing the host stack, trapping at the first undefined operand.
# local
def xaire_eval_ops_loop(ops: XaaeAnyList, env: XaaeEnvMap, mod_data: XaaeStrMap, valtypes: XaaeStrMap, acc: XaaeAnyList):
    if (ops is None):
        return (True, reverse(acc))
    else:
        ok, v = xaire_eval_op(head(ops), env, mod_data, valtypes)
        if (ok is None):
            return (None, v)
        else:
            return xaire_eval_ops_loop(tail(ops), env, mod_data, valtypes, cons(v, acc))

# Build the common zero-, one- and two-operand lists directly, preserving left-to-right traps.
# local
def xaire_eval_ops(ops: XaaeAnyList, env: XaaeEnvMap, mod_data: XaaeStrMap, valtypes: XaaeStrMap):
    if (ops is None):
        return (True, None)
    else:
        ok, a = xaire_eval_op(head(ops), env, mod_data, valtypes)
        if (ok is None):
            return (None, a)
        else:
            rest = tail(ops)
            if (rest is None):
                return (True, [a])
            else:
                ok2, b = xaire_eval_op(head(rest), env, mod_data, valtypes)
                if (ok2 is None):
                    return (None, b)
                else:
                    tail_2 = tail(rest)
                    if (tail_2 is None):
                        return (True, [a, b])
                    else:
                        return xaire_eval_ops_loop(tail_2, env, mod_data, valtypes, [b, a])

# Determines an operand's static AIR type from `valtypes` (or immediate tag) for width-sensitive ops like `l.sext`/`l.store`.
def xaire_op_val_type(op: XaaeAnyList, valtypes: XaaeStrMap):
    tag = head(op)
    if al_eq(tag, sym("var")):
        return al_map_get_or(valtypes, nth(1, op), "val")
    elif al_eq(tag, sym("imm-i")):
        return "i64"
    elif al_eq(tag, sym("imm-f")):
        return "f64"
    else:
        return "val"

# Binds all parameter names to argument values in parallel before fact checks so cross-param `(len-of ...)` sees new bindings.
# local
def xaire_bind_params_env(params: XaaeAnyList, vals: XaaeAnyList, env: XaaeEnvMap, ctx: str):
    if ((params is None) and (vals is None)):
        return (True, env)
    elif ((params is None) or (vals is None)):
        return (None, [sym("trap"), "arity", (ctx + ": parameter arity mismatch")])
    else:
        return xaire_bind_params_env(tail(params), tail(vals), map_put(env, nth(0, head(params)), head(vals)), ctx)

# Runs `--check-facts` assertions on every parameter after the full parameter environment has been bound.
def xaire_check_params_facts(params: XaaeAnyList, env: XaaeEnvMap, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: str):
    if (params is None):
        return (True, None)
    else:
        p = head(params)
        nm = nth(0, p)
        facts = nth(2, p)
        if (facts is None):
            return xaire_check_params_facts(tail(params), env, dead_gens, mem, ctx)
        else:
            ok, err = xaire_check_facts_list(env.get(nm), facts, env, dead_gens, mem, (ctx + " param " + nm))
            if (ok is None):
                return (None, err)
            else:
                return xaire_check_params_facts(tail(params), env, dead_gens, mem, ctx)

# Binds function or block parameters with arity checking and optional `--check-facts` verification.
def xaire_bind_params_loop(params: XaaeAnyList, vals: XaaeAnyList, env: XaaeEnvMap, chk_facts: bool, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: str):
    ok, nenv = xaire_bind_params_env(params, vals, env, ctx)
    if (ok is None):
        return (None, nenv)
    elif (chk_facts is None):
        return (True, nenv)
    else:
        ok2, err = xaire_check_params_facts(params, nenv, dead_gens, mem, ctx)
        if (ok2 is None):
            return (None, err)
        else:
            return (True, nenv)

# Binds instruction SSA destinations to result values and checks trailing `(facts ...)` on dst0 only.
# local
def xaire_bind_dsts_loop(dsts: XaaeAnyList, vals: XaaeAnyList, env: XaaeEnvMap, facts: XaaeAnyList, chk_facts: bool, dead_gens: XaaeGenSet, mem: XaaeMemMap, ctx: str):
    if (dsts is None):
        return (True, env)
    elif (vals is None):
        return (None, [sym("trap"), "arity", (ctx + ": missing return value")])
    else:
        d = head(dsts)
        nm = head(d)
        v = head(vals)
        env1 = map_put(env, nm, v)
        rest = tail(dsts)
        if (al_truthy(chk_facts) and (not (facts is None))):
            ok, err = xaire_check_facts_list(v, facts, env1, dead_gens, mem, (ctx + " dst " + nm))
            if (ok is None):
                return (None, err)
            elif (rest is None):
                return (True, env1)
            else:
                return xaire_bind_dsts_loop(rest, tail(vals), env1, None, chk_facts, dead_gens, mem, ctx)
        elif (rest is None):
            return (True, env1)
        else:
            return xaire_bind_dsts_loop(rest, tail(vals), env1, None, chk_facts, dead_gens, mem, ctx)

# Evaluates edge arguments, binds target block parameters (with parallel swap semantics), and transfers control.
def xaire_jump_to_blk(st: XaaeState, fn: XaaeAnyList, bname: str, edge_arg_ops: XaaeAnyList):
    blk_map = nth(4, fn)
    tblk = blk_map.get(bname)
    if (tblk is None):
        return (None, [sym("trap"), "user", ("unknown block: " + bname)])
    else:
        env = xaire_st_env(st)
        vt = nth(6, fn)
        mdata = xaire_st_data(st)
        ok, eargs = xaire_eval_ops(edge_arg_ops, env, mdata, vt)
        if (ok is None):
            return (None, eargs)
        else:
            ok2, nenv = xaire_bind_params_loop(nth(2, tblk), eargs, env, xaire_st_chkf(st), xaire_st_dgen(st), xaire_st_mem(st), (nth(1, fn) + ":" + bname))
            if (ok2 is None):
                return (None, nenv)
            else:
                return (True, xaire_st_with_pc(st, fn, tblk, 0, nenv))

# Pops any stale `h.catch.enter` entries owned by frames deeper than the returning frame id.
def xaire_drop_catches_for_frame(kstk: XaaeAnyList, rfid: int) -> XaaeAnyList:
    if (kstk is None):
        return None
    elif (nth(0, head(kstk)) > rfid):
        return xaire_drop_catches_for_frame(tail(kstk), rfid)
    else:
        return kstk

# Unwinds the arena stack down to a saved catch depth, marking all unwound arena generations dead.
def xaire_unwind_arenas_to(astk: XaaeArenaStack, target_depth: int, dgen: XaaeGenSet) -> tuple[XaaeArenaStack, XaaeGenSet]:
    if (xaire_list_len(astk) <= target_depth):
        return cons(astk, dgen)
    else:
        return xaire_unwind_arenas_to(tail(astk), target_depth, map_put(dgen, head(head(astk)), True))

# Tail-recursive 56-bit polynomial hash loop used to synthesize non-aliasing pseudo-addresses.
def xaire_str_hash56_loop(s: str, i: int, n: int, h: int) -> int:
    if (i >= n):
        return (1 + (h % 72057594037927935))
    else:
        return xaire_str_hash56_loop(s, al_wrap((i + 1)), n, (((h * 131) + (al_at(s, i) + 1)) % 72057594037927936))

# Computes a deterministic nonzero 56-bit hash for `l.val.bits` and `l.sym.addr` synthetic pointers.
def xaire_str_hash56(s: str) -> int:
    return xaire_str_hash56_loop(s, 0, al_len(s), 2166136261)

# Share boxed f64 arithmetic between AIR-H instructions and AIR-L runtime fallbacks.
def xaire_boxed_f64_binop(op: str, a: float, b: float, astk: XaaeArenaStack):
    return xaire_wrap_arena(((a + b) if (al_equal(op, "h.add") or al_equal(op, "rt_add2") or al_equal(op, "rt_b_add")) else ((a - b) if (al_equal(op, "h.sub") or al_equal(op, "rt_sub2") or al_equal(op, "rt_b_sub")) else ((a * b) if (al_equal(op, "h.mul") or al_equal(op, "rt_mul2") or al_equal(op, "rt_b_mul")) else al_div(float(a), float(b))))), astk)

# Share the IEEE ordered comparisons admitted by the dynamic numeric operations.
def xaire_boxed_f64_cmp(op: str, a: float, b: float) -> bool:
    if (al_equal(op, "h.lt") or al_equal(op, "rt_b_lt")):
        return al_bool((a < b))
    elif (al_equal(op, "h.gt") or al_equal(op, "rt_b_gt")):
        return al_bool((a > b))
    else:
        return al_bool(al_num_eq(a, b))

# Map a later direct-fold step's slow path (`rt_add2_fold`, `rt_sub2_fold`, `rt_mul2_fold`) to its binary routine:
# both trap on a mixed f64/non-f64 pair (only the native diagnostic text differs), so they share one implementation.
def xaire_rt_fold_base(rname: str) -> str:
    if al_equal(rname, "rt_add2_fold"):
        return "rt_add2"
    elif al_equal(rname, "rt_sub2_fold"):
        return "rt_sub2"
    elif al_equal(rname, "rt_mul2_fold"):
        return "rt_mul2"
    else:
        return rname

# Implements runtime numeric binary routines (`rt_add2`, `rt_b_add`, etc.) with BigInt arena wrapping and div0 traps.
def xaire_rt_num_binop(rname: str, vals: XaaeAnyList, dgen: XaaeGenSet, astk: XaaeArenaStack, mem: XaaeMemMap):
    if (not al_num_eq(xaire_list_len(vals), 2)):
        return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    else:
        ok1, a = xaire_deref_mem(nth(0, vals), dgen, mem)
        if (ok1 is None):
            return (None, a)
        else:
            ok2, b = xaire_deref_mem(nth(1, vals), dgen, mem)
            if (ok2 is None):
                return (None, b)
            elif (numberp(a) and numberp(b)):
                if ((al_equal(rname, "rt_div2") or al_equal(rname, "rt_mod2")) and al_num_eq(b, 0)):
                    return (None, [sym("trap"), "div0", (rname + ": division by zero")])
                else:
                    r = ((a + b) if (al_equal(rname, "rt_add2") or al_equal(rname, "rt_b_add")) else ((a - b) if (al_equal(rname, "rt_sub2") or al_equal(rname, "rt_b_sub")) else ((a * b) if (al_equal(rname, "rt_mul2") or al_equal(rname, "rt_b_mul")) else (al_div(a, b) if al_equal(rname, "rt_div2") else (a % b)))))
                    return (True, [(r if al_truthy(xaire_fixnum_p(r)) else xaire_wrap_arena(r, astk))])
            elif (f64p(a) and f64p(b) and (not al_equal(rname, "rt_mod2"))):
                return (True, [xaire_boxed_f64_binop(rname, a, b, astk)])
            else:
                return (None, [sym("trap"), "type", (rname + " expects matching numbers")])

# Implements runtime numeric comparisons (`rt_b_lt`..`rt_b_num_eq`) over matching integers or f64s.
def xaire_rt_num_cmp(rname: str, vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap):
    if (not al_num_eq(xaire_list_len(vals), 2)):
        return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    else:
        ok1, a = xaire_deref_mem(nth(0, vals), dgen, mem)
        if (ok1 is None):
            return (None, a)
        else:
            ok2, b = xaire_deref_mem(nth(1, vals), dgen, mem)
            if (ok2 is None):
                return (None, b)
            elif (numberp(a) and numberp(b)):
                res = (al_bool((a < b)) if al_equal(rname, "rt_b_lt") else (al_bool((a <= b)) if al_equal(rname, "rt_b_le") else (al_bool((a > b)) if al_equal(rname, "rt_b_gt") else (al_bool((a >= b)) if al_equal(rname, "rt_b_ge") else al_bool(al_num_eq(a, b))))))
                return (True, [(True if al_truthy(res) else None)])
            elif (f64p(a) and f64p(b) and (not (al_equal(rname, "rt_b_le") or al_equal(rname, "rt_b_ge")))):
                return (True, [(True if al_truthy(xaire_boxed_f64_cmp(rname, a, b)) else None)])
            else:
                return (None, [sym("trap"), "type", (rname + " expects matching numbers")])

# Dereferences and bounds-checks `(str/slice, i, j)` arguments for `rt_slice_chk` and `rt_str_range_*` routines.
def xaire_check_str_range(s_op: Any, i_op: Any, j_op: Any, dgen: XaaeGenSet, opname: str):
    ok1, ds = xaire_deref(s_op, dgen)
    if (ok1 is None):
        return (None, ds)
    elif (not (stringp(ds) or al_truthy(slicep(ds)))):
        return (None, [sym("trap"), "type", (opname + ": expected string or slice")])
    else:
        s0 = (slice_to_string(ds) if al_truthy(slicep(ds)) else ds)
        slen = al_len(s0)
        ok2, di = xaire_deref(i_op, dgen)
        if (ok2 is None):
            return (None, di)
        else:
            ok3, dj = xaire_deref(j_op, dgen)
            if (ok3 is None):
                return (None, dj)
            elif ((not al_truthy(xaire_fixnum_p(di))) or
                (not al_truthy(xaire_fixnum_p(dj))) or
                (di < 0) or
                (di > dj) or
                (dj > slen)):
                return (None, [sym("trap"), "bounds", (opname + ": range out of bounds")])
            else:
                return (True, [s0, di, dj])

# Extracts total allocation byte size from the upper bits of an AIR-L heap object's header word.
def xaire_href_totb(addr: Any, mem: XaaeMemMap):
    w = mem.get(addr)
    if al_truthy(xaire_tag_head_p(w, sym("wraw"))):
        return al_div(nth(1, w), 256)
    elif numberp(w):
        return al_div(w, 256)
    else:
        return 0

# Reads all boxed `val` elements of a tag-5 heap vector href (header kind 104) into a host list.
def xaire_href_vec_to_list(mem: XaaeMemMap, addr: Any, i: int, n: int, acc: XaaeAnyList) -> XaaeAnyList:
    if (i >= n):
        return reverse(acc)
    else:
        return xaire_href_vec_to_list(mem, addr, al_wrap((i + 1)), n, cons(xaire_mem_load(mem, (addr + 16 + (i * 8)), "val"), acc))

# Unboxes an f64 from a host float, integer, tag-5 kind-216 heap f64 href, or tag-6 heap BigInt href.
def xaire_rt_unbox_f64(v: Any, dgen: XaaeGenSet, mem: XaaeMemMap):
    okd, dv = xaire_deref(v, dgen)
    if (okd is None):
        return (None, dv)
    elif f64p(dv):
        return (True, dv)
    elif numberp(dv):
        return (True, f64(dv))
    elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and al_num_eq(nth(2, dv), 5)):
        hk = xaire_href_hdr_kind(nth(1, dv), mem)
        if (numberp(hk) and al_num_eq(hk, 216)):
            return (True, xaire_unwrap_f64(xaire_mem_load(mem, (nth(1, dv) + 8), "f64")))
        else:
            return (None, [sym("trap"), "type", "expected f64 or number"])
    elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and al_num_eq(nth(2, dv), 6)):
        iv = xaire_href_bigint_val(nth(1, dv), mem)
        if numberp(iv):
            sign = xaire_unwrap_int(xaire_mem_load(mem, (nth(1, dv) + 8), "i64"))
            return (True, (xaire_f64_neg_zero() if (al_num_eq(iv, 0) and numberp(sign) and (sign < 0)) else f64(iv)))
        else:
            return (None, [sym("trap"), "type", "expected f64 or number"])
    else:
        return (None, [sym("trap"), "type", "expected f64 or number"])

# Dereferences an index argument and requires a 61-bit fixnum (or raw i64), rejecting BigInts and non-integers.
def xaire_req_fixnum(v: Any, dgen: XaaeGenSet, opname: str):
    ok, dv = xaire_deref(v, dgen)
    if (ok is None):
        return (None, dv)
    elif al_truthy(xaire_tag_head_p(dv, sym("xaire-i64"))):
        return (True, nth(1, dv))
    elif al_truthy(xaire_fixnum_p(dv)):
        return (True, dv)
    else:
        return (None, [sym("trap"), "type", (opname + ": index must be fixnum")])

# Evaluate string-find with the same index boundaries as the native runtime.
def xaire_rt_string_find(vals: XaaeAnyList, dgen: XaaeGenSet):
    if (not al_num_eq(xaire_list_len(vals), 3)):
        return (None, [sym("trap"), "arity", "rt_b_string_find expects 3 args"])
    else:
        okh, hay = xaire_deref(nth(0, vals), dgen)
        if (okh is None):
            return (None, hay)
        else:
            okn, needle = xaire_deref(nth(1, vals), dgen)
            if (okn is None):
                return (None, needle)
            elif (not (stringp(hay) and stringp(needle))):
                return (None, [sym("trap"), "type", "rt_b_string_find expects strings"])
            else:
                oki, start = xaire_req_fixnum(nth(2, vals), dgen, "rt_b_string_find")
                if (oki is None):
                    return (None, start)
                elif (start > al_len(hay)):
                    return (True, [-1])
                else:
                    from_ = (0 if (start < 0) else start)
                    return (True, [string_find(hay, needle, from_)])

# Wraps a negative string index by adding length and clamps the result into [0, slen] for `rt_b_substring`.
def xaire_clamp_str_idx(idx: int, slen: int) -> int:
    i1 = ((idx + slen) if (idx < 0) else idx)
    if (i1 < 0):
        return 0
    elif (i1 > slen):
        return slen
    else:
        return i1

# Tail-recursively indexes a list (host pairs or tag-1 hrefs) for `rt_b_nth`, returning nil past the end.
def xaire_rt_nth_loop(i: int, xs: Any, dgen: XaaeGenSet, mem: XaaeMemMap):
    ok, dv = xaire_deref_mem(xs, dgen, mem)
    if (ok is None):
        return (None, dv)
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        if al_num_eq(i, 0):
            return (True, [head(dv)])
        else:
            return xaire_rt_nth_loop((i - 1), tail(dv), dgen, mem)
    else:
        return (True, [None])

# Tail-recursively reverses a list (host pairs or tag-1 hrefs) stopping at any non-pair, matching `rt_b_reverse`.
def xaire_rt_reverse_loop(xs: Any, acc: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap):
    ok, dv = xaire_deref_mem(xs, dgen, mem)
    if (ok is None):
        return (None, dv)
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        return xaire_rt_reverse_loop(tail(dv), cons(head(dv), acc), dgen, mem)
    else:
        return (True, acc)

# Converts an f64 to a signed 64-bit integer with exact IEEE-754 range checks matching `rt_b_f64_to_int`.
def xaire_rt_f64_to_int(fv: float, astk: XaaeArenaStack):
    bits = xaire_f64_to_bits(fv)
    abs_bits = (bits % xaire_i64_half())
    if (abs_bits >= 4890909195324358656):
        if al_num_eq(bits, 14114281232179134464):
            return (True, [xaire_wrap_arena(xaire_i64_min(), astk)])
        else:
            return (None, [sym("trap"), "overflow", "f64->int: value is NaN, infinite, or outside the 64-bit integer range"])
    else:
        iv = f64_to_int(fv)
        return (True, [(iv if al_truthy(xaire_fixnum_p(iv)) else xaire_wrap_arena(iv, astk))])

# Resolve packed-vector, slice and builder entries to the trusted host builtins and their arities.
def xaire_packed_rt_spec(rname: str):
    match rname:
        case "rt_b_i64_vec_from_list":
            return cons(1, i64_vec_from_list)
        case "rt_b_i64_vec_make":
            return cons(2, i64_vec_make)
        case "rt_b_i64_vecp":
            return cons(1, i64_vecp)
        case "rt_b_i64_vec_len":
            return cons(1, i64_vec_len)
        case "rt_b_i64_vec_ref":
            return cons(2, i64_vec_ref)
        case "rt_b_i64_vec_set" | "rt_fbip_i64_vec_set":
            return cons(3, i64_vec_set)
        case "rt_b_i64_vec_sum":
            return cons(1, i64_vec_sum)
        case "rt_b_f64_vec_from_list":
            return cons(1, f64_vec_from_list)
        case "rt_b_f64_vecp":
            return cons(1, f64_vecp)
        case "rt_b_f64_vec_len":
            return cons(1, f64_vec_len)
        case "rt_b_f64_vec_ref":
            return cons(2, f64_vec_ref)
        case "rt_b_f64_vec_set" | "rt_fbip_f64_vec_set":
            return cons(3, f64_vec_set)
        case "rt_b_f64_vec_sum":
            return cons(1, f64_vec_sum)
        case "rt_b_f64_vec_dot":
            return cons(2, f64_vec_dot)
        case "rt_b_f64_vec_add":
            return cons(2, f64_vec_add)
        case "rt_b_f64_vec_mul":
            return cons(2, f64_vec_mul)
        case "rt_b_f64_vec_scale":
            return cons(2, f64_vec_scale)
        case "rt_b_f64_vec_axpy" | "rt_fbip_f64_vec_axpy":
            return cons(3, f64_vec_axpy)
        case "rt_b_f32_vec_from_list":
            return cons(1, f32_vec_from_list)
        case "rt_b_f32_vec_make":
            return cons(2, f32_vec_make)
        case "rt_b_f32_vecp":
            return cons(1, f32_vecp)
        case "rt_b_f32_vec_len":
            return cons(1, f32_vec_len)
        case "rt_b_f32_vec_ref":
            return cons(2, f32_vec_ref)
        case "rt_b_f32_vec_set" | "rt_fbip_f32_vec_set":
            return cons(3, f32_vec_set)
        case "rt_b_f32_vec_sum":
            return cons(1, f32_vec_sum)
        case "rt_b_f32_vec_dot":
            return cons(2, f32_vec_dot)
        case "rt_b_f32_vec_add":
            return cons(2, f32_vec_add)
        case "rt_b_f32_vec_scale":
            return cons(2, f32_vec_scale)
        case "rt_b_i32_vec_from_list":
            return cons(1, i32_vec_from_list)
        case "rt_b_i32_vec_make":
            return cons(2, i32_vec_make)
        case "rt_b_i32_vecp":
            return cons(1, i32_vecp)
        case "rt_b_i32_vec_len":
            return cons(1, i32_vec_len)
        case "rt_b_i32_vec_ref":
            return cons(2, i32_vec_ref)
        case "rt_b_i32_vec_set" | "rt_fbip_i32_vec_set":
            return cons(3, i32_vec_set)
        case "rt_b_i32_vec_sum":
            return cons(1, i32_vec_sum)
        case "rt_b_i32_vec_dot":
            return cons(2, i32_vec_dot)
        case "rt_b_i32_vec_add":
            return cons(2, i32_vec_add)
        case "rt_b_u8_vec_from_list":
            return cons(1, u8_vec_from_list)
        case "rt_b_u8_vec_make":
            return cons(2, u8_vec_make)
        case "rt_b_u8_vecp":
            return cons(1, u8_vecp)
        case "rt_b_u8_vec_len":
            return cons(1, u8_vec_len)
        case "rt_b_u8_vec_ref":
            return cons(2, u8_vec_ref)
        case "rt_b_u8_vec_set" | "rt_fbip_u8_vec_set":
            return cons(3, u8_vec_set)
        case "rt_b_u8_vec_sum":
            return cons(1, u8_vec_sum)
        case "rt_b_u8_vec_find":
            return cons(3, u8_vec_find)
        case "rt_b_slice":
            return cons(3, slice)
        case "rt_b_slicep":
            return cons(1, slicep)
        case "rt_b_slice_len":
            return cons(1, slice_len)
        case "rt_b_slice_ref":
            return cons(2, slice_ref)
        case "rt_b_slice_to_string":
            return cons(1, slice_to_string)
        case "rt_b_slice_to_symbol":
            return cons(1, slice_to_symbol)
        case "rt_b_slice_eq":
            return cons(2, slice_eq)
        case "rt_b_strbuf_new":
            return cons(1, strbuf_new)
        case "rt_b_strbuf_len":
            return cons(1, strbuf_len)
        case "rt_b_strbuf_to_str":
            return cons(1, strbuf_to_str)
        case "rt_b_strbuf_push_byte" | "rt_fbip_strbuf_push_byte":
            return cons(2, strbuf_push_byte_bang)
        case "rt_b_strbuf_push_str" | "rt_fbip_strbuf_push_str":
            return cons(2, strbuf_push_str_bang)
        case "rt_b_strbuf_push_slice" | "rt_fbip_strbuf_push_slice":
            return cons(4, strbuf_push_slice_bang)
        case "rt_b_strbuf_push_i64" | "rt_fbip_strbuf_push_i64":
            return cons(2, strbuf_push_i64_bang)
        case "rt_b_strbuf_clear" | "rt_fbip_strbuf_clear":
            return cons(1, strbuf_clear_bang)
        case _:
            return None

# Check arena liveness before reifying a tag-1 heap cell or boxed lane from AIR-L memory.
def xaire_packed_deref(x: Any, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap):
    ok, dv = xaire_deref_live_href(x, dgen, agen)
    if (ok is None):
        return (None, dv)
    else:
        return xaire_deref_mem(dv, dgen, mem)

# Dismantle the VM list spine first (including AIR-L heap pairs); never send VM wrappers to the host builtin.
def xaire_packed_list(xs: Any, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, acc: XaaeAnyList):
    ok, dv = xaire_packed_deref(xs, dgen, agen, mem)
    if (ok is None):
        return (None, dv)
    elif (dv is None):
        return (True, reverse(acc))
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        return xaire_packed_list(tail(dv), dgen, agen, mem, cons(head(dv), acc))
    else:
        return (None, [sym("trap"), "pair", "Expected pair"])

# Dereference argument values, reifying boxed f64 and preserving any VM arena-lifetime trap.
def xaire_packed_args(xs: XaaeAnyList, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, acc: XaaeAnyList):
    if (xs is None):
        return (True, reverse(acc))
    else:
        ok, dv = xaire_packed_deref(head(xs), dgen, agen, mem)
        if (ok is None):
            return (None, dv)
        else:
            return xaire_packed_args(tail(xs), dgen, agen, mem, cons(dv, acc))

# Recover the native error type name for a virtual value passed to the host as a wrapper.
# local
def xaire_virtual_type_name(v: Any, mem: XaaeMemMap) -> str | None:
    if al_truthy(xaire_tag_head_p(v, sym("xaire-clo"))):
        return "function"
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-struct"))):
        if al_equal(nth(1, v), "vec"):
            return "vec"
        else:
            return "struct"
    elif (al_truthy(xaire_tag_head_p(v, sym("xaire-fut"))) or
        al_truthy(xaire_tag_head_p(v, sym("xaire-hamt-fallback")))):
        return "object"
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-href"))):
        __xar_case_k = nth(2, v)
        if al_equal(__xar_case_k, 1):
            return "pair"
        elif al_equal(__xar_case_k, 2):
            return "string"
        elif al_equal(__xar_case_k, 3):
            return "symbol"
        elif al_equal(__xar_case_k, 4):
            return "function"
        elif al_equal(__xar_case_k, 6):
            return "integer"
        elif al_equal(__xar_case_k, 5):
            __xar_case_k_2 = xaire_href_hdr_kind(nth(1, v), mem)
            if al_equal(__xar_case_k_2, 56):
                return "f64-vec"
            elif al_equal(__xar_case_k_2, 72):
                return "pid"
            elif al_equal(__xar_case_k_2, 88):
                return "f32-vec"
            elif al_equal(__xar_case_k_2, 104):
                return "vec"
            elif al_equal(__xar_case_k_2, 120) or al_equal(__xar_case_k_2, 152):
                return "struct"
            elif al_equal(__xar_case_k_2, 136):
                return "i64-vec"
            elif al_equal(__xar_case_k_2, 168):
                return "map"
            elif al_equal(__xar_case_k_2, 184):
                return "i32-vec"
            elif al_equal(__xar_case_k_2, 200):
                return "slice"
            elif al_equal(__xar_case_k_2, 216):
                return "f64"
            elif al_equal(__xar_case_k_2, 248):
                return "u8-vec"
            else:
                return "object"
        else:
            return "object"
    elif al_truthy(else_):
        return None
    else:
        return None

# Run a checked host builtin and translate its native error into a catchable interpreter trap.
# !caps: !try
def xaire_packed_apply(rname: str, f, args: XaaeAnyList, astk: XaaeArenaStack, mem: XaaeMemMap):
    r = xa_try((lambda : f(*args)))
    if al_eq(r[0], sym("ok")):
        v = r[1]
        return (True, [
            (
                v
                if ((v is None) or symbolp(v) or al_truthy(xaire_fixnum_p(v)))
                else xaire_wrap_arena(v, astk)
            )
        ])
    else:
        raw = r[1]
        n = (al_len(raw) if stringp(raw) else 0)
        msg = (
            al_sub(raw, 0, al_wrap((n - 1)))
            if ((n > 0) and al_num_eq(al_at(raw, al_wrap((n - 1))), 10))
            else raw
        )
        kind = ("bounds" if (al_equal(msg, "Index out of bounds") or
            (stringp(msg) and
                (al_len(msg) >= 24) and
                al_equal(al_sub(msg, 0, 24), "Vector size out of range"))) else ("pair" if al_equal(msg, "Expected pair") else "type"))
        strbuf_op = al_or(string_eq_at(rname, 0, "rt_b_strbuf_"), lambda: string_eq_at(rname, 0, "rt_fbip_strbuf_"))
        prefix = "strbuf: expected builder, got "
        virtual_type = (
            xaire_virtual_type_name(head(args), mem)
            if (al_truthy(strbuf_op) and stringp(msg) and al_truthy(string_eq_at(msg, 0, prefix)))
            else None
        )
        return (None, [
            sym("trap"),
            kind,
            ((prefix + virtual_type + "\n") if al_truthy(virtual_type) else (raw if al_truthy(strbuf_op) else (msg if al_truthy(else_) else None)))
        ])

# Dispatch constructor and accessor calls through the same fallback for AIR-H, AIR-L and builtin closures.
# !caps: !try
def xaire_call_packed_rt(rname: str, spec, vals: XaaeAnyList, st: XaaeState):
    argc = head(spec)
    f = tail(spec)
    dgen = xaire_st_dgen(st)
    agen = xaire_st_agen(st)
    mem = xaire_st_mem(st)
    astk = xaire_st_astk(st)
    if (not al_num_eq(xaire_list_len(vals), argc)):
        return (None, [sym("trap"), "arity", (rname + " expects " + str(argc) + " args")])
    elif ((al_len(rname) >= 10) and
        al_equal(al_sub(rname, al_wrap((al_len(rname) - 10)), al_len(rname)), "_from_list")):
        ok, xs = xaire_packed_list(head(vals), dgen, agen, mem, None)
        if (ok is None):
            return (None, xs)
        else:
            ok2, elems = xaire_packed_args(xs, dgen, agen, mem, None)
            if (ok2 is None):
                return (None, elems)
            else:
                return xaire_packed_apply(rname, f, [elems], astk, mem)
    else:
        ok, args = xaire_packed_args(vals, dgen, agen, mem, None)
        if (ok is None):
            return (None, args)
        else:
            return xaire_packed_apply(rname, f, args, astk, mem)

# Recognize the same byte primitives from a direct runtime call or a first-class builtin closure.
def xaire_byte_op(key: str):
    match key:
        case "bytes-byte" | "rt_b_bytes_byte":
            return ["rt_b_bytes_byte", 1, sym("byte")]
        case "bytes-u32" | "rt_b_bytes_u32":
            return ["rt_b_bytes_u32", 1, sym("u32")]
        case "bytes-u64" | "rt_b_bytes_u64":
            return ["rt_b_bytes_u64", 1, sym("u64")]
        case "bytes-concat" | "rt_b_bytes_concat":
            return ["rt_b_bytes_concat", 1, sym("concat")]
        case "bytes-u32-at" | "rt_b_bytes_u32_at":
            return ["rt_b_bytes_u32_at", 2, sym("u32-at"), 4]
        case "bytes-u64-at" | "rt_b_bytes_u64_at":
            return ["rt_b_bytes_u64_at", 2, sym("u64-at"), 8]
        case "bytes-i64-at" | "rt_b_bytes_i64_at":
            return ["rt_b_bytes_i64_at", 2, sym("i64-at"), 8]
        case "bytes-patch-u32" | "rt_b_bytes_patch_u32":
            return ["rt_b_bytes_patch_u32", 3, sym("patch"), 4]
        case "bytes-skip-ws" | "rt_b_bytes_skip_ws":
            return ["rt_b_bytes_skip_ws", 2, sym("ws")]
        case "bytes-scan-atom" | "rt_b_bytes_scan_atom":
            return ["rt_b_bytes_scan_atom", 2, sym("atom")]
        case "bytes-find-byte" | "rt_b_bytes_find_byte":
            return ["rt_b_bytes_find_byte", 3, sym("find")]
        case "bytes-find-byte-in" | "rt_b_bytes_find_byte_in":
            return ["rt_b_bytes_find_byte_in", 4, sym("find-in")]
        case "bytes-find-json-special" | "rt_b_bytes_find_json_special":
            return ["rt_b_bytes_find_json_special", 3, sym("special")]
        case "bytes-skip-json-ws" | "rt_b_bytes_skip_json_ws":
            return ["rt_b_bytes_skip_json_ws", 3, sym("json-ws")]
        case "bytes-write-file" | "rt_b_bytes_write_file":
            return ["rt_b_bytes_write_file", 3, sym("write")]
        case _:
            return None

# Resolve the interpreted cons spine and each arena-wrapped string before concatenating.
def xaire_byte_concat(xs: Any, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeStrList):
    ok, rest = xaire_deref_mem(xs, dgen, mem)
    if (ok is None):
        return (None, rest)
    elif (rest is None):
        return (True, bytes_concat(reverse(acc)))
    elif ((not pairp(rest)) or al_truthy(xaire_raw_p(rest)) or al_truthy(xaire_special_val_p(rest))):
        return (None, [sym("trap"), "type", "Expected pair"])
    else:
        ok_item, item = xaire_deref_mem(head(rest), dgen, mem)
        if (ok_item is None):
            return (None, item)
        elif (not stringp(item)):
            return (None, [sym("trap"), "type", "Expected string"])
        else:
            return xaire_byte_concat(tail(rest), dgen, mem, cons(item, acc))

# Distinguish reader/patch range checks from scanner offsets (which clamp in the native primitive).
def xaire_byte_indexed(op: str, width: Any, text: str, args: XaaeAnyList, dgen: XaaeGenSet, astk: XaaeArenaStack, mem: XaaeMemMap):
    ok, i = xaire_deref_mem(head(args), dgen, mem)
    if (ok is None):
        return (None, i)
    elif ((not al_truthy(xaire_fixnum_p(i))) or
        (al_truthy(width) and ((i < 0) or ((i + width) > al_len(text))))):
        return (None, [sym("trap"), "bounds", "Index out of bounds"])
    elif al_eq(op, sym("ws")):
        return (True, [bytes_skip_ws(text, i)])
    elif al_eq(op, sym("atom")):
        return (True, [bytes_scan_atom(text, i)])
    elif al_eq(op, sym("patch")):
        ok_value, n = xaire_deref_mem(head(tail(args)), dgen, mem)
        if (ok_value is None):
            return (None, n)
        elif (not numberp(n)):
            return (None, [sym("trap"), "type", "Expected integer"])
        else:
            return (True, [xaire_wrap_arena(bytes_patch_u32(text, i, (n % 4294967296)), astk)])
    elif (al_eq(op, sym("find-in")) or al_eq(op, sym("special")) or al_eq(op, sym("json-ws"))):
        ok_end, end = xaire_deref_mem(head(tail(args)), dgen, mem)
        if (ok_end is None):
            return (None, end)
        elif (not al_truthy(xaire_fixnum_p(end))):
            return (None, [sym("trap"), "bounds", "Index out of bounds"])
        elif al_eq(op, sym("special")):
            return (True, [bytes_find_json_special(text, i, end)])
        elif al_eq(op, sym("json-ws")):
            return (True, [bytes_skip_json_ws(text, i, end)])
        else:
            ok_byte, n = xaire_deref_mem(nth(2, args), dgen, mem)
            if (ok_byte is None):
                return (None, n)
            elif (not al_truthy(xaire_fixnum_p(n))):
                return (None, [sym("trap"), "bounds", "Index out of bounds"])
            else:
                return (True, [bytes_find_byte_in(text, i, end, n)])
    elif al_eq(op, sym("find")):
        ok_byte, n = xaire_deref_mem(head(tail(args)), dgen, mem)
        if (ok_byte is None):
            return (None, n)
        elif (not al_truthy(xaire_fixnum_p(n))):
            return (None, [sym("trap"), "bounds", "Index out of bounds"])
        else:
            return (True, [bytes_find_byte(text, i, n)])
    else:
        n = (lambda __xar_k: (bytes_u32_at(text, i) if al_equal(__xar_k, sym("u32-at")) else (bytes_u64_at(text, i) if al_equal(__xar_k, sym("u64-at")) else bytes_i64_at(text, i))))(op)
        return (True, [(n if al_truthy(xaire_fixnum_p(n)) else xaire_wrap_arena(n, astk))])

# Interpret pure binary primitives without bypassing the interpreter's ban on host filesystem writes.
def xaire_call_byte_op(spec: XaaeAnyList, args: XaaeAnyList, st: XaaeState):
    rname = head(spec)
    arity = nth(1, spec)
    op = nth(2, spec)
    dgen = xaire_st_dgen(st)
    mem = xaire_st_mem(st)
    astk = xaire_st_astk(st)
    if (not al_num_eq(xaire_list_len(args), arity)):
        return (None, [sym("trap"), "arity", (rname + " expects " + str(arity) + " args")])
    elif al_eq(op, sym("write")):
        return (None, [sym("trap"), "cap", "bytes-write-file not permitted in interpreter"])
    elif al_eq(op, sym("concat")):
        ok, text = xaire_byte_concat(head(args), dgen, mem, None)
        if (ok is None):
            return (None, text)
        else:
            return (True, [xaire_wrap_arena(text, astk)])
    elif al_eq(op, sym("find-in")):
        ok_byte, n = xaire_deref_mem(nth(3, args), dgen, mem)
        if (ok_byte is None):
            return (None, n)
        elif (not al_truthy(xaire_fixnum_p(n))):
            return (None, [sym("trap"), "bounds", "Index out of bounds"])
        else:
            ok, v = xaire_deref_mem(head(args), dgen, mem)
            if (ok is None):
                return (None, v)
            elif (not stringp(v)):
                return (None, [sym("trap"), "type", "Expected string"])
            else:
                return xaire_byte_indexed(op, nth(3, spec), v, tail(args), dgen, astk, mem)
    else:
        ok, v = xaire_deref_mem(head(args), dgen, mem)
        if (ok is None):
            return (None, v)
        elif al_num_eq(arity, 1):
            if (not numberp(v)):
                return (None, [sym("trap"), "type", "Expected integer"])
            else:
                text = (lambda __xar_k: (bytes_byte((v % 256)) if al_equal(__xar_k, sym("byte")) else (bytes_u32((v % 4294967296)) if al_equal(__xar_k, sym("u32")) else bytes_u64((v % 18446744073709551616)))))(op)
                return (True, [(text if al_eq(op, sym("byte")) else xaire_wrap_arena(text, astk))])
        elif (not stringp(v)):
            return (None, [sym("trap"), "type", "Expected string"])
        else:
            return xaire_byte_indexed(op, nth(3, spec), v, tail(args), dgen, astk, mem)

# Reads a runtime operand without following references past the lifetime of their arena.
def xaire_deref_live_href(v: Any, dgen: XaaeGenSet, agen: XaaeIntMap):
    ok, dv = xaire_deref(v, dgen)
    if (al_truthy(ok) and al_truthy(xaire_tag_head_p(dv, sym("xaire-href")))):
        okl, res = xaire_check_addr_live(nth(1, dv), dgen, agen)
        if al_truthy(okl):
            return (True, dv)
        else:
            return (None, res)
    else:
        return (ok, dv)

# Recognizes a user pair after shallow dereferencing (including AIR-L heap cons cells).
def xaire_rt_pair_p(v: Any) -> bool:
    return (
        pairp(v) and
        (al_bool((not al_truthy(xaire_raw_p(v)))) and al_bool((not al_truthy(xaire_special_val_p(v)))))
    )

# Checks for a byte match using boxed source arguments and the public runtime errors.
def xaire_rt_string_eq_at(vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap):
    if (not al_num_eq(xaire_list_len(vals), 3)):
        return (None, [sym("trap"), "arity", "rt_b_string_eq_at expects 3 args"])
    else:
        ok1, s = xaire_deref_mem(nth(0, vals), dgen, mem)
        if (ok1 is None):
            return (None, s)
        else:
            ok2, i = xaire_deref_mem(nth(1, vals), dgen, mem)
            if (ok2 is None):
                return (None, i)
            else:
                ok3, pat = xaire_deref_mem(nth(2, vals), dgen, mem)
                if (ok3 is None):
                    return (None, pat)
                elif ((not stringp(s)) or (not stringp(pat))):
                    return (None, [sym("trap"), "type", "Expected string\n"])
                elif (not numberp(i)):
                    return (None, [sym("trap"), "type", "Expected integer\n"])
                else:
                    return (True, [((string_eq_at(s, i, pat) if (i >= 0) else None) if al_truthy(xaire_fixnum_p(i)) else None)])

# Validates each cons cell and string independently, retaining the original first element for singleton joins.
def xaire_rt_join_loop(xs, sep: str, dgen: XaaeGenSet, mem: XaaeMemMap, astk: XaaeArenaStack, first, rev: XaaeStrList):
    ok, v = xaire_deref_mem(xs, dgen, mem)
    if (ok is None):
        return (None, v)
    elif (v is None):
        return (True, [("" if (rev is None) else (first if (tail(rev) is None) else xaire_wrap_arena(string_join(reverse(rev), sep), astk)))])
    elif (not al_truthy(xaire_rt_pair_p(v))):
        return (None, [sym("trap"), "type", "Expected pair\n"])
    else:
        oks, s = xaire_deref(head(v), dgen)
        if (oks is None):
            return (None, s)
        elif (not stringp(s)):
            return (None, [sym("trap"), "type", "Expected string\n"])
        else:
            return xaire_rt_join_loop(tail(v), sep, dgen, mem, astk, (head(v) if (rev is None) else first), cons(s, rev))

# Validates separator and list elements for `rt_b_string_join` (both direct calls and closures).
def xaire_rt_string_join(vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, astk: XaaeArenaStack):
    if (not al_num_eq(xaire_list_len(vals), 2)):
        return (None, [sym("trap"), "arity", "rt_b_string_join expects 2 args"])
    else:
        ok, sep = xaire_deref(nth(1, vals), dgen)
        if (ok is None):
            return (None, sep)
        elif (not stringp(sep)):
            return (None, [sym("trap"), "type", "Expected string\n"])
        else:
            return xaire_rt_join_loop(head(vals), sep, dgen, mem, astk, None, None)

# Dispatches boxed sequence operations (`len`, `at`, `elt`), delegating packed vectors and slices to `xaire-call-packed-rt`.
# !caps: !try
def xaire_rt_sequence(rname: str, vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, st: XaaeState):
    len_p = al_equal(rname, "rt_b_len")
    elt_p = al_equal(rname, "rt_b_elt")
    n = (1 if al_truthy(len_p) else 2)
    if (not al_num_eq(xaire_list_len(vals), n)):
        return (None, [sym("trap"), "arity", (rname + " expects " + str(n) + " args")])
    else:
        ok, v = xaire_deref_live_href(head(vals), dgen, xaire_st_agen(st))
        if (ok is None):
            return (None, v)
        else:
            href = xaire_tag_head_p(v, sym("xaire-href"))
            addr = (nth(1, v) if al_truthy(href) else 0)
            hk = (
                xaire_href_hdr_kind(addr, mem)
                if (al_truthy(href) and al_num_eq(nth(2, v), 5) and (not (mem is None)))
                else None
            )
            hkm = (hk if numberp(hk) else -1)
            vec_like = (
                True
                if vecp(v)
                else al_or(
                    xaire_tag_head_p(v, sym("xaire-struct")),
                    lambda: (al_bool(al_num_eq(hkm, 104)) or (al_bool(al_num_eq(hkm, 120)) or al_bool(al_num_eq(hkm, 152))))
                )
            )
            list_like = (
                True
                if (v is None)
                else al_or(
                    xaire_rt_pair_p(v),
                    lambda: (al_bool(al_num_eq(nth(2, v), 1)) if al_truthy(href) else None)
                )
            )
            if al_truthy(len_p):
                if stringp(v):
                    return (True, [al_len(v)])
                elif al_truthy(slicep(v)):
                    return (True, [al_len(v)])
                elif mapp(v):
                    return (True, [xaire_map_count(v)])
                elif al_num_eq(hkm, 168):
                    return xaire_call_rt("rt_b_map_len", vals, st)
                elif (al_num_eq(hkm, 56) or
                    al_num_eq(hkm, 88) or
                    al_num_eq(hkm, 136) or
                    al_num_eq(hkm, 184) or
                    al_num_eq(hkm, 248)):
                    return (True, [xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))])
                elif al_num_eq(hkm, 200):
                    return (True, [xaire_unwrap_int(xaire_mem_load(mem, (addr + 24), "i64"))])
                elif isinstance(v, list):
                    return (True, [al_len(v)])
                elif isinstance(v, list):
                    return (True, [al_len(v)])
                elif isinstance(v, list):
                    return (True, [al_len(v)])
                elif isinstance(v, list):
                    return (True, [al_len(v)])
                elif isinstance(v, list):
                    return (True, [al_len(v)])
                elif al_truthy(vec_like):
                    return xaire_call_rt("rt_b_vec_len", vals, st)
                elif al_truthy(list_like):
                    return xaire_rt_list_length(v, dgen, mem, 0)
                else:
                    return (None, [
                        sym("trap"),
                        "type",
                        ("len expects str, vec, map, slice, or list, got " + xaire_rt_type_name(v, mem) + "\n")
                    ])
            elif stringp(v):
                return xaire_call_rt(("rt_b_string_ref" if al_truthy(elt_p) else "rt_b_char_code_at"), vals, st)
            elif al_truthy(vec_like):
                return xaire_call_rt("rt_b_vec_ref", vals, st)
            elif ((not al_truthy(elt_p)) and al_truthy(slicep(v))):
                return xaire_call_rt("rt_b_slice_ref", vals, st)
            elif ((not al_truthy(elt_p)) and isinstance(v, list)):
                return xaire_call_rt("rt_b_i64_vec_ref", vals, st)
            elif ((not al_truthy(elt_p)) and isinstance(v, list)):
                return xaire_call_rt("rt_b_f64_vec_ref", vals, st)
            elif ((not al_truthy(elt_p)) and isinstance(v, list)):
                return xaire_call_rt("rt_b_f32_vec_ref", vals, st)
            elif ((not al_truthy(elt_p)) and isinstance(v, list)):
                return xaire_call_rt("rt_b_i32_vec_ref", vals, st)
            elif ((not al_truthy(elt_p)) and isinstance(v, list)):
                return xaire_call_rt("rt_b_u8_vec_ref", vals, st)
            elif (al_truthy(list_like) or al_truthy(elt_p)):
                return xaire_call_rt("rt_b_nth", [nth(1, vals), v], st)
            else:
                return (None, [
                    sym("trap"),
                    "type",
                    ("at expects str, list, vec, typed vec, or slice, got " + xaire_rt_type_name(v, mem) + "\n")
                ])

# Names boxed values (including AIR-L heap f64, BigInt, and map hrefs) in polymorphic collection diagnostics.
def xaire_rt_type_name(v: Any, mem: XaaeMemMap) -> str:
    if numberp(v):
        return "integer"
    elif f64p(v):
        return "f64"
    elif symbolp(v):
        return "symbol"
    elif mapp(v):
        return "map"
    elif al_truthy(strbufp(v)):
        return "strbuf"
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-clo"))):
        return "function"
    elif al_truthy(xaire_tag_head_p(v, sym("xaire-href"))):
        tg = nth(2, v)
        if al_num_eq(tg, 6):
            return "integer"
        elif al_num_eq(tg, 4):
            return "function"
        elif (al_num_eq(tg, 5) and (not (mem is None))):
            hk = xaire_href_hdr_kind(nth(1, v), mem)
            if al_equal(hk, 216):
                return "f64"
            elif al_equal(hk, 168):
                return "map"
            elif al_equal(hk, 208):
                return "strbuf"
            else:
                return "object"
        else:
            return "object"
    else:
        return "object"

# Reads either field without losing access to virtual heap-backed pairs.
def xaire_rt_pair_field(v, car_p: bool, dgen: XaaeGenSet, mem: XaaeMemMap):
    ok, p = xaire_deref_mem(v, dgen, mem)
    if (ok is None):
        return (None, p)
    elif (p is None):
        return (True, None)
    elif (not al_truthy(xaire_rt_pair_p(p))):
        return (None, [sym("trap"), "type", "Expected pair\n"])
    else:
        return (True, (head(p) if al_truthy(car_p) else tail(p)))

# Implements pair accessors for both runtime calls and first-class closures.
def xaire_rt_accessor(rname: str, vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap):
    if (not al_num_eq(xaire_list_len(vals), 1)):
        return (None, [sym("trap"), "arity", (rname + " expects 1 arg")])
    else:
        ok, v = xaire_rt_pair_field(head(vals), (al_equal(rname, "rt_b_car") or (al_equal(rname, "rt_b_caar") or al_equal(rname, "rt_b_cdar"))), dgen, mem)
        if (ok is None):
            return (None, v)
        elif (al_equal(rname, "rt_b_car") or al_equal(rname, "rt_b_cdr")):
            return (True, [v])
        else:
            ok2, w = xaire_rt_pair_field(v, (al_equal(rname, "rt_b_caar") or al_equal(rname, "rt_b_cadr")), dgen, mem)
            if al_truthy(ok2):
                return (True, [w])
            else:
                return (None, w)

# Finds a member tail or association entry without copying it, preserving object identity.
def xaire_rt_list_search(needle, xs, assoc_p: bool, dgen: XaaeGenSet, mem: XaaeMemMap):
    ok, v = xaire_deref_mem(xs, dgen, mem)
    if (ok is None):
        return (None, v)
    elif (not al_truthy(xaire_rt_pair_p(v))):
        return (True, [None])
    else:
        oke, entry = (xaire_deref_mem(head(v), dgen, mem) if al_truthy(assoc_p) else (True, None))
        if (oke is None):
            return (None, entry)
        elif (al_truthy(assoc_p) and (not al_truthy(xaire_rt_pair_p(entry)))):
            return xaire_rt_list_search(needle, tail(v), assoc_p, dgen, mem)
        else:
            okm, hit = xaire_deep_equal_wl([cons(needle, (head(entry) if al_truthy(assoc_p) else head(v)))], dgen, mem)
            if (okm is None):
                return (None, hit)
            elif al_truthy(hit):
                return (True, [(head(v) if al_truthy(assoc_p) else xs)])
            else:
                return xaire_rt_list_search(needle, tail(v), assoc_p, dgen, mem)

# Moves a reversed prefix onto an arbitrary (possibly dotted) list tail.
def xaire_rt_append_prefix(rev: XaaeAnyList, tail_2):
    if (rev is None):
        return tail_2
    else:
        return xaire_rt_append_prefix(tail(rev), cons(head(rev), tail_2))

# Copies the cons prefixes of each argument except the final tail, which may be any value.
def xaire_rt_append_loop(cur, rest: XaaeAnyList, rev: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, astk: XaaeArenaStack):
    if (rest is None):
        return (True, [(cur if (rev is None) else xaire_wrap_arena(xaire_rt_append_prefix(rev, cur), astk))])
    else:
        ok, v = xaire_deref_mem(cur, dgen, mem)
        if (ok is None):
            return (None, v)
        elif al_truthy(xaire_rt_pair_p(v)):
            return xaire_rt_append_loop(tail(v), rest, cons(head(v), rev), dgen, mem, astk)
        else:
            return xaire_rt_append_loop(head(rest), tail(rest), rev, dgen, mem, astk)

# Applies the pure collection calls whose result can be represented as a host map or list.
def xaire_rt_map_op(rname: str, vals: XaaeAnyList, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, astk: XaaeArenaStack):
    keys_p = al_equal(rname, "rt_b_map_keys")
    pairs_p = al_equal(rname, "rt_b_map_from_pairs")
    merge_p = al_equal(rname, "rt_b_map_merge")
    n = (1 if (al_truthy(keys_p) or al_truthy(pairs_p)) else 2)
    if (not al_num_eq(xaire_list_len(vals), n)):
        return (None, [sym("trap"), "arity", (rname + " expects " + str(n) + " args")])
    elif al_truthy(pairs_p):
        return xaire_rt_map_pairs(head(vals), {}, dgen, agen, mem, astk)
    else:
        ok, m = xaire_deref_mem(head(vals), dgen, mem)
        if (ok is None):
            return (None, m)
        elif (not mapp(m)):
            return (None, [sym("trap"), "type", "Expected map\n"])
        elif al_truthy(keys_p):
            return (True, [xaire_wrap_arena(xaire_map_orig_keys(m), astk)])
        else:
            ok2, k = xaire_deref_mem(nth(1, vals), dgen, mem)
            if (ok2 is None):
                return (None, k)
            elif al_truthy(merge_p):
                if (not mapp(k)):
                    return (None, [sym("trap"), "type", "Expected map\n"])
                else:
                    return (True, [xaire_wrap_arena(xaire_map_merge(m, k), astk)])
            else:
                ok3, err = xaire_check_no_dead_wl([nth(1, vals)], dgen, agen)
                if al_truthy(ok3):
                    return (True, [xaire_wrap_arena(map_del(m, xaire_map_key(k, mem)), astk)])
                else:
                    return (None, err)

# Builds the map in source order so the last occurrence of each key wins.
def xaire_rt_map_pairs(xs, m: XaaeEnvMap, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, astk: XaaeArenaStack):
    ok, v = xaire_deref_mem(xs, dgen, mem)
    if (ok is None):
        return (None, v)
    elif (not al_truthy(xaire_rt_pair_p(v))):
        return (True, [xaire_wrap_arena(m, astk)])
    else:
        oke, entry = xaire_deref_mem(head(v), dgen, mem)
        if (oke is None):
            return (None, entry)
        elif (not al_truthy(xaire_rt_pair_p(entry))):
            return (None, [sym("trap"), "type", "Expected pair\n"])
        else:
            okc, err = xaire_check_no_dead_wl([head(entry)], dgen, agen)
            if (okc is None):
                return (None, err)
            else:
                okk, key = xaire_deref_mem(head(entry), dgen, mem)
                if al_truthy(okk):
                    return xaire_rt_map_pairs(tail(v), xaire_map_put_key(m, key, tail(entry), mem), dgen, agen, mem, astk)
                else:
                    return (None, key)

# Host closure sentinel substituted for VM closures during format-sexp/format-program so nested functions print as #<fn>.
def xaire_fmt_fn_sentinel(x):
    return x

# Unforgeable private closure tag marking pre-formatted opaque AIR-L heap values (e.g. kind-168 maps of any length).
def xaire_fmt_raw_tag(x):
    return cons(x, None)

# Formats non-structural tag-5 AIR-L heap objects (#<map:N>, packed vecs, pid, future, or #<obj>) in O(1).
def xaire_href_opaque_sexp(addr: Any, hk: int, mem: XaaeMemMap) -> str:
    if al_num_eq(hk, 168):
        mlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
        if (numberp(mlen) and (mlen >= 0)):
            return ("#<map:" + (number_to_string(mlen) + ">"))
        else:
            return "#<obj>"
    elif (al_num_eq(hk, 136) or
        al_num_eq(hk, 56) or
        al_num_eq(hk, 88) or
        al_num_eq(hk, 184) or
        al_num_eq(hk, 248)):
        vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
        pfx = ("#<i64-vec:" if al_num_eq(hk, 136) else ("#<f64-vec:" if al_num_eq(hk, 56) else ("#<f32-vec:" if al_num_eq(hk, 88) else ("#<i32-vec:" if al_num_eq(hk, 184) else "#<u8-vec:"))))
        if (numberp(vlen) and (vlen >= 0)):
            return (pfx + (number_to_string(vlen) + ">"))
        else:
            return "#<obj>"
    elif al_num_eq(hk, 176):
        return "#<future>"
    elif al_num_eq(hk, 72):
        pv = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
        if numberp(pv):
            u = xaire_uwrap(pv, 64)
            hi = al_div(u, 4294967296)
            lo = (u % 4294967296)
            return ("#<pid:" + (number_to_string(hi) + ("." + (number_to_string(lo) + ">"))))
        else:
            return "#<obj>"
    else:
        return "#<obj>"

# Walks a cons spine (host pairs or tag-1 heap hrefs) while checking arena liveness at each link.
# Returns (values ok elems-in-order dotted-tail), with dotted-tail nil for proper lists.
def xaire_reify_collect_spine(cur: Any, mem: XaaeMemMap, dgen: XaaeGenSet, agen: XaaeIntMap, rev_acc: XaaeAnyList):
    ok, dv = xaire_deref_live_href(cur, dgen, agen)
    if (ok is None):
        return (None, dv, None)
    elif (dv is None):
        return (True, reverse(rev_acc), None)
    elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and
        al_num_eq(nth(2, dv), 1) and
        (not (mem is None))):
        addr = nth(1, dv)
        return xaire_reify_collect_spine(xaire_mem_load(mem, (addr + 16), "val"), mem, dgen, agen, cons(xaire_mem_load(mem, (addr + 8), "val"), rev_acc))
    elif al_truthy(xaire_rt_pair_p(dv)):
        return xaire_reify_collect_spine(tail(dv), mem, dgen, agen, cons(head(dv), rev_acc))
    else:
        return (True, reverse(rev_acc), dv)

# Explicit-stack iterative state machine reifying VM wrappers, closures, and AIR-L heap values at arbitrary depth.
# Returns (values ok reified-val has-raw-p) without host-stack recursion.
def xaire_reify_sexp_loop(mode: str, v: Any, stk: XaaeAnyList, has_raw: bool, mem: XaaeMemMap, dgen: XaaeGenSet, agen: XaaeIntMap):
    if al_eq(mode, sym("enter")):
        ok, dv = xaire_deref_live_href(v, dgen, agen)
        if (ok is None):
            return (None, dv, None)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))):
            okc, err = xaire_check_no_dead_wl(nth(2, dv), dgen, agen)
            if (okc is None):
                return (None, err, None)
            else:
                return xaire_reify_sexp_loop(sym("ret"), xaire_fmt_fn_sentinel, stk, has_raw, mem, dgen, agen)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-fut"))):
            okc, err = xaire_check_no_dead_wl([nth(1, dv)], dgen, agen)
            if (okc is None):
                return (None, err, None)
            else:
                return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<future>"), stk, True, mem, dgen, agen)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
            sk = nth(1, dv)
            if (al_equal(sk, "vec") or al_equal(sk, "raw-f64-struct") or al_equal(sk, "raw-i64-struct")):
                items = nth(2, dv)
                if (items is None):
                    return xaire_reify_sexp_loop(sym("ret"), [], stk, has_raw, mem, dgen, agen)
                else:
                    return xaire_reify_sexp_loop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), None], stk), has_raw, mem, dgen, agen)
            else:
                return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, True, mem, dgen, agen)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))):
            addr = nth(1, dv)
            htag = nth(2, dv)
            if (al_num_eq(htag, 1) and (not (mem is None))):
                oks, elems, tail_2 = xaire_reify_collect_spine(dv, mem, dgen, agen, None)
                if (oks is None):
                    return (None, elems, None)
                else:
                    return xaire_reify_sexp_loop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), None, al_bool((not (tail_2 is None))), tail_2], stk), has_raw, mem, dgen, agen)
            elif al_num_eq(htag, 4):
                return xaire_reify_sexp_loop(sym("ret"), xaire_fmt_fn_sentinel, stk, has_raw, mem, dgen, agen)
            elif (al_num_eq(htag, 5) and (not (mem is None))):
                hk = xaire_href_hdr_kind(addr, mem)
                if (numberp(hk) and al_num_eq(hk, 104)):
                    vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
                    if (numberp(vlen) and (vlen >= 0)):
                        items = xaire_href_vec_to_list(mem, addr, 0, vlen, None)
                        if (items is None):
                            return xaire_reify_sexp_loop(sym("ret"), [], stk, has_raw, mem, dgen, agen)
                        else:
                            return xaire_reify_sexp_loop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), None], stk), has_raw, mem, dgen, agen)
                    else:
                        return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, True, mem, dgen, agen)
                elif (numberp(hk) and (al_num_eq(hk, 120) or al_num_eq(hk, 152))):
                    totb = xaire_href_totb(addr, mem)
                    if (totb >= 16):
                        fs = xaire_href_raw_struct_fields(mem, addr, 16, totb, al_bool(al_num_eq(hk, 120)), None)
                        return xaire_reify_sexp_loop(sym("enter"), xaire_mem_load(mem, (addr + 8), "val"), cons([sym("raw-struct"), fs], stk), has_raw, mem, dgen, agen)
                    else:
                        return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, True, mem, dgen, agen)
                elif (numberp(hk) and al_num_eq(hk, 216)):
                    return xaire_reify_sexp_loop(sym("ret"), xaire_unwrap_f64(xaire_mem_load(mem, (addr + 8), "f64")), stk, has_raw, mem, dgen, agen)
                elif numberp(hk):
                    return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, xaire_href_opaque_sexp(addr, hk, mem)), stk, True, mem, dgen, agen)
                else:
                    return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, True, mem, dgen, agen)
            elif (al_num_eq(htag, 6) and (not (mem is None))):
                iv = xaire_href_bigint_val(addr, mem)
                if numberp(iv):
                    return xaire_reify_sexp_loop(sym("ret"), iv, stk, has_raw, mem, dgen, agen)
                else:
                    return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, True, mem, dgen, agen)
            else:
                return xaire_reify_sexp_loop(sym("ret"), cons(xaire_fmt_raw_tag, "#<obj>"), stk, True, mem, dgen, agen)
        elif al_truthy(xaire_rt_pair_p(dv)):
            oks, elems, tail_2 = xaire_reify_collect_spine(dv, mem, dgen, agen, None)
            if (oks is None):
                return (None, elems, None)
            else:
                return xaire_reify_sexp_loop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), None, al_bool((not (tail_2 is None))), tail_2], stk), has_raw, mem, dgen, agen)
        elif vecp(dv):
            items = xaire_vec_to_list(dv)
            if (items is None):
                return xaire_reify_sexp_loop(sym("ret"), [], stk, has_raw, mem, dgen, agen)
            else:
                return xaire_reify_sexp_loop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), None], stk), has_raw, mem, dgen, agen)
        elif mapp(dv):
            okm, err = xaire_check_no_dead_wl([dv], dgen, agen)
            if (okm is None):
                return (None, err, None)
            else:
                return xaire_reify_sexp_loop(sym("ret"), xaire_map_plain(dv), stk, has_raw, mem, dgen, agen)
        else:
            return xaire_reify_sexp_loop(sym("ret"), dv, stk, has_raw, mem, dgen, agen)
    elif (stk is None):
        return (True, v, has_raw)
    else:
        fr = head(stk)
        rest = tail(stk)
        ftag = head(fr)
        if al_eq(ftag, sym("vec-items")):
            rem = nth(1, fr)
            ndone = cons(v, nth(2, fr))
            if (rem is None):
                return xaire_reify_sexp_loop(sym("ret"), xaire_list_to_vec(reverse(ndone)), rest, has_raw, mem, dgen, agen)
            else:
                return xaire_reify_sexp_loop(sym("enter"), head(rem), cons([sym("vec-items"), tail(rem), ndone], rest), has_raw, mem, dgen, agen)
        elif al_eq(ftag, sym("raw-struct")):
            return xaire_reify_sexp_loop(sym("ret"), xaire_list_to_vec(cons(v, nth(1, fr))), rest, has_raw, mem, dgen, agen)
        elif al_eq(ftag, sym("list-elems")):
            rem = nth(1, fr)
            ndone = cons(v, nth(2, fr))
            has_tail = nth(3, fr)
            raw_tail = nth(4, fr)
            if (not (rem is None)):
                return xaire_reify_sexp_loop(sym("enter"), head(rem), cons([sym("list-elems"), tail(rem), ndone, has_tail, raw_tail], rest), has_raw, mem, dgen, agen)
            elif al_truthy(has_tail):
                return xaire_reify_sexp_loop(sym("enter"), raw_tail, cons([sym("list-tail"), ndone], rest), has_raw, mem, dgen, agen)
            else:
                return xaire_reify_sexp_loop(sym("ret"), reverse(ndone), rest, has_raw, mem, dgen, agen)
        else:
            return xaire_reify_sexp_loop(sym("ret"), xaire_rt_append_prefix(nth(1, fr), v), rest, has_raw, mem, dgen, agen)

# Reifies VM wrappers, nested closures, and AIR-L heap objects iteratively for S-expression and program formatting.
def xaire_reify_sexp_val(v: Any, mem: XaaeMemMap, dgen: XaaeGenSet, agen: XaaeIntMap):
    return xaire_reify_sexp_loop(sym("enter"), v, None, None, mem, dgen, agen)

# Collects elements along a reified cons spine while stopping before any opaque `(xaire-fmt-raw-tag . text)` tail.
def xaire_collect_reified_pair(p: Any, acc: XaaeAnyList) -> tuple[XaaeAnyList, Any]:
    if (pairp(p) and (not al_eq(head(p), xaire_fmt_raw_tag))):
        return xaire_collect_reified_pair(tail(p), cons(head(p), acc))
    else:
        return cons(acc, p)

# Verifies that a reified host value is a nil-terminated proper list without treating raw-tag cells as pairs.
def xaire_reify_proper_list_p(xs: Any) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and (not al_eq(head(xs), xaire_fmt_raw_tag))):
        return xaire_reify_proper_list_p(tail(xs))
    else:
        return None

# Explicit-stack formatter matching native `format-sexp` at arbitrary nesting depth, including opaque AIR-L heap tags.
def xaire_format_sexp_loop(stk: XaaeFmtStk, out: XaaeStrList) -> str:
    if (stk is None):
        return bytes_concat(reverse(out))
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        item = tail(top)
        if al_num_eq(tag, 0):
            return xaire_format_sexp_loop(rem, cons(item, out))
        elif (pairp(item) and al_eq(head(item), xaire_fmt_raw_tag)):
            return xaire_format_sexp_loop(rem, cons(tail(item), out))
        elif pairp(item):
            col = xaire_collect_reified_pair(item, None)
            return xaire_format_sexp_loop(xaire_push_sep_items(reverse(head(col)), (
                cons(cons(0, ")"), rem)
                if (tail(col) is None)
                else cons(cons(0, " . "), cons(cons(1, tail(col)), cons(cons(0, ")"), rem)))
            )), cons("(", out))
        elif vecp(item):
            es = xaire_vec_to_list(item)
            return xaire_format_sexp_loop(xaire_push_sep_items(es, cons(cons(0, ")"), rem)), cons("#(", out))
        else:
            return xaire_format_sexp_loop(rem, cons(format_sexp(item), out))

# Formats a reified value into its canonical native S-expression string representation.
def xaire_format_sexp_reified(rv: Any) -> str:
    return xaire_format_sexp_loop([cons(1, rv)], None)

# Picks a lowercase alphanumeric prefix absent from `flat` so placeholder symbols cannot collide with program text.
def xaire_fresh_raw_prefix(flat: str, pfx: str) -> str:
    if (string_find(flat, pfx, 0) < 0):
        return pfx
    else:
        return xaire_fresh_raw_prefix(flat, (pfx + "x"))

# Replaces all occurrences of `needle` in `s` with `rep` tail-recursively.
def xaire_str_replace_loop(s: str, needle: str, rep: str, pos: int, acc: XaaeStrList) -> str:
    hit = string_find(s, needle, pos)
    if (hit < 0):
        return bytes_concat(reverse(cons(al_sub(s, pos, al_len(s)), acc)))
    else:
        return xaire_str_replace_loop(s, needle, rep, (hit + al_len(needle)), cons(rep, cons(al_sub(s, pos, hit), acc)))

# Substitutes recorded `(placeholder . raw-text)` pairs back into formatted program output.
def xaire_apply_raw_subs(text: str, subs: XaaePairList[str, str]) -> str:
    if (subs is None):
        return text
    else:
        pr = head(subs)
        return xaire_apply_raw_subs(xaire_str_replace_loop(text, head(pr), tail(pr), 0, None), tail(subs))

# Iteratively replaces `(xaire-fmt-raw-tag . text)` leaves with collision-free lowercase symbols for `format-program`.
def xaire_subst_raw_loop(mode: str, v: Any, stk: XaaeAnyList, pfx: str, idx: int, subs: XaaePairList[str, str]):
    if al_eq(mode, sym("enter")):
        if (pairp(v) and al_eq(head(v), xaire_fmt_raw_tag)):
            tok = (pfx + (number_to_string(idx) + "z"))
            return xaire_subst_raw_loop(sym("ret"), string_to_symbol(tok), stk, pfx, al_wrap((idx + 1)), cons(cons(tok, tail(v)), subs))
        elif pairp(v):
            col = xaire_collect_reified_pair(v, None)
            elems = reverse(head(col))
            tail_2 = tail(col)
            return xaire_subst_raw_loop(sym("enter"), head(elems), cons([sym("list-elems"), tail(elems), None, al_bool((not (tail_2 is None))), tail_2], stk), pfx, idx, subs)
        elif vecp(v):
            items = xaire_vec_to_list(v)
            if (items is None):
                return xaire_subst_raw_loop(sym("ret"), [], stk, pfx, idx, subs)
            else:
                return xaire_subst_raw_loop(sym("enter"), head(items), cons([sym("vec-items"), tail(items), None], stk), pfx, idx, subs)
        else:
            return xaire_subst_raw_loop(sym("ret"), v, stk, pfx, idx, subs)
    elif (stk is None):
        return (v, subs)
    else:
        fr = head(stk)
        rest = tail(stk)
        ftag = head(fr)
        if al_eq(ftag, sym("vec-items")):
            rem = nth(1, fr)
            ndone = cons(v, nth(2, fr))
            if (rem is None):
                return xaire_subst_raw_loop(sym("ret"), xaire_list_to_vec(reverse(ndone)), rest, pfx, idx, subs)
            else:
                return xaire_subst_raw_loop(sym("enter"), head(rem), cons([sym("vec-items"), tail(rem), ndone], rest), pfx, idx, subs)
        elif al_eq(ftag, sym("list-elems")):
            rem = nth(1, fr)
            ndone = cons(v, nth(2, fr))
            has_tail = nth(3, fr)
            raw_tail = nth(4, fr)
            if (not (rem is None)):
                return xaire_subst_raw_loop(sym("enter"), head(rem), cons([sym("list-elems"), tail(rem), ndone, has_tail, raw_tail], rest), pfx, idx, subs)
            elif al_truthy(has_tail):
                return xaire_subst_raw_loop(sym("enter"), raw_tail, cons([sym("list-tail"), ndone], rest), pfx, idx, subs)
            else:
                return xaire_subst_raw_loop(sym("ret"), reverse(ndone), rest, pfx, idx, subs)
        else:
            return xaire_subst_raw_loop(sym("ret"), xaire_rt_append_prefix(nth(1, fr), v), rest, pfx, idx, subs)

# Formats a reified proper list of forms via host `format-program`, preserving any opaque AIR-L heap summaries.
def xaire_format_program_reified(rv: Any, has_raw: bool) -> str:
    if (has_raw is None):
        return format_program(rv)
    else:
        pfx = xaire_fresh_raw_prefix(xaire_format_sexp_reified(rv), "xairerawtok")
        clean, subs = xaire_subst_raw_loop(sym("enter"), rv, None, pfx, 0, None)
        return xaire_apply_raw_subs(format_program(clean), subs)

# Runs public conversion, reader, and digest builtins on dereferenced arguments with source-style traps.
def xaire_rt_text_op(rname: str, vals: XaaeAnyList, dgen: XaaeGenSet, agen: XaaeIntMap, mem: XaaeMemMap, astk: XaaeArenaStack):
    hmac_p = al_equal(rname, "rt_b_hmac_sha256")
    n = (2 if al_truthy(hmac_p) else 1)
    op = head(vals)
    if (not al_num_eq(xaire_list_len(vals), n)):
        return (None, [sym("trap"), "arity", (rname + " expects " + str(n) + " args")])
    else:
        okl, lv = xaire_deref_live_href(op, dgen, agen)
        if (okl is None):
            return (None, lv)
        else:
            ok, v = xaire_deref_mem(lv, dgen, mem)
            if (ok is None):
                return (None, v)
            elif al_equal(rname, "rt_b_number_to_string"):
                if numberp(v):
                    return (True, [xaire_wrap_arena(number_to_string(v), astk)])
                else:
                    return (None, [sym("trap"), "type", "Expected integer\n"])
            elif al_equal(rname, "rt_b_symbol_to_string"):
                if ((v is None) or symbolp(v)):
                    return (True, [("nil" if (v is None) else symbol_to_string(v))])
                else:
                    return (None, [sym("trap"), "type", "Runtime type error\n"])
            elif (al_equal(rname, "rt_b_str") and stringp(v)):
                return (True, [op])
            elif (al_equal(rname, "rt_b_str") and
                (numberp(v) or f64p(v) or al_truthy(slicep(v)) or (v is None) or symbolp(v))):
                return (True, [xaire_wrap_arena(str(v), astk)])
            elif (al_equal(rname, "rt_b_format_sexp") or
                al_equal(rname, "rt_b_str") or
                al_equal(rname, "rt_b_format_program")):
                okc, err = xaire_check_no_dead_wl([op], dgen, agen)
                if (okc is None):
                    return (None, err)
                else:
                    okr, rv, has_raw = xaire_reify_sexp_val(op, mem, dgen, agen)
                    if (okr is None):
                        return (None, rv)
                    elif al_equal(rname, "rt_b_format_program"):
                        if al_truthy(xaire_reify_proper_list_p(rv)):
                            return (True, [xaire_wrap_arena(xaire_format_program_reified(rv, has_raw), astk)])
                        else:
                            return (None, [sym("trap"), "type", "Expected pair\n"])
                    else:
                        return (True, [xaire_wrap_arena(xaire_format_sexp_reified(rv), astk)])
            elif (not stringp(v)):
                return (None, [sym("trap"), "type", "Expected string\n"])
            elif al_equal(rname, "rt_b_parse_lisp"):
                r = xaire_safe_parse_lisp(v)
                if al_truthy(xaire_err_p(r)):
                    return (None, [sym("trap"), "user", tail(r)])
                else:
                    return (True, [xaire_wrap_arena(tail(r), astk)])
            elif al_truthy(hmac_p):
                ok2, s = xaire_deref_mem(nth(1, vals), dgen, mem)
                if (ok2 is None):
                    return (None, s)
                elif (not stringp(s)):
                    return (None, [sym("trap"), "type", "Expected string\n"])
                else:
                    return (True, [xaire_wrap_arena(hmac_sha256(v, s), astk)])
            else:
                return (True, [xaire_wrap_arena(sha256(v), astk)])

# Uses the host fixnum operations after checking source-level arity and operand types.
def xaire_rt_fx(op: str, vals: XaaeAnyList, dgen: XaaeGenSet):
    n = xaire_list_len(vals)
    unary = (al_bool(al_num_eq(n, 1)) and al_equal(op, "fx-"))
    if (not (al_truthy(unary) or al_num_eq(n, 2))):
        return (None, [sym("trap"), "arity", "Arity mismatch\n"])
    else:
        ok, vs = xaire_deref_list(vals, dgen, None)
        if (ok is None):
            return (None, vs)
        else:
            a = (0 if al_truthy(unary) else head(vs))
            b = (head(vs) if al_truthy(unary) else nth(1, vs))
            if (not (al_truthy(xaire_fixnum_p(a)) and al_truthy(xaire_fixnum_p(b)))):
                return (None, [sym("trap"), "type", "Expected integer\n"])
            elif (al_num_eq(b, 0) and (al_equal(op, "fx/") or al_equal(op, "fxmod"))):
                return (None, [sym("trap"), "div0", "Division by zero\n"])
            else:
                return (True, [(al_wrap((a + b)) if al_equal(op, "fx+") else (al_wrap((a - b)) if al_equal(op, "fx-") else (al_wrap((a * b)) if al_equal(op, "fx*") else (al_wrap((a // b)) if al_equal(op, "fx/") else ((a % b) if al_equal(op, "fxmod") else (al_bool((a < b)) if al_equal(op, "fx<") else (al_bool((a > b)) if al_equal(op, "fx>") else (al_bool((a <= b)) if al_equal(op, "fx<=") else (al_bool((a >= b)) if al_equal(op, "fx>=") else (al_bool(al_num_eq(a, b)) if al_equal(op, "fx=") else ((a & b) if al_equal(op, "fxand") else ((a | b) if al_equal(op, "fxor") else ((a ^ b) if al_equal(op, "fxxor") else (al_wrap((a << (b & 63))) if al_equal(op, "fxshl") else (a >> (b & 63))))))))))))))))])

# Maps each fixnum runtime entry point to its source-level builtin name.
def xaire_rt_fx_name(rname: str):
    if al_equal(rname, "rt_b_fx_add"):
        return "fx+"
    elif (al_equal(rname, "rt_b_fx_sub") or al_equal(rname, "rt_b_fx_sub_v")):
        return "fx-"
    elif al_equal(rname, "rt_b_fx_mul"):
        return "fx*"
    elif al_equal(rname, "rt_b_fx_div"):
        return "fx/"
    elif al_equal(rname, "rt_b_fx_mod"):
        return "fxmod"
    elif al_equal(rname, "rt_b_fx_lt"):
        return "fx<"
    elif al_equal(rname, "rt_b_fx_gt"):
        return "fx>"
    elif al_equal(rname, "rt_b_fx_le"):
        return "fx<="
    elif al_equal(rname, "rt_b_fx_ge"):
        return "fx>="
    elif al_equal(rname, "rt_b_fx_eq"):
        return "fx="
    elif al_equal(rname, "rt_b_fxand"):
        return "fxand"
    elif al_equal(rname, "rt_b_fxor"):
        return "fxor"
    elif al_equal(rname, "rt_b_fxxor"):
        return "fxxor"
    elif al_equal(rname, "rt_b_fxshl"):
        return "fxshl"
    elif al_equal(rname, "rt_b_fxshr"):
        return "fxshr"
    else:
        return None

# Runtime routine fallback for call.rt / tailcall.rt
# !caps: !try
def xaire_call_rt(rname: str, vals: XaaeAnyList, st: XaaeState):
    astk = xaire_st_astk(st)
    dgen = xaire_st_dgen(st)
    agen = xaire_st_agen(st)
    mem = xaire_st_mem(st)
    if (al_equal(rname, "rt_b_car") or
        al_equal(rname, "rt_b_cdr") or
        al_equal(rname, "rt_b_caar") or
        al_equal(rname, "rt_b_cadr") or
        al_equal(rname, "rt_b_cdar") or
        al_equal(rname, "rt_b_cddr")):
        return xaire_rt_accessor(rname, vals, dgen, mem)
    elif (al_equal(rname, "rt_b_len") or al_equal(rname, "rt_b_at") or al_equal(rname, "rt_b_elt")):
        return xaire_rt_sequence(rname, vals, dgen, mem, st)
    elif (al_equal(rname, "rt_b_member") or al_equal(rname, "rt_b_assoc")):
        if al_num_eq(xaire_list_len(vals), 2):
            return xaire_rt_list_search(head(vals), nth(1, vals), al_equal(rname, "rt_b_assoc"), dgen, mem)
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    elif al_equal(rname, "rt_b_append"):
        return xaire_rt_append_loop(head(vals), tail(vals), None, dgen, mem, astk)
    elif (al_equal(rname, "rt_b_map_keys") or
        al_equal(rname, "rt_b_map_del") or
        al_equal(rname, "rt_b_map_from_pairs") or
        al_equal(rname, "rt_b_map_merge")):
        return xaire_rt_map_op(rname, vals, dgen, agen, mem, astk)
    elif (al_equal(rname, "rt_b_str") or
        al_equal(rname, "rt_b_number_to_string") or
        al_equal(rname, "rt_b_symbol_to_string") or
        al_equal(rname, "rt_b_format_sexp") or
        al_equal(rname, "rt_b_format_program") or
        al_equal(rname, "rt_b_parse_lisp") or
        al_equal(rname, "rt_b_sha256") or
        al_equal(rname, "rt_b_hmac_sha256")):
        return xaire_rt_text_op(rname, vals, dgen, agen, mem, astk)
    elif al_equal(rname, "rt_b_future"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dc = xaire_deref(nth(0, vals), dgen)
            if (okd is None):
                return (None, dc)
            elif (not al_truthy(xaire_tag_head_p(dc, sym("xaire-clo")))):
                return (None, [sym("trap"), "type", "rt_b_future expects closure"])
            else:
                return (True, [xaire_wrap_arena(xaire_mk_fut(nth(0, vals)), astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_future expects 1 arg"])
    elif (al_equal(rname, "rt_b_futurep") or al_equal(rname, "rt_b_strbufp")):
        if al_num_eq(xaire_list_len(vals), 1):
            kind = ("strbuf" if al_equal(rname, "rt_b_strbufp") else "future")
            okk, res = xaire_val_is_kind_p(head(vals), kind, dgen, mem)
            if (okk is None):
                return (None, res)
            else:
                return (True, [(True if al_truthy(res) else None)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 1 arg")])
    elif (al_equal(rname, "rt_cons_slow") or al_equal(rname, "rt_b_cons")):
        if al_num_eq(xaire_list_len(vals), 2):
            return (True, [xaire_wrap_arena(cons(nth(0, vals), nth(1, vals)), astk)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    elif al_equal(rname, "rt_f64_box"):
        if al_num_eq(xaire_list_len(vals), 1):
            fv = xaire_unwrap_f64(nth(0, vals))
            if f64p(fv):
                return (True, [xaire_wrap_arena(fv, astk)])
            else:
                return (None, [sym("trap"), "type", "rt_f64_box expects f64"])
        else:
            return (None, [sym("trap"), "arity", "rt_f64_box expects 1 arg"])
    elif al_equal(rname, "rt_f64_unbox"):
        if al_num_eq(xaire_list_len(vals), 1):
            okf, fv = xaire_rt_unbox_f64(nth(0, vals), dgen, mem)
            if (okf is None):
                return (None, fv)
            else:
                return (True, [xaire_mk_f64(fv)])
        else:
            return (None, [sym("trap"), "arity", "rt_f64_unbox expects 1 arg"])
    elif (al_equal(rname, "rt_val_to_i64") or al_equal(rname, "rt_val_to_raw_i64")):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif (not numberp(dv)):
                return (None, [sym("trap"), "type", (rname + " expects integer")])
            elif ((dv < -9223372036854775808) or (dv > 9223372036854775807)):
                return (None, [
                    sym("trap"),
                    "overflow",
                    (
                        "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)"
                        if al_equal(rname, "rt_val_to_raw_i64")
                        else "rt_val_to_i64 integer out of i64 range"
                    )
                ])
            else:
                return (True, [xaire_mk_i64(dv)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 1 arg")])
    elif al_equal(rname, "rt_i64_to_val"):
        if al_num_eq(xaire_list_len(vals), 1):
            iv = xaire_unwrap_int(nth(0, vals))
            if numberp(iv):
                return (True, [(iv if al_truthy(xaire_fixnum_p(iv)) else xaire_wrap_arena(iv, astk))])
            else:
                return (None, [sym("trap"), "type", "rt_i64_to_val expects i64"])
        else:
            return (None, [sym("trap"), "arity", "rt_i64_to_val expects 1 arg"])
    elif al_equal(rname, "rt_w1d_in_nursery"):
        if al_num_eq(xaire_list_len(vals), 1):
            return (True, [xaire_mk_i64(0)])
        else:
            return (None, [sym("trap"), "arity", "rt_w1d_in_nursery expects 1 arg"])
    elif al_truthy(string_eq_at(rname, 0, "rt_b_fx")):
        op = xaire_rt_fx_name(rname)
        if (op is None):
            return (None, [sym("trap"), "user", ("unknown runtime routine: " + rname)])
        else:
            return xaire_rt_fx(op, vals, dgen)
    elif (al_equal(rname, "rt_b_f64_add") or
        al_equal(rname, "rt_b_f64_sub") or
        al_equal(rname, "rt_b_f64_mul") or
        al_equal(rname, "rt_b_f64_div")):
        if al_num_eq(xaire_list_len(vals), 2):
            ok1, fa = xaire_rt_unbox_f64(nth(0, vals), dgen, mem)
            if (ok1 is None):
                return (None, fa)
            else:
                ok2, fb = xaire_rt_unbox_f64(nth(1, vals), dgen, mem)
                if (ok2 is None):
                    return (None, fb)
                else:
                    r = ((fa + fb) if al_equal(rname, "rt_b_f64_add") else ((fa - fb) if al_equal(rname, "rt_b_f64_sub") else ((fa * fb) if al_equal(rname, "rt_b_f64_mul") else al_div(float(fa), float(fb)))))
                    return (True, [xaire_wrap_arena(r, astk)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    elif al_equal(rname, "rt_b_f64_sqrt"):
        if al_num_eq(xaire_list_len(vals), 1):
            ok1, fa = xaire_rt_unbox_f64(nth(0, vals), dgen, mem)
            if (ok1 is None):
                return (None, fa)
            else:
                return (True, [xaire_wrap_arena(f64sqrt(fa), astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_f64_sqrt expects 1 arg"])
    elif (al_equal(rname, "rt_b_f64_lt") or
        al_equal(rname, "rt_b_f64_gt") or
        al_equal(rname, "rt_b_f64_eq")):
        if al_num_eq(xaire_list_len(vals), 2):
            ok1, fa = xaire_rt_unbox_f64(nth(0, vals), dgen, mem)
            if (ok1 is None):
                return (None, fa)
            else:
                ok2, fb = xaire_rt_unbox_f64(nth(1, vals), dgen, mem)
                if (ok2 is None):
                    return (None, fb)
                else:
                    res = (al_bool((fa < fb)) if al_equal(rname, "rt_b_f64_lt") else (al_bool((fa > fb)) if al_equal(rname, "rt_b_f64_gt") else al_bool(al_num_eq(fa, fb))))
                    return (True, [(True if al_truthy(res) else None)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    elif (al_equal(rname, "rt_add2") or
        al_equal(rname, "rt_sub2") or
        al_equal(rname, "rt_mul2") or
        al_equal(rname, "rt_div2") or
        al_equal(rname, "rt_mod2") or
        al_equal(rname, "rt_b_add") or
        al_equal(rname, "rt_b_sub") or
        al_equal(rname, "rt_b_mul")):
        return xaire_rt_num_binop(rname, vals, dgen, astk, mem)
    elif (al_equal(rname, "rt_add2_fold") or
        al_equal(rname, "rt_sub2_fold") or
        al_equal(rname, "rt_mul2_fold")):
        return xaire_rt_num_binop(xaire_rt_fold_base(rname), vals, dgen, astk, mem)
    elif (al_equal(rname, "rt_b_lt") or
        al_equal(rname, "rt_b_le") or
        al_equal(rname, "rt_b_gt") or
        al_equal(rname, "rt_b_ge") or
        al_equal(rname, "rt_b_num_eq")):
        return xaire_rt_num_cmp(rname, vals, dgen, mem)
    elif al_equal(rname, "rt_b_equal"):
        if al_num_eq(xaire_list_len(vals), 2):
            oke, eqr = xaire_deep_equal_wl([cons(nth(0, vals), nth(1, vals))], dgen, mem)
            if (oke is None):
                return (None, eqr)
            else:
                return (True, [(True if al_truthy(eqr) else None)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_equal expects 2 args"])
    elif al_equal(rname, "rt_b_numberp"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif al_truthy(xaire_raw_p(dv)):
                return (True, [None])
            else:
                return (True, [(True if numberp(dv) else None)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_numberp expects 1 arg"])
    elif al_equal(rname, "rt_b_vec"):
        return (True, [xaire_wrap_arena(xaire_list_to_vec(vals), astk)])
    elif (al_equal(rname, "rt_b_vec_len") or al_equal(rname, "rt_b_length")):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            is_length = al_equal(rname, "rt_b_length")
            is_heap_vec = (
                (
                    al_bool(al_num_eq(nth(2, dv), 5))
                    if al_truthy(xaire_tag_head_p(dv, sym("xaire-href")))
                    else None
                )
                if al_truthy(okd)
                else None
            )
            addr = (nth(1, dv) if al_truthy(is_heap_vec) else 0)
            hk = (xaire_href_hdr_kind(addr, mem) if al_truthy(is_heap_vec) else None)
            if (okd is None):
                return (None, dv)
            elif vecp(dv):
                return (True, [al_len(dv)])
            elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
                return (True, [xaire_list_len(nth(2, dv))])
            elif al_equal(hk, 104):
                return (True, [xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))])
            elif (al_equal(hk, 120) or al_equal(hk, 152)):
                return (True, [al_div((xaire_href_totb(addr, mem) - 8), 8)])
            elif (al_truthy(is_length) and stringp(dv)):
                return (True, [al_len(dv)])
            elif al_truthy(is_length):
                return xaire_rt_list_length(dv, dgen, mem, 0)
            else:
                return (None, [sym("trap"), "type", "rt_b_vec_len expects vec or struct"])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 1 arg")])
    elif al_equal(rname, "rt_b_vec_ref"):
        if al_num_eq(xaire_list_len(vals), 2):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif vecp(dv):
                oki, idx = xaire_resolve_idx(nth(1, vals), al_len(dv), "rt_b_vec_ref")
                if (oki is None):
                    return (None, idx)
                else:
                    return (True, [al_vec_ref(dv, idx)])
            elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
                fs = nth(2, dv)
                oki, idx = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), "rt_b_vec_ref")
                if (oki is None):
                    return (None, idx)
                else:
                    return (True, [nth(idx, fs)])
            elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and al_num_eq(nth(2, dv), 5)):
                addr = nth(1, dv)
                hk = xaire_href_hdr_kind(addr, mem)
                if (numberp(hk) and al_num_eq(hk, 104)):
                    vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
                    oki, idx = xaire_resolve_idx(nth(1, vals), vlen, "rt_b_vec_ref")
                    if (oki is None):
                        return (None, idx)
                    else:
                        return (True, [xaire_mem_load(mem, (addr + 16 + (idx * 8)), "val")])
                elif (numberp(hk) and (al_num_eq(hk, 120) or al_num_eq(hk, 152))):
                    nfields = al_div((xaire_href_totb(addr, mem) - 8), 8)
                    oki, idx = xaire_resolve_idx(nth(1, vals), nfields, "rt_b_vec_ref")
                    if (oki is None):
                        return (None, idx)
                    elif al_num_eq(idx, 0):
                        return (True, [xaire_mem_load(mem, (addr + 8), "val")])
                    elif al_num_eq(hk, 120):
                        return (True, [xaire_wrap_arena(xaire_unwrap_f64(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "f64")), astk)])
                    else:
                        iv = xaire_unwrap_int(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "i64"))
                        return (True, [(iv if al_truthy(xaire_fixnum_p(iv)) else xaire_wrap_arena(iv, astk))])
                else:
                    return (None, [sym("trap"), "type", "rt_b_vec_ref expects vec or struct"])
            else:
                return (None, [sym("trap"), "type", "rt_b_vec_ref expects vec or struct"])
        else:
            return (None, [sym("trap"), "arity", "rt_b_vec_ref expects 2 args"])
    elif (al_equal(rname, "rt_b_vec_set") or al_equal(rname, "rt_fbip_vec_set")):
        if al_num_eq(xaire_list_len(vals), 3):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif vecp(dv):
                oki, idx = xaire_resolve_idx(nth(1, vals), al_len(dv), rname)
                if (oki is None):
                    return (None, idx)
                else:
                    return (True, [xaire_wrap_arena(vec_set(dv, idx, nth(2, vals)), astk)])
            elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
                fs = nth(2, dv)
                oki, idx = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), rname)
                if (oki is None):
                    return (None, idx)
                else:
                    return (True, [xaire_wrap_arena(xaire_mk_struct(nth(1, dv), xaire_list_set(fs, idx, nth(2, vals))), astk)])
            elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and al_num_eq(nth(2, dv), 5)):
                addr = nth(1, dv)
                hk = xaire_href_hdr_kind(addr, mem)
                if (numberp(hk) and al_num_eq(hk, 104)):
                    vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
                    oki, idx = xaire_resolve_idx(nth(1, vals), vlen, rname)
                    if (oki is None):
                        return (None, idx)
                    else:
                        nv = xaire_list_to_vec(xaire_href_vec_to_list(mem, addr, 0, vlen, None))
                        return (True, [xaire_wrap_arena(vec_set(nv, idx, nth(2, vals)), astk)])
                else:
                    return (None, [sym("trap"), "type", (rname + " expects vec or struct")])
            else:
                return (None, [sym("trap"), "type", (rname + " expects vec or struct")])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 3 args")])
    elif al_equal(rname, "rt_b_string_eq_at"):
        return xaire_rt_string_eq_at(vals, dgen, mem)
    elif al_equal(rname, "rt_b_string_join"):
        return xaire_rt_string_join(vals, dgen, mem, astk)
    elif al_equal(rname, "rt_b_string_length"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif stringp(dv):
                return (True, [al_len(dv)])
            else:
                return (None, [sym("trap"), "type", "rt_b_string_length expects string"])
        else:
            return (None, [sym("trap"), "arity", "rt_b_string_length expects 1 arg"])
    elif al_equal(rname, "rt_b_string_find"):
        return xaire_rt_string_find(vals, dgen)
    elif al_equal(rname, "rt_b_char_code_at"):
        if al_num_eq(xaire_list_len(vals), 2):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif (not stringp(dv)):
                return (None, [sym("trap"), "type", "rt_b_char_code_at expects string"])
            else:
                oki, idx = xaire_resolve_idx(nth(1, vals), al_len(dv), "rt_b_char_code_at")
                if (oki is None):
                    return (None, idx)
                else:
                    return (True, [al_at(dv, idx)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_char_code_at expects 2 args"])
    elif al_equal(rname, "rt_b_string_ref"):
        if al_num_eq(xaire_list_len(vals), 2):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif (not stringp(dv)):
                return (None, [sym("trap"), "type", "rt_b_string_ref expects string"])
            else:
                okf, iv = xaire_req_fixnum(nth(1, vals), dgen, "rt_b_string_ref")
                if (okf is None):
                    return (None, iv)
                else:
                    oki, idx = xaire_resolve_idx(iv, al_len(dv), "rt_b_string_ref")
                    if (oki is None):
                        return (None, idx)
                    else:
                        return (True, [xaire_wrap_arena(string_ref(dv, idx), astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_string_ref expects 2 args"])
    elif al_equal(rname, "rt_b_char_code"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif (not stringp(dv)):
                return (None, [sym("trap"), "type", "rt_b_char_code expects string"])
            else:
                return (True, [(0 if al_num_eq(al_len(dv), 0) else char_code(dv))])
        else:
            return (None, [sym("trap"), "arity", "rt_b_char_code expects 1 arg"])
    elif al_equal(rname, "rt_b_substring"):
        if al_num_eq(xaire_list_len(vals), 3):
            okd, ds = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, ds)
            elif (not stringp(ds)):
                return (None, [sym("trap"), "type", "rt_b_substring expects string"])
            else:
                ok1, s0 = xaire_req_fixnum(nth(1, vals), dgen, "rt_b_substring")
                if (ok1 is None):
                    return (None, s0)
                else:
                    ok2, e0 = xaire_req_fixnum(nth(2, vals), dgen, "rt_b_substring")
                    if (ok2 is None):
                        return (None, e0)
                    else:
                        slen = al_len(ds)
                        si = xaire_clamp_str_idx(s0, slen)
                        ei = xaire_clamp_str_idx(e0, slen)
                        return (True, [xaire_wrap_arena(("" if (ei <= si) else al_sub(ds, si, ei)), astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_substring expects 3 args"])
    elif al_equal(rname, "rt_b_string_downcase"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif (not stringp(dv)):
                return (None, [sym("trap"), "type", "rt_b_string_downcase expects string"])
            else:
                return (True, [xaire_wrap_arena(string_downcase(dv), astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_string_downcase expects 1 arg"])
    elif al_equal(rname, "rt_b_string_to_number"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif (not stringp(dv)):
                return (None, [sym("trap"), "type", "rt_b_string_to_number expects string"])
            else:
                iv = string_to_number(dv)
                return (True, [(iv if al_truthy(xaire_fixnum_p(iv)) else xaire_wrap_arena(iv, astk))])
        else:
            return (None, [sym("trap"), "arity", "rt_b_string_to_number expects 1 arg"])
    elif al_equal(rname, "rt_b_string_to_symbol"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif (not stringp(dv)):
                return (None, [sym("trap"), "type", "rt_b_string_to_symbol expects string"])
            else:
                return (True, [string_to_symbol(dv)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_string_to_symbol expects 1 arg"])
    elif al_equal(rname, "rt_b_sym"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif ((not (dv is None)) and symbolp(dv)):
                return (True, [dv])
            elif stringp(dv):
                return (True, [string_to_symbol(dv)])
            elif al_truthy(slicep(dv)):
                return (True, [string_to_symbol(slice_to_string(dv))])
            else:
                return (None, [sym("trap"), "type", "rt_b_sym expects symbol, string, or slice"])
        else:
            return (None, [sym("trap"), "arity", "rt_b_sym expects 1 arg"])
    elif al_equal(rname, "rt_b_int"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif al_truthy(xaire_raw_p(dv)):
                return (None, [sym("trap"), "type", "rt_b_int expects number, f64, or string"])
            elif (numberp(dv) and (not f64p(dv))):
                return (True, [(dv if al_truthy(xaire_fixnum_p(dv)) else xaire_wrap_arena(dv, astk))])
            elif stringp(dv):
                iv = string_to_number(dv)
                return (True, [(iv if al_truthy(xaire_fixnum_p(iv)) else xaire_wrap_arena(iv, astk))])
            elif f64p(dv):
                return xaire_rt_f64_to_int(dv, astk)
            else:
                return (None, [sym("trap"), "type", "rt_b_int expects number, f64, or string"])
        else:
            return (None, [sym("trap"), "arity", "rt_b_int expects 1 arg"])
    elif al_equal(rname, "rt_b_f64"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            elif al_truthy(xaire_raw_p(dv)):
                return (None, [sym("trap"), "type", "rt_b_f64 expects number or string"])
            elif f64p(dv):
                return (True, [xaire_wrap_arena(dv, astk)])
            elif numberp(dv):
                return (True, [xaire_wrap_arena(f64(dv), astk)])
            elif stringp(dv):
                return (True, [xaire_wrap_arena(f64(dv), astk)])
            else:
                return (None, [sym("trap"), "type", "rt_b_f64 expects number or string"])
        else:
            return (None, [sym("trap"), "arity", "rt_b_f64 expects 1 arg"])
    elif al_equal(rname, "rt_b_f64_to_int"):
        if al_num_eq(xaire_list_len(vals), 1):
            okf, fv = xaire_rt_unbox_f64(nth(0, vals), dgen, mem)
            if (okf is None):
                return (None, fv)
            else:
                return xaire_rt_f64_to_int(fv, astk)
        else:
            return (None, [sym("trap"), "arity", "rt_b_f64_to_int expects 1 arg"])
    elif al_equal(rname, "rt_b_f64_to_str"):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_live_href(nth(0, vals), dgen, agen)
            if (okd is None):
                return (None, dv)
            else:
                okf, fv = xaire_rt_unbox_f64(dv, dgen, mem)
                if al_truthy(okf):
                    return (True, [xaire_wrap_arena(f64_to_str(fv), astk)])
                elif (al_truthy(xaire_tag_head_p(fv, sym("trap"))) and al_equal(nth(1, fv), "type")):
                    return (None, [sym("trap"), "type", "Expected integer"])
                else:
                    return (None, fv)
        else:
            return (None, [sym("trap"), "arity", "rt_b_f64_to_str expects 1 arg"])
    elif al_equal(rname, "rt_f64_to_str_raw"):
        if al_num_eq(xaire_list_len(vals), 1):
            fv = xaire_unwrap_f64(nth(0, vals))
            if f64p(fv):
                return (True, [xaire_wrap_arena(f64_to_str(fv), astk)])
            else:
                return (None, [sym("trap"), "type", "rt_f64_to_str_raw expects f64"])
        else:
            return (None, [sym("trap"), "arity", "rt_f64_to_str_raw expects 1 arg"])
    elif al_equal(rname, "rt_b_nth"):
        if al_num_eq(xaire_list_len(vals), 2):
            okf, idx = xaire_req_fixnum(nth(0, vals), dgen, "rt_b_nth")
            if (okf is None):
                return (None, idx)
            elif (idx < 0):
                return (True, [None])
            else:
                return xaire_rt_nth_loop(idx, nth(1, vals), dgen, mem)
        else:
            return (None, [sym("trap"), "arity", "rt_b_nth expects 2 args"])
    elif al_equal(rname, "rt_b_reverse"):
        if al_num_eq(xaire_list_len(vals), 1):
            okr, revl = xaire_rt_reverse_loop(nth(0, vals), None, dgen, mem)
            if (okr is None):
                return (None, revl)
            else:
                return (True, [xaire_wrap_arena(revl, astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_reverse expects 1 arg"])
    elif (al_equal(rname, "rt_str_append2") or al_equal(rname, "rt_b_string_append")):
        if (al_equal(rname, "rt_str_append2") and (not al_num_eq(xaire_list_len(vals), 2))):
            return (None, [sym("trap"), "arity", "rt_str_append2 expects 2 args"])
        else:
            okd, dvals = xaire_deref_list(vals, dgen, None)
            if (okd is None):
                return (None, dvals)
            elif (not al_truthy(xaire_all_strs_p(dvals))):
                return (None, [sym("trap"), "type", (rname + " expects strings")])
            else:
                return (True, [xaire_wrap_arena(bytes_concat(dvals), astk)])
    elif al_equal(rname, "rt_b_make_map"):
        if al_num_eq(xaire_list_len(vals), 0):
            return (True, [xaire_wrap_arena({}, astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_b_make_map expects 0 args"])
    elif al_equal(rname, "rt_b_map_len"):
        if al_num_eq(xaire_list_len(vals), 1):
            okm, dm = xaire_deref_live_href(nth(0, vals), dgen, agen)
            if (okm is None):
                return (None, dm)
            elif mapp(dm):
                return (True, [xaire_map_count(dm)])
            elif (al_truthy(xaire_tag_head_p(dm, sym("xaire-href"))) and al_num_eq(nth(2, dm), 5)):
                addr = nth(1, dm)
                kind = xaire_href_hdr_kind(addr, mem)
                if (numberp(kind) and al_num_eq(kind, 168)):
                    return (True, [xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))])
                else:
                    return (None, [sym("trap"), "type", "Expected map"])
            else:
                return (None, [sym("trap"), "type", "Expected map"])
        else:
            return (None, [sym("trap"), "arity", "rt_b_map_len expects 1 arg"])
    elif (al_equal(rname, "rt_b_map_get") or
        al_equal(rname, "rt_b_map_get_sym_raw") or
        al_equal(rname, "rt_b_map_get_raw")):
        if al_num_eq(xaire_list_len(vals), 2):
            okd, dm = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dm)
            else:
                okc, err = xaire_check_no_dead_wl([nth(1, vals)], dgen, agen)
                if (okc is None):
                    return (None, err)
                else:
                    okd2, dk = xaire_deref_mem(nth(1, vals), dgen, mem)
                    if (okd2 is None):
                        return (None, dk)
                    elif (not mapp(dm)):
                        return (None, [sym("trap"), "type", (rname + " expects map")])
                    else:
                        return (True, [xaire_map_get_key(dm, dk, mem)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    elif (al_equal(rname, "rt_b_map_has") or
        al_equal(rname, "rt_b_map_has_sym_raw") or
        al_equal(rname, "rt_b_map_has_raw")):
        if al_num_eq(xaire_list_len(vals), 2):
            okd, dm = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dm)
            elif (not mapp(dm)):
                return (None, [sym("trap"), "type", (rname + " expects map")])
            else:
                okc, err = xaire_check_no_dead_wl([nth(1, vals)], dgen, agen)
                if (okc is None):
                    return (None, err)
                else:
                    okd2, dk = xaire_deref_mem(nth(1, vals), dgen, mem)
                    if (okd2 is None):
                        return (None, dk)
                    else:
                        return (True, [(True if (xaire_map_key(dk, mem) in dm) else None)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 2 args")])
    elif (al_equal(rname, "rt_b_map_put") or al_equal(rname, "rt_fbip_map_put")):
        if al_num_eq(xaire_list_len(vals), 3):
            okd, dm = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dm)
            else:
                okc, err = xaire_check_no_dead_wl([nth(1, vals)], dgen, agen)
                if (okc is None):
                    return (None, err)
                else:
                    okd2, dk = xaire_deref_mem(nth(1, vals), dgen, mem)
                    if (okd2 is None):
                        return (None, dk)
                    elif (not mapp(dm)):
                        return (None, [sym("trap"), "type", (rname + " expects map")])
                    else:
                        return (True, [xaire_wrap_arena(xaire_map_put_key(dm, dk, nth(2, vals), mem), astk)])
        else:
            return (None, [sym("trap"), "arity", (rname + " expects 3 args")])
    elif al_equal(rname, "rt_fbip_reverse"):
        if ((xaire_list_len(vals) < 1) or (xaire_list_len(vals) > 2)):
            return (None, [sym("trap"), "arity", "rt_fbip_reverse expects 1 or 2 args"])
        else:
            tail_2 = (nth(1, vals) if (xaire_list_len(vals) >= 2) else None)
            okr, revl = xaire_rev_append_deref(nth(0, vals), tail_2, dgen, mem)
            if (okr is None):
                return (None, revl)
            else:
                return (True, [xaire_wrap_arena(revl, astk)])
    elif al_equal(rname, "rt_slice_chk"):
        if al_num_eq(xaire_list_len(vals), 3):
            oks, rinfo = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
            if (oks is None):
                return (None, rinfo)
            else:
                return (True, [None])
        else:
            return (None, [sym("trap"), "arity", "rt_slice_chk expects 3 args"])
    elif al_equal(rname, "rt_str_range_to_str"):
        if al_num_eq(xaire_list_len(vals), 3):
            oks, rinfo = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
            if (oks is None):
                return (None, rinfo)
            else:
                return (True, [xaire_wrap_arena(al_sub((nth(0, rinfo)), nth(1, rinfo), nth(2, rinfo)), astk)])
        else:
            return (None, [sym("trap"), "arity", "rt_str_range_to_str expects 3 args"])
    elif al_equal(rname, "rt_str_range_to_sym"):
        if al_num_eq(xaire_list_len(vals), 3):
            oks, rinfo = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
            if (oks is None):
                return (None, rinfo)
            else:
                return (True, [string_to_symbol(al_sub((nth(0, rinfo)), nth(1, rinfo), nth(2, rinfo)))])
        else:
            return (None, [sym("trap"), "arity", "rt_str_range_to_sym expects 3 args"])
    elif al_equal(rname, "rt_map_get_str_range"):
        if al_num_eq(xaire_list_len(vals), 4):
            okm, dm = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okm is None):
                return (None, dm)
            elif (not mapp(dm)):
                return (None, [sym("trap"), "type", "rt_map_get_str_range expects map"])
            else:
                oks, rinfo = xaire_check_str_range(nth(1, vals), nth(2, vals), nth(3, vals), dgen, rname)
                if (oks is None):
                    return (None, rinfo)
                else:
                    return (True, [xaire_mkv_val(dm.get(al_sub((nth(0, rinfo)), nth(1, rinfo), nth(2, rinfo))))])
        else:
            return (None, [sym("trap"), "arity", "rt_map_get_str_range expects 4 args"])
    elif al_equal(rname, "rt_str_range_eq"):
        if al_num_eq(xaire_list_len(vals), 4):
            oks, rinfo = xaire_check_str_range(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
            if (oks is None):
                return (None, rinfo)
            else:
                ok4, d4 = xaire_deref(nth(3, vals), dgen)
                if (ok4 is None):
                    return (None, d4)
                elif (stringp(d4) or al_truthy(slicep(d4))):
                    s4 = (slice_to_string(d4) if al_truthy(slicep(d4)) else d4)
                    return (True, [(True if al_equal(al_sub((nth(0, rinfo)), nth(1, rinfo), nth(2, rinfo)), s4) else None)])
                else:
                    return (True, [None])
        else:
            return (None, [sym("trap"), "arity", "rt_str_range_eq expects 4 args"])
    elif al_equal(rname, "rt_b_put"):
        if al_num_eq(xaire_list_len(vals), 3):
            okd, coll = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, coll)
            elif mapp(coll):
                okc, err = xaire_check_no_dead_wl([nth(1, vals)], dgen, agen)
                if (okc is None):
                    return (None, err)
                else:
                    ok2, dk = xaire_deref_mem(nth(1, vals), dgen, mem)
                    if (ok2 is None):
                        return (None, dk)
                    else:
                        return (True, [xaire_wrap_arena(xaire_map_put_key(coll, dk, nth(2, vals), mem), astk)])
            elif vecp(coll):
                oki, idx = xaire_resolve_idx(nth(1, vals), al_len(coll), "rt_b_put")
                if (oki is None):
                    return (None, idx)
                else:
                    return (True, [xaire_wrap_arena(vec_set(coll, idx, nth(2, vals)), astk)])
            elif (isinstance(coll, list) or
                isinstance(coll, list) or
                isinstance(coll, list) or
                isinstance(coll, list) or
                isinstance(coll, list)):
                return xaire_call_packed_rt(rname, cons(3, put), vals, st)
            else:
                return (None, [sym("trap"), "type", "rt_b_put expects map or vec"])
        else:
            return (None, [sym("trap"), "arity", "rt_b_put expects 3 args"])
    else:
        pspec = xaire_packed_rt_spec(rname)
        if (not (pspec is None)):
            return xaire_call_packed_rt(rname, pspec, vals, st)
        else:
            bspec = xaire_byte_op(rname)
            if (bspec is None):
                return (None, [sym("trap"), "user", ("unknown runtime routine: " + rname)])
            else:
                return xaire_call_byte_op(bspec, vals, st)

# Checks that every element in a list is a host number.
def xaire_all_nums_p(xs: XaaeAnyList) -> bool:
    return xaire_list_every((lambda x: numberp(x)), xs)

# Checks that every element in a list is a host string for string concatenation routines.
def xaire_all_strs_p(xs: XaaeAnyList) -> bool:
    return xaire_list_every((lambda x: stringp(x)), xs)

# Dereferences every element of a list against `dead-gens`, trapping immediately on any dead arena object.
def xaire_deref_list(xs: XaaeAnyList, dead_gens: XaaeGenSet, acc: XaaeAnyList) -> tuple[bool, Any]:
    if (xs is None):
        return (True, reverse(acc))
    else:
        ok, dv = xaire_deref(head(xs), dead_gens)
        if (ok is None):
            return (None, dv)
        else:
            return xaire_deref_list(tail(xs), dead_gens, cons(dv, acc))

# Check integer index (raw i64 or val int) and support negative indexing
def xaire_resolve_idx(iv: Any, len_n: int, opname: str):
    idx = xaire_unwrap_strict_int(iv)
    if (idx is None):
        return (None, [sym("trap"), "type", (opname + ": index must be integer")])
    else:
        idx1 = ((len_n + idx) if (idx < 0) else idx)
        if ((idx1 < 0) or (idx1 >= len_n)):
            return (None, [
                sym("trap"),
                "bounds",
                (opname + ": index " + (str(idx) + (" out of bounds [0.." + (str(len_n) + ")"))))
            ])
        else:
            return (True, idx1)

# Evaluate generic AIR-H arithmetic with the same integer/f64 split as native code.
def xaire_eval_h_num_op(op: str, a: Any, b: Any, astk: XaaeArenaStack):
    if (f64p(a) and f64p(b) and (not al_equal(op, "h.mod"))):
        return (True, xaire_boxed_f64_binop(op, a, b, astk))
    elif ((not numberp(a)) or (not numberp(b))):
        return (None, [sym("trap"), "type", (op + ": expected integer operands")])
    elif al_equal(op, "h.add"):
        r = (a + b)
        return (True, (r if al_truthy(xaire_fixnum_p(r)) else xaire_wrap_arena(r, astk)))
    elif al_equal(op, "h.sub"):
        r = (a - b)
        return (True, (r if al_truthy(xaire_fixnum_p(r)) else xaire_wrap_arena(r, astk)))
    elif al_equal(op, "h.mul"):
        r = (a * b)
        return (True, (r if al_truthy(xaire_fixnum_p(r)) else xaire_wrap_arena(r, astk)))
    elif al_equal(op, "h.div"):
        if al_num_eq(b, 0):
            return (None, [sym("trap"), "div0", "h.div division by zero"])
        else:
            r = al_div(a, b)
            return (True, (r if al_truthy(xaire_fixnum_p(r)) else xaire_wrap_arena(r, astk)))
    elif al_equal(op, "h.mod"):
        if al_num_eq(b, 0):
            return (None, [sym("trap"), "div0", "h.mod division by zero"])
        else:
            r = (a % b)
            return (True, (r if al_truthy(xaire_fixnum_p(r)) else xaire_wrap_arena(r, astk)))
    else:
        return (None, [sym("trap"), "user", ("unknown h num op " + op)])

# Evaluates 61-bit wrapping fixnum arithmetic and bitwise/shift-mod-64 ops (`h.fx.*`), trapping on non-fixnums or div0.
def xaire_eval_h_fx_op(op: str, a: Any, b: Any):
    if ((not al_truthy(xaire_fixnum_p(a))) or (not al_truthy(xaire_fixnum_p(b)))):
        return (None, [sym("trap"), "type", (op + ": expected fixnum operands")])
    elif al_equal(op, "h.fx.add"):
        return (True, xaire_fx_wrap((a + b)))
    elif al_equal(op, "h.fx.sub"):
        return (True, xaire_fx_wrap((a - b)))
    elif al_equal(op, "h.fx.mul"):
        return (True, xaire_fx_wrap((a * b)))
    elif al_equal(op, "h.fx.div"):
        if al_num_eq(b, 0):
            return (None, [sym("trap"), "div0", "h.fx.div division by zero"])
        else:
            return (True, xaire_fx_wrap(al_div(a, b)))
    elif al_equal(op, "h.fx.mod"):
        if al_num_eq(b, 0):
            return (None, [sym("trap"), "div0", "h.fx.mod division by zero"])
        else:
            return (True, xaire_fx_wrap((a % b)))
    elif al_equal(op, "h.fx.and"):
        return (True, (a & b))
    elif al_equal(op, "h.fx.or"):
        return (True, (a | b))
    elif al_equal(op, "h.fx.xor"):
        return (True, (a ^ b))
    elif al_equal(op, "h.fx.shl"):
        return (True, al_wrap((a << ((b & 63) & 63))))
    elif al_equal(op, "h.fx.shr"):
        return (True, (a >> ((b & 63) & 63)))
    else:
        return (None, [sym("trap"), "user", ("unknown h.fx op " + op)])

# Evaluate AIR-H identity, deep equality, and fixnum or generic numeric comparisons.
def xaire_eval_h_cmp(op: str, a: Any, b: Any, dead_gens: XaaeGenSet, mem: XaaeMemMap):
    if al_equal(op, "h.eq"):
        res = ((al_bool(al_num_eq(nth(1, a), nth(1, b))) and al_bool(al_num_eq(nth(2, a), nth(2, b)))) if (al_truthy(xaire_tag_head_p(a, sym("xaire-href"))) and
            al_truthy(xaire_tag_head_p(b, sym("xaire-href")))) else al_eq(a, b))
        return (True, xaire_mk_b1(res))
    elif al_equal(op, "h.ne"):
        res = ((al_bool(al_num_eq(nth(1, a), nth(1, b))) and al_bool(al_num_eq(nth(2, a), nth(2, b)))) if (al_truthy(xaire_tag_head_p(a, sym("xaire-href"))) and
            al_truthy(xaire_tag_head_p(b, sym("xaire-href")))) else al_eq(a, b))
        return (True, xaire_mk_b1(al_bool((not al_truthy(res)))))
    elif al_equal(op, "h.equal"):
        oke, eqr = xaire_deep_equal_wl([cons(a, b)], dead_gens, mem)
        if (oke is None):
            return (None, eqr)
        else:
            return (True, xaire_mk_b1(eqr))
    elif (al_equal(op, "h.fx.eq") or
        al_equal(op, "h.fx.lt") or
        al_equal(op, "h.fx.le") or
        al_equal(op, "h.fx.gt") or
        al_equal(op, "h.fx.ge")):
        if ((not al_truthy(xaire_fixnum_p(a))) or (not al_truthy(xaire_fixnum_p(b)))):
            return (None, [sym("trap"), "type", (op + ": expected fixnum operands")])
        else:
            return (True, xaire_mk_b1((al_bool(al_num_eq(a, b)) if al_equal(op, "h.fx.eq") else (al_bool((a < b)) if al_equal(op, "h.fx.lt") else (al_bool((a <= b)) if al_equal(op, "h.fx.le") else (al_bool((a > b)) if al_equal(op, "h.fx.gt") else (al_bool((a >= b)) if al_equal(op, "h.fx.ge") else None)))))))
    else:
        oka, aa = xaire_deref_mem(a, dead_gens, mem)
        okb, bb = xaire_deref_mem(b, dead_gens, mem)
        if (oka is None):
            return (None, aa)
        elif (okb is None):
            return (None, bb)
        elif (numberp(aa) and numberp(bb)):
            return (True, xaire_mk_b1((al_bool(al_num_eq(aa, bb)) if al_equal(op, "h.num.eq") else (al_bool((aa < bb)) if al_equal(op, "h.lt") else (al_bool((aa <= bb)) if al_equal(op, "h.le") else (al_bool((aa > bb)) if al_equal(op, "h.gt") else (al_bool((aa >= bb)) if al_equal(op, "h.ge") else None)))))))
        elif ((al_equal(op, "h.num.eq") or al_equal(op, "h.lt") or al_equal(op, "h.gt")) and
            f64p(aa) and
            f64p(bb)):
            return (True, xaire_mk_b1(xaire_boxed_f64_cmp(op, aa, bb)))
        else:
            return (None, [sym("trap"), "type", (op + ": expected integer operands")])

# Evaluates width-masked AIR-L binary integer ops, including `l.sdiv`/`l.srem` INT64_MIN/-1
# edge cases, 128-bit high-half multiplies (`l.mulh`/`l.umulh`), and `l.rotr32`.
def xaire_eval_l_int2(op: str, a: Any, b: Any, w: int):
    if al_equal(op, "l.add"):
        return (True, xaire_mk_int_typed((a + b), ("i64" if al_num_eq(w, 64) else ("i" + str(w)))))
    elif al_equal(op, "l.sub"):
        return (True, xaire_mk_int_typed((a - b), ("i64" if al_num_eq(w, 64) else ("i" + str(w)))))
    elif al_equal(op, "l.mul"):
        return (True, xaire_mk_int_typed((a * b), ("i64" if al_num_eq(w, 64) else ("i" + str(w)))))
    elif al_equal(op, "l.and"):
        return (True, xaire_mk_int_typed(xaire_u64_and(a, b), ("i64" if al_num_eq(w, 64) else ("i" + str(w)))))
    elif al_equal(op, "l.or"):
        return (True, xaire_mk_int_typed(xaire_u64_or(a, b), ("i64" if al_num_eq(w, 64) else ("i" + str(w)))))
    elif al_equal(op, "l.xor"):
        return (True, xaire_mk_int_typed(xaire_u64_xor(a, b), ("i64" if al_num_eq(w, 64) else ("i" + str(w)))))
    elif al_equal(op, "l.shl"):
        k = (b % 64)
        res = xaire_int_wrap((xaire_uwrap(a, w) * xaire_pow2(k)), w)
        return (True, xaire_mk_i64(res))
    elif al_equal(op, "l.shr"):
        k = (b % 64)
        res = xaire_int_wrap(al_div(xaire_uwrap(a, w), xaire_pow2(k)), w)
        return (True, xaire_mk_i64(res))
    elif al_equal(op, "l.sar"):
        k = (b % 64)
        res = xaire_int_wrap(al_div(xaire_int_wrap(a, w), xaire_pow2(k)), w)
        return (True, xaire_mk_i64(res))
    elif al_equal(op, "l.sdiv"):
        sa = xaire_int_wrap(a, w)
        sb = xaire_int_wrap(b, w)
        wmin = (0 - xaire_pow2((w - 1)))
        if al_num_eq(sb, 0):
            return (None, [sym("trap"), "div0", "l.sdiv division by zero"])
        elif (al_num_eq(sa, wmin) and al_num_eq(sb, -1)):
            return (True, xaire_mk_i64(wmin))
        else:
            return (True, xaire_mk_i64(xaire_int_wrap(xaire_trunc_div(sa, sb), w)))
    elif al_equal(op, "l.srem"):
        sa = xaire_int_wrap(a, w)
        sb = xaire_int_wrap(b, w)
        wmin = (0 - xaire_pow2((w - 1)))
        if al_num_eq(sb, 0):
            return (None, [sym("trap"), "div0", "l.srem division by zero"])
        elif (al_num_eq(sa, wmin) and al_num_eq(sb, -1)):
            return (True, xaire_mk_i64(0))
        else:
            return (True, xaire_mk_i64(xaire_int_wrap(xaire_trunc_rem(sa, sb), w)))
    elif al_equal(op, "l.udiv"):
        ua = xaire_uwrap(a, w)
        ub = xaire_uwrap(b, w)
        if al_num_eq(ub, 0):
            return (None, [sym("trap"), "div0", "l.udiv division by zero"])
        else:
            return (True, xaire_mk_i64(xaire_int_wrap(al_div(ua, ub), w)))
    elif al_equal(op, "l.urem"):
        ua = xaire_uwrap(a, w)
        ub = xaire_uwrap(b, w)
        if al_num_eq(ub, 0):
            return (None, [sym("trap"), "div0", "l.urem division by zero"])
        else:
            return (True, xaire_mk_i64(xaire_int_wrap((ua % ub), w)))
    elif al_equal(op, "l.mulh"):
        prod = (xaire_i64_wrap(a) * xaire_i64_wrap(b))
        return (True, xaire_mk_i64(xaire_i64_wrap(al_div(prod, xaire_u64_mod()))))
    elif al_equal(op, "l.umulh"):
        prod = (xaire_uwrap(a, 64) * xaire_uwrap(b, 64))
        return (True, xaire_mk_i64(xaire_i64_wrap(al_div(prod, xaire_u64_mod()))))
    elif al_equal(op, "l.rotr32"):
        return (True, xaire_mk_i64(xaire_rotr32(a, b, w)))
    else:
        return (None, [sym("trap"), "user", ("unknown l int2 op " + op)])

# Maps a host boxed tag-5 value (vec, struct, map, f64, typed vecs, etc.) to its Alien heap header subtag byte.
def xaire_host_tag5_subtag(dv):
    if vecp(dv):
        return 104
    elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
        ki = xaire_kind_info(nth(1, dv))
        if (ki is None):
            return 104
        else:
            return nth(0, ki)
    elif mapp(dv):
        return 168
    elif f64p(dv):
        return 216
    elif al_truthy(slicep(dv)):
        return 200
    elif al_truthy(strbufp(dv)):
        return 208
    elif isinstance(dv, list):
        return 56
    elif isinstance(dv, list):
        return 88
    elif isinstance(dv, list):
        return 136
    elif isinstance(dv, list):
        return 184
    elif isinstance(dv, list):
        return 248
    elif al_truthy(pidp(dv)):
        return 72
    elif (al_truthy(futurep(dv)) or al_truthy(xaire_tag_head_p(dv, sym("xaire-fut")))):
        return 176
    else:
        return None

# Fast-path `l.load*` over host-represented boxed values (pairs, closures, f64, vecs, strings, maps, headers at -5).
def xaire_host_load_shortcut(op: str, mty: Any, base: Any, off: Any, dgen: XaaeGenSet):
    if (not (al_equal(op, "l.load") or al_equal(op, "l.load.imm") or al_equal(op, "l.load.vol"))):
        return (None, None)
    else:
        okd, dv = xaire_deref(base, dgen)
        if (okd is None):
            return (sym("err"), dv)
        elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
            if al_num_eq(off, 7):
                return (True, head(dv))
            elif al_num_eq(off, 15):
                return (True, tail(dv))
            else:
                return (None, None)
        elif al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))):
            if ((off >= 36) and al_num_eq(((off - 36) % 8), 0)):
                idx = al_div((off - 36), 8)
                caps = nth(2, dv)
                if ((idx >= 0) and (idx < xaire_list_len(caps))):
                    return (True, nth(idx, caps))
                else:
                    return (None, None)
            else:
                return (None, None)
        elif (f64p(dv) and al_num_eq(off, 3)):
            return (True, xaire_mk_f64(dv))
        elif (vecp(dv) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(al_len(dv)))
        elif (vecp(dv) and (off >= 11) and al_num_eq(((off - 11) % 8), 0)):
            idx = al_div((off - 11), 8)
            if ((idx >= 0) and (idx < al_len(dv))):
                return (True, al_vec_ref(dv, idx))
            else:
                return (None, None)
        elif (isinstance(dv, list) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(al_len(dv)))
        elif (isinstance(dv, list) and
            al_equal(mty, "i64") and
            (off >= 11) and
            al_num_eq(((off - 11) % 8), 0)):
            idx = al_div((off - 11), 8)
            if ((idx >= 0) and (idx < al_len(dv))):
                return (True, xaire_mk_i64(al_vec_ref(dv, idx)))
            else:
                return (None, None)
        elif (isinstance(dv, list) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(al_len(dv)))
        elif (isinstance(dv, list) and
            al_equal(mty, "f64") and
            (off >= 11) and
            al_num_eq(((off - 11) % 8), 0)):
            idx = al_div((off - 11), 8)
            if ((idx >= 0) and (idx < al_len(dv))):
                return (True, xaire_mk_f64(al_vec_ref(dv, idx)))
            else:
                return (None, None)
        elif (isinstance(dv, list) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(al_len(dv)))
        elif (isinstance(dv, list) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(al_len(dv)))
        elif (isinstance(dv, list) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(al_len(dv)))
        elif (stringp(dv) and al_num_eq(off, 6)):
            return (True, xaire_mk_i64(al_len(dv)))
        elif (stringp(dv) and al_equal(mty, "i8") and (off >= 14)):
            idx = (off - 14)
            if ((idx >= 0) and (idx < al_len(dv))):
                return (True, xaire_mk_int_typed(al_at(dv, idx), "i8"))
            elif al_num_eq(idx, al_len(dv)):
                return (True, xaire_mk_int_typed(0, "i8"))
            else:
                return (None, None)
        elif (stringp(dv) and al_equal(mty, "i64") and (off >= 14) and ((off - 14) < al_len(dv))):
            return (True, xaire_mk_i64(xaire_str_word(dv, (off - 14), 0, 1, 0)))
        elif (mapp(dv) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(xaire_map_count(dv)))
        elif (mapp(dv) and al_num_eq(off, 11)):
            if al_num_eq(xaire_map_count(dv), 0):
                return (True, None)
            else:
                return (True, [sym("xaire-hamt-fallback")])
        elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-hamt-fallback"))) and al_num_eq(off, 3)):
            return (True, xaire_mk_i64(4294967296))
        elif ((al_eq(dv, True) or ((not (dv is None)) and symbolp(dv))) and
            al_equal(mty, "val") and
            al_num_eq(off, 5)):
            return (True, ("t" if al_eq(dv, True) else string_downcase(symbol_to_string(dv))))
        elif ((not (dv is None)) and symbolp(dv) and al_num_eq(off, 13)):
            return (True, xaire_mk_i64(0))
        elif al_num_eq(off, -5):
            st5 = xaire_host_tag5_subtag(dv)
            if (st5 is None):
                return (None, None)
            else:
                totb = ((16 + (al_len(dv) * 8)) if vecp(dv) else ((
                    (16 + (xaire_list_len(nth(2, dv)) * 8))
                    if al_equal(nth(1, dv), "vec")
                    else ((1 + xaire_list_len(nth(2, dv))) * 8)
                ) if al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))) else 16))
                return (True, xaire_mk_i64(((totb * 256) + st5)))
        else:
            return (None, None)

# Fast-path indexed `l.loadx` over host vectors (scale 8, disp 11) and strings (i8, scale 1, disp 14).
def xaire_host_loadx_shortcut(base: Any, idx: Any, scale: Any, disp: Any, mty: Any, dgen: XaaeGenSet):
    okd, dv = xaire_deref(base, dgen)
    if (okd is None):
        return (sym("err"), dv)
    elif (vecp(dv) and
        al_equal(mty, "val") and
        al_num_eq(scale, 8) and
        al_num_eq(disp, 11) and
        (idx >= 0) and
        (idx < al_len(dv))):
        return (True, al_vec_ref(dv, idx))
    elif (isinstance(dv, list) and
        al_equal(mty, "i64") and
        al_num_eq(scale, 8) and
        al_num_eq(disp, 11) and
        (idx >= 0) and
        (idx < al_len(dv))):
        return (True, xaire_mk_i64(al_vec_ref(dv, idx)))
    elif (isinstance(dv, list) and
        al_equal(mty, "f64") and
        al_num_eq(scale, 8) and
        al_num_eq(disp, 11) and
        (idx >= 0) and
        (idx < al_len(dv))):
        return (True, xaire_mk_f64(al_vec_ref(dv, idx)))
    elif (stringp(dv) and
        al_equal(mty, "i8") and
        al_num_eq(scale, 1) and
        al_num_eq(disp, 14) and
        (idx >= 0) and
        (idx <= al_len(dv))):
        return (True, xaire_mk_int_typed((al_at(dv, idx) if (idx < al_len(dv)) else 0), "i8"))
    else:
        return (None, None)

# Evaluates 64-bit overflow- and carry/borrow-flagging ops (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`, `l.add.c`, `l.sub.c`).
def xaire_eval_l_ovf(op: str, a: Any, b: Any):
    sa = xaire_i64_wrap(a)
    sb = xaire_i64_wrap(b)
    if al_equal(op, "l.add.ovf"):
        sum_2 = (sa + sb)
        res = xaire_i64_wrap(sum_2)
        return (True, [xaire_mk_i64(res), xaire_mk_b1(al_bool((not al_num_eq(sum_2, res))))])
    elif al_equal(op, "l.sub.ovf"):
        diff = (sa - sb)
        res = xaire_i64_wrap(diff)
        return (True, [xaire_mk_i64(res), xaire_mk_b1(al_bool((not al_num_eq(diff, res))))])
    elif al_equal(op, "l.mul.ovf"):
        prod = (sa * sb)
        res = xaire_i64_wrap(prod)
        return (True, [xaire_mk_i64(res), xaire_mk_b1(al_bool((not al_num_eq(prod, res))))])
    elif al_equal(op, "l.add.c"):
        ua = xaire_uwrap(a, 64)
        ub = xaire_uwrap(b, 64)
        usum = (ua + ub)
        carry = al_bool((usum >= xaire_u64_mod()))
        return (True, [xaire_mk_i64(xaire_i64_wrap(usum)), xaire_mk_b1(carry)])
    elif al_equal(op, "l.sub.c"):
        ua = xaire_uwrap(a, 64)
        ub = xaire_uwrap(b, 64)
        borrow = al_bool((ua < ub))
        return (True, [xaire_mk_i64(xaire_i64_wrap((ua - ub))), xaire_mk_b1(borrow)])
    else:
        return (None, [sym("trap"), "user", ("unknown ovf op " + op)])

# Evaluates signed and unsigned 64-bit AIR-L integer comparisons (`l.eq`..`l.uge`) returning a `b1`.
def xaire_eval_l_cmp(op: str, a: Any, b: Any):
    sa = xaire_i64_wrap(a)
    sb = xaire_i64_wrap(b)
    ua = xaire_uwrap(a, 64)
    ub = xaire_uwrap(b, 64)
    return xaire_mk_b1((al_bool(al_num_eq(ua, ub)) if al_equal(op, "l.eq") else (al_bool((not al_num_eq(ua, ub))) if al_equal(op, "l.ne") else (al_bool((sa < sb)) if al_equal(op, "l.lt") else (al_bool((sa <= sb)) if al_equal(op, "l.le") else (al_bool((sa > sb)) if al_equal(op, "l.gt") else (al_bool((sa >= sb)) if al_equal(op, "l.ge") else (al_bool((ua < ub)) if al_equal(op, "l.ult") else (al_bool((ua <= ub)) if al_equal(op, "l.ule") else (al_bool((ua > ub)) if al_equal(op, "l.ugt") else (al_bool((ua >= ub)) if al_equal(op, "l.uge") else None)))))))))))

# Evaluates AIR-L scalar IEEE-754 f64/f32 arithmetic, sqrt, exact FMA, and float/int conversions with INT64_MIN sentinel.
def xaire_eval_l_float(op: str, args: XaaeAnyList, d0ty: Any):
    is_f32 = al_equal(d0ty, "f32")
    if al_equal(op, "l.fadd"):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "l.fadd expects 2 args"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                ok2, b = xaire_req_f64(nth(1, args), op)
                if (ok2 is None):
                    return (None, b)
                else:
                    r = (a + b)
                    return (True, xaire_mk_f64((xaire_round_f32(r) if al_truthy(is_f32) else r)))
    elif al_equal(op, "l.fsub"):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "l.fsub expects 2 args"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                ok2, b = xaire_req_f64(nth(1, args), op)
                if (ok2 is None):
                    return (None, b)
                else:
                    r = (a - b)
                    return (True, xaire_mk_f64((xaire_round_f32(r) if al_truthy(is_f32) else r)))
    elif al_equal(op, "l.fmul"):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "l.fmul expects 2 args"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                ok2, b = xaire_req_f64(nth(1, args), op)
                if (ok2 is None):
                    return (None, b)
                else:
                    r = (a * b)
                    return (True, xaire_mk_f64((xaire_round_f32(r) if al_truthy(is_f32) else r)))
    elif al_equal(op, "l.fdiv"):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "l.fdiv expects 2 args"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                ok2, b = xaire_req_f64(nth(1, args), op)
                if (ok2 is None):
                    return (None, b)
                else:
                    r = al_div(float(a), float(b))
                    return (True, xaire_mk_f64((xaire_round_f32(r) if al_truthy(is_f32) else r)))
    elif al_equal(op, "l.fsqrt"):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.fsqrt expects 1 arg"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                r = f64sqrt(a)
                return (True, xaire_mk_f64((xaire_round_f32(r) if al_truthy(is_f32) else r)))
    elif al_equal(op, "l.fma"):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", "l.fma expects 3 args"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                ok2, b = xaire_req_f64(nth(1, args), op)
                if (ok2 is None):
                    return (None, b)
                else:
                    ok3, c = xaire_req_f64(nth(2, args), op)
                    if (ok3 is None):
                        return (None, c)
                    else:
                        r = (xaire_f32_fma(a, b, c) if al_truthy(is_f32) else xaire_f64_fma(a, b, c))
                        return (True, xaire_mk_f64(r))
    elif al_equal(op, "l.cvt.i64.f64"):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.cvt.i64.f64 expects 1 arg"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                return (True, xaire_mk_i64(xaire_cvt_f64_to_i64(a)))
    elif al_equal(op, "l.cvt.f64.i64"):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.cvt.f64.i64 expects 1 arg"])
        else:
            ok1, a = xaire_req_int(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                return (True, xaire_mk_f64(f64(xaire_i64_wrap(a))))
    elif al_equal(op, "l.cvt.f32.f64"):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.cvt.f32.f64 expects 1 arg"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                return (True, xaire_mk_f64(xaire_round_f32(a)))
    elif al_equal(op, "l.cvt.f64.f32"):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.cvt.f64.f32 expects 1 arg"])
        else:
            ok1, a = xaire_req_f64(nth(0, args), op)
            if (ok1 is None):
                return (None, a)
            else:
                return (True, xaire_mk_f64(a))
    else:
        return (None, [sym("trap"), "user", ("unknown float op " + op)])

# SIMD helpers (float lanes stored as raw bits u64/u32)
# Decodes a raw binary32 or binary64 SIMD lane bit pattern into a host f64.
def xaire_simd_lane_to_f64(ety: str, bits: Any) -> float:
    if al_equal(ety, "f32"):
        return xaire_bits32_to_f64(bits)
    else:
        return xaire_bits_to_f64(bits)

# Encodes a host f64 into a raw binary32 or binary64 SIMD lane bit pattern.
def xaire_simd_f64_to_lane(ety: str, fv: float):
    if al_equal(ety, "f32"):
        return xaire_f64_to_bits32(fv)
    else:
        return xaire_f64_to_bits(fv)

# Computes single-lane SIMD addition with binary32/binary64 float rounding or width-masked integer wrap.
def xaire_simd_lane_add(ety: str, a: Any, b: Any):
    if (al_equal(ety, "f64") or al_equal(ety, "f32")):
        fa = xaire_simd_lane_to_f64(ety, a)
        fb = xaire_simd_lane_to_f64(ety, b)
        return xaire_simd_f64_to_lane(ety, (lambda r: (xaire_round_f32(r) if al_equal(ety, "f32") else r))((fa + fb)))
    else:
        return xaire_int_wrap((a + b), xaire_type_bits(ety))

# Computes single-lane SIMD multiplication with binary32/binary64 float rounding or width-masked integer wrap.
def xaire_simd_lane_mul(ety: str, a: Any, b: Any):
    if (al_equal(ety, "f64") or al_equal(ety, "f32")):
        fa = xaire_simd_lane_to_f64(ety, a)
        fb = xaire_simd_lane_to_f64(ety, b)
        return xaire_simd_f64_to_lane(ety, (lambda r: (xaire_round_f32(r) if al_equal(ety, "f32") else r))((fa * fb)))
    else:
        return xaire_int_wrap((a * b), xaire_type_bits(ety))

# Computes single-lane SIMD fused multiply-add using exact single-rounding FMA for floats or wrapped int math.
def xaire_simd_lane_fma(ety: str, a: Any, b: Any, c: Any):
    if (al_equal(ety, "f64") or al_equal(ety, "f32")):
        fa = xaire_simd_lane_to_f64(ety, a)
        fb = xaire_simd_lane_to_f64(ety, b)
        fc = xaire_simd_lane_to_f64(ety, c)
        return xaire_simd_f64_to_lane(ety, (xaire_f32_fma(fa, fb, fc) if al_equal(ety, "f32") else xaire_f64_fma(fa, fb, fc)))
    else:
        return xaire_int_wrap(((a * b) + c), xaire_type_bits(ety))

# Computes single-lane SIMD equality mask (all-ones bitmask on equal non-NaN lanes, 0 otherwise).
def xaire_simd_lane_cmpeq(ety: str, a: Any, b: Any):
    if (al_equal(ety, "f64") or al_equal(ety, "f32")):
        fa = xaire_simd_lane_to_f64(ety, a)
        fb = xaire_simd_lane_to_f64(ety, b)
        eqp = (al_bool(al_num_eq(fa, fa)) and (al_bool(al_num_eq(fb, fb)) and al_bool(al_num_eq(fa, fb))))
        if al_truthy(eqp):
            if al_equal(ety, "f32"):
                return 4294967295
            else:
                return 18446744073709551615
        else:
            return 0
    elif al_num_eq(a, b):
        return -1
    else:
        return 0

# Applies a binary lane op (`v.add`, `v.mul`, `v.cmpeq`) pairwise across two SIMD lane lists.
def xaire_simd_map2(op: str, ety: str, xs: XaaeAnyList, ys: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList:
    if ((xs is None) or (ys is None)):
        return reverse(acc)
    else:
        a = head(xs)
        b = head(ys)
        r = (xaire_simd_lane_add(ety, a, b) if al_equal(op, "v.add") else (xaire_simd_lane_mul(ety, a, b) if al_equal(op, "v.mul") else xaire_simd_lane_cmpeq(ety, a, b)))
        return xaire_simd_map2(op, ety, tail(xs), tail(ys), cons(r, acc))

# Applies `v.or` lane-wise: integer lanes OR their width-wrapped bits, float lanes OR their raw bit patterns.
def xaire_simd_or_loop(ety, xs, ys, acc):
    if ((xs is None) or (ys is None)):
        return reverse(acc)
    else:
        r = (
            xaire_u64_or(head(xs), head(ys))
            if (al_equal(ety, "f64") or al_equal(ety, "f32"))
            else (
                lambda w:
                    xaire_int_wrap(xaire_u64_or(xaire_uwrap(head(xs), w), xaire_uwrap(head(ys), w)), w)
            )(xaire_type_bits(ety))
        )
        return xaire_simd_or_loop(ety, tail(xs), tail(ys), cons(r, acc))

# Widens the n low lanes for `v.widen`: f32 bit patterns to f64 bit patterns, i32 lanes (already sign-wrapped) to i64.
def xaire_simd_widen_loop(sety, dety, xs, n, acc):
    if ((n <= 0) or (xs is None)):
        return reverse(acc)
    else:
        return xaire_simd_widen_loop(sety, dety, tail(xs), (n - 1), cons(
            (
                xaire_simd_f64_to_lane("f64", xaire_simd_lane_to_f64(sety, head(xs)))
                if al_equal(dety, "f64")
                else head(xs)
            ),
            acc
        ))

# Drops the first k lanes of a lane list.
def xaire_simd_drop(xs, k):
    if ((k <= 0) or (xs is None)):
        return xs
    else:
        return xaire_simd_drop(tail(xs), (k - 1))

# Takes the first n lanes of a lane list.
def xaire_simd_take(xs, n, acc):
    if ((n <= 0) or (xs is None)):
        return reverse(acc)
    else:
        return xaire_simd_take(tail(xs), (n - 1), cons(head(xs), acc))

# Applies `xaire-simd-lane-fma` element-wise across three SIMD lane lists for `v.fma`.
def xaire_simd_map3(ety: str, xs: XaaeAnyList, ys: XaaeAnyList, zs: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList:
    if ((xs is None) or (ys is None) or (zs is None)):
        return reverse(acc)
    else:
        return xaire_simd_map3(ety, tail(xs), tail(ys), tail(zs), cons(xaire_simd_lane_fma(ety, head(xs), head(ys), head(zs)), acc))

# Builds a lane list of length n filled with a single broadcast scalar value.
def xaire_simd_bcast_loop[A](n: int, v: A, acc: list[A]) -> list[A]:
    if (n <= 0):
        return acc
    else:
        return xaire_simd_bcast_loop((n - 1), v, cons(v, acc))

# Loads n contiguous little-endian SIMD lanes from virtual memory (keeping float lanes as raw bits).
def xaire_simd_load_loop(mem: XaaeMemMap, addr: Any, ety: str, eb: int, i: int, n: int, acc: XaaeAnyList) -> XaaeAnyList:
    if (i >= n):
        return reverse(acc)
    else:
        raw = (xaire_read_bytes_le_loop(mem, (addr + (i * eb)), 0, 8, 0) if al_equal(ety, "f64") else (xaire_read_bytes_le_loop(mem, (addr + (i * eb)), 0, 4, 0) if al_equal(ety, "f32") else xaire_unwrap_int(xaire_mem_load(mem, (addr + (i * eb)), ety))))
        return xaire_simd_load_loop(mem, addr, ety, eb, al_wrap((i + 1)), n, cons(raw, acc))

# Stores SIMD lane values contiguously into virtual memory in little-endian element order.
def xaire_simd_store_loop(mem: XaaeMemMap, addr: Any, ety: str, eb: int, elems: XaaeAnyList, i: int) -> XaaeMemMap:
    if (elems is None):
        return mem
    else:
        nm = (xaire_write_bytes_le_loop(mem, (addr + (i * eb)), head(elems), 0, 8) if al_equal(ety, "f64") else (xaire_write_bytes_le_loop(mem, (addr + (i * eb)), head(elems), 0, 4) if al_equal(ety, "f32") else xaire_mem_store(mem, (addr + (i * eb)), ety, xaire_mk_i64(head(elems)))))
        return xaire_simd_store_loop(nm, addr, ety, eb, tail(elems), al_wrap((i + 1)))

# Packs the sign/MSB bit of each SIMD lane into an integer bitmask for `v.movemask`.
def xaire_simd_movemask_loop(ety: str, elems: XaaeAnyList, bit: Any, acc: Any):
    if (elems is None):
        return acc
    else:
        el = head(elems)
        msb = (al_bool((xaire_uwrap(el, 64) >= xaire_i64_half())) if al_equal(ety, "f64") else (al_bool((xaire_uwrap(el, 32) >= 2147483648)) if al_equal(ety, "f32") else al_bool((xaire_int_wrap(el, xaire_type_bits(ety)) < 0))))
        return xaire_simd_movemask_loop(ety, tail(elems), (bit * 2), ((acc + bit) if al_truthy(msb) else acc))

# Verifies that a SIMD vector value matches an optional explicit `(vec ETY LANES)` type operand.
def xaire_simd_vec_matches_mty_p(v0: XaaeAnyList, mty: Any) -> bool:
    return (
        al_bool((mty is None)) or
        (
            pairp(mty) and
            (
                al_eq(head(mty), sym("vec")) and
                (
                    al_equal(nth(1, mty), nth(1, v0)) and
                    al_bool(al_num_eq(nth(2, mty), xaire_list_len(nth(2, v0))))
                )
            )
        )
    )

# Checks whether a horizontal `v.reduce` reduction operator is valid for integer or float lanes.
def xaire_simd_reduce_op_ok_p(rop: str, is_fl: bool) -> bool:
    if (al_equal(rop, "add") or al_equal(rop, "mul") or al_equal(rop, "min") or al_equal(rop, "max")):
        return True
    elif (al_equal(rop, "and") or al_equal(rop, "or") or al_equal(rop, "xor")):
        return al_bool((not al_truthy(is_fl)))
    else:
        return None

# Horizontally reduces SIMD lanes via add, mul, min, max, and, or, or xor for `v.reduce`.
def xaire_simd_reduce_loop(rop: str, ety: str, elems: XaaeAnyList, acc: Any):
    if (elems is None):
        return acc
    else:
        raw = head(elems)
        is_fl = (al_equal(ety, "f64") or al_equal(ety, "f32"))
        x = (xaire_simd_lane_to_f64(ety, raw) if al_truthy(is_fl) else raw)
        nxt = ((
            (lambda r: (xaire_round_f32(r) if al_equal(ety, "f32") else r))((acc * x))
            if al_truthy(is_fl)
            else xaire_int_wrap((acc * x), xaire_type_bits(ety))
        ) if al_equal(rop, "mul") else (((x if (x < acc) else acc) if al_truthy(is_fl) else (x if (x < acc) else acc)) if al_equal(rop, "min") else (((x if (x > acc) else acc) if al_truthy(is_fl) else (x if (x > acc) else acc)) if al_equal(rop, "max") else (xaire_int_wrap(xaire_u64_and(acc, x), xaire_type_bits(ety)) if al_equal(rop, "and") else (xaire_int_wrap(xaire_u64_or(acc, x), xaire_type_bits(ety)) if al_equal(rop, "or") else (xaire_int_wrap(xaire_u64_xor(acc, x), xaire_type_bits(ety)) if al_equal(rop, "xor") else (
            (lambda r: (xaire_round_f32(r) if al_equal(ety, "f32") else r))((acc + x))
            if al_truthy(is_fl)
            else xaire_int_wrap((acc + x), xaire_type_bits(ety))
        )))))))
        return xaire_simd_reduce_loop(rop, ety, tail(elems), nxt)

# Models baseline x86-64 ISA capabilities reported by `l.cpu.has` (avx2, fma, sse2, sse4.2, lzcnt, tzcnt, popcnt, bmi1/2).
def xaire_cpu_has_p(feat: str) -> bool:
    f = string_downcase(feat)
    return (
        al_equal(f, "avx2") or
        (
            al_equal(f, "fma") or
            (
                al_equal(f, "sse2") or
                (
                    al_equal(f, "sse4.2") or
                    (
                        al_equal(f, "lzcnt") or
                        (
                            al_equal(f, "tzcnt") or
                            (al_equal(f, "popcnt") or (al_equal(f, "bmi1") or al_equal(f, "bmi2")))
                        )
                    )
                )
            )
        )
    )

# Separates an optional leading `imm-type` operand from the remaining instruction operands.
def xaire_extract_mty_and_rest(args: XaaeAnyList, default_ty: Any) -> tuple[Any, XaaeAnyList]:
    if (pairp(args) and al_eq(head(head(args)), sym("imm-type"))):
        return cons(nth(1, head(args)), tail(args))
    else:
        return cons(default_ty, args)

# Performs width- and representation-exact equality comparison for atomic `l.cas` (bitwise for floats, width-masked for ints).
def xaire_cas_eq_p(mty: Any, cur: Any, expv: Any) -> bool:
    if al_equal(mty, "val"):
        if (al_truthy(xaire_tag_head_p(cur, sym("xaire-href"))) and
            al_truthy(xaire_tag_head_p(expv, sym("xaire-href")))):
            return (
                al_bool(al_num_eq(nth(1, cur), nth(1, expv))) and
                al_bool(al_num_eq(nth(2, cur), nth(2, expv)))
            )
        else:
            return al_eq(cur, expv)
    elif al_equal(mty, "f64"):
        fc = xaire_unwrap_f64(cur)
        fe = xaire_unwrap_f64(expv)
        return (f64p(fc) and (f64p(fe) and al_bool(al_num_eq(xaire_f64_to_bits(fc), xaire_f64_to_bits(fe)))))
    elif al_equal(mty, "f32"):
        fc = xaire_unwrap_f64(cur)
        fe = xaire_unwrap_f64(expv)
        return (
            f64p(fc) and
            (f64p(fe) and al_bool(al_num_eq(xaire_f64_to_bits32(fc), xaire_f64_to_bits32(fe))))
        )
    elif al_equal(mty, "b1"):
        return al_equal(xaire_b1_true_p(cur), xaire_b1_true_p(expv))
    else:
        w = xaire_type_bits(mty)
        ic = xaire_unwrap_int(cur)
        ie = xaire_unwrap_int(expv)
        return (numberp(ic) and (numberp(ie) and al_bool(al_num_eq(xaire_uwrap(ic, w), xaire_uwrap(ie, w)))))

# Executes AIR-L memory, heap allocation, tagging, atomic RMW/alignment, memcpy/memset (fuel-charged), and TC slot ops.
def xaire_eval_l_mem(inst: XaaeAnyList, st: XaaeState):
    op = nth(2, inst)
    args = nth(3, inst)
    dsts = nth(1, inst)
    facts = nth(4, inst)
    d0ty = (nth(1, head(dsts)) if pairp(dsts) else "i64")
    fn = xaire_st_fn(st)
    blk = xaire_st_blk(st)
    pc = xaire_st_pc(st)
    env = xaire_st_env(st)
    vt = nth(6, fn)
    dgen = xaire_st_dgen(st)
    agen = xaire_st_agen(st)
    asize = xaire_st_asize(st)
    mem = xaire_st_mem(st)
    hp = xaire_st_hp(st)
    tc = xaire_st_tc(st)
    chkf = xaire_st_chkf(st)
    mdata = xaire_st_data(st)
    if (al_equal(op, "l.alloc") or al_equal(op, "l.alloc.fill")):
        need = (3 if al_equal(op, "l.alloc.fill") else 2)
        if (xaire_list_len(args) < need):
            return (None, [sym("trap"), "arity", (op + " missing args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, sz = xaire_req_int(nth(0, vals), op)
                if (ok1 is None):
                    return (None, sz)
                else:
                    ok2, hdr = xaire_req_int(nth(1, vals), op)
                    if (ok2 is None):
                        return (None, hdr)
                    elif (sz < 0):
                        return (None, [sym("trap"), "bounds", "l.alloc negative size"])
                    else:
                        asz = (lambda a: (8 if (a < 8) else a))((al_div((sz + 7), 8) * 8))
                        words = al_div(asz, 8)
                        fcost = ((1 + words) if al_equal(op, "l.alloc.fill") else 1)
                        if ((xaire_st_fuel(st) - fcost) < 0):
                            return (None, [sym("trap"), "fuel", (op + " fuel limit exhausted")])
                        else:
                            base = hp
                            nhp = (hp + asz)
                            m1 = xaire_mem_store(mem, base, "i64", xaire_mk_i64(hdr))
                            m2 = (xaire_alloc_fill_loop(m1, base, 8, asz, nth(2, vals)) if al_equal(op, "l.alloc.fill") else m1)
                            agen1 = (
                                agen
                                if (xaire_st_astk(st) is None)
                                else xaire_record_alloc_gen(agen, base, 0, asz, head(head(xaire_st_astk(st))))
                            )
                            asize1 = map_put(asize, base, asz)
                            res = xaire_mk_ptr(base)
                            ok3, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, m2, nth(1, fn))
                            if (ok3 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen1, m2, nhp, tc, fcost, asize1))
    elif al_equal(op, "l.tag"):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "l.tag expects 2 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okb, addr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (okb is None):
                    return (None, addr)
                else:
                    tg = xaire_unwrap_int(nth(1, vals))
                    if ((tg is None) or (tg < 0) or (tg > 7)):
                        return (None, [sym("trap"), "bounds", "l.tag invalid tag"])
                    else:
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_href(addr, tg)], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "l.addr"):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.addr expects 1 arg"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                okd, dv = xaire_deref(v0, dgen)
                if (okd is None):
                    return (None, dv)
                else:
                    addr = (nth(1, dv) if al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) else ((lambda p: (p - (p % 8)))(nth(1, dv)) if al_truthy(xaire_tag_head_p(dv, sym("xaire-ptr"))) else (0 if (dv is None) else (xaire_uwrap((dv * 8), 64) if al_truthy(xaire_fixnum_p(dv)) else 0))))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_ptr(addr)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif (al_equal(op, "l.load") or
        al_equal(op, "l.load.imm") or
        al_equal(op, "l.load.vol") or
        al_equal(op, "l.load.acq") or
        al_equal(op, "l.load.sc")):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        mty = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 2):
            return (None, [sym("trap"), "arity", (op + " expects base and off")])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oko, off = xaire_req_int(nth(1, vals), op)
                if (oko is None):
                    return (None, off)
                else:
                    okh, hres = xaire_host_load_shortcut(op, mty, nth(0, vals), off, dgen)
                    if al_eq(okh, sym("err")):
                        return (None, hres)
                    elif (not (okh is None)):
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [hres], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                    else:
                        okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                        if (okb is None):
                            return (None, baddr)
                        else:
                            eff = (baddr + off)
                            w = xaire_type_bytes(mty)
                            is_atom = (al_equal(op, "l.load.acq") or al_equal(op, "l.load.sc"))
                            okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                            if (okl is None):
                                return (None, eff1)
                            elif (al_truthy(is_atom) and (not al_num_eq((eff % w), 0))):
                                return (None, [sym("trap"), "bounds", (op + ": unaligned atomic access")])
                            else:
                                res = xaire_mem_load(mem, eff, mty)
                                ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                                if (ok2 is None):
                                    return (None, nenv)
                                else:
                                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif (al_equal(op, "l.store") or
        al_equal(op, "l.store.rel") or
        al_equal(op, "l.store.sc") or
        al_equal(op, "l.store.wb")):
        mr = xaire_extract_mty_and_rest(args, ("val" if al_equal(op, "l.store.wb") else None))
        mty0 = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 3):
            return (None, [sym("trap"), "arity", (op + " expects base, off, val")])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                mty = (xaire_op_val_type(nth(2, rem), vt) if (mty0 is None) else mty0)
                okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (okb is None):
                    return (None, baddr)
                else:
                    oko, off = xaire_req_int(nth(1, vals), op)
                    if (oko is None):
                        return (None, off)
                    else:
                        eff = (baddr + off)
                        w = xaire_type_bytes(mty)
                        is_atom = (al_equal(op, "l.store.rel") or al_equal(op, "l.store.sc"))
                        okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                        if (okl is None):
                            return (None, eff1)
                        elif (al_truthy(is_atom) and (not al_num_eq((eff % w), 0))):
                            return (None, [sym("trap"), "bounds", (op + ": unaligned atomic access")])
                        else:
                            oks, nm = xaire_mem_store_safe(mem, eff, mty, nth(2, vals), op)
                            if (oks is None):
                                return (None, nm)
                            else:
                                return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, 1, asize))
    elif al_equal(op, "l.loadx"):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        mty = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 2):
            return (None, [sym("trap"), "arity", "l.loadx expects base and idx"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oki, idx = xaire_req_int(nth(1, vals), op)
                if (oki is None):
                    return (None, idx)
                else:
                    scale = (xaire_unwrap_int(nth(2, vals)) if (xaire_list_len(vals) >= 3) else 8)
                    disp = (xaire_unwrap_int(nth(3, vals)) if (xaire_list_len(vals) >= 4) else 0)
                    if ((scale is None) or (disp is None)):
                        return (None, [sym("trap"), "type", "l.loadx scale/disp must be integer"])
                    else:
                        okh, hres = xaire_host_loadx_shortcut(nth(0, vals), idx, scale, disp, mty, dgen)
                        if al_eq(okh, sym("err")):
                            return (None, hres)
                        elif (not (okh is None)):
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [hres], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                        else:
                            okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                            if (okb is None):
                                return (None, baddr)
                            else:
                                eff = (baddr + ((idx * scale) + disp))
                                okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                                if (okl is None):
                                    return (None, eff1)
                                else:
                                    res = xaire_mem_load(mem, eff, mty)
                                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                                    if (ok2 is None):
                                        return (None, nenv)
                                    else:
                                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "l.storex"):
        mr = xaire_extract_mty_and_rest(args, None)
        mty0 = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 3):
            return (None, [sym("trap"), "arity", "l.storex expects base, idx, val"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (okb is None):
                    return (None, baddr)
                else:
                    oki, idx = xaire_req_int(nth(1, vals), op)
                    if (oki is None):
                        return (None, idx)
                    else:
                        nvals = xaire_list_len(vals)
                        scale = (xaire_unwrap_int(nth(2, vals)) if (nvals >= 4) else 8)
                        disp = (xaire_unwrap_int(nth(3, vals)) if (nvals >= 5) else 0)
                        sval = head(reverse(vals))
                        mty = (xaire_op_val_type(head(reverse(rem)), vt) if (mty0 is None) else mty0)
                        if ((scale is None) or (disp is None)):
                            return (None, [sym("trap"), "type", "l.storex scale/disp must be integer"])
                        else:
                            eff = (baddr + ((idx * scale) + disp))
                            okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                            if (okl is None):
                                return (None, eff1)
                            else:
                                oks, nm = xaire_mem_store_safe(mem, eff, mty, sval, op)
                                if (oks is None):
                                    return (None, nm)
                                else:
                                    return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, 1, asize))
    elif al_equal(op, "l.cas"):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        mty = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 4):
            return (None, [sym("trap"), "arity", "l.cas expects base, off, old, new"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (okb is None):
                    return (None, baddr)
                else:
                    oko, off = xaire_req_int(nth(1, vals), op)
                    if (oko is None):
                        return (None, off)
                    else:
                        eff = (baddr + off)
                        w = xaire_type_bytes(mty)
                        okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                        if (okl is None):
                            return (None, eff1)
                        elif (not al_num_eq((eff % w), 0)):
                            return (None, [sym("trap"), "bounds", "l.cas: unaligned atomic access"])
                        else:
                            cur = xaire_mem_load(mem, eff, mty)
                            expv = nth(2, vals)
                            newv = nth(3, vals)
                            eqp = xaire_cas_eq_p(mty, cur, expv)
                            oks, nm = (xaire_mem_store_safe(mem, eff, mty, newv, op) if al_truthy(eqp) else (True, mem))
                            if (oks is None):
                                return (None, nm)
                            else:
                                res = ([cur, xaire_mk_b1(eqp)] if al_num_eq(xaire_list_len(dsts), 2) else [cur])
                                ok2, nenv = xaire_bind_dsts_loop(dsts, res, env, facts, chkf, dgen, nm, nth(1, fn))
                                if (ok2 is None):
                                    return (None, nenv)
                                else:
                                    return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
    elif (al_equal(op, "l.xchg") or al_equal(op, "l.xadd")):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        mty = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 3):
            return (None, [sym("trap"), "arity", (op + " expects base, off, val")])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (okb is None):
                    return (None, baddr)
                else:
                    oko, off = xaire_req_int(nth(1, vals), op)
                    if (oko is None):
                        return (None, off)
                    else:
                        eff = (baddr + off)
                        w = xaire_type_bytes(mty)
                        okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                        if (okl is None):
                            return (None, eff1)
                        elif (not al_num_eq((eff % w), 0)):
                            return (None, [sym("trap"), "bounds", (op + ": unaligned atomic access")])
                        elif al_equal(op, "l.xchg"):
                            cur = xaire_mem_load(mem, eff, mty)
                            arg = nth(2, vals)
                            oks, nm = xaire_mem_store_safe(mem, eff, mty, arg, op)
                            if (oks is None):
                                return (None, nm)
                            else:
                                ok2, nenv = xaire_bind_dsts_loop(dsts, [cur], env, facts, chkf, dgen, nm, nth(1, fn))
                                if (ok2 is None):
                                    return (None, nenv)
                                else:
                                    return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
                        else:
                            cur = xaire_mem_load(mem, eff, mty)
                            arg = nth(2, vals)
                            oka, ia = xaire_req_int(arg, op)
                            if (oka is None):
                                return (None, ia)
                            else:
                                ic = xaire_unwrap_int(cur)
                                newv = xaire_mk_int_typed(((ic if numberp(ic) else 0) + ia), mty)
                                oks, nm = xaire_mem_store_safe(mem, eff, mty, newv, op)
                                if (oks is None):
                                    return (None, nm)
                                else:
                                    ok2, nenv = xaire_bind_dsts_loop(dsts, [cur], env, facts, chkf, dgen, nm, nth(1, fn))
                                    if (ok2 is None):
                                        return (None, nenv)
                                    else:
                                        return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
    elif al_equal(op, "l.memcpy"):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", "l.memcpy expects 3 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, daddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (ok1 is None):
                    return (None, daddr)
                else:
                    ok2, saddr = xaire_base_addr(nth(1, vals), dgen, agen)
                    if (ok2 is None):
                        return (None, saddr)
                    else:
                        okn, n = xaire_req_int(nth(2, vals), op)
                        if (okn is None):
                            return (None, n)
                        elif (n < 0):
                            return (None, [sym("trap"), "bounds", "l.memcpy negative length"])
                        elif ((xaire_st_fuel(st) - (1 + n)) < 0):
                            return (None, [sym("trap"), "fuel", "l.memcpy fuel limit exhausted"])
                        else:
                            nm = xaire_memcpy(mem, daddr, saddr, n)
                            return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, (1 + n), asize))
    elif al_equal(op, "l.memset"):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", "l.memset expects 3 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, daddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (ok1 is None):
                    return (None, daddr)
                else:
                    okb, bv = xaire_req_int(nth(1, vals), op)
                    if (okb is None):
                        return (None, bv)
                    else:
                        okn, n = xaire_req_int(nth(2, vals), op)
                        if (okn is None):
                            return (None, n)
                        elif (n < 0):
                            return (None, [sym("trap"), "bounds", "l.memset negative length"])
                        elif ((xaire_st_fuel(st) - (1 + n)) < 0):
                            return (None, [sym("trap"), "fuel", "l.memset fuel limit exhausted"])
                        else:
                            nm = xaire_memset_loop(mem, daddr, bv, 0, n)
                            return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, hp, tc, (1 + n), asize))
    elif al_equal(op, "l.tc.load"):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        mty = head(mr)
        rem = tail(mr)
        nrem = xaire_list_len(rem)
        sname = (nth(1, head(rem)) if (pairp(rem) and pairp(head(rem))) else "")
        sinfo = xaire_tc_slot_info(sname)
        qw = xaire_tc_slot_qwords(sname)
        if (sinfo is None):
            return (None, [sym("trap"), "user", ("unknown TC slot: " + sname)])
        elif ((not al_num_eq(nrem, 1)) and (not al_num_eq(nrem, 2))):
            return (None, [sym("trap"), "arity", "l.tc.load expects slot [idx]"])
        else:
            ok, ivals = xaire_eval_ops(tail(rem), env, mdata, vt)
            if (ok is None):
                return (None, ivals)
            else:
                oki, idx = (xaire_req_int(head(ivals), op) if pairp(ivals) else (True, 0))
                if (oki is None):
                    return (None, idx)
                elif (pairp(ivals) and ((idx < 0) or (idx >= qw))):
                    return (None, [sym("trap"), "bounds", ("l.tc.load index out of bounds for " + sname)])
                else:
                    key = (nth(0, sinfo) + (idx * 8))
                    raw_v = tc.get(key)
                    res = (raw_v if (not (raw_v is None)) else (None if al_truthy(nth(1, sinfo)) else (None if al_equal(mty, "val") else (xaire_mk_ptr(0) if al_equal(mty, "ptr") else (xaire_mk_f64(f64(0)) if al_equal(mty, "f64") else xaire_mk_i64(0))))))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "l.tc.store"):
        mr = xaire_extract_mty_and_rest(args, None)
        rem = tail(mr)
        sname = (nth(1, head(rem)) if (pairp(rem) and pairp(head(rem))) else "")
        sinfo = xaire_tc_slot_info(sname)
        qw = xaire_tc_slot_qwords(sname)
        if (sinfo is None):
            return (None, [sym("trap"), "user", ("unknown TC slot: " + sname)])
        else:
            ok, vals = xaire_eval_ops(tail(rem), env, mdata, vt)
            if (ok is None):
                return (None, vals)
            elif ((xaire_list_len(vals) < 1) or (xaire_list_len(vals) > 2)):
                return (None, [sym("trap"), "arity", "l.tc.store expects slot [idx] val"])
            else:
                oki, idx = (xaire_req_int(nth(0, vals), op) if al_num_eq(xaire_list_len(vals), 2) else (True, 0))
                if (oki is None):
                    return (None, idx)
                elif (al_num_eq(xaire_list_len(vals), 2) and ((idx < 0) or (idx >= qw))):
                    return (None, [sym("trap"), "bounds", ("l.tc.store index out of bounds for " + sname)])
                else:
                    sv = (nth(1, vals) if al_num_eq(xaire_list_len(vals), 2) else nth(0, vals))
                    key = (nth(0, sinfo) + (idx * 8))
                    ntc = map_put(tc, key, sv)
                    return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, mem, hp, ntc, 1, asize))
    else:
        return (None, [sym("trap"), "user", ("unhandled mem op " + op)])

# Initializes payload slots (from offset 8 to limit) of an `l.alloc.fill` allocation with a repeated fill value.
def xaire_alloc_fill_loop(mem: XaaeMemMap, base: Any, off: Any, limit: Any, v: Any) -> XaaeMemMap:
    if (off >= limit):
        return mem
    else:
        return xaire_alloc_fill_loop(xaire_mem_store(mem, (base + off), "val", v), base, (off + 8), limit, v)

# Executes AIR-L SIMD vector instructions (`v.load`, `v.store`, `v.broadcast`, `v.add`, `v.mul`, `v.fma`,
# `v.cmpeq`, `v.movemask`, `v.reduce`, `v.or`, `v.widen`, `v.extract`, and the no-op `v.zeroupper`).
def xaire_eval_simd(inst: XaaeAnyList, st: XaaeState):
    op = nth(2, inst)
    args = nth(3, inst)
    dsts = nth(1, inst)
    facts = nth(4, inst)
    d0ty = (nth(1, head(dsts)) if pairp(dsts) else None)
    fn = xaire_st_fn(st)
    blk = xaire_st_blk(st)
    pc = xaire_st_pc(st)
    env = xaire_st_env(st)
    vt = nth(6, fn)
    dgen = xaire_st_dgen(st)
    agen = xaire_st_agen(st)
    mem = xaire_st_mem(st)
    chkf = xaire_st_chkf(st)
    mdata = xaire_st_data(st)
    if al_equal(op, "v.load"):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        vty = head(mr)
        rem = tail(mr)
        if ((not (pairp(vty) and al_eq(head(vty), sym("vec")))) or (xaire_list_len(rem) < 2)):
            return (None, [sym("trap"), "type", "v.load invalid vector type or args"])
        else:
            ety = nth(1, vty)
            lanes = nth(2, vty)
            eb = xaire_type_bytes(ety)
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (okb is None):
                    return (None, baddr)
                else:
                    oko, off = xaire_req_int(nth(1, vals), op)
                    if (oko is None):
                        return (None, off)
                    else:
                        eff = (baddr + off)
                        okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                        if (okl is None):
                            return (None, eff1)
                        else:
                            elems = xaire_simd_load_loop(mem, eff, ety, eb, 0, lanes, None)
                            res = xaire_mk_vec(ety, elems)
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.store"):
        mr = xaire_extract_mty_and_rest(args, None)
        rem = tail(mr)
        if (xaire_list_len(rem) < 3):
            return (None, [sym("trap"), "arity", "v.store expects base, off, vec"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            elif (not al_truthy(xaire_tag_head_p(nth(2, vals), sym("xaire-vec")))):
                return (None, [sym("trap"), "type", "v.store expects vector value"])
            else:
                okb, baddr = xaire_base_addr(nth(0, vals), dgen, agen)
                if (okb is None):
                    return (None, baddr)
                else:
                    oko, off = xaire_req_int(nth(1, vals), op)
                    if (oko is None):
                        return (None, off)
                    else:
                        eff = (baddr + off)
                        vv = nth(2, vals)
                        ety = nth(1, vv)
                        elems = nth(2, vv)
                        okl, eff1 = xaire_check_addr_live(eff, dgen, agen)
                        if (okl is None):
                            return (None, eff1)
                        else:
                            nm = xaire_simd_store_loop(mem, eff, ety, xaire_type_bytes(ety), elems, 0)
                            return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, agen, nm, st[11], st[12], 1, st[20]))
    elif al_equal(op, "v.broadcast"):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        vty = head(mr)
        rem = tail(mr)
        if ((not (pairp(vty) and al_eq(head(vty), sym("vec")))) or (xaire_list_len(rem) < 1)):
            return (None, [sym("trap"), "type", "v.broadcast invalid vector type or args"])
        else:
            ety = nth(1, vty)
            lanes = nth(2, vty)
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            elif (al_equal(ety, "f64") or al_equal(ety, "f32")):
                okf, fv = xaire_req_f64(nth(0, vals), op)
                if (okf is None):
                    return (None, fv)
                else:
                    sv = xaire_simd_f64_to_lane(ety, (xaire_round_f32(fv) if al_equal(ety, "f32") else fv))
                    res = xaire_mk_vec(ety, xaire_simd_bcast_loop(lanes, sv, None))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
            else:
                oki, iv = xaire_req_int(nth(0, vals), op)
                if (oki is None):
                    return (None, iv)
                else:
                    sv = xaire_int_wrap(iv, xaire_type_bits(ety))
                    res = xaire_mk_vec(ety, xaire_simd_bcast_loop(lanes, sv, None))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif (al_equal(op, "v.add") or al_equal(op, "v.mul") or al_equal(op, "v.cmpeq")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", (op + " expects 2 vectors")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                v1 = nth(1, vals)
                if ((not al_truthy(xaire_tag_head_p(v0, sym("xaire-vec")))) or
                    (not al_truthy(xaire_tag_head_p(v1, sym("xaire-vec")))) or
                    (not al_equal(nth(1, v0), nth(1, v1))) or
                    (not al_num_eq(xaire_list_len(nth(2, v0)), xaire_list_len(nth(2, v1))))):
                    return (None, [sym("trap"), "type", (op + " expects matching xaire-vec operands")])
                else:
                    ety = nth(1, v0)
                    res = xaire_mk_vec(ety, xaire_simd_map2(op, ety, nth(2, v0), nth(2, v1), None))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.fma"):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", "v.fma expects 3 vectors"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                v1 = nth(1, vals)
                v2 = nth(2, vals)
                if ((not al_truthy(xaire_tag_head_p(v0, sym("xaire-vec")))) or
                    (not al_truthy(xaire_tag_head_p(v1, sym("xaire-vec")))) or
                    (not al_truthy(xaire_tag_head_p(v2, sym("xaire-vec")))) or
                    (not al_equal(nth(1, v0), nth(1, v1))) or
                    (not al_equal(nth(1, v0), nth(1, v2)))):
                    return (None, [sym("trap"), "type", "v.fma expects matching xaire-vec operands"])
                else:
                    ety = nth(1, v0)
                    res = xaire_mk_vec(ety, xaire_simd_map3(ety, nth(2, v0), nth(2, v1), nth(2, v2), None))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.movemask"):
        has_ty = (pairp(args) and al_eq(head(head(args)), sym("imm-type")))
        mty = (nth(1, head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        if (not al_num_eq(xaire_list_len(rem), 1)):
            return (None, [sym("trap"), "arity", "v.movemask expects exactly 1 vector"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                if (not al_truthy(xaire_tag_head_p(v0, sym("xaire-vec")))):
                    return (None, [sym("trap"), "type", "v.movemask expects xaire-vec"])
                elif (not al_truthy(xaire_simd_vec_matches_mty_p(v0, mty))):
                    return (None, [sym("trap"), "type", "v.movemask operand mismatches imm-type"])
                else:
                    mask = xaire_simd_movemask_loop(nth(1, v0), nth(2, v0), 1, 0)
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(mask)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.reduce"):
        has_rop = (pairp(args) and al_eq(head(head(args)), sym("imm-sym")))
        rop = (string_downcase(nth(1, head(args))) if al_truthy(has_rop) else "add")
        rem0 = (tail(args) if al_truthy(has_rop) else args)
        has_ty = (pairp(rem0) and al_eq(head(head(rem0)), sym("imm-type")))
        mty = (nth(1, head(rem0)) if al_truthy(has_ty) else None)
        rem = (tail(rem0) if al_truthy(has_ty) else rem0)
        if (not al_num_eq(xaire_list_len(rem), 1)):
            return (None, [sym("trap"), "arity", "v.reduce expects exactly 1 vector"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                if ((not al_truthy(xaire_tag_head_p(v0, sym("xaire-vec")))) or (nth(2, v0) is None)):
                    return (None, [sym("trap"), "type", "v.reduce expects non-empty xaire-vec"])
                elif (not al_truthy(xaire_simd_vec_matches_mty_p(v0, mty))):
                    return (None, [sym("trap"), "type", "v.reduce operand mismatches imm-type"])
                else:
                    ety = nth(1, v0)
                    es = nth(2, v0)
                    is_fl = (al_equal(ety, "f64") or al_equal(ety, "f32"))
                    if (not al_truthy(xaire_simd_reduce_op_ok_p(rop, is_fl))):
                        return (None, [sym("trap"), "type", ("v.reduce invalid reduction op " + rop)])
                    else:
                        init = (xaire_simd_lane_to_f64(ety, head(es)) if al_truthy(is_fl) else head(es))
                        red = xaire_simd_reduce_loop(rop, ety, tail(es), init)
                        res = (xaire_mk_f64(red) if al_truthy(is_fl) else xaire_mk_int_typed(red, ety))
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.or"):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "v.or expects 2 vectors"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                v1 = nth(1, vals)
                if ((not al_truthy(xaire_tag_head_p(v0, sym("xaire-vec")))) or
                    (not al_truthy(xaire_tag_head_p(v1, sym("xaire-vec")))) or
                    (not al_equal(nth(1, v0), nth(1, v1))) or
                    (not al_num_eq(xaire_list_len(nth(2, v0)), xaire_list_len(nth(2, v1))))):
                    return (None, [sym("trap"), "type", "v.or expects matching xaire-vec operands"])
                else:
                    ety = nth(1, v0)
                    res = xaire_mk_vec(ety, xaire_simd_or_loop(ety, nth(2, v0), nth(2, v1), None))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.widen"):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        vty = head(mr)
        rem = tail(mr)
        if ((not (pairp(vty) and al_eq(head(vty), sym("vec")))) or (not al_num_eq(xaire_list_len(rem), 1))):
            return (None, [sym("trap"), "type", "v.widen invalid vector type or args"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                if ((not al_truthy(xaire_tag_head_p(v0, sym("xaire-vec")))) or
                    (xaire_list_len(nth(2, v0)) < nth(2, vty))):
                    return (None, [sym("trap"), "type", "v.widen expects a xaire-vec with enough lanes"])
                else:
                    res = xaire_mk_vec(nth(1, vty), xaire_simd_widen_loop(nth(1, v0), nth(1, vty), nth(2, v0), nth(2, vty), None))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.extract"):
        mr = xaire_extract_mty_and_rest(args, d0ty)
        rty = head(mr)
        rem = tail(mr)
        k_op = (nth(1, rem) if (pairp(rem) and pairp(tail(rem))) else None)
        k = (nth(1, k_op) if (pairp(k_op) and al_eq(head(k_op), sym("imm-i"))) else -1)
        if ((rty is None) or (k < 0) or (not al_num_eq(xaire_list_len(rem), 2))):
            return (None, [sym("trap"), "type", "v.extract expects a type, a vector and an immediate index"])
        else:
            ok, vals = xaire_eval_ops_loop([head(rem)], env, mdata, vt, None)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                ety = (nth(1, v0) if al_truthy(xaire_tag_head_p(v0, sym("xaire-vec"))) else None)
                es = (None if (ety is None) else nth(2, v0))
                vec_p = (pairp(rty) and al_eq(head(rty), sym("vec")))
                m = (nth(2, rty) if al_truthy(vec_p) else 1)
                first = (k * m)
                if ((ety is None) or ((first + m) > xaire_list_len(es))):
                    return (None, [sym("trap"), "type", "v.extract lane or part out of range"])
                else:
                    part = xaire_simd_take(xaire_simd_drop(es, first), m, None)
                    lane = head(part)
                    res = (xaire_mk_vec(ety, part) if al_truthy(vec_p) else (xaire_mk_f64(xaire_simd_lane_to_f64(ety, lane)) if (al_equal(ety, "f64") or al_equal(ety, "f32")) else xaire_mk_int_typed(lane, ety)))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(op, "v.zeroupper"):
        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), env))
    else:
        return (None, [sym("trap"), "user", ("unknown simd op " + op)])

# Tests whether a dereferenced scrutinee matches a parsed `switch` / `h.case` key descriptor.
def xaire_match_sw_key_p(v: Any, kdesc: XaaeAnyList) -> bool:
    ktag = head(kdesc)
    if al_eq(ktag, sym("k-int")):
        nv = xaire_unwrap_strict_int(v)
        return (numberp(nv) and al_bool(al_num_eq(nv, nth(1, kdesc))))
    elif al_eq(ktag, sym("k-sym")):
        return (
            al_bool((not (v is None))) and
            (
                al_bool((not al_eq(v, True))) and
                (symbolp(v) and al_equal(symbol_to_string(v), nth(1, kdesc)))
            )
        )
    elif al_eq(ktag, sym("k-str")):
        return (stringp(v) and al_equal(v, nth(1, kdesc)))
    elif al_eq(ktag, sym("k-nil")):
        return al_bool((v is None))
    elif al_eq(ktag, sym("k-t")):
        return al_eq(v, True)
    else:
        return None

# Scans `switch` / `h.case` arms in order, returning the first matching target block or trailing default `blk-ref`.
def xaire_match_case_arms(v: Any, arms: XaaeAnyList, dead_gens: XaaeGenSet):
    if (arms is None):
        return None
    else:
        arm = head(arms)
        if al_eq(head(arm), sym("sw-arm")):
            if al_truthy(xaire_match_sw_key_p(v, nth(1, arm))):
                return nth(2, arm)
            else:
                return xaire_match_case_arms(v, tail(arms), dead_gens)
        elif al_eq(head(arm), sym("blk-ref")):
            return arm
        else:
            return xaire_match_case_arms(v, tail(arms), dead_gens)

# Checks a function's attribute list for `var-results`, indicating variable-arity multi-value return padding.
def xaire_var_results_p(attrs: XaaeAnyList) -> bool:
    if (attrs is None):
        return None
    elif al_equal(xaire_ident_str(head(attrs)), "var-results"):
        return True
    else:
        return xaire_var_results_p(tail(attrs))

# Determines whether a call site should pad/truncate multi-value returns (indirect/MV/builtin calls or `var-results` callees).
def xaire_call_fills_results_p(callee_fn: XaaeAnyList, st: XaaeState) -> bool:
    ins = al_vec_ref(nth(3, xaire_st_blk(st)), xaire_st_pc(st))
    op = nth(2, ins)
    args = nth(3, ins)
    rname = (nth(1, head(args)) if (al_equal(op, "call.rt") and pairp(args)) else None)
    return (
        True
        if al_equal(op, "call.clo")
        else (
            True
            if al_equal(op, "h.mv.call")
            else (
                True
                if al_equal(rname, "rt_b_funcall")
                else (
                    True
                    if al_equal(rname, "rt_b_apply")
                    else al_or(
                        xaire_var_results_p(nth(7, callee_fn)),
                        lambda: al_bool((xaire_list_len(nth(3, callee_fn)) >= 1))
                    )
                )
            )
        )
    )

# Removes any existing occurrence of guard kind `k` from a pending ret-guard list before move-to-front insertion.
def xaire_rg_remove(k, rgs, acc):
    if (rgs is None):
        return reverse(acc)
    elif al_equal(k, head(rgs)):
        return xaire_rg_remove(k, tail(rgs), acc)
    else:
        return xaire_rg_remove(k, tail(rgs), cons(head(rgs), acc))

# Inserts guard kind `k` at the front of the active frame's pending ret-guard list (preserving inner-to-outer order).
def xaire_rg_add(k, rgs):
    if (k is None):
        return rgs
    else:
        return cons(k, xaire_rg_remove(k, rgs, None))

# Extracts the string kind from a terminator's `(attr ret-guard <kind>)` attribute, or nil when absent.
def xaire_term_retguard(attrs):
    if (attrs is None):
        return None
    elif (pairp(head(attrs)) and
        al_equal(xaire_ident_str(head(head(attrs))), "ret-guard") and
        pairp(tail(head(attrs)))):
        v = nth(1, head(attrs))
        if stringp(v):
            return v
        elif symbolp(v):
            return symbol_to_string(v)
        else:
            return None
    else:
        return xaire_term_retguard(tail(attrs))

# Records a tailcall's ret-guard kind in O(1) space on the top call-stack frame (or a single `'root-rg` frame).
def xaire_push_tail_rg(rg, st):
    if (rg is None):
        return st
    else:
        cstk = xaire_st_cstk(st)
        ncstk = ([[sym("root-rg"), None, None, None, None, -1, None, None, [rg]]] if (cstk is None) else ((
            lambda fr:
                cons(
                    [sym("root-rg"), None, None, None, None, -1, None, None, xaire_rg_add(rg, nth(8, fr))],
                    tail(cstk)
                )
        )(head(cstk)) if al_eq(head(head(cstk)), sym("root-rg")) else ((
            lambda fr:
                cons(
                    [
                        sym("try-frame"),
                        nth(1, fr),
                        nth(2, fr),
                        nth(3, fr),
                        nth(4, fr),
                        nth(5, fr),
                        nth(6, fr),
                        nth(7, fr),
                        xaire_rg_add(rg, nth(8, fr)),
                        nth(9, fr),
                        nth(10, fr),
                        nth(11, fr)
                    ],
                    tail(cstk)
                )
        )(head(cstk)) if al_eq(head(head(cstk)), sym("try-frame")) else (
            lambda fr:
                cons(
                    [
                        nth(0, fr),
                        nth(1, fr),
                        nth(2, fr),
                        nth(3, fr),
                        nth(4, fr),
                        nth(5, fr),
                        nth(6, fr),
                        nth(7, fr),
                        xaire_rg_add(rg, nth(8, fr))
                    ],
                    tail(cstk)
                )
        )(head(cstk)))))
        return [
            st[0],
            st[1],
            st[2],
            st[3],
            ncstk,
            st[5],
            st[6],
            st[7],
            st[8],
            st[9],
            st[10],
            st[11],
            st[12],
            st[13],
            st[14],
            st[15],
            st[16],
            st[17],
            st[18],
            st[19],
            st[20],
            st[21]
        ]

# Checks a single return value against a pending list of ret-guard kinds in inner-to-outer order, trapping on mismatch.
def xaire_check_rgs_loop(rgs, v, dgen, mem):
    if (rgs is None):
        return (True, True)
    elif al_equal(head(rgs), "any"):
        return xaire_check_rgs_loop(tail(rgs), v, dgen, mem)
    else:
        okm, hit = xaire_val_is_kind_p(v, head(rgs), dgen, mem)
        if (okm is None):
            return (None, hit)
        elif (hit is None):
            return (None, [sym("trap"), "type", ("ret-guard failed: expected " + head(rgs))])
        else:
            return xaire_check_rgs_loop(tail(rgs), v, dgen, mem)

# Truncates multi-value results to one value and runs any pending frame ret-guards before resuming the caller.
def xaire_apply_frame_rgs(rgs, rvals, dgen, mem):
    if (rgs is None):
        return (True, rvals)
    else:
        v0 = (head(rvals) if pairp(rvals) else None)
        ok, err = xaire_check_rgs_loop(rgs, v0, dgen, mem)
        if (ok is None):
            return (None, err)
        else:
            return (True, [v0])

# Invokes an AIR function (with optional active closure), performing O(1) TCO frame replacement
# on tail calls and trapping if a tail call occurs inside an active catch or arena region.
def xaire_exec_call_clo(callee_fn: XaaeAnyList, arg_vals: XaaeAnyList, clo_v: Any, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    cfid = xaire_st_cfid(st)
    kstk = xaire_st_kstk(st)
    astk = xaire_st_astk(st)
    if (al_truthy(is_tail) and
        ((pairp(kstk) and al_num_eq(nth(0, head(kstk)), cfid)) or
            (pairp(astk) and al_num_eq(tail(head(astk)), cfid)))):
        return (None, [sym("trap"), "user", "tailcall illegal inside active catch or arena region"])
    else:
        fparams = nth(2, callee_fn)
        bmap = nth(4, callee_fn)
        entry_name = nth(5, callee_fn)
        eblk = bmap.get(entry_name)
        ok, env1 = xaire_bind_params_loop(fparams, arg_vals, {}, xaire_st_chkf(st), xaire_st_dgen(st), xaire_st_mem(st), nth(1, callee_fn))
        if (ok is None):
            return (None, env1)
        else:
            ok2, env2 = xaire_bind_params_loop(nth(2, eblk), arg_vals, env1, xaire_st_chkf(st), xaire_st_dgen(st), xaire_st_mem(st), (nth(1, callee_fn) + ":entry"))
            if (ok2 is None):
                return (None, env2)
            elif al_truthy(is_tail):
                return (True, [
                    callee_fn,
                    eblk,
                    0,
                    env2,
                    st[4],
                    kstk,
                    astk,
                    st[7],
                    st[8],
                    st[9],
                    st[10],
                    st[11],
                    st[12],
                    (st[13] - 1),
                    (st[14] + 1),
                    st[15],
                    st[16],
                    st[17],
                    st[18],
                    cfid,
                    st[20],
                    clo_v
                ])
            else:
                nfid = st[18]
                ret_frame = [
                    xaire_st_fn(st),
                    xaire_st_blk(st),
                    al_wrap((xaire_st_pc(st) + 1)),
                    xaire_st_env(st),
                    dsts,
                    cfid,
                    xaire_st_cur_clo(st),
                    xaire_call_fills_results_p(callee_fn, st),
                    None
                ]
                return (True, [
                    callee_fn,
                    eblk,
                    0,
                    env2,
                    cons(ret_frame, st[4]),
                    kstk,
                    astk,
                    st[7],
                    st[8],
                    st[9],
                    st[10],
                    st[11],
                    st[12],
                    (st[13] - 1),
                    (st[14] + 1),
                    st[15],
                    st[16],
                    st[17],
                    (nfid + 1),
                    nfid,
                    st[20],
                    clo_v
                ])

# Direct non-closure wrapper around `xaire-exec-call-clo` for `call`, `call.u`, `tailcall`, and `tailcall.u`.
def xaire_exec_call(callee_fn: XaaeAnyList, arg_vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    return xaire_exec_call_clo(callee_fn, arg_vals, None, dsts, is_tail, st)

# Left-folds variadic builtin arithmetic (`+`, `-`, `*`) through two-argument runtime routines.
# !caps: !try
def xaire_fold_rt_binop(rname: str, acc: Any, rest: XaaeAnyList, st: XaaeState):
    if (rest is None):
        return (True, [acc])
    else:
        ok, r = xaire_call_rt(rname, [acc, head(rest)], st)
        if (ok is None):
            return (None, r)
        else:
            return xaire_fold_rt_binop(rname, head(r), tail(rest), st)

# Puts flat alternating key/value closure arguments into acc for the first-class `map` builtin (rt_b_map_new).
# !caps: !try
def xaire_map_new_loop(acc: Any, kvs: XaaeAnyList, st: XaaeState):
    if (kvs is None):
        return (True, [acc])
    else:
        ok, r = xaire_call_rt("rt_b_map_put", [acc, head(kvs), head(tail(kvs))], st)
        if (ok is None):
            return (None, r)
        else:
            return xaire_map_new_loop(head(r), tail(tail(kvs)), st)

# Translate the spelling of a first-class builtin to a packed runtime label, if it is supported.
def xaire_packed_builtin_label(name: str, i: int, acc: XaaeStrList) -> str:
    if (i >= al_len(name)):
        return ("rt_b_" + bytes_concat(reverse(acc)))
    else:
        ch = al_at(name, i)
        return xaire_packed_builtin_label(name, al_wrap((i + 1)), cons(bytes_byte((95 if al_num_eq(ch, 45) else ch)), acc))

# Dispatches `__xa_b_*` first-class builtin closures inside `call.clo`.
# !caps: !try
def xaire_call_builtin_vals(bname: str, vals: XaaeAnyList, st: XaaeState):
    dgen = xaire_st_dgen(st)
    astk = xaire_st_astk(st)
    mem = xaire_st_mem(st)
    if al_equal(bname, "vec"):
        return xaire_call_rt("rt_b_vec", vals, st)
    elif al_equal(bname, "map"):
        if al_num_eq((xaire_list_len(vals) & 1), 1):
            return (None, [sym("trap"), "user", "map expects even number of key/value arguments\n"])
        else:
            ok0, r0 = xaire_call_rt("rt_b_make_map", None, st)
            if (ok0 is None):
                return (None, r0)
            else:
                return xaire_map_new_loop(head(r0), vals, st)
    elif al_equal(bname, "error"):
        if (vals is None):
            return (None, [sym("trap"), "user", "error"])
        else:
            okf, parts = xaire_fmt_trap_vals(vals, dgen, mem, None)
            if (okf is None):
                return (None, parts)
            else:
                return (None, [sym("trap"), "user", xaire_join_sp(parts)])
    elif al_equal(bname, "+"):
        if (vals is None):
            return (True, [0])
        elif (tail(vals) is None):
            return xaire_call_rt("rt_add2", [head(vals), 0], st)
        else:
            return xaire_fold_rt_binop("rt_add2", head(vals), tail(vals), st)
    elif al_equal(bname, "-"):
        if (vals is None):
            return (None, [sym("trap"), "arity", "- expects at least 1 arg"])
        elif (tail(vals) is None):
            return xaire_call_rt("rt_sub2", [0, head(vals)], st)
        else:
            return xaire_fold_rt_binop("rt_sub2", head(vals), tail(vals), st)
    elif al_equal(bname, "*"):
        if (vals is None):
            return (True, [1])
        elif (tail(vals) is None):
            return xaire_call_rt("rt_mul2", [head(vals), 1], st)
        else:
            return xaire_fold_rt_binop("rt_mul2", head(vals), tail(vals), st)
    elif al_equal(bname, "/"):
        return xaire_call_rt("rt_div2", vals, st)
    elif al_equal(bname, "mod"):
        return xaire_call_rt("rt_mod2", vals, st)
    elif al_equal(bname, "<"):
        return xaire_call_rt("rt_b_lt", vals, st)
    elif al_equal(bname, "<="):
        return xaire_call_rt("rt_b_le", vals, st)
    elif al_equal(bname, ">"):
        return xaire_call_rt("rt_b_gt", vals, st)
    elif al_equal(bname, ">="):
        return xaire_call_rt("rt_b_ge", vals, st)
    elif al_equal(bname, "="):
        return xaire_call_rt("rt_b_num_eq", vals, st)
    elif al_equal(bname, "equal"):
        return xaire_call_rt("rt_b_equal", vals, st)
    elif al_equal(bname, "eq"):
        if al_num_eq(xaire_list_len(vals), 2):
            ok1, da = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (ok1 is None):
                return (None, da)
            else:
                ok2, db = xaire_deref_mem(nth(1, vals), dgen, mem)
                if (ok2 is None):
                    return (None, db)
                else:
                    return (True, [
                        ((True if (al_num_eq(nth(1, da), nth(1, db)) and al_num_eq(nth(2, da), nth(2, db))) else None) if (al_truthy(xaire_tag_head_p(da, sym("xaire-href"))) and
                            al_truthy(xaire_tag_head_p(db, sym("xaire-href")))) else (True if al_eq(da, db) else None))
                    ])
        else:
            return (None, [sym("trap"), "arity", "eq expects 2 args"])
    elif al_equal(bname, "cons"):
        return xaire_call_rt("rt_b_cons", vals, st)
    elif (al_equal(bname, "car") or
        al_equal(bname, "cdr") or
        al_equal(bname, "caar") or
        al_equal(bname, "cadr") or
        al_equal(bname, "cdar") or
        al_equal(bname, "cddr")):
        return xaire_rt_accessor(("rt_b_" + bname), vals, dgen, mem)
    elif al_equal(bname, "list"):
        return (True, [xaire_wrap_arena(vals, astk)])
    elif (al_equal(bname, "not") or al_equal(bname, "null")):
        if al_num_eq(xaire_list_len(vals), 1):
            okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
            if (okd is None):
                return (None, dv)
            else:
                return (True, [(True if (dv is None) else None)])
        else:
            return (None, [sym("trap"), "arity", (bname + " expects 1 arg")])
    elif al_equal(bname, "numberp"):
        return xaire_call_rt("rt_b_numberp", vals, st)
    elif al_equal(bname, "strbufp"):
        return xaire_call_rt("rt_b_strbufp", vals, st)
    elif al_equal(bname, "strbuf-push-byte!"):
        return xaire_call_rt("rt_b_strbuf_push_byte", vals, st)
    elif al_equal(bname, "strbuf-push-str!"):
        return xaire_call_rt("rt_b_strbuf_push_str", vals, st)
    elif al_equal(bname, "strbuf-push-slice!"):
        return xaire_call_rt("rt_b_strbuf_push_slice", vals, st)
    elif al_equal(bname, "strbuf-push-i64!"):
        return xaire_call_rt("rt_b_strbuf_push_i64", vals, st)
    elif al_equal(bname, "strbuf-clear!"):
        return xaire_call_rt("rt_b_strbuf_clear", vals, st)
    elif (al_equal(bname, "pairp") or
        al_equal(bname, "stringp") or
        al_equal(bname, "symbolp") or
        al_equal(bname, "vecp") or
        al_equal(bname, "mapp") or
        al_equal(bname, "f64p") or
        al_equal(bname, "slicep") or
        al_equal(bname, "functionp") or
        al_equal(bname, "pidp") or
        al_equal(bname, "futurep")):
        if al_num_eq(xaire_list_len(vals), 1):
            k = ("closure" if al_equal(bname, "functionp") else ("string" if al_equal(bname, "stringp") else ("map" if al_equal(bname, "mapp") else al_sub(bname, 0, al_wrap((al_len(bname) - 1))))))
            okk, res = xaire_val_is_kind_p(nth(0, vals), k, dgen, mem)
            if (okk is None):
                return (None, res)
            else:
                return (True, [(True if al_truthy(res) else None)])
        else:
            return (None, [sym("trap"), "arity", (bname + " expects 1 arg")])
    elif al_equal(bname, "vec-len"):
        return xaire_call_rt("rt_b_vec_len", vals, st)
    elif al_equal(bname, "length"):
        return xaire_call_rt("rt_b_length", vals, st)
    elif al_equal(bname, "vec-ref"):
        return xaire_call_rt("rt_b_vec_ref", vals, st)
    elif al_equal(bname, "vec-set"):
        return xaire_call_rt("rt_b_vec_set", vals, st)
    elif (al_equal(bname, "string-eq-at") or al_equal(bname, "bytes-span-eq")):
        return xaire_call_rt("rt_b_string_eq_at", vals, st)
    elif al_equal(bname, "string-join"):
        return xaire_call_rt("rt_b_string_join", vals, st)
    elif al_equal(bname, "string-length"):
        return xaire_call_rt("rt_b_string_length", vals, st)
    elif al_equal(bname, "string-find"):
        return xaire_call_rt("rt_b_string_find", vals, st)
    elif al_equal(bname, "string-ref"):
        return xaire_call_rt("rt_b_string_ref", vals, st)
    elif al_equal(bname, "char-code"):
        return xaire_call_rt("rt_b_char_code", vals, st)
    elif (al_equal(bname, "sub") or al_equal(bname, "substring")):
        return xaire_call_rt("rt_b_substring", vals, st)
    elif al_equal(bname, "string-downcase"):
        return xaire_call_rt("rt_b_string_downcase", vals, st)
    elif al_equal(bname, "string-to-number"):
        return xaire_call_rt("rt_b_string_to_number", vals, st)
    elif al_equal(bname, "string-to-symbol"):
        return xaire_call_rt("rt_b_string_to_symbol", vals, st)
    elif al_equal(bname, "sym"):
        return xaire_call_rt("rt_b_sym", vals, st)
    elif al_equal(bname, "int"):
        return xaire_call_rt("rt_b_int", vals, st)
    elif al_equal(bname, "f64"):
        return xaire_call_rt("rt_b_f64", vals, st)
    elif al_equal(bname, "f64->int"):
        return xaire_call_rt("rt_b_f64_to_int", vals, st)
    elif al_equal(bname, "f64->str"):
        return xaire_call_rt("rt_b_f64_to_str", vals, st)
    elif al_equal(bname, "nth"):
        return xaire_call_rt("rt_b_nth", vals, st)
    elif (al_equal(bname, "char-code-at") or al_equal(bname, "byte")):
        return xaire_call_rt("rt_b_char_code_at", vals, st)
    elif (al_equal(bname, "cat") or al_equal(bname, "string-append")):
        return xaire_call_rt("rt_b_string_append", vals, st)
    elif al_equal(bname, "make-map"):
        return xaire_call_rt("rt_b_make_map", vals, st)
    elif al_equal(bname, "map-len"):
        return xaire_call_rt("rt_b_map_len", vals, st)
    elif (al_equal(bname, "get") or al_equal(bname, "map-get")):
        return xaire_call_rt("rt_b_map_get", vals, st)
    elif (al_equal(bname, "has") or al_equal(bname, "map-has")):
        return xaire_call_rt("rt_b_map_has", vals, st)
    elif al_equal(bname, "map-put"):
        return xaire_call_rt("rt_b_map_put", vals, st)
    elif al_equal(bname, "put"):
        return xaire_call_rt("rt_b_put", vals, st)
    elif al_equal(bname, "len"):
        return xaire_call_rt("rt_b_len", vals, st)
    elif al_equal(bname, "at"):
        return xaire_call_rt("rt_b_at", vals, st)
    elif al_equal(bname, "elt"):
        return xaire_call_rt("rt_b_elt", vals, st)
    elif al_equal(bname, "append"):
        return xaire_call_rt("rt_b_append", vals, st)
    elif al_equal(bname, "assoc"):
        return xaire_call_rt("rt_b_assoc", vals, st)
    elif al_equal(bname, "member"):
        return xaire_call_rt("rt_b_member", vals, st)
    elif al_equal(bname, "map-keys"):
        return xaire_call_rt("rt_b_map_keys", vals, st)
    elif (al_equal(bname, "del") or al_equal(bname, "map-del")):
        return xaire_call_rt("rt_b_map_del", vals, st)
    elif al_equal(bname, "map-from-pairs"):
        return xaire_call_rt("rt_b_map_from_pairs", vals, st)
    elif al_equal(bname, "map-merge"):
        return xaire_call_rt("rt_b_map_merge", vals, st)
    elif al_equal(bname, "str"):
        return xaire_call_rt("rt_b_str", vals, st)
    elif al_equal(bname, "format-sexp"):
        return xaire_call_rt("rt_b_format_sexp", vals, st)
    elif al_equal(bname, "format-program"):
        return xaire_call_rt("rt_b_format_program", vals, st)
    elif al_equal(bname, "parse-lisp"):
        return xaire_call_rt("rt_b_parse_lisp", vals, st)
    elif al_equal(bname, "number-to-string"):
        return xaire_call_rt("rt_b_number_to_string", vals, st)
    elif al_equal(bname, "symbol-to-string"):
        return xaire_call_rt("rt_b_symbol_to_string", vals, st)
    elif al_equal(bname, "sha256"):
        return xaire_call_rt("rt_b_sha256", vals, st)
    elif al_equal(bname, "hmac-sha256"):
        return xaire_call_rt("rt_b_hmac_sha256", vals, st)
    elif (al_equal(bname, "fx+") or
        al_equal(bname, "fx-") or
        al_equal(bname, "fx*") or
        al_equal(bname, "fx/") or
        al_equal(bname, "fxmod") or
        al_equal(bname, "fx<") or
        al_equal(bname, "fx>") or
        al_equal(bname, "fx<=") or
        al_equal(bname, "fx>=") or
        al_equal(bname, "fx=") or
        al_equal(bname, "fxand") or
        al_equal(bname, "fxor") or
        al_equal(bname, "fxxor") or
        al_equal(bname, "fxshl") or
        al_equal(bname, "fxshr")):
        return xaire_rt_fx(bname, vals, dgen)
    elif al_equal(bname, "f64+"):
        return xaire_call_rt("rt_b_f64_add", vals, st)
    elif al_equal(bname, "f64-"):
        return xaire_call_rt("rt_b_f64_sub", vals, st)
    elif al_equal(bname, "f64*"):
        return xaire_call_rt("rt_b_f64_mul", vals, st)
    elif al_equal(bname, "f64/"):
        return xaire_call_rt("rt_b_f64_div", vals, st)
    elif al_equal(bname, "f64<"):
        return xaire_call_rt("rt_b_f64_lt", vals, st)
    elif al_equal(bname, "f64>"):
        return xaire_call_rt("rt_b_f64_gt", vals, st)
    elif al_equal(bname, "f64="):
        return xaire_call_rt("rt_b_f64_eq", vals, st)
    elif al_equal(bname, "f64sqrt"):
        return xaire_call_rt("rt_b_f64_sqrt", vals, st)
    elif al_equal(bname, "reverse"):
        return xaire_call_rt("rt_b_reverse", vals, st)
    else:
        rname = xaire_packed_builtin_label(bname, 0, None)
        pspec = xaire_packed_rt_spec(rname)
        if (not (pspec is None)):
            return xaire_call_packed_rt(rname, pspec, vals, st)
        else:
            bspec = xaire_byte_op(bname)
            if (bspec is None):
                return (sym("unknown"), None)
            else:
                return xaire_call_byte_op(bspec, vals, st)

# AIR SSA identifiers are strings. Symbol keys keep the result-count
# tables separate from every identifier the parser can introduce.
def xaire_save_result_count(env: XaaeEnvMap, kind: str, name: str, count: Any) -> XaaeEnvMap:
    counts = al_map_get_or(env, kind, {})
    return map_put(env, kind, map_put(counts, name, count))

# Looks up a recorded dynamic multi-value result count from an environment's symbol-keyed table.
def xaire_read_result_count(env: XaaeEnvMap, kind: str, name: str):
    counts = env.get(kind)
    if (counts is None):
        return None
    else:
        return counts.get(name)

# Records the actual returned MV count for multi-destination calls so downstream `catch-result-count` attrs preserve arity.
def xaire_save_call_result_count(dsts: XaaeAnyList, rvals: XaaeAnyList, env: XaaeEnvMap) -> XaaeEnvMap:
    if ((dsts is None) or (tail(dsts) is None)):
        return env
    else:
        return xaire_save_result_count(env, sym("xaire-call-results"), nth(0, head(dsts)), xaire_list_len(rvals))

# Returns engine state with its Thread Context slot map replaced, preserving all other fields.
# local
def xaire_st_with_tc(st: XaaeState, ntc: XaaeMemMap) -> XaaeState:
    return [
        st[0],
        st[1],
        st[2],
        st[3],
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        st[9],
        st[10],
        st[11],
        ntc,
        st[13],
        st[14],
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        st[20],
        st[21]
    ]

# Scans a block's instruction vector for `l.clo.self` so `call.clo` distinguishes capture-loading lambdas from legacy arg-prepended ones.
def xaire_insts_has_clo_self_p(insts: XaaeAnyVec, i: int, n: int) -> bool:
    if (i >= n):
        return None
    elif al_equal(nth(2, al_vec_ref(insts, i)), "l.clo.self"):
        return True
    else:
        return xaire_insts_has_clo_self_p(insts, al_wrap((i + 1)), n)

# Checks whether a parsed AIR function's entry block accesses its closure via `l.clo.self`.
def xaire_fn_uses_clo_self_p(fn: XaaeAnyList) -> bool:
    eblk = (nth(4, fn)).get(nth(5, fn))
    if (eblk is None):
        return None
    else:
        insts = nth(3, eblk)
        return xaire_insts_has_clo_self_p(insts, 0, al_len(insts))

# Extracts the string error payload from a `(trap kind msg)` tuple for `xa-try`'s `#(err msg)` result.
def xaire_trap_err_msg(trap_res: XaaeAnyList) -> str:
    m = nth(2, trap_res)
    if stringp(m):
        return m
    else:
        return xaire_format_val(m)

# Walks the call stack to locate the nearest enclosing `'try-frame` and its outer remainder.
def xaire_find_try_frame(cstk: XaaeAnyList):
    if (cstk is None):
        return (None, None)
    elif al_eq(head(head(cstk)), sym("try-frame")):
        return (head(cstk), tail(cstk))
    else:
        return xaire_find_try_frame(tail(cstk))

# Restores saved caller state from a `'try-frame` while preserving live heap, TC, fuel, and cycle updates.
def xaire_restore_try_st(tf: XaaeAnyList, outer_cstk: XaaeAnyList, nastk: XaaeArenaStack, ndgen: XaaeGenSet, st: XaaeState) -> XaaeState:
    return [
        nth(1, tf),
        nth(2, tf),
        nth(3, tf),
        nth(4, tf),
        outer_cstk,
        nth(10, tf),
        nastk,
        xaire_st_ngen(st),
        ndgen,
        xaire_st_agen(st),
        xaire_st_mem(st),
        xaire_st_hp(st),
        xaire_st_tc(st),
        xaire_st_fuel(st),
        xaire_st_cyc(st),
        xaire_st_data(st),
        xaire_st_fmap(st),
        xaire_st_chkf(st),
        xaire_st_nfid(st),
        nth(5, tf),
        xaire_st_asize(st),
        nth(6, tf)
    ]

# Unwinds arenas to a specific `'try-frame`'s saved depth and delivers `#(err msg)` to its continuation.
def xaire_unwind_trap_frame(trap_res: XaaeAnyList, tf: XaaeAnyList, outer_cstk: XaaeAnyList, st: XaaeState):
    ua = xaire_unwind_arenas_to(xaire_st_astk(st), nth(11, tf), xaire_st_dgen(st))
    nastk = head(ua)
    ndgen = tail(ua)
    st_out = xaire_restore_try_st(tf, outer_cstk, nastk, ndgen, st)
    err_vec = xaire_wrap_arena([sym("err"), xaire_trap_err_msg(trap_res)], nastk)
    return xaire_return_rvals([err_vec], nth(7, tf), nth(9, tf), st_out)

# Catches non-fuel `'trap` outcomes into the nearest enclosing `'try-frame`; passes through `'done`, `'fact-fail`, `"fuel"`, and uncaught traps.
def xaire_unwind_trap(res: XaaeAnyList, st: XaaeState):
    if (pairp(res) and al_eq(head(res), sym("trap")) and (not al_equal(nth(1, res), "fuel"))):
        tf, outer_cstk = xaire_find_try_frame(xaire_st_cstk(st))
        if (tf is None):
            return (None, res)
        else:
            return xaire_unwind_trap_frame(res, tf, outer_cstk, st)
    else:
        return (None, res)

# Delivers runtime/builtin return values to the current call's destinations, or directly
# to the caller frame (popping stale catches and unwinding `'try-frame` boundaries) on tail calls.
def xaire_return_rvals(rvals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    fn = xaire_st_fn(st)
    blk = xaire_st_blk(st)
    pc = xaire_st_pc(st)
    env = xaire_st_env(st)
    dgen = xaire_st_dgen(st)
    mem = xaire_st_mem(st)
    chkf = xaire_st_chkf(st)
    if (not al_truthy(is_tail)):
        ins = al_vec_ref(nth(3, blk), pc)
        facts = nth(4, ins)
        ok2, nenv = xaire_bind_dsts_loop(dsts, xaire_fit_mv_vals(rvals, xaire_list_len(dsts), None), xaire_save_call_result_count(dsts, rvals, env), facts, chkf, dgen, mem, nth(1, fn))
        if (ok2 is None):
            return xaire_unwind_trap(nenv, st)
        else:
            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    else:
        cstk = xaire_st_cstk(st)
        if (cstk is None):
            return (None, cons(sym("done"), xaire_reify_mem_list(rvals, mem, dgen, None)))
        else:
            fr = head(cstk)
            rgs = nth(8, fr)
            okrg, rvals1 = xaire_apply_frame_rgs(rgs, rvals, dgen, mem)
            if al_eq(head(fr), sym("try-frame")):
                if (okrg is None):
                    return xaire_unwind_trap_frame(rvals1, fr, tail(cstk), st)
                else:
                    ua = xaire_unwind_arenas_to(xaire_st_astk(st), nth(11, fr), dgen)
                    nastk = head(ua)
                    ndgen = tail(ua)
                    st_out = xaire_restore_try_st(fr, tail(cstk), nastk, ndgen, st)
                    v0 = (head(rvals1) if pairp(rvals1) else None)
                    ok_vec = xaire_wrap_arena([sym("ok"), v0], nastk)
                    return xaire_return_rvals([ok_vec], nth(7, fr), nth(9, fr), st_out)
            elif (okrg is None):
                return xaire_unwind_trap(rvals1, st)
            elif al_eq(head(fr), sym("root-rg")):
                return (None, cons(sym("done"), xaire_reify_mem_list(rvals1, mem, dgen, None)))
            else:
                rfn = nth(0, fr)
                rblk = nth(1, fr)
                rpc = nth(2, fr)
                renv = nth(3, fr)
                rdsts = nth(4, fr)
                rfid = nth(5, fr)
                rclo = nth(6, fr)
                nkstk = xaire_drop_catches_for_frame(xaire_st_kstk(st), rfid)
                rins = al_vec_ref(nth(3, rblk), al_wrap((rpc - 1)))
                rfacts = nth(4, rins)
                ok2, nenv = (
    (True, renv)
    if (rdsts is None)
    else xaire_bind_dsts_loop(rdsts, (xaire_fit_mv_vals(rvals1, xaire_list_len(rdsts), None) if al_truthy(nth(7, fr)) else rvals1), xaire_save_call_result_count(rdsts, rvals1, renv), rfacts, chkf, dgen, mem, nth(1, rfn))
)
                if (ok2 is None):
                    return xaire_unwind_trap(nenv, st)
                else:
                    return (True, [
                        rfn,
                        rblk,
                        rpc,
                        nenv,
                        tail(cstk),
                        nkstk,
                        xaire_st_astk(st),
                        xaire_st_ngen(st),
                        dgen,
                        xaire_st_agen(st),
                        mem,
                        xaire_st_hp(st),
                        xaire_st_tc(st),
                        (xaire_st_fuel(st) - 1),
                        (xaire_st_cyc(st) + 1),
                        xaire_st_data(st),
                        xaire_st_fmap(st),
                        chkf,
                        st[18],
                        rfid,
                        xaire_st_asize(st),
                        rclo
                    ])

# Updates a raw-f64-struct (hk=120) or raw-i64-struct (hk=152) heap href per rt_vec_set_raw: preserves raw storage
# in a fresh virtual-heap copy for representable field writes (idx > 0), or materializes a boxed vector otherwise.
def xaire_raw_struct_set(addr: Any, hk: int, idx_v: Any, rep_v: Any, opname: str, st: XaaeState):
    mem = xaire_st_mem(st)
    dgen = xaire_st_dgen(st)
    astk = xaire_st_astk(st)
    totb = xaire_href_totb(addr, mem)
    nfields = al_div((totb - 8), 8)
    if (totb < 16):
        return (None, [sym("trap"), "type", (opname + " expects vec or struct")], st)
    else:
        oki, idx = xaire_resolve_idx(idx_v, nfields, opname)
        if (oki is None):
            return (None, idx, st)
        else:
            okv, drep = xaire_deref_mem(rep_v, dgen, mem)
            if (okv is None):
                return (None, drep, st)
            else:
                is_f64 = al_bool(al_num_eq(hk, 120))
                raw_ok = (
                    (
                        f64p(drep)
                        if al_truthy(is_f64)
                        else (
                            numberp(drep) and
                            (
                                al_bool((not f64p(drep))) and
                                (al_bool((drep >= xaire_i64_min())) and al_bool((drep <= xaire_i64_max())))
                            )
                        )
                    )
                    if (idx > 0)
                    else None
                )
                if al_truthy(raw_ok):
                    base = xaire_st_hp(st)
                    nhp = (base + totb)
                    m1 = xaire_memcpy_words_loop(mem, base, addr, 0, totb)
                    m2 = xaire_mem_store(m1, (base + 8 + (idx * 8)), ("f64" if al_truthy(is_f64) else "i64"), (xaire_mk_f64(drep) if al_truthy(is_f64) else xaire_mk_i64(drep)))
                    agen0 = xaire_st_agen(st)
                    agen1 = (agen0 if (astk is None) else xaire_record_alloc_gen(agen0, base, 0, totb, head(head(astk))))
                    asize1 = map_put(xaire_st_asize(st), base, totb)
                    st1 = xaire_st_with_mem(st, xaire_st_pc(st), xaire_st_env(st), agen1, m2, nhp, xaire_st_tc(st), 0, asize1)
                    return (True, xaire_mk_href(base, 5), st1)
                else:
                    tag_v = xaire_mem_load(mem, (addr + 8), "val")
                    fs = cons(tag_v, xaire_href_raw_struct_fields(mem, addr, 16, totb, is_f64, None))
                    nv = xaire_list_to_vec(xaire_list_set(fs, idx, rep_v))
                    return (True, xaire_wrap_arena(nv, astk), st)

# Executes rt_b_vec_set / rt_fbip_vec_set / rt_b_put with virtual-heap state updates for raw-struct hrefs,
# delegating all other receivers to xaire-call-rt.
# !caps: !try
def xaire_exec_vec_set_or_put(rname: str, vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    if al_num_eq(xaire_list_len(vals), 3):
        okd, dv = xaire_deref_live_href(nth(0, vals), xaire_st_dgen(st), xaire_st_agen(st))
        if (okd is None):
            return (None, dv)
        elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and
            al_num_eq(nth(2, dv), 5) and
            (not (xaire_st_mem(st) is None))):
            addr = nth(1, dv)
            hk = xaire_href_hdr_kind(addr, xaire_st_mem(st))
            if (al_equal(hk, 120) or al_equal(hk, 152)):
                oks, res, st1 = xaire_raw_struct_set(addr, hk, nth(1, vals), nth(2, vals), rname, st)
                if (oks is None):
                    return (None, res)
                else:
                    return xaire_return_rvals([res], dsts, is_tail, st1)
            else:
                okr, rvals = xaire_call_rt(rname, vals, st)
                if (okr is None):
                    return (None, rvals)
                else:
                    return xaire_return_rvals(rvals, dsts, is_tail, st)
        else:
            okr, rvals = xaire_call_rt(rname, vals, st)
            if (okr is None):
                return (None, rvals)
            else:
                return xaire_return_rvals(rvals, dsts, is_tail, st)
    else:
        okr, rvals = xaire_call_rt(rname, vals, st)
        if (okr is None):
            return (None, rvals)
        else:
            return xaire_return_rvals(rvals, dsts, is_tail, st)

# Executes `rt_b_write_stdout` / `__xa_b_write-stdout`, emitting raw bytes to stdout (or capturing into TC slot -3 in self-tests) and returning `t`.
# !caps: !io
def xaire_exec_write_stdout(vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    if (not al_num_eq(xaire_list_len(vals), 1)):
        return (None, [sym("trap"), "arity", "rt_b_write_stdout expects 1 arg"])
    else:
        okd, dv = xaire_deref(nth(0, vals), xaire_st_dgen(st))
        if (okd is None):
            return (None, dv)
        elif (not stringp(dv)):
            return (None, [sym("trap"), "type", "rt_b_write_stdout expects string"])
        else:
            tc = xaire_st_tc(st)
            cap = tc.get(-3)
            st1 = (
                xaire_st_with_tc(st, map_put(tc, -3, cons(sym("capture"), cons(dv, tail(cap)))))
                if (pairp(cap) and al_eq(head(cap), sym("capture")))
                else (write_stdout(dv), st)[-1]
            )
            okr, res = xaire_return_rvals([True], dsts, is_tail, st1)
            if (not (okr is None)):
                return (True, res)
            else:
                return (None, [sym("xaire-halt"), res, xaire_st_tc(st1)])

# Executes `rt_b_xa_try` / `__xa_b_xa-try`: validates closure before installing a `'try-frame` catch barrier and invokes the 0-arg thunk.
# !caps: (!io !try)
def xaire_exec_xa_try(vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    if (not al_num_eq(xaire_list_len(vals), 1)):
        return (None, [sym("trap"), "arity", "rt_b_xa_try expects 1 arg"])
    else:
        clo_v = nth(0, vals)
        ok, dc = xaire_deref(clo_v, xaire_st_dgen(st))
        if (ok is None):
            return (None, dc)
        elif (not al_truthy(xaire_tag_head_p(dc, sym("xaire-clo")))):
            return (None, [sym("trap"), "type", "xa-try expects a 0-arg function"])
        else:
            nfid = xaire_st_nfid(st)
            try_fid = nfid
            astk = xaire_st_astk(st)
            tf = [
                sym("try-frame"),
                xaire_st_fn(st),
                xaire_st_blk(st),
                xaire_st_pc(st),
                xaire_st_env(st),
                xaire_st_cfid(st),
                xaire_st_cur_clo(st),
                dsts,
                None,
                is_tail,
                xaire_st_kstk(st),
                xaire_list_len(astk)
            ]
            st_try = [
                xaire_st_fn(st),
                xaire_st_blk(st),
                xaire_st_pc(st),
                xaire_st_env(st),
                cons(tf, xaire_st_cstk(st)),
                None,
                astk,
                xaire_st_ngen(st),
                xaire_st_dgen(st),
                xaire_st_agen(st),
                xaire_st_mem(st),
                xaire_st_hp(st),
                xaire_st_tc(st),
                xaire_st_fuel(st),
                xaire_st_cyc(st),
                xaire_st_data(st),
                xaire_st_fmap(st),
                xaire_st_chkf(st),
                (nfid + 1),
                try_fid,
                xaire_st_asize(st),
                xaire_st_cur_clo(st)
            ]
            okc, res = xaire_exec_clo_call(clo_v, None, None, True, st_try)
            if (not (okc is None)):
                return (True, res)
            else:
                return xaire_unwind_trap(res, st_try)

# Evaluates `rt_b_force` by invoking the future's wrapped closure thunk in either tail or non-tail position.
# !caps: (!io !try)
def xaire_exec_force(vals: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    if (not al_num_eq(xaire_list_len(vals), 1)):
        return (None, [sym("trap"), "arity", "rt_b_force expects 1 arg"])
    else:
        okd, dv = xaire_deref(nth(0, vals), xaire_st_dgen(st))
        if (okd is None):
            return (None, dv)
        elif (not al_truthy(xaire_tag_head_p(dv, sym("xaire-fut")))):
            return (None, [sym("trap"), "type", ("rt_b_force: expected future, got " + xaire_format_val(nth(0, vals)))])
        else:
            cstk0 = xaire_st_cstk(st)
            fid0 = (xaire_st_cfid(st) if al_truthy(is_tail) else xaire_st_nfid(st))
            okc, nst = xaire_exec_clo_call(nth(1, dv), None, dsts, is_tail, st)
            if (okc is None):
                return (okc, nst)
            elif al_truthy(is_tail):
                return (True, xaire_push_task_rec(nst, (head(cstk0) if pairp(cstk0) else None), fid0))
            elif (pairp(xaire_st_cstk(nst)) and
                (not al_eq(xaire_st_cstk(nst), cstk0)) and
                al_eq(tail(xaire_st_cstk(nst)), cstk0)):
                return (True, xaire_push_task_rec(nst, head(xaire_st_cstk(nst)), fid0))
            else:
                return (True, nst)

# True when frame record fr is still on the call stack (compared by identity), i.e. the task returning through it
# has not returned or unwound yet; a nil record (a tail-forced task of the entry frame) stays live.
def xaire_frame_live_p(fr, cstk: XaaeAnyList) -> bool:
    if (fr is None):
        return True
    elif (cstk is None):
        return None
    elif al_eq(head(cstk), fr):
        return True
    else:
        return xaire_frame_live_p(fr, tail(cstk))

# Drops task records (innermost first) whose task already returned or unwound.
def xaire_live_task_recs(recs: XaaeAnyList, cstk: XaaeAnyList) -> XaaeAnyList:
    if (recs is None):
        return None
    elif al_truthy(xaire_frame_live_p(head(head(recs)), cstk)):
        return recs
    else:
        return xaire_live_task_recs(tail(recs), cstk)

# Records a forced future body as a task in TC slot -4: (return-frame . first-frame-id), so arenas it opens get the
# compiled runtime's fresh per-task with-arena budget (xaire-task-arena-depth).
def xaire_push_task_rec(st: XaaeState, fr, fid: int) -> XaaeState:
    tc = xaire_st_tc(st)
    live = xaire_live_task_recs(al_map_get_or(tc, -4, None), xaire_st_cstk(st))
    return xaire_st_with_tc(st, map_put(tc, -4, cons(cons(fr, fid), live)))

# Counts arena entries opened by frames with id >= fid (the frames of the innermost live task).
def xaire_count_arenas_from(astk: XaaeArenaStack, fid: int, acc: int) -> int:
    if (astk is None):
        return acc
    elif (tail(head(astk)) >= fid):
        return xaire_count_arenas_from(tail(astk), fid, al_wrap((acc + 1)))
    else:
        return xaire_count_arenas_from(tail(astk), fid, acc)

# Depth that counts toward the 64-level with-arena limit: all open arenas, or inside a forced future body only the
# ones opened since that task began (the compiled runtime gives every task a fresh budget).
def xaire_task_arena_depth(astk: XaaeArenaStack, cstk: XaaeAnyList, tc: XaaeMemMap) -> int:
    n = xaire_list_len(astk)
    if (n < 64):
        return n
    else:
        recs = xaire_live_task_recs(al_map_get_or(tc, -4, None), cstk)
        if (recs is None):
            return n
        else:
            return xaire_count_arenas_from(astk, tail(head(recs)), 0)

# Dispatches closure calls to AIR module functions (matching explicit, captured, or self-passing
# arity) or to `__xa_b_*` builtin routines.
# !caps: (!io !try)
def xaire_exec_clo_call(clo_v: Any, call_args: XaaeAnyList, dsts: XaaeAnyList, is_tail: bool, st: XaaeState):
    ok, dc = xaire_deref(clo_v, xaire_st_dgen(st))
    if (ok is None):
        return (None, dc)
    elif (not al_truthy(xaire_tag_head_p(dc, sym("xaire-clo")))):
        return (None, [sym("trap"), "type", ("call.clo: expected closure, got " + xaire_format_val(clo_v))])
    else:
        cname = nth(1, dc)
        caps = nth(2, dc)
        is_bclo = (pairp(tail(tail(tail(dc)))) and al_eq(nth(3, dc), sym("builtin")))
        callee = (None if al_truthy(is_bclo) else xaire_st_fmap(st).get(cname))
        if (not (callee is None)):
            nparams = xaire_list_len(nth(2, callee))
            ncaps = xaire_list_len(caps)
            nargs = xaire_list_len(call_args)
            if al_num_eq(nparams, nargs):
                return xaire_exec_call_clo(callee, call_args, clo_v, dsts, is_tail, st)
            elif ((ncaps > 0) and
                (not al_truthy(xaire_fn_uses_clo_self_p(callee))) and
                al_num_eq(nparams, (ncaps + nargs))):
                return xaire_exec_call_clo(callee, xaire_append(caps, call_args), clo_v, dsts, is_tail, st)
            elif ((ncaps > 0) and
                (not al_truthy(xaire_fn_uses_clo_self_p(callee))) and
                al_num_eq(nparams, (1 + nargs))):
                return xaire_exec_call_clo(callee, cons(dc, call_args), clo_v, dsts, is_tail, st)
            else:
                return (None, [sym("trap"), "arity", ("call.clo arity mismatch to " + cname)])
        else:
            bargs = xaire_append(caps, call_args)
            if al_equal(cname, "write-stdout"):
                return xaire_exec_write_stdout(bargs, dsts, is_tail, st)
            elif al_equal(cname, "xa-try"):
                return xaire_exec_xa_try(bargs, dsts, is_tail, st)
            elif al_equal(cname, "force"):
                return xaire_exec_force(bargs, dsts, is_tail, st)
            elif al_equal(cname, "vec-set"):
                return xaire_exec_vec_set_or_put("rt_b_vec_set", bargs, dsts, is_tail, st)
            elif al_equal(cname, "put"):
                return xaire_exec_vec_set_or_put("rt_b_put", bargs, dsts, is_tail, st)
            elif al_equal(cname, "funcall"):
                if (bargs is None):
                    return (None, [sym("trap"), "arity", "rt_b_funcall expects closure"])
                else:
                    return xaire_exec_clo_call(head(bargs), tail(bargs), dsts, is_tail, st)
            elif al_equal(cname, "apply"):
                if ((bargs is None) or (tail(bargs) is None)):
                    return (None, [sym("trap"), "arity", "rt_b_apply expects closure and args"])
                else:
                    oka, args = xaire_flatten_apply_args(tail(bargs), xaire_st_dgen(st), xaire_st_mem(st), None)
                    if al_truthy(oka):
                        return xaire_exec_clo_call(head(bargs), args, dsts, is_tail, st)
                    else:
                        return (None, args)
            else:
                okb, rvals = xaire_call_builtin_vals(cname, bargs, st)
                if al_eq(okb, sym("unknown")):
                    return (None, [sym("trap"), "user", ("call.clo: unknown closure target " + cname)])
                elif (okb is None):
                    return (None, rvals)
                else:
                    return xaire_return_rvals(rvals, dsts, is_tail, st)

# Dereferences and flattens the trailing proper-list argument of `rt_b_apply` into individual call arguments.
def xaire_flatten_apply_tail(xs: Any, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeAnyList):
    ok, dv = xaire_deref_mem(xs, dgen, mem)
    if (ok is None):
        return (None, dv)
    elif (dv is None):
        return (True, reverse(acc))
    elif (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))):
        ok1, el = xaire_deref(head(dv), dgen)
        if (ok1 is None):
            return (None, el)
        else:
            return xaire_flatten_apply_tail(tail(dv), dgen, mem, cons(el, acc))
    else:
        return (None, [sym("trap"), "type", "rt_b_apply expects proper list"])

# Collects leading positional arguments and appends the flattened final list argument for `rt_b_apply`.
def xaire_flatten_apply_args(args: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeAnyList):
    if (args is None):
        return (None, [sym("trap"), "arity", "rt_b_apply expects closure and list"])
    elif (tail(args) is None):
        return xaire_flatten_apply_tail(head(args), dgen, mem, acc)
    else:
        return xaire_flatten_apply_args(tail(args), dgen, mem, cons(head(args), acc))

# Main instruction dispatcher executing one AIR-H or AIR-L non-terminator instruction and returning updated state or a trap.
# local
# !caps: (!io !try)
def xaire_exec_inst(inst: XaaeAnyList, st: XaaeState):
    dsts = nth(1, inst)
    op = nth(2, inst)
    args = nth(3, inst)
    facts = nth(4, inst)
    fn = xaire_st_fn(st)
    blk = xaire_st_blk(st)
    pc = xaire_st_pc(st)
    env = xaire_st_env(st)
    vt = nth(6, fn)
    astk = xaire_st_astk(st)
    ngen = xaire_st_ngen(st)
    dgen = xaire_st_dgen(st)
    mem = xaire_st_mem(st)
    chkf = xaire_st_chkf(st)
    mdata = xaire_st_data(st)
    fmap = xaire_st_fmap(st)
    __xar_case_k = head(inst)
    if al_equal(__xar_case_k, sym("h.const")):
        if (args is None):
            return (None, [sym("trap"), "arity", "h.const expects 1 arg"])
        else:
            op0 = nth(0, args)
            t0 = head(op0)
            if al_eq(t0, sym("imm-i")):
                ok2, nenv = xaire_bind_dsts_loop(dsts, [nth(1, op0)], env, facts, chkf, dgen, mem, nth(1, fn))
                if (ok2 is None):
                    return (None, nenv)
                else:
                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
            elif al_eq(t0, sym("imm-f")):
                ok2, nenv = xaire_bind_dsts_loop(dsts, [nth(1, op0)], env, facts, chkf, dgen, mem, nth(1, fn))
                if (ok2 is None):
                    return (None, nenv)
                else:
                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
            else:
                ok, vals = xaire_eval_ops(args, env, mdata, vt)
                if (ok is None):
                    return (None, vals)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.null?")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.null? expects 1 arg"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
                if (okd is None):
                    return (None, dv)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_b1(al_bool((dv is None)))], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.is")):
        if ((xaire_list_len(args) < 2) or (not al_eq(head(nth(0, args)), sym("imm-kind")))):
            return (None, [sym("trap"), "arity", "h.is expects kind and val"])
        else:
            kname = nth(1, nth(0, args))
            ok, vals = xaire_eval_ops(tail(args), env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okk, res = xaire_val_is_kind_p(nth(0, vals), kname, dgen, mem)
                if (okk is None):
                    return (None, res)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_b1(res)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.check")):
        if ((xaire_list_len(args) < 2) or (not al_eq(head(nth(0, args)), sym("imm-kind")))):
            return (None, [sym("trap"), "arity", "h.check expects kind and val"])
        else:
            kname = nth(1, nth(0, args))
            ok, vals = xaire_eval_ops(tail(args), env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okk, res = xaire_val_is_kind_p(nth(0, vals), kname, dgen, mem)
                if (okk is None):
                    return (None, res)
                elif (res is None):
                    return (None, [sym("trap"), "type", ("h.check failed: expected " + kname)])
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.refine")):
        if ((xaire_list_len(args) < 2) or (not al_eq(head(nth(1, args)), sym("imm-fact")))):
            return (None, [sym("trap"), "arity", "h.refine expects val and fact"])
        else:
            rfact = nth(1, nth(1, args))
            ok, val0 = xaire_eval_op(nth(0, args), env, mdata, vt)
            if (ok is None):
                return (None, val0)
            else:
                okc, err = (
    xaire_check_fact(val0, rfact, env, dgen, mem, (nth(1, fn) + " h.refine"))
    if al_truthy(chkf)
    else (True, None)
)
                if (okc is None):
                    return (None, err)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [val0], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.add")) or al_equal(__xar_case_k, sym("h.sub")) or al_equal(__xar_case_k, sym("h.mul")) or al_equal(__xar_case_k, sym("h.div")) or al_equal(__xar_case_k, sym("h.mod")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", (op + " expects 2 args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, dv0 = xaire_deref_mem(nth(0, vals), dgen, mem)
                if (ok1 is None):
                    return (None, dv0)
                else:
                    ok2, dv1 = xaire_deref_mem(nth(1, vals), dgen, mem)
                    if (ok2 is None):
                        return (None, dv1)
                    else:
                        ok3, res = xaire_eval_h_num_op(op, dv0, dv1, astk)
                        if (ok3 is None):
                            return (None, res)
                        else:
                            ok4, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok4 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.fx.add")) or al_equal(__xar_case_k, sym("h.fx.sub")) or al_equal(__xar_case_k, sym("h.fx.mul")) or al_equal(__xar_case_k, sym("h.fx.div")) or al_equal(__xar_case_k, sym("h.fx.mod")) or al_equal(__xar_case_k, sym("h.fx.and")) or al_equal(__xar_case_k, sym("h.fx.or")) or al_equal(__xar_case_k, sym("h.fx.xor")) or al_equal(__xar_case_k, sym("h.fx.shl")) or al_equal(__xar_case_k, sym("h.fx.shr")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", (op + " expects 2 args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dvals = xaire_deref_list(vals, dgen, None)
                if (okd is None):
                    return (None, dvals)
                else:
                    ok3, res = xaire_eval_h_fx_op(op, nth(0, dvals), nth(1, dvals))
                    if (ok3 is None):
                        return (None, res)
                    else:
                        ok4, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok4 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.lt")) or al_equal(__xar_case_k, sym("h.le")) or al_equal(__xar_case_k, sym("h.gt")) or al_equal(__xar_case_k, sym("h.ge")) or al_equal(__xar_case_k, sym("h.num.eq")) or al_equal(__xar_case_k, sym("h.fx.eq")) or al_equal(__xar_case_k, sym("h.fx.lt")) or al_equal(__xar_case_k, sym("h.fx.le")) or al_equal(__xar_case_k, sym("h.fx.gt")) or al_equal(__xar_case_k, sym("h.fx.ge")) or al_equal(__xar_case_k, sym("h.eq")) or al_equal(__xar_case_k, sym("h.ne")) or al_equal(__xar_case_k, sym("h.equal")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", (op + " expects 2 args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dvals = xaire_deref_list(vals, dgen, None)
                if (okd is None):
                    return (None, dvals)
                else:
                    ok3, res = xaire_eval_h_cmp(op, nth(0, dvals), nth(1, dvals), dgen, mem)
                    if (ok3 is None):
                        return (None, res)
                    else:
                        ok4, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok4 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.f64.box")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.f64.box expects 1 arg"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                fv = xaire_unwrap_f64(nth(0, vals))
                if (not f64p(fv)):
                    return (None, [sym("trap"), "type", "h.f64.box expects f64"])
                else:
                    res = xaire_wrap_arena(fv, astk)
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.f64.unbox")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.f64.unbox expects 1 arg"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
                if (okd is None):
                    return (None, dv)
                else:
                    fv = (dv if f64p(dv) else (f64(dv) if numberp(dv) else None))
                    if (not f64p(fv)):
                        return (None, [sym("trap"), "type", "h.f64.unbox expects boxed f64 or int"])
                    else:
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_f64(fv)], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.cons")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "h.cons expects 2 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                res = xaire_wrap_arena(cons(nth(0, vals), nth(1, vals)), astk)
                ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                if (ok2 is None):
                    return (None, nenv)
                else:
                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.car")) or al_equal(__xar_case_k, sym("h.cdr")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", (op + " expects 1 arg")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref_mem(nth(0, vals), dgen, mem)
                if (okd is None):
                    return (None, dv)
                elif (dv is None):
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [None], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                elif ((not pairp(dv)) or al_truthy(xaire_raw_p(dv)) or al_truthy(xaire_special_val_p(dv))):
                    return (None, [sym("trap"), "type", (op + ": expected pair")])
                else:
                    res = (head(dv) if al_equal(op, "h.car") else tail(dv))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.vec.new")):
        ok, vals = xaire_eval_ops(args, env, mdata, vt)
        if (ok is None):
            return (None, vals)
        else:
            res = xaire_wrap_arena(xaire_list_to_vec(vals), astk)
            ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
            if (ok2 is None):
                return (None, nenv)
            else:
                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.vec.len")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.vec.len expects 1 arg"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, dv)
                elif vecp(dv):
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [al_len(dv)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_list_len(nth(2, dv))], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and al_num_eq(nth(2, dv), 5)):
                    addr = nth(1, dv)
                    hk = xaire_href_hdr_kind(addr, mem)
                    vlen = (xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64")) if (numberp(hk) and al_num_eq(hk, 104)) else (al_div((xaire_href_totb(addr, mem) - 8), 8) if (numberp(hk) and (al_num_eq(hk, 120) or al_num_eq(hk, 152))) else None))
                    if (vlen is None):
                        return (None, [sym("trap"), "type", "h.vec.len expects vec or struct"])
                    else:
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [vlen], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                else:
                    return (None, [sym("trap"), "type", "h.vec.len expects vec or struct"])
    elif al_equal(__xar_case_k, sym("h.vec.ref")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "h.vec.ref expects 2 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, dv)
                elif vecp(dv):
                    oki, idx = xaire_resolve_idx(nth(1, vals), al_len(dv), "h.vec.ref")
                    if (oki is None):
                        return (None, idx)
                    else:
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [al_vec_ref(dv, idx)], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
                    fs = nth(2, dv)
                    oki, idx = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), "h.vec.ref")
                    if (oki is None):
                        return (None, idx)
                    else:
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [nth(idx, fs)], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and al_num_eq(nth(2, dv), 5)):
                    addr = nth(1, dv)
                    hk = xaire_href_hdr_kind(addr, mem)
                    if (numberp(hk) and al_num_eq(hk, 104)):
                        vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
                        oki, idx = xaire_resolve_idx(nth(1, vals), vlen, "h.vec.ref")
                        if (oki is None):
                            return (None, idx)
                        else:
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mem_load(mem, (addr + 16 + (idx * 8)), "val")], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                    elif (numberp(hk) and (al_num_eq(hk, 120) or al_num_eq(hk, 152))):
                        nfields = al_div((xaire_href_totb(addr, mem) - 8), 8)
                        oki, idx = xaire_resolve_idx(nth(1, vals), nfields, "h.vec.ref")
                        if (oki is None):
                            return (None, idx)
                        else:
                            rv = (xaire_mem_load(mem, (addr + 8), "val") if al_num_eq(idx, 0) else (xaire_wrap_arena(xaire_unwrap_f64(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "f64")), astk) if al_num_eq(hk, 120) else (
                                lambda iv:
                                    (iv if al_truthy(xaire_fixnum_p(iv)) else xaire_wrap_arena(iv, astk))
                            )(xaire_unwrap_int(xaire_mem_load(mem, (addr + 16 + ((idx - 1) * 8)), "i64")))))
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [rv], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                    else:
                        return (None, [sym("trap"), "type", "h.vec.ref expects vec or struct"])
                else:
                    return (None, [sym("trap"), "type", "h.vec.ref expects vec or struct"])
    elif al_equal(__xar_case_k, sym("h.vec.set")) or al_equal(__xar_case_k, sym("h.vec.set.reuse")):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", (op + " expects 3 args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref_live_href(nth(0, vals), dgen, xaire_st_agen(st))
                if (okd is None):
                    return (None, dv)
                elif vecp(dv):
                    oki, idx = xaire_resolve_idx(nth(1, vals), al_len(dv), op)
                    if (oki is None):
                        return (None, idx)
                    else:
                        res = xaire_wrap_arena(vec_set(dv, idx, nth(2, vals)), astk)
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                elif al_truthy(xaire_tag_head_p(dv, sym("xaire-struct"))):
                    fs = nth(2, dv)
                    sk = nth(1, dv)
                    oki, idx = xaire_resolve_idx(nth(1, vals), xaire_list_len(fs), op)
                    if (oki is None):
                        return (None, idx)
                    else:
                        okv, drep = xaire_deref_mem(nth(2, vals), dgen, mem)
                        if (okv is None):
                            return (None, drep)
                        else:
                            keep_raw = ((al_bool((idx > 0)) and f64p(drep)) if al_equal(sk, "raw-f64-struct") else ((
                                al_bool((idx > 0)) and
                                (
                                    numberp(drep) and
                                    (
                                        al_bool((not f64p(drep))) and
                                        (al_bool((drep >= xaire_i64_min())) and al_bool((drep <= xaire_i64_max())))
                                    )
                                )
                            ) if al_equal(sk, "raw-i64-struct") else True))
                            nfs = xaire_list_set(fs, idx, nth(2, vals))
                            res = xaire_wrap_arena((xaire_mk_struct(sk, nfs) if al_truthy(keep_raw) else xaire_list_to_vec(nfs)), astk)
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                elif (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) and
                    al_num_eq(nth(2, dv), 5) and
                    (not (mem is None))):
                    addr = nth(1, dv)
                    hk = xaire_href_hdr_kind(addr, mem)
                    if (numberp(hk) and al_num_eq(hk, 104)):
                        vlen = xaire_unwrap_int(xaire_mem_load(mem, (addr + 8), "i64"))
                        oki, idx = xaire_resolve_idx(nth(1, vals), vlen, op)
                        if (oki is None):
                            return (None, idx)
                        else:
                            nv = xaire_list_to_vec(xaire_href_vec_to_list(mem, addr, 0, vlen, None))
                            res = xaire_wrap_arena(vec_set(nv, idx, nth(2, vals)), astk)
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                    elif (numberp(hk) and (al_num_eq(hk, 120) or al_num_eq(hk, 152))):
                        oks, res, st1 = xaire_raw_struct_set(addr, hk, nth(1, vals), nth(2, vals), op, st)
                        if (oks is None):
                            return (None, res)
                        else:
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, xaire_st_mem(st1), nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st1, fn, blk, al_wrap((pc + 1)), nenv))
                    else:
                        return (None, [sym("trap"), "type", (op + " expects vec or struct")])
                else:
                    return (None, [sym("trap"), "type", (op + " expects vec or struct")])
    elif al_equal(__xar_case_k, sym("h.str.len")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.str.len expects 1 arg"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, dv)
                elif (not stringp(dv)):
                    return (None, [sym("trap"), "type", "h.str.len expects string"])
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [al_len(dv)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.str.byte")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "h.str.byte expects 2 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, dv)
                elif (not stringp(dv)):
                    return (None, [sym("trap"), "type", "h.str.byte expects string"])
                else:
                    oki, idx = xaire_resolve_idx(nth(1, vals), al_len(dv), "h.str.byte")
                    if (oki is None):
                        return (None, idx)
                    else:
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [al_at(dv, idx)], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.str.cat")):
        ok, vals = xaire_eval_ops(args, env, mdata, vt)
        if (ok is None):
            return (None, vals)
        else:
            okd, dvals = xaire_deref_list(vals, dgen, None)
            if (okd is None):
                return (None, dvals)
            elif (not al_truthy(xaire_all_strs_p(dvals))):
                return (None, [sym("trap"), "type", "h.str.cat expects strings"])
            else:
                res = xaire_wrap_arena(bytes_concat(dvals), astk)
                ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                if (ok2 is None):
                    return (None, nenv)
                else:
                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.map.get")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "h.map.get expects 2 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dm = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, dm)
                else:
                    okc, err = xaire_check_no_dead_wl([nth(1, vals)], dgen, xaire_st_agen(st))
                    if (okc is None):
                        return (None, err)
                    else:
                        okd2, dk = xaire_deref(nth(1, vals), dgen)
                        if (okd2 is None):
                            return (None, dk)
                        elif (not mapp(dm)):
                            return (None, [sym("trap"), "type", "h.map.get expects map"])
                        else:
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_map_get_key(dm, dk, mem)], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.map.put")) or al_equal(__xar_case_k, sym("h.map.put.reuse")):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", (op + " expects 3 args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dm = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, dm)
                else:
                    okc, err = xaire_check_no_dead_wl([nth(1, vals)], dgen, xaire_st_agen(st))
                    if (okc is None):
                        return (None, err)
                    else:
                        okd2, dk = xaire_deref(nth(1, vals), dgen)
                        if (okd2 is None):
                            return (None, dk)
                        elif (not mapp(dm)):
                            return (None, [sym("trap"), "type", (op + " expects map")])
                        else:
                            res = xaire_wrap_arena(xaire_map_put_key(dm, dk, nth(2, vals), mem), astk)
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.rev.reuse")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.rev.reuse expects 1 or 2 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                tail_2 = (nth(1, vals) if (xaire_list_len(vals) >= 2) else None)
                okr, revl = xaire_rev_append_deref(nth(0, vals), tail_2, dgen, mem)
                if (okr is None):
                    return (None, revl)
                else:
                    res = xaire_wrap_arena(revl, astk)
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.struct.new")):
        has_k = (pairp(args) and al_eq(head(nth(0, args)), sym("imm-kind")))
        kname = (nth(1, nth(0, args)) if al_truthy(has_k) else "vec")
        fargs = (tail(args) if al_truthy(has_k) else args)
        ok, vals = xaire_eval_ops(fargs, env, mdata, vt)
        if (ok is None):
            return (None, vals)
        else:
            res = xaire_wrap_arena(xaire_mk_struct(kname, vals), astk)
            ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
            if (ok2 is None):
                return (None, nenv)
            else:
                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.struct.get")):
        has_k = (pairp(args) and al_eq(head(nth(0, args)), sym("imm-kind")))
        kname = (nth(1, nth(0, args)) if al_truthy(has_k) else None)
        rem = (tail(args) if al_truthy(has_k) else args)
        if (xaire_list_len(rem) < 2):
            return (None, [sym("trap"), "arity", "h.struct.get expects struct and index"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, ds = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, ds)
                else:
                    idx = xaire_unwrap_strict_int(nth(1, vals))
                    if (idx is None):
                        return (None, [sym("trap"), "type", "h.struct.get expects int index"])
                    elif al_truthy(xaire_tag_head_p(ds, sym("xaire-struct"))):
                        if ((not (kname is None)) and (not al_equal(kname, nth(1, ds)))):
                            return (None, [sym("trap"), "type", ("h.struct.get kind mismatch: expected " + kname)])
                        else:
                            fs = nth(2, ds)
                            if ((idx < 0) or (idx >= xaire_list_len(fs))):
                                return (None, [sym("trap"), "bounds", "h.struct.get index out of bounds"])
                            else:
                                ok2, nenv = xaire_bind_dsts_loop(dsts, [nth(idx, fs)], env, facts, chkf, dgen, mem, nth(1, fn))
                                if (ok2 is None):
                                    return (None, nenv)
                                else:
                                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                    elif vecp(ds):
                        if ((idx < 0) or (idx >= al_len(ds))):
                            return (None, [sym("trap"), "bounds", "h.struct.get index out of bounds"])
                        else:
                            ok2, nenv = xaire_bind_dsts_loop(dsts, [al_vec_ref(ds, idx)], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok2 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
                    else:
                        return (None, [sym("trap"), "type", "h.struct.get expects struct or vec"])
    elif al_equal(__xar_case_k, sym("h.clo.new")):
        if ((xaire_list_len(args) < 1) or (nth(1, nth(0, args)) is None)):
            return (None, [sym("trap"), "arity", "h.clo.new expects closure fn name"])
        else:
            cname = nth(1, nth(0, args))
            ok, caps = xaire_eval_ops(tail(args), env, mdata, vt)
            if (ok is None):
                return (None, caps)
            else:
                clo = (
                    [sym("xaire-clo"), al_sub(cname, 7, al_len(cname)), caps, sym("builtin")]
                    if (stringp(cname) and (al_len(cname) > 7) and al_equal(al_sub(cname, 0, 7), "__xa_b_"))
                    else xaire_mk_clo(cname, caps)
                )
                res = xaire_wrap_arena(clo, astk)
                ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                if (ok2 is None):
                    return (None, nenv)
                else:
                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.catch.enter")):
        if ((xaire_list_len(args) < 1) or (not al_eq(head(nth(0, args)), sym("blk-ref")))):
            return (None, [sym("trap"), "arity", "h.catch.enter expects handler block"])
        else:
            bref = nth(0, args)
            hname = nth(1, bref)
            harg_ops = nth(2, bref)
            ok, hargs = xaire_eval_ops(harg_ops, env, mdata, vt)
            if (ok is None):
                return (None, hargs)
            else:
                nenv = xaire_save_result_count(env, sym("xaire-catch-results"), hname, None)
                cf = [xaire_st_cfid(st), fn, hname, nenv, xaire_list_len(astk), hargs, xaire_st_cur_clo(st)]
                nkstk = cons(cf, xaire_st_kstk(st))
                return (True, [
                    fn,
                    blk,
                    al_wrap((pc + 1)),
                    nenv,
                    st[4],
                    nkstk,
                    astk,
                    ngen,
                    dgen,
                    st[9],
                    mem,
                    st[11],
                    st[12],
                    (st[13] - 1),
                    (st[14] + 1),
                    mdata,
                    fmap,
                    chkf,
                    st[18],
                    st[19],
                    st[20],
                    st[21]
                ])
    elif al_equal(__xar_case_k, sym("h.catch.exit")):
        kstk = xaire_st_kstk(st)
        if ((kstk is None) or (not al_num_eq(nth(0, head(kstk)), xaire_st_cfid(st)))):
            return (None, [sym("trap"), "user", "h.catch.exit without active catch frame in current call"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok2, nenv = (
    (True, env)
    if (dsts is None)
    else xaire_bind_dsts_loop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn))
)
                if (ok2 is None):
                    return (None, nenv)
                else:
                    return (True, [
                        fn,
                        blk,
                        al_wrap((pc + 1)),
                        xaire_save_result_count(nenv, sym("xaire-catch-results"), nth(2, head(kstk)), xaire_result_count_attr(nth(6, inst), args, env)),
                        st[4],
                        tail(kstk),
                        astk,
                        ngen,
                        dgen,
                        st[9],
                        mem,
                        st[11],
                        st[12],
                        (st[13] - 1),
                        (st[14] + 1),
                        mdata,
                        fmap,
                        chkf,
                        st[18],
                        st[19],
                        st[20],
                        st[21]
                    ])
    elif al_equal(__xar_case_k, sym("h.arena.enter")):
        if (xaire_task_arena_depth(astk, st[4], st[12]) >= 64):
            return (None, [sym("trap"), "user", "with-arena nesting depth exceeded"])
        else:
            nastk = cons(cons(ngen, xaire_st_cfid(st)), astk)
            return (True, [
                fn,
                blk,
                al_wrap((pc + 1)),
                env,
                st[4],
                st[5],
                nastk,
                (ngen + 1),
                dgen,
                st[9],
                mem,
                st[11],
                st[12],
                (st[13] - 1),
                (st[14] + 1),
                mdata,
                fmap,
                chkf,
                st[18],
                st[19],
                st[20],
                st[21]
            ])
    elif al_equal(__xar_case_k, sym("h.arena.exit")):
        if ((astk is None) or (not al_num_eq(tail(head(astk)), xaire_st_cfid(st)))):
            return (None, [sym("trap"), "user", "h.arena.exit without active arena in current frame"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                cur_gen = head(head(astk))
                rest_astk = tail(astk)
                outer_gen = (0 if (rest_astk is None) else head(head(rest_astk)))
                evst = [mem, xaire_st_hp(st), xaire_st_agen(st), xaire_st_asize(st)]
                oke, eres = xaire_evacuate_list(vals, dgen, outer_gen, evst, None)
                if (oke is None):
                    return (None, eres)
                else:
                    evac_vals = head(eres)
                    nev = tail(eres)
                    nmem = nth(0, nev)
                    nhp = nth(1, nev)
                    nagen = nth(2, nev)
                    nasize = nth(3, nev)
                    ndgen = map_put(dgen, cur_gen, True)
                    count = xaire_result_count_attr(nth(6, inst), args, env)
                    renv = (
                        xaire_save_result_count(env, sym("xaire-call-results"), nth(0, head(dsts)), count)
                        if (pairp(dsts) and pairp(tail(dsts)))
                        else env
                    )
                    ok2, nenv = xaire_bind_dsts_loop(dsts, evac_vals, renv, facts, chkf, ndgen, nmem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, [
                            fn,
                            blk,
                            al_wrap((pc + 1)),
                            nenv,
                            st[4],
                            st[5],
                            rest_astk,
                            ngen,
                            ndgen,
                            nagen,
                            nmem,
                            nhp,
                            st[12],
                            (st[13] - 1),
                            (st[14] + 1),
                            mdata,
                            fmap,
                            chkf,
                            st[18],
                            st[19],
                            nasize,
                            st[21]
                        ])
    elif al_equal(__xar_case_k, sym("h.fuel")):
        ok1, amt = (
    (True, 1)
    if (args is None)
    else (
        lambda okv, fv:
            (
                (None, fv)
                if (okv is None)
                else (
                    lambda iv:
                        ((True, iv) if numberp(iv) else (None, [sym("trap"), "type", "h.fuel expects integer amount"]))
                )(xaire_unwrap_strict_int(fv))
            )
    )(*(xaire_eval_op(nth(0, args), env, mdata, vt)))
)
        if (ok1 is None):
            return (None, amt)
        elif (amt < 0):
            return (None, [sym("trap"), "bounds", "h.fuel negative amount"])
        else:
            cost = (amt if (amt > 0) else 1)
            nf = (xaire_st_fuel(st) - cost)
            if (nf < 0):
                return (None, [sym("trap"), "fuel", "h.fuel exhausted"])
            else:
                return (True, [
                    fn,
                    blk,
                    al_wrap((pc + 1)),
                    env,
                    st[4],
                    st[5],
                    astk,
                    ngen,
                    dgen,
                    st[9],
                    mem,
                    st[11],
                    st[12],
                    nf,
                    (st[14] + cost),
                    mdata,
                    fmap,
                    chkf,
                    st[18],
                    st[19],
                    st[20],
                    st[21]
                ])
    elif al_equal(__xar_case_k, sym("h.case")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.case expects scrutinee"])
        else:
            ok, v0 = xaire_eval_op(nth(0, args), env, mdata, vt)
            if (ok is None):
                return (None, v0)
            else:
                okd, dv = xaire_deref(v0, dgen)
                if (okd is None):
                    return (None, dv)
                else:
                    bref = xaire_match_case_arms(dv, tail(args), dgen)
                    if (bref is None):
                        return (None, [sym("trap"), "bounds", "h.case: no matching arm and no default"])
                    else:
                        return xaire_jump_to_blk(st, fn, nth(1, bref), nth(2, bref))
    elif al_equal(__xar_case_k, sym("call")) or al_equal(__xar_case_k, sym("call.u")):
        if ((xaire_list_len(args) < 1) or (nth(1, nth(0, args)) is None)):
            return (None, [sym("trap"), "arity", (op + " expects callee")])
        else:
            cname = nth(1, nth(0, args))
            callee = fmap.get(cname)
            if (callee is None):
                return (None, [sym("trap"), "user", ("unknown function: " + cname)])
            else:
                ok, vals = xaire_eval_ops(tail(args), env, mdata, vt)
                if (ok is None):
                    return (None, vals)
                else:
                    return xaire_exec_call(callee, vals, dsts, None, st)
    elif al_equal(__xar_case_k, sym("call.clo")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "call.clo expects closure"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                return xaire_exec_clo_call(head(vals), tail(vals), dsts, None, st)
    elif al_equal(__xar_case_k, sym("call.ext")) or al_equal(__xar_case_k, sym("call.ext.raw")):
        if ((xaire_list_len(args) < 2) or
            (not al_eq(head(nth(0, args)), sym("imm-sym"))) or
            (not al_eq(head(nth(1, args)), sym("imm-i"))) or
            (nth(1, nth(1, args)) < 0)):
            return (None, [sym("trap"), "arity", (op + " expects (sym C_NAME) (i nfixed) metadata operands")])
        else:
            cname = nth(1, nth(0, args))
            return (None, [sym("trap"), "cap", (op + " not supported in alien-air-eval interpreter: " + cname)])
    elif al_equal(__xar_case_k, sym("call.rt")):
        if ((xaire_list_len(args) < 1) or (nth(1, nth(0, args)) is None)):
            return (None, [sym("trap"), "arity", "call.rt expects runtime fn"])
        else:
            rname = nth(1, nth(0, args))
            cfn = fmap.get(nth(1, nth(0, args)))
            ok, vals = xaire_eval_ops(tail(args), env, mdata, vt)
            if (ok is None):
                return (None, vals)
            elif (not (cfn is None)):
                return xaire_exec_call(cfn, vals, dsts, None, st)
            elif al_equal(rname, "rt_b_funcall"):
                if (xaire_list_len(vals) < 1):
                    return (None, [sym("trap"), "arity", "rt_b_funcall expects closure"])
                else:
                    return xaire_exec_clo_call(head(vals), tail(vals), dsts, None, st)
            elif al_equal(rname, "rt_b_apply"):
                if (xaire_list_len(vals) < 2):
                    return (None, [sym("trap"), "arity", "rt_b_apply expects closure and args"])
                else:
                    oka, fargs = xaire_flatten_apply_args(tail(vals), dgen, mem, None)
                    if (oka is None):
                        return (None, fargs)
                    else:
                        return xaire_exec_clo_call(head(vals), fargs, dsts, None, st)
            elif al_equal(rname, "rt_b_write_stdout"):
                return xaire_exec_write_stdout(vals, dsts, None, st)
            elif al_equal(rname, "rt_b_xa_try"):
                return xaire_exec_xa_try(vals, dsts, None, st)
            elif al_equal(rname, "rt_b_force"):
                return xaire_exec_force(vals, dsts, None, st)
            elif (al_equal(rname, "rt_b_vec_set") or
                al_equal(rname, "rt_fbip_vec_set") or
                al_equal(rname, "rt_b_put")):
                return xaire_exec_vec_set_or_put(rname, vals, dsts, None, st)
            else:
                okr, rvals = xaire_call_rt(rname, vals, st)
                if (okr is None):
                    return (None, rvals)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, rvals, env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("h.mv.call")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.mv.call expects target"])
        else:
            a0 = nth(0, args)
            if (al_eq(head(a0), sym("imm-sym")) or al_eq(head(a0), sym("imm-str"))):
                cname = nth(1, a0)
                callee = fmap.get(cname)
                if (callee is None):
                    return (None, [sym("trap"), "user", ("h.mv.call unknown fn: " + cname)])
                else:
                    ok, vals = xaire_eval_ops(tail(args), env, mdata, vt)
                    if (ok is None):
                        return (None, vals)
                    else:
                        return xaire_exec_call(callee, vals, dsts, None, st)
            else:
                ok, vals = xaire_eval_ops(args, env, mdata, vt)
                if (ok is None):
                    return (None, vals)
                else:
                    return xaire_exec_clo_call(head(vals), tail(vals), dsts, None, st)
    elif al_equal(__xar_case_k, sym("l.add")) or al_equal(__xar_case_k, sym("l.sub")) or al_equal(__xar_case_k, sym("l.mul")) or al_equal(__xar_case_k, sym("l.and")) or al_equal(__xar_case_k, sym("l.or")) or al_equal(__xar_case_k, sym("l.xor")) or al_equal(__xar_case_k, sym("l.shl")) or al_equal(__xar_case_k, sym("l.shr")) or al_equal(__xar_case_k, sym("l.sar")) or al_equal(__xar_case_k, sym("l.sdiv")) or al_equal(__xar_case_k, sym("l.udiv")) or al_equal(__xar_case_k, sym("l.srem")) or al_equal(__xar_case_k, sym("l.urem")) or al_equal(__xar_case_k, sym("l.mulh")) or al_equal(__xar_case_k, sym("l.umulh")) or al_equal(__xar_case_k, sym("l.rotr32")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", (op + " expects 2 args")])
        else:
            w = (xaire_type_bits(nth(1, head(dsts))) if pairp(dsts) else 64)
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, ia = xaire_req_int(nth(0, vals), op)
                if (ok1 is None):
                    return (None, ia)
                else:
                    ok2, ib = xaire_req_int(nth(1, vals), op)
                    if (ok2 is None):
                        return (None, ib)
                    else:
                        ok3, res = xaire_eval_l_int2(op, ia, ib, w)
                        if (ok3 is None):
                            return (None, res)
                        else:
                            ok4, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok4 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.add.ovf")) or al_equal(__xar_case_k, sym("l.sub.ovf")) or al_equal(__xar_case_k, sym("l.mul.ovf")) or al_equal(__xar_case_k, sym("l.add.c")) or al_equal(__xar_case_k, sym("l.sub.c")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", (op + " expects 2 args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, ia = xaire_req_int(nth(0, vals), op)
                if (ok1 is None):
                    return (None, ia)
                else:
                    ok2, ib = xaire_req_int(nth(1, vals), op)
                    if (ok2 is None):
                        return (None, ib)
                    else:
                        ok3, res = xaire_eval_l_ovf(op, ia, ib)
                        if (ok3 is None):
                            return (None, res)
                        else:
                            ok4, nenv = xaire_bind_dsts_loop(dsts, res, env, facts, chkf, dgen, mem, nth(1, fn))
                            if (ok4 is None):
                                return (None, nenv)
                            else:
                                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.not")) or al_equal(__xar_case_k, sym("l.neg")) or al_equal(__xar_case_k, sym("l.popcnt")) or al_equal(__xar_case_k, sym("l.clz")) or al_equal(__xar_case_k, sym("l.ctz")) or al_equal(__xar_case_k, sym("l.bswap")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", (op + " expects 1 arg")])
        else:
            w = (xaire_type_bits(nth(1, head(dsts))) if pairp(dsts) else 64)
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, a = xaire_req_int(nth(0, vals), op)
                if (ok1 is None):
                    return (None, a)
                else:
                    rv = (xaire_int_wrap(xaire_u64_not(a, w), w) if al_equal(op, "l.not") else (xaire_int_wrap((0 - a), w) if al_equal(op, "l.neg") else (xaire_popcnt(a, w) if al_equal(op, "l.popcnt") else (xaire_clz64(a) if al_equal(op, "l.clz") else (xaire_ctz64(a) if al_equal(op, "l.ctz") else xaire_bswap(a, w))))))
                    res = xaire_mk_int_typed(rv, (nth(1, head(dsts)) if pairp(dsts) else "i64"))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.eq")) or al_equal(__xar_case_k, sym("l.ne")) or al_equal(__xar_case_k, sym("l.lt")) or al_equal(__xar_case_k, sym("l.le")) or al_equal(__xar_case_k, sym("l.gt")) or al_equal(__xar_case_k, sym("l.ge")) or al_equal(__xar_case_k, sym("l.ult")) or al_equal(__xar_case_k, sym("l.ule")) or al_equal(__xar_case_k, sym("l.ugt")) or al_equal(__xar_case_k, sym("l.uge")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", (op + " expects 2 args")])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, ia = xaire_req_int(nth(0, vals), op)
                if (ok1 is None):
                    return (None, ia)
                else:
                    ok2, ib = xaire_req_int(nth(1, vals), op)
                    if (ok2 is None):
                        return (None, ib)
                    else:
                        res = xaire_eval_l_cmp(op, ia, ib)
                        ok3, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok3 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.select")):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", "l.select expects 3 args"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                res = (nth(1, vals) if al_truthy(xaire_b1_true_p(nth(0, vals))) else nth(2, vals))
                ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                if (ok2 is None):
                    return (None, nenv)
                else:
                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.zext")) or al_equal(__xar_case_k, sym("l.sext")) or al_equal(__xar_case_k, sym("l.trunc")):
        dty = (nth(1, head(dsts)) if pairp(dsts) else "i64")
        mr = xaire_extract_mty_and_rest(args, dty)
        mty = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 1):
            return (None, [sym("trap"), "arity", (op + " expects 1 operand")])
        else:
            sty = xaire_op_val_type(head(rem), vt)
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, raw = xaire_req_int(nth(0, vals), op)
                if (ok1 is None):
                    return (None, raw)
                else:
                    sw = xaire_type_bits(sty)
                    dw = xaire_type_bits(mty)
                    rv = (xaire_int_wrap(xaire_uwrap(raw, sw), dw) if al_equal(op, "l.zext") else (xaire_int_wrap(xaire_int_wrap(raw, sw), dw) if al_equal(op, "l.sext") else xaire_int_wrap(xaire_uwrap(raw, dw), dw)))
                    res = xaire_mk_int_typed(rv, mty)
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.bitcast")):
        dty = (nth(1, head(dsts)) if pairp(dsts) else "i64")
        mr = xaire_extract_mty_and_rest(args, dty)
        mty = head(mr)
        rem = tail(mr)
        if (xaire_list_len(rem) < 1):
            return (None, [sym("trap"), "arity", "l.bitcast expects 1 operand"])
        else:
            sty = xaire_op_val_type(head(rem), vt)
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                v0 = nth(0, vals)
                okr, res = ((
    lambda oki, iv:
        ((None, iv) if (oki is None) else (True, xaire_mk_f64(xaire_bits_to_f64(iv))))
)(*(xaire_req_int(v0, op))) if (al_equal(mty, "f64") and
    (al_equal(sty, "i64") or al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))))) else ((
    lambda okf, fv:
        ((None, fv) if (okf is None) else (True, xaire_mk_i64(xaire_f64_to_bits(fv))))
)(*(xaire_req_f64(v0, op))) if (al_equal(mty, "i64") and
    (al_equal(sty, "f64") or al_truthy(xaire_tag_head_p(v0, sym("xaire-f64"))))) else ((
    lambda oki, iv:
        ((None, iv) if (oki is None) else (True, xaire_mk_f64(xaire_bits32_to_f64(iv))))
)(*(xaire_req_int(v0, op))) if (al_equal(mty, "f32") and
    (al_equal(sty, "i32") or al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))))) else ((
    lambda okf, fv:
        ((None, fv) if (okf is None) else (True, xaire_mk_int_typed(xaire_f64_to_bits32(fv), "i32")))
)(*(xaire_req_f64(v0, op))) if (al_equal(mty, "i32") and
    (al_equal(sty, "f32") or al_truthy(xaire_tag_head_p(v0, sym("xaire-f64"))))) else ((
    lambda oki, iv:
        ((None, iv) if (oki is None) else (True, xaire_mk_ptr(iv)))
)(*(xaire_req_int(v0, op))) if (al_equal(mty, "ptr") and
    (al_equal(sty, "i64") or al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))))) else ((
    lambda oki, iv:
        ((None, iv) if (oki is None) else (True, xaire_mk_i64(iv)))
)(*(xaire_req_int(v0, op))) if (al_equal(mty, "i64") and
    (al_equal(sty, "ptr") or al_truthy(xaire_tag_head_p(v0, sym("xaire-ptr"))))) else ((
    lambda okd, dv:
        ((None, dv) if (okd is None) else (True, xaire_mk_i64(xaire_val_to_word64(dv))))
)(*(xaire_deref(v0, dgen))) if (al_equal(mty, "i64") and (al_equal(sty, "val") or (not al_truthy(xaire_raw_p(v0))))) else ((
    lambda oki, iv:
        ((None, iv) if (oki is None) else (True, xaire_word64_to_val(xaire_uwrap(iv, 64))))
)(*(xaire_req_int(v0, op))) if (al_equal(mty, "val") and
    (al_equal(sty, "i64") or
        al_truthy(xaire_tag_head_p(v0, sym("xaire-i64"))) or
        al_truthy(xaire_tag_head_p(v0, sym("xaire-ptr"))))) else (True, v0)))))))))
                if (okr is None):
                    return (None, res)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.val.bits")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.val.bits expects 1 operand"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okd, dv = xaire_deref(nth(0, vals), dgen)
                if (okd is None):
                    return (None, dv)
                else:
                    w64 = (xaire_val_to_word64(dv) if (al_truthy(xaire_tag_head_p(dv, sym("xaire-href"))) or
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-ptr"))) or
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-i64"))) or
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-f64"))) or
                        al_truthy(xaire_tag_head_p(dv, sym("xaire-b1"))) or
                        (dv is None) or
                        al_eq(dv, True) or
                        al_truthy(xaire_fixnum_p(dv))) else (((xaire_str_hash56(("B:" + str(dv))) * 8) + 6) if numberp(dv) else (((xaire_str_hash56(("S:" + symbol_to_string(dv))) * 8) + 3) if symbolp(dv) else (((xaire_str_hash56(("T:" + dv)) * 8) + 2) if stringp(dv) else (((xaire_str_hash56(("C:" + format_sexp(dv))) * 8) + 4) if al_truthy(xaire_tag_head_p(dv, sym("xaire-clo"))) else (341 if al_truthy(xaire_tag_head_p(dv, sym("xaire-hamt-fallback"))) else (((xaire_str_hash56(("F:" + str(xaire_f64_to_bits(dv)))) * 8) + 5) if f64p(dv) else (((xaire_str_hash56(("P:" + xaire_format_val(dv))) * 8) + 1) if (pairp(dv) and (not al_truthy(xaire_raw_p(dv))) and (not al_truthy(xaire_special_val_p(dv)))) else (
                        lambda okt, tg:
                            (
                                ((xaire_str_hash56(("V:" + xaire_format_val(dv))) * 8) + tg)
                                if (al_truthy(okt) and numberp(tg) and (tg >= 1) and (tg <= 6))
                                else 0
                            )
                    )(*(xaire_val_tag(dv, dgen, mem)))))))))))
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(w64)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.fix.word")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.fix.word expects 1 operand"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oki, w = xaire_req_int(nth(0, vals), op)
                if (oki is None):
                    return (None, w)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_fix_word_to_val(w)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.fadd")) or al_equal(__xar_case_k, sym("l.fsub")) or al_equal(__xar_case_k, sym("l.fmul")) or al_equal(__xar_case_k, sym("l.fdiv")) or al_equal(__xar_case_k, sym("l.fsqrt")) or al_equal(__xar_case_k, sym("l.fma")) or al_equal(__xar_case_k, sym("l.cvt.i64.f64")) or al_equal(__xar_case_k, sym("l.cvt.f64.i64")) or al_equal(__xar_case_k, sym("l.cvt.f32.f64")) or al_equal(__xar_case_k, sym("l.cvt.f64.f32")):
        d0ty = (nth(1, head(dsts)) if pairp(dsts) else "f64")
        ok, vals = xaire_eval_ops(args, env, mdata, vt)
        if (ok is None):
            return (None, vals)
        else:
            ok3, res = xaire_eval_l_float(op, vals, d0ty)
            if (ok3 is None):
                return (None, res)
            else:
                ok4, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                if (ok4 is None):
                    return (None, nenv)
                else:
                    return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.fcmp")):
        has_p = (pairp(args) and al_eq(head(head(args)), sym("imm-sym")))
        pred = (nth(1, head(args)) if al_truthy(has_p) else "eq")
        rem = (tail(args) if al_truthy(has_p) else args)
        if (xaire_list_len(rem) < 2):
            return (None, [sym("trap"), "arity", "l.fcmp expects 2 float args"])
        else:
            ok, vals = xaire_eval_ops(rem, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok1, fa = xaire_req_f64(nth(0, vals), op)
                if (ok1 is None):
                    return (None, fa)
                else:
                    ok2, fb = xaire_req_f64(nth(1, vals), op)
                    if (ok2 is None):
                        return (None, fb)
                    else:
                        res = xaire_mk_b1(xaire_fcmp(pred, fa, fb))
                        ok3, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok3 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.cycles")):
        ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(xaire_st_cyc(st))], env, facts, chkf, dgen, mem, nth(1, fn))
        if (ok2 is None):
            return (None, nenv)
        else:
            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.clo.self")):
        cclo = xaire_st_cur_clo(st)
        if (cclo is None):
            return (None, [sym("trap"), "type", "l.clo.self called outside closure invocation"])
        else:
            ok2, nenv = xaire_bind_dsts_loop(dsts, [cclo], env, facts, chkf, dgen, mem, nth(1, fn))
            if (ok2 is None):
                return (None, nenv)
            else:
                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.cpu.has")):
        if ((xaire_list_len(args) < 1) or (nth(1, nth(0, args)) is None)):
            return (None, [sym("trap"), "arity", "l.cpu.has expects feature name"])
        else:
            feat = nth(1, nth(0, args))
            ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_b1(xaire_cpu_has_p(feat))], env, facts, chkf, dgen, mem, nth(1, fn))
            if (ok2 is None):
                return (None, nenv)
            else:
                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.ptr.to.i64")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.ptr.to.i64 expects 1 operand"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oki, iv = xaire_req_int(nth(0, vals), op)
                if (oki is None):
                    return (None, iv)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(iv)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.i64.to.ptr")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.i64.to.ptr expects 1 operand"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oki, iv = xaire_req_int(nth(0, vals), op)
                if (oki is None):
                    return (None, iv)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_ptr(iv)], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.ptr.add")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "l.ptr.add expects 2 operands"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                okb, b = xaire_req_int(nth(0, vals), op)
                if (okb is None):
                    return (None, b)
                else:
                    oko, off = xaire_req_int(nth(1, vals), op)
                    if (oko is None):
                        return (None, off)
                    else:
                        ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_ptr((b + off))], env, facts, chkf, dgen, mem, nth(1, fn))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.val.from.i64")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.val.from.i64 expects 1 operand"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oki, w = xaire_req_int(nth(0, vals), op)
                if (oki is None):
                    return (None, w)
                else:
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_word64_to_val(xaire_uwrap(w, 64))], env, facts, chkf, dgen, mem, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.hp.get")):
        ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(xaire_st_hp(st))], env, facts, chkf, dgen, mem, nth(1, fn))
        if (ok2 is None):
            return (None, nenv)
        else:
            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.hp.set")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.hp.set expects 1 operand"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oki, nhp = xaire_req_int(nth(0, vals), op)
                if (oki is None):
                    return (None, nhp)
                else:
                    return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, xaire_st_agen(st), mem, xaire_uwrap(nhp, 64), xaire_st_tc(st), 1, xaire_st_asize(st)))
    elif al_equal(__xar_case_k, sym("l.hl.get")):
        tc = xaire_st_tc(st)
        hl0 = tc.get(-1)
        hl = (hl0 if numberp(hl0) else (lambda ne: (ne if numberp(ne) else 268500992))(tc.get(24)))
        ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(hl)], env, facts, chkf, dgen, mem, nth(1, fn))
        if (ok2 is None):
            return (None, nenv)
        else:
            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.hl.set")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.hl.set expects 1 operand"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                oki, nhl = xaire_req_int(nth(0, vals), op)
                if (oki is None):
                    return (None, nhl)
                else:
                    ntc = map_put(xaire_st_tc(st), -1, xaire_uwrap(nhl, 64))
                    return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), env, xaire_st_agen(st), mem, xaire_st_hp(st), ntc, 1, xaire_st_asize(st)))
    elif al_equal(__xar_case_k, sym("l.fp.get")):
        fp = (140737488355328 - ((1 + xaire_st_cfid(st)) * 64))
        ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(fp)], env, facts, chkf, dgen, mem, nth(1, fn))
        if (ok2 is None):
            return (None, nenv)
        else:
            return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.sym.addr")):
        if ((xaire_list_len(args) < 1) or
            (not al_eq(head(nth(0, args)), sym("imm-sym"))) or
            (not stringp(nth(1, nth(0, args))))):
            return (None, [sym("trap"), "arity", "l.sym.addr expects (sym LABEL)"])
        else:
            sname = nth(1, nth(0, args))
            addr = (4194304 + (xaire_str_hash56(("SYM:" + sname)) * 8))
            ok2, nenv = xaire_bind_dsts_loop(dsts, [xaire_mk_i64(addr)], env, facts, chkf, dgen, mem, nth(1, fn))
            if (ok2 is None):
                return (None, nenv)
            else:
                return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), nenv))
    elif al_equal(__xar_case_k, sym("l.alloca")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "l.alloca expects 1 operand"])
        else:
            a0 = nth(0, args)
            if (not al_eq(head(a0), sym("imm-i"))):
                return (None, [sym("trap"), "type", "l.alloca expects immediate integer size"])
            else:
                sz = nth(1, a0)
                if ((not numberp(sz)) or f64p(sz) or (sz < 1) or (sz > 65536)):
                    return (None, [sym("trap"), "bounds", "l.alloca size must be in 1..65536"])
                elif ((xaire_st_fuel(st) - 1) < 0):
                    return (None, [sym("trap"), "fuel", "l.alloca fuel limit exhausted"])
                else:
                    asz = (al_div((sz + 15), 16) * 16)
                    tc = xaire_st_tc(st)
                    base = al_map_get_or(tc, -2, 536870912)
                    nsp = (base + asz)
                    m1 = xaire_zero_mem_loop(mem, base, 0, asz)
                    ntc = map_put(tc, -2, nsp)
                    res = xaire_mk_ptr(base)
                    ok2, nenv = xaire_bind_dsts_loop(dsts, [res], env, facts, chkf, dgen, m1, nth(1, fn))
                    if (ok2 is None):
                        return (None, nenv)
                    else:
                        return (True, xaire_st_with_mem(st, al_wrap((pc + 1)), nenv, xaire_st_agen(st), m1, xaire_st_hp(st), ntc, 1, xaire_st_asize(st)))
    elif al_equal(__xar_case_k, sym("l.icache.flush")):
        if (xaire_list_len(args) < 2):
            return (None, [sym("trap"), "arity", "l.icache.flush expects 2 operands"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                ok0, _b = xaire_req_int(nth(0, vals), op)
                if (ok0 is None):
                    return (None, _b)
                else:
                    ok1, _l = xaire_req_int(nth(1, vals), op)
                    if (ok1 is None):
                        return (None, _l)
                    else:
                        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), env))
    elif al_equal(__xar_case_k, sym("l.fence")) or al_equal(__xar_case_k, sym("l.spin-hint")):
        return (True, xaire_st_with_pc(st, fn, blk, al_wrap((pc + 1)), env))
    elif al_equal(__xar_case_k, sym("l.sys")):
        sname = (nth(1, nth(0, args)) if (pairp(args) and stringp(nth(1, nth(0, args)))) else "")
        return (None, [sym("trap"), "cap", ("l.sys syscall not permitted in interpreter: " + sname)])
    elif al_equal(__xar_case_k, sym("l.alloc")) or al_equal(__xar_case_k, sym("l.alloc.fill")) or al_equal(__xar_case_k, sym("l.tag")) or al_equal(__xar_case_k, sym("l.addr")) or al_equal(__xar_case_k, sym("l.load")) or al_equal(__xar_case_k, sym("l.load.imm")) or al_equal(__xar_case_k, sym("l.load.vol")) or al_equal(__xar_case_k, sym("l.store")) or al_equal(__xar_case_k, sym("l.loadx")) or al_equal(__xar_case_k, sym("l.storex")) or al_equal(__xar_case_k, sym("l.store.wb")) or al_equal(__xar_case_k, sym("l.memcpy")) or al_equal(__xar_case_k, sym("l.memset")) or al_equal(__xar_case_k, sym("l.tc.load")) or al_equal(__xar_case_k, sym("l.tc.store")) or al_equal(__xar_case_k, sym("l.load.acq")) or al_equal(__xar_case_k, sym("l.load.sc")) or al_equal(__xar_case_k, sym("l.store.rel")) or al_equal(__xar_case_k, sym("l.store.sc")) or al_equal(__xar_case_k, sym("l.cas")) or al_equal(__xar_case_k, sym("l.xchg")) or al_equal(__xar_case_k, sym("l.xadd")):
        return xaire_eval_l_mem(inst, st)
    elif al_equal(__xar_case_k, sym("v.load")) or al_equal(__xar_case_k, sym("v.store")) or al_equal(__xar_case_k, sym("v.add")) or al_equal(__xar_case_k, sym("v.mul")) or al_equal(__xar_case_k, sym("v.fma")) or al_equal(__xar_case_k, sym("v.broadcast")) or al_equal(__xar_case_k, sym("v.cmpeq")) or al_equal(__xar_case_k, sym("v.movemask")) or al_equal(__xar_case_k, sym("v.reduce")) or al_equal(__xar_case_k, sym("v.or")) or al_equal(__xar_case_k, sym("v.widen")) or al_equal(__xar_case_k, sym("v.extract")) or al_equal(__xar_case_k, sym("v.zeroupper")):
        return xaire_eval_simd(inst, st)
    else:
        return (None, [sym("trap"), "user", ("unsupported instruction: " + op)])

# Truncates excess multi-value results or pads missing slots with `nil` to match an exact target arity.
def xaire_fit_mv_vals(xs: XaaeAnyList, n: int, acc: XaaeAnyList) -> XaaeAnyList:
    if (n <= 0):
        return reverse(acc)
    elif (xs is None):
        return xaire_fit_mv_vals(None, (n - 1), cons(None, acc))
    else:
        return xaire_fit_mv_vals(tail(xs), (n - 1), cons(head(xs), acc))

# Pops any arenas owned by a returning call frame and marks their generations dead in `dead-gens`.
def xaire_drop_arenas_for_frame(astk: XaaeArenaStack, dgen: XaaeGenSet, cfid: int) -> tuple[XaaeArenaStack, XaaeGenSet]:
    if (pairp(astk) and al_num_eq(tail(head(astk)), cfid)):
        return xaire_drop_arenas_for_frame(tail(astk), map_put(dgen, head(head(astk)), True), cfid)
    else:
        return cons(astk, dgen)

# Resolves a `catch-result-count` attribute (literal count, prior `call`, `handler`, or `join`) for exact MV propagation.
def xaire_result_count_attr(attrs: XaaeAnyList, args: XaaeAnyList, env: XaaeEnvMap):
    if (attrs is None):
        return None
    else:
        a = head(attrs)
        if al_equal(head(a), "catch-result-count"):
            v = nth(1, a)
            if (numberp(v) and (not f64p(v)) and (v >= 0) and (v <= 8)):
                return v
            elif (al_equal(v, "call") and pairp(args) and al_eq(head(head(args)), sym("var"))):
                return xaire_read_result_count(env, sym("xaire-call-results"), nth(1, head(args)))
            elif (pairp(v) and pairp(tail(v)) and stringp(nth(1, v))):
                if al_equal(head(v), "handler"):
                    return xaire_read_result_count(env, sym("xaire-catch-results"), nth(1, v))
                elif al_equal(head(v), "join"):
                    return xaire_read_result_count(env, sym("xaire-join-results"), nth(1, v))
                else:
                    return None
            else:
                return None
        else:
            return xaire_result_count_attr(tail(attrs), args, env)

# Slices a returned value list down to the dynamic result count when fewer values were produced than static slots.
def xaire_take_result_count(vals: XaaeAnyList, count: Any) -> XaaeAnyList:
    n = xaire_list_len(vals)
    if ((count is None) or (count >= n)):
        return vals
    else:
        return xaire_fit_mv_vals(vals, count, None)

# Reads a `catch-result-handler` attribute on `ret` to forward the dynamic MV count delivered to that catch handler.
def xaire_ret_result_count(attrs: XaaeAnyList, env: XaaeEnvMap):
    if (attrs is None):
        return None
    else:
        a = head(attrs)
        if al_equal(head(a), "catch-result-handler"):
            handler = nth(1, a)
            if stringp(handler):
                return xaire_read_result_count(env, sym("xaire-catch-results"), handler)
            else:
                return None
        else:
            return xaire_ret_result_count(tail(attrs), env)

# Main terminator dispatcher for `jump`, `br`, `switch`, `ret`, `tailcall*`, `trap`, `h.case`,
# `unreachable`, and cross-function `h.catch-ret` with call-stack/arena unwinding and evacuation.
# local
# !caps: (!io !try)
def xaire_exec_term(term: XaaeAnyList, st: XaaeState):
    op = nth(1, term)
    args = nth(2, term)
    fn = xaire_st_fn(st)
    env = xaire_st_env(st)
    vt = nth(6, fn)
    dgen = xaire_st_dgen(st)
    mem = xaire_st_mem(st)
    chkf = xaire_st_chkf(st)
    mdata = xaire_st_data(st)
    fmap = xaire_st_fmap(st)
    __xar_case_k = head(term)
    if al_equal(__xar_case_k, sym("jump")):
        if ((xaire_list_len(args) < 1) or (not al_eq(head(nth(0, args)), sym("blk-ref")))):
            return (None, [sym("trap"), "arity", "jump expects block ref"])
        else:
            bref = nth(0, args)
            bname = nth(1, bref)
            bargs = nth(2, bref)
            attrs = nth(3, term)
            count = (None if (attrs is None) else xaire_result_count_attr(attrs, bargs, env))
            nst = (
                st
                if ((count is None) and (xaire_read_result_count(env, sym("xaire-join-results"), bname) is None))
                else xaire_st_with_pc(st, fn, xaire_st_blk(st), xaire_st_pc(st), xaire_save_result_count(env, sym("xaire-join-results"), bname, count))
            )
            return xaire_jump_to_blk(nst, fn, bname, bargs)
    elif al_equal(__xar_case_k, sym("br")):
        if (xaire_list_len(args) < 3):
            return (None, [sym("trap"), "arity", "br expects cond and 2 targets"])
        else:
            ok, cnd = xaire_eval_op(nth(0, args), env, mdata, vt)
            if (ok is None):
                return (None, cnd)
            else:
                bref = (nth(1, args) if al_truthy(xaire_b1_true_p(cnd)) else nth(2, args))
                return xaire_jump_to_blk(st, fn, nth(1, bref), nth(2, bref))
    elif al_equal(__xar_case_k, sym("switch")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "switch expects scrutinee"])
        else:
            ok, v0 = xaire_eval_op(nth(0, args), env, mdata, vt)
            if (ok is None):
                return (None, v0)
            else:
                okd, dv = xaire_deref(v0, dgen)
                if (okd is None):
                    return (None, dv)
                else:
                    bref = xaire_match_case_arms(dv, tail(args), dgen)
                    if (bref is None):
                        return (None, [sym("trap"), "bounds", "switch: no default block"])
                    else:
                        return xaire_jump_to_blk(st, fn, nth(1, bref), nth(2, bref))
    elif al_equal(__xar_case_k, sym("ret")):
        ok, vals = xaire_eval_ops(args, env, mdata, vt)
        if (ok is None):
            return (None, vals)
        else:
            attrs = nth(3, term)
            count = al_or(xaire_result_count_attr(attrs, args, env), lambda: xaire_ret_result_count(attrs, env))
            rvals = xaire_take_result_count(vals, count)
            cstk = xaire_st_cstk(st)
            if (cstk is None):
                return (None, cons(sym("done"), xaire_reify_mem_list(rvals, mem, dgen, None)))
            else:
                fr = head(cstk)
                rgs = nth(8, fr)
                if al_eq(head(fr), sym("try-frame")):
                    return xaire_return_rvals(rvals, None, True, st)
                else:
                    okrg, rvals1 = xaire_apply_frame_rgs(rgs, rvals, dgen, mem)
                    if (okrg is None):
                        return (None, rvals1)
                    elif al_eq(head(fr), sym("root-rg")):
                        return (None, cons(sym("done"), xaire_reify_mem_list(rvals1, mem, dgen, None)))
                    else:
                        rfn = nth(0, fr)
                        rblk = nth(1, fr)
                        rpc = nth(2, fr)
                        renv = nth(3, fr)
                        rdsts = nth(4, fr)
                        rfid = nth(5, fr)
                        rclo = nth(6, fr)
                        nkstk = xaire_drop_catches_for_frame(xaire_st_kstk(st), rfid)
                        ad = xaire_drop_arenas_for_frame(xaire_st_astk(st), dgen, xaire_st_cfid(st))
                        nastk = head(ad)
                        ndgen = tail(ad)
                        rins = al_vec_ref(nth(3, rblk), al_wrap((rpc - 1)))
                        rfacts = nth(4, rins)
                        ok2, nenv = (
    (True, renv)
    if (rdsts is None)
    else xaire_bind_dsts_loop(rdsts, (xaire_fit_mv_vals(rvals1, xaire_list_len(rdsts), None) if al_truthy(nth(7, fr)) else rvals1), xaire_save_call_result_count(rdsts, rvals1, renv), rfacts, chkf, ndgen, mem, nth(1, rfn))
)
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, [
                                rfn,
                                rblk,
                                rpc,
                                nenv,
                                tail(cstk),
                                nkstk,
                                nastk,
                                st[7],
                                ndgen,
                                st[9],
                                mem,
                                st[11],
                                st[12],
                                (st[13] - 1),
                                (st[14] + 1),
                                mdata,
                                fmap,
                                chkf,
                                st[18],
                                rfid,
                                st[20],
                                rclo
                            ])
    elif al_equal(__xar_case_k, sym("tailcall")) or al_equal(__xar_case_k, sym("tailcall.u")):
        if ((xaire_list_len(args) < 1) or (nth(1, nth(0, args)) is None)):
            return (None, [sym("trap"), "arity", (op + " expects callee")])
        else:
            cname = nth(1, nth(0, args))
            callee = fmap.get(cname)
            rg = xaire_term_retguard(nth(3, term))
            if (callee is None):
                return (None, [sym("trap"), "user", ("tailcall unknown fn: " + cname)])
            else:
                ok, vals = xaire_eval_ops(tail(args), env, mdata, vt)
                if (ok is None):
                    return (None, vals)
                else:
                    return xaire_exec_call(callee, vals, None, True, xaire_push_tail_rg(rg, st))
    elif al_equal(__xar_case_k, sym("tailcall.clo")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "tailcall.clo expects closure"])
        else:
            rg = xaire_term_retguard(nth(3, term))
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                return xaire_exec_clo_call(head(vals), tail(vals), None, True, xaire_push_tail_rg(rg, st))
    elif al_equal(__xar_case_k, sym("tailcall.rt")):
        if ((xaire_list_len(args) < 1) or (nth(1, nth(0, args)) is None)):
            return (None, [sym("trap"), "arity", "tailcall.rt expects runtime fn"])
        else:
            cfid = xaire_st_cfid(st)
            kstk = xaire_st_kstk(st)
            astk = xaire_st_astk(st)
            rg = xaire_term_retguard(nth(3, term))
            if ((pairp(kstk) and al_num_eq(nth(0, head(kstk)), cfid)) or
                (pairp(astk) and al_num_eq(tail(head(astk)), cfid))):
                return (None, [sym("trap"), "user", "tailcall.rt illegal inside active catch or arena region"])
            else:
                rname = nth(1, nth(0, args))
                cfn = fmap.get(nth(1, nth(0, args)))
                st1 = xaire_push_tail_rg(rg, st)
                ok, vals = xaire_eval_ops(tail(args), env, mdata, vt)
                if (ok is None):
                    return (None, vals)
                elif (not (cfn is None)):
                    return xaire_exec_call(cfn, vals, None, True, st1)
                elif al_equal(rname, "rt_b_funcall"):
                    if (xaire_list_len(vals) < 1):
                        return (None, [sym("trap"), "arity", "rt_b_funcall expects closure"])
                    else:
                        return xaire_exec_clo_call(head(vals), tail(vals), None, True, st1)
                elif al_equal(rname, "rt_b_apply"):
                    if (xaire_list_len(vals) < 2):
                        return (None, [sym("trap"), "arity", "rt_b_apply expects closure and args"])
                    else:
                        oka, fargs = xaire_flatten_apply_args(tail(vals), dgen, mem, None)
                        if (oka is None):
                            return (None, fargs)
                        else:
                            return xaire_exec_clo_call(head(vals), fargs, None, True, st1)
                elif al_equal(rname, "rt_b_write_stdout"):
                    return xaire_exec_write_stdout(vals, None, True, st1)
                elif al_equal(rname, "rt_b_xa_try"):
                    return xaire_exec_xa_try(vals, None, True, st1)
                elif al_equal(rname, "rt_b_force"):
                    return xaire_exec_force(vals, None, True, st1)
                elif (al_equal(rname, "rt_b_vec_set") or
                    al_equal(rname, "rt_fbip_vec_set") or
                    al_equal(rname, "rt_b_put")):
                    return xaire_exec_vec_set_or_put(rname, vals, None, True, st1)
                else:
                    okr, rvals = xaire_call_rt(rname, vals, st1)
                    if (okr is None):
                        return (None, rvals)
                    else:
                        return xaire_return_rvals(rvals, None, True, st1)
    elif al_equal(__xar_case_k, sym("h.catch-ret")):
        if (xaire_st_kstk(st) is None):
            return (None, [sym("trap"), "user", "h.catch-ret with no active catch frame"])
        else:
            ok, vals = xaire_eval_ops(args, env, mdata, vt)
            if (ok is None):
                return (None, vals)
            else:
                rvals = xaire_take_result_count(vals, xaire_result_count_attr(nth(3, term), args, env))
                cf = head(xaire_st_kstk(st))
                nkstk = tail(xaire_st_kstk(st))
                target_fid = nth(0, cf)
                target_fn = nth(1, cf)
                hname = nth(2, cf)
                senv = nth(3, cf)
                sadepth = nth(4, cf)
                extra = nth(5, cf)
                sclo = nth(6, cf)
                ncstk = xaire_unwind_cstk_to(xaire_st_cstk(st), target_fid)
                outer_astk = xaire_unwind_arenas_to(xaire_st_astk(st), sadepth, dgen)
                nastk = head(outer_astk)
                ndgen = tail(outer_astk)
                outer_gen = (0 if (nastk is None) else head(head(nastk)))
                evst = [mem, xaire_st_hp(st), xaire_st_agen(st), xaire_st_asize(st)]
                oke, eres = xaire_evacuate_list(rvals, dgen, outer_gen, evst, None)
                if (oke is None):
                    return (None, eres)
                else:
                    evac_vals = head(eres)
                    nev = tail(eres)
                    nmem = nth(0, nev)
                    nhp = nth(1, nev)
                    nagen = nth(2, nev)
                    nasize = nth(3, nev)
                    hblk = (nth(4, target_fn)).get(hname)
                    if (hblk is None):
                        return (None, [sym("trap"), "user", ("catch handler block not found: " + hname)])
                    else:
                        hparams = nth(2, hblk)
                        np = xaire_list_len(hparams)
                        nv = xaire_list_len(evac_vals)
                        ne = xaire_list_len(extra)
                        cand = (None if al_num_eq(np, 0) else (evac_vals if ((ne > 0) and al_num_eq(np, nv)) else (xaire_append(extra, evac_vals) if (ne > 0) else evac_vals)))
                        bind_vals = (None if al_num_eq(np, 0) else xaire_fit_mv_vals(cand, np, None))
                        henv = xaire_save_result_count(senv, sym("xaire-catch-results"), hname, nv)
                        ok2, nenv = xaire_bind_params_loop(hparams, bind_vals, henv, chkf, ndgen, nmem, (nth(1, target_fn) + ":" + hname))
                        if (ok2 is None):
                            return (None, nenv)
                        else:
                            return (True, [
                                target_fn,
                                hblk,
                                0,
                                nenv,
                                ncstk,
                                nkstk,
                                nastk,
                                st[7],
                                ndgen,
                                nagen,
                                nmem,
                                nhp,
                                st[12],
                                (st[13] - 1),
                                (st[14] + 1),
                                mdata,
                                fmap,
                                chkf,
                                st[18],
                                target_fid,
                                nasize,
                                sclo
                            ])
    elif al_equal(__xar_case_k, sym("trap")):
        kind = (nth(1, nth(0, args)) if (pairp(args) and stringp(nth(1, nth(0, args)))) else "user")
        ok, rvals = (xaire_eval_ops(tail(args), env, mdata, vt) if pairp(args) else (True, None))
        if (ok is None):
            return (None, rvals)
        elif (rvals is None):
            return (None, [sym("trap"), kind, kind])
        else:
            okf, parts = xaire_fmt_trap_vals(rvals, dgen, mem, None)
            if (okf is None):
                return (None, parts)
            else:
                return (None, [sym("trap"), kind, xaire_join_sp(parts)])
    elif al_equal(__xar_case_k, sym("h.case")):
        if (xaire_list_len(args) < 1):
            return (None, [sym("trap"), "arity", "h.case expects scrutinee"])
        else:
            ok, v0 = xaire_eval_op(nth(0, args), env, mdata, vt)
            if (ok is None):
                return (None, v0)
            else:
                okd, dv = xaire_deref(v0, dgen)
                if (okd is None):
                    return (None, dv)
                else:
                    bref = xaire_match_case_arms(dv, tail(args), dgen)
                    if (bref is None):
                        return (None, [sym("trap"), "bounds", "h.case: no matching arm and no default"])
                    else:
                        return xaire_jump_to_blk(st, fn, nth(1, bref), nth(2, bref))
    elif al_equal(__xar_case_k, sym("unreachable")):
        return (None, [sym("trap"), "user", "reached unreachable"])
    else:
        return (None, [sym("trap"), "user", ("unsupported terminator: " + op)])

# Unwinds the call stack down to the frame owning a `h.catch-ret` target handler, never crossing a `'try-frame`.
def xaire_unwind_cstk_to(cstk: XaaeAnyList, target_fid: int) -> XaaeAnyList:
    if (cstk is None):
        return None
    else:
        fr = head(cstk)
        if (al_eq(head(fr), sym("root-rg")) or
            al_eq(head(fr), sym("try-frame")) or
            (nth(5, fr) < target_fid)):
            return cstk
        else:
            return xaire_unwind_cstk_to(tail(cstk), target_fid)

# Formats a list of runtime values via `xaire-format-val` for multi-value output and trap messages.
def xaire_fmt_vals_list(vals: XaaeAnyList, acc: XaaeStrList) -> XaaeStrList:
    return xaire_list_map_loop(xaire_format_val, vals, acc)

# Formats `(trap kind arg...)` operands with strings unquoted (matching `error` / `xa-try`) and arena/href deref.
def xaire_fmt_trap_vals(vals: XaaeAnyList, dgen: XaaeGenSet, mem: XaaeMemMap, acc: XaaeStrList):
    if (vals is None):
        return (True, reverse(acc))
    else:
        ok, dv = xaire_deref(head(vals), dgen)
        if (ok is None):
            return (None, dv)
        else:
            s = (dv if stringp(dv) else xaire_format_val(xaire_reify_mem_val(dv, mem)))
            return xaire_fmt_trap_vals(tail(vals), dgen, mem, cons(s, acc))

# Syncs unpacked hot-loop registers `(fn, blk, pc, env, fuel, cyc)` back into the 22-slot engine state vector.
# local
def xaire_sync_st(st: XaaeState, fn: XaaeAnyList, blk: XaaeAnyList, pc: int, env: XaaeEnvMap, fuel: int, cyc: int) -> XaaeState:
    return [
        fn,
        blk,
        pc,
        env,
        st[4],
        st[5],
        st[6],
        st[7],
        st[8],
        st[9],
        st[10],
        st[11],
        st[12],
        fuel,
        cyc,
        st[15],
        st[16],
        st[17],
        st[18],
        st[19],
        st[20],
        st[21]
    ]

# Fast-path lookup for a `'var` operand (or `'imm-i`/`'imm-nil`/`'imm-t`) in `xaire-bind-call-fast`/`xaire-bind-edge-fast`.
# local
def xaire_eval_edge_op(op: XaaeAnyList, src_env: XaaeEnvMap, mdata: XaaeStrMap, vt: XaaeStrMap):
    if al_eq(head(op), sym("var")):
        v = al_map_get_or(src_env, head(tail(op)), xaire_missing_operand)
        if al_eq(v, xaire_missing_operand):
            return (None, None)
        else:
            return (True, v)
    else:
        return xaire_eval_op(op, src_env, mdata, vt)

# Evaluates 0..3 edge/call operands against `src-env` and binds them in parallel into `dst-env` without an intermediate list.
# local
def xaire_bind_edge_fast(params: XaaeAnyList, arg_ops: XaaeAnyList, src_env: XaaeEnvMap, dst_env: XaaeEnvMap, mdata: XaaeStrMap, vt: XaaeStrMap):
    if ((params is None) and (arg_ops is None)):
        return (True, dst_env)
    elif (pairp(params) and pairp(arg_ops)):
        p1 = tail(params)
        a1 = tail(arg_ops)
        if ((p1 is None) and (a1 is None)):
            ok0, v0 = xaire_eval_edge_op(head(arg_ops), src_env, mdata, vt)
            if (ok0 is None):
                return (None, None)
            else:
                return (True, map_put(dst_env, head(head(params)), v0))
        elif (pairp(p1) and pairp(a1)):
            p2 = tail(p1)
            a2 = tail(a1)
            if ((p2 is None) and (a2 is None)):
                ok0, v0 = xaire_eval_edge_op(head(arg_ops), src_env, mdata, vt)
                if (ok0 is None):
                    return (None, None)
                else:
                    ok1, v1 = xaire_eval_edge_op(head(a1), src_env, mdata, vt)
                    if (ok1 is None):
                        return (None, None)
                    else:
                        return (True, map_put(map_put(dst_env, head(head(params)), v0), head(head(p1)), v1))
            elif (pairp(p2) and (tail(p2) is None) and pairp(a2) and (tail(a2) is None)):
                ok0, v0 = xaire_eval_edge_op(head(arg_ops), src_env, mdata, vt)
                if (ok0 is None):
                    return (None, None)
                else:
                    ok1, v1 = xaire_eval_edge_op(head(a1), src_env, mdata, vt)
                    if (ok1 is None):
                        return (None, None)
                    else:
                        ok2, v2 = xaire_eval_edge_op(head(a2), src_env, mdata, vt)
                        if (ok2 is None):
                            return (None, None)
                        else:
                            return (True, map_put(map_put(map_put(dst_env, head(head(params)), v0), head(head(p1)), v1), head(head(p2)), v2))
            else:
                return (None, None)
        else:
            return (None, None)
    else:
        return (None, None)

# Evaluates 0..3 call operands against `src-env` and binds both `fparams` and `eparams` into a fresh frame map in one pass.
# local
def xaire_bind_call_fast(fparams: XaaeAnyList, eparams: XaaeAnyList, arg_ops: XaaeAnyList, src_env: XaaeEnvMap, mdata: XaaeStrMap, vt: XaaeStrMap):
    if ((fparams is None) and (eparams is None) and (arg_ops is None)):
        return (True, {})
    elif (pairp(fparams) and pairp(eparams) and pairp(arg_ops)):
        f1 = tail(fparams)
        e1 = tail(eparams)
        a1 = tail(arg_ops)
        fn0 = head(head(fparams))
        en0 = head(head(eparams))
        if ((f1 is None) and (e1 is None) and (a1 is None)):
            op0 = head(arg_ops)
            v0 = (
                al_map_get_or(src_env, head(tail(op0)), xaire_missing_operand)
                if al_eq(head(op0), sym("var"))
                else xaire_missing_operand
            )
            if (not al_eq(v0, xaire_missing_operand)):
                m0 = map_put({}, fn0, v0)
                return (True, (m0 if al_equal(fn0, en0) else map_put(m0, en0, v0)))
            else:
                ok0, rv0 = xaire_eval_op(op0, src_env, mdata, vt)
                if (ok0 is None):
                    return (None, None)
                else:
                    m0 = map_put({}, fn0, rv0)
                    return (True, (m0 if al_equal(fn0, en0) else map_put(m0, en0, rv0)))
        elif (pairp(f1) and pairp(e1) and pairp(a1)):
            f2 = tail(f1)
            e2 = tail(e1)
            a2 = tail(a1)
            fn1 = head(head(f1))
            en1 = head(head(e1))
            if ((f2 is None) and (e2 is None) and (a2 is None)):
                op0 = head(arg_ops)
                op1 = head(a1)
                v0 = (
                    al_map_get_or(src_env, head(tail(op0)), xaire_missing_operand)
                    if al_eq(head(op0), sym("var"))
                    else xaire_missing_operand
                )
                v1 = (
                    al_map_get_or(src_env, head(tail(op1)), xaire_missing_operand)
                    if al_eq(head(op1), sym("var"))
                    else xaire_missing_operand
                )
                if ((not al_eq(v0, xaire_missing_operand)) and (not al_eq(v1, xaire_missing_operand))):
                    m0 = map_put(map_put({}, fn0, v0), fn1, v1)
                    m1 = (m0 if al_equal(fn0, en0) else map_put(m0, en0, v0))
                    return (True, (m1 if al_equal(fn1, en1) else map_put(m1, en1, v1)))
                else:
                    ok0, rv0 = xaire_eval_op(op0, src_env, mdata, vt)
                    if (ok0 is None):
                        return (None, None)
                    else:
                        ok1, rv1 = xaire_eval_op(op1, src_env, mdata, vt)
                        if (ok1 is None):
                            return (None, None)
                        else:
                            m0 = map_put(map_put({}, fn0, rv0), fn1, rv1)
                            m1 = (m0 if al_equal(fn0, en0) else map_put(m0, en0, rv0))
                            return (True, (m1 if al_equal(fn1, en1) else map_put(m1, en1, rv1)))
            elif (pairp(f2) and
                (tail(f2) is None) and
                pairp(e2) and
                (tail(e2) is None) and
                pairp(a2) and
                (tail(a2) is None)):
                fn2 = head(head(f2))
                en2 = head(head(e2))
                op0 = head(arg_ops)
                op1 = head(a1)
                op2 = head(a2)
                v0 = (
                    al_map_get_or(src_env, head(tail(op0)), xaire_missing_operand)
                    if al_eq(head(op0), sym("var"))
                    else xaire_missing_operand
                )
                v1 = (
                    al_map_get_or(src_env, head(tail(op1)), xaire_missing_operand)
                    if al_eq(head(op1), sym("var"))
                    else xaire_missing_operand
                )
                v2 = (
                    al_map_get_or(src_env, head(tail(op2)), xaire_missing_operand)
                    if al_eq(head(op2), sym("var"))
                    else xaire_missing_operand
                )
                if ((not al_eq(v0, xaire_missing_operand)) and
                    (not al_eq(v1, xaire_missing_operand)) and
                    (not al_eq(v2, xaire_missing_operand))):
                    m0 = map_put(map_put(map_put({}, fn0, v0), fn1, v1), fn2, v2)
                    m1 = (m0 if al_equal(fn0, en0) else map_put(m0, en0, v0))
                    m2 = (m1 if al_equal(fn1, en1) else map_put(m1, en1, v1))
                    return (True, (m2 if al_equal(fn2, en2) else map_put(m2, en2, v2)))
                else:
                    ok0, rv0 = xaire_eval_op(op0, src_env, mdata, vt)
                    if (ok0 is None):
                        return (None, None)
                    else:
                        ok1, rv1 = xaire_eval_op(op1, src_env, mdata, vt)
                        if (ok1 is None):
                            return (None, None)
                        else:
                            ok2, rv2 = xaire_eval_op(op2, src_env, mdata, vt)
                            if (ok2 is None):
                                return (None, None)
                            else:
                                m0 = map_put(map_put(map_put({}, fn0, rv0), fn1, rv1), fn2, rv2)
                                m1 = (m0 if al_equal(fn0, en0) else map_put(m0, en0, rv0))
                                m2 = (m1 if al_equal(fn1, en1) else map_put(m1, en1, rv1))
                                return (True, (m2 if al_equal(fn2, en2) else map_put(m2, en2, rv2)))
            else:
                return (None, None)
        else:
            return (None, None)
    else:
        return (None, None)

# Fast-path lookup macro for an SSA variable operand in `env`, returning `xaire-missing-operand` when non-var or unbound.
# macro
def xaire_fast_var(op, env):
    return [sym("let"), [[sym("_xfv_op"), op]], [sym("if"), [sym("eq"), [sym("car"), sym("_xfv_op")], [sym("quote"), sym("var")]], [sym("get-or"), env, [sym("cadr"), sym("_xfv_op")], sym("xaire-missing-operand")], sym("xaire-missing-operand")]]

# Cold fallback for instructions/terminators that mutate memory, stack, or take slow/trapping paths.
# local
# !caps: (!io !try)
def xaire_step_slow_inst(inst: XaaeAnyList, fn: XaaeAnyList, blk: XaaeAnyList, pc: int, env: XaaeEnvMap, fuel: int, cyc: int, st: XaaeState):
    st1 = xaire_sync_st(st, fn, blk, pc, env, fuel, cyc)
    ok, res = xaire_exec_inst(inst, st1)
    if (not (ok is None)):
        nfn = res[0]
        nblk = res[1]
        ninsts = nth(3, nblk)
        return xaire_step_loop_fast(nfn, nblk, ninsts, al_len(ninsts), res[2], res[3], res[13], res[14], res)
    else:
        ok2, res2 = xaire_unwind_trap(res, st1)
        if (not (ok2 is None)):
            nfn = res2[0]
            nblk = res2[1]
            ninsts = nth(3, nblk)
            return xaire_step_loop_fast(nfn, nblk, ninsts, al_len(ninsts), res2[2], res2[3], res2[13], res2[14], res2)
        elif (pairp(res2) and al_eq(head(res2), sym("xaire-halt"))):
            return (nth(1, res2), nth(2, res2))
        else:
            return (res2, xaire_st_tc(st1))

# Cold fallback for terminators not handled inline by `xaire-step-loop-fast`.
# local
# !caps: (!io !try)
def xaire_step_slow_term(term: XaaeAnyList, fn: XaaeAnyList, blk: XaaeAnyList, pc: int, env: XaaeEnvMap, fuel: int, cyc: int, st: XaaeState):
    st1 = xaire_sync_st(st, fn, blk, pc, env, fuel, cyc)
    ok, res = xaire_exec_term(term, st1)
    if (not (ok is None)):
        nfn = res[0]
        nblk = res[1]
        ninsts = nth(3, nblk)
        return xaire_step_loop_fast(nfn, nblk, ninsts, al_len(ninsts), res[2], res[3], res[13], res[14], res)
    else:
        ok2, res2 = xaire_unwind_trap(res, st1)
        if (not (ok2 is None)):
            nfn = res2[0]
            nblk = res2[1]
            ninsts = nth(3, nblk)
            return xaire_step_loop_fast(nfn, nblk, ninsts, al_len(ninsts), res2[2], res2[3], res2[13], res2[14], res2)
        elif (pairp(res2) and al_eq(head(res2), sym("xaire-halt"))):
            return (nth(1, res2), nth(2, res2))
        else:
            return (res2, xaire_st_tc(st1))

# Unpacked tail-recursive hot step loop keeping `(fn, blk, insts, ninsts, pc, env, fuel, cyc)` in registers
# and executing pure AIR-H arithmetic, comparisons, constants, branches, jumps, and tailcalls with zero state-vector copies.
# local
# !caps: (!io !try)
def xaire_step_loop_fast(fn: XaaeAnyList, blk: XaaeAnyList, insts: list[Any], ninsts: int, pc: int, env: XaaeEnvMap, fuel: int, cyc: int, st: XaaeState):
    if (fuel <= 0):
        return ([sym("trap"), "fuel", "fuel limit exhausted"], xaire_st_tc(st))
    elif (pc < ninsts):
        inst = al_vec_ref(insts, pc)
        tag = head(inst)
        dsts = head(tail(inst))
        args = head(tail(tail(tail(inst))))
        facts = head(tail(tail(tail(tail(inst)))))
        chkf = xaire_st_chkf(st)
        if (pairp(dsts) and (tail(dsts) is None) and ((chkf is None) or (facts is None))):
            dnm = head(head(dsts))
            __xar_case_k = tag
            if al_equal(__xar_case_k, sym("h.const")):
                if pairp(args):
                    op0 = head(args)
                    t0 = head(op0)
                    if (al_eq(t0, sym("imm-i")) or al_eq(t0, sym("imm-f"))):
                        return xaire_step_loop_fast(fn, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, head(tail(op0))), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    else:
                        return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("h.add")) or al_equal(__xar_case_k, sym("h.sub")) or al_equal(__xar_case_k, sym("h.mul")) or al_equal(__xar_case_k, sym("h.div")) or al_equal(__xar_case_k, sym("h.mod")):
                if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
                    v0 = xaire_fast_var(head(args), env)
                    v1 = xaire_fast_var(head(tail(args)), env)
                    if (numberp(v0) and
                        numberp(v1) and
                        (((not al_eq(tag, sym("h.div"))) and (not al_eq(tag, sym("h.mod")))) or (not al_num_eq(v1, 0)))):
                        r = (lambda __xar_k: ((v0 + v1) if al_equal(__xar_k, sym("h.add")) else ((v0 - v1) if al_equal(__xar_k, sym("h.sub")) else ((v0 * v1) if al_equal(__xar_k, sym("h.mul")) else (al_div(v0, v1) if al_equal(__xar_k, sym("h.div")) else (v0 % v1))))))(tag)
                        if ((xaire_st_astk(st) is None) or al_truthy(xaire_fixnum_p(r))):
                            return xaire_step_loop_fast(fn, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, r), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                        else:
                            return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                    else:
                        return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("h.lt")) or al_equal(__xar_case_k, sym("h.le")) or al_equal(__xar_case_k, sym("h.gt")) or al_equal(__xar_case_k, sym("h.ge")) or al_equal(__xar_case_k, sym("h.num.eq")):
                if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
                    v0 = xaire_fast_var(head(args), env)
                    v1 = xaire_fast_var(head(tail(args)), env)
                    if (numberp(v0) and numberp(v1)):
                        b = (lambda __xar_k: (al_bool((v0 < v1)) if al_equal(__xar_k, sym("h.lt")) else (al_bool((v0 <= v1)) if al_equal(__xar_k, sym("h.le")) else (al_bool((v0 > v1)) if al_equal(__xar_k, sym("h.gt")) else (al_bool((v0 >= v1)) if al_equal(__xar_k, sym("h.ge")) else al_bool(al_num_eq(v0, v1)))))))(tag)
                        return xaire_step_loop_fast(fn, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, ([sym("xaire-b1"), True] if al_truthy(b) else [sym("xaire-b1"), None])), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    else:
                        return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("h.fx.add")) or al_equal(__xar_case_k, sym("h.fx.sub")) or al_equal(__xar_case_k, sym("h.fx.mul")) or al_equal(__xar_case_k, sym("h.fx.and")) or al_equal(__xar_case_k, sym("h.fx.or")) or al_equal(__xar_case_k, sym("h.fx.xor")) or al_equal(__xar_case_k, sym("h.fx.shl")) or al_equal(__xar_case_k, sym("h.fx.shr")):
                if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
                    v0 = xaire_fast_var(head(args), env)
                    v1 = xaire_fast_var(head(tail(args)), env)
                    if (al_truthy(xaire_fixnum_p(v0)) and al_truthy(xaire_fixnum_p(v1))):
                        r = (lambda __xar_k: (al_wrap((v0 + v1)) if al_equal(__xar_k, sym("h.fx.add")) else (al_wrap((v0 - v1)) if al_equal(__xar_k, sym("h.fx.sub")) else (al_wrap((v0 * v1)) if al_equal(__xar_k, sym("h.fx.mul")) else ((v0 & v1) if al_equal(__xar_k, sym("h.fx.and")) else ((v0 | v1) if al_equal(__xar_k, sym("h.fx.or")) else ((v0 ^ v1) if al_equal(__xar_k, sym("h.fx.xor")) else (al_wrap((v0 << ((v1 & 63) & 63))) if al_equal(__xar_k, sym("h.fx.shl")) else (v0 >> ((v1 & 63) & 63))))))))))(tag)
                        return xaire_step_loop_fast(fn, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, r), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    else:
                        return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("h.fx.eq")) or al_equal(__xar_case_k, sym("h.fx.lt")) or al_equal(__xar_case_k, sym("h.fx.le")) or al_equal(__xar_case_k, sym("h.fx.gt")) or al_equal(__xar_case_k, sym("h.fx.ge")):
                if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
                    v0 = xaire_fast_var(head(args), env)
                    v1 = xaire_fast_var(head(tail(args)), env)
                    if (al_truthy(xaire_fixnum_p(v0)) and al_truthy(xaire_fixnum_p(v1))):
                        b = (lambda __xar_k: (al_bool(al_num_eq(v0, v1)) if al_equal(__xar_k, sym("h.fx.eq")) else (al_bool((v0 < v1)) if al_equal(__xar_k, sym("h.fx.lt")) else (al_bool((v0 <= v1)) if al_equal(__xar_k, sym("h.fx.le")) else (al_bool((v0 > v1)) if al_equal(__xar_k, sym("h.fx.gt")) else al_bool((v0 >= v1)))))))(tag)
                        return xaire_step_loop_fast(fn, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, ([sym("xaire-b1"), True] if al_truthy(b) else [sym("xaire-b1"), None])), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    else:
                        return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("h.eq")) or al_equal(__xar_case_k, sym("h.ne")):
                if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
                    v0 = xaire_fast_var(head(args), env)
                    v1 = xaire_fast_var(head(tail(args)), env)
                    if ((not al_eq(v0, xaire_missing_operand)) and
                        (not al_eq(v1, xaire_missing_operand)) and
                        (not pairp(v0)) and
                        (not pairp(v1))):
                        b = (al_eq(v0, v1) if al_eq(tag, sym("h.eq")) else al_bool((not al_eq(v0, v1))))
                        return xaire_step_loop_fast(fn, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, ([sym("xaire-b1"), True] if al_truthy(b) else [sym("xaire-b1"), None])), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    else:
                        return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("h.null?")):
                if (pairp(args) and (tail(args) is None)):
                    v0 = xaire_fast_var(head(args), env)
                    if ((not al_eq(v0, xaire_missing_operand)) and (not pairp(v0))):
                        return xaire_step_loop_fast(fn, blk, insts, ninsts, al_wrap((pc + 1)), map_put(env, dnm, ([sym("xaire-b1"), True] if (v0 is None) else [sym("xaire-b1"), None])), al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                    else:
                        return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
            else:
                return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
        else:
            return xaire_step_slow_inst(inst, fn, blk, pc, env, fuel, cyc, st)
    else:
        term = nth(4, blk)
        ttag = head(term)
        targs = head(tail(tail(term)))
        chkf = xaire_st_chkf(st)
        if (not (chkf is None)):
            return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
        else:
            __xar_case_k = ttag
            if al_equal(__xar_case_k, sym("br")):
                if (pairp(targs) and pairp(tail(targs)) and pairp(tail(tail(targs)))):
                    cnd = xaire_fast_var(head(targs), env)
                    if al_eq(cnd, xaire_missing_operand):
                        return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                    else:
                        bref = (head(tail(targs)) if al_truthy(xaire_b1_true_p(cnd)) else head(tail(tail(targs))))
                        tblk = (nth(4, fn)).get(head(tail(bref)))
                        if (tblk is None):
                            return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                        else:
                            ok, nenv = xaire_bind_edge_fast(nth(2, tblk), head(tail(tail(bref))), env, env, xaire_st_data(st), nth(6, fn))
                            if (ok is None):
                                return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                            else:
                                ni = nth(3, tblk)
                                return xaire_step_loop_fast(fn, tblk, ni, al_len(ni), 0, nenv, al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                else:
                    return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("jump")):
                if ((head(tail(tail(tail(term)))) is None) and
                    pairp(targs) and
                    al_eq(head(head(targs)), sym("blk-ref")) and
                    (al_map_get_or(env, sym("xaire-join-results"), None) is None)):
                    bref = head(targs)
                    tblk = (nth(4, fn)).get(head(tail(bref)))
                    if (tblk is None):
                        return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                    else:
                        ok, nenv = xaire_bind_edge_fast(nth(2, tblk), head(tail(tail(bref))), env, env, xaire_st_data(st), nth(6, fn))
                        if (ok is None):
                            return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                        else:
                            ni = nth(3, tblk)
                            return xaire_step_loop_fast(fn, tblk, ni, al_len(ni), 0, nenv, al_wrap((fuel - 1)), al_wrap((cyc + 1)), st)
                else:
                    return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
            elif al_equal(__xar_case_k, sym("tailcall")) or al_equal(__xar_case_k, sym("tailcall.u")):
                if ((head(tail(tail(tail(term)))) is None) and
                    (xaire_st_kstk(st) is None) and
                    (xaire_st_astk(st) is None) and
                    pairp(targs) and
                    (not (head(tail(head(targs))) is None))):
                    callee = xaire_st_fmap(st).get(head(tail(head(targs))))
                    if (callee is None):
                        return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                    else:
                        eblk = (nth(4, callee)).get(nth(5, callee))
                        if (not (eblk is None)):
                            ok, env2 = xaire_bind_call_fast(nth(2, callee), nth(2, eblk), tail(targs), env, xaire_st_data(st), nth(6, fn))
                            if (ok is None):
                                return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                            else:
                                ni = nth(3, eblk)
                                st2 = (st if (xaire_st_cur_clo(st) is None) else map_put(st, 21, None))
                                return xaire_step_loop_fast(callee, eblk, ni, al_len(ni), 0, env2, al_wrap((fuel - 1)), al_wrap((cyc + 1)), st2)
                        else:
                            return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
                else:
                    return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)
            else:
                return xaire_step_slow_term(term, fn, blk, pc, env, fuel, cyc, st)

# Main trampoline step loop (100% tail-recursive), returning (values outcome final-tc) with `xa-try` trap unwinding.
# local
# !caps: (!io !try)
def xaire_step_loop(st: XaaeState):
    fn = xaire_st_fn(st)
    blk = xaire_st_blk(st)
    insts = nth(3, blk)
    return xaire_step_loop_fast(fn, blk, insts, al_len(insts), xaire_st_pc(st), xaire_st_env(st), xaire_st_fuel(st), xaire_st_cyc(st), st)

# Coerces a parsed CLI literal argument into the raw AIR-L wrapper expected by an entry parameter's declared type.
def xaire_coerce_cli_arg(arg: Any, pty: Any):
    if al_equal(pty, "i64"):
        return xaire_mk_i64((arg if numberp(arg) else 0))
    elif al_equal(pty, "i32"):
        return xaire_mk_int_typed((arg if numberp(arg) else 0), "i32")
    elif al_equal(pty, "i16"):
        return xaire_mk_int_typed((arg if numberp(arg) else 0), "i16")
    elif al_equal(pty, "i8"):
        return xaire_mk_int_typed((arg if numberp(arg) else 0), "i8")
    elif al_equal(pty, "f64"):
        return xaire_mk_f64((arg if f64p(arg) else (f64(arg) if numberp(arg) else f64(0))))
    elif al_equal(pty, "f32"):
        return xaire_mk_f64(xaire_round_f32((arg if f64p(arg) else (f64(arg) if numberp(arg) else f64(0)))))
    elif al_equal(pty, "b1"):
        return xaire_mk_b1(al_bool((not (arg is None))))
    elif al_equal(pty, "ptr"):
        return xaire_mk_ptr((arg if numberp(arg) else 0))
    else:
        return arg

# Coerces CLI arguments pairwise against the entry function's parameter list.
def xaire_coerce_cli_args(args: XaaeAnyList, params: XaaeAnyList, acc: XaaeAnyList) -> XaaeAnyList:
    if (args is None):
        return reverse(acc)
    elif (params is None):
        return xaire_append(reverse(acc), args)
    else:
        return xaire_coerce_cli_args(tail(args), tail(params), cons(xaire_coerce_cli_arg(head(args), nth(1, head(params))), acc))

# Writes a `raw` data section's byte sequence into virtual memory and yields the updated memory and byte length.
def xaire_write_raw_bytes_loop(mem: XaaeMemMap, addr: Any, bs: XaaeIntList, i: int):
    if (bs is None):
        return (mem, i)
    else:
        return xaire_write_raw_bytes_loop(xaire_write_byte(mem, (addr + i), head(bs)), addr, tail(bs), al_wrap((i + 1)))

# Allocates all `xaire-raw-bytes` module data buffers into virtual memory (8-byte aligned from
# 0x08000000) and rebinds their data labels to raw pointers.
def xaire_materialize_raw_data_loop(keys: XaaeStrList, mdata: XaaeStrMap, mem: XaaeMemMap, dptr: Any):
    if (keys is None):
        return (mdata, mem)
    else:
        k = head(keys)
        v = mdata.get(k)
        if al_truthy(xaire_tag_head_p(v, sym("xaire-raw-bytes"))):
            nmem, nbytes = xaire_write_raw_bytes_loop(mem, dptr, nth(1, v), 0)
            step = (8 if (nbytes <= 0) else (al_div((nbytes + 7), 8) * 8))
            nmdata = map_put(mdata, k, xaire_mk_ptr(dptr))
            return xaire_materialize_raw_data_loop(tail(keys), nmdata, nmem, (dptr + step))
        else:
            return xaire_materialize_raw_data_loop(tail(keys), mdata, mem, dptr)

# Extracts the concatenated stdout string recorded in TC slot -3 when running with I/O capture enabled.
def xaire_tc_captured_stdout(tc: XaaeMemMap) -> str:
    cap = tc.get(-3)
    if (pairp(cap) and al_eq(head(cap), sym("capture"))):
        return bytes_concat(reverse(tail(cap)))
    else:
        return ""

# Materializes raw data, selects the entry function, binds coerced CLI args, and runs the step loop
# with optional stdout capture into TC slot -3 (returning `(values outcome captured-stdout)`).
# !caps: (!io !try)
def xaire_eval_module_opts(mod: XaaeAnyList, fn_name_opt: str | None, cli_args: XaaeAnyList, fuel: Any, check_facts: bool, capture_io: bool) -> tuple[XaaeAnyList, str]:
    mdata0 = nth(2, mod)
    fmap = nth(3, mod)
    forder = nth(4, mod)
    fname = (fn_name_opt if (not (fn_name_opt is None)) else ("xa_main" if ("xa_main" in fmap) else ("main" if ("main" in fmap) else al_list_head_or(forder, "xa_main"))))
    entry_fn = fmap.get(fname)
    if (entry_fn is None):
        return ([sym("trap"), "user", ("function not found: " + fname)], "")
    else:
        mdata, mem = xaire_materialize_raw_data_loop(map_keys(mdata0), mdata0, {}, 134217728)
        fparams = nth(2, entry_fn)
        cargs = xaire_coerce_cli_args(cli_args, fparams, None)
        bmap = nth(4, entry_fn)
        eblk = bmap.get(nth(5, entry_fn))
        tc0 = xaire_tc_init()
        tc = (map_put(tc0, -3, cons(sym("capture"), None)) if al_truthy(capture_io) else tc0)
        ok, env1 = xaire_bind_params_loop(fparams, cargs, {}, check_facts, {}, mem, fname)
        if (ok is None):
            return (env1, "")
        else:
            ok2, env2 = xaire_bind_params_loop(nth(2, eblk), cargs, env1, check_facts, {}, mem, (fname + ":entry"))
            if (ok2 is None):
                return (env2, "")
            else:
                res, final_tc = xaire_step_loop([
    entry_fn,
    eblk,
    0,
    env2,
    None,
    None,
    None,
    1,
    {},
    {},
    mem,
    xaire_hp_init(),
    tc,
    fuel,
    0,
    mdata,
    fmap,
    check_facts,
    1,
    0,
    {},
    None
])
                erets = nth(3, entry_fn)
                en = xaire_list_len(erets)
                fres = (
                    cons(sym("done"), xaire_fit_mv_vals(tail(res), en, None))
                    if (pairp(res) and
                        al_eq(head(res), sym("done")) and
                        (not al_truthy(xaire_var_results_p(nth(7, entry_fn)))) and
                        (en >= 1) and
                        (xaire_list_len(tail(res)) < en))
                    else res
                )
                return (fres, xaire_tc_captured_stdout(final_tc))

# Materializes raw data, selects the entry function (`--call`, `xa_main`, `main`, or first func),
# binds coerced CLI args, and starts the trampoline step loop.
# !caps: (!io !try)
def xaire_eval_module(mod: XaaeAnyList, fn_name_opt: str | None, cli_args: XaaeAnyList, fuel: Any, check_facts: bool) -> XaaeAnyList:
    res, _out = xaire_eval_module_opts(mod, fn_name_opt, cli_args, fuel, check_facts, None)
    return res

# Parses an AIR module source string and executes it, turning parse failures into `(trap "parse" ...)` results.
# !caps: (!io !try)
def xaire_run_src(src: Any, fn_name: str | None, args: XaaeAnyList, fuel: Any, check_facts: bool) -> XaaeAnyList:
    mr = xaire_parse_module(src)
    if al_truthy(xaire_err_p(mr)):
        return [sym("trap"), "parse", tail(mr)]
    else:
        return xaire_eval_module(tail(mr), fn_name, args, fuel, check_facts)

# Parses and runs an AIR module with stdout capture enabled, returning `(values outcome captured-stdout)`.
# !caps: (!io !try)
def xaire_run_src_io(src: Any, fn_name: str | None, args: XaaeAnyList, fuel: Any, check_facts: bool) -> tuple[XaaeAnyList, str]:
    mr = xaire_parse_module(src)
    if al_truthy(xaire_err_p(mr)):
        return ([sym("trap"), "parse", tail(mr)], "")
    else:
        return xaire_eval_module_opts(tail(mr), fn_name, args, fuel, check_facts, True)

# Formats a terminal interpreter outcome (`done`, `trap`, or `fact-fail`) into its canonical CLI/test output line.
def xaire_res_ok_str(res: XaaeAnyList) -> str:
    if al_eq(head(res), sym("done")):
        vs = tail(res)
        if (vs is None):
            return "(values)"
        elif (tail(vs) is None):
            return xaire_format_val(head(vs))
        else:
            return ("(values " + (xaire_join_sp(xaire_fmt_vals_list(vs, None)) + ")"))
    elif al_eq(head(res), sym("trap")):
        return ("(trap " + (nth(1, res) + (" " + (format_sexp(nth(2, res)) + ")"))))
    else:
        return ("(fact-fail " + (format_sexp(nth(1, res)) + ")"))

# Executes one self-test AIR module against an expected result tag/value and records its pass/fail entry.
# local
# !caps: (!io !try)
def xaire_st_check(name: str, src: str, fn: str | None, args: XaaeAnyList, fuel: Any, chk: bool, exp_tag: str, exp_val: str, acc: XaaeStList) -> XaaeStList:
    res, _out = xaire_run_src_io(src, fn, args, fuel, chk)
    tag = head(res)
    pass_ = (None if (not al_eq(tag, exp_tag)) else (al_equal(xaire_res_ok_str(res), exp_val) if al_eq(exp_tag, sym("done")) else (al_equal(nth(1, res), exp_val) if al_eq(exp_tag, sym("trap")) else (True if al_eq(exp_tag, sym("fact-fail")) else None))))
    return cons([name, pass_, xaire_res_ok_str(res), exp_val], acc)

# Executes one self-test AIR module with stdout capture and verifies both outcome and exact stdout bytes.
# local
# !caps: (!io !try)
def xaire_st_check_io(name: str, src: str, fn: str | None, args: XaaeAnyList, fuel: Any, chk: bool, exp_tag: str, exp_val: str, exp_out: str, acc: XaaeStList) -> XaaeStList:
    res, out = xaire_run_src_io(src, fn, args, fuel, chk)
    tag = head(res)
    res_ok = (None if (not al_eq(tag, exp_tag)) else (al_equal(xaire_res_ok_str(res), exp_val) if al_eq(exp_tag, sym("done")) else (al_equal(nth(1, res), exp_val) if al_eq(exp_tag, sym("trap")) else (True if al_eq(exp_tag, sym("fact-fail")) else None))))
    pass_ = (al_equal(out, exp_out) if al_truthy(res_ok) else None)
    return cons(
        [
            name,
            pass_,
            (xaire_res_ok_str(res) + (" stdout=" + format_sexp(out))),
            (exp_val + (" stdout=" + format_sexp(exp_out)))
        ],
        acc
    )

# Runs the built-in AIR-H, AIR-L, TCO, arena, catch-ret, IEEE-754/FMA, SIMD, atomic,
# fact-check, and privileged-op regression suite.
# !caps: (!io !try)
def xaire_run_all_self_tests() -> XaaeStList:
    acc = None
    m1 = "(air-module m1\n                (func sum-list ((xs val) (acc val)) -> (val)\n                  (block entry ((xs val) (acc val))\n                    (= (c b1) (h.null? xs))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= p (h.refine xs (kind pair)))\n                    (= tl (h.cdr p))\n                    (= hd (h.car p))\n                    (= s (h.add acc hd))\n                    (jump entry tl s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n0 (h.const nil))\n                    (= c4 (h.const 40)) (= l4 (h.cons c4 n0))\n                    (= c3 (h.const 30)) (= l3 (h.cons c3 l4))\n                    (= c2 (h.const 20)) (= l2 (h.cons c2 l3))\n                    (= c1 (h.const 10)) (= l1 (h.cons c1 l2))\n                    (= z (h.const 0))\n                    (= r (call sum-list l1 z))\n                    (ret r))))"
    acc_2 = xaire_st_check("1.airh_sum_list", m1, "xa_main", None, 100000, True, sym("done"), "100", acc)
    m2 = "(air-module m2\n                (func fact ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= one (h.const 1))\n                    (= done? (h.le n one))\n                    (br done? bdone bstep))\n                  (block bdone () (ret acc))\n                  (block bstep ()\n                    (= one2 (h.const 1))\n                    (= n1 (h.sub n one2))\n                    (= acc1 (h.mul acc n))\n                    (tailcall fact n1 acc1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 25))\n                    (= a (h.const 1))\n                    (= r (call fact n a))\n                    (ret r))))"
    acc_3 = xaire_st_check("2.airh_fact25_bigint", m2, "xa_main", None, 100000, True, sym("done"), "15511210043330985984000000", acc_2)
    m3 = "(air-module m3\n                (func ping ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall pong n1 a1)))\n                (func pong ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall ping n1 a1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 50000))\n                    (= z (h.const 0))\n                    (tailcall ping n z))))"
    acc_4 = xaire_st_check("3.mutual_tco_50000", m3, "xa_main", None, 2000000, None, sym("done"), "50000", acc_3)
    m4 = "(air-module m4\n                (func xa_main () -> (val val)\n                  (block entry ()\n                    (= m (h.const -1152921504606846976))\n                    (= neg1 (h.const -1))\n                    (= big (h.div m neg1))\n                    (= fxw (h.fx.div m neg1))\n                    (ret big fxw))))"
    acc_5 = xaire_st_check("4.hdiv_vs_hfxdiv", m4, "xa_main", None, 10000, None, sym("done"), "(values 1152921504606846976 -1152921504606846976)", acc_4)
    m5 = "(air-module m5\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 10)) (= b (h.const 0))\n                    (= r (h.div a b)) (ret r))))"
    acc_6 = xaire_st_check("5.hdiv_div0_trap", m5, "xa_main", None, 1000, None, sym("trap"), "div0", acc_5)
    m6 = "(air-module m6\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 1152921504606846975))\n                    (= one (h.const 1))\n                    (= w (h.fx.add a one))\n                    (= s65 (h.const 65))\n                    (= sh (h.fx.shl one s65))\n                    (= xr (h.fx.xor sh one))\n                    (= res (h.fx.add w xr))\n                    (ret res))))"
    acc_7 = xaire_st_check("6.hfx_wrap_shift64", m6, "xa_main", None, 1000, None, sym("done"), "-1152921504606846973", acc_6)
    m7 = "(air-module m7\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= c1 (h.const 10)) (= c2 (h.const 20)) (= c3 (h.const 30))\n                    (= v (h.vec.new c1 c2 c3))\n                    (= neg1 (h.const -1))\n                    (= last (h.vec.ref v neg1))\n                    (= i1 (h.const 1)) (= c99 (h.const 99))\n                    (= v2 (h.vec.set.reuse v i1 c99))\n                    (= mid (h.vec.ref v2 i1))\n                    (= ln (h.vec.len v2))\n                    (= s1 (h.add last mid))\n                    (= s2 (h.add s1 ln))\n                    (ret s2))))"
    acc_8 = xaire_st_check("7.hvec_ops_neg_reuse", m7, "xa_main", None, 1000, None, sym("done"), "132", acc_7)
    m7b = "(air-module m7b\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1))\n                     (= v (h.vec.new c1))\n                     (= i5 (h.const 5))\n                     (= r (h.vec.ref v i5))\n                     (ret r))))"
    acc_9 = xaire_st_check("8.hvec_bounds_trap", m7b, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_8)
    m9 = "(air-module m9\n                (func add-k ((k val) (x val)) -> (val)\n                  (block entry ((k val) (x val))\n                    (= s (h.add k x)) (ret s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= k (h.const 7))\n                    (= clo (h.clo.new add-k k))\n                    (= arg (h.const 35))\n                    (= cv (call.clo clo arg))\n                    (= s1 (h.const (str \"ab\"))) (= s2 (h.const (str \"cd\")))\n                    (= sc (h.str.cat s1 s2))\n                    (= sl (h.str.len sc))\n                    (= i2 (h.const 2))\n                    (= ch (h.str.byte sc i2))\n                    (= mp0 (h.const (quote nil)))\n                    (= r1 (h.add cv sl))\n                    (= r2 (h.add r1 ch))\n                    (ret r2))))"
    acc_10 = xaire_st_check("9.hclo_and_hstr", m9, "xa_main", None, 1000, None, sym("done"), "145", acc_9)
    m9b = "(air-module m9b\n                 (func xa_main ((m val)) -> (val)\n                   (block entry ((m val))\n                     (= k1 (h.const (sym a))) (= v1 (h.const 11))\n                     (= k2 (h.const (sym b))) (= v2 (h.const 31))\n                     (= m1 (h.map.put m k1 v1))\n                     (= m2 (h.map.put.reuse m1 k2 v2))\n                     (= g1 (h.map.get m2 k1))\n                     (= g2 (h.map.get m2 k2))\n                     (= s (h.add g1 g2))\n                     (ret s))))"
    acc_11 = xaire_st_check("10.hmap_put_get", m9b, "xa_main", [{}], 1000, None, sym("done"), "42", acc_10)
    m11 = "(air-module m11\n                 (func thrower ((x val) (y val)) -> (val)\n                   (block entry ((x val) (y val))\n                     (h.arena.enter)\n                     (= p (h.cons x y))\n                     (h.catch-ret x y p)))\n                 (func mid ((a val) (b val)) -> (val val val)\n                   (block entry ((a val) (b val))\n                     (= r (call thrower a b))\n                     (ret r r r)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= a (h.const 10)) (= b (h.const 20))\n                     (h.catch.enter (blk caught))\n                     (= (r1 r2 r3) (call mid a b))\n                     (h.catch.exit)\n                     (ret r1 r2 r3))\n                   (block caught ((v0 val) (v1 val) (vp val))\n                     (= hd (h.car vp))\n                     (= tl (h.cdr vp))\n                     (= s (h.add hd tl))\n                     (ret v0 v1 s))))"
    acc_12 = xaire_st_check("11.catch_ret_mv_unwind", m11, "xa_main", None, 1000, None, sym("done"), "(values 10 20 30)", acc_11)
    m12 = "(air-module m12\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (h.arena.enter)\n                     (= a (h.const 11)) (= b (h.const 22))\n                     (= p (h.cons a b))\n                     (= p2 (h.arena.exit p))\n                     (= x (h.car p2))\n                     (= y (h.cdr p2))\n                     (= s (h.add x y))\n                     (ret s))))"
    acc_13 = xaire_st_check("12.arena_evac_ok", m12, "xa_main", None, 1000, None, sym("done"), "33", acc_12)
    m12b = "(air-module m12b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 11)) (= b (h.const 22))\n                      (= dead (h.cons a b))\n                      (= keep (h.const 7))\n                      (= _k (h.arena.exit keep))\n                      (= boom (h.car dead))\n                      (ret boom))))"
    acc_14 = xaire_st_check("13.arena_uaf_trap", m12b, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_13)
    m14 = "(air-module m14\n                 (func xa_main () -> (val val)\n                   (block entry ()\n                     (= a (h.const 1)) (= b (h.const 2))\n                     (jump swapped b a))\n                   (block swapped ((x val) (y val))\n                     (ret x y))))"
    acc_15 = xaire_st_check("14.block_param_swap", m14, "xa_main", None, 1000, None, sym("done"), "(values 2 1)", acc_14)
    m14b = "(air-module m14b\n                  (func xa_main () -> (val)\n                    (block entry () (jump loop))\n                    (block loop () (h.fuel) (jump loop))))"
    acc_16 = xaire_st_check("15.fuel_trap", m14b, "xa_main", None, 200, None, sym("trap"), "fuel", acc_15)
    m16 = "(air-module m16\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 24) (i 2056)))\n                     (l.store i64 p (i 8) (i 111))\n                     (l.store i64 p (i 16) (i 222))\n                     (= (v val) (l.tag p (i 1)))\n                     (= (c0 i64) (l.load i64 v (i 7)))\n                     (= (c1 i64) (l.load i64 v (i 15)))\n                     (= (hdr i64) (l.load i64 v (i -1)))\n                     (ret c0 c1 hdr))))"
    acc_17 = xaire_st_check("16.airl_tag_folded_mem", m16, "xa_main", None, 1000, None, sym("done"), "(values 111 222 2056)", acc_16)
    m17 = "(air-module m17\n                 (func xa_main () -> (i64 b1 i64 b1 i64 b1)\n                   (block entry ()\n                     (= ((s1 i64) (ov1 b1)) (l.add.ovf (i 9223372036854775807) (i 1)))\n                     (= ((p1 i64) (ov2 b1)) (l.mul.ovf (i 4294967296) (i 4294967296)))\n                     (= ((d1 i64) (bw b1)) (l.sub.c (i 1) (i 2)))\n                     (ret s1 ov1 p1 ov2 d1 bw))))"
    acc_18 = xaire_st_check("17.airl_ovf_carry", m17, "xa_main", None, 1000, None, sym("done"), "(values -9223372036854775808 t 0 t -1 t)", acc_17)
    m18 = "(air-module m18\n                 (func xa_main () -> (i64 i64 val val val val)\n                   (block entry ()\n                     (= (q i64) (l.sdiv (i -9223372036854775808) (i -1)))\n                     (= (r i64) (l.srem (i -9223372036854775808) (i -1)))\n                     (= lo (l.fix.word q) (facts fix))\n                     (= hi (l.fix.word (i 9223372036854775807)) (facts fix))\n                     (= neg (l.fix.word (i -7)) (facts fix))\n                     (= small (l.fix.word (i 15)) (facts fix))\n                     (ret q r lo hi neg small))))"
    acc_19 = xaire_st_check("18.airl_sdiv_min_neg1", m18, "xa_main", None, 1000, True, sym("done"), "(values -9223372036854775808 0 -1152921504606846976 1152921504606846975 -1 1)", acc_18)
    m18b = "(air-module m18b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (q i64) (l.sdiv (i 7) (i 0)))\n                      (ret q))))"
    acc_20 = xaire_st_check("19.airl_sdiv_div0", m18b, "xa_main", None, 1000, None, sym("trap"), "div0", acc_19)
    m20 = "(air-module m20\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (z1 i64) (l.clz (i 0)))\n                     (= (z2 i64) (l.ctz (i 0)))\n                     (= (rr i64) (l.rotr32 (i 1) (i 1)))\n                     (= (pc i64) (l.popcnt (i 255)))\n                     (ret z1 z2 rr pc))))"
    acc_21 = xaire_st_check("20.airl_clz_ctz_rotr32", m20, "xa_main", None, 1000, None, sym("done"), "(values 64 64 2147483648 8)", acc_20)
    m21 = "(air-module m21\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (i1 i64) (l.cvt.i64.f64 (f nan)))\n                     (= (i2 i64) (l.cvt.i64.f64 (f 1e30)))\n                     (= (a f64) (l.fadd (f 1.0) (f #x3cb0000000000000)))\n                     (= (b f64) (l.fsub (f 1.0) (f #x3cb0000000000000)))\n                     (= (fm f64) (l.fma a b (f -1.0)))\n                     (= (fb i64) (l.bitcast i64 fm))\n                     (ret i1 i2 fb))))"
    acc_22 = xaire_st_check("21.airl_f64_sentinel_fma", m21, "xa_main", None, 1000, None, sym("done"), "(values -9223372036854775808 -9223372036854775808 -5084563979301289984)", acc_21)
    m22 = "(air-module m22\n                 (func xa_main () -> (i64 b1 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i64 p (i 8) (i 10))\n                     (= ((old1 i64) (ok1 b1)) (l.cas i64 p (i 8) (i 10) (i 25)) (ord acqrel))\n                     (= (old2 i64) (l.xadd i64 p (i 8) (i 5)) (ord acqrel))\n                     (= (fin i64) (l.load.acq i64 p (i 8)) (ord acq))\n                     (ret old1 ok1 old2 fin))))"
    acc_23 = xaire_st_check("22.airl_atomics", m22, "xa_main", None, 1000, None, sym("done"), "(values 10 t 25 30)", acc_22)
    m22b = "(air-module m22b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 8)))\n                      (= (r i64) (l.xadd i64 p (i 3) (i 1)) (ord acqrel))\n                      (ret r))))"
    acc_24 = xaire_st_check("23.airl_atomic_misaligned", m22b, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_23)
    m24 = "(air-module m24\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (va (v f64 4)) (v.broadcast (type (v f64 4)) (f 2.0)))\n                     (= (vb (v f64 4)) (v.broadcast (type (v f64 4)) (f 3.0)))\n                     (= (vc (v f64 4)) (v.broadcast (type (v f64 4)) (f 1.5)))\n                     (= (vd (v f64 4)) (v.fma va vb vc))\n                     (= (sum f64) (v.reduce add vd))\n                     (= (res i64) (l.cvt.i64.f64 sum))\n                     (ret res))))"
    acc_25 = xaire_st_check("24.airl_simd_vfma_reduce", m24, "xa_main", None, 1000, None, sym("done"), "30", acc_24)
    m25 = "(air-module m25\n                 (func xa_main ((xs val (kind pair)) (n val (fix (range 1 10) nonzero))) -> (val)\n                   (block entry ((xs val (kind pair)) (n val (fix (range 1 10) nonzero)))\n                     (= p (h.refine xs (tag 1)))\n                     (= hd (h.car p))\n                     (= s (h.add hd n))\n                     (ret s))))"
    acc_26 = xaire_st_check("25.check_facts_pass", m25, "xa_main", [cons(32, None), 10], 1000, True, sym("done"), "42", acc_25)
    m25b = "(air-module m25b\n                  (func xa_main ((xs val)) -> (val)\n                    (block entry ((xs val))\n                      (= p (h.refine xs (kind pair)))\n                      (ret p))))"
    acc_27 = xaire_st_check("26.check_facts_bad_kind", m25b, "xa_main", [99], 1000, True, sym("fact-fail"), "", acc_26)
    m25c = "(air-module m25c\n                  (func xa_main ((n val nonzero)) -> (val)\n                    (block entry ((n val nonzero)) (ret n))))"
    acc_28 = xaire_st_check("27.check_facts_bad_nonzero", m25c, "xa_main", [0], 1000, True, sym("fact-fail"), "", acc_27)
    m25d = "(air-module m25d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 15) (facts (range 0 10)))\n                      (ret x))))"
    acc_29 = xaire_st_check("28.check_facts_bad_range", m25d, "xa_main", None, 1000, True, sym("fact-fail"), "", acc_28)
    m26 = "(air-module m26\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3))\n                     (= v (h.vec.new c1 c2 c3))\n                     (= n (h.vec.len v) (facts (len-of v)))\n                     (ret n))))"
    acc_30 = xaire_st_check("29.check_facts_len_of", m26, "xa_main", None, 1000, True, sym("done"), "3", acc_29)
    m30 = "(air-module m30\n                 (func xa_main () -> (i64 val)\n                   (block entry ()\n                     (= k (h.const (sym beta)))\n                     (h.case k ((alpha (b_a)) (beta (b_b))) (default (b_def))))\n                   (block b_a () (= r0 (h.const 1)) (ret (i 0) r0))\n                   (block b_b ()\n                     (= f1 (h.f64.box (f 3.5)))\n                     (= (f2 f64) (h.f64.unbox f1))\n                     (= (f7 f64) (l.fmul f2 (f 2.0)))\n                     (= (i2 i64) (l.cvt.i64.f64 f7))\n                     (= st (h.struct.new raw-i64-struct i2 (i 35)))\n                     (= (v1 i64) (h.struct.get raw-i64-struct st (i 0)))\n                     (= (v2 i64) (h.struct.get raw-i64-struct st (i 1)))\n                     (= (sum i64) (l.add v1 v2))\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                     (= xs1 (h.cons c2 cnil))\n                     (= xs (h.cons c1 xs1))\n                     (= rev (h.rev.reuse xs))\n                     (= h2 (h.car rev))\n                     (= c40 (h.const 40))\n                     (= res (h.add c40 h2))\n                     (ret sum res))\n                   (block b_def () (= r9 (h.const 0)) (ret (i 0) r9))))"
    acc_31 = xaire_st_check("30.hcase_struct_f64_rev", m30, "xa_main", None, 1000, None, sym("done"), "(values 42 42)", acc_30)
    m31 = "(air-module m31\n                 (func thrower ((x val)) -> (val)\n                   (block entry ((x val))\n                     (h.catch-ret x)))\n                 (func mid ((x val)) -> (val val val)\n                   (block entry ((x val))\n                     (h.catch.enter (blk caught))\n                     (= z (call thrower x))\n                     (h.catch.exit)\n                     (ret z z z))\n                   (block caught ((a val) (b val) (c val))\n                     (ret a b c)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= v (h.const 42))\n                     (= (r1 r2 r3) (call mid v))\n                     (ret r1 r2 r3))))"
    acc_32 = xaire_st_check("31.catch_ret_nonroot_mv_pad", m31, "xa_main", None, 1000, None, sym("done"), "(values 42 nil nil)", acc_31)
    m31b = "(air-module m31b\n                  (func thrower () -> (val)\n                    (block entry ()\n                      (= a (h.const 1)) (= b (h.const 2)) (= c (h.const 3))\n                      (h.catch-ret a b c)))\n                  (func xa_main () -> (val val)\n                    (block entry ()\n                      (= ex (h.const 99))\n                      (h.catch.enter (blk caught ex))\n                      (= _r (call thrower))\n                      (h.catch.exit)\n                      (ret ex ex))\n                    (block caught ((k val) (v0 val))\n                      (ret k v0))))"
    acc_33 = xaire_st_check("31b.catch_ret_extra_trunc", m31b, "xa_main", None, 1000, None, sym("done"), "(values 99 1)", acc_32)
    m32 = "(air-module m32\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (a f64) (l.fadd (f 1.25) (f 0.0)))\n                     (= (b f64) (l.fadd (f #x3ff0000000000002) (f 0.0)))\n                     (= (f_neg f64) (l.fma a b (f #xb370000000000000)))\n                     (= (b_neg i64) (l.bitcast i64 f_neg))\n                     (= (sub32 i32) (l.bitcast i32 (f #x3800000000000000)))\n                     (= (sub64 i64) (l.zext i64 sub32))\n                     (= (c32 f64) (l.fsub (f #x3e70000000000000) (f #x3ca0000000000000)))\n                     (= (r32 f32) (l.fma (f #x3ff0000020000000) (f 1.0) c32))\n                     (= (rb32 i32) (l.bitcast i32 r32))\n                     (= (rb64 i64) (l.zext i64 rb32))\n                     (= (vf (v f32 2)) (v.broadcast (type (v f32 2)) (f #x3ff0000020000000)))\n                     (= (vone (v f32 2)) (v.broadcast (type (v f32 2)) (f 1.0)))\n                     (= (vc32 (v f32 2)) (v.broadcast (type (v f32 2)) c32))\n                     (= (vsum_v (v f32 2)) (v.fma vf vone vc32))\n                     (= (vsum f32) (v.reduce add vsum_v))\n                     (= (vsb i32) (l.bitcast i32 vsum))\n                     (= (vs64 i64) (l.zext i64 vsb))\n                     (ret b_neg sub64 rb64 vs64))))"
    acc_34 = xaire_st_check("32.fma_sticky_f32subnorm_directf32", m32, "xa_main", None, 1000, None, sym("done"), "(values 4608308318706860034 4194304 1065353217 1073741826)", acc_33)
    m33 = "(air-module m33\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (va (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vb (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vc (v f64 2)) (v.cmpeq va vb))\n                     (= (m64 i64) (v.movemask vc))\n                     (= (fa (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fb (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fc (v f32 4)) (v.cmpeq fa fb))\n                     (= (m32 i64) (v.movemask (type (v f32 4)) fc))\n                     (= (rmin f64) (v.reduce (sym min) (type (v f64 2)) va))\n                     (= (ri i64) (l.cvt.i64.f64 rmin))\n                     (ret m64 m32 ri))))"
    acc_35 = xaire_st_check("33.simd_float_cmpeq_movemask", m33, "xa_main", None, 1000, None, sym("done"), "(values 3 15 2)", acc_34)
    m33a = "(air-module m33a\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 34359738363))\n                      (l.store i64 p (i 8) (i 47244640265))\n                      (= (a (v i32 4)) (v.load (type (v i32 4)) p (i 0)))\n                      (= (b (v i32 4)) (v.broadcast (type (v i32 4)) (i 16)))\n                      (= (o (v i32 4)) (v.or a b))\n                      (= (o0 i32) (v.extract (type i32) o (i 0)))\n                      (= (o1 i32) (v.extract (type i32) o (i 1)))\n                      (= (w (v i64 2)) (v.widen (type (v i64 2)) o))\n                      (= (w0 i64) (v.extract (type i64) w (i 0)))\n                      (= (fv (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                      (= (fw (v f64 2)) (v.widen (type (v f64 2)) fv))\n                      (= (fr f64) (v.reduce add fw))\n                      (= (fri i64) (l.cvt.i64.f64 fr))\n                      (v.zeroupper)\n                      (= (o0w i64) (l.sext i64 o0))\n                      (= (o1w i64) (l.sext i64 o1))\n                      (ret o0w o1w w0 fri))))"
    acc_36 = xaire_st_check("33a.simd_or_widen_extract", m33a, "xa_main", None, 1000, None, sym("done"), "(values -5 23 -5 3)", acc_35)
    m33b = "(air-module m33b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 10))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (v (v i64 2)) (v.load (type (v i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
    acc_37 = xaire_st_check("33b.vreduce_upper_min", m33b, "xa_main", None, 1000, None, sym("done"), "3", acc_36)
    m33c = "(air-module m33c\n                  (func xa_main () -> (f64)\n                    (block entry ()\n                      (= (vf (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
    acc_38 = xaire_st_check("33c.vreduce_float_and_trap", m33c, "xa_main", None, 1000, None, sym("trap"), "type", acc_37)
    m33d = "(air-module m33d\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
    acc_39 = xaire_st_check("33d.vreduce_bogus_op_trap", m33d, "xa_main", None, 1000, None, sym("trap"), "type", acc_38)
    m33e = "(air-module m33e\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
    acc_40 = xaire_st_check("33e.vmovemask_extra_arg_trap", m33e, "xa_main", None, 1000, None, sym("trap"), "arity", acc_39)
    m33f = "(air-module m33f\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask (type (v i32 4)) v))\n                      (ret m))))"
    acc_41 = xaire_st_check("33f.vmovemask_bad_mty_trap", m33f, "xa_main", None, 1000, None, sym("trap"), "type", acc_40)
    m33g = "(air-module m33g\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym min) (type (v i32 4)) v))\n                      (ret r))))"
    acc_42 = xaire_st_check("33g.vreduce_bad_mty_trap", m33g, "xa_main", None, 1000, None, sym("trap"), "type", acc_41)
    m34a = "(air-module m34a (func xa_main () -> (val) (block entry () (h.fuel -1) (= r (h.const 0)) (ret r))))"
    acc_43 = xaire_st_check("34a.hfuel_neg_bounds", m34a, "xa_main", None, 100, None, sym("trap"), "bounds", acc_42)
    m34b = "(air-module m34b (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc.fill (i 8000) (i 8) (i 0))) (= r (h.const 1)) (ret r))))"
    acc_44 = xaire_st_check("34b.alloc_fill_fuel", m34b, "xa_main", None, 50, None, sym("trap"), "fuel", acc_43)
    m34c = "(air-module m34c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memset p (i 0) (i 1000)) (= r (h.const 1)) (ret r))))"
    acc_45 = xaire_st_check("34c.memset_fuel", m34c, "xa_main", None, 50, None, sym("trap"), "fuel", acc_44)
    m34d = "(air-module m34d (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memcpy p p (i 1000)) (= r (h.const 1)) (ret r))))"
    acc_46 = xaire_st_check("34d.memcpy_fuel", m34d, "xa_main", None, 50, None, sym("trap"), "fuel", acc_45)
    m35a = "(air-module m35a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= x (h.cons c1 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= w1 (h.cons x c2))\n                      (= w2 (h.cons x c2))\n                      (= (eq? b1) (h.equal w1 w2))\n                      (ret eq?))))"
    acc_47 = xaire_st_check("35a.nested_dead_hequal", m35a, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_46)
    m35b = "(air-module m35b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= tl (h.cons c2 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= lst (h.cons c1 tl))\n                      (= r (h.rev.reuse lst))\n                      (ret r))))"
    acc_48 = xaire_st_check("35b.nested_dead_rev_reuse", m35b, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_47)
    m35c = "(air-module m35c\n                  (func f ((a val) (b val)) -> (val) (block entry ((a val) (b val)) (= s (h.add a b)) (ret s)))\n                  (func xa_main () -> (b1 b1)\n                    (block entry ()\n                      (= c1k (h.const 1))\n                      (= c1 (h.clo.new f c1k))\n                      (= c2 (h.clo.new f c1k))\n                      (= (same b1) (h.equal c1 c1))\n                      (= (diff b1) (h.equal c1 c2))\n                      (ret same diff))))"
    acc_49 = xaire_st_check("35c.closure_hequal_eq", m35c, "xa_main", None, 1000, None, sym("done"), "(values t nil)", acc_48)
    m36a = "(air-module m36a (func xa_main () -> (i64) (block entry () (= (x i64) (l.add (i 1) (i 2))) (= r (h.refine x (tag 1))) (ret r))))"
    acc_50 = xaire_st_check("36a.facts_raw_not_tag1", m36a, "xa_main", None, 1000, True, sym("fact-fail"), "", acc_49)
    m36b = "(air-module m36b (func xa_main () -> (val) (block entry () (= s (h.struct.new raw-i64-struct (i 1))) (= r (h.refine s (kind raw-f64-struct))) (ret r))))"
    acc_51 = xaire_st_check("36b.facts_struct_kind", m36b, "xa_main", None, 1000, True, sym("fact-fail"), "", acc_50)
    m36c = "(air-module m36c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 24) (i 0))) (= (v val) (l.tag p (i 1))) (= r (h.refine v (kind pair))) (ret r))))"
    acc_52 = xaire_st_check("36c.facts_uninit_href", m36c, "xa_main", None, 1000, True, sym("fact-fail"), "", acc_51)
    m36d = "(air-module m36d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2))\n                      (= v0 (h.vec.new c1 c2))\n                      (= n0 (h.const 2))\n                      (jump lp n0 v0))\n                    (block lp ((n val (len-of v)) (v val))\n                      (= k2 (h.const 2))\n                      (= (c b1) (h.fx.eq n k2))\n                      (br c step done))\n                    (block step ()\n                      (= c9 (h.const 9))\n                      (= v1 (h.vec.new c9))\n                      (= n1 (h.const 1))\n                      (jump lp n1 v1))\n                    (block done () (ret n))))"
    acc_53 = xaire_st_check("36d.facts_backedge_len_of", m36d, "xa_main", None, 1000, True, sym("done"), "1", acc_52)
    m36e = "(air-module m36e (func xa_main () -> (val) (block entry () (= c1 (h.const 1)) (= (b b1) (h.eq c1 c1)) (= r (h.refine b (range 0 10))) (ret r))))"
    acc_54 = xaire_st_check("36e.facts_reject_b1_range", m36e, "xa_main", None, 1000, True, sym("fact-fail"), "", acc_53)
    m36f = "(air-module m36f\n                  (func xa_main () -> (i64 b1)\n                    (block entry ()\n                      (= ((s i64) (ov b1)) (l.add.ovf (i 5) (i 6)) (facts (range 0 100)))\n                      (ret s ov))))"
    acc_55 = xaire_st_check("36f.facts_dst0_only_ovf", m36f, "xa_main", None, 1000, True, sym("done"), "(values 11 nil)", acc_54)
    acc_56 = xaire_st_check("37a.parse_dangling_quote", "(air-module m '", "xa_main", None, 100, None, sym("trap"), "parse", acc_55)
    acc_57 = xaire_st_check("37b.parse_bad_float", "(air-module m (func xa_main () -> (f64) (block entry () (ret (f \"not_a_float\")))))", "xa_main", None, 100, None, sym("trap"), "parse", acc_56)
    m37c = "(air-module m37c (func xa_main () -> (i32) (block entry () (= (r i32) (l.sdiv (i 7) (i 4294967296))) (ret r))))"
    acc_58 = xaire_st_check("37c.sdiv_i32_wrap_div0", m37c, "xa_main", None, 1000, None, sym("trap"), "div0", acc_57)
    m38 = "(air-module m38\n                 (func xa_main () -> (i32 b1 val i64 val)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i32 p (i 8) (i 5))\n                     (= ((old i32) (ok b1)) (l.cas i32 p (i 8) (i 4294967301) (i 99)))\n                     (= (p1 ptr) (l.alloc (i 16) (i 8)))\n                     (= s_ok (h.const (str \"ok\")))\n                     (l.store val p1 (i 8) s_ok)\n                     (= (p2 ptr) (l.alloc (i 16) (i 8)))\n                     (l.memcpy p2 p1 (i 16))\n                     (= copied (l.load val p2 (i 8)))\n                     (= ct (h.const t))\n                     (= (tw i64) (l.bitcast i64 ct))\n                     (= tv (l.bitcast val (i 19)))\n                     (ret old ok copied tw tv))))"
    acc_59 = xaire_st_check("38.cas_memcpy_wval_t_tag3", m38, "xa_main", None, 1000, None, sym("done"), "(values 5 t \"ok\" 19 t)", acc_58)
    m39a = "(air-module m39a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (= c123 (h.const 123))\n                      (l.store val p (i 8) c123)\n                      (= (v val) (l.tag p (i 1)))\n                      (= v2 (h.arena.exit v))\n                      (= out (l.load val v2 (i 7)))\n                      (ret out))))"
    acc_60 = xaire_st_check("39a.arena_evac_href", m39a, "xa_main", None, 1000, None, sym("done"), "123", acc_59)
    m39b = "(air-module m39b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 8) (i 123))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= (boom i64) (l.load i64 p (i 8)))\n                      (ret boom))))"
    acc_61 = xaire_st_check("39b.arena_interior_uaf", m39b, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_60)
    m39c = "(air-module m39c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 1152921504606846976))\n                      (= big (h.mul a a))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= c1 (h.const 1))\n                      (= boom (h.add big c1))\n                      (ret boom))))"
    acc_62 = xaire_st_check("39c.arena_bigint_uaf", m39c, "xa_main", None, 1000, None, sym("trap"), "arena-use-after-free", acc_61)
    m40 = "(air-module m40\n                 (data dstr string \"frozen\")\n                 (func xa_main ((m val)) -> (val b1 b1 b1 val b1 b1 val)\n                   (block entry ((m val))\n                     (= knil (h.const nil))\n                     (h.case knil ((nil bnil)) (default bdef)))\n                   (block bdef ()\n                     (= z0 (h.const 0))\n                     (= b0 (l.eq (i 0) (i 1)))\n                     (ret z0 b0 b0 b0 z0 b0 b0 z0))\n                   (block bnil ()\n                     (= big1 (h.const 1152921504606846976))\n                     (= big2 (h.const 1152921504606846976))\n                     (= (neq b1) (h.num.eq big1 big2))\n                     (= c3 (h.const 3)) (= c5 (h.const 5))\n                     (= (flt b1) (h.fx.lt c3 c5))\n                     (= c7 (h.const 7))\n                     (= (isf b1) (h.is fix c7))\n                     (= c55 (h.const 55))\n                     (= m1 (call.rt rt_b_put m (sym k) c55))\n                     (= mv (h.map.get m1 (sym k)))\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (= (pi i64) (l.bitcast i64 p))\n                     (= (p_ok b1) (l.gt pi (i 0)))\n                     (= s1 (h.const (data dstr)))\n                     (= s2 (h.const (data dstr)))\n                     (= (deq b1) (h.eq s1 s2))\n                     (= stv (h.struct.new raw-i64-struct (i 7)))\n                     (ret mv neq flt isf m1 p_ok deq stv))))"
    acc_63 = xaire_st_check("40.hcase_nil_newops_rtbput_fmt", m40, "xa_main", [{}], 1000, None, sym("done"), "(values 55 t t t #{k:55} t t #<struct raw-i64-struct 7>)", acc_62)
    m40b = "(air-module m40b\n                  (func helper () -> (val) (block entry () (= r1 (h.const 1)) (ret r1)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (tailcall helper))\n                    (block h () (= r2 (h.const 2)) (ret r2))))"
    acc_64 = xaire_st_check("40b.tailcall_inside_catch_trap", m40b, "xa_main", None, 1000, None, sym("trap"), "user", acc_63)
    m41 = "(air-module m41\n                 (func vec ((x val)) -> (val) (block entry ((x val)) (= r (h.add x x)) (ret r)))\n                 (func xa_main () -> (val val b1 b1 b1 b1 val val i64 i64 val val b1 val)\n                   (block entry ()\n                     (= cnil (h.const nil))\n                     (= nc (h.car cnil))\n                     (= nd (h.cdr cnil))\n                     (= sa (h.const (sym a)))\n                     (= sb (h.const (sym b)))\n                     (= (wa i64) (l.val.bits sa))\n                     (= (wb i64) (l.val.bits sb))\n                     (= (sym-diff b1) (l.ne wa wb))\n                     (= (sym-same b1) (l.eq wa wa))\n                     (= (lnil b1) (h.is list cnil))\n                     (= c1 (h.const 1))\n                     (= p (h.cons c1 cnil))\n                     (= (lpair b1) (h.is list p))\n                     (= hd (l.load val p (i 7)))\n                     (= tl (l.load val p (i 15)))\n                     (= v (call.rt rt_b_vec c1 c1))\n                     (= (vh i64) (l.load i64 v (i -5)))\n                     (= (vh_k i64) (l.and vh (i 248)))\n                     (= fv (h.f64.box (f 1.5)))\n                     (= (fh i64) (l.load i64 fv (i -5)))\n                     (= (fh_k i64) (l.and fh (i 248)))\n                     (= fnp (call.rt rt_b_numberp fv))\n                     (= inp (call.rt rt_b_numberp c1))\n                     (= (fnum b1) (h.is number fv))\n                     (= bclo (h.clo.new __xa_b_vec))\n                     (= bv (call.clo bclo c1 c1))\n                     (ret nc nd sym-diff sym-same lnil lpair hd tl vh_k fh_k fnp inp fnum bv))))"
    acc_65 = xaire_st_check("41.m2_neon_eval_fixes", m41, "xa_main", None, 1000, None, sym("done"), "(values nil nil t t t t 1 nil 104 216 nil t t #(1 1))", acc_64)
    m41b = "(air-module m41b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c42 (h.const 42))\n                      (= r (h.car c42))\n                      (ret r))))"
    acc_66 = xaire_st_check("41b.hcar_int_trap", m41b, "xa_main", None, 1000, None, sym("trap"), "type", acc_65)
    m42 = "(air-module m42\n                 (func add_caps ((x val)) -> (val)\n                   (block entry ((x val))\n                     (= sc (l.clo.self))\n                     (= c0 (l.load val sc (i 36)))\n                     (= c1 (l.load val sc (i 44)))\n                     (= s0 (h.add c0 c1))\n                     (= s1 (h.add s0 x))\n                     (ret s1)))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= a (h.const 10))\n                     (= b (h.const 20))\n                     (= x (h.const 12))\n                     (= clo (h.clo.new add_caps a b))\n                     (= r (call.clo clo x))\n                     (ret r))))"
    acc_67 = xaire_st_check("42.l_clo_self", m42, "xa_main", None, 1000, None, sym("done"), "42", acc_66)
    m43 = "(air-module m43\n                 (attrs privileged)\n                 (data d_bytes bytes \"abc\")\n                 (data d_raw raw (1 2 3))\n                 (func xa_main () -> (val val val i64 b1 b1 b1 b1 b1 i64)\n                   (block entry ()\n                     (= (hp0 i64) (l.hp.get))\n                     (= (hl0 i64) (l.hl.get))\n                     (= (fp0 i64) (l.fp.get))\n                     (= (fp_ok b1) (l.ne fp0 (i 0)))\n                     (= (sa1 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa2 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa3 i64) (l.sym.addr (sym rt_other)))\n                     (= (sa_eq b1) (l.eq sa1 sa2))\n                     (= (sa_ne b1) (l.ne sa1 sa3))\n                     (= (p0 ptr) (l.i64.to.ptr hp0))\n                     (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                     (= (p2 ptr) (l.ptr.add p0 (i 16)))\n                     (= (i1 i64) (l.ptr.to.i64 p1))\n                     (= (delta i64) (l.sub i1 hp0))\n                     (l.store i64 p0 (i 0) (i 6152))\n                     (= c10 (h.const 10))\n                     (= c20 (h.const 20))\n                     (l.store val p1 (i 0) c10)\n                     (l.store val p2 (i 0) c20)\n                     (= (nhp i64) (l.add hp0 (i 24)))\n                     (l.hp.set nhp)\n                     (= (hp1 i64) (l.hp.get))\n                     (= (hp_ok b1) (l.eq hp1 nhp))\n                     (= (nhl i64) (l.add hl0 (i 4096)))\n                     (l.hl.set nhl)\n                     (= (hl1 i64) (l.hl.get))\n                     (= (hl_ok b1) (l.eq hl1 nhl))\n                     (= (tagw i64) (l.add hp0 (i 1)))\n                     (= (pv val) (l.val.from.i64 tagw))\n                     (= (v7 val) (l.val.from.i64 (i 56)))\n                     (= (vnil val) (l.val.from.i64 (i 7)))\n                     (l.tc.store i64 (sym gc-minor-cnt) (i 42))\n                     (= (mc i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                     (ret pv v7 vnil delta fp_ok hp_ok sa_eq sa_ne hl_ok mc))))"
    acc_68 = xaire_st_check("43.m4a_priv_ops_and_tc", m43, "xa_main", None, 1000, None, sym("done"), "(values (10 . 20) 7 nil 8 t t t t t 42)", acc_67)
    m44 = "(air-module m44\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= (v val) (l.tc.load extra-args (i -1)))\n                     (ret v))))"
    acc_69 = xaire_st_check("44.tc_oob_trap", m44, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_68)
    m45 = "(air-module m45\n                 (data db bytes (65 66 67))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= b (h.const (data db)))\n                     (ret b))))"
    acc_70 = xaire_st_check("45.data_bytes_list", m45, "xa_main", None, 1000, None, sym("done"), "\"ABC\"", acc_69)
    m46 = "(air-module m46\n                 (data dr raw (10 20 30 40))\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (b0 i8) (l.load i8 (data dr) (i 0)))\n                     (= (b2 i8) (l.load i8 (data dr) (i 2)))\n                     (= (w0 i64) (l.zext i64 b0))\n                     (= (w2 i64) (l.zext i64 b2))\n                     (= (s i64) (l.add w0 w2))\n                     (ret s))))"
    acc_71 = xaire_st_check("46.data_raw_bytes", m46, "xa_main", None, 1000, None, sym("done"), "40", acc_70)
    m47 = "(air-module m47\n                 (attrs privileged)\n                 (func xa_main () -> (i64 i64 i64 i64 b1)\n                   (attrs (effects read write sync) (caps))\n                   (block entry ()\n                     (= (buf ptr) (l.alloca (i 24)))\n                     (= (z0 i64) (l.load i64 buf (i 0)))\n                     (= (z1 i64) (l.load i64 buf (i 16)))\n                     (l.store i64 buf (i 0) (i 12345))\n                     (l.store i64 buf (i 8) (i 67890))\n                     (= (v0 i64) (l.load i64 buf (i 0)))\n                     (= (v1 i64) (l.load i64 buf (i 8)))\n                     (= (addr i64) (l.ptr.to.i64 buf))\n                     (= (rem i64) (l.urem addr (i 16)))\n                     (= (aligned b1) (l.eq rem (i 0)))\n                     (l.icache.flush addr (i 32))\n                     (ret z0 z1 v0 v1 aligned))))"
    acc_72 = xaire_st_check("47.m4b_alloca_icache", m47, "xa_main", None, 1000, None, sym("done"), "(values 0 0 12345 67890 t)", acc_71)
    m48 = "(air-module m48\n                 (data s1 string \"abcdefghij\")\n                 (func xa_main () -> (i64 i64 b1)\n                   (block entry ()\n                     (= x (h.const (data s1)))\n                     (= (w0 i64) (l.load i64 x (i 14)))\n                     (= (w1 i64) (l.load i64 x (i 22)))\n                     (= (m1 i64) (l.and w1 (i 65535)))\n                     (= (e b1) (l.eq m1 (i 27241)))\n                     (ret w0 w1 e))))"
    acc_73 = xaire_st_check("48.str_word_load", m48, "xa_main", None, 1000, None, sym("done"), "(values 7523094288207667809 27241 t)", acc_72)
    m48a = "(air-module m48a\n                  (func xa_main () -> (val val val)\n                    (block entry ()\n                      (= s1 (h.const (str \"hi\\n\")))\n                      (= s2 (h.const (str \"\")))\n                      (= s3 (h.const (str \"!\")))\n                      (= r1 (call.rt (sym rt_b_write_stdout) s1))\n                      (= r2 (call.rt (sym rt_b_write_stdout) s2))\n                      (= wclo (h.clo.new __xa_b_write-stdout))\n                      (= r3 (call.clo wclo s3))\n                      (ret r1 r2 r3))))"
    acc_74 = xaire_st_check_io("48a.rt_write_stdout_ok", m48a, "xa_main", None, 1000, None, sym("done"), "(values t t t)", "hi\n!", acc_73)
    m48b = "(air-module m48b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"tail\")))\n                      (tailcall.rt (sym rt_b_write_stdout) s))))"
    acc_75 = xaire_st_check_io("48b.rt_write_stdout_tail", m48b, "xa_main", None, 1000, None, sym("done"), "t", "tail", acc_74)
    m48c = "(air-module m48c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 123))\n                      (= r (call.rt (sym rt_b_write_stdout) x))\n                      (ret r))))"
    acc_76 = xaire_st_check("48c.rt_write_stdout_type_trap", m48c, "xa_main", None, 1000, None, sym("trap"), "type", acc_75)
    m49a = "(air-module m49a\n                  (func xa_main () -> (val val val val val val val val val val val)\n                    (block entry ()\n                      (= s (h.const (str \"AbC\")))\n                      (= i0 (h.const 0)) (= ineg1 (h.const -1)) (= i1 (h.const 1)) (= i2 (h.const 2))\n                      (= c0 (call.rt (sym rt_b_string_ref) s i0))\n                      (= cm1 (call.rt (sym rt_b_string_ref) s ineg1))\n                      (= cc (call.rt (sym rt_b_char_code) c0))\n                      (= sub1 (call.rt (sym rt_b_substring) s i1 ineg1))\n                      (= low (call.rt (sym rt_b_string_downcase) s))\n                      (= numstr (h.const (str \"-42\")))\n                      (= nval (call.rt (sym rt_b_string_to_number) numstr))\n                      (= sym1 (call.rt (sym rt_b_string_to_symbol) low))\n                      (= sym2 (call.rt (sym rt_b_sym) (str \"Hi\")))\n                      (= iv (call.rt (sym rt_b_int) numstr))\n                      (= fv (call.rt (sym rt_b_f64) (str \"1.5\")))\n                      (= cn (h.const nil)) (= p2 (h.cons i2 cn)) (= p1 (h.cons i1 p2))\n                      (= rev (call.rt (sym rt_b_reverse) p1))\n                      (= nth0 (call.rt (sym rt_b_nth) i0 rev))\n                      (ret c0 cm1 cc sub1 low nval sym1 sym2 iv fv nth0))))"
    acc_77 = xaire_st_check("49a.rt_string_ref_and_helpers", m49a, "xa_main", None, 1000, None, sym("done"), "(values \"A\" \"C\" 65 \"b\" \"abc\" -42 abc hi -42 1.5 2)", acc_76)
    m49b = "(air-module m49b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= i3 (h.const 3))\n                      (= r (call.rt (sym rt_b_string_ref) s i3))\n                      (ret r))))"
    acc_78 = xaire_st_check("49b.rt_string_ref_oob_hi", m49b, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_77)
    m49c = "(air-module m49c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= im4 (h.const -4))\n                      (= r (call.rt (sym rt_b_string_ref) s im4))\n                      (ret r))))"
    acc_79 = xaire_st_check("49c.rt_string_ref_oob_lo", m49c, "xa_main", None, 1000, None, sym("trap"), "bounds", acc_78)
    m49d = "(air-module m49d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 99))\n                      (= i0 (h.const 0))\n                      (= r (call.rt (sym rt_b_string_ref) x i0))\n                      (ret r))))"
    acc_80 = xaire_st_check("49d.rt_string_ref_non_str", m49d, "xa_main", None, 1000, None, sym("trap"), "type", acc_79)
    m49e = "(air-module m49e\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= big (h.const 18446744073709551616))\n                      (= r (call.rt (sym rt_b_string_ref) s big))\n                      (ret r))))"
    acc_81 = xaire_st_check("49e.rt_string_ref_bigint_idx", m49e, "xa_main", None, 1000, None, sym("trap"), "type", acc_80)
    m50a = "(air-module m50a\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= m0 (call.rt (sym rt_b_make_map)))\n                      (= ka (h.const (str \"a\"))) (= v1 (h.const 1))\n                      (= kb (h.const (str \"b\"))) (= vnil (h.const nil))\n                      (= kc (h.const (sym c))) (= v0 (h.const 0))\n                      (= kz (h.const (str \"z\")))\n                      (= m1 (h.map.put m0 ka v1))\n                      (= m2 (h.map.put m1 kb vnil))\n                      (= m3 (h.map.put m2 kc v0))\n                      (= h1 (call.rt (sym rt_b_map_has) m3 ka))\n                      (= h2 (call.rt (sym rt_b_map_has) m3 kb))\n                      (= h3 (call.rt (sym rt_b_map_has) m3 kz))\n                      (= h4 (call.rt (sym rt_b_map_has_raw) m3 kb))\n                      (= h5 (call.rt (sym rt_b_map_has_sym_raw) m3 kc))\n                      (= hclo (h.clo.new __xa_b_map-has))\n                      (= h6 (call.clo hclo m3 kb))\n                      (= h7 (call.clo hclo m3 kz))\n                      (ret h1 h2 h3 h4 h5 h6 h7))))"
    acc_82 = xaire_st_check("50a.rt_map_has_present_nil_absent", m50a, "xa_main", None, 1000, None, sym("done"), "(values t t nil t t t nil)", acc_81)
    m50b = "(air-module m50b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= k (h.const (str \"a\")))\n                      (= r (call.rt (sym rt_b_map_has) x k))\n                      (ret r))))"
    acc_83 = xaire_st_check("50b.rt_map_has_type_trap", m50b, "xa_main", None, 1000, None, sym("trap"), "type", acc_82)
    m51a = "(air-module m51a\n                  (func th_ok () -> (val) (block entry () (= a (h.const 1)) (= b (h.const 2)) (= s (h.add a b)) (ret s)))\n                  (func th_div0 () -> (val) (block entry () (= a (h.const 1)) (= z (h.const 0)) (= q (h.div a z)) (ret q)))\n                  (func th_err () -> (val) (block entry () (= m (h.const (str \"boom\"))) (trap (sym user) m)))\n                  (func th_oob () -> (val) (block entry () (= s (h.const (str \"a\"))) (= i5 (h.const 5)) (= r (call.rt (sym rt_b_string_ref) s i5)) (ret r)))\n                  (func th_arity ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func th_tail () -> (val) (block entry () (= c77 (h.const 77)) (ret c77)))\n                  (func xa_main () -> (val val val val val val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok))\n                      (= r1 (call.rt (sym rt_b_xa_try) c1))\n                      (= c2 (h.clo.new th_div0))\n                      (= r2 (call.rt (sym rt_b_xa_try) c2))\n                      (= i0 (h.const 0)) (= t2 (h.vec.ref r2 i0))\n                      (= c3 (h.clo.new th_err))\n                      (= r3 (call.rt (sym rt_b_xa_try) c3))\n                      (= c4 (h.clo.new th_oob))\n                      (= r4 (call.rt (sym rt_b_xa_try) c4))\n                      (= t4 (h.vec.ref r4 i0))\n                      (= c5 (h.clo.new th_arity))\n                      (= r5 (call.rt (sym rt_b_xa_try) c5))\n                      (= t5 (h.vec.ref r5 i0))\n                      (= c6 (h.clo.new th_tail))\n                      (= tclo (h.clo.new __xa_b_xa-try))\n                      (= r6 (call.clo tclo c6))\n                      (ret r1 t2 r3 t4 t5 r6))))"
    acc_84 = xaire_st_check("51a.rt_xa_try_ok_and_traps", m51a, "xa_main", None, 2000, None, sym("done"), "(values #(ok 3) err #(err \"boom\") err err #(ok 77))", acc_83)
    m51b = "(air-module m51b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= r (call.rt (sym rt_b_xa_try) x))\n                      (ret r))))"
    acc_85 = xaire_st_check("51b.rt_xa_try_nonfn_trap", m51b, "xa_main", None, 1000, None, sym("trap"), "type", acc_84)
    m51c = "(air-module m51c\n                  (func th_inner_err () -> (val) (block entry () (= m (h.const (str \"inner\"))) (trap (sym user) m)))\n                  (func th_nested1 () -> (val) (block entry () (= ci (h.clo.new th_inner_err)) (tailcall.rt (sym rt_b_xa_try) ci)))\n                  (func th_ok1 () -> (val) (block entry () (= c1 (h.const 1)) (ret c1)))\n                  (func th_after () -> (val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok1))\n                      (= _r (call.rt (sym rt_b_xa_try) c1))\n                      (= m (h.const (str \"after-inner\")))\n                      (trap (sym user) m)))\n                  (func th_nonfn () -> (val) (block entry () (= x (h.const 42)) (= r (call.rt (sym rt_b_xa_try) x)) (ret r)))\n                  (func th_ret_escape () -> (val) (block entry () (= c99 (h.const 99)) (h.catch-ret c99)))\n                  (func th_inner_catch () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (= c99 (h.const 99))\n                      (h.catch-ret c99))\n                    (block h ((v val)) (ret v)))\n                  (func th_arena_err () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= s (h.const (str \"side\")))\n                      (= _w (call.rt (sym rt_b_write_stdout) s))\n                      (= m (h.const (str \"arena-boom\")))\n                      (trap (sym user) m)))\n                  (func th_bad_rg_helper () -> (val) (block entry () (= s (h.const (str \"not-fix\"))) (ret s)))\n                  (func th_bad_rg () -> (val) (block entry () (tailcall th_bad_rg_helper (attr ret-guard fix))))\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= i0 (h.const 0))\n                      (= cn1 (h.clo.new th_nested1))\n                      (= r1 (call.rt (sym rt_b_xa_try) cn1))\n                      (= ca (h.clo.new th_after))\n                      (= r2 (call.rt (sym rt_b_xa_try) ca))\n                      (= cnf (h.clo.new th_nonfn))\n                      (= r3 (call.rt (sym rt_b_xa_try) cnf))\n                      (= t3 (h.vec.ref r3 i0))\n                      (h.catch.enter (blk ch))\n                      (= cre (h.clo.new th_ret_escape))\n                      (= r4 (call.rt (sym rt_b_xa_try) cre))\n                      (h.catch.exit)\n                      (jump cj r4))\n                    (block ch ((cv val)) (jump cj cv))\n                    (block cj ((cr val))\n                      (= i0b (h.const 0))\n                      (= t4 (h.vec.ref cr i0b))\n                      (= cic (h.clo.new th_inner_catch))\n                      (= r5 (call.rt (sym rt_b_xa_try) cic))\n                      (h.arena.enter)\n                      (= c10 (h.const 10)) (= c20 (h.const 20))\n                      (= outer_p (h.cons c10 c20))\n                      (= cae (h.clo.new th_arena_err))\n                      (= r6 (call.rt (sym rt_b_xa_try) cae))\n                      (= oh (h.car outer_p))\n                      (= _ev (h.arena.exit oh))\n                      (= crg (h.clo.new th_bad_rg))\n                      (= r7 (call.rt (sym rt_b_xa_try) crg))\n                      (= t7 (h.vec.ref r7 i0b))\n                      (ret r1 r2 t3 t4 r5 r6 t7))))"
    acc_86 = xaire_st_check_io("51c.rt_xa_try_nested_barrier_arena_rg", m51c, "xa_main", None, 5000, None, sym("done"), "(values #(ok #(err \"inner\")) #(err \"after-inner\") err err #(ok 99) #(err \"arena-boom\") err)", "side", acc_85)
    m51d = "(air-module m51d\n                  (func spin () -> (val) (block entry () (jump lp)) (block lp () (h.fuel) (jump lp)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= cs (h.clo.new spin))\n                      (= r (call.rt (sym rt_b_xa_try) cs))\n                      (ret r))))"
    acc_87 = xaire_st_check("51d.rt_xa_try_fuel_propagates", m51d, "xa_main", None, 200, None, sym("trap"), "fuel", acc_86)
    m52 = "(air-module m52\n                 (func xa_main () -> (i64 i64 i64 i64 i64)\n                   (block entry ()\n                     (= s (h.const (sym FooBar)))\n                     (= nm (l.load val s (i 5)))\n                     (= (ln i64) (l.load i64 nm (i 6)))\n                     (= (b0 i8) (l.load i8 nm (i 14)))\n                     (= (b0z i64) (l.zext i64 b0))\n                     (= (i5 i64) (l.sub ln (i 1)))\n                     (= (bl i8) (l.loadx i8 nm i5 (i 1) (i 14)))\n                     (= (blz i64) (l.zext i64 bl))\n                     (= tv (h.const t))\n                     (= tnm (l.load val tv (i 5)))\n                     (= (tln i64) (l.load i64 tnm (i 6)))\n                     (= (tb i8) (l.load i8 tnm (i 14)))\n                     (= (tbz i64) (l.zext i64 tb))\n                     (ret ln b0z blz tln tbz))))"
    acc_88 = xaire_st_check("52.sym_name_load", m52, "xa_main", None, 1000, None, sym("done"), "(values 6 102 114 1 116)", acc_87)
    m52b = "(air-module m52b\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (eln i64) (l.load i64 enm (i 6)))\n                      (= (eb0 i8) (l.load i8 enm (i 14)))\n                      (= (eb0z i64) (l.zext i64 eb0))\n                      (= s (h.const (sym ab)))\n                      (= snm (l.load val s (i 5)))\n                      (= (snul i8) (l.load i8 snm (i 16)))\n                      (= (snulz i64) (l.zext i64 snul))\n                      (= (i2 i64) (l.add eln (i 2)))\n                      (= (sxnul i8) (l.loadx i8 snm i2 (i 1) (i 14)))\n                      (= (sxnulz i64) (l.zext i64 sxnul))\n                      (ret eln eb0z snulz sxnulz))))"
    acc_89 = xaire_st_check("52b.empty_sym_name_nul", m52b, "xa_main", None, 1000, None, sym("done"), "(values 0 0 0 0)", acc_88)
    m52c = "(air-module m52c\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (oob i8) (l.load i8 enm (i 15)))\n                      (= (oobz i64) (l.zext i64 oob))\n                      (ret oobz))))"
    acc_90 = xaire_st_check("52c.str_load_past_nul_traps", m52c, "xa_main", None, 1000, None, sym("trap"), "type", acc_89)
    m52d = "(air-module m52d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= (v1 val) (h.const (i 1)))\n                      (= (v2 val) (h.const (i 2)))\n                      (= (vn val) (h.const nil))\n                      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p1 (i 8) v2)\n                      (l.store val p1 (i 16) vn)\n                      (= (c1 val) (l.tag p1 (i 1)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p2 (i 8) v1)\n                      (l.store val p2 (i 16) c1)\n                      (= (c2 val) (l.tag p2 (i 1)))\n                      (= (rev val) (call.rt (sym rt_fbip_reverse) c2))\n                      (ret rev))))"
    acc_91 = xaire_st_check("52d.fbip_reverse_href_pair", m52d, "xa_main", None, 1000, None, sym("done"), "(2 1)", acc_90)
    m53 = "(air-module m53\n                  (func heap_count () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n)))\n                  (func dead_count () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p (i 8) (i 2))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n))))"
    m54 = "(air-module m54\n                  (func check_ok () -> (b1 b1 b1 val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= v0 (h.const 0))\n                      (= vt (h.const t))\n                      (= (b_nil b1) (h.is (kind |nil|) vnil))\n                      (= (b_zero b1) (h.is (kind |nil|) v0))\n                      (= (b_true b1) (h.is (kind |nil|) vt))\n                      (= checked (h.check (kind |nil|) vnil))\n                      (ret b_nil b_zero b_true checked)))\n                  (func check_trap () -> (val)\n                    (block entry ()\n                      (= v42 (h.const 42))\n                      (= bad (h.check (kind |nil|) v42))\n                      (ret bad))))"
    m55 = "(air-module m55\n                  (func f64_href_flagged () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4313)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func f64_href_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func bigint_hrefs () -> (val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 32) (i 8240)))\n                      (l.store i64 p1 (i 8) (i 1))\n                      (l.store i64 p1 (i 16) (i 1))\n                      (l.store i32 p1 (i 24) (i 42))\n                      (= (v1 val) (l.tag p1 (i 6)))\n                      (= (s1 val) (call.rt (sym rt_b_f64_to_str) v1))\n                      (= (p2 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p2 (i 8) (i -1))\n                      (l.store i64 p2 (i 16) (i 2))\n                      (l.store i32 p2 (i 24) (i 4294967295))\n                      (l.store i32 p2 (i 28) (i 1))\n                      (= (v2 val) (l.tag p2 (i 6)))\n                      (= (s2 val) (call.rt (sym rt_b_f64_to_str) v2))\n                      (= (p3 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p3 (i 8) (i 1))\n                      (l.store i64 p3 (i 16) (i 1))\n                      (l.store i32 p3 (i 24) (i 7))\n                      (= (v3 val) (l.tag p3 (i 6)))\n                      (= (s3 val) (call.rt (sym rt_b_f64_to_str) v3))\n                      (ret s1 s2 s3))))"
    m56 = "(air-module m56\n                  (func id ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (= f (h.clo.new id))\n                      (= c1 (h.const 1))\n                      (= vnil (h.const nil))\n                      (= tail (h.cons c1 vnil))\n                      (= lst (h.cons f tail))\n                      (= s1 (call.rt (sym rt_b_str) lst))\n                      (= v (h.vec.new f))\n                      (= s2 (call.rt (sym rt_b_format_sexp) v))\n                      (= (pf ptr) (l.alloc (i 32) (i 8313)))\n                      (= tf (h.const (sym __struct_v2)))\n                      (l.store val pf (i 8) tf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (vf val) (l.tag pf (i 5)))\n                      (= s3 (call.rt (sym rt_b_str) vf))\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= ti (h.const (sym __struct_p2)))\n                      (l.store val pi (i 8) ti)\n                      (l.store i64 pi (i 16) (i 7))\n                      (l.store i64 pi (i 24) (i -9))\n                      (= (vi val) (l.tag pi (i 5)))\n                      (= s4 (call.rt (sym rt_b_format_sexp) vi))\n                      (ret s1 s2 s3 s4))))"
    m57 = "(air-module m57\n                  (func id1 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func id2 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func wrap_h ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= vnil (h.const nil))\n                      (= nx (h.cons cur vnil))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func wrap_l ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (= vnil (h.const nil))\n                      (l.store val p (i 8) cur)\n                      (l.store val p (i 16) vnil)\n                      (= (nx val) (l.tag p (i 1)))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func deep_clo () -> (val val val val val)\n                    (block entry ()\n                      (= f1 (h.clo.new id1))\n                      (= f2 (h.clo.new id2))\n                      (= a200 (call wrap_h (i 200) f1))\n                      (= b200 (call wrap_l (i 200) f2))\n                      (= sa (call.rt (sym rt_b_str) a200))\n                      (= sb (call.rt (sym rt_b_str) b200))\n                      (= eq200 (call.rt (sym rt_b_equal) sa sb))\n                      (= a500 (call wrap_l (i 500) f1))\n                      (= b500 (call wrap_h (i 500) f2))\n                      (= sc (call.rt (sym rt_b_str) a500))\n                      (= sd (call.rt (sym rt_b_str) b500))\n                      (= eq500 (call.rt (sym rt_b_equal) sc sd))\n                      (= len500 (call.rt (sym rt_b_len) sc))\n                      (= c500 (h.const 500))\n                      (= c505 (h.const 505))\n                      (= c1004 (h.const 1004))\n                      (= c1005 (h.const 1005))\n                      (= mid (call.rt (sym rt_b_substring) sc c500 c505))\n                      (= endc (call.rt (sym rt_b_substring) sc c1004 c1005))\n                      (ret eq200 eq500 len500 mid endc)))\n                  (func deep_data_dotted () -> (val val val val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= d500 (call wrap_l (i 500) c7))\n                      (= sdata (call.rt (sym rt_b_str) d500))\n                      (= dlen (call.rt (sym rt_b_len) sdata))\n                      (= c500 (h.const 500))\n                      (= c501 (h.const 501))\n                      (= dmid (call.rt (sym rt_b_substring) sdata c500 c501))\n                      (= f1 (h.clo.new id1))\n                      (= c9 (h.const 9))\n                      (= (pd ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val pd (i 8) f1)\n                      (l.store val pd (i 16) c9)\n                      (= (dp val) (l.tag pd (i 1)))\n                      (= dd500 (call wrap_l (i 500) dp))\n                      (= sdot (call.rt (sym rt_b_format_sexp) dd500))\n                      (= dotlen (call.rt (sym rt_b_len) sdot))\n                      (= c511 (h.const 511))\n                      (= dotmid (call.rt (sym rt_b_substring) sdot c500 c511))\n                      (ret dlen dmid dotlen dotmid)))\n                  (func deep_top_ret () -> (val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= r (call wrap_l (i 200) c7))\n                      (ret r)))\n                  (func deep_dead_uaf () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 1.25))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= w (call wrap_l (i 200) v))\n                      (= s (call.rt (sym rt_b_str) w))\n                      (ret s))))"
    m58 = "(air-module m58\n                  (func big_maps () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p2 (i 8) (i 1000000))\n                      (= (m2 val) (l.tag p2 (i 5)))\n                      (= n1 (call.rt (sym rt_b_map_len) m1))\n                      (= n2 (call.rt (sym rt_b_len) m1))\n                      (= s1 (call.rt (sym rt_b_str) m1))\n                      (= s2 (call.rt (sym rt_b_format_sexp) m2))\n                      (ret n1 n2 s1 s2)))\n                  (func big_map_nested () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= vnil (h.const nil))\n                      (= c1 (h.const 1))\n                      (= lst (h.cons m1 vnil))\n                      (= dot (h.cons c1 m1))\n                      (= v (h.vec.new m1))\n                      (= s_lst (call.rt (sym rt_b_str) lst))\n                      (= s_dot (call.rt (sym rt_b_format_sexp) dot))\n                      (= s_vec (call.rt (sym rt_b_str) v))\n                      (= s_prg (call.rt (sym rt_b_format_program) lst))\n                      (ret s_lst s_dot s_vec s_prg)))\n                  (func big_map_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p1 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= s (call.rt (sym rt_b_str) m1))\n                      (ret s))))"
    m59 = "(air-module m59\n                  (func xa_main () -> (val val val val val val val val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= c10 (h.const 10))\n                      (= c20 (h.const 20))\n                      (= cm1 (h.const -1))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c4 (h.const 4))\n                      (= c305 (h.const 305419896))\n                      (= t1 (h.cons c20 vnil))\n                      (= xs (h.cons c10 t1))\n                      (= iv (call.rt (sym rt_b_i64_vec_from_list) xs))\n                      (= iv_len (call.rt (sym rt_b_len) iv))\n                      (= iv_last (call.rt (sym rt_b_at) iv cm1))\n                      (= s0 (h.const (str \"xabc\")))\n                      (= sl (call.rt (sym rt_b_slice) s0 c1 c4))\n                      (= sl_len (call.rt (sym rt_b_len) sl))\n                      (= sl_last (call.rt (sym rt_b_at) sl cm1))\n                      (= el_last (call.rt (sym rt_b_elt) s0 cm1))\n                      (= b4 (call.rt (sym rt_b_bytes_u32) c305))\n                      (= u32v (call.rt (sym rt_b_bytes_u32_at) b4 c0))\n                      (= w1 (h.const (str \"ab\")))\n                      (= w2 (h.const (str \"cd\")))\n                      (= sep (h.const (str \"-\")))\n                      (= wt (h.cons w2 vnil))\n                      (= ws (h.cons w1 wt))\n                      (= bc (call.rt (sym rt_b_bytes_concat) ws))\n                      (= sj (call.rt (sym rt_b_string_join) ws sep))\n                      (ret iv_len iv_last sl_len sl_last el_last u32v bc sj))))"
    m60 = "(air-module m60\n                  (func thunk_add () -> (val)\n                    (block entry ()\n                      (= sclo (l.clo.self))\n                      (= c0 (l.load val sclo (i 36)))\n                      (= c1 (h.const 10))\n                      (= r (h.fx.add c0 c1))\n                      (ret r)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= x (h.const 32))\n                      (= clo (h.clo.new thunk_add x))\n                      (= f0 (call.rt (sym rt_b_future) clo))\n                      (= f (h.arena.exit f0))\n                      (= fc (h.check (kind future) f))\n                      (= p1 (call.rt (sym rt_b_futurep) fc))\n                      (= p2 (call.rt (sym rt_b_futurep) x))\n                      (= v (call.rt (sym rt_b_force) fc))\n                      (= fs (call.rt (sym rt_b_str) fc))\n                      (ret p1 p2 v fs)))\n                  (func bad_force () -> (val)\n                    (block entry ()\n                      (= x (h.const 7))\n                      (= v (call.rt (sym rt_b_force) x))\n                      (ret v))))"
    m61 = "(air-module m61\n                  (func raw_nan_eq () -> (val val val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6264)))\n                      (= tg (h.const (sym __struct_fp)))\n                      (l.store val p (i 8) tg)\n                      (= (nan f64) (l.fdiv (f 0.0) (f 0.0)))\n                      (l.store f64 p (i 16) nan)\n                      (= (fp val) (l.tag p (i 5)))\n                      (= (eq1 b1) (h.equal fp fp))\n                      (= eq2 (call.rt (sym rt_b_equal) fp fp))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6264)))\n                      (l.store val p2 (i 8) tg)\n                      (l.store f64 p2 (i 16) (f 1.0))\n                      (= (fp2 val) (l.tag p2 (i 5)))\n                      (= eq3 (call.rt (sym rt_b_equal) fp2 fp2))\n                      (= vt (h.const t))\n                      (= vf (h.const nil))\n                      (= b1v (l.select eq1 vt vf))\n                      (ret b1v eq2 eq3)))\n                  (func raw_vec_set () -> (val val val val val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 10))\n                      (l.store i64 pi (i 24) (i 20))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c2 (h.const 2))\n                      (= c99 (h.const 99))\n                      (= c88 (h.const 88))\n                      (= sbad (h.const (str \"hi\")))\n                      (= oth (h.const (sym other)))\n                      (= pt1 (h.vec.set pt c1 c99))\n                      (= pt2 (call.rt (sym rt_b_put) pt c2 c88))\n                      (= pt3 (call.rt (sym rt_b_vec_set) pt c1 sbad))\n                      (= pt4 (call.rt (sym rt_b_vec_set) pt c0 oth))\n                      (= (pf ptr) (l.alloc (i 32) (i 8312)))\n                      (= tgf (h.const (sym __struct_fp)))\n                      (l.store val pf (i 8) tgf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (fp val) (l.tag pf (i 5)))\n                      (= f9 (h.f64.box (f 9.5)))\n                      (= fp1 (call.rt (sym rt_b_vec_set) fp c1 f9))\n                      (= fp2 (call.rt (sym rt_b_put) fp c2 c99))\n                      (ret pt1 pt2 pt3 pt4 fp1 fp2)))\n                  (func href_len_fact () -> (val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 1))\n                      (l.store i64 pi (i 24) (i 2))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= n (h.const 3) (facts (len-of pt)))\n                      (= (pv ptr) (l.alloc (i 32) (i 8296)))\n                      (l.store i64 pv (i 8) (i 2))\n                      (l.store val pv (i 16) tgi)\n                      (l.store val pv (i 24) n)\n                      (= (v val) (l.tag pv (i 5)))\n                      (= nv (h.const 2) (facts (len-of v)))\n                      (ret n nv))))"
    m62 = "(air-module m62\n                  (func nest ((n val)) -> (val)\n                    (block entry ((n val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base () (ret n))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call nest m))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func depth_ok () -> (val)\n                    (block entry () (= n (h.const 64)) (= r (call nest n)) (ret r)))\n                  (func depth_bad () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func thunk10 () -> (val)\n                    (block entry () (= n (h.const 10)) (= r (call nest n)) (ret r)))\n                  (func thunk65 () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func fut_nest ((n val) (th val)) -> (val)\n                    (block entry ((n val) (th val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base ()\n                      (= f (call.rt (sym rt_b_future) th))\n                      (= v (call.rt (sym rt_b_force) f))\n                      (ret v))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call fut_nest m th))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func fut_ok () -> (val)\n                    (block entry ()\n                      (= n (h.const 60))\n                      (= th (h.clo.new thunk10))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func fut_bad () -> (val)\n                    (block entry ()\n                      (= n (h.const 2))\n                      (= th (h.clo.new thunk65))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func map_clo () -> (val val val val)\n                    (block entry ()\n                      (= mc (h.clo.new map))\n                      (= ka (h.const (sym a))) (= kb (h.const (sym b)))\n                      (= v1 (h.const 1)) (= v2 (h.const 2)) (= v3 (h.const 3))\n                      (= m (call.clo mc ka v1 kb v2 ka v3))\n                      (= n (call.rt (sym rt_b_map_len) m))\n                      (= ga (h.map.get m ka))\n                      (= gb (h.map.get m kb))\n                      (= e (call.clo mc))\n                      (= ne (call.rt (sym rt_b_map_len) e))\n                      (ret n ga gb ne)))\n                  (func map_odd_thunk () -> (val)\n                    (block entry () (= mc (h.clo.new map)) (= ka (h.const (sym a))) (= r (call.clo mc ka)) (ret r)))\n                  (func err_thunk () -> (val)\n                    (block entry ()\n                      (= ec (h.clo.new error))\n                      (= s (h.const (str \"bad\")))\n                      (= v2 (h.const 2))\n                      (= y (h.const (sym y)))\n                      (= r (call.clo ec s v2 y))\n                      (ret r)))\n                  (func err0_thunk () -> (val)\n                    (block entry () (= ec (h.clo.new error)) (= r (call.clo ec)) (ret r)))\n                  (func clo_errs () -> (val val val)\n                    (block entry ()\n                      (= t1 (h.clo.new map_odd_thunk))\n                      (= r1 (call.rt (sym rt_b_xa_try) t1))\n                      (= t2 (h.clo.new err_thunk))\n                      (= r2 (call.rt (sym rt_b_xa_try) t2))\n                      (= t3 (h.clo.new err0_thunk))\n                      (= r3 (call.rt (sym rt_b_xa_try) t3))\n                      (ret r1 r2 r3))))"
    exp200 = xaire_repeat_wrap(200, "7")
    __th_1 = acc_91
    __th_2 = xaire_st_check("53a.rt_map_len_href", m53, "heap_count", None, 1000, None, sym("done"), "3", __th_1)
    __th_3 = xaire_st_check("53b.rt_map_len_dead_href", m53, "dead_count", None, 1000, None, sym("trap"), "arena-use-after-free", __th_2)
    __th_4 = xaire_st_check("54a.kind_nil_is_check", m54, "check_ok", None, 1000, None, sym("done"), "(values t nil nil nil)", __th_3)
    __th_5 = xaire_st_check("54b.kind_nil_check_trap", m54, "check_trap", None, 1000, None, sym("trap"), "type", __th_4)
    __th_6 = xaire_st_check("55a.rt_f64_to_str_flagged_href", m55, "f64_href_flagged", None, 1000, None, sym("done"), "\"3.5\"", __th_5)
    __th_7 = xaire_st_check("55b.rt_f64_to_str_dead_href", m55, "f64_href_dead", None, 1000, None, sym("trap"), "arena-use-after-free", __th_6)
    __th_8 = xaire_st_check("55c.rt_f64_to_str_bigint_href", m55, "bigint_hrefs", None, 1000, None, sym("done"), "(values \"42.0\" \"-8589934591.0\" \"7.0\")", __th_7)
    __th_9 = xaire_st_check("56.rt_str_nested_clo_and_raw_structs", m56, "xa_main", None, 1000, None, sym("done"), "(values \"(#<fn> 1)\" \"#(#<fn>)\" \"#(__struct_v2 1.5 2.5)\" \"#(__struct_p2 7 -9)\")", __th_8)
    __th_10 = xaire_st_check("57a.deep_reify_clo_200_500", m57, "deep_clo", None, 100000, None, sym("done"), "(values t t 1005 \"#<fn>\" \")\")", __th_9)
    __th_11 = xaire_st_check("57b.deep_reify_data_and_dotted_500", m57, "deep_data_dotted", None, 100000, None, sym("done"), "(values 1001 \"7\" 1011 \"(#<fn> . 9)\")", __th_10)
    __th_12 = xaire_st_check("57c.deep_reify_top_ret_200", m57, "deep_top_ret", None, 100000, None, sym("done"), exp200, __th_11)
    __th_13 = xaire_st_check("57d.deep_reify_dead_arena_200", m57, "deep_dead_uaf", None, 100000, None, sym("trap"), "arena-use-after-free", __th_12)
    __th_14 = xaire_st_check("58a.map_168_2000_str_and_len", m58, "big_maps", None, 1000, None, sym("done"), "(values 2000 2000 \"#<map:2000>\" \"#<map:1000000>\")", __th_13)
    __th_15 = xaire_st_check("58b.map_168_2000_nested_and_dotted", m58, "big_map_nested", None, 1000, None, sym("done"), "(values \"(#<map:2000>)\" \"(1 . #<map:2000>)\" \"#(#<map:2000>)\" \"#<map:2000>\\n\")", __th_14)
    __th_16 = xaire_st_check("58c.map_168_2000_dead_uaf", m58, "big_map_dead", None, 1000, None, sym("trap"), "arena-use-after-free", __th_15)
    __th_17 = xaire_st_check("59.seq_packed_slice_byte_compose", m59, "xa_main", None, 2000, None, sym("done"), "(values 2 20 3 99 \"c\" 305419896 \"abcd\" \"ab-cd\")", __th_16)
    __th_18 = xaire_st_check("60a.future_force_futurep", m60, "xa_main", None, 2000, None, sym("done"), "(values t nil 42 \"#<future>\")", __th_17)
    __th_19 = xaire_st_check("60b.force_non_future_trap", m60, "bad_force", None, 2000, None, sym("trap"), "type", __th_18)
    __th_20 = xaire_st_check("61a.raw_f64_struct_same_addr_nan_eq", m61, "raw_nan_eq", None, 1000, None, sym("done"), "(values nil nil t)", __th_19)
    __th_21 = xaire_st_check("61b.raw_struct_vec_set_and_put", m61, "raw_vec_set", None, 1000, None, sym("done"), "(values #(__struct_pt 99 20) #(__struct_pt 10 88) #(__struct_pt \"hi\" 20) #(other 10 20) #(__struct_fp 9.5 2.5) #(__struct_fp 1.5 99))", __th_20)
    __th_22 = xaire_st_check("61c.href_len_of_fact_check", m61, "href_len_fact", None, 1000, True, sym("done"), "(values 3 2)", __th_21)
    __th_23 = xaire_st_check("62a.arena_depth_64_ok", m62, "depth_ok", None, 100000, None, sym("done"), "0", __th_22)
    __th_24 = xaire_st_check("62b.arena_depth_65_trap", m62, "depth_bad", None, 100000, None, sym("trap"), "user", __th_23)
    __th_25 = xaire_st_check("62c.forced_future_fresh_arena_budget", m62, "fut_ok", None, 100000, None, sym("done"), "0", __th_24)
    __th_26 = xaire_st_check("62d.forced_future_own_65_trap", m62, "fut_bad", None, 100000, None, sym("trap"), "user", __th_25)
    __th_27 = xaire_st_check("62e.first_class_map_clo", m62, "map_clo", None, 10000, None, sym("done"), "(values 2 3 2 0)", __th_26)
    __th_28 = xaire_st_check("62f.first_class_map_error_clo_msgs", m62, "clo_errs", None, 10000, None, sym("done"), "(values #(err \"map expects even number of key/value arguments\\n\") #(err \"bad 2 y\") #(err \"error\"))", __th_27)
    return reverse(__th_28)

# Wraps `inner` in `n` nested parenthesis pairs for deep-reification self-test expectations.
def xaire_repeat_wrap(n: int, inner: str) -> str:
    return xaire_repeat_wrap_loop(n, None, [inner])

# Tail-recursively prepends `n` opening parens and appends `n` closing parens around the initial element of `closes`.
def xaire_repeat_wrap_loop(n: int, opens: XaaeStrList, closes: XaaeStrList) -> str:
    if (n <= 0):
        return bytes_concat(xaire_append(opens, reverse(closes)))
    else:
        return xaire_repeat_wrap_loop(al_wrap((n - 1)), cons("(", opens), cons(")", closes))

# Little-endian 8-byte word of a host string's data from byte `idx` (bytes past the end read as the NUL terminator and
# zero padding of the 8-byte-rounded data area), modelling an i64 `l.load` at `14 + idx` on a string.
def xaire_str_word(s: str, idx: int, k: int, mul: Any, acc: Any):
    if (k >= 8):
        return acc
    else:
        return xaire_str_word(s, idx, al_wrap((k + 1)), (mul * 256), ((acc + (al_at(s, (idx + k)) * mul)) if ((idx + k) < al_len(s)) else acc))

# Prints failing self-test diagnostics to stderr, prints the pass/total summary, and returns exit code 0 or 1.
# !caps: !io
def xaire_report_self_tests(results: XaaeStList, pass_cnt: int, fail_cnt: int) -> int:
    if (results is None):
        print(("AIR-EVAL SELF-TEST: " + (str(pass_cnt) + ("/" + (str((pass_cnt + fail_cnt)) + " passed")))))
        if al_num_eq(fail_cnt, 0):
            return 0
        else:
            return 1
    else:
        r = head(results)
        nm = al_at(r, 0)
        ok = al_at(r, 1)
        got = al_at(r, 2)
        exp = al_at(r, 3)
        if al_truthy(ok):
            return xaire_report_self_tests(tail(results), al_wrap((pass_cnt + 1)), fail_cnt)
        else:
            print_err(("FAIL " + (nm + (": got=" + (got + (" expected=" + exp))))))
            return xaire_report_self_tests(tail(results), pass_cnt, al_wrap((fail_cnt + 1)))

# Prints `alien-air-eval` CLI usage and supported flags to stdout and returns exit code 0.
# !caps: !io
def xaire_print_help() -> int:
    print("Usage: alien-air-eval [OPTIONS]")
    print("  --self-test           Run built-in AIR-H + AIR-L + fact-check self-test suite")
    print("  --file <path>         Load AIR module from file")
    print("  --eval '<air-mod>'    Load AIR module from string")
    print("  --call <fn>           Entry function (default: xa_main or main)")
    print("  --args '(<arg> ...)'  Optional ALIEN literal args")
    print("  --check-facts         Assert dynamic facts (§4.2) at defs, h.refine & params")
    print("  --fuel <N>            Execution fuel limit (default: 10000000)")
    print("  --expect-trap <KIND>  Exit 0 when execution traps with KIND")
    print("  --help, -h            Show this help message")
    return 0

# Constructs the default CLI option map (including the default 10,000,000 fuel limit).
def xaire_default_cfg() -> XaaeStrMap:
    m = {}
    m_2 = map_put(m, "self-test", None)
    m_3 = map_put(m_2, "file", None)
    m_4 = map_put(m_3, "eval", None)
    m_5 = map_put(m_4, "call", None)
    m_6 = map_put(m_5, "args", None)
    m_7 = map_put(m_6, "check-facts", None)
    m_8 = map_put(m_7, "fuel", 10000000)
    m_9 = map_put(m_8, "expect-trap", None)
    m_10 = map_put(m_9, "help", None)
    return m_10

# Tail-recursively parses CLI flags (`--self-test`, `--file`, `--eval`, `--call`, `--args`,
# `--check-facts`, `--fuel`, `--expect-trap`, `--help`).
def xaire_parse_cli(args: XaaeStrList, cfg: XaaeStrMap) -> XaaeParseRes:
    if (args is None):
        return cons(True, cfg)
    else:
        a = head(args)
        rem = tail(args)
        if (al_equal(a, "--help") or al_equal(a, "-h")):
            return xaire_parse_cli(rem, map_put(cfg, "help", True))
        elif al_equal(a, "--self-test"):
            return xaire_parse_cli(rem, map_put(cfg, "self-test", True))
        elif al_equal(a, "--check-facts"):
            return xaire_parse_cli(rem, map_put(cfg, "check-facts", True))
        elif al_equal(a, "--file"):
            if (rem is None):
                return cons(None, "missing value for --file")
            else:
                return xaire_parse_cli(tail(rem), map_put(cfg, "file", head(rem)))
        elif al_equal(a, "--eval"):
            if (rem is None):
                return cons(None, "missing value for --eval")
            else:
                return xaire_parse_cli(tail(rem), map_put(cfg, "eval", head(rem)))
        elif al_equal(a, "--call"):
            if (rem is None):
                return cons(None, "missing value for --call")
            else:
                return xaire_parse_cli(tail(rem), map_put(cfg, "call", head(rem)))
        elif al_equal(a, "--args"):
            if (rem is None):
                return cons(None, "missing value for --args")
            else:
                return xaire_parse_cli(tail(rem), map_put(cfg, "args", head(rem)))
        elif al_equal(a, "--fuel"):
            if (rem is None):
                return cons(None, "missing value for --fuel")
            else:
                fv = xaire_parse_int_str(head(rem))
                if ((fv is None) or (fv < 0)):
                    return cons(None, ("invalid --fuel value: " + head(rem)))
                else:
                    return xaire_parse_cli(tail(rem), map_put(cfg, "fuel", fv))
        elif al_equal(a, "--expect-trap"):
            if (rem is None):
                return cons(None, "missing value for --expect-trap")
            else:
                return xaire_parse_cli(tail(rem), map_put(cfg, "expect-trap", head(rem)))
        else:
            return cons(None, ("unknown option: " + a))

# Parses the `--args` S-expression string into a proper list of entry arguments, rejecting malformed or dotted lists.
def xaire_parse_cli_args_str(s: str | None) -> XaaeParseRes:
    if (s is None):
        return xaire_ok(None)
    else:
        pr = xaire_safe_parse_lisp(s)
        if al_truthy(xaire_err_p(pr)):
            return pr
        else:
            fs = tail(pr)
            if (fs is None):
                return xaire_ok(None)
            elif ((tail(fs) is None) and al_truthy(xaire_proper_list_p(head(fs)))):
                return xaire_ok(head(fs))
            else:
                return xaire_err("invalid --args: expected exactly one proper list")

# Prints a CLI usage error to stderr and returns exit code 2.
# !caps: !io
def xaire_usage_err(msg: str) -> int:
    print_err(("alien-air-eval: error: " + msg))
    return 2

# Read an AIR module from a regular file, mapping stat/read failures to a CLI diagnostic.
# !caps: (!fs-ro !try)
def xaire_read_cli_file(fp: str) -> XaaeParseRes:
    r = xa_try(
        (lambda : (
            lambda st:
                (xaire_err(("file not found: " + fp)) if (st is None) else (xaire_err(("not a regular file: " + fp)) if (not al_num_eq((nth(2, st) & 61440), 32768)) else xaire_ok(read_file(fp))))
        )(sys_stat(fp)))
    )
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return xaire_err(("could not read file: " + fp + ": " + str(al_at(r, 1))))

# Exported CLI entrypoint dispatching --help, --self-test, or a module run with --expect-trap.
# !caps: (!io !fs-ro !try)
def xa_cli_main() -> int:
    pres = xaire_parse_cli(tail(sys_argv()), xaire_default_cfg())
    if (head(pres) is None):
        return xaire_usage_err(tail(pres))
    else:
        cfg = tail(pres)
        if al_truthy(cfg.get("help")):
            return xaire_print_help()
        elif al_truthy(cfg.get("self-test")):
            return xaire_report_self_tests(xaire_run_all_self_tests(), 0, 0)
        elif ((cfg.get("file") is None) and (cfg.get("eval") is None)):
            return xaire_usage_err("must specify --self-test, --file <path>, or --eval '<air-module>'")
        elif ((not (cfg.get("file") is None)) and (not (cfg.get("eval") is None))):
            return xaire_usage_err("cannot specify both --file and --eval")
        else:
            src_res = (
                xaire_ok(cfg.get("eval"))
                if (not (cfg.get("eval") is None))
                else xaire_read_cli_file(cfg.get("file"))
            )
            if al_truthy(xaire_err_p(src_res)):
                print_err(("alien-air-eval: error: " + tail(src_res)))
                return 1
            else:
                ar = xaire_parse_cli_args_str(cfg.get("args"))
                if al_truthy(xaire_err_p(ar)):
                    return xaire_usage_err(tail(ar))
                else:
                    res = xaire_run_src(tail(src_res), cfg.get("call"), tail(ar), cfg.get("fuel"), cfg.get("check-facts"))
                    out = xaire_res_ok_str(res)
                    exp_trap = cfg.get("expect-trap")
                    print(out)
                    if al_eq(head(res), sym("done")):
                        if (exp_trap is None):
                            return 0
                        else:
                            return 1
                    elif al_eq(head(res), sym("trap")):
                        if ((not (exp_trap is None)) and al_equal(nth(1, res), exp_trap)):
                            return 0
                        else:
                            return 1
                    elif al_eq(head(res), sym("fact-fail")):
                        if ((not (exp_trap is None)) and al_equal(exp_trap, "fact-fail")):
                            return 0
                        else:
                            return 1
                    else:
                        return 1

